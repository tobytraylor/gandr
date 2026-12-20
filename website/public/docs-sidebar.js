// Keep the selected article visible without scrolling the document or resetting
// an already useful sidebar position during retained-shell navigation.
(() => {
  let pending = false;
  const reveal = () => {
    pending = false;
    const panel = document.querySelector('.docs-layout .docs-sidebar');
    const active = panel?.querySelector('[aria-current="page"]');
    if (!active) return;
    for (let parent = active.parentElement; parent && parent !== panel; parent = parent.parentElement) {
      if (parent.tagName === 'DETAILS') parent.open = true;
    }
    if (panel.scrollHeight <= panel.clientHeight) return;
    const bounds = panel.getBoundingClientRect();
    const item = active.getBoundingClientRect();
    if (item.top < bounds.top + 12) panel.scrollTop += item.top - bounds.top - 12;
    else if (item.bottom > bounds.bottom - 12) panel.scrollTop += item.bottom - bounds.bottom + 12;
  };
  const schedule = () => {
    if (!pending) { pending = true; requestAnimationFrame(reveal); }
  };
  document.addEventListener('gandr:document-mounted', schedule);
  addEventListener('pageshow', schedule);
  document.fonts?.ready.then(schedule);
  schedule();
})();
