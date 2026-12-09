#!/bin/sh
# Änderungserkennung pro Release oder Umgebung
set -eu
root=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
cd "$root"

tag=${1:?usage: release-changes.sh vX.Y.Z [running_backend_tag] [running_frontend_tag]}
git rev-parse --verify --quiet "$tag^{commit}" >/dev/null

# Tag normalisieren
normalize_tag() {
	val=${1:-}
	case "$val" in
		""|none|vnone)
			printf ''
			;;
		v*)
			printf '%s' "$val"
			;;
		*)
			printf 'v%s' "$val"
			;;
	esac
}

# Pfade auswerten
diff_parts() {
	base_tag=$1
	target_tag=$2
	want_part=$3
	if [ -z "$base_tag" ] || ! git rev-parse --verify --quiet "$base_tag^{commit}" >/dev/null; then
		printf 'true'
		return
	fi
	found=false
	files=$(git diff --name-only "$base_tag" "$target_tag")
	while IFS= read -r path; do
		[ -n "$path" ] || continue
		case "$want_part:$path" in
			backend:src/main/*|backend:build.gradle|backend:settings.gradle|backend:gradle.properties|backend:gradle/*|backend:gradlew|backend:gradlew.bat|backend:ops/start-webconsole.sh|backend:ops/version-server.py)
				found=true
				break
				;;
			frontend:frontend/*)
				found=true
				break
				;;
		esac
	done <<EOF
$files
EOF
	printf '%s' "$found"
}

# Einzelmodus (Tag-zu-Tag)
if [ "$#" -eq 1 ]; then
	previous=$(git describe --tags --abbrev=0 "$tag^" 2>/dev/null || true)
	backend=$(diff_parts "$previous" "$tag" backend)
	frontend=$(diff_parts "$previous" "$tag" frontend)
	if [ -z "$previous" ]; then
		previous=none
	fi
	printf 'previous=%s\n' "$previous"
	printf 'backend=%s\n' "$backend"
	printf 'frontend=%s\n' "$frontend"
	exit 0
fi

# Umgebungsmodus (Ziel vs. laufend)
prev_be=$(normalize_tag "${2:-}")
prev_fe=$(normalize_tag "${3:-${2:-}}")
backend=$(diff_parts "$prev_be" "$tag" backend)
frontend=$(diff_parts "$prev_fe" "$tag" frontend)

if [ -z "$prev_be" ] || ! git rev-parse --verify --quiet "$prev_be^{commit}" >/dev/null; then
	prev_be=none
fi
if [ -z "$prev_fe" ] || ! git rev-parse --verify --quiet "$prev_fe^{commit}" >/dev/null; then
	prev_fe=none
fi

printf 'previous_backend=%s\n' "$prev_be"
printf 'previous_frontend=%s\n' "$prev_fe"
printf 'backend=%s\n' "$backend"
printf 'frontend=%s\n' "$frontend"
