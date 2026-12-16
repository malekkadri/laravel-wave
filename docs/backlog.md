# Proposed contribution issues

These issues are prepared locally for review.

| Proposal | Context and files | Difficulty | Acceptance and test |
| --- | --- | --- | --- |
| Replay handoff after Redis subscription | `src/Sse/ServerSentEventStream.php` and `src/RedisSubscriber.php` | Advanced | An event published during reconnect is delivered once under controlled interleaving. Add an integration test. |
| Per-channel broadcast cursors | `src/BroadcastManagerExtended.php` and `src/Sse/EventFactory.php` | Advanced | Reconnect after receiving one part of a multi-channel broadcast and receive the remaining authorized events. Test live and replay paths. |
| Bound replay work | `src/Storage/BroadcastEventHistoryRedisStream.php` | Advanced | Page large history replays within a documented policy. Test FIFO ordering and the bound across reconnect. |
| Measure server-side retention | `src/Storage/BroadcastEventHistoryRedisStream.php` | Intermediate | Compare retention with server-side trimming and retain the floor or document a version change. Add a real Redis retention test. |
| Verify standalone Predis | `src/RedisSubscriber.php` and `tests/InteractsWithRedis.php` | Intermediate | Compare stream history, Lua membership and subscription behavior with PhpRedis on a disposable Redis instance. |
| Verify Valkey | `.github/workflows/tests.yml` and `tests/InteractsWithRedis.php` | Intermediate | Run a separate Valkey integration job with documented version and Redis protocol commands exercised. |
| Verify graceful cleanup | `src/RedisSubscriber.php` and `src/Listeners/RemoveStoredConnectionListener.php` | Advanced | A closed request frees a subscription and removes the expected socket under real HTTP. Test clean close and worker shutdown. |
| Recover stale presence membership | `src/Storage/PresenceChannelUsersRedisRepository.php` | Advanced | Define expiration after process death, preserve another active socket, and test concurrent join and cleanup. |
| Measure worker pool sizing | `docs/deployment.md` and `tools/benchmark` | Intermediate | Collect throughput, latency and resource usage with HTTP traffic during SSE load. Include environment and script invocation. |
| Verify Octane execution | `src/Sse/ServerSentEventStream.php` and `src/RedisSubscriber.php` | Advanced | Verify request state resets and subscriptions are freed on a documented worker driver. Add a runtime-specific integration fixture. |
| Qualify browser connector declarations | `tests/client/types.ts` and upstream client | Intermediate | Rebuild the upstream connector against a declared Echo version and run TypeScript, browser/runtime and module-format checks. |
| Exercise Vue and React unmount | `docs/integrations.md` and `tests/client` | Good first issue | Add runnable examples that verify a listener is removed on unmount without interrupting other channels. |
| Automate fresh installs | `docs/migration.md` and `.github/workflows/tests.yml` | Intermediate | Use an archived or path package in a clean Laravel fixture, migrate from 0.10.1, roll back and compare dependency and route state. |
| Verify proxy buffering and idle expiry | `docs/deployment.md` | Intermediate | Add a repeatable Nginx/FPM fixture and verify frame flush, heartbeat and reconnect during a restart. |

Suggested labels for maintainer review: `good first issue`, `help wanted`, `bug`, `enhancement`, `documentation`, `security`, `performance`, `compatibility`, `breaking change`.

## Launch shortlist

| Label | Proposal | First contribution |
| --- | --- | --- |
| good first issue | Exercise Vue and React unmount | Add one runnable component fixture and verify that unmount removes its listener. |
| help wanted | Verify standalone Predis | Run the storage and HTTP replay fixture with documented Predis and Redis versions. |
| performance | Measure server-side retention | Compare current trimming and an equivalent Redis-native strategy under a repeatable history workload. |
| documentation | Document observed worker limits | Reproduce the Docker qualification workload and explain how request capacity and timeout settings affected it. |
| enhancement | Add Valkey qualification | Keep the Redis job and run the same fixture against a separately versioned Valkey service. |
