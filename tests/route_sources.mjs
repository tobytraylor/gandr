import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import {readFileSync, existsSync} from 'node:fs';
import path from 'node:path';

function sourceRoot(root) {
  const candidate=path.join(root,'build/website-source');
  return existsSync(path.join(candidate,'.producer-files.json')) ? candidate : root;
}

// Verify the complete compiler-proven source chain, then return the files
// displayed inline. Shared components/global CSS live at /source/components.
// The fallback is only for a pre-final route manifest produced before the
// compiler emitted `sources`; it preserves the older focused fixture contract.
export function routeSourcePaths(root, route) {
  root=sourceRoot(root);
  const required = [route.file, ...(route.layouts || []), ...(route.stylesheets || [])];
  const entries = route.sources;
  const inline = file => file !== 'website/components.gsx' && file !== 'website/site.css';
  if (!Array.isArray(entries)) return required.filter(inline);
  assert(entries.length >= required.length, `route source chain is incomplete: ${route.path}`);
  const paths = entries.map(entry => {
    assert.equal(typeof entry?.path, 'string', `route source path is invalid: ${route.path}`);
    assert.match(entry.path, /^(website|examples|packages|extensions|docs|build\/packages|build\/doc-examples\/previews|routes)\//,
      `route source path is outside the public source roots: ${entry.path}`);
    assert.equal(typeof entry.sha256, 'string', `route source hash is missing: ${entry.path}`);
    assert.equal(entry.sha256.length, 64, `route source hash is malformed: ${entry.path}`);
    return entry.path;
  });
  assert.equal(new Set(paths).size, paths.length, `route source paths are duplicated: ${route.path}`);
  assert.deepEqual(paths.slice(0, required.length), required, `route source prefix changed: ${route.path}`);
  for (const entry of entries) {
    const bytes = readFileSync(path.join(root, entry.path));
    assert.equal(createHash('sha256').update(bytes).digest('hex'), entry.sha256,
      `route source hash is stale: ${entry.path}`);
  }
  return paths.filter(inline);
}

export function routeSourceBytes(root, route) {
  const files=routeSourcePaths(root, route);
  return files.map(file => readFileSync(path.join(sourceRoot(root), file), 'utf8'));
}
