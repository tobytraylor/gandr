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
    setupSignalCode();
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
  const codeMorphStarts = {
    signals: 'const [price, setPrice] = createSignal(10);\nconst [quantity, setQuantity] = createSignal(2);\nconst total = createMemo(() => price() * quantity());\ncreateEffect(total, value => console.log(value));',
  };
  const codeMorphState = new WeakMap();
  const normaliseCode = value => value.replace(/\r/gu, '').trim();
  function codeChars(code, value) {
    code.replaceChildren();
    for (const character of value) {
      if (character === '\n') { code.append(document.createElement('br')); continue; }
      const node = document.createElement('span');
      node.className = 'code-morph-char'; node.textContent = character; code.append(node);
    }
  }
  function commonPairs(before, after) {
    const rows = Array.from({length: before.length + 1}, () => new Uint16Array(after.length + 1));
    for (let i = before.length - 1; i >= 0; i -= 1) for (let j = after.length - 1; j >= 0; j -= 1)
      rows[i][j] = before[i] === after[j] ? rows[i + 1][j + 1] + 1 : Math.max(rows[i + 1][j], rows[i][j + 1]);
    const pairs = []; let i = 0; let j = 0;
    while (i < before.length && j < after.length) {
      if (before[i] === after[j]) { pairs.push([i, j]); i += 1; j += 1; }
      else if (rows[i + 1][j] >= rows[i][j + 1]) i += 1; else j += 1;
    }
    return pairs;
  }
  function morphCode(code, target, duration = 720) {
    const state = codeMorphState.get(code) || {current: code.textContent}; const before = state.current;
    if (before === target || state.busy) return;
    state.busy = true;
    const oldNodes = [...code.children]; const oldRects = oldNodes.map(node => node.getBoundingClientRect());
    const pairs = commonPairs([...before], [...target]); const oldToNew = new Map(pairs); const newToOld = new Map(pairs.map(([a, b]) => [b, a]));
    const removing = oldNodes.filter((_, index) => !oldToNew.has(index));
    oldNodes.forEach((node, index) => {
      if (oldToNew.has(index)) return;
      node.classList.add('is-removing');
      node.style.opacity = '1';
      node.style.transform = 'translateY(0)';
      node.style.transition = `opacity ${duration / 3}ms ease, transform ${duration / 3}ms ease`;
    });
    requestAnimationFrame(() => {
      for (const node of removing) { node.style.opacity = '0'; node.style.transform = 'translateY(-8px)'; }
      setTimeout(() => {
        removing.forEach(node => node.remove());
        const retainedRects = new Map(); pairs.forEach(([oldIndex]) => retainedRects.set(oldNodes[oldIndex], oldRects[oldIndex]));
        const next = [];
        [...target].forEach((character, index) => {
          const oldIndex = newToOld.get(index); const node = oldIndex === undefined ? (character === '\n' ? document.createElement('br') : document.createElement('span')) : oldNodes[oldIndex];
          if (node.tagName !== 'BR') {
            node.className = 'code-morph-char' + (oldIndex === undefined ? ' is-entering' : '');
            node.textContent = character;
          }
          next.push(node);
        });
        code.replaceChildren(...next);
        const moves = []; const entering = next.filter(node => node.classList.contains('is-entering'));
        pairs.forEach(([oldIndex, newIndex]) => { const node = next[newIndex]; const from = retainedRects.get(oldNodes[oldIndex]); const to = node.getBoundingClientRect();
          const dx = from.left - to.left; const dy = from.top - to.top;
          if (dx || dy) { node.style.transform = `translate(${dx}px,${dy}px)`; moves.push(node); }
        });
        requestAnimationFrame(() => {
          for (const node of moves) { node.style.transition = `transform ${duration}ms cubic-bezier(.16,1,.3,1)`; node.style.transform = ''; }
          for (const node of entering) { node.style.transition = `opacity ${duration}ms ease, transform ${duration}ms cubic-bezier(.16,1,.3,1)`; node.style.opacity = '1'; node.style.transform = ''; }
          setTimeout(() => {
            code.replaceChildren(...state.original.map(node => node.cloneNode(true)));
            state.current = target;
            state.busy = false;
          }, duration + 40);
        });
      }, Math.max(160, duration / 3));
    });
    codeMorphState.set(code, state);
  }
  function setupSignalCode() {
    if (document.getElementById('solid-state') && !globalThis.gooseSolid?.accepted) return;
    for (const pre of document.querySelectorAll('[data-code-morph="signals"]')) {
      const code = pre.querySelector('code'); if (!code || codeMorphState.has(code)) continue;
      const source = code.textContent; const target = normaliseCode(source); code.dataset.copySource = source; pre.setAttribute('aria-label', target); const original = [...code.childNodes].map(node => node.cloneNode(true)); codeMorphState.set(code, {current: target, original});
      if (matchMedia('(prefers-reduced-motion: reduce)').matches || !('IntersectionObserver' in globalThis)) continue;
      codeChars(code, codeMorphStarts.signals);
      codeMorphState.set(code, {current: codeMorphStarts.signals, original});
      const reveal = new IntersectionObserver(entries => { if (!entries.some(entry => entry.isIntersecting)) return; reveal.disconnect(); setTimeout(() => morphCode(code, target), 1200); }, {rootMargin: '0px 0px -12% 0px', threshold: .1});
      reveal.observe(pre);
    }
  }
  document.addEventListener('gandr:document-mounted', setupFeatureBlocks);
  document.addEventListener('gandr:document-mounted', setupSignalCode);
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
  setupSignalCode();
})();
