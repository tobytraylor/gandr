# Gandr static search proof (experimental)

This package is a bounded Goose-owned static search proof for public rendered
content. `tools/search-build.goose` consumes an explicit JSON manifest and
emits a deterministic `SEARCH2` document-and-posting index. `src/search.goose` queries the
bundle from borrowed bytes, so the same implementation can be compiled native
or to Wasm without filesystem, network, or JavaScript application state.
The builder precomputes token postings; queries use prefix matching over those
postings and retrieve bounded document fields. This is still intentionally
bounded and is not presented as Pagefind-scale search.

The manifest is deliberately an input artifact rather than a new application
configuration format:

```json
{
  "version": 1,
  "documents": [
    {
      "url": "/docs/signals#count",
      "title": "Signals",
      "headings": [{"id": "count", "text": "Count"}],
      "body": "Signals update their dependents."
    }
  ]
}
```

Only public content belongs in this manifest. The route/content exporter must
remove navigation, footer, source chrome, scripts and styles. URLs must be
absolute site paths, and heading IDs must be the IDs published in the page.
The builder rejects malformed documents, unsafe URLs, duplicate URLs and
unsupported manifest versions.

The initial query contract is ASCII case-folded UTF-8 byte matching with title
matches ranked above heading matches, then body matches. Prefix matching,
stable manifest-order ties, and bounded result/snippet output are supported.
Multilingual normalization, stemming, fuzzy matching, live mutation and
Pagefind compatibility are intentionally out of scope.

After the site exporter has run, build the public index with:

```text
python3 extensions/search/build.py
```

This consumes `build/search/content/manifest.json` and its exact rendered HTML
files, writes `build/packages/search/public.index`, and records source/render
hashes in `build/packages/search/manifest.json`. Native verification is the
default; add `--verify-wasm` for the full exported-index Wasm proof. A host can load `public.index` and pass
its bytes to `search::query(index, needle, limit, output)`; no filesystem or
network capability is required by the query package.

The package keeps a content- and tool-hash-verified whole-build cache in
`build/packages/search/cache.json`. Unchanged inputs reuse the index and native
query artifacts without rewriting them. Changed rendered content, missing or
corrupt outputs, and failed builds invalidate or preserve the prior successful
marker as appropriate.
