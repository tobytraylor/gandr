// Native-only process-memory backend for the action proof. This is not a DB.
namespace action_model_support;
import std;
const SERVER_ONLY_ACTION_BACKEND = "SERVER_ONLY_ACTION_BACKEND_5b9d";
struct Preferences { name: u8[256] = [0; 256], name_len: i64 = 0, plan: u8[32] = [0; 32], plan_len: i64 = 0, contact: u8[32] = [0; 32], contact_len: i64 = 0, revision: i64 = 0 }
var saved: Preferences;
fn copy_text(dst: u8[:], value: const u8[:]) -> bool {
    if value.len == 0 || value.len >= dst.len { return false; }
    var i: i64 = 0; while i < dst.len { dst[i] = 0; i++; }
    i = 0; while i < value.len { dst[i] = value[i]; i++; }
    return true;
}
fn persistPreferences(name: const u8[:], plan: const u8[:], contact: const u8[:]) -> i64 {
    if plan != "basic" && plan != "pro" { return -2; }
    if contact != "email" && contact != "sms" { return -3; }
    if name.len == 0 || name.len >= saved.name.len { return -1; }
    if !copy_text(saved.name, name) || !copy_text(saved.plan, plan) || !copy_text(saved.contact, contact) { return -1; }
    saved.name_len = name.len; saved.plan_len = plan.len; saved.contact_len = contact.len; saved.revision++;
    return saved.revision;
}
fn safe_text(out: u8[>..]&, value: const u8[:]) {
    for c in value {
        if c == '&' { out.append("&amp;"); }
        else if c == '<' { out.append("&lt;"); }
        else if c == '>' { out.append("&gt;"); }
        else { out.push(c); }
    }
}
fn state_html(out: u8[>..]&) {
    out.append("<p>Name: "); safe_text(out, saved.name[..saved.name_len]); out.append("</p><p>Plan: "); safe_text(out, saved.plan[..saved.plan_len]); out.append("</p><p>Contact: "); safe_text(out, saved.contact[..saved.contact_len]); format(out, "</p><p>Revision: ", saved.revision, "</p>");
}
