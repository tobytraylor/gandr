// One-shot lifecycle callback queues are transient host/owner state.  They do
// not enter serialized State or the task/RPC wire protocol.
namespace lifecycle_compiler;
import std;
import common;
import lower;

fn enabled() -> bool { return gs::lifecycle_hooks.len > 0; }

fn model_runtime(out: u8[>..]&) {
    if !enabled() { return; }
    out.append("""
const LIFECYCLE_CAPACITY:i32=16;
struct Lifecycle {
    count:i32=0, ids:i32[16]=[0;16], kinds:i32[16]=[0;16],
    generations:i64[16]=[0;16], active:bool=false, draining:bool=false
}
fn lifecycle_kind(id:i32) -> i32 {
""");
    for hook, i in gs::lifecycle_hooks { format(out, "    if id==", i, " { return ", if hook.kind == gs::ON_FLUSH { 1 } else { 2 }, "; }\n"); }
    out.append("    return 0;\n}\nfn lifecycle_independent(id:i32) -> bool {\n");
    var connected: u64 = 0;
    for field, i in gs::fields { if field.kind == gs::ASYNC_SIGNAL { connected |= (1 as u64) << i; } }
    loop {
        let before = connected;
        for field, i in gs::fields {
            if field.kind != gs::MEMO && field.kind != gs::ASYNC_SIGNAL { continue; }
            let all = field.value.deps | ((1 as u64) << i);
            if (all & connected) != 0 { connected |= all; }
        }
        for effect in gs::effects { if (effect.trigger.deps & connected) != 0 { connected |= effect.trigger.deps; } }
        if connected == before { break; }
    }
    for hook, i in gs::lifecycle_hooks { format(out, "    if id==", i, " { return ", (hook.writes & connected) == 0, "; }\n"); }
    out.append("""
    return false;
}
fn lifecycle_can_stage(l:const Lifecycle&, q:const Writes&, event:i32) -> bool {
    let needed=lifecycle_required(event);
    return l.count>=0 && l.count<=LIFECYCLE_CAPACITY && q.lifecycle_count>=0 &&
        q.lifecycle_count<=LIFECYCLE_CAPACITY && needed>=0 &&
        l.count+q.lifecycle_count+needed<=LIFECYCLE_CAPACITY;
}
fn lifecycle_capture(l:Lifecycle&, q:Writes&) -> bool {
    if l.count<0 || l.count>LIFECYCLE_CAPACITY || q.lifecycle_count<0 ||
        q.lifecycle_count>LIFECYCLE_CAPACITY || l.count+q.lifecycle_count>LIFECYCLE_CAPACITY { return false; }
    for i in q.lifecycle_count {
        if lifecycle_kind(q.lifecycle_ids[i])!=q.lifecycle_kinds[i] ||
            q.lifecycle_kinds[i]<1 || q.lifecycle_kinds[i]>2 || q.lifecycle_generations[i]!=0 { return false; }
    }
    for i in q.lifecycle_count {
        let slot=l.count+i; l.ids[slot]=q.lifecycle_ids[i]; l.kinds[slot]=q.lifecycle_kinds[i];
        l.generations[slot]=q.lifecycle_generations[i];
    }
    l.count+=q.lifecycle_count; q.lifecycle_count=0; return true;
}
fn lifecycle_activate(l:Lifecycle&, q:Writes&) -> bool {
    if l.active { return true; }
    var candidate=q; if !setup_lifecycle(candidate,0) { return false; }
    if !lifecycle_capture(l,candidate) { return false; }
    q=candidate; l.active=true; return true;
}
fn lifecycle_take(l:Lifecycle&, kind:i32) -> i32 {
    for i in l.count {
        if l.kinds[i]!=kind { continue; }
        let id=l.ids[i]; var cursor=i;
        while cursor+1<l.count {
            l.ids[cursor]=l.ids[cursor+1]; l.kinds[cursor]=l.kinds[cursor+1];
            l.generations[cursor]=l.generations[cursor+1]; cursor+=1;
        }
        l.count-=1; return id;
    }
    return -1;
}
fn lifecycle_merge(q:Writes&, next:const Writes&) {
""");
    for field, i in gs::fields { if field.kind == gs::SIGNAL { format(out, "    if (next.mask&", (1 as u64) << i, ")!=0 { q.p", i, "=next.p", i, "; q.mask|=", (1 as u64) << i, "; }\n"); } }
    out.append("""
}
fn drain_lifecycle_default<Publish>(s:State&, q:Writes&, l:Lifecycle&) -> u64 {
    if s.active==0 || !l.active || l.draining { return 0; }
    if !lifecycle_capture(l,q) { return 0; }
    l.draining=true; var dirty:u64=0;
    for turn in LIFECYCLE_CAPACITY {
        let id=lifecycle_take(l,1); if id<0 { break; }
        let snapshot=s; var next=Writes{}; run_lifecycle_hook(id,snapshot,next);
        lifecycle_merge(q,next); let changed=commit(s,q); dirty|=changed; Publish(changed);
        if s.active==0 { l=Lifecycle{}; return dirty; }
    }
    let snapshot=s; var next=Writes{}; var ran=false;
    for turn in LIFECYCLE_CAPACITY {
        let id=lifecycle_take(l,2); if id<0 { break; }
        run_lifecycle_hook(id,snapshot,next); ran=true;
    }
    if ran { lifecycle_merge(q,next); let changed=commit(s,q); dirty|=changed; Publish(changed); }
    if s.active==0 { l=Lifecycle{}; return dirty; }
    l.draining=false; return dirty;
}
""");
}

fn owner_fields(out: u8[>..]&) { if enabled() { out.append("    lifecycle:model::Lifecycle=model::Lifecycle{},\n"); } }

fn owner_helpers(out: u8[>..]&, actions: bool) {
    if !enabled() { return; }
    format(out, "fn activate_lifecycle(m:Owner&) -> bool { if m.closed", if actions { "" } else { " || !m.has_view" }, " { return false; } return model::lifecycle_activate(m.lifecycle,m.writes); }\n");
    out.append("fn lifecycle_pending(m:const Owner&) -> bool { return m.lifecycle.active && (m.lifecycle.count>0 || m.writes.lifecycle_count>0); }\n");
    if !actions {
        out.append("fn lifecycle_commit_independent(m:Owner&,next:const model::Writes&) {\n    var committed=m.published; var writes=next; let changed=model::commit(committed,writes); m.published=committed;\n");
        for field, i in gs::fields {
            if field.kind != gs::SIGNAL { continue; }
            format(out, "    if (next.mask&", (1 as u64) << i, ")!=0 { m.current.v", i, "=committed.v", i, "; m.writes.mask&=~(", (1 as u64) << i, " as u64); }\n");
        }
        out.append("    model::settle(m.current,next.mask); m.dirty|=changed;\n}\n");
    }
    out.append("""
fn drain_lifecycle<Publish>(m:Owner&) -> u64 {
    if m.closed || !m.lifecycle.active || m.lifecycle.draining { return 0; }
    if !model::lifecycle_capture(m.lifecycle,m.writes) { return 0; }
    m.lifecycle.draining=true; var dirty:u64=0;
    for turn in model::LIFECYCLE_CAPACITY {
        let id=model::lifecycle_take(m.lifecycle,1); if id<0 { break; }
        let snapshot=m.published; var next=model::Writes{}; model::run_lifecycle_hook(id,snapshot,next);
""");
    if actions { out.append("        model::lifecycle_merge(m.writes,next); flush(m);\n"); }
    else { out.append("        if model::lifecycle_independent(id) { lifecycle_commit_independent(m,next); }\n        else { model::lifecycle_merge(m.writes,next); flush(m); }\n"); }
    out.append("""
        dirty|=m.dirty; Publish(0);
        if m.closed { m.lifecycle=model::Lifecycle{}; return dirty; }
    }
""");
    format(out, "    if ", if actions { "m.status!=q::PENDING && m.writes.mask==0" } else { "m.status==q::SUCCEEDED && m.writes.mask==0 && m.writes.refresh_mask==0 && m.current.ready==model::READY" }, " {\n");
    out.append("""
        let snapshot=m.published; var next=model::Writes{}; var ran=false;
        for turn in model::LIFECYCLE_CAPACITY {
            let id=model::lifecycle_take(m.lifecycle,2); if id<0 { break; }
            model::run_lifecycle_hook(id,snapshot,next); ran=true;
        }
        if ran { model::lifecycle_merge(m.writes,next); flush(m); dirty|=m.dirty; Publish(0); }
    }
    if m.closed { m.lifecycle=model::Lifecycle{}; return dirty; }
    m.lifecycle.draining=false; return dirty;
}

""");
}

// These checked anchors belong to the generated host skeleton, never to an
// authored expression. Keeping the extension here avoids duplicating the
// existing renderer/task-host adapters for lifecycle-enabled components.
fn replace_owned(out: u8[>..]&, old: const u8[:], replacement: const u8[:], required: bool = true) {
    var result: u8[>..] = []; var cursor: i64 = 0; var count: i64 = 0;
    while cursor < out.len {
        if cursor + old.len <= out.len && out[cursor..cursor + old.len] == old {
            result.append(replacement); cursor += old.len; count += 1;
        } else { result.push(out[cursor]); cursor += 1; }
    }
    if required { assert(count > 0); }
    out.clear(); out.append(result);
}

fn validate() {
    if !enabled() { return; }
    if gs::instances.len != 1 || gs::keyed_groups.len > 0 || gs::conditional_branches.len > 0 ||
        gs::loading_boundaries.len > 0 || gs::error_boundaries.len > 0 || gs::reveal_groups.len > 0 ||
        gs::collection_mode || gs::stream_output_mode {
        gs::error_node(gs::store("lifecycle callbacks currently require one static component without dynamic or UI boundaries"), gs::lifecycle_hooks[0].origin);
    }
    if gs::lifecycle_hooks.len > 16 { gs::error_node(gs::store("at most 16 lifecycle callback sites are supported in one component"), gs::lifecycle_hooks[16].origin); }
}

fn extend_owner(out: u8[>..]&, actions: bool) {
    if !enabled() { return; }
    replace_owned(out, "struct Owner {", "struct Owner {\n    lifecycle:model::Lifecycle=model::Lifecycle{},");
    if actions {
        replace_owned(out,
            "fn stage_with_publish<Publish>(m:Owner&,event:i32,input:const u8[:],text_input:bool,checked:i32)->u64 {",
            "fn stage_with_publish<Publish>(m:Owner&,event:i32,input:const u8[:],text_input:bool,checked:i32)->u64 {\n    if m.closed || !model::lifecycle_can_stage(m.lifecycle,m.writes,event) { return 0; }");
        replace_owned(out, "if launched!=0 { return launched; }", "if launched!=0 { assert(model::lifecycle_capture(m.lifecycle,m.writes)); return launched; }");
        replace_owned(out, "    if !HAS_INLINE_FLUSH { return model::stage(m.published,m.writes,event,0,checked,input,text_input,model::commit); }", "");
        replace_owned(out, "    m.writes=q; let changed=", "    if !model::lifecycle_capture(m.lifecycle,q) { s.active=0; return 0; }\n    m.writes=q; let changed=");
        replace_owned(out, "fn flush(m:Owner&)->u64 {\n    if m.closed { return 0; }", "fn flush(m:Owner&)->u64 {\n    if m.closed || !model::lifecycle_capture(m.lifecycle,m.writes) { return 0; }");
    } else {
        replace_owned(out,
            "fn stage_with_publish<Publish>(m:Owner&,event:i32,input:const u8[:],text_input:bool,checked:i32) -> u64 {",
            "fn stage_with_publish<Publish>(m:Owner&,event:i32,input:const u8[:],text_input:bool,checked:i32) -> u64 {\n    if !model::lifecycle_can_stage(m.lifecycle,m.writes,event) { return 0; }");
        replace_owned(out, "    if !HAS_INLINE_FLUSH { return model::stage_projected(m.published,m.writes,event,latest,0,checked,input,text_input,model::commit); }", "");
        replace_owned(out, "    m.writes=q; flush(m);", "    if !model::lifecycle_capture(m.lifecycle,q) { s.active=0; return 0; }\n    m.writes=q; flush(m);");
        replace_owned(out, "fn flush(m:Owner&) {\n    if m.closed || !m.has_view { return; }", "fn flush(m:Owner&) {\n    if m.closed || !m.has_view || !model::lifecycle_capture(m.lifecycle,m.writes) { return; }");
    }
    replace_owned(out, "m.writes=event_writes;", "if !model::lifecycle_capture(m.lifecycle,event_writes) { return 0; } m.writes=event_writes;");
    replace_owned(out, "m.closed=true; m.status=q::CANCELLED;", "m.closed=true; m.lifecycle=model::Lifecycle{}; m.status=q::CANCELLED;");
    owner_helpers(out, actions);
}

fn extend_async_client(out: u8[>..]&) {
    if !enabled() { return; }
    replace_owned(out,
        "fn update() -> u64 { drain(); let dirty=owner::published(state); if dirty!=0 { image[0]=state.published; publish(dirty); } diagnostics(); return dirty; }",
        "fn publish_lifecycle() -> u64 { drain(); let dirty=owner::published(state); if dirty!=0 { image[0]=state.published; publish(dirty); } return dirty; }\nfn update() -> u64 { let dirty=publish_lifecycle(); let callbacks=owner::drain_lifecycle(state) { ignored => publish_lifecycle() }; diagnostics(); return dirty|callbacks; }");
    replace_owned(out, "state=owner::restore(image[0]); resumed=true;", "state=owner::restore(image[0]); if !owner::activate_lifecycle(state) { return false; } resumed=true;");
    replace_owned(out, "run_effects(0); diagnostics(); return true;", "run_effects(0); if owner::lifecycle_pending(state) { host_schedule_flush(); } diagnostics(); return true;");
    replace_owned(out, "if state.writes.mask!=0 ||", "if owner::lifecycle_pending(state) || state.writes.mask!=0 ||");
}

fn extend_action_client(out: u8[>..]&) {
    if !enabled() { return; }
    replace_owned(out,
        "fn publish_inline()->u64{drain();let dirty=state::publish(current);if dirty!=0{image[0]=current.published;publish(dirty);}return dirty;}",
        "fn publish_lifecycle()->u64{drain();let dirty=state::publish(current);if dirty!=0{image[0]=current.published;publish(dirty);}return dirty;}\nfn publish_inline()->u64{let dirty=publish_lifecycle();let callbacks=state::drain_lifecycle(current){ignored=>publish_lifecycle()};return dirty|callbacks;}");
    replace_owned(out, "if current.closed{return false;}resumed=true;run_effects(0);return true;", "if current.closed||!state::activate_lifecycle(current){return false;}resumed=true;run_effects(0);if state::lifecycle_pending(current){host_schedule_flush();}return true;");
    replace_owned(out, "if result!=0{host_schedule_flush();}", "if result!=0||state::lifecycle_pending(current){host_schedule_flush();}");
}

fn extend_default_client(out: u8[>..]&, module_name: gs::Text) {
    if !enabled() { return; }
    var declaration: u8[>..] = []; format(declaration, "var pending_writes = ", gs::view(module_name), "::Writes {};\nvar lifecycle=", gs::view(module_name), "::Lifecycle{};");
    var old:         u8[>..] = []; format(old, "var pending_writes = ", gs::view(module_name), "::Writes {};"); replace_owned(out, old, declaration);
    var activation:  u8[>..] = []; format(activation, "    if !", gs::view(module_name), "::lifecycle_activate(lifecycle,pending_writes) { return false; }\n    resumed = true; run_effects(0); if lifecycle.count>0 { host_schedule_flush(); } return true;");
    replace_owned(out, "    resumed = true; run_effects(0); return true;", activation);
    var guard_text: u8[>..] = []; format(guard_text, "if !resumed || image[0].active == 0 { return 0; }\n    if !", gs::view(module_name), "::lifecycle_can_stage(lifecycle,pending_writes,id) { return 0; }");
    // The event entry is checked before ref operations and before staging.
    old.clear(); old.append("export fn event(id: i32) -> u64 {\n    if !resumed || image[0].active == 0 { return 0; }");
    var event: u8[>..] = []; event.append("export fn event(id: i32) -> u64 {\n    "); event.append(guard_text); replace_owned(out, old, event);
    old.clear(); old.append("export fn event_checked(id: i32, checked: i32) -> u64 {\n    if !resumed || image[0].active == 0 || checked < 0 || checked > 1 { return 0; }");
    event.clear(); event.append(old); format(event, "\n    if !", gs::view(module_name), "::lifecycle_can_stage(lifecycle,pending_writes,id) { return 0; }"); replace_owned(out, old, event);
    old.clear(); old.append("export fn event_text(id:i32,generation:i64=0) -> u64 { if !resumed || image[0].active==0 || generation!=0 { return 0; }");
    event.clear(); event.append(old); format(event, " if !", gs::view(module_name), "::lifecycle_can_stage(lifecycle,pending_writes,id) { return 0; }"); replace_owned(out, old, event, false);
    replace_owned(out, "if pending_writes.mask != 0 {", "if pending_writes.mask != 0 || pending_writes.lifecycle_count != 0 {", false);
    replace_owned(out, "if pending_writes.mask!=0 {", "if pending_writes.mask!=0 || pending_writes.lifecycle_count!=0 {", false);
    old.clear(); format(old, "    let dirty = ", gs::view(module_name), "::commit(state, writes);");
    var capture:      u8[>..] = []; format(capture, "    if !", gs::view(module_name), "::lifecycle_capture(lifecycle,writes) { return 0; }\n"); capture.append(old); replace_owned(out, old, capture);
    var continuation: u8[>..] = []; format(continuation, "publish(dirty, leaf_dirty); let callbacks=", gs::view(module_name), "::drain_lifecycle_default(state,writes,lifecycle) { changed => publish(changed) }; return dirty|callbacks;");
    replace_owned(out, "publish(dirty, leaf_dirty); return dirty;", continuation);
    var dispose: u8[>..] = []; format(dispose, "pending_writes.mask = 0; pending_writes.lifecycle_count=0; lifecycle=", gs::view(module_name), "::Lifecycle{};");
    replace_owned(out, "pending_writes.mask = 0;", dispose);
}
