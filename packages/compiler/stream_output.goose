// Typed initial-output producers captured from authored GSX, never from HTML.
namespace stream_output_compiler;
import std;
import common;

fn tag(name: gs::Text) -> const u8[] {
    if gs::eq(name, "main") { return "r::MAIN"; }
    if gs::eq(name, "section") { return "r::SECTION"; }
    if gs::eq(name, "h1") { return "r::H1"; }
    if gs::eq(name, "p") { return "r::P"; }
    if gs::eq(name, "footer") { return "r::FOOTER"; }
    return "r::DIV";
}
fn parent(index: i64) -> i64 {
    var p = gs::stream_nodes[index].parent;
    while p >= 0 && gs::stream_nodes[p].kind != gs::STREAM_OPEN && gs::stream_nodes[p].kind != gs::STREAM_LEAF { p = gs::stream_nodes[p].parent; }
    return p;
}
// The runtime already escapes and wraps a typed leaf in a single packet.
// Keep structural children, Loading scopes and component boundaries intact.
fn fold_literal_leaves() -> i64 {
    var folded: i64 = 0;
    for node, i in gs::stream_nodes {
        if node.kind != gs::STREAM_OPEN || gs::eq(node.tag, "Loading") { continue; }
        var literal: u8[>..] = [];
        var leaf = true;
        for child in gs::stream_nodes {
            if child.parent != i { continue; }
            if child.kind != gs::STREAM_TEXT || child.text.len > 128 - literal.len { leaf = false; break; }
            literal.append(gs::view(child.text));
        }
        if leaf {
            gs::stream_nodes[i].kind = gs::STREAM_LEAF;
            gs::stream_nodes[i].text = gs::store(literal);
            folded++;
        }
    }
    return folded;
}
fn accepted(out: u8[>..]&) {
    out.append(" if result==r::OK {f.pc++;r::wake(rt,h);} else if result!=r::BLOCKED {r::fail(rt,h,result);} return; }\n");
}
fn children(out: u8[>..]&, index: i64) {
    if index >= 0 && gs::eq(gs::stream_nodes[index].tag, "Loading") && gs::stream_nodes[index].deps != 0 {
        format(out, "if (s.ready & ", gs::stream_nodes[index].deps, ")!=", gs::stream_nodes[index].deps, " { return; }\n");
    }
    var position: i64 = 0;
    for node, i in gs::stream_nodes {
        if parent(i) != index { continue; }
        if node.kind == gs::STREAM_TEXT || node.kind == gs::STREAM_LEAF {
            format(out, "    if f.pc==", position, " {let result=r::emit(rt,h,r::text(", gs::view(gs::quoted(node.text)));
            if node.kind == gs::STREAM_LEAF { format(out, ",", tag(node.tag)); }
            out.append("));");
        } else if node.kind == gs::STREAM_OPEN || node.kind == gs::STREAM_VALUE {
            format(out, "    if f.pc==", position, " {");
            out.append("let result=r::emit(rt,h,r::child(context.handles["); format(out, i, "]");
            if node.kind == gs::STREAM_OPEN && !gs::eq(node.tag, "Loading") { format(out, ",", tag(node.tag)); }
            out.append("));");
        } else { continue; }
        accepted(out); position++;
    }
    format(out, "    if f.pc>=", position, " {");
    // The readiness mask gates admission of the boundary child. Once that
    // child handle is attached, mark the boundary complete immediately so
    // the renderer never emits a fallback after beginning the real subtree.
    // Descendants retain their own lifetimes and are drained by the renderer.
    out.append("r::finish(rt,h);");
    out.append("} return;\n");
}
fn emit(module: gs::Text) -> u8[>..] {
    var root: u8[>..] = [];
    if !env("GANDR_PROJECT_ROOT", root) { gs::fail("--stream-output requires the scripts/gsxc launcher"); }
    let count = gs::stream_nodes.len;
    var regions: i64 = 1;
    for node in gs::stream_nodes {
        if node.kind == gs::STREAM_OPEN || node.kind == gs::STREAM_VALUE { regions++; }
        if node.kind == gs::STREAM_TEXT && node.text.len > 128 { gs::fail("--stream-output literal text must fit 128 UTF-8 bytes", node.pos); }
        if node.kind == gs::STREAM_VALUE && node.typ != gs::INT_TYPE && node.typ != gs::BOOL_TYPE { gs::fail("--stream-output dynamic values currently require i64 or bool", node.pos); }
    }
    if regions > 32 { gs::fail("--stream-output supports at most 32 output regions, including the root, intrinsic elements and value slots"); }
    regions -= fold_literal_leaves();
    var tasks:  u8[>..] = []; tasks.append(root); tasks.append("/packages/runtime/tasks");
    var output: u8[>..] = []; output.append(root); output.append("/packages/runtime/output");
    var out:    u8[>..] = [];
    format(out, "// Generated typed initial-output producers.\nnamespace ", gs::view(module), "_stream;\nimport std;\nimport ", gs::view(module), ";\nimport ", gs::view(gs::cat(module, gs::store("_owner"))), ";\nimport async_tasks from ", gs::view(gs::quoted(gs::store(tasks))), ";\nimport region_server from ", gs::view(gs::quoted(gs::store(output))), ";\nimport region_server.regions;\nimport region_server.renderer;\nnamespace r=regions;namespace v=region_renderer;namespace q=async_tasks;namespace model=", gs::view(module), ";namespace owner=", gs::view(gs::cat(module, gs::store("_owner"))), ";\n");
    format(out, "const NODE_COUNT:i64=", count, ";const REGION_COUNT:i64=", regions, ";\nstruct Frame {index:i64=-1,pc:i64=0}\nstruct Context {state:model::State,handles:r::OutputHandle[", count, "]}\nstruct Stream {runtime:r::Runtime,frames:r::Frames<Frame>,handles:r::OutputHandle[", count, "],root:r::OutputHandle,view:v::Renderer,owner:owner::Owner,context:Context}\n");
    out.append("fn step(rt:r::Runtime&,f:Frame&,h:r::OutputHandle,context:Context&) {\nlet s:const model::State& =context.state;\nif f.index<0 {\n");
    children(out, -1); out.append("}\n");
    for node, i in gs::stream_nodes {
        if node.kind != gs::STREAM_OPEN && node.kind != gs::STREAM_VALUE { continue; }
        format(out, "if f.index==", i, " {\n");
        if node.kind == gs::STREAM_OPEN { children(out, i); }
        else { format(out, "if f.pc==0 {if (s.ready & ", node.deps, ")==", node.deps, " {var bytes:u8[>..]=[];format(bytes,", gs::view(node.value), ");let result=r::emit(rt,h,r::binding(bytes,", node.binding, "));if result==r::OK {f.pc++;r::wake(rt,h);}else if result!=r::BLOCKED {r::fail(rt,h,result);}}return;}r::finish(rt,h);return;\n"); }
        out.append("}\n");
    }
    out.append("}\nfn sync(m:Stream&) {m.context.state=m.owner.current;for i in NODE_COUNT {if m.handles[i].slot>=0 {r::wake(m.runtime,m.handles[i]);}}}\n");
    format(out, "fn begin(now:i64=0,budget:i64=0)->Stream {\nvar runtime=r::runtime(r::Config{regions:REGION_COUNT as i32,items:REGION_COUNT as i32*4,bytes:REGION_COUNT as i32*640,per_region:4,io:8});var frames=r::frames(runtime,Frame{});var handles:r::OutputHandle[", count, "]=[r::OutputHandle{};", count, "];let root=r::create(runtime);var owned=owner::begin(now);\n");
    for node, i in gs::stream_nodes {
        if node.kind == gs::STREAM_OPEN || node.kind == gs::STREAM_VALUE {
            let p = parent(i);
            let container = if p < 0 { gs::store("root") } else { gs::cat(gs::store("handles["), gs::number(p), gs::store("]")) };
            format(out, "handles[", i, "]=r::create(runtime,", gs::view(container), ");");
            if node.fallback.len > 0 { format(out, "r::set_fallback(runtime,handles[", i, "],", gs::view(gs::quoted(node.fallback)), ");"); }
            if node.reveal_group >= 0 { format(out, "r::set_reveal(runtime,handles[", i, "],", node.reveal_group, ",", node.reveal_order, ",", node.reveal_slot, ",", node.reveal_count, ");"); }
            format(out, "frames.values[handles[", i, "].slot]=Frame{index:", i, "};\n");
        }
    }
    out.append("frames.values[root.slot]=Frame{index:-1};let view=v::renderer(runtime,root,now,budget);var m=Stream{runtime:runtime,frames:frames,handles:handles,root:root,view:view,owner:owned,context:Context{state:owned.current,handles:handles}};r::service(m.runtime,m.frames,m.context,64,step);return m;}\n");
    out.append("fn take_work(m:Stream&)->q::Work,bool {return owner::take_work(m.owner);}\nfn complete(m:Stream&,ticket:q::Token,status:i32,body:const u8[:])->bool {let ok=owner::complete(m.owner,ticket,status,body);sync(m);r::service(m.runtime,m.frames,m.context,64,step);return ok;}\nfn advance(m:Stream&,now:i64)->bool {let ok=owner::advance(m.owner,now);sync(m);r::service(m.runtime,m.frames,m.context,64,step);return ok;}\nfn next(m:Stream&,now:i64)->v::Packet,bool {r::service(m.runtime,m.frames,m.context,64,step);return v::next(m.view,m.runtime,now);}\nfn dispose(m:Stream&) {owner::dispose(m.owner);r::dispose(m.runtime);}\nfn main() {}\n");
    return out;
}
