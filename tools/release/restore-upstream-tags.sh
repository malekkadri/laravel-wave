#!/usr/bin/env bash
# Prepare the canonical tag archive from the exact recorded upstream objects.
set -euo pipefail

if [[ $# -ne 2 || $1 == "$2" ]]; then
    echo 'Usage: restore-upstream-tags.sh <original-upstream> <canonical-repository>' >&2
    exit 2
fi

manifest=$(cd "$(dirname "$0")" && pwd)/upstream-tags.tsv
upstream=$1
canonical=$2
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
git -C "$work" init -q --bare

refs=()
while IFS=$'\t' read -r object ref; do
    [[ "$object" =~ ^[0-9a-f]{40}$ && "$ref" =~ ^refs/tags/0\.[0-9]+\.[0-9]+$ ]]
    refs+=("$ref:$ref")
done < "$manifest"
[[ ${#refs[@]} -eq 14 ]]
git -C "$work" fetch --no-tags "$upstream" "${refs[@]}"

while IFS=$'\t' read -r object ref; do
    test "$(git -C "$work" rev-parse "$ref")" = "$object"
done < "$manifest"

git -C "$work" -c push.followTags=false push --dry-run --atomic "$canonical" "${refs[@]}"
if [[ ${WAVE_PUBLISH_APPROVED:-} == yes ]]; then
    git -C "$work" -c push.followTags=false push --atomic "$canonical" "${refs[@]}"
fi
