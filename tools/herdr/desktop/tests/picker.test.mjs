import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import vm from 'node:vm';

const mods = new URL('../../../../herdr-t3-worktrees/mods/', import.meta.url);
const source = readFileSync(new URL('t3-picker/main.js', mods), 'utf8');
const uiSource = readFileSync(new URL('t3-picker/palette-ui.js', mods), 'utf8');
const paletteSource = readFileSync(new URL('t3-palette/main.js', mods), 'utf8');
const { overlay } = JSON.parse(readFileSync(new URL('t3-picker/mod.json', mods), 'utf8'));
const commandOverlay = JSON.parse(readFileSync(new URL('t3-palette/mod.json', mods), 'utf8')).overlay;
const agentSource = readFileSync(new URL('agents-list/main.js', mods), 'utf8');
function load({ spaces = [], agents = [], terminals = [], storage = {} } = {}) {
  const calls = [], artwork = [], handlers = {}, surfaces = [];
  function element() {
    let id;
    const el = new Proxy({}, { get: (_, key) => {
      if (key === 'when') return (condition, fn) => condition ? fn(el) : el;
      if (key === 'id') return value => { id = value; return el; };
      if (key === 'bg') return color => { if (id === 'picker' || id === 'palette') surfaces.push(color); return el; };
      if (key.startsWith('on_')) return fn => { handlers[`${id}:${key}`] = fn; return el; };
      return () => el;
    } });
    return el;
  }
  const sandbox = {
    View: class {}, div: element, svg: path => { artwork.push(path); return element(); },
    image: path => { artwork.push(path); return element(); }, v_flex: element, h_flex: element, Input: { new: element },
    spaces: () => spaces, agents: () => agents, terminals: () => terminals,
    shared: key => storage[key], theme: () => ({ raised: '#303030', popover: '#202020', foreground: '#ffffff' }),
    settings: () => ({ zoom: 1 }),
    props: () => ({}), closeOverlay() {}, run: (...args) => calls.push(args),
    commands: () => ['tab.new', 'mod.open'].map(name => ({ name, args: [] })),
    layouts: () => [], themes: () => [], keys: () => [], win: () => ({}), localStorage: { setItem() {} },
  };
  vm.createContext(sandbox);
  const script = s => s.replace(/^import .*;\n/gm, '').replace(/^export (?:default )?/gm, '');
  vm.runInContext([uiSource, source, paletteSource].map(script).join('\n') + '\nthis.api = { Picker, Palette, sessionTitle, tabTitle, duration };', sandbox);
  const picker = new sandbox.api.Picker();
  Object.assign(picker, { filter: '', machines: [], selected: null, scroll: 0, followScroll: false });
  const palette = new sandbox.api.Palette();
  Object.assign(palette, { query: '', scroll: 0, at: 0, recent: [], mods: [] });
  return { ...sandbox.api, picker, palette, calls, artwork, handlers, surfaces };
}
const pi = { key: 'pi', name: 'Pi', icon: 'icons/pi.svg', tint: true };
const fixture = {
  spaces: [{ id: 'w1', name: 'config', active: true, status: 'working', tabs: [
    { id: 't1', name: '1', active: true, status: 'working' },
    { id: 't2', name: 'Release checklist', named: true, status: 'idle' },
    { id: 't3', name: '3' },
  ] }],
  agents: [
    { address: 'a1', tab: 't1', title: 'π · Herdr Picker Titles · config', program: pi },
    { address: 'a2', tab: 't2', title: 'Ignored session', program: pi },
  ],
};

test('title cleanup stays identical to the Agents pane', () => {
  const helper = (s, end) => s.slice(s.indexOf('const GLYPH'), s.indexOf(end)).trim();
  assert.equal(helper(source, '\nfunction duration'), helper(agentSource, 'const wtTag'));
});

test('unnamed tabs show cleaned session titles; named tabs and shells keep names', () => {
  const rows = load(fixture).picker.rows().filter(r => r.kind === 'ctx');
  assert.deepEqual(Array.from(rows, r => r.title), ['Herdr Picker Titles', 'Release checklist', '3']);
});

test('search matches session titles, original titles, programs, tab names and spaces', () => {
  const { picker } = load(fixture);
  for (const [filter, count] of [['picker titles', 1], ['ignored session', 1], ['pi', 2], ['checklist', 1], ['config', 3], ['missing', 0]]) {
    picker.filter = filter;
    assert.equal(picker.rows().filter(r => r.kind === 'ctx').length, count, filter);
  }
});

test('multiple agents contribute distinct titles and descendant counts', () => {
  const data = { ...fixture, agents: [...fixture.agents, { address: 'a3', tab: 't1', title: 'Second task', program: pi }], terminals: [
    { address: 'kid', parent: 'a1', state: 'live' },
    { address: 'grandkid', parent: 'kid', state: 'live' },
    { address: 'old', parent: 'a1', state: 'exited' },
  ] };
  const row = load(data).picker.rows().find(r => r.kind === 'ctx');
  assert.equal(row.title, 'Herdr Picker Titles · Second task');
  assert.equal(row.team, 2);
});

test('render and tab navigation keep existing tab IDs', () => {
  const { picker, calls } = load(fixture);
  assert.ok(picker.render());
  picker.go(picker.rows().find(r => r.kind === 'ctx'));
  assert.equal(calls[0][0], 'tab.select');
  assert.equal(calls[0][1].id, 't1');
});

test('agents come first across workspaces, ordered by status, then most recent state change', () => {
  const data = {
    spaces: [...fixture.spaces, { id: 'w2', name: 'coverlttr', machine: 'remote', tabs: [
      { id: 't4', name: 'Blocked agent', status: 'blocked' },
      { id: 't5', name: 'Finished agent', status: 'done' },
      { id: 't6', name: 'Newer working agent', status: 'working' },
    ] }],
    agents: [...fixture.agents, ...['t4', 't5', 't6'].map(tab => ({ tab, address: tab, program: pi }))],
    storage: { 'agents.changed': { a1: { at: 20 }, t6: { at: 40 } } },
  };
  const { picker } = load(data);
  const rows = picker.rows();
  assert.deepEqual(Array.from(rows.filter(r => r.kind === 'head'), r => r.title), ['Agents', 'Tabs', 'Spaces', 'Actions']);
  assert.deepEqual(Array.from(rows.filter(r => r.kind === 'ctx'), r => r.ctx.id), ['t4', 't5', 't6', 't1', 't2', 't3']);
  picker.filter = 'remote needs you';
  assert.deepEqual(Array.from(picker.rows().filter(r => r.kind === 'ctx'), r => r.ctx.id), ['t4']);
});

test('workspace artwork matches the sidebar, including branch glyphs for nested worktrees', () => {
  const { picker, calls, artwork } = load({ ...fixture, storage: { 'space.icons': { w1: 'project-icons/nix.png' } } });
  picker.render();
  assert.ok(artwork.includes('project-icons/nix.png'));
  picker.go(picker.rows().find(r => r.kind === 'workspace'));
  assert.equal(calls[0][0], 'space.select');
  assert.equal(calls[0][1].id, 'w1');
  const nested = load({ ...fixture, storage: { 'space.icons': { w1: 'branch' } } });
  nested.picker.render();
  assert.ok(nested.artwork.includes('mods/workspace-chrome/branch.svg'));
});

test('glass palette uses its own translucent frame with space below the tab bar', () => {
  const { picker, palette, surfaces } = load(fixture);
  picker.render();
  palette.render();
  assert.equal(overlay.frame, 'none');
  assert.equal(overlay.offset, 52);
  assert.deepEqual(commandOverlay, overlay);
  assert.deepEqual(surfaces, ['#202020eb', '#202020eb']);
});

test('command palette keeps fuzzy commands and jumps to the T3 Go to picker', () => {
  const { palette, calls } = load(fixture);
  palette.query = 'ntab';
  assert.equal(palette.rows()[0].e.title, 'New tab');
  palette.query = 'goto';
  palette.go(palette.rows()[0].e);
  assert.equal(calls[0][0], 'mod.open');
  assert.equal(calls[0][1].name, 't3-picker');
});

test('the desktop keymaps swap Ctrl+P and Ctrl+Shift+P', () => {
  for (const url of [new URL('../keys.json', import.meta.url), new URL('../keys.json', mods)]) {
    const { global: keys } = JSON.parse(readFileSync(url, 'utf8'));
    assert.equal(keys['ctrl-p'], 'mod.open:t3-palette');
    assert.equal(keys['ctrl-shift-p'], 'mod.open:t3-picker');
    assert.equal(keys['ctrl-alt-p'], 'mod.open:t3-picker');
  }
});

test('keyboard opens on the first agent, skips headings, and handles no results', () => {
  const { picker, handlers } = load(fixture);
  const cx = { stop_propagation() {}, notify() {} };
  picker.render();
  assert.equal(picker.selected, 'tab-t1');
  handlers['picker:on_key_down']({ key: 'down' }, cx);
  assert.equal(picker.selected, 'tab-t2');
  handlers['picker:on_key_down']({ key: 'down' }, cx);
  assert.equal(picker.selected, 'tab-t3');
  picker.filter = 'not found';
  picker.render();
  handlers['picker:on_key_down']({ key: 'down' }, cx);
  assert.equal(picker.selected, null);
});

test('unhelpful titles fall back; durations match Agents pane units', () => {
  const { sessionTitle, tabTitle, duration } = load();
  for (const title of ['', 'Pi', 'π', 'e@host']) assert.equal(sessionTitle(title, pi, 'config'), null, title);
  assert.equal(tabTitle({ name: '1' }, [{ title: 'Pi', program: pi }], 'config'), '1');
  assert.deepEqual([0, 60000, 3600000, 86400000].map(duration), ['<1m', '1m', '1h', '1d']);
});
