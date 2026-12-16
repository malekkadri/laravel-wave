#!/usr/bin/env bash
# Run only after release approval. Fetch a single approved ref without its tags.
set -euo pipefail

if [[ $# -ne 3 || ! $3 =~ ^[0-9a-f]{40}$ ]]; then
    echo 'Usage: sync-distribution.sh <canonical-git-url> <distribution-git-url> <approved-commit-sha>' >&2
    exit 2
fi
canonical=$1
distribution=$2
approved=$3
if [[ "$canonical" == "$distribution" ]]; then
    echo 'Canonical and distribution URLs must differ.' >&2
    exit 2
fi
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
git -C "$work" init -q -b main
git -C "$work" fetch --no-tags "$canonical" refs/heads/main
test "$(git -C "$work" rev-parse FETCH_HEAD)" = "$approved"
git -C "$work" checkout -q --detach "$approved"
cd "$work"
php -r '$m=json_decode(file_get_contents("composer.json"),true,512,JSON_THROW_ON_ERROR); if ($m["name"]!=="malekkadri/laravel-wave"||$m["license"]!=="MIT") exit(1);'
test -f LICENSE.md
composer validate --strict
versions=$(git ls-remote --refs "$distribution" 'refs/tags/*')
heads=$(git ls-remote --refs "$distribution" 'refs/heads/*')
while IFS=$'\t' read -r _ ref; do
    if [[ -n "$ref" && "$ref" != refs/heads/main ]]; then
        echo "Unexpected distribution branch: $ref" >&2
        exit 1
    fi
done <<< "$heads"

canonical_versions=$(git ls-remote --refs "$canonical" 'refs/tags/*')
while IFS=$'\t' read -r object ref; do
    [[ -z "$ref" ]] && continue
    if [[ ! "$ref" =~ ^refs/tags/0\.(1[1-9]|[2-9][0-9]|[1-9][0-9]{2,})\.[0-9]+$ ]]; then
        echo "Distribution contains a tag outside the maintained series: $ref" >&2
        exit 1
    fi
    if ! grep -Fxq "$object"$'\t'"$ref" <<< "$canonical_versions"; then
        echo "Distribution tag does not match the canonical release tag: $ref" >&2
        exit 1
    fi
done <<< "$versions"

# The tag must already exist canonically before distribution. Fetch it explicitly.
version=${WAVE_RELEASE_VERSION:?Set WAVE_RELEASE_VERSION to the approved stable tag}
[[ "$version" =~ ^0\.(1[1-9]|[2-9][0-9]|[1-9][0-9]{2,})\.[0-9]+$ ]]
git fetch --no-tags "$canonical" "refs/tags/$version:refs/tags/$version"
test "$(git cat-file -t "refs/tags/$version")" = tag
test "$(git rev-parse "refs/tags/$version^{commit}")" = "$approved"
git archive --format=tar "$approved" composer.json LICENSE.md |
    tar -xOf - composer.json |
    php -r '$manifest=json_decode(stream_get_contents(STDIN),true,512,JSON_THROW_ON_ERROR); exit($manifest["name"] === "malekkadri/laravel-wave" && $manifest["license"] === "MIT" ? 0 : 1);'
git -c push.followTags=false push --dry-run --atomic "$distribution" "$approved:refs/heads/main" "refs/tags/$version:refs/tags/$version"
if [[ ${WAVE_PUBLISH_APPROVED:-} == yes ]]; then
    git -c push.followTags=false push --atomic "$distribution" "$approved:refs/heads/main" "refs/tags/$version:refs/tags/$version"
fi
