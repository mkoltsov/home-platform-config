#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
chart=charts/home-perimeter
values="$chart/values-t640.yaml"
version=1.37.4
fixture_digest=sha256:1111111111111111111111111111111111111111111111111111111111111111
render() {
    helm template home-perimeter "$chart" --namespace home-perimeter --kube-version "$version" \
        --values "$values" "$@" | yq -o=json -I=0 .
}

helm lint "$chart" --strict --kube-version "$version" --values "$values"
render > "$scratch/actual.jsonl"
render --set-string "image.digest=$fixture_digest" > "$scratch/enabled.jsonl"
if render --set-string 'image.digest=latest' >/dev/null 2>&1; then
    echo 'A mutable image reference passed the chart schema' >&2
    exit 1
fi
yq -o=json -I=0 . clusters/t640/namespace.yaml clusters/t640/app-project.yaml clusters/t640/application.yaml \
    > "$scratch/bootstrap.jsonl"
python3 scripts/check-gitops.py "$scratch/actual.jsonl" "$scratch/enabled.jsonl" "$scratch/bootstrap.jsonl" \
    "$(yq -r .image.digest "$values")" "$fixture_digest"
