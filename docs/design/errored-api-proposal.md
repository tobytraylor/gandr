B124 now implements the [internal owned-failure foundation](failure-runtime.md).
B125 implements the bounded authoring/fallback/error-image slice; [current contract](errored-boundaries.md) records its limits.

Shared API recommendations are consolidated in the
[review proposal](error-boundary-review.md); the current contract, rather than this original proposal, is the capability ledger.

# Errored boundary proposal (B005/B052)

Status: design proposal for review. This is not an implemented component or a
new public API. The current `Loading` implementation retains ready content and
records task failures, but it has no `Errored` boundary, typed recovery value,
or boundary reset operation. Existing `refresh(signal)` retry behavior remains
separate from this not-yet-implemented boundary reset.

## What the reference tells us

Solid 2's `Errored` catches errors thrown while rendering its subtree and
errors propagated through its reactive graph, including rejected async reads.
Its fallback can be a value or a callback receiving an error accessor and
`reset()`. A fallback error is handled by a parent boundary. A reset keeps the
error fallback visible while it recomputes the failed sources; a `Loading`
boundary outside `Errored` is needed when reset should show pending UI. A
server-rendered error hydrates from the fallback without fetching again.
These are useful behavioral targets, not a reason to copy Solid's JavaScript
accessor model. See [Solid's Errored reference](https://docs.solidjs.com/reference/solid-js/components-jsx/errored/)
and its [Solid 2 migration guide](https://raw.githubusercontent.com/solidjs/solid/main/documentation/solid-2.0/MIGRATION.md).

Leptos' lifecycle discussion is a useful Wasm warning: runtime decision trees,
owners and effects do not necessarily have the same shape as the component
authoring tree. Gandr should keep the failure state in the owned continuation
frame and invalidate it by generation, rather than retaining a temporary C
stack handler. See [Leptos' signal lifecycle discussion](https://book.leptos.dev/appendix_life_cycle.html).

## Recommendation

Use one boundary with one required fallback function:

```gsx
<Errored fallback={<p role="alert">Could not load the profile.</p>}>
    <Profile user={user} />
</Errored>
```

The first bounded extension should use an ordinary named Goose function as the
fallback. This avoids inventing a JSX trailing-block form:

```gsx
fn ProfileFailure(error: FailureInfo, reset: fn()) {
    return (
        <div role="alert">
            <p>{error.message}</p>
            <button onClick={() => reset()}>Try again</button>
        </div>
    );
}

fn View(user: i64) {
    return (
        <Errored fallback={ProfileFailure}>
            <Profile user={user} />
        </Errored>
    );
}
```

The exact function spelling is open, but this named-function form is the
recommendation. Goose function values cannot escape today, so the compiler
would specialize and validate the fallback symbol, passing explicit inferred
`FailureInfo` and `fn()` parameters. There is no ambient parent error context
and no magic `error.retry()` method. Static checks reject unsupported borrowed
error/callback escapes and writes to the error record. Runtime generation
checks reject reset events after fallback disposal. The failure value is a
read-only owned projection, not a borrowed temporary stack value; ordinary safe
copies need not be prohibited. A static intrinsic fallback may remain a useful value-only form, but it
cannot provide retry UI by itself.

The failure record should be small and transport-safe:

```text
FailureInfo {
    category: FailureCategory // application, transport, decode, deadline,
                              // capacity; cancellation/disposal are lifecycle
                              // outcomes, not public UI failures
    code: i32
    retryable: bool
    message: string    // bounded, explicitly safe for this client
}
```

Internal tokens, file paths, SQL, headers, stack traces and capability details
must never enter `message` automatically. Native/server logs can retain
diagnostic detail under a separate owner-local diagnostic channel. A server
function may return a typed domain error only after its public projection is
validated; an RPC endpoint must not serialize arbitrary native exception text.

## State and transitions

Each boundary owns one failure cell and a generation. A child task failure
settles the child outcome as failed, cancels only work exclusively owned by the
failed scope, and publishes the boundary's fallback atomically with its other
staged values. Shared tasks remain alive for consumers that still require them.
Cancellation, disposal and failure are distinct outcomes; cancellation caused
by removing a boundary must not render an error message.

The boundary has these logical states:

| State | Visible output | Retry behavior |
| --- | --- | --- |
| `Pending` before first result | `Loading` fallback or parent content | no reset yet |
| `Ready` | child output | a refresh may retain this output |
| `Failed` before first ready | error fallback | `reset()` starts a new generation and retains the error fallback until recovery |
| `Failed` during refresh | error fallback replaces the failed subtree | `reset()` keeps the error fallback until replacement succeeds |
| `Disposed` | no output | reset/event/completion is rejected |

Resets drain or invalidate the old continuation before reusing its storage.
The reset generation must reject late completions and queued events from the
failed attempt. A reset should not silently refetch a completed SSR result;
explicit `reset()` or an input change is the authority to start new work.

## Composition rules

`<Loading><Errored>...</Errored></Loading>` is the recommended reset shape:
Loading owns first readiness and Errored owns failed attempts. On reset, the
outer Loading can show pending content if its `on`/pending contract is later
selected. A previously successful child may remain visible while a refresh is
pending; if that refresh fails, Errored replaces the failed subtree with its
fallback. The fallback remains visible until reset successfully publishes.

`<Errored><Loading>...</Loading></Errored>` catches failures from the child and
its loading graph. A nested Errored catches only errors in its nearest owned
subtree. An error in an Errored fallback propagates to the nearest parent
boundary; if there is no parent, it becomes the request's terminal diagnostic.
Nested boundaries must preserve the current nearest-Loading ownership rule:
hidden descendants cannot run effects or receive events, and a child error may
settle behind a hidden ancestor without DOM work.

Error boundaries cover render/async reactive failures and task decode or
transport failures that are explicitly returned into the graph. Event handler
exceptions remain at the event boundary and are reported by the host; they do
not implicitly replace a component subtree. This prevents a typo in a button
handler from erasing otherwise valid UI. A later action/error API may offer an
explicit bridge into `Errored`.

## SSR and browser behavior

Native rendering may produce a completed error image containing the sanitized
fallback and its error metadata. Hydration accepts that image without
refetching. The browser can recover only after an input change or explicit
reset. A pending image with unresolved work remains non-resumable under the
current contract, exactly as `Loading` is today.

The error metadata must be bounded, schema-versioned and generation-checked.
The error image carries a safe projection required for hydration; private
diagnostics never enter that projection or a request manifest. The server logs
internal detail locally. Error fallback HTML must use the same escaping and static fallback
restrictions as the current Loading profile until reactive fallback children are
implemented.

## Minimal first implementation gate

The smallest useful implementation is an error-aware named fallback around one
async child. A static fallback can remain a separate value-only case, but the
first end-to-end gate must exercise a real retry button:

1. Add a bounded typed failure outcome to the existing B003 task/frame result;
   do not create a second scheduler or a `createResource`-style API.
2. Lower `<Errored fallback={Failure}>` to a nearest owned boundary with a
   failure bit, generation, explicit fallback function identity and fallback
   range. Reuse Loading's range and visibility machinery, but keep failure
   separate from readiness and loading. The existing async profiles do not
   support these props yet; this requires a bounded profile extension.
3. Specialize the fallback with checked `FailureInfo` and `fn()` reset
   parameters. Publish it after first failure, replace a failed refresh with
   the error fallback, retain successful content only while refresh is pending,
   and reject stale/disposed completions.
4. Add native/Wasm parity cases for first failure, a real button reset, reset
   failure/recovery, cancellation, shared task failure and a failed SSR image
   with no refetch. Test nested fallback propagation in a later boundary gate,
   after the one-boundary profile is stable.
5. Add one source-backed GSX example and Learn/Reference pages. Browser checks
   must verify DOM-before-effects, no hidden descendant effects, sanitized
   messages and retry generation changes.

Nested fallback propagation, richer error payloads and broader callback forms
are later gates. The first bounded slice already requires the named typed
fallback and reset button; adding a second equivalent syntax would violate the
minimal-language goal. Current callback support is limited to compiler-checked
`fn(i64)`/`fn(bool)` forms in the default profile, while zero-argument async
functions are a separate capability, not zero-argument callback-prop support.
The proposed async-view `fn()` reset prop still needs implementation.

## Decisions still needed

- Confirm the named fallback function and its explicit `FailureInfo, fn()`
  parameters. Do not add a second trailing-block or magic error accessor form.
- Confirm Solid-compatible failed-refresh replacement: successful content is
  retained only while refresh is pending, then an error replaces the failed
  subtree.
- Decide whether reset is public in the first slice or remains an internal
  compiler-generated event until typed callbacks land.
- Set the exact public error categories/codes and maximum message bytes.
- Decide whether an unhandled root error returns a sanitized HTTP error page,
  a typed response status, or both.

This proposal does not claim any of these behaviors are implemented. It is the
design handoff for B052/B005 and should be reviewed alongside
[the typed-failure proposal](typed-failure-proposal.md) before implementation.
