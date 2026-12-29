---
title: "Components and props / Gandr"
description: "Static GSX functions, typed scalar props and profile-specific composition."
eyebrow: "COMPONENT REFERENCE"
---

# Components and props

Static GSX functions, typed scalar props and profile-specific composition.

## Component form
A GSX route supplies fn Page(). Component names are uppercase, while intrinsic HTML tags are lowercase. Definitions supplied through static includes or supported project-local GSX imports compose into the renderer. Private async-view entries now use the same dotted component imports; this does not group independent filesystem routes into a browser bundle.

## Props
The scalar profile supports integer and boolean props, including read-only live derived values. Child source authority is distinct from a live parent prop. The default synchronous profile supports typed owner callbacks and forwarding through static components; see [callback reference](callbacks.md). Async/dynamic callbacks, typed inherited requirements and dynamic component ownership are outside this profile.

## Static async instances

Multiple static components may contain async signals with compiler-assigned
static lifetimes and dependency-coherent publication groups,
with at most four async signals and 63 fields in total. Parent props can trigger
child work while independent siblings retain their values. See
[static async composition](../../examples/async/StaticComponents.gsx). This is separate from
the default synchronous callback profile. See [static async ownership](ownership.md)
for independent child updates and lifecycle interop. Show-controlled conditional mounting is a separate bounded profile. Its
children can use synchronous zero-argument owner callback props, as checked by
the [shared-state project](../../examples/async_app_state/README.md). General
dynamic ownership and callbacks that themselves suspend remain unsupported.

## Children
Ordinary GSX components support one required [`Children`](children.md) parameter with exact-once placement and forwarding. Supplied content keeps its caller bindings and attaches under the receiving component’s existing ownership. See the [Children reference](children.md). Markdown layouts retain their static frontmatter/template contract; general dynamic slots and runtime route-layout composition are unsupported.

## Actual sources
Read [reactive props](../../examples/reactivity/examples/ReactiveProps.gsx), [keyed users](../../examples/reactivity/examples/KeyedUsers.gsx) and [Markdown layouts](../learn/routing.md). The [component guide](../learn/concepts/components.md) explains the supported synchronous and asynchronous composition profiles.
## Nested record props

Default synchronous components may receive a scalar record containing earlier
record values. Reads such as `user.address.city` are readonly. Use a whole
nested-record replacement inside an [`update`](update.md) draft; field-path writes and
nested records in async, collection or keyed profiles are not supported.
