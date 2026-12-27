# GANDR-R001: signal reads are bare

Signals are first-class values. Read one by its name; do not call it as a
getter.

The diagnostic points at the called signal name, including in an included
component. JSON locations use one-based Unicode-codepoint columns; the editor
converts these to UTF-16 positions and retains the included-file location.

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
