---
title: "Navigation and URL state / Gandr"
description: "Link between pages, read typed query values, and understand browser history in a Gandr site."
eyebrow: "ROUTING"
---

# Navigation and URL state

Use an ordinary HTML anchor for a destination the reader can open, copy or
bookmark. Gandr renders the link in native and statically exported pages. An
ordinary document navigation loads the destination and its matching assets.

## Link to a page

The [filesystem-site sample](/samples/filesystem-site) puts its shared
links in `components.gsx`. Each root-relative destination corresponds to a
route file or an index in the sample's `routes/` directory.

<!-- gandr:example {"ref":"DocRouteNavigationSource"} -->
```gsx
fn SharedNote() {
    return
    <p class="shared-note">Shared GSX component.</p>
    ;
}

fn SiteLinks() {
    return (
        <nav class="site-links" aria-label="Site navigation">
            <a href="/">Home</a>
            <a href="/counter">Counter</a>
            <a href="/learn">Learn</a>
            <a href="/about">About</a>
            <a href="/blog">Blog</a>
        </nav>
    );
}
```
<!-- /gandr:example -->

## Pathnames and query values

The pathname selects the route. `/about?tab=details#hours` still selects
`/about`. The query carries app input and the fragment targets an element in
the document. A leading slash starts at the origin root, so `/about` reaches
the same destination from a nested page. A relative link resolves against the
current URL, and a query-only link keeps the pathname.

For a shareable filter or page number, declare a Goose struct with the keys
your route owns and decode them with `query::read_record`. The
[typed query guide](../building/url-query.md) shows how to apply defaults,
handle invalid or duplicate values, and write fields while preserving unrelated
query keys. Hosts supply the URL text and apply navigation. Automatic
query-bound reactive values and history integration remain under
[B017 and B348](/roadmap#B348).

## Change location, selection and history

Use a link to load another page. Use a button to change local component state
or submit a write. When the current destination is known, mark its link with
`aria-current="page"`. Ordinary links produce normal browser history entries,
so the reader can use Back and Forward. Generated path builders, typed dynamic
path arguments, programmatic navigation and public pending or leave-guard APIs
are planned. [Destination validation](/roadmap#B348)

## This documentation site's navigation

Compatible Learn and Reference links keep the left sidebar, update the
article and its outline, and track Back and Forward. Hovering or focusing a
link for 75 milliseconds warms its page Wasm. Moving away sooner cancels
the pending preload. The preload fetches code bytes, and a failed preload
leaves the link usable. This behavior belongs to the documentation host.

Next, [load data and submit mutations](data.md) from the destination page.
