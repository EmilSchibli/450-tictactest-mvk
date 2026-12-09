#!/bin/sh
# Uebernimmt alle OpenTofu-Outputs einer Umgebung (staging oder prod)
# als GitHub Environment Variables mit einheitlichen Namen.
# Nutzung: sh infra/update-github-env.sh staging
set -eu

env_name=${1:?usage: update-github-env.sh <staging|prod>}
case "$env_name" in
	staging|prod) ;;
	*)
		echo "environment must be staging or prod, got '$env_name'" >&2
		exit 1
		;;
esac

root=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
env_dir="$root/infra/envs/$env_name"

if [ ! -d "$env_dir" ]; then
	echo "missing directory: $env_dir" >&2
	exit 1
fi

gh api --method PUT "repos/{owner}/{repo}/environments/$env_name" >/dev/null

set_var() {
	var_name=$1
	output_name=$2
	val=$(tofu -chdir="$env_dir" output -raw "$output_name" | tr -d '\r')
	gh variable set "$var_name" --env "$env_name" --body "$val"
}

set_var AWS_REGION aws_region
set_var ARTIFACT_BUCKET artifact_bucket
set_var FRONTEND_BUCKET frontend_bucket
set_var FRONTEND_URL frontend_url
set_var CONSOLE_URL console_url
set_var VERSION_URL version_url
set_var INSTANCE_ID instance_id

echo "Updated GitHub Environment '$env_name':"
gh variable list --env "$env_name"
