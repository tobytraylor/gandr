# Browser bindings

The generator is [ordinary Goose](../packages/compiler/bindings.goose), with pinned [standard WebIDL inputs](idl/upstream.json), a [selection policy](browser.json), a small [host runtime](runtime/browser-host.js) and an [executable Goose example](examples/dom.goose).

```sh
scripts/gbind --idl bindings/idl/dom.idl --idl bindings/idl/fetch.idl \
  --select bindings/browser.json --out build/browser_bindings
npm run test:bindings
```

Read [the contract and limits](../docs/design/browser-bindings.md) before adding APIs or changing the ABI. Generated files under `build/browser_bindings` are outputs. The current slice does not generate a complete browser SDK or integrate Promises/callbacks with Gandr async/closure lowering.
