import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { createSolid } from '../packages/browser/solid-bridge.js';

const root = new URL('../build/string-effects/', import.meta.url);
const writes = [];
const observations = [];
let app;
const dom = { querySelector() { return { textContent: '', setAttribute() {}, removeAttribute() {}, remove() {} }; } };
app = await createSolid(
  new WebAssembly.Module(readFileSync(new URL('client.wasm', root))),
  readFileSync(new URL('state.bin', root)),
  { document: dom,
    writeStdout(bytes) { observations.push(app?.metrics.textWrites.length ?? 0); writes.push(new TextDecoder().decode(bytes)); } },
);
assert(app.accepted);
assert(writes.join('').includes('topic=alpha'));
const initialCount = writes.length;
app.exports.event(0); app.exports.flush();
assert(writes.slice(initialCount).join('') === 'topic=beta\n');
assert(observations.at(-1) > 0); // DOM writes precede effect application.
const changedCount = writes.length;
app.exports.event(1); app.exports.flush();
assert(writes.slice(changedCount).join('') === 'topic=alpha\n');
const equalCount = writes.length;
app.exports.event(1); app.exports.flush();
assert(writes.length === equalCount); // equal string publication is suppressed.
app.dispose(); app.exports.event(0); app.exports.flush();
assert(writes.length === equalCount); // disposal prevents later effects.
console.log('string effects: browser activation ran the string helper effect');
