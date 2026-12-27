// HTML placement only; compiled Goose starts/coordinates work and renders bytes.
// Initial HTML loads this script before any streamed patch scripts execute.
(() => {
  const anchor = key => {
    if (!/^\d+-\d+-\d+$/.test(key)) throw Error('Invalid streamed output identity');
    const node = document.querySelector(`template[data-region="${key}"]`);
    if (!node) throw Error('Missing streamed output anchor');
    return node;
  };
  const clearFallback = (key, end) => {
    const start = document.querySelector(`template[data-region-fallback="${key}"]`);
    if (!start) return;
    if (start.parentNode !== end.parentNode)
      throw Error('Invalid streamed fallback range');
    const nodes = [];
    for (let node = start.nextSibling; node !== end; node = node.nextSibling) {
      if (!node) throw Error('Missing streamed fallback end');
      nodes.push(node);
    }
    for (const node of nodes) node.remove();
    start.remove();
  };
  globalThis.GandrStream = Object.freeze({
    patch(script) {
      const patch = script.previousElementSibling;
      if (!(patch instanceof HTMLTemplateElement) || !patch.dataset.gandrPatch)
        throw Error('Missing streamed output packet');
      const node = anchor(patch.dataset.gandrPatch);
      clearFallback(patch.dataset.gandrPatch, node);
      node.before(patch.content);
      patch.remove();
      script.remove();
    },
    finish(script, key, status) {
      const node = anchor(key);
      clearFallback(key, node);
      if (status === 3) {
        const failure = document.createElement('span');
        failure.dataset.regionError = '';
        failure.textContent = 'Component failed';
        node.before(failure);
      }
      node.remove();
      script.remove();
    },
  });
})();
