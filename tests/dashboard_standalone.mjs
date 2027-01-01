import assert from 'node:assert/strict';
import {spawn} from 'node:child_process';
export async function verifyDashboardStandalone(browser,root){
 const server=spawn(root+'build/apps/dashboard/dashboard',['5590'],{cwd:root,stdio:['ignore','pipe','pipe']});let log='';server.stdout.on('data',b=>log+=b);server.stderr.on('data',b=>log+=b);
 try{
  let ready=false;for(let i=0;i<300;i++){if(server.exitCode!==null)throw Error(log);try{const r=await fetch('http://127.0.0.1:5590/health');if(r.ok&&await r.text()==='ok'){ready=true;break;}}catch{}await new Promise(r=>setTimeout(r,10));}assert(ready,log);
  const page=await browser.newPage();const errors=[];page.on('pageerror',e=>errors.push(String(e)));
  try{
   const url='http://127.0.0.1:5590/apps/dashboard/';assert.equal((await page.goto(url)).status(),200);await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);assert.equal(await page.locator('article').count(),5);assert.equal(await page.evaluate(()=>gooseSolid.tasks.trace.length),0);
   const charts=page.getByRole('progressbar');
   assert.deepEqual(await charts.evaluateAll(nodes=>nodes.map(node=>[node.value,node.max])),[[82,100],[122,150],[162,220],[202,240]]);
   await page.getByRole('button',{name:'Next revenue input',exact:true}).click();await page.waitForFunction(()=>gooseSolid.exports.read(2)===86n);
   assert.deepEqual(await charts.evaluateAll(nodes=>nodes.map(node=>node.value)),[86,122,162,202]);
   await page.getByRole('button',{name:'Fail revenue',exact:true}).click();await page.getByRole('alert').waitFor();
   assert.deepEqual(await charts.evaluateAll(nodes=>nodes.map(node=>node.value)),[122,162,202]);
   await page.getByRole('button',{name:'Restore revenue',exact:true}).click();await page.getByRole('alert').waitFor({state:'detached'});
   assert.equal(await page.locator('article').count(),5);
   assert.deepEqual(await charts.evaluateAll(nodes=>nodes.map(node=>node.value)),[82,122,162,202]);
   await page.getByRole('searchbox',{name:'Metric name',exact:true}).fill('orders');await page.waitForFunction(()=>gooseSolid.exports.read(8)===30n);assert.deepEqual(errors,[]);
  }finally{await page.close();}
 }finally{if(server.exitCode===null){server.kill('SIGTERM');await new Promise(resolve=>server.once('exit',resolve));}}
 return 'standalone native app serves real SSR, RPC, failure and repair without the main site server';
}
