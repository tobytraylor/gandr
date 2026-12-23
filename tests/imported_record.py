"""Focused admission/rejection checks for imported-record result profiles."""
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]

def reject(package_text: str, app_text: str, marker: str) -> None:
    with tempfile.TemporaryDirectory(dir=ROOT / "build") as raw:
        root = Path(raw); package = root / "helpers"; package.mkdir()
        (package / "metrics.goose").write_text(package_text)
        source = root / "App.gsx"; source.write_text(app_text)
        result = subprocess.run([str(ROOT / "scripts/gsxc"), str(source), "--namespace", "imported_record_negative", "--out", str(root / "out")], cwd=ROOT, text=True, capture_output=True)
        assert result.returncode != 0 and marker in result.stdout + result.stderr, result.stdout + result.stderr

def accept(package_text: str, app_text: str) -> None:
    with tempfile.TemporaryDirectory(dir=ROOT / "build") as raw:
        root = Path(raw); package = root / "helpers"; package.mkdir()
        (package / "metrics.goose").write_text(package_text)
        source = root / "App.gsx"; source.write_text(app_text)
        result = subprocess.run([str(ROOT / "scripts/gsxc"), str(source), "--namespace", "imported_record_nested", "--out", str(root / "out")], cwd=ROOT, text=True, capture_output=True)
        assert result.returncode == 0, result.stdout + result.stderr

reject("namespace metrics; struct Summary { text: string } fn summarize(value:i64)->Summary { return Summary { text: \"x\" }; }\n", 'import metrics from "helpers"; fn App(){ signal s=metrics::summarize(1); return <p>{s.text}</p>; }', "imported records support only i64")
accept("namespace metrics; struct Inner { value:i64 } struct Summary { inner:Inner } fn summarize(value:i64)->Summary { return Summary { inner:Inner { value:value } }; }\n", 'import metrics from "helpers"; fn App(){ signal s=metrics::summarize(1); return <p>{s.inner.value}</p>; }')
reject("namespace metrics; struct Summary { total:i64, positive:bool } fn summarize(value:i64)->Summary { return Summary { total:value, positive:true }; }\n", 'import metrics from "helpers"; struct Summary { total:i64, positive:bool } fn View(value:Summary){ return <p>{value.total}</p>; } fn App(){ signal s=metrics::summarize(1); return <View value={s}/>; }', "component prop type does not match")

with tempfile.TemporaryDirectory(dir=ROOT / "build") as raw:
    root = Path(raw); (root / "helpers").mkdir(); (root / "other").mkdir()
    (root / "helpers/metrics.goose").write_text("namespace metrics; struct Summary { total:i64, positive:bool } fn make(value:i64)->Summary { return Summary { total:value, positive:true }; }\n")
    (root / "other/other.goose").write_text("namespace other; struct Summary { total:i64, positive:bool } fn consume(value:Summary)->i64 { return value.total; }\n")
    source = root / "App.gsx"
    source.write_text('import metrics from "helpers"; import other from "other"; fn App(){ signal s=metrics::make(1); signal n=other::consume(s); return <p>{n}</p>; }\n')
    result = subprocess.run([str(ROOT / "scripts/gsxc"), str(source), "--namespace", "imported_record_nominal_negative", "--out", str(root / "out")], cwd=ROOT, text=True, capture_output=True)
    assert result.returncode != 0 and "argument type does not match" in result.stdout + result.stderr, result.stdout + result.stderr
    print("PASS imported record arguments reject same-shaped foreign nominal type")
print("PASS imported record result accepts bounded nested schema and rejects unsupported string schema")
