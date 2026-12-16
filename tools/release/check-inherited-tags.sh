#!/usr/bin/env bash
set -euo pipefail
root=$(mktemp -d)
trap 'rm -rf -- "$root"' EXIT
export COMPOSER_HOME="$root/composer-home"
source="$root/mixed"
dist="$root/maintained.git"
mkdir -p "$source"
git -C "$source" init -q -b main
git -C "$source" config user.name 'Local fixture'
git -C "$source" config user.email 'fixture@example.invalid'

manifest() {
    printf '{"name":"%s","description":"Local release indexing fixture","license":"MIT"}\n' "$1" > "$source/composer.json"
    git -C "$source" add composer.json
    git -C "$source" commit --allow-empty -qm "$2"
}
manifest fixture/upstream 'Original authorship fixture'
git -C "$source" tag 0.9.0
manifest fixture/upstream 'Original release fixture'
git -C "$source" tag 0.10.1
manifest fixture/wave 'Maintained identity fixture'
git -C "$source" tag 0.11.0
approved=$(git -C "$source" rev-parse HEAD)
git init -q --bare -b main "$dist"
git -C "$source" -c push.followTags=false push -q "$dist" "$approved:refs/heads/main" refs/tags/0.11.0:refs/tags/0.11.0

consumer() {
    local label=$1 repository=$2
    if command -v cygpath >/dev/null; then repository=$(cygpath -m "$repository"); fi
    mkdir "$root/$label"
    cd "$root/$label"
    printf '{"name":"fixture/%s","repositories":{"packagist.org":false,"wave":{"type":"git","url":"%s"}}}\n' "$label" "$repository" > composer.json
    composer show --all --format=json fixture/wave | php -r '$data=json_decode(stream_get_contents(STDIN),true,512,JSON_THROW_ON_ERROR); echo implode(", ",$data["versions"]),PHP_EOL;'
}
echo 'Mixed refs:'
consumer mixed-consumer "$source"
composer require fixture/wave:0.10.1 --no-interaction --quiet
php -r '$p=json_decode(file_get_contents("vendor/fixture/wave/composer.json"),true,512,JSON_THROW_ON_ERROR); if($p["name"]!=="fixture/upstream")exit(1); echo "Inherited tag installed original manifest",PHP_EOL;'
echo 'Maintained refs only:'
consumer clean-consumer "$dist"
if composer require fixture/wave:0.10.1 --dry-run --no-interaction > "$root/conflict.log" 2>&1; then
    echo 'Inherited version unexpectedly installable.'
    exit 1
fi
grep -q 'does not match the constraint' "$root/conflict.log"
composer require 'fixture/wave:^0.11' --no-interaction --quiet
php -r '$p=json_decode(file_get_contents("composer.lock"),true,512,JSON_THROW_ON_ERROR)["packages"][0]; if($p["name"]!=="fixture/wave"||$p["source"]["reference"]!==$argv[1])exit(1); echo "Installed approved commit ",$argv[1],PHP_EOL;' "$approved"
git -C "$source" archive 0.11.0 composer.json | tar -xO composer.json
test "$(git -C "$source" tag | wc -l)" -eq 3
test "$(git --git-dir="$dist" tag)" = 0.11.0
