// Generic development transport; application state and rendering stay in Goose.
(() => {
  const script = document.querySelector('script[data-gandr-watch-revision]');
  if (!script) return;
  if (script.dataset.gandrWatchDemand === '1') {
    let busy = false;
    let destination;
    const clear = () => document.getElementById('gandr-dev-overlay')?.remove();
    const show = (message, state = 'building') => {
      let overlay = document.getElementById('gandr-dev-overlay');
      if (!overlay) {
        overlay = document.createElement('div');
        overlay.id = 'gandr-dev-overlay';
        const panel = document.createElement('div');
        panel.className = 'gandr-dev-panel';
        panel.setAttribute('role', 'status');
        const spinner = document.createElement('span');
        spinner.className = 'gandr-dev-spinner';
        spinner.setAttribute('aria-hidden', 'true');
        const box = document.createElement('pre');
        box.id = 'gandr-dev-status';
        panel.append(spinner, box);
        overlay.append(panel);
        document.body.append(overlay);
      }
      overlay.dataset.state = state;
      const box = overlay.querySelector('#gandr-dev-status');
      if (box.textContent !== message) box.textContent = message;
    };
    const routeStatus = async (path, signal) => {
      const response = await fetch('/__gandr_dev/route' + path, {cache:'no-store', signal});
      if (!response.ok) throw Error('Development status unavailable');
      return response.json();
    };
    const waitForRoute = async (url, signal) => {
      destination?.abort();
      const current = new AbortController();
      destination = current;
      const abort = () => current.abort();
      if (signal?.aborted) abort();
      signal?.addEventListener('abort', abort, {once:true});
      try {
        while (!current.signal.aborted) {
          try {
            const status = await routeStatus(url.pathname, current.signal);
            if (current.signal.aborted) return false;
            if (status.state === 'ready' || status.state === 'removed') return true;
            show(status.message || 'Building this page…', status.state);
          } catch {
            if (current.signal.aborted) return false;
            show('Waiting for the development server…');
          }
          await new Promise(resolve => setTimeout(resolve, 250));
        }
        return false;
      } finally {
        signal?.removeEventListener('abort', abort);
        if (destination === current) { destination = undefined; clear(); }
      }
    };
    globalThis.gandrDevNavigation = { waitForRoute };
    document.addEventListener('click', async event => {
      const link = event.target.closest?.('a[href]');
      if (event.defaultPrevented || event.button !== 0 || event.metaKey || event.ctrlKey || event.shiftKey || event.altKey || !link || link.hasAttribute('download')) return;
      const target = link.target || document.querySelector('base[target]')?.target;
      if (target && target !== '_self' && !(target === '_top' && window === window.top)) return;
      const url = new URL(link.href, location.href);
      if (url.origin !== location.origin || url.protocol !== location.protocol || url.pathname === location.pathname) return;
      event.preventDefault();
      if (await waitForRoute(url)) location.assign(url.href);
    });
    const check = async () => {
      if (busy || destination) return; busy = true;
      const path = script.dataset.gandrWatchRoute || location.pathname;
      const revision = script.dataset.gandrWatchRevision;
      try {
        const status = await routeStatus(path);
        if (destination || path !== (script.dataset.gandrWatchRoute || location.pathname) || revision !== script.dataset.gandrWatchRevision) return;
        if (status.state === 'ready') {
          if (status.revision !== revision) location.reload();
          else clear();
        } else if (status.state === 'removed') { location.reload(); }
        else { show(status.message || 'Building this page…', status.state); }
      } catch { /* Keep last-good content while the development host restarts. */ }
      finally { busy = false; }
    };
    setInterval(check, 250); check(); return;
  }
  const revision = script.dataset.gandrWatchRevision;
  let busy = false;
  const poll = async () => {
    if (busy) return;
    busy = true;
    try {
      const response = await fetch('/__gandr_dev/build-revision', {cache: 'no-store'});
      if (!response.ok) return;
      const next = (await response.text()).trim();
      if (next && next !== revision) location.reload();
    } catch { /* Keep the current document while a new backend starts. */ }
    finally { busy = false; }
  };
  setInterval(poll, 400);
})();
