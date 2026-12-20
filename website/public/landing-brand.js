// Transfer the landing-page brand from the large mascot to the sticky header.
(() => {
  let pending = 0;
  const update = () => {
    pending = 0;
    const logo = document.querySelector('.hero-logo');
    const header = document.querySelector('.site-header');
    if (header) {
      document.documentElement.style.setProperty('--site-header-height', `${header.getBoundingClientRect().height}px`);
    }
    document.documentElement.classList.toggle('past-hero-logo', Boolean(
      logo && header &&
      logo.getBoundingClientRect().bottom <= header.getBoundingClientRect().bottom
    ));
  };
  const schedule = () => {
    if (!pending) pending = requestAnimationFrame(update);
  };
  const resized = new ResizeObserver(schedule);
  const observe = () => {
    resized.disconnect();
    for (const node of document.querySelectorAll('.hero-logo, .site-header')) resized.observe(node);
    schedule();
  };
  addEventListener('scroll', schedule, {passive: true});
  addEventListener('resize', schedule, {passive: true});
  addEventListener('pageshow', observe);
  document.addEventListener('gandr:document-mounted', observe);
  document.fonts?.ready.then(schedule);
  observe();
})();
