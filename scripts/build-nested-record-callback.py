#!/usr/bin/env python3
"""Build the bounded nested-record component callback example."""
from pathlib import Path
import shutil, subprocess

ROOT=Path(__file__).resolve().parents[1]; OUT=ROOT/'build/nested-record-callback'; OUT.mkdir(parents=True,exist_ok=True); (ROOT/'build/public').mkdir(parents=True,exist_ok=True)
subprocess.run([str(ROOT/'scripts/gsxc'),'examples/components/NestedRecordCallback.gsx','--namespace','nested_record_callback_model','--out',str(OUT)],cwd=ROOT,check=True)
page=(ROOT/'examples/text/page.goose.in').read_text().replace('__MODEL__','nested_record_callback_model').replace('__SLUG__','nested-record-callback').replace('Gandr text example','Gandr nested record callback example')
(OUT/'nested_record_callback_model_page.goose').write_text(page)
(OUT/'conformance.goose').write_text('''import std;
import os;
import nested_record_callback_model;
fn main() {
    var state=nested_record_callback_model::initial(); var html:u8[>..]=[];
    nested_record_callback_model::html(html,state); assert(find(html,"Denver")>=0 && find(html,"false")>=0 && find(html,"data-gs-text=\\\"2\\\">0</span>")>=0);
    var initial:nested_record_callback_model::State[1]=[state]; assert(write_file("build/nested-record-callback/initial.bin",to_bytes(initial))); assert(write_file("build/nested-record-callback/initial.html",html));
    var writes=nested_record_callback_model::Writes{};
    assert(nested_record_callback_model::stage(state,writes,0,nested_record_callback_model::commit)!=0);
    assert(state.v0.address.active==0 && state.v0.address.visits==0 && writes.mask!=0);
    nested_record_callback_model::commit(state,writes);
    html.clear(); nested_record_callback_model::html(html,state);
    assert(find(html,"Boulder")>=0 && find(html,"true")>=0 && find(html,"data-gs-text=\\\"2\\\">1</span>")>=0);
    var updated:nested_record_callback_model::State[1]=[state]; assert(write_file("build/nested-record-callback/update.bin",to_bytes(updated))); assert(write_file("build/nested-record-callback/update.html",html));
    var repeat=nested_record_callback_model::Writes{};
    assert(nested_record_callback_model::stage(state,repeat,1,nested_record_callback_model::commit)==0 && repeat.mask==0);
    nested_record_callback_model::commit(state,repeat); var repeated:nested_record_callback_model::State[1]=[state]; assert(write_file("build/nested-record-callback/repeat.bin",to_bytes(repeated)));
    print("PASS nested record callback stages then commits Boulder true 1 and repeat is a no-op");
}
''')
native=OUT/'conformance'; subprocess.run([str(ROOT/'scripts/goose'),'build','--debug','-o',str(native),str(OUT/'conformance.goose')],cwd=ROOT,check=True); output=subprocess.check_output([str(native)],cwd=ROOT,text=True); (OUT/'native-output.txt').write_text(output); print(output,end='')
tool=ROOT/'.tools/goose-to-wasm-v2026.6-10-linux-x64'; subprocess.run([str(tool/'bin/goosew'),str(OUT/'client.goose'),'--stdlib',str(tool/'stdlib-web'),'-O2','--wasm-max-pages','256','-o',str(ROOT/'build/public/nested-record-callback.wasm')],cwd=ROOT,check=True)
shutil.copy2(ROOT/'build/public/nested-record-callback.wasm',OUT/'client.wasm')
