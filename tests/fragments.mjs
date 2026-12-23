import assert from 'node:assert/strict';
import {execFileSync} from 'node:child_process';
import {mkdirSync, readFileSync, writeFileSync} from 'node:fs';
import path from 'node:path';
import {fileURLToPath} from 'node:url';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';

const root = fileURLToPath(new URL('../', import.meta.url));
const out = path.join(root, 'build/fragments');
mkdirSync(out, {recursive: true});
execFileSync(path.join(root, 'scripts/gsxc'), [path.join(root, 'examples/reactivity/Fragment.gsx'), '--namespace', 'fragment_model', '--out', out], {cwd: root, stdio: 'inherit'});
const fixture = path.join(out, 'fixture.goose');
writeFileSync(fixture, `import std;\nimport os;\nimport fragment_model;\nfn main() { let argv=args(); var state=fragment_model::initial(); var writes=fragment_model::Writes{}; for i in argv.len { if i<3 { continue; } let event,ok=parse_int(argv[i]); assert(ok); fragment_model::stage(state,writes,event as i32,fragment_model::commit); } fragment_model::commit(state,writes); var image:fragment_model::State[1]=[state]; var html:u8[>..]=[]; fragment_model::html(html,state); assert(write_file(argv[1],to_bytes(image))); assert(write_file(argv[2],html)); }\n`);
const native = path.join(out, 'fixture');
execFileSync(path.join(root, 'scripts/goose'), ['build', '--debug', '-o', native, fixture], {cwd: out, stdio: 'inherit'});
const state = path.join(out, 'native-state.bin');
const html = path.join(out, 'native.html');
execFileSync(native, [state, html], {cwd: out});
const updatedState = path.join(out, 'native-updated.bin');
const updatedHtml = path.join(out, 'native-updated.html');
execFileSync(native, [updatedState, updatedHtml, '0'], {cwd: out});
const rendered = readFileSync(html, 'utf8');
assert.equal((rendered.match(/<p /g) || []).length, 4);
assert.doesNotMatch(rendered, /Fragment/);
assert.match(rendered, /First sibling.*Nested sibling.*Another sibling/);
assert.match(rendered, />0</);
assert.match(readFileSync(updatedHtml, 'utf8'), />1</);

const tool = path.join(root, '.tools/goose-to-wasm-v2026.6-10-linux-x64');
const wasm = path.join(out, 'app.wasm');
execFileSync(path.join(tool, 'bin/goosew'), [path.join(out, 'client.goose'), '--stdlib', path.join(tool, 'stdlib-web'), '-O2', '-o', wasm], {cwd: root, stdio: 'inherit'});
const module = new WebAssembly.Module(readFileSync(wasm));
const initial = readFileSync(state);
const updated = readFileSync(updatedState);
const runtimeState = {memory: null, memory64: false, reserve: null};
const memoryAccess = createMemoryAccess(runtimeState);
let imagePointer = 0;
const writes = [];
const imports = {
    goose: createGooseImports(memoryAccess, {writeStdout() {}, writeStderr() {}}),
    env: {
        host_copy_frame_v1(...args) { const destination = memoryAccess.readSliceView(args); if (destination.len < initial.length) return 0n; destination.view.set(initial); imagePointer = Number(destination.ptr); return BigInt(initial.length); },
        host_text(id, ...bytes) { writes.push({id: Number(id), text: memoryAccess.readSliceUtf8(bytes).text}); }, host_attribute() {}, host_property() {}, host_schedule_flush() {}, host_remove() {},
    },
};
const instance = new WebAssembly.Instance(module, imports);
runtimeState.memory = instance.exports.memory;
runtimeState.reserve = instance.exports['goose.reserve'];
instance.exports._start();
assert(instance.exports.resume());
assert.deepEqual(Buffer.from(new Uint8Array(runtimeState.memory.buffer, imagePointer, initial.length)), initial);
instance.exports.event(0); instance.exports.flush();
assert.deepEqual(Buffer.from(new Uint8Array(runtimeState.memory.buffer, imagePointer, initial.length)), updated);
assert.deepEqual(writes, [{id: 0, text: '1'}]);
console.log('PASS fragments preserve sibling order, omit wrapper DOM nodes, and execute native/Wasm event parity');
