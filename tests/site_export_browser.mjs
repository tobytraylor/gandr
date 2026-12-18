import { chromium } from 'playwright';
import { existsSync, readdirSync } from 'node:fs';
import { homedir } from 'node:os';
import { join } from 'node:path';
function executable() {
  const cache=join(homedir(),'.cache/ms-playwright');
  for (const d of readdirSync(cache).filter(x=>x.startsWith('chromium_headless_shell-')).sort().reverse()) {
    const f=join(cache,d,'chrome-headless-shell-linux64/chrome-headless-shell');if(existsSync(f))return f;
  }
  throw Error('Chromium headless shell not installed');
}
const browser=await chromium.launch({headless:true,executablePath:executable()});
const page=await browser.newPage();
await page.goto('http://127.0.0.1:5590/counter/index.html',{waitUntil:'domcontentloaded',timeout:10000});
if(await page.locator('[data-count]').innerText()!=='0')throw Error('static export initial value mismatch');
await page.getByRole('button',{name:'Increment'}).click();
await page.waitForFunction(()=>document.querySelector('[data-count]')?.innerText==='1');
console.log('filesystem-site static export browser proof passed');
await browser.close();
