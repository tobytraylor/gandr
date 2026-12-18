// Browser I/O capability only: warm build-allowlisted Wasm bytes. No destination
// HTML, owner creation, module execution, application data or mutation dispatch.
const ASSET = /^\/_pages\/page_[a-f0-9]{64}\.wasm$/;
const TTL = 30_000, MAX_BYTES = 4 * 1024 * 1024, MAX_ASSET = 1024 * 1024;
const MAX_JOBS = 8, MAX_ACTIVE = 2;
export function createRoutePreloader({origin, fetch: request = globalThis.fetch.bind(globalThis), now = Date.now} = {}) {
  const base = new URL(origin), cache = new Map(), jobs = new Map(), queue = [];
  let planPromise, active = 0, bytes = 0, closed = false, hits = 0;
  const remove = key => { const item = cache.get(key); if (item) { bytes -= item.bytes.byteLength; cache.delete(key); } };
  const trim = () => { for (const [key, item] of cache) if (now() - item.time >= TTL) remove(key); };
  async function plan() {
    if (!planPromise) planPromise = (async () => {
      const response = await request(new URL('/_gandr/route-assets.json', base).href, {credentials:'same-origin', cache:'no-store', redirect:'error'});
      if (!response.ok || !response.headers.get('content-type')?.includes('application/json')) throw Error('No route asset plan');
      const text = await response.text(); if (text.length > 2 * 1024 * 1024) throw Error('Route plan exceeds bound');
      const value = JSON.parse(text), routes = new Map();
      if (value.version !== 1 || typeof value.enabled !== 'boolean' || !Array.isArray(value.routes) || value.routes.length > 4096) throw Error('Unsupported route asset plan');
      for (const route of value.routes) {
        if (typeof route.path !== 'string' || !route.path.startsWith('/') || route.path.startsWith('//') || routes.has(route.path) || !Array.isArray(route.assets) || route.assets.length !== 1 || !ASSET.test(route.assets[0])) throw Error('Invalid static route asset');
        const url = new URL(route.path, base);
        if (url.origin !== base.origin || url.pathname !== route.path || url.search || url.hash) throw Error('Invalid static route path');
        routes.set(route.path, route.assets);
      }
      return {enabled:value.enabled, routes};
    })().catch(error => { planPromise = undefined; throw error; });
    return planPromise;
  }
  async function readBounded(response) {
    if (!response.ok || !response.headers.get('content-type')?.startsWith('application/wasm')) throw Error('Wasm asset unavailable');
    const reader = response.body.getReader(), chunks = []; let total = 0;
    try {
      for (;;) { const {value,done} = await reader.read(); if (done) break; total += value.byteLength; if (total > MAX_ASSET) throw Error('Wasm asset exceeds preload bound'); chunks.push(value); }
    } catch (error) { await reader.cancel().catch(() => {}); throw error; }
    const result = new Uint8Array(total); let at = 0; for (const chunk of chunks) { result.set(chunk, at); at += chunk.byteLength; }
    return result;
  }
  function drain() {
    while (!closed && active < MAX_ACTIVE && queue.length) {
      const job = queue.shift(); active++;
      (async () => {
        try {
          const response = await request(new URL(job.key, base).href, {signal:job.controller.signal, credentials:'same-origin', redirect:'error'});
          const data = await readBounded(response);
          if (closed || job.controller.signal.aborted) return;
          trim(); remove(job.key);
          while (cache.size && (bytes + data.byteLength > MAX_BYTES || cache.size >= MAX_JOBS)) remove(cache.keys().next().value);
          cache.set(job.key, {bytes:data, time:now()}); bytes += data.byteLength;
          job.resolve(true);
        } catch { job.resolve(false); }
        finally { job.resolve(false); if (jobs.get(job.key) === job) jobs.delete(job.key); active--; drain(); }
      })();
    }
  }
  function warmAsset(key) {
    trim(); if (closed) return Promise.resolve(false);
    if (cache.has(key)) return Promise.resolve(true);
    if (jobs.has(key)) return jobs.get(key).promise;
    if (jobs.size >= MAX_JOBS) return Promise.resolve(false);
    const job = {key,controller:new AbortController()}; job.promise = new Promise(resolve => { job.resolve = resolve; });
    jobs.set(key,job); queue.push(job); drain(); return job.promise;
  }
  async function warm(href) {
    if (closed) return false;
    let url; try { url = new URL(href, base); } catch { return false; }
    if (url.origin !== base.origin || url.username || url.password) return false;
    try {
      const registry = await plan();
      const path = url.pathname.length > 1 ? url.pathname.replace(/\/$/, '') : url.pathname;
      const assets = registry.routes.get(path);
      if (closed || !registry.enabled || !assets) return false;
      return (await Promise.all(assets.map(warmAsset))).every(Boolean);
    } catch { return false; }
  }
  async function fetchAsset(input, init) {
    // Only the bridge's ordinary URL-only GET can consume a speculative copy.
    // Customized/authenticated requests retain their caller-supplied semantics.
    if (closed || init !== undefined || typeof input !== 'string' && !(input instanceof URL)) return request(input,init);
    let url; try { url = new URL(input,base); } catch { return request(input,init); }
    if (url.origin !== base.origin || url.search || url.hash || !ASSET.test(url.pathname)) return request(input,init);
    trim(); const pending = jobs.get(url.pathname); if (pending) await pending.promise;
    const item = cache.get(url.pathname);
    if (!item || now() - item.time >= TTL) { remove(url.pathname); return request(input,init); }
    cache.delete(url.pathname); cache.set(url.pathname,item); hits++;
    return new Response(item.bytes, {headers:{'Content-Type':'application/wasm'}});
  }
  function dispose() {
    closed = true;
    for (const job of jobs.values()) { job.controller.abort(); job.resolve(false); }
    jobs.clear(); queue.length = 0; cache.clear(); bytes = 0;
  }
  return {warm,fetchAsset,dispose,snapshot:()=>({active,queued:queue.length,cached:cache.size,bytes,hits})};
}

export function installRoutePreloading(api, {document:doc = document, window:win = window, delay = 75} = {}) {
  const states = new WeakMap(), pending = new Set(), lifetime = new AbortController();
  const linkFor = node => node?.closest?.('a[href]');
  function eligible(link) {
    if (!link || link.hasAttribute('download') || link.target && !['_self','_top'].includes(link.target)) return false;
    if (link.target === '_top' && win.top !== win) return false;
    const url = new URL(link.href,win.location.href);
    return url.origin === win.location.origin && url.pathname !== win.location.pathname && !url.username && !url.password;
  }
  function intent(link, kind, on) {
    if (!eligible(link)) return;
    let state = states.get(link); if (!state) { state = {hover:false,focus:false,timer:null}; states.set(link,state); }
    state[kind] = on;
    if (!state.hover && !state.focus) { clearTimeout(state.timer); state.timer = null; pending.delete(state); return; }
    if (!on || state.timer !== null) return;
    state.timer = setTimeout(() => { state.timer = null; pending.delete(state); if (link.isConnected && (state.hover || state.focus)) api.warm(link.href); }, delay);
    pending.add(state);
  }
  doc.addEventListener('pointerover', e => { if (e.pointerType === 'touch') return; const link=linkFor(e.target); if (link && !link.contains(e.relatedTarget)) intent(link,'hover',true); }, {signal:lifetime.signal});
  doc.addEventListener('pointerout', e => { const link=linkFor(e.target); if (link && !link.contains(e.relatedTarget)) intent(link,'hover',false); }, {signal:lifetime.signal});
  doc.addEventListener('focusin', e => intent(linkFor(e.target),'focus',true), {signal:lifetime.signal});
  doc.addEventListener('focusout', e => { const link=linkFor(e.target); if (link && !link.contains(e.relatedTarget)) intent(link,'focus',false); }, {signal:lifetime.signal});
  const dispose = () => { lifetime.abort(); for (const state of pending) clearTimeout(state.timer); pending.clear(); api.dispose(); };
  win.addEventListener('pagehide', event => { if (!event.persisted) dispose(); }, {signal:lifetime.signal});
  return dispose;
}

if (typeof window !== 'undefined' && !navigator.connection?.saveData) {
  const script = document.querySelector('script[src="/route-preload.js"]');
  if (script) {
    const delay = Number(script.dataset.intentDelay ?? 75);
    if (Number.isInteger(delay) && delay >= 0 && delay <= 2000) {
      const api = createRoutePreloader({origin:location.origin});
      globalThis.gandrRoutePreload = api;
      installRoutePreloading(api,{delay});
    }
  }
}
