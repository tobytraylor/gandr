// Browser capabilities for Goose, using the compiler project's actual ABI helpers.
// No UI state, JSON decoding, result joining, or reactive logic lives here.
import { createGooseImports } from './vendor/runtime.js';
import { createMemoryAccess } from './vendor/memory.js';
import { createMathImports } from './vendor/math.js';

export async function createBridge(source, { document: dom = globalThis.document, fetch: fetcher = globalThis.fetch } = {}) {
  const state = { memory: null, memory64: false, reserve: null };
  const mem = createMemoryAccess(state);
  const pending = new Set();
  const trace = [];
  let body = new Uint8Array();
  let instance;
  const runtime = createGooseImports(mem, {
    writeStdout: bytes => console.log(new TextDecoder().decode(bytes)),
    writeStderr: bytes => console.error(new TextDecoder().decode(bytes)),
  });
  function deliver(generation, slot, status, bytes) {
    body = bytes;
    try { instance.exports.receive(generation, slot, status); }
    finally { body = new Uint8Array(); }
  }
  const imports = { goose: runtime, env: {
    ...createMathImports(mem),
    host_text(...args) {
      const selector = mem.readSliceUtf8(args);
      const text = mem.readSliceUtf8(args, selector.next);
      const node = dom.querySelector(selector.text);
      if (!node) throw new Error(`Missing DOM target: ${selector.text}`);
      node.textContent = text.text;
    },
    host_now: () => performance.now(),
    host_body_size: () => BigInt(body.byteLength),
    host_body: control => mem.appendBuilder(control, body),
    host_cancel() { for (const controller of pending) controller.abort(); },
    host_fetch(generation, slot, ...args) {
      // Read and copy the URL while the Goose temporary is alive.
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
          bytes = new Uint8Array(await response.arrayBuffer());
        } catch (error) {
          record.error = error.name;
        } finally {
          pending.delete(controller);
          record.finished = performance.now();
          record.status = status;
        }
        // Host errors from Goose must surface; do not reinterpret them as HTTP errors.
        deliver(generation, slot, status, bytes);
      })().catch(error => {
        console.error(error);
        globalThis.dispatchEvent?.(new CustomEvent('goose-error', { detail: String(error) }));
      });
    },
  } };
  const result = source instanceof WebAssembly.Module
    ? { instance: new WebAssembly.Instance(source, imports), module: source }
    : await WebAssembly.instantiateStreaming(await fetcher(source), imports);
  instance = result.instance;
  state.memory = instance.exports.memory;
  state.reserve = instance.exports['goose.reserve'];
  instance.exports._start();
  return { exports: instance.exports, memory: state.memory, trace,
    pending: () => pending.size, deliver,
    dispose() { instance.exports.cancel(); },
  };
}

if (globalThis.document?.querySelector('[data-goose-app]')) {
  try {
    const app = await createBridge('./app.wasm');
    // Exposed for prototype verification and inspection in browser devtools.
    globalThis.goosePrototype = app;
    for (const button of document.querySelectorAll('[data-call]')) {
      button.addEventListener('click', () => {
        const fn = app.exports[button.dataset.call];
        button.dataset.arg === undefined ? fn() : fn(Number(button.dataset.arg));
      });
      button.disabled = false;
    }
    app.exports.initialize();
    document.querySelector('#boot').textContent = 'Goose Wasm loaded';
  } catch (error) {
    document.querySelector('#boot').textContent = `Load failed: ${error.message}`;
    throw error;
  }
}
