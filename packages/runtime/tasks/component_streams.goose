// Optional stream adapter for component ownership. Keeping this import in a
// separate package lets ordinary task ownership remain usable without streams.
namespace component_streams;
import std;
import async_tasks;
import component_scopes;
import component_owners;
import streams from "../streams";

fn bind_stream(r: component_owners::Registry&, s: const async_tasks::Scope&, child: component_scopes::Handle, provider: streams::Scope&, input: streams::Stream) -> streams::Subscription {
    if !component_owners::accepts(r, s, child) { return streams::Subscription {}; }
    var free: i32 = -1;
    for i in 32 { if !r.stream_bindings[i].active { free = i as i32; break; } }
    if free < 0 { return streams::Subscription {}; }
    let subscription = streams::subscribe(provider, input);
    if subscription.owner == 0 { return streams::Subscription {}; }
    r.stream_bindings[free] = component_owners::StreamBinding { child: child, owner: subscription.owner, slot: subscription.slot, generation: subscription.generation, active: true };
    return subscription;
}

fn revoke_streams(r: component_owners::Registry&, child: component_scopes::Handle, provider: streams::Scope&) -> i32 {
    if child.tree != r.tree.identity || child.slot < 0 || child.slot >= r.tree.count || r.tree.nodes[child.slot].generation != child.generation { return 0; }
    var removed: i32 = 0;
    for i in 32 {
        let binding: component_owners::StreamBinding& = r.stream_bindings[i];
        if !binding.active || binding.child.tree != r.tree.identity || binding.child.slot < 0 || binding.child.slot >= r.tree.count || r.tree.nodes[binding.child.slot].generation != binding.child.generation || !component_scopes::descendant(r.tree, binding.child.slot, child.slot) { continue; }
        if binding.owner != provider.owner { continue; }
        let sub = streams::Subscription { owner: binding.owner, slot: binding.slot, generation: binding.generation };
        // A stopped/overflowed/already-unsubscribed sink has no remaining authority.
        // Matching provider identity is enough to release the registry pin.
        streams::unsubscribe(provider, sub); binding.active = false; removed++;
    }
    return removed;
}

fn take_stream(r: const component_owners::Registry&, s: const async_tasks::Scope&, child: component_scopes::Handle, provider: streams::Scope&, sub: streams::Subscription) -> streams::Event, bool {
    if !component_owners::bound(r, s) || !s.active || r.closed || !component_scopes::accepts(r.tree, child) { return streams::Event {}, false; }
    if sub.owner != provider.owner { return streams::Event {}, false; }
    for binding in r.stream_bindings {
        if binding.active && component_owners::same_child(binding.child, child) && binding.owner == sub.owner && binding.slot == sub.slot && binding.generation == sub.generation {
            return streams::take_subscription(provider, sub);
        }
    }
    return streams::Event {}, false;
}

fn retire_streams(r: component_owners::Registry&, s: async_tasks::Scope&, child: component_scopes::Handle, provider: streams::Scope&) -> bool {
    if !component_owners::bound(r, s) || r.closed || !component_scopes::accepts(r.tree, child) { return false; }
    for binding in r.stream_bindings {
        if binding.active && binding.child.tree == r.tree.identity && binding.child.slot >= 0 && binding.child.slot < r.tree.count && r.tree.nodes[binding.child.slot].generation == binding.child.generation && component_scopes::descendant(r.tree, binding.child.slot, child.slot) && binding.owner != provider.owner { return false; }
    }
    if !component_owners::retire(r, s, child) { return false; }
    revoke_streams(r, child, provider); return true;
}
