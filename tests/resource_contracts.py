#!/usr/bin/env python3
from pathlib import Path
import shutil
import json, os, subprocess
root=Path(__file__).resolve().parents[1]; out=root/'build/resource-contracts'; out.mkdir(parents=True,exist_ok=True)
env=os.environ|{'GANDR_TEST_RESULTS_DIR':str(root/'build'),'GANDR_REPO_ROOT':str(root)}
native=out/'native'; subprocess.run([str(root/'scripts/goose'),'build','--debug','-o',str(native),'tests/resource_contracts.goose'],cwd=root,env=env,check=True)
run=subprocess.run([str(native)],cwd=root,env=env,text=True,capture_output=True,check=True); assert 'resource contract analysis ok' in run.stdout
tool=root/'.tools/goose-to-wasm-v2026.6-10-linux-x64'; wasm=out/'resource-contracts.wasm'
subprocess.run([str(tool/'bin/goosew'),'tests/resource_contracts.goose','--stdlib',str(tool/'stdlib-web'),'-O2','--wasm-max-pages','64','-o',str(wasm)],cwd=root,env=env,check=True)
subprocess.run(['node','tests/resource_contracts.mjs'],cwd=root,env=env,check=True)
analysis=out/'analysis-native'; subprocess.run([str(root/'scripts/goose'),'build','--debug','-o',str(analysis),'tests/resource_analysis_compile.goose'],cwd=root,env=env,check=True)
assert 'resource AST analysis module linked' in subprocess.run([str(analysis)],cwd=root,env=env,text=True,capture_output=True,check=True).stdout
analysis_wasm=out/'analysis.wasm'; subprocess.run([str(tool/'bin'/'goosew'),'tests/resource_analysis_compile.goose','--stdlib',str(tool/'stdlib-web'),'-O2','--wasm-max-pages','128','-o',str(analysis_wasm)],cwd=root,env=env,check=True)
subprocess.run(['node','tests/resource_analysis_compile.mjs'],cwd=root,env=env|{'RESOURCE_ANALYSIS_WASM':str(analysis_wasm)},check=True)
fixture=root/'tests/fixtures/resource-contract/App.gsx'; generated=out/'gsx'; generated.mkdir(exist_ok=True)
subprocess.run([str(root/'scripts/gsxc'),str(fixture),'--out',str(generated),'--root','App'],cwd=root,env=env,check=True)
assert (generated/'client.goose').exists()
client_wasm=out/'client.wasm'; subprocess.run([str(tool/'bin/goosew'),str(generated/'client.goose'),'--stdlib',str(tool/'stdlib-web'),'-O2','--wasm-max-pages','128','-o',str(client_wasm)],cwd=generated,env=env,check=True)
abandon=out/'abandon'; subprocess.run([str(root/'scripts/gsxc'),str(root/'tests/fixtures/resource-contract/Abandon.gsx'),'--out',str(abandon),'--root','App'],cwd=root,env=env,check=True)
shutil.copy2(abandon/'solid_model.goose', abandon/'model.goose')
abandon_harness=out/'abandon-conformance.goose'; abandon_harness.write_text('import std; import http from "../../tests/fixtures/resource-contract"; import solid_model from "./abandon"; fn main() { var html:u8[>..]=[]; http::close_result=false; assert(!solid_model::render(html)); assert(http::closes==1); print("abandoned resource cleanup failure reached SSR owner"); }\n')
abandon_native=out/'abandon-conformance'; subprocess.run([str(root/'scripts/goose'),'build','--debug','-o',str(abandon_native),str(abandon_harness)],cwd=root,env=env,check=True)
assert 'abandoned resource cleanup failure reached SSR owner' in subprocess.run([str(abandon_native)],cwd=root,env=env,text=True,capture_output=True,check=True).stdout
multi=out/'multi'; shutil.rmtree(multi, ignore_errors=True); subprocess.run([str(root/'scripts/gsxc'),str(root/'tests/fixtures/resource-contract/Multi.gsx'),'--out',str(multi),'--root','App','--namespace','multi_model'],cwd=root,env=env,check=True)
multi_model=multi/'multi_model.goose'; multi_harness=multi/'conformance.goose'; multi_harness.write_text('import std; import multi_model from "."; import multi from "../../../tests/fixtures/resource-contract"; fn main() { var html:u8[>..]=[]; assert(!multi_model::render(html)); print("resource cleanup reverse order and all releases attempted"); }\n')
multi_native=out/'multi-conformance'; subprocess.run([str(root/'scripts/goose'),'build','--debug','-o',str(multi_native),str(multi_harness)],cwd=multi,env=env,check=True)
assert 'resource cleanup reverse order and all releases attempted' in subprocess.run([str(multi_native)],cwd=root,env=env,text=True,capture_output=True,check=True).stdout
conformance=out/'generated-conformance'; subprocess.run([str(root/'scripts/goose'),'build','--debug','-o',str(conformance),'tests/resource_contract_conformance.goose'],cwd=root,env=env,check=True)
native_conformance=subprocess.run([str(conformance)],cwd=root,env=env,text=True,capture_output=True,check=True).stdout
assert 'successful consumption does not invoke cleanup' in native_conformance and 'generated SSR scope cleanup hook ran' in native_conformance
generated_wasm=out/'generated-conformance.wasm'; subprocess.run([str(tool/'bin/goosew'),'tests/resource_contract_conformance.goose','--stdlib',str(tool/'stdlib-web'),'-O2','--wasm-max-pages','128','-o',str(generated_wasm)],cwd=root,env=env,check=True)
subprocess.run(['node','tests/resource_contract_conformance.mjs'],cwd=root,env=env,check=True)
bad=out/'bad'; failed=subprocess.run([str(root/'scripts/gsxc'),str(root/'tests/fixtures/resource-contract/Bad.gsx'),'--out',str(bad),'--root','App'],cwd=root,env=env,text=True,capture_output=True); assert failed.returncode != 0 and 'resource contract analysis rejected' in failed.stderr
duplicate_issuer=out/'duplicate-issuer'; duplicate=subprocess.run([str(root/'scripts/gsxc'),str(root/'tests/fixtures/resource-contract/DuplicateIssuer.gsx'),'--out',str(duplicate_issuer),'--root','App'],cwd=root,env=env,text=True,capture_output=True)
assert duplicate.returncode != 0
assert 'duplicate zero-argument resource issuer operation' in duplicate.stderr
assert 'http::response_body' in duplicate.stderr and 'FirstBody' in duplicate.stderr and 'SecondBody' in duplicate.stderr
assert 'use distinct issuer adapter operations' in duplicate.stderr, duplicate.stderr
interactive=out/'interactive'; rejected=subprocess.run([str(root/'scripts/gsxc'),str(root/'tests/fixtures/resource-contract/Interactive.gsx'),'--out',str(interactive),'--root','App'],cwd=root,env=env,text=True,capture_output=True); assert rejected.returncode != 0 and 'server-only' in rejected.stderr
bad_result=out/'bad-result'; rejected_result=subprocess.run([str(root/'scripts/gsxc'),str(root/'tests/fixtures/resource-contract/BadResult.gsx'),'--out',str(bad_result),'--root','App'],cwd=root,env=env,text=True,capture_output=True); assert rejected_result.returncode != 0 and 'only i64 or bool results' in rejected_result.stderr
# Unused contracts do not acquire adapters or disable ordinary client state.
unused=out/'unused'; subprocess.run([str(root/'scripts/gsxc'),str(root/'tests/fixtures/resource-contract/Unused.gsx'),'--out',str(unused),'--root','App'],cwd=root,env=env,check=True)
assert 'const CLIENT_SUPPORTED: bool = true' in (unused/'solid_model.goose').read_text()
assert 'import http' not in (unused/'solid_model.goose').read_text()
unused_wasm=out/'unused.wasm'; subprocess.run([str(tool/'bin/goosew'),str(unused/'client.goose'),'--stdlib',str(tool/'stdlib-web'),'-O2','--wasm-max-pages','128','-o',str(unused_wasm)],cwd=root,env=env,check=True)
raw_text=out/'raw-text'; raw=subprocess.run([str(root/'scripts/gsxc'),str(root/'tests/fixtures/resource-contract/RawText.gsx'),'--out',str(raw_text),'--root','App'],cwd=root,env=env,text=True,capture_output=True); assert raw.returncode == 0, raw.stderr
# Contracts reject mismatched nominal metadata before lowering adapter calls.
metadata=out/'bad-metadata'; metadata.mkdir(exist_ok=True)
canonical=(root/'tests/fixtures/resource-contract/App.gsx').read_text().replace('"./http"','"../../../tests/fixtures/resource-contract/http"')
for label,source in [('issuer-parameter',canonical.replace('response_body() -> ResponseBody','response_body(ResponseBody) -> ResponseBody')),('consume-parameter',canonical.replace('read(ResponseBody)','read(OtherBody)')),('long-name',canonical.replace('ResponseBody','R'*64))]:
    input_file=metadata/(label+'.gsx'); input_file.write_text(source)
    rejected=subprocess.run([str(root/'scripts/gsxc'),str(input_file),'--out',str(metadata/label),'--root','App'],cwd=root,env=env,text=True,capture_output=True)
    assert rejected.returncode != 0 and ('declared resource type' in rejected.stderr or 'shorter than 64' in rejected.stderr), rejected.stderr
# Real parsed GSX safety cases: conditional ownership is rejected rather than
# silently treating a branch-local consume or alias as definitely consumed.
branch_cases = {
    'branch-consume': canonical.replace(
        '    let text = http::read(alias);\n    return <p>{text}</p>;',
        '    let text = true ? http::read(alias): 0;\n    return <p>branch</p>;'),
    'branch-alias': canonical.replace(
        '    let text = http::read(alias);',
        '    let nested = true ? body: body;\n    let text = http::read(nested);'),
    'branch-issuer': canonical.replace(
        '    let body = http::response_body();',
        '    let body = true ? http::response_body(): http::response_body();'),
}
for label, source in branch_cases.items():
    input_file = metadata / (label + '.gsx'); input_file.write_text(source)
    rejected = subprocess.run([str(root/'scripts/gsxc'), str(input_file), '--out', str(metadata/label), '--root', 'App'],
                              cwd=root, env=env, text=True, capture_output=True)
    expected = ('conditional or composed use is unsupported'
                if label in ('branch-consume', 'branch-issuer') else 'resource handle escapes its synchronous owner')
    assert rejected.returncode != 0 and expected in rejected.stderr, (label, rejected.stderr)
    json_rejected = subprocess.run([str(root/'scripts/gsxc'), str(input_file), '--out', str(metadata/(label + '-json')),
                                    '--root', 'App', '--diagnostics', 'json'],
                                   cwd=root, env=env, text=True, capture_output=True)
    assert json_rejected.returncode != 0, label
    diagnostic = json.loads(json_rejected.stdout)
    assert expected in diagnostic['message'], (label, diagnostic)
    location = diagnostic['location']
    assert Path(location['file']).resolve() == input_file.resolve(), (label, location)
    source_line = source.splitlines()[location['line'] - 1]
    assert diagnostic['excerpt']['text'] == source_line, (label, diagnostic)
    token = {'branch-consume': 'http::read', 'branch-issuer': 'http::response_body', 'branch-alias': 'body'}[label]
    assert source_line[location['column'] - 1:].startswith(token), (label, diagnostic)
# Resource analysis must preserve the authored location when the invalid
# operation belongs to an included GSX component rather than the root page.
imported = metadata / 'imported-child'; imported.mkdir(exist_ok=True)
imported_http = imported / 'http.goose'; imported_http.write_text((root / 'tests/fixtures/resource-contract/http.goose').read_text())
imported_child = imported / 'Child.gsx'; imported_child.write_text('''import http from "./http";
resource ResponseBody {
    issuer http::response_body() -> ResponseBody;
    consume http::read(ResponseBody) -> i64;
    cleanup http::close(ResponseBody) -> bool;
}
fn Child() {
    let body = http::response_body();
    let alias = body;
    let first = http::read(alias);
    let second = http::read(body);
    return <p>{second}</p>;
}
''')
imported_root = imported / 'App.gsx'; imported_root.write_text('fn App() { return <main><Child /></main>; }\n')
imported_out = imported / 'out'; sentinel = imported_out / 'sentinel'; imported_out.mkdir(exist_ok=True); sentinel.write_text('retain')
imported_before = {p.relative_to(imported_out): p.read_bytes() for p in imported_out.rglob('*') if p.is_file()}
imported_result = subprocess.run([str(root/'scripts/gsxc'), str(imported_root), '--include', str(imported_child), '--out', str(imported_out), '--root', 'App', '--diagnostics', 'json'], cwd=root, env=env, text=True, capture_output=True)
assert imported_result.returncode != 0, imported_result.stderr
imported_diagnostic = json.loads(imported_result.stdout)
assert imported_diagnostic['message'] == 'resource contract analysis rejected ResponseBody: resource handle is already consumed (code 3)', imported_diagnostic
assert Path(imported_diagnostic['location']['file']).resolve() == imported_child.resolve(), imported_diagnostic
assert imported_diagnostic['location']['line'] == 11, imported_diagnostic
assert imported_diagnostic['excerpt']['text'] == '    let second = http::read(body);', imported_diagnostic
assert imported_diagnostic['excerpt']['text'][imported_diagnostic['location']['column'] - 1:].startswith('http::read'), imported_diagnostic
assert {p.relative_to(imported_out): p.read_bytes() for p in imported_out.rglob('*') if p.is_file()} == imported_before
assert imported_diagnostic['excerpt']['caretColumn'] == imported_diagnostic['location']['column']
# Resource-looking words in raw markup are not resource occurrences and must
# not trigger a source-text heuristic.
hidden = metadata / 'hidden-raw-text.gsx'
hidden.write_text(canonical.replace('    let text = http::read(alias);\n    return <p>{text}</p>;',
                                    '    let text = http::read(alias);\n    return <p>resource http::read(body) ResponseBody</p>;'))
hidden_out = metadata / 'hidden-raw-text'
hidden_run = subprocess.run([str(root/'scripts/gsxc'), str(hidden), '--out', str(hidden_out), '--root', 'App'],
                            cwd=root, env=env, text=True, capture_output=True)
assert hidden_run.returncode == 0, hidden_run.stderr
# Compile and execute the exact public documentation example.
public=out/'public'; subprocess.run([str(root/'scripts/gsxc'),str(root/'examples/resources/ResponseBody.gsx'),'--out',str(public),'--root','App','--namespace','public_resource_model'],cwd=root,env=env,check=True)
(public/'proof.goose').write_text('import std; import body_adapter from "../../../examples/resources"; import public_resource_model; fn main(){var html:u8[>..]=[]; assert(public_resource_model::render(html)); assert(find(html,"Body value: ")>=0 && find(html,">42</span>")>=0); print("public resource example ran");}\n')
public_native=public/'proof'; subprocess.run([str(root/'scripts/goose'),'build','--debug','-o',str(public_native),str(public/'proof.goose')],cwd=root,env=env,check=True)
assert 'public resource example ran' in subprocess.check_output([str(public_native)],cwd=root,env=env,text=True)
cycle=out/'native-cycle'; shutil.rmtree(cycle, ignore_errors=True); (cycle/'routes/helper/a').mkdir(parents=True); (cycle/'routes/helper/b').mkdir(parents=True)
(cycle/'routes/http.goose').write_text('namespace http; import a from "./helper/a"; fn open() -> i64 { return 1; } fn read(v:i64) -> i64 { return a::value(); } fn close(v:i64) -> bool { return true; }\n')
(cycle/'routes/helper/a/a.goose').write_text('namespace a; import b from "../b"; fn value() -> i64 { return b::value(); }\n')
(cycle/'routes/helper/b/b.goose').write_text('namespace b; import a from "../a"; fn value() -> i64 { return 1; }\n')
(cycle/'routes/App.gsx').write_text('import http from "./http"; resource R { issuer http::open() -> R; consume http::read(R) -> i64; cleanup http::close(R) -> bool; } fn App() { let r=http::open(); return <p>cycle</p>; }\n')
cycle_out=cycle/'out'; cycle_failed=subprocess.run([str(root/'scripts/gsxc'),str(cycle/'routes/App.gsx'),'--out',str(cycle_out),'--root','App'],cwd=root,env=env,text=True,capture_output=True); assert cycle_failed.returncode != 0 and 'cyclic native adapter helper import' in cycle_failed.stderr
# Reusing a loaded package must still check native/portable roles and aliases.
role=out/'native-role'; shutil.rmtree(role,ignore_errors=True); (role/'helper').mkdir(parents=True)
(role/'helper/helper.goose').write_text('namespace helper; import std; fn value() -> i64 { return 42; }\n')
(role/'http.goose').write_text('namespace http; import helper from "./helper"; fn open() -> i64 { return 1; } fn read(v:i64) -> i64 { return helper::value(); } fn close(v:i64) -> bool { return true; }\n')
contract='resource R { issuer http::open() -> R; consume http::read(R) -> i64; cleanup http::close(R) -> bool; } fn App() { let r=http::open(); let v=http::read(r); return <p>{v}</p>; }'
for label,imports,code in [
    ('portable-first','import helper from "./helper"; import http from "./http";','GANDR-M022'),
    ('native-first','import http from "./http"; import helper from "./helper";','GANDR-M022'),
    ('alias-conflict','import http from "./http"; import other from "./helper/helper.goose";','GANDR-M020'),
]:
    input_file=role/(label+'.gsx'); input_file.write_text(imports+contract)
    failed_role=subprocess.run([str(root/'scripts/gsxc'),str(input_file),'--out',str(role/label),'--root','App','--diagnostics','json'],cwd=root,env=env,text=True,capture_output=True)
    assert failed_role.returncode != 0 and code in failed_role.stdout, (label,failed_role.stdout,failed_role.stderr)
boolean=out/'boolean'; subprocess.run([str(root/'scripts/gsxc'),str(root/'tests/fixtures/resource-contract/Bool.gsx'),'--out',str(boolean),'--root','App','--namespace','bool_model'],cwd=root,env=env,check=True)
boolean_harness=boolean/'conformance.goose'; boolean_harness.write_text('import std; import bool_model from "."; import bool_adapter from "../../../tests/fixtures/resource-contract"; fn main() { var html:u8[>..]=[]; assert(bool_model::render(html)); assert(find(html,"true")>=0 && find(html,"false")>=0); assert(bool_adapter::closes == 0); print("bool resource consume preserves typed true/false semantics"); }\n')
boolean_native=out/'boolean-conformance'; subprocess.run([str(root/'scripts/goose'),'build','--debug','-o',str(boolean_native),str(boolean_harness)],cwd=boolean,env=env,check=True)
assert 'bool resource consume preserves typed true/false semantics' in subprocess.run([str(boolean_native)],cwd=boolean,env=env,text=True,capture_output=True,check=True).stdout
boolean_false=out/'boolean-false'; subprocess.run([str(root/'scripts/gsxc'),str(root/'tests/fixtures/resource-contract/BoolFalse.gsx'),'--out',str(boolean_false),'--root','App','--namespace','bool_false_model'],cwd=root,env=env,check=True)
boolean_false_harness=boolean_false/'conformance.goose'; boolean_false_harness.write_text('import std; import bool_false_model from "."; import bool_false_adapter from "../../../tests/fixtures/resource-contract"; fn main() { var html:u8[>..]=[]; assert(bool_false_model::render(html)); assert(find(html,"false")>=0 && find(html,"true")>=0); assert(bool_false_adapter::closes == 0); print("bool resource consume preserves typed false/true semantics"); }\n')
boolean_false_native=out/'boolean-false-conformance'; subprocess.run([str(root/'scripts/goose'),'build','--debug','-o',str(boolean_false_native),str(boolean_false_harness)],cwd=boolean_false,env=env,check=True)
assert 'bool resource consume preserves typed false/true semantics' in subprocess.run([str(boolean_false_native)],cwd=boolean_false,env=env,text=True,capture_output=True,check=True).stdout
print(run.stdout.strip()); print(f'wasm-bytes: {wasm.stat().st_size}')
