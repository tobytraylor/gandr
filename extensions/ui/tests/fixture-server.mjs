// Contributor-only browser fixture. It serves the actual package Wasm, CSS,
// bridge, native SSR HTML and state image; it is not a production server.
import assert from 'node:assert/strict';
import {spawn, spawnSync} from 'node:child_process';
import {createServer} from 'node:http';
import {readFileSync, existsSync} from 'node:fs';
import {fileURLToPath} from 'node:url';
import path from 'node:path';

const root = path.resolve(fileURLToPath(new URL('../../..', import.meta.url)));
const port = 5590;
const native = path.join(root, 'build/packages/ui/native');
const stateFile = path.join(root, 'build/packages/ui/state.bin');
assert(existsSync(native) && existsSync(stateFile), 'run extensions/ui/tests/check.py first');
const rendered = spawnSync(native, {cwd: root, encoding: 'utf8'}).stdout.split('\n---UPDATED---\n', 1)[0];
const state = readFileSync(stateFile).toString('base64');
const wasm = readFileSync(path.join(root, 'build/public/ui-primitives.wasm'));
const css = readFileSync(path.join(root, 'build/public/ui-primitives.css'));
const bridge = readFileSync(path.join(root, 'packages/browser/solid-bridge.js'));
const vendor = new Map();
for (const name of ['runtime.js', 'memory.js', 'float.js', 'math.js', 'LICENSE']) {
  const file = path.join(root, 'packages/browser/vendor', name);
  if (existsSync(file)) vendor.set(name, readFileSync(file));
}
const page = `<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Gandr UI fixture</title><link rel="stylesheet" href="/ui-primitives.css"></head><body><div id="solid-view">${rendered}</div><script id="solid-state" type="application/octet-stream" data-wasm="/ui-primitives.wasm">${state}</script><script type="module" src="/solid-bridge.js"></script></body></html>`;
const server = createServer((req, res) => {
  const pathname = new URL(req.url, `http://${req.headers.host}`).pathname;
  const assets = {
    '/ui-primitives': [200, 'text/html; charset=utf-8', page],
    '/ui-primitives.wasm': [200, 'application/wasm', wasm],
    '/ui-primitives.css': [200, 'text/css; charset=utf-8', css],
    '/solid-bridge.js': [200, 'text/javascript; charset=utf-8', bridge],
  };
  if (pathname.startsWith('/vendor/')) assets[pathname] = [200, 'text/javascript; charset=utf-8', vendor.get(pathname.slice('/vendor/'.length))];
  const asset = assets[pathname];
  if (!asset || asset[2] == null) { res.writeHead(404); res.end('not found'); return; }
  res.writeHead(asset[0], {'content-type': asset[1]}); res.end(asset[2]);
});
server.listen(port, '127.0.0.1', async () => {
  const child = spawn('node', ['extensions/ui/tests/browser.mjs'], {
    cwd: root, env: {...process.env, GANDR_UI_URL: `http://127.0.0.1:${port}/ui-primitives`}, stdio: 'inherit'
  });
  child.on('close', code => server.close(() => process.exit(code ?? 1)));
});
