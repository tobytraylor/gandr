# Returning callback props

Gandr supports a bounded, synchronous projection form for typed component
callbacks. A callback prop may declare a scalar result, for example
`format: fn(i64) -> i64`. The receiving component can use `format(amount)` in
its render expression.

The compiler specializes the callback at the call site. The callback is not a
runtime function value: its single `return` expression is lowered in the
original owner's environment, so signals captured by that expression remain
dependencies of the rendered child. A parent update therefore refreshes the
projection without moving ownership to the child.

The initial slice permits only one synchronous return expression with scalar
`i64`, `bool`, or bounded owned `string` parameters and results (including
different scalar input/result types), plus zero-argument scalar projections.
Void callbacks remain event handlers. Calls
to helpers, resource operations, async functions, side effects, escaping
closures, context-returning callbacks, collections, and server/RPC profiles
are rejected rather than treated as pure projections. This restriction keeps
resource acquisition and callback ownership in the existing analyses.
