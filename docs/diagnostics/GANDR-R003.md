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

The compiler points `GANDR-R003` at the authored write target, including when
the target is in an included component. The CLI reports the exact source file,
Unicode-codepoint column and excerpt; rejected output is left unchanged. This
does not make props or derived values writable.

Correct:

```gsx {"id":"diagnostic-r003-correct","mode":"compile"}
fn App() {
    signal count = 0;
    signal doubled = count * 2;
    return (<button onClick={() => count++}>Go</button>);
}
```
