import assert from 'node:assert/strict';
import { readFileSync, writeFileSync } from 'node:fs';
import { createSolid } from '../packages/browser/solid-bridge.js';
import {framePayload} from './frame_capture.mjs';

const folder = new URL('../build/signal-effects/', import.meta.url);
const manifest = JSON.parse(readFileSync(new URL('manifest.json', folder)));
const module = new WebAssembly.Module(readFileSync(new URL('app.wasm', folder)));
const image = readFileSync(new URL('state.bin', folder));
const checks = [];
function check(name) { checks.push(name); console.log(`PASS ${name}`); }
const seedFolder = new URL('../build/signal-seeds/', import.meta.url);
const seedApp = await createSolid(new WebAssembly.Module(readFileSync(new URL('app.wasm',seedFolder))), readFileSync(new URL('state.bin',seedFolder)), { document: { querySelector() { return { set textContent(value) {}, setAttribute() {}, removeAttribute() {} }; } } });
seedApp.exports.event(0); seedApp.exports.flush();
assert.deepEqual([0,1,2,3,4,5].map(i => Number(seedApp.exports.read(i))), [4,3,8,3,2,2]);
seedApp.exports.event(1); seedApp.exports.event(2); seedApp.exports.flush();
assert.deepEqual([0,1,2,3,4,5].map(i => Number(seedApp.exports.read(i))), [4,4,8,3,2,3]);
check('Wasm follows live props, preserves untracked snapshots and permits constant-initialized state writes');
const fields = manifest.fields;
const first = name => fields.find(f => f.instance === 1 && f.name === name).id;
const second = name => fields.find(f => f.instance === 2 && f.name === name).id;
const targets = new Map();
const dom = { querySelector(selector) {
  if (!targets.has(selector)) targets.set(selector, { textContent: '', setAttribute() {}, removeAttribute() {}, remove() {} });
  return targets.get(selector);
} };
let output = ''; let app;
const observations = [];
app = await createSolid(module, image, { document: dom, writeStdout(bytes) {
  output += new TextDecoder().decode(bytes);
  if (app) observations.push(app.metrics.textWrites.length);
} });
const read = name => Number(app.exports.read(first(name)));
const lines = () => output.trim().split('\n');
const send = n => { output = ''; observations.length = 0; const staged = app.exports.event(n); app.exports.flush(); return staged; };
assert(app.accepted);
assert.deepEqual(lines(), ['doubled=0;offset=10', 'positive=false', 'initial=0', 'doubled=10;offset=10', 'positive=true', 'initial=5']);
assert.equal(app.metrics.textWrites.length, 0);
check('effects activate once from resumed state without initial DOM writes');

const fieldKinds = Object.fromEntries(fields.filter(f => f.instance === 1).map(f => [f.name, f.kind]));
assert.deepEqual(fieldKinds, { factor: 'constant', count: 'signal', offset: 'signal', doubled: 'memo', biased: 'memo', frozen: 'signal', positive: 'memo' });
check('compiler distinguishes constants, source signals and inferred derivations');

send(1);
assert.equal(output, ''); assert.equal(read('offset'), 11); assert.equal(read('biased'), 10);
check('untracked initializer reads and effect-body reads do not subscribe');
const writes = app.metrics.textWrites.length;
send(0);
assert.deepEqual(lines(), ['doubled=2;offset=11', 'positive=true']);
assert.equal(read('biased'), 12); assert.equal(read('frozen'), 0);
assert(observations.length > 0 && observations.every(n => n > writes));
check('effects use committed trigger values after DOM writes and read current untracked data');

send(0);
assert.deepEqual(lines(), ['doubled=4;offset=11']);
check('unchanged boolean effect output suppresses reruns');
assert.equal(send(2), 0n); assert.equal(output, '');
assert.equal(send(999), 0n); assert.equal(output, '');
check('no-op writes and unknown events do not rerun effects');

send(3);
assert.deepEqual(lines(), ['doubled=8;offset=11']); assert.equal(read('count'), 4);
check('multiple writes publish one final effect value per event');
assert.equal(Number(app.exports.read(second('count'))), 5);
send(4);
assert.deepEqual(lines(), ['doubled=12;offset=10']);
assert.equal(read('count'), 4);
check('effect caches and signal state are isolated across component instances');

output = ''; app.dispose(); app.exports.event(0); assert.equal(output, '');
check('disposal prevents subsequent effect execution');
let rejectedOutput = '';
const invalid = Buffer.from(image); framePayload(invalid)[8] ^= 1;
const rejected = await createSolid(module, invalid, { document: dom, writeStdout(b) { rejectedOutput += new TextDecoder().decode(b); } });
assert(!rejected.accepted); rejected.exports.event(0); assert.equal(rejectedOutput, '');
check('rejected snapshots never activate effects');

writeFileSync(new URL('../results/signal-effects-checks.json', import.meta.url), JSON.stringify({ checks }, null, 2) + '\n');
