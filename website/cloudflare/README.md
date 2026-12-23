# Website on Cloudflare

The website is prerendered HTML and browser assets served by Workers Static
Assets. Only backend interactions execute the Goose server Wasm. The reusable
host adapter lives in `extensions/adapters/cloudflare`; this directory owns the
website's composition, capability policy and contributor deployment tooling.

Prepare the ordinary website prerequisites/build first, then:

```sh
python3 website/cloudflare/build.py
python3 website/cloudflare/export.py --project build/toolchain-upgrade-dec18/website
node tests/cloudflare_server.mjs
wrangler deploy --config website/cloudflare/wrangler.jsonc --dry-run
```

Use the actual generated project path if it differs. The export requires the
built native website on reserved port5575, collects its real completed pages and
their linked asset/source closure, strips development scripts, applies the
deployment capability policy and checks the compiler generation before atomic
promotion. A failed fetch leaves staging/report evidence and does not replace a
previous successful export. Inspect/move previous staging before retrying.

Source generation also runs the Goose-written website sitemap builder. It
derives `build/public/sitemap.xml` from canonical discovered routes, including
new public pages automatically, and writes `robots.txt` with the sitemap URL.
Internal previews, Source views and old compatibility URLs stay out of the
sitemap. The native website serves XML directly; this exporter captures both
files as static assets for Cloudflare. Submit
`https://gandr.dev/sitemap.xml` in Google Search Console after publishing.
No guessed modification dates are emitted. See
[Google's sitemap guidance](https://developers.google.com/search/docs/crawling-indexing/sitemaps/build-sitemap).

The generator reuses the already pinned Apache-2.0 Goose URL encoder; both Goose
library directories were checked and no sitemap-specific package was found.
No XML parser or new consumer dependency is needed. Its focused proof is
`python3 tests/website_sitemap.py`.

For Cloudflare runtime checks, run `wrangler dev` on5590 with inspector5599, then
`GANDR_CLOUDFLARE_ORIGIN=http://127.0.0.1:5590 node tests/cloudflare_server.mjs`.
Only website contributors need Python/Node/Wrangler for this assembly. This is
not the released Gandr user's build workflow or a generic consumer adapter yet.

The worker uses generated typed RPC and stream dispatchers unchanged apart from
a checked four-frame admission profile (eight for the dashboard). One warm Wasm instance contains separate
request-owned frames; work completes on one event loop. Root admission is eight,
total contexts32 and Wasm memory is capped at96MiB. Admission errors return503.
Live HTML streaming keeps identity encoding so small shells are not buffered by
automatic compression. Ordinary static files retain normal Cloudflare delivery.

SQLite/email-password/session examples are explicitly Code-only here until their
native capabilities receive Cloudflare adapters. The action preferences example
has ephemeral process memory, matching its stated demo scope. It is not a durable
or per-user backend. No secrets, native binaries or research archives are assets.
