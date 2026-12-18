import assert from 'node:assert/strict';
import {execFileSync} from 'node:child_process';
import {existsSync,readFileSync} from 'node:fs';
import {join} from 'node:path';
import {createSolid} from '../packages/browser/solid-bridge.js';

const root = join(import.meta.dirname, '..');
const out = join(root, 'build/effect-cleanup');
if (!existsSync(join(out, 'client.wasm')) || !existsSync(join(out, 'state.bin'))) {
  execFileSync('python3', [join(root, 'scripts/build-effect-cleanup.py')], {cwd: root, stdio: 'inherit'});
}
const client = readFileSync(join(out, 'client.goose'), 'utf8');
const model = readFileSync(join(out, 'effect_cleanup_model.goose'), 'utf8');
assert.doesNotMatch(model, /effect_support::(subscribe|unsubscribe)/);
assert.match(client, /import effect_support;/);
assert.match(client, /effect_support::subscribe\(effect_value\)/);
assert.match(client, /effect_support::subscribe\(\(\(effect_value\) \+ \(1\)\)\)/);
assert.match(client, /effect_support::unsubscribe\(effect_handle0_0\)/);
assert.match(client, /effect_support::unsubscribe\(effect_handle0_1\)/);
assert.match(client, /cleanup_effect0\(\);/);
assert.ok(client.indexOf('unsubscribe(effect_handle0_1)') < client.indexOf('unsubscribe(effect_handle0_0)'), 'cleanup calls are emitted in reverse registration order');
assert.match(client, /dispose_effects\(\); image\[0\]\.active = 0/);
assert.doesNotMatch(client, /host_effect_(subscribe|unsubscribe)/);
console.log('PASS native SSR model contains no effect helper execution');

const events = [];
const dom = {querySelector() { return {set textContent(value) { events.push(`dom:${value}`); }, setAttribute() {}, removeAttribute() {}, remove() {}}; }};
const app = await createSolid(new WebAssembly.Module(readFileSync(join(out, 'client.wasm'))), readFileSync(join(out, 'state.bin')), {
  document: dom,
  writeStdout(bytes) { events.push(`effect:${new TextDecoder().decode(bytes)}`); },
});
assert(app.accepted);
assert.equal(events.filter(value => value.includes('subscribe')).length, 2, 'initial activation registers both resources');
const beforeEqual = events.length;
app.exports.flush();
assert.equal(events.length, beforeEqual, 'equal trigger does not clean up or re-register');
app.exports.event(0); app.exports.flush();
const update = events.slice(beforeEqual);
const updateEffects = update.filter(value => value.startsWith('effect:')).map(value => value.slice('effect:'.length)).join('');
assert(updateEffects.includes('effect unsubscribe handle=2 value') || updateEffects.includes('effect unsubscribe handle=2\n'));
assert(updateEffects.includes('effect unsubscribe handle=1\n'));
assert(updateEffects.includes('effect subscribe handle=3 value=1\n'));
assert(updateEffects.includes('effect subscribe handle=4 value=2\n'));
assert(updateEffects.indexOf('effect unsubscribe handle=2') < updateEffects.indexOf('effect unsubscribe handle=1'), 'cleanup runs in reverse order');
assert(update.findIndex(value => value.startsWith('dom:')) < update.findIndex(value => value.startsWith('effect:')), 'DOM writes precede effect cleanup');
const beforeDispose = events.length;
app.dispose();
const disposed = events.slice(beforeDispose);
const disposeEffects = disposed.filter(value => value.startsWith('effect:')).map(value => value.slice('effect:'.length)).join('');
assert(disposeEffects.includes('effect unsubscribe handle=4\n'));
assert(disposeEffects.includes('effect unsubscribe handle=3\n'));
assert(disposeEffects.indexOf('effect unsubscribe handle=4') < disposeEffects.indexOf('effect unsubscribe handle=3'));
const afterDispose = events.length; app.dispose(); app.exports.event(0); app.exports.flush();
assert.equal(events.length, afterDispose, 'disposal is exactly once');
console.log('effect cleanup generated native/Wasm lifecycle checks passed');
