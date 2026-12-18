namespace resume_server;
import std;
import os;
import base64;
import resume_state;

fn escaped(out: u8[>..]&, text: const u8[:]) {
    for c in text {
        if c == '&' { out.append("&amp;"); }
        else if c == '<' { out.append("&lt;"); }
        else if c == '>' { out.append("&gt;"); }
        else if c == '"' { out.append("&quot;"); }
        else { out.push(c); }
    }
}

fn page(out: u8[>..]&) {
    let snapshots: resume_state::Snapshot[1]     = [resume_state::initial()];
    let s:         const resume_state::Snapshot& = snapshots[0];
    assert(resume_state::valid(s));
    out.append("""<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Goose binary resumption</title><link rel="stylesheet" href="/style.css"><main><header><span class="eyebrow">GOOSE / BINARY RESUMPTION</span><span id="resume-status" class="badge">Server HTML; waiting for Wasm</span></header><h1>HTML first. State as bytes.</h1><p class="intro">The counter and list below were rendered by native Goose. Wasm resumes their state without rebuilding them.</p><section id="resume-view" class="panel"><div class="counter"><div><h2>Server-rendered counter</h2><p>Initial value comes from the binary snapshot.</p></div><div class="counter-control"><strong id="resume-count">""");
    format(out, s.count);
    out.append("""</strong><button id="resume-increment">Increment</button></div></div><h2 style="margin-top:28px">Server-rendered list</h2><ul id="resume-items">""");
    for i in s.item_count {
        let item: const resume_state::Item& = s.items[i];
        format(out, "<li data-item-id=\"", item.id, "\"><span>");
        escaped(out, item.label[..item.label_len]);
        format(out, "</span> <strong>× ", item.quantity, "</strong></li>");
    }
    out.append("""</ul><button id="resume-add">Add item</button><p style="margin-top:24px"><label for="resume-note">Try typing here while Wasm loads</label></p><input id="resume-note" value="Server value" style="margin-top:8px;padding:12px;border:1px solid #cedac7;border-radius:8px;font:inherit;max-width:100%"></section><section class="panel"><h2>Transfer evidence</h2><p id="resume-evidence">Binary state is embedded in this HTML. No extra data request is needed.</p></section><footer><a href="/">Concurrent-request prototype</a> · Application state and mutations run in Goose.</footer></main><script id="goose-state" type="application/octet-stream" data-schema="goose-resume-v1" data-encoding="base64">""");
    base64::encode(out, bytes_of(snapshots));
    out.append("</script><script type=\"module\" src=\"/resume-bridge.js\"></script></html>");
}

fn image(out: u8[>..]&) {
    let snapshots: resume_state::Snapshot[1] = [resume_state::initial()];
    out.append(bytes_of(snapshots));
}
