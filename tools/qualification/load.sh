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
    printf 'FPM worker budget: %s\\n' "${WAVE_FPM_WORKERS:-110}"
    docker version
    docker compose version
} > "$out/environment.txt"

export COMPOSE_FILE=tools/qualification/compose.yml
docker compose up -d --build --wait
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

wait_for_connection() {
    local frame rc=0
    frame=$(curl -fsSN --max-time 3 http://127.0.0.1:8123/wave 2>/dev/null) || rc=$?
    [[ $rc -eq 28 ]] && grep -q 'event: general.connected' <<< "$frame"
}
until wait_for_connection; do
    attempts=$((${attempts:-0}+1))
    if [[ $attempts -ge 8 ]]; then
        echo 'Nginx did not flush an initial SSE frame through FastCGI.'
        exit 1
    fi
    sleep 1
done
php "$WAVE_APP/artisan" sse:ping

cleanup_failed=0

run() {
    local clients=$1 label=$2
    echo "Benchmark: $label"
    if ! node tools/benchmark/sse.mjs "$WAVE_APP" http://127.0.0.1:8123/wave "$clients" 50 | tee "$out/$label.json"; then
        cleanup_failed=1
    fi
    local connected
    for ((attempt=0; attempt<12; attempt++)); do
        php "$WAVE_APP/artisan" sse:ping >/dev/null
        connected=$(docker compose exec -T redis redis-cli --raw CLIENT LIST TYPE PUBSUB | sed '/^$/d' | wc -l)
        echo "$label: $connected active Redis subscriptions after disconnect" >> "$out/cleanup.txt"
        if [[ $connected -eq 0 ]]; then return; fi
        sleep 1
    done
    cleanup_failed=1
    # Isolate subsequent measurements after a failed cleanup check.
    docker compose restart -t 2 php
    for ((attempt=0; attempt<8; attempt++)); do
        if wait_for_connection; then return; fi
        sleep 1
    done
    return 1
}

for clients in ${WAVE_CLIENT_COUNTS:-1 10 50 100}; do
    run "$clients" "clients-$clients"
done
WAVE_BENCH_ROUNDS=8 WAVE_BENCH_PAUSE_MS=4000 run 10 sustained-10

curl -fsSN --max-time 20 http://127.0.0.1:8123/wave > "$out/redis-restart-stream.sse" 2> "$out/redis-restart-curl.log" &
restart_stream=$!
for ((attempt=0; attempt<30; attempt++)); do
    if grep -q 'event: general.connected' "$out/redis-restart-stream.sse"; then break; fi
    sleep 0.2
done
grep -q 'event: general.connected' "$out/redis-restart-stream.sse"
docker compose restart redis
restart_exit=0
wait "$restart_stream" || restart_exit=$?
echo "Active stream curl exit status after Redis restart: $restart_exit" > "$out/redis-restart.txt"
if [[ $restart_exit -eq 28 ]]; then cleanup_failed=1; fi
until docker compose exec -T redis redis-cli ping | grep -qx PONG; do sleep 1; done
run 10 after-redis-restart

exit "$cleanup_failed"
