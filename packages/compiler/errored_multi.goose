// Multiple static error scopes over the canonical task/owner publication model.
namespace multi_error_compiler;
import std;
import common;
import lower;

fn state_fields(out: u8[>..]&) {
    let n = gs::error_boundaries.len;
    format(out, "    error_visible:u64=0, error_generation:i64[", n, "]=[1;", n, "], error_info:failures::FailureInfo[", n, "]=[failures::FailureInfo{};", n, "],\n");
}
fn validation(out: u8[>..]&) {
    format(out, " && (s.error_visible & ~(", ((1 as u64) << gs::error_boundaries.len) - 1, " as u64))==0");
    for boundary, b in gs::error_boundaries {
        let bit = (1 as u64) << b;
        format(out, " && s.error_generation[", b, "]>0 && (((s.error_visible & ", bit, ")!=0 && failures::valid_info(s.error_info[", b, "])) || ((s.error_visible & ", bit, ")==0 && s.error_info[", b, "].category==0 && s.error_info[", b, "].code==0 && s.error_info[", b, "].message.len==0 && av::valid(s.error_info[", b, "].message)))");
    }
}
fn model_helpers(out: u8[>..]&) {
    format(out, "const ERROR_COUNT:i64=", gs::error_boundaries.len, ";\n");
    out.append("fn error_epoch(s:const State&,boundary:i32) -> i64 { assert(boundary>=0 && boundary<ERROR_COUNT);return s.error_generation[boundary]; }\nfn public_error(s:const State&,boundary:i32) -> failures::FailureInfo {assert(boundary>=0 && boundary<ERROR_COUNT);return s.error_info[boundary];}\nfn handled_fields(s:const State&) -> u64 {var mask:u64=0;\n");
    for boundary, b in gs::error_boundaries { format(out, "    if (s.error_visible & ", (1 as u64) << b, ")!=0 {mask|=", gs::errored_fields(b), ";}\n"); }
    out.append("    return mask;\n}\nrecursive fn error_html(out:u8[>..]&,s:const State&,boundary:i32) {\n");
    for boundary, b in gs::error_boundaries { format(out, "    if boundary==", b, " {if error_range_active(s,", b, "){if (s.error_visible & ", (1 as u64) << b, ")!=0 {\n", gs::view(boundary.fallback), "    }else{\n", gs::view(boundary.html), "    }}}\n"); }
    out.append("}\nrecursive fn errored_range(out:u8[>..]&,s:const State&,boundary:i32) {\n");
    for boundary, b in gs::error_boundaries { let id = gs::conditional_branches.len + gs::loading_boundaries.len + b; format(out, "    if boundary==", b, " {out.append(\"<!--gs-branch:", id, ":start-->\");error_html(out,s,", b, ");out.append(\"<!--gs-branch:", id, ":end-->\");}\n"); }
    out.append("}\nfn error_range_active(s:const State&,boundary:i32) -> bool {\n");
    for boundary, b in gs::error_boundaries {
        let errors = gs::error_ancestors(boundary.parent); let loading = gs::loading_ancestors(boundary.loading);
        format(out, "    if boundary==", b, " {return (s.error_visible & ", errors, ")==0");
        if boundary.branch >= 0 { format(out, " && (s.branches & ", (1 as u64) << boundary.branch, ")!=0"); }
        if gs::loading_boundaries.len > 0 { format(out, " && (s.loading_content & ", loading, ")==", loading); }
        out.append(";}\n");
    }
    format(out, "    return false;\n}\nfn required_fields(s:const State&) -> u64 {return ", if gs::conditional_branches.len > 0 { "s.enabled" } else { "READY" }, " & ~handled_fields(s);}\nfn valid(s:const State&) -> bool {return well_formed(s) && (s.ready & required_fields(s))==required_fields(s)");
    for boundary, b in gs::loading_boundaries {
        out.append(" && ("); if boundary.branch >= 0 { format(out, "!loading_active(s,", b, ") || "); } if boundary.errored >= 0 { format(out, "(s.error_visible & ", gs::error_ancestors(boundary.errored), ")!=0 || "); }
        format(out, "(s.loading_content & ", (1 as u64) << b, ")!=0)");
    }
    out.append(";}\nfn renderable(s:const State&) -> bool {return well_formed(s) && (s.ready & ");
    if gs::loading_boundaries.len > 0 { out.append("(view_fields(s) & required_fields(s)))==(view_fields(s) & required_fields(s));}\n"); }
    else { out.append("required_fields(s))==required_fields(s);}\n"); }
}
fn client_globals(out: u8[>..]&) {
    if gs::loading_boundaries.len == 0 && gs::conditional_branches.len == 0 { out.append("extern fn host_branch_remove(id:i32);\nextern fn host_branch_place(id:i32,html:const u8[:]);\n"); }
    let n = gs::error_boundaries.len;
    out.append("export fn event_component(id:i32,generation:i64) -> u64 {if !resumed || state.closed {return 0;}let mask=owner::event_component(state,id,generation);if state.writes.mask!=0 || state.writes.refresh_mask!=0 || reset_pending() {host_schedule_flush();}return mask;}\n");
    format(out, "var rendered_error_active:u64=0;var rendered_error_visible:u64=0;var rendered_error_generation:i64[", n, "]=[0;", n, "];\nfn restore_errored(){rendered_error_active=0;\n");
    for boundary, b in gs::error_boundaries { format(out, "    if model::error_range_active(image[0],", b, "){rendered_error_active|=", (1 as u64) << b, ";}\n"); }
    out.append("    rendered_error_visible=image[0].error_visible;rendered_error_generation=image[0].error_generation;}\n");
}
fn client_publish(out: u8[>..]&) {
    // Discovery order is outer-to-inner. A newly materialized ancestor already
    // contains its descendant ranges; old/new activity prevents duplicate patching.
    for boundary, b in gs::error_boundaries {
        let bit = (1 as u64) << b; let id = gs::conditional_branches.len + gs::loading_boundaries.len + b;
        format(out, "    if model::error_range_active(s,", b, ") && (rendered_error_active & ", bit, ")!=0 && (((rendered_error_visible ^ s.error_visible) & ", bit, ")!=0 || rendered_error_generation[", b, "]!=s.error_generation[", b, "]) {host_branch_remove(", id, ");text.clear();model::error_html(text,s,", b, ");host_branch_place(", id, ",text);}\n");
    }
    out.append("    rendered_error_active=0;\n");
    for boundary, b in gs::error_boundaries { format(out, "    if model::error_range_active(s,", b, "){rendered_error_active|=", (1 as u64) << b, ";}\n"); }
    out.append("    rendered_error_visible=s.error_visible;rendered_error_generation=s.error_generation;\n");
}
fn owner_helpers(out: u8[>..]&) {
    let n = gs::error_boundaries.len;
    format(out, "const ERROR_COUNT:i64=", n, ";\nfn error_fields(boundary:i32) -> u64 {\n");
    for boundary, b in gs::error_boundaries { format(out, "    if boundary==", b, "{return ", gs::errored_fields(b), ";}\n"); }
    out.append("    return 0;}\nfn error_owned_fields(boundary:i32) -> u64 {\n");
    // Invalidating a parent computation must preserve independent child failures.
    for boundary, b in gs::error_boundaries { var mask: u64 = 0; for field, i in gs::fields { if gs::instances[field.instance].errored == b && !gs::instances[field.instance].error_fallback { mask |= (1 as u64) << i; } } format(out, "    if boundary==", b, "{return ", mask, ";}\n"); }
    out.append("    return 0;}\nfn error_dependencies(boundary:i32) -> u64 {\n");
    for boundary, b in gs::error_boundaries {
        var deps = gs::errored_fields(b) | gs::errored_dependencies(b);
        for branch in gs::conditional_branches { if branch.first >= boundary.first && branch.end <= boundary.end { deps |= branch.condition.deps; } }
        format(out, "    if boundary==", b, "{return ", deps, ";}\n");
    }
    out.append("    return 0;}\nfn error_async(boundary:i32) -> u64 {\n");
    for boundary, b in gs::error_boundaries { var mask: u64 = 0; for signal in gs::async_signals { let bit = (1 as u64) << signal.field; if (gs::errored_fields(b) & bit) != 0 { mask |= bit; } } format(out, "    if boundary==", b, "{return ", mask, ";}\n"); }
    out.append("    return 0;}\nfn error_descendants(boundary:i32) -> u64 {\n");
    for boundary, b in gs::error_boundaries { var mask: u64 = 0; for child, c in gs::error_boundaries { if gs::error_descendant(c, b) { mask |= (1 as u64) << c; } } format(out, "    if boundary==", b, "{return ", mask, ";}\n"); }
    out.append("    return 0;}\nfn error_for_field(field:u64) -> i32 {\n");
    for signal in gs::async_signals { let boundary = gs::instances[gs::fields[signal.field].instance].errored; if boundary >= 0 { format(out, "    if field==", (1 as u64) << signal.field, "{return ", boundary, ";}\n"); } }
    out.append("    return -1;}\nfn error_mask(m:const Owner&) -> u64 {var mask:u64=0;for b in ERROR_COUNT {if (m.error_latched & ((1 as u64)<<b))!=0 {mask|=error_fields(b as i32);}}return mask;}\nfn retire_error_branch(m:Owner&,fields:u64) {\n    for b in ERROR_COUNT { let bit=(1 as u64)<<b; let owned=error_fields(b as i32);\n        if (fields & owned)!=owned || (m.error_latched & bit)==0 { continue; }\n        m.error_latched &= ~bit; m.failed &= ~error_owned_fields(b as i32);\n        m.current.error_visible &= ~bit;\n        m.current.error_info[b]=failures::FailureInfo{};\n        if m.current.error_generation[b]<q::MAX { m.current.error_generation[b]+=1; }\n    }\n}\n");
    out.append(if gs::conditional_branches.len > 0 { "fn error_ready(m:const Owner&) -> u64 { m.current.ready | ~m.current.enabled }\n" } else { "fn error_ready(m:const Owner&) -> u64 { m.current.ready }\n" });
    out.append("""
fn error_invalidate(m:Owner&,mask:u64) {
    var clear:u64=0;
    for b in ERROR_COUNT {if (mask & error_fields(b as i32))!=0 {clear|=(1 as u64)<<b;}}
    m.error_latched &= ~clear;
    for b in ERROR_COUNT {if (clear & ((1 as u64)<<b))!=0 {
        m.failed &= ~error_owned_fields(b as i32);
        m.current.error_visible=(m.current.error_visible & ~((1 as u64)<<b))|(m.published.error_visible & ((1 as u64)<<b));
        m.current.error_generation[b]=m.published.error_generation[b];m.current.error_info[b]=m.published.error_info[b];
    }}
}
fn handle_error(m:Owner&,field:u64,error:q::Error,status:i32) -> bool {
    let boundary=error_for_field(field);
    if boundary<0 || (status!=q::FAILED && status!=q::TIMED_OUT) {return false;}
    let info,ok=failures::default_projection(error);if !ok {return false;}
    let bit=(1 as u64)<<boundary;let descendants=error_descendants(boundary);
    if (m.error_latched & bit)==0 {
        for b in ERROR_COUNT {if (descendants & ((1 as u64)<<b))!=0 && m.current.error_generation[b]>=q::MAX {return false;}}
        for b in ERROR_COUNT {if (descendants & ((1 as u64)<<b))!=0 {m.current.error_generation[b]++;}}
        m.error_latched|=bit;m.current.error_visible|=bit;m.current.error_info[boundary]=info;
    }
    m.failed|=field;m.error=error;m.failure_status=status;retire_mask(m,error_fields(boundary));return true;
}
fn error_publish_mask(m:const Owner&,pending:u64,var mask:u64) -> u64 {
    let handled=error_mask(m);
    for b in ERROR_COUNT {
        let bit=(1 as u64)<<b;let fields=error_fields(b as i32);let coherent=queued_matches_mask(m,m.current,error_dependencies(b as i32));
        if (m.error_latched & bit)!=0 && coherent && (pending & fields)!=0 {mask|=fields;}
        if (m.published.error_visible & bit)!=0 && (m.error_latched & bit)==0 && (pending & error_dependencies(b as i32))!=0 {
            // Preserve the recovery lane until descendants produce fresh output.
            if (m.current.error_visible & bit)!=0 || ((error_ready(m)|handled) & fields)!=fields || !coherent {return 0;}
            mask|=fields;
        }
    }
    return mask;
}
fn publish_error(m:Owner&,mask:u64) {
    for b in ERROR_COUNT {let bit=(1 as u64)<<b;if (mask & error_fields(b as i32))!=0 {
        if ((m.published.error_visible ^ m.current.error_visible) & bit)!=0 || m.published.error_generation[b]!=m.current.error_generation[b] {m.dirty|=0x8000000000000000|error_fields(b as i32);}
        m.published.error_visible=(m.published.error_visible & ~bit)|(m.current.error_visible & bit);
        m.published.error_generation[b]=m.current.error_generation[b];m.published.error_info[b]=m.current.error_info[b];
    }}
}
fn recover_error(m:Owner&) {
    let handled=error_mask(m);
    for b in ERROR_COUNT {let bit=(1 as u64)<<b;let fields=error_fields(b as i32);
        if (m.error_latched & bit)==0 && (m.current.error_visible & bit)!=0 && ((error_ready(m)|handled) & fields)==fields && queued_matches_mask(m,m.current,error_dependencies(b as i32)) {
            m.current.error_visible &= ~bit;m.current.error_info[b]=failures::FailureInfo{};
        }
    }
}
fn restore_error(m:Owner&) {
    m.error_latched=m.current.error_visible;
    for b in ERROR_COUNT {if (m.error_latched & ((1 as u64)<<b))!=0 {m.failed|=error_async(b as i32) & error_owned_fields(b as i32);m.error=q::Error{kind:m.current.error_info[b].category};m.failure_status=q::FAILED;}}
}
""");
    format(out, "fn take_reset(m:Owner&) -> i64[", n, "] {let epochs=m.writes.reset_error;m.writes.reset_error=[0;", n, "];return epochs;}\n");
    out.append("""
fn reset_error(m:Owner&,epochs:const i64[:]) {
    if m.mount_failed { return; }
    for b in ERROR_COUNT {
        let epoch=epochs[b];let bit=(1 as u64)<<b;
        if epoch<=0 || m.closed || (m.error_latched & bit)==0 || (m.published.error_visible & bit)==0 || epoch!=m.published.error_generation[b] || epoch!=m.current.error_generation[b] || !model::error_range_active(m.published,b as i32) {continue;}
        let fields=error_fields(b as i32);let async_fields=error_async(b as i32);
        var requested=impact((m.failed | (async_fields & ~m.current.ready)) & async_fields) & fields;
        if requested==0 {requested=impact(async_fields) & fields;}
        join_lane(m,requested);invalidate(m,requested);m.forced|=requested;service(m);
    }
}
fn fallback_boundary(index:i32) -> i32 {
""");
    for inst, i in gs::instances { if inst.error_fallback { format(out, "    if index==", i, "{return ", inst.errored, ";}\n"); } }
    out.append("    return -1;}\nfn fallback_instance(index:i32) -> bool {return fallback_boundary(index)>=0;}\nfn errored_visible(m:const Owner&,index:i32) -> bool {\n");
    for inst, i in gs::instances { if inst.errored >= 0 {
        let bit = (1 as u64) << inst.errored; let mask = gs::error_ancestors(inst.errored);
        format(out, "    if index==", i, " {return (m.published.error_visible & ", mask, ")==", if inst.error_fallback { bit } else { 0 }, ";}\n");
    } }
    out.append("""
    return true;
}
fn event_generation(m:const Owner&,index:i32) -> i64 {let b=fallback_boundary(index);if b>=0 {return m.published.error_generation[b];}return child(m,index).generation;}
fn accepts_event(m:const Owner&,event:i32,handle:life::Handle) -> bool {
    if m.mount_failed { return false; }
    if handle.slot!=event_instance(event) {return false;}
    let b=fallback_boundary(handle.slot);
    if b>=0 {return (m.error_latched & ((1 as u64)<<b))!=0 && (m.published.error_visible & ((1 as u64)<<b))!=0 && m.current.error_generation[b]==m.published.error_generation[b] && handle.tree==m.children.identity && life::live(m.children,handle.slot) && handle.generation==m.published.error_generation[b];}
    return life::accepts(m.children,handle);
}
fn event_component(m:Owner&,event:i32,generation:i64) -> u64 {var handle=child(m,event_instance(event));handle.generation=generation;return stage_scoped(m,event,handle);}
""");
}
