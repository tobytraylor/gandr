import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';

const dir = new URL('../build/callback-argument-snapshot/', import.meta.url);
const wasm = readFileSync(new URL('app.wasm', dir));
const image = readFileSync(new URL('state.bin', dir));
const state = {memory: null, memory64: false, reserve: null};
const mem = createMemoryAccess(state);
const writes = [];
const imports = {
  goose: createGooseImports(mem, {writeStdout() {}, writeStderr(bytes) { throw Error(new TextDecoder().decode(bytes)); }}),
  env: {
    host_copy_frame_v1(...args) {
      const destination = mem.readSliceView(args);
      if (image.length > destination.len) return 0n;
      destination.view.set(image);
      return BigInt(image.length);
    },
    host_text(id, ...args) { writes.push([Number(id), mem.readSliceUtf8(args).text]); },
    host_attribute() {}, host_class() {}, host_property() {}, host_remove() {}, host_schedule_flush() {},
  },
};
const api = new WebAssembly.Instance(new WebAssembly.Module(wasm), imports).exports;
state.memory = api.memory;
state.reserve = api['goose.reserve'];
api._start();
assert.equal(api.resume(), 1);
assert.deepEqual(writes, []);
assert.notEqual(api.event(0), 0n);
assert.notEqual(api.flush(), 0n);
assert.deepEqual(writes, [[0, '1'], [1, '0']], 'callback receives the entry value, not the post-flush value');
assert.equal(Number(api.read(0)), 1);
assert.equal(Number(api.read(1)), 0);
writes.length = 0;
assert.notEqual(api.event(2), 0n);
assert.notEqual(api.flush(), 0n);
assert.deepEqual(writes, [[2, 'after'], [2, 'after-again'], [3, 'before π 🪿'], [4, 'before π 🪿']], 'owned UTF-8 callback argument is snapshotted before flush');
writes.length = 0;
assert.notEqual(api.event(3), 0n);
assert.notEqual(api.flush(), 0n);
assert.deepEqual(writes, [[5, '5'], [6, '4']], 'record callback argument is snapshotted before flush');
writes.length = 0;
assert.notEqual(api.event(1), 0n, 'a repeated callback receives the new entry value');
assert.notEqual(api.flush(), 0n);
assert.deepEqual(writes, [[0, '2'], [0, '3'], [1, '1'], [1, '2']], 'two callback calls in one event use independent block-local snapshots');
writes.length = 0;
assert.notEqual(api.event(4), 0n);
assert.notEqual(api.flush(), 0n);
assert.deepEqual(writes, [[2, 'after'], [2, 'after-again'], [3, 'literal π 🪿'], [4, 'literal π 🪿']], 'literal UTF-8 is owned once and remains valid as a returned flush value');
writes.length = 0;
assert.notEqual(api.event(5), 0n); api.flush();
assert.deepEqual(writes, [[7, 'true'], [8, 'false']], 'boolean storage is restored as a logical value after snapshotting');
writes.length = 0;
assert.notEqual(api.event(5), 0n); api.flush();
assert.deepEqual(writes, [[7, 'false'], [8, 'true']], 'a repeated boolean call snapshots its current entry value');
writes.length = 0;
api.dispose();
assert.equal(api.event(0), 0n);
assert.equal(api.flush(), 0n);
assert.deepEqual(writes, []);
console.log('PASS callback argument snapshot native/Wasm, repeated event and disposal proof');
