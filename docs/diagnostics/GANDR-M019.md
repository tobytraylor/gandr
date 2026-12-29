# GANDR-M019: cyclic module imports

The helper closure must be acyclic. M019 reports a portable or native-adapter
import that revisits an active dependency. Remove the dependency edge that
closes the cycle; do not repair it by adding another alias for the same package.

Suppose `helpers.goose` imports `detail` from `./detail`. This child introduces
a back edge:

```goose {"mode":"skip","reason":"requires the parent helpers package supplied by the focused diagnostic fixture"}
namespace detail;
import helpers from "../helpers";
fn value() -> i64 { return 42; }
```

Correct when the back edge is unused:

```goose {"mode":"skip","reason":"requires the parent helpers package supplied by the focused diagnostic fixture"}
namespace detail;
fn value() -> i64 { return 42; }
```

When both sides need shared operations, move those operations into an acyclic
dependency and pass application values as arguments. A dependency diamond that
reuses an already completed helper is allowed; revisiting an active helper is
the cycle condition. This is import-graph validation, not general task deadlock
detection or a new function-recursion rule.

Known recursive helper edges point to the path token in the importer that
closes the cycle. Paths without a trusted authored edge retain the existing
null-location fallback. Native-adapter runtime integration is not established
by the portable helper example.

Dotted GSX component imports use the same code when an authored edge closes
the component-source cycle. For example, if `App.gsx` imports `.View`, remove
an unnecessary `import .App;` from `View.gsx`. If both require a shared component,
move that definition to a third file and import it from both. The diagnostic
points to the leading dot of the cycle-closing import in its actual source.
Default and private async-view component inputs use the same resolver; this
adds neither recursive components nor runtime module loading.
