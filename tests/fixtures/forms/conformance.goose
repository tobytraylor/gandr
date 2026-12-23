import std; import os; import forms_model;
namespace model = forms_model;
fn check(ok: bool, label: const u8[:]) { assert(ok); print("PASS ", label); }
fn main() {
    var s = model::initial(); var q = model::Writes {};
    check(model::valid(s) && model::view(s.v1) == "pro" && model::view(s.v2) == "email", "initial values form a valid completed image");
    var html: u8[>..] = []; model::html(html, s); check(find(html, "value=\"pro\" selected") >= 0 && find(html, " required") >= 0 && find(html, " checked") >= 0, "native HTML selects the nonfirst option and initial radio");
    let argv = args(); if argv.len > 1 { let image: model::State[1] = [s]; assert(write_file(argv[1], image.to_bytes())); }
    model::stage(s, q, 1, 0, -1, "Ada", true, model::commit); model::commit(s, q);
    model::stage(s, q, 2, 0, -1, "basic", true, model::commit); model::commit(s, q);
    model::stage(s, q, 4, 0, -1, "sms", true, model::commit); model::commit(s, q);
    check(model::view(s.v0) == "Ada" && model::view(s.v1) == "basic" && model::view(s.v2) == "sms", "text, select and radio values use the same staged source model");
    model::stage(s, q, 0, model::commit); check(s.v6 == 0, "submission stages until the normal commit"); model::commit(s, q);
    check(s.v6 == 1 && model::view(s.v3) == "Ada" && model::view(s.v4) == "basic" && model::view(s.v5) == "sms", "submit captures the current committed field values");
    model::stage(s, q, 5, model::commit); model::commit(s, q);
    check(model::view(s.v0) == "Goose" && model::view(s.v1) == "basic" && model::view(s.v2) == "sms" && s.v6 == 1, "ordinary source writes change controls without submitting");
    html.clear(); model::html(html, s); check(find(html, "value=\"basic\" selected") >= 0, "updated state also renders matching native selected HTML");
}
