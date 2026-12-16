import { execFile } from 'node:child_process';
import { access, writeFile } from 'node:fs/promises';
import { setTimeout as delay } from 'node:timers/promises';
import { fileURLToPath } from 'node:url';
import { promisify } from 'node:util';
import { performance } from 'node:perf_hooks';

const [, , app, endpoint, clientsArg = '1', eventsArg = '50'] = process.argv;
const clients = Number(clientsArg);
const events = Number(eventsArg);
const url = new URL(endpoint);
if (!['localhost', '127.0.0.1', '[::1]'].includes(url.hostname)
    || !Number.isSafeInteger(clients) || clients < 1
    || !Number.isSafeInteger(events) || events < 1) {
    throw new Error('Use an isolated Laravel app, a loopback Wave URL, and positive client and event counts.');
}

const php = process.env.WAVE_BENCH_PHP || 'php';
const args = process.env.WAVE_BENCH_REDIS_DLL
    ? ['-d', 'extension=' + process.env.WAVE_BENCH_REDIS_DLL] : [];
const publisher = fileURLToPath(new URL('./publish.php', import.meta.url));
const run = crypto.randomUUID();
const publish = (first, count) => promisify(execFile)(php, [...args, publisher, app, run, first, count], { timeout: 15000 });
const opened = [];
const latencies = [];
const initialUsage = process.cpuUsage();
const rounds = Number(process.env.WAVE_BENCH_ROUNDS ?? 1);
const pauseMs = Number(process.env.WAVE_BENCH_PAUSE_MS ?? 0);
const startupMs = Number(process.env.WAVE_BENCH_STARTUP_MS ?? 25000);
const connectBatch = Number(process.env.WAVE_BENCH_CONNECT_BATCH ?? clients);
if (!Number.isSafeInteger(rounds) || rounds < 1 || !Number.isSafeInteger(pauseMs) || pauseMs < 0
    || !Number.isSafeInteger(startupMs) || startupMs < 1
    || !Number.isSafeInteger(connectBatch) || connectBatch < 1) {
    throw new Error('Rounds, startup milliseconds and connection batch must be positive. Pause milliseconds must be non-negative.');
}
const deadline = AbortSignal.timeout(startupMs + rounds * (pauseMs + 2000));

function open(lastId) {
    const controller = new AbortController();
    const signal = AbortSignal.any([deadline, controller.signal]);
    const ready = Promise.withResolvers();
    const seen = new Set();
    const stream = { ready: ready.promise, seen, duplicates: 0, controller, id: lastId };
    opened.push(stream);

    stream.read = (async () => {
        const response = await fetch(url, {
            headers: lastId ? { 'Last-Event-ID': lastId } : {},
            signal,
        });
        if (!response.ok || !response.headers.get('content-type')?.startsWith('text/event-stream')) {
            throw new Error('Expected an SSE response, received HTTP ' + response.status);
        }
        let pending = '';
        for await (const chunk of response.body.pipeThrough(new TextDecoderStream())) {
            pending += chunk;
            for (let end; (end = pending.indexOf('\n\n')) !== -1;) {
                const lines = pending.slice(0, end).split('\n');
                pending = pending.slice(end + 2);
                const field = (name) => lines.find((line) => line.startsWith(name + ': '))?.slice(name.length + 2);
                switch (field('event')) {
                    case 'general.connected':
                        stream.id = field('id');
                        ready.resolve();
                        break;
                    case 'wave-benchmark.sample': {
                        const payload = JSON.parse(field('data'));
                        if (payload.run !== run) break;
                        if (seen.has(payload.sequence)) {
                            stream.duplicates++;
                            break;
                        }
                        seen.add(payload.sequence);
                        stream.id = field('id');
                        latencies.push(Date.now() - payload.sentAt);
                        break;
                    }
                }
            }
        }
        if (!signal.aborted) throw new Error('The stream closed before the workload finished.');
    })().catch((error) => {
        if (!controller.signal.aborted) {
            stream.error = error;
            ready.reject(error);
        }
    });
    return stream;
}

async function waitUntil(condition) {
    while (!condition()) {
        const failed = opened.find((stream) => stream.error);
        if (failed) throw failed.error;
        await delay(10, undefined, { signal: deadline });
    }
}

try {
    const streams = [];
    while (streams.length < clients) {
        const batch = Array.from({ length: Math.min(connectBatch, clients - streams.length) }, () => open());
        await Promise.all(batch.map((stream) => stream.ready));
        streams.push(...batch);
    }
    const probe = process.env.WAVE_BENCH_PROBE_FILE;
    if (probe) {
        await writeFile(probe, '');
        let pending = true;
        while (pending) {
            await delay(100, undefined, { signal: deadline });
            pending = await access(probe).then(() => true, (error) => {
                if (error.code === 'ENOENT') return false;
                throw error;
            });
        }
    } else {
        await delay(300);
    }
    const started = performance.now();
    for (let round = 0; round < rounds; round++) {
        await publish(round * events, events);
        if (round < rounds - 1) await delay(pauseMs, undefined, { signal: deadline });
    }
    const published = events * rounds;
    try {
        await waitUntil(() => streams.every((stream) => stream.seen.size === published));
    } catch (error) {
        console.log(JSON.stringify({ clients, connected: streams.filter((stream) => stream.id).length,
            published, delivered: latencies.length, lost: clients * published - latencies.length,
            duplicates: streams.reduce((total, stream) => total + stream.duplicates, 0),
            error: String(error) }, null, 2));
        throw error;
    }
    const deliverySeconds = (performance.now() - started) / 1000;
    const sample = latencies.slice().sort((a, b) => a - b);
    const percentile = (p) => sample[Math.ceil(p * sample.length) - 1];

    const first = streams[0];
    first.controller.abort();
    await publish(published, 3);
    const reconnectStart = performance.now();
    const resumed = open(first.id);
    await resumed.ready;
    const usage = process.cpuUsage(initialUsage);

    console.log(JSON.stringify({
        clients,
        connected: streams.length,
        published,
        lost: streams.length * published - sample.length,
        duplicates: streams.reduce((total, stream) => total + stream.duplicates, 0),
        delivered: sample.length,
        publishedPerSecond: published / deliverySeconds,
        deliveredPerSecond: sample.length / deliverySeconds,
        latencyMs: { p50: percentile(0.50), p95: percentile(0.95), p99: percentile(0.99) },
        reconnectMs: performance.now() - reconnectStart,
        replayedDuringReconnect: resumed.seen.size,
        expectedReplay: 3,
        generatorCpuMs: (usage.user + usage.system) / 1000,
        generatorPeakRssKiB: process.resourceUsage().maxRSS,
    }, null, 2));
    if (resumed.seen.size !== 3 || streams.some((stream) => stream.duplicates > 0)) process.exitCode = 1;
} finally {
    for (const stream of opened) stream.controller.abort();
    await Promise.all(opened.map((stream) => stream.read));
}
