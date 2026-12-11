#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT

# The schema command evaluates the encryption config. This random validation-only
# key exists for this process and may only access the isolated validation directory.
TF_VAR_state_passphrase=$(python3 -c 'import secrets; print(secrets.token_urlsafe(48))')
export TF_VAR_state_passphrase
export TF_DATA_DIR="$scratch/provider-data"
tofu -chdir=grafana fmt -check -recursive
tofu -chdir=grafana init -backend-config="path=$scratch/state.tfstate" -input=false -lockfile=readonly
tofu -chdir=grafana validate
tofu -chdir=grafana providers schema -json > "$scratch/grafana-provider-schema.json"
python3 scripts/check-grafana-schema.py "$scratch/grafana-provider-schema.json"
