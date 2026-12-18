import assert from 'node:assert/strict';
import {readFileSync,writeFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createSolid} from '../packages/browser/solid-bridge.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';

const dir=new URL('../build/errored/',import.meta.url);
const memory={memory:null,memory64:false,reserve:null};let output='';
const goose=createGooseImports(createMemoryAccess(memory),{
  writeStdout:bytes=>output+=new TextDecoder().decode(bytes),
  writeStderr:bytes=>{throw Error(new TextDecoder().decode(bytes));},
});
const wasm=new WebAssembly.Instance(new WebAssembly.Module(readFileSync(new URL('conformance.wasm',dir))),{
  goose,env:{gs_os_arg_count:()=>0n,gs_os_arg:()=>{throw Error('unexpected argument');},gs_os_write_file:()=>{throw Error('unexpected file write');}},
});
memory.memory=wasm.exports.memory;memory.reserve=wasm.exports['goose.reserve'];wasm.exports._start();
const native=readFileSync(new URL('native-output.txt',dir),'utf8');
assert.equal(output,native);
const cases=output.trim().split('\n').filter(line=>line.startsWith('PASS '));
assert.equal(cases.length,33);
const checks=[];
for(const[file,accepted]of [['ready.bin',true],['error.bin',true],['pending.bin',false]]){
  let requests=0;const effects=[];
  const dom={querySelector(){return {textContent:'',setAttribute(){},removeAttribute(){},remove(){}};}};
  const app=await createSolid(new WebAssembly.Module(readFileSync(new URL('../public/errored-boundaries.wasm',dir))),readFileSync(new URL(file,dir)),{
    document:dom,fetch:()=>{requests++;throw Error('resume must not refetch');},writeStdout:bytes=>effects.push(new TextDecoder().decode(bytes)),
  });
  assert.equal(app.accepted,accepted,file);assert.equal(requests,0);
  assert.equal(app.metrics.textWrites.length,0);assert.equal(app.metrics.branchWrites.length,0);assert.equal(app.tasks.trace.length,0);
  if(!accepted)assert.equal(effects.length,0);
  if(file==='error.bin')assert.equal(app.exports.status(),3);
  app.dispose();checks.push(`${file}: ${accepted?'completed state resumes without refetch or DOM rewrites':'pending state rejects without work or effects'}`);
}
writeFileSync(new URL('focused-checks.json',dir),JSON.stringify({source:'examples/async/Errored.gsx',cases,checks,fullSuiteRun:false},null,2)+'\n');
console.log(`${cases.length} Errored native/Wasm parity checks passed`);
