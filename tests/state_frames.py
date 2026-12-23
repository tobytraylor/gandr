"""Focused fixed-state frame producer/client verification."""
from pathlib import Path
import subprocess
import tempfile
import shutil

ROOT = Path(__file__).resolve().parents[1]
TOOL = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
OUT = ROOT / "build/state-frames"


def run(*args, cwd=ROOT):
    return subprocess.run(args, cwd=cwd, check=True, text=True,
                          stdout=subprocess.PIPE, stderr=None)


def main():
    with tempfile.TemporaryDirectory(prefix="gandr-state-frames-") as temp:
        out = OUT
        if out.exists():
            shutil.rmtree(out)
        out.mkdir(parents=True)
        run(str(ROOT / "scripts/gsxc"), str(ROOT / "tests/fixtures/state-frames/EnumTextEffect.gsx"),
            "--namespace", "state_frame_model", "--out", str(out))
        client = (out / "client.goose").read_text()
        assert "host_copy_frame_v1" in client and "host_copy_state" not in client
        wasm = out / "client.wasm"
        run(str(TOOL / "bin/goosew"), str(out / "client.goose"), "--stdlib",
            str(TOOL / "stdlib-web"), "-O2", "--wasm-max-pages", "256", "-o", str(wasm))

        # Build a native producer from the generated model.  This is the
        # canonical Goose to_bytes image, not a hand-built layout or fixture.
        producer = out / "producer.goose"
        producer.write_text("""import std;
import os;
import state_frame_model;
import messages from "../../tests/fixtures/state-frames";
fn main() {
    let argv=args(); assert(argv.len>4);
    var state = state_frame_model::initial();
    let image:state_frame_model::State[1] = [state];
    assert(write_file(argv[1],to_bytes(image)));
    state.schema=0;
    let schema_image:state_frame_model::State[1] = [state];
    assert(write_file(argv[4],to_bytes(schema_image)));
    state.schema=state_frame_model::SCHEMA;
    assert(state_frame_model::apply(state,0)!=0);
    let enum_image:state_frame_model::State[1] = [state];
    assert(write_file(argv[2],to_bytes(enum_image)));
    assert(state_frame_model::apply(state,1)!=0);
    let text_image:state_frame_model::State[1] = [state];
    assert(write_file(argv[3],to_bytes(text_image)));
}
""")
        frame = out / "initial.frame"
        enum_frame = out / "enum.frame"
        text_frame = out / "text.frame"
        schema_frame = out / "schema.frame"
        run(str(ROOT / "scripts/goose"), "build", "--debug", "--stdlib",
            str(ROOT / ".tools/goose-v2026.6-linux-x64/stdlib"), "-o",
            str(out / "producer"), str(producer), cwd=ROOT)
        run(str(out / "producer"), str(frame), str(enum_frame), str(text_frame), str(schema_frame), cwd=ROOT)
        assert frame.read_bytes(), "native producer emitted an empty frame"

        harness = Path(temp) / "check.mjs"
        harness.write_text(r'''import {readFileSync, writeFileSync} from 'node:fs';
import {createGooseImports} from '__ROOT__/packages/browser/vendor/runtime.js';
import {createMemoryAccess} from '__ROOT__/packages/browser/vendor/memory.js';
const wasm=readFileSync(process.argv[2]);
const valid=readFileSync(process.argv[3]);
const enumFrame=readFileSync(process.argv[4]);
const textFrame=readFileSync(process.argv[5]);
const schemaFrame=readFileSync(process.argv[6]);
const enumOffsets=[...valid].map((v,i)=>v!==enumFrame[i]?i:-1).filter(i=>i>=0);
if (enumOffsets.length!==1) throw Error(`enum frame changed ${enumOffsets.length} bytes`);
const enumCorrupt=Buffer.from(valid); enumCorrupt[enumOffsets[0]]=0xff;
const oldText=Buffer.from('Ada π 🪿'); const newText=Buffer.from('Bea π 🪿');
let textOffset=-1;
for (let i=0;i+oldText.length<=valid.length;i++) {
  if (valid.subarray(i,i+oldText.length).equals(oldText) && textFrame.subarray(i,i+newText.length).equals(newText)) { textOffset=i; break; }
}
if (textOffset<0) throw Error('native frames did not expose the owned UTF-8 bytes');
const textCorrupt=Buffer.from(valid); textCorrupt[textOffset+Buffer.from('Ada ').length]=0xff;
const schemaOffsets=[...valid].map((v,i)=>v!==schemaFrame[i]?i:-1).filter(i=>i>=0);
if (schemaOffsets.length===0) throw Error('schema frame did not change');
const cases=[['initial.frame',valid,true],['enum.frame',enumFrame,true],['text.frame',textFrame,true],['empty.frame',Buffer.from([0]),false],['truncated.frame',valid.subarray(0,valid.length-1),false],['enum-corrupt.frame',enumCorrupt,false],['text-corrupt.frame',textCorrupt,false],['schema.frame',schemaFrame,false],['oversized.frame',Buffer.concat([valid,Buffer.alloc(valid.length+1)]),false]];
const artifactDir=process.argv[7];
for (const [file,bytes] of cases) writeFileSync(`${artifactDir}/${file}`,bytes);
writeFileSync(`${artifactDir}/cases.json`,JSON.stringify({format:1,cases:cases.map(([file,,expectedAccepted])=>({file,expectedAccepted}))},null,2)+'\n');
for (const [file,frame,expectedAccepted] of cases) {
  const name=file.replace('.frame','');
  let memory;
  let callbacks=0; let stdout='';
  const state={memory:null,memory64:false,reserve:null};
  const mem=createMemoryAccess(state);
  const goose=createGooseImports(mem,{writeStdout:b=>{stdout+=new TextDecoder().decode(b);},writeStderr(){throw Error('unexpected stderr');}});
  const env={};
  const imports=WebAssembly.Module.imports(new WebAssembly.Module(wasm));
  for (const item of imports) if (item.module==='env') env[item.name]=(...args)=>{callbacks++;return 0;};
  env.host_copy_frame_v1=(...args)=>{
    const destination=mem.readSliceView(args);
    if (frame.length>destination.len) return 0n;
    destination.view.set(frame);
    return BigInt(frame.length);
  };
  const instance=new WebAssembly.Instance(new WebAssembly.Module(wasm),{goose,env});
  memory=instance.exports.memory;
  state.memory=memory; state.reserve=instance.exports['goose.reserve'];
  instance.exports._start();
  const accepted=Boolean(instance.exports.resume());
  if (accepted!==expectedAccepted) throw Error(`${name} acceptance mismatch`);
  if (name==='initial') {
    if (!stdout.includes('effect locale=') || !stdout.includes('effect label=')) throw Error('valid activation omitted effects');
  } else if (!expectedAccepted && (callbacks!==0 || stdout!=='')) throw Error(`${name} had activation side effects`);
  if (name==='initial' && Number(instance.exports.snapshot_size())!==frame.length) throw Error('framed snapshot size mismatch');
  if (name==='initial') {
    instance.exports.event(0); instance.exports.flush();
    if (callbacks===0) throw Error('valid resumed client did not publish an event');
  }
}
console.log('PASS fixed-state framed resume validates before activation');
''')
        # Node exposes WebAssembly globally; the generated script intentionally
        # uses no DOM imports, so invalid frames can be checked pre-activation.
        harness.write_text(harness.read_text().replace("__ROOT__", str(ROOT)))
        result = run("node", str(harness), str(wasm), str(frame), str(enum_frame), str(text_frame), str(schema_frame), str(out), cwd=temp)
        print(result.stdout.strip())
        assert "PASS fixed-state" in result.stdout


if __name__ == "__main__":
    main()
