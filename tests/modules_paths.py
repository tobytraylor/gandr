"""B280: relative/absolute GSX module coordinates retain one package identity."""
from pathlib import Path
import os, shutil, subprocess
ROOT=Path(__file__).resolve().parents[1]
case=ROOT/'build/modules-paths'; shutil.rmtree(case,ignore_errors=True); (case/'pkg').mkdir(parents=True)
(case/'pkg/messages.goose').write_text('namespace messages; enum Locale { en, es } fn identity(locale: Locale) -> i64 { return 1; }\n')
(case/'App.gsx').write_text('import messages from "pkg"; fn Picker(locale: messages::Locale){ return <p>{messages::identity(locale)}</p>; } fn App(){ signal locale=messages::Locale.en; return <Picker locale={locale}/>; }\n')
source_rel='build/modules-paths/App.gsx'; output_rel='build/modules-paths/out-rel'; source_abs=str(case/'App.gsx'); output_abs=str(case/'out-abs')
combos=[(source_rel,'build/modules-paths/out-rel-0'),(source_rel,output_abs),(source_abs,'build/modules-paths/out-rel-2'),(source_abs,output_abs)]
for i,(source,out) in enumerate(combos):
    target=ROOT/out if not out.startswith('/') else Path(out)
    shutil.rmtree(target,ignore_errors=True)
    subprocess.run([str(ROOT/'scripts/gsxc'),source,'--namespace',f'modules_case_{i}','--out',out],cwd=ROOT,check=True)
    model=target/f'modules_case_{i}.goose'
    text=model.read_text(); line=next(x for x in text.splitlines() if x.startswith('import messages from'))
    import_path=line.split('"')[1]; resolved=(target/import_path).resolve()
    assert resolved == (case/'pkg').resolve(), (line,resolved)
    package_relative=os.path.relpath(case/'pkg',target)
    runner=target/'conformance.goose'
    runner.write_text(f'import std;\nimport messages from "{package_relative}";\nimport modules_case_{i};\nfn main(){{ let s=modules_case_{i}::initial(); assert(modules_case_{i}::valid(s)); var html:u8[>..]=[]; modules_case_{i}::html(html,s); assert(find(html,"1")>=0); print("PASS generated module {i}"); }}\n')
    subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','-o',str(target/'native'),str(runner)],cwd=ROOT,check=True)
    subprocess.run([str(target/'native')],cwd=ROOT,check=True)
    tool=ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64'
    subprocess.run([str(tool/'bin/goosew'),str(runner),'--stdlib',str(tool/'stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(target/'module.wasm')],cwd=ROOT,check=True)
    subprocess.run([str(tool/'bin/goosew'),str(target/'client.goose'),'--stdlib',str(tool/'stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(target/'client.wasm')],cwd=ROOT,check=True)
print('PASS four relative/absolute source-output module coordinates preserve package identity and native/Wasm compilation')
