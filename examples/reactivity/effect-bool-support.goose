namespace bool_effect_support;
import std;
var subscriptions: bool[8] = [false; 8];
var next_slot: i64 = 0;
fn subscribeFlag(value: bool) -> bool { if next_slot < subscriptions.len { subscriptions[next_slot] = value; next_slot += 1; } print("bool subscribe ", value); return value; }
fn unsubscribeFlag(handle: bool) { print("bool unsubscribe ", handle); }
