# Release preparation

Proposed first release **0.11.0**. It follows upstream `0.10.1` with Laravel 13 support and an explicit compatibility break for Laravel 10 and 11. A minor bump communicates this change on the existing 0.x line. Re-evaluate the proposed version if hardening requires clients to change. Historical upstream tags remain intact.

**Status: NOT READY.** Complete coordinated disclosure and qualify the exact candidate commit before seeking publication approval.

## Draft release notes

- Adds Laravel 13 package and test tooling support, based on Balazs Sebesteny’s contribution [#91](https://github.com/qruto/laravel-wave/pull/91).
- Defers opening Redis connections during application boot and controller resolution [#89](https://github.com/qruto/laravel-wave/issues/89).
- Adds an optional route domain, contributed by hello-liang-shan [#85](https://github.com/qruto/laravel-wave/pull/85).
- Uses platform-independent SSE framing and fixes connection-triggered ping timing.
- Installs the existing upstream JavaScript connector with a compatible Echo peer.
- Releases dedicated Redis subscribers on SSE disconnect and bounds idle Redis reads.

The [recorded loopback qualification](https://github.com/malekkadri/laravel-wave/actions/runs/49794434963) delivered 50,000 of 50,000 events at 1,000 connected clients with a 1,020-worker PHP-FPM pool. Sampled FPM memory was approximately 2 GiB and P95 latency was 1,044 ms. These are measurements for that fixture. See the [benchmark and environment](benchmark.md).

## Release gate

- Review the [compatibility results](compatibility.md), all applicable CI jobs, full audit and security release blockers.
- Verify a fresh Laravel install, migration from `qruto/laravel-wave`, and rollback with a local or Git repository.
- Validate archive contents, run the integration examples with Redis and inspect measured coverage gaps.
- Confirm the [changelog](../CHANGELOG.md), [migration and rollback guide](migration.md) and [known limitations](deployment.md).
- Obtain explicit maintainer approval for any tag, release or submission.

## Approval checkpoints

| Checkpoint | Action |
| --- | --- |
| A | Approve the confidential channel request to the original maintainer. Agree on private handling, disclosure timing and the changes cleared for publication. |
| B | Qualify the exact candidate, record its SHA and approve merging draft PR #1. If the merge creates a new SHA, qualify that commit before tagging. |
| C | Approve creation of the empty distribution repository and synchronization. Approve copying the recorded historical tag refs to the canonical repository. |
| D | Approve the canonical annotated release tag and Packagist submission. Synchronize the tag after it exists canonically and verify distribution refs and archives before submission. |
| E | Verify indexing, exact installed commit, and source and dist agreement in clean Laravel 12 and 13 consumers. |
| F | Approve the GitHub release, upstream announcement and selected contribution issues after registry verification. |

Use **NOT READY** until the technical qualification and disclosure conditions are satisfied. Use **READY FOR PUBLICATION APPROVAL** once those conditions are satisfied and approval for publication is pending. Use **PUBLISHED AND VERIFIED** only after Packagist indexing and both clean registry installs pass.

## Publication commands

Run these from a clean checkout after the relevant approval. `REVIEWED_HEAD` is the qualified PR head before merge. `APPROVED_SHA` is the separately verified release commit on canonical `main`.

~~~sh
set -euo pipefail
canonical=https://github.com/malekkadri/laravel-wave.git
distribution=https://github.com/malekkadri/laravel-wave-dist.git
upstream=https://github.com/qruto/laravel-wave.git
version=0.11.0

# B
gh pr ready 1 --repo malekkadri/laravel-wave
gh pr merge 1 --repo malekkadri/laravel-wave --merge --match-head-commit "$REVIEWED_HEAD"
git fetch --no-tags "$canonical" refs/heads/main
git rev-parse FETCH_HEAD
# Qualify and approve this SHA before the later commands.

# C
gh repo create malekkadri/laravel-wave-dist --public \
    --description 'Release distribution for malekkadri/laravel-wave'
bash tools/release/restore-upstream-tags.sh "$upstream" "$canonical"
WAVE_PUBLISH_APPROVED=yes bash tools/release/restore-upstream-tags.sh "$upstream" "$canonical"
diff -u tools/release/upstream-tags.tsv <(git ls-remote --refs "$canonical" 'refs/tags/*')

# D
test -z "$(git ls-remote --refs "$canonical" "refs/tags/$version")"
test -z "$(git ls-remote --refs "$upstream" "refs/tags/$version")"
git tag -a "$version" "$APPROVED_SHA" -m "Laravel Wave $version"
git -c push.followTags=false push "$canonical" "refs/tags/$version:refs/tags/$version"
WAVE_RELEASE_VERSION=$version bash tools/release/sync-distribution.sh "$canonical" "$distribution" "$APPROVED_SHA"
WAVE_RELEASE_VERSION=$version WAVE_PUBLISH_APPROVED=yes \
    bash tools/release/sync-distribution.sh "$canonical" "$distribution" "$APPROVED_SHA"
git ls-remote "$distribution" refs/heads/main "refs/tags/$version" "refs/tags/$version^{}"

verification=$(mktemp -d)
curl -fsSL "https://api.github.com/repos/malekkadri/laravel-wave-dist/zipball/$APPROVED_SHA" \
    -o "$verification/github-source.zip"
unzip -p "$verification/github-source.zip" '*/composer.json' |
    jq -e '.name == "malekkadri/laravel-wave" and .license == "MIT"'
~~~

At checkpoint D, verify the Packagist name and vendor access. Submit the distribution repository HTTPS URL at [Packagist submission](https://packagist.org/packages/submit).

~~~sh
# E
package=malekkadri/laravel-wave
metadata="$verification/packagist.json"
curl -fsSL "https://repo.packagist.org/p2/$package.json" -o "$metadata"
jq -e --arg package "$package" --arg version "$version" --arg sha "$APPROVED_SHA" '
    .packages[$package] as $releases
    | ($releases | length == 1) and
      ($releases[0] | .version == $version and .source.reference == $sha and .dist.reference == $sha
        and (.source.url | contains("github.com/malekkadri/laravel-wave-dist"))
        and (.dist.url | contains("api.github.com/repos/malekkadri/laravel-wave-dist/")))
' "$metadata"
dist_url=$(jq -r --arg package "$package" '.packages[$package][0].dist.url' "$metadata")
curl -fsSL "$dist_url" -o "$verification/packagist-dist.zip"
cmp <(unzip -p "$verification/github-source.zip" '*/composer.json') \
    <(unzip -p "$verification/packagist-dist.zip" '*/composer.json')

for laravel in 12 13; do
    composer create-project "laravel/laravel:$laravel.*" "$verification/laravel-$laravel" \
        --no-interaction --no-progress
    composer --working-dir="$verification/laravel-$laravel" require "$package:$version" \
        --prefer-dist --no-interaction --no-progress
    jq -e --arg package "$package" --arg sha "$APPROVED_SHA" '
        .packages | any(.name == $package and .source.reference == $sha and .dist.reference == $sha)
    ' "$verification/laravel-$laravel/composer.lock"
done
~~~

At checkpoint F, publish the approved release notes and [upstream announcement](upstream-announcement.md) after E. The PHP package uses the upstream JavaScript connector.

~~~sh
gh release create "$version" --repo malekkadri/laravel-wave --verify-tag \
    --title "Laravel Wave $version" --notes-file "$APPROVED_NOTES_FILE"
gh issue create --repo malekkadri/laravel-wave --title "$APPROVED_ISSUE_TITLE" \
    --body-file "$APPROVED_ISSUE_FILE"
~~~


For local coverage, run `composer test-coverage` with Xdebug coverage enabled. The HTML output is in `build/coverage` and the Clover report is at `build/logs/clover.xml`.
