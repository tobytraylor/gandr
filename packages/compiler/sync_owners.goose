// B007: synchronous owned conditional views.
//
// This emitter deliberately has no task Program, task-host import, or async
// completion entry point. It reuses the model's conditional branch metadata
// and component_scopes solely for generation-qualified child ownership.
namespace sync_owners_compiler;
import std;
import common;
import lower;
import async;
import emit;
import conditional_emit;
import syntax from "../highlight";
import text from "../runtime/tasks/third_party/goose_text";

fn emit_owner(module: gs::Text, owner: gs::Text) -> u8[>..] {
    var out: u8[>..] = [];
    let runtime = gs::quoted(async_compiler::runtime_path);
    format(out, "// Generated synchronous owned-view owner.\nnamespace ", gs::view(owner), ";\nimport std;\nimport ", gs::view(module), ";\nimport async_tasks from ", gs::view(runtime), ";\nimport async_tasks.component_scopes;\nnamespace model=", gs::view(module), "; namespace q=async_tasks; namespace life=component_scopes;\n");
    format(out, "const INSTANCES:i64=", gs::instances.len, ";\n");
    out.append("struct Owner { published:model::State,current:model::State,writes:model::Writes,children:life::Tree,mount_error:u64=0,effect_cleanup_instances:u64=0,error:q::Error=q::Error{},dirty:u64=0,has_view:bool=false,closed:bool=false,status:i32=q::SUCCEEDED,flush_boundary:bool=false }\n");
    out.append("fn empty()->Owner { let s=model::State{}; Owner{published:s,current:s,writes:model::Writes{},children:life::empty()} }\n");
    out.append("fn instance_fields(index:i32)->u64 {\n");
    for inst, i in gs::instances { var mask: u64 = 0; for f, j in gs::fields { if f.instance == i { mask |= (1 as u64) << j; } } format(out, " if index==", i, " { return ", mask, "; }\n"); }
    out.append(" return 0; }\nfn live_fields(m:const Owner&)->u64 { var mask:u64=0; for i in INSTANCES { if life::live(m.children,i as i32) { mask|=instance_fields(i as i32); } } return mask; }\n");
    out.append("fn queued_matches(m:const Owner&,s:const model::State&)->bool {\n");
    for f, i in gs::fields { if f.kind == gs::SIGNAL { format(out, " if (m.writes.mask & ", (1 as u64) << i, ")!=0 && s.v", i, "!=m.writes.p", i, " { return false; }\n"); } }
    out.append(" return true; }\n");
    out.append("fn differences(a:const model::State&,b:const model::State&)->u64 { var mask:u64=0;\n");
    for f, i in gs::fields { format(out, " if a.v", i, "!=b.v", i, " { mask|=", (1 as u64) << i, "; }\n"); }
    out.append(" return mask; }\n");
    conditional_compiler::owner_helpers(out, true);
    out.append("fn sync_publish(m:Owner&) -> u64 { if m.closed || m.mount_error!=0 { return 0; } var changed=model::commit(m.current,m.writes,m.current.enabled); sync_branches(m); if m.mount_error!=0 { m.status=q::FAILED; m.error=q::Error{kind:q::CAPACITY}; return 0; } model::commit(m.current,m.writes,m.current.enabled); let before=m.published; let dirty=changed|differences(before,m.current); let mask=dirty;\n");
    conditional_compiler::publish_metadata(out);
    out.append(" m.published=m.current; m.writes=model::Writes{}; m.dirty|=dirty; m.flush_boundary=dirty!=0; m.has_view=true; m.status=q::SUCCEEDED; return dirty; }\n");
    out.append("fn begin()->Owner { var m=empty(); m.children=life::begin();\n");
    for inst, i in gs::instances { format(out, " life::add(m.children,", inst.parent, ");\n"); }
    out.append(" m.current=model::initial(); m.published=m.current; initialize_lifetimes(m); m.has_view=true; return m; }\n");
    out.append("fn initialize_lifetimes(m:Owner&) {\n"); conditional_compiler::initialize_lifetimes(out); out.append("}\n");
    out.append("fn restore(s:model::State)->Owner { var m=empty(); if !model::valid(s) { m.closed=true; m.status=q::FAILED; m.error=q::Error{kind:q::INVALID}; return m; } m.children=life::begin();\n");
    for inst, i in gs::instances { format(out, " life::add(m.children,", inst.parent, ");\n"); }
    out.append(" m.published=s;m.current=s;initialize_lifetimes(m);m.has_view=true;return m; }\n");
    out.append("fn event_flush<Publish>(s:model::State&,q:model::Writes&,m:Owner&,event:i32,h:life::Handle)->u64 { if m.closed||!m.has_view||!accepts_event(m,event,h){s.active=0;return 0;} m.writes=q; let dirty=sync_publish(m); if m.mount_error!=0{s.active=0;Publish(0);return 0;} m.flush_boundary=dirty!=0; Publish(0); if m.closed||!m.has_view||!accepts_event(m,event,h){s.active=0;return 0;} q=m.writes;s=m.published;return dirty; }\nfn stage_scoped_with_publish<Publish>(m:Owner&,event:i32,h:life::Handle,input:const u8[:],text_input:bool,checked:i32)->u64 { if !accepts_event(m,event,h){return 0;} let latest=latest_state(m); var projected=m.published; var event_writes=m.writes; let result=model::stage_projected(projected,event_writes,event,latest,0,checked,input,text_input){s,q=>event_flush(s,q,m,event,h){ignored=>Publish(ignored)}}; if m.closed||!m.has_view||!accepts_event(m,event,h){return 0;} m.writes=event_writes; return result; }\nfn stage_with_publish<Publish>(m:Owner&,event:i32,input:const u8[:],text_input:bool,checked:i32)->u64 { let at=event_instance(event); if at<0{return 0;} var h=child(m,at); h.generation=event_generation(m,at); return stage_scoped_with_publish(m,event,h,input,text_input,checked){ignored=>Publish(ignored)}; }\n");
    out.append("fn stage(m:Owner&,event:i32)->u64 { return stage_with_publish(m,event,[],false,-1){ignored=>0}; }\nfn flush(m:Owner&)->u64 { if m.closed{return 0;} return sync_publish(m); }\nfn published(m:Owner&)->u64 { let d=m.dirty;m.dirty=0;m.flush_boundary=false;return d; }\nfn take_effect_cleanup(m:Owner&)->u64 { let mask=m.effect_cleanup_instances;m.effect_cleanup_instances=0;return mask; }\nfn flush_pending(m:const Owner&)->bool{return m.flush_boundary;}\nfn event_instance(index:i32)->i32 {\n");
    for ev, i in gs::events { format(out, " if index==", i, " { return ", ev.instance, "; }\n"); }
    out.append(" return -1; }\nfn event_generation(m:const Owner&,index:i32)->i64 { return child(m,index).generation; }\nfn child(m:const Owner&,index:i32)->life::Handle{return life::handle(m.children,index);}\nfn accepts_event(m:const Owner&,event:i32,h:life::Handle)->bool{return !m.closed && m.mount_error==0 && life::accepts(m.children,h) && event_instance(event)==h.slot;}\nfn stage_scoped(m:Owner&,event:i32,h:life::Handle)->u64{return stage_scoped_with_publish(m,event,h,[],false,-1){ignored=>0};}\nfn latest_state(m:const Owner&)->model::State{if m.mount_error!=0{return m.published;}var s=m.current;var q=m.writes;model::commit(s,q,m.current.enabled);return s;}\nfn dispose(m:Owner&){if m.closed{return;}life::retire(m.children,life::handle(m.children,0));m.closed=true;m.status=q::CANCELLED;m.writes=model::Writes{};m.published.active=0;m.current.active=0;}\nfn status(m:const Owner&)->i32{return m.status;}\nfn error(m:const Owner&)->i32{return m.error.kind;}\nfn pending(m:const Owner&)->u64{return m.writes.mask;}\n");
    return out;
}

fn emit_client(module: gs::Text, owner: gs::Text) -> u8[>..] {
    var out: u8[>..] = [];
    let runtime = gs::quoted(async_compiler::runtime_path);
    format(out, "// Generated synchronous owned-view browser client.\nimport std;\nimport ", gs::view(module), ";\nimport ", gs::view(owner), ";\nimport async_tasks from ", gs::view(runtime), ";\n");
    if gs::effects_mode { format(out, "import ", gs::view(gs::effects_support_namespace), ";\n"); }
    if gs::effects.len > 0 { out.append("import async_tasks.async_values;\nnamespace av=async_values;\n"); }
    format(out, "namespace model=", gs::view(module), "; namespace owner=", gs::view(owner), ";\nextern fn host_text(id:i32,text:const u8[:]); extern fn host_attribute(id:i32,name:const u8[:],value:const u8[:]); extern fn host_property(id:i32,name:const u8[:],value:bool); extern fn host_remove(); extern fn host_schedule_flush();\nvar image:model::State[1]=[model::State{}];var state=owner::empty();var resumed=false;\n");
    conditional_compiler::client_globals(out, true);
    gs::emit_frame_restore(out, module);
    // Emit the normal binding publication, which is safe because the owner
    // state and visibility helpers have the same names as async-view owners.
    gs::emit_publication(out, module);
    if gs::effects_mode { out.append("fn cleanup_before_publish(){let cleanup=owner::take_effect_cleanup(state);if cleanup!=0{cleanup_effects(cleanup);}}\nfn cleanup_before_dispose(){dispose_effects();}\n"); }
    else { out.append("fn cleanup_before_publish(){}\nfn cleanup_before_dispose(){}\n"); }
    out.append("export fn resume()->bool{if resumed||!restore_state_frame(image){return false;}state=owner::restore(image[0]);if state.closed{return false;}resumed=true;restore_branches();run_effects(0);return true;}\nfn publish_inline()->u64{if state.mount_error!=0{dispose();return 0;}cleanup_before_publish();let d=owner::published(state);if d!=0{image[0]=state.published;publish(d);}return d;}\nexport fn event(id:i32)->u64{if !resumed||state.closed{return 0;}let r=owner::stage_with_publish(state,id,[],false,-1){ignored=>publish_inline()};if r!=0{host_schedule_flush();}return r;}\nexport fn flush()->u64{if !resumed{return 0;}owner::flush(state);return publish_inline();}\nexport fn pending()->u64{return owner::pending(state);}\nexport fn read(index:i32)->i64{return model::read(image[0],index);}\nexport fn read_latest(index:i32)->i64{let p=owner::latest_state(state);return model::read(p,index);}\nexport fn snapshot_size()->i64{return to_bytes(image).len;}\nexport fn dispose(){if resumed&&!state.closed{cleanup_before_dispose();owner::dispose(state);image[0].active=0;host_remove();resumed=false;}}\nfn main(){}\n");
    return out;
}
