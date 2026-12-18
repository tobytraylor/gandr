# Async dependencies across function boundaries — discussion

December 15, 2026. Toby asks whether source-level function organization can be
independent of the executable async dependency graph, by analogy with component
setup wiring a fine-grained reactive graph. This is an investigation, not an
accepted semantic change or authorization to implement it. Current behavior
remains documented in [async compiler](async-compiler.md) and taught in
[Learn](../../docs/learn/concepts/async-dispatch.md).

## Two independent questions

### December 16 direction

Toby agrees that explicitly async functions are the first place to explore this.
The feature must unblock meaningful work, rather than exist for its own sake.
He favors demand-driven code generation: preserve the existing implementation
for resolved arguments, and generate an additional dependency-aware implementation
only when an encountered call site passes a pending value. This records the
preferred investigation direction, not authorization to implement the feature or
agreement on early result publication. Toby subsequently confirmed this direction
and requested concrete scenarios to assess its value.

The ordinary entry of an async function may still suspend for its own I/O;
"resolved arguments" does not make that function synchronous. Prefer reusing one
pending-argument entry per function where sufficient. Do not assume each call
site or readiness mask needs another clone; justify finer specialization against
generated size, frame storage and build cost. Observable scheduling must obey a
specified language rule rather than depend on incidental optimizer decisions.

Most Goose library implementations are available as source, including the pinned
SDK's ordinary modules. This helps inspection and whole-program compilation but
does not mean Gandr can automatically decompose arbitrary Goose bodies: our async
lowering understands a supported GSX subset, and C/FFI/native implementations can
remain opaque. Keep foreign/ordinary synchronous helper calls on their existing
resolved-argument path unless a separate compatible contract is established.

1. **Pending arguments:** may a function start with some arguments unresolved,
   so statements depending only on ready arguments can progress? Current ordinary
   synchronous helper calls wait for all argument values before entering.
2. **Result publication:** may a function's result become available to callers
   while other work it started remains unfinished? Current async function
   completion joins its owned work, including unused results. Early publication
   would require a separate enclosing lifetime/error/cancellation contract.

Removing the first barrier need not remove the second. Do not treat transparent
dependencies as fire-and-forget work or silently change existing joining rules.

## Concrete proposed behavior

Illustrative APIs and proposed parameter scheduling; not currently executable
with these semantics:

```gsx
async fn prepareOffer(price: i64, region: i64) -> i64 {
    let tax = fetchTax(region);
    let shipping = fetchShipping(price);
    return price + tax + shipping;
}

async fn App(id: i64) -> i64 {
    return prepareOffer(fetchPrice(id), fetchRegion(id));
}
```

Both initial requests start. Under current parameter readiness rules,
prepareOffer waits for both arguments before starting either inner request.
Under the proposal, region becoming ready can start tax while price remains
pending, and price becoming ready can start shipping independently. The final
sum still requires the relevant results. An unavailable region does not make
the tax request ready merely because the function has been reached.

A pure function could similarly expose independent computations from different
parameters. However, if it immediately consumes every parameter, specialization
provides no scheduling benefit. The material win is unblocking useful independent
work, rather than making every function invocation asynchronous.

## Scenarios for evaluating the benefit

December 16: proposed authoring examples, not runnable compiler fixtures or
measured performance results. API definitions below are illustrative. All async
operations are assumed to be supported nonblocking adapters. Function completion
still joins owned work; no example needs early result publication.

### Checkout: delivery lookup overlaps cart pricing

```gsx
async fn checkoutTotal(subtotal: i64, postcode: i64) -> i64 {
    let delivery = fetchDeliveryPrice(postcode);
    return subtotal + delivery;
}

async fn App(cartId: i64, postcode: i64) -> i64 {
    return checkoutTotal(fetchSubtotal(cartId), postcode);
}
```

Current argument gating starts delivery after subtotal is ready. Pending-argument
entry can start delivery immediately because postcode is already known. If the
two read-only lookups hypothetically take 300 ms and 200 ms, respectively, the
dependency-path estimate changes from 500 ms to 300 ms, ignoring overhead. This
is a scheduling illustration, not a timing claim. No benefit occurs if the
delivery service actually requires the subtotal; that real dependency must stay.

### Two incoming values: independent downstream chains progress separately

```gsx
async fn landedCost(productPrice: i64, destination: i64) -> i64 {
    let tax = fetchTax(productPrice);
    let freight = fetchFreight(destination);
    return productPrice + tax + freight;
}

async fn App(productId: i64, customerId: i64) -> i64 {
    return landedCost(fetchPrice(productId), fetchDestination(customerId));
}
```

Under ordinary argument gating, both downstream requests start after the slower
input finishes. The proposal lets tax start as soon as price arrives and freight
start as soon as destination arrives. The function's output still requires both
chains. This example assumes product-price-only tax and destination-only freight;
real services needing additional inputs must declare those dependencies.

### Nested helpers: organizing code does not insert an extra barrier

```gsx
async fn deliveryPrice(postcode: i64) -> i64 {
    let zone = fetchZone(postcode);
    return fetchZoneRate(zone);
}

async fn orderTotal(subtotal: i64, postcode: i64) -> i64 {
    let delivery = deliveryPrice(postcode);
    return subtotal + delivery;
}

async fn App(cartId: i64, customerId: i64) -> i64 {
    return orderTotal(fetchSubtotal(cartId), fetchPostcode(customerId));
}
```

Postcode readiness can unlock the zone/rate chain while subtotal is still
pending. The real zone-to-rate dependency remains. Authors can keep delivery
logic in its own helper without moving calls into App merely to obtain overlap.
This is the strongest code-organization argument for the proposed behavior.

### Control: an immediate full-input consumer gains nothing

```gsx
async fn savedTotal(subtotal: i64, delivery: i64) -> i64 {
    return fetchSavedTotal(subtotal + delivery);
}
```

The only useful operation needs both inputs. A pending-argument implementation
cannot make it start sooner; an all-ready argument gate is sufficient. Demand
at a call site establishes eligibility, not evidence that another generated
variant is profitable. Consider a conservative dependency summary before
generating variants with no useful independent work.

### Control: authorization and explicit sequencing remain barriers

```gsx
async fn accountTotal(userId: i64, subtotal: i64) -> i64 {
    let allowed = await mayReadAccount(userId);
    if !allowed {
        return 0;
    }
    let balance = fetchPrivateBalance(userId);
    return subtotal + balance;
}
```

Pending subtotal need not prevent the authorization check from starting, but
private balance must not start until authorization succeeds. This proposal is
not permission to speculate guarded I/O. Transactional writes, charges and
reservations need deliberate sequencing; the first positive proof should use
read-only lookups rather than inventing a broad effect-reordering policy.

Suggested proof order: checkout, then two-input chains, then nested helpers.
Use controlled completions to verify startup ordering without precision timings.
Compare a source-inlined equivalent and an explicitly wired JS version; preserve
result/error/cancellation behavior and check that resolved calls retain the
ordinary entry. The no-benefit and authorization controls prevent overclaiming.

## Possible compiler implementation

For visible supported function bodies, emit a dependency-aware entry accepting
ready/pending parameter slots and resumable internal steps. Retain a direct
ordinary entry when all inputs are ready. Neither entry requires replaying
completed statements, allocating an operating-system thread, or keeping the
original machine call stack suspended. Locals that survive suspension belong
to stable generated frame storage under an enclosing scope; borrowed references
must not outlive their owners. Bounds and recursion remain explicit concerns.

This is not just a local optimization if observable work starts earlier. Specify
the scheduling semantics first: do not make correctness depend on optimization
level, inlining decisions, or whether a function body happens to be visible.

An external C function or opaque precompiled Goose helper cannot generally be
split this way. Its ordinary call must receive ready arguments unless it exposes
a compatible resumable interface. Separate compilation, callbacks and recursion
need a bounded contract rather than an implicit promise of whole-program
decomposition.

## Constraints and open decisions

- Existing agreement marks suspension-capable functions with async. Prefer
  investigating dependency-aware parameters on async functions first. Making an
  ordinary fn implicitly suspending is an alternative, not an accepted reversal.
- Preserve ordinary effect ordering, unresolved branch reachability and explicit
  await barriers. Do not run both conditional branches or reorder arbitrary
  mutation merely because their value dependencies appear disjoint.
- Decide whether mutable/shared values are snapshotted or borrowed, and where
  writes become visible. Immutable one-shot inputs are the smallest useful start.
- Retain local error-handler meaning and define which scope observes failures.
  Early returned-value availability must not lose later errors or free storage
  while descendants still reference it.
- Signals remain changing values with invalidation; one-shot async arguments are
  single-assignment dependency slots. Similar wiring does not make their update,
  equality or cancellation rules identical.
- Measure generated code/frame size and build cost before broad specialization.
  Preserve direct synchronous execution when there is no useful suspension.

## Proposed next discussion

Evaluate pending parameters on explicitly async functions first, with a controlled
two-input/two-dependent-request proof. Keep ordinary fn argument readiness and
function completion joins unchanged for that experiment. Separately consider
early result publication and enclosing request/component work scopes. No extra
keyword, automatic specialization policy or public future type is selected yet.

## Single-thread execution and synchronization

Current application graph traversal, task-frame servicing and state publication
run on one owner event-loop thread (and one browser Wasm execution agent).
Multiple pending operations do not make the generated application code execute
simultaneously, so graph/state access within that owner needs no application
mutex merely because a function is split into continuations.

The process is not wholly single-threaded. Native libuv adapters offload selected
blocking work, including SQLite and password operations. Workers use isolated job
storage and return completions to the owner loop; their internal shared resources
can still need locks. The SQLite adapter currently has an explicit uv_mutex.
Do not generalize single-owner graph execution to a promise of zero locks in the
server, external database or future multi-worker deployment.

Single-thread execution also does not make a sequence atomic across suspension.
Other tasks may progress while one waits; stale results, read/modify/write across
an async boundary and external database consistency still need explicit policies.
Preserve generation checks, coherent publication and appropriate transactions.

Related prior art: Oz's [dataflow concurrency tutorial](https://mozart2.org/mozart-v1/doc-1.4.0/tutorial/node8.html)
describes consumers suspending on unavailable values. LLVM's
[coroutine documentation](https://llvm.org/docs/Coroutines.html) describes frame
storage and splitting into start/resume/destroy paths. These establish useful
mechanisms and analogies, not a commitment to their runtimes or to LLVM in Gandr.
