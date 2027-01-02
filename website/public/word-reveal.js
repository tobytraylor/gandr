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
    if (!roots.size && !document.querySelector('[data-code-revisions]')) { readiness.disconnect(); return; }
    if (document.getElementById('solid-state') && !globalThis.gooseSolid?.accepted) {
      readiness.observe(document.body, {subtree: true, childList: true, characterData: true});
      return;
    }
    readiness.disconnect();
    setupSignalCode();
    setupCodeRevisions();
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
    let line = 0;
    while (walker.nextNode()) {
      const node = walker.currentNode;
      const kind = [...node.parentElement.classList].find(name => name.startsWith('syntax-')) || '';
      for (const text of node.data.replace(/\r/gu, '').match(/\n|[\p{L}_][\p{L}\p{N}_]*|\d+|[^\S\n]+|[^\s]/gu) ?? []) {
        const reusable = kind !== 'syntax-keyword' && /^[\p{L}_\d]/u.test(text);
        tokens.push({text, kind, key: reusable ? line + ':' + text : ''});
        if (text === '\n') line++;
      }
    }
    while (tokens.length && !tokens.at(-1).text.trim()) tokens.pop();
    return tokens;
  }
  function codeToken({text, kind}) {
    if (text === '\n') return document.createElement('br');
    const node = document.createElement('span');
    node.className = kind ? `code-morph-token ${kind}` : 'code-morph-token';
    node.textContent = text;
    return node;
  }
  function commonPairs(before, after) {
    const rows = Array.from({length: before.length + 1}, () => new Uint16Array(after.length + 1));
    const matches = (i, j) => before[i] && before[i] === after[j];
    for (let i = before.length - 1; i >= 0; i -= 1) for (let j = after.length - 1; j >= 0; j -= 1)
      rows[i][j] = matches(i, j) ? rows[i + 1][j + 1] + 1 : Math.max(rows[i + 1][j], rows[i][j + 1]);
    const pairs = []; let i = 0; let j = 0;
    while (i < before.length && j < after.length) {
      if (matches(i, j)) { pairs.push([i, j]); i += 1; j += 1; }
      else if (rows[i + 1][j] > rows[i][j + 1]) i += 1; else j += 1;
    }
    return pairs;
  }
  const codeRevisions = new WeakSet();
  function revisionLines(code) {
    const fragment = document.createDocumentFragment();
    const lines = [];
    const startLine = () => {
      const line = document.createElement('span');
      line.className = 'code-revision-line';
      lines.push(line);
      fragment.append(line);
      return line;
    };
    let line = startLine();
    const walker = document.createTreeWalker(code, NodeFilter.SHOW_TEXT);
    while (walker.nextNode()) {
      const node = walker.currentNode;
      const chunks = node.data.split('\n');
      for (const [index, content] of chunks.entries()) {
        if (index) {
          fragment.append('\n');
          line = startLine();
        }
        if (!content) continue;
        const syntax = [...node.parentElement.classList].find(name => name.startsWith('syntax-'));
        for (const token of content.match(/[\p{L}\p{N}_]+|[^\s]|[^\S\n]+/gu) ?? []) {
          const span = document.createElement('span');
          span.className = syntax ? `code-revision-token ${syntax}` : 'code-revision-token';
          span.textContent = token;
          line.append(span);
        }
      }
    }
    if (!lines.at(-1).textContent) lines.pop().remove();
    code.classList.add('code-revision-lines');
    code.replaceChildren(fragment);
    return lines.map(node => node.textContent);
  }
  function pairRevisionEdits(before, after) {
    const starts = [[-1, -1], ...commonPairs(before, after), [before.length, after.length]];
    const edits = [];
    for (let i = 1; i < starts.length; i++) {
      const [oldStart, newStart] = starts[i - 1];
      const [oldEnd, newEnd] = starts[i];
      if (oldEnd - oldStart === 2 && newEnd - newStart === 2) edits.push([oldStart + 1, newStart + 1]);
    }
    return {aligned: starts.slice(1, -1), edits};
  }
  function setupCodeRevisions() {
    if (document.getElementById('solid-state') && !globalThis.gooseSolid?.accepted) return;
    for (const frame of document.querySelectorAll('[data-code-revisions]')) {
      if (codeRevisions.has(frame)) continue;
      const panes = [...frame.querySelectorAll('[data-code-revision]')];
      const codes = panes.map(pre => pre.querySelector('code'));
      if (codes.some(code => !code || code.textContent.split('\n').length > 160)) continue;
      codeRevisions.add(frame);
      const revisions = codes.map(revisionLines);
      const motion = matchMedia('(prefers-reduced-motion: reduce)');
      let step = Number(frame.dataset.codeRevisions);
      let animations = [];
      let ghost;
      const clear = () => {
        for (const animation of animations) animation.cancel();
        animations = [];
        ghost?.remove();
        ghost = undefined;
      };
      motion.addEventListener('change', clear);
      new MutationObserver(() => {
        const previous = step;
        step = Number(frame.dataset.codeRevisions);
        if (previous === step) return;
        clear();
        if (motion.matches || stopped || !panes[step]?.clientWidth) return;
        const {aligned, edits} = pairRevisionEdits(revisions[previous], revisions[step]);
        const outgoing = panes[previous].cloneNode(true);
        outgoing.classList.add('code-revision-ghost');
        outgoing.setAttribute('aria-hidden', 'true');
        outgoing.removeAttribute('data-code-revision');
        outgoing.removeAttribute('data-gs-node');
        for (const node of outgoing.querySelectorAll('[id], [data-gs-node]')) {
          node.removeAttribute('id');
          node.removeAttribute('data-gs-node');
        }
        outgoing.hidden = false;
        ghost = outgoing;
        frame.append(outgoing);
        const oldLines = [...outgoing.querySelectorAll('.code-revision-line')];
        const newLines = [...codes[step].children];
        // Read both layouts before animating either set of lines.
        const retained = new Set();
        const moved = new Set();
        const oldTop = outgoing.getBoundingClientRect().top;
        const newTop = panes[step].getBoundingClientRect().top;
        const rects = nodes => nodes.map(node => node.getBoundingClientRect());
        const oldRects = rects(oldLines);
        const newRects = rects(newLines);
        const oldHeight = outgoing.getBoundingClientRect().height;
        const newHeight = panes[step].getBoundingClientRect().height;
        const motionQueue = [];
        const removals = [];
        const insertions = [];
        const track = (before, after) => {
          retained.add(before);
          moved.add(after);
          motionQueue.push([newLines[after], 0, (oldRects[before].top - oldTop) - (newRects[after].top - newTop)]);
        };
        for (const [before, after] of aligned) {
          oldLines[before].style.visibility = 'hidden';
          track(before, after);
        }
        for (const [before, after] of edits) {
          const oldTokens = [...oldLines[before].children];
          const newTokens = [...newLines[after].children];
          if (oldTokens.length > 160 || newTokens.length > 160) continue;
          const keys = tokens => tokens.map(token => token.textContent.trim() ? token.textContent : '');
          const pairs = commonPairs(keys(oldTokens), keys(newTokens));
          if (!pairs.some(([i]) => /[\p{L}\p{N}_]/u.test(oldTokens[i].textContent))) continue;
          track(before, after);
          const oldTokenRects = rects(oldTokens);
          const newTokenRects = rects(newTokens);
          const keptTokens = new Set();
          const movedTokens = new Set();
          for (const [i, j] of pairs) {
            keptTokens.add(i);
            movedTokens.add(j);
            oldTokens[i].style.visibility = 'hidden';
            motionQueue.push([newTokens[j], oldTokenRects[i].left - newTokenRects[j].left,
              (oldTokenRects[i].top - oldRects[before].top) - (newTokenRects[j].top - newRects[after].top)]);
          }
          oldTokens.forEach((token, i) => { if (!keptTokens.has(i) && token.textContent.trim()) removals.push(token); });
          newTokens.forEach((token, i) => { if (!movedTokens.has(i) && token.textContent.trim()) insertions.push(token); });
        }
        oldLines.forEach((node, index) => {
          if (!retained.has(index) && node.textContent.trim()) removals.push(node);
        });
        const fadeOut = removals.length ? 130 : 0;
        const shifts = motionQueue.filter(([, x, y]) => Math.abs(x) > .5 || Math.abs(y) > .5);
        const heightChanges = Math.abs(oldHeight - newHeight) > .5;
        const moveTime = shifts.length || heightChanges ? 230 : 0;
        if (heightChanges) animations.push(frame.animate(
          [{height: `${oldHeight}px`}, {height: `${newHeight}px`}],
          {duration: moveTime, delay: fadeOut, fill: 'backwards', easing: 'ease-out'}));
        for (const node of removals) {
          animations.push(node.animate([{opacity: 1}, {opacity: 0}], {duration: fadeOut, fill: 'forwards'}));
        }
        for (const [node, x, y] of shifts) {
          animations.push(node.animate(
            [{transform: `translate(${x}px, ${y}px)`}, {transform: 'none'}],
            {duration: moveTime, delay: fadeOut, fill: 'backwards', easing: 'ease-out'}));
        }
        newLines.forEach((node, index) => {
          if (!moved.has(index) && node.textContent.trim()) insertions.push(node);
        });
        for (const node of insertions) {
          animations.push(node.animate([{opacity: 0}, {opacity: 1}],
            {duration: 180, delay: fadeOut + moveTime, fill: 'backwards', easing: 'ease-out'}));
        }
        void Promise.allSettled(animations.map(animation => animation.finished)).then(() => {
          if (ghost === outgoing) clear();
        });
      }).observe(frame, {attributes: true, attributeFilter: ['data-code-revisions']});
    }
  }
  const wait = time => new Promise(resolve => setTimeout(resolve, time));
  async function morphCode(pre, code, source, target, stage, active) {
    const oldNodes = [...code.children];
    const pairs = commonPairs(source.map(token => token.key), target.map(token => token.key));
    const retained = new Set(pairs.map(([oldIndex]) => oldIndex));
    const fadeTime = 180;
    const moveTime = 360;
    oldNodes.forEach((node, index) => {
      if (!retained.has(index) && source[index].text.trim()) {
        node.animate([{opacity: 1}, {opacity: 0}], {duration: fadeTime, fill: 'forwards'});
      }
    });
    await wait(fadeTime);
    if (!active()) return;

    const before = code.getBoundingClientRect();
    const oldRects = oldNodes.map(node => node.getBoundingClientRect());
    const next = target.map(codeToken);
    code.replaceChildren(...next);
    const after = code.getBoundingClientRect();
    const maxSlide = parseFloat(getComputedStyle(code).fontSize) * 5;
    const moving = new Set();
    for (const [oldIndex, newIndex] of pairs) {
      const node = next[newIndex];
      const from = oldRects[oldIndex];
      const to = node.getBoundingClientRect();
      const dx = (from.left - before.left) - (to.left - after.left);
      const dy = (from.top - before.top) - (to.top - after.top);
      // Rearrangements across wrapped lines or across the expression use a
      // fade. Nearby identifiers can move along their existing baseline.
      if (Math.abs(dy) > 1 || Math.abs(dx) > maxSlide) continue;
      moving.add(newIndex);
      if (Math.abs(dx) > .5) {
        node.animate([{transform: `translateX(${dx}px)`}, {transform: 'none'}],
          {duration: moveTime, easing: 'cubic-bezier(.25,.65,.35,1)'});
      }
    }
    next.forEach((node, index) => {
      if (!moving.has(index) && target[index].text.trim()) {
        node.animate([{opacity: 0}, {opacity: 1}],
          {duration: fadeTime, delay: moveTime, easing: 'ease-out', fill: 'backwards'});
      }
    });
    pre.dataset.codeMorphStage = `${stage}-transition`;
    await wait(moveTime + fadeTime);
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
        if (stage === 'leptos') {
          const fade = code.animate([{opacity: 1}, {opacity: 0}], {duration: 180, fill: 'forwards'});
          await wait(180);
          fade.cancel();
          if (!active()) break;
        }
        label.textContent = name;
        code.replaceChildren(...tokens.map(codeToken));
        pre.dataset.codeMorphStage = stage;
        code.animate([{opacity: 0}, {opacity: 1}], {duration: 220, easing: 'ease-out'});
        await wait(1600);
        if (!active()) break;
        await morphCode(pre, code, tokens, target, stage, active);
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
      const replay = pre.parentElement.querySelector('[data-code-morph-replay]');
      if (!solid || !leptos || !replay) continue;
      const sources = [
        {tokens: codeTokens(solid), name: 'SolidJS 2 / TSX', stage: 'solid'},
        {tokens: codeTokens(leptos), name: 'Leptos / Rust', stage: 'leptos'},
      ];
      let playing = false;
      const play = async () => {
        if (playing || motion.matches || stopped) return;
        playing = true;
        replay.setAttribute('aria-disabled', 'true');
        try {
          await playSignalCode(pre, code, original, sources, motion);
        } finally {
          playing = false;
          replay.removeAttribute('aria-disabled');
        }
      };
      const reveal = new IntersectionObserver(entries => {
        if (!entries.some(entry => entry.isIntersecting)) return;
        reveal.disconnect();
        void play();
      }, {rootMargin: '0px 0px -12% 0px', threshold: .1});
      replay.hidden = false;
      motion.addEventListener('change', () => { replay.hidden = motion.matches; });
      replay.addEventListener('click', () => { reveal.disconnect(); void play(); });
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
