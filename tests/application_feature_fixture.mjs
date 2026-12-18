// Test-only HTTP capabilities. Application state and behavior run in Goose/Wasm.
import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import {readFileSync} from 'node:fs';
import http from 'node:http';
import path from 'node:path';

const hash = bytes => createHash('sha256').update(bytes).digest('hex');

export async function startFeatureFixture(root, plan) {
  const manifest = JSON.parse(readFileSync(path.join(root, plan.out, 'browser-fixture.json')));
  assert.equal(manifest.format, 1); assert.equal(manifest.id, plan.id);
  assert.equal(manifest.nativeProof.exitCode, 0);
  assert.equal(manifest.planSha256, hash(readFileSync(path.join(root, plan.out, 'source-inputs.json'))));
  function checked(item) {
    assert.equal(typeof item.path, 'string');
    const resolved = path.resolve(root, item.path);
    assert(resolved.startsWith(path.resolve(root) + path.sep));
    const bytes = readFileSync(resolved); assert.equal(hash(bytes), item.sha256, item.path);
    return bytes;
  }
  checked(manifest.source); checked(manifest.nativeProof.log); checked(manifest.nativeBinary);
  const body = checked(manifest.initial.html).toString('utf8');
  const state = checked(manifest.initial.state).toString('base64');
  const wasm = checked(manifest.wasm); assert.equal(manifest.wasm.path, plan.publicWasm);
  const html = `<!doctype html><html lang="en"><meta charset="utf-8"><title>Application proof</title><body><div id="solid-view">${body}</div><script id="solid-state" type="application/octet-stream" data-wasm="/app.wasm">${state}</script><script type="module" src="/solid-bridge.js"></script></body></html>`;
  const files = new Map();
  for (const name of ['solid-bridge.js', 'task-bridge.js', 'stream-clock.js',
    'vendor/runtime.js', 'vendor/memory.js', 'vendor/float.js', 'vendor/math.js']) {
    files.set('/' + name, readFileSync(path.join(root, 'packages/browser', name)));
  }
  const server = http.createServer((request, response) => {
    const url = new URL(request.url, 'http://127.0.0.1:5589');
    let bytes, type;
    if (request.method !== 'GET') { response.writeHead(405); response.end(); return; }
    if (url.pathname === '/') { bytes = html; type = 'text/html; charset=utf-8'; }
    else if (url.pathname === '/app.wasm') { bytes = wasm; type = 'application/wasm'; }
    else if (files.has(url.pathname)) { bytes = files.get(url.pathname); type = 'text/javascript'; }
    else {
      const input = /^\/compiled-async\/input\/(-?\d+)$/.exec(url.pathname);
      if (input && BigInt(input[1]) >= -(1n << 63n) && BigInt(input[1]) < (1n << 63n)) {
        bytes = input[1]; type = 'text/plain';
      } else { response.writeHead(404); response.end(); return; }
    }
    response.writeHead(200, {'content-type': type, 'cache-control': 'no-store'}); response.end(bytes);
  });
  await new Promise((resolve, reject) => {
    server.once('error', reject); server.listen(5589, '127.0.0.1', resolve);
  });
  return {origin: 'http://127.0.0.1:5589', manifest,
    close: () => new Promise((resolve, reject) => {
      server.close(error => error ? reject(error) : resolve());
      server.closeIdleConnections(); server.closeAllConnections();
    })};
}
