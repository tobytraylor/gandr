// Focused publication checks for the bounded nested-child and streamed-Loading entries.
import assert from 'node:assert/strict';
import {chromium,firefox} from 'playwright';
import {readFileSync,writeFileSync} from 'node:fs';

const origin=process.env.GANDR_SITE_URL||'http://127.0.0.1:5575';
const manifest=JSON.parse(readFileSync('build/site-examples/manifest.json','utf8'));
const cases=[
  ['nested-children','examples/async/NestedChildren.gsx'],
  ['streaming-loading','examples/streaming/LoadingComponent.gsx'],
];
const observations=[];
for(const [name,engine] of [['chromium',chromium],['firefox',firefox]]){
  const browser=await engine.launch({headless:true});
  try{
    const page=await browser.newPage(); const errors=[];
    page.on('pageerror',error=>errors.push(error.message));
    for(const [slug,source] of cases){
      await page.goto(origin+'/learn/examples/'+slug);
      assert.equal((await page.locator('.example-code-panel pre code').first().textContent()),readFileSync(source,'utf8'));
      await page.getByRole('button',{name:'Preview',exact:true}).click();
      const frame=page.locator('iframe').first();
      await frame.waitFor({state:'attached'});
      const inner=await (await frame.elementHandle()).contentFrame();
      await inner.waitForFunction(()=>globalThis.gooseSolid?.accepted);
      const expected=slug==='nested-children'?'/nested-children':'/demos/loading-streaming';
      assert.equal(new URL(inner.url()).pathname,expected);
      if(slug==='nested-children'){
        await inner.getByRole('button',{name:'Toggle parent',exact:true}).click();
        await inner.locator('#solid-view p').getByText('18',{exact:true}).waitFor();
        assert.equal(await inner.locator('#solid-view p').count(),1);
      }else assert.deepEqual(await inner.locator('#solid-view p').allTextContents(),['14']);
      await page.getByRole('button',{name:'Code',exact:true}).click();
      assert(await page.locator('.example-code-panel').first().isVisible());
      observations.push(`${name}: ${slug} exact source and Code/Preview switching`);
    }
    assert.deepEqual(errors,[]);
  }finally{await browser.close();}
}
writeFileSync('build/async-core-batch/site-checks.json',JSON.stringify({observations,fullSuiteRun:false,benchmarksRun:false},null,2)+'\n');
console.log(`PASS async core site: ${observations.length} source/preview checks`);
