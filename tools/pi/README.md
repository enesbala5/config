# Pi

Config for [pi](https://github.com/earendil-works/pi), the coding agent. This
directory is the version-controlled source of truth for the parts of
`~/.pi/agent` that are worth keeping; everything else there is runtime state.

## Layout

```text
tools/pi/agent/
├── settings.json                   # ~/.pi/agent/settings.json (symlinked)
├── keybindings.json                # ~/.pi/agent/keybindings.json (symlinked)
├── themes/                         # ~/.pi/agent/themes (symlinked, recursive)
│   ├── circus.json
│   └── circus-light.json
├── extensions/
│   ├── attach-pasted-images.ts     # symlinked
│   ├── compact-tools.ts            # loaded by settings.json
│   ├── ctrl-p-slash.ts             # symlinked
│   ├── herdr-pi-title.ts           # symlinked; pi title -> Herdr pane title
│   ├── rewind.ts                   # symlinked
│   └── modes/                      # symlinked, recursive
└── ui/                             # imported by ctrl-p-slash.ts
    ├── minimal.ts
    └── composer-preview.ts
```

Home-manager (`nix/nixos/hosts/framework-13/home/default.nix`) symlinks
`settings.json`, `keybindings.json`, `AGENTS.md`, `themes/`, and the local
extensions into `~/.pi/agent`. It does **not** touch `auth.json`,
`models-store.json`, `sessions/`, `trust.json`, or
`extensions/herdr-agent-state.ts`: pi and Herdr write those at runtime.

`~/.pi/agent/models.json` is **generated**, not tracked. It is written from
`nix/nixos/modules/home/programs/local-ai` so the home-server URL, model id and
context window match opencode's provider block. Add providers there, not by
hand in `~/.pi`.

### Default instructions (`AGENTS.md`)

Always-on instructions are written in two places. They are not symlinked to
each other:

| Who | File |
| --- | --- |
| Pi, and any agent that reads `AGENTS.md` | `misc/agents/AGENTS.md`, symlinked to `~/.pi/agent/AGENTS.md` |
| Cursor | `misc/rules/general/<name>.mdc` with `alwaysApply: true`, symlinked via `~/.cursor/rules` |

Pi cannot load `.mdc` (Cursor frontmatter). Cursor does not load
`misc/agents/AGENTS.md`. OpenHands does not need a third edit:
`tools/incus/agent-vm-manage.sh push-rules` copies `misc/rules/**/*.mdc` into
the agent VM. That copy is additive. Hermes does not receive these rules.
Guest skill and MCP sync, including removal, is documented in
[`tools/incus/README.md`](../incus/README.md).

Change or add an always-on rule in both files in the same edit. Current pairs:

- ADHD: the rules are inlined in `misc/agents/AGENTS.md` ("Output style") and `misc/rules/general/i-have-adhd.mdc`. There is no skill file; keep the two lists in sync.
- Worktrees: `misc/agents/AGENTS.md` ("Worktrees") and `misc/rules/general/worktrees.mdc`.
- Background tasks: `misc/agents/AGENTS.md` ("Background tasks (`hc`)") and `misc/rules/general/hc-background-tasks.mdc`.
- Distinctive titles: `misc/agents/AGENTS.md` ("Titles") and `misc/rules/general/distinctive-titles.mdc`.
- Local inference: `misc/agents/AGENTS.md` ("Local inference endpoint") and `misc/rules/general/local-inference.mdc`.


Run `/reload` in pi after changing `AGENTS.md`.

### Herdr tab titles

`herdr-pi-title.ts` supports both Herdr runtimes:

- **TUI** (`HERDR_ENV=1`, `HERDR_SOCKET_PATH`, `HERDR_PANE_ID`): reports the Pi
  session name as pane metadata (`pane.report_metadata`). Auto Title ranks this
  above terminal/process fallbacks. Reports have a TTL, heartbeat, and shutdown
  clear so a dead Pi does not freeze its title.
- **Desktop/core** (`HC_TERMINAL_ID`): names the Pi session, which Pi includes
  in its native OSC terminal title. Core consumes this directly; no TUI plugin
  or metadata call is needed. The two socket protocols must not be mixed.

The hook is separate from `herdr-agent-state.ts`, which is owned and overwritten
by `herdr integration install pi` and reports state/session but not task titles.

Pi has no built-in auto-naming, so this extension seeds an unnamed session from
its opening prompt, then asks the session's model for a distinctive 2-4 word
**subject-first** title. Prefer `SEO PR #401 Review` over `Reviewing pull request`:
keep project/component names, acronyms, and PR/issue numbers (including `#`).
The model receives the working directory and request for identifying context.
If it cannot answer, configured fallback models are tried; if none answer, the
prompt-derived label stays. Generated names are capped at four words/40 chars;
explicit user names are not capped. Backticked component names and GitHub PR
links retain their identifying content in the fallback.

A name set by hand with `/name <text>` or `pi --name <text>` is never
overwritten, and is reported as-is. A seed from an earlier run — including the
raw-prompt titles the previous version left behind — is recognised on reload and
replaced. Reload/resume also names existing unnamed conversations immediately;
it does not wait for another prompt. Late generation cannot rename a different
session or overwrite a manual rename.

After updating the extension, run `/reload` in an existing Pi session (new
sessions load it automatically). Test without credentials or a live Herdr server:

```sh
node --test tools/pi/tests/herdr-pi-title.test.mjs
```

The shared title policy for other harnesses lives in `misc/agents/AGENTS.md` and
its always-on Cursor adapter, `misc/rules/general/distinctive-titles.mdc`.

The `pi` binary itself comes from the `pi` flake input
(`github:earendil-works/pi/stable`) and is added to `home.packages` in
`nix/nixos/hosts/framework-13/home/programs/default.nix`, so it needs no manual
install.

## Prompt templates

Edit a Markdown file in `tools/pi/agent/prompts/` and run `/reload`. The
filename becomes the slash command; try `/prompt-demo git worktrees`.
For private templates shared with OpenCode, see the
[encrypted prompt library](../prompts/README.md).

### Composer previews

The three-line preview above the composer shows the nearest collapsed paste
block on the cursor's line. If there's none, it shows the body of an exact
leading template or skill command (e.g. `/prompt-demo` or `/skill:browser`).
Ordinary short pastes stay inline; templates show their literal placeholders.

**Ctrl+Alt+E** opens the scrollable preview and hides the compact preview
until you press **Esc** to close it. Use arrows or Page Up/Down to scroll.
**Ctrl+Alt+O** expands the snippet into the composer for editing. It replaces
only the selected paste marker or slash command token, leaving the rest of the
draft (including command arguments) in place. Expansion is undoable; neither
shortcut submits the draft.

After updating the extension, run `/reload`. Try both shortcuts with an exact
command and a long paste. The renderer and controls live in
`agent/ui/composer-preview.ts`. Inline expansion uses Pi's editor internals
to preserve other paste blocks and undo, so rerun the slash editor regression
suite after upgrading Pi.

## New-machine setup

The config files arrive with Home Manager. The layout uses local extensions and
requires no npm packages.

### Credentials

`settings.json` defaults to `deepseek` / `deepseek-flash`. Auth lives in the
unmanaged `~/.pi/agent/auth.json`, so a fresh machine must sign in once:

```sh
pi              # then run:
/login deepseek
```

Paste the key from the agenix secret `deepseek-api-key`, or export
`DEEPSEEK_API_KEY` before launching pi instead. Verify with:

```sh
pi auth check --provider deepseek
```

## Local model

`home-server` serves a local Qwen3-4B abliterated Q4_K_M and pi
reaches it through a custom provider entry in the generated `models.json`
(provider `home-server`, model `qwen`). The built-in `llama.cpp` provider is not
used: it only speaks to a llama.cpp *router* (`/llama`, a model directory),
while home-server runs single-model mode and only answers plain
OpenAI-compatible HTTP.

```sh
pi --model home-server/qwen   # or pick it in /model
```

Use `/thinking off`. Qwen3 thinks by default and can burn much of the context window on
`reasoning_content` before answering. The abliterated merge keeps the same hybrid
template, so the rule is unchanged. Details, limits,
and how to point another harness at the same endpoint:
[`misc/ai/README.md`](../../misc/ai/README.md).

## Keyboard shortcuts

| Key | Action |
| --- | --- |
| `Ctrl+/` | Open the model selector (`keybindings.json`) |
| `Ctrl+R` | Open the session resume picker from the composer; rename the selected session inside the picker |
| `Ctrl+O` | Toggle all tool calls between short previews and full output |
| `Ctrl+Shift+/` | Cycle thinking level (`keybindings.json`) |
| `Shift+Tab` | Cycle normal → plan → ask mode (`modes/`) |
| `Ctrl+Alt+P` | Jump to/from plan mode (`modes/`) |
| `Ctrl+Backspace` | Delete a word instead of deleting the session (`keybindings.json`) |
| `Ctrl+Z` | Undo a composer edit instead of suspending Pi (`Ctrl+-` also works) |
| `Ctrl+Alt+Up` | Jump to the transcript start (`keybindings.json`; Herdr also scrolls its own viewport to the top) |
| `Ctrl+Alt+Down` | Jump to the transcript end and follow new output (`keybindings.json`; Herdr also scrolls its own viewport to the bottom; `Ctrl+End` is unbound) |

`Ctrl+P` is unbound in the main editor. Kitty encodes `Ctrl+/` and
`Ctrl+Shift+/` separately so Pi can distinguish them from legacy `Ctrl+-`.
Run `/reload` in Pi after changing `keybindings.json`. Apply changes to
`kitty.nix` with Home Manager and reload Kitty's configuration.

## Minimal fullscreen layout

The top bar shows the branch then the home-shortened working directory on the
left, and context usage on the right. On an empty screen, `agent/ui/minimal.ts`
shows an asterisk ASCII iconmark centered in the transcript. The editor has one
gray rule under the text with **provider**`/model > effort` at its right end. The top scroll
indicator still appears when a long draft has hidden lines. The terminal background and
Pi's editing and model shortcuts are unchanged. In fullscreen, one extra
terminal row separates the transcript from the composer once a conversation
starts. Run `/reload` to apply layout changes.

Unsolicited MCP connection notices are hidden; `/mcp` and connected tools still
work. Restart Pi to load the settings; the test command below also checks the
composer widths and notice filter. The fixed header uses Pi 1.7's fullscreen
layout; other renderers get a normal document header.

## Session Tree

`/tree` opens with Pi’s `no-tools` filter, hiding tool results and settings
entries while keeping user messages and assistant replies. Press `Ctrl+D`
inside the tree to see tool rows again. Run `/reload` to apply the setting.

## Compact tool output

Collapsed tool calls show the command or tool name and the last two nonblank
output lines, with a visible failure label. Press `Ctrl+O` for full output, or click an individual
completed tool row in fullscreen mode. Assistant answers and inline images
are unchanged. The extension is loaded through `settings.json` from
`~/config`, like the tracked prompts. Run `/reload` to update an open session.

## Extensions

- **attach-pasted-images.ts** — previews pasted image paths above the editor and
  turns them into real image attachments on submit.
- **ctrl-p-slash.ts** — shows slash suggestions at word boundaries throughout
  the prompt. Enter runs the highlighted built-in or extension command immediately;
  Tab only inserts its name. Inline execution removes just the command token and
  preserves the surrounding draft, cursor, paste markers and undo. See the behavior
  and checks below.
- **rewind.ts** — `/rewind` picker over user messages; branches the session and
  optionally restores a `git stash create` checkpoint of the worktree.
- **modes/** — persistent normal/plan/ask mode system (custom prompts, tool
  restrictions, todo tracking); replaces the standalone plan-mode extension. It
  also writes every plan to a markdown file; see [Plan files](#plan-files).
  Plan mode exposes Bash without a mode-specific command filter, but instructs
  the agent to investigate rather than implement. Ask mode keeps its heuristic
  Bash filter. Built-in edit/write stay disabled in both; neither is a sandbox.
- **herdr-agent-state.ts** — *not* in this repo; written by Herdr into
  `~/.pi/agent/extensions/` at runtime. See `tools/herdr/README.md`.

### Plan files

Plan mode saves each plan in a topic subdirectory of `<repo>/misc/plans/`,
with status, project, checklist, and the full plan. It reuses the most relevant
existing subdirectory based on the plan title; otherwise it creates a readable
slug-named directory (for example `misc/plans/fix-login/`) and writes
`fix-login.md` inside. There are no date prefixes. The file is refreshed as
steps complete and marked `complete` when the plan finishes.

Resolution order:

1. An override in the project's `AGENTS.md` (nearest file first, walking up to
   the repo root). Relative paths resolve from the `AGENTS.md` location.
2. Otherwise `misc/plans` in the repo root, if it already exists.
3. Otherwise pi asks whether to create `misc/plans`. Declining disables plan
   files for that session; it never adds the folder silently.

Within that root, plan mode selects an existing topic/project subdirectory by
matching its name against the plan title. If none matches, it creates a
human-readable slug directory from the title. An `AGENTS.md` override is also
organized this way unless the override points directly at a desired plan folder.

Supported overrides (any one line):

```md
Use docs/plans to store plans
Store plans in docs/plans
Plans should be saved in docs/plans
plans-dir: docs/plans
```

Headless sessions (no UI) fall back to creating `misc/plans` so a plan is never
lost. Run `/reload` after changing the extension or an `AGENTS.md` override.

### Slash-command behavior and checks

Type `/mod` and press Enter once to open the native model selector. This works
at the start of the prompt, after draft text, or on a later line. Only the
selected command is dispatched; surrounding text is never sent along with it.
For example, confirming `Explain this /mod` opens the picker and leaves
`Explain this ` ready to continue after selection or cancellation. Whitespace
around the removed token is left unchanged.

Tab inserts `/model ` without executing it, so you can add arguments. Argument
completion retains Pi's native behavior: Enter accepts an argument suggestion;
Enter again submits the completed command. A command at the start of the first
line owns that line's arguments; slash-looking arguments are not reinterpreted
as inline commands. Paths and URLs keep their normal completion behavior.

Skills, prompt templates, and MCP mentions are insert-only on completion, with
either Enter or Tab. A subsequent explicit submission invokes them normally. Pi only expands
`/skill:name` automatically at the start of a message; inline skill references
are text for the model, not native command expansion.

MCP suggestions only appear after typing `/mcp:` explicitly. Type `/mcp:Po`
for `/mcp:Polar`; matching is case-insensitive and works inline. `/mcp` still
opens Pi's built-in manager.

On submission, recognized `/mcp:Polar` mentions become `MCP server Polar
(namespace mcp__Polar)` in the model's input. They identify the requested server;
they do not call a tool, enable tools, or bypass permissions. Unknown mentions
remain unchanged. Suggestions use Pi's live tool namespace registry, so servers
appear once their tools register, including codemode/deferred servers. Servers
with no accessible tools (disabled, hidden, not yet connected, or `--no-mcp`)
are omitted. No MCP config files or credentials are read by the extension.

Session-changing commands (`/new`, `/resume`, `/fork`, `/clone`, `/tree`,
`/import`, `/reload`, `/quit`) retain their native draft-clearing behavior.
Command-controlled non-empty editor replacements are honored. While another
command dispatch is pending, Enter does not start a second dispatch or send the
draft; typing can continue. Reload invalidates the old editor's draft protection.

Run the regression suite from the config repository with Node.js 24 or newer
and Pi installed:

```sh
node --test tools/pi/tests/ctrl-p-slash.test.mjs
```

It uses the installed Pi editor, autocomplete provider, interactive dispatcher,
and selector focus lifecycle, with fake session data and no model requests.
Tests live outside `agent/extensions/` so Pi will not auto-load them. The harness
finds Nix/npm installations automatically; set `PI_NODE_MODULES` to Pi's
`node_modules` directory for another layout. Node may print an experimental
warning for its TypeScript-stripping API.

After changing the extension, run `/reload` in Pi. Check `/mod` → Enter, an inline
`draft /mod` → Enter → Escape, and `draft /mod` → Tab. The first two should open
the picker with one Enter; the inline draft should survive; Tab should only
insert text. `Ctrl+/` should still open the model selector directly.

The editor retains one internal Pi compatibility hook (`tryTriggerAutocomplete`)
for inline triggering. Built-ins are absent from `pi.getCommands()`, so the
extension keeps a built-in allowlist; a test compares it to the installed Pi
release. Rerun the suite after upgrading Pi.

## Runtime state (not versioned)

| Path | Written by | Notes |
| --- | --- | --- |
| `auth.json` | pi `/login` | Provider credentials |
| `models-store.json` | pi | HTTP model-catalog cache |
| `sessions/` | pi | Conversation history |
| `trust.json` | pi | Project-trust decisions |
| `extensions/herdr-agent-state.ts` | Herdr | Herdr's state widget |
| `npm/` | `pi install` | Managed npm package tree |
