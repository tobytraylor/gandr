---
title: "Learning path / Gandr"
description: "A reading order from Goose fundamentals to the current full-stack experiments."
eyebrow: "GETTING STARTED"
---

# A path through Gandr

Build a small working model first, then add composition and async behavior one piece at a time.

For the compact source-first tour, see [Gandr by Example](by-example.md).

## Working with a coding agent

- Point the agent to the closest working example and the corresponding
  Reference page. Give it the project manifest or build selection so it can
  check the same supported profile as your project.
- Run [`gandr check --diagnostics json`](../reference/compiler.md#build-and-check)
  after an edit. Send the diagnostic code, location, and hint back with the
  source. Use `gandr guide CODE` when the diagnostic has a repair card.
- Check one visible outcome in the browser after a passing build. The
  [testing guide](building/testing.md) shows what to exercise for a route,
  interactive control, or async change.

## Start with Goose

Read [Getting started with Goose](goose.md). Run a small program first, then
follow the lessons on choosing array storage, borrowing slices, modelling data
and handling errors. Each lesson points to the matching upstream material.

Keep the [glossary](glossary.md) nearby when terms such as staged write
or resumption first appear.

## Run a small project

Try [your first component](first-component.md) directly in the documented preview.
Follow [Quick start](quick-start.md), then the
[development workflow](building/development.md). The current starter is a
bounded synchronous native-rendering and browser-Wasm profile. Its commands
create, check, build and serve an external project; it is not a complete
deployment toolchain.

Use the [minimal starter source](../../examples/reactivity/Minimal.gsx) to connect the project files
to what is compiled. [Project structure](project-structure.md) explains where
authored files and generated output belong.

## Learn how values update

Read [Reactivity](concepts/reactivity.md), then open the
[counter example](../../examples/README.md). Change a source value and watch the derived value
update. Read names directly; the compiler supplies the reactive machinery.

Next read [flush](../reference/flush.md), [latest](../reference/latest.md) and
[effects](../reference/effect.md). They explain when writes become visible and
why a value read inside an event may still be the committed value. Print-only effects work directly; the default profile also supports ordinary Goose helper calls and multiple scalar-handle cleanup registrations.

## Compose components and collections

Read [Components and GSX](concepts/components.md) and
[component callbacks](../reference/callbacks.md). Compare
[live props](../../examples/reactivity/examples/ReactiveProps.gsx) with
[boolean owner callbacks](../../examples/reactivity/examples/BoolCallbacks.gsx): a child can read its props
and ask its owner to make a change.

Then read [Collections and identity](concepts/collections.md) and
[Draft updates and stores](concepts/stores.md). Follow their examples before
assuming that arbitrary object fields, nested lists or combinations of all
compiler profiles are supported.

## Add async behavior

Use the repository examples for this step. The current external starter does
not package the separate async-view compiler profile.

Start with [How async requests start](concepts/async-dispatch.md). It follows a parent's request and several children's requests through real compiler output and an execution trace, showing why independent work starts before rendering.

Read [Async dependencies](concepts/async.md), then try the [async signal example](../../examples/async/Signals.gsx) and [refresh/retry](../../examples/async/Refresh.gsx). The [component lifecycle description](concepts/ownership.md) explains why obsolete responses cannot replace current values and how unrelated updates keep progressing.

Continue with [Loading](concepts/loading.md), [Errored](concepts/errored.md) and [Reveal](concepts/reveal.md) for readiness, recovery and display order, including the current composition limits.

## Follow the native/browser boundary

Read [Rendering and resumption](building/rendering.md), followed by
[server functions](building/server-functions.md). The browser runs compiled
Wasm, and selected server calls use generated references to native bodies.
Supported codecs, transport and security limits matter; the current server
function demo is not a production database/authentication integration.

## Read a complete application

The [ToDo guide](building/todo.md) connects a real application to its source,
build configuration and browser persistence. Open the standalone running app
from its example page when reviewing behavior. The embedded viewer's retention
issue is tracked separately; do not infer general component lifecycle support
from this application.

Once you understand the examples, use [Reference](../reference/(reference).md) for exact
supported syntax and profile limits. The [roadmap](/roadmap) records the missing
framework areas separately from the supported API reference.
