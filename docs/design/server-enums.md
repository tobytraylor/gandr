# Fieldless enum server codecs (B305)

Gandr's typed server-function transport represents a fieldless Goose enum as a
canonical decimal value, but validates that value against the declared enum
membership before starting the server task. This keeps the wire compact and
avoids a JSON runtime while ensuring an unknown numeric value cannot reach
server application code.

The endpoint identity includes the ordered `member=value` list in addition to
the enum's qualified name. Adding, removing, reordering, or renumbering a
member therefore produces a new endpoint identity and schema. The generated
manifest continues to expose the qualified type name for readable tooling.

The browser build receives only the shared enum declaration and generated
typed call. It does not receive the server implementation or native support
adapter. Native and browser dispatch use the same strict membership contract.

This is a bounded extension of B016, not a general serializer: nested enums,
payload collections, arbitrary discriminated unions, and rich enum errors are
outside this slice. The corresponding async model must validate enum results
with the same membership table; until that hook is present, enum arguments are
the independently useful first increment.

The source-backed fixture is [`examples/server_enums`](../../examples/server_enums).
Its community-library review follows the standing [Awesome Goose](https://github.com/carabistouflette/awesome-goose)
and [Goose Index](https://github.com/safdafang/goose-index) inventory process;
no existing Goose package provides this Gandr-specific typed RPC codec.
