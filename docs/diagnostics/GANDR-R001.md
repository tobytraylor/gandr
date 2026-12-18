# GANDR-R001: signal reads are bare

Signals are first-class values. Read one by its name; do not call it as a
getter.

Bad:

```gsx {"id":"diagnostic-r001-bad","mode":"reject","diagnostic":"GANDR-R001"}
fn App() {
    signal count = 0;
    return (<p>{count()}</p>);
}
```

Correct:

```gsx {"id":"diagnostic-r001-correct","mode":"compile"}
fn App() {
    signal count = 0;
    return (<p>{count}</p>);
}
```
