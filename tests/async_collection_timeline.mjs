import assert from 'node:assert/strict';
import {setTimeout} from 'node:timers/promises';

// Poll from the test process so observing a completion never advances the
// browser's virtual clock or releases another request.
async function settled(page, request) {
  for (let attempt = 0; attempt < 100; attempt++) {
    const result = await page.evaluate(index => app.trace[index]?.accepted, request);
    if (result !== undefined) return result;
    await setTimeout(10);
  }
  assert.fail(`request ${request} did not report a completion`);
}

async function observe(page) {
  return page.evaluate(() => {
    const row = document.querySelector('li[title="1"]');
    const loading = row?.querySelector('.loading');
    const result = row?.querySelector('.result');
    return {
      generation: row?.closest('[data-gx-slot]')?.dataset.gxGeneration ?? null,
      view: !row ? 'absent' : !loading.hidden ? 'loading' : result.hidden ? 'hidden' : result.textContent,
      requests: app.trace.map(({url, owner, id, cancelled, accepted}) => ({
        url, owner, ticket: id, cancelled: Boolean(cancelled), accepted: accepted ?? null
      })),
      pending: app.pending()
    };
  });
}

export async function installTemporalClock(page) {
  const epoch = new Date('2027-01-01T00:00:00Z');
  await page.clock.install({time: epoch});
  await page.clock.pauseAt(new Date(epoch.getTime() + 1000));
}

export function retiredReplySchedules(reference) {
  // Hold the fixture's mount, remove, remount and fresh reply fixed. Deliver
  // the retired reply at each other reachable point after cancellation.
  const [mount, remove, remount, late, accept, publish] = reference.steps;
  return [
    {
      name: 'before-remount',
      steps: [mount, remove, {...late, at: 6, expect: 'absent', pending: 0}, remount, accept, publish],
    },
    {
      name: 'before-publication',
      steps: [mount, remove, remount, accept, {...late, at: accept.at, pending: 0}, publish],
    },
    {
      name: 'after-publication',
      steps: [mount, remove, remount, accept, publish, {...late, at: 35, expect: publish.expect, pending: 0}],
    },
  ].map(({name, steps}) => ({name, trace: {format: reference.format, steps}}));
}

export async function replayAsyncRowTimeline(page, origin, trace, report) {
  assert.equal(trace.format, 'gandr-async-row-timeline-v1');
  assert(Array.isArray(trace.steps) && trace.steps.length > 0);
  await page.goto(origin);
  // Module initialization and the mocked HTTP responses use promises. The
  // caller waits for those without ticking the application clock.
  for (let attempt = 0; !await page.evaluate(() => window.ready); attempt++) {
    assert(attempt < 100, 'collection did not initialize');
    await setTimeout(10);
  }
  const startedAt = await page.evaluate(() => performance.now());

  let at = 0;
  const generations = new Map();
  const buttons = new Set(['reinsert1', 'remove1']);
  for (const [index, step] of trace.steps.entries()) {
    const entry = {index, step};
    report.observations.push(entry);
    try {
      assert(Number.isSafeInteger(step.at) && step.at >= at, 'time must be a nondecreasing integer');
      const actions = [step.click !== undefined, step.complete !== undefined, step.advance === true];
      assert.equal(actions.filter(Boolean).length, 1, 'expected one action');
      if (step.at > at) await page.clock.runFor(step.at - at);
      at = step.at;
      if (step.click !== undefined) {
        assert(buttons.has(step.click), 'unknown fixture button');
        await page.evaluate(id => document.getElementById(id).click(), step.click);
      } else if (step.complete !== undefined) {
        assert(generations.has(step.complete), 'completion must refer to a started request');
        assert(['string', 'number'].includes(typeof step.body), 'expected a response body');
        assert.equal(typeof step.accepted, 'boolean');
        await page.evaluate(({complete, body}) => {
          pending[complete].resolve(new Response(String(body)));
        }, step);
        entry.accepted = await settled(page, step.complete);
      }

      entry.observed = await observe(page);
      const {generation, view, requests, pending} = entry.observed;
      if (step.request !== undefined) {
        assert.equal(step.request, generations.size, 'unexpected request index');
        assert.equal(requests.length, step.request + 1, 'expected one new request');
        assert(requests[step.request].url.endsWith('/1'), 'request must belong to row 1');
        assert(generation !== null, 'row identity is missing');
        assert(![...generations.values()].includes(generation), 'remount must use a fresh generation');
        generations.set(step.request, generation);
      }
      if (step.cancelled !== undefined) {
        assert.equal(requests[step.cancelled]?.cancelled, true, 'retired request must be cancelled');
      }
      if (step.complete !== undefined) {
        assert.equal(entry.accepted, step.accepted, 'completion acceptance');
        if (step.accepted) assert.equal(generation, generations.get(step.complete), 'completion owner');
      }
      if (step.expect !== undefined) assert.equal(view, step.expect, 'published row view');
      if (step.pending !== undefined) assert.equal(pending, step.pending, 'pending request count');
      assert.equal(await page.evaluate(() => performance.now()) - startedAt, at, 'virtual time');
    } catch (error) {
      throw new Error(`Temporal step ${index + 1} at ${step.at} ms: ${error.message}`, {cause: error});
    }
  }
}
