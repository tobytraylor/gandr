#!/usr/bin/env python3
"""Verify the generated project-file view chooses a useful initial layout."""
from pathlib import Path
import re
import subprocess

ROOT = Path(__file__).resolve().parents[1]
GENERATED = ROOT / "build/site-examples/examples.gsx"

subprocess.run([str(ROOT / "scripts/gsexamples"), "--bootstrap"], cwd=ROOT, check=True)
source = GENERATED.read_text()

def player_default(component: str) -> str:
    match = re.search(
        rf"fn {re.escape(component)}Player\(\) \{{ signal sourceFile=0;signal fileTree=(true|false);",
        source,
    )
    assert match, f"missing generated player for {component}"
    return match.group(1)

# This project has files in helpers/ and helpers/detail/, so it should open in
# the tree view. ServerEnums keeps all of its files in one folder, so the
# compact list is the better default.
assert player_default("ExampleTransitiveHelpers") == "true"
assert player_default("ExampleServerEnums") == "false"

# The generated explorer must retain both explicit view controls; the default
# is only an initial state, not a removal of the user's ability to switch.
assert source.count('>List</button>') >= 2
assert source.count('>Tree</button>') >= 2
print("project-file view defaults passed")
