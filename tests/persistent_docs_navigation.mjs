import assert from 'node:assert/strict';
import {chromium,firefox} from 'playwright';
import {readFileSync,readdirSync,existsSync,writeFileSync,mkdirSync} from 'node:fs';
import path from 'node:path';import os from 'node:os';
const origin=process.env.GANDR_SITE_ORIGIN??'http://127.0.0.1:5575',checks=[];
function executable(name,type){if(existsSync(type.executablePath()))return type.executablePath();const cache=path.join(os.homedir(),'.cache/ms-playwright');for(const entry of readdirSync(cache).filter(x=>x.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-')).sort().reverse()){const file=path.join(cache,entry,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');if(existsSync(file))return file;}throw Error('Missing browser '+name);}

mkdirSync('build/docs-navigation-review',{recursive:true});
for(const[name,type]of[['chromium',chromium],['firefox',firefox]]){
const browser=await type.launch({headless:true,executablePath:executable(name,type)});
try{
 const page=await browser.newPage({viewport:{width:1280,height:700}}),errors=[];
 page.on('pageerror',e=>errors.push(String(e)));
 if(process.argv.includes('--preview-host'))await page.route('**/site-chrome.js',r=>r.fulfill({contentType:'text/javascript',body:readFileSync('packages/browser/site-chrome.js','utf8')}));
 await page.goto(origin+'/learn/routing');await page.waitForFunction(()=>history.state?.gandrDocs);
 await page.evaluate(()=>{window.sidebarIdentity=document.querySelector('.docs-sidebar');sidebarIdentity.scrollTop=200;window.sidebarPosition=sidebarIdentity.scrollTop;});
 await page.locator('.docs-content').evaluate(node=>{const link=document.createElement('a');link.href='/learn/concepts/reactivity';link.textContent='Test next article';node.prepend(link);});
 await page.getByRole('link',{name:'Test next article',exact:true}).click();
 await page.waitForFunction(()=>location.pathname==='/learn/concepts/reactivity'&&document.querySelector('h1')?.textContent.includes('Reactivity'));
 assert(await page.evaluate(()=>window.sidebarIdentity===document.querySelector('.docs-sidebar')),'sidebar node retained');
 await page.waitForFunction(()=>{
 const panel=document.querySelector('.docs-sidebar'),active=panel.querySelector('[aria-current="page"]');
 const bounds=panel.getBoundingClientRect(),item=active.getBoundingClientRect();
 return item.top>=bounds.top&&item.bottom<=bounds.bottom;
 });
 assert(await page.locator('#docs-outline a').count()>0);assert((await page.locator('.nav-source').getAttribute('href')).includes('/learn/concepts/reactivity'));
 await page.waitForFunction(()=>globalThis.gooseSolid?.accepted===true);
 const player=page.locator('.docs-example-player').first();await player.getByRole('button',{name:'Preview',exact:true}).click();assert(await player.locator('iframe').isVisible());
 checks.push({engine:name,check:'Retained sidebar, visible selected entry, native article, Source, outline and resumed Code/Preview'});
 await page.goBack();await page.waitForFunction(()=>location.pathname==='/learn/routing'&&document.querySelector('h1')?.textContent.includes('Files'));
 assert(await page.evaluate(()=>window.sidebarIdentity===document.querySelector('.docs-sidebar')));
 await page.goForward();await page.waitForFunction(()=>location.pathname==='/learn/concepts/reactivity'&&document.querySelector('h1')?.textContent.includes('Reactivity'));
 assert(await page.evaluate(()=>window.sidebarIdentity===document.querySelector('.docs-sidebar')));
 checks.push({engine:name,check:'Back/Forward retain sidebar and restore static/interactive articles'});
 assert.equal(await page.locator('.docs-section-tabs,.docs-tab').count(),0);
 assert.equal(await page.locator('.nav-links a[aria-current="true"]').textContent(),'Learn');
 await page.locator('.nav-links').getByRole('link',{name:'Reference',exact:true}).click();
 await page.waitForURL(origin+'/reference');
 assert(await page.evaluate(()=>window.sidebarIdentity===document.querySelector('.docs-sidebar')));
 assert(await page.locator('.docs-reference-links').isVisible());
 assert.equal(await page.locator('.nav-links a[aria-current="true"]').textContent(),'Reference');
 await page.locator('.nav-links').getByRole('link',{name:'Learn',exact:true}).click();
 await page.waitForURL(origin+'/learn');
 assert(await page.evaluate(()=>window.sidebarIdentity===document.querySelector('.docs-sidebar')));
 assert(await page.locator('.docs-learn-links').isVisible());
 assert.equal(await page.locator('.nav-links a[aria-current="true"]').textContent(),'Learn');
 checks.push({engine:name,check:'Navbar Learn/Reference links switch topic trees without sidebar tabs or losing its DOM identity'});
 const nojs=await browser.newContext({javaScriptEnabled:false,viewport:{width:390,height:844}}),plain=await nojs.newPage();
 await plain.goto(origin+'/learn');assert.equal(await plain.locator('.docs-section-tabs,.docs-tab').count(),0);
 await plain.locator('.nav-links').getByRole('link',{name:'Reference',exact:true}).click();
 assert.equal(new URL(plain.url()).pathname,'/reference');assert(await plain.locator('.docs-reference-links').isVisible());
 assert.equal(await plain.locator('.nav-links a[aria-current="true"]').textContent(),'Reference');
 assert(await plain.evaluate(()=>document.documentElement.scrollWidth<=innerWidth+1));await nojs.close();
 checks.push({engine:name,check:'Separate navbar documentation links work without JavaScript and fit a narrow screen'});
 assert.deepEqual(errors,[]);
}finally{await browser.close();}
}
writeFileSync('build/docs-navigation-review/'+(process.argv.includes('--preview-host')?'preview-checks.json':'checks.json'),JSON.stringify({checks,fullSuiteRun:false},null,2)+'\n');console.log(checks.length,'persistent docs navigation observations passed');
