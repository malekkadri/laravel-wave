# Draft upstream announcement

Thanks to Slava and everyone who built and contributed to Laravel Wave. I saw the maintainer note and started an independent community fork to keep the Laravel broadcasting integration usable on current Laravel and PHP versions.

The fork incorporates Balazs Sebesteny’s Laravel 13 work and hello-liang-shan’s optional route domain. It defers Redis initialization, frees Redis subscriptions when streams disconnect, and tests the existing JavaScript connector with its Echo 1.x peer. Version 0.11.0 supports Laravel 12 on PHP 8.2–8.5 and Laravel 13 on PHP 8.3–8.5. The migration guide covers moving from the upstream package and rolling back safely. [Migration and rollback](https://github.com/malekkadri/laravel-wave/blob/main/docs/migration.md)

The [community fork](https://github.com/malekkadri/laravel-wave) is the home for documentation, feedback and contributions. If you maintain a Laravel Wave installation, reports from your setup are welcome. The upstream project and its contributors retain their original attribution.
