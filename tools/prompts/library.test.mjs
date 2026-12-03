import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { mkdirSync, mkdtempSync, readFileSync, readlinkSync, readdirSync, rmSync, statSync, symlinkSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import test from 'node:test';
import { parseLibrary, publish } from './library.mjs';

const script = fileURLToPath(new URL('./library.mjs', import.meta.url));
const fixture = JSON.stringify({ 'fixture-note': { description: 'Synthetic template', body: 'Synthetic test marker\n' } });
function sandbox(t) {
  const dir = mkdtempSync(join(tmpdir(), 'prompt-library-test-'));
  t.after(() => rmSync(dir, { recursive: true, force: true }));
  return dir;
}

test('prints --help / -h with apply and reload steps', () => {
  for (const flag of ['--help', '-h']) {
    const result = spawnSync(process.execPath, [script, flag], { encoding: 'utf8' });
    assert.equal(result.status, 0, result.stderr);
    assert.match(result.stdout, /edit <name>/);
    assert.match(result.stdout, /nixos-rebuild-switch framework-13/);
    assert.match(result.stdout, /\/reload in Pi/);
    assert.match(result.stdout, /does not install/);
  }
});

test('validates names, collisions and entry shape without printing prompt text', () => {
  assert.equal(parseLibrary(fixture).size, 1);
  for (const name of ['../escape', 'Upper', 'model', 'public-demo']) {
    assert.throws(() => parseLibrary(JSON.stringify({ [name]: { body: 'body' } }), ['public-demo']));
  }
  for (const input of ['null', '[]', '{bad with private text}', '{"valid":{"body":" "}}', '{"valid":{"body":"body","description":"line\\nbreak"}}']) {
    assert.throws(() => parseLibrary(input), error => !error.message.includes('private text'));
  }
});

test('publishes both adapters and prunes removed files as a generation', t => {
  const dir = sandbox(t);
  publish(parseLibrary(fixture), dir);
  const previous = readlinkSync(join(dir, 'current'));
  for (const harness of ['pi', 'opencode']) {
    const path = join(dir, 'current', harness, 'fixture-note.md');
    assert.equal(statSync(path).mode & 0o777, 0o600);
    assert.match(readFileSync(path, 'utf8'), /Synthetic test marker/);
  }
  publish(parseLibrary('{}'), dir);
  assert.notEqual(readlinkSync(join(dir, 'current')), previous);
  assert.deepEqual(readdirSync(join(dir, 'current', 'pi')), []);
  assert.equal(readdirSync(dir).length, 2);
});

test('protects unmanaged runtime targets and bad input leaves the last good generation', t => {
  const dir = sandbox(t);
  symlinkSync('/unmanaged', join(dir, 'current'));
  assert.throws(() => publish(parseLibrary(fixture), dir), /unmanaged/);
  assert.equal(readlinkSync(join(dir, 'current')), '/unmanaged');
  rmSync(join(dir, 'current'));
  publish(parseLibrary(fixture), dir);
  const good = readlinkSync(join(dir, 'current'));
  const invalid = join(dir, 'invalid.json');
  writeFileSync(invalid, '{invalid with private text}', { mode: 0o600 });
  const result = spawnSync(process.execPath, [script, 'render', invalid, dir], { encoding: 'utf8' });
  assert.equal(result.status, 1);
  assert.doesNotMatch(result.stderr, /private text/);
  assert.equal(readlinkSync(join(dir, 'current')), good);
});

test('agenix CLI edits and lists with a disposable SSH key, protects cancellation and failed decrypts', t => {
  const dir = sandbox(t);
  const runtime = join(dir, 'runtime');
  const library = join(dir, 'tools/prompts/private');
  mkdirSync(runtime, { mode: 0o700 });
  mkdirSync(library, { recursive: true });
  const identity = join(dir, 'identity');
  const keygen = spawnSync('ssh-keygen', ['-q', '-t', 'ed25519', '-N', '', '-f', identity], { encoding: 'utf8' });
  assert.equal(keygen.status, 0, keygen.stderr);
  const publicKey = readFileSync(`${identity}.pub`, 'utf8').trim();
  writeFileSync(join(library, 'agenix-rules.nix'), `{ "prompts.json.age".publicKeys = [ ${JSON.stringify(publicKey)} ]; }\n`);
  const cipher = join(library, 'prompts.json.age');
  const env = { ...process.env, PROMPT_LIBRARY_REPO: dir, PROMPT_LIBRARY_IDENTITY: identity, XDG_RUNTIME_DIR: runtime };
  const run = (args, extra = {}) => spawnSync(process.execPath, [script, ...args], { env: { ...env, ...extra }, encoding: 'utf8' });
  const editing = { PROMPT_LIBRARY_EDITOR: 'sh -c \'printf "%s\\n" "Synthetic body" > "$1"\' test' };
  const edited = run(['edit', 'fixture-note'], editing);
  assert.equal(edited.status, 0, edited.stderr);
  assert.match(edited.stdout, /Saved \/fixture-note/);
  const before = readFileSync(cipher);
  assert.match(before.toString('latin1'), /^age-encryption.org\/v1/);
  assert.doesNotMatch(before.toString('latin1'), /Synthetic body/);
  assert.equal(run(['list']).stdout, 'fixture-note\n');
  const cancelled = run(['edit', 'fixture-note'], { PROMPT_LIBRARY_EDITOR: 'false' });
  assert.equal(cancelled.status, 1);
  assert.match(cancelled.stderr, /not changed/);
  const wrongIdentity = run(['edit', 'fixture-note'], { ...editing, PROMPT_LIBRARY_IDENTITY: join(dir, 'not-a-key') });
  assert.equal(wrongIdentity.status, 1);
  assert.match(wrongIdentity.stderr, /could not decrypt/);
  assert.deepEqual(readFileSync(cipher), before);
  assert.deepEqual(readdirSync(runtime), []);
  assert.deepEqual(readdirSync(library).sort(), ['agenix-rules.nix', 'prompts.json.age']);
  const confirm = spawnSync('script', ['-qefc', `'${process.execPath}' '${script}' remove fixture-note`, '/dev/null'], { input: 'y\n', env, encoding: 'utf8', timeout: 7000 });
  assert.equal(confirm.status, 0, confirm.stdout + confirm.stderr);
  assert.match(confirm.stdout, /Removed \/fixture-note/);
  assert.equal(run(['list']).stdout, '');
});
