// Decorative website surfaces; application state remains in generated Goose/Wasm.
// The imported effect sources retain their separate notice under graphics/.
const motion = matchMedia('(prefers-reduced-motion: reduce)');
let runtime, generation = 0, hero, background, heroHost, backgroundHost;
let heroObserver, heroVisible = false, stopped = false;
let memory, memoryHost, memoryObserver, memoryRuntime;
let care, careHost, careObserver, careRuntime;
let rendering, renderingHost, renderingObserver, renderingRuntime, renderingControls;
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
function releaseRendering() {
  renderingObserver?.disconnect(); renderingObserver = undefined;
  renderingControls?.abort(); renderingControls = undefined;
  rendering?.destroy(); rendering = undefined;
  if (renderingHost) {
    delete renderingHost.dataset.graphicsState;
    const controls = renderingHost.closest('[data-async-rendering]')?.querySelector('.hero-async-rendering-controls');
    if (controls) controls.hidden = true;
  }
  renderingHost = undefined;
}
function reconcileRendering() {
  const host = document.getElementById('feature-async-rendering');
  if (host === renderingHost) return;
  releaseRendering(); renderingHost = host;
  if (!host || !('IntersectionObserver' in window)) return;
  const observer = new IntersectionObserver(async ([entry]) => {
    if (!entry.isIntersecting) return;
    observer.disconnect();
    try {
      const module = await (renderingRuntime ||= import('/graphics/effects/async-rendering.js'));
      if (stopped || renderingObserver !== observer || !host.isConnected) return;
      const controls = host.closest('[data-async-rendering]').querySelector('.hero-async-rendering-controls');
      const order = controls.querySelector('select');
      const play = controls.querySelector('button');
      const visual = rendering = module.mount(host, {order: order.value, fps: 30});
      renderingControls = new AbortController();
      const listener = {signal: renderingControls.signal};
      const sync = () => { play.textContent = visual.snapshot().paused ? 'Play' : 'Pause'; };
      play.addEventListener('click', () => {
        if (visual.snapshot().paused) visual.resume();
        else visual.pause();
        sync();
      }, listener);
      order.addEventListener('change', () => visual.setOptions({order: order.value}), listener);
      motion.addEventListener('change', sync, listener);
      host.dataset.graphicsState = 'ready';
      controls.hidden = false;
      sync();
    } catch (_) {
      if (renderingHost === host) host.dataset.graphicsState = 'unavailable';
    }
  }, {rootMargin: '160px'});
  renderingObserver = observer;
  observer.observe(host);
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
  generation++; releaseHero(); releaseMemory(); releaseCare(); releaseRendering();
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
  reconcileRendering();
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
