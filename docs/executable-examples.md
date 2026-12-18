# Executable documentation examples

This is a small, checked introduction to Goose and GSX. The checker reads the
code printed here directly. Each example names its verification mode; an
`output` fence asserts exact UTF-8 stdout, including the final newline.

## Ordinary Goose

Goose supplies familiar functions and compiler-managed memory. This complete
program is built and run natively:

```goose {"id":"guide-goose-values","mode":"run"}
import std;
fn main() {
    let count = 21;
    print(count * 2);
}
```

```output
42
```

A snippet can declare its setup explicitly instead of repeating the entry point:

```goose {"id":"guide-goose-context","mode":"run","prefix":"import std;\nfn main() {\n","suffix":"}\n","stdout":"hello, Gandr\n"}
print("hello, Gandr");
```

## A signal-native component

This actual GSX component is transpiled, compiled into a native renderer and
compiled to browser Wasm. Compilation does not establish browser interaction
behavior; the capability explorer supplies separate live examples and UI tests.

```gsx {"id":"guide-gsx-counter","mode":"compile"}
fn App() {
    signal count = 0;
    signal doubled = count * 2;
    return (
        <button onClick={() => count++}>
            {count} · {doubled}
        </button>
    );
}
```

A run case can assert the native renderer's exact initial HTML:

```gsx {"id":"guide-gsx-html","mode":"run","stdout":"<p data-gs-node=\"0\">Hello</p>"}
fn App() { return (<p>Hello</p>); }
```

## Deliberate compiler rejection

A typo in an identifier must fail with the intended diagnostic:

```gsx {"id":"guide-gsx-rejection","mode":"reject","diagnostic":"unknown"}
fn App() { return (<p>{missing}</p>); }
```

## Clearly labeled design sketches

A future feature can appear in documentation only with an explicit reason for
skipping verification. This is not implemented Gandr syntax:

```gsx {"id":"guide-from-design","mode":"skip","reason":"Typed inherited component inputs are a design decision; compiler lowering is not implemented."}
component Price(amount: Money) from (pricing: MoneyFormatter) {
    return (<span>{pricing.format(amount)}</span>);
}
```

The runner also extracts fenced examples from the actual documentation comments
in `examples/documentation/Samples.goose`. Website code views are generated from
`website/snippets/` by the Goose tool. The same Counter source supplies the live
landing counter and the documentation's code view. `docs/examples.json` declares
verification modes and any explicit setup; it does not copy the source code.

The website build runs verification before publishing generated snippet components.
A failed check stops the build. Browser interaction assertions remain separate
from native execution and Wasm compilation.
