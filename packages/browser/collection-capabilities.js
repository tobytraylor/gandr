// Generic browser capabilities for the experimental collection profile.
// Goose owns application state, serialization and persistence policy. This
// module only reads DOM input values and copies bounded UTF-8 storage bytes.
import {utf8Encoder} from './vendor/memory.js';

export function createCollectionCapabilities({mem,root=globalThis.document,storage,resolveNode,isDisposed=()=>false}={}) {
  let storageRef=storage;
  const getStorage=()=>{ if(storageRef!==undefined)return storageRef; try { storageRef=globalThis.localStorage; } catch { storageRef=null; } return storageRef; };
  const target=(slot,node)=>{ try { return resolveNode ? resolveNode(Number(slot),Number(node)) : root?.querySelector?.(`[data-gx-node="${Number(node)}"]`); } catch { return null; } };
  const byId=id=>{
    const direct=root?.ownerDocument?.getElementById?.(id) ?? root?.getElementById?.(id);
    if(direct && (!root.contains || root.contains(direct)))return direct;
    return [...(root?.querySelectorAll?.('[id]') ?? [])].find(node=>node.id===id);
  };
  const result=value=>BigInt(value);
  const copy=(bytes,args,start=0)=>{const destination=mem.readSliceView(args,start);if(bytes.length>destination.view.length)return result(-bytes.length);destination.view.set(bytes);return result(bytes.length);};
  return {
    host_input_value(slot,node,...args) {
      if(isDisposed()) return result(-1);
      const element=target(slot,node);if(!element)return result(-1);
      const bytes=utf8Encoder.encode(String(element.value??''));return copy(bytes,args);
    },
    host_input_value_id(...args) {
      if(isDisposed()) return result(-1);
      const id=mem.readSliceUtf8(args); const element=byId(id.text);
      if(!element)return result(-1);
      return copy(utf8Encoder.encode(String(element.value??'')),args,id.next);
    },
    host_input_set_id(...args) {
      if(isDisposed())return result(0);
      const id=mem.readSliceUtf8(args), element=byId(id.text);
      if(!element)return result(0);
      element.value=mem.readSliceUtf8(args,id.next).text;return result(1);
    },
    host_input_set(slot,node,...args) {
      if(isDisposed()) return result(0);
      const element=target(slot,node);if(!element)return result(0);
      const value=mem.readSliceUtf8(args);element.value=value.text;return result(1);
    },
    host_storage_load(...args) {
      const storage=getStorage(); if(isDisposed()||!storage)return result(-1);
      let key,value; try { key=mem.readSliceUtf8(args); value=storage.getItem(key.text); } catch { return result(-1); }
      if(value===null)return result(0);
      return copy(utf8Encoder.encode(value),args,key.next);
    },
    host_storage_save(...args) {
      const storage=getStorage(); if(isDisposed()||!storage)return result(0);
      try { const key=mem.readSliceUtf8(args);const value=mem.readSliceUtf8(args,key.next);storage.setItem(key.text,value.text);return result(1); } catch { return result(0); }
    },
    host_storage_delete(...args) {
      const storage=getStorage(); if(isDisposed()||!storage)return result(0);
      try { storage.removeItem(mem.readSliceUtf8(args).text);return result(1); } catch { return result(0); }
    },
  };
}
