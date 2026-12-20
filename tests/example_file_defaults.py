#!/usr/bin/env python3
"""Verify the generated project-file view chooses a useful initial layout."""
from pathlib import Path
import re
import subprocess

ROOT = Path(__file__).resolve().parents[1]
GENERATED = ROOT / "build/site-examples/examples.gsx"

subprocess.run([str(ROOT / "scripts/gsexamples"), "--bootstrap"], cwd=ROOT, check=True)
source = GENERATED.read_text()

def player(component: str) -> str:
    match = re.search(
        rf"fn {re.escape(component)}Player\(\) \{{ ([^\n]+)",
        source,
    )
    assert match, f"missing generated player for {component}"
    return match.group(1)

# This project has files in helpers/ and helpers/detail/, so it should open in
# the tree view. ServerEnums keeps all of its files in one folder, so the
# compact list is the better default.
tree = player("ExampleTransitiveHelpers")
flat = player("ExampleServerEnums")
assert "signal fileTree=true;" in tree
assert '>List</button>' in tree and '>Tree</button>' in tree
assert "signal sourceFile=0;" in flat
assert "fileTree" not in flat
assert 'example-file-view' not in flat
assert '>List</button>' not in flat and '>Tree</button>' not in flat
assert 'class="example-file-list"' in flat
assert 'example-file-tree' not in flat

# Multiple directories retain both controls; a flat example has neither.
assert source.count('>List</button>') >= 2
assert source.count('>Tree</button>') >= 2
print("project-file view defaults passed")
