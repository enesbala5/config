# Module anatomy

This is the canonical structure. All of it is self-contained in this skill — do not read another module to learn it.

## Scope determines the roots

`<config>` is the verified config checkout; `<repo>` is the working repository
root. Global modules usually span two repositories; local modules do not.

| Piece | Global | Local |
| --- | --- | --- |
| Router skill | `<config>/misc/skills/<name>/SKILL.md` | `<repo>/.agents/skills/<name>/SKILL.md` |
| Workspace | `<config>/misc/modules/<name>/` | `<repo>/misc/<name>/` |
| Evidence guide | `<config>/misc/guides/<topic>/` | `<repo>/misc/guides/<topic>/` |
| Per-project records | `<repo>/misc/<name>/` | `<repo>/misc/<name>/` |

Write roots as tokens, never as machine paths. Do not link across the two roots
with Markdown links: name the other root's path in backticks instead.

### Records rule

A global module is shared across projects, so its workspace holds no per-project
state. Drafts, decisions and reviews go under `<repo>/misc/<name>/` in the
**working** repository — the same shape coverlttr uses for `misc/design/` and
`misc/video/`. Projects from different repositories therefore never mix. The
global workspace names that path; it never reads from or links into another
repository. Local modules keep records beside their workspace at
`<repo>/misc/<name>/`.

## Core (every module)

Router: `<config>/misc/skills/<name>/SKILL.md` (global) or
`<repo>/.agents/skills/<name>/SKILL.md` (local).

Workspace: `<config>/misc/modules/<name>/` (global) or
`<repo>/misc/<name>/` (local).

```
<workspace>/
├── AGENTS.md                         # hard gates + read-chain only
├── README.md                         # workspace index: intents, layers, records
├── intents/
│   └── <intent>/README.md            # one folder per intent, entry file
├── providers/
│   ├── README.md                     # external-backend index; "No external providers" when none
│   └── <provider>/README.md          # one per adopted backend (added via `extend`)
├── LEARNINGS.md                      # findings from real work, with status
└── CONSUMED-LESSONS.yml               # lesson paths + dates consumed by module changes
```

## Optional layers (add only when justified by the purpose)

```
<workspace>/
├── pipeline/
│   ├── README.md                     # stage -> guide-bucket routing index
│   └── <stage>/README.md             # one per stage, adds/overrides only
├── projects/                         # per-target records when work is stateful
│   └── README.md                     # record shape + index convention
├── references/                       # examples of what output could look like
│   └── README.md
├── rules/                            # reusable rule sets when there are many
│   └── README.md
└── skills/                           # task-specific workers, added via `extend`
    ├── README.md                     # worker index; chooser, not read-chain
    └── <worker>/
        ├── SKILL.md                  # worker entry
        └── references/               # read only when the worker names them
```

### Closed folder set

The folder set above is closed. A module may use any declared top-level file or
directory; it does not invent a new sibling folder. Never add `research/`,
`notes/`, `docs/` or similar to hold work that does not fit — choose an existing
home:

| Content | Home |
| --- | --- |
| How-to instructions and worker steps | `skills/<worker>/SKILL.md` |
| Backend supplies, reach and spend | `providers/` |
| Examples of what output could look like | `references/` |
| Rules that must be true, with lesson evidence | `rules/` |
| Point-in-time project data | `<repo>/misc/<name>/`, never in the global workspace |

`references/` is an example gallery, not a place for process or skill
instructions. The lock is a documentation rule: adding a new folder type means
changing this anatomy first.

Templates for every file above live in [`../templates/`](../templates/).

## What each file owns

| File | Owns | Never contains |
| --- | --- | --- |
| Router `SKILL.md` | Intent table + one file to read; root-anchored path tokens | Rules, gates, implementation steps, `../` chains |
| `AGENTS.md` | Hard gates, where records live, read-chain, authority, approval | Task instructions, lesson content |
| `intents/<intent>/README.md` | The sequence for one intent, its gates and handoffs | Other intents' flows, duplicated gates |
| `providers/README.md` | Index of external backends: supplies, reach, spend | Workflow rules, approval gates, project data |
| `providers/<provider>/README.md` | Minimal backend contract: supplies, reach, spend; gates point at `AGENTS.md` | Copied lesson text, credentials, signed URLs, gate policy |
| `skills/README.md` | Worker chooser index | Worker instructions, gates, read-chain prose |
| `skills/<worker>/SKILL.md` | One worker's instructions and what-to-read table | Gate policy, lesson content, other workers' flows |
| `skills/<worker>/references/*` | Detail named by that worker | A second worker's flows, project data |
| `pipeline/README.md` | Stage → lesson-bucket routing | Lesson content |
| `rules/<...>` | What must be true, with pointers to lesson evidence | Copies of lesson prose |
| `LEARNINGS.md` | Findings from real work, with status | Guide lessons, final rules |
| `CONSUMED-LESSONS.yml` | Append-only log of lessons that materially informed module changes (`lesson`, `consumed_on`) | Mere reading/consideration; findings from real work |

## Read-chain

A nested file does not link to its parents or claim a parent "applies". The reader loads, in order: workspace `README.md` → `AGENTS.md` → relevant index (`pipeline/README.md`) → stage → guide root README → bucket README → named lesson. Cross-file references use `<config>` / `<repo>` token paths, not `../` chains. A nested file only **adds or overrides**; if a rule is missing in the leaf, the nearest ancestor still holds. Never read a whole bucket and never open a second sibling branch for the same question.

`skills/README.md` is a chooser, not part of that chain. Enter a worker at its `SKILL.md` and open its `references/` files only when that worker names them.

## Extension points

| Change | Cost |
| --- | --- |
| New lesson in the guide | Zero module edits — rules point to buckets |
| New intent | One folder + one router row + one `AGENTS.md` pointer |
| New provider | One folder + one row in `providers/README.md` (replace the "none" line) |
| New worker skill | One folder under `skills/` + one row in `skills/README.md` |
| New stage/axis | One `pipeline/` folder + one row |
| New rule set | One file in `rules/` + one index line |
| New finding | One `LEARNINGS.md` entry with status |
| Lesson informs module change | Append one event to `CONSUMED-LESSONS.yml` |
