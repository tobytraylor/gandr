"""Focused native/Wasm proof for async-dependent latest owner projection."""
from pathlib import Path
import json
import os
import shutil
import subprocess
import tempfile
from contextlib import contextmanager
from html.parser import HTMLParser
import hashlib

ROOT = Path(__file__).resolve().parents[1]
TOOL = ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64"
GSXC = Path(os.environ.get("GANDR_GSXC", ROOT / "scripts/gsxc"))
ENV = dict(os.environ, GANDR_PROJECT_ROOT=str(ROOT), GANDR_REPO_ROOT=str(ROOT))
APP = (ROOT / "examples/async_latest/Component.gsx").read_text()
INLINE_APP = APP.replace('<Control value={latest(text)} disabled={latest(fastPositive)} />', '<input type="text" value={latest(text)} disabled={latest(fastPositive)} />')
INLINE_APP = INLINE_APP.replace('<PendingStatus fast={fast} fastPositive={fastPositive} id={id} />', '<><span class="pending-fast">{isPending(fast)}</span><span class="pending-positive">{isPending(fastPositive)}</span><span class="pending-id">{isPending(id)}</span></>')
MULTI_APP = APP.replace("fn App()", "fn Child()", 1) + "\nfn App(){return (<><Child/><Child/></>);}\n"
PROBE = r'''import std;
import async_signal_model;
import async_signal_model_owner;
import async_tasks from "../../packages/runtime/tasks";
namespace model=async_signal_model; namespace owner=async_signal_model_owner; namespace q=async_tasks;
fn gather(m:owner::Owner&,out:q::Work[>..]&) { out.clear();loop{let work,ok=owner::take_work(m);if !ok{break;}if work.kind==q::START{out.push(work);}} }
fn answer(m:owner::Owner&,work:q::Work){var bytes:u8[>..]=[];format(bytes,work.request.key);assert(owner::complete(m,work.ticket,200,bytes));}
fn answer_delta(m:owner::Owner&,work:q::Work,delta:i64){var bytes:u8[>..]=[];format(bytes,work.request.key+delta);assert(owner::complete(m,work.ticket,200,bytes));}
fn main(){
    var missing=owner::begin(); let preview=owner::latest_state(missing); assert((preview.ready & ((1 as u64)<<1))==0 && (preview.ready & ((1 as u64)<<2))==0 && (preview.ready & ((1 as u64)<<8))==0); missing.writes.mask=1; missing.writes.p0=23; let queued=missing.writes; assert(owner::stage(missing,0)==0 && missing.writes.mask==queued.mask && missing.writes.p0==23);
    var m=owner::begin();var work:q::Work[>..]=[];assert(owner::stage(m,0)==0&&m.writes.mask==0);gather(m,work);assert(work.len==4);for i in work.len{answer(m,work[i]);}assert(m.has_view&&m.published.v1==70&&m.published.v2==74);
    owner::stage(m,0);owner::flush(m);gather(m,work);assert(work.len==4);let stale=work[0].ticket;owner::stage(m,0);owner::flush(m);gather(m,work);assert(work.len==4&&!owner::complete(m,stale,200,"999"));answer_delta(m,work[0],100);answer_delta(m,work[1],100);
    assert(m.status==q::PENDING&&m.current.ready & (1 as u64)<<1 != 0&&m.current.ready & (1 as u64)<<2 == 0);assert((owner::pending_fields(m)&259)==0);
    owner::stage(m,0);assert(m.writes.mask!=0&&m.writes.p3==470&&m.writes.p4==74&&m.published.v3==0);
    answer(m,work[2]);answer(m,work[3]);assert(m.published.v3==0&&m.writes.p3==470&&m.writes.p4==74);owner::stage(m,1);assert(m.writes.p0==18&&m.writes.p3==470&&m.writes.p6==36);assert((owner::pending_fields(m)&259)==259);
    var replacement=owner::begin();gather(replacement,work);for i in work.len{answer(replacement,work[i]);}
    owner::stage(replacement,0);owner::flush(replacement);gather(replacement,work);assert(work.len==4);
    answer_delta(replacement,work[0],100);answer_delta(replacement,work[1],100);
    let retired=work[2].ticket;owner::stage(replacement,0);owner::flush(replacement);
    var cancellations:i64=0;var starts:i64=0;
    loop{let next,ok=owner::take_work(replacement);if !ok{break;}if next.kind==q::CANCEL_SCOPE&&next.ticket.owner==retired.owner{cancellations+=1;}if next.kind==q::START{starts+=1;}}
    assert(cancellations==1&&starts==4&&!owner::complete(replacement,retired,200,"999"));
    print("PASS async-dependent latest reads a ready fast result, retained settled sibling, source-write projection and source-only memo; cancellation drains before job reuse");
}'''


def client_proof(out, children=1):
    """Resume the authored component, then execute its generated event handlers."""
    image_probe = out / "image.goose"
    preamble = PROBE[:PROBE.index('fn main(){')].replace('../../packages/runtime/tasks', str(ROOT / 'packages/runtime/tasks'))
    image_probe.write_text('import os;\n' + preamble + f'''fn main() {{
    var m=owner::begin(); var work:q::Work[>..]=[];
    gather(m,work); assert(work.len=={4 * children});
    for i in work.len {{ answer(m,work[i]); }}
    assert(m.has_view && model::valid(m.published));
    let image:model::State[1]=[m.published];
    assert(write_file("{out / 'state.bin'}",to_bytes(image)));
    var html:u8[>..]=[]; model::html(html,m.published);
    assert(write_file("{out / 'initial.html'}",html));
}}
''')
    binary = out / "image"
    subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(binary), str(image_probe)], cwd=ROOT, env=ENV, check=True)
    subprocess.run([str(binary)], cwd=ROOT, env=ENV, check=True)

    class TextSpans(HTMLParser):
        def __init__(self):
            super().__init__()
            self.values = {}
            self.controls = {}
            self.status = {}
            self.status_nodes = set()
            self.status_values = {}
            self.class_stack = []
            self.text_stack = []
            self.current = None

        def handle_starttag(self, tag, attrs):
            attrs = dict(attrs)
            parent_class = self.class_stack[-1] if self.class_stack else None
            own_class = next((name for name in ("pending-fast", "pending-positive", "pending-id")
                              if name in (attrs.get("class") or "").split()), parent_class)
            self.class_stack.append(own_class)
            self.text_stack.append(attrs.get("data-gs-text"))
            if own_class and attrs.get("data-gs-text") is not None:
                node = attrs["data-gs-text"]
                if node not in self.status.get(own_class, []):
                    self.status.setdefault(own_class, []).append(node)
                self.status_nodes.add(node)
            if tag == "input" and attrs.get("data-gs-node") is not None:
                self.controls[attrs["data-gs-node"]] = {
                    "value": attrs.get("value", ""),
                    "disabled": "disabled" in attrs,
                }

        def handle_data(self, data):
            current = self.text_stack[-1] if self.text_stack else None
            current_class = self.class_stack[-1] if self.class_stack else None
            if current is not None and current not in self.status_nodes:
                self.values[current] = self.values.get(current, "") + data
            elif current is not None and current_class:
                self.status_values[current] = self.status_values.get(current, "") + data

        def handle_endtag(self, tag):
            if self.class_stack:
                self.class_stack.pop()
            if self.text_stack:
                self.text_stack.pop()

    parsed = TextSpans()
    parsed.feed((out / "initial.html").read_text())
    assert list(parsed.values.values()) == ["0"] * (3 * children), parsed.values
    assert parsed.controls and all(item == {"value": "seed", "disabled": True}
                                   for item in parsed.controls.values()), parsed.controls
    assert set(parsed.status) == {"pending-fast", "pending-positive", "pending-id"}, parsed.status
    assert all(len(ids) == children for ids in parsed.status.values()), parsed.status
    status_texts = {name: [parsed.status_values.get(node, "") for node in nodes]
                    for name, nodes in parsed.status.items()}
    (out / "initial.json").write_text(json.dumps({"texts": parsed.values, "controls": parsed.controls,
                                                   "status": parsed.status, "statusTexts": status_texts}))
    subprocess.run([str(TOOL / "bin/goosew"), str(out / "client.goose"), "--stdlib", str(TOOL / "stdlib-web"), "-O2", "--wasm-max-pages", "256", "-o", str(out / "client.wasm")], cwd=ROOT, env=ENV, check=True)
    subprocess.run(["node", str(ROOT / "tests/async_latest_client.mjs")], cwd=ROOT,
                   env={**ENV, "GANDR_ASYNC_LATEST_OUT": str(out)}, check=True)

def output_snapshot(root):
    return sorted((str(path.relative_to(root)), hashlib.sha256(path.read_bytes()).hexdigest())
                  for path in root.rglob("*") if path.is_file())

@contextmanager
def proof_directory():
    requested = os.environ.get("GANDR_ASYNC_LATEST_OUT")
    name = Path(requested) if requested else Path(tempfile.mkdtemp(prefix="gandr-async-latest-", dir=ROOT / "build"))
    name.mkdir(parents=True, exist_ok=True)
    try:
        yield name
    except BaseException:
        print(f"Retained failed async latest artifacts: {name}", flush=True)
        raise
    else:
        if requested is None:
            shutil.rmtree(name)


with proof_directory() as name:
    out = Path(name)
    functions = ROOT / "examples/async/Parallel.gsx"
    support = ROOT / "examples/async/signal-capabilities.goose"
    source = Path(name) / "App.gsx"; source.write_text(INLINE_APP)
    subprocess.run([str(GSXC), str(source), "--async-view", "--functions", str(functions), "--support", str(support), "--namespace", "async_signal_model", "--out", str(out)], cwd=ROOT, env=ENV, check=True)
    bad_source = Path(name) / "latest-text-negative.gsx"
    bad_source.write_text(APP.replace('<Control value={latest(text)} disabled={latest(fastPositive)} />', '<p>{latest(text)}</p>'))
    before_negative = output_snapshot(out)
    bad = subprocess.run([str(GSXC), str(bad_source), "--async-view", "--functions", str(functions), "--support", str(support), "--namespace", "async_signal_model", "--out", str(out), "--diagnostics", "json"], cwd=ROOT, env=ENV, text=True, capture_output=True)
    assert bad.returncode != 0, bad.stdout + bad.stderr
    diagnostic = json.loads(bad.stdout)
    assert diagnostic["message"] == "latest(...) is only supported as a direct value of an async control", diagnostic
    assert diagnostic["location"]["file"].endswith("latest-text-negative.gsx"), diagnostic
    assert "latest(text)" in diagnostic["excerpt"]["text"], diagnostic
    assert output_snapshot(out) == before_negative
    pending_source = Path(name) / "is-pending-event-negative.gsx"
    pending_source.write_text(APP.replace("text = \"next\";", "pendingSink = isPending(fast);").replace("signal fastPositive = fast > 0;", "signal fastPositive = fast > 0; signal pendingSink = false;"))
    before_pending_negative = output_snapshot(out)
    pending_bad = subprocess.run([str(GSXC), str(pending_source), "--async-view", "--functions", str(functions), "--support", str(support), "--namespace", "async_signal_model", "--out", str(out), "--diagnostics", "json"], cwd=ROOT, env=ENV, text=True, capture_output=True)
    assert pending_bad.returncode != 0, pending_bad.stdout + pending_bad.stderr
    pending_diagnostic = json.loads(pending_bad.stdout)
    assert pending_diagnostic["message"] == "isPending(async) is not available in event expressions in this slice", pending_diagnostic
    assert pending_diagnostic["location"]["file"].endswith("is-pending-event-negative.gsx"), pending_diagnostic
    assert "isPending(fast)" in pending_diagnostic["excerpt"]["text"], pending_diagnostic
    assert output_snapshot(out) == before_pending_negative
    probe = out / "conformance.goose"; probe.write_text(PROBE.replace('../../packages/runtime/tasks', str(ROOT / 'packages/runtime/tasks')))
    native = out / "conformance"
    subprocess.run([str(ROOT / "scripts/goose"), "build", "--debug", "-o", str(native), str(probe)], cwd=ROOT, env=ENV, check=True)
    run = subprocess.run([str(native)], cwd=ROOT, text=True, capture_output=True)
    assert run.returncode == 0, run.stderr + run.stdout
    assert "PASS async-dependent latest" in run.stdout
    (out / "native.txt").write_text(run.stdout)
    wasm = out / "conformance.wasm"
    subprocess.run([str(TOOL / "bin/goosew"), str(probe), "--stdlib", str(TOOL / "stdlib-web"), "-O2", "--wasm-max-pages", "256", "-o", str(wasm)], cwd=ROOT, env=ENV, check=True)
    assert wasm.read_bytes()[:4] == b"\0asm"
    subprocess.run(["node", str(ROOT / "tests/async_latest.mjs")], cwd=ROOT, env={**ENV, "GANDR_ASYNC_LATEST_OUT": str(out)}, check=True)
    client_proof(out)
    multi = Path(name) / "multi"; multi.mkdir()
    multi_source = multi / "App.gsx"; multi_source.write_text(MULTI_APP)
    subprocess.run([str(GSXC), str(multi_source), "--async-view", "--functions", str(functions), "--support", str(support), "--namespace", "async_signal_model", "--out", str(multi)], cwd=ROOT, env=ENV, check=True)
    assert "stage_projected" in (multi / "async_signal_model_owner.goose").read_text()
    subprocess.run([str(ROOT / "scripts/goose"), "check", str(multi / "async_signal_model_owner.goose")], cwd=ROOT, env=ENV, check=True)
    client_proof(multi, children=2)
subprocess.run(["node", str(ROOT / "tests/async_latest_js.mjs")], cwd=ROOT, check=True)
print("PASS async-dependent latest native/Wasm owner parity and generated single/multi-instance clients")
