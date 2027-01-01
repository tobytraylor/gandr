---
title: "Navigation / Gandr"
description: "Link between routes and distinguish ordinary navigation from the documentation host's retained navigation."
eyebrow: "ROUTING"
---

# Navigation

Use anchors in native-rendered pages and static exports. The browser loads
the destination and its matching client assets.

```gsx
<nav>
    <a href="/">Home</a>
    <a href="/about">About</a>
</nav>
```

## Pathnames and query values

The pathname selects the route. `/about?tab=details` and `/about` reach the
same page. A leading slash starts at the origin root. A relative link
resolves from the current URL, a query-only link keeps the pathname, and a
fragment targets an element in the document.

Use the [typed query codec](../building/url-query.md) to decode integers,
booleans and text and to update specific query keys. The
[URL synchronization guide](../building/url-query.md#synchronize-application-state-and-the-url)
covers missing, invalid and duplicate values and the explicit browser-history
boundary.

## This documentation site's navigation

Compatible Learn and Reference links keep the left sidebar, update the
article and its outline, and track Back and Forward. Hovering or focusing a
link for 75 milliseconds warms its page Wasm. Moving away sooner cancels
the pending preload. The preload fetches code bytes, and a failed preload
leaves the link usable.

Use `aria-current` for an active link when your application knows the
destination. Generated link destinations, reactive location and pending
navigation remain on the roadmap. [Destination validation](https://github.com/tobytraylor/gandr/blob/main/docs/roadmap/B348.md)
