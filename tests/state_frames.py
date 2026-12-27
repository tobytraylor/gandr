"""Focused fixed-state frame producer/client verification."""
from pathlib import Path
import subprocess
import tempfile
import shutil
import hashlib
import json
import os

ROOT = Path(__file__).resolve().parents[1]
SDK_ENV = os.environ.get("GANDR_STATE_FRAME_TEST_SDK")
SDK = Path(SDK_ENV).resolve() if SDK_ENV else None
OUT = Path(os.environ.get("GANDR_STATE_FRAME_TEST_OUT", str(ROOT / "build/state-frames"))).resolve()
assert OUT != ROOT / "build" and OUT.is_relative_to(ROOT / "build"), "state-frame output must be below build/"
if SDK:
    assert not OUT.is_relative_to(SDK) and not SDK.is_relative_to(OUT), "state-frame output must not overlap the SDK"


def verify_sdk(sdk):
    manifest_path = sdk / "manifest.json"
    version_path = sdk / "VERSION"
    assert manifest_path.is_file() and version_path.is_file(), "SDK lacks VERSION/manifest"
    manifest = json.loads(manifest_path.read_text())
    version = version_path.read_text().strip()
    assert manifest.get("platform") == "linux-x86_64"
    assert manifest.get("runtime") == "goose-native-no-python-node"
    assert manifest.get("components", {}).get("gandr", {}).get("version") == version
    files = manifest.get("files")
    assert isinstance(files, dict) and files
    for relative, record in files.items():
        path = sdk / relative
        assert path.is_file() and not path.is_symlink(), relative
        data = path.read_bytes()
        assert len(data) == record["bytes"], relative
        assert hashlib.sha256(data).hexdigest() == record["sha256"], relative
    return hashlib.sha256(manifest_path.read_bytes()).hexdigest(), version


def run(*args, cwd=ROOT, env=None):
    return subprocess.run(args, cwd=cwd, check=True, text=True,
                          stdout=subprocess.PIPE, stderr=None, env=env)


def main():
    with tempfile.TemporaryDirectory(prefix="gandr-state-frames-") as temp:
        temp_root = Path(temp)
        if SDK:
            manifest_sha, sdk_version = verify_sdk(SDK)
            source_root = temp_root
            fixture_dir = source_root / "tests/fixtures/state-frames"
            fixture_dir.mkdir(parents=True)
            for name in ("EnumTextEffect.gsx", "messages.goose"):
                shutil.copy2(ROOT / "tests/fixtures/state-frames" / name, fixture_dir / name)
            # Generated artifacts remain in the selected OUT so the separate
            # bridge MJS invocation can consume this exact SDK run. Only the
            # two authored fixture inputs live in the temporary source tree.
            out = OUT
            compiler = SDK / "bin/gsxc"
            goose = SDK / "toolchains/goose/goose"
            wasm_tool = SDK / "toolchains/goosew/goosew"
            native_stdlib = SDK / "toolchains/goose/stdlib"
            wasm_stdlib = SDK / "toolchains/goosew/stdlib-web"
            tool_env = os.environ | {"GANDR_REPO_ROOT": str(SDK / "framework"),
                                     "GANDR_PROJECT_ROOT": str(source_root),
                                     "GOOSE_HOME": str(temp_root / "goose-home")}
        else:
            manifest_sha = sdk_version = None
            source_root = ROOT
            fixture_dir = ROOT / "tests/fixtures/state-frames"
            out = OUT
            compiler = ROOT / "scripts/gsxc"
            goose = ROOT / "scripts/goose"
            wasm_tool = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64/bin/goosew"
            native_stdlib = ROOT / ".tools/goose-v2026.6-linux-x64/stdlib"
            wasm_stdlib = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64/stdlib-web"
            tool_env = None
        if out.exists():
            shutil.rmtree(out)
        out.mkdir(parents=True)
        run(str(compiler), str(fixture_dir / "EnumTextEffect.gsx"),
            "--namespace", "state_frame_model", "--out", str(out), env=tool_env)
        client = (out / "client.goose").read_text()
        assert "host_copy_frame_v1" in client and "host_copy_state" not in client
        wasm = out / "client.wasm"
        run(str(wasm_tool), str(out / "client.goose"), "--stdlib",
            str(wasm_stdlib), "-O2", "--wasm-max-pages", "256", "-o", str(wasm), env=tool_env)

        # Build a native producer from the generated model.  This is the
        # canonical Goose to_bytes image, not a hand-built layout or fixture.
        producer = out / "producer.goose"
        generated_import = next(line.strip() for line in (out / "state_frame_model.goose").read_text().splitlines()
                                if line.startswith("import messages from "))
        producer.write_text("""import std;
import os;
import state_frame_model;
__MESSAGES_IMPORT__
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
""".replace("__MESSAGES_IMPORT__", generated_import))
        frame = out / "initial.frame"
        enum_frame = out / "enum.frame"
        text_frame = out / "text.frame"
        schema_frame = out / "schema.frame"
        run(str(goose), "build", "--debug", "--stdlib",
            str(native_stdlib), "-o", str(out / "producer"), str(producer),
            cwd=source_root, env=tool_env)
        run(str(out / "producer"), str(frame), str(enum_frame), str(text_frame), str(schema_frame),
            cwd=source_root, env=tool_env)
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
        harness.write_text(harness.read_text().replace("__ROOT__", str(SDK / "framework" if SDK else ROOT)))
        result = run("node", str(harness), str(wasm), str(frame), str(enum_frame), str(text_frame), str(schema_frame), str(out), cwd=temp)
        print(result.stdout.strip())
        assert "PASS fixed-state" in result.stdout
        if SDK:
            report = {"format": 1, "sdk": str(SDK), "sdkVersion": sdk_version,
                      "sdkManifestSha256": manifest_sha,
                      "fixtureSourceFiles": ["EnumTextEffect.gsx", "messages.goose"],
                      "wasmSha256": hashlib.sha256(wasm.read_bytes()).hexdigest(),
                      "producerSha256": hashlib.sha256((out / "producer").read_bytes()).hexdigest()}
            (OUT / "sdk-state-frame-report.json").parent.mkdir(parents=True, exist_ok=True)
            (OUT / "sdk-state-frame-report.json").write_text(json.dumps(report, indent=2) + "\n")


if __name__ == "__main__":
    main()
