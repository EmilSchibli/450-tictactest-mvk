#!/bin/sh
# Umgebungsprüfungen (Auftrag 450-2) und Markdown-Bericht
set -eu

env_name=${1:?usage: env-checks.sh staging|prod expected_backend expected_frontend report_path}
expected_be=${2:?expected_backend}
expected_fe=${3:?expected_frontend}
report_path=${4:?report_path}

FRONTEND_URL=${FRONTEND_URL:?FRONTEND_URL}
CONSOLE_URL=${CONSOLE_URL:?CONSOLE_URL}
VERSION_URL=${VERSION_URL:?VERSION_URL}
INSTANCE_ID=${INSTANCE_ID:?INSTANCE_ID}
AWS_REGION=${AWS_REGION:?AWS_REGION}

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

failed=0
rows_file="$work/rows.md"
: > "$rows_file"

record() {
	name=$1
	status=$2
	detail=$3
	printf '| %s | **%s** | %s |\n' "$name" "$status" "$detail" >> "$rows_file"
	if [ "$status" = "FAIL" ]; then
		failed=1
	fi
}

# 1. config.js Umgebung
cfg=$(curl -fsS "$FRONTEND_URL/config.js" 2>/dev/null || true)
if printf '%s' "$cfg" | grep -Fq "environment: \"$env_name\"" && printf '%s' "$cfg" | grep -Fq "$CONSOLE_URL"; then
	record "Umgebungskennzeichnung (config.js)" "PASS" "environment=\"$env_name\", consoleUrl=\"$CONSOLE_URL\""
else
	record "Umgebungskennzeichnung (config.js)" "FAIL" "config.js meldet nicht environment=\"$env_name\""
fi

# 2. Versionen & CORS
be_headers=$(curl -fsS -D - "$VERSION_URL" 2>/dev/null || true)
be_ver=$(printf '%s' "$be_headers" | awk 'BEGIN{body=0} /^\r?$/{body=1;next} body{print}' | tr -d '[:space:]')
fe_ver=$(curl -fsS "$FRONTEND_URL/version.txt" 2>/dev/null | tr -d '[:space:]' || true)
if [ "$be_ver" = "$expected_be" ] && [ "$fe_ver" = "$expected_fe" ] && printf '%s' "$be_headers" | grep -iq 'access-control-allow-origin:'; then
	record "Versionen & CORS" "PASS" "Backend=$be_ver, Frontend=$fe_ver, CORS vorhanden"
else
	record "Versionen & CORS" "FAIL" "Backend='$be_ver' (erw. $expected_be), Frontend='$fe_ver' (erw. $expected_fe)"
fi

# 3. Web-Konsole erreichbar
ttyd_code=$(curl -s -o /dev/null -w '%{http_code}' "$CONSOLE_URL/" || echo "000")
token_code=$(curl -s -o /dev/null -w '%{http_code}' "$CONSOLE_URL/token" || echo "000")
if [ "$ttyd_code" = "200" ] && [ "$token_code" = "200" ]; then
	record "Web-Konsole (ttyd)" "PASS" "HTTP $ttyd_code auf / und HTTP $token_code auf /token"
else
	record "Web-Konsole (ttyd)" "FAIL" "HTTP $ttyd_code auf / und HTTP $token_code auf /token"
fi

# 4. Kein Daten-/Artefakt-Leak auf S3
jar_code=$(curl -s -o /dev/null -w '%{http_code}' "$FRONTEND_URL/tictactest-${expected_be}.jar" || echo "000")
state_code=$(curl -s -o /dev/null -w '%{http_code}' "$FRONTEND_URL/terraform.tfstate" || echo "000")
if { [ "$jar_code" = "403" ] || [ "$jar_code" = "404" ]; } && { [ "$state_code" = "403" ] || [ "$state_code" = "404" ]; }; then
	record "S3-Bucket sauber (kein Jar/State-Leak)" "PASS" "jar -> HTTP $jar_code, tfstate -> HTTP $state_code"
else
	record "S3-Bucket sauber (kein Jar/State-Leak)" "FAIL" "jar -> HTTP $jar_code, tfstate -> HTTP $state_code"
fi

# 5. SSH-Schutz (prod)
host=$(printf '%s' "$VERSION_URL" | sed -E 's#^https?://([^:/]+).*#\1#')
if [ "$env_name" = "prod" ]; then
	ssh_open=$(python3 -c "import socket; s=socket.socket(); s.settimeout(2); r=s.connect_ex(('$host',22)); s.close(); print('open' if r==0 else 'closed')" 2>/dev/null || echo "closed")
	if [ "$ssh_open" = "closed" ]; then
		record "SSH von aussen gesperrt (Port 22)" "PASS" "TCP $host:22 geschlossen/gefiltert"
	else
		record "SSH von aussen gesperrt (Port 22)" "FAIL" "TCP $host:22 unerwartet offen"
	fi
else
	record "SSH von aussen" "INFO" "Auf staging fuer ssh_cidr erlaubt"
fi

# 6. Artefakt-Prüfsumme (SHA256)
jar_url="https://github.com/EmilSchibli/450-tictactest-mvk/releases/download/v${expected_be}/tictactest-${expected_be}.jar"
release_sha=""
if curl -fsSL -o "$work/release.jar" "$jar_url"; then
	release_sha=$(sha256sum "$work/release.jar" | awk '{print $1}')
fi

cmd_id=$(aws ssm send-command \
	--instance-ids "$INSTANCE_ID" \
	--document-name AWS-RunShellScript \
	--comment "env-check sha256 $expected_be" \
	--timeout-seconds 60 \
	--parameters "{\"commands\":[\"sha256sum /opt/tictactest/app/tictactest-${expected_be}.jar | awk '{print \$1}'\"]}" \
	--region "$AWS_REGION" \
	--query 'Command.CommandId' \
	--output text | tr -d '\r')
aws ssm wait command-executed --command-id "$cmd_id" --instance-id "$INSTANCE_ID" --region "$AWS_REGION" || true
live_sha=$(aws ssm get-command-invocation \
	--command-id "$cmd_id" \
	--instance-id "$INSTANCE_ID" \
	--region "$AWS_REGION" \
	--query 'StandardOutputContent' \
	--output text | tr -d '[:space:]')

if [ -n "$release_sha" ] && [ "$release_sha" = "$live_sha" ]; then
	record "JAR-Prüfsumme (SHA256 Release vs. EC2)" "PASS" "\`$live_sha\`"
else
	record "JAR-Prüfsumme (SHA256 Release vs. EC2)" "FAIL" "Release=\`$release_sha\`, EC2=\`$live_sha\`"
fi

# Bericht schreiben
{
	printf '# Umgebungsprüfung: %s\n\n' "$env_name"
	printf -- '- **Zeitpunkt (UTC):** %s\n' "$(date -u '+%Y-%m-%d %H:%M:%S UTC')"
	printf -- '- **Erwartetes Backend:** `%s`\n' "$expected_be"
	printf -- '- **Erwartetes Frontend:** `%s`\n' "$expected_fe"
	printf -- '- **Instanz:** `%s`\n' "$INSTANCE_ID"
	printf -- '- **Frontend-URL:** %s\n' "$FRONTEND_URL"
	printf -- '- **Backend-JAR SHA256:** `%s`\n\n' "${live_sha:-unbekannt}"
	printf '| Prüfung | Status | Details |\n'
	printf '|---|---|---|\n'
	cat "$rows_file"
} > "$report_path"

cat "$report_path"
if [ "$failed" -ne 0 ]; then
	exit 1
fi
