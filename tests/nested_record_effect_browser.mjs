// Real browser effects, source and documentation publication for nested records.
import assert from 'node:assert/strict';
import {chromium, firefox} from 'playwright';
import {readFileSync, existsSync, readdirSync, writeFileSync} from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import {testPort} from './ports.mjs';
const origin=process.env.GANDR_SITE_ORIGIN||'http://127.0.0.1:5575';testPort(new URL(origin).port,5575);
function executable(name,type){if(existsSync(type.executablePath()))return type.executablePath();const cache=path.join(os.homedir(),'.cache/ms-playwright');for(const entry of readdirSync(cache).filter(x=>x.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-')).sort().reverse()){const file=path.join(cache,entry,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');if(existsSync(file))return file;}throw Error('Missing browser '+name);}
const source=readFileSync(new URL('../examples/reactivity/NestedRecordEffect.gsx',import.meta.url),'utf8');
const checks=[];
for(const [name,type] of [['chromium',chromium],['firefox',firefox]]){
 const browser=await type.launch({headless:true,executablePath:executable(name,type)});
 try{
  const page=await browser.newPage(),errors=[];page.on('pageerror',error=>errors.push(String(error)));page.setDefaultTimeout(15000);
  await page.addInitScript(()=>{window.effectLines=[];let pending='';const original=console.log;console.log=(...args)=>{pending+=args.join(' ');let newline;while((newline=pending.indexOf('\n'))>=0){const text=pending.slice(0,newline);pending=pending.slice(newline+1);window.effectLines.push({text,dom:document.querySelector('#solid-view p')?.textContent??''});}original(...args);};});
  assert.equal((await page.goto(origin+'/nested-record-effect')).status(),200);
  await page.waitForFunction(()=>globalThis.gooseSolid?.accepted===true);
  const lines=()=>page.evaluate(()=>effectLines.slice());
  assert.deepEqual((await lines()).map(x=>x.text),['whole=Denver active=false visits=0','visits=0']);
  for(const [button,expected,dom] of [
   ['Rename',['whole=Boulder active=false visits=0'],'Boulder, false, 0'],
   ['Repeat',[],'Boulder, false, 0'],
   ['Increment',['whole=Boulder active=false visits=1','visits=1'],'Boulder, false, 1'],
   ['Activate',['whole=Boulder active=true visits=1'],'Boulder, true, 1'],
  ]){
   const before=(await lines()).length;
   await page.getByRole('button',{name:button,exact:true}).click();
   await page.evaluate(()=>Promise.resolve());
   const fresh=(await lines()).slice(before);assert.deepEqual(fresh.map(x=>x.text),expected,button);
   assert(fresh.every(x=>x.dom===dom),button+' effects must observe committed DOM');
   assert.equal(await page.locator('#solid-view p').textContent(),dom);
  }
  assert.equal((await page.goto(origin+'/learn/examples/nested-record-effect')).status(),200);
  assert.equal(await page.locator('#example-code-panel pre code:visible').textContent(),source);
  assert.equal((await page.goto(origin+'/reference/effect')).status(),200);
  const player=page.locator('[data-example-player="ExampleNestedRecordEffectSource"]');assert.equal(await player.count(),1);assert.equal(await player.locator('pre code').textContent(),source);
  assert.deepEqual(errors,[]);checks.push({engine:name,actions:4,exactSource:true,postDomEffects:true});
 }finally{await browser.close();}
}
writeFileSync(new URL('../build/nested-record-effect/browser-report.json',import.meta.url),JSON.stringify({origin,checks},null,2)+'\n');
console.log('PASS nested record effects in Chromium/Firefox with exact Code and documentation');
