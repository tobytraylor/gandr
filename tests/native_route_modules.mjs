// Same generated client as the route module; resume the actual HTTP state bytes.
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
const [wasmPath, htmlPath, countText, multiplierText] = process.argv.slice(2);
const count = Number(countText), multiplier = Number(multiplierText);
const html = readFileSync(htmlPath, 'utf8');
const match = html.match(/<script id="solid-state"[^>]*>([A-Za-z0-9+/=]+)<\/script>/);
assert.ok(match, 'HTTP response contains native state');
const image = Buffer.from(match[1], 'base64');
const state = {memory: null, memory64: false, reserve: null};
const access = createMemoryAccess(state);
const goose = createGooseImports(access, {
  writeStdout() {}, writeStderr(bytes) {throw Error(new TextDecoder().decode(bytes));},
});
const env = {
  host_copy_frame_v1(...args) {
    const destination=access.readSliceView(args);
    assert.ok(destination.len >= image.length);
    destination.view.set(image); return BigInt(image.length);
  },
  host_text() {}, host_attribute() {}, host_class() {}, host_property() {}, host_remove() {}, host_schedule_flush() {},
};
const {instance} = await WebAssembly.instantiate(readFileSync(wasmPath), {goose, env});
state.memory = instance.exports.memory; state.reserve = instance.exports['goose.reserve'];
assert.equal(instance.exports.resume(), 1);
assert.equal(Number(instance.exports.read(0)), count);
assert.equal(Number(instance.exports.read(1)), count * multiplier);
assert.notEqual(Number(instance.exports.event(0)), 0);
assert.notEqual(Number(instance.exports.flush()), 0);
assert.equal(Number(instance.exports.read(0)), count + 1);
assert.equal(Number(instance.exports.read(1)), (count + 1) * multiplier);
console.log('PASS exact HTTP state resumes and updates with matching route Wasm');
