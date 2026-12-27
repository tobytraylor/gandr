import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
const root=process.cwd(),out=process.env.GANDR_ROW_STATE_OUT||`${root}/build/row-state`,wasm=new WebAssembly.Module(readFileSync(`${out}/app.wasm`));
const state={memory:null,memory64:false,reserve:null},mem=createMemoryAccess(state),rows=new Map();let api,metadata=[],html='',template='',rowOrder=[],closed=false,late=[],stdout='',effects=[];
const attrs=t=>Object.fromEntries([...t.matchAll(/([\w-]+)="([^"]*)"/g)].map(m=>[m[1],m[2]]));
const id=(src,name)=>Number([...src.matchAll(/<button\b[^>]*>/g)].map(m=>attrs(m[0])).find(a=>a.id===name)?.['data-gx-click']);
const env={
 host_collection_mount(...a){html=mem.readSliceUtf8(a).text;},
 host_collection_template(...a){const x=mem.readSliceUtf8(a);template=x.text;metadata=JSON.parse(mem.readSliceUtf8(a,x.next).text);},
 host_collection_clone(before,...a){const {view}=mem.readSliceView(a),p=new DataView(view.buffer,view.byteOffset,view.byteLength);let at=0,u32=()=>{const x=p.getUint32(at,true);at+=4;return x;},i64=()=>{const x=p.getBigInt64(at,true);at+=8;return x;};const n=u32(),bindings=metadata.map((d,i)=>[d,i]).filter(([d])=>d[4]),batch=[];for(let i=0;i<n;i++){const slot=u32(),generation=i64(),values={};batch.push(slot);for(const [d,index] of bindings){const z=u32();values[index]=new TextDecoder().decode(view.subarray(at,at+z));at+=z;}rows.set(slot,{generation,values});}const pos=before<0?rowOrder.length:rowOrder.indexOf(before);if(pos<0)throw Error('missing clone insertion point');rowOrder.splice(pos,0,...batch);assert.equal(at,view.byteLength);},
 host_collection_place(slot,generation,before){assert.equal(rows.get(slot)?.generation,generation);rowOrder=rowOrder.filter(x=>x!==slot);const at=before<0?rowOrder.length:rowOrder.indexOf(before);if(at<0)throw Error('missing insertion point');rowOrder.splice(at,0,slot);},
 host_collection_remove(slot,generation){assert.equal(rows.get(slot)?.generation,generation);rows.delete(slot);rowOrder=rowOrder.filter(x=>x!==slot);},
 host_collection_remove_many(...a){const {view}=mem.readSliceView(a),p=new DataView(view.buffer,view.byteOffset,view.byteLength);for(let i=0;i<p.getUint32(0,true);i++){const at=4+i*12;env.host_collection_remove(p.getUint32(at,true),p.getBigInt64(at+4,true));}},
 host_collection_clear(generation,count){assert.equal(rows.size,count);rows.clear();rowOrder=[];},
 host_collection_binding(slot,binding,...a){const text=mem.readSliceUtf8(a).text;if(closed){late.push(text);return;}if(slot>=0){assert(rows.has(slot));rows.get(slot).values[binding]=text;}},
 host_schedule_flush(){},host_remove(){}
};
api=new WebAssembly.Instance(wasm,{goose:createGooseImports(mem,{writeStdout:b=>{stdout+=new TextDecoder().decode(b);for(const line of stdout.split('\n').slice(0,-1)){const m=line.match(/^([0-9]+)$/);if(m)effects.push({value:Number(m[1]),rows:[...rows].map(([slot,v])=>({slot,values:{...v.values}}))});}stdout=stdout.slice(stdout.lastIndexOf('\n')+1);},writeStderr:b=>{throw Error(new TextDecoder().decode(b));}}),env}).exports;state.memory=api.memory;state.reserve=api['goose.reserve'];api._start();
const events=()=>({add:id(html,'add'),reverse:id(html,'reverse'),refresh:id(html,'refresh'),remove:id(html,'remove'),reinsert:id(html,'reinsert'),inc:id(template,'inc')});
const e=events();for(const name of Object.keys(e))assert(Number.isInteger(e[name]),name);
api.event(e.add,-1,0n);api.flush();assert.equal(rows.size,2);let ordered=[...rows.keys()];let first=ordered[0],second=ordered[1],gen=rows.get(first).generation;
const bindings=metadata.map((d,i)=>[d,i]).filter(([d])=>d[4]);const title=bindings.find(([d])=>d[2]==='title')[1],spans=bindings.filter(([d])=>d[3]==='span').map(([,i])=>i);
const snapshot=()=>rowOrder.map(slot=>({slot,id:Number(rows.get(slot).values[title]),count:Number(rows.get(slot).values[spans[0]]),doubled:Number(rows.get(slot).values[spans[1]])}));
assert.deepEqual(snapshot().map(({id,count,doubled})=>({id,count,doubled})),[{id:1,count:10,doubled:20},{id:2,count:20,doubled:40}]);
const renderedEffect=x=>x.rows.map(r=>({id:Number(r.values[title]),count:Number(r.values[spans[0]]),doubled:Number(r.values[spans[1]])})).sort((a,b)=>a.id-b.id);
const initialView=[{id:1,count:10,doubled:20},{id:2,count:20,doubled:40}];
assert.deepEqual(effects.map(x=>x.value),[20,40]);assert.deepEqual(effects.map(renderedEffect),[initialView,initialView]);
api.event(e.inc,first,gen);api.event(e.inc,first,gen);api.flush();assert.deepEqual(snapshot()[0],{slot:first,id:1,count:12,doubled:24});assert.deepEqual(snapshot()[1],{slot:second,id:2,count:20,doubled:40});
assert.deepEqual(effects.map(x=>x.value),[20,40,24]);assert.deepEqual(renderedEffect(effects[2]),[{id:1,count:12,doubled:24},{id:2,count:20,doubled:40}]);
api.event(e.reverse,-1,0n);api.flush();assert.deepEqual(snapshot().map(({id})=>id),[2,1]);assert.deepEqual(snapshot()[1],{slot:first,id:1,count:12,doubled:24});assert.deepEqual(effects.map(x=>x.value),[20,40,24]);
api.event(e.refresh,-1,0n);api.flush();assert.deepEqual(snapshot()[1],{slot:first,id:1,count:12,doubled:24});assert.deepEqual(effects.map(x=>x.value),[20,40,24]);
const beforeRemove=[...rows.keys()];const removedGenBySlot=new Map(beforeRemove.map(k=>[k,rows.get(k).generation]));api.event(e.remove,-1,0n);api.flush();assert.equal(rows.size,1);const removed=beforeRemove.find(k=>!rows.has(k));assert(removed!==undefined);const removedGen=removedGenBySlot.get(removed);const beforeStale=snapshot();assert.equal(api.event(e.inc,removed,removedGen),undefined);api.flush();assert.deepEqual(snapshot(),beforeStale);
api.event(e.reinsert,-1,0n);api.flush();assert.equal(rows.size,2);const fresh=rowOrder.find(slot=>rows.get(slot).values[title]==='2');assert(fresh!==undefined);assert.notEqual(rows.get(fresh).generation,removedGen);assert.deepEqual(snapshot().map(({id})=>id),[1,2]);assert.deepEqual(snapshot().find(x=>x.slot===fresh),{slot:fresh,id:2,count:100,doubled:200});assert.deepEqual(effects.map(x=>x.value),[20,40,24,200]);assert.deepEqual(renderedEffect(effects.at(-1)),[{id:1,count:12,doubled:24},{id:2,count:100,doubled:200}]);const afterReinsert=snapshot();assert.equal(api.event(e.inc,removed,removedGen),undefined);api.flush();assert.deepEqual(snapshot(),afterReinsert);
closed=true;api.dispose();api.event(e.add,-1,0n);api.flush();assert.deepEqual(late,[]);
console.log('PASS runtime-collection row state, queued increments, reorder/prop retention, stale/reinsert and disposal');
