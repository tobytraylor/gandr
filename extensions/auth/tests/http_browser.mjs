// B169 publication checks. Run after the native reactor exposes /auth-app.
// This deliberately uses browser primitives, not a JS application model.
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { chromium, firefox } from 'playwright';
import { existsSync, readdirSync, readFileSync, writeFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import path from 'node:path';
import os from 'node:os';
import { profilePlan, writeProfileEvidence } from '../../../tests/profile_evidence.mjs';

const root = fileURLToPath(new URL('../../../', import.meta.url));
const ports = JSON.parse(readFileSync(path.join(root, 'config/ports.json')));
const origin = `http://127.0.0.1:${ports.development.reactor}`;
const checks = [];
const runtimeOnly = process.argv.includes('--runtime-only');
const captured = runtimeOnly ? null : profilePlan(root, 'auth-application');
const receiptChecks = new Set();
if (!runtimeOnly) assert(process.argv.includes('--publication'), 'auth receipt requires --publication source checks');

// The source plan's native verdict is produced by the real HTTP harness. This
// is intentionally invoked here, before any browser observations are recorded;
// a source listing or an existing report cannot stand in for this check.
if (!runtimeOnly) {
  const native = execFileSync('python3', [path.join(root, 'extensions/auth/tests/http_flow.py')], {
    cwd: root,
    env: { ...process.env, GANDR_AUTH_PORT: String(ports.development.reactor) },
    encoding: 'utf8',
  });
  assert.match(native, /focused local auth HTTP checks passed/);
  receiptChecks.add('native-http-flow');
  const context = execFileSync('bash', [path.join(root, 'tests/auth_context.sh')], {
    cwd: root,
    encoding: 'utf8',
  });
  assert.match(context, /auth context proof passed/);
  receiptChecks.add('native-context-suspension');
}

function executable(name, type) {
  if (existsSync(type.executablePath())) return type.executablePath();
  const cache = path.join(os.homedir(), '.cache/ms-playwright');
  const prefix = name === 'chromium' ? 'chromium_headless_shell-' : 'firefox-';
  for (const item of readdirSync(cache).filter(value => value.startsWith(prefix)).sort().reverse()) {
    const candidate = path.join(cache, item, name === 'chromium'
      ? 'chrome-headless-shell-linux64/chrome-headless-shell'
      : 'firefox/firefox');
    if (existsSync(candidate)) return candidate;
  }
  throw new Error(`No ${name} Playwright executable found`);
}

for (const [name, type] of [['chromium', chromium], ['firefox', firefox]]) {
  const browser = await type.launch({ headless: true, executablePath: executable(name, type) });
  try {
    const page = await browser.newPage({ viewport: { width: 1280, height: 900 } });
    const response = await page.goto(origin + '/auth-app');
    assert.equal(response.status(), 200);
    assert.equal(response.headers()['cache-control'],'no-store');
    const servedWasm = await page.request.get(origin + '/auth-app.wasm');
    assert.equal(servedWasm.status(), 200);
    assert.deepEqual(await servedWasm.body(), readFileSync(path.join(root, 'build/public/auth-app.wasm')));
    await page.waitForFunction(()=>globalThis.gooseSolid?.accepted===true);
    assert.equal(await page.evaluate(()=>gooseSolid.tasks.trace.length),0);
    assert.equal(await page.locator('input[type=password]').inputValue(), '');
    assert(!/[a-f0-9]{64}/i.test(await page.locator('#solid-view').textContent()));
    checks.push({ engine: name, check: 'SSR starts with anonymous public state and blank password' });
    receiptChecks.add('browser-anonymous-ssr');
    const email='browser-'+name+'-'+Date.now()+'@example.test';
    await page.locator('input[type=email]').fill(email);
    await page.locator('input[type=password]').fill('a long demonstration password');
    await page.getByRole('button', { name: 'Create local account' }).click();
    await page.getByText('Local account created. You can sign in.',{exact:true}).waitFor();
    await page.getByRole('button', { name: 'Sign in' }).click();
    await page.waitForFunction(() => Number(document.querySelectorAll('strong')[0]?.textContent) > 0);
    const cookie = await page.context().cookies();
    const session = cookie.find(item => /session/i.test(item.name));
    assert(session && session.httpOnly && session.sameSite.toLowerCase() === 'strict');
    assert(!(await page.content()).includes(session.value));
    assert(!(await page.evaluate(()=>document.cookie)).includes('gandr_session='));
    const image=Buffer.from(await page.locator('#solid-state').textContent(),'base64');
    assert(!image.includes(Buffer.from(session.value)) && !image.includes(Buffer.from(session.value,'hex')));
    checks.push({ engine: name, check: 'signup/signin returns public user id and HttpOnly SameSite cookie without token output' });
    receiptChecks.add('browser-session-roundtrip');
    await page.getByRole('button', { name: 'Load protected data' }).click();
    await page.waitForFunction(() => Number(document.querySelectorAll('strong')[1]?.textContent) > 0);
    checks.push({ engine: name, check: 'protected action derives identity from the server session' });
    receiptChecks.add('browser-protected-request');
    await page.reload();
    await page.waitForFunction(()=>globalThis.gooseSolid?.accepted===true);
    await page.waitForFunction(() => Number(document.querySelectorAll('strong')[0]?.textContent) > 0);
    assert.equal(await page.locator('input[type=password]').inputValue(),'');
    assert.equal(await page.evaluate(()=>gooseSolid.tasks.trace.length),0);
    assert.equal(await page.evaluate(()=>gooseSolid.metrics.textWrites.length),0);
    checks.push({ engine: name, check: 'reload preserves the verified public session through SSR' });
    receiptChecks.add('browser-ssr-resumption');
    await page.getByRole('button', { name: 'Sign out' }).click();
    await page.waitForFunction(() => Number(document.querySelectorAll('strong')[0]?.textContent) === 0);
    assert.equal((await page.context().cookies()).some(item => /session/i.test(item.name)), false);
    checks.push({ engine: name, check: 'logout clears the server cookie and returns anonymous state' });
    receiptChecks.add('browser-logout');
    await page.locator('input[type=email]').fill(email);
    await page.locator('input[type=password]').fill('wrong password that is long enough');
    await page.getByRole('button', { name: 'Sign in' }).click();
    await page.waitForFunction(() => Number(document.querySelectorAll('strong')[0]?.textContent) < 0);
    checks.push({ engine: name, check: 'wrong password cannot create a session' });
    receiptChecks.add('browser-wrong-password');
    if(process.argv.includes('--publication')) {
      await page.goto(origin+'/examples/auth-application');
      await page.waitForFunction(()=>globalThis.gooseSolid?.accepted===true);
      const files=JSON.parse(readFileSync(path.join(root,'examples/auth_app/app.json'),'utf8')).exampleFiles;
      for(const [index,file] of files.entries()) {
        await page.getByRole('button',{name:file,exact:true}).click();
        const panel=page.locator('#example-file-panel-'+index);await panel.waitFor({state:'visible'});
        assert.equal(await panel.locator('pre code').textContent(),readFileSync(path.join(root,'examples/auth_app',file),'utf8'));
      }
      await page.getByRole('button',{name:'Preview',exact:true}).click();
      const iframe=await page.locator('#example-preview-panel iframe').elementHandle();
      const frame=await iframe.contentFrame();await frame.waitForFunction(()=>globalThis.gooseSolid?.accepted===true);
      assert.equal(await frame.locator('h1').textContent(),'Authenticated request');
      checks.push({engine:name,check:'Eight exact authored source/build/adapter tabs and the real native/Wasm preview'});
      receiptChecks.add('browser-source-publication');
      await page.goto(origin+'/extensions/auth/guide');
      assert.equal(await page.locator('[data-example-player="ExampleAuthApplicationSource"]').count(),1);
      const source=await page.locator('.nav-source').getAttribute('href');
      await page.goto(new URL(source,origin).href);
      assert((await page.locator('pre code').allTextContents()).includes(readFileSync(path.join(root,'docs/extensions/auth/guide.md'),'utf8')));
      checks.push({engine:name,check:'Learn uses the same live Code/Preview player and exact Markdown Source'});
    }
    // This engine-qualified verdict is the complete browser scenario for the
    // engine; the logical checks above are retained once in the receipt.
    receiptChecks.add(`${name}-auth-controls`);

  } finally {
    await browser.close();
  }
}
if (!runtimeOnly) {
  // The browser publication boundary is also the confidentiality check: the
  // client receives the public generated task module, never the provider or
  // password-worker implementation.
  const browserTasks = path.join(root, 'build/auth-app/generated/auth_app_browser_tasks.goose');
  assert(existsSync(browserTasks), 'auth builder must emit the browser task module');
  const browserTaskSource = readFileSync(browserTasks, 'utf8');
  const browserModuleSource = readFileSync(path.join(root, 'build/auth-app/generated/auth_app_browser.goose'), 'utf8');
  const publicManifest = readFileSync(path.join(root, 'build/auth-app/generated/server-functions.json'), 'utf8');
  assert(!browserTaskSource.includes('password_worker') && !browserTaskSource.includes('email_provider'));
  assert(!browserTaskSource.includes('RequestContext') && !browserModuleSource.includes('RequestContext'));
  assert(!publicManifest.includes('RequestContext') && !publicManifest.includes('context_required'));
  receiptChecks.add('browser-private-module-boundary');
  // The disconnect/retry proof is native and is part of http_flow.py's
  // recorded assertions, so associate it explicitly with this receipt.
  const nativeReport = JSON.parse(readFileSync(path.join(root, 'build/auth-http-review/http-checks.json'), 'utf8'));
  assert(nativeReport.checks.some(value => value.includes('disconnect cancels')));
  receiptChecks.add('native-disconnect-cancellation');
  writeProfileEvidence(root, captured, [...receiptChecks], [
    `${captured.plan.out}/manifest.json`,
    `${captured.plan.out}/auth_app.goose`,
    `${captured.plan.out}/auth_app_tasks.goose`,
    `${captured.plan.out}/auth_app_owner.goose`,
    `${captured.plan.out}/auth_app_browser.goose`,
    `${captured.plan.out}/auth_app_browser_tasks.goose`,
    `${captured.plan.out}/auth_app_browser_owner.goose`,
    `${captured.plan.out}/auth_app_rpc.goose`,
    `${captured.plan.out}/auth_app_support.goose`,
    'build/auth-context/native',
    'build/auth-context/native-output.txt',
    `${captured.plan.out}/auth_app_page.goose`,
    `${captured.plan.out}/server-functions.json`,
    'build/auth-app/build-manifest.json',
    captured.plan.publicWasm,
  ]);
}
writeFileSync(path.join(root, 'build/auth-review/http-browser-checks.json'), JSON.stringify({ checks,fullSuiteRun:false,benchmarksRun:false }, null, 2) + '\n');
console.log(checks.length, 'B169 browser publication checks passed');
