import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import path from 'node:path';

const root = path.resolve(new URL('..', import.meta.url).pathname);
const catalog = JSON.parse(readFileSync(path.join(root, 'build/site-examples/manifest.json'), 'utf8'));
const registry = JSON.parse(readFileSync(path.join(root, 'docs/examples.json'), 'utf8'));
const expected = new Map(registry.snippets.filter(s => s.mode === 'run' && 'stdout' in s).map(s => [s.file, s.stdout]));
const outputEntries = catalog.examples.filter(e => e.output.length > 0);
assert.deepEqual(outputEntries.map(e => e.source), [...expected.keys()], 'every verified native Goose snippet is published once');
for (const entry of outputEntries) {
  assert.equal(entry.preview, '', `${entry.source} cannot combine terminal output with a live preview`);
  assert.equal(entry.output, expected.get(entry.source), `${entry.source} output must come from docs/examples.json`);
  const page = readFileSync(path.join(root, 'build/site-examples/examples.gsx'), 'utf8');
  const sourceAt = page.indexOf('class="language-goose">');
  assert(sourceAt >= 0, `${entry.source} source display missing`);
}
assert(outputEntries.length > 0, 'site has no verified Goose output sections');
console.log(`PASS ${outputEntries.length} source-backed Goose output sections`);
