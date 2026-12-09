#!/bin/sh
# Smoke-Tests gegen laufende Umgebung (nur lesend)
set -eu

expected_be=${1:?usage: smoke-test.sh expected_backend_version [expected_frontend_version]}
expected_fe=${2:-$expected_be}

FRONTEND_URL=${FRONTEND_URL:?FRONTEND_URL}
CONSOLE_URL=${CONSOLE_URL:?CONSOLE_URL}
VERSION_URL=${VERSION_URL:?VERSION_URL}

failed=0
pass() { printf 'PASS: %s\n' "$1"; }
fail() { printf 'FAIL: %s\n' "$1" >&2; failed=1; }

# Frontend-Seite
front_html=$(curl -fsS "$FRONTEND_URL/" 2>/dev/null || true)
if printf '%s' "$front_html" | grep -q '<iframe id="terminal"'; then
	pass "Frontend erreichbar und Terminal eingebettet ($FRONTEND_URL/)"
else
	fail "Frontend nicht erreichbar oder ohne Terminal-iframe ($FRONTEND_URL/)"
fi

# Frontend-Version
front_ver=""
i=0
while [ "$i" -lt 5 ]; do
	front_ver=$(curl -fsS "$FRONTEND_URL/version.txt" 2>/dev/null | tr -d '[:space:]' || true)
	if [ "$front_ver" = "$expected_fe" ]; then
		break
	fi
	i=$((i + 1))
	sleep 2
done
if [ "$front_ver" = "$expected_fe" ]; then
	pass "Frontend-Version ist $front_ver"
else
	fail "Frontend-Version ist '$front_ver', erwartet '$expected_fe'"
fi

# Frontend-Config
cfg=$(curl -fsS "$FRONTEND_URL/config.js" 2>/dev/null || true)
if printf '%s' "$cfg" | grep -Fq "$CONSOLE_URL" && printf '%s' "$cfg" | grep -Fq "$VERSION_URL"; then
	pass "config.js verweist auf $CONSOLE_URL und $VERSION_URL"
else
	fail "config.js verweist nicht auf die erwarteten URLs ($CONSOLE_URL / $VERSION_URL)"
fi

# Web-Konsole
ttyd_code=$(curl -s -o /dev/null -w '%{http_code}' "$CONSOLE_URL/" || echo "000")
token_code=$(curl -s -o /dev/null -w '%{http_code}' "$CONSOLE_URL/token" || echo "000")
if [ "$ttyd_code" = "200" ] && [ "$token_code" = "200" ]; then
	pass "Web-Konsole erreichbar ($CONSOLE_URL/ -> $ttyd_code, /token -> $token_code)"
else
	fail "Web-Konsole nicht bereit ($CONSOLE_URL/ -> $ttyd_code, /token -> $token_code)"
fi

# Backend-Version & CORS
be_ver=""
be_headers=""
i=0
while [ "$i" -lt 10 ]; do
	be_headers=$(curl -fsS -D - "$VERSION_URL" 2>/dev/null || true)
	be_ver=$(printf '%s' "$be_headers" | awk 'BEGIN{body=0} /^\r?$/{body=1;next} body{print}' | tr -d '[:space:]')
	if [ "$be_ver" = "$expected_be" ]; then
		break
	fi
	i=$((i + 1))
	sleep 2
done
if [ "$be_ver" = "$expected_be" ]; then
	pass "Backend-Version ist $be_ver ($VERSION_URL)"
else
	fail "Backend-Version ist '$be_ver', erwartet '$expected_be'"
fi

if printf '%s' "$be_headers" | grep -iq 'access-control-allow-origin:'; then
	pass "Backend liefert CORS-Header"
else
	fail "Backend-Antwort ohne Access-Control-Allow-Origin"
fi

if [ "$failed" -ne 0 ]; then
	exit 1
fi
