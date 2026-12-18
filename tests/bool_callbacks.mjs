import assert from 'node:assert/strict';
import {execFileSync} from 'node:child_process';
import {mkdirSync,readFileSync,writeFileSync} from 'node:fs';
import path from 'node:path';
import {fileURLToPath} from 'node:url';
import {chromium,firefox} from 'playwright';
import {ports} from './ports.mjs';
import {profilePlan,writeProfileEvidence} from './profile_evidence.mjs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';

const root=fileURLToPath(new URL('../',import.meta.url));
execFileSync('python3',[path.join(root,'scripts/build-solid.py')],{cwd:root,stdio:'inherit'});
const captured=profilePlan(root,'bool-callbacks');
const out=path.join(root,captured.plan.out);
const source=path.join(root,captured.plan.entry);
assert.equal(captured.plan.namespace,'bool_callbacks_model');
const fixture=path.join(out,'checked-fixture.goose'); writeFileSync(fixture,`import std; import os; import bool_callbacks_model;
fn main() { let argv=args(); var s=bool_callbacks_model::initial(); var q=bool_callbacks_model::Writes{}; var i:i64=3; while i<argv.len { let id,ok=parse_int(argv[i]); assert(ok); let value,ok2=parse_int(argv[i+1]); assert(ok2); bool_callbacks_model::stage(s,q,id as i32,0,value as i32,bool_callbacks_model::commit); bool_callbacks_model::commit(s,q); i+=2; } let image:bool_callbacks_model::State[1]=[s]; assert(write_file(argv[1],bytes_of(image))); var html:u8[>..]=[]; bool_callbacks_model::html(html,s); assert(write_file(argv[2],html)); }
`);
const native=path.join(out,'checked-fixture'); execFileSync(path.join(root,'scripts/goose'),['build','--debug','-o',native,fixture],{cwd:root,stdio:'inherit'});
const wasm=path.join(root,captured.plan.publicWasm);
const initialState=path.join(out,'initial.bin'),initialHtml=path.join(out,'initial.html'),trueState=path.join(out,'true.bin'),trueHtml=path.join(out,'true.html'); execFileSync(native,[initialState,initialHtml,'9','0'],{cwd:root}); execFileSync(native,[trueState,trueHtml,'0','1'],{cwd:root}); assert.notDeepEqual(readFileSync(initialState),readFileSync(trueState)); assert.match(readFileSync(trueHtml,'utf8'),/checked/); console.log('PASS bool callback native SSR and update');
// Compare the actual resumed Wasm state image with native output, including
// two distinct owners and an invalid event while a valid write is pending.
const image=readFileSync(initialState);
const memory={memory:null,memory64:false,reserve:null};
let pointer=0;
const imports={
  goose:createGooseImports(createMemoryAccess(memory),{
    writeStdout(){},writeStderr(bytes){throw Error(new TextDecoder().decode(bytes));},
  }),
  env:{
    host_copy_state(destination,size){
      assert.equal(Number(size),image.length);pointer=Number(destination);
      new Uint8Array(memory.memory.buffer,pointer,image.length).set(image);return 1;
    },
    host_text(){},host_attribute(){},host_property(){},host_remove(){},host_schedule_flush(){},
  },
};
const api=new WebAssembly.Instance(new WebAssembly.Module(readFileSync(wasm)),imports).exports;
memory.memory=api.memory;memory.reserve=api['goose.reserve'];api._start();assert.equal(api.resume(),1);
const snapshot=()=>Buffer.from(new Uint8Array(memory.memory.buffer,pointer,image.length));
assert.deepEqual(snapshot(),image);
api.event_checked(0,1);
assert.equal(api.read(0),0n);
const pending=api.pending();assert.notEqual(pending,0n);
assert.equal(api.event_checked(0,2),0n);assert.equal(api.event(0),0n);
assert.equal(api.event_checked(99,1),0n);assert.equal(api.pending(),pending);
assert.deepEqual(snapshot(),image);
api.flush();assert.deepEqual(snapshot(),readFileSync(trueState));
api.event_checked(1,1);api.flush();
const bothState=path.join(out,'both.bin'),bothHtml=path.join(out,'both.html');
execFileSync(native,[bothState,bothHtml,'0','1','1','1'],{cwd:root});
assert.deepEqual(snapshot(),readFileSync(bothState));
api.event_checked(0,0);api.flush();
const secondState=path.join(out,'second.bin'),secondHtml=path.join(out,'second.html');
execFileSync(native,[secondState,secondHtml,'1','1'],{cwd:root});
assert.deepEqual(snapshot(),readFileSync(secondState));
api.dispose();assert.equal(api.event_checked(1,0),0n);
console.log('PASS exact native/Wasm state parity, staged writes, invalid payloads and disposal');
const server=(await import('node:http')).createServer((req,res)=>{if(req.url==='/bool.wasm'){res.writeHead(200,{'content-type':'application/wasm'});res.end(readFileSync(wasm));return;} if(req.url==='/'){const html=readFileSync(initialHtml,'utf8').replace('<main','<main id="solid-view"');res.writeHead(200,{'content-type':'text/html'});res.end(`<!doctype html>${html}<script type="module">import {createSolid} from '/packages/browser/solid-bridge.js';const b=await createSolid('/bool.wasm',Uint8Array.from(atob('${readFileSync(initialState).toString('base64')}'),c=>c.charCodeAt(0)));b.bind();globalThis.boolApp=b;</script>`);return;}if(req.url.startsWith('/src/')){res.writeHead(200,{'content-type':'text/javascript'});res.end(readFileSync(path.join(root,req.url)));return;}res.writeHead(404);res.end();});
const port=ports.examples; await new Promise(resolve=>server.listen(port,'127.0.0.1',resolve)); try {for(const [name,type] of [['chromium',chromium],['firefox',firefox]]){const browser=await type.launch({headless:true});try{const page=await browser.newPage();const errors=[];page.on('pageerror',e=>errors.push(e.message));await page.goto(`http://127.0.0.1:${port}/`);await page.waitForFunction(()=>globalThis.boolApp?.accepted);const boxes=page.locator('input[type=checkbox]');assert.equal(await boxes.count(),2);assert.equal(await page.evaluate(()=>boolApp.metrics.propertyWrites.length),0);console.log(name,'initial',await page.locator('p').allTextContents());await boxes.nth(0).check();await page.waitForFunction(()=>Array.from(document.querySelectorAll('p [data-gs-text]'),node=>node.textContent).join(',')==='true,false');assert.equal(await boxes.nth(0).isChecked(),true);assert.equal(await boxes.nth(1).isChecked(),false);await boxes.nth(1).check();await page.waitForFunction(()=>Array.from(document.querySelectorAll('p [data-gs-text]'),node=>node.textContent).join(',')==='true,true');assert.deepEqual(errors,[]);console.log(`PASS ${name} independent bool callback owners and forwarding`);}finally{await browser.close();}}}finally{await new Promise(resolve=>server.close(resolve));}
writeFileSync(path.join(out,'evidence.json'),JSON.stringify({version:1,source:'examples/reactivity/examples/BoolCallbacks.gsx',namespace:'bool_callbacks_model',owners:2,forwarding:true,nativeSsr:true,nativeWasmBrowser:true,initialPropertyWrites:0,engines:['chromium','firefox']},null,2)+'\n');

writeProfileEvidence(root,captured,['native-owner-parity','wasm-native-state-parity','staged-invalid-disposal','chromium-owner-controls','firefox-owner-controls'],[`${captured.plan.out}/checked-fixture`,`${captured.plan.out}/initial.bin`,`${captured.plan.out}/initial.html`]);
