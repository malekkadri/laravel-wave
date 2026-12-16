# Contributing

Use a local branch and open a focused pull request with a regression test for behavioral changes. Explain which PHP, Laravel, Redis client and deployment combination you exercised. Preserve the public namespace, wire format and attribution unless the change explicitly requires a migration.

Use an isolated local Redis instance because integration tests write and clear test data. Install Composer dependencies, run `composer test:unit`, `composer test:types`, `composer test:lint` and `composer test:refactor`. For the browser connector integration fixture, run `npm ci`, `npm test`, `npm run typecheck` and `npm run build` from `tests/client`. See the [coverage and release procedure](docs/release.md).

The [backlog](docs/backlog.md) contains proposed issues for review. Use [SECURITY.md](SECURITY.md) for private security reports.
