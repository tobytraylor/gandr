import assert from 'node:assert/strict';
import {execFileSync,spawnSync} from 'node:child_process';
import {readFileSync} from 'node:fs';
import path from 'node:path';

const root=process.cwd();
execFileSync(path.join(root,'scripts/goose'),['build','--debug','-o','build/css-formatter-test','tools/css_format.goose'],{cwd:root,stdio:'inherit'});
const source=readFileSync('tests/fixtures/css_formatter.css','utf8');
const format=(input)=>execFileSync('build/css-formatter-test',['-','--stdin-filepath','fixture.css'],{cwd:root,input,encoding:'utf8',timeout:5000});
const first=format(source);
assert.match(first,/^\/\* preserve this comment \*\//);
assert.match(first,/@media screen and \(min-width:2rem\) \{/);
assert.match(first,/  \.card,\.card:hover \{/);
assert.match(first,/background: calc\(100% - 2rem\);/);
assert.match(first,/--literal: "a;b \{ c \}";/);
assert.match(first,/url\("data:image\/svg\+xml;utf8,<svg><\/svg>"\);/);
assert.equal(format(first),first,'CSS formatting must be idempotent');
assert.equal((first.match(/a;b \{ c \}/g)||[]).length,1,'quoted custom-property bytes must survive');
const semantic='.a :hover,.a:not(:disabled){background:url(https://example.test/a;b);}.a/**/.b{color:red;}.a /**/.b{color:blue;}';
const semanticOut=format(semantic);
assert.match(semanticOut,/\.a :hover/,'descendant selector spacing must survive');
assert.match(semanticOut,/\.a:not\(:disabled\)/,'pseudo-selector contents must survive');
assert.match(semanticOut,/\.a\/\*\*\/\.b/,'adjacent inline comments must not become descendants');
assert.match(semanticOut,/\.a \/\*\*\/\.b/,'comment-separated descendant spacing must survive');
assert.match(semanticOut,/url\(https:\/\/example\.test\/a;b\)/,'unquoted URL bytes must survive');
const site=format(readFileSync('website/site.css','utf8'));
assert.equal(format(site),site,'the current website stylesheet must round-trip idempotently');
for (const invalid of ['.a{color:red;', '.a{color:foo(', '}']) {
  const failed=spawnSync('build/css-formatter-test',['-','--stdin-filepath','invalid.css'],{cwd:root,input:invalid,encoding:'utf8',timeout:5000});
  assert.notEqual(failed.status,0,'malformed CSS must be rejected');
}
console.log('css formatter checks passed');
