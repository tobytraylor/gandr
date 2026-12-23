# Required GSX children slots

B199 implements the first ordinary-component B011 slot slice. `Children` reuses
the static Markdown template type name. The parameter named `children` receives
nested GSX; `{children}` attaches it once. Other Children parameters receive
markup-valued props. Forwarding is nested markup, not a callback. Missing,
dropped, duplicated and scalar-used children fail in the compiler. An explicit
empty fragment supplies intentional empty content.

## Compiler and runtime

The compiler captures a slot's AST list, lexical environment, defining component
and instance. These handles are compile-time data and never enter State/Wasm
images. Attachment restores lexical name/handler resolution but keeps the
receiving output hierarchy. Child fields, events, effects and async tasks use
the existing generated component machinery; no new scheduler or runtime AST
interpreter is introduced. Forwarding attaches the original content rather than
creating a second component invocation.

Component expansion ancestry and output parentage differ at a slot: finite
`Frame` inside supplied `Frame` content is valid, while recursive component
bodies still fail. Output depth remains bounded32 and markup depth256; there
are at most128 attachment handles per compilation. Existing profile bounds on
fields, async work and ownership remain. Child slots add childrenSlots:1 manifest
metadata and children-slots-v1 schema salt; native/browser modules stay paired.

The default synchronous example proves nested forwarding, live caller values,
ordinary writes and retained child-local state. A shadowing fixture verifies
caller callback authority. The async fixture proves all eligible sibling calls
start before any result, independent publication and cancellation/retirement
under a receiving wrapper while an outside sibling keeps working. It is the
existing owned-task scheduler and completed-image SSR profile, not compiler-
generated progressive output streams or HTTP streaming.

## Scope and verification

Sources: examples/reactivity/Children.gsx and examples/async/Children.gsx.
Run `npm test -- --children-only` for actual native/Wasm execution and focused
diagnostics. `tests/core_examples.mjs` checks the synchronous served module,
resumption, retained state and exact Docs Code/Preview in Chromium/Firefox.
Generated fixtures and reports live under build/children-slots; the canonical
publication profile is children-slots.

Required and named slots are supported by the normal lowering pipeline. Existing
Show/Loading/Errored/Reveal child-shape rules remain; this does not grant arbitrary
built-in boundary composition. Experimental collections reject Children.
Named Children parameters now use ordinary typed props whose values are GSX
markup, while nested markup remains the canonical `children` body parameter.
An empty-fragment default (`footer: Children = <></>`) is the first optional
slot form. Exact-once placement, lexical forwarding and non-storage rules still
apply. Render factories, first-class stored Children, provider requirements and
automatic GSX router layouts remain unimplemented. See
`examples/reactivity/NamedChildren.gsx` and `python3 tests/named_children.py`.
