// Run: node --test tools/incus/utils/tests/sync-managed-skills.test.mjs
// Fake incus. Never talks to a real guest.
import test from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { chmodSync, mkdirSync, mkdtempSync, readFileSync, rmSync, statSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';

const script = fileURLToPath(new URL('../sync-managed-skills.sh', import.meta.url));

function writeSkill(dir, name, body = '# skill\n') {
  const skill = join(dir, name);
  mkdirSync(skill, { recursive: true });
  writeFileSync(join(skill, 'SKILL.md'), body);
}

function setup(t) {
  const root = mkdtempSync(join(tmpdir(), 'sync-skills-'));
  t.after(() => rmSync(root, { recursive: true, force: true }));
  const guest = join(root, 'guest');
  const bin = join(root, 'bin');
  const srcA = join(root, 'src-a');
  const srcB = join(root, 'src-b');
  mkdirSync(guest, { recursive: true });
  mkdirSync(bin, { recursive: true });
  const incus = join(bin, 'incus');
  writeFileSync(
    incus,
    `#!/usr/bin/env bash
set -euo pipefail
guest="\${GUEST_FS:?}"
if [[ "\$1" == "file" && "\$2" == "push" ]]; then
  src="\$3"
  spec="\$4"
  rel="\${spec#*/}"
  rel="\${rel#/}"
  mkdir -p "\$(dirname "\$guest/\$rel")"
  cp "\$src" "\$guest/\$rel"
  exit 0
fi
if [[ "\$1" == "exec" ]]; then
  shift 2
  if [[ "\${1:-}" == "--" ]]; then shift; fi
  args=()
  for a in "\$@"; do
    if [[ "\$a" == /* ]]; then args+=("\$guest\$a"); else args+=("\$a"); fi
  done
  "\${args[@]}"
  exit \$?
fi
echo "unexpected incus invocation: \$*" >&2
exit 1
`,
  );
  chmodSync(incus, 0o755);
  const push = join(root, 'push-files.sh');
  writeFileSync(
    push,
    `#!/usr/bin/env bash
set -euo pipefail
src="\$1"
dest="\${2#/}"
mkdir -p "\$GUEST_FS/\$dest"
if [[ -d "\$src" ]]; then
  cp -a "\$src"/. "\$GUEST_FS/\$dest/"
fi
`,
  );
  chmodSync(push, 0o755);
  return { root, guest, bin, srcA, srcB, push };
}

function run(ctx, dest, sources) {
  return spawnSync('bash', [script, dest, ...sources], {
    encoding: 'utf8',
    env: {
      ...process.env,
      PATH: `${ctx.bin}:${process.env.PATH}`,
      VM_NAME: 'byok-agent',
      GUEST_FS: ctx.guest,
      PUSH_FILES: ctx.push,
    },
  });
}

function guestFile(ctx, path) {
  return readFileSync(join(ctx.guest, path), 'utf8');
}

function guestExists(ctx, path) {
  try {
    statSync(join(ctx.guest, path));
    return true;
  } catch {
    return false;
  }
}

test('first sync prunes adopted leftovers and keeps loose files', (t) => {
  const ctx = setup(t);
  writeSkill(ctx.srcA, 'alpha');
  writeSkill(ctx.srcB, 'beta');
  writeSkill(join(ctx.guest, 'root/.agents/skills'), 'gamma');
  mkdirSync(join(ctx.guest, 'root/.agents/skills/notes'), { recursive: true });
  writeFileSync(join(ctx.guest, 'root/.agents/skills/rules.md'), '# rule\n');

  const first = run(ctx, '/root/.agents/skills', [ctx.srcA, ctx.srcB]);
  assert.equal(first.status, 0, first.stderr);
  assert.match(guestFile(ctx, 'root/.agents/skills/.config-origin'), /^alpha\nbeta\n/m);
  assert.match(guestFile(ctx, 'root/.agents/skills/alpha/SKILL.md'), /# skill/);
  assert.match(guestFile(ctx, 'root/.agents/skills/beta/SKILL.md'), /# skill/);
  assert.equal(guestExists(ctx, 'root/.agents/skills/gamma/SKILL.md'), false);
  assert.match(guestFile(ctx, 'root/.agents/skills/rules.md'), /# rule/);
  assert.equal(guestExists(ctx, 'root/.agents/skills/notes'), true);

  rmSync(join(ctx.srcB, 'beta'), { recursive: true });
  const second = run(ctx, '/root/.agents/skills', [ctx.srcA, ctx.srcB]);
  assert.equal(second.status, 0, second.stderr);
  assert.match(second.stdout, /beta/);
  assert.equal(guestExists(ctx, 'root/.agents/skills/beta/SKILL.md'), false);
  assert.match(guestFile(ctx, 'root/.agents/skills/alpha/SKILL.md'), /# skill/);
  assert.match(guestFile(ctx, 'root/.agents/skills/.config-origin'), /^alpha\n/m);
  assert.doesNotMatch(guestFile(ctx, 'root/.agents/skills/.config-origin'), /beta/);

  writeSkill(join(ctx.guest, 'root/.agents/skills'), 'local-only');
  const third = run(ctx, '/root/.agents/skills', [ctx.srcA, ctx.srcB]);
  assert.equal(third.status, 0, third.stderr);
  assert.match(guestFile(ctx, 'root/.agents/skills/local-only/SKILL.md'), /# skill/);
});

test('keep list protects a guest skill on the adopting first sync', (t) => {
  const ctx = setup(t);
  writeSkill(ctx.srcA, 'alpha');
  const dest = join(ctx.guest, 'root/.hermes/shared-skills');
  writeSkill(dest, 'gamma');
  writeFileSync(join(dest, '.config-origin-keep'), '# local\ngamma\n');

  const result = run(ctx, '/root/.hermes/shared-skills', [ctx.srcA]);
  assert.equal(result.status, 0, result.stderr);
  assert.match(guestFile(ctx, 'root/.hermes/shared-skills/gamma/SKILL.md'), /# skill/);
  assert.match(guestFile(ctx, 'root/.hermes/shared-skills/alpha/SKILL.md'), /# skill/);
  assert.doesNotMatch(guestFile(ctx, 'root/.hermes/shared-skills/.config-origin'), /gamma/);
});

test('refuses an unsafe origin name without deleting', (t) => {
  const ctx = setup(t);
  writeSkill(ctx.srcA, 'alpha');
  const dest = join(ctx.guest, 'root/.agents/skills');
  writeSkill(dest, 'alpha');
  writeFileSync(join(dest, '.config-origin'), '../etc\nalpha\n');

  const result = run(ctx, '/root/.agents/skills', [ctx.srcA]);
  assert.notEqual(result.status, 0);
  assert.match(result.stderr, /unsafe skill name/);
  assert.match(guestFile(ctx, 'root/.agents/skills/alpha/SKILL.md'), /# skill/);
});

test('refuses to prune when every source directory is missing', (t) => {
  const ctx = setup(t);
  writeSkill(join(ctx.guest, 'root/.agents/skills'), 'alpha');
  const result = run(ctx, '/root/.agents/skills', [join(ctx.root, 'missing')]);
  assert.notEqual(result.status, 0);
  assert.match(result.stderr, /none of the skill source directories exist/);
  assert.match(guestFile(ctx, 'root/.agents/skills/alpha/SKILL.md'), /# skill/);
});
