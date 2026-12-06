import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { existsSync, mkdtempSync, readFileSync, realpathSync, rmSync, writeFileSync } from "node:fs";
import { registerHooks, stripTypeScriptTypes } from "node:module";
import { tmpdir } from "node:os";
import { delimiter, dirname, join, resolve } from "node:path";
import { setTimeout as delay } from "node:timers/promises";
import { fileURLToPath, pathToFileURL } from "node:url";
import test from "node:test";

// Resolve the installed Pi, not a second npm copy of its editor. Nix's wrapper
// lives beside lib/pi/node_modules; npm installs work via `npm root -g`.
function installedModules() {
	const candidates = [process.env.PI_NODE_MODULES];
	for (const dir of (process.env.PATH ?? "").split(delimiter)) {
		const bin = join(dir, "pi");
		if (!existsSync(bin)) continue;
		const root = resolve(dirname(realpathSync(bin)), "..");
		candidates.push(join(root, "lib/pi/node_modules"), join(root, "lib/node_modules"));
	}
	try { candidates.push(execFileSync("npm", ["root", "-g"], { encoding: "utf8" }).trim()); } catch {}
	const found = candidates.find((dir) => dir && existsSync(join(dir, "@earendil-works/pi-coding-agent/dist/index.js")));
	assert.ok(found, "Install Pi or set PI_NODE_MODULES to its node_modules directory");
	return found;
}
const modules = installedModules();
const packagePath = (name, path) => pathToFileURL(join(modules, `@earendil-works/${name}`, path)).href;
const extensionUrl = new URL("../agent/extensions/ctrl-p-slash.ts", import.meta.url).href;
const hooks = registerHooks({
	resolve(specifier, context, next) {
		if (["@earendil-works/pi-coding-agent", "@earendil-works/pi-tui"].includes(specifier)) {
			return next(pathToFileURL(join(modules, specifier, "dist/index.js")).href, context);
		}
		return next(specifier, context);
	},
	load(url, context, next) {
		if (url !== extensionUrl) return next(url, context);
		return { format: "module", source: stripTypeScriptTypes(readFileSync(fileURLToPath(url), "utf8")), shortCircuit: true };
	},
});
const { default: extension, SlashEditor, BUILTIN_COMMANDS, inlineSlashProvider, mcpMentions, expandMcpMentions } = await import(extensionUrl);
const { composerRule, headerLine, ICONMARK, modeBadge, mountMinimalChrome, shortenPath, quietMcpAnnouncements } = await import("../agent/ui/minimal.ts");
const { default: compactTools } = await import("../agent/extensions/compact-tools.ts");
const { CombinedAutocompleteProvider, ScrollView, rgbColor, setKeybindings, stripTerminalSequences, visibleWidth, VStack } = await import("@earendil-works/pi-tui");
const { renderLayoutFrame } = await import(packagePath("pi-tui", "dist/layout.js"));
const { KeybindingsManager } = await import(packagePath("pi-coding-agent", "dist/core/keybindings.js"));
const { createBashToolDefinition, InteractiveMode } = await import("@earendil-works/pi-coding-agent");
const { ToolExecutionComponent } = await import(packagePath("pi-coding-agent", "dist/modes/interactive/components/tool-execution.js"));
const { initTheme, loadThemeFromPath } = await import(packagePath("pi-coding-agent", "dist/modes/interactive/theme/theme.js"));
initTheme("dark");
const { BUILTIN_SLASH_COMMANDS } = await import(packagePath("pi-coding-agent", "dist/core/slash-commands.js"));
hooks.deregister();

const plain = (text) => text;
const theme = { borderColor: plain, selectList: { selectedPrefix: plain, selectedText: plain, description: plain, scrollInfo: plain, noMatch: plain } };
const resources = [
	{ name: "widget", source: "extension" },
	{ name: "review", source: "prompt" },
	{ name: "skill:testing", source: "skill" },
];
const commands = [...BUILTIN_SLASH_COMMANDS, ...resources];
test("tool rows show a header and at most two output lines, and expand with native bash output", () => {
	let resolveRenderer;
	compactTools({ registerToolRenderer(resolve) { resolveRenderer = resolve; } });
	const bash = createBashToolDefinition(process.cwd());
	const args = { command: "printf 世界\nprintf second\nprintf third" };
	const row = new ToolExecutionComponent("bash", "test-bash", args, {}, resolveRenderer("bash", () => bash), { requestRender() {} }, process.cwd());
	const lines = (width) => row.render(width).map((line) => stripTerminalSequences(line).trim()).filter(Boolean);
	row.markExecutionStarted();
	assert.match(lines(80)[0], /bash running/);

	const result = { content: [{ type: "text", text: "hidden log line\nfirst log line\nsecond log line\n" }], isError: true, durationMs: 3000 };
	row.updateResult(result, true);
	try {
		row.setExpanded(true);
		assert.ok(lines(80).includes("second log line"));
		row.setExpanded(false);
	} finally {
		row.updateResult(result); // Also ends the native timer after collapsing mid-run.
	}
	assert.deepEqual(lines(80), ["bash failed · printf 世界 printf second printf third", "… first log line", "second log line"]);
	assert.equal(lines(18).length, 3);
	assert.ok(row.render(18).every((line) => visibleWidth(line) <= 18));

	row.setExpanded(true);
	assert.ok(lines(80).includes("printf second"));
	assert.ok(lines(80).includes("hidden log line"));
	assert.ok(lines(80).includes("second log line"));
	assert.ok(lines(80).includes("Took 3.0s"));
	row.setExpanded(false);
	assert.equal(lines(80).length, 3);
});

test("unregistered MCP tools can still expand to multiline output", () => {
	let resolveRenderer;
	compactTools({ registerToolRenderer(resolve) { resolveRenderer = resolve; } });
	const name = "mcp__example__lookup";
	const row = new ToolExecutionComponent(name, "test-mcp", { id: 1 }, {}, resolveRenderer(name, () => undefined), { requestRender() {} }, process.cwd());
	row.updateResult({ content: [{ type: "text", text: "line one\nline two" }] });
	const lines = () => row.render(80).map((line) => stripTerminalSequences(line).trim()).filter(Boolean);
	assert.deepEqual(lines(), ["example/lookup", "line one", "line two"]);
	assert.equal(row.handleMouse({ type: "click", button: "left", x: 1, y: 1, width: 80, height: 4 })?.handled, true);
	assert.ok(lines().includes('"id": 1'));
	assert.ok(lines().includes("line one"));
	assert.ok(lines().includes("line two"));
});

test("Pi loads both Circus palettes", () => {
	for (const [name, appearance] of [["circus", "dark"], ["circus-light", "light"]]) {
		const path = fileURLToPath(new URL(`../agent/themes/${name}.json`, import.meta.url));
		assert.equal(loadThemeFromPath(path).appearance, appearance);
	}
});

const tick = () => new Promise(setImmediate);
async function waitFor(predicate) {
	for (let i = 0; i < 100; i++) {
		if (predicate()) return;
		await delay(5);
	}
	assert.fail("Timed out waiting for editor/dispatcher");
}
function fixture(options = {}) {
	const kb = new KeybindingsManager(options.bindings);
	setKeybindings(kb);
	const errors = [], submitted = [], changes = [];
	let active = true;
	const tui = { terminal: { rows: 40, columns: 120 }, requestRender() {} };
	const editor = new SlashEditor(tui, theme, kb, {
		getCommands: () => resources,
		getMcpMentions: options.getMcpMentions,
		getComposerStatus: options.getComposerStatus,
		isActive: () => active,
		onError: (message) => errors.push(message),
	});
	editor.onSubmit = options.submit ?? ((text) => submitted.push(text));
	editor.onChange = (text) => changes.push(text);
	editor.setAutocompleteProvider(options.provider ?? new CombinedAutocompleteProvider(commands, tmpdir()));
	return { editor, errors, submitted, changes, tui, deactivate: () => { active = false; } };
}
function type(editor, text) { for (const char of text) editor.handleInput(char); }
async function suggest(editor, text) {
	type(editor, text);
	await waitFor(() => editor.isShowingAutocomplete());
	// The menu can be visible while a newer query is still pending.
	await delay(10);
}
function deferred() {
	let resolve, reject;
	const promise = new Promise((yes, no) => { resolve = yes; reject = no; });
	return { promise, resolve, reject };
}

// Use the real interactive dispatcher and selector focus lifecycle without
// credentials, model requests, a terminal process, or writes to user settings.
function nativeFixture() {
	const f = fixture();
	const container = { children: [], clear() { this.children = []; }, addChild(child) { this.children.push(child); } };
	let focus = f.editor, opened = 0, selected = 0;
	const mode = Object.create(InteractiveMode.prototype);
	Object.assign(mode, {
		defaultEditor: f.editor, editor: f.editor,
		runtimeHost: { session: { isStreaming: false, isCompacting: false } },
		editorContainer: container,
		ui: { setFocus(component) { focus = component; }, requestRender() {} },
		pendingUserInputs: [], flushPendingBashComponents() {},
		showModelSelector() {
			opened++;
			this.showSelector((done) => {
				const selector = { handleInput(key) { if (key === "\r") selected++; done(); } };
				return { component: selector, focus: selector };
			});
		},
	});
	mode.setupEditorSubmitHandler();
	return { ...f, mode, container, focus: () => focus, opened: () => opened, selected: () => selected };
}

test("built-in command allowlist matches the installed Pi release", () => {
	assert.deepEqual([...BUILTIN_COMMANDS].sort(), BUILTIN_SLASH_COMMANDS.map((cmd) => cmd.name).sort());
});

test("one Enter runs /model through Pi's native dispatcher", async () => {
	const f = nativeFixture();
	await suggest(f.editor, "/mod");
	f.editor.handleInput("\r");
	assert.equal(f.opened(), 1);
	assert.equal(f.editor.getText(), "");
	assert.notEqual(f.focus(), f.editor);
	assert.deepEqual(f.mode.pendingUserInputs, []);
	f.focus().handleInput("\r");
	assert.equal(f.selected(), 1);
	assert.equal(f.focus(), f.editor);
});

for (const key of ["\r", "\x1b"]) {
	test(`inline command preserves draft and cursor after picker ${key === "\r" ? "selection" : "cancellation"}`, async () => {
		const f = nativeFixture();
		f.editor.setText("Please explain  afterwards.");
		// Move into the middle of the line using native editor navigation.
		for (let i = 0; i < " afterwards.".length; i++) f.editor.handleInput("\x1b[D");
		await suggest(f.editor, "/mod");
		f.editor.handleInput("\r");
		assert.equal(f.opened(), 1);
		assert.equal(f.editor.getText(), "Please explain  afterwards.");
		assert.deepEqual(f.editor.getCursor(), { line: 0, col: "Please explain ".length });
		f.focus().handleInput(key);
		assert.equal(f.focus(), f.editor);
		assert.equal(f.editor.getText(), "Please explain  afterwards.");
		assert.deepEqual(f.mode.pendingUserInputs, []);
	});
}

test("inline command on a later line executes without sending the draft", async () => {
	const f = nativeFixture();
	f.editor.setText("First line\nSecond line ");
	await suggest(f.editor, "/mod");
	f.editor.handleInput("\r");
	assert.equal(f.opened(), 1);
	assert.equal(f.editor.getText(), "First line\nSecond line ");
	assert.deepEqual(f.editor.getCursor(), { line: 1, col: 12 });
});

test("Tab inserts the selected name without execution, including remapped Tab", async () => {
	for (const bindings of [{}, { "tui.input.tab": "ctrl+i" }]) {
		const f = fixture({ bindings });
		await suggest(f.editor, "Draft /mod");
		f.editor.handleInput("\t");
		assert.equal(f.editor.getText(), "Draft /model ");
		assert.deepEqual(f.submitted, []);
	}
});

test("Tab allows native standalone argument completion before submission", async () => {
	const provider = new CombinedAutocompleteProvider([
		{ name: "model", getArgumentCompletions: () => [{ value: "test/example", label: "test/example" }] },
	], tmpdir());
	const f = fixture({ provider });
	await suggest(f.editor, "/mod");
	f.editor.handleInput("\t");
	assert.equal(f.editor.getText(), "/model ");
	await suggest(f.editor, "t");
	f.editor.handleInput("\r");
	assert.equal(f.editor.getText(), "/model test/example");
	assert.deepEqual(f.submitted, []);
	f.editor.handleInput("\r");
	assert.deepEqual(f.submitted, ["/model test/example"]);
});

for (const name of ["review", "skill:testing"]) {
	test(`${name} completion inserts only, standalone and inline`, async () => {
		for (const prefix of ["", "Draft "]) {
			const f = fixture();
			await suggest(f.editor, `${prefix}/${name}`);
			f.editor.handleInput("\r");
			assert.equal(f.editor.getText(), `${prefix}/${name} `);
			assert.deepEqual(f.submitted, []);
		}
	});
}

test("slash-looking command arguments retain native completion semantics", async () => {
	const provider = new CombinedAutocompleteProvider([
		{ name: "widget", getArgumentCompletions: () => [{ value: "model", label: "model" }] },
	], tmpdir());
	const f = fixture({ provider });
	await suggest(f.editor, "/widget /mod");
	f.editor.handleInput("\r");
	assert.equal(f.editor.getText(), "/widget model");
	assert.deepEqual(f.submitted, []);
});

test("existing Ctrl+/ model shortcut still passes through with draft intact", () => {
	const f = fixture({ bindings: { "app.model.select": "ctrl+/" } });
	let opened = 0;
	f.editor.onAction("app.model.select", () => { opened++; });
	f.editor.setText("Unfinished draft");
	f.editor.handleInput("\x1b[47;5u");
	assert.equal(opened, 1);
	assert.equal(f.editor.getText(), "Unfinished draft");
	assert.deepEqual(f.submitted, []);
});

test("an extension command executes by itself", async () => {
	const f = fixture();
	await suggest(f.editor, "Draft /wid");
	f.editor.handleInput("\r");
	assert.deepEqual(f.submitted, ["/widget"]);
	assert.equal(f.editor.getText(), "Draft ");
});

test("arrow selection dispatches the highlighted item, not the typed prefix", async () => {
	const f = fixture({ provider: new CombinedAutocompleteProvider([{ name: "model" }, { name: "settings" }], tmpdir()) });
	await suggest(f.editor, "Draft /");
	f.editor.handleInput("\x1b[B");
	f.editor.handleInput("\r");
	assert.deepEqual(f.submitted, ["/settings"]);
});

test("forced absolute file completion named model never executes /model", async () => {
	const provider = {
		getSuggestions: async () => ({ items: [{ value: "model", label: "model" }], prefix: "/mo" }),
		applyCompletion: () => ({ lines: ["model"], cursorLine: 0, cursorCol: 5 }),
	};
	const f = fixture({ provider });
	f.editor.setText("/mo");
	// Force-mode file suggestions, as opposed to natural command suggestions.
	f.editor.forceFileAutocomplete(false);
	await waitFor(() => f.editor.isShowingAutocomplete());
	f.editor.handleInput("\r");
	assert.equal(f.editor.getText(), "model");
	assert.deepEqual(f.submitted, []);
});

test("single-segment absolute paths fall back to native file completion", async () => {
	const f = fixture();
	await suggest(f.editor, "Read /tmp");
	f.editor.handleInput("\r");
	assert.equal(f.editor.getText(), "Read /tmp/");
	assert.deepEqual(f.submitted, []);
});

test("paths and URLs delegate unchanged; stale requests do not mark executable items", async () => {
	for (const text of ["See https://example.com/mod", "Read ./src/mod", "Read /tmp/mod", "Read ~/mod"]) {
		let received;
		const provider = inlineSlashProvider({
			getSuggestions: async (...args) => { received = args; return null; },
			applyCompletion() { assert.fail("no completion expected"); },
		});
		const controller = new AbortController();
		await provider.getSuggestions([text], 0, text.length, { signal: controller.signal });
		assert.deepEqual(received.slice(0, 3), [[text], 0, text.length]);
	}
	let executed = 0;
	const controller = new AbortController();
	controller.abort();
	const item = { value: "model", label: "model" };
	const provider = inlineSlashProvider({
		getSuggestions: async () => ({ items: [item], prefix: "/mod" }),
		applyCompletion: () => ({ lines: ["unchanged"], cursorLine: 0, cursorCol: 0 }),
	}, () => { executed++; });
	await provider.getSuggestions(["Draft /mod"], 0, 10, { signal: controller.signal });
	provider.applyCompletion(["Draft /mod"], 0, 10, item, "/mod");
	assert.equal(executed, 0);
});

test("async housekeeping clears cannot erase existing or newly typed draft text", async () => {
	const pending = deferred();
	let editor;
	({ editor } = fixture({ submit: async () => {
		editor.setText("");
		await pending.promise;
		editor.setText("");
	} }));
	await suggest(editor, "Draft /copy");
	editor.handleInput("\r");
	assert.equal(editor.getText(), "Draft ");
	type(editor, "still typing");
	pending.resolve();
	await tick();
	assert.equal(editor.getText(), "Draft still typing");
});

test("pending dispatch cannot run twice or accidentally submit the draft", async () => {
	const pending = deferred(), submitted = [];
	const f = fixture({ submit: (text) => { submitted.push(text); return pending.promise; } });
	await suggest(f.editor, "Draft /copy");
	f.editor.handleInput("\r");
	f.editor.handleInput("\r");
	assert.deepEqual(submitted, ["/copy"]);
	pending.resolve();
	await tick();
});

test("command-controlled non-empty editor replacements remain intact", async () => {
	let editor;
	({ editor } = fixture({ submit: () => editor.setText("Intentional replacement") }));
	await suggest(editor, "Draft /wid");
	editor.handleInput("\r");
	await tick();
	assert.equal(editor.getText(), "Intentional replacement");
});

test("session commands retain native draft clearing", async () => {
	for (const name of ["new", "resume", "fork", "clone", "tree", "import", "reload", "quit"]) {
		let editor;
		({ editor } = fixture({ submit: () => editor.setText("") }));
		await suggest(editor, `Draft /${name}`);
		editor.handleInput("\r");
		await tick();
		assert.equal(editor.getText(), "", name);
	}
});

test("shutdown invalidates draft protection and prevents stale error notifications", async () => {
	const pending = deferred();
	const f = fixture({ submit: () => pending.promise });
	await suggest(f.editor, "Draft /copy");
	f.editor.handleInput("\r");
	f.deactivate();
	f.editor.setText("");
	pending.reject(new Error("old runtime"));
	await tick();
	assert.equal(f.editor.getText(), "");
	assert.deepEqual(f.errors, []);
});

test("dispatch errors are reported without losing the surrounding draft", async () => {
	const f = fixture({ submit: () => { throw new Error("failed"); } });
	await suggest(f.editor, "Draft /copy");
	f.editor.handleInput("\r");
	await tick();
	assert.equal(f.editor.getText(), "Draft ");
	assert.match(f.errors[0], /\/copy: Error: failed/);
});

test("pasted text expansion and undo survive inline execution", async () => {
	const f = nativeFixture();
	const pasted = "large pasted content\n".repeat(20);
	f.editor.handleInput(`\x1b[200~${pasted}\x1b[201~`);
	assert.match(f.editor.getText(), /\[paste #/);
	await suggest(f.editor, " /mod");
	f.editor.handleInput("\r");
	assert.equal(f.editor.getExpandedText(), `${pasted} `);
	f.focus().handleInput("\x1b");
	f.editor.handleInput("\x1f"); // native Ctrl+- undo
	assert.equal(f.editor.getExpandedText(), `${pasted} /mod`);
});

test("normal Enter, Shift+Enter and Escape retain editor behavior", async () => {
	const f = fixture();
	type(f.editor, "Draft");
	f.editor.handleInput("\x1b[13;2u");
	assert.equal(f.editor.getText(), "Draft\n");
	await suggest(f.editor, "/mod");
	f.editor.handleInput("\x1b");
	assert.equal(f.editor.getText(), "Draft\n/mod");
	assert.deepEqual(f.submitted, []);
	f.editor.setText("Plain prompt");
	f.editor.handleInput("\r");
	assert.deepEqual(f.submitted, ["Plain prompt"]);
});

test("disableSubmit prevents command execution", async () => {
	const f = fixture();
	await suggest(f.editor, "Draft /mod");
	f.editor.disableSubmit = true;
	f.editor.handleInput("\r");
	assert.deepEqual(f.submitted, []);
	assert.equal(f.editor.getText(), "Draft /model ");
});

test("composer rule highlights the provider and fits wide text on narrow terminals", () => {
	const colors = {
		fg: (color, text) => ({ text: "\x1b[97m", accent: "\x1b[95m" }[color] ?? "") + text + "\x1b[39m",
		bold: (text) => `\x1b[1m${text}\x1b[22m`,
	};
	const { fg, bold } = colors;
	assert.equal(composerRule(24, "openai", "sol", "high", 0, plain, colors),
		`─── ${bold(fg("text", "openai"))}${fg("text", "/")}${fg("text", "sol")}${fg("muted", " > ")}${bold(fg("accent", "high"))} ──`);
	assert.ok(composerRule(24, undefined, "no model", "off", 0, plain, colors).includes(` ${fg("text", "no model")}${fg("muted", " > ")}`));
	assert.match(composerRule(30, "openai", "モデル超長い名前", "high", 3, plain, colors), /^ ↓3 .*openai.*\/.*\.\.\..* > .*high.* ──$/);
	for (let width = 0; width < 60; width++) {
		assert.equal(visibleWidth(composerRule(width, "openai", "モデル🚀超長い名前", "high", 3, plain, colors)), width);
		assert.equal(visibleWidth(headerLine(width, "~/デモ", "main", undefined, 2, 128000, colors)), width);
	}
});

test("header shows branch first and highlights the path and context percentage alike", () => {
	assert.equal(shortenPath("/home/e/config/transcript", "/home/e"), "~/config/transcript");
	assert.equal(shortenPath("/home/e", "/home/e"), "~");
	assert.equal(shortenPath("/home/example/config", "/home/e"), "/home/example/config");
	const bright = (text) => `\x1b[97m${text}\x1b[39m`;
	const colors = { fg: (color, text) => color === "text" ? bright(text) : text };
	const actual = headerLine(60, "~/config", "main", undefined, 24.2, 272000, colors);
	assert.ok(actual.startsWith(`main ${bright("~/config")}`));
	assert.equal(actual, `main ${bright("~/config")}${" ".repeat(29)}context ${bright("24%")} / 272k`);
});

test("mode badges use distinct theme colors and a 5% tint; normal has no badge", () => {
	const colors = loadThemeFromPath(fileURLToPath(new URL("../agent/themes/circus.json", import.meta.url)), "truecolor");
	const background = rgbColor(25, 25, 25);
	const badge = modeBadge("plan", colors, background);
	const ask = modeBadge("ask", colors, background);
	assert.equal(stripTerminalSequences(badge), " ≡ plan ");
	assert.equal(stripTerminalSequences(ask), " ⁇ ask ");
	assert.ok(badge.includes(colors.getFgAnsi("warning")));
	assert.ok(ask.includes(colors.getFgAnsi("accent")));
	assert.notEqual(colors.getFgAnsi("warning"), colors.getFgAnsi("accent"));
	assert.ok(badge.includes("\x1b[48;2;34;33;29m"));
	assert.ok(ask.includes("\x1b[48;2;33;31;35m"));
	assert.ok(!modeBadge("plan", colors).includes("\x1b[48;"));
	assert.equal(modeBadge("normal", colors, background), undefined);
	assert.equal(modeBadge(undefined, colors, background), undefined);
	const line = headerLine(36, "~/very/long/project/path", "long-branch", badge, 2, 128000, colors, "📋 1/2");
	assert.equal(visibleWidth(line), 36);
	assert.ok(line.includes(badge));
	assert.ok(line.includes("context "));
});

test("composer rule is gray regardless of editor focus", () => {
	const fg = (color, text) => ({ borderMuted: "\x1b[90m", text: "\x1b[97m", accent: "\x1b[35m" }[color] ?? "") + text + "\x1b[39m";
	const bold = (text) => `\x1b[1m${text}\x1b[22m`;
	const { editor } = fixture({ getComposerStatus: () => ({ provider: "openai", model: "sol", effort: "high", theme: { fg, bold } }) });
	editor.focused = true;
	const focused = editor.render(40)[2];
	editor.focused = false;
	const unfocused = editor.render(40)[2];
	assert.equal(focused, unfocused);
	assert.ok(focused.startsWith("\x1b[90m─"));
	assert.ok(focused.endsWith(fg("borderMuted", " ──")));
	assert.ok(focused.includes(bold(fg("text", "openai")) + fg("text", "/") + fg("text", "sol")));
	assert.ok(focused.includes(bold(fg("accent", "high"))));
});

test("startup iconmark is centered in the empty space between the header and dock", () => {
	const component = (render) => ({ render, invalidate() {} });
	let transcriptLines = [];
	const transcript = new ScrollView(component(() => transcriptLines));
	let dockHeight = 3;
	const dock = component(() => Array(dockHeight).fill("dock"));
	const tui = {
		[Symbol.for("@earendil-works/pi-tui/viewport")]: true,
		layoutRoot: new VStack([transcript, dock]),
		setLayoutRoot(root) { this.layoutRoot = root; },
		queryTerminalColors: async () => ({}),
		onTerminalColorSchemeChange: () => () => {},
		requestRender() {},
	};
	const git = { onBranchChange: () => () => {}, getGitBranch: () => null, getExtensionStatuses: () => new Map() };
	const chrome = mountMinimalChrome({
		cwd: "/tmp",
		getContextUsage: () => null,
		sessionManager: { getBranch: () => [] },
		ui: { notify() {}, setFooter: (factory) => factory(tui, { fg: (_color, text) => text }, git) },
	});
	const frame = (width, height) => renderLayoutFrame(tui.layoutRoot, width, height, () => {}).lines;
	const width = 100;
	const iconWidth = Math.max(...ICONMARK.map(visibleWidth));
	const indent = " ".repeat(Math.floor((width - iconWidth) / 2));
	for (const [height, rows] of [[40, 3], [41, 7], [ICONMARK.length + 5, 3]]) {
		dockHeight = rows;
		const lines = frame(width, height);
		const top = 2 + Math.floor((height - 2 - rows - ICONMARK.length) / 2);
		assert.deepEqual(lines.slice(top, top + ICONMARK.length), ICONMARK.map((line) => indent + line));
	}
	const hasLogo = (lines) => lines.some((line) => line.trim() === ICONMARK[0].trim());
	assert.ok(!hasLogo(frame(width, ICONMARK.length + 4)));
	assert.ok(!hasLogo(frame(iconWidth - 1, 40)));
	chrome.hideLogo();
	assert.ok(!hasLogo(frame(width, 40)));

	dockHeight = 3;
	transcriptLines = Array(50).fill("answer");
	assert.deepEqual(frame(width, 40).slice(-5).map((line) => line.trim()), ["answer", "", "dock", "dock", "dock"]);
	assert.deepEqual(frame(width, 6).slice(-4).map((line) => line.trim()), ["answer", "dock", "dock", "dock"]);
});

test("unsolicited MCP notices are quiet but user-requested output and errors stay visible", () => {
	const messages = [];
	const ui = { notify: (...args) => messages.push(args) };
	const original = ui.notify;
	const restore = quietMcpAnnouncements(ui);
	ui.notify("MCP servers need attention:\n  Example: needs-auth\nRun /mcp to fix.", "warning");
	ui.notify("MCP servers are still connecting; their tools become available once connected.", "info");
	ui.notify("MCP failed to load: offline", "error");
	ui.notify("Reconnected to MCP server Example.", "info");
	assert.deepEqual(messages, [["MCP failed to load: offline", "error"], ["Reconnected to MCP server Example.", "info"]]);
	restore();
	assert.equal(ui.notify, original);
});

const servers = [
	{ name: "Polar", namespace: "mcp__Polar", description: "Polar billing" },
	{ name: "axiom", namespace: "mcp__axiom", description: "Query logs" },
];
const completionOptions = () => ({ signal: new AbortController().signal, force: false });

test("MCP registry deduplicates namespaces, preserves aliases and excludes hidden tools", () => {
	const tool = (namespace, exposure = "codemode") => ({ namespace, exposure });
	const polar = { name: "mcp__Polar", aliases: ["Polar"], description: "Billing\nLong instructions" };
	assert.deepEqual(mcpMentions([
		tool(polar), tool(polar, "deferred"), tool({ name: "ordinary" }),
		tool({ name: "mcp__secret" }, "hidden"), tool(undefined),
		tool({ name: "mcp__my_server", aliases: ["my-server"] }, "direct"),
		tool({ name: "mcp__fallback" }),
	]), [
		{ name: "fallback", namespace: "mcp__fallback", description: undefined },
		{ name: "my-server", namespace: "mcp__my_server", description: undefined },
		{ name: "Polar", namespace: "mcp__Polar", description: "Billing" },
	]);
});

test("MCP suggestions only appear after an explicit /mcp: prefix", async () => {
	const provider = inlineSlashProvider(new CombinedAutocompleteProvider(commands, tmpdir()), undefined, () => servers);
	for (const prefix of ["", "Draft ", "Earlier\nUse "]) {
		for (const query of ["/", "/Po", "/po", "/mcp", "/mcp:", "/MCP:po"]) {
			const lines = `${prefix}${query}`.split("\n");
			const line = lines.length - 1, col = lines[line].length;
			const result = await provider.getSuggestions(lines, line, col, completionOptions());
			const item = result?.items.find((item) => item.value === "mcp:Polar");
			if (!query.includes(":")) {
				assert.equal(item, undefined, `${prefix}${query}`);
				continue;
			}
			assert.ok(item, `${prefix}${query}`);
			assert.equal(item.label, "mcp:Polar");
			assert.equal(item.description, "MCP · Polar billing");
			const applied = provider.applyCompletion(lines, line, col, item, result.prefix);
			assert.equal(applied.lines.join("\n"), `${prefix}/mcp:Polar `);
		}
	}
});

test("MCP completion uses the live registry on every query", async () => {
	let live = [];
	const provider = inlineSlashProvider(new CombinedAutocompleteProvider([], tmpdir()), undefined, () => live);
	const query = "/mcp:Po";
	const suggest = () => provider.getSuggestions([query], 0, query.length, completionOptions());
	assert.equal(await suggest(), null);
	live = servers;
	assert.equal((await suggest()).items[0].value, "mcp:Polar");
	live = [];
	assert.equal(await suggest(), null);
});

test("MCP entries never hijack arguments, paths, URLs or forced file completion", async () => {
	const calls = [];
	const base = {
		getSuggestions: async (...args) => { calls.push(args); return null; },
		applyCompletion() {},
	};
	const provider = inlineSlashProvider(base, undefined, () => servers);
	for (const text of ["/model /mcp:Po", "/tmp/mcp:Po", "https://host/mcp:Po", "word/mcp:Po"]) {
		assert.equal(await provider.getSuggestions([text], 0, text.length, completionOptions()), null, text);
	}
	assert.equal(await provider.getSuggestions(["/mcp:Po"], 0, 7, { ...completionOptions(), force: true }), null);
	assert.equal(await provider.getSuggestions(["/mcp:Po"], 0, 7, { signal: AbortSignal.abort() }), null);
});

for (const key of ["\r", "\t"]) {
	test(`MCP acceptance is insert-only with ${key === "\r" ? "Enter" : "Tab"}`, async () => {
		for (const prefix of ["", "Draft ", "First line\nUse "]) {
			const f = fixture({ getMcpMentions: () => servers });
			await suggest(f.editor, `${prefix}/mcp:Po`);
			f.editor.handleInput(key);
			assert.equal(f.editor.getText(), `${prefix}/mcp:Polar `);
			assert.deepEqual(f.submitted, []);
			type(f.editor, "list products");
			f.editor.handleInput("\r");
			assert.deepEqual(f.submitted, [`${prefix}/mcp:Polar list products`]);
		}
	});
}

test("MCP input expansion identifies namespaces without executing tools or dropping images", () => {
	assert.equal(expandMcpMentions("Use /mcp:polar, then /mcp:axiom logs", servers),
		"Use MCP server Polar (namespace mcp__Polar), then MCP server axiom (namespace mcp__axiom) logs");
	for (const text of ["/mcp:unknown", "https://host/mcp:Polar", "/tmp/mcp:Polar", "/Polar", "/mcp:Polar_suffix"]) {
		assert.equal(expandMcpMentions(text, servers), text);
	}
	const handlers = {};
	extension({
		on: (name, handler) => { handlers[name] = handler; },
		registerShortcut() {},
		getAllTools: () => [{ namespace: { name: "mcp__Polar", aliases: ["Polar"] }, exposure: "codemode" }],
	});
	const images = [{ type: "image", data: "test", mimeType: "image/png" }];
	assert.deepEqual(handlers.input({ text: "/mcp:Polar list products", images }), {
		action: "transform", text: "MCP server Polar (namespace mcp__Polar) list products", images,
	});
	assert.equal(handlers.input({ text: "unrelated" }), undefined);
});

test("extension loads only in TUI and reinitializes its lifetime on reload", async () => {
	const handlers = {};
	extension({ on: (name, handler) => { handlers[name] = handler; }, getCommands: () => resources, registerShortcut() {} });
	let factory;
	const ctx = { mode: "rpc", cwd: tmpdir(), sessionManager: { getBranch: () => [] }, ui: {
		setEditorComponent(value) { factory = value; },
		setFooter() {},
		notify() {},
	} };
	handlers.session_start({}, ctx);
	assert.equal(factory, undefined);
	ctx.mode = "tui";
	handlers.session_start({}, ctx);
	const old = factory({ requestRender() {} }, theme, new KeybindingsManager());
	assert.equal(old.slashOptions.isActive(), true);
	handlers.session_shutdown();
	handlers.session_start({}, ctx);
	assert.equal(old.slashOptions.isActive(), false);
	const fresh = factory({ requestRender() {} }, theme, new KeybindingsManager());
	assert.equal(fresh.slashOptions.isActive(), true);
});

function previewFixture(t) {
	const dir = mkdtempSync(join(tmpdir(), "pi-preview-test-"));
	t.after(() => rmSync(dir, { recursive: true, force: true }));
	const path = join(dir, "review.md");
	const body = ["Read $1 and 世界", "\x1b[31msecond\x1b[0m", "third", ...Array.from({ length: 25 }, (_, i) => `detail ${i + 1}`)].join("\n");
	const source = `---\ndescription: Review changes\n---\n${body}`;
	writeFileSync(path, source);
	const registry = [
		{ name: "review", source: "prompt", sourceInfo: { path } },
		{ name: "missing", source: "prompt", sourceInfo: { path: join(dir, "missing.md") } },
		{ name: "skill:testing", source: "skill", sourceInfo: { path } },
		{ name: "shadowed", source: "extension" },
		{ name: "shadowed", source: "prompt", sourceInfo: { path } },
	];
	const handlers = {}, shortcuts = {};
	const f = { path, source, body, submitted: [], changes: [], warnings: [] };
	const colors = { fg: (_color, text) => text };
	const kb = new KeybindingsManager();
	setKeybindings(kb);
	const tui = { terminal: { rows: 20, columns: 100 }, requestRender() {} };
	const ctx = { mode: "tui", cwd: dir, sessionManager: { getBranch: () => [] }, ui: {
		setFooter() {},
		setEditorComponent(factory) {
			f.editor = factory(tui, theme, kb);
			f.editor.onSubmit = (text) => f.submitted.push(text);
			f.editor.onChange = (text) => f.changes.push(text);
			f.editor.setText("");
		},
		setWidget(key, factory, opts) {
			assert.equal(key, "composer-preview");
			if (factory) assert.equal(opts.placement, "aboveEditor");
			f.widget = factory?.(tui, colors);
		},
		custom(factory, opts) {
			assert.equal(opts.overlay, true);
			return new Promise((resolve) => {
				f.overlay = factory(tui, colors, kb, () => { f.overlay = undefined; resolve(); });
			});
		},
		notify(message) { f.warnings.push(message); },
	} };
	extension({
		on: (name, handler) => { handlers[name] = handler; },
		registerShortcut: (key, options) => { shortcuts[key] = options.handler; },
		getCommands: () => registry,
	});
	handlers.session_start({}, ctx);
	t.after(() => handlers.session_shutdown());
	return Object.assign(f, {
		reload() { handlers.session_shutdown(); handlers.session_start({}, ctx); },
		preview: shortcuts["ctrl+alt+e"], expand: shortcuts["ctrl+alt+o"],
	});
}

test("only exact leading slash templates preview; args stay literal and Enter still submits normally", async (t) => {
	const f = previewFixture(t);
	for (const draft of ["/rev", "note /review", "/review/other", "/shadowed"]) {
		f.editor.setText(draft);
		await f.expand();
		assert.equal(f.widget, undefined);
	}
	f.editor.setText('/review "my changes"');
	await waitFor(() => f.widget);
	assert.deepEqual(f.changes.slice(-1), ['/review "my changes"']);
	const box = f.widget.render(80).join("\n");
	assert.match(box, /25 more lines/);
	assert.match(box, /Read \$1 and 世界/);
	assert.match(box, /Ctrl\+Alt\+O expand/);
	assert.doesNotMatch(box, /description:|detail 1|\x1b/);
	for (const width of [5, 12, 20, 80]) {
		assert.ok(f.widget.render(width).every((line) => visibleWidth(line) === width));
	}
	f.editor.handleInput("\r");
	assert.equal(f.widget, undefined);
	assert.deepEqual(f.submitted, ['/review "my changes"']);
});

test("expanded preview scrolls and closes without submitting or moving the draft cursor", async (t) => {
	const f = previewFixture(t);
	f.editor.setText("/review some arguments");
	f.editor.handleInput("\x1b[D");
	const cursor = f.editor.getCursor();
	await expectPreview(f, /\/review/);
	const close = f.preview();
	await waitFor(() => f.overlay);
	assert.equal(f.widget, undefined);
	assert.doesNotMatch(f.overlay.render(60).join("\n"), /detail 25/);
	f.overlay.handleInput("\x1b[6~");
	assert.match(f.overlay.render(60).join("\n"), /detail 15/);
	f.overlay.handleInput("\x1b[F");
	assert.match(f.overlay.render(60).join("\n"), /detail 25/);
	assert.ok(f.overlay.render(12).every((line) => visibleWidth(line) === 12));
	f.overlay.handleInput("\r");
	f.overlay.handleInput("\x1b");
	await close;
	assert.deepEqual(f.submitted, []);
	assert.equal(f.editor.getText(), "/review some arguments");
	assert.deepEqual(f.editor.getCursor(), cursor);
	await expectPreview(f, /\/review/);
});

test("the compact preview stays hidden when selection changes under the expanded view", async (t) => {
	const f = previewFixture(t);
	f.editor.setText("/review");
	const close = f.preview();
	await waitFor(() => f.overlay);
	f.editor.setText("");
	pasteText(f.editor, "new paste\n".repeat(20));
	// Let the new paste's preview promise settle while the overlay is still open.
	await new Promise(setImmediate);
	assert.equal(f.widget, undefined);
	f.overlay.handleInput("\x1b");
	await close;
	await expectPreview(f, /new paste/);
});

test("missing, switched and reloaded previews never show stale source", async (t) => {
	const f = previewFixture(t);
	f.editor.setText("/review");
	const pending = f.expand();
	f.editor.setText("/missing");
	await pending;
	assert.equal(f.editor.getText(), "/missing");
	await f.expand();
	assert.match(f.warnings[0], /source unavailable/);
	assert.equal(f.overlay, undefined);
	assert.equal(f.widget, undefined);
	f.editor.setText("/review");
	const beforeReload = f.expand();
	f.reload();
	await beforeReload;
	assert.equal(f.editor.getText(), "");
	assert.equal(f.widget, undefined);
	assert.equal(f.overlay, undefined);
	f.editor.setText("/review");
	await waitFor(() => f.widget);
});

const pasteText = (editor, text) => editor.handleInput(`\x1b[200~${text}\x1b[201~`);

async function expectPreview(f, pattern) {
	await waitFor(() => f.widget && pattern.test(f.widget.render(90).join("\n")));
}

test("a skill previews its source; a paste on the cursor line takes priority", async (t) => {
	const f = previewFixture(t);
	f.editor.setText("/skill:testing arguments");
	await expectPreview(f, /\/skill:testing · skill source/);
	f.editor.handleInput("\x1b[13;2u");
	pasteText(f.editor, "paste over skill\n".repeat(25));
	await expectPreview(f, /paste over skill/);
	f.editor.handleInput("\x1b[A");
	await expectPreview(f, /\/skill:testing · skill source/);
	assert.deepEqual(f.submitted, []);
});

test("the preview follows paste markers across movement, deletion and undo", async (t) => {
	const f = previewFixture(t);
	const first = "FIRST paste\n".repeat(20);
	const second = "SECOND paste\n".repeat(20);
	pasteText(f.editor, first);
	type(f.editor, " + ");
	pasteText(f.editor, second);
	await expectPreview(f, /SECOND paste/);
	const draft = f.editor.getText();
	const expanded = `${first} + ${second}`;
	assert.equal(f.editor.getExpandedText(), expanded);
	f.editor.handleInput("\x01"); // Ctrl+A, start of line
	await expectPreview(f, /FIRST paste/);
	const close = f.preview();
	await waitFor(() => f.overlay);
	assert.match(f.overlay.render(90).join("\n"), /FIRST paste/);
	f.overlay.handleInput("\x1b");
	await close;
	assert.equal(f.editor.getText(), draft);
	assert.equal(f.editor.getExpandedText(), expanded);
	f.editor.handleInput("\x04"); // Ctrl+D, delete first atomic marker
	await expectPreview(f, /SECOND paste/);
	assert.equal(f.editor.getExpandedText(), ` + ${second}`);
	f.editor.handleInput("\x1f"); // Ctrl+- undo
	await expectPreview(f, /FIRST paste/);
	assert.equal(f.editor.getExpandedText(), expanded);
	assert.deepEqual(f.submitted, []);
});

test("short pastes and literal marker text do not show a preview", (t) => {
	const f = previewFixture(t);
	pasteText(f.editor, "short excerpt");
	assert.equal(f.editor.getText(), "short excerpt");
	assert.equal(f.widget, undefined);
	f.editor.setText("[paste #1 +20 lines]");
	assert.equal(f.widget, undefined);
});

test("expand replaces the template or skill token with editable source and preserves the rest of the draft", async (t) => {
	const f = previewFixture(t);
	for (const command of ["/review", "/skill:testing"]) {
		const draft = `\n  ${command} arg\nmore draft`;
		f.editor.setText(draft);
		const cursor = f.editor.getCursor();
		await f.expand();
		const expanded = `\n  ${f.body.replace(/\x1b\[[\d;]+m/g, "")} arg\nmore draft`;
		assert.equal(f.editor.getText(), expanded);
		assert.equal(f.changes.at(-1), expanded);
		assert.equal(f.widget, undefined);
		assert.equal(f.overlay, undefined);
		f.editor.handleInput("\x1f"); // Ctrl+- undo
		assert.equal(f.editor.getText(), draft);
		assert.deepEqual(f.editor.getCursor(), cursor);
	}
	assert.equal(readFileSync(f.path, "utf8"), f.source);
	assert.deepEqual(f.submitted, []);
});

test("expand replaces only the selected paste marker and one undo restores it", async (t) => {
	const f = previewFixture(t);
	const first = "first snippet\n".repeat(20);
	const second = "second snippet\n".repeat(20);
	f.editor.setText("prefix ");
	pasteText(f.editor, first);
	type(f.editor, " + ");
	pasteText(f.editor, second);
	const draft = f.editor.getText();
	f.editor.handleInput("\x01"); // Ctrl+A selects the nearest preview (first paste)
	const cursor = f.editor.getCursor();
	await f.expand();
	assert.equal(f.editor.getText(), draft.replace(/\[paste #1 [^\]]+\]/, () => first));
	assert.equal(f.editor.getExpandedText(), `prefix ${first} + ${second}`);
	assert.deepEqual(f.editor.getCursor(), { line: 20, col: 0 });
	await expectPreview(f, /second snippet/);
	f.editor.handleInput("\x1f");
	assert.equal(f.editor.getText(), draft);
	assert.deepEqual(f.editor.getCursor(), cursor);
	await expectPreview(f, /first snippet/);
	assert.deepEqual(f.submitted, []);
});
