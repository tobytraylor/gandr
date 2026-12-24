import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createHash} from 'node:crypto';
import path from 'node:path';
import {createSolid} from '../packages/browser/solid-bridge.js';

const plan = JSON.parse(readFileSync(process.argv[2], 'utf8'));
const hash = bytes => createHash('sha256').update(bytes).digest('hex');
const callbackCounts = metrics => Object.fromEntries(Object.entries(metrics).filter(([,v])=>Array.isArray(v)).map(([k,v])=>[k,v.length]));

function checkpointPath(value) {
  return value && path.resolve(value);
}

function assertArtifact(checkpoint, key, label) {
  const file = checkpointPath(checkpoint[key]);
  if (!file) return;
  const bytes = readFileSync(file);
  const expected = checkpoint[`${key}Sha256`];
  if (expected) assert.equal(hash(bytes), expected, `${label} ${key} hash`);
}

function strengthenedDocument(item) {
  const nodes = new Map();
  assert(Array.isArray(item.textBindingIds) && item.textBindingIds.length > 0,
    `${item.slug}: nonempty textBindingIds required`);
  const texts = item.initialCheckpoint?.texts;
  assert(texts && typeof texts === 'object' && !Array.isArray(texts), `${item.slug}: initial checkpoint texts required`);
  for (const id of Object.keys(texts)) {
    nodes.set(String(id), {textContent: String(texts[id]), setAttribute() {}, removeAttribute() {}, remove() {}});
  }
  const bindings = item.textBindingIds.map(String);
  assert.deepEqual([...bindings].sort(), [...Object.keys(texts)].sort(), `${item.slug}: text binding set`);
  return {
    nodes,
    document: {querySelector(selector) {
      const match = /^\[data-gs-text="([^\"]+)"\]$/.exec(selector);
      return match ? nodes.get(match[1]) || null : null;
    }}
  };
}

function assertTexts(item, nodes, expected, label) {
  assert(expected && typeof expected === 'object' && !Array.isArray(expected), `${item.slug} ${label}: text map required`);
  assert.deepEqual([...nodes.keys()].sort(), Object.keys(expected).map(String).sort(), `${item.slug} ${label}: text key set`);
  for (const [id, text] of Object.entries(expected || {})) {
    assert.equal(nodes.get(String(id))?.textContent, String(text), `${item.slug} ${label} text ${id}`);
  }
}

for (const item of plan.cases) {
  assert(item.initialCheckpoint && item.checkpoints && item.checkpoints.length === item.events.length,
    `${item.slug}: canonical checkpoint schema required`);
  const wasm = readFileSync(path.join(item.directory, 'app.wasm'));
  const image = readFileSync(path.join(item.directory, 'state.bin'));
  assert.equal(hash(wasm), item.wasmSha256);
  assert.equal(hash(image), item.imageSha256);
  assert.equal(hash(readFileSync(item.source)), item.sourceSha256);
  assert(item.initialCheckpoint.image && item.initialCheckpoint.imageSha256 && item.initialCheckpoint.html && item.initialCheckpoint.htmlSha256,
    `${item.slug}: initial artifact hashes required`);
  assertArtifact(item.initialCheckpoint, 'image', item.slug);
  assertArtifact(item.initialCheckpoint, 'html', item.slug);
  const seeded = strengthenedDocument(item);
  const document = seeded.document;
  const app = await createSolid(new WebAssembly.Module(wasm), image, {document, fetch() { throw new Error("unexpected async request in scalar catalog"); }});
  assert(app.accepted, item.slug);
  assert(Object.values(callbackCounts(app.metrics)).every(count=>count===0), 'Resumption retains native DOM without publication callbacks');
  const values = () => item.initial.map((_, index) => Number(app.exports.read(index)));
  assert.deepEqual(values(), item.initialCheckpoint.values, `${item.slug} initial values`);
  assertTexts(item, seeded.nodes, item.initialCheckpoint.texts, 'initial');
  let checkpointIndex = 0, noOpChecks = 0;
  for (const event of item.events) {
    const beforeValues = values();
    const beforeTexts = Object.fromEntries([...seeded.nodes].map(([id,node])=>[id,node.textContent]));
    const beforeCallbacks = callbackCounts(app.metrics);
    app.exports.event(event);
    app.exports.flush();
    const checkpoint = item.checkpoints[checkpointIndex++];
    assert.equal(checkpoint.event, event);
    assert(checkpoint.image && checkpoint.imageSha256 && checkpoint.html && checkpoint.htmlSha256,
      `${item.slug} ${checkpoint.event}: artifact hashes required`);
    assert.deepEqual(values(), checkpoint.values, `${item.slug} ${checkpoint.event} values`);
    assertTexts(item, seeded.nodes, checkpoint.texts, checkpoint.event);
    assertArtifact(checkpoint, 'image', item.slug);
    assertArtifact(checkpoint, 'html', item.slug);
    if (JSON.stringify(beforeValues) === JSON.stringify(checkpoint.values) && JSON.stringify(beforeTexts) === JSON.stringify(checkpoint.texts)) {
      noOpChecks++;
      assert.deepEqual(callbackCounts(app.metrics), beforeCallbacks, `${item.slug}: unchanged event has no publication callbacks`);
    }
  }
  if (item.slug === 'shipping') assert.equal(noOpChecks, 1, 'shipping clamp must exercise no-op publication');
  const beforeDisposeTexts = new Map([...seeded.nodes].map(([id, node]) => [id, node.textContent]));
  app.dispose();
  const afterDisposeTexts = new Map([...seeded.nodes].map(([id, node]) => [id, node.textContent]));
  const metricArrays = metric => Object.fromEntries(Object.entries(metric)
    .filter(([, value]) => Array.isArray(value))
    .map(([key, value]) => [key, JSON.parse(JSON.stringify(value))]));
  const afterDisposeMetrics = metricArrays(app.metrics);
  assert.deepEqual(afterDisposeTexts, beforeDisposeTexts, `${item.slug}: disposal DOM`);
  app.exports.event(item.events[0]);
  app.exports.flush();
  await Promise.resolve(); await Promise.resolve();
  assert.deepEqual(metricArrays(app.metrics), afterDisposeMetrics, `${item.slug}: late event callbacks`);
  assert.deepEqual(new Map([...seeded.nodes].map(([id, node]) => [id, node.textContent])), beforeDisposeTexts,
    `${item.slug}: late event DOM`);
  console.log(`PASS ${item.slug}: fresh native image resumes, per-event checkpoints and disposal suppression hold`);
}
assert(plan.classCase, 'canonical class proof required');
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
  assert(Object.values(callbackCounts(app.metrics)).every(count=>count===0), 'Class resumption has no publication callbacks');
  app.exports.event(0); app.exports.flush();
  assert.deepEqual([...tokens].sort(), [...item.toggledClasses].sort());
  assert.equal(app.metrics.classWrites.length, 3);
  app.dispose();
  console.log('PASS conditional-classes: fresh native image resumes and Wasm class tokens update');
}
