# Router intent preloading: static asset slice

B017, December 15. The Goose route generator emits an allowlist from the same
discovered interactive routes that supply native dispatch and page Wasm. Reading
the plan does not render a destination or start its application work. The website
serves it at `/_gandr/route-assets.json`; there is no arbitrary URL proxy.

The generic `src/browser/route-preload.js` capability observes pointer hover and
keyboard focus on ordinary same-origin links. `website/config.goose` enables the
host capability and sets its intent delay (75ms initially). Leaving the link
before that delay cancels the pending intent. Save-data clients skip installation.
There is no selected public GSX Link/configuration API or touch policy yet.

Only the destination's build-allowlisted Wasm is warmed. No HTML/SSR request,
module execution, component creation, application data retrieval or mutation is
performed. Static query variants may share code bytes; this says nothing about
sharing their data. Unknown destinations and non-page assets are ineligible.

Speculation admits eight queued/running assets, runs two fetches concurrently,
and retains at most eight assets/four MiB for 30 seconds in the current document.
Each asset has a one-MiB preload limit. Ordinary demand loading can still load a
larger module. Failed or expired prefetches fall back to the normal bridge fetch.
The generic bridge joins an in-flight warm fetch or consumes a retained response
when compatible Docs navigation creates the actual destination owner. Customized
fetch requests keep their caller-supplied behavior. No fetch monkey-patching or
service worker is introduced. Browser HTTP caching across full document loads
is not guaranteed by this in-memory transport cache.

This does not complete typed application navigation, shared data preloading,
cross-request caches, stylesheet/module dependency discovery or development hot
replacement. B034 remains the shared-read design; B017's broader router contract
remains partial. A deployment/configuration change requires the ordinary fresh
document/build publication; no live cache invalidation protocol is claimed.

Focused checks: `node tests/route_preload.mjs` exercises allowlisting, joining,
expiry, bounded admission and failure fallback. After the site is published,
`node tests/route_preload_browser.mjs` checks actual hover/focus and Wasm reuse
during navigation in Chromium and Firefox. Reports belong in
`build/route-preload-review/`; no performance improvement is inferred from them.

Reference: [TanStack Router preloading](https://tanstack.com/router/latest/docs/guide/preloading)
informs intent-triggered loading and separation from navigation. This is an
independent bounded Gandr implementation, not a TanStack adapter.
