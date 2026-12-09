#!/bin/sh
# Tests für Änderungserkennung
set -eu
root=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
cd "$root"

expect1() {
	tag=$1
	want=$2
	got=$(sh ops/release-changes.sh "$tag")
	if [ "$got" != "$want" ]; then
		echo "FAIL $tag" >&2
		printf 'got:\n%s\nwant:\n%s\n' "$got" "$want" >&2
		exit 1
	fi
	echo "ok $tag"
}

expect_env() {
	tag=$1
	be=$2
	fe=$3
	want=$4
	got=$(sh ops/release-changes.sh "$tag" "$be" "$fe")
	if [ "$got" != "$want" ]; then
		echo "FAIL $tag ($be / $fe)" >&2
		printf 'got:\n%s\nwant:\n%s\n' "$got" "$want" >&2
		exit 1
	fi
	echo "ok $tag vs ($be, $fe)"
}

# Tag-Grenzen prüfen
expect1 v1.0.0 "$(printf 'previous=none\nbackend=true\nfrontend=true')"
expect1 v1.1.0 "$(printf 'previous=v1.0.0\nbackend=true\nfrontend=true')"
expect1 v1.2.0 "$(printf 'previous=v1.1.0\nbackend=false\nfrontend=true')"

# Umgebungs-Grenzen prüfen
expect_env v1.4.0 v1.3.0 v1.3.0 "$(printf 'previous_backend=v1.3.0\nprevious_frontend=v1.3.0\nbackend=false\nfrontend=true')"
expect_env v1.4.0 v1.2.0 v1.2.0 "$(printf 'previous_backend=v1.2.0\nprevious_frontend=v1.2.0\nbackend=true\nfrontend=true')"
expect_env v1.4.0 v1.3.0 v1.2.0 "$(printf 'previous_backend=v1.3.0\nprevious_frontend=v1.2.0\nbackend=false\nfrontend=true')"
expect_env v1.4.0 none none "$(printf 'previous_backend=none\nprevious_frontend=none\nbackend=true\nfrontend=true')"
