import { execFile } from 'node:child_process';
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
const deadline = AbortSignal.timeout(25000);

function open(lastId) {
    const controller = new AbortController();
    const signal = AbortSignal.any([deadline, controller.signal]);
    const ready = Promise.withResolvers();
    const seen = new Set();
    const stream = { ready: ready.promise, seen, controller, id: lastId };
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
                        if (payload.run === run && !seen.has(payload.sequence)) {
                            seen.add(payload.sequence);
                            stream.id = field('id');
                            latencies.push(Date.now() - payload.sentAt);
                        }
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
    const streams = Array.from({ length: clients }, () => open());
    await Promise.all(streams.map((stream) => stream.ready));
    await delay(300);
    const started = performance.now();
    await publish(0, events);
    await waitUntil(() => streams.every((stream) => stream.seen.size === events));
    const deliverySeconds = (performance.now() - started) / 1000;
    const sample = latencies.slice().sort((a, b) => a - b);
    const percentile = (p) => sample[Math.ceil(p * sample.length) - 1];

    const first = streams[0];
    first.controller.abort();
    const reconnectStart = performance.now();
    await publish(events, 3);
    const resumed = open(first.id);
    await resumed.ready;
    const usage = process.cpuUsage(initialUsage);

    console.log(JSON.stringify({
        clients,
        published: events,
        delivered: sample.length,
        publishedPerSecond: events / deliverySeconds,
        deliveredPerSecond: sample.length / deliverySeconds,
        latencyMs: { p50: percentile(0.50), p95: percentile(0.95), p99: percentile(0.99) },
        reconnectMs: performance.now() - reconnectStart,
        replayedDuringReconnect: resumed.seen.size,
        expectedReplay: 3,
        generatorCpuMs: (usage.user + usage.system) / 1000,
        generatorPeakRssKiB: process.resourceUsage().maxRSS,
    }, null, 2));
    if (resumed.seen.size !== 3) process.exitCode = 1;
} finally {
    for (const stream of opened) stream.controller.abort();
    await Promise.all(opened.map((stream) => stream.read));
}
