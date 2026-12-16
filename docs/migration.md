# Migration and rollback

Test in a disposable copy of the application before switching packages. Save `composer.json`, `composer.lock`, the JS lock file, and published Wave/broadcasting config. Check whether other packages depend on `qruto/laravel-wave` with `composer why qruto/laravel-wave`.

## Install the pre-release candidate

Check out the draft branch locally and run these commands from a fresh Laravel application:

~~~sh
composer config repositories.wave-local path /absolute/path/to/laravel-wave
composer require malekkadri/laravel-wave:dev-feat/community-maintenance
~~~

When migrating an existing app, remove the old package from the manifest with `composer remove qruto/laravel-wave --no-update` before adding the fork. Inspect the proposed lock file diff. Composer `replace` is intentionally omitted because transitive consumers must opt in explicitly.

Upgrade Laravel 10 or 11 applications to Laravel 12 or 13 before switching packages. Composer blocks installing both package identities in the same application because they expose the same PHP classes.

Keep the existing `Qruto\Wave` imports and review the published config. `wave.domain` is optional and defaults to all application hosts. Wave uses a 45-second Redis subscription read deadline by default. If streams should stay open during quiet periods, configure supervised heartbeats below that interval and review your proxy timeout. The JavaScript client is the separate upstream package `laravel-wave@^0.8.1` and expects Echo 1.x. Preserve the application's existing connector settings, including CSRF and authentication endpoints. Verify public delivery, private denial, presence cleanup and reconnect behavior with application-specific channel policies.

Run `php artisan optimize:clear`, rebuild caches normally, then restart queue and long-running web workers. Deploy one package version per application and coordinate rollouts across nodes that share history.

## Roll back

Restore the saved pre-migration Composer files and run `composer install`. If frontend changes were made, restore the corresponding source and lock file, then install and rebuild assets. Reapply the previous configuration, clear and rebuild caches, and restart affected workers. Check the channel policies and smoke tests again. Upstream `0.10.1` remains the existing release line for applications that cannot move.
