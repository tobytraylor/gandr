# Imported Goose helper navigation

The language server reuses the compiler's validated ordinary-Goose module
metadata for a qualified call such as `helpers::adjust(value)`. Hover reports
the imported module, parameter types and result type; definition returns the
exact helper source URI and declaration range. The source range is recorded
while the module scanner has the authored file loaded, so it remains stable
for CRLF files and prefixes containing non-BMP UTF-8 text.

This applies to the default GSX analysis and the existing standalone/shared
async profiles. It does not execute a helper, emit an application, or create a
second type checker. Incomplete aliases, dynamic names, comments, strings and
calls that were not accepted by the normal parser return the protocol's empty
hover/definition result. Component hover and definition behavior remains
unchanged.

The signature is intentionally bounded to the compiler metadata already used
for lowering: nominal imported enums and records retain their qualified names,
while scalar, text and boolean types use their normal display names. Broader
cross-package symbol indexing and arbitrary declaration search remain outside
this first navigation slice.
