// Nominal typed adapter contracts. Adapter implementations remain ordinary Goose.
namespace resource_contracts;
import std;
const MAX:  i32 = 8; const NAME: i32 = 64; const EVENTS: i32 = 64;
const BIND: i32 = 1; const ALIAS: i32 = 2; const CONSUME: i32 = 3; const RETURN: i32 = 4; const ASYNC_CAPTURE: i32 = 5; const INSPECT: i32 = 6;
const OK:   i32 = 0; const BAD_ISSUER: i32 = 1; const BAD_OPERATION: i32 = 2; const DOUBLE_CONSUME: i32 = 3; const ESCAPE: i32 = 4; const ASYNC_ESCAPE: i32 = 5; const AMBIGUOUS: i32 = 6; const CONTROL_FLOW: i32 = 7;
struct Signature { module: u8[NAME] = [0; NAME], name: u8[NAME] = [0; NAME], parameter: u8[NAME] = [0; NAME], result: u8[NAME] = [0; NAME] }
struct Contract { resource: u8[NAME] = [0; NAME], issuer: Signature = Signature {}, inspect: Signature = Signature {}, consume: Signature = Signature {}, cleanup: Signature = Signature {} }
struct Binding { identity: i32 = -1, contract: i32 = -1, consumed: bool = false, live: bool = false }
struct Event { kind: i32 = 0, binding: i32 = -1, target: i32 = -1, signature: Signature = Signature {}, branch: i32 = 0 }
struct Program { bindings: Binding[MAX] = [Binding {}; MAX], binding_count: i32 = 0, events: Event[EVENTS] = [Event {}; EVENTS], event_count: i32 = 0 }
struct Report { code: i32 = OK, at: i32 = -1, cleanup_count: i32 = 0, consumed_count: i32 = 0 }
fn copy(destination: u8[NAME]&, source: const u8[:]) { for value, i in source { if i >= NAME { break; } destination[i] = value; } }
fn signature(module: const u8[:], name: const u8[:], parameter: const u8[:], result: const u8[:]) -> Signature { var out = Signature {}; copy(out.module, module); copy(out.name, name); copy(out.parameter, parameter); copy(out.result, result); return out; }
fn same(a: const u8[NAME], b: const u8[NAME]) -> bool { for i in NAME { if a[i] != b[i] { return false; } if a[i] == 0 { return true; } } return true; }
fn same_signature(a: Signature, b: Signature) -> bool { same(a.module, b.module) && same(a.name, b.name) && same(a.parameter, b.parameter) && same(a.result, b.result) }
fn contract(resource: const u8[:], issuer: Signature, consume: Signature, cleanup: Signature, inspect: Signature = Signature {}) -> Contract { var out = Contract {}; copy(out.resource, resource); out.issuer = issuer; out.inspect = inspect; out.consume = consume; out.cleanup = cleanup; return out; }
fn add_binding(p: Program&, contract_id: i32, identity: i32) -> i32 { if p.binding_count >= MAX { return -1; } let slot = p.binding_count; p.binding_count++; p.bindings[slot] = Binding { identity: identity, contract: contract_id, live: true }; return slot; }
fn add(p: Program&, event: Event) -> bool { if p.event_count >= EVENTS { return false; } p.events[p.event_count] = event; p.event_count++; return true; }
// Conservative first pass: a second consume is rejected even across branch labels.
fn check(contracts: const Contract[MAX], contract_count: i32, p: const Program&) -> Report {
    var out = Report {};
    for index in p.event_count {
        let event = p.events[index]; if event.binding < 0 || event.binding >= p.binding_count { return Report { code: ESCAPE, at: index }; }
        let binding = p.bindings[event.binding]; if binding.contract < 0 || binding.contract >= contract_count { return Report { code: BAD_OPERATION, at: index }; }
        let c = contracts[binding.contract];
        if event.kind == BIND { if !same_signature(event.signature, c.issuer) { return Report { code: BAD_ISSUER, at: index }; } }
        else if event.kind == ALIAS { if event.target < 0 || event.target >= p.binding_count || p.bindings[event.target].identity != binding.identity { return Report { code: ESCAPE, at: index }; } }
        else if event.kind == CONSUME {
            if !same_signature(event.signature, c.consume) { return Report { code: BAD_OPERATION, at: index }; }
            for prior in index { let earlier = p.events[prior]; if earlier.kind == CONSUME && earlier.binding >= 0 && p.bindings[earlier.binding].identity == binding.identity { return Report { code: DOUBLE_CONSUME, at: index }; } }
            out.consumed_count++;
        } else if event.kind == INSPECT {
            if !same_signature(event.signature, c.inspect) { return Report { code: BAD_OPERATION, at: index }; }
            for prior in index { let earlier = p.events[prior]; if earlier.kind == CONSUME && earlier.binding >= 0 && p.bindings[earlier.binding].identity == binding.identity { return Report { code: DOUBLE_CONSUME, at: index }; } }
        } else if event.kind == RETURN { return Report { code: ESCAPE, at: index }; }
        else if event.kind == ASYNC_CAPTURE { return Report { code: ASYNC_ESCAPE, at: index }; }
        else if event.branch != 0 { return Report { code: AMBIGUOUS, at: index }; }
    }
    // Aliases refer to one owned handle, so cleanup_count is an identity count
    // rather than a count of binding names.
    for i in p.binding_count {
        if !p.bindings[i].live { continue; }
        var prior = false;
        for j in i { if p.bindings[j].live && p.bindings[j].contract == p.bindings[i].contract && p.bindings[j].identity == p.bindings[i].identity { prior = true; break; } }
        if prior { continue; }
        var used = false;
        for j in p.event_count { let event = p.events[j]; if event.kind == CONSUME && event.binding >= 0 && p.bindings[event.binding].identity == p.bindings[i].identity { used = true; } }
        if !used { out.cleanup_count++; }
    }
    return out;
}
