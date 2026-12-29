import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import vm from 'node:vm';

const source=readFileSync(new URL('./run.mjs',import.meta.url),'utf8');
const header="import { spawnSync } from 'node:child_process';";
assert(source.startsWith(header));
function select(args){
 const spawned=[],errors=[];const stopped=Symbol('exit');let status=0;
 const context={spawnSync:(command,argv)=>{spawned.push([command,[...argv]]);return {status:0};},
  console:{error:(...parts)=>errors.push(parts.join(' ')),log(){}},
  process:{argv:['node','tests/run.mjs',...args],exit(code=0){status=code;throw stopped;}}};
 try{vm.runInNewContext(source.slice(header.length),context,{timeout:1000});}
 catch(error){if(error!==stopped)throw error;}
 return {status,spawned:JSON.parse(JSON.stringify(spawned)),errors};
}
for(const args of [['--keyed-only','--site-only'],['--typed-sginlas-only'],['--typed-signals-only','--callback-diagnostics-only'],['--typed-signals-only','--unknown']]){
 const actual=select(args);assert.equal(actual.status,2,args.join(' '));assert.equal(actual.spawned.length,0,args.join(' '));assert(actual.errors.length);
}
assert.deepEqual(select(['--typed-signals-only']).spawned,[['python3',['tests/typed_signals.py']]]);
assert.deepEqual(select(['--keyed-only']).spawned,[['python3',['scripts/build-keyed.py']],['node',['tests/keyed.mjs']]]);
assert.deepEqual(select(['--lsp-imported-record-fields-only']).spawned,[
 ['scripts/gsxc',['--help']],
 ['python3',['tests/lsp_imported_record_fields.py']],
 ['python3',['tests/lsp_imported_record_field_completion.py']]
]);
const all=select([]);assert.equal(all.status,0);assert(all.spawned.length>100,'omitting a selector keeps the explicit full-suite behavior');
const release=select(['--release-core-only']);assert.equal(release.status,0);
assert.equal(release.spawned.length,new Set(release.spawned.map(check=>JSON.stringify(check))).size,'aggregate executes identical checks only once');
assert.equal(release.spawned.filter(([command,argv])=>command==='python3'&&argv[0]==='tests/optimistic_action_prefix_rejection.py').length,1);
assert.equal(all.spawned.length,new Set(all.spawned.map(check=>JSON.stringify(check))).size,'default suite retains exact-command deduplication');
console.log('PASS test selector typos/multiple selectors spawn nothing; focused/default routing retained and aggregate duplicates removed');
