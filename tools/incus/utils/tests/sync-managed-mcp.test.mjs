// Run: node --test tools/incus/utils/tests/sync-managed-mcp.test.mjs
// Checks the host overlay and that the wrapper pushes secrets as mode 0600.
// The guest merge itself is covered by guest_mcp_test.py.
import test from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { chmodSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';

const script = fileURLToPath(new URL('../sync-managed-mcp.sh', import.meta.url));

function setup(t) {
  const root = mkdtempSync(join(tmpdir(), 'sync-mcp-'));
  t.after(() => rmSync(root, { recursive: true, force: true }));
  const bin = join(root, 'bin');
  const calls = join(root, 'calls');
  mkdirSync(bin);
  writeFileSync(calls, '');
  const incus = join(bin, 'incus');
  writeFileSync(
    incus,
    `#!/usr/bin/env bash
printf '%s\\n' "$*" >> "$CALLS"
exit 0
`,
  );
  chmodSync(incus, 0o755);
  return { root, bin, calls };
}

test('overlay JSON includes only referenced host variables and escapes them', (t) => {
  const ctx = setup(t);
  const canonical = join(ctx.root, 'mcp.json');
  const overlay = join(ctx.root, 'overlay.json');
  writeFileSync(
    canonical,
    JSON.stringify({
      mcpServers: {
        twenty: { headers: { Authorization: 'Bearer ${TWENTY_MCP_TOKEN}' } },
        plain: { url: 'https://example.test/mcp' },
      },
    }),
  );
  const result = spawnSync(
    'bash',
    [
      '-c',
      'source "$SCRIPT"; write_mcp_overlay "$CANONICAL" "$OVERLAY"',
    ],
    {
      encoding: 'utf8',
      env: {
        SCRIPT: script,
        CANONICAL: canonical,
        OVERLAY: overlay,
        TWENTY_MCP_TOKEN: 'say "hi"\\',
        UNRELATED_TOKEN: 'should-not-appear',
        PATH: process.env.PATH,
      },
    },
  );
  assert.equal(result.status, 0, result.stderr);
  const parsed = JSON.parse(readFileSync(overlay, 'utf8'));
  assert.deepEqual(parsed, { TWENTY_MCP_TOKEN: 'say "hi"\\' });
});

test('openhands sync pushes the catalog and secret files without printing them', (t) => {
  const ctx = setup(t);
  const canonical = join(ctx.root, 'mcp.json');
  const secrets = join(ctx.root, 'secrets.json');
  writeFileSync(canonical, '{"mcpServers":{"astro-docs":{"url":"https://mcp.docs.astro.build/mcp"}}}\n');
  writeFileSync(secrets, '{"TWENTY_MCP_TOKEN":"file-secret-value"}\n');
  chmodSync(secrets, 0o600);
  const result = spawnSync('bash', [script, 'openhands'], {
    encoding: 'utf8',
    env: {
      PATH: `${ctx.bin}:${process.env.PATH}`,
      HOME: ctx.root,
      VM_NAME: 'byok-agent',
      CALLS: ctx.calls,
      MCP_CANONICAL: canonical,
      MCP_SECRETS: secrets,
      MCP_GUEST_PY: script,
      TWENTY_MCP_TOKEN: 'overlay-secret-value',
    },
  });
  assert.equal(result.status, 0, result.stderr);
  const text = `${result.stdout}\n${result.stderr}`;
  assert.doesNotMatch(text, /file-secret-value/);
  assert.doesNotMatch(text, /overlay-secret-value/);
  const calls = readFileSync(ctx.calls, 'utf8');
  assert.match(calls, /file push .*\/tmp\/config-mcp-canonical\.json -p --mode 0644/);
  assert.match(calls, /file push .*\/tmp\/config-mcp-secrets\.json -p --mode 0600/);
  assert.match(calls, /file push .*\/tmp\/config-mcp-overlay\.json -p --mode 0600/);
  assert.match(calls, /exec byok-agent -- python3 \/usr\/local\/bin\/guest_mcp\.py openhands/);
  assert.match(calls, /rm -f \/tmp\/config-mcp-canonical\.json \/tmp\/config-mcp-secrets\.json \/tmp\/config-mcp-overlay\.json/);
});
