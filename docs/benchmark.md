# SSE benchmark

Use a disposable Laravel application configured with the Wave Redis broadcaster and a server with sufficient request workers. Run the benchmark and the publisher on one host for comparable wall-clock latency.

~~~sh
BROADCAST_CONNECTION=redis node tools/benchmark/sse.mjs /path/to/laravel http://127.0.0.1:8000/wave 1 50
~~~

The last arguments are the number of clients and events. The publisher sends a public test event with a run ID, sequence and timestamp. The script measures delivered events, throughput, P50/P95/P99 latency, load-generator CPU and peak RSS, and a reconnect that should replay three events. Set `WAVE_BENCH_PHP` to select PHP and `WAVE_BENCH_REDIS_DLL` when PhpRedis is an external DLL on Windows. Measure web worker and Redis CPU and memory separately to evaluate hosting capacity.

## Recorded local smoke run

Windows 11 on an Intel Core i5-10310U (4 cores, 8 logical processors), PHP 8.5.12 built-in single-worker server, Laravel 12.77.0, PhpRedis 6.3.0, Redis 8.12.2, Node 26.13.1 and loopback HTTP. One stream received all 50 events at 31.0 events/s. Latency was 2 ms P50, 7 ms P95 and 36 ms P99. Reconnect took 937 ms and replayed all three events. The load generator used 265 ms CPU and peaked at 60,784 KiB RSS.

The throughput includes publisher startup and pacing. This run measures one local scenario. Multi-client capacity and web server and Redis resource use remain unmeasured.

## Unfixed Docker baseline

The runner had four AMD EPYC 9V45 vCPUs and 15,983 MiB RAM. The fixture ran Nginx 1.28.3, PHP-FPM 8.4.28 with 110 static workers, Laravel 13.47.0, PhpRedis 6.3.0, and Redis 7.4.12. Nginx FastCGI buffering was disabled. The proxy read timeout was 90 seconds and PHP-FPM's request termination limit was 180 seconds. Only loopback host ports were exposed.

| Clients | Received / expected | Deliveries/s | P50/P95/P99 (ms) | Reconnect (ms) | Subscriptions still open after cleanup window |
| --- | --- | --- | --- | --- | --- |
| 1 | 50 / 50 | 115.0 | 1 / 1 / 5 | 19.4 | 3 |
| 10 | 500 / 500 | 1,131.5 | 2 / 3 / 5 | 15.0 | 12 |
| 50 | 2,500 / 2,500 | 5,627.6 | 3 / 6 / 11 | 17.9 | 52 |
| 100 | 5,000 / 5,000 | 9,887.2 | 12 / 24 / 31 | 22.8 | 102 |
| 250 / 500 / 1,000 | Not tested | — | — | — | — |

The four standard trials had zero observed loss or duplication and replayed 3 of 3 reconnect events. The cleanup column includes the HTTP probe and reconnect connections where present. Recycling the PHP container isolated successive trials after cleanup failed. The 10-client sustained trial ran for about 32 seconds and received 4,000 of 4,000 deliveries. In the first restart trial, a fresh 10-client group received 500 of 500 deliveries after Redis restarted. The fixture also includes an active-stream restart probe.

The capture includes generator CPU and peak RSS, sampled container CPU and memory, Redis memory counters, subscription counts, and the full runner environment. [Baseline run and artifacts](https://github.com/malekkadri/laravel-wave/actions/runs/49787396709)

## Post-fix Docker qualification

At 1,000 concurrent connections, the loopback fixture received all 50,000 deliveries. It used a static pool of 1,020 PHP-FPM workers on a four-vCPU runner, sampled approximately 2 GiB of FPM memory and measured 1,044 ms P95 latency. After closing the clients, Redis returned to its original subscriber baseline in three seconds. The results apply to the recorded runner, worker pool, proxy, Redis and traffic pattern. [Passing qualification run and measurements](https://github.com/malekkadri/laravel-wave/actions/runs/49794434963)

To reproduce, create a disposable Laravel 13 checkout with `bash tools/qualification/install.sh 13 /absolute/path/to/wave-app`. From the repository root, set `WAVE_APP` to that path and run `bash tools/qualification/load.sh` with Docker Compose and Node 24 or later. Use `WAVE_CLIENT_COUNTS` to select client counts. Increase `WAVE_FPM_WORKERS` with enough headroom for health checks and ordinary traffic and validate file, process, Redis-client and memory limits before running a larger scenario.

## Endurance measurement

The endurance fixture uses a fixed pool of 56 workers with `pm.max_requests=0`. It holds 40 simultaneous streams, publishes two Laravel broadcasts about every 1.5 seconds, and repeats roughly 90-second sessions with replay and full disconnect checks between sessions. After a 15-minute warm-up and two-hour sustained phase, it restarts only the isolated Redis container with an active stream and verifies recovery. The PHP-FPM process and pool stay up throughout.

For the 1,000-client qualification, the fixture opens connections in groups of 100 and waits for all Redis subscriptions before starting timed delivery. That tier measures fan-out over established connections. Reconnect is timed separately.

Use manual workflow dispatch or apply the `qualification:endurance` label to an approved PR when ready to benchmark its exact head. The workflow records the tested SHA in the artifact. Run the local fixture on a Linux Docker host. The sampler uses that host's PHP container process IDs and uses passwordless sudo, where available, to read per-process PSS.

~~~sh
app=/absolute/path/to/disposable-wave-app
bash tools/qualification/install.sh 13 "$app"
WAVE_APP="$app" WAVE_FPM_WORKERS=56 WAVE_LIFECYCLE_TESTS=no WAVE_ENDURANCE=yes \
    bash tools/qualification/load.sh
python tools/qualification/plot-endurance.py build/qualification --output build/endurance-report
~~~

For the memory comparison, match samples with the same number of active FPM workers and Redis subscribers. Compare the first and last 10 minutes after warm-up and the trend across the steady window. Process PSS apportions shared pages, while the sum of process RSS counts shared pages in multiple workers. Look for retained memory in persistent worker identities and for changes in total container memory. Require zero event loss or duplicates, recovery of the original subscriber baseline after each cycle, successful replay, and at least 60 minutes of comparable samples before judging the trend. Investigate growth in both aggregate PSS and container memory above 5% or 16 MiB, whichever is greater, over the two-hour steady window. This tolerance allows ordinary allocator and filesystem-cache variation in a static pool.
