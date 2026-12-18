import { createGooseImports } from './vendor/runtime.js';
import { createMemoryAccess } from './vendor/memory.js';
import { createMathImports } from './vendor/math.js';

export async function createGraph(source, image, { document: dom = globalThis.document, fetch: fetcher = globalThis.fetch } = {}) {
  const state = { memory: null, memory64: false, reserve: null };
  const mem = createMemoryAccess(state);
  const operations = new Set();
  const trace = [];
  const metrics = { copies: 0, writes: 0, errors: [] };
  const listeners = new Map();
  let api, body = new Uint8Array();
  const runtime = createGooseImports(mem, {
    writeStdout: b => console.log(new TextDecoder().decode(b)),
    writeStderr: b => console.error(new TextDecoder().decode(b)),
  });
  function deliver(scope, epoch, node, status, bytes) {
    body = bytes;
    try { api.graph_completed(scope, epoch, node, status); }
    finally { body = new Uint8Array(); }
  }
  async function read(response, controller) {
    if (!response.body) return new Uint8Array();
    const reader = response.body.getReader();
    let size = 0;
    const chunks = [];
    try {
      for (;;) {
        const { done, value } = await reader.read();
        if (done) break;
        size += value.length;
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
      if (Number(size) !== image.length) return 0;
      new Uint8Array(state.memory.buffer, Number(pointer), image.length).set(image);
      metrics.copies++;
      return 1;
    },
    host_body(control) { mem.appendBuilder(control, body); },
    host_text(...args) {
      const selector = mem.readSliceUtf8(args);
      const text = mem.readSliceUtf8(args, selector.next).text;
      const node = dom.querySelector(selector.text);
      if (!node) throw Error(`Missing target ${selector.text}`);
      if (node.textContent !== text) { node.textContent = text; metrics.writes++; }
    },
    host_remove(...args) {
      const selector = mem.readSliceUtf8(args).text;
      listeners.get(selector)?.abort();
      dom.querySelector(selector)?.remove();
    },
    graph_cancel(scope) { for (const op of operations) if (op.scope === scope) op.controller.abort(); },
    graph_start(scope, epoch, node, ...args) {
      const url = mem.readSliceUtf8(args).text;
      const controller = new AbortController();
      const op = { scope, controller };
      operations.add(op);
      const record = { scope, epoch, node, url, started: performance.now() };
      trace.push(record);
      (async () => {
        let status = 0, bytes = new Uint8Array();
        try {
          const response = await fetcher(url, { signal: controller.signal });
          status = response.status;
          bytes = await read(response, controller);
        } catch (error) { record.error = error.name; status = 0; }
        finally { operations.delete(op); record.finished = performance.now(); record.status = status; }
        deliver(scope, epoch, node, status, bytes);
      })().catch(error => { metrics.errors.push(String(error)); console.error(error); });
      return 1;
    },
  } };
  const result = source instanceof WebAssembly.Module ? { instance: new WebAssembly.Instance(source, imports) }
    : await WebAssembly.instantiateStreaming(await fetcher(source), imports);
  api = result.instance.exports;
  state.memory = api.memory;
  state.reserve = api['goose.reserve'];
  api._start();
  const accepted = Boolean(api.resume());
  let bound = false;
  return { accepted, exports: api, trace, metrics, memory: state.memory, deliver,
    pending(scope) { return [...operations].filter(op => scope === undefined || op.scope === scope).length; },
    dispose() { api.dispose_main(); api.dispose_probe(); },
    bind() {
      if (!accepted || bound) return;
      bound = true;
      const main = new AbortController(), probe = new AbortController();
      listeners.set('#graph-view', main); listeners.set('#probe-view', probe);
      const on = (id, event, fn, signal) => dom.querySelector(id).addEventListener(event, fn, { signal });
      on('#graph-selection', 'change', e => api.select(Number(e.target.value)), main.signal);
      on('#graph-refresh', 'click', () => api.refresh(), main.signal);
      on('#graph-remove', 'click', () => api.dispose_main(), main.signal);
      on('#graph-probe-start', 'click', () => api.start_probe(), probe.signal);
      on('#graph-probe-remove', 'click', () => api.dispose_probe(), probe.signal);
      // Kept separate from component listeners so disposing one component cannot
      // remove the page-exit cleanup for the other.
      globalThis.addEventListener?.('pagehide', event => { if (!event.persisted) { api.dispose_main(); api.dispose_probe(); } });
      const chosen = Number(dom.querySelector('#graph-selection').value);
      if (chosen !== api.committed_customer()) api.select(chosen);
    },
  };
}

if (globalThis.document?.getElementById('graph-state')) {
  try {
    const text = atob(document.getElementById('graph-state').textContent.trim());
    const app = await createGraph('/graph.wasm', Uint8Array.from(text, c => c.charCodeAt(0)));
    if (!app.accepted) throw Error('Graph snapshot rejected');
    app.bind();
    globalThis.gooseGraph = app;
    document.getElementById('graph-boot').textContent = 'Wasm resumed';
  } catch (error) { globalThis.gooseGraphError = String(error); throw error; }
}
