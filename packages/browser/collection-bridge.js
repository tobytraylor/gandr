// Generic browser capabilities for compiler-generated client collections.
// Identities, ordering, bindings and application operations are chosen in Goose.
import { createGooseImports } from './vendor/runtime.js';
import { createMemoryAccess } from './vendor/memory.js';

export async function createCollection(source, root = globalThis.document?.getElementById('main'), options = {}) {
  const state = { memory: null, memory64: false, reserve: null };
  const mem = createMemoryAccess(state);
  const fetcher = options.fetch || globalThis.fetch;
  const module = source instanceof WebAssembly.Module ? source
    : await WebAssembly.compileStreaming(await fetcher(source));
  const abort = new AbortController();
  let tasks;
  const rows = new Map();
  const nodes = new Map();
  let api, end, queued = false, disposed = false;
  const decoder = new TextDecoder();
  let rowTemplate, bindings, compiledBindings;
  let creationGeneration = 0n, collectionOnlyParent = false;
  function taskFailure(value) {
    if (disposed) return;
    disposed = true; queued = false; abort.abort(); tasks?.dispose();
    const error = value instanceof Error ? value : new Error(String(value));
    if (options.onError) options.onError(error);
    else console.error(error);
  }
  function taskResult(text) {
    let packet;
    try { packet = JSON.parse(text); }
    catch { taskFailure(new Error('Invalid collection task result')); return; }
    if (packet?.type === 'collection-row-error' && packet.unhandled === true) {
      taskFailure(new Error(`Async collection row ${packet.slot} failed (${packet.kind}:${packet.code})`));
    } else options.onResult?.(text);
  }
  if (WebAssembly.Module.imports(module).some(item => item.module === 'env' && item.name.startsWith('task_host_'))) {
    tasks = (await import('./task-bridge.js')).createTaskHost(mem, { fetch: fetcher, onResult: taskResult });
  }
  function releaseRows() {
    const rootTargets = nodes.get(-1);
    rows.clear(); nodes.clear(); nodes.set(-1, rootTargets);
  }
  function locate(tree, path) {
    for (const child of path) { tree = tree.children[child]; if (!tree) throw Error('Invalid compiled binding path'); }
    return tree;
  }
  function apply(node, name, value) {
    if (!name) node.textContent = value;
    else if (name === 'disabled' || name === 'hidden') node.toggleAttribute(name, value === 'true');
    else if (name === 'value' && 'value' in node) { if (node.value !== value) node.value = value; }
    else node.setAttribute(name, value);
  }
  function index(tree, slot) {
    const targets = new Map();
    if (tree.matches?.('[data-gx-node]')) targets.set(Number(tree.dataset.gxNode), tree);
    for (const node of tree.querySelectorAll('[data-gx-node]')) targets.set(Number(node.dataset.gxNode), node);
    nodes.set(slot, targets);
  }
  function target(slot, node) {
    const value = nodes.get(slot)?.get(node);
    if (!value) throw Error(`Missing collection binding ${slot}:${node}`);
    return value;
  }
  const imports = { goose: createGooseImports(mem, {
    writeStdout: bytes => console.log(new TextDecoder().decode(bytes)),
    writeStderr: bytes => console.error(new TextDecoder().decode(bytes)),
  }), env: {
    host_random() { return Math.random(); },
    host_collection_mount(...args) {
      root.innerHTML = mem.readSliceUtf8(args).text;
      index(root, -1);
      end = root.querySelector('[data-gx-end]');
      if (!end) throw Error('Missing generated collection boundary');
      collectionOnlyParent = end.parentNode.childNodes.length === 1;
    },
    host_collection_remove(slot, generation) {
      const row = rows.get(slot);
      if (!row || row.dataset.gxGeneration !== String(generation)) throw Error('Stale collection removal');
      nodes.delete(slot);
      row.remove(); rows.delete(slot);
    },
    host_collection_clear(generation, count) {
      if (generation !== creationGeneration || count < 2 || count !== rows.size) throw Error('Stale collection clear');
      const parent = end.parentNode;
      if (collectionOnlyParent && end === parent.lastChild && parent.childNodes.length === count + 1) {
        // This parent had no static siblings at mount. Only this collection
        // writes its children; scope identity/count guard the whole owned set.
        parent.replaceChildren(end);
      } else {
        let first = end;
        for (let i = 0; i < count; i++) {
          first = first.previousSibling;
          if (!first || rows.get(Number(first.dataset?.gxSlot)) !== first) throw Error('Collection clear crosses static content');
        }
        const range = document.createRange(); range.setStartBefore(first); range.setEndBefore(end);
        range.deleteContents();
      }
      releaseRows();
    },
    host_collection_remove_many(...args) {
      const { view: bytes } = mem.readSliceView(args);
      if (bytes.byteLength < 4) throw Error('Truncated collection removal packet');
      const packet = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
      const count = packet.getUint32(0, true), parent = end.parentNode;
      if (count < 2 || count > 20000 || bytes.byteLength !== 4 + count * 12) throw Error('Invalid collection removal count');
      if (count === rows.size) {
        const first = rows.get(packet.getUint32(4, true)); let cursor = first;
        // A complete ordered run proves uniqueness without allocating a Set or
        // a per-row removal array. No DOM changes occur until it all validates.
        for (let i = 0; i < count; i++) {
          const offset = 4 + i * 12, row = rows.get(packet.getUint32(offset, true));
          if (!row || row !== cursor || row.parentNode !== parent || row.dataset.gxGeneration !== String(packet.getBigInt64(offset + 4, true))) {
            throw Error('Invalid or stale complete collection removal');
          }
          cursor = row.nextSibling;
        }
        if (cursor !== end) throw Error('Collection removal crosses its boundary');
        if (first === parent.firstChild && end === parent.lastChild) parent.replaceChildren(end);
        else {
          const range = document.createRange(); range.setStartBefore(first); range.setEndBefore(end);
          range.deleteContents();
        }
        releaseRows(); return;
      }
      const removed = [], slots = new Set();
      // Validate every generation before detaching any DOM or binding state.
      for (let i = 0; i < count; i++) {
        const offset = 4 + i * 12, slot = packet.getUint32(offset, true);
        const generation = packet.getBigInt64(offset + 4, true), row = rows.get(slot);
        if (slots.has(slot) || !row || row.parentNode !== parent || row.dataset.gxGeneration !== String(generation)) {
          throw Error('Invalid or stale collection removal');
        }
        slots.add(slot); removed.push(row);
      }
      for (let i = 0; i < count; i++) {
        const first = removed[i]; let last = first;
        while (i + 1 < count && last.nextSibling === removed[i+1]) last = removed[++i];
        if (last === first) first.remove();
        else {
          const range = document.createRange(); range.setStartBefore(first); range.setEndAfter(last);
          range.deleteContents();
        }
      }
      for (const slot of slots) { rows.delete(slot); nodes.delete(slot); }
    },
    host_collection_template(...args) {
      if (rowTemplate) throw Error('Collection template already registered');
      const html = mem.readSliceUtf8(args), metadata = mem.readSliceUtf8(args, html.next);
      const range = document.createRange(); range.setStartBefore(end); range.collapse(true);
      const fragment = range.createContextualFragment(html.text);
      if (fragment.children.length !== 1) throw Error('Collection row requires one root element');
      const template = fragment.firstElementChild;
      const compiled = JSON.parse(metadata.text).map(([node, path, name, tag, row]) => {
        const indices = path === '' ? [] : path.split('/').map(Number);
        if (!Number.isSafeInteger(node) || node < 0 || typeof row !== 'boolean' || indices.some(i => !Number.isSafeInteger(i) || i < 0)) throw Error('Invalid compiled binding');
        if ((row ? locate(template, indices) : target(-1, node)).localName !== tag) throw Error('Compiled binding path disagrees with parsed HTML; use explicit valid element nesting');
        return { node, path: indices, name, row };
      });
      rowTemplate = template; compiledBindings = compiled; bindings = compiled.filter(binding => binding.row);
    },
    host_collection_clone(beforeSlot, ...args) {
      if (!rowTemplate) throw Error('Missing collection template');
      const before = beforeSlot < 0 ? end : rows.get(beforeSlot);
      if (!before || before.parentNode !== end?.parentNode) throw Error('Missing collection insertion point');
      // This view is borrowed only for this synchronous import; no Wasm re-entry.
      const { view: bytes } = mem.readSliceView(args);
      const packet = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
      let offset = 0;
      function number(width) {
        if (offset + width > packet.byteLength) throw Error('Truncated collection packet');
        const value = width === 8 ? packet.getBigInt64(offset, true) : packet.getUint32(offset, true);
        offset += width; return value;
      }
      const count = number(4), slots = new Set(), inserted = [];
      if (count < 1 || count > 128) throw Error('Invalid collection batch size');
      // Validate and decode the full packet before publishing any DOM or bindings.
      for (let i = 0; i < count; i++) {
        const slot = number(4), generation = number(8), values = [];
        if (generation <= 0n || rows.has(slot) || slots.has(slot)) throw Error('Invalid generated collection identity');
        slots.add(slot);
        for (const binding of bindings) {
          const length = number(4);
          if (length > packet.byteLength - offset) throw Error('Truncated collection value');
          values.push(decoder.decode(bytes.subarray(offset, offset + length))); offset += length;
        }
        inserted.push({ slot, generation, values });
      }
      if (offset !== packet.byteLength) throw Error('Trailing collection packet bytes');
      const fragment = document.createDocumentFragment();
      for (const record of inserted) {
        const row = rowTemplate.cloneNode(true), targets = new Map();
        row.dataset.gxSlot = String(record.slot); row.dataset.gxGeneration = String(record.generation);
        for (let i = 0; i < bindings.length; i++) {
          const binding = bindings[i];
          let node = targets.get(binding.node);
          if (!node) { node = locate(row, binding.path); targets.set(binding.node, node); }
          apply(node, binding.name, record.values[i]);
        }
        record.row = row; record.targets = targets; fragment.appendChild(row);
      }
      for (const record of inserted) {
        rows.set(record.slot, record.row); nodes.set(record.slot, record.targets);
        if (record.generation > creationGeneration) creationGeneration = record.generation;
      }
      end.parentNode.insertBefore(fragment, before);
    },
    host_collection_place(slot, generation, beforeSlot) {
      const before = beforeSlot < 0 ? end : rows.get(beforeSlot);
      if (!before || before.parentNode !== end?.parentNode) throw Error('Missing collection insertion point');
      const parent = end.parentNode, row = rows.get(slot);
      if (!row || row.dataset.gxGeneration !== String(generation)) throw Error('Stale collection move');
      if (row.nextSibling !== before) {
        const focused = document.activeElement;
        const selection = typeof focused?.selectionStart === 'number'
          ? [focused.selectionStart, focused.selectionEnd, focused.selectionDirection] : null;
        if (parent.moveBefore) parent.moveBefore(row, before);
        else parent.insertBefore(row, before);
        if (focused?.isConnected && document.activeElement !== focused) {
          focused.focus({ preventScroll: true });
          if (selection) focused.setSelectionRange(...selection);
        }
      }
    },
    host_collection_binding(slot, binding, ...args) {
      const descriptor = compiledBindings?.[binding];
      if (!descriptor || (slot === -1 ? descriptor.row : slot < 0 || !descriptor.row)) throw Error('Invalid collection binding scope');
      apply(target(slot, descriptor.node), descriptor.name, mem.readSliceUtf8(args).text);
    },
    host_schedule_flush() {
      if (queued || disposed) return;
      queued = true;
      queueMicrotask(() => { queued = false; if (!disposed) {
        if (tasks) tasks.run(() => api.flush()); else api.flush();
      } });
    },
  } };
  if (tasks) Object.assign(imports.env, tasks.imports);
  if (options.capabilities) {
    const extra = options.capabilities({ mem, root,
      resolveNode: (slot,node) => nodes.get(slot)?.get(node),
      isDisposed: () => disposed });
    for (const [name,capability] of Object.entries(extra)) {
      if (!name.startsWith('host_') || typeof capability !== 'function' || Object.hasOwn(imports.env,name)) {
        throw Error(`Invalid or conflicting collection capability: ${name}`);
      }
      imports.env[name] = capability;
    }
  }
  try {
    api = new WebAssembly.Instance(module, imports).exports;
    state.memory = api.memory; state.reserve = api['goose.reserve'];
    api._start();
    if (tasks && !disposed) tasks.attach(api, { ...options.clockOptions, onError: taskFailure });
  } catch (error) {
    abort.abort();
    try { if (tasks?.clock) tasks.dispose(); else api?.dispose?.(); } catch {}
    throw error;
  }
  root.addEventListener('click', event => {
    const action = event.target.closest('[data-gx-click]');
    if (!action || !root.contains(action)) return;
    const owner = action.closest('[data-gx-slot]');
    const id = Number(action.dataset.gxClick), slot = owner ? Number(owner.dataset.gxSlot) : -1;
    const generation = owner ? BigInt(owner.dataset.gxGeneration) : 0n;
    const errorEpoch = action.getAttribute('data-gx-error-generation');
    if (errorEpoch !== null) {
      if (!owner || typeof api.event_error !== 'function' || !/^[0-9]+$/.test(errorEpoch)) return;
      const epoch = BigInt(errorEpoch);
      if (epoch > 0x7fffffffffffffffn) return;
      if (tasks) tasks.run(() => api.event_error(id,slot,generation,epoch)); else api.event_error(id,slot,generation,epoch);
    } else if (tasks) tasks.run(() => api.event(id,slot,generation)); else api.event(id,slot,generation);
  }, { signal: abort.signal });
  root.addEventListener('input', event => {
    const action = event.target.closest?.('[data-gx-input]');
    if (!action || !root.contains(action)) return;
    const owner = action.closest('[data-gx-slot]');
    const id = Number(action.dataset.gxInput), slot = owner ? Number(owner.dataset.gxSlot) : -1;
    const generation = owner ? BigInt(owner.dataset.gxGeneration) : 0n;
    if (tasks) tasks.run(() => api.event(id,slot,generation)); else api.event(id,slot,generation);
  }, { signal: abort.signal });
  return { exports: api, memory: state.memory, trace: tasks?.trace || [], pending: tasks ? tasks.pending : () => 0,
    dispose() { disposed = true; queued = false; abort.abort();
      if (tasks?.clock) tasks.dispose(); else api.dispose();
      rows.clear(); nodes.clear(); root.replaceChildren(); },
  };
}
