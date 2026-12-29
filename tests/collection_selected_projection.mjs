import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {fileURLToPath} from 'node:url';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
const root=fileURLToPath(new URL('../',import.meta.url));
const emptyMode=Boolean(process.env.GANDR_SELECTED_COLLECTION_EMPTY_OUT);
const out=process.env.GANDR_SELECTED_COLLECTION_EMPTY_OUT||process.env.GANDR_SELECTED_COLLECTION_OUT||`${root}build/selected-projection`;
const module=new WebAssembly.Module(readFileSync(`${out}/app.wasm`));
const state={memory:null,memory64:false,reserve:null};
const mem=createMemoryAccess(state); let html='', values=[], rootValues=[], rowValues=[]; let api;
const env={
  host_collection_mount(...args){html=mem.readSliceUtf8(args).text;},
  host_collection_template(){}, host_collection_clone(){}, host_collection_place(){}, host_collection_remove(){}, host_collection_remove_many(){}, host_collection_clear(){},
  host_collection_binding(slot,binding,...args){const value=[binding,mem.readSliceUtf8(args).text]; values.push([slot,value]); if(slot===-1) rootValues.push(value); else rowValues.push([slot,...value]);},
  host_schedule_flush(){}, host_input_value(){return 0n;}, host_input_value_id(){return 0n;}
};
api=new WebAssembly.Instance(module,{goose:createGooseImports(mem,{writeStdout(){},writeStderr(b){throw Error(new TextDecoder().decode(b));}}),env}).exports;
state.memory=api.memory; state.reserve=api['goose.reserve']; api._start();
if (emptyMode) {
  assert.equal(api.diagnostic(),1); assert.equal(html,'');
  console.log('PASS empty selected-projection loader fails before host mount');
  process.exit(0);
}
assert.equal(api.diagnostic(),0); api.flush();
assert.deepEqual(rootValues.slice(0,3),[[0,'10'],[1,'true'],[2,'π 🦆']]);
api.event(2,-1,0n); api.flush(); assert.deepEqual(rootValues.slice(-3),[[0,'10'],[1,'true'],[2,'π 🦆']]); assert.equal(api.diagnostic(),0);
const before=rootValues.length; api.event(0,-1,0n); api.event(1,-1,0n); api.flush(); assert.equal(api.diagnostic(),0); assert.equal(rootValues.length,before+3); assert.deepEqual(rootValues.slice(-3),[[0,'20'],[1,'false'],[2,'海 & <two>']]);
assert.ok(rowValues.some(entry => entry[2] === '20'));
assert.equal(rowValues.filter(entry=>entry[2]==='海 & <two>').length,2,'both rows receive the forwarded text projection');
assert.equal(rowValues.filter(entry=>entry[2]==='40').length,2,'both row memos recompute from the selected record');
const beforeShrink=rootValues.length; api.event(3,-1,0n); api.flush(); assert.equal(api.diagnostic(),1); assert.equal(api.row_count(),2n); assert.equal(rootValues.length,beforeShrink);
api.event(2,-1,0n); api.flush(); assert.equal(api.diagnostic(),0); assert.equal(api.row_count(),2n); assert.deepEqual(rootValues.slice(-3),[[0,'10'],[1,'true'],[2,'π 🦆']]);
console.log('PASS bounded runtime collection selected scalar projection and transactional invalid-index rejection');
