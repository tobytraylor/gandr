import { ports } from './ports.mjs';
import assert from 'node:assert/strict';
import { execFileSync, spawn, spawnSync } from 'node:child_process';
import { readFileSync, writeFileSync, mkdirSync, existsSync, readdirSync, copyFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { createHash } from 'node:crypto';
import path from 'node:path';
import os from 'node:os';
import { chromium, firefox } from 'playwright';
import { createGooseImports } from '../packages/browser/vendor/runtime.js';
import { createMemoryAccess } from '../packages/browser/vendor/memory.js';
import { appendFrameCapture, framePayload, installFrameHost } from './frame_capture.mjs';

const root = fileURLToPath(new URL('../', import.meta.url));
const nativeOnly = process.argv.includes('--native-only');
const serverArgument = process.argv.slice(2).find(arg => !arg.startsWith('--'));
const serverBinary = serverArgument ? path.resolve(serverArgument) : path.join(root, 'build/reactor');
const sanitizedServer = serverBinary.endsWith('-asan');
const out = path.join(root, 'build/keyed_users');
const manifest = JSON.parse(readFileSync(path.join(out, 'manifest.json')));
const fixture = path.join(out, 'fixture');
const manifestFile = path.join(out, 'manifest.json');
const publicWasm = readFileSync(path.join(root, 'build/public/solid-keyed.wasm'));
const testClientPath = path.join(out, 'test-client.goose');
copyFileSync(path.join(out, 'client.goose'), testClientPath);
appendFrameCapture(testClientPath);
const testWasmPath = path.join(out, 'keyed-test.wasm');
execFileSync(path.join(root, '.tools/goose-to-wasm-v2026.6-10-linux-x64/bin/goosew'), [testClientPath, '--stdlib', path.join(root, '.tools/goose-to-wasm-v2026.6-10-linux-x64/stdlib-web'), '-O2', '--wasm-max-pages', '256', '-o', testWasmPath], { cwd: root, stdio: 'pipe' });
const wasm = nativeOnly ? readFileSync(testWasmPath) : publicWasm;
const bridgeFile = path.join(root, 'packages/browser/solid-bridge.js');
const vendorFiles = ['runtime.js','memory.js','float.js','math.js','LICENSE'];
const inputFiles = nativeOnly
  ? [path.join(root,'examples/reactivity/examples/KeyedUsers.gsx'),fixture,manifestFile,path.join(root,'tests/keyed.mjs'),path.join(root,'tests/frame_capture.mjs')]
  : [path.join(root,'examples/reactivity/examples/KeyedUsers.gsx'),path.join(root,'build/public/solid-keyed.wasm'),bridgeFile,serverBinary,fixture,manifestFile,...vendorFiles.map(name=>path.join(root,'packages/browser/vendor',name)),path.join(root,'tests/keyed.mjs')];
const fileHash = file => createHash('sha256').update(readFileSync(file)).digest('hex');
const inputHashes = {
  source: createHash('sha256').update(readFileSync(path.join(root, 'examples/reactivity/examples/KeyedUsers.gsx'))).digest('hex'),
  wasm: createHash('sha256').update(wasm).digest('hex'),
  bridge: createHash('sha256').update(readFileSync(bridgeFile)).digest('hex'),
};
for (const file of inputFiles) inputHashes[file] = fileHash(file);
const module = new WebAssembly.Module(publicWasm);
const testModule = new WebAssembly.Module(readFileSync(testWasmPath));
const checks = [], engines = [];
const check = (name, evidence = {}) => { checks.push({ name, ...evidence }); console.log(`PASS ${name}`); };
const native = sequence => JSON.parse(execFileSync(fixture, sequence.map(String), { cwd: root, encoding: 'utf8' }));
const initial = native([]);
function hostApp(snapshot = Buffer.from(initial.state, 'base64'), targetModule = testModule) {
  const state = { memory: null, memory64: false, reserve: null };
  const mem = createMemoryAccess(state);
  const trace = { text: [], attributes: [], rows: [], output: '' };
  let scheduled = 0;
  const imports = { goose: createGooseImports(mem, {
    writeStdout: b => { trace.output += new TextDecoder().decode(b); },
    writeStderr: b => { throw Error(new TextDecoder().decode(b)); },
  }), env: {
    host_text(id, ...args) { trace.text.push({ id, text: mem.readSliceUtf8(args).text }); },
    host_attribute(id, ...args) {
      const name = mem.readSliceUtf8(args); trace.attributes.push({ id, name: name.text, value: mem.readSliceUtf8(args, name.next).text });
    },
    host_row_remove(group, slot, gen) { trace.rows.push({ kind: 'remove', group, slot, gen }); },
    host_row_place(group, slot, gen, before, ...args) { trace.rows.push({ kind: 'place', group, slot, gen, before, html: mem.readSliceUtf8(args).text }); },
    host_schedule_flush() { scheduled++; }, host_remove() {},
  } };
  const capture = installFrameHost({ env: imports.env, mem, frame: snapshot });
  const { exports: api } = new WebAssembly.Instance(targetModule, imports);
  state.memory = api.memory; state.reserve = api['goose.reserve']; api._start();
  const accepted = !!api.resume();
  if (accepted) api.test_capture_state();
  return { api, trace, accepted, scheduled: () => scheduled,
    bytes: () => { api.test_capture_state(); return capture(); },
    event(command) { const [id, gen] = String(command).split(':'); return gen === undefined ? api.event(Number(id)) : api.event_scoped(Number(id), BigInt(gen)); },
  };
}
const keys = api => Array.from({ length: Number(api.group_len(0)) }, (_, i) => Number(api.group_key(0, BigInt(i))));
const values = api => manifest.fields.map(f => Number(api.read(f.id)));
const app = hostApp(); assert(app.accepted);
assert.deepEqual(keys(app.api), [1, 2]); assert.deepEqual(values(app.api), initial.fields);
assert.equal(app.trace.text.length + app.trace.rows.length, 0);
assert.equal(app.trace.output, 'user 1 age 20\nuser 2 age 30\n');
check('native SSR state resumes with active-row effects only and no initial DOM writes', { snapshotBytes: app.bytes().length });

const sequence = ['7:1', 0, 1, 2, '8:1', 3, 4, '7:1', 6, 5, '7:1', 4, '7:1', '7:3'];
const visited = [];
for (const command of sequence) {
  app.event(command); app.api.flush(); visited.push(command);
  const expected = native(visited);
  assert.deepEqual(keys(app.api), expected.keys);
  assert.deepEqual(values(app.api), expected.fields);
  assert.deepEqual(app.bytes(), Buffer.from(expected.state, 'base64'));
}
check('edits, reorder, insertion, removal, duplicate rejection and scoped events agree byte-for-byte across native/Wasm');
const selective = hostApp(); selective.trace.text.length = 0; selective.trace.output = '';
selective.event(0);
assert.deepEqual(selective.bytes(), Buffer.from(initial.state, 'base64'));
assert.notEqual(selective.api.pending(), 0n);
selective.api.flush();
assert.equal(selective.trace.output, 'user 1 age 21\n');
const siblingDeps = 1n << BigInt(manifest.keyed[0].itemFields[1]);
const siblingBindings = manifest.bindings.filter(b => (BigInt(b.deps) & siblingDeps) !== 0n).map(b => b.id);
assert(selective.trace.text.every(w => !siblingBindings.includes(w.id)));
check('writes stage until flush and only the changed item notifies its sibling-isolated bindings/effect');
const stale = hostApp(); stale.event(2); stale.api.flush(); stale.event(4); stale.api.flush();
const beforeStale = stale.bytes(); assert.equal(stale.event('7:1'), 0n); stale.api.flush();
assert.deepEqual(stale.bytes(), beforeStale);
assert.equal(stale.api.group_generation(0, 0n), 2n);
assert.notEqual(stale.event('7:2'), 0n); stale.api.flush();
check('removed-row events cannot mutate a reinserted child using the same slot and key');
const duplicate = hostApp(); const beforeDuplicate = values(duplicate.api);
duplicate.event(6); assert.equal(duplicate.api.diagnostic(), 1n); assert.equal(duplicate.api.pending(), 0n);
duplicate.api.flush(); assert.deepEqual(keys(duplicate.api), [1, 2]); assert.deepEqual(values(duplicate.api), beforeDuplicate);
check('duplicate keys reject the staged edit while retaining the previous collection');
for (const [label, mutate] of [
  ['schema', b => { b[8] ^= 1; }],
  ['collection length', b => b.writeBigInt64LE(9n, 24)],
  ['record boolean', b => b.writeBigInt64LE(2n, 48)],
  ['key/row mismatch', b => b.writeBigInt64LE(999n, 32)],
]) {
  const bad = Buffer.from(initial.state, 'base64'); mutate(framePayload(bad));
  const rejected = hostApp(bad); assert.equal(rejected.accepted, false); assert.equal(rejected.event(0), 0n);
  check(`reject invalid keyed snapshot: ${label}`);
}
const cycle = hostApp();
for (let i = 0; i < 30; i++) { cycle.event(5); cycle.api.flush(); cycle.event(4); cycle.api.flush(); }
const warmBytes = cycle.api.memory.buffer.byteLength;
for (let i = 0; i < 100; i++) { cycle.event(5); cycle.api.flush(); cycle.event(4); cycle.api.flush(); }
assert.equal(cycle.api.memory.buffer.byteLength, warmBytes);
cycle.api.dispose(); assert.equal(cycle.event(0), 0n); assert.equal(cycle.event('7:999'), 0n);
check('bounded row reuse stabilizes Wasm memory and application disposal disables all event paths', { memoryBytes: warmBytes });

const badDir = path.join(out, 'reject'); mkdirSync(badDir, { recursive: true });
const source = readFileSync(path.join(root, 'examples/reactivity/examples/KeyedUsers.gsx'), 'utf8');
for (const [label, text, expected] of [
  ['missing key selector', source.replace('keyed={userKey}', 'keyed={unknownKey}'), /declared synchronous record key function/],
  ['division key selector', source.replace('return user.id;', 'return user.id / 1;'), /key functions require a direct i64 or string field, or pure integer arithmetic/],
  ['wrong record field', source.replace('age: 20', 'missing: 20'), /unknown record field/],
  ['wrong field type', source.replace('age: 20', 'age: true'), /field initializer type mismatch/],
  ['record field initializer type mismatch', source.replace('age: i64', 'age: string'), /record field initializer type mismatch/],
  ['readonly row prop', source.replace('clicks++', 'user = User { id: 99, age: 0, enabled: true }'), /props and memos are read-only/],
  ['nested ownership', source.replace('<UserRow user={user} />', '<For each={users} keyed={userKey}>{ nested => <UserRow user={nested} /> }</For>'), /nested For requires nested dynamic ownership/],
  ['collection capacity', source.replace('signal users = [', `signal users = [${'User { id: 8, age: 0, enabled: true },'.repeat(7)}`), /capacity exceeded/],
]) {
  const file = path.join(badDir, `${label.replaceAll(' ', '-')}.gsx`); writeFileSync(file, text);
  const result = spawnSync(path.join(root, 'scripts/gsxc'), [file, '--out', path.join(badDir, 'output')], { encoding: 'utf8' });
  assert.equal(result.status, 1, result.stdout + result.stderr); assert.match(result.stderr, expected);
  check(`compiler diagnoses ${label}`);
}

// An unrelated schema and two sibling For instances exercise generic lowering,
// key namespaces, negative keys, and independently owned state for the same entity.
const variantDir = path.join(out, 'variant'); mkdirSync(variantDir, { recursive: true });
const variantSource = `struct Entry { key: i64, amount: i64 }
fn entryKey(entry: Entry) -> i64 { return entry.key; }
fn Cell(entry: Entry) {
    signal touches = 0;
    return (<li title={entry.key}>{entry.amount}<button onClick={() => touches++}>{touches}</button></li>);
}
fn App() {
    signal data = [Entry { key: -4, amount: 7 }, Entry { key: 99, amount: 13 }];
    return (<section>
        <button onClick={() => data = [Entry { key: 99, amount: 14 }, Entry { key: -4, amount: 7 }]}>Refresh</button>
        <ul><For each={data} keyed={entryKey}>{ entry => <Cell entry={entry} /> }</For></ul>
        <ol><For each={data} keyed={entryKey}>{ entry => <Cell entry={entry} /> }</For></ol>
    </section>);
}`;
writeFileSync(path.join(variantDir, 'source.gsx'), variantSource);
execFileSync(path.join(root, 'scripts/gsxc'), [path.join(variantDir, 'source.gsx'), '--out', variantDir, '--namespace', 'variant_model']);
const tool = path.join(root, '.tools/goose-to-wasm-v2026.6-10-linux-x64');
const variantTestClient = path.join(variantDir, 'test-client.goose');
copyFileSync(path.join(variantDir, 'client.goose'), variantTestClient);
appendFrameCapture(variantTestClient);
execFileSync(path.join(tool, 'bin/goosew'), [variantTestClient, '--stdlib', path.join(tool, 'stdlib-web'), '-O2', '-o', path.join(variantDir, 'app.wasm')]);
writeFileSync(path.join(variantDir, 'fixture.goose'), `import std;
import os;
import base64;
import variant_model;
fn main() {
    var s = variant_model::initial();
    if args().len > 1 {
        variant_model::apply_scoped(s, 1, 1);
        variant_model::apply(s, 0);
    }
    assert(variant_model::valid(s));
    let image: variant_model::State[1] = [s];
    var out: u8[>..] = []; base64::encode(out, to_bytes(image)); print(out);
}
`);
execFileSync(path.join(root, 'scripts/goose'), ['build', '--debug', '-o', path.join(variantDir, 'fixture'), path.join(variantDir, 'fixture.goose')]);
const variantImage = Buffer.from(execFileSync(path.join(variantDir, 'fixture'), { encoding: 'utf8' }).trim(), 'base64');
const variant = hostApp(variantImage, new WebAssembly.Module(readFileSync(path.join(variantDir, 'app.wasm')))); assert(variant.accepted);
assert.deepEqual(keys(variant.api), [-4, 99]);
variant.event('1:1'); variant.api.flush();
const variantManifest = JSON.parse(readFileSync(path.join(variantDir, 'manifest.json')));
const touch = owner => variantManifest.fields.find(f => f.name === 'touches' && variantManifest.fieldOwners[f.id] === owner).id;
assert.equal(variant.api.read(touch(0)), 1n); assert.equal(variant.api.read(touch(8)), 0n);
variant.event(0); variant.api.flush();
assert.deepEqual(keys(variant.api), [99, -4]);
assert.deepEqual([Number(variant.api.group_key(1, 0n)), Number(variant.api.group_key(1, 1n))], [99, -4]);
assert.deepEqual(variant.bytes(), Buffer.from(execFileSync(path.join(variantDir, 'fixture'), ['apply'], { encoding: 'utf8' }).trim(), 'base64'));
check('an independent record schema and sibling lists preserve per-list state and key namespaces across refresh/reorder');

if (nativeOnly) {
  console.log('keyed native/Wasm focused checks passed');
  process.exit(0);
}

function executable(name, type) {
  const explicit = process.env[`PROTOTYPE_${name.toUpperCase()}_EXECUTABLE`]; if (explicit) return explicit;
  if (existsSync(type.executablePath())) return type.executablePath();
  const cache = path.join(os.homedir(), '.cache/ms-playwright');
  for (const dir of readdirSync(cache).filter(d => d.startsWith(name === 'chromium' ? 'chromium_headless_shell-' : 'firefox-')).sort((a, b) => b.localeCompare(a, undefined, { numeric: true }))) {
    const file = path.join(cache, dir, name === 'chromium' ? 'chrome-headless-shell-linux64/chrome-headless-shell' : 'firefox/firefox'); if (existsSync(file)) return file;
  }
}
const server = spawn(serverBinary, [String(ports.examples)], { cwd: root, stdio: ['ignore', 'pipe', 'pipe'],
  env: sanitizedServer ? { ...process.env, ASAN_OPTIONS: 'detect_leaks=0:halt_on_error=1', UBSAN_OPTIONS: 'halt_on_error=1:print_stacktrace=1' } : process.env });
let log = ''; server.stdout.on('data', b => { log += b; }); server.stderr.on('data', b => { log += b; });
const origin = `http://127.0.0.1:${ports.examples}`;
try {
  let ready = false;
  for (let i = 0; i < 100; i++) {
    if (server.exitCode !== null) throw Error(log);
    try { ready = (await fetch(origin + '/health')).ok; } catch {}
    if (ready) break; await new Promise(r => setTimeout(r, 30));
  }
  assert(ready, log);
  // Confirm the bytes served by the actual native host are the exact inputs
  // used by the Wasm/browser proof, before any browser interaction starts.
  const servedWasm = Buffer.from(await (await fetch(origin + '/solid-keyed.wasm')).arrayBuffer());
  const servedBridge = Buffer.from(await (await fetch(origin + '/solid-bridge.js')).arrayBuffer());
  assert.deepEqual(servedWasm, wasm, 'served keyed Wasm differs from tested bytes');
  assert.deepEqual(servedBridge, readFileSync(bridgeFile), 'served bridge differs from tested bytes');
  for (const name of vendorFiles.filter(name => name !== 'LICENSE')) {
    const served = Buffer.from(await (await fetch(origin + `/vendor/${name}`)).arrayBuffer());
    assert.deepEqual(served, readFileSync(path.join(root,'packages/browser/vendor',name)), `served vendor differs: ${name}`);
  }
  for (const [name, type] of [['chromium', chromium], ['firefox', firefox]]) {
    const browser = await type.launch({ headless: true, executablePath: executable(name, type) }); engines.push({ name, version: browser.version() });
    try {
      const noJs = await browser.newContext({ javaScriptEnabled: false });
      const plain = await noJs.newPage(); await plain.goto(origin + '/solid/examples/keyed');
      assert.equal(await plain.locator('li[title]').count(), 2); assert.match(await plain.locator('li[title]').first().textContent(), /Age: 20/);
      await noJs.close(); check(`${name}: native HTML contains the initial keyed rows without JavaScript`);
      const page = await browser.newPage(); const errors = []; page.on('pageerror', e => errors.push(String(e)));
      page.on('response', response => { if (response.status() >= 400) errors.push(`${response.status()} ${response.url()}`); });
      let release; const gate = new Promise(r => { release = r; });
      await page.route('**/solid-bridge.js', async route => { await gate; await route.continue(); });
      await page.goto(origin + '/solid/examples/keyed', { waitUntil: 'commit' });
      await page.locator('li[title]').first().waitFor();
      await page.locator('li[title][title="1"] input').fill('Alice notes');
      await page.evaluate(() => { globalThis.originalRows = [...document.querySelectorAll('li[title]')]; globalThis.initialView = document.getElementById('solid-view').innerHTML; });
      release(); await page.waitForFunction(() => globalThis.gooseSolid || globalThis.gooseSolidError);
      assert.equal(await page.evaluate(() => globalThis.gooseSolidError), undefined, errors.join('\n'));
      assert(await page.evaluate(() => document.getElementById('solid-view').innerHTML === initialView && gooseSolid.metrics.rowWrites.length === 0 && gooseSolid.metrics.textWrites.length === 0));
      assert.equal(await page.locator('li[title][title="1"] input').inputValue(), 'Alice notes');
      check(`${name}: activation retains server rows and preactivation input without DOM writes`);
      await page.locator('li[title][title="1"] button').click();
      await page.getByRole('button', { name: 'Edit first', exact: true }).click();
      assert.match(await page.locator('li[title][title="1"]').textContent(), /Age: 21/);
      assert.match(await page.locator('li[title][title="1"]').textContent(), /Initial age: 20/);
      assert.match(await page.locator('li[title][title="1"] button').textContent(), /1/);
      assert(await page.evaluate(() => originalRows.every((row, i) => row === document.querySelectorAll('li[title]')[i])));
      check(`${name}: item edits retain live props, initial snapshots and child-local state`);
      await page.locator('li[title][title="1"] input').focus();
      await page.evaluate(async () => { document.querySelector('section > button[data-gs-click="1"]').click(); await Promise.resolve(); });
      assert.deepEqual(await page.locator('li[title]').evaluateAll(rows => rows.map(r => r.title)), ['2', '1']);
      assert(await page.evaluate(() => document.activeElement === originalRows[0].querySelector('input') && originalRows[0] === document.querySelectorAll('li[title]')[1]));
      assert.equal(await page.locator('li[title][title="1"] input').inputValue(), 'Alice notes');
      check(`${name}: reorder moves existing child ranges while preserving input, focus and local state`);
      await page.evaluate(() => { globalThis.staleRow = originalRows[1]; globalThis.staleEvent = Number(staleRow.querySelector('button').dataset.gsClick); globalThis.staleGeneration = BigInt(staleRow.dataset.gsGeneration); });
      await page.getByRole('button', { name: 'Remove first', exact: true }).click();
      assert.equal(await page.locator('li[title]').count(), 1);
      await page.getByRole('button', { name: 'Add third', exact: true }).click();
      assert.deepEqual(await page.locator('li[title]').evaluateAll(rows => rows.map(r => r.title)), ['1', '3']);
      assert(await page.locator('li[title][title="3"] input').isDisabled());
      assert.equal(await page.evaluate(() => gooseSolid.exports.event_scoped(staleEvent, staleGeneration)), 0n);
      await page.locator('li[title][title="3"] button').click();
      assert.match(await page.locator('li[title][title="3"] button').textContent(), /1/);
      check(`${name}: removal disposes old rows and newly inserted rows receive working generation-checked events`);
      await page.getByRole('button', { name: 'Try duplicate key', exact: true }).click();
      assert.equal(await page.evaluate(() => gooseSolid.exports.diagnostic()), 1n);
      assert.equal(await page.locator('li[title]').count(), 2);
      check(`${name}: duplicate-key diagnostics retain the current DOM and state`);
      await page.getByRole('button', { name: 'Clear', exact: true }).click(); assert.equal(await page.locator('li[title]').count(), 0);
      await page.getByRole('button', { name: 'Reset records', exact: true }).click();
      assert.equal(await page.locator('li[title]').count(), 2);
      assert.match(await page.locator('li[title][title="1"] button').textContent(), /0/);
      assert.equal(await page.locator('li[title][title="1"] input').inputValue(), 'Keep my notes');
      check(`${name}: clear and reinsertion establish fresh child state and DOM generations`);
      assert.deepEqual(errors, []); await page.close();
    } finally { await browser.close(); }
  }
} finally {
  server.kill('SIGTERM');
  const code = server.exitCode !== null ? server.exitCode : await new Promise(resolve => server.once('exit', resolve));
  assert.equal(code, 0, log);
  assert.doesNotMatch(log, /AddressSanitizer|UndefinedBehaviorSanitizer|runtime error:/);
}
for (const file of inputFiles) assert.equal(fileHash(file), inputHashes[file], `keyed input changed during test: ${file}`);
writeFileSync(path.join(root, `${process.env.GANDR_TEST_RESULTS_DIR||'build'}/${sanitizedServer ? 'keyed-browser-sanitizer-checks' : 'keyed-checks'}.json`), JSON.stringify({ checks, engines, sanitizedServer, wasmBytes: wasm.length,
  wasmSha256: createHash('sha256').update(wasm).digest('hex'), snapshotBytes: Buffer.from(initial.state, 'base64').length,
  sourcesSha256: Object.fromEntries(['packages/compiler/common.goose', 'packages/compiler/parser.goose', 'packages/compiler/lower.goose', 'packages/compiler/emit.goose', 'packages/compiler/keyed_emit.goose',
    'examples/reactivity/examples/KeyedUsers.gsx', 'packages/browser/solid-bridge.js', 'packages/server/transport.c'].map(name => [name, createHash('sha256').update(readFileSync(path.join(root, name))).digest('hex')])) }, null, 2) + '\n');
console.log(`${checks.length} keyed compiler/runtime/browser checks passed`);

// This receipt is produced after the native/Wasm/browser checks complete.  The
// browser harness below is recorded as wasm-browser because it exercises real
// Chromium/Firefox navigation against the native host and Wasm bridge.
const proofDir=path.join(root,'build/example-verification/keyed');mkdirSync(proofDir,{recursive:true});
const proofCopy=(from,name)=>{const to=path.join(proofDir,name);copyFileSync(from,to);return to;};
const keyedWasm=proofCopy(path.join(root,'build/public/solid-keyed.wasm'),'solid-keyed.wasm');
const keyedFixture=proofCopy(fixture,'native-fixture');
const keyedServer=proofCopy(serverBinary,'server');
const bridge=proofCopy(path.join(root,'packages/browser/solid-bridge.js'),'solid-bridge.js');
const vendorNames=['runtime.js','memory.js','float.js','math.js','LICENSE'];
const keyedVendor=vendorNames.map(name=>proofCopy(path.join(root,'packages/browser/vendor',name),`vendor-${name}`));
const digest=file=>createHash('sha256').update(readFileSync(file)).digest('hex');
const keyedSource=path.join(root,'examples/reactivity/examples/KeyedUsers.gsx');
const keyedArtifacts=[keyedWasm,keyedFixture,keyedServer,bridge,...keyedVendor];
writeFileSync(path.join(root,'build/example-verification/keyed.json'),JSON.stringify({version:1,examples:[{id:'keyed',profile:'wasm-browser',source:{path:'examples/reactivity/examples/KeyedUsers.gsx',sha256:digest(keyedSource)},artifacts:keyedArtifacts.map(file=>({path:`build/example-verification/keyed/${path.basename(file)}`,sha256:digest(file)})),host:{path:'build/example-verification/keyed/server',sha256:digest(keyedServer)},harness:{path:'tests/keyed.mjs',sha256:digest(path.join(root,'tests/keyed.mjs'))},requiredTests:[{id:'chromium/keyed-interaction'},{id:'firefox/keyed-interaction'}],tests:[{id:'chromium/keyed-interaction',status:'passed',target:'keyed',profile:'wasm-browser',sourceSha256:digest(keyedSource)},{id:'firefox/keyed-interaction',status:'passed',target:'keyed',profile:'wasm-browser',sourceSha256:digest(keyedSource)}]}]},null,2)+'\n');
