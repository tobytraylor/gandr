// Compiler emission for the bounded async-view Errored boundary.
// This module only emits state/HTML/client boundary glue; task ownership and
// reset capability validation remain in async_owners and failure_scopes.
namespace errored_compiler;
import std;
import syntax from "../highlight";
import common;
import lower;
import errored_multi;

fn state_fields(out: u8[>..]&) {
    if gs::multi_errors() { multi_error_compiler::state_fields(out); return; }
    if gs::error_boundaries.len == 0 { return; }
    out.append("    error_visible:i64=0, error_generation:i64=1, error_info:failures::FailureInfo=failures::FailureInfo {},\n");
}

fn validation(out: u8[>..]&) {
    if gs::multi_errors() { multi_error_compiler::validation(out); return; }
    if gs::error_boundaries.len == 0 { return; }
    out.append(" && (s.error_visible==0 || s.error_visible==1) && s.error_generation>0 && ((s.error_visible==1 && failures::valid_info(s.error_info)) || (s.error_visible==0 && s.error_info.category==0 && s.error_info.code==0 && s.error_info.message.len==0 && av::valid(s.error_info.message)))");
}

fn model_helpers(out: u8[>..]&) {
    if gs::multi_errors() { multi_error_compiler::model_helpers(out); return; }
    if gs::error_boundaries.len == 0 { return; }
    out.append("fn error_epoch(s:const State&,boundary:i32) -> i64 { s.error_generation }\nfn public_error(s:const State&,boundary:i32) -> failures::FailureInfo { s.error_info }\nfn error_html(out:u8[>..]&,s:const State&,boundary:i32) {\n");
    for boundary, b in gs::error_boundaries {
        format(out, "    if boundary==", b, " { if error_range_active(s) { if s.error_visible!=0 {\n", gs::view(boundary.fallback), "    } else {\n", gs::view(boundary.html), "    } } }\n");
    }
    out.append("}\nfn errored_range(out:u8[>..]&,s:const State&,boundary:i32) {\n");
    for boundary, b in gs::error_boundaries {
        let id = gs::conditional_branches.len + gs::loading_boundaries.len + b;
        format(out, "    if boundary==", b, " { out.append(\"<!--gs-branch:", id, ":start-->\"); error_html(out,s,", b, "); out.append(\"<!--gs-branch:", id, ":end-->\"); }\n");
    }
    out.append("}\n");
    let parents = gs::loading_ancestors(gs::error_boundaries[0].loading);
    if gs::loading_boundaries.len > 0 {
        if gs::error_boundaries[0].branch >= 0 { format(out, "fn error_range_active(s:const State&) -> bool { return (s.loading_content & ", parents, ")==", parents, " && (s.branches & ", (1 as u64) << gs::error_boundaries[0].branch, ")!=0; }\n"); }
        else { format(out, "fn error_range_active(s:const State&) -> bool { return (s.loading_content & ", parents, ")==", parents, "; }\n"); }
    }
    else if gs::error_boundaries[0].branch >= 0 { format(out, "fn error_range_active(s:const State&) -> bool { return (s.branches & ", (1 as u64) << gs::error_boundaries[0].branch, ")!=0; }\n"); }
    else { out.append("fn error_range_active(s:const State&) -> bool { true }\n"); }
    let content = gs::errored_fields(0);
    format(out, "fn required_fields(s:const State&) -> u64 { return ", if gs::conditional_branches.len > 0 { "s.enabled" } else { "READY" }, " & ~(if s.error_visible==1 { ", content, " as u64 } else { 0 as u64 }); }\n");
    out.append("fn valid(s:const State&) -> bool { return well_formed(s) && (s.ready & required_fields(s))==required_fields(s)");
    for boundary, b in gs::loading_boundaries {
        out.append(" && ("); if boundary.branch >= 0 { format(out, "!loading_active(s,", b, ") || "); } if boundary.errored >= 0 { out.append("s.error_visible==1 || "); }
        format(out, "(s.loading_content & ", (1 as u64) << b, ")!=0)");
    }
    out.append("; }\nfn renderable(s:const State&) -> bool { return well_formed(s) && (s.ready & ");
    if gs::loading_boundaries.len > 0 { out.append("(view_fields(s) & required_fields(s)))==(view_fields(s) & required_fields(s)); }\n"); }
    else { out.append("required_fields(s))==required_fields(s); }\n"); }
}

fn client_globals(out: u8[>..]&) {
    if gs::multi_errors() { multi_error_compiler::client_globals(out); return; }
    if gs::error_boundaries.len == 0 { return; }
    if gs::loading_boundaries.len == 0 && gs::conditional_branches.len == 0 { out.append("extern fn host_branch_remove(id:i32);\nextern fn host_branch_place(id:i32,html:const u8[:]);\n"); }
    out.append("export fn event_component(id:i32,generation:i64) -> u64 { if !resumed || state.closed { return 0; } let mask=owner::event_component(state,id,generation); if state.writes.mask!=0 || state.writes.refresh_mask!=0 || state.writes.reset_error!=0 { host_schedule_flush(); } return mask; }\n");
    out.append("var rendered_error_active=false; var rendered_error_visible:i64=0; var rendered_error_generation:i64=0;\nfn restore_errored() { rendered_error_active=model::error_range_active(image[0]); rendered_error_visible=image[0].error_visible; rendered_error_generation=image[0].error_generation; }\n");
}

fn client_publish(out: u8[>..]&) {
    if gs::multi_errors() { multi_error_compiler::client_publish(out); return; }
    if gs::error_boundaries.len == 0 { return; }
    for boundary, b in gs::error_boundaries {
        let id = gs::conditional_branches.len + gs::loading_boundaries.len + b;
        format(out, "    { let active=s.error_visible!=0; let was_active=rendered_error_visible!=0; let fresh=rendered_error_generation!=s.error_generation;\n        if model::error_range_active(s) && rendered_error_active && (active!=was_active || fresh) { host_branch_remove(", id, "); text.clear(); model::error_html(text,s,", b, "); host_branch_place(", id, ",text); }\n    }\n");
    }
    out.append("    rendered_error_active=model::error_range_active(s); rendered_error_visible=s.error_visible; rendered_error_generation=s.error_generation;\n");
}
