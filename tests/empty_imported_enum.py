#!/usr/bin/env python3
from __future__ import annotations
import os
import json
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
GSXC = Path(os.environ.get("GANDR_GSXC", ROOT / "scripts" / "gsxc"))
SUPPORT = ROOT / "examples" / "async" / "capabilities.goose"

def run(*args: str) -> subprocess.CompletedProcess[str]:
    return subprocess.run([str(GSXC), *args], cwd=ROOT, text=True,
                          capture_output=True, env=os.environ.copy(),
                          check=False)

def snapshot(root: Path) -> dict[str, bytes]:
    return {str(p.relative_to(root)): p.read_bytes()
            for p in root.rglob("*") if p.is_file()}

def main() -> None:
    with tempfile.TemporaryDirectory(prefix="gandr-empty-enum-") as raw:
        work = Path(raw)
        good = work / "Good.gsx"
        good.write_text(
            "extern async fn fetchNumber(id:i64)->i64;\n"
            "async fn App(id:i64)->i64 { let value=await fetchNumber(id); return value; }\n",
            encoding="utf-8")
        out = work / "out"
        result = run(str(good), "--async", "--support", str(SUPPORT), "--out", str(out))
        assert result.returncode == 0, result.stdout + result.stderr
        before = snapshot(out)

        (work / "helpers.goose").write_text(
            "namespace empty;\nenum Empty {}\n"
            "struct Wrapper { value:Empty }\n"
            "fn take(value:Empty)->i64 { return 0; }\n", encoding="utf-8")
        bad = work / "Bad.gsx"
        bad.write_text(
            'import empty from "./helpers";\n'
            "extern async fn fetchNumber(id:i64)->i64;\n"
            "async fn App(id:i64)->i64 { let value=await fetchNumber(id); return value; }\n",
            encoding="utf-8")
        result = run(str(bad), "--async", "--support", str(SUPPORT), "--out", str(out), "--diagnostics", "json")
        text = result.stdout + result.stderr
        assert result.returncode != 0, text
        assert not result.stderr, text
        diagnostic = json.loads(result.stdout)
        assert diagnostic["code"] == "GANDR-M004", diagnostic
        assert diagnostic["help"] == {"path": "docs/diagnostics/GANDR-M004.md"}, diagnostic
        assert diagnostic["message"] == "empty imported enum cannot be used in an async, async-view or action signature", diagnostic
        assert diagnostic["location"] == {"file": str(work / "helpers.goose"), "line": 4, "column": 15, "columnUnit": "unicode-codepoint"}, diagnostic
        assert "declare at least one enum member" in diagnostic["hint"], diagnostic
        assert snapshot(out) == before

        (work / "record_helpers.goose").write_text(
            "namespace nested;\nenum Empty {}\n"
            "struct Wrapper { value:Empty }\n"
            "fn take(value:Wrapper)->i64 { return 0; }\n", encoding="utf-8")
        record_bad = work / "RecordBad.gsx"
        record_bad.write_text(
            'import nested from "./record_helpers";\n'
            "extern async fn fetchNumber(id:i64)->i64;\n"
            "async fn App(id:i64)->i64 { let value=await fetchNumber(id); return value; }\n",
            encoding="utf-8")
        result = run(str(record_bad), "--async", "--support", str(SUPPORT), "--out", str(out), "--diagnostics", "json")
        text = result.stdout + result.stderr
        assert result.returncode != 0 and not result.stderr, text
        diagnostic = json.loads(result.stdout)
        assert diagnostic["code"] == "GANDR-M004", diagnostic
        assert diagnostic["help"] == {"path": "docs/diagnostics/GANDR-M004.md"}, diagnostic
        assert diagnostic["message"] == "imported record contains an empty enum and cannot be used in an async, async-view or action signature", diagnostic
        assert diagnostic["location"] == {"file": str(work / "record_helpers.goose"), "line": 4, "column": 15, "columnUnit": "unicode-codepoint"}, diagnostic
        assert snapshot(out) == before

        inline = work / "Inline.gsx"
        inline.write_text(
            "enum Empty {}\n"
            "extern async fn fetchNumber(id:i64)->i64;\n"
            "async fn App(id:i64)->i64 { let value=await fetchNumber(id); return value; }\n",
            encoding="utf-8")
        inline_out = work / "inline-out"
        result = run(str(inline), "--async", "--support", str(SUPPORT), "--out", str(inline_out))
        assert result.returncode == 0, result.stdout + result.stderr
        generated = "\n".join(p.read_text(encoding="utf-8", errors="replace")
                               for p in inline_out.rglob("*.goose"))
        assert "false" in generated and "!()" not in generated
        conformance = inline_out / "conformance.goose"
        conformance.write_text(
            'import std;\n'
            f'import async_tasks from "{ROOT / "packages" / "runtime" / "tasks"}";\n'
            "import solid_model;\n"
            'fn main() { var model=solid_model::begin(7); var encoded:u8[>..]=[];\n'
            'if solid_model::encode_result(encoded,model,1) { print(encoded); } else { print("encode-failed"); } }\n',
            encoding="utf-8")
        native_out = inline_out / "native-smoke"
        native = subprocess.run(
            [str(ROOT / "scripts" / "goose"), "build", "--debug", "-o",
             str(native_out), str(conformance)],
            cwd=ROOT, text=True, capture_output=True, check=False)
        assert native.returncode == 0, native.stdout + native.stderr
        executed = subprocess.run([str(native_out)], cwd=ROOT, text=True,
                                  capture_output=True, check=False)
        assert executed.returncode == 0, executed.stdout + executed.stderr
        assert "encode-failed" not in executed.stdout

        (work / "enum_only_helpers.goose").write_text(
            "namespace empty;\nenum Empty {}\n", encoding="utf-8")
        enum_only = work / "EnumOnly.gsx"
        enum_only.write_text(
            'import empty from "./enum_only_helpers";\n'
            "extern async fn fetchNumber(id:i64)->i64;\n"
            "async fn App(id:i64)->i64 { let value=await fetchNumber(id); return value; }\n",
            encoding="utf-8")
        result = run(str(enum_only), "--async", "--support", str(SUPPORT),
                     "--out", str(work / "enum-only-out"))
        assert result.returncode == 0, result.stdout + result.stderr

    print("PASS empty imported enum signature guard and unused metadata")

if __name__ == "__main__":
    main()
