// Generic development transport; application state and rendering stay in Goose.
(() => {
  const script = document.querySelector('script[data-gandr-watch-revision]');
  if (!script) return;
  const revision = script.dataset.gandrWatchRevision;
  if (script.dataset.gandrWatchDemand === '1') {
    let busy = false;
    const show = message => {
      let box = document.getElementById('gandr-dev-status');
      if (!box) {
        box = document.createElement('pre'); box.id = 'gandr-dev-status';
        Object.assign(box.style, {position:'fixed', bottom:'1rem', left:'1rem', right:'1rem',
          maxHeight:'40vh', overflow:'auto', padding:'1rem', background:'#201d26', color:'#fff', zIndex:'2147483647', whiteSpace:'pre-wrap'});
        document.body.append(box);
      }
      box.textContent = message;
    };
    const check = async () => {
      if (busy) return; busy = true;
      try {
        const response = await fetch('/__gandr_dev/route' + (script.dataset.gandrWatchRoute || location.pathname), {cache:'no-store'});
        if (!response.ok) return;
        const status = await response.json();
        if (status.state === 'ready') {
          document.getElementById('gandr-dev-status')?.remove();
          if (status.revision !== revision) location.reload();
        } else if (status.state === 'removed') { location.reload(); }
        else { show(status.message || 'Building this page…'); }
      } catch { /* Keep last-good content while the development host restarts. */ }
      finally { busy = false; }
    };
    setInterval(check, 250); check(); return;
  }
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
