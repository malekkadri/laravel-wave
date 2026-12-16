# Compatibility and verification

| Laravel | PHP | CI dependency modes |
| --- | --- | --- |
| 13 | 8.3, 8.4, 8.5 | Latest and lowest admissible |
| 12 | 8.3, 8.4, 8.5 | Latest and lowest admissible |
| 12 | 8.2 | Latest admissible |
| 11 | 8.2, 8.3, 8.4 | Latest admissible |
| 10 | 8.2, 8.3 | Latest admissible |

These are test targets. See the associated [CI runs](https://github.com/malekkadri/laravel-wave/actions/workflows/tests.yml) for results. Laravel 10 excludes PHP 8.4 and 8.5, Laravel 11 excludes PHP 8.5 and Laravel 13 requires PHP 8.3. The package's PHP floor excludes Laravel 10 on PHP 8.1. PHP 8.6 is outside the fork’s initial matrix.

Laravel 10 and 11 have reached end of security support from Laravel. The fork retains their compatibility constraints while the implementation is shared. If supporting them starts to require incompatible changes or blocks secure dependency resolution, evaluate a separate legacy line. See the [Laravel release support policy](https://laravel.com/docs/13.x/releases#support-policy) and [PHP supported versions](https://www.php.net/supported-versions.php).

To reproduce a matrix cell in an isolated checkout, run `composer require illuminate/contracts:^13 --no-update`, `composer update --prefer-stable` and `composer test:unit` with the chosen PHP executable, SQLite and PhpRedis, and a dedicated Redis instance at localhost port 6379. For a lowest-dependency run use `--prefer-lowest`. Composer still applies its security advisory rules.
