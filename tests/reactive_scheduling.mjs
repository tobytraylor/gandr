import assert from 'node:assert/strict';
import { readFileSync, writeFileSync } from 'node:fs';
import { createSolid } from '../packages/browser/solid-bridge.js';

const folder=new URL('../build/scheduling/',import.meta.url);
const module=new WebAssembly.Module(readFileSync(new URL('app.wasm',folder)));
const image=readFileSync(new URL('state.bin',folder));
const manifest=JSON.parse(readFileSync(new URL('manifest.json',folder)));
const checks=[];
const check=name=>{ checks.push(name); console.log(`PASS ${name}`); };
function create() {
  const targets=new Map(); const effects=[]; let stdout='';
  const dom={querySelector(selector) {
    if (!targets.has(selector)) targets.set(selector,{textContent:'',setAttribute(){},removeAttribute(){},remove(){}});
    return targets.get(selector);
  }};
  return createSolid(module,image,{document:dom,writeStdout(bytes) {
    stdout+=new TextDecoder().decode(bytes);
    if (stdout.endsWith('\n')) { effects.push({line:stdout.trim(),text:[...targets.values()].map(v=>v.textContent)}); stdout=''; }
  }}).then(app=>({app,effects,targets}));
}
const read=(app,name,latest=false)=>Number(app.exports[latest?'read_latest':'read'](manifest.fields.find(f=>f.name===name).id));
const settle=()=>Promise.resolve();

{
  const textFolder=new URL('../build/scheduling-text/',import.meta.url);
  const app=await createSolid(new WebAssembly.Module(readFileSync(new URL('app.wasm',textFolder))),readFileSync(new URL('state.bin',textFolder)),{document:{querySelector(){return {setAttribute(){},removeAttribute(){}};}}});
  app.exports.event(0); await settle();
  assert.equal(app.exports.read(0),1n); assert.equal(app.exports.read(1),1n);
  check('latest string temporaries feed typed boolean writes equally in Wasm');
}

{
  const {app,effects}=await create(); effects.length=0;
  app.exports.event(0);
  assert.equal(read(app,'count'),0); assert.equal(read(app,'doubled'),0);
  assert.equal(read(app,'count',true),5); assert.equal(read(app,'doubled',true),10);
  assert(app.exports.pending()!=0n); assert.equal(app.metrics.textWrites.length,0); assert.equal(effects.length,0);
  check('event writes stay queued while ordinary reads and DOM retain committed state');
  const mask=app.exports.pending();
  assert.equal(read(app,'memoPreviewed',true),10); assert.equal(app.exports.pending(),mask);
  check('latest evaluates queued scalar/memo state without consuming or publishing it');
  await settle();
  assert.equal(read(app,'count'),5); assert.equal(read(app,'doubled'),10);
  assert.equal(read(app,'seen'),0); assert.equal(read(app,'memoSeen'),0);
  assert.equal(read(app,'previewed'),5); assert.equal(read(app,'memoPreviewed'),10);
  assert.equal(app.exports.pending(),0n); assert.deepEqual(effects.map(e=>e.line),['effect=10']);
  assert(effects[0].text.includes('5') && effects[0].text.includes('10'));
  check('microtask commits all writes and memos before DOM updates and effect application');
}
{
  const {app,effects}=await create(); effects.length=0;
  app.exports.event(1); app.exports.event(1);
  assert.equal(read(app,'count'),0); assert.equal(read(app,'count',true),4);
  assert.equal(app.metrics.scheduledFlushes,1);
  await settle();
  assert.equal(read(app,'count'),4); assert.equal(app.metrics.microtaskFlushes,1);
  assert.deepEqual(effects.map(e=>e.line),['effect=8']);
  check('multiple dispatches in one turn share one microtask and one final effect');
  app.exports.event(2); await settle(); assert.equal(read(app,'count'),5);
  check('two ordinary read-modify assignments stage one increment rather than updater semantics');
}
{
  const {app,effects}=await create(); effects.length=0;
  app.exports.event(3);
  assert.equal(read(app,'count'),7); assert.equal(read(app,'doubled'),14);
  assert.deepEqual(effects.map(e=>e.line),['effect=14']);
  assert.equal(read(app,'count',true),8); assert.equal(read(app,'seen'),-1);
  await settle();
  assert.equal(read(app,'count'),8); assert.equal(read(app,'seen'),7); assert.equal(read(app,'memoSeen'),14);
  assert.deepEqual(effects.map(e=>e.line),['effect=14','effect=16']);
  check('source flush publishes immediately and subsequent statements read the new committed state');
}
{
  const {app,effects}=await create(); effects.length=0;
  app.exports.event(1); assert(app.exports.pending()!=0n);
  app.exports.flush(); assert.equal(read(app,'count'),2);
  const writes=app.metrics.textWrites.length;
  await settle(); assert.equal(app.metrics.textWrites.length,writes); assert.equal(effects.length,1);
  assert.equal(app.exports.flush(),0n);
  check('imperative flush commits synchronously and the queued wakeup becomes harmless');
}
{
  const {app,effects}=await create(); effects.length=0;
  app.exports.event(1); app.exports.event(4);
  assert.equal(app.exports.pending(),0n); await settle();
  assert.equal(read(app,'count'),0); assert.equal(app.metrics.textWrites.length,0); assert.equal(effects.length,0);
  check('returning to committed state suppresses net-zero writes, rendering and effects');
  app.exports.event(5); await settle(); assert.equal(read(app,'count'),1);
  app.exports.event(7); await settle(); assert.equal(read(app,'count'),2); assert.equal(read(app,'offset'),10);
  check('compound target uses queued state while its explicit RHS reads committed operands');
}
{
  const {app}=await create(); app.exports.event(8);
  assert.equal(read(app,'legacy'),0); assert.equal(read(app,'legacy',true),2);
  await settle(); assert.equal(read(app,'legacy'),2); assert.equal(read(app,'seen'),0); assert.equal(read(app,'previewed'),2);
  check('functional updater parameters see preceding queued writes without changing bare-read semantics');
}
{
  const {app}=await create(); app.exports.event(9); await settle();
  assert.equal(read(app,'seen'),0); assert.equal(read(app,'previewed'),9);
  check('untrack removes dependency edges without implicitly exposing staged values');
}
{
  const first=await create(), second=await create(); first.effects.length=0; second.effects.length=0;
  first.app.exports.event(1); await settle();
  assert.equal(read(first.app,'count'),2); assert.equal(read(second.app,'count'),0); assert.equal(second.effects.length,0);
  check('write queues and microtask ownership are isolated per Wasm application');
  first.effects.length=0; const writes=first.app.metrics.textWrites.length;
  first.app.exports.event(1); first.app.dispose(); await settle();
  assert.equal(read(first.app,'count'),2); assert.equal(first.app.exports.pending(),0n);
  assert.equal(first.app.metrics.textWrites.length,writes); assert.equal(first.effects.length,0);
  check('disposal cancels pending publication and ignores an already queued callback');
}
writeFileSync(new URL('../build/scheduling/current-checks.json',import.meta.url),JSON.stringify({checks},null,2)+'\n');
