// The first event-triggered server-action bridge.  This emitter deliberately
// keeps mutation ownership separate from the rerunnable signal model: an
// action is started only by its generated event entry point and its result is
// committed through the normal model Writes/commit path.
namespace action_compiler;
import std;
import syntax from "../highlight";
import common;
import lower;
import emit;
import async;
import lifecycle_emit;

fn action_type(typ: i32) -> gs::Text {
    if typ == gs::BOOL_TYPE { return gs::store("bool"); }
    if typ == gs::STRING_TYPE || typ == gs::OWNED_TEXT_TYPE { return gs::store("av::Text"); }
    return gs::type_name(typ);
}
fn action_argument(value: const gs::Value&, payloads: gs::Text) -> gs::Text {
    // Lowering has already made reads explicit (normally `s.vN`).  Preserve
    // that expression, but copy text into the task payload before the owner
    // publishes any pending writes.  `gs::stored` is the canonical conversion
    // for scalar/bool values used by the ordinary model emitter.
    if value.typ == gs::STRING_TYPE || value.typ == gs::OWNED_TEXT_TYPE {
        if value.typ == gs::STRING_TYPE { return gs::cat(gs::store("payload::put_text("), payloads, gs::store(","), value.code, gs::store(")")); }
        return gs::cat(gs::store("payload::put_text("), payloads, gs::store(",model::view("), value.code, gs::store("))"));
    }
    return gs::stored(value);
}

fn emit_owner(module: gs::Text, owner: gs::Text) -> u8[>..] {
    var out: u8[>..] = [];
    format(out, "// Generated event-triggered action owner.\nnamespace ", gs::view(owner), ";\nimport std;\nimport ", gs::view(module), ";\nimport ", gs::view(gs::async_program_namespace), ";\nimport async_tasks from ", gs::view(gs::quoted(async_compiler::runtime_path)), ";\nimport async_tasks.async_frames;\nimport async_tasks.async_values;\nnamespace model=", gs::view(module), "; namespace tasks=", gs::view(gs::async_program_namespace), "; namespace q=async_tasks; namespace av=", gs::view(module), "; namespace payload=async_values;\n");
    var has_inline_flush = false;
    for event, ei in gs::events {
        var cursor = event.instructions.head;
        while cursor >= 0 { let ins = gs::instructions[gs::edges[cursor].value]; if ins.kind == gs::FLUSH || ins.kind == gs::RETURN_FLUSH_INSTRUCTION || (ins.kind == gs::CALLBACK_ACTION && ins.inline_flush) { has_inline_flush = true; } cursor = gs::edges[cursor].next; }
    }
    format(out, "const ACTIONS:i64=", gs::action_targets.len, ";\nconst HAS_INLINE_FLUSH:bool=", has_inline_flush, ";\n");
    out.append("""
struct Job { phase:i32=0, program:tasks::Program, waiting:bool=false, waiting_owner:i64=0 }
struct Owner {
    published:model::State, writes:model::Writes, jobs:Job[ACTIONS],
    status:i32=q::SUCCEEDED, error:q::Error=q::Error{}, closed:bool=false,
    dirty:u64=0, now:i64=0
}
fn empty()->Owner {
    let state=model::State{}; let job=Job{program:tasks::empty()};
    Owner{published:state,writes:model::Writes{},jobs:[job;ACTIONS]}
}
fn begin(now:i64=0)->Owner { var m=empty(); m.now=now; m.published=model::initial(); return m; }
fn restore(state:model::State)->Owner {
    var m=empty();
    if !model::valid(state) { m.status=q::FAILED; m.error=q::Error{kind:q::INVALID}; m.closed=true; return m; }
""");
    for target in gs::action_targets { format(out, "    if state.v", target.pending, "!=0 { m.status=q::FAILED; m.error=q::Error{kind:q::INVALID}; m.closed=true; return m; }\n"); }
    out.append("    m.published=state; return m;\n}\nfn retire(m:Owner&) {\n");
    for target, t in gs::action_targets {
        format(out, "    if m.jobs[", t, "].phase==2 && m.jobs[", t, "].program.scope.count==0 && (m.writes.mask & ", (1 as u64) << target.pending, ")==0 { m.jobs[", t, "].phase=0; m.jobs[", t, "].waiting=false; m.jobs[", t, "].waiting_owner=0; }\n");
    }
    out.append("}\nfn service(m:Owner&) {\n    if m.closed { return; }\n");
    for target, t in gs::action_targets {
        format(out, "    if m.jobs[", t, "].phase==1 {\n        tasks::service(m.jobs[", t, "].program); let result=m.jobs[", t, "].program.outcome;\n        if result.status!=q::PENDING {\n            if result.status==q::SUCCEEDED { m.writes.p", target.field, "=result.value; m.writes.mask|=", (1 as u64) << target.field, "; }\n            m.writes.p", target.pending, "=0; m.writes.mask|=", (1 as u64) << target.pending, ";\n            m.jobs[", t, "].phase=2; m.status=result.status; m.error=result.error;\n        }\n    }\n");
    }
    out.append("    for job in m.jobs { if job.phase==1 { m.status=q::PENDING; } }\n}\nfn launch_action(m:Owner&,event:i32)->u64 {\n    if m.closed { return 0; }\n    retire(m);\n");
    for call in gs::action_calls {
        let t = call.target; let target = gs::action_targets[t];
        format(out, "    if event==", call.event, " {\n        if m.jobs[", t, "].phase!=0 { return 0; }\n        let s:const model::State& = m.published; var payloads=payload::Store{};\n");
        for arg in call.arity { format(out, "        let argument_", arg, "=", gs::view(gs::action_call_argument(call, arg).code), ";\n"); }
        format(out, "        let arguments:i64[", call.arity, "]=[");
        for arg in call.arity {
            if arg > 0 { out.push(','); }
            var named = gs::action_call_argument(call, arg); named.code = gs::cat(gs::store("argument_"), gs::number(arg));
            out.append(gs::view(action_argument(named, gs::store("payloads"))));
        }
        if gs::events[call.event].instructions.count > 1 { format(out, "];\n        model::stage(m.published,m.writes,", call.event, ",0,-1,[],false,model::commit);\n        m.writes.p", target.pending, "=1; m.writes.mask|=", (1 as u64) << target.pending, ";\n        m.jobs[", t, "].program=tasks::begin_arguments(", call.function, ",arguments,m.now,tasks::DEFAULT_TIMEOUT_MS,payloads);\n        m.jobs[", t, "].phase=1; m.status=q::PENDING; m.error=q::Error{}; service(m); return ", (1 as u64) << target.pending, ";\n    }\n"); }
        else { format(out, "];\n        m.writes.p", target.pending, "=1; m.writes.mask|=", (1 as u64) << target.pending, ";\n        m.jobs[", t, "].program=tasks::begin_arguments(", call.function, ",arguments,m.now,tasks::DEFAULT_TIMEOUT_MS,payloads);\n        m.jobs[", t, "].phase=1; m.status=q::PENDING; m.error=q::Error{}; service(m); return ", (1 as u64) << target.pending, ";\n    }\n"); }
    }
    out.append("""
    return 0;
}
fn is_action_event(event:i32)->bool {
""");
    for call in gs::action_calls { format(out, "    if event==", call.event, " { return true; }\n"); }
    out.append("    return false;\n}\nfn stage(m:Owner&,event:i32)->u64 { return stage_with_publish(m,event,[],false,-1) { ignored => 0 }; }\n");
    out.append("""
fn event_flush<Publish>(s:model::State&,q:model::Writes&,m:Owner&) -> u64 {
    if m.closed { s.active=0; return 0; }
    m.writes=q; let changed=model::commit(m.published,m.writes); m.dirty|=changed; s=m.published;
    Publish(0);
    if m.closed { s.active=0; return changed; }
    q=m.writes; s=m.published; return changed;
}
fn stage_with_publish<Publish>(m:Owner&,event:i32,input:const u8[:],text_input:bool,checked:i32)->u64 {
    let action_event=is_action_event(event);
    if !text_input && checked == -1 { let launched=launch_action(m,event); if launched!=0 { return launched; } }
    if action_event { return 0; }
    if m.closed { return 0; }
    if !HAS_INLINE_FLUSH { return model::stage(m.published,m.writes,event,0,checked,input,text_input,model::commit); }
    var projected=m.published; var event_writes=m.writes;
    let result=model::stage_projected(projected,event_writes,event,projected,0,checked,input,text_input) { s,q => event_flush(s,q,m) { ignored => Publish(ignored) } };
    if m.closed { return 0; } m.writes=event_writes; return result;
}
fn stage_text(m:Owner&,event:i32,input:const u8[:])->u64 {
    return stage_with_publish(m,event,input,true,-1) { ignored => 0 };
}
fn stage_checked(m:Owner&,event:i32,checked:i32)->u64 {
    return stage_with_publish(m,event,[],false,checked) { ignored => 0 };
}
fn flush(m:Owner&)->u64 {
    if m.closed { return 0; }
    service(m); let changed=model::commit(m.published,m.writes); m.dirty|=changed; retire(m); return changed;
}
fn publish(m:Owner&)->u64 { let dirty=m.dirty; m.dirty=0; return dirty; }
fn take_work(m:Owner&)->q::Work,bool {
    for i in ACTIONS {
        let work,ok=q::take_work(m.jobs[i].program.scope);
        if ok { if work.kind==q::CONTINUE { m.jobs[i].waiting=true; m.jobs[i].waiting_owner=work.ticket.owner; } return work,true; }
    }
    retire(m); return q::Work{},false;
}
fn continue_work(m:Owner&,owner:i64)->bool {
    if m.closed { return false; }
    for i in ACTIONS {
        if m.jobs[i].phase==1 && m.jobs[i].waiting && m.jobs[i].waiting_owner==owner && m.jobs[i].program.scope.owner==owner && m.jobs[i].program.scope.active && m.jobs[i].program.yielded && !m.jobs[i].program.scope.continuation {
            m.jobs[i].waiting=false; m.jobs[i].waiting_owner=0;
            let accepted=tasks::continue_work(m.jobs[i].program); service(m); return accepted;
        }
    }
    return false;
}
fn complete(m:Owner&,ticket:q::Token,status:i32,body:const u8[:])->bool {
    if m.closed { return false; }
    for i in ACTIONS {
        if m.jobs[i].phase==1 && q::accepts(m.jobs[i].program.scope,ticket) {
            let accepted=tasks::complete(m.jobs[i].program,ticket,status,body); service(m); return accepted;
        }
    }
    return false;
}
fn advance(m:Owner&,now:i64)->bool {
    if m.closed || now<m.now { return false; }
    m.now=now; for i in ACTIONS { if m.jobs[i].phase==1 { tasks::advance(m.jobs[i].program,now); } }
    service(m); return true;
}
fn deadline(m:const Owner&)->i64 {
    var next:i64=-1;
    for job in m.jobs { let due=q::deadline(job.program.scope); if due>=0 && (next<0 || due<next) { next=due; } }
    return next;
}
fn status(m:const Owner&)->i32 { m.status }
fn error(m:const Owner&)->i32 { m.error.kind }
fn pending(m:const Owner&)->u64 { m.writes.mask }
fn dispose(m:Owner&) {
    if m.closed { return; }
    for i in ACTIONS { if m.jobs[i].phase==1 { tasks::dispose(m.jobs[i].program); } m.jobs[i].waiting=false; m.jobs[i].waiting_owner=0; }
    m.closed=true; m.status=q::CANCELLED; m.writes=model::Writes{}; m.published.active=0;
}
""");
    lifecycle_compiler::extend_owner(out, true);
    return out;
}

// Browser shell.  The transport bridge consumes the same task work packets as
// async-view, while model publication remains ordinary generated Goose.
fn emit_client(module: gs::Text, owner: gs::Text) -> u8[>..] {
    var out: u8[>..] = []; format(out, "import std;\nimport ", gs::view(module), ";\nimport ", gs::view(owner), ";\nimport async_tasks from ", gs::view(gs::quoted(async_compiler::runtime_path)), ";\nimport async_tasks.async_values;\nnamespace model=", gs::view(module), ";namespace q=async_tasks;namespace state=", gs::view(owner), ";namespace av=", gs::view(module), ";namespace payload=async_values;\nconst ACTIONS:i64=", gs::action_targets.len, ";\nvar image:model::State[1]=[model::State{}];var current=state::empty();var resumed=false;\nextern fn host_schedule_flush();extern fn task_host_start(owner:i64,slot:i32,generation:i64,store:i32,operation:i32,key:i64,bytes:const u8[:])->bool;extern fn task_host_cancel(owner:i64,slot:i32,generation:i64,store:i32);extern fn task_host_cancel_scope(owner:i64);extern fn task_host_continue(owner:i64);extern fn task_host_body(out:u8[>..]&);\n");
    for imported, imported_index in gs::imported_modules { if !(gs::async_browser_emit && gs::async_server_module_start >= 0 && imported_index >= gs::async_server_module_start) && !imported.native_only { format(out, "import ", gs::view(imported.alias), " from \"", gs::view(gs::module_import_path(imported.path)), "\";\n"); } }
    gs::emit_frame_restore(out, module);
    out.append("fn drain(){loop{let work,ok=state::take_work(current);if !ok{break;}if work.kind==q::CANCEL_SCOPE{task_host_cancel_scope(work.ticket.owner);}else if work.kind==q::CANCEL{task_host_cancel(work.ticket.owner,work.ticket.slot,work.ticket.generation,work.ticket.store);}else if work.kind==q::CONTINUE{task_host_continue(work.ticket.owner);}else if !task_host_start(work.ticket.owner,work.ticket.slot,work.ticket.generation,work.ticket.store,work.request.operation,work.request.key,work.request.bytes[..work.request.size]){state::complete(current,work.ticket,503,\"\");if current.writes.mask!=0{host_schedule_flush();}}}}\n");
    out.append("extern fn host_input_text(destination:u8[:])->i64;\nfn publish_inline()->u64{drain();let dirty=state::publish(current);if dirty!=0{image[0]=current.published;publish(dirty);}return dirty;}\nexport fn resume()->bool{if resumed||!restore_state_frame(image){return false;}current=state::restore(image[0]);if current.closed{return false;}resumed=true;run_effects(0);return true;}\nexport fn event(id:i32)->u64{if !resumed{return 0;}let result=state::stage_with_publish(current,id,[],false,-1){ignored=>publish_inline()};if result!=0{host_schedule_flush();}return result;}\nexport fn event_text(id:i32,generation:i64=0)->u64{if !resumed||generation!=0{return 0;}var bytes:u8[256]=[0;256];let size=host_input_text(bytes);if size<0||size>256{return 0;}let result=state::stage_with_publish(current,id,bytes[..size],true,-1){ignored=>publish_inline()};if result!=0{host_schedule_flush();}return result;}\nexport fn event_checked(id:i32,checked:i32)->u64{if !resumed||checked<0||checked>1{return 0;}let result=state::stage_with_publish(current,id,[],false,checked){ignored=>publish_inline()};if result!=0{host_schedule_flush();}return result;}\nexport fn flush()->u64{if !resumed{return 0;}state::flush(current);return publish_inline();}\nexport fn completed(owner:i64,slot:i32,generation:i64,store:i32,status:i32)->bool{if !resumed{return false;}var body:u8[>..]=[];task_host_body(body);let result=state::complete(current,q::Token{owner:owner,slot:slot,generation:generation,store:store},status,body);drain();if current.writes.mask!=0{host_schedule_flush();}return result;}\nexport fn advance(now:i64)->bool{if !resumed{return !current.closed;}let result=state::advance(current,now);drain();if current.writes.mask!=0{host_schedule_flush();}return result;}\nexport fn deadline()->i64{return state::deadline(current);}\nexport fn status()->i32{return state::status(current);}\nexport fn error()->i32{return state::error(current);}\nexport fn pending()->u64{return state::pending(current);}\nexport fn read(index:i32)->i64{return model::read(image[0],index); }\nexport fn read_latest(index:i32)->i64{let projected=model::project(image[0],current.writes);return model::read(projected,index); }\nexport fn snapshot_size()->i64{return to_bytes(image).len;}\nexport fn dispose(){if !resumed{return;}state::dispose(current);drain();resumed=false;image[0].active=0;host_remove();}\n");
    out.append("export fn continue_work(owner:i64)->bool{if !resumed{return false;}let accepted=state::continue_work(current,owner);drain();if accepted{host_schedule_flush();}return accepted;}\n");
    out.append("extern fn host_text(id:i32,text:const u8[:]);extern fn host_attribute(id:i32,name:const u8[:],value:const u8[:]);extern fn host_property(id:i32,name:const u8[:],value:bool);extern fn host_text_property(id:i32,name:const u8[:],value:const u8[:]);extern fn host_remove();\n");
    gs::emit_publication(out, module);
    out.append("fn main(){}\n"); lifecycle_compiler::extend_action_client(out); return out;
}
