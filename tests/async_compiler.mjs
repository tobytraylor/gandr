import assert from 'node:assert/strict';
import {spawn,execFileSync} from 'node:child_process';
import {readFileSync,writeFileSync,mkdirSync} from 'node:fs';
import {fileURLToPath} from 'node:url';
import path from 'node:path';
import {createHash} from 'node:crypto';
import {ports} from './ports.mjs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
import {createTasks} from '../packages/browser/task-bridge.js';
const root=fileURLToPath(new URL('../',import.meta.url)),checks=[];
const check=(name,target,evidence={})=>{checks.push({name,target,...evidence});console.log(`PASS ${target}: ${name}`);};
const wait=async fn=>{for(let i=0;i<500;i++){if(fn())return;await new Promise(r=>setTimeout(r,10));}throw Error('Async compiler check timed out');};
for(const folder of ['compiled_async','async_semantics','async_capacity','async_multi_arguments','async_booleans','async_zero_arguments']) {
  const native=execFileSync(path.join(root,'build',folder,'conformance'),{encoding:'utf8'});
  for(const line of native.split('\n').filter(s=>s.startsWith('PASS ')))check(line.slice(5),'native');
  let output='';const state={memory:null,memory64:false,reserve:null};
  const goose=createGooseImports(createMemoryAccess(state),{writeStdout:b=>output+=new TextDecoder().decode(b),writeStderr:b=>{throw Error(new TextDecoder().decode(b));}});
  const {instance}=await WebAssembly.instantiate(readFileSync(path.join(root,'build',folder,'conformance.wasm')),{goose});
  state.memory=instance.exports.memory;state.reserve=instance.exports['goose.reserve'];instance.exports._start();
  assert.equal(output,native);
  for(const line of output.split('\n').filter(s=>s.startsWith('PASS ')))check(line.slice(5),'wasm');
  check(`${folder} produces identical native/Wasm output`,'parity');
}
const bytes=readFileSync(path.join(root,'build/public/compiled-async.wasm')),module=new WebAssembly.Module(bytes);
const held=[];const app=await createTasks(module,{fetch:(url,options)=>new Promise(resolve=>held.push({url,options,resolve}))});
app.begin(17);assert.equal(held.length,3);app.begin(40);assert.equal(held.length,6);
for(const job of held.slice(0,3))job.resolve(new Response('999'));
await new Promise(r=>setTimeout(r,20));assert.equal(app.exports.status(),1);
for(const job of held.slice(3))job.resolve(new Response(job.url.split('/').at(-1)));
await wait(()=>app.exports.status()===2);assert.equal(app.exports.total(),204n);
assert(app.trace.slice(0,3).every(record=>record.cancelled&&record.accepted===false));app.dispose();
check('generated Wasm client rejects superseded host completions even when abort is ignored','wasm-host');
const repeated=await createTasks(module,{fetch:async url=>new Response(url.split('/').at(-1))});
for(let i=0;i<8;i++){repeated.begin(i);await wait(()=>repeated.exports.status()===2);assert.equal(repeated.exports.total(),BigInt(5*i+4));}
const warm=repeated.memory.buffer.byteLength;
for(let i=0;i<32;i++){repeated.begin(i);await wait(()=>repeated.exports.status()===2);assert.equal(repeated.exports.total(),BigInt(5*i+4));}
assert.equal(repeated.memory.buffer.byteLength,warm);repeated.dispose();
check('generated invocation frames reuse warmed Wasm memory across forty roots','wasm-host',{memoryBytes:warm});
const origin=`http://127.0.0.1:${ports.site}`;
const server=spawn(path.join(root,'build/reactor'),[String(ports.site)],{cwd:root,stdio:['ignore','pipe','pipe']});let log='';server.stdout.on('data',b=>log+=b);server.stderr.on('data',b=>log+=b);
try {
  let ready=false;for(let i=0;i<100;i++){if(server.exitCode!==null)throw Error(log);try{ready=(await fetch(origin+'/health')).ok;}catch{}if(ready)break;await new Promise(r=>setTimeout(r,30));}assert(ready,log);
  const response=await fetch(origin+'/compiled-async/run/17');assert.equal(response.status,200);assert.deepEqual(await response.json(),{status:2,error:0,value:89});
  check('native reactor runs the generated async functions against actual HTTP inputs','native-http');
  const failure=await fetch(origin+'/compiled-async/run/-10');assert.equal(failure.status,502);const failed=await failure.json();assert.equal(failed.status,3);assert.equal(failed.error,2);
  check('native generated HTTP invocation propagates transport failure','native-http');
  const http=await createTasks(module,{fetch:(url,options)=>fetch(new URL(url,origin),options)});
  http.begin(17);await wait(()=>http.exports.status()===2);assert.equal(http.exports.total(),89n);
  assert.equal(http.trace.length,3);assert(Math.max(...http.trace.map(t=>t.started))<Math.min(...http.trace.map(t=>t.finished)));
  http.begin(-10);await wait(()=>http.exports.status()!==1);assert.equal(http.exports.status(),3);
  http.begin(40);await wait(()=>http.exports.status()===2);assert.equal(http.exports.total(),204n);http.dispose();
  check('Wasm HTTP requests overlap and a failed invocation can be replaced with a fresh successful root','wasm-http');
} finally {server.kill('SIGTERM');await new Promise(r=>server.once('exit',r));}
const sourceFiles=['packages/compiler/async.goose','packages/compiler/parser.goose','packages/compiler/common.goose','packages/compiler/gsxc.goose','packages/runtime/tasks/async_frames.goose','packages/runtime/tasks/async_tasks.goose','examples/async/Parallel.gsx','examples/async/Semantics.gsx','examples/async/MultiArguments.gsx','examples/async/multi-arguments-conformance.goose','examples/async/Booleans.gsx','examples/async/booleans-conformance.goose','examples/async/ZeroArguments.gsx','examples/async/zero-arguments-conformance.goose','examples/async/capabilities.goose','examples/async/server.goose'];
const reportDir=process.env.GANDR_TEST_RESULTS_DIR||path.join(root,'build');
mkdirSync(reportDir,{recursive:true});
writeFileSync(path.join(reportDir,'async-compiler-checks.json'),JSON.stringify({date:new Date().toISOString(),scope:'Bounded scalar function lowering; no async signals/components/recovery',checks,wasmBytes:bytes.length,sourcesSha256:Object.fromEntries(sourceFiles.map(file=>[file,createHash('sha256').update(readFileSync(path.join(root,file))).digest('hex')]))},null,2)+'\n');
console.log(`${checks.length} async compiler/runtime checks passed`);
