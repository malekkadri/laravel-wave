
# Distribution repository decision

The canonical fork retains the upstream commit history. The 14 historical tags are present in the local checkout and the upstream remote. The GitHub fork currently advertises no tag refs. The recommended Packagist source is a second repository with the exact approved commit history and only maintained release tags. Creation and publication require approval.

## Evidence

Run `bash tools/release/check-inherited-tags.sh` with Git and Composer. It builds two temporary repositories and uses Composer with Packagist disabled.

| Repository view | Discovered package versions | Consumer result |
| --- | --- | --- |
| Mixed refs | 0.11.0, 0.10.1, 0.9.0, dev-main | Requiring 0.10.1 under the new name succeeds and installs the original manifest. |
| Maintained refs | 0.11.0, dev-main | 0.10.1 is rejected. The maintained release resolves to the exact approved source commit and the archive contains the new package manifest. |

Composer VCS discovery derives a package identity from repository metadata and applies it to versions it loads. The public Packagist crawler builds a Composer VCS repository, consumes its available versions, and writes them using the registered package name. Its factory excludes selected branches. A maintainer-configurable tag filter for a public package remains unverified. [Composer VCS repository](https://github.com/composer/composer/blob/main/src/Composer/Repository/VcsRepository.php) · [Packagist VCS factory](https://github.com/composer/packagist/blob/main/src/Package/VcsRepositoryFactory.php) · [Packagist updater](https://github.com/composer/packagist/blob/main/src/Package/Updater.php)

OpenSpout lists releases from v3.4.0 under its fork identity, and the OpenSearch PHP client lists releases from 1.0.0 under its own vendor. Both source links point to the maintained project. Wave's mixed-tag indexing behavior remains a separate verification gate. [OpenSpout](https://packagist.org/packages/openspout/openspout) · [OpenSearch PHP client](https://packagist.org/packages/opensearch-project/opensearch-php)

| Approach | Effect |
| --- | --- |
| Tag exclusion on canonical fork | Minimal topology if supported. An exclusion would have to apply before the first index and to future crawls. Public support remains unconfirmed. |
| Canonical fork plus distribution repository | Preserves original tags where they are and preserves exact release commit identity and ancestry. Adds one repository and explicit ref synchronization. Source and dist URLs should both reference the distribution repository. |
| Archive tags elsewhere and clean the existing fork | Changes how existing tag URLs resolve and requires removing original refs. Avoided here. |

## After approval

1. Create an empty distribution repository. Protect `main` after the first approved synchronization if the hosting service requires the branch to exist first. The canonical fork remains the development and issue repository. Disable tag mirroring and automated publishing.
2. Review security readiness, test results, and exact release manifest. Approve a specific commit on canonical `main` and create the approved annotated tag there.
3. Use `WAVE_RELEASE_VERSION=0.11.0 bash tools/release/sync-distribution.sh CANONICAL_URL DISTRIBUTION_URL APPROVED_SHA` for a dry run. The helper verifies the canonical head and matching tag, refuses unexpected tag formats on the destination, and pushes specific refs only. Perform the same invocation with `WAVE_PUBLISH_APPROVED=yes` after explicit approval. Confirm destination `main` and the tag both resolve to the approved commit. Compare upstream tag refs with the recorded list.
4. Validate the actual archive manifest, publish from the distribution URL only after approval, and check the Packagist package page plus P2 metadata before any announcement. Verify only maintained stable versions are offered, the source and dist commit references match, and a clean registry install resolves 0.11.0. Record the immutable source and dist references. See [Packagist publication guidance](https://packagist.org/about#how-to-submit-packages).

## Packagist support request draft

We maintain a Laravel package fork whose historical Git tags have the original vendor name in composer.json. Composer VCS discovery lists those tags under the fork's new identity. Does public Packagist support excluding an explicit set of tags at initial submission and on subsequent crawls? If it does, can that configuration be validated before the first public index? We are considering a separate distribution repository with the complete ancestry of the approved commit and only maintained tags. Please confirm whether that is the recommended setup and whether its source and dist references should both use the distribution URL.
