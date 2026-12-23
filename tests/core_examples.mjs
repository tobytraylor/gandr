// Focused execution/publication proof for the core examples; application logic is Goose.
import assert from 'node:assert/strict';
import {execFileSync} from 'node:child_process';
import {readFileSync,writeFileSync,mkdirSync,readdirSync,existsSync,copyFileSync} from 'node:fs';
import path from 'node:path';import os from 'node:os';
import {chromium,firefox} from 'playwright';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
import {appendFrameCapture, installFrameHost} from './frame_capture.mjs';
import {profilePlan,writeProfileEvidence} from './profile_evidence.mjs';
const root=path.resolve(import.meta.dirname,'..'),origin='http://127.0.0.1:5575';
const allSlugs=['effect-cleanup','conditional-memo','string-store','fragments','children-slots','conditional-classes','string-effects','custom-attributes','hidden-panel','string-callbacks','named-users','textarea','keyboard'];
const profileIndex=process.argv.indexOf('--profile');
const selectedProfile=profileIndex>=0 ? process.argv[profileIndex+1] : null;
if(profileIndex>=0 && (!selectedProfile || !allSlugs.includes(selectedProfile))) throw new Error(`Unknown --profile (expected one of: ${allSlugs.join(', ')})`);
const slugs=selectedProfile ? [selectedProfile] : allSlugs;
const captured=new Map(slugs.map(slug=>[slug,profilePlan(root,slug)]));
const reports=[],out=path.join(root,'build/core-examples-review');mkdirSync(out,{recursive:true});
const scenarios={'effect-cleanup':[0,1,0],'conditional-memo':[1,0,2,0,1],'string-store':[0,1],'fragments':[0,0],'children-slots':[1,0,1],'conditional-classes':[0,0],'string-effects':[0,0,1],'custom-attributes':[0,0],'hidden-panel':[0,1,0],'string-callbacks':[0,1,2],'named-users':[0,1,2],'textarea':[1],'keyboard':[1]};
const passed=new Map(slugs.map(slug=>[slug,new Set()]));
function native(plan,events){
 const suffix=events.join('-')||'initial';const image=path.join(out,plan.id+'-'+suffix+'.bin'),html=image+'.html';
 const stdout=execFileSync(path.join(root,plan.out,'fixture'),[image,html,...events.map(String)],{cwd:root,encoding:'utf8'});
 assert.equal(stdout,'','native model/SSR must not apply effects');
 return {bytes:readFileSync(image),html:readFileSync(html,'utf8')};
}
for(const slug of slugs){
 const {plan}=captured.get(slug),initial=native(plan,[]),memoryState={memory:null,memory64:false,reserve:null},mem=createMemoryAccess(memoryState);
 let removed=0,stdout="";const trace=[],writes=[],order=[],classWrites=[],classes=new Set(['base','disabled']);
 let wasmPath=path.join(root,plan.publicWasm);
 if(process.argv.includes('--native-only')){
  const client=path.join(root,plan.out,'client.goose'),testClient=path.join(root,plan.out,'test-client.goose');
  copyFileSync(client,testClient); appendFrameCapture(testClient);
  wasmPath=path.join(root,plan.out,'native-only-frame.wasm');
  execFileSync(path.join(root,'.tools/goose-to-wasm-v2026.6-10-linux-x64/bin/goosew'),[testClient,'--stdlib',path.join(root,'.tools/goose-to-wasm-v2026.6-10-linux-x64/stdlib-web'),'-O2','--wasm-max-pages','256','-o',wasmPath],{cwd:root,stdio:'pipe'});
 }
 const imports={goose:createGooseImports(mem,{writeStdout:b=>{stdout+=new TextDecoder().decode(b);let end;while((end=stdout.indexOf('\n'))>=0){const text=stdout.slice(0,end).trim();stdout=stdout.slice(end+1);if(text){trace.push(text);order.push({kind:'effect',text});}}},writeStderr:b=>{throw Error(new TextDecoder().decode(b));}}),env:{
 host_input_text(){return 0n;},host_text_property(){},
 host_text(id,...args){const text=mem.readSliceUtf8(args).text;writes.push(text);order.push({kind:'text',text});},host_class(id,...args){const name=mem.readSliceUtf8(args),enabled=Number(args[name.next])!==0;for(const token of name.text.split(/[\t\n\f\r ]+/).filter(Boolean)){classWrites.push({token,enabled});if(enabled)classes.add(token);else classes.delete(token);}},host_attribute(){},host_property(){},host_property_text(){},host_row_remove(){},host_row_place(){},host_branch_remove(){},host_branch_place(){},host_schedule_flush(){},host_remove(){removed++;order.push({kind:'remove'});}}};
 const frameHost=installFrameHost({env:imports.env,mem,frame:initial.bytes});
 const module=new WebAssembly.Module(readFileSync(wasmPath)),api=new WebAssembly.Instance(module,imports).exports;
 memoryState.memory=api.memory;memoryState.reserve=api['goose.reserve'];api._start();assert.equal(api.resume(),1);api.test_capture_state();
 const bytes=()=>{api.test_capture_state();return frameHost();};
 assert.deepEqual(bytes(),initial.bytes);assert.equal(writes.length,0,'completed image resumes without DOM writes');assert.equal(classWrites.length,0,'completed image resumes without class writes');
 passed.get(slug).add('completed-resumption');
 const history=[];
 for(const event of scenarios[slug]){history.push(event);const previous=bytes(),priorClasses=[...classes];api.event(event);if(slug==='conditional-classes'){assert.deepEqual(bytes(),previous);assert.deepEqual([...classes],priorClasses);}api.flush();assert.deepEqual(bytes(),native(plan,history).bytes,slug+' native/Wasm state');if(slug==='conditional-classes'){const html=native(plan,history).html,tokens=html.match(/class="([^"]*)"/)[1].trim().split(/\s+/).sort();assert.deepEqual([...classes].sort(),tokens);}}
 if(slug==='string-store'){assert.deepEqual(writes,['Ada Lovelace 🪿','Ada Lovelace 🪿','2']);}
 if(slug==='string-effects'){assert.deepEqual(trace,['topic=alpha','topic=beta','topic=alpha']);assert.deepEqual(order.map(x=>x.kind),['effect','text','effect','text','effect']);}
 if(slug==='effect-cleanup'){
  assert.equal(trace.filter(x=>x.startsWith('effect subscribe')).length,6);
  assert.deepEqual(trace.slice(0,2),['effect subscribe handle=1 value=0','effect subscribe handle=2 value=1']);
  assert.deepEqual(trace.slice(2,6),['effect unsubscribe handle=2','effect unsubscribe handle=1','effect subscribe handle=3 value=1','effect subscribe handle=4 value=2']);
  assert.deepEqual(trace.slice(6,10),['effect unsubscribe handle=4','effect unsubscribe handle=3','effect subscribe handle=5 value=2','effect subscribe handle=6 value=3']);
  assert.equal(order.filter(x=>x.kind==='text').length,2);
 }
 api.dispose();api.dispose();assert.equal(removed,1);
 if(slug==='effect-cleanup'){assert.deepEqual(trace.slice(-2),['effect unsubscribe handle=6','effect unsubscribe handle=5']);assert.equal(order.at(-1).kind,'remove');}
 passed.get(slug).add('native-wasm-parity');reports.push({profile:slug,check:'Native/Wasm state parity, no SSR effects and completed-image resumption',trace});
}
if(process.argv.includes('--native-only')){writeFileSync(path.join(out,'native-wasm-checks.json'),JSON.stringify({checks:reports},null,2)+'\n');console.log(reports.length,'core native/Wasm parity and lifecycle proofs passed');process.exit(0);}
function executable(name,type){if(existsSync(type.executablePath()))return type.executablePath();const cache=path.join(os.homedir(),'.cache/ms-playwright');for(const entry of readdirSync(cache).filter(x=>x.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-')).sort().reverse()){const file=path.join(cache,entry,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');if(existsSync(file))return file;}throw Error('Missing browser '+name);}
for(const[name,type]of[['chromium',chromium],['firefox',firefox]]){
 const browser=await type.launch({headless:true,executablePath:executable(name,type)});
 try{
  const page=await browser.newPage({viewport:{width:1280,height:900}}),errors=[];const trace=[];let stdout='';
  await page.addInitScript(()=>{
   window.__effectDOMTrace=[];let buffer='';const original=console.log;
   console.log=(...args)=>{buffer+=args.join(' ');let end;while((end=buffer.indexOf('\n'))>=0){const text=buffer.slice(0,end).trim();buffer=buffer.slice(end+1);if(text.startsWith('effect '))window.__effectDOMTrace.push({text,dom:document.querySelector('#solid-view p')?.textContent?.trim()??null});}original.apply(console,args);};
  });
  page.on('pageerror',e=>errors.push(String(e)));page.on('console',m=>{if(m.type()!=='log')return;stdout+=m.text();let end;while((end=stdout.indexOf('\n'))>=0){const line=stdout.slice(0,end).trim();stdout=stdout.slice(end+1);if(line.startsWith('effect ')||line.startsWith('topic='))trace.push(line);}});
  for(const slug of slugs){
   const {plan}=captured.get(slug);trace.length=0;stdout='';console.log('CHECK',name,slug);
   await page.goto(origin+'/'+slug);await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);
   assert.equal(await page.evaluate(()=>gooseSolid.metrics.textWrites.length),0);
   assert.deepEqual(Buffer.from(await page.locator('#solid-state').textContent(),'base64'),native(plan,[]).bytes);
   const delivered=await page.request.get(origin+'/'+slug+'.wasm');assert.equal(delivered.status(),200);assert.deepEqual(await delivered.body(),readFileSync(path.join(root,plan.publicWasm)));passed.get(slug).add('served-model-match');
   if(slug==='effect-cleanup'){
    assert.deepEqual((await page.evaluate(()=>window.__effectDOMTrace)).map(item=>item.dom),['0','0']);
    await page.getByRole('button',{name:'Increment',exact:true}).click();await page.waitForFunction(()=>document.querySelector('#solid-view p')?.textContent==='1');
    assert.deepEqual(trace,['effect subscribe handle=1 value=0','effect subscribe handle=2 value=1','effect unsubscribe handle=2','effect unsubscribe handle=1','effect subscribe handle=3 value=1','effect subscribe handle=4 value=2']);
    assert.deepEqual((await page.evaluate(()=>window.__effectDOMTrace.slice(2))).map(item=>item.dom),['1','1','1','1']);
    const beforeKeep=trace.length;await page.getByRole('button',{name:'Keep count',exact:true}).click();await page.evaluate(()=>new Promise(resolve=>queueMicrotask(resolve)));assert.equal(trace.length,beforeKeep);
    await page.getByRole('button',{name:'Increment',exact:true}).click();await page.waitForFunction(()=>document.querySelector('#solid-view p')?.textContent==='2');
    assert.deepEqual(trace.slice(beforeKeep),['effect unsubscribe handle=4','effect unsubscribe handle=3','effect subscribe handle=5 value=2','effect subscribe handle=6 value=3']);
    assert.deepEqual((await page.evaluate(()=>window.__effectDOMTrace.slice(6))).map(item=>item.dom),['2','2','2','2']);
    await page.getByRole('button',{name:'Dispose example',exact:true}).click();await page.waitForFunction(()=>!document.querySelector('#solid-view'));assert.deepEqual(trace.slice(-2),['effect unsubscribe handle=6','effect unsubscribe handle=5']);
   }else if(slug==='conditional-memo'){
    await page.getByRole('button',{name:'Change right',exact:true}).click();await page.waitForFunction(()=>gooseSolid.exports.read(2)===21n);assert.equal(await page.locator('#solid-view strong').textContent(),'10');
    await page.getByRole('button',{name:'Switch branch',exact:true}).click();await page.waitForFunction(()=>document.querySelector('#solid-view strong')?.textContent==='21');
    await page.getByRole('button',{name:'Change right',exact:true}).click();await page.waitForFunction(()=>document.querySelector('#solid-view strong')?.textContent==='22');
   }else if(slug==='string-store'){
    assert.deepEqual(await page.locator('#solid-view p').allTextContents(),['Ada π','Ada π','1']);
    await page.getByRole('button',{name:'Update profile',exact:true}).click();await page.waitForFunction(()=>document.querySelector('#solid-view p')?.textContent==='Ada Lovelace 🪿');
    assert.deepEqual(await page.locator('#solid-view p').allTextContents(),['Ada Lovelace 🪿','Ada Lovelace 🪿','2']);
    const count=await page.evaluate(()=>gooseSolid.metrics.textWrites.length);await page.getByRole('button',{name:'Keep profile',exact:true}).click();await page.evaluate(()=>new Promise(r=>queueMicrotask(r)));assert.equal(await page.evaluate(()=>gooseSolid.metrics.textWrites.length),count);
   }
   if(slug==='fragments'){
    assert.deepEqual(await page.locator('#solid-view > *').evaluateAll(nodes=>nodes.map(n=>n.tagName)),['P','P','P','P','BUTTON']);
    assert.deepEqual(await page.locator('#solid-view p').allTextContents(),['First sibling','Nested sibling','Another sibling','0']);
    await page.getByRole('button',{name:'Increment',exact:true}).click();await page.waitForFunction(()=>document.querySelector('#solid-view p:last-of-type')?.textContent==='1');
    assert.equal(await page.locator('#solid-view fragment').count(),0);
   }
   if(slug==='conditional-classes'){
    const button=page.getByRole('button',{name:'Toggle classes',exact:true});
    assert.deepEqual(await button.evaluate(n=>[...n.classList].sort()),['base','disabled']);
    assert.equal(await button.evaluate(n=>getComputedStyle(n).backgroundColor),'rgb(24, 34, 48)');
    assert.equal(await page.evaluate(()=>gooseSolid.metrics.classWrites.length),0);
    await button.evaluate(n=>n.classList.add('external-marker'));
    await button.click();await page.waitForFunction(()=>document.querySelector('#solid-view button')?.classList.contains('active'));
    assert.deepEqual(await button.evaluate(n=>[...n.classList].sort()),['active','base','external-marker','highlighted']);
    assert.equal(await button.evaluate(n=>getComputedStyle(n).backgroundColor),'rgb(35, 79, 57)');
    assert.equal(await page.evaluate(()=>gooseSolid.metrics.classWrites.length),3);
    await button.click();await page.waitForFunction(()=>document.querySelector('#solid-view button')?.classList.contains('disabled'));
    assert.deepEqual(await button.evaluate(n=>[...n.classList].sort()),['base','disabled','external-marker']);
   }
   if(slug==='string-effects'){
    await page.getByRole('button',{name:'Set beta',exact:true}).click();await page.waitForFunction(()=>document.querySelector('#solid-view p')?.textContent==='beta');
    const count=await page.evaluate(()=>gooseSolid.metrics.textWrites.length);await page.getByRole('button',{name:'Set beta',exact:true}).click();await page.evaluate(()=>new Promise(resolve=>queueMicrotask(resolve)));assert.equal(await page.evaluate(()=>gooseSolid.metrics.textWrites.length),count);
    await page.getByRole('button',{name:'Set alpha',exact:true}).click();await page.waitForFunction(()=>document.querySelector('#solid-view p')?.textContent==='alpha');assert.deepEqual(trace,['topic=alpha','topic=beta','topic=alpha']);
   }
   if(slug==='custom-attributes'){
    const control=page.getByRole('button',{name:'Toggle state',exact:true});assert.equal(await control.getAttribute('data-state'),'active');assert.equal(await control.getAttribute('aria-expanded'),'true');
    await control.click();assert.equal(await control.getAttribute('aria-pressed'),'false');assert.equal(await control.getAttribute('data-state'),'idle');assert.equal(await control.getAttribute('data-count'),'1');
    await control.click();assert.equal(await control.getAttribute('data-count'),'2');assert.equal(await control.getAttribute('aria-expanded'),'true');
   }
   if(slug==='hidden-panel'){
    const panel=page.locator('#solid-view [hidden]').first(),counter=page.getByText('Retained count: 0',{exact:true});
    await page.evaluate(()=>{globalThis.__retainedPanel=document.querySelector('#solid-view div');});
    await page.getByRole('button',{name:'Toggle panel',exact:true}).click();assert(await panel.count()>0);assert(!await counter.isVisible());
    await page.getByRole('button',{name:'Increment retained count',exact:true}).click();await page.getByRole('button',{name:'Toggle panel',exact:true}).click();assert.equal(await page.locator('#solid-view p').textContent(),'Retained count: 1');
    assert(await page.evaluate(()=>globalThis.__retainedPanel===document.querySelector('#solid-view div')),'hidden panel must retain its DOM identity');
   }
   if(slug==='string-callbacks'){
    const values=()=>page.locator('#solid-view p').allTextContents();
    assert.deepEqual(await values(),['one','two']);
    await page.getByRole('button',{name:'Literal message',exact:true}).click();await page.waitForFunction(()=>document.querySelectorAll('#solid-view p')[0]?.textContent==='hello');
    await page.getByRole('button',{name:'Update source',exact:true}).click();await page.getByRole('button',{name:'Live message',exact:true}).click();
    await page.waitForFunction(()=>document.querySelectorAll('#solid-view p')[1]?.textContent==='updated');assert.deepEqual(await values(),['hello','updated']);
   }
   if(slug==='named-users'){
    const rows=page.locator('#solid-view li');assert.equal(await rows.count(),2);
    assert.equal(await rows.nth(0).locator('strong').textContent(),'Ada π');
    assert.equal(await rows.nth(1).locator('strong').textContent(),'Grace & "Hopper"');
    await page.evaluate(()=>{globalThis.__namedRows=[...document.querySelectorAll('#solid-view li')];});
    await page.getByRole('button',{name:'Reverse',exact:true}).click();
    await page.waitForFunction(()=>document.querySelectorAll('#solid-view li')[0]?.textContent.includes('Grace'));
    assert(await page.evaluate(()=>globalThis.__namedRows[0]===document.querySelectorAll('#solid-view li')[1]));
    assert(await page.evaluate(()=>globalThis.__namedRows[1]===document.querySelectorAll('#solid-view li')[0]));
    await page.getByRole('button',{name:'Rename first',exact:true}).click();
    await page.waitForFunction(()=>document.querySelectorAll('#solid-view li')[0]?.textContent.includes('Ada Lovelace 🪿'));
    assert.equal(await rows.nth(0).locator('strong').textContent(),'Ada Lovelace 🪿');
   }
   if(slug==='keyboard'){
    const input=page.getByRole('textbox');
    await page.evaluate(()=>{globalThis.__keyboardInput=document.querySelector('#solid-view input');});
    await input.press('A');await page.waitForFunction(()=>document.querySelector('#solid-view p')?.textContent==='A');
    assert.equal(await input.inputValue(),'A','keydown preserves native typing');
    await input.press('Enter');await page.waitForFunction(()=>document.querySelector('#solid-view p')?.textContent==='Enter');
    await input.press('Escape');await page.waitForFunction(()=>document.querySelector('#solid-view p')?.textContent==='Escape');
    await page.getByRole('button',{name:'Reset',exact:true}).click();await page.waitForFunction(()=>document.querySelector('#solid-view p')?.textContent==='');
    assert(await page.evaluate(()=>__keyboardInput===document.querySelector('#solid-view input')));
   }
   if(slug==='textarea'){
    const area=page.locator('#solid-view textarea');
    assert.equal(await area.inputValue(),'First line\nSecond π <&>');
    await page.evaluate(()=>{globalThis.__textarea=document.querySelector('#solid-view textarea');});
    await area.fill('更新\n東京');
    await page.waitForFunction(()=>document.querySelector('#solid-view p')?.textContent==='更新\n東京');
    await page.getByRole('button',{name:'Reset text',exact:true}).click();
    await page.waitForFunction(()=>document.querySelector('#solid-view p')?.textContent==='Reset\n東京 & <>');
    assert.equal(await area.inputValue(),'Reset\n東京 & <>');
    assert(await page.evaluate(()=>globalThis.__textarea===document.querySelector('#solid-view textarea')),'controlled textarea must retain DOM identity');
    assert(await page.evaluate(()=>gooseSolid.metrics.textWrites.length>0),'reset must publish a host property write');
   }
   if(slug==='children-slots'){
    assert.equal(await page.locator('#solid-view section > section').count(),1);
    assert.deepEqual(await page.locator('#solid-view p').allTextContents(),['Parent: 0','Child: 10']);
    await page.getByRole('button',{name:'Increment child',exact:true}).click();await page.waitForFunction(()=>document.querySelector('#solid-view p:last-of-type')?.textContent==='Child: 11');
    await page.getByRole('button',{name:'Increment parent',exact:true}).click();await page.waitForFunction(()=>document.querySelector('#solid-view p')?.textContent==='Parent: 1');
    assert.deepEqual(await page.locator('#solid-view p').allTextContents(),['Parent: 1','Child: 11']);
   }
   passed.get(slug).add(name+'-core-controls');reports.push({engine:name,profile:slug,check:'Actual served module, SSR resumption and core interactions'});
   await page.goto(origin+'/learn/examples/'+slug);await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);
   assert.equal(await page.locator('#example-code-panel pre code').first().textContent(),readFileSync(path.join(root,plan.entry),'utf8'));
   if(slug==='effect-cleanup')assert(await page.locator('#example-code-panel .syntax-keyword').filter({hasText:/^cleanup$/}).count()>0);
   await page.getByRole('button',{name:'Preview',exact:true}).click();const frame=await(await page.locator('#example-preview-panel iframe').elementHandle()).contentFrame();await frame.waitForFunction(()=>globalThis.gooseSolid?.accepted);
   passed.get(slug).add('source-publication');reports.push({engine:name,profile:slug,check:'Exact canonical source and executing documentation preview'});
   if(slug==='children-slots'){
    for(const route of ['/learn/concepts/children','/reference/children']){
     await page.goto(origin+route);await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);
     const player=page.locator('[data-example-player="ExampleChildrenSource"]');assert.equal(await player.locator('pre code').textContent(),readFileSync(path.join(root,plan.entry),'utf8'));
     await player.getByRole('button',{name:'Preview',exact:true}).click();const live=await(await player.locator('iframe').elementHandle()).contentFrame();await live.waitForFunction(()=>globalThis.gooseSolid?.accepted);
     await live.getByRole('button',{name:'Increment child',exact:true}).click();await live.waitForFunction(()=>document.querySelector('#solid-view p:last-of-type')?.textContent==='Child: 11');
     await live.getByRole('button',{name:'Increment parent',exact:true}).click();await live.waitForFunction(()=>document.querySelector('#solid-view p')?.textContent==='Parent: 1');
     assert.deepEqual(await live.locator('#solid-view p').allTextContents(),['Parent: 1','Child: 11']);
    }
    await page.goto(origin+'/learn/examples/async-children-slots');
    assert.equal(await page.locator('#example-code-panel pre code').textContent(),readFileSync('examples/async/Children.gsx','utf8'));
    assert.equal(await page.getByRole('button',{name:'Preview',exact:true}).count(),0);
    reports.push({engine:name,profile:slug,check:'Learn/Reference players execute the canonical source; async runtime-only source is exact and has no fake preview'});
   }
  }
  assert.deepEqual(errors,[]);
 }finally{await browser.close();}
}
for(const slug of slugs){const {plan}=captured.get(slug);writeProfileEvidence(root,captured.get(slug),[...passed.get(slug)],[plan.out+'/fixture',plan.out+'/fixture.goose',plan.out+'/'+plan.namespace+'_page.goose',...(slug==='conditional-classes'?['build/public/conditional-classes.css']:[]),...(plan.supportNamespace?[plan.out+'/'+plan.supportNamespace+'.goose']:[])]);}
writeFileSync(path.join(out,'checks.json'),JSON.stringify({checks:reports,fullSuiteRun:false,benchmarksRun:false},null,2)+'\n');console.log(reports.length,'core example native/Wasm/browser observations passed');
