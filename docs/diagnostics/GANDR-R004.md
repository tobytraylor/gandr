# GANDR-R004: wrap an external async capability

An async-view signal starts a defined `async fn`. An `extern async fn`
declares a capability that an ordinary async function can invoke. When a signal
calls the external capability directly, the diagnostic points at that call.

In the `--functions` input, define a wrapper around the declared capability.

```gsx {"id":"r004-wrapper","mode":"skip","reason":"Function input uses the async-view profile and a separate capability adapter."}
extern async fn fetchNumber(id: i64) -> i64;

async fn readMetric(id: i64) -> i64 {
    return fetchNumber(id);
}
```

Call the defined function from the signal in the view.

```gsx {"id":"r004-view","mode":"skip","reason":"View requires the companion function input and capability adapter."}
fn App() {
    signal id = 1;
    signal result = readMetric(id);
    return <p>{result}</p>;
}
```

The wrapper keeps the signal's declared result and repeats the read when its
tracked argument changes. See the landing page's `CoherentDashboard.gsx` and
`CoherentDashboardFunctions.gsx` for the same pattern with several reads.
