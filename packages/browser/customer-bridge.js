// Browser capabilities and event bindings. State, decoding, joins and UI decisions are Goose.
import { createGooseImports } from './vendor/runtime.js';
import { createMemoryAccess } from './vendor/memory.js';
import { createMathImports } from './vendor/math.js';

export async function createCustomer(source, image, { document: dom = globalThis.document, fetch: fetcher = globalThis.fetch } = {}) {
  const state = { memory: null, memory64: false, reserve: null };
  const mem = createMemoryAccess(state);
  const pending = new Set();
  const trace = [];
  const metrics = { copies: 0, copiedBytes: 0, domWrites: 0, ignoredErrors: [] };
  let body = new Uint8Array();
  let api;
  let listeners;
  const runtime = createGooseImports(mem, {
    writeStdout: b => console.log(new TextDecoder().decode(b)),
    writeStderr: b => console.error(new TextDecoder().decode(b)),
  });
  function deliver(generation, slot, status, bytes) {
    body = bytes;
    try { api.task_completed(generation, slot, status); }
    finally { body = new Uint8Array(); }
  }
  async function responseBytes(response, controller) {
    // Read incrementally so an untrusted response cannot allocate an unbounded arrayBuffer.
    if (!response.body) return new Uint8Array();
    const reader = response.body.getReader();
    const chunks = [];
    let size = 0;
    try {
      for (;;) {
        const { done, value } = await reader.read();
        if (done) break;
        size += value.byteLength;
        if (size > 16384) { controller.abort(); await reader.cancel(); throw Error('Response exceeds 16 KiB'); }
        chunks.push(value);
      }
    } finally { reader.releaseLock(); }
    const bytes = new Uint8Array(size);
    let offset = 0;
    for (const chunk of chunks) { bytes.set(chunk, offset); offset += chunk.length; }
    return bytes;
  }
  const imports = { goose: runtime, env: {
    ...createMathImports(mem),
    host_copy_snapshot(pointer, size) {
      if (Number(size) !== image.byteLength) return 0;
      new Uint8Array(state.memory.buffer, Number(pointer), image.byteLength).set(image);
      metrics.copies++; metrics.copiedBytes += image.byteLength;
      return 1;
    },
    host_body(control) { mem.appendBuilder(control, body); },
    host_text(...args) {
      const selector = mem.readSliceUtf8(args);
      const text = mem.readSliceUtf8(args, selector.next).text;
      const target = dom.querySelector(selector.text);
      if (!target) throw Error(`Missing target ${selector.text}`);
      // Avoid repeated writes when an accepted partial completion retains the old view.
      if (target.textContent !== text) { target.textContent = text; metrics.domWrites++; }
    },
    host_remove(...args) {
      listeners?.abort();
      dom.querySelector(mem.readSliceUtf8(args).text)?.remove();
    },
    task_cancel() { for (const controller of pending) controller.abort(); },
    task_start(generation, slot, ...args) {
      const url = mem.readSliceUtf8(args).text;
      const controller = new AbortController();
      pending.add(controller);
      const record = { generation, slot, url, started: performance.now() };
      trace.push(record);
      (async () => {
        let status = 0;
        let bytes = new Uint8Array();
        try {
          const response = await fetcher(url, { signal: controller.signal });
          status = response.status;
          bytes = await responseBytes(response, controller);
        } catch (error) { record.error = error.name; status = 0; }
        finally { pending.delete(controller); record.finished = performance.now(); record.status = status; }
        deliver(generation, slot, status, bytes);
      })().catch(error => {
        metrics.ignoredErrors.push(String(error));
        console.error(error);
        globalThis.dispatchEvent?.(new CustomEvent('goose-error', { detail: String(error) }));
      });
      return 1;
    },
  } };
  const result = source instanceof WebAssembly.Module
    ? { instance: new WebAssembly.Instance(source, imports) }
    : await WebAssembly.instantiateStreaming(await fetcher(source), imports);
  api = result.instance.exports;
  state.memory = api.memory;
  state.reserve = api['goose.reserve'];
  api._start();
  const accepted = Boolean(api.resume());
  return { accepted, exports: api, metrics, trace, deliver, memory: state.memory,
    pending: () => pending.size,
    dispose() { api.dispose(); },
    bind() {
      if (!accepted) throw Error('Cannot bind rejected state');
      if (listeners) return;
      listeners = new AbortController();
      const options = { signal: listeners.signal };
      dom.querySelector('#customer-selection').addEventListener('change', e => api.select(Number(e.target.value)), options);
      dom.querySelector('#customer-refresh').addEventListener('click', () => api.refresh(), options);
      dom.querySelector('#customer-remove').addEventListener('click', () => api.dispose(), options);
      globalThis.addEventListener?.('pagehide', event => { if (!event.persisted) api.dispose(); }, options);
      const chosen = Number(dom.querySelector('#customer-selection').value);
      if (chosen !== api.current_selection()) api.select(chosen);
    },
  };
}

if (globalThis.document?.getElementById('customer-state')) {
  try {
    const encoded = atob(document.getElementById('customer-state').textContent.trim());
    const image = Uint8Array.from(encoded, c => c.charCodeAt(0));
    const app = await createCustomer('/customer.wasm', image);
    if (!app.accepted) throw Error('Customer state rejected');
    app.bind();
    globalThis.gooseCustomer = app;
    document.getElementById('customer-boot').textContent = 'Wasm resumed';
  } catch (error) {
    globalThis.gooseCustomerError = String(error);
    document.getElementById('customer-boot').textContent = `Load failed: ${error.message}`;
    throw error;
  }
}
