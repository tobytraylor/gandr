# GANDR-M018: invalid module import path

Imports inside a portable Goose helper must use quoted project-local paths
starting with `./` or `../`. Native adapter helper headers share this relative
path rule. M018 covers an unquoted path, a quoted path that is not relative,
and a relative path whose helper cannot be resolved. The diagnostic points to
the offending path token in its importer.

Direct ordinary Goose imports in GSX components, standalone async inputs and
shared async-view functions also use M018 when their target is missing or an
absolute filesystem path is supplied. These retain their existing project-local
spellings, including `"helpers"` and `"./helpers"`; the explicit `./` or `../`
prefix rule applies inside the transitive helper closure. A successful earlier
import does not change which authored file owns a later path error.

Bad:

```goose {"mode":"skip","reason":"requires a helpers package and its detail child supplied by the focused diagnostic fixture"}
namespace helpers;
import detail from "detail";

fn value(base: i64) -> i64 { return detail::addOne(base); }
```

Correct with the actual dependency in `detail/detail.goose`:

```goose {"mode":"skip","reason":"requires a helpers package and its detail child supplied by the focused diagnostic fixture"}
namespace helpers;
import detail from "./detail";

fn value(base: i64) -> i64 { return detail::addOne(base); }
```

The child declares `namespace detail` and its supported `addOne` signature.
Its source belongs to the checked dependency closure. A relative spelling
does not bypass missing-file, cycle, namespace, package-alias or native-sidecar
checks. It does not fetch a remote package or add a route at runtime.

If the relative path is correct but its target is missing, add or restore that
dependency before compiling. Resolution checks the named file, the path with
`.goose` appended, and a package directory containing `<alias>.goose`, in that
order. For `import detail from "./absent";`, the package form requires
`absent/detail.goose` declaring `namespace detail`. Renaming only the folder
does not change the imported alias or namespace contract. A rejected import
does not replace an earlier successful application's generated files.

The [direct-import source group](../../examples/tooling/direct-helper-imports/Correct.gsx)
includes missing/absolute paths, an earlier successful component import and
the standalone/shared-function contexts. Restoring the dependency or correcting
the path leaves the supported import form unchanged. Missing dotted GSX
component imports also use M018. `import .shared.card;` resolves to
`shared/card.gsx` relative to the importing file; restore that file or correct
the dotted path. The diagnostic points at its leading dot, including when a
previous successful import loaded another source. Default and private async-view
component inputs share this rule. M018 does not classify every filesystem error.

The compiler retains a direct helper path's source offset on its import edge.
On failure it restores that importer's source context, including an unsaved
editor buffer, before formatting the diagnostic. The default-profile editor
proof checks the UTF-16 range and clears the error after repair without writing
the buffer to disk. It does not claim every profile/editor combination.

Direct application imports and native-only capability boundaries retain their
own contracts. Handwritten Goose entry points must still import the packages
required by Goose's root-package model.
