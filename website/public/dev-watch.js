// Development-only reload transport. Application state remains in Goose/Wasm.
(() => {
  let revision;
  let busy = false;
  const poll = async () => {
    if (busy) return;
    busy = true;
    try {
      const response = await fetch('/__gandr/dev/version', {cache: 'no-store'});
      if (!response.ok) return;
      const next = await response.json();
      if (revision !== undefined && next.revision !== revision) {
        if (next.kind === 'css') {
          for (const link of document.querySelectorAll('link[rel="stylesheet"]')) {
            const url = new URL(link.href);
            if (url.origin !== location.origin) continue;
            url.searchParams.set('gandr-dev', next.revision);
            const replacement = link.cloneNode();
            replacement.href = url.href;
            replacement.addEventListener('load', () => link.remove(), {once: true});
            replacement.addEventListener('error', () => replacement.remove(), {once: true});
            link.after(replacement);
          }
        } else { location.reload(); }
      }
      revision = next.revision;
    } catch { /* A failed build leaves the existing page running. */ }
    finally { busy = false; }
  };
  poll();
  setInterval(poll, 400);
})();
