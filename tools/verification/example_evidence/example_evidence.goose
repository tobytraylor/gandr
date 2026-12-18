// Validate example evidence produced by native/Wasm/browser test harnesses.
// Goose owns the verdict; harnesses only provide observations and hashes.
import std;
import os;
import json;
namespace example_evidence;
import common from "../../../packages/compiler";
import common.sha256;
import profile_plan from "../profile_plan";
namespace g = gs;

fn fail(message: const u8[:]) { write_stderr(str("example verification: ", message, "\n")); exit(2); }
fn text(node: json::Node?, key: const u8[:], required: bool = true) -> g::Text {
    let value = json::member(node, key); if !value { if required { fail(str("missing field ", key)); } return g::Text {}; }
    let result, ok = json::as_string(value); if !ok { fail(str("field is not a string: ", key)); } return g::store(result);
}
fn hash_file(path: g::Text) -> g::Text { var bytes: u8[>..] = []; if !read_file(g::view(path), bytes) { fail(str("referenced file is missing: ", gs::view(path))); } return g::store(sha256::hex(bytes)); }
fn require_hash(item: json::Node?, key: const u8[:], label: const u8[:]) {
    let path = text(item, "path"); let expected = text(item, "sha256"); if expected.len != 64 { fail(str(label, " hash is not SHA-256")); }
    if !g::same(hash_file(path), expected) { fail(str(label, " changed: ", gs::view(path))); }
}
fn validate_v1(path: const u8[:]) {
    var raw:   u8[>..]         = []; if !read_file(path, raw) { fail("cannot read receipt"); }
    var nodes: json::Node[>..] = []; var decoded: u8[>..] = []; let root, error = json::parse(raw, nodes, decoded); if error.len > 0 { fail(error); }
    let version, ok = json::as_i64(json::member(root, "version")); if !ok || version != 1 { fail("unsupported receipt version"); }
    let entries = json::member(root, "examples"); guard entries else { fail("missing array examples"); return; } match entries.val { Arr => {}, _ => { fail("field is not an array: examples"); } } var seen: g::Text[>..] = []; var entry = entries.first; var count: i64 = 0;
    while entry {
        let id = text(entry, "id"); let profile = text(entry, "profile"); if id.len == 0 || profile.len == 0 { fail("example id/profile cannot be empty"); }
        for prior in seen { if g::same(prior, id) { fail(str("duplicate example id: ", gs::view(id))); } } seen.push(id);
        let source = json::member(entry, "source"); if !source { fail(str("missing source for ", gs::view(id))); } require_hash(source, "sha256", "source");
        let artifacts = json::member(entry, "artifacts"); guard artifacts else { fail(str("missing artifacts for ", gs::view(id))); return; } match artifacts.val { Arr => {}, _ => { fail("artifacts is not an array"); } } var artifact = artifacts.first; if !artifact { fail(str("verified receipt has no artifacts for ", gs::view(id))); } while artifact { require_hash(artifact, "sha256", "artifact"); artifact .= artifact.next; }
        let host = json::member(entry, "host"); let harness = json::member(entry, "harness");
        if g::eq(profile, "wasm-browser") { if !host || !harness { fail(str("wasm-browser receipt requires host and harness for ", gs::view(id))); } }
        if host { require_hash(host, "sha256", "host"); }
        if harness { require_hash(harness, "sha256", "harness"); }
        let required_tests = json::member(entry, "requiredTests"); guard required_tests else { fail(str("missing requiredTests for ", gs::view(id))); return; } match required_tests.val { Arr => {}, _ => { fail("requiredTests is not an array"); } } var required_ids: g::Text[>..] = []; var required_item = required_tests.first; while required_item { let required_id = text(required_item, "id"); if required_id.len == 0 { fail(str("empty required test id for ", gs::view(id))); } for prior in required_ids { if g::same(prior, required_id) { fail(str("duplicate required test id for ", gs::view(id))); } } required_ids.push(required_id); required_item .= required_item.next; }
        if required_ids.len == 0 { fail(str("requiredTests cannot be empty for ", gs::view(id))); }
        let tests = json::member(entry, "tests"); guard tests else { fail(str("missing tests for ", gs::view(id))); return; } match tests.val { Arr => {}, _ => { fail("tests is not an array"); } } var test_ids: g::Text[>..] = []; var test = tests.first;
        while test {
            let test_id = text(test, "id"); let status = text(test, "status"); let target = text(test, "target"); let test_profile = text(test, "profile");
            if test_id.len == 0 || target.len == 0 || test_profile.len == 0 { fail(str("incomplete test identity for ", gs::view(id))); }
            for prior in test_ids { if g::same(prior, test_id) { fail(str("duplicate test id for ", gs::view(id))); } } test_ids.push(test_id);
            if !g::eq(status, "passed") { fail(str("required test did not pass: ", gs::view(test_id))); }
            if !g::same(target, id) || !g::same(test_profile, profile) { fail(str("test target/profile mismatch for ", gs::view(test_id))); }
            let source_hash = text(test, "sourceSha256"); let source_item = json::member(entry, "source"); if !g::same(source_hash, text(source_item, "sha256")) { fail(str("test source hash mismatch for ", gs::view(test_id))); }
            test .= test.next;
        }
        if test_ids.len != required_ids.len { fail(str("required test identity set mismatch for ", gs::view(id))); }
        for required_id in required_ids { var found = false; for test_id in test_ids { if g::same(required_id, test_id) { found = true; } } if !found { fail(str("required test is missing for ", gs::view(id))); } }
        count++; entry .= entry.next;
    }
    if count < 1 { fail("receipt has no examples"); }
}

fn known_profile(id: g::Text) -> bool { return profile_plan::known(g::view(id)); }
fn plan_member(root: json::Node?, key: const u8[:]) -> g::Text {
    let value = json::member(root, key); if !value { fail(str("source plan missing ", key)); }
    let result, ok = json::as_string(value); if !ok { fail(str("source plan field is not text: ", key)); } return g::store(result);
}
fn require_artifact(artifacts: json::Node?, required: g::Text) {
    guard artifacts else { fail("missing artifact array"); return; } var item = artifacts.first; var found = false;
    while item { let path = text(item, "path"); if g::same(path, required) { found = true; require_hash(item, "sha256", "artifact"); } item .= item.next; }
    if !found { fail(str("v2 receipt is missing required artifact: ", g::view(required))); }
}
fn validate_v2_entry(entry: json::Node?) {
    let id = text(entry, "id"); let profile = text(entry, "profile"); if !known_profile(id) { fail(str("unknown v2 profile id: ", g::view(id))); }
    let source = json::member(entry, "source"); if !source { fail("v2 receipt is missing source"); } require_hash(source, "sha256", "source"); let source_path = text(source, "path");
    let source_plan = json::member(entry, "sourcePlan"); if !source_plan { fail(str("v2 receipt is missing sourcePlan: ", g::view(id))); }
    let plan_path = text(source_plan, "path"); let plan_hash = text(source_plan, "sha256"); if plan_hash.len != 64 || !g::same(hash_file(plan_path), plan_hash) { fail(str("source plan hash is stale: ", g::view(id))); }
    var plan_raw: u8[>..] = []; if !read_file(g::view(plan_path), plan_raw) { fail("source plan is missing"); }
    profile_plan::validate(".", plan_raw, g::view(id));
    var plan_nodes: json::Node[>..] = []; var plan_decoded: u8[>..] = []; let plan, plan_error = json::parse(plan_raw, plan_nodes, plan_decoded); if plan_error.len > 0 { fail(plan_error); }
    if !g::same(plan_member(plan, "id"), id) || !g::same(plan_member(plan, "profile"), profile) { fail(str("source plan id/profile mismatch: ", g::view(id))); }
    if !g::same(plan_member(plan, "entry"), source_path) { fail(str("v2 source does not match canonical entry: ", g::view(id))); }
    let required = json::member(entry, "requiredTests"); if !required { fail("v2 receipt is missing requiredTests"); } match required.val { Arr => {}, _ => { fail("v2 requiredTests must be an array"); } }
    let canonical_tests = json::member(plan, "requiredTests"); if !canonical_tests { fail("source plan is missing requiredTests"); } var ids: g::Text[>..] = []; var test = required.first; while test { let tid = text(test, "id"); for old in ids { if g::same(old, tid) { fail("duplicate v2 test id"); } } ids.push(tid); test .= test.next; }
    var canonical_count: i64 = 0; var wanted = canonical_tests.first; while wanted { let wid, ok = json::as_string(wanted); if !ok { fail("source plan required test is not text"); } var found = false; for actual in ids { if g::same(actual, g::store(wid)) { found = true; } } if !found { fail(str("v2 receipt omitted required test: ", wid)); } canonical_count++; wanted .= wanted.next; } if canonical_count != ids.len { fail("v2 required test set differs from canonical plan"); }
    let tests = json::member(entry, "tests"); guard tests else { fail("v2 receipt is missing tests"); return; } match tests.val { Arr => {}, _ => { fail("v2 tests must be an array"); } } var test_ids: g::Text[>..] = []; var result = tests.first; while result { let tid = text(result, "id"); if !g::same(text(result, "status"), g::store("passed")) || !g::same(text(result, "target"), id) || !g::same(text(result, "profile"), profile) { fail(str("v2 test did not pass: ", g::view(tid))); } for old in test_ids { if g::same(old, tid) { fail("duplicate v2 test result"); } } test_ids.push(tid); if !g::same(text(result, "sourceSha256"), text(source, "sha256")) { fail("v2 test source hash mismatch"); } result .= result.next; } if test_ids.len != ids.len { fail("v2 tests do not exactly match requiredTests"); } for id0 in ids { var found = false; for id1 in test_ids { if g::same(id0, id1) { found = true; } } if !found { fail("v2 required test result is missing"); } }
    let artifacts = json::member(entry, "artifacts"); if !artifacts { fail("v2 receipt is missing artifacts"); } match artifacts.val { Arr => {}, _ => { fail("v2 artifacts must be an array"); } } var artifact = artifacts.first; var artifact_paths: g::Text[>..] = []; while artifact { let path = text(artifact, "path"); for prior in artifact_paths { if g::same(prior, path) { fail("duplicate v2 artifact path"); } } artifact_paths.push(path); require_hash(artifact, "sha256", "artifact"); artifact .= artifact.next; }
    let host = json::member(entry, "host"); let harness = json::member(entry, "harness"); if g::same(profile, g::store("wasm-browser")) && (!host || !harness) { fail(str("v2 wasm-browser receipt requires host and harness: ", g::view(id))); } if host { require_hash(host, "sha256", "host"); } if harness { require_hash(harness, "sha256", "harness"); }
    var out_path = plan_member(plan, "out"); require_artifact(artifacts, g::cat(out_path, g::store("/manifest.json"))); require_artifact(artifacts, g::cat(out_path, g::store("/"), g::cat(plan_member(plan, "namespace"), g::store(".goose")))); require_artifact(artifacts, g::cat(out_path, g::store("/client.goose"))); require_artifact(artifacts, plan_member(plan, "publicWasm"));
    if json::member(plan, "serverFunctions") {
        let module = plan_member(plan, "namespace");
        for suffix in ["_tasks.goose", "_owner.goose", "_browser.goose", "_browser_tasks.goose", "_browser_owner.goose", "_rpc.goose"] { require_artifact(artifacts, g::cat(out_path, g::store("/"), module, g::store(suffix))); }
        require_artifact(artifacts, g::cat(out_path, g::store("/server-functions.json")));
        if g::eq(id, "dashboard") { require_artifact(artifacts, g::store("build/apps/dashboard/dashboard")); }
    }
}
fn validate_v2(path: const u8[:], root: json::Node?) {
    let entries = json::member(root, "examples"); guard entries else { fail("v2 receipt has no examples"); return; } match entries.val { Arr => {}, _ => { fail("v2 examples must be an array"); } } var seen: g::Text[>..] = []; var item = entries.first; var count: i64 = 0; while item { let id = text(item, "id"); for old in seen { if g::same(old, id) { fail("duplicate v2 example id"); } } seen.push(id); validate_v2_entry(item); count++; item .= item.next; } if count < 1 { fail("v2 receipt has no examples"); }
}
fn validate(path: const u8[:]) {
    var raw: u8[>..] = []; if !read_file(path, raw) { fail("cannot read receipt"); } var nodes: json::Node[>..] = []; var decoded: u8[>..] = []; let root, error = json::parse(raw, nodes, decoded); if error.len > 0 { fail(error); }
    let version, ok = json::as_i64(json::member(root, "version")); if !ok { fail("receipt version is missing"); } if version == 1 { validate_v1(path); return; } if version == 2 { validate_v2(path, root); return; } fail("unsupported receipt version");
}
