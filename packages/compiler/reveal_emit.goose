// Reveal changes publication eligibility, never task admission or execution order.
namespace reveal_compiler;
import std;
import common;
import lower;
// A negative member encodes a nested group; nonnegative members identify Loading.
recursive fn slot_mask(member: i64) -> u64 {
    if member >= 0 { return (1 as u64) << member; }
    let index = -member - 1; var mask: u64 = 0;
    for i in gs::reveal_groups[index].count { mask |= slot_mask(gs::reveal_groups[index].members[i]); }
    return mask;
}
fn group_mask(group: const gs::RevealGroup&) -> u64 {
    var mask: u64 = 0; for i in group.count { mask |= slot_mask(group.members[i]); } return mask;
}
fn minimal(out: u8[>..]&, member: i64) {
    if member >= 0 { format(out, "((ready & ", (1 as u64) << member, ")!=0)"); }
    else { format(out, "minimal[", -member - 1, "]"); }
}
fn model_helpers(out: u8[>..]&) {
    if gs::reveal_groups.len == 0 { return; }
    format(out, "fn reveal_policy(s:const State&,ready:u64) -> u64 { var result=ready; var minimal:bool[", gs::reveal_groups.len, "]=[false;", gs::reveal_groups.len, "]; var allowed:bool[", gs::reveal_groups.len, "]=[true;", gs::reveal_groups.len, "];\n");
    // Children are discovered after parents: first compute minimal readiness up.
    for reverse in gs::reveal_groups.len {
        let g = gs::reveal_groups.len - 1 - reverse; let group = gs::reveal_groups[g];
        format(out, "    minimal[", g, "]=");
        for i in group.count {
            if i > 0 { out.append(if group.order == gs::REVEAL_NATURAL { " || " } else { " && " }); }
            minimal(out, group.members[i]);
            if group.order == gs::REVEAL_SEQUENTIAL { break; }
        }
        out.append(";\n");
    }
    // Then propagate ancestor permission down; sequential advancement uses full
    // composite readiness, while together asks only for first visible content.
    for group, g in gs::reveal_groups {
        format(out, "    { var permit=allowed[", g, "]");
        if group.order == gs::REVEAL_TOGETHER { format(out, " && minimal[", g, "]"); }
        out.append(";\n");
        for i in group.count {
            let member = group.members[i]; let mask = slot_mask(member);
            if member < 0 { format(out, "        allowed[", -member - 1, "]=permit;\n"); }
            format(out, "        if !permit { result &= ~(", mask, " as u64); }\n");
            if group.order == gs::REVEAL_SEQUENTIAL { format(out, "        permit=permit && (ready & ", mask, ")==", mask, ";\n"); }
        }
        out.append("    }\n");
    }
    out.append("    return result;\n}\nfn loading_fallbacks(s:const State&) -> u64 { var mask=expected_loading(s) & ~s.loading_content;\n");
    for group in gs::reveal_groups {
        if group.order != gs::REVEAL_SEQUENTIAL || !group.collapsed { continue; }
        out.append("    { var frontier=false;\n");
        for i in group.count {
            let slots = slot_mask(group.members[i]);
            format(out, "        if frontier { mask &= ~(", slots, " as u64); } else if (s.loading_content & ", slots, ")!=", slots, " { frontier=true; }\n");
        }
        out.append("    }\n");
    }
    out.append("    return mask;\n}\n");
}
fn owner_helpers(out: u8[>..]&) {
    if gs::reveal_groups.len == 0 { return; }
    out.append("fn release_reveal(m:Owner&) -> bool {\n    var eligible=m.published.loading_content;\n");
    for boundary, b in gs::loading_boundaries {
        if !gs::reveal_member(b) { continue; }
        let fields = gs::loading_fields(b); let deps = fields | gs::loading_dependencies(b); let bit = (1 as u64) << b;
        format(out, "    if model::loading_active(m.current,", b, ") && model::loading_active(m.published,", b, ")");
        if boundary.branch >= 0 { format(out, " && m.current.branch_generation[", boundary.branch, "]==m.published.branch_generation[", boundary.branch, "]"); }
        format(out, " && (m.current.ready & model::loading_required(m.current,", b, "))==model::loading_required(m.current,", b, ") && (m.published.ready & model::loading_required(m.published,", b, "))==model::loading_required(m.published,", b, ")",
            " && queued_matches_mask(m,m.current,", deps, ") && (differences(m.published,m.current) & (model::loading_required(m.current,", b, ")|model::loading_required(m.published,", b, ")))==0 && (source_differences(m.published,m.current) & ", deps, ")==0 { eligible|=", bit, "; }\n");
    }
    out.append("    let before=m.published.loading_content; let next=model::reveal_policy(m.published,eligible);\n    if before==next { return false; }\n    assert((next & before)==before);\n    m.published.loading_content=next; m.current.loading_content|=next & ~before; m.dirty|=0x8000000000000000;\n");
    for boundary, b in gs::loading_boundaries {
        if !gs::reveal_member(b) { continue; }
        format(out, "    if ((next ^ before) & ", (1 as u64) << b, ")!=0 { m.dirty|=", gs::loading_fields(b), "; }\n");
    }
    out.append("    return true;\n}\n");
}
