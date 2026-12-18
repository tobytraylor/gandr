# Default flat-record string values

This is the first bounded extension of the default flat-record draft profile:
record declarations may contain `string` fields, and `update(source)` may
replace those fields through its synchronous draft block.

```gsx
struct Profile { display_name: string, visits: i64 }

signal profile: Profile = Profile {
    display_name: "Ada",
    visits: 1,
};

update(profile) { draft =>
    draft.display_name = "Ada Lovelace";
    draft.visits += 1;
}
```

The compiler stores each string field in the existing canonical owned UTF-8
representation. Literal values use the same checked ownership conversion as
ordinary owned-text signals; values copied from another record field retain
their owned representation. Empty record storage uses the deterministic empty
owned-text value. The existing 256-byte per-value bound and UTF-8 validation
remain in force.

The draft is still synchronous and scoped. It stages one replacement record,
and ordinary reads observe the committed record until the normal flush. Whole-
record equality therefore suppresses an update when the string and every other
field are unchanged. Read-only record props use the same representation and
validation when passed to a child.

Nested declared records now have a separate bounded synchronous leaf-path
slice; this document covers flat string fields. Neither slice adds general
stores, field-level dependency tracking, arbitrary collection support, async
draft work, or the experimental
non-resumable `--collections` profile. Those remain separate design work.

The focused native/Wasm proof is tests/string_record_values.mjs. It executes fresh native images and Wasm to check Unicode updates, equal-value no-op publication, live typed props and resumed state. The shared core-example harness additionally verifies the published browser demo.
