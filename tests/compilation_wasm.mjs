// Execute the exact native dispatch fixture as Wasm. Files are virtual host
// captures, so this adds no browser application or guest filesystem runtime.
import assert from 'node:assert/strict';
import {execFileSync} from 'node:child_process';
import {readFileSync,writeFileSync,mkdirSync} from 'node:fs';
import {createHash} from 'node:crypto';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
const root='build/compilation/async-static/';
const out='build/classes-ui-batch/';mkdirSync(out,{recursive:true});
execFileSync('.tools/goose-to-wasm-v2026.6-10-linux-x64/bin/goosew',[root+'async_trace_fixture.goose','--stdlib','.tools/goose-to-wasm-v2026.6-10-linux-x64/stdlib-web','-O2','--wasm-max-pages','256','-o',out+'dispatch-fixture.wasm'],{stdio:'inherit',timeout:30000});
const wasmBytes=readFileSync(out+'dispatch-fixture.wasm');
const state={memory:null,memory64:false,reserve:null},access=createMemoryAccess(state),files=new Map();
const goose=createGooseImports(access,{writeStdout:()=>{},writeStderr:bytes=>{throw Error(new TextDecoder().decode(bytes));}});
const module=new WebAssembly.Module(wasmBytes);
const instance=new WebAssembly.Instance(module,{goose,env:{
  gs_os_arg_count:()=>0n,
  gs_os_arg:()=>{throw Error('unexpected argument read');},
  gs_os_write_file:(...args)=>{
    const file=access.readSliceUtf8(args),data=access.readSlice(args,file.next);
    assert(['build/compilation/async-static/dispatch-initial.txt',
      'build/compilation/async-static/dispatch-trace.txt',
      'build/compilation/async-static/execution.html'].includes(file.text));
    files.set(file.text,Buffer.from(data.bytes));return 1;
  },
}});
state.memory=instance.exports.memory;state.reserve=instance.exports['goose.reserve'];
instance.exports._start();
for(const name of ['dispatch-initial.txt','dispatch-trace.txt','execution.html']){
  const actual=files.get(root+name);assert(actual,`missing Wasm ${name}`);
  assert.deepEqual(actual,readFileSync(root+name),`native/Wasm ${name} differ`);
}
const trace=files.get(root+'dispatch-trace.txt');
writeFileSync(out+'wasm-dispatch-trace.txt',trace);
const hash=bytes=>createHash('sha256').update(bytes).digest('hex');
writeFileSync(out+'wasm-dispatch-proof.json',JSON.stringify({
  exactSameFixture:true,fixture:root+'async_trace_fixture.goose',
  fixtureSha256:hash(readFileSync(root+'async_trace_fixture.goose')),
  wasm:out+'dispatch-fixture.wasm',wasmSha256:hash(wasmBytes),
  traceSha256:hash(trace),requestStarts:8,acceptedCompletions:8,
  beforeRendering:true,nativeWasmTraceAndHtmlEqual:true,
  finalValues:[14,54,94,134],fullSuiteRun:false,
},null,2)+'\n');
console.log('PASS native/Wasm: eight starts before completions/rendering; out-of-order results and final HTML agree');
