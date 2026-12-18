import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createHash} from 'node:crypto';
import path from 'node:path';

export function backlogEntries(root) {
  const lines = readFileSync(path.join(root, 'docs/design/burndown.md'), 'utf8').split(/\r?\n/);
  let deferred = false; const entries = []; const seen = new Set();
  for (const line of lines) {
    if (line.startsWith('## ')) deferred = /explicitly deferred ideas/i.test(line);
    const m = line.match(/^- \[([ x])\] \*\*(B\d+) — ([^*]+)\*\*\s*(.*)$/);
    if (!m) continue;
    const [, mark, id, title] = m; assert(!seen.has(id), `duplicate canonical backlog ID ${id}`); seen.add(id);
    const partial = /partial/i.test(title); const cancelled = /cancelled/i.test(title); const active = /in[ -]progress/i.test(title);
    const status = cancelled ? 'cancelled' : active ? 'in-progress' : deferred || /deferred/i.test(title) ? 'deferred' : mark === 'x' ? (partial ? 'partial' : 'implemented') : (partial ? 'partial' : 'queued');
    entries.push({id, status});
  }
  assert(entries.length, 'canonical backlog has no B entries'); return entries;
}

export async function checkCapabilities({root, origin, browser, name, check}) {
  const entries = backlogEntries(root); const pending = entries.filter(e => !['implemented','cancelled'].includes(e.status));
  const manifest = JSON.parse(readFileSync(path.join(root, 'build/site-capabilities/manifest.json'), 'utf8'));
  assert.equal(manifest.version, 1); assert.equal(manifest.publication, 'pending-only'); assert.equal(manifest.completedRecordsPublic, false);
  assert.equal(manifest.sourceSha256, createHash('sha256').update(readFileSync(path.join(root, 'docs/design/burndown.md'))).digest('hex'));
  assert.equal(manifest.entries, entries.length);
  const page = await browser.newPage({viewport: {width: 1440, height: 1000}});
  try {
    assert.equal((await page.goto(origin + '/roadmap')).status(), 200);
    assert.deepEqual(await page.locator('.roadmap-items > li').evaluateAll(nodes => nodes.map(n => n.id).sort()), pending.map(e => e.id).sort());
    assert.equal(await page.locator('.capability-card,.release-acceptance').count(), 0); check('Roadmap publishes pending work only', name);
    assert.equal((await page.goto(origin + '/roadmap/details#burndown')).status(), 200);
    assert.deepEqual(await page.locator('#burndown .capability-card').evaluateAll(nodes => nodes.map(n => n.id)), pending.map(e => e.id));
    for (const e of pending) assert.match(await page.locator(`#burndown #${e.id}`).getAttribute('class'), new RegExp(`capability-${e.status}`));
    assert.equal(await page.locator('#R01').count(), 1); assert.equal(await page.locator('#R24').count(), 1); check('Pending statuses and release gates remain exact', name);
    assert.equal((await page.request.get(origin + '/roadmap/implemented')).status(), 404);
    assert.equal((await page.request.get(origin + '/source/backlog')).status(), 404);
    assert.equal((await page.request.get(origin + '/_content/features/' + '0'.repeat(64) + '.html')).status(), 404); check('Completed archive routes are private', name);
    assert.equal((await page.goto(origin + '/features')).status(), 200); assert(await page.locator('.feature-list-group').count() > 0);
    assert.equal(await page.locator('.capability-card,.capability-status').count(), 0); assert.doesNotMatch(await page.locator('.feature-listing').textContent(), /B\d{3}/); check('Features is curated material capability content', name);
  } finally { await page.close(); }
}
