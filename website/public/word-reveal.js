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
  const codeMorphState = new WeakMap();
  const activeMorphs = new Set();
  function codeTokens(source) {
    const tokens = [];
    const walker = document.createTreeWalker(source, NodeFilter.SHOW_TEXT);
    while (walker.nextNode()) {
      const node = walker.currentNode;
      const kind = [...node.parentElement.classList].find(name => name.startsWith('syntax-')) || '';
      for (const character of node.data.replace(/\r/gu, '')) tokens.push({character, kind});
    }
    while (tokens.length && !tokens.at(-1).character.trim()) tokens.pop();
    return tokens;
  }
  function codeChars(code, tokens) {
    code.replaceChildren();
    for (const {character, kind} of tokens) {
      if (character === '\n') { code.append(document.createElement('br')); continue; }
      const node = document.createElement('span');
      node.className = `code-morph-char ${kind}`; node.textContent = character; code.append(node);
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
  const wait = time => new Promise(resolve => setTimeout(resolve, time));
  const nextFrame = () => new Promise(resolve => requestAnimationFrame(resolve));
  async function morphCode(code, source, target, active, duration = 720) {
    const oldNodes = [...code.children]; const oldRects = oldNodes.map(node => node.getBoundingClientRect());
    const pairs = commonPairs(source.map(token => token.character), target.map(token => token.character));
    const oldToNew = new Map(pairs); const newToOld = new Map(pairs.map(([a, b]) => [b, a]));
    const removing = oldNodes.filter((_, index) => !oldToNew.has(index));
    oldNodes.forEach((node, index) => {
      if (oldToNew.has(index)) return;
      node.classList.add('is-removing');
      node.style.opacity = '1';
      node.style.transform = 'translateY(0)';
      node.style.transition = `opacity ${duration / 3}ms ease, transform ${duration / 3}ms ease`;
    });
    await nextFrame();
    if (!active()) return;
    for (const node of removing) { node.style.opacity = '0'; node.style.transform = 'translateY(-8px)'; }
    await wait(Math.max(160, duration / 3));
    if (!active()) return;
    const next = target.map(({character, kind}, index) => {
      const oldIndex = newToOld.get(index);
      const node = oldIndex === undefined ? document.createElement(character === '\n' ? 'br' : 'span') : oldNodes[oldIndex];
      if (node.tagName !== 'BR') {
        node.className = `code-morph-char ${kind}` + (oldIndex === undefined ? ' is-entering' : '');
        node.textContent = character;
      }
      return node;
    });
    code.replaceChildren(...next);
    const moves = []; const entering = next.filter(node => node.classList.contains('is-entering'));
    for (const [oldIndex, newIndex] of pairs) {
      const node = next[newIndex]; const from = oldRects[oldIndex]; const to = node.getBoundingClientRect();
      const dx = from.left - to.left; const dy = from.top - to.top;
      if (dx || dy) { node.style.transform = `translate(${dx}px,${dy}px)`; moves.push(node); }
    }
    await nextFrame();
    if (!active()) return;
    for (const node of moves) { node.style.transition = `transform ${duration}ms cubic-bezier(.16,1,.3,1)`; node.style.transform = ''; }
    for (const node of entering) { node.style.transition = `opacity ${duration}ms ease, transform ${duration}ms cubic-bezier(.16,1,.3,1)`; node.style.opacity = '1'; node.style.transform = ''; }
    await wait(duration + 40);
  }
  async function playSignalCode(pre, code, original, sources, motion) {
    const target = codeTokens(code);
    const label = pre.parentElement.querySelector('[data-code-morph-language]');
    let cancelled = false;
    const active = () => !cancelled && !stopped && pre.isConnected && !motion.matches;
    const restore = () => code.replaceChildren(...original.map(node => node.cloneNode(true)));
    const cancel = () => {
      cancelled = true;
      restore();
      pre.dataset.codeMorphStage = 'complete';
      label.textContent = 'SolidJS 2 / Leptos';
    };
    const preference = () => { if (motion.matches) cancel(); };
    activeMorphs.add(cancel);
    motion.addEventListener('change', preference);
    try {
      for (const {tokens, name, stage} of sources) {
        if (!active()) break;
        label.textContent = name;
        codeChars(code, tokens);
        pre.dataset.codeMorphStage = stage;
        await wait(1600);
        if (!active()) break;
        await morphCode(code, tokens, target, active);
        if (!active()) break;
        restore();
        pre.dataset.codeMorphStage = `${stage}-gsx`;
        await wait(1300);
      }
    } finally {
      activeMorphs.delete(cancel);
      motion.removeEventListener('change', preference);
      if (!cancelled) cancel();
    }
  }
  function markCodeTokens() {
    for (const pre of document.querySelectorAll('pre[data-highlight-tokens]')) {
      if (pre.dataset.highlightReady) continue;
      const code = pre.querySelector('code');
      if (!code) continue;
      const names = new Set(pre.dataset.highlightTokens.split(' '));
      const walker = document.createTreeWalker(code, NodeFilter.SHOW_TEXT);
      const nodes = [];
      while (walker.nextNode()) nodes.push(walker.currentNode);
      for (const node of nodes) {
        const parts = node.data.split(/\b(\w+)\b/gu);
        if (!parts.some(part => names.has(part))) continue;
        const fragment = document.createDocumentFragment();
        for (const part of parts) {
          if (!names.has(part)) { fragment.append(part); continue; }
          const word = document.createElement('span');
          word.textContent = part; word.dataset.codeToken = part; fragment.append(word);
        }
        node.replaceWith(fragment);
      }
      pre.dataset.highlightReady = 'true';
    }
  }
  function setupSignalCode() {
    if (document.getElementById('solid-state') && !globalThis.gooseSolid?.accepted) return;
    markCodeTokens();
    for (const pre of document.querySelectorAll('[data-code-morph="signals"]')) {
      const code = pre.querySelector('code'); if (!code || codeMorphState.has(code)) continue;
      code.dataset.copySource = code.textContent;
      const motion = matchMedia('(prefers-reduced-motion: reduce)');
      if (motion.matches || !('IntersectionObserver' in globalThis)) continue;
      const original = [...code.childNodes].map(node => node.cloneNode(true));
      const solid = pre.parentElement.querySelector('#doc-derived-solid');
      const leptos = pre.parentElement.querySelector('#doc-derived-leptos');
      if (!solid || !leptos) continue;
      const sources = [
        {tokens: codeTokens(solid), name: 'SolidJS 2 / TSX', stage: 'solid'},
        {tokens: codeTokens(leptos), name: 'Leptos / Rust', stage: 'leptos'},
      ];
      const reveal = new IntersectionObserver(entries => {
        if (!entries.some(entry => entry.isIntersecting)) return;
        reveal.disconnect();
        void playSignalCode(pre, code, original, sources, motion);
      }, {rootMargin: '0px 0px -12% 0px', threshold: .1});
      codeMorphState.set(code, reveal);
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
    for (const cancel of activeMorphs) cancel();
    for (const observer of records.values()) observer.disconnect();
    records.clear();
    featureObserver?.disconnect();
  });
  addEventListener('pageshow', () => { stopped = false; schedule(); setupFeatureBlocks(); });
  schedule();
  setupFeatureBlocks();
  setupSignalCode();
})();
