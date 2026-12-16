#!/usr/bin/env bash
set -euo pipefail

laravel=$1
app=$2
repo=$(cd "$(dirname "$0")/../.." && pwd)
export COMPOSER_MIRROR_PATH_REPOS=1
composer create-project "laravel/laravel:$laravel.*" "$app" --no-interaction --no-scripts --no-install
cd "$app"
cp .env.example .env
composer config repositories.wave path "$repo"

if [[ $laravel == 12 ]]; then
    composer require qruto/laravel-wave:0.10.1 --no-interaction --no-progress
    cp composer.json upstream.json
    cp composer.lock upstream.lock
    composer require 'malekkadri/laravel-wave:@dev' --no-update
    if composer update qruto/laravel-wave malekkadri/laravel-wave --dry-run --no-interaction > conflict.log 2>&1; then
        echo 'Composer unexpectedly allowed both package identities.'
        exit 1
    fi
    grep -E 'conflicts with qruto/laravel-wave|conflicts with malekkadri/laravel-wave' conflict.log
    composer remove qruto/laravel-wave --no-update
fi

composer require 'malekkadri/laravel-wave:@dev' --no-interaction --no-progress
php artisan key:generate --force
php artisan config:publish broadcasting --no-interaction
php artisan route:list --path=wave
php artisan route:cache
php artisan route:clear
php artisan config:cache
php artisan config:clear

if [[ $laravel == 12 ]]; then
    cp composer.json fork.json
    cp composer.lock fork.lock
    cp upstream.json composer.json
    cp upstream.lock composer.lock
    composer install --no-interaction --no-progress
    composer show qruto/laravel-wave | grep 'versions.*0.10.1'
    cp fork.json composer.json
    cp fork.lock composer.lock
    composer install --no-interaction --no-progress
fi

php artisan route:list --path=wave
chmod -R a+rwX storage bootstrap/cache
