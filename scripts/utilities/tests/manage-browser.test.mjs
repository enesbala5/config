// Run: node --test scripts/utilities/tests/manage-browser.test.mjs
// Mock systemd, journald, and curl; never touch a real browser.
import test from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { mkdtempSync, writeFileSync, readFileSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';

const script = fileURLToPath(new URL('../manage-browser.sh', import.meta.url));

function fixture(t, extra = {}) {
  const root = mkdtempSync(join(tmpdir(), 'manage-browser-test-'));
  t.after(() => rmSync(root, { recursive: true, force: true }));
  const { conf: confText, cdpActive, mcpActive, ...envExtra } = extra;
  const conf = join(root, 'manage.conf');
  writeFileSync(conf, confText ?? 'NEEDS_SESSION=0\nCDP_PORT=9333\n');
  const env = {
    ...process.env,
    PATH: `${root}:${process.env.PATH}`,
    TEST_ROOT: root,
    BROWSER_MANAGE_CONF: conf,
    WAYLAND_DISPLAY: 'wayland-1',
    HYPRLAND_INSTANCE_SIGNATURE: 'test-session',
    ...envExtra,
  };
  for (const name of ['DISPLAY', 'XDG_CURRENT_DESKTOP', 'XDG_SESSION_TYPE', 'DBUS_SESSION_BUS_ADDRESS']) delete env[name];
  writeFileSync(join(root, 'systemctl'), `#!${process.execPath}
const fs = require('node:fs');
const args = process.argv.slice(2);
const root = process.env.TEST_ROOT;
fs.appendFileSync(root + '/calls', JSON.stringify(args) + '\\n');
const command = args[1];
if (command === process.env.FAIL_COMMAND) { console.error('mock systemd failure'); process.exit(1); }
if (command === 'import-environment') {
  for (const name of args.slice(2)) {
    if (!process.env[name]) { console.error('unset variable: ' + name); process.exit(1); }
  }
  fs.writeFileSync(root + '/session-type', process.env.XDG_SESSION_TYPE || '');
  fs.writeFileSync(root + '/wayland-session', JSON.stringify([process.env.HYPRLAND_INSTANCE_SIGNATURE, process.env.WAYLAND_DISPLAY]));
}
const unit = args[2];
const statePath = (name) => root + '/state-' + name;
if (['start', 'restart', 'stop'].includes(command)) {
  fs.writeFileSync(statePath(unit), command === 'stop' ? 'inactive' : 'active');
}
if (command === 'show') {
  const property = (args.find((arg) => arg.startsWith('--property=')) || '').split('=')[1];
  if (property === 'LoadState') {
    if (unit === 'browser-mcp.service' && process.env.MCP_INSTALLED === '0') console.log('not-found');
    else console.log('loaded');
  } else if (process.env.BAD_STATE && unit === process.env.BAD_UNIT) {
    console.log(process.env.BAD_STATE);
  } else {
    console.log(fs.existsSync(statePath(unit)) ? fs.readFileSync(statePath(unit), 'utf8') : 'inactive');
  }
}
if (command === 'status') { console.log('mock service diagnostics'); process.exit(3); }
`, { mode: 0o755 });
  writeFileSync(join(root, 'journalctl'), '#!/usr/bin/env bash\nprintf "mock journal diagnostics\\n"\n', { mode: 0o755 });
  writeFileSync(join(root, 'sleep'), '#!/usr/bin/env bash\nexit 0\n', { mode: 0o755 });
  writeFileSync(join(root, 'curl'), `#!/usr/bin/env bash
state="${root}/state-browser-cdp.service"
if [[ -f "$state" && "$(cat "$state")" == active ]]; then exit 0; fi
exit 1
`, { mode: 0o755 });
  writeFileSync(join(root, 'calls'), '');
  writeFileSync(join(root, 'hyprctl'), `#!${process.execPath}
console.log(process.env.TEST_HYPR_INSTANCES ?? '[{"instance":"test-session","wl_socket":"wayland-1"}]');
`, { mode: 0o755 });
  // Stand-in for npx: records argv and stays silent, so the stdio verb's stdout
  // stays empty (that is the JSON-RPC channel).
  writeFileSync(
    join(root, 'npx'),
    `#!${process.execPath}
const fs = require('node:fs');
fs.writeFileSync(process.env.TEST_ROOT + '/npx-calls', JSON.stringify(process.argv.slice(2)));
`,
    { mode: 0o755 },
  );
  if (cdpActive) writeFileSync(join(root, 'state-browser-cdp.service'), 'active');
  if (mcpActive) writeFileSync(join(root, 'state-browser-mcp.service'), 'active');
  return {
    root,
    run: (args, more = {}) => spawnSync('bash', [script, ...args], {
      env: { ...env, ...more },
      encoding: 'utf8',
      timeout: 10000,
    }),
    calls: () => readFileSync(join(root, 'calls'), 'utf8').trim().split('\n').filter(Boolean).map(JSON.parse),
    npxCalls: () => JSON.parse(readFileSync(join(root, 'npx-calls'), 'utf8')),
  };
}

function success(result) {
  assert.equal(result.status, 0, result.stderr);
  assert.equal(result.stderr, '');
  return result.stdout;
}

function verbs(calls) {
  return calls.filter((args) => ['start', 'stop', 'restart', 'import-environment'].includes(args[1]));
}

test('off stops MCP before CDP', (t) => {
  const f = fixture(t);
  assert.match(success(f.run(['off'])), /Stopping the automation browser[\s\S]*Automation browser is OFF/);
  assert.deepEqual(verbs(f.calls()), [
    ['--user', 'stop', 'browser-mcp.service'],
    ['--user', 'stop', 'browser-cdp.service'],
  ]);
});

test('off without an MCP unit stops only CDP', (t) => {
  const f = fixture(t, { MCP_INSTALLED: '0' });
  assert.match(success(f.run(['off'])), /Automation browser is OFF/);
  assert.deepEqual(verbs(f.calls()), [
    ['--user', 'stop', 'browser-cdp.service'],
  ]);
});

test('headless on starts CDP and does not import a session', (t) => {
  const f = fixture(t);
  assert.match(success(f.run(['on'])), /Starting the automation browser[\s\S]*9333/);
  assert.deepEqual(verbs(f.calls()), [
    ['--user', 'start', 'browser-cdp.service'],
  ]);
});

test('headed on imports the Hyprland session before starting CDP', (t) => {
  const f = fixture(t, { conf: 'NEEDS_SESSION=1\nCDP_PORT=9333\n' });
  assert.match(success(f.run(['on'])), /Automation browser is ON/);
  assert.deepEqual(f.calls()[0], ['--user', 'import-environment', 'WAYLAND_DISPLAY', 'HYPRLAND_INSTANCE_SIGNATURE', 'XDG_SESSION_TYPE']);
  assert.equal(readFileSync(join(f.root, 'session-type'), 'utf8'), 'wayland');
  assert.deepEqual(verbs(f.calls())[1], ['--user', 'start', 'browser-cdp.service']);
});

test('headed on recovers a stale session ID and socket from the sole live Hyprland instance', (t) => {
  const f = fixture(t, { conf: 'NEEDS_SESSION=1\nCDP_PORT=9333\n' });
  assert.match(success(f.run(['on'], {
    TEST_HYPR_INSTANCES: '[{"instance":"live-session","wl_socket":"wayland-2"}]',
  })), /Automation browser is ON/);
  assert.deepEqual(JSON.parse(readFileSync(join(f.root, 'wayland-session'), 'utf8')), ['live-session', 'wayland-2']);
});

test('headed on refuses to choose between multiple live sessions when the caller ID is stale', (t) => {
  const f = fixture(t, { conf: 'NEEDS_SESSION=1\nCDP_PORT=9333\n' });
  const result = f.run(['on'], {
    TEST_HYPR_INSTANCES: '[{"instance":"one","wl_socket":"wayland-2"},{"instance":"two","wl_socket":"wayland-3"}]',
  });
  assert.equal(result.status, 1);
  assert.match(result.stderr, /cannot identify a live Hyprland session/);
  assert.deepEqual(f.calls(), []);
});

test('headed on fails before systemd when the session is missing', (t) => {
  const f = fixture(t, { conf: 'NEEDS_SESSION=1\nCDP_PORT=9333\n' });
  const result = f.run(['on'], { WAYLAND_DISPLAY: '' });
  assert.equal(result.status, 1);
  assert.match(result.stderr, /no Hyprland session/);
  assert.equal(f.calls().length, 0);
});

test('mcp on starts CDP, then MCP', (t) => {
  const f = fixture(t);
  assert.match(success(f.run(['mcp', 'on'])), /Playwright MCP is ON/);
  assert.deepEqual(verbs(f.calls()), [
    ['--user', 'start', 'browser-cdp.service'],
    ['--user', 'start', 'browser-mcp.service'],
  ]);
});

test('mcp on leaves an active CDP process running', (t) => {
  const f = fixture(t, { cdpActive: true });
  assert.match(success(f.run(['mcp', 'on'])), /Starting Playwright MCP[\s\S]*Playwright MCP is ON/);
  assert.deepEqual(verbs(f.calls()), [
    ['--user', 'start', 'browser-mcp.service'],
  ]);
});

test('mcp off stops MCP only', (t) => {
  const f = fixture(t, { cdpActive: true, mcpActive: true });
  assert.match(success(f.run(['mcp', 'off'])), /Playwright MCP is OFF/);
  assert.deepEqual(verbs(f.calls()), [
    ['--user', 'stop', 'browser-mcp.service'],
  ]);
});

test('restart brings MCP back only when it was active', (t) => {
  const f = fixture(t, { cdpActive: true, mcpActive: true });
  assert.match(success(f.run(['restart'])), /Restarting the automation browser[\s\S]*Playwright MCP is ON/);
  assert.deepEqual(verbs(f.calls()), [
    ['--user', 'stop', 'browser-mcp.service'],
    ['--user', 'restart', 'browser-cdp.service'],
    ['--user', 'start', 'browser-mcp.service'],
  ]);
});

test('mcp commands fail when the unit is not installed', (t) => {
  const f = fixture(t, { MCP_INSTALLED: '0' });
  const result = f.run(['mcp', 'on']);
  assert.equal(result.status, 1);
  assert.match(result.stderr, /MCP unit is not installed/);
  assert.equal(verbs(f.calls()).length, 0);
});

test('a failed start is not reported as ON', (t) => {
  const f = fixture(t);
  const result = f.run(['on'], { FAIL_COMMAND: 'start' });
  assert.equal(result.status, 1);
  assert.match(result.stderr, /mock systemd failure[\s\S]*Error:[\s\S]*mock journal diagnostics/);
  assert.doesNotMatch(result.stdout, /Automation browser is ON/);
});

test('url starts CDP and prints only the CDP URL', (t) => {
  const f = fixture(t);
  const result = f.run(['url']);
  assert.equal(result.status, 0, result.stderr);
  assert.equal(result.stdout, 'http://127.0.0.1:9333\n');
  assert.match(result.stderr, /Automation browser is ON/);
  assert.deepEqual(verbs(f.calls()), [
    ['--user', 'start', 'browser-cdp.service'],
  ]);
});

test('mcp stdio starts CDP, then attaches Playwright MCP without touching stdout', (t) => {
  const f = fixture(t, {
    conf: 'NEEDS_SESSION=0\nCDP_PORT=9333\nMCP_PACKAGE=@playwright/mcp@9.9.9\nMCP_OUTPUT_DIR=/tmp/recordings\nMCP_VIEWPORT=800x600\n',
  });
  const result = f.run(['mcp', 'stdio']);
  assert.equal(result.status, 0, result.stderr);
  assert.equal(result.stdout, '');
  assert.match(result.stderr, /Automation browser is ON/);
  assert.deepEqual(verbs(f.calls()), [
    ['--user', 'start', 'browser-cdp.service'],
  ]);
  const args = f.npxCalls();
  assert.deepEqual(args.slice(0, 2), ['-y', '@playwright/mcp@9.9.9']);
  assert.equal(args[args.indexOf('--cdp-endpoint') + 1], 'http://127.0.0.1:9333');
  assert.equal(args[args.indexOf('--output-dir') + 1], '/tmp/recordings');
  assert.equal(args[args.indexOf('--viewport-size') + 1], '800x600');
});

test('mcp stdio --attach-only does not start CDP or import a desktop session', (t) => {
  const f = fixture(t, { conf: 'NEEDS_SESSION=1\nCDP_PORT=9333\n' });
  assert.equal(success(f.run(['mcp', 'stdio', '--attach-only', '--image-responses', 'omit'])), '');
  assert.deepEqual(f.calls(), []);
  const args = f.npxCalls();
  assert.equal(args[args.indexOf('--cdp-endpoint') + 1], 'http://127.0.0.1:9333');
  assert.ok(!args.includes('--attach-only'));
  assert.deepEqual(args.slice(-2), ['--image-responses', 'omit']);
});

test('mcp stdio passes extra arguments through and needs no MCP unit', (t) => {
  const f = fixture(t, { MCP_INSTALLED: '0' });
  const result = f.run(['mcp', 'stdio', '--executable-path', '/bin/helium']);
  assert.equal(result.status, 0, result.stderr);
  assert.equal(result.stdout, '');
  assert.deepEqual(f.npxCalls().slice(-2), ['--executable-path', '/bin/helium']);
  assert.deepEqual(verbs(f.calls()), [
    ['--user', 'start', 'browser-cdp.service'],
  ]);
});

test('status preserves systemctl exit status', (t) => {
  const f = fixture(t);
  assert.equal(f.run(['status']).status, 3);
  assert.match(success(f.run(['help'])), /Usage: manage-browser/);
  assert.equal(f.run(['nope']).status, 2);
  assert.equal(f.run(['on', 'extra']).status, 2);
  assert.match(success(f.run(['logs'])), /Following browser logs[\s\S]*mock journal diagnostics/);
});
