import assert from 'node:assert/strict';import {readFileSync} from 'node:fs';
import {createGooseImports} from '../packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '../packages/browser/vendor/memory.js';
const s={memory:null,memory64:false,reserve:null};let output='';const access=createMemoryAccess(s);
const api=new WebAssembly.Instance(new WebAssembly.Module(readFileSync(process.argv[2])),{goose:createGooseImports(access,{writeStdout(b){output+=new TextDecoder().decode(b);},writeStderr(b){throw Error(new TextDecoder().decode(b));}}),env:{}}).exports;
s.memory=api.memory;s.reserve=api['goose.reserve'];api._start();assert.match(output,/PASS portable helper import correction/);console.log('PASS portable helper import correction actual Wasm');
