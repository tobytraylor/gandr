// Browser operations for a Goose/Wasm SVG scene. Scene timing, geometry and
// control events live in Goose and GSX.
import {createGooseImports} from '/vendor/runtime.js';
import {createMemoryAccess} from '/vendor/memory.js';
import {createMathImports} from '/vendor/math.js';

const svgNamespace = 'http://www.w3.org/2000/svg';
const elements = new Set(['g', 'path', 'rect', 'circle', 'text']);
const modules = new Map();

function load(source) {
  if (!modules.has(source)) {
    const compiled = WebAssembly.compileStreaming(fetch(source))
      .catch(error => { modules.delete(source); throw error; });
    modules.set(source, compiled);
  }
  return modules.get(source);
}

async function createScene(host) {
  const document = host.ownerDocument;
  const window = document.defaultView;
  const svg = document.createElementNS(svgNamespace, 'svg');
  const nodes = [svg];
  const state = {memory: null, memory64: false, reserve: null};
  const mem = createMemoryAccess(state);
  const api = new WebAssembly.Instance(await load(host.dataset.illustrationSource), {
    goose: createGooseImports(mem, {
      writeStderr: bytes => console.error(new TextDecoder().decode(bytes)),
    }),
    env: {
      ...createMathImports(mem),
      svg_node(parent, ...args) {
        const tag = mem.readSliceUtf8(args);
        if (!elements.has(tag.text)) throw new RangeError('Unsupported SVG element');
        const node = document.createElementNS(svgNamespace, tag.text);
        const text = mem.readSliceUtf8(args, tag.next).text;
        if (text) node.textContent = text;
        nodes[parent].append(node);
        return nodes.push(node) - 1;
      },
      svg_attr(id, ...args) {
        const key = mem.readSliceUtf8(args);
        const value = mem.readSliceUtf8(args, key.next).text;
        const node = nodes[id];
        if (node.getAttribute(key.text) !== value) node.setAttribute(key.text, value);
      },
      svg_text(id, ...args) {
        const text = mem.readSliceUtf8(args).text;
        if (nodes[id].textContent !== text) nodes[id].textContent = text;
      },
      svg_clear() { svg.replaceChildren(); nodes.length = 1; },
    },
  }).exports;
  state.memory = api.memory;
  state.reserve = api['goose.reserve'];
  api._start();
  return {api, svg, document, window};
}

export async function mountStages(host, controls) {
  const {api, svg, window} = await createScene(host);
  const motion = window.matchMedia('(prefers-reduced-motion: reduce)');
  const render = () => api.render(Number(controls.dataset.coherentStage), motion.matches ? 10 : Number(controls.dataset.coherentProgress));
  const settings = new window.MutationObserver(render);
  const resize = new window.ResizeObserver(() => api.resize(host.getBoundingClientRect().width));
  api.resize(host.getBoundingClientRect().width);
  render();
  host.append(svg);
  resize.observe(host);
  settings.observe(controls, {attributes: true, attributeFilter: ['data-coherent-stage', 'data-coherent-progress']});
  motion.addEventListener('change', render);
  return {destroy() {
    settings.disconnect();
    resize.disconnect();
    motion.removeEventListener('change', render);
    svg.remove();
  }};
}

export async function mount(host, controls) {
  const {api, svg, document, window} = await createScene(host);
  const life = new AbortController();
  const motion = window.matchMedia('(prefers-reduced-motion: reduce)');

  let frame = 0;
  let visible = false;
  let order = Number(controls.dataset.illustrationOrder);
  let playback = Number(controls.dataset.illustrationPlayback);
  const button = controls.querySelector('button');
  const listener = {signal: life.signal};
  const tick = now => {
    api.tick(now);
    frame = window.requestAnimationFrame(tick);
  };
  function activity() {
    window.cancelAnimationFrame(frame);
    api.reset_clock();
    const paused = Boolean(api.is_paused());
    button.textContent = paused ? 'Play' : 'Pause';
    frame = !paused && visible && !document.hidden ? window.requestAnimationFrame(tick) : 0;
  }

  api.initialize(host.getBoundingClientRect().width, Number(motion.matches));
  api.set_order(order);
  const resize = new window.ResizeObserver(() => api.resize(host.getBoundingClientRect().width));
  const intersection = new window.IntersectionObserver(([entry]) => {
    visible = entry.isIntersecting;
    activity();
  });
  const settings = new window.MutationObserver(() => {
    const nextOrder = Number(controls.dataset.illustrationOrder);
    const nextPlayback = Number(controls.dataset.illustrationPlayback);
    if (nextOrder !== order) api.set_order(nextOrder);
    if ((nextPlayback - playback) % 2 !== 0) api.toggle();
    order = nextOrder;
    playback = nextPlayback;
    activity();
  });
  motion.addEventListener('change', () => {
    if (motion.matches) api.reduce_motion();
    activity();
  }, listener);
  document.addEventListener('visibilitychange', activity, listener);
  host.append(svg);
  resize.observe(host);
  intersection.observe(host);
  settings.observe(controls, {attributes: true, attributeFilter: ['data-illustration-order', 'data-illustration-playback']});
  activity();
  return {
    destroy() {
      life.abort();
      window.cancelAnimationFrame(frame);
      resize.disconnect();
      intersection.disconnect();
      settings.disconnect();
      svg.remove();
    },
  };
}
