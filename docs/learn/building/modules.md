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
flat integer/boolean record parameters. Results can be scalars, enums, owned
text or declared records with up to eight bounded fields. A record result may
contain a limited `u8[..N]` text field (`N` from 1 through 256), alongside
integer and boolean fields. Returned text is copied into existing owned UTF-8
storage after length and UTF-8 validation; invalid or oversized results fail
rather than being truncated. Text-bearing record parameters remain rejected
by the current helper contract. The [generated-message example](../../../examples/i18n_gsx/Component.gsx) calls its real generated Goose functions from GSX. Typed locale and count signals update the translated text through the same scalar, enum and text helper bridge.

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
integer and boolean fields; nested record fields and text-bearing record
parameters remain unsupported in imported Goose helpers. Local GSX record capabilities
are described separately under [stores](../concepts/stores.md).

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
Raw fixed arrays, growable/slice fields, nested record fields and text-bearing
record parameters remain unsupported.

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
fields from a different module remains a different type. Mixed scalar, enum and
text signatures retain their existing rules; imported record fields stay limited
to integers and booleans.

## Imports happen during compilation

An import loads declarations; it does not fetch code in the browser or create a
runtime object. Imported modules can import further local GSX modules. A shared
dependency is loaded once, even if several files import it. Cycles, missing files
and duplicate declaration names are errors. Imported record declarations are
available when the dependent component is parsed, and diagnostics retain the
source file that declared the component.

GSX declarations currently share one compiler namespace. Ordinary Goose package
names must match their declared namespaces. The portable helper slice accepts
only the standard std dependency; other transitive Goose imports, extern/native
declarations, native build sidecars, mutable module globals and compile-time
capabilities are rejected. Struct shapes beyond the flat record-result slice, generics and reference
parameters are also unsupported. This is a conservative portable subset, not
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
