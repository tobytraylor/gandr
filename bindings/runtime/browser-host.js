// Generic ABI implementation. API names/signatures come only from generated metadata.
const hostCounter=Symbol.for("goose.browser-bindings.host-counter.v1");
globalThis[hostCounter]??=1n;
const encoder=new TextEncoder(),decoder=new TextDecoder('utf-8',{fatal:true,ignoreBOM:true});
const MAX_TEXT=1048576,MAX_ID=(1n<<63n)-1n;
class BindingError extends Error{constructor(name,message){super(message);this.name=name;}}
const error=(name,message)=>{throw new BindingError(name,message);};
function wellFormed(text){
  for(let i=0;i<text.length;i++){
    const c=text.charCodeAt(i);
    if(c>=0xd800&&c<=0xdbff){const next=text.charCodeAt(++i);if(!(next>=0xdc00&&next<=0xdfff))return false;}
    else if(c>=0xdc00&&c<=0xdfff)return false;
  }return true;
}
export function createBrowserHost(definition,{memory,instance,global=globalThis,roots={},onCallbackError=err=>{
  if(typeof globalThis.reportError==='function')globalThis.reportError(err);else queueMicrotask(()=>{throw err;});
},maxScopes=32,maxHandles=1024,maxResults=64,maxListeners=256}={}){
  if(definition.format!==1||definition.profile!=='browser-bindings-v1')throw Error('Unsupported binding ABI');
  for(const value of [maxScopes,maxHandles,maxResults,maxListeners])if(!Number.isSafeInteger(value)||value<1||value>65536)throw Error('Invalid host capacity');
  if(globalThis[hostCounter]>0x7fffffffn)throw Error('Browser host identity exhausted');
  const host=globalThis[hostCounter]++,scopes=new Map(),results=new Map();let nextScope=1n,nextResult=1n,poisoned=false,schemaValidated=false,hostDepth=0,callbackDepth=0;
  const mem=()=>typeof memory==='function'?memory():memory;
  const exports=()=>{const value=typeof instance==='function'?instance():instance;return value?.exports??value;};
  const failure=thrown=>{
    // Error accessors and arbitrary thrown values can themselves throw.
    let name='JavaScriptError',message='Uninspectable JavaScript exception';
    try{if(typeof thrown?.name==='string')name=thrown.name;message=String(thrown?.message??thrown);}catch{}
    const clip=(text,limit)=>{const bytes=encoder.encode(text);if(bytes.length<=limit)return bytes;let end=limit;while(end>0&&(bytes[end]&0xc0)===0x80)end--;return bytes.subarray(0,end);};
    const namePart=name.slice(0,1024),messagePart=message.slice(0,4096);
    const nameBytes=clip(namePart,128),messageBytes=clip(messagePart,512-nameBytes.length);
    return {status:1,truncated:name.length>namePart.length||message.length>messagePart.length||nameBytes.length!==encoder.encode(namePart).length||messageBytes.length!==encoder.encode(messagePart).length||!wellFormed(namePart)||!wellFormed(messagePart),name:nameBytes,message:messageBytes};
  };
  const result=value=>{
    // Tickets are synchronous and always released by generated wrappers.
    if(results.size>=maxResults)throw Error('Binding result capacity exceeded (ABI misuse)');
    if(nextResult>MAX_ID)throw Error('Binding result identity exhausted');
    const id=nextResult++;results.set(id,value);return id;
  };
  const attempt=fn=>{hostDepth++;try{return result(fn());}catch(err){return result(failure(err));}finally{hostDepth--;}};
  const ticket=id=>{const value=results.get(id);if(!value)error('BindingABIError','Invalid or released result ticket');return value;};
  const scope=id=>{const value=scopes.get(id);if(poisoned)error('BindingPoisonedError','A callback trapped; this host cannot resume Wasm');if(!value?.active)error('BindingScopeError','Disposed, foreign or unknown scope');return value;};
  const handle=(s,id)=>{const value=s.handles.get(id);if(!value)error('BindingHandleError','Released, foreign or unknown handle');return value;};
  const retain=(s,value,type,extra={})=>{
    if(s.handles.size>=maxHandles)error('BindingCapacityError','Browser handle capacity exceeded');
    if(s.next>MAX_ID)error('BindingCapacityError','Browser handle identity exhausted');
    const id=s.next++;s.handles.set(id,{value,type,...extra});return id;
  };
  const checkObject=(value,name)=>{
    const constructor=global[name];if(typeof constructor!=='function')error('BindingUnavailableError',`Interface ${name} is unavailable`);
    if(!(value instanceof constructor))error('BindingTypeError',`Expected ${name}`);return value;
  };
  const checked=(value,type)=>{
    if(type.nullable&&value===null)return null;
    switch(type.kind){
      case 'void':return undefined;
      case 'text':
        if(typeof value!=='string')error('BindingTypeError','Expected string');
        if(!wellFormed(value))error('BindingEncodingError','Lone UTF-16 surrogate cannot be represented losslessly in UTF-8');
        if(type.name==='ByteString'&&[...value].some(c=>c.charCodeAt(0)>255))error('BindingTypeError','ByteString code unit exceeds 255');
        return value;
      case 'boolean':if(typeof value!=='boolean')error('BindingTypeError','Expected boolean');return value;
      case 'integer':{
        const bounds={'short':[-32768,32767],'unsigned short':[0,65535],'long':[-2147483648,2147483647],'unsigned long':[0,4294967295]}[type.name];
        if(!bounds||!Number.isInteger(value)||value<bounds[0]||value>bounds[1])error('BindingTypeError','Integer outside declared IDL range');return value;
      }
      case 'number':if(typeof value!=='number'||(type.name!=='unrestricted double'&&!Number.isFinite(value)))error('BindingTypeError','Expected declared numeric value');return value;
      case 'object':return checkObject(value,type.name);
      default:error('BindingTypeError','Unsupported value kind');
    }
  };
  const packed=(s,value,type)=>{
    if(type.kind==='promise'){
      if(!value||typeof value.then!=='function')error('BindingTypeError','Expected Promise');
      const state={status:2};
      const id=retain(s,value,type,{promise:state});
      // Attach both handlers immediately. Disposal drops delivery, not external work.
      Promise.resolve(value).then(value=>{
        if(!s.active||!s.handles.has(id))return;
        try{state.value=checked(value,{kind:'text',name:type.name.slice('Promise_'.length)});state.status=0;}
        catch(err){Object.assign(state,failure(err));}
      },err=>{if(s.active&&s.handles.has(id))Object.assign(state,failure(err));});
      return {status:0,owner:s.id,value:id};
    }
    value=checked(value,type);
    if(value===null)return {status:0,null:true};
    if(type.kind==='object')return {status:0,owner:s.id,value:retain(s,value,type)};
    if(type.kind==='text'){
      const bytes=encoder.encode(value);if(bytes.length>MAX_TEXT)error('BindingCapacityError','Text exceeds binding transfer bound');return {status:0,bytes};
    }
    return {status:0,value};
  };
  const slice=packed=>{
    const bits=BigInt.asUintN(64,packed),ptr=Number(bits&0xffffffffn),length=Number(bits>>32n),buffer=mem()?.buffer;
    if(!buffer||ptr>buffer.byteLength-length)error('BindingABIError','Slice outside Wasm memory');return new Uint8Array(buffer,ptr,length);
  };
  const argumentsFrom=(s,bytes,types)=>{
    const view=new DataView(bytes.buffer,bytes.byteOffset,bytes.byteLength);let offset=0;
    const need=n=>{if(n>bytes.length-offset)error('BindingABIError','Truncated argument packet');};
    const integer=()=>{need(8);const n=view.getBigInt64(offset,true);offset+=8;return n;};
    const args=[];
    for(const type of types){
      if(type.nullable){need(1);const tag=bytes[offset++];if(tag===0){args.push(null);continue;}if(tag!==1)error('BindingABIError','Invalid nullable tag');}
      let value;
      if(type.kind==='text'){
        const length=Number(integer());if(!Number.isSafeInteger(length)||length<0||length>MAX_TEXT)error('BindingABIError','Invalid text length');need(length);value=decoder.decode(bytes.subarray(offset,offset+length));offset+=length;
      }else if(type.kind==='object'||type.kind==='callback'){
        const owner=integer(),id=integer();if(owner!==s.id)error('BindingHandleError','Cross-scope arguments are unsupported');const item=handle(s,id);
        if(type.kind==='callback'){if(item.type.kind!=='callback'||item.type.name!==type.name)error('BindingTypeError','Wrong callback signature');value=item.value;}
        else value=checkObject(item.value,type.name);
      }else if(type.kind==='number'){need(8);value=view.getFloat64(offset,true);offset+=8;}
      else {const n=integer();value=type.kind==='boolean'?(n===0n?false:n===1n?true:error('BindingTypeError','Invalid boolean')):Number(n);}
      args.push(type.kind==='callback'?value:checked(value,type));
    }
    if(offset!==bytes.length)error('BindingABIError','Trailing argument bytes');return args;
  };
  const forgetListener=(s,target,args)=>{
    for(const [key,item]of s.listeners)if(item.target===target&&item.args[0]===args[0]&&item.args[1]===args[1])s.listeners.delete(key);
  };
  const dispose=s=>{
    s.active=false;let first,failed=false;
    for(const item of s.listeners.values()){try{item.target[item.cleanup](...item.args);}catch(err){if(!failed){first=err;failed=true;}}}
    s.listeners.clear();s.handles.clear();scopes.delete(s.id);if(failed)throw first;
  };
  const env={
    host_bind_open:()=>attempt(()=>{
      if(poisoned)error('BindingPoisonedError','Host is poisoned');
      if(!schemaValidated){const schema=exports()?.[definition.schemaExport];if(typeof schema!=='function'||schema()!==BigInt(definition.schemaValue))error('BindingSchemaError','Generated Wasm and JS bindings do not match');schemaValidated=true;}
      if(scopes.size>=maxScopes||nextScope>0xffffffffn)error('BindingCapacityError','Scope capacity exceeded');
      const id=(host<<32n)|nextScope++;scopes.set(id,{id,active:true,next:1n,handles:new Map(),listeners:new Map()});return {status:0,value:id};
    }),
    host_bind_dispose:id=>attempt(()=>{const s=scope(id);dispose(s);return {status:0};}),
    host_bind_release:(owner,id)=>attempt(()=>{
      const s=scope(owner),item=handle(s,id);
      if(item.type.kind==='callback'&&[...s.listeners.values()].some(l=>l.args.includes(item.value)))error('BindingOwnershipError','Remove the listener before releasing its callback');
      s.handles.delete(id);return {status:0};
    }),
    host_bind_call:(operation,owner,receiver,packet)=>attempt(()=>{
      const op=definition.operations[operation];if(!op||op.id!==operation)error('BindingABIError','Unknown operation');
      const s=scope(owner),args=argumentsFrom(s,slice(packet),op.args);let value,target;
      if(op.kind==='root'){
        const override=Object.prototype.hasOwnProperty.call(roots,op.member)?roots[op.member]:undefined;
        if(override!==undefined){
          const resultName=op.result&&op.result.kind==='object'?op.result.name:undefined;
          value=resultName?checkObject(override,resultName):override;
        }else value=global[op.member];
      }
      else if(op.kind==='construct'){
        const C=global[op.owner];if(typeof C!=='function')error('BindingUnavailableError','Constructor unavailable');value=Reflect.construct(C,args);
      }else{
        target=checkObject(handle(s,receiver).value,op.owner);
        if(op.kind==='get')value=target[op.member];
        else if(op.kind==='set'){target[op.member]=args[0];value=undefined;}
        else{
          if(typeof target[op.member]!=='function')error('BindingUnavailableError','Method unavailable');
          const ownsListener=Boolean(op.cleanup&&args[1]!==null);
          const already=ownsListener&&[...s.listeners.values()].some(l=>l.target===target&&l.args[0]===args[0]&&l.args[1]===args[1]);
          if(ownsListener&&!already&&s.listeners.size>=maxListeners)error('BindingCapacityError','Listener capacity exceeded');
          value=Reflect.apply(target[op.member],target,args);
          if(ownsListener){forgetListener(s,target,args);s.listeners.set(Symbol(),{target,args,cleanup:op.cleanup});}
          // Paired removal is selected by the policy, not guessed from all IDL names.
          if([...s.listeners.values()].some(l=>l.cleanup===op.member))forgetListener(s,target,args);
        }
      }
      return packed(s,value,op.result);
    }),
    host_bind_callback:(owner,kind,code)=>attempt(()=>{
      const s=scope(owner),signature=definition.callbacks[kind];if(!signature||signature.kind!==kind)error('BindingABIError','Unknown callback kind');
      let callbackId;
      const callback=argument=>{
        if(!s.active||poisoned||!s.handles.has(callbackId))return;
        if(callbackDepth||hostDepth){onCallbackError(new BindingError('BindingReentryError','Nested or synchronous host-call callback reentry is unsupported'));return;}
        let borrowed,entered=false;callbackDepth++;
        try{
          checked(argument,signature.argument);borrowed=retain(s,argument,signature.argument,{borrowed:true});
          const fn=exports()?.binding_callback;if(typeof fn!=='function')error('BindingCallbackError','Missing exported binding_callback dispatcher');
          entered=true;fn(kind,code,s.id,borrowed);
        }catch(err){
          // A trap can bypass Goose cleanup. Do not claim the instance can recover.
          if(entered){poisoned=true;for(const owned of [...scopes.values()]){try{dispose(owned);}catch{}}}
          onCallbackError(err);
        }finally{callbackDepth--;if(borrowed!==undefined)s.handles.delete(borrowed);}
      };
      callbackId=retain(s,callback,{kind:'callback',name:signature.name});return {status:0,owner:s.id,value:callbackId};
    }),
    host_bind_poll:(owner,id)=>attempt(()=>{
      const s=scope(owner),item=handle(s,id);if(!item.promise)error('BindingTypeError','Handle is not a binding Promise');
      if(item.promise.status===2)return {status:2};if(item.promise.status===1)return item.promise;
      return packed(s,item.promise.value,{kind:'text',name:item.type.name.slice('Promise_'.length)});
    }),
    host_bind_status:id=>ticket(id).status,
    host_bind_truncated:id=>Boolean(ticket(id).truncated),
    host_bind_null:id=>Boolean(ticket(id).null),
    host_bind_integer:id=>{const value=ticket(id).value??0;return BigInt(typeof value==='boolean'?Number(value):value);},
    host_bind_number:id=>ticket(id).value??0,
    host_bind_owner:id=>ticket(id).owner??0n,
    host_bind_length:(id,field)=>BigInt((field===0?ticket(id).bytes:field===1?ticket(id).name:ticket(id).message)?.length??0),
    host_bind_copy:(id,field,output)=>{
      const value=field===0?ticket(id).bytes:field===1?ticket(id).name:ticket(id).message;const target=slice(output);
      if(target.length!==(value?.length??0))error('BindingABIError','Output length mismatch');if(value)target.set(value);
    },
    host_bind_drop:id=>{if(!results.delete(id))error('BindingABIError','Unknown result release');},
  };
  return {env,dispose(){for(const s of [...scopes.values()]){try{dispose(s);}catch(err){onCallbackError(err);}}results.clear();},
    get stats(){return {scopes:scopes.size,handles:[...scopes.values()].reduce((n,s)=>n+s.handles.size,0),listeners:[...scopes.values()].reduce((n,s)=>n+s.listeners.size,0),results:results.size,poisoned};}};
}
