#!/usr/bin/env bash
set -euo pipefail
export COMPOSE_FILE=tools/qualification/compose.yml
out=build/qualification
mkdir -p "$out"
docker compose up -d --build --wait
snapshot() {
    printf '\n%s\n' "$1"
    docker compose exec -T redis redis-cli INFO clients | grep -E '^(connected_clients|pubsub_clients):'
    docker compose exec -T redis redis-cli CLIENT LIST TYPE PUBSUB
    docker compose exec -T redis redis-cli PUBSUB NUMPAT
    docker compose top php
}
snapshot baseline > "$out/lifecycle-baseline.txt"
docker compose exec -T redis timeout 12 redis-cli MONITOR > "$out/redis-monitor.txt" &
monitor=$!
curl -fsSN --max-time 4 http://127.0.0.1:8123/wave > "$out/lifecycle-baseline.sse" &
stream=$!
for ((i=0; i<30; i++)); do
    if grep -q 'event: general.connected' "$out/lifecycle-baseline.sse"; then break; fi
    sleep 0.1
done
grep -q 'event: general.connected' "$out/lifecycle-baseline.sse"
snapshot active >> "$out/lifecycle-baseline.txt"
wait "$stream" || test "$?" -eq 28
snapshot immediately-after >> "$out/lifecycle-baseline.txt"
docker compose exec -T php php artisan sse:ping
sleep 1
snapshot after-ping >> "$out/lifecycle-baseline.txt"
docker compose exec -T php php artisan sse:ping
sleep 1
snapshot after-second-ping >> "$out/lifecycle-baseline.txt"
wait "$monitor" || test "$?" -eq 124
docker compose logs --tail 40 > "$out/services.log" 2>&1
