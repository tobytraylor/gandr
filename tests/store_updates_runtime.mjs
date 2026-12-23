import assert from 'node:assert/strict';
import {execFileSync} from 'node:child_process';
import {mkdirSync,readFileSync,writeFileSync,existsSync,copyFileSync} from 'node:fs';
import path from 'node:path';
import {fileURLToPath} from 'node:url';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
import {createHash} from 'node:crypto';
import {appendFrameCapture, installFrameHost} from './frame_capture.mjs';

const root=fileURLToPath(new URL('../',import.meta.url));
const cliArgs=process.argv.slice(2);
const focused=cliArgs.length===1 && cliArgs[0]==='--focused';
if (cliArgs.length>0 && !focused) throw new Error('usage: node tests/store_updates_runtime.mjs [--focused]');
const out=path.join(root,'build/store_updates_runtime'); mkdirSync(out,{recursive:true});
const source=path.join(out,'source.gsx');
writeFileSync(source,`struct User { age: i64, score: i64, active: bool }
fn App() {
    signal user: User = User { age: 20, score: 0, active: false };
    effect(user.age) { value => print("age=", value); }
    return (<section><p>{user.age} {user.score} {user.active}</p>
        <button onClick={() => { update(user) { draft =>
            draft.age++; draft.age--; draft.age += 1; draft.score = draft.age;
            draft.active = user.age == 20;
        }; }}>Update</button>
        <button onClick={() => update(user) { draft => draft.score = draft.score; }}>No-op</button>
    </section>);
}
`);
execFileSync(path.join(root,'scripts/gsxc'),[source,'--namespace','store_update_model','--out',out],{cwd:root,stdio:'inherit'});
const fixture=path.join(out,'fixture.goose');
writeFileSync(fixture,`import std;
import os;
import store_update_model;
fn main() {
    let argv=args(); var state=store_update_model::initial();
    var writes=store_update_model::Writes{};
    for i in argv.len { if i<3 { continue; } let event,ok=parse_int(argv[i]); assert(ok); store_update_model::stage(state,writes,event as i32,store_update_model::commit); }
    store_update_model::commit(state,writes);
    let image:store_update_model::State[1]=[state]; assert(write_file(argv[1],to_bytes(image))); var html:u8[>..]=[]; store_update_model::html(html,state); assert(write_file(argv[2],html));
}
`);
const native=path.join(out,'fixture');
execFileSync(path.join(root,'scripts/goose'),['build','--debug','-o',native,fixture],{cwd:root,stdio:'inherit'});
const tool=path.join(root,'.tools/goose-to-wasm-v2026.6-10-linux-x64');
const wasm=path.join(out,'app.wasm');
appendFrameCapture(path.join(out,'client.goose'));
execFileSync(path.join(tool,'bin/goosew'),[path.join(out,'client.goose'),'--stdlib',path.join(tool,'stdlib-web'),'-O2','-o',wasm],{cwd:root,stdio:'inherit'});
const module=new WebAssembly.Module(readFileSync(wasm));
function nativeRun(events) {
  const state=path.join(out,'native-state.bin'), html=path.join(out,'native.html');
  execFileSync(native,[state,html,...events.map(String)],{cwd:root});
  return {bytes:readFileSync(state),html:readFileSync(html,'utf8')};
}
function mockDom() {
  const nodes=new Map();
  return {nodes,querySelector(selector) {
    if(!nodes.has(selector)) nodes.set(selector,{textContent:'',attributes:new Map(),setAttribute(n,v){this.attributes.set(n,v);},removeAttribute(n){this.attributes.delete(n);},addEventListener(){},remove(){}});
    return nodes.get(selector);
  }};
}
async function wasmRun(initial,targetModule=module) {
  const document=mockDom(); const state={memory:null,memory64:false,reserve:null}; const mem=createMemoryAccess(state); let captured=null;
  const metrics={textWrites:[],output:''};
  const imports={goose:createGooseImports(mem,{writeStdout(b){metrics.output+=new TextDecoder().decode(b);},writeStderr(b){throw Error(new TextDecoder().decode(b));}}),env:{
    host_text(id,...args){const text=mem.readSliceUtf8(args).text;document.querySelector(`[data-gs-text="${id}"]`).textContent=text;metrics.textWrites.push({id,text});},
    host_attribute(){},host_schedule_flush(){},host_remove(){},
  }};
  const capture=installFrameHost({env:imports.env,mem,frame:initial});
  const instance=new WebAssembly.Instance(targetModule,imports); const api=instance.exports; state.memory=api.memory;state.reserve=api['goose.reserve'];api._start();
  assert(api.resume()); api.test_capture_state(); captured=capture();
  return {app:{exports:api,metrics,dispose:()=>api.dispose()},document,bytes:()=>{api.test_capture_state(); captured=capture(); return captured;}};
}
const initial=nativeRun([]); const first=await wasmRun(initial.bytes);
assert.deepEqual(first.bytes(),initial.bytes); assert.equal(first.app.metrics.textWrites.length,0);
console.log('PASS initial native/Wasm state parity and zero activation DOM writes');
for(const events of [ [0], [0,0], [1] ]) {
  const expected=nativeRun(events); const instance=await wasmRun(initial.bytes);
  for(const event of events) instance.app.exports.event(event);
  if(events[0]===1) assert.equal(instance.app.exports.pending(),0n); else assert.notEqual(instance.app.exports.pending(),0n);
  instance.app.exports.flush();
  assert.deepEqual(instance.bytes(),expected.bytes);
  if(events[0]!==1) assert.equal(instance.document.querySelector('[data-gs-text="0"]').textContent,events.length===2?'22':'21');
  if(events[0]===0) assert.equal(instance.app.metrics.textWrites.length,3);
  console.log(`PASS native/Wasm parity for events ${events.join(',')}`);
}
const instance=await wasmRun(initial.bytes); instance.app.exports.event(0); instance.app.exports.flush();
assert.equal(instance.app.metrics.output,'age=20\nage=21\n');
const beforeNoop=instance.bytes(); instance.app.exports.event(1); assert.equal(instance.app.exports.pending(),0n); instance.app.exports.flush(); assert.deepEqual(instance.bytes(),beforeNoop);
console.log('PASS equal draft update cancels the pending write mask');
instance.app.dispose(); assert.equal(instance.app.exports.event(0),0n); assert.equal(instance.app.exports.flush(),0n);
console.log('PASS disposal rejects later events and flushes safely');

// Nested drafts use the same bounded record state and publication machinery;
// this keeps the proof separate from the flat-record regression above.
const nestedOut=path.join(root,'build/nested-draft-runtime'); mkdirSync(nestedOut,{recursive:true});
const nestedSource=path.join(root,'examples/records/NestedDraft.gsx');
assert.ok(existsSync(nestedSource),'canonical NestedDraft.gsx is present');
execFileSync(path.join(root,'scripts/gsxc'),[nestedSource,'--namespace','nested_draft_model','--out',nestedOut],{cwd:root,stdio:'inherit'});
appendFrameCapture(path.join(nestedOut,'client.goose'));
const nestedFixture=path.join(nestedOut,'fixture.goose');
writeFileSync(nestedFixture,`import std;
import os;
import nested_draft_model;
fn main() {
    let argv=args(); var state=nested_draft_model::initial();
    let initialImage:nested_draft_model::State[1]=[state]; assert(write_file(argv[3],to_bytes(initialImage)));
    var before:u8[>..]=[]; nested_draft_model::html(before,state); assert(write_file(argv[1],before));
    var writes=nested_draft_model::Writes{}; nested_draft_model::stage(state,writes,0,nested_draft_model::commit); nested_draft_model::commit(state,writes);
    var after:u8[>..]=[]; nested_draft_model::html(after,state); assert(write_file(argv[2],after));
}
`);
const nestedNative=path.join(nestedOut,'fixture');
execFileSync(path.join(root,'scripts/goose'),['build','--debug','-o',nestedNative,nestedFixture],{cwd:root,stdio:'inherit'});
const nestedWasm=path.join(nestedOut,'app.wasm');
execFileSync(path.join(tool,'bin/goosew'),[path.join(nestedOut,'client.goose'),'--stdlib',path.join(tool,'stdlib-web'),'-O2','-o',nestedWasm],{cwd:root,stdio:'inherit'});
const nestedModule=new WebAssembly.Module(readFileSync(nestedWasm));
const nestedBefore=path.join(nestedOut,'before.html'),nestedAfter=path.join(nestedOut,'after.html'),nestedState=path.join(nestedOut,'state.bin');
execFileSync(nestedNative,[nestedBefore,nestedAfter,nestedState],{cwd:root});
assert.match(readFileSync(nestedBefore,'utf8'),/Denver[\s\S]*false[\s\S]*>0</s);
assert.match(readFileSync(nestedAfter,'utf8'),/Boulder[\s\S]*true[\s\S]*>1</s);
const nestedInitial=Buffer.from(readFileSync(nestedState));
const nestedApp=await wasmRun(nestedInitial,nestedModule);
assert.equal(nestedApp.app.exports.pending(),0n);
nestedApp.app.exports.event(0); nestedApp.app.exports.flush();
assert.equal(nestedApp.document.querySelector('[data-gs-text="0"]').textContent,'Boulder');
assert.equal(nestedApp.document.querySelector('[data-gs-text="1"]').textContent,'true');
assert.equal(nestedApp.document.querySelector('[data-gs-text="2"]').textContent,'1');
console.log('PASS native and executed Wasm nested draft publication for text, bool and integer leaves');
nestedApp.app.dispose();

// The isolated worker intentionally does not inherit the repository's saved
// canonical StoreUpdate artifacts. The focused nested proof above is complete;
// publication of the historical store receipt remains a root integration step.
if (focused && !existsSync(path.join(root,'build/solid_examples/stores/manifest.json'))) {
  console.log('DEFERRED canonical StoreUpdate receipt publication: run the default harness after build-solid artifacts exist');
  process.exit(0);
}

// Publish only after every native/Wasm assertion above has passed.  The receipt
// is intentionally wasm-host: this harness uses a controlled host import
// surface, not a real browser navigation.
const proof=path.join(root,'build/example-verification/store'); mkdirSync(proof,{recursive:true});
const copyArtifact=(from,name)=>{const target=path.join(proof,name);copyFileSync(from,target);return target;};
const hash=file=>createHash('sha256').update(readFileSync(file)).digest('hex');
// The canonical source gets its own smoke build/run here. The richer fixture
// above remains separately identified as the native/Wasm parity harness.
const canonicalDir=path.join(root,'build/solid_examples/stores');
const canonicalManifest=JSON.parse(readFileSync(path.join(canonicalDir,'manifest.json'),'utf8'));
assert.equal(canonicalManifest.sourceSha256,hash(path.join(root,'examples/reactivity/StoreUpdate.gsx')));
copyFileSync(path.join(canonicalDir,'stores_model.goose'),path.join(out,'stores_model.goose'));
const canonicalFixtureSource=path.join(out,'canonical_smoke.goose');
writeFileSync(canonicalFixtureSource,`import std;\nimport os;\nimport stores_model;\nfn main() { let argv=args(); var state=stores_model::initial(); var q=stores_model::Writes{}; var before:u8[>..]=[]; stores_model::html(before,state); let initialImage:stores_model::State[1]=[state]; assert(write_file(argv[1],to_bytes(initialImage))); assert(write_file(argv[2],before)); stores_model::stage(state,q,0,stores_model::commit); stores_model::commit(state,q); var after:u8[>..]=[]; stores_model::html(after,state); let afterImage:stores_model::State[1]=[state]; assert(write_file(argv[3],to_bytes(afterImage))); assert(write_file(argv[4],after)); }\n`);
const canonicalFixture=path.join(out,'canonical-fixture');
execFileSync(path.join(root,'scripts/goose'),['build','--debug','-o',canonicalFixture,canonicalFixtureSource],{cwd:root,stdio:'inherit'});
const canonicalInitialState=path.join(out,'canonical-initial.bin'),canonicalInitialHtml=path.join(out,'canonical-initial.html'),canonicalAfterState=path.join(out,'canonical-after.bin'),canonicalAfterHtml=path.join(out,'canonical-after.html');
execFileSync(canonicalFixture,[canonicalInitialState,canonicalInitialHtml,canonicalAfterState,canonicalAfterHtml],{cwd:root});
assert.match(readFileSync(canonicalAfterHtml,'utf8'),/>21</s);
const canonicalWasmPath=path.join(root,'build/public/solid-stores.wasm');
const canonicalModule=new WebAssembly.Module(readFileSync(canonicalWasmPath));
const canonicalApp=await wasmRun(readFileSync(canonicalInitialState),canonicalModule);
assert.deepEqual(canonicalApp.bytes(),readFileSync(canonicalInitialState));
canonicalApp.app.exports.event(0); canonicalApp.app.exports.flush();
assert.deepEqual(canonicalApp.bytes(),readFileSync(canonicalAfterState));
assert.equal(canonicalApp.document.querySelector('[data-gs-text="0"]').textContent,'21');
canonicalApp.app.dispose(); assert.equal(canonicalApp.app.exports.event(0),0n);
const storeArtifacts=[copyArtifact(path.join(root,'build/store_updates_runtime/app.wasm'),'parity-app.wasm'),copyArtifact(path.join(root,'build/store_updates_runtime/fixture'),'parity-fixture'),copyArtifact(canonicalFixture,'canonical-fixture'),copyArtifact(canonicalWasmPath,'canonical-app.wasm'),copyArtifact(path.join(canonicalDir,'stores_model.goose'),'canonical-model.goose')];
const storeSource=path.join(root,'examples/reactivity/StoreUpdate.gsx');
writeFileSync(path.join(root,'build/example-verification/store.json'),JSON.stringify({version:1,examples:[{id:'store',profile:'wasm-host',source:{path:'examples/reactivity/StoreUpdate.gsx',sha256:hash(storeSource)},artifacts:storeArtifacts.map(file=>({path:`build/example-verification/store/${path.basename(file)}`,sha256:hash(file)})),host:{path:'build/example-verification/store/canonical-fixture',sha256:hash(storeArtifacts[2])},harness:{path:'tests/store_updates_runtime.mjs',sha256:hash(path.join(root,'tests/store_updates_runtime.mjs'))},requiredTests:[{id:'store/native-wasm-parity'},{id:'store/canonical-native-wasm'}],tests:[{id:'store/native-wasm-parity',status:'passed',target:'store',profile:'wasm-host',sourceSha256:hash(storeSource)},{id:'store/canonical-native-wasm',status:'passed',target:'store',profile:'wasm-host',sourceSha256:hash(storeSource)}]}]},null,2)+'\n');
