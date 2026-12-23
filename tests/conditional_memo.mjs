import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';

const root = new URL('../', import.meta.url);
const wasm = readFileSync(new URL('build/conditional-memo/app.wasm', root));
const image = readFileSync(new URL('build/conditional-memo/state.bin', root));
const memoryState = {memory:null, memory64:false, reserve:null};
const mem = createMemoryAccess(memoryState);
let pointer = 0;
const imports = {
  goose: createGooseImports(mem, {
    writeStdout(){},
    writeStderr(bytes){ throw Error(new TextDecoder().decode(bytes)); },
  }),
  env: {
    host_copy_frame_v1(...args) {
      const destination = mem.readSliceView(args);
      if (image.length > destination.len) return 0n;
      destination.view.set(image);
      return BigInt(image.length);
    },
    host_text(){}, host_attribute(){}, host_property(){},
    host_remove(){}, host_schedule_flush(){},
  },
};
const api = new WebAssembly.Instance(new WebAssembly.Module(wasm), imports).exports;
memoryState.memory = api.memory;
memoryState.reserve = api['goose.reserve'];
api._start();
assert.equal(api.resume(), 1);
assert.equal(api.memo_evaluation_count(), 0n);
api.event(1);
api.flush();
assert.equal(api.memo_evaluation_count(), 0n);
api.event(0);
api.flush();
assert.equal(api.memo_evaluation_count(), 1n);
console.log('PASS Wasm counter proves inactive branch skips memo evaluation');
