// Serve exported files through a plain static host; no Gandr renderer runs here.
import assert from 'node:assert/strict';
import {createServer} from 'node:http';
import {readFileSync,readdirSync,existsSync,mkdirSync,writeFileSync} from 'node:fs';
import {createHash} from 'node:crypto';
import path from 'node:path';import os from 'node:os';
import {chromium,firefox} from 'playwright';
const root=path.resolve('build/ssg-lsp/ssg/mixed-static');const manifest=JSON.parse(readFileSync(path.join(root,'hosting.json')));
assert.deepEqual(manifest.routes.filter(r=>r.mode==='static').map(r=>r.path).sort(),['/about','/counter','/fixed']);
const files=new Map();function discover(folder){for(const entry of readdirSync(folder,{withFileTypes:true})){const file=path.join(folder,entry.name);if(entry.isDirectory())discover(file);else files.set('/'+path.relative(root,file).split(path.sep).join('/'),file);}}discover(root);
for(const route of manifest.routes.filter(r=>r.mode==='static'))assert.equal(createHash('sha256').update(readFileSync(path.join(root,route.file))).digest('hex'),route.sha256);
const requests=[];const mime={'.html':'text/html; charset=utf-8','.js':'text/javascript','.css':'text/css','.wasm':'application/wasm','.json':'application/json'};
const server=createServer((req,res)=>{const pathname=new URL(req.url,'http://127.0.0.1:5589').pathname;requests.push(pathname);const route=manifest.routes.find(r=>r.mode==='static'&&(r.path===pathname||r.path+'/'===pathname));const file=route?path.join(root,route.file):files.get(pathname);if(!file){res.writeHead(404);res.end('not found');return;}res.setHeader('Content-Type',mime[path.extname(file)]||'application/octet-stream');res.end(readFileSync(file));});
function executable(name,type){if(existsSync(type.executablePath()))return type.executablePath();const cache=path.join(os.homedir(),'.cache/ms-playwright');for(const entry of readdirSync(cache).filter(x=>x.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-')).sort().reverse()){const file=path.join(cache,entry,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');if(existsSync(file))return file;}throw Error('Missing browser '+name);}
await new Promise((resolve,reject)=>{server.once('error',reject);server.listen(5589,'127.0.0.1',resolve);});const checks=[];
try{
 for(const[name,type]of[['chromium',chromium],['firefox',firefox]]){
  const browser=await type.launch({headless:true,executablePath:executable(name,type)});
  try{
   const page=await browser.newPage();const errors=[];page.on('pageerror',error=>errors.push(String(error)));
   const response=await page.goto('http://127.0.0.1:5589/counter');assert.equal(response.status(),200);assert.equal(await page.locator('[data-count]').innerText(),'0');await page.getByRole('button',{name:'Increment',exact:true}).click();await page.waitForFunction(()=>document.querySelector('[data-count]')?.textContent==='1');
   checks.push({engine:name,check:'exported static HTML activates real page Wasm and increments',status:'passed'});
   await page.goto('http://127.0.0.1:5589/about');assert.equal(await page.locator('script[data-wasm], #solid-state').count(),0);assert.deepEqual(errors,[]);checks.push({engine:name,check:'noninteractive selected route needs no application Wasm',status:'passed'});
  }finally{await browser.close();}
 }
}finally{await new Promise(resolve=>server.close(resolve));}
assert(requests.some(p=>p.startsWith('/_pages/')&&p.endsWith('.wasm')));mkdirSync('build/ssg-lsp',{recursive:true});writeFileSync('build/ssg-lsp/static-browser.json',JSON.stringify({checks,requests,gandrBackendStarted:false,hostPort:5589,fullSuiteRun:false},null,2)+'\n');console.log(checks.length+' plain static-host browser checks passed');
