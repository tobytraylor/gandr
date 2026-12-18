import assert from 'node:assert/strict';
import {createCollectionCapabilities} from '../packages/browser/collection-capabilities.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';

function makeHarness({storage = new Map(), disposed = () => false} = {}) {
  if (storage instanceof Map) {
    const map = storage;
    storage = {getItem: key => map.has(key) ? map.get(key) : null, setItem: (key, value) => map.set(key, value), removeItem: key => map.delete(key)};
  }
  const state = {memory: new WebAssembly.Memory({initial: 1}), memory64: false};
  const mem = createMemoryAccess(state);
  let next = 32;
  const write = value => {
    const bytes = new TextEncoder().encode(value);
    const ptr = next; next += bytes.length + 1;
    new Uint8Array(state.memory.buffer, ptr, bytes.length).set(bytes);
    return {ptr, len: bytes.length, packed: BigInt(ptr) | (BigInt(bytes.length) << 32n)};
  };
  const slice = len => {
    const ptr = next; next += len + 1;
    return {ptr, len, packed: BigInt(ptr) | (BigInt(len) << 32n)};
  };
  const root = {
    querySelector(selector) {
      if (selector !== '[data-gx-node="7"]') return null;
      return {value: 'Renée <&> 🦆'};
    },
  };
  const caps = createCollectionCapabilities({mem, root, storage, isDisposed: disposed});
  return {state, mem, caps, write, slice};
}

function decode(state, target, length = target.len) {
  return new TextDecoder().decode(new Uint8Array(state.memory.buffer, target.ptr, Number(length)));
}

function checkInputAndStorage() {
  const h = makeHarness();
  const destination = h.slice(128);
  const copied = h.caps.host_input_value(-1, 7, destination.packed);
  assert.equal(copied, BigInt(new TextEncoder().encode('Renée <&> 🦆').length));
  assert.equal(decode(h.state, destination, copied), 'Renée <&> 🦆');

  const tooSmall = h.slice(2);
  const before = new Uint8Array(h.state.memory.buffer, tooSmall.ptr, tooSmall.len).slice();
  assert(h.caps.host_input_value(-1, 7, tooSmall.packed) < 0, 'short destination must return a negative errno');
  assert.deepEqual(new Uint8Array(h.state.memory.buffer, tooSmall.ptr, tooSmall.len), before);
  assert.equal(h.caps.host_input_value(-1, 99, destination.packed), -1n, 'unknown DOM node must be rejected');

  const key = h.write('todo-key');
  const value = h.write('東京 <&>');
  assert.equal(h.caps.host_storage_save(key.packed, value.packed), 1n);
  const loaded = h.slice(128);
  assert.equal(h.caps.host_storage_load(key.packed, loaded.packed), BigInt(new TextEncoder().encode('東京 <&>').length));
  const loadedLength = new TextEncoder().encode('東京 <&>').length;
  assert.equal(decode(h.state, loaded, loadedLength), '東京 <&>');
  assert.equal(h.caps.host_storage_delete(key.packed), 1n);
  assert.equal(h.caps.host_storage_load(key.packed, loaded.packed), 0n);
}

function checkScopeAndFailureGuards() {
  const storage = new Map([['key', 'value']]);
  const h = makeHarness({storage, disposed: () => true});
  const key = h.write('key');
  const out = h.slice(32);
  assert.equal(h.caps.host_input_value(-1, 7, out.packed), -1n);
  assert.equal(h.caps.host_input_set(-1, 7, key.packed), 0n);
  assert.equal(h.caps.host_storage_load(key.packed, out.packed), -1n);
  assert.equal(h.caps.host_storage_save(key.packed, key.packed), 0n);
  assert.equal(h.caps.host_storage_delete(key.packed), 0n);

  const quota = {
    getItem() { return null; },
    setItem() { throw new DOMException('quota', 'QuotaExceededError'); },
    removeItem() { throw new DOMException('denied', 'SecurityError'); },
  };
  const q = makeHarness({storage: quota});
  const qkey = q.write('key');
  assert.doesNotThrow(() => q.caps.host_storage_save(qkey.packed, qkey.packed));
  assert.doesNotThrow(() => q.caps.host_storage_delete(qkey.packed));
}

checkInputAndStorage();
checkScopeAndFailureGuards();
console.log('todo capability checks passed');
