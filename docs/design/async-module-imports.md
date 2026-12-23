# Imported helpers in async profiles (B004/B099)

The source compiler supports ordinary portable Goose helper calls inside async
functions in standalone `--async` input and shared `--async-view --functions`
input. Native and actual Wasm execution are qualified. The original flat-helper
increment is included in private SDK15. The December22 nested argument/result
extensions below are source-qualified, and their code-only examples are included
in the December22 local website checkpoint. The installed SDK15 remains unchanged;
source qualification and local candidate packaging are separate from SDK rollout.

## Authoring

Use the existing `import helpers from "./helpers";` and `helpers::adjust(value)`
forms. The runnable sources are [Main.gsx](../../examples/async_imports/Main.gsx),
[helpers.goose](../../examples/async_imports/helpers.goose), and the matching
[shared functions](../../examples/async_imports/Functions.gsx) and
[component](../../examples/async_imports/AsyncView.gsx).
Standalone async declarations stay in the normal source argument; no standalone
`--functions` input was added. Imported package namespaces must match their
aliases. The existing one-to-one package/alias rule remains global to the
compilation; this does not introduce per-file aliases or an export system.

Imported declarations use compiler-owned parameter metadata sized to their
signatures, with integers, booleans, fieldless enums, owned UTF-8 results/borrowed text arguments,
and supported nominal records. Foreign record fields may include previously
declared fieldless enums in the default and standalone `--async` adapters;
async-view, actions, collections and RPC codecs retain their existing gates.
Record arguments may contain previously declared nominal child records.
Standalone async retains two record levels and eight scalar leaves; the default
profile reuses its existing depth guard and32-expanded-leaf limit. The executed
nested examples use a root record and one child-record level. Leaves are integer, boolean or bounded `u8[..N]` text fields,
with N from1 through256. The existing canonical UTF-8, boolean and nominal
shape checks apply recursively, and successful argument conversion copies
child records and text into owned call-local storage. Results may use the same
nominal nested shapes in default, standalone async and private async-view code.
Foreign fields copy recursively into owned GSX values or program-local payload
handles; references and general collections remain unsupported. Local synchronous
GSX helpers retain scalar/text local rules, with the scalar imported-call subset
described below.

## Ownership and lowering

Imported calls have their own compiler metadata; their indexes are never used
as local async-function indexes. Call-graph traversal, frame admission and
external response dispatch preserve that distinction.

Adapters map enum members explicitly, normalize booleans and copy foreign text
and record results into the canonical program-owned payload store. Text views
are borrowed only from owned call-local values. Record arguments are copied
into their foreign nominal type with declared text-capacity checks, including
each bounded child. Result conversion checks each child before assembling a
supported record tree and rolls back payload count/used counters on failure.
The async conversion allocates children before the parent and retains no borrowed
foreign views. Invalid UTF-8 and exhausted payload capacity fail through the
existing structured task outcome. Default synchronous conversion keeps its
existing checked assertion policy. Public nested server-function signatures
remain rejected before emission; this does not add a nested RPC codec.

The existing limits still apply:64 payload objects, an8KiB text arena and256
UTF-8 bytes per owned text value. Values retained across awaits are owned
handles; no foreign slice is stored in a frame. These limits do not imply
unbounded allocation or general borrowing. Ordinary helper calls are synchronous
and are not preempted by the cooperative async-loop scheduler. Portable helper
purity remains a convention, not a new static purity proof.

## Dependencies and private code

The existing resolver rejects missing modules, cycles, native `.build` sidecars,
extern declarations and unsupported shared capabilities. Manifests list exact
raw dependency SHA-256 hashes. Helper-only edits change the standalone source
fingerprint and the async-view source fingerprint/schema.

Local synchronous GSX helpers in async profiles may call imported helpers whose
parameters and result are all `i64`, `bool` or nominal fieldless enums. They emit ordinary typed Goose
calls, including nested calls and branches, without allocating payload handles.
Text and record signatures remain excluded from that local synchronous
subset; use an async helper for richer imported values. The actions-profile
import restriction remains unchanged. With `--server-functions`, shared async functions also reject
imported helper calls. A server-only body may call its imported helper behind a
public server function; browser model, task and client emission excludes that
private import closure. Public/shared value types still belong in shared
inputs. Nested imported values are qualified for the default, standalone
`--async` and private async-view paths described above. Public RPC codecs,
actions, collections and general server/layout imports remain separate work.

## Verification

`python3 tests/async_imports.py` executes native and Wasm scalar, boolean, enum,
Unicode text and record helpers, including owned values across waits. It checks
cancellation, actual async-view no-refetch resumption/refresh/disposal, exact
raw dependency hashes, helper-only schema invalidation and seven rejection
cases. It also runs `tests/async_import_privacy.py`: native public-server
indirection produces9007 from7, browser artifacts exclude the private helper,
and explicit/implicit shared access to a server-only helper rejects.

The follow-up component guard rejects a direct component expression relying
on the server input's imported helper. It reports the misuse before emission
instead of leaving an unresolved private name in the browser model. CLI and
LSP preparation share the same import boundary; both rejection paths and the
public server-function repair pass the focused privacy checks.

The same boundary applies to imported type values: a component or shared
expression cannot construct a record imported only by the server input, nor
read a member of a server-private imported enum. Public value types declared
or imported in shared function input remain valid, and private server code may
use its own imported record/enum types. This is a source-visibility guard, not
an export/annotation system or a codec expansion; the browser build must not
receive the private module merely because a type-shaped expression mentions it.

Canonical evidence is in `build/dec20-async-imports/root-checks/report.json`.
Existing enum RPC, action and async-editor regressions pass.

The December22 nested extension is exercised by
`tests/async_nested_imported_arguments.py` using the actual
`examples/async_imports/NestedArguments.gsx` and `nested_helpers.goose`. Its
native/Wasm checks cover two waits, nominal identity, recursive malformed-value
rejection and foreign text capacity; the separate default path executes the
same helper. The result-direction extension is covered by
`tests/async_nested_imported_results.py` and `tests/async_nested_imported_view.py`:
owned Unicode survives waits, child/parent allocation failure restores live
payload accounting, malformed foreign text rejects, and completed native state
resumes through the actual Wasm bridge without refetch. Public nested RPC
signatures remain rejected. Scalar imports in local helpers use the separate
`tests/async_sync_imported_scalar.py` source-backed proof. No full suite,
website rebuild, SDK package or public release is implied.

## Reuse

[Awesome Goose](https://github.com/carabistouflette/awesome-goose) and
[Goose Index](https://github.com/safdafang/goose-index) were consulted. No listed
library replaces this compiler-specific signature, provenance and native/Wasm
boundary. Adapt the existing Gandr resolver/adapters and B003 payload/task
runtime; add no dependency or competing import syntax. General package-registry
resolution and runtime module loading remain separate.

The December22 nested-argument review reached the same reuse decision: extend
the existing nominal import metadata and recursive `async_values` handle
validation, then materialize ordinary foreign structs with owned bounded text.
A general serializer does not supply the compiler's nominal types, source
visibility or matched native/Wasm call boundary. The implementation adds no
dependency; the later result-direction extension reuses those same nominal
types, payload stores and text validation rather than adding a serializer.
