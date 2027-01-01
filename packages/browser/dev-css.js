// Explicit Gandr development capability: replace CSS without touching Wasm,
// DOM state, or application event handlers. This file is never included by
// ordinary builds; the native host serves it only when GANDR_DEV_MODE=1.
function watchStylesheet(link, revisionPath, stylesheetPath) {
  if (!link) return;
  let revision = new URL(link.href, window.location.href).searchParams.get('rev') || '';
  const poll = async () => {
    try {
      const response = await fetch(revisionPath, { cache: 'no-store' });
      if (!response.ok) throw new Error('revision request failed');
      const next = (await response.text()).trim();
      if (next && next !== revision) {
        const replacement = document.createElement('link');
        replacement.rel = 'stylesheet';
        replacement.dataset.gandrDevCss = link.dataset.gandrDevCss;
        replacement.href = `${stylesheetPath}?rev=${encodeURIComponent(next)}`;
        await new Promise((resolve) => {
          replacement.onload = () => {
            // It is already loaded in the document. Moving it with replaceWith
            // can reload the stylesheet and fire this handler recursively.
            replacement.onload = null;
            replacement.onerror = null;
            link.remove();
            link = replacement;
            revision = next;
            resolve();
          };
          replacement.onerror = () => {
            replacement.remove();
            resolve();
          };
          link.after(replacement);
        });
      }
    } catch (_) {
      // The next poll retries; application state is intentionally untouched.
    }
    window.setTimeout(poll, 500);
  };
  window.setTimeout(poll, 500);
}

watchStylesheet(document.querySelector('link[data-gandr-dev-css="true"]'),
  '/__gandr_dev/revision', '/__gandr_dev/css');
watchStylesheet(document.querySelector('link[data-gandr-dev-css="colocated"]'),
  '/__gandr_dev/colocated-css-revision', '/colocated.css');
