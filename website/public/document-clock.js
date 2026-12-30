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
