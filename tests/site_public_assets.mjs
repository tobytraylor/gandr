import assert from 'node:assert/strict';
import {createServer} from 'node:http';
import {readFile, stat} from 'node:fs/promises';
import {join, normalize} from 'node:path';

const root = process.env.GANDR_PUBLIC_ASSETS_EXPORT;
assert(root, 'GANDR_PUBLIC_ASSETS_EXPORT must point to a completed static export');
const server = createServer(async (request, response) => {
  const pathname = decodeURIComponent(new URL(request.url, 'http://127.0.0.1').pathname);
  const target = normalize(join(root, pathname === '/' ? 'index.html' : pathname.slice(1)));
  if (!target.startsWith(normalize(root) + '/') || !(await stat(target).catch(() => null))) {
    response.writeHead(404); response.end('not found'); return;
  }
  const bytes = await readFile(target); response.writeHead(200); response.end(bytes);
});
await new Promise(resolve => server.listen(5588, '127.0.0.1', resolve));
try {
  for (const [path, expected] of [['/hello.txt', 'hello from public assets\n'], ['/assets/icon.svg', '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1 1"><path d="M0 0h1v1H0z"/></svg>\n'], ['/data.bin', 'NUL\u0000tail\n']]) {
    const response = await fetch(`http://127.0.0.1:5588${path}`);
    assert.equal(response.status, 200);
    assert.equal(await response.text(), expected);
  }
  const hosting = JSON.parse(await readFile(join(root, 'hosting.json'), 'utf8'));
  assert.equal(hosting.format, 2);
  assert.deepEqual(new Set(hosting.assets.map(item => item.path)), new Set(['/assets/icon.svg', '/hello.txt', '/data.bin']));
  assert.equal(hosting.assets.find(item => item.path === '/assets/icon.svg').mime, 'image/svg+xml');
  assert.equal(hosting.assets.find(item => item.path === '/hello.txt').mime, 'text/plain; charset=utf-8');
  console.log('filesystem-site public assets plain-export proof passed');
} finally {
  await new Promise(resolve => server.close(resolve));
}
