// Website presentation only: center trusted, same-origin embedded examples.
// Installing the stylesheet never starts or replaces a preview navigation.
(() => {
  const selector = '.example-preview-panel iframe';
  const outputs = new WeakMap();
  const renderOutput = frame => {
    if (!frame.matches(selector) || !frame.isConnected) return;
    try {
      const state = frame.contentWindow?.gandrPreviewOutput;
      let panel = outputs.get(frame);
      if (!panel && !state?.text) return;
      if (!panel) {
        panel = document.createElement('section');
        panel.className = 'example-live-output';
        const toolbar = document.createElement('div');
        toolbar.className = 'example-live-output-toolbar';
        const title = document.createElement('h3'); title.textContent = 'Output';
        const clear = document.createElement('button');
        clear.type = 'button'; clear.textContent = 'Clear';
        clear.addEventListener('click', () => {
          const current = frame.contentWindow?.gandrPreviewOutput;
          if (current) { current.text = ''; current.truncated = false; }
          panel.querySelector('code').textContent = '';
        });
        const pre = document.createElement('pre'); pre.append(document.createElement('code'));
        toolbar.append(title, clear); panel.append(toolbar, pre);
        const host = frame.closest('.example-preview-host');
        (host || frame).after(panel); outputs.set(frame, panel);
      }
      panel.hidden = !state;
      panel.querySelector('code').textContent = state ? (state.truncated ? '[Earlier output omitted]\n' : '') + state.text : '';
    } catch { /* External documents retain their own output. */ }
  };
  addEventListener('message', event => {
    if (event.origin !== location.origin || event.data?.type !== 'gandr:preview-output') return;
    for (const frame of document.querySelectorAll(selector)) {
      if (frame.contentWindow === event.source) { renderOutput(frame); break; }
    }
  });
  const install = frame => {
    if (!(frame instanceof HTMLIFrameElement) || !frame.matches(selector)) return;
    renderOutput(frame);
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
