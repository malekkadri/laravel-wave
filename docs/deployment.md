# Deployment and operations

Wave keeps a web request and a Redis subscription open per client. Plan a separate worker budget for long-lived streams where your hosting stack permits it. A single-worker development server can serve a stream while ordinary requests wait. PHP’s CLI worker setting is platform dependent.

## Nginx and PHP-FPM

In the FastCGI location that handles the Wave stream, use your normal Laravel front-controller parameters and socket. Set `fastcgi_buffering off;` and set `fastcgi_read_timeout` above the maximum time between bytes, with room for scheduling delays. For an HTTP upstream, use `proxy_buffering off;` and `proxy_read_timeout` instead. The response sets `X-Accel-Buffering: no`. Check that intermediaries respect it and disable compression for the SSE location if it delays flushing. Align FPM worker limits, upstream idle timeouts and reconnect behavior. Use `curl -N -H "Accept: text/event-stream" URL/wave` to check that frames arrive without batching.

## Containers and multiple replicas

Docker images should install the chosen Redis client, cache config at an appropriate lifecycle point, and keep secrets in runtime configuration. Run a regular web service, a queue worker if broadcasts are queued, and a supervised `sse:ping --interval=30` process if periodic heartbeat is needed. In Kubernetes use readiness/drain behavior suited to long-lived requests. Test a rolling restart and client reconnect before announcing availability.

Replicas serving one application need shared Redis, consistent broadcast prefixes, consistent channel policies and shared session storage or a routing strategy that preserves sessions. Run regular heartbeats when streams should remain open during quiet periods. Wave defaults to a 45-second Redis subscription read deadline, so keep the heartbeat interval below that deadline. A quiet subscription ends and the browser may reconnect. Tune `wave.subscription_idle_timeout` together with the proxy and worker limits. Use one `APP_KEY` across replicas and isolate Redis endpoints and namespaces across applications. Treat Redis as trusted internal infrastructure. Apply network access controls and TLS and authentication appropriate to the Redis deployment.

## Troubleshoot

| Symptom | Check |
| --- | --- |
| No connection frame | Laravel route, worker capacity, Redis availability, proxy buffering and response middleware |
| Public works, private fails | Session or token guard, channel registration, auth endpoint, browser credentials and CSRF configuration |
| 403 on a custom frontend | Origin, session cookie scope, CSRF and per-channel authorization before changing middleware |
| Disconnects at a fixed interval | CDN, proxy and FPM time limits and actual heartbeat timing |
| Gaps after reconnect | Last event ID, resume lifetime, queue lag and client state refresh |
| Presence appears stale | Worker long-lived behavior, abrupt disconnects and cleanup latency |

SSE is a transport for application updates. Make UI state recoverable via an authenticated snapshot. Test connection churn and slow consumers under your deployment's worker and proxy settings. Replay is best effort. An existing stream can retain its request authentication context. Test session invalidation with your auth model and close or recycle streams where your application requires bounded revocation.

| Environment | Status |
| --- | --- |
| PhpRedis against stand-alone Redis | Exercises Redis-backed storage in the PHP suite |
| Nginx/PHP-FPM in Docker | Loopback delivery, replay and subscription cleanup passed through 100 clients with PhpRedis 6.3.0. The qualification workflow retains separate cleanup and capacity checks. |
| Apache and Kubernetes | NOT VERIFIED |
| Octane, RoadRunner, Swoole and FrankenPHP | NOT VERIFIED |
| Valkey, Redis Cluster and managed Redis topology | Pending integration and operational testing |
