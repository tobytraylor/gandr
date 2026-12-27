import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { join, resolve } from 'node:path';
import { pathToFileURL } from 'node:url';

const sdk = process.env.GANDR_STATE_FRAME_TEST_SDK ? resolve(process.env.GANDR_STATE_FRAME_TEST_SDK) : null;
let bridgePath = '../packages/browser/solid-bridge.js';
if (sdk) {
  const manifestPath = join(sdk, 'manifest.json');
  const version = readFileSync(join(sdk, 'VERSION'), 'utf8').trim();
  const manifest = JSON.parse(readFileSync(manifestPath, 'utf8'));
  assert.equal(manifest.components?.gandr?.version, version, 'SDK version/manifest mismatch');
  const relative = 'framework/packages/browser/solid-bridge.js';
  const bridgeBytes = readFileSync(join(sdk, relative));
  assert.equal(createHash('sha256').update(bridgeBytes).digest('hex'), manifest.files?.[relative]?.sha256,
    'candidate bridge hash is not the manifest hash');
  bridgePath = pathToFileURL(join(sdk, relative)).href;
}
const { createSolid } = await import(bridgePath);

const dir = resolve(process.argv[2] || process.env.GANDR_STATE_FRAME_TEST_OUT || 'build/state-frames');
const wasmBytes = readFileSync(join(dir, 'client.wasm'));
if (sdk) {
  const report = JSON.parse(readFileSync(join(dir, 'sdk-state-frame-report.json'), 'utf8'));
  assert.equal(report.sdkManifestSha256, createHash('sha256').update(readFileSync(join(sdk, 'manifest.json'))).digest('hex'));
  assert.equal(report.wasmSha256, createHash('sha256').update(wasmBytes).digest('hex'), 'SDK frame proof Wasm drifted');
}
const wasm = new WebAssembly.Module(wasmBytes);
const manifest = JSON.parse(readFileSync(join(dir, 'cases.json'), 'utf8'));
assert.equal(manifest.format, 1, 'unsupported state-frame case manifest');

function makeDom() {
  const nodes = new Map();
  const query = selector => {
    if (!nodes.has(selector)) nodes.set(selector, { textContent: '', remove() {}, parentNode: null });
    return nodes.get(selector);
  };
  const root = { remove() {}, addEventListener() {}, querySelector: query };
  return {
    defaultView: globalThis,
    querySelector(selector) { return selector === '#solid-view' ? root : query(selector); },
    node: query,
  };
}

async function open(frame) {
  const document = makeDom();
  const app = await createSolid(wasm, frame, { document, fetch: async () => { throw Error('unexpected fetch'); } });
  return { app, document };
}

const initial = new Uint8Array(readFileSync(join(dir, 'initial.frame')));
const first = await open(initial);
assert.equal(first.app.accepted, true, 'initial frame must activate');
assert.equal(first.app.metrics.copies, 1, 'initial frame copied once');
assert.equal(first.document.node('[data-gs-text="0"]').textContent, '', 'resume does not render');
first.app.exports.event(0);
first.app.exports.flush();
assert.equal(first.document.node('[data-gs-text="0"]').textContent, 'Locale.es', 'enum event publishes');
first.app.exports.event(1);
first.app.exports.flush();
assert.equal(first.document.node('[data-gs-text="1"]').textContent, 'Bea π 🪿', 'owned text event publishes');
first.app.dispose?.();

for (const testCase of manifest.cases) {
  assert.equal(typeof testCase.file, 'string', 'state-frame case lacks file');
  assert.equal(typeof testCase.expectedAccepted, 'boolean', `${testCase.file} lacks verdict`);
  const document = makeDom();
  const frame = new Uint8Array(readFileSync(join(dir, testCase.file)));
  const app = await createSolid(wasm, frame, { document, fetch: async () => { throw Error('unexpected fetch'); } });
  assert.equal(app.accepted, testCase.expectedAccepted, `${testCase.file} acceptance mismatch`);
  if (!testCase.expectedAccepted) {
    assert.equal(document.node('[data-gs-text="0"]').textContent, '', `${testCase.file} activated DOM`);
    if (testCase.file === 'oversized.frame') {
      assert.equal(app.metrics.copies, 0, `${testCase.file} copied despite host rejection`);
    }
  }
}

for (const [name, frame] of [['empty', new Uint8Array()], ['oversize', new Uint8Array(initial.length * 4)]]) {
  const document = makeDom();
  const app = await createSolid(wasm, frame, { document, fetch: async () => { throw Error('unexpected fetch'); } });
  assert.equal(app.accepted, false, `${name} must reject`);
  assert.equal(app.metrics.copies, 0, `${name} must not copy`);
  assert.equal(document.node('[data-gs-text="0"]').textContent, '', `${name} must not activate DOM`);
}

console.log(`PASS solid-bridge state-frame runtime (${initial.length} bytes, enum/text effects and rejection cases)`);
