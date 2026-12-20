// Website presentation capability. Timing only: GSX owns every simulation
// state, dependency, response, render decision and playback control.
(() => {
  const timers = new Map();
  const motion = matchMedia('(prefers-reduced-motion: reduce)');
  let attached = false;
  const eligible = button => {
    if (!button.isConnected || button.disabled || document.visibilityState !== 'visible') return false;
    if (button.dataset.clockMotion === 'respect' && motion.matches) return false;
    const viewport = button.closest('[data-clock-viewport]');
    if (viewport) {
      const bounds = viewport.getBoundingClientRect();
      if (bounds.bottom <= 0 || bounds.top >= innerHeight) return false;
    }
    return true;
  };
  function sync() {
    const buttons = new Set(document.querySelectorAll('button.gandr-document-clock'));
    for (const [button, record] of timers) {
      if (!buttons.has(button) || !eligible(button) || record.period !== Number(button.value)) {
        clearTimeout(record.timer); timers.delete(button);
      }
    }
    for (const button of buttons) {
      const period = Number(button.value);
      if (!eligible(button) || timers.has(button) || !Number.isInteger(period) || period < 100 || period > 10000) continue;
      const record = {period, timer: 0};
      record.timer = setTimeout(() => {
        if (timers.get(button) !== record) return;
        timers.delete(button);
        if (eligible(button) && globalThis.gooseSolid?.accepted) button.click();
        sync();
      }, period);
      timers.set(button, record);
    }
  }
  const observer = new MutationObserver(sync);
  const start = () => {
    if (!attached) {
      attached = true;
      observer.observe(document.documentElement, {subtree: true, childList: true,
        attributes: true, attributeFilter: ['disabled', 'value']});
    }
    sync();
  };
  const stop = () => {
    for (const record of timers.values()) clearTimeout(record.timer);
    timers.clear(); observer.disconnect(); attached = false;
  };
  document.addEventListener('visibilitychange', sync);
  motion.addEventListener('change', sync);
  addEventListener('scroll', sync, {passive: true});
  addEventListener('resize', sync, {passive: true});
  addEventListener('pagehide', stop);
  addEventListener('pageshow', start);
  start();
})();

// Same-origin frame sizing is presentation only. The host accepts only this
// illustration's window and bounded heights, never markup or model values.
(() => {
  const route = '/demos/async-execution';
  addEventListener('message', event => {
    if (event.origin !== location.origin || event.data?.type !== 'gandr:illustration-height') return;
    const height = event.data.height;
    if (!Number.isInteger(height) || height < 400 || height > 4096) return;
    for (const frame of document.querySelectorAll('iframe')) {
      if (frame.contentWindow !== event.source || new URL(frame.src, location.href).pathname !== route) continue;
      if (frame.style.height !== height + 'px') frame.style.height = height + 'px';
    }
  });
  const content = document.querySelector('.execution-demo');
  if (content && parent !== window) {
    const publish = () => parent.postMessage({type: 'gandr:illustration-height',
      height: Math.max(400, Math.min(4096, Math.ceil(content.getBoundingClientRect().height) + 32))}, location.origin);
    const observer = new ResizeObserver(publish); observer.observe(content); publish();
    addEventListener('pagehide', () => observer.disconnect(), {once: true});
  }
})();
