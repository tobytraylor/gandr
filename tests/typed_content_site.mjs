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
    assert(await player.locator('.example-code-panel').evaluate(panel=>{
      const explorer=panel.querySelector('.example-file-explorer'),code=panel.querySelector('pre');
      return getComputedStyle(panel).borderRadius==='10px'
        && getComputedStyle(explorer).backgroundColor!==getComputedStyle(panel).backgroundColor
        && getComputedStyle(code).borderRadius==='0px';
    }));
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
    assert.equal(await player.locator('.example-preview-panel > :not(.example-preview-host, .example-live-output)').count(),0);
    const delivered=await page.request.get(origin+'/demos/typed-content');
    assert.equal(delivered.status(),200);
    assert.deepEqual(await delivered.body(),readFileSync('build/public/typed-content.html'));
    assert.deepEqual(errors,[]);
    await page.goto(origin+'/learn/goose/features');
    const table=page.getByRole('table');
    await table.waitFor();
    assert.equal(await table.getByRole('columnheader').count(),2);
    assert.equal(await table.getByRole('row').count(),11);
    assert.equal(await table.getByRole('link',{name:'Data stacks',exact:true}).count(),1);
    const gooseMenu=page.locator('.docs-nav-group').filter({has:page.locator('summary').filter({hasText:/^Goose$/})});
    assert.equal(await gooseMenu.locator('a').first().getAttribute('href'),'/learn/why-goose');
    assert.equal(await gooseMenu.locator('a').nth(1).getAttribute('href'),'/learn/goose/features');
    await page.setViewportSize({width:390,height:800});
    await page.goto(origin+'/learn/goose');
    const lessons=page.locator('#continue-through-the-language + ol');
    await lessons.waitFor();
    assert.equal(await lessons.getByRole('listitem').count(),4);
    assert.match(await lessons.getByRole('listitem').first().textContent(),/Values and types introduces structs, byte strings, enums, and payload matching\./);
    const card=page.locator('.docs-cli-example').first();
    await card.waitFor();
    const code=card.locator('pre').first(),output=card.locator('.docs-cli-output');
    assert.equal(await card.locator('pre').count(),2);
    assert.equal((await output.locator('code').textContent()).trim(),'answer=42 count=1');
    assert(await card.evaluate(element=>{
      const source=element.querySelector('pre'),result=element.querySelector('.docs-cli-output');
      return source.getBoundingClientRect().bottom===result.getBoundingClientRect().top
        && getComputedStyle(element).backgroundColor!==getComputedStyle(result).backgroundColor
        && getComputedStyle(element).borderTopLeftRadius!=='0px';
    }));
    await page.goto(origin+'/learn/building/forms');
    const examples=page.locator('.docs-example-player .example-code-panel pre:visible');
    await examples.first().waitFor();
    for(const pane of await examples.all()){
      assert(await pane.evaluate(pre=>pre.scrollWidth<=pre.clientWidth),'example should fit the mobile reading column');
    }
    await page.goto(origin+'/learn/concepts/context');
    const introduction=page.locator('#context-single-provider');
    await introduction.waitFor();
    assert.match(await introduction.textContent(),/fn Greeting\(\) from\(locale: i64\)/);
    const ancestor=page.locator('[data-example-player="ExampleAncestorContextSource"]');
    assert.match(await ancestor.locator('pre code').first().textContent(),/return <>\n\s*<p>Label/);
    await page.goto(origin+'/source/page/learn/goose/features');
    const definition=page.locator('.source-definitions ul').first();
    assert.equal(await definition.evaluate(list=>getComputedStyle(list).listStyleType),'none');
    assert(await definition.getByRole('link').count()>0);
    const listing=page.locator('.source-listing').first();
    assert.equal(await listing.locator('code').textContent(), readFileSync('docs/learn/goose/features.md','utf8'));
    assert(await listing.evaluate(element=>{
      const code=element.querySelector('code'),gutter=element.querySelector('.source-line-numbers');
      const range=document.createRange(),selection=window.getSelection();
      range.selectNodeContents(element); selection.removeAllRanges(); selection.addRange(range);
      const selected=selection.toString().trim(); selection.removeAllRanges();
      return getComputedStyle(gutter).userSelect==='none'
        && gutter.getAttribute('aria-hidden')==='true'
        && gutter.dataset.lines.split('\n').length===code.textContent.trimEnd().split('\n').length
        && selected===code.textContent.trim();
    }));
    assert.deepEqual(errors,[]);
    reports.push({engine,files:2,exactSource:true,typedMetadata:true,staticPreview:true,exactPublishedHtml:true});
  } finally {await browser.close();}
}
writeFileSync('build/typed-content/browser-checks.json',JSON.stringify({origin,reports,fullSuiteRun:false},null,2)+'\n');
console.log(JSON.stringify({reports}));
