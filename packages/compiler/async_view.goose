// Bounded bridge from generated async functions to a coherent scalar GSX owner.
namespace async_view_compiler;
import std;
import common;
import lower;
import emit;
import async;
import async_owners;
import conditional_emit;
import loading_emit;
import failure_emit;
import errored_emit;

fn emit_selected_start(out: u8[>..]&, job: i64, function: i64, argument: gs::Value) {
    format(out, "                var arguments_payloads=av::Store{};let arguments:i64[", async_compiler::functions[function].public_arity, "]=", gs::view(argument.code), ";\n                m.jobs[", job, "].program=tasks::begin_arguments(", function, ",arguments,m.now,tasks::DEFAULT_TIMEOUT_MS,arguments_payloads", if async_compiler::contextual() && !async_compiler::remote_servers { ",m.context" } else { "" }, ");\n");
}
fn emit_owner(module: gs::Text, owner: gs::Text) -> u8[>..] {
    if gs::instances.len > 1 { return async_owners_compiler::emit(module, owner); }
    var out: u8[>..] = [];
    format(out, "namespace ", gs::view(owner), ";\nimport std;\nimport ", gs::view(module), ";\nimport ", gs::view(gs::async_program_namespace), ";\nimport async_tasks from ", gs::view(gs::quoted(async_compiler::runtime_path)), ";\nimport async_tasks.async_frames;\nimport async_tasks.async_values;\nimport async_tasks.component_scopes;\nimport async_tasks.failure_scopes;\nnamespace failures=failure_scopes; namespace life=component_scopes;\nnamespace av=async_values;\nnamespace model=", gs::view(module), "; namespace tasks=", gs::view(gs::async_program_namespace), "; namespace q=async_tasks; namespace frames=async_frames; namespace gsx_async_functions=", gs::view(gs::async_program_namespace), ";\n");
    format(out, "const JOBS:i64=", gs::async_signals.len, ";\n");
    out.append("""
struct Job { phase:i32=0, program:tasks::Program, failure:failures::State=failures::State{} }
struct Owner {
    published:model::State, current:model::State, writes:model::Writes, jobs:Job[JOBS], children:life::Tree,
    status:i32=q::PENDING, error:q::Error=q::Error{}, has_view:bool=false, closed:bool=false,
    now:i64=0, dirty:u64=0, refresh_mask:u64=0,
}
fn empty() -> Owner { let job=Job{program:tasks::empty()}; let state=model::State{}; Owner{published:state,current:state,writes:model::Writes{},jobs:[job;JOBS],children:life::empty()} }
fn retire(m:Owner&) {
    for i in JOBS { if m.jobs[i].phase==1 { cancel_failure(m,i as i32); tasks::dispose(m.jobs[i].program); m.jobs[i].phase=2; } }
}
fn queued_matches(m:const Owner&,s:const model::State&,mask:u64=model::READY) -> bool {
""");
    for field, i in gs::fields {
        if field.kind != gs::SIGNAL { continue; }
        format(out, "    if (mask & ", (1 as u64) << i, ")!=0 && s.v", i, " != (if (m.writes.mask & ", (1 as u64) << i, ")!=0 { m.writes.p", i, " } else { m.published.v", i, " }) { return false; }\n");
    }
    out.append("    return true;\n}\nfn current_writes(m:const Owner&) -> model::Writes { var writes=m.writes;\n");
    for field, i in gs::fields {
        if field.kind != gs::SIGNAL { continue; }
        let bit = (1 as u64) << i;
        format(out, "    if (writes.mask & ", bit, ")==0 && m.current.v", i, "!=m.published.v", i, " { writes.mask|=", bit, "; writes.p", i, "=m.published.v", i, "; }\n");
    }
    out.append("    return writes;\n}\nfn differences(a:const model::State&,b:const model::State&) -> u64 { var mask:u64=0;\n");
    for field, i in gs::fields { format(out, "    if a.v", i, "!=b.v", i, " { mask|=", (1 as u64) << i, "; }\n"); }
    out.append("    return mask;\n}\nfn service(m:Owner&) {\n    if m.closed || m.children.identity==0 || m.status!=q::PENDING { return; }\n    for pass in 64 {\n        var changed=false;\n        model::settle(m.current,0);\n");
    for signal, i in gs::async_signals {
        let field = signal.field; let bit = (1 as u64) << field;
        format(out, "        if m.jobs[", i, "].phase==1 {\n            tasks::service(m.jobs[", i, "].program); let result=m.jobs[", i, "].program.outcome;\n            if result.status==q::SUCCEEDED {\n");
        let typ = gs::fields[field].value.typ;
        if typ == gs::STRING_TYPE { format(out, "                m.current.v", field, "=av::get_text(m.jobs[", i, "].program.payloads,result.value);\n"); }
        else if typ >= gs::RECORD_BASE && typ < gs::ENUM_BASE {
            format(out, "                let payload:const av::Store& =m.jobs[", i, "].program.payloads;\n                m.current.v", field, "=model::", gs::view(gs::type_name(typ)), "{");
            var p = gs::records[typ - gs::RECORD_BASE].fields.head; var j: i64 = 0;
            while p >= 0 {
                let member = gs::nodes[gs::edges[p].value]; format(out, gs::view(member.text), ":");
                if member.a == gs::STRING_TYPE { out.append("av::get_text(payload,"); }
                format(out, "av::member(payload,result.value,", typ, ",", j, ")"); if member.a == gs::STRING_TYPE { out.push(')'); } out.push(',');
                j++; p = gs::edges[p].next;
            }
            out.append("};\n");
        } else { format(out, "                m.current.v", field, "=result.value;\n"); }
        format(out, "                success_failure(m,", i, "); m.current.ready|=", bit, "; model::settle(m.current,", bit, "); m.jobs[", i, "].phase=2; changed=true;\n            } else if result.status!=q::PENDING { record_failure(m,", i, ",result.error,result.status); m.status=result.status; m.error=result.error; retire(m); return; }\n        }\n");
        if signal.otherwise >= 0 {
            let deps = gs::active_async_dependencies(field);
            format(out, "        { let s:const model::State& =m.current; let required:u64=", gs::view(deps), ";\n");
            format(out, "        if m.jobs[", i, "].phase==0 && (((m.current.ready & ", bit, ")==0) || (m.refresh_mask & ", bit, ")!=0) && (m.current.ready & required)==required {\n            begin_failure(m,", i, ");\n            if ", gs::view(signal.selector.code), " {\n");
            emit_selected_start(out, i, signal.function, signal.argument);
            out.append("            } else {\n"); emit_selected_start(out, i, signal.otherwise, signal.other_argument);
            format(out, "            }\n            m.jobs[", i, "].phase=1;m.refresh_mask &= ~(", bit, " as u64);changed=true;\n        } }\n");
        } else {
            format(out, "        if m.jobs[", i, "].phase==0 && (((m.current.ready & ", bit, ")==0) || (m.refresh_mask & ", bit, ")!=0) && (m.current.ready & ", signal.argument.deps, ")==", signal.argument.deps, " {\n            let s:const model::State& = m.current; var arguments_payloads=av::Store{};let arguments:i64[", async_compiler::functions[signal.function].public_arity, "]=", gs::view(signal.argument.code), ";\n            begin_failure(m,", i, "); m.jobs[", i, "].program=tasks::begin_arguments(", signal.function, ",arguments,m.now,tasks::DEFAULT_TIMEOUT_MS,arguments_payloads", if async_compiler::contextual() && !async_compiler::remote_servers { ",m.context" } else { "" }, "); m.jobs[", i, "].phase=1; m.refresh_mask &= ~(", bit, " as u64); changed=true;\n        }\n");
        }
    }
    out.append("""
        if m.current.ready==model::READY && m.writes.refresh_mask==0 && queued_matches(m,m.current) {
            m.dirty|=if m.has_view { differences(m.published,m.current) } else { model::READY };
            m.published=m.current; m.has_view=true; m.writes=model::Writes{}; m.status=q::SUCCEEDED; return;
        }
        if !changed { return; }
    }
    m.status=q::FAILED; m.error=q::Error{kind:q::CAPACITY}; retire(m);
}
fn begin(now:i64=0) -> Owner {
    var m=empty();
    if now<0 { m.status=q::FAILED; m.error=q::Error{kind:q::INVALID}; return m; }
    m.now=now; m.current=model::initial(); m.published=m.current; m.children=life::begin(); life::add(m.children,-1); service(m); return m;
}
fn restore(state:model::State) -> Owner {
    var m=empty();
    if !model::valid(state) { m.status=q::FAILED; m.error=q::Error{kind:q::INVALID}; m.closed=true; return m; }
    m.published=state; m.current=state; m.children=life::begin(); life::add(m.children,-1); m.status=q::SUCCEEDED; m.has_view=true; return m;
}
fn stage(m:Owner&,event:i32,input:const u8[:]=[],text_input:bool=false,checked:i32=-1) -> u64 {
    if m.closed || !m.has_view { return 0; }
    return model::stage(m.published,m.writes,event,0,checked,input,text_input,model::commit);
}
""");
    var async_fields: u64 = 0; for signal in gs::async_signals { async_fields |= (1 as u64) << signal.field; }
    format(out, "const ASYNC_FIELDS:u64=", async_fields, ";\n");
    // Conservative closure through synchronous memos and upstream async values.
    // This guard never evaluates a helper speculatively to classify an update.
    var async_inputs: u64 = 0; for signal in gs::async_signals { async_inputs |= signal.argument.deps; }
    loop {
        let before = async_inputs;
        for field, i in gs::fields { if field.kind == gs::MEMO && (async_inputs & ((1 as u64) << i)) != 0 { async_inputs |= field.value.deps; } }
        for signal in gs::async_signals { if (async_inputs & ((1 as u64) << signal.field)) != 0 { async_inputs |= signal.argument.deps; } }
        if before == async_inputs { break; }
    }
    format(out, "const ASYNC_INPUTS:u64=", async_inputs, ";\n");
    if gs::conditional_async() {
        out.append("fn retire_mask(m:Owner&,mask:u64) {\n");
        for signal, i in gs::async_signals { format(out, "    if (mask & ", (1 as u64) << signal.field, ")!=0 && m.jobs[", i, "].phase==1 { cancel_failure(m,", i, "); tasks::dispose(m.jobs[", i, "].program); m.jobs[", i, "].phase=2; }\n"); }
        out.append("}\n");
        out.append("""
fn flush(m:Owner&) {
    if m.closed || !m.has_view { return; }
    let requested=m.writes.refresh_mask;m.writes.refresh_mask=0;
    if queued_matches(m,m.current) && requested==0 { return; }
    if !queued_matches(m,m.current) {
        // Retain owned pending work and already settled values in this frame.
        var next=m.current;var writes=m.writes;let changed=model::commit(next,writes);
        if (changed & ASYNC_FIELDS)!=0 {retire_mask(m,changed & ASYNC_FIELDS);}
        m.current=next;prepare_failures(m,model::READY & ~m.current.ready);
    }
    if requested!=0 {apply_requested(m,requested);}
    m.status=q::PENDING;m.error=q::Error{};service(m);
}
""");
    } else { out.append("""
fn flush(m:Owner&) {
    if m.closed || !m.has_view { return; }
    let requested=m.writes.refresh_mask; m.writes.refresh_mask=0;
    if requested!=0 {
        if !queued_matches(m,m.current) {
            retire(m); var writes=m.writes; m.current=m.published; model::commit(m.current,writes);
        }
        apply_requested(m,requested);
        m.status=q::PENDING; m.error=q::Error{}; service(m); return;
    }
    if queued_matches(m,m.current) { return; }
    if m.status==q::PENDING && queued_matches(m,m.current,ASYNC_INPUTS) {
        // Keep dispatched work and readiness while applying unrelated sources.
        // Affected inputs retain the existing cancellation/reversion path below.
        var writes=current_writes(m); model::commit(m.current,writes); service(m); return;
    }
    retire(m); var writes=m.writes; m.current=m.published; model::commit(m.current,writes);
    prepare_failures(m,model::READY & ~m.current.ready);
    m.status=q::PENDING; m.error=q::Error{}; service(m);
}
"""); }
    out.append("""
fn valid_refresh(m:Owner&,field:i32) -> bool {
    if m.closed || !m.has_view { return false; }
    var valid=false;
""");
    for signal, i in gs::async_signals { format(out, "    if field==", signal.field, " { valid=true; }\n"); }
    out.append("    if !valid { return false; }\n");
    out.append("    return true;\n}\nfn apply_refresh(m:Owner&,field:i32) -> bool {\n    if !valid_refresh(m,field) { return false; }\n");
    for signal, i in gs::async_signals {
        let field = signal.field; let bit = (1 as u64) << field;
        var impact: u64 = bit; var expanded = true;
        while expanded {
            expanded = false;
            for dependent, j in gs::async_signals {
                let dependent_bit = (1 as u64) << dependent.field;
                if (dependent.argument.deps & impact) != 0 && (impact & dependent_bit) == 0 { impact |= dependent_bit; expanded = true; }
            }
            for candidate, j in gs::fields {
                if candidate.kind == gs::MEMO {
                    let candidate_bit = (1 as u64) << j;
                    if (candidate.value.deps & impact) != 0 && (impact & candidate_bit) == 0 { impact |= candidate_bit; expanded = true; }
                }
            }
        }
        format(out, "    if field==", field, " {\n");
        for dependent, j in gs::async_signals {
            let dependent_bit = (1 as u64) << dependent.field;
            if (impact & dependent_bit) != 0 { format(out, "        if m.jobs[", j, "].phase==1 { cancel_failure(m,", j, "); tasks::dispose(m.jobs[", j, "].program); m.jobs[", j, "].phase=2; } else { m.jobs[", j, "].phase=0; }\n"); }
        }
        format(out, "        m.current.ready &= ~(", impact, " as u64); m.refresh_mask |= ", bit, "; prepare_failures(m,", impact, ");\n        return true;\n    }\n");
    }
    out.append("    return false;\n}\n");
    out.append("fn apply_requested(m:Owner&,mask:u64) {\n");
    for signal, i in gs::async_signals {
        let bit = (1 as u64) << signal.field;
        format(out, "    if (mask & ", bit, ")!=0 { apply_refresh(m,", signal.field, "); }\n");
    }
    out.append("}\nfn refresh(m:Owner&,field:i32) -> bool {\n    if !valid_refresh(m,field) { return false; }\n    if m.writes.mask!=0 || !queued_matches(m,m.current) { flush(m); }\n    if !apply_refresh(m,field) { return false; }\n    m.status=q::PENDING; m.error=q::Error{}; service(m); return true;\n}\n");
    out.append("""
fn take_work(m:Owner&) -> q::Work,bool {
    for pass in 8 {
        var changed=false;
        for i in JOBS {
            let work,ok=q::take_work(m.jobs[i].program.scope); if ok { if changed { service(m); } return work,true; }
            if m.jobs[i].phase==2 { m.jobs[i].phase=0; changed=true; }
        }
        if !changed { return q::Work{},false; } service(m);
    }
    return q::Work{},false;
}
fn complete(m:Owner&,ticket:q::Token,status:i32,body:const u8[:]) -> bool {
    if m.closed { return false; }
    for i in JOBS {
        if m.jobs[i].phase!=1 || !q::accepts(m.jobs[i].program.scope,ticket) { continue; }
        let accepted=tasks::complete(m.jobs[i].program,ticket,status,body); service(m); return accepted;
    }
    return false;
}
fn advance(m:Owner&,now:i64) -> bool {
    if m.closed || now<m.now { return false; } m.now=now;
    for i in JOBS { if m.jobs[i].phase==1 { tasks::advance(m.jobs[i].program,now); } }
    service(m); return true;
}
fn deadline(m:const Owner&) -> i64 {
    var due:i64=-1; for i in JOBS { let next=q::deadline(m.jobs[i].program.scope); if next>=0 && (due<0 || next<due) { due=next; } } return due;
}
fn published(m:Owner&) -> u64 { let mask=m.dirty; m.dirty=0; return mask; }
fn dispose(m:Owner&) {
    if m.closed { return; } retire(m); close_failures(m,model::READY); life::retire(m.children,life::handle(m.children,0)); m.closed=true; m.status=q::CANCELLED; m.writes=model::Writes{}; m.published.active=0; m.current.active=0;
}
""");
    out.append("fn refresh_failed_job(m:Owner&,field:i32) -> bool {\n");
    for signal, i in gs::async_signals {
        let field = signal.field; let bit = (1 as u64) << field;
        var impact: u64 = bit; var expanded = true;
        while expanded {
            expanded = false;
            for f, j in gs::fields { if (f.kind == gs::ASYNC_SIGNAL || f.kind == gs::MEMO) && (f.value.deps & impact) != 0 && (impact & ((1 as u64) << j)) == 0 { impact |= (1 as u64) << j; expanded = true; } }
        }
        format(out, "    if field==", field, " {\n");
        for dependent, j in gs::async_signals {
            if (impact & ((1 as u64) << dependent.field)) != 0 { format(out, "        if m.jobs[", j, "].phase==1 { cancel_failure(m,", j, "); tasks::dispose(m.jobs[", j, "].program); m.jobs[", j, "].phase=2; }\n"); }
        }
        format(out, "        m.current.ready &= ~(", impact, " as u64); m.refresh_mask|=", bit, ";prepare_failures(m,", impact, ");m.status=q::PENDING;m.error=q::Error{};service(m);return true;\n    }\n");
    }
    out.append("    return false;\n}\n");
    failure_compiler::owner_helpers(out);
    async_compiler::extend_owner_context(out);
    return out;
}
fn emit_client(module: gs::Text, owner: gs::Text) -> u8[>..] {
    var out: u8[>..] = [];
    format(out, "import std;\nimport ", gs::view(module), ";\nimport ", gs::view(owner), ";\nimport async_tasks from ", gs::view(gs::quoted(async_compiler::runtime_path)), ";\nimport async_tasks.async_values;\nnamespace av=async_values;\nnamespace model=", gs::view(module), "; namespace owner=", gs::view(owner), "; namespace q=async_tasks;\n");
    format(out, "import ", gs::view(gs::async_program_namespace), ";\nnamespace gsx_async_functions=", gs::view(gs::async_program_namespace), ";\n");
    if gs::text_inputs() { out.append("extern fn host_input_text(destination:u8[:]) -> i64;\n"); }
    for b in gs::bindings { if b.kind == 3 { out.append("extern fn host_text_property(id:i32,name:const u8[:],value:const u8[:]);\n"); break; } }
    out.append("var image:model::State[1]=[model::State{}]; var resumed=false; var state=owner::empty();\n");
    conditional_compiler::client_globals(out);
    loading_compiler::client_globals(out);
    errored_compiler::client_globals(out);
    if gs::conditional_branches.len == 0 { out.append("fn restore_branches() {}\n"); }
    if gs::loading_boundaries.len == 0 { out.append("fn restore_loading() {}\n"); }
    if gs::error_boundaries.len == 0 { out.append("fn restore_errored() {}\n"); }
    out.append("""
extern fn host_copy_state(destination:model::State&,size:i64) -> bool;
extern fn host_text(id:i32,text:const u8[:]);
extern fn host_attribute(id:i32,name:const u8[:],value:const u8[:]);
extern fn host_property(id:i32,name:const u8[:],value:bool);
extern fn host_remove();
extern fn host_schedule_flush();
extern fn task_host_start(owner:i64,slot:i32,generation:i64,store:i32,operation:i32,key:i64,bytes:const u8[:]) -> bool;
extern fn task_host_cancel(owner:i64,slot:i32,generation:i64,store:i32);
extern fn task_host_cancel_scope(owner:i64);
extern fn task_host_body(out:u8[>..]&);
extern fn task_host_result(text:const u8[:]);
fn drain() {
    loop {
        let work,ok=owner::take_work(state); if !ok { break; } let t=work.ticket;
        if work.kind==q::CANCEL_SCOPE { task_host_cancel_scope(t.owner); }
        else if work.kind==q::CANCEL { task_host_cancel(t.owner,t.slot,t.generation,t.store); }
        else if !task_host_start(t.owner,t.slot,t.generation,t.store,work.request.operation,work.request.key,work.request.bytes[..work.request.size]) {
            owner::complete(state,t,503,"");
        }
    }
}
fn diagnostics() { var text:u8[>..]=[]; format(text,"{\"status\":",state.status,",\"error\":",state.error.kind,",\"heldWrites\":",state.writes.mask,"}"); task_host_result(text); }
fn update() -> u64 { drain(); let dirty=owner::published(state); if dirty!=0 { image[0]=state.published; publish(dirty); } diagnostics(); return dirty; }
export fn resume() -> bool {
    if resumed || !host_copy_state(image[0],bytes_of(image).len) || !model::valid(image[0]) { return false; }
    state=owner::restore(image[0]); resumed=true; restore_branches(); restore_loading(); restore_errored(); run_effects(0); diagnostics(); return true;
}
export fn event(id:i32) -> u64 {
    if !resumed || state.closed { return 0; } let mask=owner::stage(state,id);
    if state.writes.mask!=0 || state.writes.refresh_mask!=0 || reset_pending() || !owner::queued_matches(state,state.current) { host_schedule_flush(); } return mask;
}
export fn event_checked(id:i32,checked:i32) -> u64 {
    if !resumed || state.closed || checked<0 || checked>1 { return 0; }
    let mask=owner::stage(state,id,[],false,checked);
    if state.writes.mask!=0 || state.writes.refresh_mask!=0 || reset_pending() || !owner::queued_matches(state,state.current) { host_schedule_flush(); } return mask;
}
export fn flush() -> u64 { if !resumed || state.closed { return 0; } owner::flush(state); return update(); }
export fn refresh(index:i32) -> bool { if !resumed || state.closed { return false; } let accepted=owner::refresh(state,index); update(); return accepted; }
export fn completed(id:i64,slot:i32,generation:i64,store:i32,status:i32) -> bool {
    if !resumed || state.closed { return false; } var body:u8[>..]=[]; task_host_body(body);
    let accepted=owner::complete(state,q::Token{owner:id,slot:slot,generation:generation,store:store},status,body); update(); return accepted;
}
export fn advance(now:i64) -> bool { if state.closed { return false; } if !owner::advance(state,now) { return false; } if resumed { update(); } return true; }
export fn deadline() -> i64 { owner::deadline(state) }
export fn status() -> i32 { state.status }
export fn error() -> i32 { state.error.kind }
export fn pending() -> u64 { state.writes.mask }
export fn read(index:i32) -> i64 { model::read(image[0],index) }
export fn read_latest(index:i32) -> i64 {
    assert(index>=0 && index<63); let projected=model::project(image[0],state.writes);
    assert((projected.ready & ((1 as u64)<<index))!=0); return model::read(projected,index);
}
export fn snapshot_size() -> i64 { bytes_of(image).len }
export fn dispose() { if !state.closed { owner::dispose(state); drain(); image[0].active=0; if resumed { host_remove(); } } }
""");
    if gs::instances.len > 1 {
        out.append("""
// Renderer/lifecycle interop only. Static GSX has no dynamic mounting syntax yet.
export fn component_generation(index:i32) -> i64 { event_generation(index) }
export fn dispose_child(index:i32,generation:i64) -> bool {
    var handle=owner::child(state,index); if handle.generation!=generation { return false; }
    let accepted=owner::dispose_child(state,handle); if accepted { update(); } return accepted;
}
""");
    }
    out.append("export fn event_checked_scoped(id:i32,generation:i64,checked:i32) -> u64 { if !resumed || state.closed || checked<0 || checked>1 { return 0; }\n");
    if gs::instances.len > 1 {
        out.append("    let instance=owner::event_instance(id);if instance<0 {return 0;}var handle=owner::child(state,instance);if event_generation(handle.slot)!=generation {return 0;}handle.generation=generation;let mask=owner::stage_scoped(state,id,handle,[],false,checked);if state.writes.mask!=0 {host_schedule_flush();}return mask;}\n");
    } else {
        out.append("    if generation!=0 {return 0;}let mask=owner::stage(state,id,[],false,checked);if state.writes.mask!=0 {host_schedule_flush();}return mask;}\n");
    }
    out.append(if gs::multi_errors() { "fn reset_pending() -> bool { for epoch in state.writes.reset_error {if epoch!=0 {return true;}}return false;}\nfn event_generation(index:i32) -> i64 {owner::event_generation(state,index)}\n" } else if gs::error_boundaries.len > 0 { "fn reset_pending() -> bool { state.writes.reset_error!=0 }\nfn event_generation(index:i32) -> i64 { owner::event_generation(state,index) }\n" } else { "fn reset_pending() -> bool { false }\n" });
    if gs::error_boundaries.len == 0 && gs::instances.len > 1 { out.append("fn event_generation(index:i32) -> i64 { owner::child(state,index).generation }\n"); }
    if gs::text_inputs() {
        out.append("export fn event_text(id:i32,generation:i64=0) -> u64 {if !resumed || state.closed {return 0;}var bytes:u8[256]=[0;256];let size=host_input_text(bytes);if size<0 || size>256 {return 0;}\n");
        if gs::instances.len > 1 { out.append("    let instance=owner::event_instance(id);if instance<0 {return 0;}var handle=owner::child(state,instance);if event_generation(handle.slot)!=generation {return 0;}handle.generation=generation;let mask=owner::stage_scoped(state,id,handle,bytes[..size],true);\n"); }
        else { out.append("    if generation!=0 {return 0;}let mask=owner::stage(state,id,bytes[..size],true);\n"); }
        out.append("    if state.writes.mask!=0 {host_schedule_flush();}return mask;}\n");
    }
    gs::emit_publication(out, module); out.append("fn main() {}\n"); return out;
}
