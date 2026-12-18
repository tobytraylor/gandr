# Component-authored document metadata

Implemented December 8, 2026: static `Title` and `Meta` are built-in GSX head components. Route JSON sidecars have been removed. The reference is Solid's [head components](https://docs.solidjs.com/reference/solid-meta/) and [filesystem route adapter](https://docs.solidjs.com/reference/solid-router/filesystem/): document metadata belongs with component code, while routing behavior belongs in route configuration.

```gsx
fn Page() {
    return (
        <main>
            <Title>Documentation / Gandr</Title>
            <Meta
                name="description"
                content="Learn the language and its runtime."
            />
            <Meta property="og:title" content="Gandr documentation" />
            <h1>Documentation</h1>
        </main>
    );
}
```

The head declarations produce no body nodes, view bindings or browser event targets. They can appear in shared components, including a component whose entire output is one `Title` or `Meta`. The Goose compiler collects them while expanding the static component tree. The native renderer receives a separate head fragment before opening the document body.

## Current contract

- `Title` accepts static text and literal string children such as `<Title>{"Docs & examples"}</Title>`. It accepts no attributes or nested markup yet.
- The last encountered `Title` wins in static component expansion order. An explicit empty title is valid and suppresses the route fallback.
- `Meta` accepts exactly one nonempty `name` or `property`, plus a `content` string. Literal-string expressions are accepted for attributes; other attributes and children are rejected.
- Repeated matching Meta identities use the last declaration's content. `name` and `property` are separate namespaces, so matching values under different attributes coexist.
- Title text and Meta attribute values are escaped. Compiler output cannot turn a literal title into body markup or a Meta string into executable attributes.
- A file route with no `Title` receives a URL-derived fallback. Generic non-route model rendering has no implicit site title.
- Route discovery rejects obsolete `.meta.json` sidecars with a migration diagnostic, so old configuration cannot remain silently unused.

The compiler emits `head(out)` alongside `html(out, state)`, plus a `head` object in its manifest containing the optional title and deduplicated metadata. The file-route generator consumes the compiled title for its lookup/manifest and dispatches each model's head fragment. The server shell owns charset, viewport, icon and stylesheet tags; each site page now authors its own description.

Metadata edits are ordinary GSX source edits. They rebuild that page and conservatively change its source/state-schema fingerprint. Shared-component edits invalidate including pages. The old sidecar-only optimization is gone; we do not claim metadata-only Wasm compilation avoidance.

## Limits and next work

This is a static first slice, not Solid's full reactive head registry. Signal/prop/computed values in head declarations fail explicitly. There is no client-side head update/cleanup, restoration on component disposal, async/streamed head publication, `Head` replacement groups, explicit keys, media identities, append-only Meta entries, charset/http-equiv authoring or the broader `Link`/`Style`/`Script` family yet. Integrate these with B004/B007/B017/B020 rather than adding unowned browser mutations.

Routing options such as preloads, match filters and typed query validation are separate B017 work. The removed sidecars contained only titles; this change does not invent a general route-configuration API.

[17 compiler/native checks](../../results/head-checks.json) cover collection through components, overrides, identity namespaces, safe escaping, body separation, fingerprints, empty/fallback distinctions and explicit unsupported cases. [23 route/build checks](../../results/route-checks.json) verify metadata compilation, migration diagnostics and affected-page rebuilds. [29 HTTP/browser site checks](../../results/site-checks.json) verify exactly one page title/description in the head, no body placeholders, native/Wasm activation and full-document navigation/history in Chromium and Firefox. Full-document navigation is not evidence of reactive ownership cleanup.
