import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {join} from 'node:path';
import {createSolid} from '../packages/browser/solid-bridge.js';

const root = join(import.meta.dirname, '..');
const out = join(root, 'build/effect-captured-cleanup');
const client = readFileSync(join(out, 'client.goose'), 'utf8');
assert.match(client, /captured_effect_support::unsubscribe\(effect_handle0_0, effect_cleanup_arg0\)/);
assert.match(client, /effect_cleanup_arg0 = effect_value/);
assert.match(client, /captured_effect_support::unsubscribeFlag\(effect_handle0_1, effect_cleanup_arg1\)/);
assert.match(client, /effect_cleanup_arg1 = .*effect_value.*>.*0/);

const events = [];
const dom = {querySelector() { return {set textContent(value) { events.push(`dom:${value}`); }, setAttribute() {}, removeAttribute() {}, remove() {}}; }};
const app = await createSolid(new WebAssembly.Module(readFileSync(join(out, 'client.wasm'))), readFileSync(join(out, 'state.bin')), {
  document: dom,
  writeStdout(bytes) { events.push(new TextDecoder().decode(bytes)); },
});
assert(app.accepted);
const initial = events.join('');
assert(initial.includes('captured subscribe handle=1 value=0'));
assert(initial.includes('captured subscribeFlag handle=1 value=false'));
const before = events.length;
app.exports.event(0);
app.exports.flush();
const update = events.slice(before).join('');
assert(update.includes('dom:1'));
assert(update.includes('captured unsubscribeFlag expected=false stored=false'), 'bool cleanup uses the old registration value');
assert(update.includes('captured unsubscribe handle=1 expected=0 stored=0'), 'i64 cleanup uses the old registration value');
assert(update.indexOf('captured unsubscribeFlag') < update.indexOf('captured unsubscribe handle='), 'cleanups run in reverse registration order');
assert(update.includes('captured subscribe handle=2 value=1'));
assert(update.includes('captured subscribeFlag handle=2 value=true'));
assert(update.indexOf('dom:1') < update.indexOf('captured unsubscribeFlag'), 'DOM publication precedes cleanup effects');
const afterChange = events.length;
app.exports.event(1);
app.exports.flush();
assert.equal(events.length, afterChange, 'equal trigger does not clean up or re-register');
const beforeDispose = events.length;
app.dispose();
const disposed = events.slice(beforeDispose).join('');
assert.equal((disposed.match(/captured unsubscribe/g) || []).length, 2, 'dispose runs each remaining cleanup once');
assert(disposed.includes('captured unsubscribeFlag expected=true stored=true'));
assert(disposed.includes('handle=2 expected=1 stored=1'));
const afterDispose = events.length;
app.dispose();
assert.equal(events.length, afterDispose, 'cleanup is exactly once after disposal');
console.log('B008 captured cleanup Wasm lifecycle and native SSR checks passed');
