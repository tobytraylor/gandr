// Publication of the actual new sources and native streaming preview.
import assert from 'node:assert/strict';
import {readFileSync,writeFileSync} from 'node:fs';
import {chromium,firefox} from 'playwright';
const origin='http://127.0.0.1:5575';
const manifest=JSON.parse(readFileSync('build/site-examples/manifest.json','utf8'));
const cases=[
  ['async-capacity','examples/async/WideSignals.gsx'],
  ['async-record-args','examples/async_record_args/Component.gsx'],
  ['streaming-output','examples/streaming/Component.gsx'],
  ['nested-children','examples/async/NestedChildren.gsx'],
  ['streaming-loading','examples/streaming/LoadingComponent.gsx'],
];
const observations=[];
for(const [name,engine]of[['chromium',chromium],['firefox',firefox]]){
  const browser=await engine.launch({headless:true});
  try{
    const page=await browser.newPage();const errors=[];
    page.on('pageerror',error=>errors.push(error.message));
    for(const [slug,source]of cases){
      await page.goto(origin+'/learn/examples/'+slug);
      const entry=manifest.examples.find(e=>e.path==='/learn/examples/'+slug);assert(entry);
      if(entry.projectFiles?.length){
        await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);
        const files=page.getByRole('group',{name:'Project source files'});
        for(const [index,file]of entry.projectFiles.entries()){
          await files.getByRole('button',{name:file.path,exact:true}).click();
          assert.equal(await page.locator(`#example-file-panel-${index} pre code`).textContent(),readFileSync(entry.project+'/'+file.path,'utf8'));
        }
      }else{
        assert.equal(await page.locator('.example-code-panel pre code').first().textContent(),readFileSync(source,'utf8'));
      }
      observations.push(`${name}: ${slug} displays actual authored source`);
    }
    await page.goto(origin+'/learn/building/streaming');
    await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);
    const player=page.locator('[data-example-player="ExampleStreamingOutputSource"]');
    await player.getByRole('button',{name:'Preview',exact:true}).click();
    const frame=page.frameLocator('iframe[title="Compiler-generated streaming live preview"]');
    await frame.locator('#solid-state').waitFor({state:'attached'});
    assert.deepEqual(await frame.locator('#solid-view p').allTextContents(),['70','110','180']);
    await player.getByRole('button',{name:'Code',exact:true}).click();
    assert(await player.locator('.example-code-panel').isVisible());
    assert.deepEqual(errors,[]);
    observations.push(`${name}: Learn embeds real streaming preview and returns to Code`);
  }finally{await browser.close();}
}
writeFileSync('build/async-expansion-batch/site-checks.json',JSON.stringify({observations,fullSuiteRun:false,benchmarksRun:false},null,2)+'\n');
console.log(`PASS async expansion site: ${observations.length} source/preview checks`);
