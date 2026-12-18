import assert from 'node:assert/strict';
import {execFileSync} from 'node:child_process';
import path from 'node:path';

const root=process.cwd();
execFileSync(path.join(root,'scripts/goose'),['build','--debug','-o','build/source-components-lexer-test','tests/fixtures/source_components.goose'],{cwd:root,stdio:'inherit'});
const html=execFileSync(path.join(root,'build/source-components-lexer-test'),{cwd:root,encoding:'utf8'});
assert.match(html,/href="\/source\/components#component-SiteNav"/);
assert.doesNotMatch(html,/component-Unknown/);
assert.doesNotMatch(html,/component-DocsSidebar/); // it occurs inside a quoted string
const text=html.replace(/<[^>]*>/g,'').replaceAll('&lt;','<').replaceAll('&gt;','>').replaceAll('&amp;','&');
assert.equal(text,'<SiteNav /><Unknown /><p>{"<DocsSidebar />"}</p>\n');
console.log('source component lexer checks passed');
