// Test orchestration only; the canonical profile and receipt verdict are Goose.
import assert from 'node:assert/strict';
import {execFileSync} from 'node:child_process';
import {createHash} from 'node:crypto';
import {readFileSync, mkdirSync, writeFileSync, renameSync, rmSync} from 'node:fs';
import path from 'node:path';

export function profilePlan(root, id) {
  const raw = execFileSync(path.join(root, 'scripts/gsexamples'), ['--verification-plan', id], {cwd: root});
  const plan = JSON.parse(raw);
  assert.equal(plan.id, id);
  const marker = path.join(plan.out, 'source-inputs.json');
  assert.deepEqual(readFileSync(path.join(root, marker)), raw, 'build marker is stale; rebuild before testing');
  return {raw, plan, marker};
}

export function writeProfileEvidence(root, captured, passed, extras = []) {
  const {raw, plan, marker} = captured;
  const fresh = profilePlan(root, plan.id);
  assert.deepEqual(fresh.raw, raw, 'source inputs changed during the tests');
  assert.deepEqual([...passed].sort(), [...plan.requiredTests].sort(), 'observed test set must match the canonical profile');
  const file = relative => ({path: relative, sha256: createHash('sha256').update(readFileSync(path.join(root, relative))).digest('hex')});
  const source = file(plan.entry);
  const artifacts = [...new Set([
    `${plan.out}/manifest.json`, `${plan.out}/${plan.namespace}.goose`,
    `${plan.out}/client.goose`, plan.publicWasm, ...extras,
  ])].map(file);
  const harness = plan.sourceInputs.find(input => input.role === 'harness').path;
  const receipt = {version: 2, examples: [{
    id: plan.id, profile: plan.profile, source, artifacts, sourcePlan: file(marker),
    host: file(harness), harness: file(harness),
    requiredTests: passed.map(id => ({id})),
    tests: passed.map(id => ({id, status: 'passed', target: plan.id, profile: plan.profile, sourceSha256: source.sha256})),
  }]};
  const directory = path.join(root, 'build/example-verification');
  mkdirSync(directory, {recursive: true});
  const destination = path.join(directory, `${plan.id}.json`);
  const temporary = `${destination}.${process.pid}.tmp`;
  try {
    writeFileSync(temporary, JSON.stringify(receipt, null, 2) + '\n');
    execFileSync(path.join(root, 'scripts/gexample-verify'), [temporary], {cwd: root, stdio: 'inherit'});
    renameSync(temporary, destination);
  } finally { rmSync(temporary, {force: true}); }
}
