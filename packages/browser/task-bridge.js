// Generic HTTP/cancellation/clock capabilities. Task values, decoding and joins are Goose.
import { createGooseImports } from './vendor/runtime.js';
import { createMemoryAccess } from './vendor/memory.js';
import { createStreamClock } from './stream-clock.js';

export function createTaskHost(mem, { fetch: fetcher=globalThis.fetch, onResult=()=>{}, traceLimit=1024 }={}) {
  if (!Number.isInteger(traceLimit) || traceLimit<0 || traceLimit>65536) throw Error('Invalid trace limit');
  const pending=new Map(), trace=[];
  let api, clock, body=new Uint8Array();
  const continuations=new Set(), continuationTimers=new Map();
  const key=(o,s,g,p)=>`${o}:${s}:${g}:${p}`;
  function cancel(id) {
    const job=pending.get(id); if (!job) return;
    pending.delete(id); job.record.cancelled=true; job.controller.abort();
  }
  async function bounded(response,controller) {
    if (!response.body) return new Uint8Array();
    const reader=response.body.getReader(), chunks=[]; let size=0;
    try {
      for (;;) {
        const {done,value}=await reader.read(); if (done) break;
        size+=value.byteLength;
        if (size>16384) { controller.abort(); await reader.cancel(); throw Error('response exceeds 16 KiB'); }
        chunks.push(value);
      }
    } finally { reader.releaseLock(); }
    const bytes=new Uint8Array(size); let offset=0;
    for (const chunk of chunks) { bytes.set(chunk,offset); offset+=chunk.length; } return bytes;
  }
  const env={
    task_host_start(owner,slot,generation,store,operation,_key,...args) {
      if (![1,2].includes(operation) || pending.size>=32) return 0;
      const packet=mem.readSliceUtf8(args).text, id=key(owner,slot,generation,store);
      let url=packet, options={};
      if (operation===2) {
        const split=packet.indexOf('\n');
        if(split<0) return 0;
        url=packet.slice(0,split);
        if(!/^\/_gsx\/rpc\/(?:v5\/)?[a-f0-9]{16}\/[a-f0-9]{24}$/.test(url)) return 0;
        options={method:'POST',headers:{'Content-Type':'application/octet-stream','X-GSX-RPC':'1'},body:packet.slice(split+1),credentials:'same-origin',redirect:'error'};
      }
      if (pending.has(id)) return 0;
      const controller=new AbortController();
      const record={id,owner:String(owner),url,method:options.method||'GET',started:performance.now()};
      trace.push(record); if (trace.length>traceLimit) trace.splice(0,trace.length-traceLimit);
      const job={owner,controller,record};
      pending.set(id,job);
      (async()=>{
        let status=0, bytes=new Uint8Array();
        try { const response=await fetcher(url,{...options,signal:controller.signal}); status=response.status; bytes=await bounded(response,controller); }
        catch (error) { record.error=error.name; status=0; }
        finally { record.finished=performance.now(); }
        // Cancellation/replacement removes the identity from pending. Check
        // that before entering the clock: clock.run() advances the current
        // Wasm scope before invoking api.completed(), so a stale completion
        // must not even cause a scheduler tick or render on its replacement.
        if (pending.get(id)!==job || record.cancelled) { record.accepted=false; return; }
        pending.delete(id);
        clock.run(()=>{
          body=bytes;
          try { record.accepted=Boolean(api.completed(owner,slot,generation,store,status)); }
          finally { body=new Uint8Array(); }
        });
      })().catch(error=>{ record.hostError=String(error); console.error(error); });
      return 1;
    },
    task_host_cancel(owner,slot,generation,store) { cancel(key(owner,slot,generation,store)); },
    task_host_cancel_scope(owner) {
      for (const [id,job] of pending) if (job.owner===owner) cancel(id);
      const keyOwner=String(owner), timer=continuationTimers.get(keyOwner);
      if (timer!==undefined) { clearTimeout(timer); continuationTimers.delete(keyOwner); }
      continuations.delete(keyOwner);
    },
    // CPU-only async frames yield after their work budget. Re-enter through
    // the existing clock so continuation work gets a genuine later turn and
    // cannot monopolize the browser microtask queue.
    task_host_continue(owner) {
      const keyOwner=String(owner); if (continuations.has(keyOwner)) return;
      continuations.add(keyOwner);
      const timer=setTimeout(()=>{
        // A canceled/replaced scope may still deliver an already-captured
        // timer callback in a host or test harness. Reject it before entering
        // the clock, so even clock.advance/render cannot touch the replacement.
        if (continuationTimers.get(keyOwner)!==timer || !continuations.has(keyOwner)) return;
        continuationTimers.delete(keyOwner); continuations.delete(keyOwner);
        clock?.run(()=>{ if (api?.continue_work) api.continue_work(owner); });
      },0);
      continuationTimers.set(keyOwner,timer);
    },
    task_host_body(control) { mem.appendBuilder(control,body); },
    task_host_result(...args) { onResult(mem.readSliceUtf8(args).text); },
  };
  return { imports:env, trace, pending:()=>pending.size,
    attach(exports, options={}) { api=exports; clock=createStreamClock(api,options); },
    run(action=()=>{}) { return clock ? clock.run(action) : action(); },
    dispose() { clock?.dispose(); }, get clock() { return clock; },
  };
}

export async function createTasks(source, { fetch:fetcher=globalThis.fetch, onResult=()=>{}, clockOptions={}, traceLimit=1024 }={}) {
  const state={memory:null,memory64:false,reserve:null};
  const mem=createMemoryAccess(state), host=createTaskHost(mem,{fetch:fetcher,onResult,traceLimit});
  const runtime=createGooseImports(mem,{writeStdout:b=>console.log(new TextDecoder().decode(b)),writeStderr:b=>console.error(new TextDecoder().decode(b))});
  const imports={goose:runtime,env:host.imports};
  const result=source instanceof WebAssembly.Module?{instance:new WebAssembly.Instance(source,imports)}
    :await WebAssembly.instantiateStreaming(await fetcher(source),imports);
  const api=result.instance.exports; state.memory=api.memory; state.reserve=api['goose.reserve']; api._start();
  host.attach(api,clockOptions);
  return {exports:api,trace:host.trace,memory:state.memory,pending:host.pending,
    begin(mode=0) { return host.run(()=>api.begin(mode)); }, dispose() { host.dispose(); }, clock:host.clock};
}

if (globalThis.document?.getElementById('task-result')) {
  const output=document.getElementById('task-result');
  const app=await createTasks(output.dataset.wasm||'/tasks.wasm',{onResult:text=>{output.textContent=text;}});
  for (const button of document.querySelectorAll('[data-task-mode]')) button.onclick=()=>app.begin(Number(button.dataset.taskMode));
  document.getElementById('task-dispose').onclick=()=>{app.dispose();for(const b of document.querySelectorAll('button'))b.disabled=true;};
  addEventListener('pagehide',event=>{if(!event.persisted)app.dispose();}); globalThis.gooseTasks=app;
}
