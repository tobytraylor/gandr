# Profile-to-profile server record round trip

Status: qualified bounded evidence under B016. The source group exercises the existing v5 typed server-function path with one public
`Profile -> Profile` function. It does not add a new authoring API or wire
version.

The shared declaration constructs a nominal `Profile` from a scalar seed. Its
fields are bounded `i64`, owned UTF-8 text and `bool` values. The server-side
implementation returns the same nominal record through the existing generated
request/result payload stores. Native SSR and the generated browser client use
the same declared shape; the browser request and typed response remain
generated artifacts rather than handwritten application transport code.

The source group is:

- [RoundTrip.gsx](../../examples/server_records/RoundTrip.gsx)
- [Functions.gsx](../../examples/server_records/Functions.gsx)
- [Server.gsx](../../examples/server_records/Server.gsx)
- [support.goose](../../examples/server_records/support.goose)
- [round-trip proof](../../tests/server_record_round_trip.py)

The native and portable unit probe checks generated request decoding, native
echo dispatch and result encoding. An additional ownership case decodes a
native `Profile` result with count4 beside a retained input with count3, proving
that the new result does not alias or alter the input. The public endpoint
itself still returns the submitted value.

The actual delivery client runs at normal `-O2`: it resumes native SSR without
refetch or initial publication, retains the old view while pending, rejects
malformed boolean/UTF-8/trailing responses with `q::DECODE`, retries the same
queued input and suppresses late publication after disposal. The isolated
multi-program unit probe passes at `-O0`; its `-O2` activation-stack exhaustion
is retained as a separate test limitation. No production compiler change or
wire-version change was made for this increment.

This remains the bounded flat-record contract. Nested records and enum-bearing
records at the public RPC boundary remain rejected; collections, rich error
envelopes, authorization, production HTTP and browser-engine conformance are
not established by this source group. Existing shared record codecs and the
canonical async task/bridge runtime are reused; no external library or second
transport is introduced. Awesome Goose and Goose Index were checked for a
compatible wire or ownership adapter; directory entries alone do not establish
API, license, compiler-pin or platform fit, and no adoption or migration is
proposed. The proof reuses the existing generated codecs/tasks/bridge and the
preceding `server_record_parameters` and `record_functions` evidence.
