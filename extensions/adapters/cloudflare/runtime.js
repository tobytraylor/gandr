// Provider host capabilities only. Routing, task graphs and codecs run in Goose.
import { createMemoryAccess } from '../../../packages/browser/vendor/memory.js';
import { createGooseImports } from '../../../packages/browser/vendor/runtime.js';

const encoder = new TextEncoder();
const mimeTypes = ['text/plain; charset=utf-8', 'text/html; charset=utf-8',
  'text/javascript; charset=utf-8', 'application/wasm', 'text/css; charset=utf-8',
  'application/octet-stream', 'application/json; charset=utf-8'];

async function readBounded(request, limit) {
  if (!request.body) return new Uint8Array();
  const reader = request.body.getReader(), chunks = [];
  let size = 0;
  try {
    for (;;) {
      const { done, value } = await reader.read();
      if (done) break;
      size += value.byteLength;
      if (size > limit) { await reader.cancel(); throw new RangeError('Body limit'); }
      chunks.push(value);
    }
  } finally { reader.releaseLock(); }
  const result = new Uint8Array(size);
  let offset = 0;
  for (const value of chunks) { result.set(value, offset); offset += value.length; }
  return result;
}

/** A Worker-local instance services request-owned Goose frames on one thread. */
export function createWasmServer(module, { timeout = 15000, io = console, files = new Map(), subrequest, frameLimits = {} } = {}) {
  const state = { memory: null, memory64: false, reserve: null };
  const mem = createMemoryAccess(state), contexts = new Map();
  const rootSlots = new Map();
  let api, nextId = 0n, poisoned = false, roots = 0;
  const sharedEnv = {
    gs_os_read_file(...args) {
      const input = mem.readSliceUtf8(args), file = files.get(input.text);
      if (file === undefined) return 0;
      mem.appendBuilder(args[input.next], file); return 1;
    },
    r_now() { return BigInt(Date.now()); },
  };
  for (const name of ['worker_input', 'r_request_body', 'r_reply_type', 'r_stream_begin',
    'r_stream_write', 'r_stream_end', 'r_stream_abort', 'r_cancel', 'r_timer', 'r_get']) {
    sharedEnv[name] = (id, ...args) => contexts.get(id)?.imports[name](id, ...args) ?? (name.startsWith('r_stream') ? -1 : 0);
  }
  async function dispatch(request, depth = 0, lifecycle = {}) {
    const url = new URL(request.url), rpc = url.pathname.startsWith('/_gsx/rpc/');
    if (depth > 1) return new Response('Subrequest limit', { status: 508 });
    if (rpc && (request.method !== 'POST' || request.headers.get('X-GSX-RPC') !== '1' ||
        request.headers.get('Origin') !== url.origin ||
        request.headers.get('Content-Type')?.split(';')[0].trim() !== 'application/octet-stream')) {
      return new Response('Invalid RPC request', { status: 403 });
    }
    if (!rpc && !['GET', 'HEAD'].includes(request.method)) return new Response('Method not allowed', { status: 405 });
    let body;
    try { body = await readBounded(request, 16384); }
    catch { return new Response('Request body too large', { status: 413 }); }
    if (poisoned) return new Response('Server instance unavailable', { status: 503 });
    const group = url.pathname.slice(0, url.pathname.lastIndexOf('/'));
    const capacity = frameLimits[group] || 4;
    const slots = rootSlots.get(group) || new Set();
    if (contexts.size >= 32 || (depth === 0 && (roots >= 8 || slots.size >= capacity))) return new Response('Server admission full', { status: 503 });
    let id;
    do { id = ++nextId; } while (depth === 0 && slots.has(Number(id % BigInt(capacity))));
    if (depth === 0) { slots.add(Number(id % BigInt(capacity))); rootSlots.set(group, slots); roots++; }
    lifecycle.started = true;
    const jobs = new Map();
    const path = encoder.encode(url.pathname + url.search);
    let completion = new Uint8Array(), done = false, running = false, deferred = false;
    let streaming = false, controller, writableQueued = false;
    let settle;
    const response = new Promise(resolve => { settle = resolve; });
    const text = bytes => new TextDecoder().decode(bytes);
    function cancel(tag) {
      const job = jobs.get(tag);
      if (!job) return;
      jobs.delete(tag); job.cancel();
    }
    function close() {
      if (done) return;
      done = true;
      for (const tag of jobs.keys()) cancel(tag);
      clearTimeout(deadline);
      request.signal.removeEventListener('abort', aborted);
      if (depth === 0) { slots.delete(Number(id % BigInt(capacity))); roots--; if (!slots.size) rootSlots.delete(group); }
      lifecycle.close?.();
      // Host imports can reply while Goose is still on the execution stack.
      if (running) deferred = true;
      else { if (!poisoned) api?.dispose(id); contexts.delete(id); }
    }
    function finish(status, bytes, mime = 0) {
      if (done) return 0;
      if (streaming) { controller.error(new Error('Response aborted')); close(); return 0; }
      settle(new Response(request.method === 'HEAD' ? null : bytes, { status,
        headers: { 'Content-Type': mimeTypes[mime] || mimeTypes[0], 'Cache-Control': 'no-store' } }));
      close(); return 1;
    }
    function run(action) {
      if (done) return;
      running = true;
      try { action(); }
      catch (error) {
        poisoned = true; io.error('Gandr server Wasm failed', String(error));
        for (const context of contexts.values()) context.fail();
      }
      finally {
        running = false;
        if (deferred) { deferred = false; try { if (!poisoned) api?.dispose(id); } catch (error) { poisoned = true; io.error(String(error)); } contexts.delete(id); }
      }
    }
    function deliver(tag, status, bytes) {
      if (done || !jobs.has(tag)) return;
      jobs.delete(tag); completion = bytes;
      try { run(() => api.complete(id, tag, status)); }
      finally { completion = new Uint8Array(); }
    }
    function writable() {
      if (done || writableQueued || !api || !streaming) return;
      writableQueued = true;
      queueMicrotask(() => { writableQueued = false; run(() => api.writable(id)); });
    }
    const aborted = () => finish(499, 'Request cancelled');
    const deadline = setTimeout(() => finish(504, 'Request deadline'), timeout);
    request.signal.addEventListener('abort', aborted, { once: true });
    const env = {
      gs_os_read_file(...args) {
        const input = mem.readSliceUtf8(args), file = files.get(input.text);
        if (file === undefined) return 0;
        mem.appendBuilder(args[input.next], file); return 1;
      },
      worker_input(_id, kind, out) { mem.appendBuilder(out, kind === 0 ? path : completion); },
      r_now() { return BigInt(Date.now()); },
      r_request_body(_id, out) { if (request.method !== 'POST') return 0; mem.appendBuilder(out, body); return 1; },
      r_reply_type(_id, status, mime, ...slice) { return finish(status, mem.readSlice(slice).bytes, mime); },
      r_stream_begin(_id, status, mime) {
        if (done || streaming || request.method === 'HEAD') return -1;
        streaming = true;
        const stream = new ReadableStream({
          start(value) { controller = value; },
          pull() { writable(); },
          cancel() { close(); },
        }, { highWaterMark: 65536, size: chunk => chunk.byteLength });
        settle(new Response(stream, { status, headers: {
          'Content-Type': mimeTypes[mime] || mimeTypes[0],
          'Cache-Control': 'no-store, no-transform', 'Content-Encoding': 'identity',
        } }));
        return 1;
      },
      r_stream_write(_id, ...slice) {
        if (done || !streaming) return -1;
        const bytes = mem.readSlice(slice).bytes;
        if (bytes.byteLength > 16384) return -1;
        if (controller.desiredSize < bytes.byteLength) return 0;
        controller.enqueue(bytes); return 1;
      },
      r_stream_end() {
        if (done || !streaming) return -1;
        controller.close(); close(); return 1;
      },
      r_stream_abort() { if (!done) { if (streaming) controller.error(new Error('Response aborted')); else settle(new Response('Response aborted', { status: 502 })); close(); } return 1; },
      r_cancel(_id, tag) { cancel(tag); return 1; },
      r_timer(_id, tag, delay) {
        if (done || jobs.has(tag) || jobs.size >= 64) return 0;
        const milliseconds = Number(delay);
        if (!Number.isSafeInteger(milliseconds) || milliseconds < 0 || milliseconds > timeout) return 0;
        const timer = setTimeout(() => deliver(tag, 200, new Uint8Array()), milliseconds);
        jobs.set(tag, { cancel: () => clearTimeout(timer) }); return 1;
      },
      r_get(_id, tag, _port, ...slice) {
        if (done || jobs.has(tag) || jobs.size >= 64) return 0;
        const target = mem.readSliceUtf8(slice).text;
        if (!target.startsWith('/') || target.startsWith('//')) return 0;
        const controller = new AbortController();
        jobs.set(tag, { cancel: () => controller.abort() });
        // A native loopback capability becomes an in-process Worker subrequest.
        // No public-network fetch, recursive Worker billing or JS application logic.
        Promise.resolve().then(async () => {
          const child = new Request(new URL(target, url), { signal: controller.signal });
          const result = subrequest ? await subrequest(child, depth + 1) : await dispatch(child, depth + 1);
          const bytes = await readBounded(result, 16384);
          deliver(tag, result.status, bytes);
        }).catch(() => deliver(tag, 0, new Uint8Array()));
        return 1;
      },
    };
    contexts.set(id, { imports: env, fail: () => finish(500, 'Server execution failed') });
    try {
      if (!api) {
        const goose = createGooseImports(mem, {
          writeStdout: bytes => io.log(text(bytes)), writeStderr: bytes => io.error(text(bytes)),
        }, { contained: true });
        api = new WebAssembly.Instance(module, { goose, env: sharedEnv }).exports;
        state.memory = api.memory; state.reserve = api['goose.reserve'];
        run(() => api._start());
      }
      run(() => api.request(id));
      if (request.signal.aborted) aborted();
    } catch (error) { io.error(String(error)); finish(500, 'Server initialization failed'); }
    return response;
  }
  return { fetch: (request, depth = 0, lifecycle = {}) => dispatch(request, depth, lifecycle),
    statistics: () => ({ active: contexts.size, roots,
      memoryBytes: state.memory?.buffer.byteLength || 0, poisoned }) };
}

/** Provider routing over build-generated endpoint tables, never authored logic. */
export function createWasmRouter(entries) {
  const servers = entries.map(entry => ({ ...entry,
    server: createWasmServer(entry.module, { frameLimits: entry.frameLimits, subrequest: (request, depth) => route(request, depth) }),
  }));
  async function route(request, depth = 0) {
    if (depth > 4) return new Response('Subrequest limit', { status: 508 });
    const path = new URL(request.url).pathname;
    const entry = servers.find(item => item.paths.includes(path) || item.prefixes.some(prefix => path.startsWith(prefix)));
    if (!entry) return new Response('Not found', { status: 404 });
    return entry.server.fetch(request, depth);
  }
  return { fetch: request => route(request) };
}
