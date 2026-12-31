// B007/B004: static component lifetimes and dependency-coherent publication lanes.
namespace async_owners_compiler;
import std;
import common;
import lower;
import async;

fn emit_enum_state_value(out: u8[>..]&, typ: i32, access: gs::Text) {
    if typ < gs::ENUM_BASE || typ - gs::ENUM_BASE >= gs::imported_enums.len { gs::fail("invalid async-view enum field type"); }
    // This helper is called only after the generated valid_record guard; the
    // fallback member is a code-generation sentinel, not invalid-value policy.
    let info = gs::imported_enums[typ - gs::ENUM_BASE]; var edge = info.members.head; var first = true;
    if edge < 0 { gs::fail("async-view enum field has no members"); }
    out.append("(if ");
    while edge >= 0 {
        let item = gs::imported_members[gs::edges[edge].value];
        if !first { out.append(" else if "); }
        format(out, gs::view(access), "==", item.value, " { ", gs::view(item.name), " }"); first = false; edge = gs::edges[edge].next;
    }
    out.append(" else { ");
    let first_item = gs::imported_members[gs::edges[info.members.head].value]; out.append(gs::view(first_item.name)); out.append(" })");
}
fn emit_record_state_value(out: u8[>..]&, typ: i32, payload: gs::Text, handle: gs::Text) {
    let name = gs::type_name(typ); format(out, "model::", gs::view(name), "{");
    var p = gs::records[typ - gs::RECORD_BASE].fields.head; var j: i64 = 0;
    while p >= 0 {
        let member = gs::nodes[gs::edges[p].value]; if j > 0 { out.push(','); }
        format(out, gs::view(member.text), ":");
        var child: u8[>..] = []; format(child, "av::member(", gs::view(payload), ",", gs::view(handle), ",", typ, ",", j, ")");
        if member.a >= gs::RECORD_BASE && member.a < gs::LIST_BASE {
            let child_name = gs::type_name(member.a as i32); format(out, "model::", gs::view(child_name), "{");
            var q = gs::records[member.a - gs::RECORD_BASE].fields.head; var k: i64 = 0;
            while q >= 0 {
                let leaf = gs::nodes[gs::edges[q].value]; assert(leaf.a < gs::RECORD_BASE || leaf.a >= gs::LIST_BASE);
                if k > 0 { out.push(','); } format(out, gs::view(leaf.text), ":");
                if leaf.a == gs::STRING_TYPE { format(out, "av::get_text(", gs::view(payload), ",av::member(", gs::view(payload), ",", gs::view(gs::store(child)), ",", member.a, ",", k, "))"); }
                else if leaf.a >= gs::ENUM_BASE { var leaf_access: u8[>..] = []; format(leaf_access, "av::member(", gs::view(payload), ",", gs::view(gs::store(child)), ",", member.a, ",", k, ")"); emit_enum_state_value(out, leaf.a as i32, gs::store(leaf_access)); }
                else { format(out, "av::member(", gs::view(payload), ",", gs::view(gs::store(child)), ",", member.a, ",", k, ")"); }
                k++; q = gs::edges[q].next;
            }
            out.push('}');
        } else if member.a == gs::STRING_TYPE {
            format(out, "av::get_text(", gs::view(payload), ",", gs::view(gs::store(child)), ")");
        } else if member.a >= gs::ENUM_BASE { emit_enum_state_value(out, member.a as i32, gs::store(child)); }
        else { out.append(gs::view(gs::store(child))); }
        child.clear(); j++; p = gs::edges[p].next;
    }
    out.push('}');
}
import conditional_emit;
import loading_emit;
import failure_emit;
import errored_owner;
import reveal_emit;
fn emit(module: gs::Text, owner: gs::Text) -> u8[>..] {
    var out: u8[>..] = [];
    var has_inline_flush = false;
    for event, ei in gs::events {
        var cursor = event.instructions.head;
        while cursor >= 0 { let ins = gs::instructions[gs::edges[cursor].value]; if ins.kind == gs::FLUSH || ins.kind == gs::RETURN_FLUSH_INSTRUCTION || (ins.kind == gs::CALLBACK_ACTION && ins.inline_flush) { has_inline_flush = true; } cursor = gs::edges[cursor].next; }
    }
    format(out, "namespace ", gs::view(owner), ";\nimport std;\nimport ", gs::view(module), ";\nimport ", gs::view(gs::async_program_namespace), ";\nimport async_tasks from ", gs::view(gs::quoted(async_compiler::runtime_path)), ";\nimport async_tasks.async_frames;\nimport async_tasks.async_values;\nimport async_tasks.component_scopes;\nimport async_tasks.failure_scopes;\nnamespace failures=failure_scopes;\nnamespace av=async_values; namespace life=component_scopes; namespace q=async_tasks; namespace frames=async_frames;\nnamespace model=", gs::view(module), "; namespace tasks=", gs::view(gs::async_program_namespace), "; namespace gsx_async_functions=", gs::view(gs::async_program_namespace), ";\n");
    format(out, "const JOBS:i64=", gs::async_signals.len, ";\nconst INSTANCES:i64=", gs::instances.len, ";\nconst HAS_INLINE_FLUSH:bool=", has_inline_flush, ";\n");
    var computations: u64 = 0;
    for f, i in gs::fields { if f.kind == gs::ASYNC_SIGNAL || f.kind == gs::MEMO { computations |= (1 as u64) << i; } }
    format(out, "const COMPUTATIONS:u64=", computations, ";\n");
    out.append("""
struct Job { phase:i32=0, program:tasks::Program, failure:failures::State=failures::State{}, waiting:bool=false, waiting_owner:i64=0 }
struct Owner {
    published:model::State, current:model::State, writes:model::Writes, jobs:Job[JOBS],
    children:life::Tree, lanes:u64[63]=[0;63], failed:u64=0, forced:u64=0,
    status:i32=q::PENDING, failure_status:i32=q::FAILED, error:q::Error=q::Error{}, has_view:bool=false, closed:bool=false,
    now:i64=0, dirty:u64=0, mount_error:u64=0, mount_failed:bool=false, flush_boundary:bool=false,
""");
    out.append(if gs::multi_errors() { "    error_latched:u64=0,\n" } else { "    error_latched:bool=false,\n" });
    out.append("""
}
fn empty() -> Owner {
    let job=Job{program:tasks::empty()}; let state=model::State{};
    Owner{published:state,current:state,writes:model::Writes{},jobs:[job;JOBS],children:life::empty()}
}
fn instance_fields(index:i32) -> u64 {
""");
    for inst, i in gs::instances { var mask: u64 = 0; for f, j in gs::fields { if f.instance == i { mask |= (1 as u64) << j; } } format(out, "    if index==", i, " { return ", mask, "; }\n"); }
    out.append("    return 0;\n}\nfn event_instance(index:i32) -> i32 {\n");
    for event, i in gs::events { format(out, "    if index==", i, " { return ", event.instance, "; }\n"); }
    out.append("    return -1;\n}\nfn live_fields(m:const Owner&) -> u64 { var mask:u64=0; for i in INSTANCES { if life::live(m.children,i as i32) { mask|=instance_fields(i as i32); } } return mask; }\n");
    out.append("fn impact(var mask:u64) -> u64 { for pass in 63 { let before=mask;\n");
    for f, i in gs::fields { if f.kind == gs::ASYNC_SIGNAL || f.kind == gs::MEMO { format(out, "    if (mask & ", f.value.deps, ")!=0 { mask|=", (1 as u64) << i, "; }\n"); } }
    out.append("    if mask==before { break; } } return mask;\n}\nfn copy_fields(dst:model::State&,src:const model::State&,mask:u64) {\n");
    for f, i in gs::fields { format(out, "    if (mask & ", (1 as u64) << i, ")!=0 { dst.v", i, "=src.v", i, "; }\n"); }
    out.append("    dst.ready=(dst.ready & ~mask)|(src.ready & mask);\n}\nfn queued_matches_mask(m:const Owner&,s:const model::State&,mask:u64) -> bool {\n");
    for f, i in gs::fields { if f.kind == gs::SIGNAL {
        format(out, "    if (mask & ", (1 as u64) << i, ")!=0 && s.v", i, " != (if (m.writes.mask & ", (1 as u64) << i, ")!=0 { m.writes.p", i, " } else { ");
        if gs::conditional_branches.len > 0 && gs::instances[f.instance].branch >= 0 { format(out, "(if visible(m,", f.instance, ") { m.published.v", i, " } else { m.current.v", i, " })"); }
        else { format(out, "m.published.v", i); }
        out.append(" }) { return false; }\n");
    } }
    out.append("    return true;\n}\nfn queued_matches(m:const Owner&,s:const model::State&) -> bool { queued_matches_mask(m,s,live_fields(m)) }\nfn differences(a:const model::State&,b:const model::State&) -> u64 { var mask:u64=0;\n");
    for f, i in gs::fields { format(out, "    if a.v", i, "!=b.v", i, " { mask|=", (1 as u64) << i, "; }\n"); }
    out.append("    return mask;\n}\nfn source_differences(a:const model::State&,b:const model::State&) -> u64 { var mask:u64=0;\n");
    for f, i in gs::fields { if f.kind == gs::SIGNAL { format(out, "    if a.v", i, "!=b.v", i, " { mask|=", (1 as u64) << i, "; }\n"); } }
    out.append("    return mask;\n}\nfn retire_mask(m:Owner&,mask:u64) {\n");
    for signal, i in gs::async_signals { format(out, "    if (mask & ", (1 as u64) << signal.field, ")!=0 && m.jobs[", i, "].phase==1 { cancel_failure(m,", i, "); tasks::dispose(m.jobs[", i, "].program); m.jobs[", i, "].phase=2; m.jobs[", i, "].waiting=false; m.jobs[", i, "].waiting_owner=0; }\n"); }
    out.append("""
}
fn retire(m:Owner&) { retire_mask(m,model::READY); }
fn join_lane(m:Owner&,var mask:u64,structural_mask:u64=0) -> u64 {
    mask=(mask & live_fields(m)) | structural_mask; if mask==0 { return 0; }
    for pass in 63 {
        let before=mask;
        for i in 63 { if (m.lanes[i] & mask)!=0 { mask|=m.lanes[i]; m.lanes[i]=0; } }
        if mask==before { break; }
    }
    for i in 63 { if m.lanes[i]==0 { m.lanes[i]=mask; return mask; } }
    assert(false); return 0;
}
fn invalidate(m:Owner&,mask:u64) {
    error_invalidate(m,mask); retire_mask(m,mask); prepare_failures(m,mask); m.current.ready &= ~(mask & COMPUTATIONS);
}
fn update_status(m:Owner&) {
    if m.closed { m.status=q::CANCELLED; return; }
    if m.mount_failed { m.status=q::FAILED; return; }
    if m.failed!=0 { m.status=m.failure_status; return; }
    for mask in m.lanes { if mask!=0 { m.status=q::PENDING; return; } }
    m.status=q::SUCCEEDED; m.error=q::Error{};
}
fn fail(m:Owner&,field:u64,error:q::Error,status:i32=q::FAILED) {
    if handle_error(m,field,error,status) { return; }
    var mask=field;
    for lane in m.lanes { if (lane & field)!=0 { mask|=lane; } }
    m.failed|=field; m.error=error; m.failure_status=status; retire_mask(m,mask);
}
fn blocked(m:const Owner&) -> u64 {
    var mask:u64=error_mask(m); for lane in m.lanes { if (lane & (m.failed & ~error_mask(m)))!=0 { mask|=lane; } } return mask;
}
fn publish_ready(m:Owner&) -> bool {
    if m.mount_failed { return false; }
    var changed=false;
    for i in 63 {
        let pending=m.lanes[i];
        var mask=pending;
""");
    if gs::loading_boundaries.len > 0 { out.append("        mask=loading_ready_mask(m,mask);\n"); }
    out.append("""
        mask=error_publish_mask(m,pending,mask);
""");
    out.append("        if mask==0 || ((m.failed & ~error_mask(m)) & pending)!=0 || ((m.current.ready | error_mask(m)");
    if gs::conditional_branches.len > 0 { out.append(" | ~m.current.enabled"); }
    out.append(") & mask)!=mask ||\n            (m.writes.refresh_mask & mask)!=0 || !queued_matches_mask(m,m.current,mask) { continue; }\n        m.dirty|=if m.has_view { differences(m.published,m.current) & mask } else { mask };\n");
    conditional_compiler::publish_metadata(out);
    out.append("        publish_error(m,mask);\n");
    loading_compiler::publish_metadata(out);
    out.append("""
        copy_fields(m.published,m.current,mask); m.writes.mask &= ~mask;
        m.forced &= ~mask; m.lanes[i] &= ~mask; changed=true;
    }
""");
    if gs::reveal_groups.len > 0 { out.append("    if release_reveal(m) { changed=true; }\n"); }
    out.append(if gs::loading_boundaries.len > 0 || gs::error_boundaries.len > 0 { "    if !m.has_view && model::renderable(m.published) { m.has_view=true; }\n" } else if gs::conditional_branches.len > 0 { "    if !m.has_view && m.published.ready==m.published.enabled { m.has_view=true; }\n" } else { "    if !m.has_view && m.published.ready==model::READY { m.has_view=true; }\n" });
    out.append("""
    for i in INSTANCES {
        let fields=instance_fields(i as i32);
        if life::live(m.children,i as i32) && (m.published.ready & fields)==fields {
            life::initial_done(m.children,life::handle(m.children,i as i32));
        }
    }
    update_status(m); return changed;
}
fn service(m:Owner&) {
    if m.closed || m.mount_failed { return; }
    for pass in 64 {
        var changed=false; model::settle(m.current,0,live_fields(m));
""");
    for signal, i in gs::async_signals {
        let field = signal.field; let bit = (1 as u64) << field; let inst = gs::fields[field].instance;
        format(out, "        if life::live(m.children,", inst, ") && m.jobs[", i, "].phase==1 {\n            tasks::service(m.jobs[", i, "].program); let result=m.jobs[", i, "].program.outcome;\n            if result.status==q::SUCCEEDED {\n");
        let typ = gs::fields[field].value.typ;
        let guarded_record = typ >= gs::RECORD_BASE && typ < gs::LIST_BASE && async_compiler::record_has_enum(typ);
        let guarded_enum = typ >= gs::ENUM_BASE;
        if guarded_record { format(out, "                if !tasks::valid_record_", typ - gs::RECORD_BASE, "(m.jobs[", i, "].program,result.value) { record_failure(m,", i, ",q::Error{kind:q::INVALID},q::FAILED); fail(m,", bit, ",q::Error{kind:q::INVALID}); changed=true; } else {\n"); }
        else if guarded_enum { let check = gs::imported_enum_ordinal_valid(typ, gs::store("result.value")); format(out, "                if !", gs::view(check), " { record_failure(m,", i, ",q::Error{kind:q::INVALID},q::FAILED); fail(m,", bit, ",q::Error{kind:q::INVALID}); changed=true; } else {\n"); }
        if typ == gs::STRING_TYPE { format(out, "                m.current.v", field, "=av::get_text(m.jobs[", i, "].program.payloads,result.value);\n"); }
        else if typ >= gs::RECORD_BASE && typ < gs::LIST_BASE {
            format(out, "                let payload:const av::Store& =m.jobs[", i, "].program.payloads;\n                m.current.v", field, "=");
            emit_record_state_value(out, typ, gs::store("payload"), gs::store("result.value")); out.append(";\n");
        } else if guarded_enum { format(out, "                m.current.v", field, "="); emit_enum_state_value(out, typ, gs::store("result.value")); out.append(";\n"); }
        else { format(out, "                m.current.v", field, "=result.value;\n"); }
        if guarded_record || guarded_enum { format(out, "                success_failure(m,", i, "); m.current.ready|=", bit, "; model::settle(m.current,", bit, ",live_fields(m)); m.jobs[", i, "].phase=2; changed=true;\n                }\n            } else if result.status!=q::PENDING { record_failure(m,", i, ",result.error,result.status); fail(m,", bit, ",result.error,result.status); changed=true; }\n        }\n"); }
        else { format(out, "                success_failure(m,", i, "); m.current.ready|=", bit, "; model::settle(m.current,", bit, ",live_fields(m)); m.jobs[", i, "].phase=2; changed=true;\n            } else if result.status!=q::PENDING { record_failure(m,", i, ",result.error,result.status); fail(m,", bit, ",result.error,result.status); changed=true; }\n        }\n"); }
        format(out, "        if life::live(m.children,", inst, ") && (blocked(m) & ", bit, ")==0 && m.jobs[", i, "].phase==0 && (m.current.ready & ", bit, ")==0 && (m.current.ready & ", signal.argument.deps, ")==", signal.argument.deps, " {\n            let s:const model::State& =m.current; var arguments_payloads=av::Store{};let arguments:i64[", async_compiler::functions[signal.function].public_arity, "]=", gs::view(signal.argument.code), ";\n            begin_failure(m,", i, "); m.jobs[", i, "].program=tasks::begin_arguments(", signal.function, ",arguments,m.now,tasks::DEFAULT_TIMEOUT_MS,arguments_payloads", if async_compiler::contextual() && !async_compiler::remote_servers { ",m.context" } else { "" }, "); m.jobs[", i, "].phase=1; changed=true;\n        }\n");
    }
    out.append("""
        recover_error(m);
        if publish_ready(m) { changed=true; }
        if !changed { return; }
    }
    fail(m,live_fields(m),q::Error{kind:q::CAPACITY}); update_status(m);
}
fn initialize_children(m:Owner&) {
    m.children=life::begin();
""");
    for inst, i in gs::instances { format(out, "    life::add(m.children,", inst.parent, ");\n"); }
    conditional_compiler::initialize_lifetimes(out);
    out.append("""
}
""");
    out.append("fn fallback_latest(m:const Owner&,latest:model::State) -> model::State {\n    var result=latest;\n");
    for field, i in gs::fields {
        if field.kind == gs::ASYNC_SIGNAL || field.kind == gs::MEMO {
            let bit = (1 as u64) << i;
            format(out, "    if (result.ready & ", bit, ")==0 && (m.published.ready & ", bit, ")!=0 { result.v", i, "=m.published.v", i, "; result.ready|=", bit, "; }\n");
        }
    }
    out.append("    return result;\n}\n");
    out.append("fn latest_state(m:const Owner&) -> model::State {\n    var result=model::State{};\n    if m.closed { result.ready=0; result.active=0; return result; }\n    if m.mount_failed { return m.published; }\n    var latest=m.current; var pending=m.writes; model::commit(latest,pending);\n    return fallback_latest(m,latest);\n}\n");
    if gs::ui_pending_seen { out.append("fn pending_fields(m:const Owner&) -> u64 { if m.closed || !m.has_view || (m.status!=q::PENDING && m.status!=q::SUCCEEDED) {return 0;}return model::pending_projection(m.published,m.current,m.writes); }\n"); }
    out.append("""
fn begin(now:i64=0) -> Owner {
    var m=empty(); if now<0 { m.status=q::FAILED; m.error=q::Error{kind:q::INVALID}; m.closed=true; return m; }
    m.now=now; m.current=model::initial(); m.published=m.current; initialize_children(m);
""");
    out.append(if gs::loading_boundaries.len > 0 { "    initial_loading_lanes(m); service(m); return m;\n" } else { "    m.lanes[0]=initial_fields(m); service(m); return m;\n" });
    out.append("""
}
fn restore(state:model::State) -> Owner {
    var m=empty(); if !model::valid(state) { m.status=q::FAILED; m.error=q::Error{kind:q::INVALID}; m.closed=true; return m; }
    m.published=state; m.current=state; initialize_children(m); m.status=q::SUCCEEDED; m.has_view=true;
    restore_error(m); publish_ready(m); return m;
}
fn child(m:const Owner&,index:i32) -> life::Handle { life::handle(m.children,index) }
fn event_flush<Publish>(s:model::State&,q:model::Writes&,m:Owner&,event:i32,handle:life::Handle) -> u64 {
    if m.closed || m.mount_failed || !m.has_view { return 0; }
    if !accepts_event(m,event,handle) { s.active=0; return 0; }
    m.writes=q; flush(m);
    let dirty=m.dirty; m.flush_boundary=dirty!=0; Publish(0);
    if m.closed || m.mount_failed || !m.has_view || !accepts_event(m,event,handle) { s.active=0; return 0; } q=m.writes; s=m.published; return dirty;
}
fn stage_scoped_with_publish<Publish>(m:Owner&,event:i32,handle:life::Handle,input:const u8[:],text_input:bool,checked:i32) -> u64 {
    if m.closed || m.mount_failed || !m.has_view || !accepts_event(m,event,handle) { return 0; }
    if !visible(m,handle.slot) { return 0; }
    let latest=latest_state(m);
    if !HAS_INLINE_FLUSH { return model::stage_projected(m.published,m.writes,event,latest,0,checked,input,text_input,model::commit); }
    var projected=m.published; var event_writes=m.writes;
    let result=model::stage_projected(projected,event_writes,event,latest,0,checked,input,text_input) { s,q => event_flush(s,q,m,event,handle) { ignored => Publish(ignored) } };
    if m.closed || m.mount_failed || !m.has_view || !accepts_event(m,event,handle) { return 0; }
    m.writes=event_writes;
    return result;
}
fn stage_scoped(m:Owner&,event:i32,handle:life::Handle,input:const u8[:]=[],text_input:bool=false,checked:i32=-1) -> u64 { return stage_scoped_with_publish(m,event,handle,input,text_input,checked) { ignored => 0 }; }
fn stage_with_publish<Publish>(m:Owner&,event:i32,input:const u8[:],text_input:bool,checked:i32) -> u64 { var handle=child(m,event_instance(event)); handle.generation=event_generation(m,handle.slot); return stage_scoped_with_publish(m,event,handle,input,text_input,checked) { ignored => Publish(ignored) }; }
fn stage(m:Owner&,event:i32,input:const u8[:]=[],text_input:bool=false,checked:i32=-1) -> u64 { return stage_with_publish(m,event,input,text_input,checked) { ignored => 0 }; }
fn flush_pending(m:const Owner&) -> bool { return m.flush_boundary; }
fn valid_refresh(m:const Owner&,field:i32) -> bool {
    if m.closed || m.mount_failed || !m.has_view { return false; }
""");
    for signal, i in gs::async_signals { format(out, "    if field==", signal.field, " { return visible(m,", gs::fields[signal.field].instance, "); }\n"); }
    out.append("    return false;\n}\nfn refresh_impact(field:i32) -> u64 {\n");
    for signal, i in gs::async_signals { format(out, "    if field==", signal.field, " { return impact(", (1 as u64) << signal.field, "); }\n"); }
    out.append("""
    return 0;
}
fn flush(m:Owner&) {
    if m.closed || m.mount_failed || !m.has_view { return; }
    m.flush_boundary=false;
    let reset=take_reset(m);
    let before_active=live_fields(m); m.writes.mask &= before_active; m.writes.refresh_mask &= before_active;
    let desired=desired_state(m);
    let sources=source_differences(m.current,desired) & before_active;
    var requested:u64=0;
""");
    for signal, i in gs::async_signals { format(out, "    if (m.writes.refresh_mask & ", (1 as u64) << signal.field, ")!=0 { requested |= refresh_impact(", signal.field, "); }\n"); }
    out.append("""
    m.writes.refresh_mask=0;
    copy_fields(m.current,desired,sources); model::settle(m.current,sources,before_active);
    let structure=sync_branches(m);
    if m.mount_failed {
        retire(m); close_failures(m,model::READY); m.writes=model::Writes{}; m.mount_error=0; m.dirty=0; m.flush_boundary=false;
        m.status=q::FAILED; m.error=q::Error{kind:q::CAPACITY}; return;
    }
    let active=live_fields(m); let structural=structure & ~active;
    let affected=(impact(sources|requested)|structure) & active;
    if affected==0 && structural==0 { reset_error(m,reset); return; }
    let lane=join_lane(m,affected,structural); m.failed &= ~lane; m.failed |= m.mount_error; m.mount_error=0;
    invalidate(m,affected); m.forced |= requested;
    // Reverting a pending source change can reuse its last committed view.
    if error_mask(m)==0 && !error_retained(m) && structure==0 && matches_structure(m) && (m.forced & lane)==0 && (source_differences(m.current,m.published) & lane)==0 {
        retire_mask(m,lane); copy_fields(m.current,m.published,lane);
    }
    service(m); reset_error(m,reset);
}
fn refresh(m:Owner&,field:i32) -> bool {
    if !valid_refresh(m,field) { return false; }
    m.writes.refresh_mask |= (1 as u64)<<field; flush(m); return true;
}
fn take_work(m:Owner&) -> q::Work,bool {
    for pass in 8 {
        var changed=false;
        for i in JOBS {
            let work,ok=q::take_work(m.jobs[i].program.scope);
            // A prior drained slot may have become reusable before this work
            // was selected. Service it before returning, or its wakeup is lost.
            if ok { if work.kind==q::CONTINUE { m.jobs[i].waiting=true; m.jobs[i].waiting_owner=work.ticket.owner; } if changed { service(m); } return work,true; }
            if m.jobs[i].phase==2 { m.jobs[i].phase=0; m.jobs[i].waiting=false; m.jobs[i].waiting_owner=0; changed=true; }
        }
        if !changed { return q::Work{},false; } service(m);
    }
    return q::Work{},false;
}
fn complete(m:Owner&,ticket:q::Token,status:i32,body:const u8[:]) -> bool {
    if m.closed || m.mount_failed { return false; }
    for i in JOBS {
        if m.jobs[i].phase!=1 || !q::accepts(m.jobs[i].program.scope,ticket) { continue; }
        let accepted=tasks::complete(m.jobs[i].program,ticket,status,body); service(m); return accepted;
    }
    return false;
}
fn advance(m:Owner&,now:i64) -> bool {
    if m.closed || m.mount_failed || now<m.now { return false; } m.now=now;
    for i in JOBS { if m.jobs[i].phase==1 { tasks::advance(m.jobs[i].program,now); } }
    service(m); return true;
}
fn has_continuations(m:const Owner&) -> bool { if m.closed || m.mount_failed { return false; } for i in JOBS { if m.jobs[i].phase==1 && m.jobs[i].waiting && m.jobs[i].program.scope.active && m.jobs[i].program.yielded { return true; } } return false; }
fn continue_work(m:Owner&,owner:i64) -> bool {
    if m.closed || m.mount_failed { return false; }
    for i in JOBS {
        if m.jobs[i].phase==1 && m.jobs[i].waiting && m.jobs[i].waiting_owner==owner && m.jobs[i].program.scope.owner==owner && m.jobs[i].program.scope.active && m.jobs[i].program.yielded && !m.jobs[i].program.scope.continuation {
            m.jobs[i].waiting=false; m.jobs[i].waiting_owner=0; let accepted=tasks::continue_work(m.jobs[i].program); service(m); return accepted;
        }
    }
    return false;
}
fn continue_pending(m:Owner&) -> i64 {
    if m.closed || m.mount_failed { return 0; }
    var pending:i64[JOBS]=[0;JOBS]; var count:i64=0; for i in JOBS { if m.jobs[i].phase==1 && m.jobs[i].waiting && m.jobs[i].program.scope.active && m.jobs[i].program.yielded { pending[count]=m.jobs[i].waiting_owner; count+=1; } }
    var accepted:i64=0; for i in count { if continue_work(m,pending[i]) { accepted+=1; } } return accepted;
}
fn deadline(m:const Owner&) -> i64 {
    var due:i64=-1; for i in JOBS { let next=q::deadline(m.jobs[i].program.scope); if next>=0 && (due<0 || next<due) { due=next; } } return due;
}
fn published(m:Owner&) -> u64 { let mask=m.dirty; m.dirty=0; m.flush_boundary=false; return mask; }
fn dispose_child(m:Owner&,handle:life::Handle) -> bool {
    if m.closed || !m.has_view || !life::accepts(m.children,handle) { return false; }
    if handle.slot==0 { dispose(m); return true; }
    if !allows_manual_retirement() { return false; }
    var closing:u64=0; for i in INSTANCES { if life::live(m.children,i as i32) && life::descendant(m.children,i as i32,handle.slot) { closing|=instance_fields(i as i32); } }
    close_failures(m,closing);
    let removed=life::retire(m.children,handle); var fields:u64=0;
    for i in INSTANCES { if (removed & ((1 as u64)<<i))!=0 { fields|=instance_fields(i as i32); } }
    retire_mask(m,fields); copy_fields(m.current,m.published,fields);
    m.writes.enabled &= ~fields; m.writes.mask &= ~fields; m.writes.refresh_mask &= ~fields; m.failed &= ~fields; m.forced &= ~fields; m.dirty &= ~fields;
    for i in 63 { m.lanes[i] &= ~fields; } service(m); return true;
}
fn dispose(m:Owner&) {
    if m.closed { return; } retire(m); close_failures(m,model::READY); life::retire(m.children,child(m,0)); m.closed=true;
    m.status=q::CANCELLED; m.writes=model::Writes{}; m.published.active=0; m.current.active=0;
}
""");
    if gs::conditional_branches.len > 0 {
        conditional_compiler::owner_helpers(out);
        out.append("fn initial_fields(m:const Owner&) -> u64 { m.current.enabled }\nfn allows_manual_retirement() -> bool { false }\n");
    } else {
        out.append(if gs::loading_boundaries.len > 0 { "fn structural_visible(m:const Owner&,index:i32) -> bool { life::live(m.children,index) }\n" } else { "fn visible(m:const Owner&,index:i32) -> bool { life::live(m.children,index) && errored_visible(m,index) }\n" });
        out.append("fn sync_branches(m:Owner&) -> u64 { 0 }\nfn initial_fields(m:const Owner&) -> u64 { model::READY }\n");
        out.append(if gs::loading_boundaries.len > 0 { "fn allows_manual_retirement() -> bool { false }\n" } else { "fn allows_manual_retirement() -> bool { true }\n" });
        out.append("fn desired_state(m:const Owner&) -> model::State { model::project(m.published,m.writes,live_fields(m)) }\nfn matches_structure(m:const Owner&) -> bool { true }\n");
    }
    out.append("""
fn refresh_failed_job(m:Owner&,field:i32) -> bool {
    if m.closed || m.mount_failed { return false; }
    let requested=refresh_impact(field) & live_fields(m); if requested==0 { return false; }
    let lane=join_lane(m,requested); m.failed &= ~lane;
    invalidate(m,requested); m.forced |= (1 as u64)<<field;
    service(m); return true;
}
""");
    errored_owner_compiler::helpers(out);
    if gs::error_boundaries.len == 0 { out.append("fn accepts_event(m:const Owner&,event:i32,handle:life::Handle) -> bool { !m.mount_failed && life::accepts(m.children,handle) && handle.slot==event_instance(event) }\nfn event_generation(m:const Owner&,index:i32) -> i64 { child(m,index).generation }\nfn errored_visible(m:const Owner&,index:i32) -> bool { true }\nfn error_retained(m:const Owner&) -> bool { false }\n"); }
    else { out.append("fn error_retained(m:const Owner&) -> bool { m.published.error_visible!=0 }\n"); }
    failure_compiler::owner_helpers(out);
    loading_compiler::owner_helpers(out);
    reveal_compiler::owner_helpers(out);
    async_compiler::extend_owner_context(out);
    return out;
}
