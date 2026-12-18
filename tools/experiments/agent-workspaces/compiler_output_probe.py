#!/usr/bin/env python3
"""Probe the installed compilers' output isolation; no framework source edits."""

import hashlib
import json
import os
from pathlib import Path
import subprocess


ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT / "build/agent-workspaces/compiler-output-probe"
NATIVE = ROOT / ".tools/goose-v2026.5-linux-x64/goose"
WASM = ROOT / ".tools/goose-to-wasm-v2026.5-2-linux-x64/bin/goosew"
WASM_STD = ROOT / ".tools/goose-to-wasm-v2026.5-2-linux-x64/stdlib-web"


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    if OUT.exists():
        raise SystemExit(f"preserve prior evidence: choose a fresh output directory: {OUT}")
    OUT.mkdir(parents=True)
    source = OUT / "source"
    source.mkdir()
    entry = source / "main.goose"
    helper = source / "helper.goose"
    entry.write_text("import std;\nimport .helper;\nfn main() { print(value()); }\n")
    commands = []

    def run(label, argv, home=None):
        env = os.environ.copy()
        if home:
            env["GOOSE_HOME"] = str(home)
        result = subprocess.run([str(x) for x in argv], cwd=source, env=env,
                                text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        (OUT / f"{label}.log").write_text(result.stdout)
        commands.append({"label": label, "argv": [str(x) for x in argv],
                         "gooseHome": str(home) if home else None, "exit": result.returncode})
        if result.returncode:
            raise RuntimeError(f"{label} failed; see {OUT / (label + '.log')}")
        return result.stdout

    def native(label, value, home):
        helper.write_text(f"fn value() -> i64 {{ return {value}; }}\n")
        executable = OUT / label
        run(label, [NATIVE, "build", "--debug", "-o", executable, entry], home)
        assert run(label + "-run", [executable]).strip() == str(value)
        generated = sorted(home.glob("build/prog/*/*.c"))
        assert len(generated) == 1, generated
        return {"exe": str(executable), "exeSha256": sha(executable),
                "generatedC": str(generated[0]), "generatedCSha256": sha(generated[0])}

    shared_home = OUT / "shared-home"
    a = native("native-a", 11, shared_home)
    b = native("native-b", 22, shared_home)
    assert a["generatedC"] == b["generatedC"]
    assert a["generatedCSha256"] != b["generatedCSha256"]
    assert run("old-native-a-still-11", [OUT / "native-a"]).strip() == "11"
    rebuilt_a = native("native-a-recompiled", 22, shared_home)
    private_a = native("native-private-a", 11, OUT / "home-a")
    private_b = native("native-private-b", 22, OUT / "home-b")
    assert private_a["generatedC"] != private_b["generatedC"]
    assert sha(Path(private_a["generatedC"])) == private_a["generatedCSha256"]

    cache = OUT / "wasm-cache"
    cache.mkdir()

    def wasm(label, value):
        helper.write_text(f"fn value() -> i64 {{ return {value}; }}\n")
        output = OUT / f"{label}.wasm"
        stats = OUT / f"{label}.json"
        run(label, [WASM, entry, "--stdlib", WASM_STD, "-O2", "--cache-dir", cache,
                    "--wasm-stats", stats, "-o", output])
        assert output.read_bytes()[:8] == b"\0asm\1\0\0\0"
        return {"wasm": str(output), "sha256": sha(output), "stats": json.loads(stats.read_text())}

    wa = wasm("wasm-first", 11)
    hit = wasm("wasm-unchanged", 11)
    wb = wasm("wasm-helper-changed", 22)
    assert hit["stats"].get("cache_hit") is True
    assert wa["sha256"] == hit["sha256"]
    assert wb["sha256"] != wa["sha256"]
    assert wb["stats"].get("cache_hit") is not True
    report = {"nativeVersion": run("native-version", [NATIVE, "--version"]).strip(),
              "wasmVersion": run("wasm-version", [WASM, "--version"]).strip(),
              "native": [a, b, rebuilt_a, private_a, private_b], "wasm": [wa, hit, wb],
              "commands": commands, "listenerStarted": False,
              "conclusions": {
                  "distinctExecutablePathsShareIntermediatesWhenGooseHomeShared": True,
                  "privateGooseHomesSeparateIntermediates": True,
                  "nativeRecompileReadsChangedDependency": True,
                  "wasmCacheInvalidatesChangedDependency": True,
                  "existingBinariesRemainUsable": True,
                  "cachedDependencySnapshotProvided": False}}
    (OUT / "report.json").write_text(json.dumps(report, indent=2) + "\n")
    print(json.dumps({"report": str(OUT / "report.json"), "conclusions": report["conclusions"]}))


if __name__ == "__main__":
    main()
