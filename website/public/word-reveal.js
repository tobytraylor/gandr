// Decorative typography only. Preserve authored text, elements and GSX binding
// markers; add word wrappers after the compiled page has resumed successfully.
(() => {
  const records = new Map();
  let queued = false;
  let stopped = false;
  const decorate = root => {
    const observer = records.get(root);
    if (!observer || !root.isConnected) return;
    observer.disconnect();
    const walker = document.createTreeWalker(root, NodeFilter.SHOW_TEXT, {
      acceptNode(node) {
        return /\S/u.test(node.data) && !node.parentElement.closest('.reveal-word, pre, code, script, style')
          ? NodeFilter.FILTER_ACCEPT : NodeFilter.FILTER_REJECT;
      },
    });
    const texts = [];
    while (walker.nextNode()) texts.push(walker.currentNode);
    for (const text of texts) {
      const fragment = document.createDocumentFragment();
      for (const part of text.data.match(/\s+|\S+/gu)) {
        if (/^\s+$/u.test(part)) fragment.append(document.createTextNode(part));
        else {
          const word = document.createElement('span');
          word.className = 'reveal-word';
          word.textContent = part;
          fragment.append(word);
        }
      }
      text.replaceWith(fragment);
    }
    root.querySelectorAll('.reveal-word').forEach((word, index) => {
      word.style.setProperty('--reveal-word-index', String(index));
    });
    observer.observe(root, {subtree: true, childList: true, characterData: true});
  };
  const readiness = new MutationObserver(() => schedule());
  function reconcile() {
    if (stopped) return;
    const roots = new Set(document.querySelectorAll('.word-reveal'));
    for (const [root, observer] of records) {
      if (!roots.has(root)) { observer.disconnect(); records.delete(root); }
    }
    if (!roots.size) { readiness.disconnect(); return; }
    if (document.getElementById('solid-state') && !globalThis.gooseSolid?.accepted) {
      readiness.observe(document.body, {subtree: true, childList: true, characterData: true});
      return;
    }
    readiness.disconnect();
    for (const root of roots) {
      if (!records.has(root)) {
        records.set(root, new MutationObserver(() => decorate(root)));
      }
      decorate(root);
    }
  }
  function schedule() {
    if (!queued && !stopped) {
      queued = true;
      queueMicrotask(() => { queued = false; reconcile(); });
    }
  }
  document.addEventListener('gandr:document-mounted', schedule);
  let featureObserver;
  function setupFeatureBlocks() {
    featureObserver?.disconnect();
    const blocks = document.querySelectorAll('[data-feature-reveal="true"]');
    if (!blocks.length) return;
    if (matchMedia('(prefers-reduced-motion: reduce)').matches || !('IntersectionObserver' in globalThis)) {
      blocks.forEach(block => block.dataset.featureState = 'visible');
      return;
    }
    blocks.forEach(block => { if (!block.dataset.featureState) block.dataset.featureState = 'pending'; });
    featureObserver = new IntersectionObserver(entries => {
      for (const entry of entries) {
        if (entry.isIntersecting) {
          entry.target.dataset.featureState = 'visible';
          featureObserver.unobserve(entry.target);
        }
      }
    }, { rootMargin: '0px 0px -10% 0px', threshold: .08 });
    blocks.forEach(block => featureObserver.observe(block));
  }
  document.addEventListener('gandr:document-mounted', setupFeatureBlocks);
  document.addEventListener('focusin', event => {
    const block = event.target.closest?.('[data-feature-reveal="true"]');
    if (block) block.dataset.featureState = 'visible';
  });
  addEventListener('pagehide', () => {
    stopped = true;
    readiness.disconnect();
    for (const observer of records.values()) observer.disconnect();
    records.clear();
    featureObserver?.disconnect();
  });
  addEventListener('pageshow', () => { stopped = false; schedule(); setupFeatureBlocks(); });
  schedule();
  setupFeatureBlocks();
})();
