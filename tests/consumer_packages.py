#!/usr/bin/env python3
"""Focused consumer proof for ordinary Goose helper package invalidation."""
from __future__ import annotations

import json
import os
import shutil
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def main() -> None:
    with tempfile.TemporaryDirectory(prefix="gandr-consumer-package-") as raw:
        project = Path(raw) / "app"
        subprocess.run([str(ROOT / "scripts/gandr"), "new", str(project)], cwd=ROOT, check=True,
                       stdout=subprocess.DEVNULL)
        # Keep the reusable package outside src/ to prove the compiler metadata
        # carries the original resolved root through the consumer build.
        external = project / "shared"
        external.mkdir()
        (external / "math.goose").write_text(
            "namespace math;\nfn double(value: i64) -> i64 { return value * 2; }\nfn label(value: const u8[:]) -> u8[>..] { var out: u8[>..] = []; out.append(value); out.append(\"!\"); return out; }\nfn enabled(value: bool) -> bool { return value; }\n"
        )
        app = project / "src/App.gsx"
        app.write_text(app.read_text().replace('import math from "helpers";',
                                                'import math from "../shared";').replace(
                                                    'signal doubled = count * 2;',
                                                    'signal doubled = count * 2;\n    signal label = math::label("ready");\n    signal active = math::enabled(true);').replace(
                                                    'Doubled: {doubled}', 'Doubled: {doubled} · {label} · {active}'))
        env = os.environ.copy()
        env.update({
            "GOOSE_HOME": str(ROOT / ".goose-home"),
            "GANDR_PROJECT_ROOT": str(project),
            "GANDR_REPO_ROOT": str(ROOT),
            "GANDR_GSXC": str(ROOT / "build/gsxc"),
            "GANDR_GOOSE": str(ROOT / ".tools/goose-v2026.6-linux-x64/goose"),
            "GANDR_WASM": str(ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64/bin/goosew"),
            "GANDR_NATIVE_STDLIB": str(ROOT / ".tools/goose-v2026.6-linux-x64/stdlib"),
            "GANDR_WASM_STDLIB": str(ROOT / ".tools/goose-to-wasm-v2026.6-10-linux-x64/stdlib-web"),
            "GANDR_CC": os.environ.get("GOOSE_CC", shutil.which("gcc") or "gcc"),
        })
        tool = ROOT / "build/gandr"
        subprocess.run([str(tool), "check"], cwd=ROOT, env=env, check=True,
                       stdout=subprocess.DEVNULL)
        subprocess.run([str(tool), "build-goose"], cwd=ROOT, env=env, check=True,
                       stdout=subprocess.DEVNULL)
        manifest = json.loads((project / "build/gandr/generated/manifest.json").read_text())
        dependencies = {item["path"] for item in manifest["dependencies"]}
        assert str(external / "math.goose") in dependencies
        packages = {item["path"] for item in manifest["goosePackages"]}
        assert packages == {str(external)}
        first = json.loads((project / "build/gandr/build-report.json").read_text())
        assert [stage["status"] for stage in first["stages"]] == ["built"] * 4
        assert all(stage["reason"] in {"no-cache-marker", "missing-output", "inputs-changed"} for stage in first["stages"])

        (external / "math.goose").write_text(
            "namespace math;\nfn double(value: i64) -> i64 { return value * 3; }\nfn label(value: const u8[:]) -> u8[>..] { var out: u8[>..] = []; out.append(value); out.append(\"!\"); return out; }\nfn enabled(value: bool) -> bool { return value; }\n"
        )
        subprocess.run([str(tool), "check"], cwd=ROOT, env=env, check=True,
                       stdout=subprocess.DEVNULL)
        subprocess.run([str(tool), "build-goose"], cwd=ROOT, env=env, check=True,
                       stdout=subprocess.DEVNULL)
        second = json.loads((project / "build/gandr/build-report.json").read_text())
        assert [stage["status"] for stage in second["stages"]][:3] == ["built"] * 3
        assert all(stage["reason"] == "inputs-changed" for stage in second["stages"][:3])

        # A failed compiler invocation must not publish a success marker over
        # the last good dependency graph. Restore the helper before the next
        # successful build so the following cache assertion remains meaningful.
        marker = project / "build/gandr/cache/gsx"
        marker_before_failure = marker.read_bytes()
        (external / "math.goose").write_text("namespace math; fn broken(\n")
        try:
            subprocess.run([str(tool), "build-goose"], cwd=ROOT, env=env,
                           check=True, stdout=subprocess.DEVNULL,
                           stderr=subprocess.DEVNULL)
        except subprocess.CalledProcessError:
            pass
        else:
            raise AssertionError("invalid imported helper unexpectedly built")
        assert marker.read_bytes() == marker_before_failure
        (external / "math.goose").write_text(
            "namespace math;\nfn double(value: i64) -> i64 { return value * 3; }\nfn label(value: const u8[:]) -> u8[>..] { var out: u8[>..] = []; out.append(value); out.append(\"!\"); return out; }\nfn enabled(value: bool) -> bool { return value; }\n"
        )

        # Adding and then removing an imported package must invalidate the
        # graph on both transitions, rather than inheriting the old closure.
        app_without_extra = app.read_text()
        extra = project / "extra"
        extra.mkdir()
        (extra / "extra.goose").write_text(
            "namespace extra;\nfn value() -> i64 { return 7; }\n"
        )
        app.write_text(app_without_extra.replace(
            'import math from "../shared";',
            'import math from "../shared";\nimport extra from "../extra";'
        ).replace(
            'signal doubled = count * 2;',
            'signal doubled = count * 2;\n    signal extraValue = extra::value();'
        ).replace('Doubled: {doubled}', 'Doubled: {doubled} · {extraValue}'))
        subprocess.run([str(tool), "check"], cwd=ROOT, env=env, check=True,
                       stdout=subprocess.DEVNULL)
        subprocess.run([str(tool), "build-goose"], cwd=ROOT, env=env, check=True,
                       stdout=subprocess.DEVNULL)
        added = json.loads((project / "build/gandr/build-report.json").read_text())
        assert [stage["status"] for stage in added["stages"]][:3] == ["built"] * 3
        app.write_text(app_without_extra)
        subprocess.run([str(tool), "check"], cwd=ROOT, env=env, check=True,
                       stdout=subprocess.DEVNULL)
        subprocess.run([str(tool), "build-goose"], cwd=ROOT, env=env, check=True,
                       stdout=subprocess.DEVNULL)
        removed = json.loads((project / "build/gandr/build-report.json").read_text())
        assert [stage["status"] for stage in removed["stages"]][:3] == ["built"] * 3

        # Run the real GSX compiler through a wrapper that mutates the entry
        # after compilation returns. The fresh-input guard must reject this
        # and preserve the previous successful marker.
        app_before_wrapper = app.read_bytes()
        wrapper = project / "mutating-gsxc.sh"
        wrapper.write_text(
            "#!/bin/sh\nset -eu\n"
            f"{env['GANDR_GSXC']!r} \"$@\"\n"
            "printf '\\n' >> \"$GANDR_PROJECT_ROOT/src/App.gsx\"\n"
        )
        wrapper.chmod(0o755)
        wrapper_env = env.copy()
        wrapper_env["GANDR_GSXC"] = str(wrapper)
        marker_before_wrapper = (project / "build/gandr/cache/gsx").read_bytes()
        try:
            subprocess.run([str(tool), "build-goose"], cwd=ROOT, env=wrapper_env,
                           check=True, stdout=subprocess.DEVNULL,
                           stderr=subprocess.DEVNULL)
        except subprocess.CalledProcessError:
            pass
        else:
            raise AssertionError("compiler wrapper mutation was accepted")
        assert (project / "build/gandr/cache/gsx").read_bytes() == marker_before_wrapper
        app.write_bytes(app_before_wrapper)

        # The fresh manifest now supplies the exact GSX dependency closure.
        # An unrelated source file must not invalidate the entry's stages;
        # imported/package-root edits remain covered above.
        (project / "src/unused.goose").write_text(
            "namespace unused;\nfn untouched(value: i64) -> i64 { return value + 1; }\n"
        )
        subprocess.run([str(tool), "check"], cwd=ROOT, env=env, check=True,
                       stdout=subprocess.DEVNULL)
        subprocess.run([str(tool), "build-goose"], cwd=ROOT, env=env, check=True,
                       stdout=subprocess.DEVNULL)
        unrelated = json.loads((project / "build/gandr/build-report.json").read_text())
        assert [stage["status"] for stage in unrelated["stages"]] == ["reused"] * 4, unrelated["stages"]
        assert all(stage["reason"] == "cache-hit" for stage in unrelated["stages"])
    print("consumer package: pass (external Goose helper, check/build and invalidation)")


if __name__ == "__main__":
    main()
