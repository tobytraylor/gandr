#!/usr/bin/env python3
"""Focused draft/member/index feedback, with a valid generated-output control."""
from pathlib import Path
import hashlib
import json
import os
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = Path(os.environ.get("GANDR_DRAFT_DIAGNOSTICS_OUT", ROOT / "build/draft-diagnostics")).resolve()
OUT.mkdir(parents=True, exist_ok=True)
GENERATED = OUT / "generated"
ENV = {**os.environ, "GANDR_REPO_ROOT": str(ROOT), "GANDR_PROJECT_ROOT": str(ROOT)}
COMPILER = ROOT / "scripts/gsxc"
VALID = '''struct Address { visits:i64, active:bool }
struct User { address:Address }
fn App() {
 signal user=User { address:Address { visits:1, active:false } };
 signal users=[User { address:Address { visits:2, active:true } }];
 signal selected=0;
 return <main title="é 🪿"><p>{users[selected].address.visits}:{user.address.active}</p>
 <button onClick={() => update(user) { draft => draft.address.visits += 1; draft.address.active = true; }}>Edit</button>
 <button onClick={() => update(users) { draft => draft[selected].address.visits = 3; }}>Edit row</button></main>;
}
'''


def compile_case(name, text):
    source = OUT / (name + ".gsx")
    source.write_bytes(text.replace("\n", "\r\n").encode())
    result = subprocess.run([str(COMPILER), str(source), "--out", str(GENERATED),
                             "--namespace", "draft_feedback", "--diagnostics", "json"],
                            cwd=ROOT, env=ENV, text=True, capture_output=True, timeout=120)
    return source, result


def snapshot():
    return {str(p.relative_to(GENERATED)): hashlib.sha256(p.read_bytes()).hexdigest()
            for p in GENERATED.rglob("*") if p.is_file()}


_, accepted = compile_case("valid", VALID)
assert accepted.returncode == 0, accepted.stdout + accepted.stderr
COMPILER = ROOT / "build/gsxc"
before = snapshot()
assert before
(OUT / "tags.goose").write_text("namespace tags; enum Mode { first, second }\n")
cases = [
    ("unknown-source", VALID.replace("update(user)", "update(missing)"), "missing)",
     "unknown update source missing"),
    ("readonly-source", VALID.replace("signal user=", "signal owner=").replace(" signal users=", " signal user=owner;\n signal users="), "user)",
     "update currently requires a writable record or bounded record-list signal"),
    ("missing-draft-field", VALID.replace("draft.address.visits +=", "draft.address.missing +="), "missing +=",
     "unknown record field Address.missing; available fields: visits, active"),
    ("draft-scalar-member", VALID.replace("draft.address.visits += 1", "draft.address.visits.missing = 1"), "missing =",
     "field access requires a record; received i64"),
    ("draft-value-type", VALID.replace("draft.address.active = true", "draft.address.active = 1"), "1; }}>Edit",
     "update field active requires bool; received i64"),
    ("draft-index-type", VALID.replace("draft[selected]", "draft[false]"), "false]",
     "list draft indexes require i64; received bool"),
    ("index-type", VALID.replace("users[selected]", "users[true]"), "true]",
     "indexing requires an i64 index; received bool"),
    ("scalar-member", VALID.replace("{user.address.active}", "{user.address.visits.missing}"), "missing}",
     "field access requires a record; received i64"),
    ("enum-index", 'import tags from "./tags.goose";\nfn App() { signal mode=tags::Mode.first; return <p title="é 🪿">{mode[0]}</p>; }\n', "mode[0]",
     "indexing requires a record collection; received tags::Mode"),
]
records = {}
for name, text, anchor, message in cases:
    source, result = compile_case(name, text)
    assert result.returncode == 1 and not result.stderr, result.stdout + result.stderr
    record = json.loads(result.stdout)
    assert record["code"] is None and record["message"] == message, record
    offset = text.index(anchor)
    line = text[:offset].count("\n") + 1
    column = len(text[:offset].rsplit("\n", 1)[-1]) + 1
    assert record["location"] == {"file": str(source), "line": line, "column": column,
                                  "columnUnit": "unicode-codepoint"}, record
    assert record["excerpt"]["caretColumn"] == column, record
    assert snapshot() == before, name
    assert source.read_bytes() == text.replace("\n", "\r\n").encode(), name
    records[name] = record
(OUT / "diagnostics.json").write_text(json.dumps(records, indent=2) + "\n")
print("PASS draft authority/fields/types and member/index diagnostic feedback")
