# Typed server enum arguments

This fixture is the bounded B305 design slice for fieldless enum arguments.
Enum values use the existing scalar line framing, but the generated native
dispatcher accepts only declared members. The enum membership is included in
the endpoint identity, so adding or renaming a member cannot reuse an older
route. Browser and native builds share the same declaration through the
ordinary Goose module graph; the server-only implementation is never emitted
into the browser module.

The compiler/runtime hook is intentionally narrow: enum results use the same
membership validation and are enabled only when the async value codec exposes
the enum type. Unknown numeric values must be rejected before the server body
starts.
