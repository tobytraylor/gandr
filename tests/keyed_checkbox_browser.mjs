import assert from 'node:assert/strict';
import {chromium,firefox} from 'playwright';
import {mkdirSync,writeFileSync} from 'node:fs';

const origin=process.env.GANDR_SITE_URL||'http://127.0.0.1:5575'; const checks=[];
for(const [name,type] of [['chromium',chromium],['firefox',firefox]]){
  const browser=await type.launch({headless:true});
  try{
    const page=await browser.newPage(); await page.goto(`${origin}/demos/keyed-checkbox`);
    await page.waitForFunction(()=>globalThis.gooseSolid?.accepted===true);
    const boxes=page.locator('input[type=checkbox]'); assert.equal(await boxes.count(),2);
    await boxes.nth(0).check(); assert(await boxes.nth(0).isChecked());
    await boxes.nth(0).evaluate(node=>{globalThis.retainedCheckbox=node;});
    await page.getByRole('button',{name:'Reverse',exact:true}).click();
    assert(await boxes.nth(1).isChecked(),'reordering must retain the checked row by key');
    assert(await boxes.nth(1).evaluate(node=>node===globalThis.retainedCheckbox),'row DOM must also be retained');
    const stale=await boxes.nth(0).evaluate(node=>({id:Number(node.dataset.gsChange),generation:node.dataset.gsGeneration}));
    await page.getByRole('button',{name:'Remove first',exact:true}).click();
    assert.equal(await page.locator('input[type=checkbox]').count(),1);
    const staleResult=await page.evaluate(({id,generation})=>gooseSolid.exports.event_checked_scoped(id,BigInt(generation),0),stale);
    assert.equal(staleResult,0n,'a removed row generation must reject late checkbox events');
    assert(await page.locator('input[type=checkbox]').first().isChecked(),'remaining row keeps its keyed state');
    await page.getByRole('button',{name:'Restore rows',exact:true}).click();
    assert.equal(await boxes.count(),2);
    checks.push({engine:name,retainedByKey:true,removedRowEventGuarded:true});
  }finally{await browser.close();}
}
mkdirSync('build/away-dec16',{recursive:true}); writeFileSync('build/away-dec16/keyed-checkbox-browser.json',JSON.stringify({origin,checks},null,2)+'\n');
console.log('B271 keyed checkbox browser checks passed');
