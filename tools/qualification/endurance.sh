# Loaded by load.sh after Compose readiness and the initial Redis snapshot.
warmup_seconds=${WAVE_WARMUP_SECONDS:-900}
sustained_seconds=${WAVE_SUSTAINED_SECONDS:-7200}
endurance_clients=${WAVE_ENDURANCE_CLIENTS:-40}
worker_budget=${WAVE_FPM_WORKERS:-110}
phase=warmup
phase_file="$out/endurance-phase.txt"
phase_times="$out/endurance-phases.tsv"
printf 'phase\tstart_unix\tend_unix\n' > "$phase_times"
printf 'epoch\tphase\tpid\tstart_ticks\tcpu_ticks\trss_kib\tpss_kib\tprivate_dirty_kib\n' > "$out/fpm-processes.tsv"
printf 'epoch\tphase\tcontainer_memory_bytes\tcontainer_cpu_usec\tactive\tidle\taccepted\tredis_connections\tredis_subscribers\n' > "$out/endurance-samples.tsv"

for duration in "$warmup_seconds" "$sustained_seconds" "$endurance_clients"; do
    [[ "$duration" =~ ^[1-9][0-9]*$ ]]
done
docker compose exec -T php php-fpm -tt > "$out/fpm-config.txt" 2>&1
grep -Eq 'pm.max_requests = 0$' "$out/fpm-config.txt"
grep -Eq 'pm = static$' "$out/fpm-config.txt"
git rev-parse HEAD > "$out/tested-commit.txt"
printf '%s\n' "$phase" > "$phase_file"

sample_endurance() {
    local now phase_name redis_status fpm_status cgroup_stats php_container pids
    now=$(date +%s)
    phase_name=$(<"$phase_file")
    php_container=$(docker compose ps -q php)
    mapfile -t pids < <(docker top "$php_container" -eo pid,comm | awk '$1 ~ /^[0-9]+$/ && $2 == "php-fpm" {print $1}')
    ((${#pids[@]} >= worker_budget))
    "${process_reader[@]}" bash -s "$now" "$phase_name" "${pids[@]}" >> "$out/fpm-processes.tsv" <<'SH'
epoch=$1
phase=$2
shift 2
for pid do
    process=/proc/$pid
    [[ -r "$process/stat" ]] || continue
    read -r start cpu < <(awk '{print $22, $14 + $15}' "$process/stat")
    rss=$(awk '/^VmRSS:/ {print $2}' "$process/status")
    if [[ -z "$rss" ]]; then continue; fi
    pss=NA
    dirty=NA
    if memory=$(awk '/^Pss:/ {pss=$2} /^Private_Dirty:/ {dirty=$2} END {if (pss != "") print pss, dirty}' "$process/smaps_rollup" 2>/dev/null) && [[ -n "$memory" ]]; then
        read -r pss dirty <<< "$memory"
    fi
    printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$epoch" "$phase" "$pid" "$start" "$cpu" "$rss" "$pss" "$dirty"
done
SH
    cgroup_stats=$(docker compose exec -T php sh -c 'cat /sys/fs/cgroup/memory.current; sed -n "s/^usage_usec //p" /sys/fs/cgroup/cpu.stat' | paste -sd '\t' -)
    fpm_status=$(curl -fsS --max-time 3 'http://127.0.0.1:8123/_wave_fpm?json' | jq -r '[."active processes", ."idle processes", ."accepted conn"] | @tsv')
    redis_status=$(docker compose exec -T redis redis-cli INFO clients | tr -d '\r' | awk -F: '/^connected_clients:/ {total=$2} /^pubsub_clients:/ {pubsub=$2} END {print total "\t" pubsub}')
    printf '%s\t%s\t%s\t%s\t%s\n' "$now" "$phase_name" "$cgroup_stats" "$fpm_status" "$redis_status" >> "$out/endurance-samples.tsv"
}

# Use the runner's Linux PID namespace so FPM's user switch does not hide PSS.
# Target only PIDs listed for the isolated PHP container.
process_reader=()
if sudo -n true 2>/dev/null; then
    process_reader=(sudo -n)
fi
sample_endurance
if [[ ${WAVE_REQUIRE_PSS:-no} == yes ]]; then
    awk -F '\t' -v workers="$worker_budget" '
        NR > 1 && $7 ~ /^[0-9]+$/ {measured++}
        END {exit measured < workers}
    ' "$out/fpm-processes.tsv"
fi

(
    while [[ $(<"$phase_file") != done ]]; do
        sleep 30
        sample_endurance
    done
) > "$out/endurance-sampler.log" 2>&1 &
endurance_sampler=$!

finish_endurance() {
    printf 'done\n' > "$phase_file"
    kill "$endurance_sampler" 2>/dev/null || true
    wait "$endurance_sampler" 2>/dev/null || true
    cleanup
}
trap finish_endurance EXIT

endurance_phase() {
    local label=$1 seconds=$2 start cycle=0
    printf '%s\n' "$label" > "$phase_file"
    start=$(date +%s)
    while (($(date +%s) - start < seconds)); do
        cycle=$((cycle + 1))
        echo "$label cycle $cycle"
        # Two Laravel broadcasts every 1.5 seconds for about 90 seconds, then full reconnect churn.
        WAVE_BENCH_EVENTS=2 WAVE_BENCH_ROUNDS=60 WAVE_BENCH_PAUSE_MS=1500 run "$endurance_clients" "$label-$cycle"
    done
    printf '%s\t%s\t%s\n' "$label" "$start" "$(date +%s)" >> "$phase_times"
}

endurance_phase warmup "$warmup_seconds"
endurance_phase sustained "$sustained_seconds"

printf 'recovery\n' > "$phase_file"
recovery_start=$(date +%s)
baseline=$(subscriber_ids)
curl -fsSN --max-time 45 http://127.0.0.1:8123/wave > "$out/endurance-interruption.sse" 2> "$out/endurance-interruption.log" &
interrupted=$!
await_frame "$out/endurance-interruption.sse"
snapshot 'endurance before Redis restart'
docker compose restart redis
interruption_exit=0
wait "$interrupted" || interruption_exit=$?
[[ $interruption_exit -ne 28 ]]
timeout 20 bash -c 'until docker compose exec -T redis redis-cli ping | grep -qx PONG; do sleep 1; done'
assert_baseline "$baseline" 'endurance Redis restart' 15 yes
run "$endurance_clients" endurance-recovery
printf 'recovery\t%s\t%s\n' "$recovery_start" "$(date +%s)" >> "$phase_times"
