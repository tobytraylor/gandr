# Imported-enum returning results

The synchronous pure returning-projection slice accepts a nominal imported
fieldless enum as both callback input and callback result. The result is
specialized at the render call site; it is not an escaping function value or a
new runtime callback ABI.

The result must be the same nominal enum declared by the component callback
prop. Same-shape enums from another Goose package are rejected. Existing
single-return, render-only, no-helper/resource, non-escaping and synchronous
profile restrictions remain in force.

`tests/returning_enum_result.py` and `.mjs` cover manifest/LSP signature
printing, native SSR, resumed Wasm with no initial writes, enum result changes,
captured parent dependency updates, equal suppression, disposal and nominal
mismatch.
