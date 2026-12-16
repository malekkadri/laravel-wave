import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { createRequire } from 'node:module';
import { test } from 'node:test';
import { build } from 'esbuild';

const require = createRequire(import.meta.url);

test('loads the published CommonJS connector', () => {
    assert.equal(typeof require('laravel-wave').WaveConnector, 'function');
});

test('bundles the same Echo bootstrap installed by Artisan', async () => {
    const stub = new URL('../../stubs/echo-js.stub', import.meta.url);
    const result = await build({
        stdin: { contents: await readFile(stub, 'utf8'), resolveDir: import.meta.dirname },
        bundle: true,
        platform: 'browser',
        write: false,
    });
    assert.match(result.outputFiles[0].text, /window\.Echo\s*=/);
});



test('dispatches across channels, leaves a channel and resumes with the last ID', { timeout: 5000 }, async () => {
    const { WaveConnector } = require('laravel-wave');
    const originalWindow = globalThis.window;
    const originalDocument = globalThis.document;
    const reconnect = Promise.withResolvers();
    const requests = [];
    const received = [];
    globalThis.document = { cookie: '', removeEventListener() {} };
    globalThis.window = {
        setTimeout,
        clearTimeout,
        async fetch(url, { headers, signal }) {
            const request = { url, headers: new Headers(headers), signal };
            requests.push(request);
            const options = { headers: { 'Content-Type': 'text/event-stream' } };
            if (requests.length === 1) {
                return new Response(
                    'event: general.connected\nid: 123-0\nretry: 10\ndata: 7.42\n\n'
                    + 'event: dashboard.dashboard.updated\nid: 123-1\ndata: {"status":"ready"}\n\n'
                    + 'event: alerts.dashboard.updated\nid: 123-2\ndata: {"status":"ignored"}\n\n',
                    options,
                );
            }
            reconnect.resolve(request);
            return new Response(new ReadableStream(), options);
        },
    };

    const connector = new WaveConnector({ namespace: '', csrfToken: 'fixture' });
    try {
        connector.channel('dashboard').listen('.dashboard.updated', (event) => received.push(event));
        connector.channel('alerts').listen('.dashboard.updated', (event) => received.push(event));
        connector.leave('alerts');
        const resumed = await reconnect.promise;
        assert.deepEqual(received, [{ status: 'ready' }]);
        assert.equal(requests[0].url, '/wave');
        assert.equal(requests[0].headers.get('X-CSRF-TOKEN'), 'fixture');
        assert.equal(resumed.headers.get('X-Socket-Id'), '7.42');
        assert.equal(resumed.headers.get('Last-Event-ID'), '123-2');
        connector.disconnect();
        assert.equal(resumed.signal.aborted, true);
    } finally {
        connector.disconnect();
        globalThis.window = originalWindow;
        globalThis.document = originalDocument;
    }
});
