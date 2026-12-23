import assert from 'node:assert/strict';
import {execFileSync} from 'node:child_process';
import {mkdirSync, readFileSync, writeFileSync} from 'node:fs';
import path from 'node:path';
import {fileURLToPath} from 'node:url';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';

const root = fileURLToPath(new URL('../', import.meta.url));
const out = path.join(root, 'build/string_record_values');
mkdirSync(out, {recursive: true});
const source = path.join(root, 'examples/reactivity/StringStore.gsx');
execFileSync(path.join(root, 'scripts/gsxc'), [source, '--namespace', 'string_record_model', '--out', out], {cwd: root, stdio: 'inherit'});

const fixture = path.join(out, 'fixture.goose');
const fixtureSource = `import std;
import os;
import string_record_model;
fn main() {
    var state = string_record_model::initial();
    var writes = string_record_model::Writes{};
    let argv = args();
    for i in argv.len { if i < 3 { continue; } let event, ok = parse_int(argv[i]); assert(ok); string_record_model::stage(state, writes, event as i32, string_record_model::commit); }
    string_record_model::commit(state, writes);
    var html: u8[>..] = [];
    string_record_model::html(html, state);
    let image: string_record_model::State[1] = [state];
    assert(write_file(argv[1], to_bytes(image)));
    assert(write_file(argv[2], html));
}
`;
// Keep this focused harness self-contained so the public example/catalog can
// be wired separately without duplicating its source.
writeFileSync(fixture, fixtureSource);
const native = path.join(out, 'fixture');
execFileSync(path.join(root, 'scripts/goose'), ['build', '--debug', '-o', native, fixture], {cwd: out, stdio: 'inherit'});
assert.match(readFileSync(path.join(out, 'string_record_model.goose'), 'utf8'), /display_name: av::Text/);
const nativeRun = (...events) => {
    const state = path.join(out, `native-${events.join('-') || 'initial'}.bin`);
    const html = path.join(out, `native-${events.join('-') || 'initial'}.html`);
    const quote = value => `'${String(value).replaceAll("'", "'\\''")}'`;
    execFileSync('/bin/sh', ['-c', [native, state, html, ...events.map(String)].map(quote).join(' ')], {cwd: out});
    return {state: readFileSync(state), html: readFileSync(html, 'utf8')};
};
const nativeInitial = nativeRun();
const nativeUpdated = nativeRun(0);
const nativeNoop = nativeRun(1);
assert.match(nativeInitial.html, /Ada π/);
assert.match(nativeUpdated.html, /Ada Lovelace 🪿/);
assert.match(nativeUpdated.html, />2</);
assert.deepEqual(nativeNoop.state, nativeInitial.state);

const tool = path.join(root, '.tools/goose-to-wasm-v2026.6-10-linux-x64');
const wasm = path.join(out, 'app.wasm');
execFileSync(path.join(tool, 'bin/goosew'), [path.join(out, 'client.goose'), '--stdlib', path.join(tool, 'stdlib-web'), '-O2', '-o', wasm], {cwd: root, stdio: 'inherit'});
const wasmModule = new WebAssembly.Module(readFileSync(wasm));
function wasmRun(initial) {
    const state = {memory: null, memory64: false, reserve: null};
    const memory = createMemoryAccess(state);
    const writes = [];
    let imagePointer = 0;
    const imports = {
        goose: createGooseImports(memory, {writeStdout() {}, writeStderr(bytes) { throw Error(new TextDecoder().decode(bytes)); }}),
        env: {
            host_copy_frame_v1(...args) { const destination=memory.readSliceView(args); if (initial.length > destination.len) return 0n; destination.view.set(initial); imagePointer = Number(destination.ptr); return BigInt(initial.length); },
            host_text(id, ...bytes) { writes.push({id: Number(id), text: memory.readSliceUtf8(bytes).text}); },
            host_attribute() {}, host_property() {}, host_schedule_flush() {}, host_remove() {},
        },
    };
    const instance = new WebAssembly.Instance(wasmModule, imports);
    const api = instance.exports;
    state.memory = api.memory;
    state.reserve = api['goose.reserve'];
    assert(api.resume());
    return {api, state, writes, bytes: () => Buffer.from(new Uint8Array(state.memory.buffer, imagePointer, initial.length))};
}
const browser = wasmRun(nativeInitial.state);
assert.deepEqual(browser.bytes(), nativeInitial.state);
browser.api.event(0); browser.api.flush();
assert.deepEqual(browser.bytes(), nativeUpdated.state);
assert.deepEqual(browser.writes.map(x => x.text), ['Ada Lovelace 🪿', 'Ada Lovelace 🪿', '2']);
const beforeNoop = browser.bytes();
browser.api.event(1); browser.api.flush();
assert.deepEqual(browser.bytes(), beforeNoop);
assert.deepEqual(browser.writes.map(x => x.text), ['Ada Lovelace 🪿', 'Ada Lovelace 🪿', '2']);
console.log('PASS default flat-record owned string native/Wasm state parity, live typed prop, owned storage and equal-update no-op');
