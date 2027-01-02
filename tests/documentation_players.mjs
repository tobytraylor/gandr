import assert from 'node:assert/strict';
import {existsSync,readFileSync,readdirSync,writeFileSync,mkdirSync} from 'node:fs';
import {chromium,firefox} from 'playwright';import os from 'node:os';import path from 'node:path';
const origin='http://127.0.0.1:5575',checks=[];
const markdown = readFileSync('docs/learn/concepts/reactivity.md','utf8');
const walkthrough = markdown.split('ref":"ReactivityWalkthrough"')[1].split('<!-- /gandr:example -->')[0];
assert.deepEqual([...walkthrough.matchAll(/```gsx\n([\s\S]*?)```/g)].map(match=>match[1]),
  ['CounterSignalStep.gsx','Counter.gsx','CounterEffectStep.gsx'].map(file=>readFileSync('website/snippets/'+file,'utf8')));

function executable(name,type){if(existsSync(type.executablePath()))return type.executablePath();const cache=path.join(os.homedir(),'.cache/ms-playwright');for(const d of readdirSync(cache).filter(d=>d.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-')).sort((a,b)=>b.localeCompare(a,undefined,{numeric:true}))){const file=path.join(cache,d,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');if(existsSync(file))return file;}}
const record=(engine,check)=>{checks.push({engine,check});console.log('PASS',engine,check);};
for(const[name,type]of[['chromium',chromium],['firefox',firefox]]){
 const browser=await type.launch({headless:true,executablePath:executable(name,type)});
 try{
  const context=await browser.newContext({viewport:{width:1440,height:1000}});
  await context.addInitScript(()=>{globalThis.copied=[];globalThis.copyDenied=false;Object.defineProperty(navigator,'clipboard',{configurable:true,value:{writeText:async text=>{if(globalThis.copyDenied)throw Error('denied');copied.push(text);}}});});
  const page=await context.newPage(),errors=[],requests=[];page.on('pageerror',e=>errors.push(String(e)));page.on('request',r=>requests.push(r.url()));
  await page.goto(origin+'/learn/concepts/reactivity');
  const player=page.locator('[data-example-player="ExampleIntroCounterSource"]'),source=readFileSync('website/snippets/Counter.gsx','utf8');
  const visibleCode=player.locator('pre[data-code-revision]:visible code');
  assert.equal(await visibleCode.textContent(),readFileSync('website/snippets/CounterSignalStep.gsx','utf8'));
  await player.getByRole('button',{name:'Add a Memo',exact:true}).click();
  assert.equal(await visibleCode.textContent(),source);
  await player.getByRole('button',{name:'Add Effect',exact:true}).click();
  assert.equal(await visibleCode.textContent(),readFileSync('website/snippets/CounterEffectStep.gsx','utf8'));
  await player.getByRole('button',{name:'Add a Memo',exact:true}).click();
  assert.equal(await player.locator('.example-filename').count(),0);
  const counterFrame=player.locator('iframe[src="/demos/intro-counter"]');
  assert.equal(await counterFrame.getAttribute('src'),'/demos/intro-counter');assert.equal(await counterFrame.getAttribute('loading'),'lazy');
  const counterCopy=player.locator('.code-copy:visible');
  assert.equal(await counterCopy.getAttribute('aria-label'),'Copy code');assert.equal(await counterCopy.getAttribute('title'),'Copy code');assert.equal(await counterCopy.locator('svg').getAttribute('data-lucide'),'copy');assert.equal(await counterCopy.locator('svg').getAttribute('aria-hidden'),'true');assert.equal(await counterCopy.textContent(),'');
  await counterCopy.focus();await counterCopy.press('Enter');await page.waitForFunction(()=>copied.length===1);assert.equal(await page.evaluate(()=>copied[0]),source);assert.equal(await visibleCode.textContent(),source);assert.equal(await counterCopy.locator('svg').getAttribute('data-lucide'),'check');assert.equal(await counterCopy.getAttribute('aria-label'),'Copied');
  await player.getByRole('button',{name:'Preview',exact:true}).click();
  await page.waitForFunction(()=>document.querySelector('[data-example-player="ExampleIntroCounterSource"] iframe[src="/demos/intro-counter"]')?.contentWindow?.gooseSolid?.accepted);
  const counter=player.frameLocator('iframe[src="/demos/intro-counter"]');
  await counter.getByRole('button',{name:'+1',exact:true}).click();
  await counter.locator('strong').getByText('2',{exact:true}).waitFor();
  await counter.getByRole('button',{name:'Reset',exact:true}).click();
  await counter.locator('strong').getByText('0',{exact:true}).waitFor();
  await player.getByRole('button',{name:'Code',exact:true}).click();
  assert.equal(await visibleCode.textContent(),source);
  record(name,'Counter steps preserve exact code and keyboard copying, and the derived step runs in Preview');
  await page.setViewportSize({width:390,height:844});assert(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth+1));await page.setViewportSize({width:1440,height:1000});
  await page.goto(origin+'/learn/concepts/boundary-composition');await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);const players=page.locator('.docs-example-player');assert.equal(await players.count(),3);
  assert.deepEqual(await players.locator('iframe').evaluateAll(nodes=>nodes.map(n=>n.getAttribute('loading'))),['lazy','lazy','lazy']);
  await players.nth(0).getByRole('button',{name:'Preview',exact:true}).click();await page.waitForFunction(()=>document.querySelectorAll('.docs-example-player iframe')[0].getAttribute('loading')==='eager');assert.equal(await players.nth(1).locator('iframe').getAttribute('loading'),'lazy');
  await players.nth(1).getByRole('button',{name:'Preview',exact:true}).click();assert.equal(await players.nth(2).locator('iframe').getAttribute('loading'),'lazy');assert(await players.nth(0).locator('.example-preview-panel').isVisible());record(name,'multiple documentation players own independent tabs and lazy iframe activation');
  await page.waitForFunction(()=>[...document.querySelectorAll('.docs-example-player iframe[loading=eager]')].filter(frame=>frame.contentWindow?.gooseSolid?.accepted).length===2);
  await page.goto(origin+'/reference/effect');const block=page.locator('pre').filter({has:page.locator('#doc-effects')}),fragment=readFileSync('website/snippets/Effect.gsx','utf8');assert.equal(await block.locator('code').textContent(),fragment);assert.equal(await block.locator('xpath=ancestor::*[@data-example-player]').count(),0);
  const copy=block.locator('xpath=preceding-sibling::*[1]').locator('.code-copy');await copy.press('Enter');await page.waitForFunction(()=>copied.length===1);assert.equal(await page.evaluate(()=>copied[0]),fragment);await page.evaluate(()=>copyDenied=true);await copy.press('Enter');await page.waitForFunction(()=>document.querySelector('.code-copy')?.dataset.copyStatus==='error');assert.equal(await page.evaluate(()=>copied.length),1);assert.equal(await copy.locator('svg').getAttribute('data-lucide'),'circle-x');assert.equal(await copy.getAttribute('aria-label'),'Copy failed');assert.equal(await block.locator('code').textContent(),fragment);await page.waitForFunction(()=>document.querySelector('.code-copy')?.getAttribute('aria-label')==='Copy code');assert.equal(await copy.locator('svg').getAttribute('data-lucide'),'copy');record(name,'short documentation fragments stay code-only and denied copying reports failure without changing source');
  await page.evaluate(()=>{copyDenied=false;Object.defineProperty(navigator,'clipboard',{configurable:true,value:undefined});document.execCommand=command=>{if(command!=='copy')return false;copied.push(document.querySelector('.clipboard-transfer').value);return true;};});await copy.press('Enter');await page.waitForFunction(()=>copied.length===2);assert.equal(await page.evaluate(()=>copied[1]),fragment);assert.equal(await page.locator('.clipboard-transfer').count(),0);record(name,'unavailable Clipboard API uses an exact-text fallback and removes temporary controls');
  await page.goto(origin+'/examples/owned-text');const pane=page.locator('#example-code-panel');await pane.locator('.code-copy').press('Enter');await page.waitForFunction(()=>copied.length===1);assert.equal(await page.evaluate(()=>copied[0]),readFileSync('examples/text/OwnedText.gsx','utf8'));record(name,'example player copying preserves Unicode, literal markup and trailing newlines');
  await page.goto(origin+'/samples/todo');await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);const entry=JSON.parse(readFileSync('build/site-examples/manifest.json')).examples.find(e=>e.path==='/samples/todo'),tabs=page.getByRole('group',{name:'Project source files'});
  for(const file of ['App.gsx','style.css']){const index=entry.projectFiles.findIndex(f=>f.path===file);assert(index>=0);await tabs.getByRole('button',{name:file,exact:true}).click();await page.locator('#example-file-panel-'+index+' .code-copy').press('Enter');await page.waitForFunction(n=>copied.length===n,file==='App.gsx'?1:2);assert.equal(await page.evaluate(()=>copied.at(-1)),readFileSync(entry.project+'/'+file,'utf8'));}
  record(name,'sample source tabs copy the selected application/CSS file rather than another hidden pane');assert.deepEqual(errors,[]);
 }finally{await browser.close();}
}
mkdirSync('build/documentation-players',{recursive:true});writeFileSync('build/documentation-players/checks.json',JSON.stringify({checks,count:checks.length,clipboard:'host capabilities substituted; system clipboard untouched',fullSuiteRun:false},null,2)+'\n');console.log(checks.length,'documentation player/copy checks passed');
