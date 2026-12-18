import assert from "node:assert/strict";
import fs from "node:fs";
import crypto from "node:crypto";

const manifest = JSON.parse(fs.readFileSync("build/site-examples/manifest.json", "utf8"));
assert.equal(manifest.publicationMode, "verified", "final publication must not use a local bootstrap manifest");
const report = JSON.parse(fs.readFileSync("build/documentation-examples.json", "utf8"));
const passed = new Map(report.cases.filter((item) => item.status === "passed").map((item) => [item.id, item]));
const output = manifest.examples.filter((item) => item.outputId);
const expectedOutputIds = [
  "doc-goose-basics", "doc-goose-inline", "doc-goose-references",
  "doc-goose-records", "doc-goose-blocks", "doc-goose-results",
  "doc-failure-runtime", "doc-auth-email-password", "doc-auth-sessions",
  "doc-i18n-variants", "doc-database-tasks", "doc-i18n-messages",
];
assert.deepEqual(output.map((item) => item.outputId).sort(), expectedOutputIds.sort(),
  "the native-output slice must match the current documented output IDs");
for (const item of output) {
  assert.equal(item.verificationMode, "native-output");
  assert.equal(item.verificationStatus, "verified");
  const receipt = passed.get(item.outputId);
  assert.ok(receipt, `missing passed documentation receipt for ${item.outputId}`);
  assert.equal(receipt.file, item.source, `receipt source mismatch for ${item.outputId}`);
  const sourceHash = crypto.createHash("sha256").update(fs.readFileSync(item.source)).digest("hex");
  assert.equal(receipt.sourceSha256, sourceHash, `stale source receipt for ${item.outputId}`);
  assert.ok(receipt.nativeSha256, `receipt has no native artifact hash for ${item.outputId}`);
}
for (const item of manifest.examples) {
  if (item.outputId) continue;
  if (item.verificationReceipt) {
    assert.ok(item.verificationSuite, `receipt-backed example needs an explicit suite: ${item.path}`);
    assert.equal(item.verificationStatus, "verified");
    assert.equal(item.verificationMode, item.verificationProfile);
    const receipt = JSON.parse(fs.readFileSync(item.verificationReceipt, "utf8"));
    const selected = receipt.examples.find((entry) => entry.id === item.verificationTarget);
    assert.ok(selected, `receipt target missing for ${item.path}`);
    assert.equal(selected.profile, item.verificationProfile);
  } else if (item.preview) {
    assert.equal(item.verificationStatus, "not-recorded");
    assert.notEqual(item.verificationStatus, "verified");
  }
}
console.log(`example verification metadata passed (${manifest.examples.length} entries)`);
