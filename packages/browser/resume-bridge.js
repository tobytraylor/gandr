import { createGooseImports } from './vendor/runtime.js';
import { createMemoryAccess } from './vendor/memory.js';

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

if (globalThis.document?.getElementById('goose-state')) {
  const status = document.getElementById('resume-status');
  try {
    const script = document.getElementById('goose-state');
    const started = performance.now();
    const encoded = atob(script.textContent.trim());
    const image = Uint8Array.from(encoded, c => c.charCodeAt(0));
    const base64Ms = performance.now() - started;
    const app = await restoreGoose('/resume.wasm', image);
    if (!app.accepted) throw new Error('Binary state rejected');
    document.getElementById('resume-increment').addEventListener('click', () => app.exports.increment());
    document.getElementById('resume-add').addEventListener('click', () => app.exports.add_item());
    app.metrics.base64DecodeMs = base64Ms;
    app.metrics.base64Characters = script.textContent.trim().length;
    globalThis.gooseResume = app;
    status.textContent = 'Resumed from binary';
    document.getElementById('resume-evidence').textContent =
      `${app.metrics.copiedBytes} bytes copied once into final Wasm state. ` +
      `No JSON decoding, client state initializer, or initial DOM rendering.`;
  } catch (error) {
    status.textContent = `Resumption failed: ${error.message}`;
    globalThis.gooseResumeError = error.message;
    throw error;
  }
}
