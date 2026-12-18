import assert from "node:assert/strict";
import crypto from "node:crypto";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { spawnSync } from "node:child_process";

const root = fs.mkdtempSync(path.join(os.tmpdir(), "gandr-example-receipt-"));
const source = path.join(root, "source.goose");
const artifact = path.join(root, "app.wasm");
const host = path.join(root, "host.js");
const harness = path.join(root, "checks.mjs");
for (const [file, value] of [[source, "fn main() {}\n"], [artifact, "wasm artifact\n"], [host, "host\n"], [harness, "harness\n"]]) fs.writeFileSync(file, value);
const digest = (file) => crypto.createHash("sha256").update(fs.readFileSync(file)).digest("hex");
const base = () => ({ version: 1, examples: [{
  id: "fixture", profile: "wasm-browser", source: { path: source, sha256: digest(source) },
  artifacts: [{ path: artifact, sha256: digest(artifact) }], host: { path: host, sha256: digest(host) },
  harness: { path: harness, sha256: digest(harness) }, requiredTests: [{ id: "fixture/browser" }],
  tests: [{ id: "fixture/browser", status: "passed", target: "fixture", profile: "wasm-browser", sourceSha256: digest(source) }]
}] });
const receipt = path.join(root, "receipt.json");
const run = () => spawnSync("scripts/gexample-verify", [receipt], { encoding: "utf8" });
const write = (value) => fs.writeFileSync(receipt, JSON.stringify(value));
write(base()); assert.equal(run().status, 0, "valid receipt should pass");
for (const mutate of [
  (r) => { r.examples[0].tests = []; },
  (r) => { r.examples.push(structuredClone(r.examples[0])); },
  (r) => { r.examples[0].tests[0].target = "other"; },
  (r) => { r.examples[0].tests[0].status = "failed"; },
  (r) => { r.examples[0].requiredTests[0].id = "fixture/other"; },
  (r) => { r.examples[0].source.sha256 = "0".repeat(64); },
  (r) => { fs.writeFileSync(artifact, "changed\n"); },
]) {
  fs.writeFileSync(artifact, "wasm artifact\n");
  const receiptValue = base(); mutate(receiptValue); write(receiptValue);
  assert.notEqual(run().status, 0, "invalid receipt must fail validation");
}
console.log("example receipt mutation checks passed");
