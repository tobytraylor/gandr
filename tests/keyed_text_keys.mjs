import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';

const root = new URL('../', import.meta.url);
const dir = new URL('build/b010_keyed_text_keys/', root);
const manifest = JSON.parse(readFileSync(new URL('manifest.json', dir), 'utf8'));
const fieldByName = name => manifest.fields.find(field => field.name === name).id;
const clickFields = manifest.fields.filter(field => field.name === 'clicks').sort((a,b) => a.instance-b.instance);
const clickEventByField = field => manifest.events.find(event => event.instructions.some(instruction => instruction.field === `v${field}`)).id;
const reverseEvent = manifest.events.find(event => event.instructions.some(instruction => instruction.code.includes('item_User(s.v0, 1)'))).id;
const renameEvent = manifest.events.find(event => event.instructions.some(instruction => instruction.code.includes('ada renamed π'))).id;
const duplicateEvent = manifest.events.find(event => event.instructions.some(instruction => instruction.code.includes('av::item_User(s.v0, 0),av::item_User(s.v0, 0)'))).id;
const validBytes = new Uint8Array(readFileSync(new URL('initial.bin', dir)));
let hostWrites = 0;
const module = new WebAssembly.Module(readFileSync(new URL('app.wasm',dir)));
function start(frame) {
  const state = {memory:null,memory64:false,reserve:null}; const mem = createMemoryAccess(state);
  hostWrites = 0;
  const imports = { goose:createGooseImports(mem,{writeStdout(){},writeStderr(b){throw Error(new TextDecoder().decode(b));}}), env:{host_copy_frame_v1(...args){const dst=mem.readSliceView(args);if(frame.length>dst.len)return 0n;dst.view.set(frame);return BigInt(frame.length);},host_text(){hostWrites++;},host_attribute(){hostWrites++;},host_class(){hostWrites++;},host_property(){hostWrites++;},host_remove(){hostWrites++;},host_schedule_flush(){},host_row_remove(){hostWrites++;},host_row_place(){hostWrites++;}} };
  const api = new WebAssembly.Instance(module,imports).exports; state.memory=api.memory; state.reserve=api['goose.reserve']; api._start(); return api;
}
const api = start(validBytes);
assert.equal(api.resume(),1,'valid owned-text frame resumes');
const firstA=api.group_generation(0,0n), firstB=api.group_generation(0,1n);
assert.equal(api.group_slot(0,0n),0n); assert.equal(api.group_slot(0,1n),1n);
const click0=clickFields[0], click0Event=clickEventByField(click0.id);
assert.notEqual(api.event_scoped(click0Event,firstA),0n); api.flush();
assert.equal(Number(api.read(click0.id)),1,'row-local click updates before reorder');
assert.notEqual(api.event(reverseEvent),0n); api.flush();
assert.equal(api.group_slot(0,0n),1n); assert.equal(api.group_slot(0,1n),0n,'reverse changes slot order');
assert.equal(Number(api.read(click0.id)),1,'retained text-key row keeps local state after reorder');
const click1=clickFields[1], click1Event=clickEventByField(click1.id);
assert.notEqual(api.event_scoped(click1Event,firstB),0n); api.flush();
assert.equal(Number(api.read(click1.id)),1,'second Unicode row click updates before rename');
assert.notEqual(api.event(renameEvent),0n); api.flush();
const finalA=api.group_generation(0,0n), finalB=api.group_generation(0,1n);
assert(finalA!==firstA || finalB!==firstB,'renaming a key remounts one row');
assert(finalA===firstA || finalB===firstB,'unchanged Unicode key retains its row generation');
assert.equal(Number(api.read(click1.id)),1,'unchanged row-local state remains after rename');
const retiredSlot = finalA !== firstA ? 0n : 1n;
const retiredGeneration = retiredSlot === 0n ? firstA : firstB;
const retiredClickField = clickFields[Number(retiredSlot)].id;
const retiredClickEvent = clickEventByField(retiredClickField);
assert.equal(api.event_scoped(retiredClickEvent,retiredGeneration),0n,'retired generation is rejected');
api.flush(); assert.equal(Number(api.read(retiredClickField)),0,'stale event cannot mutate fresh row');
let rejected=false; try { api.group_key(0,0n); } catch { rejected=true; }
assert(rejected,'text-key diagnostic accessor fails closed');
const duplicate = start(validBytes); assert.equal(duplicate.resume(),1);
const beforeDuplicate = [duplicate.group_slot(0,0n),duplicate.group_slot(0,1n),duplicate.group_generation(0,0n),duplicate.group_generation(0,1n)];
assert.equal(duplicate.event(duplicateEvent),0n,'duplicate text keys reject staging'); duplicate.flush();
assert.deepEqual([duplicate.group_slot(0,0n),duplicate.group_slot(0,1n),duplicate.group_generation(0,0n),duplicate.group_generation(0,1n)],beforeDuplicate,'duplicate rejection retains prior state');
const corrupt = validBytes.slice();
const textLead = new TextEncoder().encode('ada π').findIndex((_,i,a)=>a[i]===0xcf);
const sourceText = new TextEncoder().encode('ada π');
let textOffset = -1;
for (let i=0; i<=corrupt.length-sourceText.length; i++) {
  if (sourceText.every((b,j)=>corrupt[i+j]===b)) { textOffset=i; break; }
}
assert(textOffset >= 0, 'native frame contains the Unicode key bytes');
corrupt[textOffset + textLead] = 0xff;
const corruptApp = start(corrupt); assert.equal(corruptApp.resume(),0,'corrupt owned-text frame rejects before activation'); assert.equal(hostWrites,0,'corrupt resume has no host callbacks');
console.log('PASS keyed text Wasm resume, reorder retention, rename generation, and int accessor fail-closed');
