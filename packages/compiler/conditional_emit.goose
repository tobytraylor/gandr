// Bounded conditional GSX: syntax/state/DOM machinery remains compiler-generated Goose.
namespace conditional_compiler;
import std;
import common;
import lower;
fn state_fields(out: u8[>..]&) {
    if gs::conditional_branches.len == 0 { return; }
    if gs::keyed_conditions() { format(out, "    branch_key:i64[", gs::conditional_branches.len, "]=[0;", gs::conditional_branches.len, "],\n"); }
    format(out, "    enabled:u64=READY, branches:u64=0, branch_generation:i64[", gs::conditional_branches.len, "]=[1;", gs::conditional_branches.len, "],\n");
}
fn initial(out: u8[>..]&) {
    if gs::conditional_branches.len == 0 { return; }
    format(out, "    s.enabled=", gs::branch_fields(-1), ";\n");
}
fn initialize(out: u8[>..]&) {
    if gs::conditional_branches.len == 0 { return; }
    for branch, i in gs::conditional_branches {
        if branch.keyed { format(out, "    if ", gs::view(branch.condition.code), " { s.branch_key[", i, "]=", gs::view(gs::stored(branch.key)), "; }\n"); }
        if branch.parent < 0 { format(out, "    if ", gs::view(branch.condition.code), " { s.branches|=", (1 as u64) << i, "; s.enabled|=", gs::branch_fields(i), "; seed_branch(s,", i, "); }\n"); }
        else { format(out, "    if (s.branches & ", (1 as u64) << branch.parent, ")!=0 && ", gs::view(branch.condition.code), " { s.branches|=", (1 as u64) << i, "; s.enabled|=", gs::branch_fields(i), "; seed_branch(s,", i, "); }\n"); }
    }
}
fn validation(out: u8[>..]&) {
    if gs::conditional_branches.len == 0 { return; }
    format(out, " && (s.branches & ~(", ((1 as u64) << gs::conditional_branches.len) - 1, " as u64))==0 && s.enabled==expected_enabled(s)");
    out.append(if gs::loading_boundaries.len > 0 { " && (s.ready & ~s.enabled)==0" } else { " && s.ready==s.enabled" });
    for branch, i in gs::conditional_branches {
        format(out, " && s.branch_generation[", i, "]>0");
        if branch.parent >= 0 { format(out, " && ((s.branches & ", (1 as u64) << branch.parent, ")!=0 || (s.branches & ", (1 as u64) << i, ")==0)"); }
    }
    if gs::keyed_conditions() { for branch, i in gs::conditional_branches {
        if branch.keyed {
            format(out, " && (((s.branches & ", (1 as u64) << i, ")!=0)==(");
            if branch.parent >= 0 { format(out, "((s.branches & ", (1 as u64) << branch.parent, ")!=0 && "); }
            out.append(gs::view(branch.condition.code));
            if branch.parent >= 0 { out.append(")"); }
            format(out, ")) && s.branch_key[", i, "]==(if (s.branches & ", (1 as u64) << i, ")!=0 { ", gs::view(gs::stored(branch.key)), " } else { 0 })");
        }
        else {
            format(out, " && (((s.branches & ", (1 as u64) << i, ")!=0)==(");
            if branch.parent >= 0 { format(out, "((s.branches & ", (1 as u64) << branch.parent, ")!=0 && "); }
            out.append(gs::view(branch.condition.code));
            if branch.parent >= 0 { out.append(")"); }
            format(out, ")) && s.branch_key[", i, "]==0");
        }
    } }
    for f, i in gs::fields {
        let b = gs::instances[f.instance].branch;
        if b >= 0 { format(out, " && (((s.branches & ", (1 as u64) << b, ")!=0) || s.v", i, "==", gs::view(gs::zero_value(f.value.typ)), ")"); }
    }
}
fn model_helpers(out: u8[>..]&) {
    if gs::conditional_branches.len == 0 { return; }
    format(out, "fn expected_enabled(s:const State&) -> u64 { var mask:u64=", gs::branch_fields(-1), ";\n");
    for branch, i in gs::conditional_branches {
        if branch.parent < 0 { format(out, "    if (s.branches & ", (1 as u64) << i, ")!=0 { mask|=", gs::branch_fields(i), "; }\n"); }
        else { format(out, "    if (s.branches & ", (1 as u64) << i, ")!=0 && (s.branches & ", (1 as u64) << branch.parent, ")!=0 { mask|=", gs::branch_fields(i), "; }\n"); }
    }
    out.append("    return mask;\n}\nfn seed_branch(s:State&,branch:i32) {\n");
    for branch, b in gs::conditional_branches {
        format(out, "    if branch==", b, " {\n");
        for f, i in gs::fields {
            if gs::instances[f.instance].branch != b || f.kind == gs::ASYNC_SIGNAL { continue; }
            format(out, "        if (s.ready & ", f.value.deps, ")==", f.value.deps, " { s.v", i, "=", gs::view(gs::stored(f.value)), "; s.ready|=", (1 as u64) << i, "; }\n");
        }
        out.append("    }\n");
    }
    out.append("}\nfn clear_branch(s:State&,branch:i32) {\n");
    for branch, b in gs::conditional_branches {
        format(out, "    if branch==", b, " { s.ready &= ~(", gs::branch_fields(b), " as u64);\n");
        if gs::keyed_conditions() { format(out, "        s.branch_key[", b, "]=0;\n"); }
        for f, i in gs::fields { if gs::instances[f.instance].branch == b { format(out, "        s.v", i, "=", gs::view(gs::zero_value(f.value.typ)), ";\n"); } }
        for boundary, l in gs::loading_boundaries { if boundary.branch == b { format(out, "        s.loading_content &= ~(", (1 as u64) << l, " as u64);\n"); } }
        out.append("    }\n");
    }
    out.append("}\nrecursive fn branch_html(out:u8[>..]&,s:const State&,branch:i32) {\n");
    for branch, i in gs::conditional_branches { format(out, "    if branch==", i, " && (s.branches & ", (1 as u64) << i, ")!=0 {\n", gs::view(branch.html), "    }\n"); }
    out.append("}\n");
}
fn owner_helpers(out: u8[>..]&, synchronous: bool = false) {
    if gs::conditional_branches.len == 0 { return; }
    out.append("""
const STRUCTURE:u64=0x8000000000000000;
""");
    out.append("recursive fn branch_visible(m:const Owner&,branch:i32) -> bool {\n");
    for branch, b in gs::conditional_branches {
        format(out, "    if branch==", b, " { return (m.published.branches & ", (1 as u64) << b, ")!=0 && m.published.branch_generation[", b, "]>0");
        if branch.parent >= 0 { format(out, " && branch_visible(m,", branch.parent, ")"); }
        out.append("; }\n");
    }
    out.append("    return true;\n}\n");
    out.append(if gs::loading_boundaries.len > 0 { "fn structural_visible(m:const Owner&,instance:i32) -> bool {\n" } else { "fn visible(m:const Owner&,instance:i32) -> bool {\n" });
    out.append("""
    if !life::live(m.children,instance) { return false; }
""");
    for inst, i in gs::instances { if inst.branch >= 0 { format(out, "    if instance==", i, " { return branch_visible(m,", inst.branch, ") && m.children.nodes[instance].generation==m.published.branch_generation[", inst.branch, "]; }\n"); } }
    out.append("    return true;\n}\nfn desired_state(m:const Owner&) -> model::State {\n    var result=m.published;\n");
    for f, i in gs::fields {
        if f.kind == gs::SIGNAL && gs::instances[f.instance].branch >= 0 {
            format(out, "    if life::live(m.children,", f.instance, ") && !visible(m,", f.instance, ") { result.v", i, "=m.current.v", i, "; result.ready|=", (1 as u64) << i, "; }\n");
        }
    }
    out.append("    var writes=m.writes; model::commit(result,writes,live_fields(m)); return result;\n}\nfn matches_structure(m:const Owner&) -> bool { return m.current.branches==m.published.branches && m.current.branch_generation==m.published.branch_generation; }\nfn sync_branches(m:Owner&) -> u64 { var changed:u64=0;\n");
    for branch, b in gs::conditional_branches {
        let bit = (1 as u64) << b; let fields = gs::branch_fields(b);
        format(out, "    { let s:const model::State& =m.current; var wanted=", gs::view(branch.condition.code), ";\n");
        if branch.parent >= 0 { format(out, "        wanted = wanted && (m.current.branches & ", (1 as u64) << branch.parent, ")!=0;\n"); }
        format(out, "        let active=(m.current.branches & ", bit, ")!=0;\n");
        if branch.keyed { format(out, "        let wanted_key=", gs::view(gs::stored(branch.key)), "; let renew=active && wanted && m.current.branch_key[", b, "]!=wanted_key;\n"); }
        else { out.append("        let renew=false;\n"); }
        var error_retire: u8[>..] = [];
        if gs::error_boundaries.len > 0 { format(error_retire, " retire_error_branch(m,", fields, ");"); }
        var cleanup: u8[>..] = [];
        if synchronous {
            var effect_mask: u64 = 0;
            for effect, effect_index in gs::effects {
                var effect_branch = gs::instances[effect.instance].branch;
                while effect_branch >= 0 {
                    if effect_branch == b { effect_mask |= (1 as u64) << effect.instance; break; }
                    effect_branch = gs::conditional_branches[effect_branch].parent;
                }
            }
            if effect_mask != 0 { format(cleanup, " m.effect_cleanup_instances|=", effect_mask, ";"); }
            format(cleanup, " life::retire(m.children,child(m,", branch.first, "));");
        }
        else { format(cleanup, " close_failures(m,", fields, ");", error_retire, " life::retire(m.children,child(m,", branch.first, ")); retire_mask(m,", fields, ");"); }
        var clear_async: u8[>..] = [];
        if !synchronous { format(clear_async, " m.failed &= ~(", fields, " as u64); m.forced &= ~(", fields, " as u64); for i in 63 { m.lanes[i] &= ~(", fields, " as u64); }"); }
        format(out, "        if wanted!=active || renew {\n            changed|=", fields | branch.condition.deps, ";\n            if !wanted || renew {\n                ", cleanup, "\n                model::clear_branch(m.current,", b, "); m.current.branches &= ~(", bit, " as u64);\n                m.writes.mask &= ~(", fields, " as u64); m.writes.refresh_mask &= ~(", fields, " as u64);", clear_async, "\n            }\n            if wanted {\n                var possible=true;\n");
        for inst, j in gs::instances { if inst.branch == b { format(out, "                if m.children.nodes[", j, "].active || m.children.nodes[", j, "].generation>=q::MAX { possible=false; }\n"); } }
        out.append("                if possible {\n");
        for inst, j in gs::instances { if inst.branch == b { format(out, "                    assert(life::remount(m.children,", j, "));\n"); } }
        format(out, "                    model::clear_branch(m.current,", b, "); m.current.branches|=", bit, ";\n                    m.current.branch_generation[", b, "]=m.children.nodes[", branch.first, "].generation; model::seed_branch(m.current,", b, ");\n");
        if branch.keyed { format(out, "                    m.current.branch_key[", b, "]=wanted_key;\n"); }
        format(out, "                } else { m.mount_error|=", branch.condition.deps, if synchronous { "|STRUCTURE" } else { "" }, ";", if synchronous { "" } else { " m.mount_failed=true;" }, " m.error=q::Error{kind:q::CAPACITY};", if synchronous { "" } else { " m.failure_status=q::FAILED;" }, " }\n            }\n        }\n    }\n");
    }
    out.append("    m.current.enabled=live_fields(m); m.writes.enabled=m.current.enabled; return changed;\n}\n");
}
fn publish_metadata(out: u8[>..]&) {
    if gs::conditional_branches.len == 0 { return; }
    for branch, b in gs::conditional_branches {
        let bit = (1 as u64) << b; let mask = gs::branch_fields(b) | branch.condition.deps;
        for boundary, l in gs::loading_boundaries {
            if boundary.branch == b { format(out, "        if (mask & ", mask, ")!=0 && (((m.published.branches ^ m.current.branches) & ", bit, ")!=0 || m.published.branch_generation[", b, "]!=m.current.branch_generation[", b, "]) { m.published.loading_content &= ~(", (1 as u64) << l, " as u64); }\n"); }
        }
        format(out, "        if (mask & ", mask, ")!=0 {\n            let mounted=(m.current.branches & ", bit, ")!=0;\n            if ((m.published.branches ^ m.current.branches) & ", bit, ")!=0 || m.published.branch_generation[", b, "]!=m.current.branch_generation[", b, "] { m.dirty|=STRUCTURE; if mounted { m.dirty|=", gs::branch_fields(b), "; } }\n            m.published.branches=(m.published.branches & ~(", bit, " as u64))|(m.current.branches & ", bit, ");\n            m.published.branch_generation[", b, "]=m.current.branch_generation[", b, "];\n            if !mounted { model::clear_branch(m.published,", b, "); }\n        }\n");
    }
    if gs::keyed_conditions() { for branch, b in gs::conditional_branches { format(out, "        if (mask & ", gs::branch_fields(b) | branch.condition.deps, ")!=0 { m.published.branch_key[", b, "]=m.current.branch_key[", b, "]; }\n"); } }
    out.append("        m.published.enabled=model::expected_enabled(m.published);\n");
}
fn initialize_lifetimes(out: u8[>..]&) {
    if gs::conditional_branches.len == 0 { return; }
    for branch, b in gs::conditional_branches {
        format(out, "    for i in ", branch.first, "..", branch.end, " { m.children.nodes[i].generation=m.current.branch_generation[", b, "]; if (m.current.branches & ", (1 as u64) << b, ")==0 { m.children.nodes[i].active=false; } }\n");
    }
    out.append("    m.writes.enabled=m.current.enabled;\n");
}
fn client_globals(out: u8[>..]&, synchronous: bool = false) {
    if gs::conditional_branches.len == 0 { return; }
    format(out, "var rendered_branches:u64=0; var rendered_generation:i64[", gs::conditional_branches.len, "]=[0;", gs::conditional_branches.len, "];\nextern fn host_branch_remove(id:i32);\nextern fn host_branch_place(id:i32,html:const u8[:]);\nfn restore_branches() { rendered_branches=image[0].branches; rendered_generation=image[0].branch_generation; }\n");
    format(out, "export fn event_component(id:i32,generation:i64) -> u64 {\n    if !resumed || state.closed { return 0; } var handle=owner::child(state,owner::event_instance(id));\n    if handle.generation!=generation { return 0; } let mask=owner::stage_scoped_with_publish(state,id,handle,[],false,-1) { ignored => ", if synchronous { "publish_inline()" } else { "update()" }, " };\n    if state.writes.mask!=0 || state.writes.refresh_mask!=0 || !owner::queued_matches(state,state.current) { host_schedule_flush(); } return mask;\n}\n");
}
fn client_publish(out: u8[>..]&) {
    if gs::conditional_branches.len == 0 { return; }
    out.append("    var ancestor_changed:u64=0;\n");
    for branch, b in gs::conditional_branches {
        let bit = (1 as u64) << b;
        var ancestors: u64 = 0; var parent = branch.parent;
        while parent >= 0 { ancestors |= (1 as u64) << parent; parent = gs::conditional_branches[parent].parent; }
        format(out, "    { let before=(rendered_branches & ", bit, ")!=0; let after=(s.branches & ", bit, ")!=0;\n        let fresh=rendered_generation[", b, "]!=s.branch_generation[", b, "];\n        let replaced=(ancestor_changed & ", ancestors, ")!=0;\n        if !replaced && before && (!after || fresh) { host_branch_remove(", b, "); }\n        if !replaced && after && (!before || fresh) { text.clear(); model::branch_html(text,s,", b, "); host_branch_place(", b, ",text); }\n        if before!=after || fresh { ancestor_changed|=", bit, "; }\n        rendered_generation[", b, "]=s.branch_generation[", b, "];\n    }\n");
    }
    out.append("    rendered_branches=s.branches;\n");
}
