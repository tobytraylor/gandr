import assert from 'node:assert/strict';
import {existsSync, readFileSync, readdirSync} from 'node:fs';
import os from 'node:os';
import {join} from 'node:path';
import {chromium, firefox} from 'playwright';

const root = process.cwd();
const out = process.env.GANDR_STATIC_CHILDREN_OUT || join(root, 'build/static-loading-children');
const folder = join(out, 'component');
const wasm = readFileSync(join(folder, 'client.wasm'));
function executable(name, type) {
  if (existsSync(type.executablePath())) return type.executablePath();
  const cache = join(os.homedir(), '.cache/ms-playwright');
  for (const d of readdirSync(cache).filter(x => x.startsWith(name === 'chromium' ? 'chromium_headless_shell-' : 'firefox-')).sort().reverse()) {
    const f = join(cache, d, name === 'chromium' ? 'chrome-headless-shell-linux64/chrome-headless-shell' : 'firefox/firefox');
    if (existsSync(f)) return f;
  }
  throw Error(`missing ${name}`);
}
function htmlDocument() {
  const html = readFileSync(join(folder, 'initial.html'), 'utf8');
  const frame = readFileSync(join(folder, 'initial.bin')).toString('base64');
  return `<!doctype html><body><div id="solid-view">${html}</div><script type="module">
    import {createSolid} from '/packages/browser/solid-bridge.js'; globalThis.pending=[];
    try { const state=Uint8Array.from(atob('${frame}'),c=>c.charCodeAt(0));
      const wasm=await WebAssembly.compile(await (await fetch('/client.wasm')).arrayBuffer());
      globalThis.app=await createSolid(wasm,state,{fetch:(url,options)=>new Promise((resolve,reject)=>pending.push({url,options,resolve,reject}))});
      app.bind(); globalThis.ready=true;
    } catch(error) { globalThis.readyError=String(error.stack||error); }
  </script></body>`;
}
async function open(browser) {
  const page=await browser.newPage(); const errors=[];
  page.on('pageerror',e=>errors.push(String(e))); page.on('console',m=>{if(m.type()==='error')errors.push(m.text());});
  await page.route('**/*',async route=>{const u=new URL(route.request().url());
    if(u.pathname==='/')return route.fulfill({contentType:'text/html',body:htmlDocument()});
    if(u.pathname==='/client.wasm')return route.fulfill({contentType:'application/wasm',body:wasm});
    assert(u.pathname.startsWith('/packages/browser/'),u.pathname);
    return route.fulfill({contentType:'text/javascript',body:readFileSync(join(root,u.pathname.slice(1)))});
  });
  await page.goto('http://127.0.0.1:5589/'); await page.waitForFunction(()=>globalThis.ready||globalThis.readyError);
  assert.equal(await page.evaluate(()=>globalThis.readyError||''),''); assert.equal(await page.evaluate(()=>app.accepted),true);
  assert.equal(await page.evaluate(()=>pending.length),0); return {page,errors};
}
async function check(name,type) {
  const browser=await type.launch({headless:true,executablePath:executable(name,type)});
  try { const {page,errors}=await open(browser);
    await page.getByRole('button',{name:'Show details',exact:true}).click(); await page.waitForFunction(()=>pending.length===2);
    assert.match(await page.locator('.pending').textContent(),/static & safe/); assert.match(await page.locator('.pending').textContent(),/Please & hold/);
    assert.equal(await page.locator('.pending .forwarded').textContent(),'Please & hold…');
    assert.equal(await page.locator('.pending .forwarded').getAttribute('title'),'Please & hold…');
    assert.equal(await page.locator('.pending > p').textContent(),'inner','caller text must not capture the callee label');
    await page.evaluate(()=>{ pending[0].resolve(new Response('3')); pending[1].resolve(new Response('4')); }); await page.getByText('Ready result: 14',{exact:true}).waitFor();
    await page.getByRole('button',{name:'Show normal',exact:true}).click(); await page.waitForFunction(()=>pending.length===6);
    assert.equal(await page.locator('.default').count(),2); assert.equal(await page.locator('.pending').filter({hasText:'explicit & safe'}).count(),2);
    await page.evaluate(()=>pending.slice(2).forEach(item=>item.resolve(new Response('3')))); await page.waitForTimeout(30);
    assert.deepEqual(errors,[]); console.log(`PASS ${name} static Loading Children projection, explicit/default markup and completion`);
  } finally { await browser.close(); }
}
for (const [name,type] of [['chromium',chromium],['firefox',firefox]]) await check(name,type);
