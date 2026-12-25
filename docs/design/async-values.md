# Owned strings and record results

Implemented first slice, December 10, 2026, under B009/B004/B016. This is base language functionality. UTF-16 as a primary representation remains a separate deferred investigation.

The [source-backed example](../../website/routes/docs/examples/async-records.gsx) at `/examples/async-records` displays [Component.gsx](../../examples/async_records/Component.gsx) and runs `/async-records`. Its [shared types/functions](../../examples/async_records/Functions.gsx) and [native implementations](../../examples/async_records/Server.gsx) are ordinary authored GSX:

```gsx
// Functions.gsx: a shared declaration, before functions that use it.
struct User { id: i64, name: string, active: bool }

async fn loadUser(id: i64) -> User {
    return getUser(id);
}
```

```gsx
// Component.gsx, within App:
signal input = 17;
signal user: User = loadUser(input);
signal name: string = user.name;
```

The page shows the actual source rather than copied snippets. These excerpts are explanatory; arbitrary documentation-fence extraction/testing remains B001. Tests compile and execute the linked source, verify displayed source fidelity and exercise its UI.

## Supported contract

Defined async functions can return i64, bool, string or a supported bounded record. The original flat record fields are i64, bool or string; admitted nested records and nominal enum cells have the separate profile contracts below. Async locals, conditional returns, record literals and typed member reads preserve those types across suspension. Standalone `--async` functions support whole-record `var` replacement (`var person = await load(); person = await load();`) and bounded copy-on-write field assignment (`person.score = next` or `person.name = text`). A `let` snapshot retains the prior immutable handle while the mutable variable receives a new record handle; failed allocation leaves the old handle and payload accounting unchanged. Already-supported bounded nested record paths are resolved bottom-up with the same copy-on-write rule. Field replacement retains its supported scalar/text paths and requires an explicit `await` for async right-hand sides. Integer leaves also accept bounded compound `+=` and `-=` updates through the same transactional copy-on-write chain; boolean/string/record compound leaves, collections and dynamic paths remain rejected. `tests/async_record_compound.py` covers integer `+=`; `tests/async_mutable_updates.py` covers `-=`, awaited boolean/text replacement and snapshot/capacity boundaries. Record literals must initialize every field exactly once; construction evaluates independent field dependencies before waiting. Shared async wrappers can forward records and return their string/scalar fields. The native backend and browser stub implement the same declared result.

Declare shared record types in the functions input, before their use; do not repeat declarations in the server or component input. This is an explicit first-profile source contract, not general module/import support. Parameters use bounded signature-sized i64/bool/bounded-string or supported flat-record values; generated storage is derived from the admitted signatures rather than a four-parameter authoring limit. The imported-helper bridge additionally accepts already-declared nominal nested record arguments in the default and standalone `--async` profiles, with i64/bool/bounded UTF-8 leaves. Standalone async retains one root plus one child-record level and at most eight scalar leaves; the default path keeps its existing depth and expanded-size checks. It copies child records and owned text with the same canonical shape, boolean, UTF-8 and capacity checks; nested imported results now use the same bounded recursive ownership conversion in default, standalone async and private async-view code. Failed async conversion restores payload count/used accounting before propagating failure; public nested RPC signatures remain rejected. Local synchronous helpers accept scalar or bounded-string parameters and return scalars or bounded owned text through pure local let bindings and typed if/else returns. Their imported calls are restricted to all-i64/bool signatures; richer imported calls require async lowering. Local synchronous GSX helpers still reject record literals and record-valued member operations; collections, optional/variant values, general string operations and rich errors remain outside that helper subset. RPC/server-function codecs, actions and collections are not qualified for nested imported arguments. String fields print as text in async functions and effect bodies; private static async-view helper effects admit integer, boolean and bounded-string triggers under their separate qualified contract. Whole-record printing rejects explicitly rather than exposing an internal handle. External capability adapters remain i64-to-i64. The source-backed async-string-args example demonstrates two i64 capability calls driven by a copied string argument, with native and Wasm conformance evidence. The example's controlled HTTP lookup is not a database driver or authentication integration.

The ordinary static async-view profile supports up to eight total async signals. Conditional async selectors retain the one-static-owner restriction. Record/string results are read-only derived signals; scalar argument sources drive refresh. String literals and string/record field memos are stored as owned values in this profile. This does not extend the default synchronous or experimental collection backend into one unified string/store implementation. Whole-record dependencies are conservative; individual field reads do not create general field tracking.

### Fieldless enum cells in standalone async records and authored async-view records

The standalone `--async` record path may store a previously declared nominal
fieldless enum as an integer-backed record cell. The compiler checks its nominal type at
construction and member assignment; generated record validators, codecs and
host argument admission check ordinal membership.
An enum from a same-shaped but different declaration is not interchangeable.
The source-backed [EnumFields example](../../examples/async_records/EnumFields.gsx)
keeps this bounded to the existing ordinal-cell representation alongside
integer and owned UTF-8 fields. Authored record declarations may use the same
nominal fieldless enum cells in the private static `--async-view` profile; the
basic native/Wasm qualification is shown by
[EnumFieldsView.gsx](../../examples/async_records/EnumFieldsView.gsx).
The private static async-view path now also admits bounded foreign enum-record
arguments/results through the existing adapter; its focused native/Wasm owner and
client-bridge proof is qualified. Actions, collections and RPC codecs remain gated.
No new wire/state format or runtime-global enum storage is introduced, and the
authored-cell and foreign-adapter qualifications must not be conflated.

Standalone async mutable locals also support replacement by a member of their
declared nominal fieldless enum. This is a replacement-only extension; it does
not change the existing enum-record, RPC/action and collection
boundaries. `tests/async_mutable_enum.py` verifies ordinal validation,
native/Wasm parity and stale-completion rejection.

The same private static async-view profile now qualifies scalar enum signals:
awaited and immediately completed enum results validate their ordinal before
publication and convert through the existing nominal member table. The
[scalar enum signals source](../../examples/async_records/ScalarEnumView.gsx)
exercises both paths. This does not extend the server/RPC codec, action,
collection or foreign-adapter profiles.

## Ownership and bounds

The canonical [async frame runtime](../../packages/runtime/tasks/async_frames.goose) still uses the B003 task store and integer-sized continuation cells. Rich cells contain checked, program-local handles into [async_values.goose](../../packages/runtime/tasks/async_values.goose), not addresses or JavaScript objects. No task API, promise system or application graph is implemented in the host bridge. Source types prevent interpreting these handles as authored integers.

Each program has 64 payload objects, at most eight cells per record and an 8 KiB text arena. Each string holds at most **256 UTF-8 bytes**, not 256 characters. Bounds are explicit prototype limits, not the eventual general string design. Invalid literals fail compilation; unsupported or excessive wire strings fail decoding; exhausting owned payload storage fails the operation with capacity status. Nothing silently truncates. Handles remain valid across child frame completion/reuse until the program is replaced. Storage is append-only during an invocation, with no per-value reclamation or GC; copy-on-write field replacement retains prior handles until program disposal and rolls back newly allocated payload accounting if the replacement object cannot be admitted.

Before an async job can be reused, its successful result is copied into the owner state as a by-value record containing fixed, self-contained strings. Each state string contains its length and 256 initialized bytes. It carries no task/arena pointers. Coherent publication copies those owned values; a previous ready view is independent of retired work. Owner job arrays now use the declared async signal count rather than always reserving four jobs. Four concurrent rich signals are exercised under the existing Wasm page limit; this does not eliminate all fixed frame/arena overhead.

The example's completed native/Wasm image is **856 bytes**, including its record, separate name memo and greeting. Completed SSR/resumption retains the existing byte-copy mechanism, readiness/schema checks and no-refetch activation. Text validation checks length, canonical zero tail and UTF-8; record validation checks boolean cells as exactly 0/1. Unknown/mismatched schemas and corrupt images reject before activation. This is fixed bounded state, not general variable-length resumption (B019), pointer relocation, streaming SSR or an authenticity guarantee.

## Generated transport

The server manifest is format **4**, profile **typed-server-functions-v4**, with public function signatures, shared record fields and result limits. Stable function identity includes the full ordered record shape, not only its type name; the endpoint also carries the build/state schema. The server-function schema marker is bumped so prior wire builds cannot silently mix. Existing integer/boolean scalar encodings are preserved within the new version.

Rich results use generated, schema-ordered framing. The prefix is `GSX1` followed by a newline. Each integer/boolean field is a canonical decimal/exact `true` or `false` token followed by a newline. A string is its canonical decimal UTF-8 byte count, `:`, exactly those bytes, then a newline. A top-level string uses the same prefix and one string field. A record's exact field count/order comes from its versioned signature. No runtime JSON parser is needed. Diagnostic rendering may use the standard JSON string serializer.

The result decoder caps input at 4096 bytes and checks every token, count, delimiter, UTF-8 sequence and exact end of input before allocating payloads. Newlines, quotes and NUL bytes inside a string are framed by byte count, never split as fields. Missing/extra fields, trailing bytes, noncanonical numbers/booleans, invalid UTF-8 or excessive lengths fail decoding. They cannot publish a partial record. Valid false and empty text are completed data, not pending markers. HTML rendering escapes text and emits carriage returns as character references so HTML preprocessing cannot change them. Since HTML cannot represent NUL, both native HTML and DOM display substitute U+FFFD for that code point; the owned string and wire data retain the original bytes. DOM updates otherwise use the existing text bridge.

Arguments remain the scalar canonical-line codec, so the existing 256-byte request limit and native framing/origin policy remain unchanged. Application security/auth, database adapters, mutations and production HTTP are still separate work. Aborting a request cancels supported owned HTTP work; it does not promise rollback of future database writes.

## Verification

```sh
python3 scripts/build-record-functions.py
npm test -- --record-functions-only
python3 scripts/check-async-sanitizers.py
# After an instrumented reactor build:
npm test -- --record-functions-sanitize
```

[Conformance source](../../examples/async_records/conformance.goose) runs natively and in Wasm with identical output. [Compiler checks](../../tests/record_functions.py) cover field/result types, full-shape identities, unsupported forms and unchanged generated files after rejection. [Integration checks](../../tests/record_functions.mjs) cover exact state bytes, no-JS SSR, no-refetch/no-write activation, independent requests, coherent refresh, supersession, corruption, malformed response retention/recovery, cancellation and warmed memory reuse in Chromium/Firefox. A separate four-job fixture tests concurrent rich-result admission/resumption/settlement; four is its fixture size, not the ordinary profile's total signal limit. General application memory use, throughput and compile speed are not measured by these correctness checks.

Verification complete: **48 native/Wasm/build/HTTP/browser checks**, **16 compiler checks** and the complete normal suite pass. The separate native async ASan/UBSan run passes **53 cases**, including twelve owned-value cases. The 48-record rich and 50-record scalar HTTP/browser harnesses also pass against the rebuilt instrumented reactor. Their standalone native/Wasm/source checks remain uninstrumented, and LeakSanitizer is disabled. The explorer has thirteen entries and twelve executing previews. [Regression summary with source/artifact/evidence hashes](../../results/record-functions-regression.json).

## Community UTF-8 validation

Owned text now delegates strict UTF-8 validation to pinned
[goose-text](https://github.com/carabistouflette/goose-text). The canonical source
and Apache-2.0 license are under `src/runtime/tasks/third_party/goose_text`;
[dependency provenance](../../third_party/dependencies.json) records the exact
commit and bytes. The compiler and formatter reuse these same primitives.
Generated scalar models embed the upstream function bodies with a local namespace
alias; they do not require an extra browser module fetch.

This changes the implementation of validation, not text representation or the
state/transport ABI. Gandr still enforces capacity, valid length, canonical zero
tails and context-specific display/transport policies. UTF-8 NUL remains valid
storage and displays as the existing replacement character in HTML. Dependency
bytes participate in compiler/bootstrap and consumer/page cache invalidation.
Native/Wasm and installed Unicode interactions are recorded under
`build/community-adoption`; generated owned-text and async-record checks retain
native/Wasm agreement.

## Mutable nominal enum record evidence

`MutableEnumRecord.gsx` exercises the existing standalone owned-record path with
nominal enum leaves in flat and nested records. Immediate, awaited and loop
replacement retain whole-record and subrecord snapshots. The native/O2 Wasm
proof in `tests/async_mutable_enum_record.py` rejects a wrong nominal assignment
without changing prior generated output, rejects an invalid ordinal through
the generated entry, and rejects stale completion after disposal. Its capacity
case permits the inner child copy then exhausts the outer replacement; the
live frame root, all prior object cells and payload counters remain unchanged.
No compiler/type/codec admission is added by this evidence slice.

Awesome Goose and Goose Index supplied no compatible typed frame/COW adapter
for this boundary. Retain Gandr's canonical `async_values::replace_member` and
existing generated rollback path; no new package or migration is adopted.
