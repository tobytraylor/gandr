// Generic development transport; application state and rendering stay in Goose.
(() => {
  const script = document.querySelector('script[data-gandr-watch-revision]');
  if (!script) return;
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
