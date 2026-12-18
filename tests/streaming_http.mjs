// Actual compiled GSX -> typed producers -> native HTTP -> browser placement.
import assert from 'node:assert/strict';
import {spawn, execFileSync} from 'node:child_process';
import {readFileSync, writeFileSync, mkdirSync} from 'node:fs';
import http from 'node:http';
import {chromium, firefox} from 'playwright';

if (!process.argv.includes('--no-build')) execFileSync('python3', ['scripts/build-streaming-http.py'], {stdio:'inherit'});
const port = JSON.parse(readFileSync('config/ports.json')).tests.regions;
const origin = `http://127.0.0.1:${port}`;
const server = spawn('build/stream_output/http-server', [String(port)], {stdio:['ignore','pipe','pipe']});
let errors = '';
server.stderr.on('data', bytes => { errors += bytes; });
const exited = new Promise(resolve => server.once('exit', (code, signal) => resolve({code, signal})));
const pause = ms => new Promise(resolve => setTimeout(resolve, ms));
const observations = [];
try {
  for (let i=0; i<100; i++) {
    if (server.exitCode !== null) throw Error(errors);
    try { if ((await fetch(origin+'/stats')).ok) break; } catch {}
    await pause(20);
  }
  let firstShellPending = false;
  const body = await new Promise((resolve, reject) => {
    const request = http.get(origin+'/demos/compiler-streaming', response => {
      assert.equal(response.headers['transfer-encoding'], 'chunked');
      let all = '';
      let shellObservation;
      response.setEncoding('utf8');
      response.on('data', bytes => {
        all += bytes;
        if (!shellObservation && all.includes('Streaming output')) {
          assert(!all.includes('id="solid-state"'), 'state handoff must follow completed output');
          shellObservation = fetch(origin+'/stats').then(r=>r.json()).then(stats => {
            assert(stats.active_ops > 0, 'initial shell arrived while tasks were pending');
            firstShellPending = true;
          });
        }
      });
      response.on('end', async () => {
        try { await shellObservation; resolve(all); } catch(error) { reject(error); }
      });
      response.on('error', error => reject(Error(`${error.message}; partial stream: ${all}`)));
    });
    request.on('error', reject);
  });
  assert(firstShellPending);
  assert(body.includes('data-region="'));
  assert(body.includes('data-gandr-patch="'));
  assert(body.includes('id="solid-state"'));
  observations.push('native shell bytes arrive with pending tasks; patches and final ready state follow');
  const concurrent=await Promise.all([0,1].map(async()=>{
    const response=await fetch(origin+'/demos/compiler-streaming');
    assert.equal(response.status,200);
    const html=await response.text();
    assert(html.includes('id="solid-state"'));
    return html.match(/data-region="(\d+)-/)[1];
  }));
  assert.notEqual(concurrent[0],concurrent[1], 'concurrent requests own distinct output identities');
  observations.push('concurrent requests keep separate tasks, output identities and completed images');

  for (const [name, engine] of [['chromium',chromium],['firefox',firefox]]) {
    const browser = await engine.launch({headless:true});
    try {
      const page = await browser.newPage();
      const pageErrors = [];
      const duplicateFetches = [];
      page.on('pageerror', error => pageErrors.push(error.message));
      page.on('request', request => {if(request.url().includes('/compiled-async/input/')) duplicateFetches.push(request.url());});
      await page.goto(origin+'/demos/compiler-streaming', {waitUntil:'commit'});
      await page.locator('h1').waitFor();
      await page.waitForFunction(()=>globalThis.gooseSolid?.accepted, {timeout:10000});
      assert.equal(await page.locator('template[data-region]').count(), 0);
      assert.equal(await page.locator('template[data-gandr-patch]').count(), 0);
      assert.deepEqual(await page.locator('#solid-view p').allTextContents(), ['70','110','180']);
      assert.deepEqual(duplicateFetches, [], 'completed-state activation must not refetch');
      assert.deepEqual(pageErrors, []);
      assert.equal(await page.evaluate(()=>gooseSolid.metrics.copies), 1);
      observations.push(`${name}: late slots placed in order, completed state resumes once without refetch`);
    } finally {await browser.close();}
  }
  // Abandon a page while its compiled component work is live.
  await new Promise((resolve, reject) => {
    const request=http.get(origin+'/demos/compiler-streaming', response=>{
      response.once('data',()=>{request.destroy();resolve();});
      response.on('error',()=>{});
    });
    request.on('error',error=>{if(error.code!=='ECONNRESET')reject(error);});
  });
  let stats;
  for(let i=0;i<100;i++) {
    stats=await fetch(origin+'/stats').then(r=>r.json());
    if(stats.active_ops===0 && stats.output_bytes===0)break;
    await pause(20);
  }
  assert.equal(stats.active_ops,0);
  assert.equal(stats.output_bytes,0);
  observations.push('disconnect releases native component I/O and pending output');
} finally {
  server.kill('SIGTERM');
  const end=await exited;
  assert.equal(end.code,0,errors);
}
mkdirSync('build/stream_output',{recursive:true});
writeFileSync('build/stream_output/http-checks.json',JSON.stringify({observations,fullSuiteRun:false,benchmarksRun:false},null,2)+'\n');
console.log(`PASS compiled streaming HTTP: ${observations.length} wire/browser/lifecycle checks`);
