"""Focused diagnostics for the local flat-record argument profile."""
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]

with tempfile.TemporaryDirectory(prefix="gandr-record-args-") as directory:
    work = Path(directory)
    (work / "Component.gsx").write_text("fn App(){ return <p>ok</p>; }\n")
    (work / "Functions.gsx").write_text(
        "struct Request { id:i64, name:string, active:bool }\n"
    )
    (work / "support.goose").write_text("")
    (work / "Server.gsx").write_text(
        "server async fn bad(request: Request)->i64 { return request.id; }\n"
    )
    result = subprocess.run(
        [
            str(ROOT / "scripts/gsxc"),
            str(work / "Component.gsx"),
            "--async-view",
            "--functions",
            str(work / "Functions.gsx"),
            "--server-functions",
            str(work / "Server.gsx"),
            "--support",
            str(work / "support.goose"),
            "--namespace",
            "record_args_diagnostic",
            "--out",
            str(work / "out"),
        ],
        cwd=ROOT,
        text=True,
        capture_output=True,
    )
    assert result.returncode != 0
    assert "server async record parameters are not implemented" in result.stderr
    print("PASS server record parameters produce the explicit unsupported diagnostic")

    (work / "Server.gsx").write_text("")
    (work / "Functions.gsx").write_text(
        "struct Request { id:i64, name:string, active:bool }\n"
        "fn getId(request: Request)->i64 { return request.id; }\n"
        "async fn readRequest(request: Request)->i64 { return getId(request); }\n"
    )
    result = subprocess.run(
        [
            str(ROOT / "scripts/gsxc"), str(work / "Component.gsx"),
            "--async-view", "--functions", str(work / "Functions.gsx"),
            "--support", str(work / "support.goose"),
            "--namespace", "record_args_helper_diagnostic", "--out", str(work / "out2"),
        ], cwd=ROOT, text=True, capture_output=True,
    )
    assert result.returncode != 0
    assert "record parameters require an async function" in result.stderr
    print("PASS synchronous record helper parameters produce the explicit unsupported diagnostic")
