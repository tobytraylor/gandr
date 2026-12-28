import { createGooseImports } from '../../../packages/browser/vendor/runtime.js';
import { createMemoryAccess } from '../../../packages/browser/vendor/memory.js';

// Copy into the final typed Goose object; no per-field decoder or object graph.
export async function restoreGoose(source, image, { document: dom = globalThis.document } = {}) {
  const state = { memory: null, memory64: false, reserve: null };
  const mem = createMemoryAccess(state);
  const metrics = { copiedBytes: 0, copies: 0, copyMs: 0, restoreMs: 0, domWrites: 0, appendedNodes: 0 };
  let exportedImage;
  const runtime = createGooseImports(mem, {
    writeStdout: b => console.log(new TextDecoder().decode(b)),
    writeStderr: b => console.error(new TextDecoder().decode(b)),
  });
  const imports = { goose: runtime, env: {
    host_copy_state(pointer, expectedSize) {
      if (image.byteLength !== Number(expectedSize)) return 0;
      const start = performance.now();
      new Uint8Array(state.memory.buffer, Number(pointer), image.byteLength).set(image);
      metrics.copyMs += performance.now() - start;
      metrics.copies++;
      metrics.copiedBytes += image.byteLength;
      return 1;
    },
    host_text(...args) {
      const selector = mem.readSliceUtf8(args);
      const text = mem.readSliceUtf8(args, selector.next);
      dom.querySelector(selector.text).textContent = text.text;
      metrics.domWrites++;
    },
    host_append_item(id, quantity, ...args) {
      const label = mem.readSliceUtf8(args).text;
      const item = dom.createElement('li');
      item.dataset.itemId = String(id);
      const title = dom.createElement('span');
      title.textContent = label;
      const value = dom.createElement('strong');
      value.textContent = `× ${quantity}`;
      item.append(title, ' ', value);
      dom.querySelector('#resume-items').append(item);
      metrics.domWrites++;
      metrics.appendedNodes++;
    },
    host_state_bytes(...args) { exportedImage = mem.readSlice(args).bytes; },
  } };
  const result = source instanceof WebAssembly.Module
    ? { instance: new WebAssembly.Instance(source, imports) }
    : await WebAssembly.instantiateStreaming(await fetch(source), imports);
  const api = result.instance.exports;
  state.memory = api.memory;
  state.reserve = api['goose.reserve'];
  api._start();
  const start = performance.now();
  const accepted = Boolean(api.resume());
  metrics.restoreMs = performance.now() - start;
  return { accepted, exports: api, memory: state.memory, metrics,
    exportState() { api.export_state(); return exportedImage?.slice(); },
  };
}
