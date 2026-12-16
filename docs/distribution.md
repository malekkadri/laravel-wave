
# Distribution repository decision

The canonical development repository is [malekkadri/laravel-wave](https://github.com/malekkadri/laravel-wave). It retains the upstream commit history and hosts documentation, issues and contributions. The planned Packagist source is `malekkadri/laravel-wave-dist`. It will expose only the approved release branch and maintained release tags, with the same commit ancestry and original authorship. The 14 historical tag objects are recorded in [the ref manifest](../tools/release/upstream-tags.tsv). The local checkout and upstream contain them. Restoring those exact refs to the canonical GitHub fork is part of the approval checklist.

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

1. Run the historical ref helper in dry-run mode. After approval, use its explicit 14-ref push to restore the canonical archive. Compare tag object IDs against the recorded manifest.
2. Create an empty distribution repository. Disable tag mirroring and automated publication. Protect `main` after the first approved synchronization if the hosting service requires the branch to exist before protection.
3. Review security readiness, test results, and exact release manifest. Approve a specific commit on canonical `main` and create the approved annotated tag there.
4. Dry-run the sync helper. It requires the exact canonical head, an annotated release tag on that commit, valid package metadata and matching existing distribution tags. It refuses extra distribution branches and historical tags. After approval, run the same explicit atomic ref push. Confirm destination `main` and the peeled tag both resolve to the approved commit.
5. Verify the downloadable archive and source tree. After submission approval, check the Packagist package page and Composer P2 metadata before any announcement. Confirm that the intended stable versions are listed, that source and dist both reference the approved commit, and that clean Laravel 12 and 13 installs resolve 0.11.0. [Packagist publication guidance](https://packagist.org/about#how-to-submit-packages)

[Exact approval and publication commands](release.md#publication-commands)

## Packagist support request draft

**Subject** Pre-submission confirmation for maintained tags in a Laravel Wave fork

We plan to register `malekkadri/laravel-wave` on public Packagist. The canonical development repository will retain 14 upstream tags whose manifests use the original vendor name. Our isolated Composer reproduction discovered old versions under the fork identity when both tag sets were visible.

We plan to submit `https://github.com/malekkadri/laravel-wave-dist`, an empty repository we will populate with the unchanged approved commit and ancestry, one branch named `main`, and only approved maintained tags. For the first release, the only stable tag will be `0.11.0`. Can you confirm that public Packagist will discover tags from that repository and that the P2 source and dist references should both identify its exact release commit? Does public Packagist support a pre-submission tag exclusion and a way to confirm the filtered set before the first crawl?

We have not submitted the package. We can share a small local reproduction if useful.
