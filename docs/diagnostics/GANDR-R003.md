# GANDR-R003: read-only reactive values

Props and derived signals are read-only. Write to the owning source signal or
provide an explicit writable callback/property.

Bad:

```gsx {"id":"diagnostic-r003-bad","mode":"reject","diagnostic":"GANDR-R003"}
fn App() {
    signal count = 0;
    signal doubled = count * 2;
    return (<button onClick={() => doubled++}>Go</button>);
}
```

Correct:

```gsx {"id":"diagnostic-r003-correct","mode":"compile"}
fn App() {
    signal count = 0;
    signal doubled = count * 2;
    return (<button onClick={() => count++}>Go</button>);
}
```
