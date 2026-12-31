// Boundary policy over the existing task scheduler and publication lanes.
namespace errored_owner_compiler;
import std;
import common;
import lower;
import errored_multi;
fn helpers(out: u8[>..]&) {
    if gs::multi_errors() { multi_error_compiler::owner_helpers(out); return; }
    if gs::error_boundaries.len == 0 {
        out.append("""
fn error_mask(m:const Owner&) -> u64 { 0 }
fn retire_error_branch(m:Owner&,fields:u64) {}
fn error_invalidate(m:Owner&,mask:u64) {}
fn handle_error(m:Owner&,field:u64,error:q::Error,status:i32) -> bool { false }
fn error_publish_mask(m:const Owner&,pending:u64,mask:u64) -> u64 { mask }
fn publish_error(m:Owner&,mask:u64) {}
fn recover_error(m:Owner&) {}
fn restore_error(m:Owner&) {}
fn take_reset(m:Owner&) -> i64 { 0 }
fn reset_error(m:Owner&,epoch:i64) {}
"""); return;
    }
    let fields = gs::errored_fields(0); var deps = fields | gs::errored_dependencies(0);
    for branch in gs::conditional_branches { if branch.first >= gs::error_boundaries[0].first && branch.end <= gs::error_boundaries[0].end { deps |= branch.condition.deps; } }
    var async_fields: u64 = 0;
    for signal in gs::async_signals { let bit = (1 as u64) << signal.field; if (fields & bit) != 0 { async_fields |= bit; } }
    format(out, "const ERROR_FIELDS:u64=", fields, ";\nconst ERROR_ASYNC:u64=", async_fields, ";\nconst ERROR_DEPS:u64=", deps, ";\n");
    out.append("""
fn error_mask(m:const Owner&) -> u64 { if m.error_latched { ERROR_FIELDS } else { 0 } }
fn retire_error_branch(m:Owner&,fields:u64) {
    if (fields & ERROR_FIELDS)!=ERROR_FIELDS || !m.error_latched { return; }
    m.error_latched=false; m.failed &= ~ERROR_FIELDS;
    m.current.error_visible=0; m.current.error_info=failures::FailureInfo{};
    if m.current.error_generation<q::MAX { m.current.error_generation+=1; }
}
""");
    out.append(if gs::conditional_branches.len > 0 { "fn error_ready(m:const Owner&) -> u64 { m.current.ready | ~m.current.enabled }\n" } else { "fn error_ready(m:const Owner&) -> u64 { m.current.ready }\n" });
    out.append("""
fn error_invalidate(m:Owner&,mask:u64) {
    if (mask & ERROR_FIELDS)!=0 {
        m.error_latched=false; m.failed &= ~ERROR_FIELDS;
        // A superseded, unpublished failure must not replace healthy retained DOM.
        m.current.error_visible=m.published.error_visible;
        m.current.error_generation=m.published.error_generation;
        m.current.error_info=m.published.error_info;
    }
}
fn handle_error(m:Owner&,field:u64,error:q::Error,status:i32) -> bool {
    if (field & ERROR_FIELDS)==0 || (field & ~ERROR_FIELDS)!=0 || (status!=q::FAILED && status!=q::TIMED_OUT) { return false; }
    let info,ok=failures::default_projection(error); if !ok { return false; }
    if !m.error_latched {
        if m.current.error_generation>=q::MAX { return false; }
        m.error_latched=true; m.current.error_generation++;
        m.current.error_visible=1; m.current.error_info=info;
    }
    m.failed|=field; m.error=error; m.failure_status=status;
    // Retire only exclusively owned guarded jobs, never a merged sibling lane.
    retire_mask(m,ERROR_FIELDS); return true;
}
fn error_publish_mask(m:const Owner&,pending:u64,mask:u64) -> u64 {
    if m.error_latched && queued_matches_mask(m,m.current,ERROR_DEPS) { return mask|(pending & ERROR_FIELDS); }
    if m.published.error_visible==1 && m.current.error_visible==0 && (pending & ERROR_DEPS)!=0 && (error_ready(m) & ERROR_FIELDS)==ERROR_FIELDS && queued_matches_mask(m,m.current,ERROR_DEPS) { return mask|ERROR_FIELDS; }
    return mask;
}
fn publish_error(m:Owner&,mask:u64) {
    if (mask & ERROR_FIELDS)==0 { return; }
    if m.published.error_visible!=m.current.error_visible || m.published.error_generation!=m.current.error_generation {
        m.dirty|=0x8000000000000000|ERROR_FIELDS;
    }
    m.published.error_visible=m.current.error_visible;
    m.published.error_generation=m.current.error_generation;
    m.published.error_info=m.current.error_info;
}
fn recover_error(m:Owner&) {
    if !m.error_latched && m.current.error_visible==1 && (error_ready(m) & ERROR_FIELDS)==ERROR_FIELDS && queued_matches_mask(m,m.current,ERROR_DEPS) {
        m.current.error_visible=0; m.current.error_info=failures::FailureInfo{};
    }
}
fn restore_error(m:Owner&) {
    if m.current.error_visible==1 { m.error_latched=true; m.failed=ERROR_ASYNC; m.error=q::Error{kind:m.current.error_info.category}; m.failure_status=q::FAILED; }
}
fn take_reset(m:Owner&) -> i64 { let epoch=m.writes.reset_error; m.writes.reset_error=0; return epoch; }
fn reset_error(m:Owner&,epoch:i64) {
    if epoch<=0 || m.closed || m.mount_failed || !m.error_latched || m.published.error_visible!=1 || epoch!=m.published.error_generation || epoch!=m.current.error_generation { return; }
    // No serialized task is revived: this starts new owned frames after draining.
    var requested=impact((m.failed | (ERROR_ASYNC & ~m.current.ready)) & ERROR_ASYNC) & ERROR_FIELDS;
    if requested==0 { requested=impact(ERROR_ASYNC) & ERROR_FIELDS; }
    m.error_latched=false; m.failed &= ~ERROR_FIELDS;
    join_lane(m,requested); invalidate(m,requested); m.forced|=requested; service(m);
}
fn fallback_instance(index:i32) -> bool {
""");
    for inst, i in gs::instances { if inst.error_fallback { format(out, "    if index==", i, " { return true; }\n"); } }
    out.append("""
    return false;
}
fn errored_visible(m:const Owner&,index:i32) -> bool {
""");
    for inst, i in gs::instances {
        if inst.errored >= 0 { format(out, "    if index==", i, " { return m.published.error_visible==", if inst.error_fallback { 1 } else { 0 }, "; }\n"); }
    }
    out.append("""
    return true;
}
fn event_generation(m:const Owner&,index:i32) -> i64 {
    if fallback_instance(index) { return m.published.error_generation; }
    return child(m,index).generation;
}
fn accepts_event(m:const Owner&,event:i32,handle:life::Handle) -> bool {
    if m.mount_failed { return false; }
    if handle.slot!=event_instance(event) { return false; }
    if fallback_instance(handle.slot) {
        return m.error_latched && m.published.error_visible==1 && m.current.error_generation==m.published.error_generation && handle.tree==m.children.identity && life::live(m.children,handle.slot) && handle.generation==m.published.error_generation;
    }
    return life::accepts(m.children,handle);
}
fn event_component(m:Owner&,event:i32,generation:i64) -> u64 {
    var handle=child(m,event_instance(event)); handle.generation=generation; return stage_scoped(m,event,handle);
}
""");
}
