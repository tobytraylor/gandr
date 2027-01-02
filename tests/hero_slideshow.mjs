// Focused landing feature-block and scroll presentation check.
import assert from 'node:assert/strict';
import {chromium, firefox} from 'playwright';
import {existsSync, mkdirSync, readFileSync, readdirSync, writeFileSync} from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import {testPort} from './ports.mjs';

const origin = process.env.GANDR_SITE_ORIGIN ?? 'http://127.0.0.1:5575';
testPort(new URL(origin).port, 5575);
const out = 'build/landing-scroll';
mkdirSync(out, {recursive: true});
function executable(name, type) {
  if (existsSync(type.executablePath())) return type.executablePath();
  const cache = path.join(os.homedir(), '.cache/ms-playwright');
  for (const entry of readdirSync(cache).filter(x => x.startsWith(name === 'chromium' ? 'chromium_headless_shell-' : 'firefox-')).sort().reverse()) {
    const file = path.join(cache, entry, name === 'chromium' ? 'chrome-headless-shell-linux64/chrome-headless-shell' : 'firefox/firefox');
    if (existsSync(file)) return file;
  }
  throw Error('Missing browser: ' + name);
}
const reports = [];
for (const [name, type] of [['chromium', chromium], ['firefox', firefox]]) {
  const browser = await type.launch({headless: true, executablePath: executable(name, type)});
  try {
    const page = await browser.newPage({viewport: {width: 1440, height: 1000}});
    await page.addInitScript(() => {
      Object.defineProperty(navigator, 'clipboard', {configurable: true, value: {writeText: text => { window.__gandrCopied = text; return Promise.resolve(); }}});
      window.__gandrMorphs = [];
      window.__gandrMotion = [];
      new MutationObserver(records => {
        for (const {target} of records) {
          const stage = target.dataset.codeMorphStage;
          if (stage?.endsWith('-transition')) {
            const effects = [...target.querySelectorAll('.code-morph-token')].flatMap(node =>
              node.getAnimations().map(({effect}) => ({
                text: node.textContent,
                frames: effect.getKeyframes(),
                delay: effect.getTiming().delay,
                duration: effect.getTiming().duration,
              })));
            window.__gandrMotion.push({stage, effects});
          }
          if (stage !== 'solid' && stage !== 'leptos') continue;
          const keywords = [...target.querySelectorAll('.code-morph-token.syntax-keyword')].map(node => node.textContent).join('');
          window.__gandrMorphs.push({stage, keywords});
        }
      }).observe(document, {subtree: true, attributes: true, attributeFilter: ['data-code-morph-stage']});
    });
    const errors = [];
    page.on('pageerror', error => errors.push(error.message));
    let illustrationResponse;
    page.on('response', response => {
      if (new URL(response.url()).pathname === '/graphics/effects/async-rendering.wasm') illustrationResponse = response;
    });
    await page.goto(origin + '/');
    await page.waitForFunction(() => globalThis.gooseSolid?.accepted);
    const hero = page.locator('.hero-features');
    const blocks = hero.locator('.hero-feature-block');
    assert.equal(await hero.locator('.hero-feature-slide').count(), 0);
    assert.equal(await hero.locator('.hero-feature-controls').count(), 0);
    assert.equal(await blocks.count(), 10);
    assert.equal(await hero.locator('#feature-memory-visual').count(), 1);
    for (let index = 0; index < await blocks.count(); index++) {
      await blocks.nth(index).scrollIntoViewIfNeeded();
      await page.waitForFunction(i => document.querySelectorAll('.hero-feature-block')[i].dataset.featureState === 'visible', index);
    }
    assert.equal(await page.locator('h1').count(), 1);
    assert.equal(await page.locator('script[src="/async-graph.js"]').count(), 0);
    assert.equal(await page.locator('script[src="/document-clock.js"]').count(), 1);
    assert.equal(await page.locator('.gandr-document-clock').count(), 2);
    const derivedSource = readFileSync('website/snippets/Derived.gsx', 'utf8');
    const derived = hero.locator('#doc-derived-example');
    assert.equal(await derived.count(), 1);
    await hero.locator('[data-code-morph-stage="complete"]').waitFor();
    assert.deepEqual(await page.evaluate(() => window.__gandrMorphs), [
      {stage: 'solid', keywords: 'constconstconst'},
      {stage: 'leptos', keywords: 'letletletmovemove'},
    ]);
    const motion = await page.evaluate(() => window.__gandrMotion);
    assert.deepEqual(motion.map(({stage}) => stage), ['solid-transition', 'leptos-transition']);
    for (const {effects} of motion) {
      const slides = effects.filter(({frames}) => frames[0].transform);
      const fades = effects.filter(({frames}) => frames[0].opacity === '0');
      assert(slides.some(({text}) => ['price', 'quantity', 'total'].includes(text)), JSON.stringify(effects));
      assert(slides.every(({frames}) => frames[0].transform.startsWith('translateX(')));
      assert.equal(fades.filter(({text}) => text === 'signal').length, 3);
      assert(fades.every(({frames, delay}) => !frames[0].transform &&
        delay >= Math.max(...slides.map(({duration}) => duration))));
    }
    await page.waitForFunction(source => {
      const code = document.querySelector('#doc-derived-example');
      return code && !code.querySelector('.code-morph-token') && code.textContent === source;
    }, derivedSource);
    assert.equal(await derived.textContent(), derivedSource);
    const replayComparison = hero.getByRole('button', {name: 'Replay comparison'});
    await replayComparison.click();
    await hero.locator('[data-code-morph-stage="solid"]').waitFor();
    await hero.locator('[data-code-morph-stage="solid-gsx"]').waitFor();
    await hero.locator('[data-code-morph-stage="leptos"]').waitFor();
    await hero.locator('[data-code-morph-stage="leptos-gsx"]').waitFor();
    await hero.locator('[data-code-morph-stage="complete"]').waitFor();
    assert.equal(await derived.textContent(), derivedSource);
    const gaps = await blocks.evaluateAll(cards => cards.map(card => {
      const title = card.querySelector('h2');
      const eyebrow = title.previousElementSibling;
      return title.offsetTop - eyebrow.offsetTop - eyebrow.offsetHeight;
    }));
    assert(gaps.every(gap => Math.abs(gap - gaps[0]) <= 1), String(gaps));
    assert.equal(await blocks.locator('.hero-feature-footer .hero-feature-learn').count(), await blocks.count());
    const foot = await blocks.evaluateAll(cards => cards.map(card =>
      card.getBoundingClientRect().bottom - card.querySelector('.hero-feature-footer').getBoundingClientRect().bottom
    ));
    assert(foot.every(gap => Math.abs(gap - foot[0]) <= 1), String(foot));
    assert.equal(await hero.locator('#doc-derived-solid').textContent(), readFileSync('website/snippets/DerivedSolid.tsx', 'utf8'));
    assert.equal(await hero.locator('#doc-derived-leptos').textContent(), readFileSync('website/snippets/DerivedLeptos.rs', 'utf8'));
    assert.equal(await hero.locator('#doc-coherent-dashboard').textContent(), readFileSync('website/snippets/CoherentDashboard.gsx', 'utf8'));
    const desktopScene = hero.locator('#feature-coherent-updates svg');
    await desktopScene.scrollIntoViewIfNeeded();
    const codeBox = await hero.locator('.hero-coherent-code').boundingBox();
    const browserBox = await desktopScene.locator('[data-scene-panel="browser"] > rect').first().boundingBox();
    const networkBox = await desktopScene.locator('[data-scene-panel="network"] > rect').first().boundingBox();
    assert(codeBox.x + codeBox.width < browserBox.x && Math.abs(browserBox.y - codeBox.y) < 4);
    assert(browserBox.y + browserBox.height < networkBox.y && networkBox.height < browserBox.height);
    assert.equal(await hero.locator('#doc-hero-async-boundaries').textContent(), readFileSync('website/snippets/RemoteAsync.gsx', 'utf8'));
    assert.equal(await hero.locator('#doc-hero-async-request-adapter').textContent(), readFileSync('examples/async/capabilities.goose', 'utf8'));
    assert.equal(await hero.locator('h2').filter({hasText: 'Goose has no heap, only stacks'}).count(), 1);
    assert.equal(await hero.locator('.hero-feature-legend').count(), 0);
    const copy = hero.locator('.hero-signal-code').locator('xpath=preceding-sibling::div[contains(@class,"code-tools")]//button');
    assert.equal(await copy.count(), 1);
    await copy.click();
    await page.waitForFunction(source => window.__gandrCopied === source, derivedSource);
    const timing = hero.locator('[data-async-graph]');
    await timing.scrollIntoViewIfNeeded();
    await timing.locator('[data-async-replay]').click();
    assert.deepEqual(await timing.locator('.hero-async-code-line > code').evaluateAll(nodes => nodes.map(node => node.dataset.asyncCall)), ['summary', 'user', 'join']);
    await page.waitForFunction(() => {
      const call = name => document.querySelector(`[data-async-call="${name}"]`);
      return call('user')?.dataset.asyncState === 'active' && call('flags')?.dataset.asyncState === 'active' && call('summary')?.dataset.asyncState === 'waiting';
    });
    await page.waitForFunction(() => {
      const call = document.querySelector('[data-async-call="user"]');
      return call?.dataset.asyncSettling === 'true' && call.textContent === 'fetchNumber(1)' &&
        getComputedStyle(call).transitionProperty.includes('filter');
    });
    await page.waitForFunction(() => {
      const flags = document.querySelector('[data-async-call="flags"]');
      return flags?.textContent === '4' && getComputedStyle(flags).animationName === 'hero-async-resolve' &&
        document.querySelector('[data-async-call="summary"]')?.dataset.asyncState === 'active' &&
        document.querySelector('[data-async-call="user"]')?.dataset.asyncState === 'resolved';
    });
    await page.waitForFunction(() => document.querySelector('[data-async-call="join"]')?.textContent === '29');
    const owned = hero.locator('.hero-feature-owned');
    const timeline = JSON.parse(readFileSync('tests/fixtures/async-row-reinsert.json', 'utf8'));
    assert.deepEqual(await owned.locator('.hero-owned-times li').allTextContents(),
      timeline.steps.map(({at}) => `${at} ms`));
    const currentTime = owned.locator('.hero-owned-times [aria-current="step"]');
    await owned.getByRole('button', {name: 'Remove row'}).click();
    await owned.getByText('Removed', {exact: true}).waitFor();
    await owned.getByRole('button', {name: 'Re-add key 1'}).click();
    await owned.getByRole('button', {name: 'Deliver the old reply'}).click();
    await page.waitForFunction(() => document.querySelector('[data-owned-old]').textContent === 'Late reply 999 discarded');
    assert.equal(await currentTime.textContent(), '12 ms');
    assert.equal(await owned.locator('[data-owned-row]').textContent(), 'Generation B · Loading');
    assert.equal(await owned.locator('[data-owned-first-failure]').isVisible(), false);
    await owned.getByRole('button', {name: 'Hypothetical bug'}).click();
    await owned.getByText('First failure at 12 ms:', {exact: false}).waitFor();
    await owned.getByRole('button', {name: 'Deliver the fresh reply'}).click();
    await owned.getByText('Reply 0 accepted', {exact: true}).waitFor();
    assert.equal(await currentTime.textContent(), '20 ms');
    assert.equal(await owned.locator('[data-owned-row]').textContent(), 'Generation B · Loading');
    await owned.getByRole('button', {name: 'Advance to 30 ms'}).click();
    await page.waitForFunction(() => document.querySelector('[data-owned-row]').textContent === 'Generation B · Result 0');
    assert.equal(await currentTime.textContent(), '30 ms');
    assert.deepEqual(await owned.locator('.hero-owned-checks [data-pass="true"]').allTextContents(), ['Pass', 'Pass', 'Pass']);
    await owned.getByText('First failure at 12 ms:', {exact: false}).waitFor();
    await owned.getByRole('button', {name: 'Previous step'}).click();
    await owned.getByText('Generation B · Loading', {exact: true}).waitFor();
    await owned.getByRole('button', {name: 'Reset sequence'}).click();
    await page.waitForFunction(() => document.querySelector('[data-owned-row]').textContent === 'Generation A · Loading');
    assert.equal(await currentTime.textContent(), '0 ms');
    assert.equal(await owned.locator('.hero-owned-checks [data-pass="true"]').count(), 0);
    const resume = hero.locator('#resumption');
    const preview = resume.locator('[data-resume-page]');
    const showDetails = resume.getByRole('button', {name: 'Show details'});
    assert.equal(await preview.isVisible(), false);
    await resume.getByRole('button', {name: 'Deliver HTML and state'}).click();
    await preview.getByText('Available seats: 12').waitFor();
    assert(await showDetails.isDisabled());
    await preview.evaluate(node => { window.resumePreview = node; });
    await resume.getByRole('button', {name: 'Load Wasm and resume'}).click();
    assert.equal(await showDetails.isEnabled(), true);
    assert.equal(await preview.evaluate(node => node === window.resumePreview), true);
    await showDetails.click();
    await preview.getByText('Four front-row seats included.').waitFor();
    assert.equal(await preview.evaluate(node => node === window.resumePreview), true);
    assert.equal(await resume.locator('.hero-resume-metric strong').textContent(), '0');
    await resume.getByRole('button', {name: 'Reset resumption'}).click();
    assert.equal(await preview.isVisible(), false);
    const streaming = hero.locator('[data-async-rendering]');
    const streamStage = streaming.locator('#feature-async-rendering');
    await streamStage.scrollIntoViewIfNeeded();
    await streaming.getByRole('button', {name: 'Pause', exact: true}).click();
    await streaming.getByRole('button', {name: 'Play', exact: true}).waitFor();
    assert(illustrationResponse, 'async rendering Wasm loaded');
    assert.equal(illustrationResponse.status(), 200);
    assert.equal(illustrationResponse.headers()['content-type'], 'application/wasm');
    const streamSvg = streamStage.locator('svg');
    assert.equal(await streamSvg.getAttribute('viewBox'), '0 0 1160 590');
    assert.equal(await streamSvg.locator('[data-scene-panel="browser"] .demo-browser-dot').count(), 3);
    assert.equal(await streamSvg.locator('[data-scene-panel="network"] .demo-network-packet').count(), 1);
    assert.equal(await streamSvg.locator('[data-component]').count(), 20);
    await streaming.getByLabel('Reveal order').selectOption('together');
    assert.equal(await streaming.getByLabel('Reveal order').inputValue(), 'together');
    await page.waitForFunction(() => document.querySelector('.hero-async-rendering-controls').dataset.illustrationOrder === '2');
    await streaming.getByRole('button', {name: 'Play', exact: true}).click();
    await streaming.getByRole('button', {name: 'Pause', exact: true}).waitFor();
    const care = hero.locator('#feature-agent-visual');
    await care.scrollIntoViewIfNeeded();
    await page.waitForFunction(() => document.querySelector('#feature-agent-visual')?.dataset.graphicsState === 'ready');
    assert.equal(await care.locator('svg').count(), 1);
    assert.equal(await care.locator('svg [data-thumb-crease]').count(), 1);
    const repair = hero.locator('.hero-agent-repair');
    const card = readFileSync('docs/diagnostics/GANDR-R001.md', 'utf8');
    const [bad, good] = [...card.matchAll(/```gsx [^\n]+\n([\s\S]*?)```/gu)].map(match => match[1]);
    assert.equal(await repair.locator('#diagnostic-r001-bad').textContent(), bad);
    assert.equal(await repair.locator('#diagnostic-r001-correct').textContent(), good);
    assert(await repair.getByText('GANDR-R001', {exact: true}).isVisible());
    assert.match(await repair.locator('.hero-repair-excerpt').textContent(), /count\(\).*\n {16}\^/u);
    await repair.getByRole('button', {name: '2. Read the card'}).click();
    await repair.getByText('gandr guide GANDR-R001', {exact: true}).waitFor();
    await repair.getByRole('button', {name: '3. Apply and check'}).click();
    await repair.getByText('Check passed.', {exact: true}).waitFor();
    assert(await repair.locator('#diagnostic-r001-correct').isVisible());
    assert.equal(await repair.locator('#diagnostic-r001-bad').isVisible(), false);
    const memory = hero.locator('#feature-memory-visual');
    await memory.scrollIntoViewIfNeeded();
    await page.waitForFunction(() => document.querySelector('#feature-memory-visual').dataset.graphicsState === 'ready');
    assert.equal(await memory.locator('svg').count(), 1);
    assert((await memory.boundingBox()).height >= 420);
    if (name === 'chromium') await page.screenshot({path: out + '/memory-desktop.png'});
    assert(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth + 1));
    assert.match(await hero.textContent(), /Care for the agents/);
    const counter = page.locator('.showcase .live-preview');
    await counter.getByRole('button', {name: '+1', exact: true}).click();
    await counter.getByRole('button', {name: '+1', exact: true}).click();
    assert.match((await counter.textContent()).replace(/\s/g, ''), /2×2=4/);
    assert.deepEqual(errors, []);
    const reduced = await browser.newContext({reducedMotion: 'reduce', viewport: {width: 390, height: 844}});
    try {
      const quiet = await reduced.newPage();
      await quiet.goto(origin + '/');
      await quiet.waitForFunction(() => globalThis.gooseSolid?.accepted);
      assert.equal(await quiet.locator('.hero-feature-block').first().evaluate(node => getComputedStyle(node).opacity), '1');
      assert.equal(await quiet.locator('#doc-derived-example').textContent(), derivedSource);
      assert.equal(await quiet.locator('#doc-derived-example .code-morph-token').count(), 0);
      assert(await quiet.evaluate(() => document.documentElement.scrollWidth <= innerWidth + 1));
      await quiet.locator('#feature-memory-visual').scrollIntoViewIfNeeded();
      await quiet.waitForFunction(() => document.querySelector('#feature-memory-visual').dataset.graphicsState === 'ready');
      const scene = quiet.locator('#feature-memory-visual [data-arena="0"]');
      const still = await scene.innerHTML();
      await quiet.waitForTimeout(100);
      assert.equal(await scene.innerHTML(), still, 'reduced-motion memory scene remains static');
      await quiet.locator('#feature-agent-visual').scrollIntoViewIfNeeded();
      await quiet.waitForFunction(() => document.querySelector('#feature-agent-visual')?.dataset.graphicsState === 'ready');
      const careStill = await quiet.locator('#feature-agent-visual svg').innerHTML();
      await quiet.waitForTimeout(100);
      assert.equal(await quiet.locator('#feature-agent-visual svg').innerHTML(), careStill);
      await quiet.locator('[data-async-graph]').scrollIntoViewIfNeeded();
      assert(await quiet.locator('.hero-async-reduced-summary').isVisible());
      assert.equal(await quiet.locator('[data-async-replay]').isVisible(), false);
      const coherent = quiet.locator('.hero-feature-coherent');
      await coherent.scrollIntoViewIfNeeded();
      const published = () => coherent.locator('.hero-coherent-published strong').allTextContents();
      assert.deepEqual(await published(), ['January', '120', '80', '40', '7']);
      const diagram = coherent.locator('#feature-coherent-updates svg');
      await coherent.locator('#feature-coherent-updates').scrollIntoViewIfNeeded();
      await diagram.waitFor();
      assert.equal(await diagram.getAttribute('viewBox'), '0 0 600 450');
      assert(await diagram.evaluate(el => el.getBoundingClientRect().bottom) <
        await coherent.locator('.hero-coherent-code').evaluate(el => el.getBoundingClientRect().top));
      assert.equal(await diagram.locator('[data-scene-panel="browser"] .demo-browser-dot').count(), 3);
      assert.equal(await diagram.locator('[data-scene-panel="network"] .demo-network-packet').count(), 1);
      const frameFill = role => diagram.locator(`[data-scene-panel="${role}"] rect`).first()
        .evaluate(node => getComputedStyle(node).fill);
      assert.notEqual(await frameFill('browser'), await frameFill('network'));
      const shownByGraphic = () => diagram.locator('[data-published]').allTextContents();
      assert.deepEqual(await shownByGraphic(), await published());
      const nextStep = coherent.getByRole('button', {name: 'Next step'});
      const advance = async stage => {
        await nextStep.click();
        await quiet.waitForFunction(value => document.querySelector('#feature-coherent-updates svg').dataset.stage === value, String(stage));
        assert.deepEqual(await shownByGraphic(), await published());
      };
      await advance(1);
      await advance(2);
      assert.deepEqual(await published(), ['January', '120', '80', '40', '7']);
      assert.equal(await diagram.locator('[data-staged="GET 102 · Revenue"]').textContent(), '160');
      assert.equal(await coherent.locator('[data-code-token="revenue"]').first().evaluate(node => getComputedStyle(node).color), 'rgb(157, 231, 189)');
      await advance(3);
      await advance(4);
      assert.deepEqual(await published(), ['January', '120', '80', '40', '8']);
      await advance(5);
      assert.deepEqual(await published(), ['February', '160', '95', '65', '8']);
      assert(await nextStep.isDisabled());
      const quietStreaming = quiet.locator('[data-async-rendering]');
      await quietStreaming.locator('#feature-async-rendering').scrollIntoViewIfNeeded();
      await quietStreaming.getByRole('button', {name: 'Play', exact: true}).waitFor();
      const quietStream = quietStreaming.locator('svg');
      assert.equal(await quietStream.getAttribute('viewBox'), '0 0 600 1060');
      const streamStill = await quietStream.innerHTML();
      await quiet.waitForTimeout(100);
      assert.equal(await quietStream.innerHTML(), streamStill);
      assert(await quiet.evaluate(() => document.documentElement.scrollWidth <= innerWidth + 1));
      if (name === 'chromium') await quiet.screenshot({path: out + '/memory-mobile.png'});
    } finally { await reduced.close(); }
    if (name === 'chromium') {
      const interrupted = await browser.newPage({viewport: {width: 1440, height: 1000}});
      try {
        await interrupted.goto(origin + '/');
        const signalCode = interrupted.locator('.hero-signal-code');
        await signalCode.scrollIntoViewIfNeeded();
        await interrupted.locator('[data-code-morph-stage="solid"]').waitFor();
        await interrupted.emulateMedia({reducedMotion: 'reduce'});
        await interrupted.locator('[data-code-morph-stage="complete"]').waitFor();
        assert.equal(await signalCode.locator('code').textContent(), derivedSource);
        assert.equal(await signalCode.locator('.code-morph-token').count(), 0);
      } finally { await interrupted.close(); }
    }
    const staticContext = await browser.newContext({javaScriptEnabled: false});
    try {
      const staticPage = await staticContext.newPage();
      await staticPage.goto(origin + '/');
      assert.equal(await staticPage.locator('.hero-feature-block').count(), 10);
      assert.equal(await staticPage.locator('.hero-feature-block').last().evaluate(node => getComputedStyle(node).opacity), '1');
      const fallback = staticPage.locator('#feature-async-rendering img');
      await fallback.scrollIntoViewIfNeeded();
      await staticPage.waitForFunction(() => document.querySelector('#feature-async-rendering img').naturalWidth > 0);
      assert(await fallback.isVisible());
    } finally { await staticContext.close(); }
    reports.push({engine: name, noJavaScriptReading: true, memoryIllustration: true, sourceFidelity: true, blocks: await blocks.count(), carousel: false, scrollReveal: true, reducedMotion: true, counterRetained: true});
  } finally { await browser.close(); }
}
console.log(JSON.stringify({reports}));

writeFileSync(out + '/browser-proof.json', JSON.stringify({reports, fullSuiteRun: false}, null, 2) + '\n');
