import assert from 'node:assert/strict';
import {readFileSync,mkdirSync} from 'node:fs';
import path from 'node:path';

export async function checkExampleExplorer(browser,name,check,root,origin,catalog,onlyPaths) {
  const context=await browser.newContext({viewport:{width:1440,height:1000}});
  const page=await context.newPage(),errors=[];
  let currentExample='';
  page.on('pageerror',error=>errors.push(error.message));
  try {
    for(const entry of catalog.examples.filter(item=>!onlyPaths||onlyPaths.includes(item.path))) {
      currentExample=entry.path;
      const requests=[];const track=request=>requests.push(request.url());page.on('request',track);
      await page.goto(origin+entry.path);
      assert.equal(await page.title(),`${entry.title} / ${entry.section==='samples'?'Samples':'Examples'} / Gandr`);
      assert.equal(await page.locator('h1').textContent(),entry.title);
      const primaryPanel=entry.project ? `#example-file-panel-${entry.projectFiles.findIndex(file=>`${entry.project}/${file.path}`===entry.source)}` : '#example-code-panel';
      assert.equal(await page.locator(primaryPanel+' > pre > code').textContent(),readFileSync(path.join(root,entry.source),'utf8'));
      if(entry.outputId) {
        assert.equal(entry.preview,'');
        assert.equal(await page.locator('.example-output h2').textContent(),'Output');
        assert.equal(await page.locator('.example-output pre code').textContent(),entry.output);
      } else {
        assert.equal(await page.locator('.example-output').count(),0);
      }
      if(entry.source.endsWith('.md')) {
        assert(await page.locator('#example-code-panel .syntax-heading').count()>0);
      } else if(/\.(goose|gsx)$/.test(entry.source)) {
        assert(await page.locator('#example-code-panel .syntax-keyword').count()>0);
      } else if(entry.source.endsWith('.py')) {
        assert.equal(await page.locator(primaryPanel+' > pre > code').getAttribute('class'),'language-python');
      }
      if(entry.verificationStatus==='verified' && entry.verificationReceipt) {
        assert(['declared-source-inputs','primary-source-and-listed-artifacts'].includes(entry.verificationCoverage));
        assert((await page.locator('.example-verification').allTextContents()).some(text=>text.includes('Evidence scope: '+entry.verificationCoverage)));
      }
      const sectionEntries=catalog.examples.filter(other=>(other.section||'examples')===(entry.section||'examples'));
      const tree=entry.section==='samples'?'.example-tree':'.docs-example-links';
      assert.equal(await page.locator(tree+(entry.section==='samples'?' > li':' details')).count(),new Set(sectionEntries.map(other=>other.group)).size);
      assert.equal(await page.locator(tree+(entry.section==='samples'?' a':' li a')).count(),sectionEntries.length);
      assert.equal(await page.locator(tree+' a[aria-current="page"]').getAttribute('href'),entry.path);
      assert(await page.locator('#example-code-panel').isVisible());
      if(entry.project) {
        await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);
        const tabs=page.getByRole('group',{name:'Project source files'});
        assert.equal(await tabs.getByRole('button').count(),entry.projectFiles.length);
        assert.equal(await page.locator('.example-file-explorer').count(),1);
        assert(await page.locator(primaryPanel).isVisible());
        for(const [index,file] of entry.projectFiles.entries()) {
          await tabs.getByRole('button',{name:file.path,exact:true}).click();
          assert.equal(await tabs.locator('[aria-pressed="true"]').count(),1);
          assert.equal(await tabs.getByRole('button',{name:file.path,exact:true}).getAttribute('aria-pressed'),'true');
          assert.equal(await page.locator('.example-file-panel:visible').count(),1);
          assert.equal(await page.locator(`#example-file-panel-${index} > pre > code`).textContent(),readFileSync(path.join(root,entry.project,file.path),'utf8'));
        }
        for(const width of [320,390,768,1440]) {
          await page.setViewportSize({width,height:1000});
          assert(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth+1),`${name} project file tabs width ${width}`);
        }
        await tabs.getByRole('button',{name:entry.projectFiles[0].path,exact:true}).focus();
        await page.keyboard.press('Enter');
        assert(await page.locator('#example-file-panel-0').isVisible());
        await tabs.getByRole('button',{name:entry.projectFiles.at(-1).path,exact:true}).focus();
        await page.keyboard.press('Space');
        assert(await page.locator(`#example-file-panel-${entry.projectFiles.length-1}`).isVisible());
        check('project source filename tabs show exact files with keyboard access and mobile layouts',name);
      }
      if(!entry.preview) {
        assert.equal(await page.locator('iframe').count(),0);
        assert.equal(await page.locator('#example-preview').count(),0);
        if(!entry.project) assert(!requests.some(url=>url.endsWith('.wasm')));
      } else {
        await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);
        assert.equal(await page.locator('#example-code').getAttribute('aria-pressed'),'true');
        assert.notEqual(await page.locator('#example-preview-panel iframe').evaluate(node=>node.contentDocument?.URL),origin+entry.preview,'hidden lazy previews should not start the demo');
        await page.locator('#example-preview').click();
        assert.equal(await page.locator('#example-preview').getAttribute('aria-pressed'),'true');
        assert(!(await page.locator('#example-code-panel').isVisible()));
        assert.equal(await page.locator('#example-preview-panel > .example-preview-context').count(),1);
        assert.equal(await page.locator('#example-preview-panel > .example-preview-host-label').count(),1);
        assert.equal(await page.locator('#example-preview-panel > .example-preview-host > iframe').count(),1);
        assert.equal(await page.locator('#example-preview-panel > .example-preview-host').evaluate(node=>node.childElementCount),1);
        const iframe=page.locator('#example-preview-panel iframe');
        await iframe.scrollIntoViewIfNeeded();
        assert.equal(await iframe.getAttribute('loading'),'eager');
        // Firefox's cached Frame URL/lifecycle can remain blank despite a
        // loaded document. Check both the DOM owner and execution context.
        await page.waitForFunction(url=>{const doc=document.querySelector('#example-preview-panel iframe')?.contentDocument;return doc?.URL===url && doc.readyState!=='loading';},origin+entry.preview);
        // The output demo has a nested iframe that inherits its document URL;
        // URL-based frame selection can therefore choose the wrong child.
        const frame=await (await iframe.elementHandle()).contentFrame();
        assert(frame,`${name} ${entry.path}: preview execution context is attached`);
        await frame.waitForFunction(url=>document.URL===url && document.readyState!=='loading',origin+entry.preview);
        if(entry.preview==='/learn/routing') {
          assert.equal(await frame.locator('h1').textContent(),'Files become pages.');
          assert.equal(await frame.locator('#solid-state').count(),0);
          assert.equal(await frame.locator('.markdown-body pre').count()>0,true);
        } else if(entry.preview.startsWith('/solid')) {
          await frame.waitForFunction(()=>globalThis.gooseSolid?.accepted);
          if(entry.preview==='/solid') {
            await frame.getByRole('button',{name:'Increment',exact:true}).first().click();
            assert.equal(await frame.locator('section:has(> h2) strong').first().textContent(),'3');
          } else if(entry.preview.endsWith('/shipping')) {
            await frame.getByRole('button',{name:'More',exact:true}).click();assert.match(await frame.locator('#solid-view').textContent(),/Quantity: 2/);
          } else if(entry.preview.endsWith('/cart')) {
            await frame.getByRole('button',{name:'Toggle discount',exact:true}).click();assert.match(await frame.locator('#solid-view').textContent(),/Discount applied/);
          } else if(entry.preview.endsWith('/props')) {
            await frame.getByRole('button',{name:'Add item',exact:true}).click();assert.match(await frame.locator('#solid-view').textContent(),/Line total: \$24/);
          } else if(entry.preview.endsWith('/keyed')) {
            await frame.getByRole('button',{name:'Local clicks: 0',exact:true}).first().click();
            await frame.getByRole('button',{name:'Reverse',exact:true}).click();
            assert.match(await frame.locator('li[title]').last().textContent(),/Local clicks: 1/);
          } else if(entry.preview.endsWith('/flush')) {
            await frame.getByRole('button',{name:'Nested flush',exact:true}).click();
            assert.deepEqual(await frame.locator('#solid-view [data-gs-text]').allTextContents(),['3','0','3','3','2']);
          } else if(entry.preview.endsWith('/checkbox')) {
            const checkbox=frame.getByRole('checkbox',{name:'Accept terms'});
            assert.equal(await checkbox.isChecked(),false);
            await checkbox.check();
            await frame.waitForFunction(()=>document.querySelector('#solid-view p').textContent==='true');
            await frame.getByRole('button',{name:'Reject',exact:true}).click();
            assert.equal(await checkbox.isChecked(),false);
          } else if(entry.preview.endsWith('/bool-callbacks')) {
            const boxes=frame.getByRole('checkbox');
            assert.equal(await boxes.count(),2);
            await boxes.nth(0).check();
            await frame.waitForFunction(()=>Array.from(document.querySelectorAll('#solid-view p [data-gs-text]'),node=>node.textContent).join(',')==='true,false');
            assert.equal(await boxes.nth(1).isChecked(),false);
            await boxes.nth(1).check();
            await frame.waitForFunction(()=>Array.from(document.querySelectorAll('#solid-view p [data-gs-text]'),node=>node.textContent).join(',')==='true,true');
            await boxes.nth(0).uncheck();
            await frame.waitForFunction(()=>Array.from(document.querySelectorAll('#solid-view p [data-gs-text]'),node=>node.textContent).join(',')==='false,true');
          } else if(entry.preview.endsWith('/callbacks')) {
            assert.equal(await frame.locator('#solid-view p').textContent(),'0');
            await frame.getByRole('button',{name:'Birthday',exact:true}).click();
            assert.equal(await frame.locator('#solid-view p').textContent(),'7');
            await frame.getByRole('button',{name:'Birthday',exact:true}).click();
            assert.equal(await frame.locator('#solid-view p').textContent(),'14');
          } else if(entry.preview.endsWith('/stores')) {
            assert.equal(await frame.locator('#solid-view p').first().textContent(),'20');
            await frame.getByRole('button',{name:'Update profile',exact:true}).click();
            assert.equal(await frame.locator('#solid-view p').first().textContent(),'21');
            await frame.getByRole('button',{name:'Update profile',exact:true}).click();
            assert.equal(await frame.locator('#solid-view p').first().textContent(),'22');
          }
        } else if(entry.preview==='/apps/todo/') {
          await frame.waitForFunction(()=>globalThis.gandrTodo);
          await frame.locator('#new-title').fill('From the example explorer');
          await frame.getByRole('button',{name:'Add',exact:true}).click();
          assert.equal(await frame.locator('li input').inputValue(),'From the example explorer');
          await frame.getByRole('button',{name:'Delete',exact:true}).click();
          assert.equal(await frame.locator('li').count(),0);
        } else if(entry.preview==='/refresh-async') {
          await frame.waitForFunction(()=>globalThis.gooseSolid?.accepted);
          assert.match(await frame.locator('#solid-view').innerText(),/Pair: 7/);
          assert.match(await frame.locator('#solid-view').innerText(),/Defaults: 9/);
          assert.equal(await frame.evaluate(()=>gooseSolid.tasks.trace.length),0);
          assert.equal(await frame.evaluate(()=>gooseSolid.metrics.textWrites.length),0);
          await frame.getByRole('button',{name:'Retry pair',exact:true}).click();
          await frame.waitForFunction(()=>gooseSolid.tasks.trace.length===2&&gooseSolid.tasks.pending()===0&&gooseSolid.exports.status()===2);
          assert.equal(await frame.evaluate(()=>gooseSolid.metrics.textWrites.length),0);
          await frame.getByRole('button',{name:'Retry defaults',exact:true}).click();
          await frame.waitForFunction(()=>gooseSolid.tasks.trace.length===3&&gooseSolid.tasks.pending()===0&&gooseSolid.exports.status()===2);
          assert.equal(await frame.evaluate(()=>gooseSolid.metrics.textWrites.length),0);
          await frame.getByRole('button',{name:'Next input',exact:true}).click();
          await frame.waitForFunction(()=>document.querySelector('#solid-view').textContent.includes('Pair: 9'));
          assert.match(await frame.locator('#solid-view').innerText(),/Defaults: 9/);
          assert.equal(await frame.evaluate(()=>gooseSolid.tasks.trace.length),5);
          assert.equal(await frame.getByRole('link',{name:'GSX SOURCE',exact:true}).count(),0,'preview source chrome is represented by the Code tab');
        } else if(entry.preview==='/static-components') {
          await frame.waitForFunction(()=>globalThis.gooseSolid?.accepted);
          assert.match(await frame.locator('#solid-view').innerText(),/Child: 14/);
          assert.match(await frame.locator('#solid-view').innerText(),/Independent: 70/);
          await frame.getByRole('button',{name:'Next input',exact:true}).click();
          await frame.waitForFunction(()=>document.querySelector('#solid-view').textContent.includes('Child: 18'));
          assert.match(await frame.locator('#solid-view').innerText(),/Independent: 70/);
        } else if(entry.preview==='/conditional-children') {
          await frame.waitForFunction(()=>globalThis.gooseSolid?.accepted);
          assert.equal(await frame.locator('#solid-view > main > section').nth(0).locator('article').count(),0);
          await frame.getByRole('button',{name:'Show conditional child',exact:true}).click();
          await frame.locator('#solid-view > main > section').nth(0).locator('article').waitFor();
          await frame.locator('#solid-view > main > section').nth(0).getByRole('button',{name:'Update this panel',exact:true}).click();
          await frame.waitForFunction(()=>gooseSolid.exports.read(2)===1n);
          await frame.getByRole('button',{name:'Hide conditional child',exact:true}).click();
          await frame.waitForFunction(()=>document.querySelectorAll('#solid-view > main > section:first-of-type article').length===0);
          await frame.getByRole('button',{name:'Show conditional child',exact:true}).click();
          await frame.locator('#solid-view > main > section').nth(0).locator('article').waitFor();assert.equal(await frame.evaluate(()=>gooseSolid.exports.read(2)),0n);
        } else if(entry.preview==='/loading-boundaries') {
          await frame.waitForFunction(()=>globalThis.gooseSolid?.accepted);
          const details=frame.locator('#solid-view > main > section').nth(0);
          await frame.getByRole('button',{name:'Open details',exact:true}).click();
          await details.locator('article').waitFor();
          await details.getByRole('button',{name:'Update this panel',exact:true}).click();
          await frame.waitForFunction(()=>gooseSolid.exports.read(3)===1n&&gooseSolid.exports.read(4)===18n);
          await frame.getByRole('button',{name:'Close details',exact:true}).click();
          await frame.waitForFunction(()=>document.querySelectorAll('#solid-view > main > section:first-of-type article').length===0);
        } else if(entry.preview==='/independent-children') {
          await frame.waitForFunction(()=>globalThis.gooseSolid?.accepted);
          assert.equal(await frame.locator('#solid-view section').count(),2);
          await frame.getByRole('button',{name:'Update this panel',exact:true}).first().click();
          await frame.waitForFunction(()=>gooseSolid.exports.read(1)===4n && gooseSolid.exports.status()===2);
          assert.equal(await frame.evaluate(()=>gooseSolid.exports.read(3)),3n);
          await frame.getByRole('button',{name:'Update both together',exact:true}).click();
          await frame.waitForFunction(()=>gooseSolid.exports.read(0)===11n && gooseSolid.exports.status()===2);
        } else if(entry.preview==='/async-records') {
          await frame.waitForFunction(()=>globalThis.gooseSolid?.accepted);
          assert.equal(await frame.locator('section > p:nth-of-type(3) > span').textContent(),'Renée <&> 🦆');
          await frame.getByRole('button',{name:'Next user',exact:true}).click();
          await frame.waitForFunction(()=>document.querySelector('section > p:nth-of-type(1) > span').textContent==='18');
          assert.equal(await frame.locator('section > p:nth-of-type(3) > span').textContent(),'東京 "Goose"');
          assert.equal(await frame.locator('section > p:nth-of-type(4) > span').textContent(),'true');
        } else if(entry.preview==='/server-functions') {
          await frame.waitForFunction(()=>globalThis.gooseSolid?.accepted);
          assert.equal(await frame.locator('section > p:nth-of-type(6) > span').textContent(),'17350750');
          await frame.getByRole('button',{name:'Next input',exact:true}).click();
          await frame.waitForFunction(()=>document.querySelector('section > p:nth-of-type(2) > strong').textContent==='18');
          assert.equal(await frame.locator('section > p:nth-of-type(6) > span').textContent(),'17350756');
          assert.equal(await frame.locator('section > p:nth-of-type(10) > span').textContent(),'false');
          await frame.getByRole('button',{name:'Toggle include all',exact:true}).click();
          await frame.waitForFunction(()=>document.querySelector('section > p:nth-of-type(10) > span').textContent==='true');
        } else if(entry.preview==='/async-signals') {
          await frame.waitForFunction(()=>globalThis.gooseSolid?.accepted);
          assert.equal(await frame.locator('section > p:nth-of-type(1) > strong').textContent(),'17');
          assert.equal(await frame.locator('section > p:nth-of-type(4) > span').textContent(),'180');
          await frame.getByRole('button',{name:'Next input',exact:true}).click();
          await frame.waitForFunction(()=>document.querySelector('section > p:nth-of-type(1) > strong').textContent==='18');
          assert.equal(await frame.locator('section > p:nth-of-type(4) > span').textContent(),'188');
        } else if(entry.preview==='/typed-tasks') {
          await frame.waitForFunction(()=>globalThis.gooseTasks);
          await frame.getByRole('button',{name:'Parallel success',exact:true}).click();
          await frame.waitForFunction(()=>gooseTasks.exports.status()===2);
          assert.equal(await frame.evaluate(()=>Number(gooseTasks.exports.total())),42);
        } else if(entry.preview==='/compiled-async') {
          await frame.waitForFunction(()=>globalThis.gooseTasks);
          await frame.getByRole('button',{name:'Load input 17',exact:true}).click();
          await frame.waitForFunction(()=>gooseTasks.exports.status()===2);
          assert.equal(await frame.evaluate(()=>Number(gooseTasks.exports.total())),89);
          await frame.getByRole('button',{name:'Fail input',exact:true}).click();
          await frame.waitForFunction(()=>gooseTasks.exports.status()===3);
          await frame.getByRole('button',{name:'Load input 40',exact:true}).click();
          await frame.waitForFunction(()=>gooseTasks.exports.status()===2);
          assert.equal(await frame.evaluate(()=>Number(gooseTasks.exports.total())),204);
        } else if(entry.preview==='/streams') {
          await frame.waitForFunction(()=>globalThis.gooseStreams);
          await frame.locator('#send-a').click();await frame.locator('#send-b').click();
          assert.match(await frame.locator('#events').textContent(),/zip: \(1, 101\)/);
        } else if(entry.preview==='/regions') {
          await frame.waitForFunction(()=>globalThis.gooseRegions);
          await frame.waitForFunction(()=>gooseRegions.app.exports.status()===2);
        } else if(entry.preview==='/apps/todo/') {
          await frame.waitForFunction(()=>globalThis.gandrTodo);
          await frame.locator('#new-title').fill('Explorer task');
          await frame.getByRole('button',{name:'Add',exact:true}).click();
          await frame.waitForFunction(()=>document.querySelectorAll('#todo-app li').length===1);
        }
        const retainedRoot=await iframe.evaluateHandle(node=>node.contentDocument.documentElement);
        const previewRequests=requests.filter(url=>url===origin+entry.preview).length;
        await page.locator('#example-code').click();assert(await page.locator('#example-code-panel').isVisible());
        assert.equal(await iframe.getAttribute('loading'),'eager','activated preview never returns to lazy loading');
        if(entry.project) assert(await page.locator(`#example-file-panel-${entry.projectFiles.length-1}`).isVisible(),'file selection survives the preview');
        await page.locator('#example-preview').click();
        assert.equal(await iframe.evaluate((node,root)=>node.contentDocument.documentElement===root,retainedRoot),true,'preview retains its actual document across view switches');
        assert.equal(requests.filter(url=>url===origin+entry.preview).length,previewRequests,'switching views does not request the preview again');
        await retainedRoot.dispose();
        if(entry.preview==='/apps/todo/') assert.equal(await iframe.evaluate(node=>node.contentDocument.querySelectorAll('#todo-app li').length),1,'task state survives Code/Preview switching');
        assert.equal(await frame.getByRole('link',{name:/^(COMPONENT SOURCE|GSX SOURCE)$/i}).count(),0,
          'preview source chrome is represented by the Code tab');
        await page.locator('#example-code').click();
        assert(await page.locator('#example-code-panel').isVisible());
        assert.equal(await page.locator(primaryPanel+' > pre > code').textContent(),readFileSync(path.join(root,entry.source),'utf8'));
      }
      page.off('request',track);
    }
    check('example tree shows exact highlighted sources and selected embedded previews execute with retained tab state',name);
    await page.goto(origin+'/learn/examples/counter');await page.waitForFunction(()=>globalThis.gooseSolid?.accepted);
    for(const width of [320,390,768,1440]) {
      await page.setViewportSize({width,height:1000});
      assert(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth+1),`${name} example layout width ${width}`);
    }
    mkdirSync(path.join(root,'build/example-explorer-review'),{recursive:true});
    await page.screenshot({path:path.join(root,`build/example-explorer-review/examples-${name}-desktop.png`),fullPage:true});
    await page.setViewportSize({width:390,height:844});
    mkdirSync(path.join(root,'build/example-explorer-review'),{recursive:true});
    await page.screenshot({path:path.join(root,`build/example-explorer-review/examples-${name}-mobile.png`),fullPage:true});
    await page.locator('#example-preview').focus();await page.keyboard.press('Enter');
    assert.equal(await page.locator('#example-preview').getAttribute('aria-pressed'),'true');
    await page.waitForFunction(()=>document.querySelector('#example-preview-panel iframe')?.contentWindow?.gooseSolid?.accepted);
    await page.setViewportSize({width:1440,height:1000});await page.screenshot({path:path.join(root,`build/example-explorer-review/examples-${name}-preview.png`),fullPage:true});
    await page.locator('.docs-example-links a[href="/learn/examples/props"]').evaluate(node=>{node.closest('details').open=true;});await page.locator('.docs-example-links a[href="/learn/examples/props"]').click();await page.waitForURL('**/learn/examples/props');
    await page.goBack();await page.waitForURL('**/learn/examples/counter');
    assert.deepEqual(errors,[]);
    check('example sidebar, keyboard view buttons and browser history work at phone and desktop sizes',name);
    const staticContext=await browser.newContext({javaScriptEnabled:false});
    try {
      const staticPage=await staticContext.newPage();await staticPage.goto(origin+'/learn/examples/counter');
      assert.equal(await staticPage.locator('#example-code-panel > pre > code').textContent(),readFileSync(path.join(root,catalog.examples.find(entry=>entry.path==='/learn/examples/counter').source),'utf8'));
      await staticPage.getByRole('link',{name:'open the running demo directly',exact:true}).click();assert.equal(new URL(staticPage.url()).pathname,'/solid');
      assert.match(await staticPage.locator('h1').textContent(),/Components authored/);
    } finally { await staticContext.close(); }
    check('example code and direct demo navigation remain available without JavaScript',name);
  } catch(error) {
    error.message=`${name} ${currentExample}; frames=${page.frames().map(frame=>frame.url()).join(', ')}: ${error.message}`;
    console.error('Example explorer failure:',error.message);
    console.error('Preview:',await page.locator('#example-preview-panel').evaluateAll(nodes=>nodes.map(node=>({
      visible:getComputedStyle(node).display,rect:node.getBoundingClientRect().toJSON(),
      frames:Array.from(node.querySelectorAll('iframe'),frame=>({src:frame.src,loading:frame.loading,rect:frame.getBoundingClientRect().toJSON()})),
    }))));
    throw error;
  } finally { await context.close(); }
}
