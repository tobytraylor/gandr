import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import path from 'node:path';
import {fileURLToPath} from 'node:url';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
import {framePayload} from './frame_capture.mjs';

const root = path.dirname(fileURLToPath(import.meta.url));
const out = path.resolve(process.argv[2]);
const image = readFileSync(path.join(out, 'state.bin'));
const state = {memory: null, memory64: false, reserve: null};
const memory = createMemoryAccess(state);
let pointer = 0;
const text = new Map();
const imports = {
  goose: createGooseImports(memory, {writeStdout() {}, writeStderr(bytes) { throw new Error(new TextDecoder().decode(bytes)); }}),
  env: {
    host_copy_frame_v1(...args) {
      const destination = memory.readSliceView(args);
      if (image.length > destination.len) return 0n;
      destination.view.set(image);
      return BigInt(image.length);
    },
    host_text(id, ...args) { text.set(Number(id), memory.readSliceUtf8(args).text); },
    host_attribute() {}, host_class() {}, host_property() {}, host_remove() {}, host_schedule_flush() {},
  },
};
const api = new WebAssembly.Instance(new WebAssembly.Module(readFileSync(path.join(out, 'client.wasm'))), imports).exports;
state.memory = api.memory;
state.reserve = api['goose.reserve'];
api._start();
assert.equal(api.resume(), 1);
assert.equal(text.size, 0);
assert.notEqual(api.event(0), 0n);
assert.notEqual(api.flush(), 0n);
assert.equal(text.get(0), '3');
assert.equal(text.get(1), 'Locale.es');
const corrupted = Buffer.from(image);
framePayload(corrupted)[8] ^= 1; // schema payload byte, matching the standard resume-image guard.
const badState = {memory: null, memory64: false, reserve: null};
const badMemory = createMemoryAccess(badState);
const badImports = {
  goose: createGooseImports(badMemory, {writeStdout() {}, writeStderr(bytes) { throw new Error(new TextDecoder().decode(bytes)); }}),
  env: {
    host_copy_frame_v1(...args) {
      const destination = badMemory.readSliceView(args);
      if (corrupted.length > destination.len) return 0n;
      destination.view.set(corrupted);
      return BigInt(corrupted.length);
    },
    host_text() {}, host_attribute() {}, host_class() {}, host_property() {}, host_remove() {}, host_schedule_flush() {},
  },
};
const badApi = new WebAssembly.Instance(new WebAssembly.Module(readFileSync(path.join(out, 'client.wasm'))), badImports).exports;
badState.memory = badApi.memory;
badState.reserve = badApi['goose.reserve'];
badApi._start();
assert.equal(badApi.resume(), 0);
console.log('PASS actual Wasm enum-record event/flush update and corrupted-header rejection');
