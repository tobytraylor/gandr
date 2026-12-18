// Passive owned failure state over canonical tasks; no new authoring syntax.
namespace failure_compiler;
import std;
import common;
import lower;
fn owner_helpers(out: u8[>..]&) {
    out.append("fn failure_instance(index:i32) -> i32 {\n");
    for signal, i in gs::async_signals { format(out, "    if index==", i, " { return ", gs::fields[signal.field].instance, "; }\n"); }
    out.append("    return -1;\n}\nfn failure_job(field:i32) -> i32 {\n");
    for signal, i in gs::async_signals { format(out, "    if field==", signal.field, " { return ", i, "; }\n"); }
    out.append("""
    return -1;
}
fn begin_failure(m:Owner&,index:i32) {
    let handle=life::handle(m.children,failure_instance(index));
    let previous=m.jobs[index].failure.component;
    if m.jobs[index].failure.state_id!=0 && previous.tree==handle.tree && previous.slot==handle.slot && previous.generation==handle.generation && m.jobs[index].failure.phase!=failures::PHASE_CLOSED {
        if m.jobs[index].failure.phase!=failures::PHASE_PENDING { assert(failures::restart(m.jobs[index].failure,m.children,handle)); }
    } else { m.jobs[index].failure=failures::begin(m.children,handle,1); }
    assert(m.jobs[index].failure.phase==failures::PHASE_PENDING);
}
fn success_failure(m:Owner&,index:i32) {
    let handle=life::handle(m.children,failure_instance(index));
    assert(failures::complete(m.jobs[index].failure,m.children,handle,m.jobs[index].failure.attempt));
}
fn record_failure(m:Owner&,index:i32,error:q::Error,status:i32) {
    let handle=life::handle(m.children,failure_instance(index));
    if status==q::CANCELLED || error.kind==q::CANCELLATION || error.kind==q::DISPOSED {
        failures::cancel(m.jobs[index].failure,m.children,handle,m.jobs[index].failure.attempt,error); return;
    }
    let info,ok=failures::default_projection(error);
    if ok { assert(failures::fail(m.jobs[index].failure,m.children,handle,m.jobs[index].failure.attempt,error,info)); }
    else { failures::dispose(m.jobs[index].failure,m.children,handle,m.jobs[index].failure.attempt); }
}
fn cancel_failure(m:Owner&,index:i32) {
    let handle=life::handle(m.children,failure_instance(index));
    failures::cancel(m.jobs[index].failure,m.children,handle,m.jobs[index].failure.attempt);
}
fn prepare_failures(m:Owner&,mask:u64) {
""");
    for signal, i in gs::async_signals {
        format(out, "    if (mask & ", (1 as u64) << signal.field, ")!=0 && m.jobs[", i, "].failure.state_id!=0 && m.jobs[", i, "].failure.phase!=failures::PHASE_PENDING && m.jobs[", i, "].failure.phase!=failures::PHASE_CLOSED && life::accepts(m.children,m.jobs[", i, "].failure.component) { assert(failures::restart(m.jobs[", i, "].failure,m.children,m.jobs[", i, "].failure.component)); }\n");
    }
    out.append("""
}
fn close_failures(m:Owner&,mask:u64) {
""");
    for signal, i in gs::async_signals {
        format(out, "    if (mask & ", (1 as u64) << signal.field, ")!=0 { let handle=life::handle(m.children,", gs::fields[signal.field].instance, "); failures::dispose(m.jobs[", i, "].failure,m.children,handle,m.jobs[", i, "].failure.attempt); }\n");
    }
    out.append("""
}
// Internal lifecycle interop. Not a GSX fallback/callback or error-image ABI.
fn failure(m:const Owner&,field:i32) -> failures::State {
    let index=failure_job(field);if index<0 || m.closed { return failures::empty(); }
    let value=m.jobs[index].failure;
    if !life::accepts(m.children,value.component) { return failures::empty(); }
    return value;
}
fn reset_failure(m:Owner&,field:i32,cap:failures::Reset) -> bool {
    let index=failure_job(field);
    if m.closed || index<0 || !failures::accepts_reset(m.jobs[index].failure,m.children,cap) { return false; }
    // Publish already queued source edits first; a changed attempt invalidates cap.
    if m.has_view && m.writes.mask!=0 { flush(m); }
    if !failures::reset_with(m.jobs[index].failure,m.children,cap) { return false; }
    return refresh_failed_job(m,field);
}
""");
}
