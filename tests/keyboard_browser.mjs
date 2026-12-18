import assert from 'node:assert/strict';
import {createServer} from 'node:http';
import {readFileSync} from 'node:fs';
import {chromium, firefox} from 'playwright';

const root=process.cwd(), port=5590;
const wasm=readFileSync('build/keyboard-check/app.wasm');
const state=readFileSync('build/keyboard-check/initial.bin');
const bridge=readFileSync('packages/browser/solid-bridge.js');
const vendor=new Map(['runtime.js','memory.js','float.js','math.js'].map(n=>[n,readFileSync(`packages/browser/vendor/${n}`)]));
const html=`<!doctype html><main id="solid-view">${readFileSync('build/keyboard-check/initial.html','utf8')}</main><script id="solid-state" type="application/octet-stream" data-wasm="/keyboard.wasm">${state.toString('base64')}</script><script type="module" src="/solid-bridge.js"></script>`;
const server=createServer((req,res)=>{const path=new URL(req.url,'http://127.0.0.1').pathname;const assets={'/':['text/html; charset=utf-8',html],'/keyboard.wasm':['application/wasm',wasm],'/solid-bridge.js':['text/javascript',bridge]};if(path.startsWith('/vendor/'))assets[path]=['text/javascript',vendor.get(path.slice(8))];const item=assets[path];if(!item){res.writeHead(404);res.end();return;}res.writeHead(200,{'content-type':item[0]});res.end(item[1]);});
await new Promise(resolve=>server.listen(port,'127.0.0.1',resolve));
for(const [name,type] of [['chromium',chromium],['firefox',firefox]]){const browser=await type.launch({headless:true});try{const page=await browser.newPage();await page.goto(`http://127.0.0.1:${port}/`);await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);const input=page.getByRole('textbox');await input.focus();await input.press('Enter');await page.waitForFunction(()=>document.querySelector('#solid-view p')?.textContent==='Enter');await input.press('A');await page.waitForFunction(()=>document.querySelector('#solid-view p')?.textContent==='A');assert.equal(await input.inputValue(),'A','native keydown typing remains enabled');await page.evaluate(()=>document.querySelector('input').dispatchEvent(new KeyboardEvent('keydown',{key:'é',bubbles:true})));await page.waitForFunction(()=>document.querySelector('#solid-view p')?.textContent==='é');await page.getByRole('button',{name:'Reset',exact:true}).click();await page.waitForFunction(()=>document.querySelector('#solid-view p')?.textContent==='');}finally{await browser.close();}}
server.close();console.log('keyboard Chromium/Firefox checks passed');
