"""B016 guard: public RPC signatures reject nested records before emission.

Nested records remain useful inside private/server-local implementation code;
the wire codec is intentionally still the flat-record slice.  This test keeps
one valid flat build on disk and checks that the rejected variants cannot
replace its generated files.
"""

from pathlib import Path
import json
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[1]
SUPPORT = ROOT / "examples/server_functions/capabilities.goose"

# This is the stable user-facing guard prefix, rather than an incidental
# parser error from trying to emit a nested codec. The diagnostic tail names
# whether the argument or result must be flattened.
NESTED_GUARD = "nested records are not supported in public server-function signatures"


def run_case(view: Path, shared: Path, server: Path, out: Path):
    return subprocess.run(
        [
            str(ROOT / "scripts/gsxc"),
            str(view),
            "--async-view",
            "--functions",
            str(shared),
            "--server-functions",
            str(server),
            "--support",
            str(SUPPORT),
            "--namespace",
            "server_nested_signature_model",
            "--out",
            str(out),
        ],
        cwd=ROOT,
        capture_output=True,
        text=True,
    )


def output_snapshot(out: Path):
    return {item.name: item.read_bytes() for item in out.iterdir() if item.is_file()}


def assert_nested_rejected(result, server: Path, label: str, tail: str):
    diagnostic = result.stdout + result.stderr
    assert result.returncode != 0, (label, diagnostic)
    assert NESTED_GUARD in diagnostic, (label, diagnostic)
    assert tail in diagnostic, (label, diagnostic)
    assert str(server) in diagnostic, (label, diagnostic)
    # The guard is attached to the declaration, not a later generated codec.
    assert "server.gsx:" in diagnostic, (label, diagnostic)


def main():
    checks = []
    with tempfile.TemporaryDirectory(prefix="gandr-server-nested-signature-") as temp:
        base = Path(temp)
        shared = base / "shared.gsx"
        server = base / "server.gsx"
        view = base / "view.gsx"
        out = base / "out"

        shared.write_text(
            """struct Profile { id:i64, enabled:bool, label:string }
async fn loadScore(id:i64)->i64 { return getScore(id); }
"""
        )
        server.write_text(
            """fn privateValue(id:i64)->i64 { return id + 1; }
server async fn getScore(id:i64)->i64 { return privateValue(id); }
"""
        )
        view.write_text(
            "fn App(){ signal id=17; signal score=loadScore(id); return (<p>{score}</p>); }\n"
        )

        result = run_case(view, shared, server, out)
        assert result.returncode == 0, result.stdout + result.stderr
        before = output_snapshot(out)
        assert before, "valid flat build did not produce output"
        manifest = json.loads((out / "server-functions.json").read_text())
        assert [fn["name"] for fn in manifest["functions"]] == ["getScore"]
        checks.append("valid flat public server signature compiles")

        # A nested public parameter is intentionally unused by the component;
        # rejection must come from signature validation, not call-site typing.
        shared.write_text(
            """struct Address { city:string }
struct Profile { id:i64, address:Address }
async fn loadScore(id:i64)->i64 { return getScore(id); }
"""
        )
        server.write_text(
            """fn privateValue(id:i64)->i64 { return id + 1; }
server async fn getScore(id:i64)->i64 { return privateValue(id); }
server async fn getNested(profile:Profile)->i64 { return profile.id; }
"""
        )
        result = run_case(view, shared, server, out)
        assert_nested_rejected(
            result, server, "nested public parameter", "flatten the argument"
        )
        assert output_snapshot(out) == before
        checks.append("unused nested public parameter is rejected before emission")

        # A nested public result is independently rejected, even though the
        # valid flat endpoint remains available in the same server input.
        server.write_text(
            """fn privateValue(id:i64)->i64 { return id + 1; }
server async fn getScore(id:i64)->i64 { return privateValue(id); }
server async fn getNested(id:i64)->Profile { return Profile{id:id,address:Address{city:"x"}}; }
"""
        )
        result = run_case(view, shared, server, out)
        assert_nested_rejected(
            result, server, "nested public result", "flatten the result"
        )
        assert output_snapshot(out) == before
        checks.append("unused nested public result is rejected before emission")

        # The same nested types are legal implementation details when the
        # public boundary remains flat. This private async helper is unused by
        # the public endpoint, so the check isolates the boundary guard from
        # public codec generation.
        server.write_text(
            """async fn privateNested(value:Profile)->Profile { return value; }
server async fn getScore(id:i64)->i64 { return id + 1; }
"""
        )
        result = run_case(view, shared, server, out)
        assert result.returncode == 0, result.stdout + result.stderr
        assert output_snapshot(out)
        checks.append("nested records remain allowed inside private server implementation")

    print(f"{len(checks)} B016 nested server-signature checks passed")


if __name__ == "__main__":
    main()
