#!/usr/bin/env bash
set -euo pipefail
destination=${1:?Choose a private tool output directory}
mkdir -p "$destination"
destination=$(cd "$destination" && pwd)
downloads=$(mktemp -d)
trap 'rm -rf -- "$downloads"' EXIT
cd "$downloads"

download() {
    local url=$1
    local file=$2
    local hash=$3
    curl --fail --silent --show-error --location --proto '=https' --proto-redir '=https' \
        --max-time 90 "$url" --output "$file"
    printf '%s  %s\n' "$hash" "$file" | sha256sum --check --strict
}

download https://get.helm.sh/helm-v4.3.3-linux-amd64.tar.gz helm.tar.gz \
    6cdf79e68da335e67f615c89c9ff090ff4733dbfef5ee8fd5f93ffbdd7460656
tar -xzf helm.tar.gz --no-same-owner --no-same-permissions linux-amd64/helm
install -m 0755 linux-amd64/helm "$destination/helm"

download https://github.com/mikefarah/yq/releases/download/v4.54.3/yq_linux_amd64 yq \
    129534601871538efe0ba4c5e62a34fb1d5f469bcb975c4fddeb467d82974973
install -m 0755 yq "$destination/yq"

download https://github.com/opentofu/opentofu/releases/download/v1.13.11/tofu_1.13.11_linux_amd64.tar.gz tofu.tar.gz \
    a1a6709a90d0e83a8ad8108df9a1aeec7e9d33127670e5a4ccbe244125a79e44
tar -xzf tofu.tar.gz --no-same-owner --no-same-permissions tofu
install -m 0755 tofu "$destination/tofu"
