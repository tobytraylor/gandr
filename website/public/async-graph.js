// Decorative landing-page timing card. It models dependency order only; it
// never performs network work and makes no runtime or performance claim.
(() => {
  const cards = new Set();
  const timeline = [
    [0, 'user', 'active'],
    [0, 'flags', 'active'],
    [0, 'summary', 'waiting'],
    [0, 'join', 'waiting'],
    [700, 'user', 'resolved', '21'],
    [1300, 'flags', 'resolved', '4'],
    [1300, 'summary', 'active'],
    [2150, 'summary', 'resolved', '8'],
    [2150, 'join', 'active', 'join(21,8)'],
    [2900, 'join', 'resolved', '29'],
  ];
  const reduced = () => matchMedia('(prefers-reduced-motion: reduce)').matches;
  function mount(root) {
    if (cards.has(root)) return;
    const timers = new Set();
    const replay = root.querySelector('[data-async-replay]');
    let code = root.querySelector('.hero-async-code');
    const initialCode = code.cloneNode(true);
    let elements = new Map();
    const refreshElements = () => { elements = new Map([...code.querySelectorAll('[data-async-call]')].map(element => [element.dataset.asyncCall, element])); };
    refreshElements();
    let active = false;
    let inView = false;
    let observer;
    const clear = () => { for (const timer of timers) clearTimeout(timer); timers.clear(); };
    const restore = () => { const replacement = initialCode.cloneNode(true); code.replaceWith(replacement); code = replacement; refreshElements(); };
    const set = (name, state, value) => {
      const element = elements.get(name);
      if (!element) return;
      element.dataset.asyncState = state;
      if (value !== undefined) element.textContent = value;
    };
    const reset = () => {
      clear(); restore();
      set('user', 'active'); set('flags', 'active'); set('summary', 'waiting'); set('join', 'waiting');
    };
    const showFinal = () => {
      restore(); set('user', 'resolved', '21'); set('flags', 'resolved', '4');
      set('summary', 'resolved', '8'); set('join', 'resolved', '29');
    };
    const play = () => {
      clear();
      if (!active) return;
      if (reduced()) { showFinal(); return; }
      reset();
      for (const [delay, name, state, value] of timeline) {
        const timer = setTimeout(() => { timers.delete(timer); set(name, state, value); }, delay);
        timers.add(timer);
      }
      const loop = setTimeout(() => { timers.delete(loop); play(); }, 4300);
      timers.add(loop);
    };
    const activate = () => { if (inView && !document.hidden && !active) { active = true; play(); } };
    const deactivate = () => { active = false; clear(); };
    const onReplay = () => { if (inView && !document.hidden) { active = true; play(); } };
    replay?.addEventListener('click', onReplay);
    if ('IntersectionObserver' in globalThis) {
      observer = new IntersectionObserver(entries => entries.forEach(entry => { inView = entry.isIntersecting; inView ? activate() : deactivate(); }), {threshold: .2});
      observer.observe(root);
    } else { inView = true; activate(); }
    const visibility = () => document.hidden ? deactivate() : activate();
    document.addEventListener('visibilitychange', visibility);
    const motion = matchMedia('(prefers-reduced-motion: reduce)');
    motion.addEventListener?.('change', play);
    cards.add(root);
    root._asyncGraphDestroy = () => { deactivate(); observer?.disconnect(); replay?.removeEventListener('click', onReplay); document.removeEventListener('visibilitychange', visibility); motion.removeEventListener?.('change', play); cards.delete(root); };
  }
  const scan = () => { for (const root of [...cards]) if (!root.isConnected) root._asyncGraphDestroy?.(); document.querySelectorAll('[data-async-graph]').forEach(mount); };
  document.addEventListener('gandr:document-mounted', scan);
  addEventListener('pageshow', scan);
  addEventListener('pagehide', () => document.querySelectorAll('[data-async-graph]').forEach(root => root._asyncGraphDestroy?.()));
  scan();
})();
