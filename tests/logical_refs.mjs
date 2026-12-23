import assert from 'node:assert/strict';
import {readFile} from 'node:fs/promises';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createBindings} from '../build/logical-refs/bindings.js';

const root = new URL('../', import.meta.url).pathname;
const wasm = await WebAssembly.compile(await readFile(`${root}build/logical-refs/client.wasm`));
const image = await readFile(`${root}build/logical-refs/initial.bin`);
class Element {}
class HTMLElement extends Element { focus(){ this.focused = (this.focused || 0) + 1; } }
class Document {}
const browserGlobal = {Document, Element, HTMLElement, document:new Document()};
function makeApp(target) {
  const state = {memory:null, memory64:false, reserve:null};
  const mem = createMemoryAccess(state);
  const runtime = createGooseImports(mem, {writeStdout(){}, writeStderr(){}});
  let result;
  const root = new HTMLElement();
  root.querySelector = selector => selector === '[data-gs-ref="0"]' ? target : null;
  const bindingHost = createBindings({memory:()=>state.memory, instance:()=>result?.instance, global:browserGlobal, roots:{appRoot:root}});
  const imports = {goose:runtime, env:{
    ...bindingHost.env,
    host_copy_frame_v1(...args){
      const destination=mem.readSliceView(args);
      if(image.byteLength>destination.len)return 0n;
      destination.view.set(image); return BigInt(image.byteLength);
    },
    host_remove(){}, host_schedule_flush(){},
  }};
  result = {instance:new WebAssembly.Instance(wasm, imports)};
  state.memory = result.instance.exports.memory;
  state.reserve = result.instance.exports['goose.reserve'];
  return {result, bindingHost};
}

const targetA = new HTMLElement();
const targetB = new HTMLElement();
const appA = makeApp(targetA);
const appB = makeApp(targetB);
assert.equal(appA.result.instance.exports.resume(), 1, 'first generated client resumes native image');
assert.equal(appB.result.instance.exports.resume(), 1, 'second generated client resumes native image');
assert.equal(appA.result.instance.exports.event(0), 0n, 'first focus-only event has no reactive publication');
assert.equal(appB.result.instance.exports.event(0), 0n, 'second focus-only event has no reactive publication');
assert.equal(targetA.focused, 1, 'first app focuses only its adopted scoped node');
assert.equal(targetB.focused, 1, 'second app focuses only its adopted scoped node');
appA.result.instance.exports.dispose();
appB.result.instance.exports.dispose();
assert.equal(appA.bindingHost.stats.scopes, 0, 'first disposal releases its binding scope');
assert.equal(appB.bindingHost.stats.scopes, 0, 'second disposal releases its binding scope');

const missing = makeApp(null);
assert.equal(missing.result.instance.exports.resume(), 0, 'missing ref prevents activation');
assert.equal(missing.bindingHost.stats.scopes, 0, 'missing ref activation cleans up its scope');
missing.result.instance.exports.dispose();

const wrongType = makeApp(new Element());
assert.equal(wrongType.result.instance.exports.resume(), 1, 'wrong physical type can resume before operation');
assert.equal(wrongType.result.instance.exports.event(0), 0n, 'wrong physical type returns checked operation failure');
wrongType.result.instance.exports.dispose();
assert.equal(wrongType.result.instance.exports.event(0), 0n, 'late event after disposal is ignored');
assert.equal(wrongType.bindingHost.stats.scopes, 0, 'wrong-type disposal releases its binding scope');
console.log('logical ref generated Handle/Outcome Wasm proof passed');
