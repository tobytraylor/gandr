# Bounded async string arguments

`query` is an ordinary bounded string signal. `confirm(query)` copies its
bytes into the existing async payload arena before dispatching two independent
`fetchNumber` calls based on `query.len`. The generated frame retains the owned
query while both requests are pending and returns it after the dependent
barrier completes.

This example does not add a string ABI or standalone string entry point. It is
the existing B004/B009 bounded text path, with `fetchNumber` remaining an i64
capability adapter.
