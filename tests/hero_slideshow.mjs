// Source-backed landing-story controls, timing and responsive presentation.
import assert from 'node:assert/strict';
import {chromium, firefox} from 'playwright';
import {existsSync, mkdirSync, readFileSync, readdirSync, writeFileSync} from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import {testPort} from './ports.mjs';

const origin = process.env.GANDR_SITE_ORIGIN ?? 'http://127.0.0.1:5575';
testPort(new URL(origin).port, 5575);
const out = 'build/hero-slideshow';
mkdirSync(out, {recursive: true});
const reports = [];
const titles = [
  'Native execution. No lifetime annotations. No garbage collector.',
  'Signals built into the language.',
  'Fine-grained reactivity.',
  'Async belongs in the graph.',
  'Resume where the server left off.',
  'Stream now. Fill placeholders later.',
  'Built for agents and the people that love them.',
];
function executable(name, type) {
  if (existsSync(type.executablePath())) return type.executablePath();
  const cache = path.join(os.homedir(), '.cache/ms-playwright');
  for (const entry of readdirSync(cache).filter(x => x.startsWith(name === 'chromium' ? 'chromium_headless_shell-' : 'firefox-')).sort().reverse()) {
    const file = path.join(cache, entry, name === 'chromium' ? 'chrome-headless-shell-linux64/chrome-headless-shell' : 'firefox/firefox');
    if (existsSync(file)) return file;
  }
  throw Error('Missing browser: ' + name);
}
for (const [name, type] of [['chromium', chromium], ['firefox', firefox]]) {
  const browser = await type.launch({headless: true, executablePath: executable(name, type)});
  try {
    const page = await browser.newPage({viewport: {width: 1440, height: 1000}});
    const errors = [];
    page.on('pageerror', error => errors.push(error.message));
    await page.goto(origin + '/');
    await page.waitForFunction(() => globalThis.gooseSolid?.accepted);
    const hero = page.locator('.hero-features');
    await hero.locator('.reveal-word').first().waitFor();
    const slides = hero.locator('.hero-feature-slide');
    const dots = hero.locator('.hero-feature-dot');
    assert.equal(await slides.count(), titles.length);
    assert(await slides.first().locator('.hero-feature-detail').evaluate(node => parseFloat(getComputedStyle(node).fontSize) < parseFloat(getComputedStyle(node.parentElement).fontSize)));
    for (const [index, names] of [['Goose'], ['SolidJS'], ['SolidJS'], ['SolidJS 2'], ['Qwik'], ['SolidJS', 'Leptos'], ['Goose']].entries()) {
      for (const name of names) {
        const credit = slides.nth(index).locator('.hero-feature-note').getByRole('link', {name, exact: true, includeHidden: true});
        assert.equal(await credit.count(), 1, `slide ${index + 1} credits ${name}`);
        assert.match(await credit.getAttribute('href'), /^https:\/\//);
      }
    }
    assert.equal(await slides.nth(4).getByRole('link', {name: 'Qwik', includeHidden: true}).getAttribute('href'), 'https://qwik.dev/docs/concepts/resumable/');
    for (const viewport of [{width: 1440, height: 1000}, {width: 1024, height: 800}, {width: 390, height: 844}]) {
      await page.setViewportSize(viewport);
      for (let index = 0; index < titles.length; index++) {
        await dots.nth(index).click();
        const active = hero.locator('.hero-feature-slide:not([hidden])');
        assert.equal(await active.count(), 1);
        assert.equal((await active.locator('h2').textContent()).trim(), titles[index]);
        assert.equal(await dots.nth(index).getAttribute('aria-pressed'), 'true');
        const footerGap = await active.locator('.hero-feature-note').last().evaluate(node => document.querySelector('.hero-feature-controls').getBoundingClientRect().top - node.getBoundingClientRect().bottom);
        assert(footerGap >= 10 && footerGap <= 28, `attribution stays above controls: ${footerGap}`);
        await active.locator('.reveal-word').last().evaluate(node => Promise.all(node.getAnimations().map(animation => animation.finished)));
        assert(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth + 1));
        if (viewport.width > 760) {
          const geometry = await page.evaluate(() => {
            const logo = document.querySelector('.hero-logo').getBoundingClientRect();
            const story = document.querySelector('.hero-features').getBoundingClientRect();
            const preview = document.querySelector('.hero-workbench .showcase').getBoundingClientRect();
            const copy = document.querySelector('.hero-copy').getBoundingClientRect();
            const hero = document.querySelector('.hero').getBoundingClientRect();
            const background = document.querySelector('#hero-reactions').getBoundingClientRect();
            const controls = document.querySelector('.hero-feature-controls').getBoundingClientRect();
            return {logoWidth: logo.width, logoRight: logo.right, storyLeft: story.left, storyBottom: story.bottom, previewTop: preview.top, copyTop: copy.top, heroBottom: hero.bottom, backgroundBottom: background.bottom, controlsBottom: controls.bottom};
          });
          assert(geometry.storyLeft >= geometry.logoRight, 'story sits to the right of mascot');
          assert(geometry.previewTop >= geometry.storyBottom, 'story does not overlap the code example');
          assert(geometry.previewTop >= geometry.heroBottom, 'preview follows hero in normal flow');
          assert(Math.abs(geometry.copyTop - geometry.previewTop) < 2, 'intro and preview share their row');
          assert(Math.abs(geometry.backgroundBottom - geometry.heroBottom) < 2, 'reaction background ends with hero');
          assert(geometry.heroBottom - geometry.controlsBottom >= 0 && geometry.heroBottom - geometry.controlsBottom <= 36, 'carousel controls sit along hero bottom');
          if (viewport.width === 1440) assert.equal(geometry.logoWidth, 581);
        }
        if (name === 'chromium' && (viewport.width === 1440 || index === 1)) {
          await page.screenshot({path: `${out}/${name}-${viewport.width}-slide-${index + 1}.png`});
        }
      }
    }
    assert.equal(await hero.locator('#doc-derived-example').textContent(), readFileSync('website/snippets/Derived.gsx', 'utf8'));
    assert.equal(await hero.locator('#doc-async-memo-effect').textContent(), readFileSync('website/snippets/AsyncMemoEffect.gsx', 'utf8'));
    assert(await hero.locator('.syntax-keyword').count() > 0);
    assert.equal(await page.locator('#doc-derived-example').count(), 1);
    await page.setViewportSize({width: 1440, height: 1000});
    await hero.getByRole('button', {name: 'Show native compilation', exact: true}).click();
    await hero.getByRole('button', {name: 'Previous feature', exact: true}).click();
    assert.equal((await hero.locator('.hero-feature-count').textContent()).trim(), '7 / 7');
    await hero.getByRole('button', {name: 'Next feature', exact: true}).click();
    assert.equal((await hero.locator('.hero-feature-count').textContent()).trim(), '1 / 7');
    await page.clock.install();
    await hero.getByRole('button', {name: 'Play', exact: true}).click();
    await page.clock.fastForward(8501);
    assert.equal((await hero.locator('.hero-feature-count').textContent()).trim(), '2 / 7');
    await hero.getByRole('button', {name: 'Pause', exact: true}).click();
    await page.clock.fastForward(20000);
    assert.equal((await hero.locator('.hero-feature-count').textContent()).trim(), '2 / 7');
    const counter = page.locator('.showcase .live-preview');
    await counter.getByRole('button', {name: '+1', exact: true}).click();
    await counter.getByRole('button', {name: '+1', exact: true}).click();
    assert.match((await counter.textContent()).replace(/\s/g, ''), /2×2=4/);
    assert.deepEqual(errors, []);

    const reduced = await browser.newContext({reducedMotion: 'reduce', viewport: {width: 1440, height: 1000}});
    try {
      const quiet = await reduced.newPage();
      await quiet.goto(origin + '/');
      await quiet.waitForFunction(() => globalThis.gooseSolid?.accepted);
      assert.equal(await quiet.locator('.reveal-word').first().evaluate(node => getComputedStyle(node).animationName), 'none');
      assert(!(await quiet.locator('.hero-feature-play').isVisible()));
      await quiet.clock.install();
      await quiet.clock.fastForward(20000);
      assert.equal((await quiet.locator('.hero-feature-count').textContent()).trim(), '1 / 7');
      await quiet.getByRole('button', {name: 'Next feature', exact: true}).click();
      assert.equal((await quiet.locator('.hero-feature-count').textContent()).trim(), '2 / 7');
    } finally { await reduced.close(); }
    reports.push({engine: name, slides: titles.length, viewports: 3, wordReveal: true, inspirationCredits: true, sourceFidelity: true, manualAndTimerControls: true, reducedMotion: true, counterRetained: true});
  } finally { await browser.close(); }
}
writeFileSync(`${out}/browser-proof.json`, JSON.stringify({reports, fullSuiteRun: false}, null, 2) + '\n');
console.log(JSON.stringify({reports}));
