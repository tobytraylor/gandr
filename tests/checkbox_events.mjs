import assert from 'node:assert/strict';
import {execFileSync} from 'node:child_process';
import {mkdirSync,readFileSync,writeFileSync} from 'node:fs';
import http from 'node:http';
import path from 'node:path';
import {fileURLToPath} from 'node:url';
import {chromium, firefox} from 'playwright';
import {ports} from './ports.mjs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';

const root = fileURLToPath(new URL('../', import.meta.url));
const out = path.join(root, 'build/checkbox-events'); mkdirSync(out, {recursive:true});
const source = path.join(root, 'examples/reactivity/examples/Checkbox.gsx');
execFileSync(path.join(root,'scripts/gsxc'), [source,'--namespace','checkbox_events_model','--out',out], {cwd:root,stdio:'inherit'});
const fixture = path.join(out,'fixture.goose');
writeFileSync(fixture, `import std;
import os;
import checkbox_events_model;
fn main() {
    let argv=args(); var state=checkbox_events_model::initial(); var q=checkbox_events_model::Writes{};
    var i:i64=3; while i<argv.len { let kind,ok=parse_int(argv[i]); assert(ok); let id,ok2=parse_int(argv[i+1]); assert(ok2);
        if kind==0 { checkbox_events_model::stage(state,q,id as i32,checkbox_events_model::commit); i+=2; }
        else { let value,ok3=parse_int(argv[i+2]); assert(ok3); checkbox_events_model::stage(state,q,id as i32,0,value as i32,checkbox_events_model::commit); i+=3; }
    }
    checkbox_events_model::commit(state,q); let image:checkbox_events_model::State[1]=[state]; assert(write_file(argv[1],to_bytes(image))); var html:u8[>..]=[]; checkbox_events_model::html(html,state); assert(write_file(argv[2],html));
}
`);
const native = path.join(out,'fixture');
execFileSync(path.join(root,'scripts/goose'), ['build','--debug','-o',native,fixture], {cwd:root,stdio:'inherit'});
const tool = path.join(root,'.tools/goose-to-wasm-v2026.6-10-linux-x64');
const wasm = path.join(out,'app.wasm');
execFileSync(path.join(tool,'bin/goosew'), [path.join(out,'client.goose'),'--stdlib',path.join(tool,'stdlib-web'),'-O2','-o',wasm], {cwd:root,stdio:'inherit'});
function nativeRun(ops) { const state=path.join(out,'native.bin'),html=path.join(out,'native.html'); execFileSync(native,[state,html,...ops.flatMap(([kind,id,value])=>value===undefined?[kind,id]:[kind,id,value]).map(String)],{cwd:root}); return {bytes:readFileSync(state),html:readFileSync(html,'utf8')}; }
function wasmRun(initial) {
  const module=new WebAssembly.Module(readFileSync(wasm)); const state={memory:null,memory64:false,reserve:null}; let pointer=0; const texts=new Map(); const properties=[]; const mem=createMemoryAccess(state);
  const imports={env:{host_copy_frame_v1(...args){const destination=mem.readSliceView(args);if(initial.length>destination.len)return 0n;destination.view.set(initial);return BigInt(initial.length);},host_text(id,...a){texts.set(id,mem.readSliceUtf8(a).text);},host_attribute(){},host_property(id,...a){properties.push({id,value:Number(a.at(-1))});},host_schedule_flush(){},host_remove(){}},goose:createGooseImports(mem,{})};
  const api=new WebAssembly.Instance(module,imports).exports; state.memory=api.memory; api._start(); assert(api.resume());
  return {api,state,bytes:()=>Buffer.from(new Uint8Array(state.memory.buffer,pointer,initial.length)),texts,properties};
}
const initial=nativeRun([]); const app=wasmRun(initial.bytes); assert.deepEqual(app.bytes(),initial.bytes); assert.equal(app.properties.length,0); console.log('PASS checkbox native/Wasm initial parity and zero activation property writes');
assert.match(nativeRun([[0,0]]).html, /type="checkbox"[^>]*checked/); console.log('PASS true SSR includes checked boolean presence');
const checked=wasmRun(initial.bytes); assert.notEqual(checked.api.event_checked(2,1),0n); assert.equal(checked.api.pending(),1n); checked.api.flush(); assert.equal(checked.texts.get(1),'true'); assert.equal(checked.properties.at(-1).value,1); assert.deepEqual(checked.bytes(),nativeRun([[1,2,1]]).bytes); console.log('PASS checked payload stages and publishes property/text');
const roundTrip=wasmRun(initial.bytes);
roundTrip.api.event_checked(2,1); roundTrip.api.event_checked(2,0);
assert.equal(roundTrip.api.pending(),0n); roundTrip.api.flush(); assert.deepEqual(roundTrip.bytes(),initial.bytes);
assert.equal(roundTrip.properties.length,0); console.log('PASS same-turn checked events retain the final source value without spurious writes');
const invalid=wasmRun(initial.bytes); invalid.api.event_checked(2,1); const pendingBefore=invalid.api.pending(); assert.equal(invalid.api.event(99),0n); assert.equal(invalid.api.event_checked(0,1),0n); assert.equal(invalid.api.pending(),pendingBefore); console.log('PASS invalid IDs preserve an existing pending queue');
const malformed=wasmRun(initial.bytes); assert.equal(malformed.api.event_checked(2,2),0n); assert.equal(malformed.api.pending(),0n); assert.deepEqual(malformed.bytes(),initial.bytes); assert.equal(malformed.api.event(2),0n); assert.equal(malformed.api.pending(),0n); console.log('PASS malformed and wrong-kind event ABI calls do not mutate writes');
const click=wasmRun(initial.bytes); click.api.event(0); click.api.flush(); assert.equal(click.properties.at(-1).value,1); click.api.event(1); click.api.flush(); assert.equal(click.properties.at(-1).value,0); assert.deepEqual(click.bytes(),nativeRun([[0,0],[0,1]]).bytes); click.api.dispose(); assert.equal(click.api.event_checked(2,0),0n); console.log('PASS click publication, two-way property updates, and disposal guards');

const initialState=Buffer.from(initial.bytes).toString('base64'); const pageMarkup=initial.html.replace('<main','<main id="solid-view"');
const server=http.createServer((req,res)=>{ if(req.url==='/checkbox.wasm'){res.writeHead(200,{'content-type':'application/wasm'});res.end(readFileSync(wasm));return;} if(req.url==='/'){res.writeHead(200,{'content-type':'text/html'});res.end(`<!doctype html>${pageMarkup}<script type="module">import {createSolid} from '/packages/browser/solid-bridge.js'; const app=await createSolid('/checkbox.wasm',Uint8Array.from(atob('${initialState}'),c=>c.charCodeAt(0))); app.bind(); globalThis.checkbox=app;</script>`);return;} if(req.url.startsWith('/src/')){res.writeHead(200,{'content-type':'text/javascript'});res.end(readFileSync(path.join(root,req.url)));return;} res.writeHead(404);res.end();});
const port = ports.examples;
await new Promise(resolve=>server.listen(port,'127.0.0.1',resolve));
const engines=[];
try {
  for(const [name,type] of [['chromium',chromium],['firefox',firefox]]) {
    const browser=await type.launch({headless:true});
    try {
      engines.push({name,version:browser.version()});
      const page=await browser.newPage(), errors=[];
      page.on('pageerror',e=>errors.push(e.message));
      let release;
      const gate=new Promise(resolve=>{release=resolve;});
      await page.route('**/packages/browser/solid-bridge.js',async route=>{await gate;await route.continue();});
      await page.goto(`http://127.0.0.1:${port}/`,{waitUntil:'commit'});
      const input=page.getByRole('checkbox',{name:'Accept terms'});
      await input.evaluate(node=>{globalThis.savedCheckbox=node;});
      await input.check(); // The user edits actual SSR DOM before activation.
      release();
      await page.waitForFunction(()=>globalThis.checkbox?.accepted);
      assert.equal(await input.isChecked(),true);
      assert(await input.evaluate(node=>node===globalThis.savedCheckbox));
      assert.equal(await page.evaluate(()=>checkbox.metrics.propertyWrites.length),0);
      await page.getByRole('button',{name:'Unrelated update',exact:true}).click();
      await page.waitForFunction(()=>document.querySelectorAll('p')[1].textContent==='Unrelated count: 1');
      assert.equal(await input.isChecked(),true,'unrelated publication preserves uncommitted DOM edits');
      assert.equal(await page.evaluate(()=>checkbox.metrics.propertyWrites.length),0);
      // A real source write must become authoritative even without a checkbox
      // change event. This detects host-side suppression based on SSR defaults.
      await page.getByRole('button',{name:'Accept',exact:true}).click();
      await page.waitForFunction(()=>document.querySelector('p').textContent==='true');
      await page.getByRole('button',{name:'Reject',exact:true}).click();
      await page.waitForFunction(()=>document.querySelector('p').textContent==='false');
      assert.equal(await input.isChecked(),false,'explicit source writes override the old DOM edit');
      await input.press('Space');
      await page.waitForFunction(()=>document.querySelector('p').textContent==='true');
      assert.equal(await input.isChecked(),true);
      await page.getByRole('button',{name:'Reject',exact:true}).click();
      await page.waitForFunction(()=>document.querySelector('p').textContent==='false');
      assert.equal(await input.isChecked(),false);
      assert.deepEqual(errors,[]);
      console.log(`PASS ${name} controlled checkbox, keyboard, preactivation and authoritative writes`);
    } finally { await browser.close(); }
  }
} finally { await new Promise(resolve=>server.close(resolve)); }
writeFileSync(path.join(out,'evidence.json'), JSON.stringify({version:1, source:'examples/reactivity/examples/Checkbox.gsx', profile:'default-synchronous-checkbox', nativeWasmParity:true, zeroActivationPropertyWrites:true, malformedPayloadRejected:true, invalidIdQueuePreserved:true, engines, keyboardSpace:true, preactivationPreserved:true, authoritativeWritesAfterPreactivation:true, unrelatedPublicationPreserved:true}, null, 2)+'\n');
