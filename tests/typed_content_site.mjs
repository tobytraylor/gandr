// Actual source-backed typed Markdown publication, with a static live preview.
import assert from 'node:assert/strict';
import {readFileSync,writeFileSync} from 'node:fs';
import {chromium,firefox} from 'playwright';
const origin=process.env.GANDR_SITE_URL||'http://127.0.0.1:5575',reports=[];
for(const [engine,type] of [['chromium',chromium],['firefox',firefox]]) {
  const browser=await type.launch({headless:true});
  try {
    const page=await browser.newPage(),errors=[];page.on('pageerror',e=>errors.push(e.message));
    await page.goto(origin+'/reference/markdown');
    await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);
    const player=page.locator('[data-example-player="ExampleTypedMetaSource"]');
    assert.equal(await player.count(),1);
    const files=player.getByRole('group',{name:'Project source files'});
    for(const file of ['typed-meta.md','TypedMeta.gsx']) {
      await files.getByRole('button',{name:file,exact:true}).click();
      assert.equal(await player.locator('.example-file-panel:visible pre code').textContent(),readFileSync('examples/content/'+file,'utf8'));
    }
    await player.getByRole('button',{name:'Preview',exact:true}).click();
    const frame=page.frameLocator('[data-example-player="ExampleTypedMetaSource"] iframe');
    await frame.locator('article[data-draft="true"]').waitFor();
    assert.equal(await frame.locator('h1').innerText(),'3: Typed frontmatter');
    assert.equal(await frame.getByText('Draft content',{exact:true}).isVisible(),true);
    assert.equal(await frame.locator('script').count(),0,'static metadata needs no client runtime');
    const delivered=await page.request.get(origin+'/demos/typed-content');
    assert.equal(delivered.status(),200);
    assert.deepEqual(await delivered.body(),readFileSync('build/public/typed-content.html'));
    assert.deepEqual(errors,[]);
    reports.push({engine,files:2,exactSource:true,typedMetadata:true,staticPreview:true,exactPublishedHtml:true});
  } finally {await browser.close();}
}
writeFileSync('build/typed-content/browser-checks.json',JSON.stringify({origin,reports,fullSuiteRun:false},null,2)+'\n');
console.log(JSON.stringify({reports}));
