# Release preparation

Proposed first release **0.11.0**. It follows upstream `0.10.1` with added supported combinations and a backward-compatible public namespace. Re-evaluate the proposed version if hardening requires clients to change. Historical upstream tags remain intact.

**Status: NOT READY.** Supported-version CI passes, while legacy dependency jobs surface advisory blocks. The coordinated security work and several deployment and lifecycle tests remain release gates.

## Draft release notes

- Adds Laravel 13 package and test tooling support, based on Balazs Sebesteny’s contribution [#91](https://github.com/qruto/laravel-wave/pull/91).
- Defers opening Redis connections during application boot and controller resolution [#89](https://github.com/qruto/laravel-wave/issues/89).
- Adds an optional route domain, contributed by hello-liang-shan [#85](https://github.com/qruto/laravel-wave/pull/85).
- Uses platform-independent SSE framing and fixes connection-triggered ping timing.
- Installs the existing upstream JavaScript connector with a compatible Echo peer.

## Release gate

- Review the [compatibility results](compatibility.md), all applicable CI jobs, full audit and security release blockers.
- Verify a fresh Laravel install, migration from `qruto/laravel-wave`, and rollback with a local or Git repository.
- Validate archive contents, run the integration examples with Redis and inspect measured coverage gaps.
- Confirm the [changelog](../CHANGELOG.md), [migration and rollback guide](migration.md) and [known limitations](deployment.md).
- Obtain explicit maintainer approval for any tag, release or submission.

After approval, check the proposed tag against both Git histories and check the package-name reservation. Tag the approved commit and push only the new tag to the fork. Submit the fork URL through [Packagist](https://packagist.org/packages/submit), configure the GitHub integration, and wait for the intended version to index. Confirm the package metadata and verify a clean install from the public registry before documenting registry installation. Publish the approved GitHub release and send the announcement only with explicit approval. No npm release is proposed for the PHP fork.

For local coverage, run `composer test-coverage` with Xdebug coverage enabled. The HTML output is in `build/coverage` and the Clover report is at `build/logs/clover.xml`.
