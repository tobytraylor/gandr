#!/usr/bin/env python3
"""Supported text helper typing, without relaxing synchronous call barriers."""
from pathlib import Path
import json
import os
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'build/async-helpers/cli'
OUT.mkdir(parents=True, exist_ok=True)
cases = [
    ('return-type', 'fn name() -> string { return 1; } async fn App(id:i64)->string { return name(); }',
     'synchronous helper return type does not match'),
    ('record-result', 'struct User { id:i64 } fn user()->User { return User { id:1 }; } async fn App(id:i64)->i64 { return id; }',
     'synchronous helpers return i64, bool, bounded string or a fieldless enum'),
    ('async-inside-sync', 'async fn text(id:i64)->string { return "Ada"; } fn name(id:i64)->string { return text(id); } async fn App(id:i64)->string { return name(id); }',
     'synchronous helpers cannot start or consume async operations'),
    ('duplicate-local', 'fn value(id:i64)->i64 { let next=id+1; let next=id+2; return next; } async fn App(id:i64)->i64 { return value(id); }',
     'duplicate async local'),
    ('await-local', 'fn value(id:i64)->i64 { let next=await id; return next; } async fn App(id:i64)->i64 { return value(id); }',
     'synchronous helpers support pure let'),
    ('branch-return', 'fn value(id:i64)->i64 { if id>0 { return id; } } async fn App(id:i64)->i64 { return value(id); }',
     'every synchronous helper path must return'),
    ('branch-scope', 'fn value(id:i64)->i64 { if id>0 { let scoped=id; } return scoped; } async fn App(id:i64)->i64 { return value(id); }',
     'unknown async binding'),
    ('branch-type', 'fn value(id:i64)->i64 { if id { return 1; } else { return 0; } } async fn App(id:i64)->i64 { return value(id); }',
     'synchronous helper if condition requires bool'),
]
checks = []
for name, source, diagnostic in cases:
    path = OUT / (name + '.gsx')
    path.write_text(source + '\n')
    result = subprocess.run([str(ROOT / 'scripts/gsxc'), str(path), '--async',
                             '--support', str(ROOT / 'examples/async_constants/capabilities.goose'),
                             '--support-namespace', 'constant_model_support', '--out', str(OUT / name)],
                            cwd=ROOT, env=os.environ | {'GANDR_TEST_RESULTS_DIR': 'build'}, capture_output=True, text=True)
    (OUT / (name + '.log')).write_text(result.stdout + result.stderr)
    assert result.returncode != 0 and diagnostic in result.stderr, (name, result.stdout, result.stderr)
    checks.append(name)
source = OUT / 'locals.gsx'
source.write_text('fn value(id:i64)->i64 { let next=id+1; if id>0 { let doubled=next*2; return doubled+next; } return 0; } async fn App(id:i64)->i64 { return value(id); }\n')
subprocess.run([str(ROOT / 'scripts/gsxc'), str(source), '--async', '--support',
                str(ROOT / 'examples/async_constants/capabilities.goose'), '--support-namespace',
                'constant_model_support', '--namespace', 'helper_locals', '--out', str(OUT / 'locals')], cwd=ROOT, check=True)
probe = OUT / 'probe.goose'
probe.write_text('import std; import helper_locals from "./locals"; import async_tasks from "' + str(ROOT / 'packages/runtime/tasks') + '"; fn main() { var m=helper_locals::begin(3); assert(m.outcome.status==async_tasks::SUCCEEDED && m.outcome.value==12); helper_locals::dispose(m); m=helper_locals::begin(0); assert(m.outcome.status==async_tasks::SUCCEEDED && m.outcome.value==0); helper_locals::dispose(m); print("PASS ordered scalar locals, branch returns and fallthrough"); }\n')
subprocess.run([str(ROOT / 'scripts/goose'), 'build', '--debug', '-o', str(OUT / 'probe'), str(probe)], cwd=ROOT, check=True)
result = subprocess.run([str(OUT / 'probe')], capture_output=True, text=True, check=True)
(OUT / 'native-locals.txt').write_text(result.stdout)
assert result.stdout == 'PASS ordered scalar locals, branch returns and fallthrough\n'
(OUT / 'report.json').write_text(json.dumps({'passed': True, 'rejections': checks, 'scalarLocalExecution': True, 'branchReturnExecution': True, 'fullSuiteRun': False}, indent=2) + '\n')
print('PASS', len(checks), 'text-helper typing/barrier diagnostics and scalar branch execution')
