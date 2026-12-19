#!/usr/bin/env python3
"""Native runtime checks for the Goose-written B295 template copier."""
from pathlib import Path
import subprocess
import tempfile
import os

ROOT = Path(__file__).resolve().parents[1]
GOOSE = ROOT / ".tools/goose-v2026.6-linux-x64/goose"
STDLIB = ROOT / ".tools/goose-v2026.6-linux-x64/stdlib"

HARNESS = r'''import scaffolding from "{tools}";
import std;
import os;

fn main() {{
    let argv = args();
    assert(argv.len == 4);
    var source: u8[>..] = []; source.append(argv[1]);
    var destination: u8[>..] = []; destination.append(argv[2]);
    assert(scaffolding::copy_template(argv[3], source, destination));
}}
'''


def main():
    with tempfile.TemporaryDirectory(prefix="gandr-scaffolding-") as scratch:
        root = Path(scratch)
        harness = root / "harness.goose"
        harness.write_text(HARNESS.format(tools=(ROOT / "tools").as_posix()))
        binary = root / "harness"
        env = os.environ.copy()
        env["GOOSE_HOME"] = str(root / "goose-home")
        subprocess.run([
            str(GOOSE), "build", "--debug", "--stdlib", str(STDLIB),
            "-o", str(binary), str(harness)
        ], cwd=ROOT, check=True, capture_output=True, text=True, env=env)

        source = ROOT / "templates/filesystem-site"
        destination = root / "site with spaces"
        subprocess.run([
            str(binary), str(source), str(destination), "filesystem-site"
        ], check=True, capture_output=True, text=True)
        expected = sorted(
            p.relative_to(source).as_posix() for p in source.rglob("*")
            if p.is_file()
        )
        actual = sorted(
            p.relative_to(destination).as_posix() for p in destination.rglob("*")
            if p.is_file()
        )
        assert actual == expected
        for relative in expected:
            assert (destination / relative).read_bytes() == (source / relative).read_bytes()

        unknown = root / "unknown"
        failed = subprocess.run([
            str(binary), str(source), str(unknown), "not-a-template"
        ], check=False, capture_output=True, text=True)
        assert failed.returncode != 0 and not unknown.exists()

        occupied = root / "occupied"
        occupied.mkdir()
        sentinel = occupied / "keep.txt"
        sentinel.write_text("unchanged\n")
        failed = subprocess.run([
            str(binary), str(source), str(occupied), "filesystem-site"
        ], check=False, capture_output=True, text=True)
        assert failed.returncode != 0
        assert sentinel.read_text() == "unchanged\n"
        assert sorted(p.relative_to(occupied).as_posix() for p in occupied.rglob("*")) == ["keep.txt"]

        # Exercise the public source-checkout launcher for both canonical
        # selections. The build path is intentionally bounded to the minimal
        # profile; filesystem-site is verified as a source tree above.
        cli_env = os.environ.copy()
        cli_env["GOOSE_HOME"] = str(root / "cli-goose-home")
        minimal_project = root / "cli-minimal"
        created = subprocess.run([
            str(ROOT / "scripts/gandr"), "new", str(minimal_project),
            "--template", "minimal"
        ], cwd=ROOT, env=cli_env, capture_output=True, text=True)
        assert created.returncode == 0, created.stderr
        checked = subprocess.run([
            str(ROOT / "scripts/gandr"), "check", str(minimal_project)
        ], cwd=ROOT, env=cli_env, capture_output=True, text=True)
        assert checked.returncode == 0, checked.stderr + checked.stdout
        built = subprocess.run([
            str(ROOT / "scripts/gandr"), "build", str(minimal_project)
        ], cwd=ROOT, env=cli_env, capture_output=True, text=True)
        assert built.returncode == 0, built.stderr + built.stdout
        assert (minimal_project / "src/App.gsx").is_file()
        assert (minimal_project / "build/gandr/native").is_file()

        site_project = root / "cli-site"
        created = subprocess.run([
            str(ROOT / "scripts/gandr"), "new", str(site_project),
            "--template=filesystem-site"
        ], cwd=ROOT, env=cli_env, capture_output=True, text=True)
        assert created.returncode == 0, created.stderr
        assert (site_project / "routes/blog/(blog).gsx").is_file()
        assert (site_project / "routes/learn/article/(article).md").is_file()

        ui_project = root / "cli-ui"
        created = subprocess.run([
            str(ROOT / "scripts/gandr"), "new", str(ui_project),
            "--template=minimal", "--with=ui"
        ], cwd=ROOT, env=cli_env, capture_output=True, text=True)
        assert created.returncode == 0, created.stderr
        assert (ui_project / "src/ui.gsx").is_file()
        checked = subprocess.run([
            str(ROOT / "scripts/gandr"), "check", str(ui_project)
        ], cwd=ROOT, env=cli_env, capture_output=True, text=True)
        assert checked.returncode == 0, checked.stderr + checked.stdout
        built = subprocess.run([
            str(ROOT / "scripts/gandr"), "build", str(ui_project)
        ], cwd=ROOT, env=cli_env, capture_output=True, text=True)
        assert built.returncode == 0, built.stderr + built.stdout

    print("scaffolding runtime checks passed")


if __name__ == "__main__":
    main()
