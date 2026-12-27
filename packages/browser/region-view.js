// Placement adapter only. Components, scheduling, data and HTML serialization are Goose.
import {createTasks} from './task-bridge.js';

export function createRegionView(frame, {onPacket=()=>{}}={}) {
  let doc, shellOpen=false, patch=null, failed=false;
  const decoder=new TextDecoder();
  const marker=p=>`${p.owner}-${p.slot}-${p.generation}`;
  const anchor=p=>doc.querySelector(`template[data-region="${marker(p)}"]`);
  function reset() {
    doc=frame.contentDocument; doc.open();
    doc.write('<!doctype html><html><head><meta charset="utf-8"><style>body{font:16px system-ui;margin:24px;color:#18324a}section{padding:16px;background:#eef4fa;margin:12px 0}footer{margin-top:24px;color:#607080}[data-region-error]{color:#a21b27}</style></head><body>');
    shellOpen=true; patch=null; failed=false;
  }
  function receive(p) {
    if (failed) return;
    try {
      onPacket(p);
      const bytes=new Uint8Array(p.bytes??[]);
      if (p.kind===1) {
        if (p.slot<0) { if (!shellOpen) throw Error('HTML after shell end'); doc.write(decoder.decode(bytes)); }
        else {
          if (!patch || patch.id!==marker(p)) throw Error('Patch payload without matching begin');
          if (patch.size+bytes.length>32768) throw Error('Patch exceeds 32 KiB');
          patch.parts.push(bytes); patch.size+=bytes.length;
        }
      } else if (p.kind===2) {
        if (patch) throw Error('Nested patch frame');
        patch={id:marker(p),parts:[],size:0};
      } else if (p.kind===3) {
        if (!patch || patch.id!==marker(p)) throw Error('Mismatched patch end');
        const slot=anchor(p); if (!slot) throw Error('Missing region anchor');
        const bytes=new Uint8Array(patch.size); let offset=0;
        for (const part of patch.parts) {bytes.set(part,offset);offset+=part.length;}
        const template=doc.createElement('template'); template.innerHTML=decoder.decode(bytes);
        slot.before(template.content); patch=null;
      } else if (p.kind===4) {
        const slot=anchor(p); if (!slot) throw Error('Missing final region anchor');
        if (p.status===3) {const error=doc.createElement('span');error.dataset.regionError='';error.textContent='Component failed';slot.before(error);}
        slot.remove();
      } else if (p.kind===5) {
        if (!shellOpen) throw Error('Duplicate shell end');
        doc.write('</body></html>'); doc.close(); shellOpen=false;
      } else if (p.kind===6) { throw Error(`Renderer stopped: ${p.status}`); }
    } catch(error) {failed=true;throw error;}
  }
  reset();
  return {reset,receive,get document(){return doc;},get failed(){return failed;}};
}

if (globalThis.document?.getElementById('region-preview')) {
  const log=document.getElementById('region-log'), stats=document.getElementById('region-stats');
  const packets=[];
  const view=createRegionView(document.getElementById('region-preview'),{onPacket:p=>{
    if(p.kind===7) {stats.textContent=`Queued ${p.items} records / ${p.bytes} bytes · active I/O ${p.io} · peak I/O ${p.peakIo} · blocked emissions ${p.blocked}`;return;}
    packets.push({...p,time:performance.now()});if(packets.length>200)packets.shift();
    const names={1:'HTML',2:'patch begin',3:'patch end',4:'region complete',5:'shell complete',6:'error'};
    log.textContent=packets.map(p=>`${p.time.toFixed(0)} ms  ${names[p.kind]}  region ${p.slot}${p.kind===1?'  '+new TextDecoder().decode(new Uint8Array(p.bytes)):''}`).join('\n');
  }});
  const app=await createTasks('/regions.wasm',{onResult:text=>view.receive(JSON.parse(text))});
  let slowTimer;
  function begin(mode=0) {
    clearInterval(slowTimer);view.reset();packets.length=0;log.textContent='';
    app.begin(mode);
    if(mode===4)slowTimer=setInterval(()=>{app.clock.run(()=>app.exports.pull(1));if(app.exports.status()===2)clearInterval(slowTimer);},100);
  }
  for(const button of document.querySelectorAll('[data-region-mode]'))button.onclick=()=>begin(Number(button.dataset.regionMode));
  document.getElementById('region-dispose').onclick=()=>{clearInterval(slowTimer);app.dispose();};
  addEventListener('pagehide',event=>{if(!event.persisted){clearInterval(slowTimer);app.dispose();}});
  globalThis.gooseRegions={app,view,packets,begin};begin();
}
