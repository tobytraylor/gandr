import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import {readFileSync} from 'node:fs';
import path from 'node:path';

const root = path.resolve(new URL('..', import.meta.url).pathname);
const manifest = JSON.parse(readFileSync(path.join(root, 'build/site-examples/manifest.json'), 'utf8'));
const todo = manifest.examples.find(entry => entry.path === '/examples/todo');
assert(todo, 'Todo project must be published in the example manifest');
assert.equal(todo.source, 'examples/apps/todo/App.gsx');
assert.equal(todo.preview, '/apps/todo/');
assert.equal(todo.project, 'examples/apps/todo');
assert.deepEqual(todo.projectFiles.map(file => file.path), ['App.gsx','helpers.goose','app.json','build.py','README.md','style.css']);
const display = readFileSync(path.join(root, 'build/site-examples/examples.gsx'), 'utf8');
for (const file of todo.projectFiles) {
  const bytes = readFileSync(path.join(root, todo.project, file.path));
  assert.equal(file.sha256, createHash('sha256').update(bytes).digest('hex'), `${file.path} hash mismatch`);
  assert(display.includes(`>{"${file.path}"}</button>`), `${file.path} needs a source file tab`);
}
assert(display.includes('title="Gandr Todo application live preview"'));
assert(display.includes('aria-label="Project source files"'));
assert(!display.includes('<summary>{"helpers.goose"}</summary>'));
console.log(`PASS Todo project manifest and ${todo.projectFiles.length} source-backed files`);
