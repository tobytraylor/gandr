# Text-bearing imported record parameters

Gandr accepts the existing imported Goose record declaration for synchronous
helpers when its fields are `i64`, `bool`, or bounded `u8[..N]` text fields
(`1 <= N <= 256`). A GSX record returned by one of those helpers stores text as
Gandr's owned UTF-8 value. At the generated adapter boundary, each text field
is copied into a fresh bounded Goose `u8[..N]` value before the nominal
imported helper is called. The field has the normal Goose bounded-array
live-length semantics; this contract does not promise a terminator or padded
tail bytes.

The copy is deliberately bounded and checked before the helper invocation. A
malformed owned value or a value larger than the declared capacity fails; it is
never truncated and no borrowed slice crosses the call. Record identity remains
nominal: two imported modules that independently declare a same-shaped record
are not interchangeable.

This is still a narrow module ABI. Nested records, collections, general
packages, and text-bearing imported record parameters in unsupported async or
browser-only profiles remain outside the contract.
