#!/usr/bin/env bash
set -euo pipefail
export APP_ENV=local
export BROADCAST_CONNECTION=redis
export QUEUE_CONNECTION=sync
export REDIS_HOST=127.0.0.1
export REDIS_PORT=6383
export REDIS_PREFIX=wave_qualification_
: "${WAVE_APP:?Set WAVE_APP to an isolated Laravel application}"

out=build/qualification
mkdir -p "$out"
{
    uname -a
    lscpu
    free -m
    ulimit -n
    printf 'FPM worker budget: %s\n' "${WAVE_FPM_WORKERS:-110}"
    docker version
    docker compose version
} > "$out/environment.txt"

export COMPOSE_FILE=tools/qualification/compose.yml
if ((${WAVE_FPM_WORKERS:-110} > 520)); then
    memory_kib=$(awk '/^MemTotal:/ {print $2}' /proc/meminfo)
    if ((memory_kib < 8 * 1024 * 1024)); then
        echo 'The runner has insufficient memory for the 1,000-client fixture.' >&2
        exit 1
    fi
    pid_limit=$(cat /sys/fs/cgroup/pids.max 2>/dev/null || echo max)
    if [[ $pid_limit != max ]] && ((pid_limit < 1200)); then
        echo 'The runner has insufficient PID headroom for the 1,000-client fixture.' >&2
        exit 1
    fi
fi
docker compose up -d --build --wait || { docker compose logs > "$out/services.log" 2>&1; exit 1; }
{
    docker compose exec -T php php -v
    docker compose exec -T php php --ri redis
    docker compose exec -T nginx nginx -v
    docker compose exec -T redis redis-server --version
    docker compose exec -T php php artisan --version
} >> "$out/environment.txt" 2>&1

cleanup() {
    docker compose logs --tail 80 > "$out/services.log" 2>&1 || true
    if [[ -f "$WAVE_APP/storage/logs/laravel.log" ]]; then
        tail -n 70 "$WAVE_APP/storage/logs/laravel.log" > "$out/laravel.log"
    fi
    kill "$sampler" 2>/dev/null || true
    wait "$sampler" 2>/dev/null || true
}
(
    while true; do
        date -u +%FT%TZ
        docker stats --no-stream --format '{{.Name}} {{.CPUPerc}} {{.MemUsage}} {{.PIDs}}' $(docker compose ps -q)
        docker compose exec -T redis redis-cli INFO clients | grep -E '^(connected_clients|pubsub_clients):'
        docker compose exec -T redis redis-cli INFO memory | grep -E '^(used_memory|used_memory_peak|used_memory_rss):'
        sleep 2
    done
) > "$out/resource-samples.txt" 2>&1 &
sampler=$!
trap cleanup EXIT

subscriber_ids() {
    docker compose exec -T redis redis-cli --raw CLIENT LIST TYPE PUBSUB | sed -n 's/^id=\([0-9]*\) .*/\1/p' | sort
}

snapshot() {
    local label=$1
    {
        printf '\n%s %s\n' "$(date -u +%FT%TZ)" "$label"
        docker compose exec -T redis redis-cli INFO clients | grep -E '^(connected_clients|pubsub_clients):'
        docker compose exec -T redis redis-cli --raw CLIENT LIST TYPE PUBSUB
        printf 'distinct_patterns: '
        docker compose exec -T redis redis-cli PUBSUB NUMPAT
        if ! curl -fsS --max-time 2 'http://127.0.0.1:8123/_wave_fpm?json'; then
            docker compose top php
        fi
        printf '\n'
    } >> "$out/lifecycle.txt"
}

assert_baseline() {
    local baseline=$1 label=$2 seconds=$3 heartbeat=$4
    local started=$SECONDS
    while :; do
        if [[ $(subscriber_ids) == "$baseline" ]]; then
            printf '%s: subscriptions returned to baseline in %ss\n' "$label" "$((SECONDS-started))" >> "$out/cleanup.txt"
            snapshot "$label after"
            return
        fi
        if ((SECONDS - started >= seconds)); then
            printf '%s: subscriptions did not return to baseline within %ss\n' "$label" "$seconds" >> "$out/cleanup.txt"
            snapshot "$label outstanding"
            return 1
        fi
        if [[ $heartbeat == yes ]]; then php "$WAVE_APP/artisan" sse:ping >/dev/null; fi
        sleep 1
    done
}

await_frame() {
    local file=$1
    for ((i=0; i<60; i++)); do
        if grep -q 'event: general.connected' "$file"; then return; fi
        sleep 0.2
    done
    return 1
}

# Establish readiness without creating an SSE connection in the baseline.
for ((i=0; i<15; i++)); do
    if curl -fsS --max-time 2 'http://127.0.0.1:8123/up' >/dev/null 2>&1; then break; fi
    sleep 1
done
snapshot baseline

if [[ "${WAVE_LIFECYCLE_TESTS:-yes}" == yes ]]; then
    baseline=$(subscriber_ids)
    curl -fsSN --max-time 60 http://127.0.0.1:8123/wave > "$out/idle.sse" &
    idle=$!
    await_frame "$out/idle.sse"
    snapshot 'idle active'
    kill -KILL "$idle"
    wait "$idle" 2>/dev/null || true
    # No heartbeat is published. The 45-second Redis read deadline is the fallback.
    assert_baseline "$baseline" 'idle abrupt disconnect' 53 no

    baseline=$(subscriber_ids)
    timeout 20 php tools/qualification/subscription-exception.php "$WAVE_APP" &
    failing_subscriber=$!
    for ((i=0; i<30; i++)); do
        if [[ $(subscriber_ids) != "$baseline" ]]; then break; fi
        sleep 0.2
    done
    [[ $(subscriber_ids) != "$baseline" ]]
    snapshot 'callback failure before publication'
    php "$WAVE_APP/artisan" sse:ping >/dev/null
    wait "$failing_subscriber"
    assert_baseline "$baseline" 'callback exception' 5 no
fi

run() {
    local clients=$1 label=$2 baseline expected observed probe i bench
    local attempts=100 startup_ms=25000 connect_batch=$clients
    if ((clients > 500)); then
        attempts=300
        startup_ms=75000
        connect_batch=100
    fi
    baseline=$(subscriber_ids)
    expected=$((clients + $(grep -c . <<< "$baseline" || true)))
    snapshot "$label before"
    probe="$out/$label.ready"
    rm -f -- "$probe"
    WAVE_BENCH_STARTUP_MS=$startup_ms WAVE_BENCH_CONNECT_BATCH=$connect_batch WAVE_BENCH_PROBE_FILE="$probe" \
        node tools/benchmark/sse.mjs "$WAVE_APP" http://127.0.0.1:8123/wave "$clients" "${WAVE_BENCH_EVENTS:-50}" | tee "$out/$label.json" &
    bench=$!
    for ((i=0; i<attempts; i++)); do
        if ! kill -0 "$bench" 2>/dev/null; then
            wait "$bench"
            return 1
        fi
        if [[ -f $probe ]]; then
            observed=$(subscriber_ids | wc -l)
            if ((observed == expected)); then break; fi
        fi
        if ((clients > 500 && i > 0 && i % 40 == 0)); then
            # Keep the first ready streams alive while a cold pool finishes starting.
            php "$WAVE_APP/artisan" sse:ping >/dev/null
        fi
        sleep 0.2
    done
    if ((i == attempts)); then
        snapshot "$label failed readiness"
        wait "$bench" || true
        return 1
    fi
    snapshot "$label all clients subscribed"
    docker stats --no-stream --format '{{.Name}} {{.CPUPerc}} {{.MemUsage}} {{.PIDs}}' $(docker compose ps -q) > "$out/$label-ready-resources.txt"
    rm -- "$probe"
    wait "$bench"
    assert_baseline "$baseline" "$label" 15 yes
}

if [[ ${WAVE_ENDURANCE:-no} == yes ]]; then
    source tools/qualification/endurance.sh
    exit
fi

for clients in ${WAVE_CLIENT_COUNTS:-1 10 50 100}; do
    run "$clients" "clients-$clients"
done
WAVE_BENCH_ROUNDS=8 WAVE_BENCH_PAUSE_MS=4000 run 10 sustained-10

if [[ "${WAVE_LIFECYCLE_TESTS:-yes}" != yes ]]; then exit 0; fi

for cycle in 1 2 3; do
    run 10 "churn-10-$cycle"
done

baseline=$(subscriber_ids)
curl -fsSN --max-time 20 http://127.0.0.1:8123/wave > "$out/redis-restart-stream.sse" 2> "$out/redis-restart-curl.log" &
restart_stream=$!
await_frame "$out/redis-restart-stream.sse"
snapshot 'before Redis restart'
docker compose restart redis
restart_exit=0
wait "$restart_stream" || restart_exit=$?
echo "Active stream curl exit status after Redis restart: $restart_exit" > "$out/redis-restart.txt"
[[ $restart_exit -ne 28 ]]
until docker compose exec -T redis redis-cli ping | grep -qx PONG; do sleep 1; done
# Redis restart replaces connection IDs. Compare the new server's baseline for each new stream.
snapshot 'after Redis restart'
run 10 after-redis-restart

# Pause only the fixture Redis process to simulate a non-responsive peer.
baseline=$(subscriber_ids)
curl -fsSN --max-time 54 http://127.0.0.1:8123/wave > "$out/redis-stall.sse" &
stalled=$!
await_frame "$out/redis-stall.sse"
snapshot 'before Redis stall'
docker compose pause redis
stall_exit=0
wait "$stalled" || stall_exit=$?
docker compose unpause redis
[[ $stall_exit -ne 28 ]]
assert_baseline "$baseline" 'unresponsive Redis' 8 no

# Stop admitting HTTP traffic, let the active stream finish, then stop FPM.
baseline=$(subscriber_ids)
curl -fsSN --max-time 60 http://127.0.0.1:8123/wave > "$out/fpm-graceful-stop.sse" &
draining=$!
await_frame "$out/fpm-graceful-stop.sse"
docker compose exec -T nginx nginx -s quit
wait "$draining"
[[ $(subscriber_ids) == "$baseline" ]]
docker compose kill --signal SIGQUIT php
for ((i=0; i<10; i++)); do
    if [[ -z "$(docker compose ps --status running -q php)" ]]; then break; fi
    sleep 1
done
[[ -z "$(docker compose ps --status running -q php)" ]]
[[ $(docker compose ps -a --format '{{.ExitCode}}' php) == 0 ]]
[[ $(subscriber_ids) == "$baseline" ]]
echo 'Graceful HTTP drain and FPM shutdown returned Redis subscriptions to baseline' >> "$out/cleanup.txt"
