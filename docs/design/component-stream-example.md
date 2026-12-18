# Component and ordinary-function expansion

Design example, December 7, 2026. Both forms below describe the same intended behavior. **This is proposed Gandr/GSX, not output from the current compiler and not a runnable example.** `async fn`, OutputHandle/Emitter, scoped task start, node builders and the service functions are illustrative APIs. Current components already use `fn` plus GSX; no separate `component` keyword is needed for this example. See [discussion](par-design-discussion.md) for accepted directions and open contracts.

Implementation follow-up: the underlying explicit-frame region runtime now exists; see [region-runtime.md](region-runtime.md) and [demo.goose](../../packages/runtime/output/demo.goose). The authoring examples below remain a target for compiler lowering, not supported input merely because that runtime works.
## Component source

```gsx
fn Dashboard(userId: i64) {
    return (
        <main>
            <h1>Dashboard</h1>
            <p>Your account overview.</p>
            <Profile userId={userId} />
            <Orders userId={userId} />
            <footer>Example Company</footer>
        </main>
    );
}

fn Profile(userId: i64) {
    let user = fetchUser(userId);
    let badge = fetchBadge(userId);

    return (
        <section>
            <h2>{user.name}</h2>
            <p>{badge.label}</p>
        </section>
    );
}

fn Orders(userId: i64) {
    let summary = fetchOrderSummary(userId);
    return (<section>Orders: {summary.count}</section>);
}
```

`Profile` starts its independent user/badge operations; `Orders` starts its own operation. Each component immediately has a region identity, even before its producer's content is ready. This example uses one-time `let` computations; it does not add continuing signal subscriptions. For simplicity, each child's producer emits its content once its required values are ready. Incremental partial output within Profile is a possible finer lowering, not required by this example.

## Equivalent ordinary Gandr functions

The public functions instantiate regions immediately. Separate async producer functions fill their output. `parent` is an internal ownership capability passed by composition machinery, not a new user-facing prop or an inherited `from` binding.

```goose
fn Dashboard(parent: Scope, userId: i64) -> OutputHandle {
    let handle = outputCreate(parent);
    handle.scope.start(handle.writer, userId, produceDashboard);
    return handle;
}

fn Profile(parent: Scope, userId: i64) -> OutputHandle {
    let handle = outputCreate(parent);
    handle.scope.start(handle.writer, userId, produceProfile);
    return handle;
}

fn Orders(parent: Scope, userId: i64) -> OutputHandle {
    let handle = outputCreate(parent);
    handle.scope.start(handle.writer, userId, produceOrders);
    return handle;
}

async fn produceDashboard(out: Emitter, userId: i64) {
    // These return handles immediately and start eligible child work.
    let profile = Profile(out.scope, userId);
    let orders = Orders(out.scope, userId);

    // Child references do not wait for child content.
    await out.emit(element("main", [
        element("h1", [text("Dashboard")]),
        element("p", [text("Your account overview.")]),
        child(profile),
        child(orders),
        element("footer", [text("Example Company")])
    ]));

    // Ends this producer's initial output, not its children's streams.
    out.finishInitial();
}

async fn produceProfile(out: Emitter, userId: i64) {
    let user = fetchUser(userId);
    let badge = fetchBadge(userId);

    // Automatic dependency waits: both requests have already started.
    await out.emit(element("section", [
        element("h2", [text(user.name)]),
        element("p", [text(badge.label)])
    ]));
    out.finishInitial();
}

async fn produceOrders(out: Emitter, userId: i64) {
    let summary = fetchOrderSummary(userId);
    await out.emit(element("section", [
        text("Orders: "),
        number(summary.count)
    ]));
    out.finishInitial();
}
```

## Factoring the region boilerplate into one helper

Following Toby's suggestion, the preferred shape to explore is a reusable region constructor with a Goose-style trailing block. This supersedes the repeated factory/producer pairs as the concise non-component authoring example; those pairs above remain useful to explain the mechanism. Async block lowering is still proposed.

```goose
fn Dashboard(parent: Scope, userId: i64) -> OutputHandle {
    return output(parent, userId) { out, id =>
        let profile = Profile(out.scope, id);
        let orders = Orders(out.scope, id);

        await out.emit(element("main", [
            element("h1", [text("Dashboard")]),
            element("p", [text("Your account overview.")]),
            child(profile),
            child(orders),
            element("footer", [text("Example Company")])
        ]));
    };
}

fn Profile(parent: Scope, userId: i64) -> OutputHandle {
    return output(parent, userId) { out, id =>
        let user = fetchUser(id);
        let badge = fetchBadge(id);

        await out.emit(element("section", [
            element("h2", [text(user.name)]),
            element("p", [text(badge.label)])
        ]));
    };
}
```

`output` creates/registers the owned region, starts the block as its producer and returns the readable handle immediately. It owns producer completion bookkeeping: normal block completion ends initial output; failures/cancellation become defined terminal outcomes with cleanup. It does not recursively close child outputs or dispose live reactive scopes on normal producer completion.

Passing `userId` as an explicit argument allows the helper to own it and supply the block parameter `id`, rather than retaining a reference to a departed caller stack. Generic function/block specialization remains compile time; the helper/generated producer trampoline must own arguments and live continuation state across suspension. General captures still need lifetime/ownership checking. A block's lexical `return` retains its separate Goose meaning; ordinary producer completion here is reaching the end of the block.

The helper can be shared library/runtime code; the language compiler supplies async block/continuation lowering. No special semantic treatment of the identifier `output` is inherently required. Exact generic function signature and runtime ABI remain undecided. The earlier factory/producer version is an explanatory expansion, not something each component needs to handwrite.

## Runtime shape

```text
Dashboard region ─ output: main structure
                            ├─ static heading/paragraph
                            ├─ Profile region ─ pending output
                            ├─ Orders region  ─ pending output
                            └─ static footer
```

The HTML renderer can serialize the ready structure. At a pending child position it applies the shared initial-render deadline; on expiry it emits a slot, continues the shell and sends completed child content later as a placed patch. Consuming a child reference never invokes that component again. Independent child computations run regardless of which stream the renderer is currently observing.

## Important implementation contracts

- `OutputHandle` is a lightweight owned handle with stable identity and a readable output stream. `Emitter` is the corresponding producer capability. These refer to one logical channel; there is no stream copy.
- `scope.start` immediately registers/activates the named producer with owned arguments. It must not wait for that producer to finish before returning. Runnable work may execute immediately or on a ready queue; infrastructure admission remains bounded. No runtime Goose function pointer is implied: specialization/generated dispatch identifies the producer.
- `outputCreate` attaches the new scope to its parent before starting work. Returning the handle preserves that ownership. Child scope ownership and publishing the parent's initial structure are separate from waiting for every child to complete.
- Async producer frames own arguments and live values across suspension; no stack-local emitter or captured reference may dangle. The compiler must define safe moves/borrows and handle use, rather than treating these illustrative handle assignments as unrestricted copying.
- `emit` accepts typed structure, not serialized HTML. Its await accounts for bounded output capacity. The node builders here are conceptual; generated static runs need not allocate one object per tag.
- `finishInitial` marks the end of this producer's initial sequence, not disposal, recursive child completion or closure of the network response. A future reactive region needs an explicit update protocol/lifetime beyond this one-shot example.
- Failure propagation and cleanup are supplied by the agreed structured-error/scope contract, not omitted manual success checks. The spelling of that contract is still undecided. A failed producer must become observably terminal rather than leaving its reader waiting forever.
- This ordinary-function expansion still uses proposed async Gandr semantics. Actual lowering to plain upstream Goose would further generate continuation state and completion dispatch. It is not evidence that upstream Goose already supports these APIs.

## Implementation readiness

Requested assessment, December 7: the architectural direction is sufficient to scope a prototype. Before implementation, write concrete contracts for the items below. The suggested first-slice defaults are proposals, not decisions silently made by this checklist.

| Contract to settle | Proposed first-slice default |
| --- | --- |
| OutputHandle identity and ownership | One owning parent and one renderer attachment; child references identify existing instances. No implicit cloning/multiple mounts. Invocation starts eligible work and returns its handle immediately. |
| Output vocabulary | Initial typed structure plus child-region references; distinguish end of a producer's initial output from recursive subtree completion and disposal. Defer general replace/remove/move events until reactive integration, but leave an explicit extension path. |
| Async component bodies | Define supported function declarations/calls and dependency waiting. Start with ordinary user-defined async functions, independent calls, dependent consumption and explicit sequencing; do not special-case fetch names. Specify which steps can proceed before a pending scalar expression. |
| Block/capture safety | Own explicit arguments in task frames; start with restricted immutable captures. Specify whether nonlocal block return is rejected initially; do not accidentally give it item-return semantics. |
| Flow control and scheduling | Bounded output/admission, defined emit suspension and ready-queue fairness. Avoid a blocked region consuming all execution capacity or a renderer waiting exclusively on one pending child. |
| Termination/failure/cancellation | Terminal status visible to readers; disposal prevents later publication and wakes pending emit/read operations. Identify initial-output completion, subtree readiness and scope disposal separately. Do not invent completed-reactive-lifetime semantics from stream EOF. |
| Renderer contract | HTML tags/text/child-region placement, shared initial-render wait deadline, stable placeholders and deferred patches. Escape dynamic text and preserve document structure. Configure deadline origin explicitly in the prototype. |
| Compiler lowering | Spell out OutputHandle/Emitter generic helper ABI, owned frame fields and resume states. Reuse B003 task/adapters; determine target-compiler limitations by a small lower-level experiment before broad parser changes. |

### Proposed first end-to-end slice

Use Dashboard/Profile/Orders above: ready static shell; two independently pending child regions; one child with two independent requests. Start with one-shot initial rendering and statically known children. Preserve an explicit future path for live signals/props; do not advertise this initial slice as the complete reactive component model.

1. Exercise the explicit helper/runtime form with controlled completions and bounded buffers, before attempting GSX lowering. Confirm the region ABI works with both native and Wasm compilers.
2. Lower the narrow component example to that same helper/frame model, using general supported async calls rather than prewritten component-specific continuations.
3. Reuse the native/browser HTTP capabilities for real concurrent requests, then connect the streaming HTML/placement path. Wire host capabilities without copying native sockets into browser state.

Minimum meaningful evidence: siblings begin before either completes; dependent work starts as soon as its own inputs finish; ready static output appears before child completion; one shared deadline does not multiply across pending children; late content targets the correct region; failure/disposal leave no dangling producer or stale patch; slow consumption keeps admission/buffering bounded. A synchronous-only component should also avoid unnecessary scheduling hops where practical.

Defer full structural context/provider matching, shared caches, arbitrary resource protocols, all stream operators, generic multi-renderer support and general reactive replacement to later scoped work. The accepted `from (...)` syntax need not block a props-only prototype. Exact performance tuning and universal node representation are also not prerequisites.


## Ready-child execution clarification — December 11

The intended compiler path should process ready synchronous children inline
without an unnecessary scheduling hop. Async-capable children may also perform
ready work immediately, suspending only when a dependency or bounded output/
admission capacity is unavailable. Retain an owned continuation/output handle
and continue eligible siblings; resume dependent work when its own inputs are
ready. Async is not a promise of a new worker thread or CPU preemption. Keep
bounded admission, fairness and ordered publication separate from execution
readiness. Inline execution still preserves the child's output identity and
ownership; it does not bypass admission limits or flatten away renderer slots.
Today the output runtime registers producers on a ready queue and
services them explicitly; general component lowering and the inline fast path
are not yet implemented. This records the direction Toby recalled, not a claim
that the full component-tree compiler already dispatches it.

## Implementation requirements

The [async component roadmap](async-component-roadmap.md) now expands ownership, dynamic children, UI boundaries, generated output and real HTTP streaming into acceptance gates. The illustrative functions above remain design examples; exact types, producer marking and the reactive output ABI remain open.
