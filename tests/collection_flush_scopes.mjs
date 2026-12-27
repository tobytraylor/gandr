import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {fileURLToPath} from 'node:url';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
const root=fileURLToPath(new URL('../',import.meta.url));
const out=process.env.GANDR_COLLECTION_FLUSH_OUT||`${root}build/b002-collection-scopes`;
const module=new WebAssembly.Module(readFileSync(`${out}/app.wasm`));
const attrs=tag=>Object.fromEntries([...tag.matchAll(/([\w-]+)="([^"]*)"/g)].map(m=>[m[1],m[2]]));
function event(html,id){const tag=[...html.matchAll(/<button\b[^>]*>/g)].map(m=>attrs(m[0])).find(a=>a.id===id);assert(tag,id);return Number(tag['data-gx-click']);}
function boot(disposeOnTwo=false){
  const state={memory:null,memory64:false,reserve:null},mem=createMemoryAccess(state),rows=new Map(),writes=[],afterDispose=[];
  const values={count:'0',flag:'false',size:'0'}; let api,html='',template='',metadata=[],closed=false;
  const env={
    host_collection_mount(...args){html=mem.readSliceUtf8(args).text;},
    host_collection_template(...args){const first=mem.readSliceUtf8(args);template=first.text;metadata=JSON.parse(mem.readSliceUtf8(args,first.next).text);},
    host_collection_clone(before,...args){
      const {view}=mem.readSliceView(args),packet=new DataView(view.buffer,view.byteOffset,view.byteLength);let at=0;
      const number=width=>{const value=width===8?packet.getBigInt64(at,true):packet.getUint32(at,true);at+=width;return value;};
      const count=number(4),bindings=metadata.filter(d=>d[4]);
      for(let i=0;i<count;i++){const slot=number(4),generation=number(8),texts=[];for(const binding of bindings){const len=number(4);texts.push(new TextDecoder().decode(view.subarray(at,at+len)));at+=len;}rows.set(slot,{generation,texts});}
      assert.equal(at,view.byteLength);
    },
    host_collection_place(slot,generation){assert.equal(rows.get(slot)?.generation,generation);},
    host_collection_remove(slot,generation){assert.equal(rows.get(slot)?.generation,generation);rows.delete(slot);},
    host_collection_remove_many(...args){const {view}=mem.readSliceView(args),p=new DataView(view.buffer,view.byteOffset,view.byteLength);for(let i=0;i<p.getUint32(0,true);i++){const at=4+i*12;env.host_collection_remove(p.getUint32(at,true),p.getBigInt64(at+4,true));}},
    host_collection_clear(generation,count){assert.equal(rows.size,count);rows.clear();},
    host_collection_binding(slot,binding,...args){
      const text=mem.readSliceUtf8(args).text;
      if(closed){afterDispose.push(text);return;}
      if(slot>=0)return;
      const ids=metadata.map((d,i)=>[d,i]).filter(([d])=>!d[4]).map(([,i])=>i);assert.equal(ids.length,3);
      const name=['count','flag','size'][ids.indexOf(binding)];assert(name);values[name]=text;writes.push([name,text]);
      if(disposeOnTwo&&name==='count'&&text==='2'){closed=true;api.dispose();}
    },
    host_schedule_flush(){},host_input_value(){return 0n;},host_input_value_id(){return 0n;},
  };
  api=new WebAssembly.Instance(module,{goose:createGooseImports(mem,{writeStdout(){},writeStderr(b){throw Error(new TextDecoder().decode(b));}}),env}).exports;
  state.memory=api.memory;state.reserve=api['goose.reserve'];api._start();
  return {api,rows,writes,values,afterDispose,event:id=>event(id==='remove'?template:html,id)};
}
const x=boot(),{api,values,rows,writes}=x;
api.event(x.event('add'),-1,0n);assert.deepEqual(values,{count:'3',flag:'false',size:'1'});assert.equal(rows.size,1);
api.event(x.event('number'),-1,0n);assert.equal(values.count,'13');api.flush();assert.equal(values.count,'4');
api.event(x.event('boolean'),-1,0n);assert.equal(values.flag,'true');api.flush();assert.equal(values.flag,'false');
api.event(x.event('reject'),-1,0n);assert.equal(api.diagnostic(),1);assert.equal(rows.size,1);api.flush();assert.equal(rows.size,2);assert.equal(values.count,'4');
const [slot,row]=[...rows].find(([,r])=>r.texts[0]==='1');api.event(x.event('remove'),slot,row.generation);api.flush();
assert.equal(rows.size,1);assert.equal(values.count,'5');assert.equal(values.size,'1');
const before=writes.length;api.event(x.event('remove'),slot,row.generation);api.flush();assert.equal(writes.length,before);api.dispose();
const stopped=boot(true);stopped.api.event(stopped.event('add'),-1,0n);assert.equal(stopped.values.count,'2');assert.deepEqual(stopped.afterDispose,[]);
const closedWrites=stopped.writes.length;stopped.api.flush();stopped.api.event(stopped.event('add'),-1,0n);assert.equal(stopped.writes.length,closedWrites);
console.log('PASS collection nested/returned flush snapshots, rejected draft retention, retirement and disposal in O2 Wasm');
