import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createHash} from 'node:crypto';
import path from 'node:path';
import {createSolid} from '../packages/browser/solid-bridge.js';

const plan = JSON.parse(readFileSync(process.argv[2], 'utf8'));
const hash = bytes => createHash('sha256').update(bytes).digest('hex');
for (const item of plan.cases) {
  const wasm = readFileSync(path.join(item.directory, 'app.wasm'));
  const image = readFileSync(path.join(item.directory, 'state.bin'));
  assert.equal(hash(wasm), item.wasmSha256);
  assert.equal(hash(image), item.imageSha256);
  assert.equal(hash(readFileSync(item.source)), item.sourceSha256);
  const document = {querySelector() {return {textContent: '', setAttribute() {}, removeAttribute() {}, remove() {}};}};
  const app = await createSolid(new WebAssembly.Module(wasm), image, {document});
  assert(app.accepted, item.slug);
  assert.equal(app.metrics.textWrites.length, 0, 'Resumption retains native DOM');
  const values = () => item.initial.map((_, index) => Number(app.exports.read(index)));
  assert.deepEqual(values(), item.initial, item.slug);
  for (const event of item.events) {
    app.exports.event(event);
    app.exports.flush();
  }
  assert.deepEqual(values(), item.expected, item.slug);
  app.dispose();
  console.log(`PASS ${item.slug}: fresh native image resumes and matching Wasm events produce expected values`);
}
if (plan.classCase) {
  const item = plan.classCase;
  const wasm = readFileSync(item.wasm), image = readFileSync(item.image);
  assert.equal(hash(wasm), item.wasmSha256);
  assert.equal(hash(image), item.imageSha256);
  assert.equal(hash(readFileSync(path.join(process.cwd(), item.source))), item.sourceSha256);
  const tokens = new Set(item.initialClasses);
  const node = {classList: {contains: token => tokens.has(token), toggle: (token, enabled) => enabled ? tokens.add(token) : tokens.delete(token)},
    setAttribute() {}, removeAttribute() {}, textContent: ''};
  const document = {querySelector(selector) { return selector.includes('gs-node') ? node : null; }};
  const app = await createSolid(new WebAssembly.Module(wasm), image, {document});
  assert(app.accepted);
  assert.equal(app.metrics.classWrites.length, 0);
  app.exports.event(0); app.exports.flush();
  assert.deepEqual([...tokens].sort(), [...item.toggledClasses].sort());
  assert.equal(app.metrics.classWrites.length, 3);
  app.dispose();
  console.log('PASS conditional-classes: fresh native image resumes and Wasm class tokens update');
}
