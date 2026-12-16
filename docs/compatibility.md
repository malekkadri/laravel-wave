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
## Verified run

GitHub Actions tested source commit `a8e5473` on Ubuntu with the CI Redis 7.4 service.

| Laravel | PHP 8.2 | PHP 8.3 | PHP 8.4 | PHP 8.5 |
| --- | --- | --- | --- | --- |
| 13 | Outside framework support | Both passed | Both passed | Both passed |
| 12 | Latest passed | Both passed | Both passed | Both passed |
| 11 | Advisory block | Advisory block | Advisory block | Outside framework support |
| 10 | Advisory block | Advisory block | Outside framework support | Outside framework support |

“Both” means latest and lowest admissible dependency runs. The five legacy jobs failed during dependency resolution because Composer rejected applicable Laravel releases on advisories. The fork keeps the upstream compatibility constraints for evaluation. Treat 10 and 11 as unsupported release targets until a secure dependency set is available. Retain historical tags rather than opening an actively maintained legacy line without patched Laravel dependencies.

The coverage job passed 43 tests with 94 assertions and measured 81.6% line coverage. Coverage was 100% for the stream response, 98.0% for the presence repository and 62.5% for Redis subscription, where the live shutdown path still needs work. PHPStan/Larastan reported no errors at level 5. Pint, Rector dry-run, strict Composer validation, dependency auditing and archive verification passed. The full audit reports a transitive abandoned Rector development dependency. The JavaScript integration job passed 3 tests, type checking, bundling and npm audit. The separate upstream client source audit hit existing TypeScript errors.

[GitHub Actions run and coverage artifact](https://github.com/malekkadri/laravel-wave/actions/runs/49782265857)
