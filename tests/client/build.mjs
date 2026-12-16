import { readFile } from 'node:fs/promises';
import { build } from 'esbuild';

await build({
    stdin: {
        contents: await readFile(new URL('../../stubs/echo-js.stub', import.meta.url), 'utf8'),
        resolveDir: import.meta.dirname,
    },
    platform: 'browser',
    bundle: true,
    outfile: '../../build/client/echo.js',
});
