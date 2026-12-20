// Website presentation only: center trusted, same-origin embedded examples.
// Installing the stylesheet never starts or replaces a preview navigation.
(() => {
  const selector = '.example-preview-panel iframe';
  const install = frame => {
    if (!(frame instanceof HTMLIFrameElement) || !frame.matches(selector)) return;
    try {
      const doc = frame.contentDocument;
      if (!doc?.head || !doc.body || doc.URL === 'about:blank' ||
          new URL(doc.URL).origin !== location.origin ||
          doc.querySelector('link[data-gandr-preview-layout]')) return;
      // Full sample apps retain the styling shipped with their source archive.
      if (!new URL(doc.URL).pathname.startsWith('/apps/')) {
        doc.documentElement.classList.add('gandr-teaching-preview');
        if (![...doc.querySelectorAll('link[rel="stylesheet"]')].some(node => new URL(node.href).pathname === '/site.css')) {
          const theme = doc.createElement('link');
          theme.rel = 'stylesheet';
          theme.href = new URL('/site.css', location.origin).href;
          doc.head.append(theme);
        }
      }
      const link = doc.createElement('link');
      link.rel = 'stylesheet';
      link.href = new URL('/preview-layout.css', location.origin).href;
      link.dataset.gandrPreviewLayout = 'true';
      doc.head.append(link);
    } catch (_) {
      // An external document owns its own layout.
    }
  };
  document.addEventListener('load', event => install(event.target), true);
  for (const frame of document.querySelectorAll(selector)) install(frame);
})();
