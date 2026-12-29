// Real shared-provider stream subscriptions owned by generated row cleanup.
import std;
// Imports are resolved from this authored module before helper embedding.
import streams from "../../packages/runtime/streams";

struct Entry { id: i64 = 0, subscription: streams::Subscription = streams::Subscription {}, active: bool = false }
var provider:      streams::Scope;
var input:         streams::Stream;
var entries:       Entry[32] = [Entry {}; 32];
var setup_entries: Entry[32] = [Entry {}; 32];
var next_handle:   i64       = 1;
fn acquire(table: Entry[32]&, value: i64) -> i64 {
    if provider.owner == 0 { streams::init(provider); input = streams::source(provider); }
    let subscription = streams::subscribe(provider, input); assert(subscription.owner != 0);
    for i in 32 {
        if !table[i].active { let id = next_handle; next_handle += 1; table[i] = Entry { id: id, subscription: subscription, active: true }; return id; }
    }
    assert(false); return 0;
}
fn release(table: Entry[32]&, handle: i64) {
    for i in 32 {
        if table[i].active && table[i].id == handle { assert(streams::unsubscribe(provider, table[i].subscription)); table[i].active = false; table[i].subscription = streams::Subscription {}; return; }
    }
    assert(false);
}

fn subscribe(value: i64) -> i64 {
    let handle = acquire(entries, value);
    print("ACQUIRE ", handle, " ", value);
    return handle;
}

fn unsubscribe(handle: i64, value: i64) {
    assert(handle > 0);
    release(entries, handle);
    print("RELEASE ", handle, " ", value);
}

fn setupSubscribe(value: i64) -> i64 {
    let handle = acquire(setup_entries, value);
    print("SETUP_ACQUIRE ", handle, " ", value);
    return handle;
}

fn setupUnsubscribe(handle: i64, value: i64) {
    assert(handle > 0);
    release(setup_entries, handle);
    print("SETUP_RELEASE ", handle, " ", value);
}

fn tracePhase(value: i64) { print("PHASE ", value); }
