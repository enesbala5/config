import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import vm from 'node:vm';

const gallery = new URL('../../herdr-t3-worktrees/', import.meta.url);
const src = readFileSync(new URL('mods/t3-toast/main.js', gallery), 'utf8');
const names = readFileSync(new URL('mods/t3-toast/name.js', gallery), 'utf8');
const layout = JSON.parse(readFileSync(new URL('layouts/herdr-t3-worktrees.json', gallery), 'utf8'));

function load(p, currentLayout = layout) {
  const commands = [], closes = [], timers = [], tasks = [];
  const cx = {
    notify() {}, spawn: fn => tasks.push(fn), timer: { after: (ms, fn) => timers.push([ms, fn]) },
  };
  const sandbox = {
    View: class {}, props: () => p, layout: () => currentLayout,
    run: (...args) => commands.push(args), closeOverlay: id => closes.push(id),
    agents: () => [{ address: 'host', space: 'space', tab_name: 'Fix tests' }],
    terminals: () => [{ address: 'child', parent: 'host', program: { icon: 'icons/pi.svg' }, labels: { 'pi.session': 'Herdr Popup Palette Styling' } }],
    spaces: () => [{ id: 'space', name: 'Config', tabs: [] }],
    shared: () => ({ space: 'project-icons/config.png' }),
  };
  const code = `${names.replace('export function', 'function')}\n${src.replace('export default class Toast', 'this.Toast = class Toast')}`;
  vm.runInNewContext(code.replace(/^import .*;$/gm, ''), sandbox);
  const toast = new sandbox.Toast();
  toast.init({}, cx);
  return { toast, sandbox, cx, tasks, commands, closes, timers };
}

test('native notifications are handed to the top-right rail before closing the original', async () => {
  const rail = layout.children.find(n => n.id === 'work').children.find(n => n.id === 'work-body').floating[0];
  assert.deepEqual([rail.edge, rail.align], ['top', 'end']);
  const note = { overlay: 'o1', title: 'Settings saved' };
  const { tasks, commands, closes } = load(note);
  await tasks[0]();
  assert.deepEqual(commands, [[`t3-toast.deliver:${JSON.stringify(note)}`]]);
  assert.deepEqual(closes, ['o1']);
  const fallback = load(note, {});
  assert.equal(fallback.toast.forward, false);
  assert.equal(fallback.tasks.length, 0);
});

test('a sub-agent notification uses the emitter program and its parent space artwork; notes expire independently', async () => {
  const { toast, sandbox, tasks, cx, timers } = load({ float: 'notification-rail' });
  const first = { overlay: 'o1', level: 'error', action: { name: 'agent.focus', args: { terminal: 'child' } } };
  const second = { overlay: 'o2', timeout: 1234 };
  const queue = [first, second];
  const stop = new Error('end test input');
  sandbox.nextCommand = async () => {
    if (!queue.length) throw stop;
    return `deliver:${JSON.stringify(queue.shift())}`;
  };
  await assert.rejects(tasks[0](cx), e => e === stop);
  assert.equal(toast.notes[0].note.overlay, 'o2');
  const { from } = toast.notes[1];
  assert.equal(from.program.icon, 'icons/pi.svg');
  assert.equal(from.title, 'Herdr Popup Palette Styling');
  assert.equal(from.space, 'Config');
  assert.equal(from.tab, 'Fix tests');
  assert.equal(from.artwork, 'project-icons/config.png');
  assert.deepEqual(timers.map(([ms]) => ms), [8000, 1234]);
  timers[1][1](cx);
  assert.equal(toast.notes.length, 1);
  timers[0][1](cx);
  assert.equal(toast.notes.length, 0);
});
