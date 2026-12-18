import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import {existsSync,readdirSync,readFileSync,writeFileSync} from 'node:fs';
import {fileURLToPath} from 'node:url';
import os from 'node:os';
import path from 'node:path';
import {chromium,firefox} from 'playwright';
import {profilePlan,writeProfileEvidence} from './profile_evidence.mjs';

// Browser proof for the bounded server-action profile.  The native action
// builder owns the probe verdicts; this harness only accepts them when their
// declared artifacts exist and then exercises the real browser/HTTP path.
const root=fileURLToPath(new URL('../',import.meta.url));
const origin='http://127.0.0.1:'+JSON.parse(readFileSync(root+'config/ports.json')).development.reactor;
const runtimeOnly=process.argv.includes('--runtime-only');
const captured=profilePlan(root,'server-actions');
const plan=captured.plan;
const folder=path.join(root,plan.out);
const wasmPath=path.join(root,plan.publicWasm);
assert(existsSync(wasmPath),'the action builder must produce the browser Wasm artifact');
assert(existsSync(path.join(folder,'manifest.json')),'the action builder must produce its manifest');
const manifest=JSON.parse(readFileSync(path.join(folder,'manifest.json'),'utf8'));
assert(['server-actions-v1','actions-v1'].includes(manifest.profile));
const source=readFileSync(path.join(root,plan.entry),'utf8');
assert.match(source,/savePreferences\(name, plan, contact\)/);
assert.match(source,/isPending\(response\)/);

function executable(name,type){
  if(existsSync(type.executablePath()))return type.executablePath();
  const cache=path.join(os.homedir(),'.cache/ms-playwright');
  for(const d of readdirSync(cache).filter(x=>x.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-')).sort((a,b)=>b.localeCompare(a,undefined,{numeric:true}))){
    const f=path.join(cache,d,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');
    if(existsSync(f))return f;
  }
}
function hash(bytes){return createHash('sha256').update(bytes).digest('hex');}
function textOf(page){return page.locator('#solid-view,main').first().textContent();}
function actionState(body){return String(body).replace(/\s+/g,' ').trim();}
function revision(body){const m=body.match(/Revision:\s*(\d+)/);assert(m,'missing backend revision');return Number(m[1]);}
const responseField=manifest.fields.find(f=>f.name==='response').id;

// Execute the focused native/Wasm/source privacy verifier before assigning any
// receipt IDs. Its assertions are the source of those verdicts; this browser
// file does not infer them from merely present files.
const {verifyActions}=await import('./actions.mjs');
const proof=await verifyActions();
assert.equal(proof.cases,6);assert.deepEqual(proof.checks,['native-action-state','wasm-action-state']);
const checks=[...proof.checks,'explicit-dispatch-no-ssr','served-model-match'];
const observations=[];
const browserTasks=path.join(folder,plan.namespace+'_browser_tasks.goose');
assert(existsSync(browserTasks),'the action builder must emit a browser task module');
const generated=readFileSync(browserTasks,'utf8');
assert(!generated.includes('action_model_support'));
assert(!generated.includes('SERVER_ONLY_ACTION_BACKEND'));
checks.push('private-native-browser-separation');

for(const[name,type]of[['chromium',chromium],['firefox',firefox]]){
  const browser=await type.launch({headless:true,executablePath:executable(name,type)});
  try{
    const page=await browser.newPage({viewport:{width:1280,height:1000}});
    const errors=[],requests=[],pending=[];
    page.on('pageerror',e=>errors.push(String(e)));
    page.on('request',r=>{if(r.method()==='POST'&&r.url().includes('/_gsx/rpc/'))requests.push(r);});
    // Read the shared process-memory baseline before SSR. A post-SSR-only
    // baseline would miss an accidental native mutation during rendering.
    const stateBefore=actionState(await (await page.request.get(origin+'/server-actions/state')).text());
    const baselineMatch=stateBefore.match(/Revision:\s*(-?\d+)/);assert(baselineMatch,'state endpoint must expose a revision');
    const baseline=Number(baselineMatch[1]);
    assert.equal((await page.goto(origin+'/server-actions')).status(),200);
    await page.waitForFunction(()=>globalThis.gooseSolid?.accepted===true);
    assert.equal(requests.length,0,'SSR/resumption must not dispatch the mutation');
    assert.equal(await page.evaluate(()=>gooseSolid.metrics.propertyWrites.length),0);
    const initial=actionState(await textOf(page));
    assert.match(initial,/Ready/);
    const state0=actionState(await (await page.request.get(origin+'/server-actions/state')).text());
    assert.match(state0,new RegExp(`Revision\\s*:\\s*${baseline}`),'SSR/resumption must not mutate the native state');
    observations.push(`${name}: SSR/resumption and local edits do not invoke the server action`);

    await page.getByLabel('Name',{exact:true}).fill('Ada 🪿');
    await page.getByRole('combobox').selectOption('basic');
    await page.getByRole('radio',{name:'SMS',exact:true}).check();
    assert.equal(requests.length,0,'editing fields must not dispatch the mutation');
    const stateAfterEdits=actionState(await (await page.request.get(origin+'/server-actions/state')).text());
    assert.match(stateAfterEdits,new RegExp(`Revision\\s*:\\s*${baseline}`),'local edits must not mutate the backend');
    await page.route('**/_gsx/rpc/**',route=>pending.push(route));
    await page.getByRole('button',{name:'Save on server',exact:true}).click();
    for(let i=0;i<300&&pending.length<1;i++)await new Promise(r=>setTimeout(r,10));
    assert.equal(pending.length,1);
    assert.match(await pending[0].request().postData(),/^GSXA1\n/);
    // The documentation shell also contains fieldsets; scope this assertion
    // to the form's owned fieldset rather than relying on the first global
    // fieldset in the page.
    // The intercepted request and the signal flush are separate browser
    // turns; wait briefly for the owned-control binding to commit.
    await page.waitForFunction(()=>document.querySelector('form[data-gs-submit] > fieldset')?.disabled===true,{timeout:3000});
    assert(await page.getByRole('button',{name:'Save on server',exact:true}).isDisabled(),'pending action disables its owned controls');
    await page.waitForFunction(()=>/Saving/.test(document.querySelector('#solid-view,main').textContent),{timeout:3000});
    assert.match(actionState(await textOf(page)),/Saving/);
    const first=pending.shift(),response=await first.fetch();assert.equal(response.status(),200);await first.fulfill({response});
    await page.waitForFunction(()=>/Ready/.test(document.querySelector('#solid-view,main').textContent));
    assert.equal(await page.getByLabel('Name',{exact:true}).inputValue(),'Ada 🪿');assert.equal(await page.getByRole('combobox').inputValue(),'basic');assert(await page.getByRole('radio',{name:'SMS',exact:true}).isChecked());
    const state1=actionState(await (await page.request.get(origin+'/server-actions/state')).text());assert.match(state1,/Ada/);assert.equal(revision(state1),baseline+1);assert.equal(await page.evaluate(i=>gooseSolid.exports.read(i),responseField),BigInt(baseline+1));
    observations.push(`${name}: held submit dispatches one typed POST, shows pending state and commits the positive revision`);

    await page.getByRole('button',{name:'Save on server',exact:true}).click();
    for(let i=0;i<300&&pending.length<1;i++)await new Promise(r=>setTimeout(r,10));assert.equal(pending.length,1);
    const second=pending.shift(),secondResponse=await second.fetch();assert.equal(secondResponse.status(),200);await second.fulfill({response:secondResponse});
    await page.waitForFunction(()=>/Ready/.test(document.querySelector('#solid-view,main').textContent));
    const state2=actionState(await (await page.request.get(origin+'/server-actions/state')).text());assert.equal(revision(state2),baseline+2);assert.equal(await page.evaluate(i=>gooseSolid.exports.read(i),responseField),BigInt(baseline+2));
    observations.push(`${name}: repeated explicit submission increments the native process-memory revision`);

    await page.unroute('**/_gsx/rpc/**');
    await page.route('**/_gsx/rpc/**',route=>route.fulfill({status:500,body:'server function failed',headers:{'content-type':'text/plain'}}));
    const failureRequest=page.waitForRequest(r=>r.method()==='POST'&&r.url().includes('/_gsx/rpc/'));
    await page.getByRole('button',{name:'Save on server',exact:true}).click();
    await failureRequest;
    await page.waitForFunction(()=>gooseSolid.exports.error()!==0&&!document.querySelector('form[data-gs-submit] > fieldset')?.disabled&&/Ready/.test(document.querySelector('#solid-view,main').textContent));
    const stateFailed=actionState(await (await page.request.get(origin+'/server-actions/state')).text());assert.equal(revision(stateFailed),baseline+2);assert.equal(await page.evaluate(i=>gooseSolid.exports.read(i),responseField),BigInt(baseline+2));
    observations.push(`${name}: transport failure clears pending while retaining the last confirmed response and backend state`);
    await page.unroute('**/_gsx/rpc/**');
    const served=await page.request.get(origin+'/server-actions.wasm');assert.equal(served.status(),200);assert.equal(hash(await served.body()),hash(readFileSync(wasmPath)));
    assert.deepEqual(errors,[]);checks.push(`${name}-action-controls`);
    if(!runtimeOnly){
      await page.goto(origin+'/examples/server-actions');await page.waitForFunction(()=>globalThis.gooseSolid?.accepted===true);
      const files={
        'Component.gsx':readFileSync(root+'examples/actions/Component.gsx','utf8'),
        'Server.gsx':readFileSync(root+'examples/actions/Server.gsx','utf8'),
        'Backend.goose':readFileSync(root+'examples/actions/Backend.goose','utf8'),
        'Functions.gsx':readFileSync(root+'examples/actions/Functions.gsx','utf8'),
      };
      const tabs=page.getByRole('group',{name:'Project source files'});
      for(const [index,[file,expected]] of Object.entries(files).entries()){
        const tab=tabs.getByRole('button',{name:file,exact:true});assert.equal(await tab.count(),1);
        await tab.click();const panel=page.locator('#example-file-panel-'+index);await panel.waitFor({state:'visible'});
        assert.equal(await panel.locator('pre code').textContent(),expected);
      }
      // The source explorer's Preview tab must activate the already-published
      // iframe without navigating/refetching the explorer document itself.
      const explorerUrl=page.url();
      await page.getByRole('button',{name:'Preview',exact:true}).click();
      const explorerFrameNode=page.locator('#example-preview-panel iframe');
      await explorerFrameNode.waitFor({state:'visible'});
      await page.waitForFunction(()=>document.querySelector('#example-preview-panel iframe')?.contentWindow?.gooseSolid?.accepted===true);
      const explorerFrame=await (await explorerFrameNode.elementHandle()).contentFrame();
      assert(await explorerFrame.evaluate(()=>globalThis.gooseSolid?.accepted===true));
      assert.equal(page.url(),explorerUrl);
      observations.push(`${name}: explorer Preview activates the published action iframe without a top-level refetch`);

      await page.goto(origin+'/learn/building/server-actions');
      const learnPlayer=page.locator('.docs-example-player').first();
      assert.match(await page.locator('main').textContent(),/server action/);
      assert.equal(await learnPlayer.locator('pre code:visible').textContent(),files['Component.gsx']);
      await learnPlayer.getByRole('button',{name:'Preview',exact:true}).click();
      const learnFrameNode=learnPlayer.locator('iframe');
      await learnFrameNode.waitFor({state:'visible'});
      await page.waitForFunction(()=>document.querySelector('.docs-example-player iframe')?.contentWindow?.gooseSolid?.accepted===true);
      const learnFrame=await (await learnFrameNode.elementHandle()).contentFrame();
      assert(await learnFrame.evaluate(()=>globalThis.gooseSolid?.accepted===true));
      observations.push(`${name}: Learn Preview runs the exact published Component.gsx source`);
    }
  }finally{await browser.close();}
}
if(!runtimeOnly)writeProfileEvidence(root,captured,checks,[
  `${plan.out}/manifest.json`,`${plan.out}/action_model.goose`,`${plan.out}/action_model_tasks.goose`,
  `${plan.out}/action_model_owner.goose`,`${plan.out}/action_model_browser.goose`,
  `${plan.out}/action_model_browser_tasks.goose`,`${plan.out}/action_model_browser_owner.goose`,
  `${plan.out}/server-functions.json`,`${plan.out}/action_model_rpc.goose`,`${plan.out}/action_model_support.goose`,
  ...["conformance","conformance.wasm","native-output.txt","native-checks.json","ready.bin","wasm-checks.json"].map(f=>`${plan.out}/${f}`),plan.publicWasm,
]);
writeFileSync(root+'build/action-browser-checks.json',JSON.stringify({checks,observations,fullSuiteRun:false,benchmarksRun:false},null,2)+'\n');
console.log(checks.length,'server-action browser checks passed');
