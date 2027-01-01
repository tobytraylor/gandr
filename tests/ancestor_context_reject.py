#!/usr/bin/env python3
"""Missing/incompatible ancestor context values must be rejected."""
from pathlib import Path
import os, subprocess, tempfile

ROOT = Path(__file__).resolve().parents[1]
env = {**os.environ, "GANDR_REPO_ROOT": str(ROOT), "GANDR_PROJECT_ROOT": str(ROOT)}
cases = {
    "missing": "fn Child() from (locale: i64) { return <p>{locale}</p>; }\nfn App() { return <Child />; }\n",
    "incompatible": "fn Provider(value: bool, children: Children) { return <>{children}</>; }\nfn Child() from (value: i64) { return <p>{value}</p>; }\nfn App() { return <Provider value={true}><Child /></Provider>; }\n",
    "incompatible_nearest": (
        "fn Outer(value: i64, children: Children) { return <>{children}</>; }\n"
        "fn Inner(value: bool, children: Children) { return <>{children}</>; }\n"
        "fn Child() from (value: i64) { return <p>{value}</p>; }\n"
        "fn App() { return <Outer value={7}><Inner value={true}><Child /></Inner></Outer>; }\n"
    ),
    "readonly": "fn Provider(value: i64, children: Children) { return <>{children}</>; }\nfn Child() from (value: i64) { return <button onClick={() => value = 3}>Set</button>; }\nfn App() { signal value = 1; return <Provider value={value}><Child /></Provider>; }\n",
    "duplicate": "fn Child(value: i64) from (value: i64) { return <p>{value}</p>; }\nfn App() { return <Child value={1} />; }\n",
    "duplicate_callback_prop": (
        "fn Child<value: fn()>() from (value: i64) { return <p>{value}</p>; }\n"
        "fn App() { return <Child />; }\n"
    ),
    "lexical_only": "fn Child() from (locale: i64) { return <p>{locale}</p>; }\nfn App() { let locale = 4; return <Child />; }\n",
}
for name, source in cases.items():
    with tempfile.TemporaryDirectory(prefix="gandr-context-") as tmp:
        path = Path(tmp) / f"{name}.gsx"
        path.write_text(source)
        result = subprocess.run([str(ROOT / "scripts/gsxc"), str(path), "--namespace", f"context_{name}", "--out", str(Path(tmp) / "out")], cwd=ROOT, env=env, text=True, capture_output=True)
        assert result.returncode != 0, (name, result.stdout, result.stderr)
        assert "context" in result.stderr.lower(), (name, result.stderr)
        if name == "incompatible_nearest":
            assert "Child.value expects i64, received bool" in result.stderr, result.stderr
        if name == "duplicate_callback_prop":
            column = source.index("value: i64") + 1
            assert (
                f"{path}:1:{column}: context value duplicates component prop value"
                in result.stderr
            ), result.stderr
print("PASS missing and incompatible ancestor context values reject")
