---
title: "Shared modules and Goose helpers / Gandr"
description: "Reuse components, record types and ordinary Goose helper functions with source imports."
eyebrow: "BUILDING APPS"
---

# Shared modules and Goose helpers

Keep reusable GSX components and record declarations in their own files, and import them where they are needed.

## Import a shared component and its type

<!-- gandr:example {"ref":"ExampleApplicationModulesPlayer"} -->

**`app.gsx`**

```gsx
import.shared.card;
import math from "helpers";

fn App() {
    let user = User { name: "Ada" };
    return (
        <main>
            <Card user={user} />
            <p>{math::double(21)}</p>
        </main>
    );
}
```


**`shared/card.gsx`**

```gsx
struct User { name: string }

fn Card(user: User) {
    return (
        <article>
            <strong>{user.name}</strong>
        </article>
    );
}
```


**`helpers/math.goose`**

```goose
namespace math;
fn double(value: i64) -> i64 { return value * 2; }
```
<!-- /gandr:example -->

The leading dot in import .shared.card resolves shared/card.gsx relative to
the importing file. The imported file declares both User and Card; app.gsx
constructs that record and passes it to the component. Switch files above to
inspect the sources, or open Preview to see their server-rendered result.
The displayed files are the real inputs used by the native/Wasm checks.

## Import private async-view components

Private async-view entries also resolve dotted component imports through this
loader. The [shared-state example](/learn/examples/shared-app-state) imports two
views from separate files; both receive a live root value and a synchronous
owner callback. Switching views retains the root signal and resets child-local
state within the same Wasm instance. This is conditional composition, not URL
navigation or filesystem-route bundling. In this profile, put shared record
declarations in `--functions` rather than the component files.

If a dotted target is missing, M018 points at its import; M019 points at an
import that closes a cycle. `gandr guide GANDR-M018` and
`gandr guide GANDR-M019` provide the corresponding offline repairs from the
compiler binary.

## Share a component in a server-function view

The [Dashboard sample](/samples/dashboard) imports `Charts.gsx` with
`import .Charts;`. Its four panels pass their live server results to the
same `TargetBar`. The chart is part of both the native HTML and resumed Wasm.
Declare Goose helper imports in `--functions` or `--server-functions`.
Imported GSX view files can themselves import other GSX components.

## Call an ordinary Goose helper

The same example imports math from its helpers directory. That package contains
math.goose with a namespace math declaration and a double function. A qualified
math::double call uses the library function directly; it is not a JavaScript
replacement or a separate browser implementation.

The supported import forms have distinct roles: import .shared.card resolves a
relative GSX module; import math from "helpers" declares an ordinary Goose source
package. The latter resolves helpers/math.goose relative to the importing file.
Use namespace-qualified calls for Goose helpers. Their arguments participate in
reactive dependencies, so a helper using a signal recomputes when that input
changes. Helpers used in reactive expressions should be free of side effects.

This bounded bridge accepts integer, boolean, fieldless enum, UTF-8 text and
flat or bounded nested record parameters in the helper bridge. Results can be scalars, enums, owned
text or declared records with up to eight bounded fields. A record result may
contain a limited `u8[..N]` text field (`N` from 1 through 256), alongside
integer and boolean fields. Returned text is copied into existing owned UTF-8
storage after length and UTF-8 validation; invalid or oversized results fail
rather than being truncated. Bounded text fields in record parameters are
checked and copied into the imported Goose `u8[..N]` field before the helper
call; they are not borrowed or truncated. The `examples/i18n_gsx/Component.gsx` generated-message example calls its real generated Goose functions from GSX. Typed locale and count signals update the translated text through the same scalar, enum and text helper bridge.

## Return related values together

An ordinary Goose helper can return a flat record of integers and booleans.
Here `metrics::summarize(count)` returns `metrics::Summary`; its result follows
`count` and passes to `StatsView` as a live readonly prop. Change files to see
the Goose library beside its GSX caller.

<!-- gandr:example {"ref":"ExampleImportedRecordPlayer"} -->

**`App.gsx`**

```gsx
import metrics from "helpers";

fn StatsView(stats: metrics::Summary) {
    return
    <p>{stats.total} ({stats.positive})</p>
    ;
}

fn App() {
    signal count = 2;
    signal stats = metrics::summarize(count);
    return (
        <main>
            <button onClick={() => count = count + 1}>Increment</button>
            <button onClick={() => count = 0}>Zero</button>
            <StatsView stats={stats} />
        </main>
    );
}
```


**`helpers/metrics.goose`**

```goose
namespace metrics;

struct Summary { total: i64, positive: bool }

fn summarize(value: i64) -> Summary {
    return Summary { total: value, positive: value > 0 };
}
```
<!-- /gandr:example -->

The helper runs once for each required computation. The compiler copies the
result into normal GSX value storage, preserving the declared record identity.
A different package's `Summary` remains a different type. This slice supports
up to eight fields, including bounded literal `u8[..N]` text results alongside
integer and boolean fields; nested record fields use the same depth guard and
32-expanded-leaf bound. The async profile has a checked two-level/eight-leaf
example below. Text-bearing record parameters remain supported through the
owned-copy bridge described later. Local GSX record capabilities
are described separately under [stores](../concepts/stores.md).

## Nested imported results and arguments

An imported helper may return or accept a nominal nested record. Each record has
one to eight fields; conversion is bounded to 32 expanded leaves. In the async
profile, the checked example uses two levels and eight leaves, and keeps the
owned result across another [`await`](../../reference/async.md#let-and-await). Integer, boolean and bounded UTF-8 fields
are validated while copying. Async conversion restores temporary payload
accounting if UTF-8 validation or capacity fails; the default synchronous
adapter retains its checked assertion failure policy. Neither publishes a
partial result.

The real source is `examples/async_imports/NestedResults.gsx`,
with the helper declaration in
`examples/async_imports/nested_result_helpers.goose`.
The matching page source is
`examples/async_imports/NestedResultsPage.gsx`.
Native and actual Wasm proof covers the nested UTF-8 result, retention over two
awaits, default GSX rendering and malformed/capacity rollback. This bounded
profile does not imply support for raw arrays, slices, native capabilities or
public RPC codecs.

## Imported record results with bounded text

An ordinary Goose helper may return a declared record containing a bounded
literal text field, booleans and integers. The module-qualified record keeps
its nominal identity. The compiler copies live returned bytes into existing
owned UTF-8 storage, preserving the returned length without a terminator or
padding convention. The helper still runs as a synchronous reactive
computation: changing `seed` stages a new result and an equal value is a
no-op at publication.

<!-- gandr:example {"ref":"ExampleImportedRecordTextPlayer"} -->

**`examples/modules/record-text/App.gsx`**

```gsx
import people from "helpers";

fn ProfileView(profile: people::Person) {
    return (
        <p>{profile.title} ({profile.visits})</p>
    );
}

fn App() {
    signal seed = 0;
    signal profile = people::profile(seed);
    return (
        <main>
            <button onClick={() => seed = seed + 1}>Next</button>
            <button onClick={() => seed = seed}>Repeat</button>
            <ProfileView profile={profile} />
        </main>
    );
}
```

**`examples/modules/record-text/helpers/people.goose`**

```goose
namespace people;
import std;

struct Person { title: u8[..16], active: bool, visits: i64 }

fn profile(seed: i64) -> Person {
    var title: u8[..16] = [];
    if seed == 0 { title.append("Gandr"); } else { format(title, "Ada", seed); }
    return Person { title: title, active: true, visits: seed + 2 };
}
```
<!-- /gandr:example -->

The default result is `Person { title: "Gandr", active: true, visits: 2 }`;
the next event produces an `Ada1` title and increments visits to `3`.
Raw fixed arrays and growable/slice fields remain unsupported in this bridge.
Nested record arguments use the bounded copy rules above. Text-bearing record parameters use the owned copy
shown below.

## Pass records to helpers

An imported helper can accept the record type declared by its Goose module.
Here `summaries::summarize(seed)` accepts and returns `summaries::Summary`,
while `summaries::total(summary)` returns an integer. Increment and Zero update
the tracked input and its derived values; repeating Zero leaves them unchanged.

<!-- gandr:example {"ref":"ExampleRecordArgumentsPlayer"} -->

**`App.gsx`**

```gsx
import summaries from "helpers";

fn SummaryView(value: summaries::Summary) {
    return (
        <p>{value.total} ({value.positive})</p>
    );
}

fn App() {
    signal count = 2;
    signal seed = summaries::make(count);
    signal summary = summaries::summarize(seed);
    signal total = summaries::total(summary);
    signal label = summaries::decorate(
        summary,
        false,
        summaries::Locale.fr,
        "ok"
    );
    return <>
        <button onClick={() => count = count + 1}>Increment</button>
        <button onClick={() => count = 0}>Zero</button>
        <SummaryView value={summary} />
        <p>{total} {label}</p>
    </>;
}
```


**`helpers/summaries.goose`**

```goose
namespace summaries;

struct Summary { total: i64, positive: bool }
enum Locale { en, fr }

fn make(value: i64) -> Summary {
    return Summary { total: value, positive: value > 0 };
}

fn summarize(value: Summary) -> Summary {
    return Summary { total: value.total + 1, positive: value.positive };
}

fn total(value: Summary) -> i64 {
    return value.total;
}

fn decorate(value: Summary, enabled: bool, locale: Locale, label: const u8[:]) -> u8[>..] {
    var out: u8[>..] = [];
    if enabled && locale == Locale.fr { out.append(label); }
    else { out.append("summary"); }
    return out;
}
```
<!-- /gandr:example -->

Arguments cross the helper boundary as owned values. A record with matching
fields from a different module remains a different type. For bounded text
fields, the generated adapter checks the UTF-8 byte length and copies into the
imported Goose record's `u8[..N]` field before calling the helper; it does not
borrow or truncate the text. Raw arrays, slices and nested record fields remain
unsupported.

## Pass records with text fields

`people::summarize(person)` receives a nominal `people::Person` value. The adapter
copies the current title into its bounded `u8[..6]` field before the call. The
Exact UTF-8 button supplies six bytes (`日本`); Empty UTF-8 supplies zero bytes.
The helper observes the live byte length, producing `7` and `1` respectively.
These are owned, live-length values, without a terminator or padding contract.

The field capacity counts UTF-8 bytes. An oversized input fails an assertion
before invoking the helper; it is not truncated and this is not a recoverable
form-validation API. Validate arbitrary user input before crossing this boundary.

<!-- gandr:example {"ref":"ExampleRecordTextArgumentsPlayer"} -->

**`App.gsx`**

```gsx
import people from "helpers";

fn App() {
    signal person = people::profile();
    signal size = people::summarize(person);
    return (
        <main>
            <p>{size}</p>
            <button onClick={
                () => update(person) { draft => draft.title = "日本"; }
            }>Exact UTF-8</button>
            <button onClick={
                () => update(person) { draft => draft.title = ""; }
            }>Empty UTF-8</button>
        </main>
    );
}
```

**`helpers/people.goose`**

```goose
namespace people;

struct Person { title: u8[..6], active: bool, visits: i64 }

fn profile() -> Person {
    var title: u8[..6] = [];
    title.append("ok");
    return Person { title: title, active: true, visits: 1 };
}

fn summarize(value: Person) -> i64 {
    return value.title.len + value.visits;
}
```

<!-- /gandr:example -->

## Imports happen during compilation

An import loads declarations; it does not fetch code in the browser or create a
runtime object. Imported modules can import further local GSX modules. A shared
dependency is loaded once, even if several files import it. Cycles, missing files
and duplicate declaration names are errors. Imported record declarations are
available when the dependent component is parsed, and diagnostics retain the
source file that declared the component.

GSX declarations currently share one compiler namespace. Ordinary Goose package
names must match their declared namespaces. The portable helper slice accepts `std` and checked project-local relative
Goose helper imports. Their source closure is tracked transitively; cycles and
nonrelative transitive package imports reject. Extern/native declarations,
native build sidecars, mutable module globals and compile-time capabilities
are rejected in this portable bridge. Struct shapes beyond the bounded
record-result/argument profile, generics
and reference parameters are also unsupported. This is a conservative portable subset, not
complete target-aware package analysis or static verification of helper purity.

## Rebuilds follow source dependencies

The generated manifest records each resolved file and the hash of the exact raw
bytes compiled, including files with Windows line endings. Website builds verify
those dependencies before reusing a page: editing an imported file rebuilds its
dependent pages, while unrelated unimported files do not affect that cache.
An explicitly included shared file is a dependency of every page that includes it.

The standalone application build reuses a validated compiler dependency list
after a successful build; an unrelated unimported source can then reuse its
stages. Missing or stale metadata falls back to the full source tree. Package
membership and tool inputs remain conservatively tracked. This is not
declaration-level or per-function incremental compilation. Build outputs stay outside that source tree.

## Keep routes and libraries distinct

Every GSX file discovered under routes is currently a page or matching layout.
Put shared modules outside that route tree. The website's shared component input
can import local library files; the same imported source is then available to
the pages compiled with that shared input.
