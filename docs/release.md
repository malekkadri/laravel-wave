# Release preparation

Proposed first release **0.11.0**. It follows upstream `0.10.1` with Laravel 13 support and an explicit compatibility break for Laravel 10 and 11. A minor bump communicates this change on the existing 0.x line. Re-evaluate the proposed version if hardening requires clients to change. Historical upstream tags remain intact.

**Status: NOT READY.** Coordinated disclosure and public Packagist verification remain release gates. Repeat qualification on the exact approved commit before release.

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

## Publication checklist

1. Finish coordinated disclosure and security review. Verify the exact approved commit against the supported-version matrix, install and migration fixture, archive, and deployment qualification. Obtain explicit approval before merging the draft or publishing.
2. Confirm the fork's default branch contains the approved commit and that its root manifest has the name `malekkadri/laravel-wave`. Run `composer validate --strict`, review the archive contents, and confirm the default branch and tag target resolve to the approved source.
3. Recheck the candidate tag `0.11.0` on the fork and upstream, and check the Packagist name and vendor ownership. The public package endpoint returned 404 and the vendor list was empty during this review.
4. Follow the [distribution repository procedure](distribution.md). Get approval for the repository and coordinated disclosure first. Create the approved annotated canonical tag and confirm it points to the approved commit. Dry-run the explicit branch and tag synchronization, then confirm only maintained release tags are visible in the approved distribution repository. Verify the original tags against the upstream ref list.
5. After approval, submit the distribution repository URL at [Packagist](https://packagist.org/packages/submit). Inspect the package page and P2 metadata for the name, tag, source and dist references, and platform constraints. Verify that only maintained stable tags appear and install the exact indexed version from Packagist in clean Laravel 12 and 13 consumers. See the [Packagist submission guide](https://packagist.org/about#how-to-submit-packages).
6. Publish the approved GitHub release notes, then update the installation instructions and share the announcement if separately approved. No npm release is planned because the PHP package consumes the upstream JS distribution.


For local coverage, run `composer test-coverage` with Xdebug coverage enabled. The HTML output is in `build/coverage` and the Clover report is at `build/logs/clover.xml`.
