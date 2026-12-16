# SSE benchmark

Use a disposable Laravel application configured with the Wave Redis broadcaster and a server with sufficient request workers. Run the benchmark and the publisher on one host for comparable wall-clock latency.

~~~sh
BROADCAST_CONNECTION=redis node tools/benchmark/sse.mjs /path/to/laravel http://127.0.0.1:8000/wave 1 50
~~~

The last arguments are the number of clients and events. The publisher sends a public test event with a run ID, sequence and timestamp. The script measures delivered events, throughput, P50/P95/P99 latency, load-generator CPU and peak RSS, and a reconnect that should replay three events. Set `WAVE_BENCH_PHP` to select PHP and `WAVE_BENCH_REDIS_DLL` when PhpRedis is an external DLL on Windows. Measure web worker and Redis CPU and memory separately to evaluate hosting capacity.

## Recorded local smoke run

Windows 11 on an Intel Core i5-10310U (4 cores, 8 logical processors), PHP 8.5.12 built-in single-worker server, Laravel 12.77.0, PhpRedis 6.3.0, Redis 8.12.2, Node 26.13.1 and loopback HTTP. One stream received all 50 events at 31.0 events/s. Latency was 2 ms P50, 7 ms P95 and 36 ms P99. Reconnect took 937 ms and replayed all three events. The load generator used 265 ms CPU and peaked at 60,784 KiB RSS.

The throughput includes publisher startup and pacing. This run measures one local scenario. Multi-client capacity and web server and Redis resource use remain unmeasured.
