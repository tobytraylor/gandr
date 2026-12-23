// First-readiness visibility over the existing owned task graph. No scheduler here.
namespace loading_compiler;
import std;
import common;
import lower;
import reveal_emit;

fn state_fields(out: u8[>..]&) {
    if gs::loading_boundaries.len > 0 { out.append("    loading_content:u64=0,\n"); }
}
fn initialize(out: u8[>..]&) {
    for boundary, b in gs::loading_boundaries {
        format(out, "    if loading_active(s,", b, ") && (s.ready & loading_required(s,", b, "))==loading_required(s,", b, ") { s.loading_content|=", (1 as u64) << b, "; }\n");
    }
    if gs::reveal_groups.len > 0 { out.append("    s.loading_content=reveal_policy(s,s.loading_content);\n"); }
}
fn validation(out: u8[>..]&) {
    if gs::loading_boundaries.len == 0 { return; }
    format(out, " && (s.loading_content & ~(", ((1 as u64) << gs::loading_boundaries.len) - 1, " as u64))==0 && (s.loading_content & ~expected_loading(s))==0");
    if gs::reveal_groups.len > 0 { out.append(" && reveal_policy(s,s.loading_content)==s.loading_content"); }
    for boundary, b in gs::loading_boundaries {
        if gs::error_boundaries.len > 0 { format(out, " && ((s.loading_content & ", (1 as u64) << b, ")==0 || (s.ready & loading_required(s,", b, "))==loading_required(s,", b, "))"); }
        else { format(out, " && ((s.loading_content & ", (1 as u64) << b, ")==0 || (s.ready & loading_required(s,", b, "))==loading_required(s,", b, "))"); }
    }
}
fn model_helpers(out: u8[>..]&) {
    if gs::loading_boundaries.len == 0 { return; }
    out.append("fn loading_required(s:const State&,boundary:i32) -> u64 {\n");
    for boundary, b in gs::loading_boundaries {
        format(out, "    if boundary==", b, " { return ", gs::loading_fields(b));
        if gs::conditional_branches.len > 0 { out.append(" & s.enabled"); }
        if gs::multi_errors() { out.append(" & ~handled_fields(s)"); } else if gs::error_boundaries.len > 0 { format(out, " & ~(if s.error_visible==1 { ", gs::errored_fields(0), " as u64 } else { 0 as u64 })"); }
        out.append("; }\n");
    }
    out.append("    return 0;\n}\n");
    out.append("fn loading_active(s:const State&,boundary:i32) -> bool {\n");
    for boundary, b in gs::loading_boundaries {
        format(out, "    if boundary==", b, " { return ");
        if boundary.branch < 0 { out.append("true"); } else { format(out, "(s.branches & ", (1 as u64) << boundary.branch, ")!=0"); }
        out.append("; }\n");
    }
    out.append("    return false;\n}\nfn expected_loading(s:const State&) -> u64 { var mask:u64=0;\n");
    for boundary, b in gs::loading_boundaries { format(out, "    if loading_active(s,", b, ") { mask|=", (1 as u64) << b, "; }\n"); }
    out.append("    return mask;\n}\nfn loading_ranges(s:const State&) -> u64 { var mask:u64=0;\n");
    for boundary, b in gs::loading_boundaries {
        let parents = gs::loading_ancestors(boundary.parent);
        format(out, "    if loading_active(s,", b, ")");
        if gs::multi_errors() && boundary.errored >= 0 { format(out, " && (s.error_visible & ", gs::error_ancestors(boundary.errored), ")==0"); } else if gs::error_boundaries.len > 0 && boundary.errored >= 0 { out.append(" && s.error_visible==0"); }
        format(out, " && (s.loading_content & ", parents, ")==", parents, " { mask|=", (1 as u64) << b, "; }\n");
    }
    out.append("    return mask;\n}\nfn view_fields(s:const State&) -> u64 { return ");
    var hidden: u64 = 0; for boundary, b in gs::loading_boundaries { hidden |= gs::loading_fields(b); }
    format(out, if gs::conditional_branches.len > 0 { "s.enabled" } else { "READY" }, " & ~(", hidden, " as u64); }\n");
    if gs::error_boundaries.len == 0 { out.append("fn valid(s:const State&) -> bool { return well_formed(s) && s.ready==");
        out.append(if gs::conditional_branches.len > 0 { "s.enabled" } else { "READY" });
        out.append(" && s.loading_content==expected_loading(s); }\nfn renderable(s:const State&) -> bool { return well_formed(s) && (s.ready & view_fields(s))==view_fields(s); }\n"); }
    reveal_compiler::model_helpers(out);
    if gs::nested_loading() || gs::multi_errors() { out.append("recursive "); }
    out.append("fn loading_html(out:u8[>..]&,s:const State&,boundary:i32) {\n");
    for boundary, b in gs::loading_boundaries {
        format(out, "    if boundary==", b, " { if loading_active(s,", b, ") { if (s.loading_content & ", (1 as u64) << b, ")!=0 && (s.ready & loading_required(s,", b, "))==loading_required(s,", b, ") {\n", gs::view(boundary.html), "    } else if (s.loading_content & ", (1 as u64) << b, ")==0");
        if gs::reveal_groups.len > 0 { format(out, " && (loading_fallbacks(s) & ", (1 as u64) << b, ")!=0"); }
        format(out, " {\n", gs::view(boundary.fallback), "    } } }\n");
    }
    out.append("}\n");
    if gs::nested_loading() || gs::multi_errors() { out.append("recursive "); }
    out.append("fn loading_range(out:u8[>..]&,s:const State&,boundary:i32) {\n");
    for boundary, b in gs::loading_boundaries {
        let id = gs::conditional_branches.len + b;
        format(out, "    if boundary==", b, " { out.append(\"<!--gs-branch:", id, ":start-->\"); loading_html(out,s,", b, "); out.append(\"<!--gs-branch:", id, ":end-->\"); }\n");
    }
    out.append("}\n");
}
fn owner_helpers(out: u8[>..]&) {
    if gs::loading_boundaries.len == 0 { return; }
    out.append("fn loading_visible(m:const Owner&,instance:i32) -> bool {\n");
    for inst, i in gs::instances {
        if inst.loading >= 0 { let ancestors = gs::loading_ancestors(inst.loading); format(out, "    if instance==", i, " { return (m.published.loading_content & ", ancestors, ")==", ancestors, "; }\n"); }
    }
    out.append("    return true;\n}\nfn visible(m:const Owner&,instance:i32) -> bool { return structural_visible(m,instance) && loading_visible(m,instance) && errored_visible(m,instance); }\n");
    out.append("fn loading_shown(m:const Owner&,boundary:i32) -> bool {\n");
    for boundary, b in gs::loading_boundaries {
        format(out, "    if boundary==", b, " { return (m.published.loading_content & ", (1 as u64) << b, ")!=0");
        if boundary.branch >= 0 { format(out, " && model::loading_active(m.current,", b, ") && m.published.branch_generation[", boundary.branch, "]==m.current.branch_generation[", boundary.branch, "]"); }
        out.append("; }\n");
    }
    out.append("    return false;\n}\nfn loading_ready_mask(m:const Owner&,var mask:u64) -> u64 {\n");
    for boundary, b in gs::loading_boundaries {
        let fields = gs::loading_fields(b); let deps = fields | gs::loading_dependencies(b);
        format(out, "    if !loading_shown(m,", b, ") && ((m.current.ready & model::loading_required(m.current,", b, "))!=model::loading_required(m.current,", b, ") || !queued_matches_mask(m,m.current,", deps, ")) { mask &= ~(", fields, " as u64); }\n");
    }
    out.append("    return mask;\n}\nfn initial_loading_lanes(m:Owner&) {\n    var outside=initial_fields(m);\n");
    for boundary, b in gs::loading_boundaries { format(out, "    m.lanes[", b + 1, "]=", gs::loading_fields(b), " & outside; outside &= ~(", gs::loading_fields(b), " as u64);\n"); }
    out.append("    m.lanes[0]=outside;\n}\n");
}
fn publish_metadata(out: u8[>..]&) {
    for boundary, b in gs::loading_boundaries {
        if gs::reveal_member(b) { continue; }
        let fields = gs::loading_fields(b); let bit = (1 as u64) << b;
        format(out, "        if model::loading_active(m.published,", b, ") && (mask & model::loading_required(m.published,", b, "))==model::loading_required(m.published,", b, ") && (m.current.ready & model::loading_required(m.published,", b, "))==model::loading_required(m.published,", b, ") {\n            if (m.published.loading_content & ", bit, ")==0 { m.dirty |= 0x8000000000000000|(", fields, "); }\n            m.published.loading_content|=", bit, "; m.current.loading_content|=", bit, ";\n        }\n");
    }
}
fn client_globals(out: u8[>..]&) {
    if gs::loading_boundaries.len == 0 { return; }
    if gs::reveal_groups.len > 0 { out.append("var rendered_fallbacks:u64=0;\n"); }
    if gs::conditional_branches.len == 0 { out.append("extern fn host_branch_remove(id:i32);\nextern fn host_branch_place(id:i32,html:const u8[:]);\n"); }
    format(out, "var rendered_loading:u64=0; var rendered_loading_active:u64=0; var rendered_loading_generation:i64[", gs::loading_boundaries.len, "]=[0;", gs::loading_boundaries.len, "];\nfn restore_loading() { let s:const model::State& =image[0]; rendered_loading=s.loading_content; rendered_loading_active=model::loading_ranges(s);\n");
    for boundary, b in gs::loading_boundaries { if boundary.branch >= 0 { format(out, "    rendered_loading_generation[", b, "]=s.branch_generation[", boundary.branch, "];\n"); } }
    if gs::reveal_groups.len > 0 { out.append("    rendered_fallbacks=model::loading_fallbacks(s);\n"); }
    out.append("}\n");
}
fn client_publish(out: u8[>..]&) {
    for boundary, b in gs::loading_boundaries {
        let bit = (1 as u64) << b; let id = gs::conditional_branches.len + b;
        format(out, "    { let active=(model::loading_ranges(s) & ", bit, ")!=0; let was_active=(rendered_loading_active & ", bit, ")!=0;\n        let changed=((rendered_loading ^ s.loading_content) & ", bit, ")!=0");
        if gs::reveal_groups.len > 0 { format(out, " || ((rendered_fallbacks ^ model::loading_fallbacks(s)) & ", bit, ")!=0"); }
        out.append(";\n");
        if boundary.branch >= 0 { format(out, "        let fresh=rendered_loading_generation[", b, "]!=s.branch_generation[", boundary.branch, "]; rendered_loading_generation[", b, "]=s.branch_generation[", boundary.branch, "];\n"); }
        else { out.append("        let fresh=false;\n"); }
        format(out, "        if active && was_active && !fresh && changed { host_branch_remove(", id, "); text.clear(); model::loading_html(text,s,", b, "); host_branch_place(", id, ",text); }\n    }\n");
    }
    if gs::reveal_groups.len > 0 { out.append("    rendered_fallbacks=model::loading_fallbacks(s);\n"); }
    if gs::loading_boundaries.len > 0 { out.append("    rendered_loading=s.loading_content; rendered_loading_active=model::loading_ranges(s);\n"); }
}
