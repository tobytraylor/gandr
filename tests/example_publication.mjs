import assert from "node:assert/strict";
import fs from "node:fs";

const manifest = JSON.parse(fs.readFileSync("build/site-examples/manifest.json", "utf8"));
const selected = manifest.examples.filter((entry) => entry.verificationReceipt);
assert.ok(selected.length >= 1, "at least one project receipt must be published");
for (const entry of selected) {
  assert.ok(entry.verificationSuite, `${entry.path} must name its verification suite`);
  assert.equal(entry.verificationStatus, "verified");
  const receipt = JSON.parse(fs.readFileSync(entry.verificationReceipt, "utf8"));
  assert.equal(entry.verificationCoverage,receipt.version===2 ? 'declared-source-inputs' : 'primary-source-and-listed-artifacts');
  if(['bool-callbacks','async-refresh'].includes(entry.verificationTarget)) assert.equal(receipt.version,2);
  const item = receipt.examples.find((candidate) => candidate.id === entry.verificationTarget);
  assert.ok(item, `${entry.path} receipt target is missing`);
  assert.equal(item.profile, entry.verificationProfile);
}
for (const entry of manifest.examples.filter((item) => !item.verificationReceipt && item.preview)) {
  assert.equal(entry.verificationStatus, "not-recorded");
}
console.log(`example publication metadata passed (${selected.length} receipt-backed entries)`);
