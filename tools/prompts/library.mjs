import {
  chmodSync, existsSync, lstatSync, mkdirSync, mkdtempSync, readdirSync,
  readFileSync, readlinkSync, renameSync, rmSync, symlinkSync, writeFileSync,
} from 'node:fs';
import { homedir } from 'node:os';
import { basename, dirname, join, resolve } from 'node:path';
import { spawn, spawnSync } from 'node:child_process';
import { createInterface } from 'node:readline/promises';
import { pathToFileURL } from 'node:url';

const filename = 'prompts.json.age';
const maxBytes = 1024 * 1024;
const reserved = new Set(`settings model models tree thinking scoped-models export import share bug copy name session sessions changelog hotkeys fork trust login logout new compact resume reload quit exit help connect status undo redo init review goal diff agent agents mcp themes theme timeline rename editor commands sidebar-tui rewind constructor`.split(' '));
const safeName = /^[a-z][a-z0-9]*(?:-[a-z0-9]+)*$/;
const descriptionLine = /^description: (".*")$/;

export function validateName(name, publicNames = []) {
  if (typeof name !== 'string' || name.length > 64 || !safeName.test(name)) {
    throw Error('Use a lowercase command name like review-diff (up to 64 characters).');
  }
  if (reserved.has(name) || publicNames.includes(name)) throw Error(`/${name} is reserved or already public.`);
}

export function parseLibrary(input, publicNames = []) {
  if (Buffer.byteLength(input) > maxBytes) throw Error('The prompt library exceeds 1 MiB.');
  let json;
  try { json = JSON.parse(input); } catch { throw Error('Invalid library JSON.'); }
  if (!json || typeof json !== 'object' || Array.isArray(json)) throw Error('The library must be a JSON object.');
  const entries = new Map();
  for (const [name, entry] of Object.entries(json)) {
    validateName(name, publicNames);
    if (!entry || typeof entry !== 'object' || Array.isArray(entry) || Object.keys(entry).some(key => !['description', 'body'].includes(key))) {
      throw Error(`Invalid record for /${name}.`);
    }
    if (typeof entry.body !== 'string' || !entry.body.trim() || entry.body.includes('\0')) {
      throw Error(`/${name} needs a nonempty Markdown body.`);
    }
    if (entry.description !== undefined && (typeof entry.description !== 'string' || entry.description.length > 160 || /[\r\n\x00-\x1f]/.test(entry.description))) {
      throw Error(`/${name} needs a one-line description of at most 160 characters.`);
    }
    entries.set(name, entry);
  }
  return entries;
}

function markdown(name, entry) {
  // OpenCode parses command placeholders itself; this adapter does not inject any.
  return `---\ndescription: ${JSON.stringify(entry.description || name)}\n---\n${entry.body}`;
}

function publicNamesAt(path) {
  if (!path || !existsSync(path)) return [];
  return readdirSync(path, { recursive: true }).filter(name => name.endsWith('.md')).map(name => basename(name, '.md'));
}

function readLink(path) {
  try { return readlinkSync(path); } catch (error) {
    if (error.code === 'ENOENT') return null;
    throw error;
  }
}

export function publish(entries, runtime) {
  const stat = lstatSync(runtime);
  if (!stat.isDirectory() || stat.uid !== process.getuid() || (stat.mode & 0o077)) throw Error('Refusing to publish into a non-private runtime directory.');
  const current = join(runtime, 'current');
  const previous = readLink(current);
  if (previous && !/^gen-[A-Za-z0-9]+$/.test(previous)) throw Error('Refusing to replace an unmanaged current link.');
  const generation = mkdtempSync(join(runtime, 'gen-'));
  const tempLink = join(runtime, `.${basename(generation)}-link`);
  let installed = false;
  try {
    for (const harness of ['pi', 'opencode']) {
      mkdirSync(join(generation, harness), { mode: 0o700 });
      for (const [name, entry] of entries) {
        writeFileSync(join(generation, harness, `${name}.md`), markdown(name, entry), { mode: 0o600, flag: 'wx' });
      }
    }
    symlinkSync(basename(generation), tempLink);
    renameSync(tempLink, current);
    installed = true;
  } finally {
    if (!installed) {
      rmSync(tempLink, { force: true });
      rmSync(generation, { recursive: true, force: true });
    }
  }
  for (const old of readdirSync(runtime)) {
    if (/^gen-[A-Za-z0-9]+$/.test(old) && old !== basename(generation)) {
      rmSync(join(runtime, old), { force: true, recursive: true });
    }
  }
}

function agenix(args, { identity, dir, scratch, input }) {
  const result = spawnSync(process.env.PROMPT_LIBRARY_AGENIX || 'agenix', [...args, filename, '-i', identity], {
    cwd: dir, env: { ...process.env, AGENIX_RULES: join(dir, 'agenix-rules.nix'), ...(scratch ? { TMPDIR: scratch } : {}) },
    input, maxBuffer: maxBytes + 65536,
  });
  if (result.status !== 0) throw Error(`Agenix ${args[0] === '-d' ? 'could not decrypt the library; check the identity and recipients' : 'could not encrypt the library; check the recipient rules'}.`);
  return result.stdout;
}

function optionalRead(path) {
  try {
    if (!lstatSync(path).isFile()) throw Error('Refusing to use an unmanaged library path.');
    return readFileSync(path);
  } catch (error) {
    if (error.code === 'ENOENT') return null;
    throw error;
  }
}

function decodeEdit(text) {
  const normalized = text.replaceAll('\r\n', '\n');
  if (!normalized.startsWith('---\n')) return { body: normalized };
  const match = normalized.match(/^---\n([^\n]*)\n---\n/);
  const description = match?.[1].match(descriptionLine);
  if (!description) return { body: normalized };
  let value;
  try { value = JSON.parse(description[1]); } catch { throw Error('Use a double-quoted, JSON-style description.'); }
  return { ...(value ? { description: value } : {}), body: normalized.slice(match[0].length) };
}

function waitForEditor(editor, file) {
  return new Promise((resolveEdit, rejectEdit) => {
    const child = spawn('sh', ['-c', `exec ${editor} "$1"`, 'prompt-library-editor', file], { stdio: 'inherit' });
    let interrupted = false;
    const onSignal = () => { interrupted = true; child.kill('SIGINT'); };
    process.on('SIGINT', onSignal);
    child.once('error', rejectEdit);
    child.once('close', (code) => {
      process.off('SIGINT', onSignal);
      resolveEdit(code === 0 && !interrupted);
    });
  });
}

async function editLibrary(action, name) {
  const repo = resolve(process.env.PROMPT_LIBRARY_REPO || join(homedir(), 'config'));
  const dir = join(repo, 'tools/prompts/private');
  const identity = resolve(process.env.PROMPT_LIBRARY_IDENTITY || join(homedir(), '.ssh/id_ed25519'));
  const options = { identity, dir };
  const publicNames = publicNamesAt(join(repo, 'tools/pi/agent/prompts'));
  const source = join(dir, filename);
  if (action !== 'list') validateName(name, publicNames);
  const before = optionalRead(source);
  const entries = before ? parseLibrary(agenix(['-d'], options), publicNames) : new Map();
  if (action === 'list') {
    for (const key of [...entries.keys()].sort()) console.log(key);
    return;
  }
  if (!process.stdin.isTTY && process.env.PROMPT_LIBRARY_EDITOR === undefined) throw Error('Use an interactive terminal to edit prompts.');
  if (!process.env.XDG_RUNTIME_DIR) throw Error('XDG_RUNTIME_DIR is required for private editor scratch files.');
  const runtime = lstatSync(process.env.XDG_RUNTIME_DIR);
  if (!runtime.isDirectory() || runtime.uid !== process.getuid() || (runtime.mode & 0o077)) throw Error('XDG_RUNTIME_DIR must be a private directory owned by you.');
  const scratch = mkdtempSync(join(process.env.XDG_RUNTIME_DIR, 'prompt-library.'));
  let stage;
  try {
    if (action === 'remove') {
      if (!entries.has(name)) throw Error(`No such prompt: /${name}.`);
      if (!process.stdin.isTTY) throw Error('Removal needs interactive confirmation.');
      const rl = createInterface({ input: process.stdin, output: process.stdout });
      try {
        if ((await rl.question(`Remove /${name}? [y/N] `)).trim().toLowerCase() !== 'y') return;
      } finally { rl.close(); }
      entries.delete(name);
    } else {
      const file = join(scratch, `${name}.md`);
      const old = entries.get(name);
      const initial = `---\ndescription: ${JSON.stringify(old?.description || '')}\n---\n${old?.body || ''}`;
      writeFileSync(file, initial, { mode: 0o600, flag: 'wx' });
      const editor = process.env.PROMPT_LIBRARY_EDITOR || process.env.VISUAL || process.env.EDITOR || 'vi';
      if (!await waitForEditor(editor, file)) throw Error('Editor did not complete; the encrypted library was not changed.');
      const edited = optionalRead(file);
      if (!edited || edited.toString() === initial) {
        console.log('No changes saved.');
        return;
      }
      entries.set(name, decodeEdit(edited.toString()));
    }
    const data = JSON.stringify(Object.fromEntries(entries), null, 2) + '\n';
    parseLibrary(data, publicNames);
    // Stage only public rules and ciphertext next to the original. Rename on
    // the same filesystem so even an interrupted encryption never truncates it.
    stage = mkdtempSync(join(dir, '.prompt-library-'));
    writeFileSync(join(stage, 'agenix-rules.nix'), readFileSync(join(dir, 'agenix-rules.nix')), { mode: 0o600 });
    agenix(['-e'], { ...options, dir: stage, scratch, input: data });
    if (agenix(['-d'], { ...options, dir: stage }).toString() !== data) throw Error('Could not verify the new ciphertext.');
    const now = optionalRead(source);
    if (before ? !now?.equals(before) : now !== null) throw Error('The encrypted file changed while editing; retry with the latest library.');
    const staged = join(stage, filename);
    chmodSync(staged, 0o600);
    renameSync(staged, source);
    console.log(`${action === 'remove' ? 'Removed' : 'Saved'} /${name} in ${source}. Apply your Nix configuration to update harnesses; commit and push to back it up.`);
  } finally {
    if (stage) rmSync(stage, { recursive: true, force: true });
    rmSync(scratch, { recursive: true, force: true });
  }
}

const help = `Usage: prompt-library <command>

Commands:
  edit <name>     Open a prompt in your editor; saves into the encrypted library
  remove <name>   Delete a prompt from the encrypted library (asks first)
  list            Print prompt names

How it works:
  One encrypted file feeds /name templates in Pi and OpenCode:
    tools/prompts/private/prompts.json.age
  Edit updates only that ciphertext. It does not install harness files or
  push a GitHub backup — those are separate steps.

For changes to show up in an agent:
  1. Save   prompt-library edit <name>
  2. Apply  nixos-rebuild-switch framework-13
            Home Manager decrypts and writes the local copies:
              ~/.pi/agent/private-prompts/<name>.md
              ~/.config/opencode/commands/<name>.md
  3. Reload /reload in Pi, or reload/restart OpenCode

Optional backup (does not install locally):
  Commit and push the updated .age file. Applying does not push; pushing does
  not update the harnesses.

Editor: $PROMPT_LIBRARY_EDITOR, else $VISUAL, else $EDITOR, else vi
  PROMPT_LIBRARY_EDITOR='zeditor --new --wait' prompt-library edit review-diff`;

async function main(args) {
  const [action, first, second, third] = args;
  if (action === 'render' && (args.length === 3 || args.length === 4)) {
    publish(parseLibrary(readFileSync(first), publicNamesAt(third)), second);
  } else if ((action === 'list' && args.length === 1) || (['edit', 'remove'].includes(action) && args.length === 2)) {
    await editLibrary(action, first);
  } else if (!action || action === '--help' || action === '-h') {
    console.log(help);
  } else {
    throw Error('Usage: prompt-library edit <name> | remove <name> | list\nSee prompt-library --help.');
  }
}

if (process.argv[1] && import.meta.url === pathToFileURL(resolve(process.argv[1])).href) {
  main(process.argv.slice(2)).catch(error => {
    // Avoid printing system errors containing unexpected paths or parser snippets.
    console.error(`prompt-library: ${error.code ? `Operation failed (${error.code}).` : error.message}`);
    process.exitCode = 1;
  });
}
