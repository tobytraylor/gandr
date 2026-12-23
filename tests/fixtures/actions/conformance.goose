import std;
import os;
import action_model;
import action_model_owner;
import action_model_browser;
import action_model_browser_owner;
import action_model_support;
import async_tasks from "__TASK_RUNTIME__";
namespace model = action_model; namespace owner = action_model_owner;
namespace browser = action_model_browser; namespace remote = action_model_browser_owner;
namespace backend = action_model_support; namespace q = async_tasks;
var local = owner::empty(); var client = remote::empty();
fn drain_local() {
    loop { let work, ok = owner::take_work(local); if !ok { break; } assert(work.kind != q::START); }
}
fn drain_remote() {
    loop { let work, ok = remote::take_work(client); if !ok { break; } assert(work.kind != q::START); }
}
fn request() -> q::Work {
    loop { let work, ok = remote::take_work(client); assert(ok); if work.kind == q::START { return work; } }
}
fn main() {
    local = owner::begin(); client = remote::begin();
    assert(backend::saved.revision == 0 && local.published.__RESULT__ == 0 && client.published.__RESULT__ == 0);
    let idle, has_work = remote::take_work(client); assert(!has_work);
    let image: model::State[1] = [local.published]; let argv = args();
    if argv.len > 1 { assert(write_file(argv[1], image.to_bytes())); }
    print("PASS initial rendering and idle ownership dispatch no mutation");

    assert(owner::stage_text(local, __NAME_EVENT__, "Ada 🪿") != 0);
    assert(owner::stage_text(local, __PLAN_EVENT__, "basic") != 0);
    assert(owner::stage_text(local, __CONTACT_EVENT__, "sms") != 0);
    assert(model::view(local.published.__NAME__) == "Toby");
    owner::flush(local);
    assert(model::view(local.published.__NAME__) == "Ada 🪿");
    assert(model::view(local.published.__PLAN__) == "basic" && model::view(local.published.__CONTACT__) == "sms");
    assert(backend::saved.revision == 0);
    print("PASS local field writes stage and commit without invoking the backend");

    assert(owner::stage(local, __ACTION_EVENT__) != 0);
    assert(backend::saved.revision == 1 && backend::saved.name[..backend::saved.name_len] == "Ada 🪿");
    assert(backend::saved.plan[..backend::saved.plan_len] == "basic" && backend::saved.contact[..backend::saved.contact_len] == "sms");
    assert(local.published.__RESULT__ == 0);
    assert(owner::stage(local, __ACTION_EVENT__) == 0 && backend::saved.revision == 1);
    owner::flush(local); drain_local();
    assert(local.published.__RESULT__ == 1 && local.published.__PENDING__ == 0);
    assert(owner::stage(local, __ACTION_EVENT__) != 0); owner::flush(local); drain_local();
    assert(backend::saved.revision == 2 && local.published.__RESULT__ == 2);
    print("PASS explicit native writes capture owned fields, suppress busy duplicates and publish confirmed revisions");

    owner::stage_text(local, __PLAN_EVENT__, "invalid"); owner::flush(local);
    assert(owner::stage(local, __ACTION_EVENT__) != 0); owner::flush(local); drain_local();
    assert(local.published.__RESULT__ == -2 && backend::saved.revision == 2);
    assert(backend::saved.plan[..backend::saved.plan_len] == "basic");
    print("PASS native domain validation rejects the write without changing stored preferences");

    remote::stage_text(client, __NAME_EVENT__, "Remote 🪿"); remote::flush(client);
    assert(remote::stage(client, __ACTION_EVENT__) != 0);
    assert(client.published.__PENDING__ == 0 && client.published.__RESULT__ == 0);
    remote::flush(client); assert(client.published.__PENDING__ == 1);
    let first = request(); assert(first.request.size > 0);
    assert(remote::complete(client, first.ticket, 200, "41"));
    assert(client.published.__RESULT__ == 0 && client.published.__PENDING__ == 1);
    remote::flush(client); drain_remote();
    assert(client.published.__RESULT__ == 41 && client.published.__PENDING__ == 0 && backend::saved.revision == 2);
    print("PASS browser-owned typed RPC completion stages response and pending state atomically");

    assert(remote::stage(client, __ACTION_EVENT__) != 0); remote::flush(client);
    let second = request(); assert(!q::same(first.ticket, second.ticket));
    assert(!remote::complete(client, first.ticket, 200, "999"));
    assert(remote::complete(client, second.ticket, 500, "private backend detail"));
    remote::flush(client); drain_remote();
    assert(client.published.__RESULT__ == 41 && client.published.__PENDING__ == 0 && remote::error(client) != 0);
    remote::dispose(client); assert(!remote::complete(client, second.ticket, 200, "999"));
    print("PASS failed RPC retains confirmed state and fresh task identities reject old completions");
}
