// Generic capabilities: no signal values, derived formulas or application event logic.
import { createGooseImports } from './vendor/runtime.js';
import { createMemoryAccess } from './vendor/memory.js';

// Opt-in program output for trusted embedded previews, independent of app state.
function previewOutput(dom) {
  try {
    const view = dom.defaultView ?? globalThis;
    if (!view.frameElement?.hasAttribute('data-gandr-capture-output')) return null;
    const state = {text: '', truncated: false};
    const decoders = {stdout: new TextDecoder(), stderr: new TextDecoder()};
    view.gandrPreviewOutput = state;
    let pending = false;
    return (stream, bytes) => {
      state.text += decoders[stream].decode(bytes, {stream: true});
      if (state.text.length > 16384) { state.text = state.text.slice(-16384); state.truncated = true; }
      if (pending) return;
      pending = true;
      queueMicrotask(() => {
        pending = false;
        view.parent.postMessage({type: 'gandr:preview-output'}, view.location.origin);
      });
    };
  } catch { return null; }
}

function clickReplay(dom, root, enabled) {
  if (!enabled || !root?.addEventListener) return null;
  const queued=[]; let closed=false, dropped=0;
  const eligible=node => {
    if (!node || node.tagName!=='BUTTON' || node.dataset.gsClick===undefined || node.form) return false;
    for (const key of ['gsOwner','gsGeneration','gsComponent','gsComponentGeneration','gsRow','gsRowEnd']) if (node.dataset[key]!==undefined) return false;
    return root.contains(node);
  };
  const capture=event => {
    if (closed) return;
    const node=event.target?.closest?.('[data-gs-click]');
    if (!eligible(node)) return;
    if (queued.length>=32) { if (++dropped===1) console.warn('Gandr activation click queue is full (32); later clicks are ignored until activation.'); return; }
    queued.push({node,id:node.dataset.gsClick});
  };
  const lifetime=new AbortController();
  dom.addEventListener('click',capture,{capture:true,signal:lifetime.signal});
  globalThis.addEventListener?.('pagehide',()=>{closed=true;queued.length=0;lifetime.abort();},{once:true,signal:lifetime.signal});
  return { async replay(dispatch) { if(closed)return; closed=true;lifetime.abort();while(queued.length){const item=queued.shift();if(eligible(item.node)&&item.node.dataset.gsClick===item.id){dispatch(item.node);await Promise.resolve();}} }, fail(){closed=true;queued.length=0;lifetime.abort();}, dropped:()=>dropped };
}

export async function createSolid(source, image, { document: dom = globalThis.document, mountRoot = null,
  writeStdout = b => console.log(new TextDecoder().decode(b)), fetch:fetcher=(...args)=>(globalThis.gandrRoutePreload?.fetchAsset ?? globalThis.fetch)(...args), clockOptions={}, replayClicks=false, bindingUrl=null } = {}) {
  const state = { memory: null, memory64: false, reserve: null };
  const viewRoot = mountRoot || dom.querySelector('#solid-view');
  const scope = typeof viewRoot?.querySelector === 'function' ? viewRoot : dom;
  const replay=clickReplay(dom,scope,replayClicks);
  const mem = createMemoryAccess(state);
  let module;
  try { module=source instanceof WebAssembly.Module ? source : await WebAssembly.compileStreaming(await fetcher(source)); }
  catch(error) { replay?.fail(); throw error; }
  let tasks;
  try {
    const usesTasks=WebAssembly.Module.imports(module).some(item=>item.module==='env'&&item.name.startsWith('task_host_'));
    tasks=usesTasks ? (await import('./task-bridge.js')).createTaskHost(mem,{fetch:fetcher,onResult:text=>{const output=dom.querySelector('#solid-task-status');if(output)output.textContent=text;}})
      : {imports:{},run:action=>action(),dispose(){},pending:()=>0,trace:[],clock:null};
  } catch(error) { replay?.fail(); throw error; }
  const metrics = { copies: 0, textWrites: [], attributeWrites: [], classWrites: [], propertyWrites: [], rowWrites: [], branchWrites: [], refFailures: [], scheduledFlushes: 0, microtaskFlushes: 0, rejectedInputs: 0, deferredFocusEvents: 0, droppedFocusEvents: 0 };
  const captureOutput = previewOutput(dom);
  const runtime = createGooseImports(mem, {
    writeStdout: b => { writeStdout(b); captureOutput?.('stdout', b); },
    writeStderr: b => { console.error(new TextDecoder().decode(b)); captureOutput?.('stderr', b); },
  });
  let listeners;
  let inputPayload = null;
  const composing = new WeakSet(), deferredValues = new WeakMap(), composedValues = new WeakMap();
  function textControl(node) {
    const win=dom.defaultView ?? globalThis;
    return Boolean(node && ((win.HTMLTextAreaElement && node instanceof win.HTMLTextAreaElement) || (win.HTMLInputElement && node instanceof win.HTMLInputElement && ['text','search','email','password','number'].includes(node.type))));
  }
  function valueControl(node) {
    const win=dom.defaultView ?? globalThis;
    return textControl(node) || Boolean(node && ((win.HTMLSelectElement && node instanceof win.HTMLSelectElement && !node.multiple) || (win.HTMLInputElement && node instanceof win.HTMLInputElement && node.type==='radio')));
  }
  function setTextValue(node,value,id) {
    if(node.value===value)return;
    if(composing.has(node)){deferredValues.set(node,value);return;}
    const focused=dom.activeElement===node;
    const selection=focused && typeof node.selectionStart==='number'?[node.selectionStart,node.selectionEnd,node.selectionDirection]:null;
    node.value=value;
    if(selection && selection[0]!==null && selection[1]!==null)node.setSelectionRange(Math.min(selection[0],value.length),Math.min(selection[1],value.length),selection[2]??'none');
    metrics.propertyWrites.push({id,name:'value',value});
  }
  function sendText(node,key='gsInput',payload=node?.value) {
    if(!valueControl(node) || typeof api.event_text!=='function')throw Error('Generated text input lacks its typed ABI');
    const value=payload;
    for(let i=0;i<value.length;i++){
      const c=value.charCodeAt(i);
      if(c>=0xd800&&c<=0xdbff){const next=value.charCodeAt(++i);if(!(next>=0xdc00&&next<=0xdfff)){metrics.rejectedInputs++;return;}}
      else if(c>=0xdc00&&c<=0xdfff){metrics.rejectedInputs++;return;}
    }
    const bytes=new TextEncoder().encode(value);if(bytes.length>256){metrics.rejectedInputs++;return;}
    const id=Number(node.dataset[key]),generation=BigInt(node.dataset.gsComponentGeneration??0);
    inputPayload=bytes;try{tasks.run(()=>api.event_text(id,generation));}finally{inputPayload=null;}
  }
  let api, queued = false, closed = false, epoch = 0;
  // Mechanical range operations only. Goose chooses identities, generations and order.
  function rowRange(group, slot, generation) {
    const token = `${group}:${slot}:${generation}`;
    const start = scope.querySelector(`[data-gs-row="${token}"]`);
    const end = scope.querySelector(`[data-gs-row-end="${token}"]`);
    if (!start || !end || start.parentNode !== end.parentNode) throw Error(`Missing generated row ${token}`);
    const nodes = []; let node = start;
    while (node) { nodes.push(node); if (node === end) return { start, end, nodes }; node = node.nextSibling; }
    throw Error(`Invalid generated row range ${token}`);
  }
  // Branch anchors are emitted by the compiler.  This bridge only performs
  // mechanical DOM operations; branch ownership and scheduling stay in Goose.
  function branchRange(id) {
    const root = scope;
    const startMarker = `gs-branch:${id}:start`;
    const endMarker = `gs-branch:${id}:end`;
    const showComment = dom.defaultView?.NodeFilter?.SHOW_COMMENT ?? globalThis.NodeFilter?.SHOW_COMMENT ?? 128;
    if (typeof dom.createTreeWalker !== 'function') throw Error('Generated branch DOM walker is unavailable');
    const walker = dom.createTreeWalker(root, showComment);
    let start = null; let end = null; let node;
    while ((node = walker.nextNode())) {
      if (node.nodeValue === startMarker && !start) start = node;
      else if (node.nodeValue === endMarker) { end = node; break; }
    }
    if (!start || !end) throw Error(`Missing generated branch ${id}`);
    if (start.parentNode !== end.parentNode) throw Error(`Invalid generated branch parent ${id}`);
    let cursor = start.nextSibling;
    while (cursor && cursor !== end) cursor = cursor.nextSibling;
    if (cursor !== end) throw Error(`Invalid generated branch order ${id}`);
    return { start, end, parent: start.parentNode };
  }
  const imports = { goose: runtime, env: { ...tasks.imports,
    host_input_text(...args) {
      const destination=mem.readSliceView(args);
      if(!inputPayload || inputPayload.length>destination.len)return -1n;
      destination.view.set(inputPayload);return BigInt(inputPayload.length);
    },
    host_text_property(id,...args) {
      const name=mem.readSliceUtf8(args),value=mem.readSliceUtf8(args,name.next).text;
      const target=scope.querySelector(`[data-gs-node="${id}"]`);
      if(name.text!=='value'||!valueControl(target))throw Error(`Invalid generated text property ${id}`);
      setTextValue(target,value,id);
    },
    host_copy_frame_v1(...args) {
      const destination = mem.readSliceView(args);
      if (image.byteLength === 0 || image.byteLength > destination.len) return 0n;
      destination.view.set(image);
      metrics.copies++;
      return BigInt(image.byteLength);
    },
    host_text(id, ...args) {
      const text = mem.readSliceUtf8(args).text;
      const target = scope.querySelector(`[data-gs-text="${id}"]`);
      if (!target) throw Error(`Missing generated text binding ${id}`);
      if (target.textContent !== text) { target.textContent = text; metrics.textWrites.push({ id, text }); }
    },
    host_attribute(id, ...args) {
      const name = mem.readSliceUtf8(args);
      const value = mem.readSliceUtf8(args, name.next).text;
      const target = scope.querySelector(`[data-gs-node="${id}"]`);
      if (!target) throw Error(`Missing generated attribute binding ${id}`);
      if (name.text === 'disabled' || name.text === 'required' || name.text === 'hidden') {
        if (value === 'true') target.setAttribute(name.text, '');
        else target.removeAttribute(name.text);
      } else if (target.getAttribute(name.text) !== value) { target.setAttribute(name.text, value); }
      metrics.attributeWrites.push({ id, name: name.text, value });
    },
    host_class(id, ...args) {
      const name = mem.readSliceUtf8(args);
      const enabled = Number(args[name.next]) !== 0;
      const target = scope.querySelector(`[data-gs-node="${id}"]`);
      if (!target) throw Error(`Missing generated class binding ${id}`);
      for (const token of name.text.split(/[\t\n\f\r ]+/).filter(Boolean)) {
        if (target.classList.contains(token) !== enabled) {
          target.classList.toggle(token, enabled);
          metrics.classWrites.push({ id, name: token, value: enabled });
        }
      }
    },
    host_property(id, ...args) {
      const name = mem.readSliceUtf8(args);
      const value = Number(args[name.next]);
      if (name.text !== 'checked' || (value !== 0 && value !== 1)) throw Error(`Unsupported generated property ${name.text}`);
      const target = scope.querySelector(`[data-gs-node="${id}"]`);
      const Input = dom.defaultView?.HTMLInputElement ?? globalThis.HTMLInputElement;
      if (!target || !Input || !(target instanceof Input) || !['checkbox','radio'].includes(target.type)) {
        throw Error(`Missing generated checkbox property binding ${id}`);
      }
      const desired = value === 1;
      // Goose decides whether the binding changed. Apply its authoritative
      // property write; unrelated publications do not call this capability.
      if (target.checked !== desired) {
        target.checked = desired;
        metrics.propertyWrites.push({ id, name: name.text, value });
      }
    },
    host_row_remove(group, slot, generation) {
      for (const node of rowRange(group, slot, generation).nodes) node.remove();
      metrics.rowWrites.push({ kind: 'remove', group, slot, generation: String(generation) });
    },
    host_row_place(group, slot, generation, beforeSlot, ...args) {
      const html = mem.readSliceUtf8(args).text;
      const end = scope.querySelector(`[data-gs-list-end="${group}"]`);
      const before = beforeSlot < 0 ? end : scope.querySelector(`[data-gs-row^="${group}:${beforeSlot}:"]`);
      if (!end || !before || before.parentNode !== end.parentNode) throw Error('Missing generated list position');
      const parent = end.parentNode;
      if (html) {
        const range = dom.createRange(); range.setStartBefore(end); range.collapse(true);
        parent.insertBefore(range.createContextualFragment(html), before);
        rowRange(group, slot, generation);
        metrics.rowWrites.push({ kind: 'insert', group, slot, generation: String(generation) });
      } else {
        const row = rowRange(group, slot, generation);
        if (row.end.nextSibling === before) return;
        const focused = dom.activeElement;
        const selection = focused && typeof focused.selectionStart === 'number'
          ? [focused.selectionStart, focused.selectionEnd, focused.selectionDirection] : null;
        for (const node of row.nodes) {
          if (typeof parent.moveBefore === 'function') parent.moveBefore(node, before);
          else parent.insertBefore(node, before);
        }
        if (focused?.isConnected && dom.activeElement !== focused) {
          focused.focus({ preventScroll: true });
          if (selection) focused.setSelectionRange(...selection);
        }
        metrics.rowWrites.push({ kind: 'move', group, slot, generation: String(generation) });
      }
    },
    host_branch_remove(id) {
      const { start, end, parent } = branchRange(id);
      while (start.nextSibling && start.nextSibling !== end) parent.removeChild(start.nextSibling);
      metrics.branchWrites.push({ kind: 'remove', id: String(id) });
    },
    host_branch_place(id, ...args) {
      const { end, parent } = branchRange(id);
      const html = mem.readSliceUtf8(args).text;
      if (html) {
        const range = dom.createRange();
        range.setStartBefore(end); range.collapse(true);
        parent.insertBefore(range.createContextualFragment(html), end);
      }
      metrics.branchWrites.push({ kind: 'place', id: String(id), bytes: html.length });
    },
    host_schedule_flush() {
      if (closed || queued) return;
      queued = true; metrics.scheduledFlushes++;
      const current = epoch;
      queueMicrotask(() => {
        if (closed || current !== epoch) return;
        queued = false; metrics.microtaskFlushes++; tasks.run(()=>api.flush());
      });
    },
    host_remove() { closed = true; epoch++; queued = false; deferredFocusEvents.length=0; listeners?.abort(); tasks.dispose(); viewRoot?.remove(); },
  } };
  let result,accepted,bindingHost=null;
  let bindingCallDepth=0, domMutationDepth=0, deferredFocusEvents=[], deferredFocusDrainQueued=false;
  // Moving a focused keyed row can synchronously raise focus events while
  // Wasm is publishing. Reuse the bounded deferred-focus queue for these imports.
  for (const name of ['host_row_remove','host_row_place','host_branch_remove','host_branch_place']) {
    const mutate=imports.env[name];
    imports.env[name]=(...args)=>{
      domMutationDepth++;
      try { return mutate(...args); }
      finally { domMutationDepth--; }
    };
  }
  try {
    const needsBindings=WebAssembly.Module.imports(module).some(item=>item.module==='env'&&item.name.startsWith('host_bind_'));
    if(needsBindings){
      if(!bindingUrl && typeof source==='string') {
        const pageUrl=dom.defaultView?.location?.href ?? globalThis.location?.href ?? 'http://127.0.0.1/';
        bindingUrl=new URL('bindings.js',new URL(source,pageUrl)).href;
      }
      if(!bindingUrl) throw Error('Generated ref client requires its matching bindings.js asset');
      const bindingModule=await import(bindingUrl);
      bindingHost=bindingModule.createBindings({memory:()=>state.memory,instance:()=>result?.instance,global:dom.defaultView??globalThis,roots:{appRoot:scope}});
      const hostBindCall=bindingHost.env.host_bind_call;
      // DOM focus events can fire inside this Wasm import. Defer their generated
      // handlers until the outer export has returned; preserve binding-host guards.
      if(typeof hostBindCall==='function') bindingHost.env.host_bind_call=(...args)=>{
        bindingCallDepth++;
        try { return hostBindCall(...args); }
        finally { bindingCallDepth--; }
      };
      Object.assign(imports.env,bindingHost.env);
    }
    result = { instance: new WebAssembly.Instance(module, imports) };
    api = result.instance.exports;
    state.memory = api.memory;
    state.reserve = api['goose.reserve'];
    api._start();
    if (api.completed && api.advance && api.deadline) tasks.attach(api,clockOptions);
    accepted = Boolean(tasks.run(()=>api.resume()));
  } catch(error) { replay?.fail(); bindingHost?.dispose(); tasks.dispose(); throw error; }
  if (!accepted) replay?.fail();
  return { accepted, exports: api, metrics, memory: state.memory, tasks,
    dispose() { replay?.fail(); deferredFocusEvents.length=0; if (tasks.clock) tasks.dispose(); else api.dispose(); bindingHost?.dispose(); },
    bind() {
      if (!accepted || listeners) return;
      listeners = new AbortController();
      const root = scope;
      const dispatchEventById = (node, id) => {
        if (node.dataset.gsOwner !== undefined) tasks.run(()=>api.event_scoped(id, BigInt(node.dataset.gsGeneration)));
        else if (node.dataset.gsComponent !== undefined) {
          if (typeof api.event_component !== 'function') throw Error('Generated module lacks component event ABI');
          if (node.dataset.gsComponentGeneration === undefined) throw Error('Generated component event lacks generation');
          tasks.run(()=>api.event_component(id, BigInt(node.dataset.gsComponentGeneration)));
        } else {
          tasks.run(()=>api.event(id));
          if (typeof api.ref_diagnostic === 'function') {
            const status = Number(api.ref_diagnostic());
            if (status !== 0) metrics.refFailures.push({id, status});
          }
        }
      };
      const dispatchClick = node => dispatchEventById(node, Number(node.dataset.gsClick));
      const focusSnapshot = (node, attribute) => ({
        node, attribute, id: node.dataset[attribute],
        gsOwner: node.dataset.gsOwner ?? null,
        gsGeneration: node.dataset.gsGeneration ?? null,
        gsComponent: node.dataset.gsComponent ?? null,
        gsComponentGeneration: node.dataset.gsComponentGeneration ?? null,
      });
      const focusSnapshotValid = item => {
        const node=item.node;
        return !closed && listeners && !listeners.signal.aborted && root.contains(node) &&
          node.dataset[item.attribute]===item.id &&
          node.dataset.gsOwner===(item.gsOwner ?? undefined) &&
          node.dataset.gsGeneration===(item.gsGeneration ?? undefined) &&
          node.dataset.gsComponent===(item.gsComponent ?? undefined) &&
          node.dataset.gsComponentGeneration===(item.gsComponentGeneration ?? undefined);
      };
      const drainDeferredFocus = () => {
        deferredFocusDrainQueued=false;
        // Process one bounded batch; newly raised events get their own turn.
        const count=deferredFocusEvents.length;
        for(let i=0;i<count;i++){
          const item=deferredFocusEvents.shift();
          if(item && focusSnapshotValid(item)) dispatchEventById(item.node,Number(item.id));
        }
        if(deferredFocusEvents.length && !deferredFocusDrainQueued){
          deferredFocusDrainQueued=true;queueMicrotask(drainDeferredFocus);
        }
      };
      const dispatchFocusEvent = (node, attribute) => {
        if(bindingCallDepth>0 || domMutationDepth>0){
          if(deferredFocusEvents.length>=64){metrics.droppedFocusEvents++;return;}
          deferredFocusEvents.push(focusSnapshot(node,attribute));metrics.deferredFocusEvents++;
          if(!deferredFocusDrainQueued){deferredFocusDrainQueued=true;queueMicrotask(drainDeferredFocus);}
          return;
        }
        dispatchEventById(node,Number(node.dataset[attribute]));
      };
      root.addEventListener('click', event => {
        const node = event.target?.closest?.('[data-gs-click]');
        if (!node || !root.contains(node)) return;
        dispatchClick(node);
      }, { signal: listeners.signal });
      const dispatchFocus = event => {
        const node = event.target?.closest?.('[data-gs-focus]');
        if (!node || !root.contains(node)) return;
        dispatchFocusEvent(node,'gsFocus');
      };
      const dispatchBlur = event => {
        const node = event.target?.closest?.('[data-gs-blur]');
        if (!node || !root.contains(node)) return;
        dispatchFocusEvent(node,'gsBlur');
      };
      root.addEventListener('focusin', dispatchFocus, { signal: listeners.signal });
      root.addEventListener('focusout', dispatchBlur, { signal: listeners.signal });
      const inputNode=event=>{const node=event.target?.closest?.('[data-gs-input]');return node&&root.contains(node)?node:null;};
      root.addEventListener('input',event=>{
        const node=inputNode(event);if(!node||event.isComposing||composing.has(node))return;
        if(composedValues.has(node)&&composedValues.get(node)===node.value){composedValues.delete(node);return;}
        composedValues.delete(node);sendText(node);
      },{signal:listeners.signal});
      root.addEventListener('keydown',event=>{
        const node=event.target?.closest?.('[data-gs-keydown]');
        if(!node||!root.contains(node))return;
        sendText(node,'gsKeydown',event.key);
      },{signal:listeners.signal});
      root.addEventListener('compositionstart',event=>{const node=event.target?.closest?.('[data-gs-node]');if(node&&root.contains(node)&&textControl(node))composing.add(node);},{signal:listeners.signal});
      root.addEventListener('compositionend',event=>{const node=event.target?.closest?.('[data-gs-node]');if(!node||!root.contains(node)||!textControl(node))return;composing.delete(node);const deferred=deferredValues.get(node);deferredValues.delete(node);if(node.dataset.gsInput!==undefined){sendText(node);composedValues.set(node,node.value);}else if(deferred!==undefined){setTextValue(node,deferred,Number(node.dataset.gsNode));}},{signal:listeners.signal});
      root.addEventListener('submit', event => {
        const form=event.target;
        const Form=dom.defaultView?.HTMLFormElement ?? globalThis.HTMLFormElement;
        if(!Form || !(form instanceof Form) || !root.contains(form) || form.dataset.gsSubmit===undefined)return;
        event.preventDefault();dispatchEventById(form, Number(form.dataset.gsSubmit));
      },{signal:listeners.signal});
      root.addEventListener('change', event => {
        const valueNode=event.target?.closest?.('[data-gs-value-change]');
        if(valueNode && root.contains(valueNode)) {
          if(!valueControl(valueNode))throw Error('Generated value change target is not a single select or radio');
          if(valueNode.type!=='radio'||valueNode.checked)sendText(valueNode,'gsValueChange');
          return;
        }

        const node = event.target?.closest?.('[data-gs-change]');
        if (!node || !root.contains(node)) return;
        const Input = dom.defaultView?.HTMLInputElement ?? globalThis.HTMLInputElement;
        if (!Input || !(node instanceof Input) || node.type !== 'checkbox') throw Error('Generated change target is not a checkbox');
        const id = Number(node.dataset.gsChange);
        const checked = node.checked ? 1 : 0;
        if (node.dataset.gsOwner !== undefined) {
          if (typeof api.event_checked_scoped !== 'function') throw Error('Generated module lacks checked scoped event ABI');
          tasks.run(() => api.event_checked_scoped(id, BigInt(node.dataset.gsGeneration), checked));
        } else {
          if (typeof api.event_checked !== 'function') throw Error('Generated module lacks checked event ABI');
          tasks.run(() => api.event_checked(id, checked));
        }
      }, { signal: listeners.signal });
      dom.querySelector('#solid-dispose')?.addEventListener('click', () => api.dispose(), { signal: listeners.signal });
      // A history-cache entry keeps this document, Wasm instance and listeners.
      // Removing its root here would cache an empty page for Back/Forward.
      globalThis.addEventListener?.('pagehide', event => {
        if (!event.persisted) api.dispose();
      }, { signal: listeners.signal });
      void replay?.replay(dispatchClick).catch(error=>{ replay?.fail(); globalThis.gooseSolidError=String(error); });
    },
  };
}

if (globalThis.document?.getElementById('solid-state')) {
  try {
    const script = document.getElementById('solid-state');
    const encoded = atob(script.textContent.trim());
    const app = await createSolid(script.dataset.wasm || '/solid.wasm', Uint8Array.from(encoded, c => c.charCodeAt(0)), { replayClicks: script.dataset.gsReplayClicks === '1' });
    if (!app.accepted) throw Error('Generated component state rejected');
    app.bind();
    globalThis.gooseSolid = app;
    const status = document.getElementById('solid-boot');
    if (status) status.textContent = 'Generated Wasm resumed';
  } catch (error) { globalThis.gooseSolidError = String(error); throw error; }
}
