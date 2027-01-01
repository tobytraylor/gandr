// Decorative website surfaces; application state remains in generated Goose/Wasm.
// The imported effect sources retain their separate notice under graphics/.
const motion = matchMedia('(prefers-reduced-motion: reduce)');
let runtime, generation = 0, hero, background, heroHost, backgroundHost;
let heroObserver, heroVisible = false, stopped = false;
let memory, memoryHost, memoryObserver, memoryRuntime;
let care, careHost, careObserver, careRuntime;
let svgRuntime;
const illustrations = new Map();
const heroOptions = Object.freeze({
  appearance: 'quantum', seed: 42, clusters: 12, particles: 19,
  speed: 1, slowMotion: 0.18, focus: 0.7, cameraDistance: 16,
  nearbyRadius: 5.5, nearbyWindow: 3.8, burst: 1, depth: 2.4,
  quality: 1, fps: 30, haze: 0.7, particleOpacity: 0.65, jitter: 0.45,
});
function activity() {
  if (hero) motion.matches || !heroVisible ? hero.pause() : hero.resume();
  if (background) motion.matches || heroVisible ? background.pause() : background.resume();
  if (memory) motion.matches || document.hidden ? memory.pause() : memory.resume();
}
function releaseMemory() {
  memoryObserver?.disconnect(); memoryObserver = undefined;
  memory?.destroy(); memory = undefined; memoryHost = undefined;
}
function releaseCare() {
  careObserver?.disconnect(); careObserver = undefined;
  care?.destroy(); care = undefined; careHost = undefined;
}
function reconcileCare() {
  const host = document.getElementById('feature-agent-visual');
  if (host === careHost) return;
  releaseCare(); careHost = host;
  if (!host) return;
  careObserver = new IntersectionObserver(async ([entry]) => {
    if (!entry.isIntersecting) return;
    careObserver?.disconnect();
    try {
      const module = await (careRuntime ||= import('/graphics/effects/agent-care.js'));
      if (stopped || careHost !== host || !host.isConnected) return;
      care = module.mount(host, {speed: 1, fps: 30});
      host.dataset.graphicsState = 'ready';
    } catch (_) {
      if (careHost === host) host.dataset.graphicsState = 'unavailable';
    }
  }, {rootMargin: '160px'});
  careObserver.observe(host);
}
function releaseIllustration(host, record) {
  record.observer.disconnect();
  record.visual?.destroy();
  delete host.dataset.graphicsState;
  if (record.playback) delete record.playback.dataset.illustrationReady;
  illustrations.delete(host);
}
function reconcileIllustrations() {
  if (!('IntersectionObserver' in window)) return;
  const hosts = new Set(document.querySelectorAll('[data-illustration-source]'));
  for (const [host, record] of illustrations) if (!hosts.has(host)) releaseIllustration(host, record);
  for (const host of hosts) {
    if (illustrations.has(host)) continue;
    const staged = host.closest('[data-coherent-stage]');
    const playback = host.closest('[data-async-rendering]')?.querySelector('.hero-async-rendering-controls');
    if (!staged && !playback) continue;
    const current = () => !stopped && illustrations.get(host) === record && host.isConnected;
    const observer = new IntersectionObserver(async ([entry]) => {
      if (!entry.isIntersecting) return;
      observer.disconnect();
      try {
        const module = await (svgRuntime ||= import('/graphics/svg-illustration.js'));
        if (!current()) return;
        const visual = staged ? await module.mountStages(host, staged) : await module.mount(host, playback);
        if (!current()) { visual.destroy(); return; }
        record.visual = visual;
        host.dataset.graphicsState = 'ready';
        if (playback) playback.dataset.illustrationReady = 'true';
      } catch (_) {
        if (current()) host.dataset.graphicsState = 'unavailable';
      }
    }, {rootMargin: '160px'});
    const record = {observer, playback};
    illustrations.set(host, record);
    observer.observe(host);
  }
}
function reconcileMemory() {
  const host = document.getElementById('feature-memory-visual');
  if (host === memoryHost) return;
  releaseMemory(); memoryHost = host;
  if (!host) return;
  memoryObserver = new IntersectionObserver(async ([entry]) => {
    if (!entry.isIntersecting) return;
    memoryObserver?.disconnect();
    try {
      const module = await (memoryRuntime ||= import('/graphics/effects/request-arenas.js'));
      if (stopped || memoryHost !== host || !host.isConnected) return;
      memory = module.createRequestArenas(host, {
        drawing: 'segments', palette: 'ember', fps: 30, grid: 'auto', peakRate: 6, burst: 0.5,
      });
      host.dataset.graphicsState = 'ready';
      activity();
    } catch (_) {
      if (memoryHost === host) host.dataset.graphicsState = 'unavailable';
    }
  }, {rootMargin: '160px'});
  memoryObserver.observe(host);
}
function releaseHero() {
  heroObserver?.disconnect(); heroObserver = undefined;
  hero?.destroy(); hero = undefined; heroHost = undefined; heroVisible = false;
}
function destroy() {
  generation++; releaseHero(); releaseMemory(); releaseCare();
  for (const [host, record] of illustrations) releaseIllustration(host, record);
  background?.destroy(); background = undefined;
  backgroundHost = undefined;
}
function create(module, host, options) {
  try {
    const effect = module.createReactivity(host, options);
    host.dataset.graphicsState = 'ready';
    return effect;
  } catch (_) {
    host.replaceChildren(); host.dataset.graphicsState = 'unavailable';
    return undefined; // Keep the authored static CSS background.
  }
}
async function reconcile() {
  if (stopped || window !== window.top || !document.querySelector('.site-header')) return;
  reconcileMemory();
  reconcileCare();
  reconcileIllustrations();
  const next = ++generation;
  const nextHero = document.getElementById('hero-reactions');
  const nextBackground = document.getElementById('site-reactions');
  try {
    const module = await (runtime ||= import('/graphics/effects/reactivity.js'));
    if (next !== generation || stopped) return;
    if (nextBackground !== backgroundHost) {
      background?.destroy(); backgroundHost = nextBackground;
      background = nextBackground && create(module, nextBackground, {
        ...moduleBackground, backgroundOpacity: 0.3, backgroundParallax: 0.22,
      });
    }
    if (nextHero !== heroHost) {
      releaseHero(); heroHost = nextHero;
      if (nextHero && nextHero.getBoundingClientRect().width > 0) {
        hero = create(module, nextHero, heroOptions);
        heroVisible = nextHero.getBoundingClientRect().bottom > 0 && nextHero.getBoundingClientRect().top < innerHeight;
        heroObserver = new IntersectionObserver(([entry]) => { heroVisible = entry.isIntersecting; activity(); });
        heroObserver.observe(nextHero);
      }
    }
    activity();
  } catch (_) {
    if (nextBackground) nextBackground.dataset.graphicsState = 'unavailable';
    if (nextHero) nextHero.dataset.graphicsState = 'unavailable';
  }
}
// Freeze the supplied distant prototype preset independently of workshop controls.
const moduleBackground = Object.freeze({appearance:'distant', cameraDistance:125, focus:0, speed:0.45, burst:0.45, fps:24});
motion.addEventListener('change', activity);
document.addEventListener('gandr:document-mounted', reconcile);
addEventListener('pagehide', () => { stopped = true; destroy(); });
addEventListener('pageshow', () => { stopped = false; reconcile(); });
reconcile();
