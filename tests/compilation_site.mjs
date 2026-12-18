// Source-backed compiler walkthrough publication; no precision timing claims.
import assert from 'node:assert/strict';
import {chromium, firefox} from 'playwright';
import {existsSync, readFileSync, readdirSync, mkdirSync, writeFileSync} from 'node:fs';
import {createHash} from 'node:crypto';
import path from 'node:path';
import os from 'node:os';
const origin=process.env.GANDR_SITE_URL||'http://127.0.0.1:5575';
const manifest=JSON.parse(readFileSync('build/site-examples/manifest.json','utf8'));
const reports=[];
function executable(name,type){
  if(existsSync(type.executablePath()))return type.executablePath();
  const root=path.join(os.homedir(),'.cache/ms-playwright');
  const folder=readdirSync(root).filter(x=>x.startsWith(name==='chromium'?'chromium_headless_shell-':'firefox-')).sort().reverse()[0];
  return path.join(root,folder,name==='chromium'?'chrome-headless-shell-linux64/chrome-headless-shell':'firefox/firefox');
}
const cases=[['/learn/building/compiler-output','/learn/examples/compiler-output'],['/learn/concepts/async-dispatch','/learn/examples/async-dispatch']];
for(const [engine,type]of[['chromium',chromium],['firefox',firefox]]){
  const browser=await type.launch({headless:true,executablePath:executable(engine,type)});
  try{
    for(const [guide,example]of cases){
      const entry=manifest.examples.find(x=>x.path===example);assert(entry?.projectFiles.length>1);
      const page=await browser.newPage({viewport:{width:1440,height:1000}}),errors=[];
      page.on('pageerror',error=>errors.push(error.message));
      const response=await page.goto(origin+guide);assert.equal(response.status(),200);
      await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);
      const sourceName=guide.includes('async-dispatch')?'ExampleAsyncDispatchSource':'ExampleCompilerOutputSource';
      const player=page.locator(`.docs-example-player[data-example-player="${sourceName}"]`);assert.equal(await player.count(),1);
      assert.equal(await player.locator('iframe').count(),0,'code-only walkthrough must not imply a different app is its preview');
      const buttons=player.getByRole('group',{name:'Project source files'});
      assert.equal(await buttons.getByRole('button').count(),entry.projectFiles.length);
      // Select the path-based list view explicitly; some projects now open
      // as trees when their files span multiple folders.
      await player.getByRole('button',{name:'List',exact:true}).click();
      for(const [index,file]of entry.projectFiles.entries()){
        await buttons.getByRole('button',{name:file.path,exact:true}).click();
        assert.equal(await player.locator('.example-file-panel:visible').count(),1);
        const actual=await player.locator(`#example-file-panel-${index} pre code`).textContent();
        const expected=readFileSync(path.join(entry.project,file.path),'utf8');
        assert.equal(actual,expected,`${engine}/${guide}/${file.path}`);
        assert.equal(createHash('sha256').update(actual).digest('hex'),file.sha256);
      }
      await player.getByRole('button',{name:'Tree',exact:true}).click();
      assert(await player.locator('.example-file-tree').isVisible());
      await page.setViewportSize({width:390,height:900});
      assert(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth+1),'file controls fit a phone');
      assert.deepEqual(errors,[]);
      reports.push({engine,guide,files:entry.projectFiles.length,exactSource:true,tree:true,narrowWidth:390});
      await page.close();
    }
  }finally{await browser.close();}
}
mkdirSync('build/classes-ui-batch',{recursive:true});
writeFileSync('build/classes-ui-batch/compilation-site.json',JSON.stringify({origin,reports,fullSuiteRun:false},null,2)+'\n');
console.log(JSON.stringify({checks:reports.length,reports}));
