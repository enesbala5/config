# Social workspace

This is a minimal global workspace for the `social` module, not a lesson
library and not a full module scaffold. The router is
`<config>/misc/skills/social/SKILL.md`; the evidence guide is
`<config>/misc/guides/social/README.md`.

## Records

Per-project state stays in the working repository at `<repo>/misc/social/`.
Never read or write another project's records from here. Coverlttr's
reverse-engineered content lessons are at `<repo>/misc/social/learnings/`.

## Scope

Only what is actually needed lives here. There are no intents, providers,
rules or pipeline yet; add one with `manage-module / extend` when a real need
appears, updating the owning index in the same pass. [`skills/`](skills/README.md)
holds workers for discovery tasks; read a worker only when a task names it, and
never spend through one without an explicit allowance. Nested files follow the
read-chain in `manage-module`'s module anatomy: a nested file adds or overrides,
never restates an ancestor. `SKILL.md` is a worker's entry; its `references/`
files are read only when it names them.

## Authority

The global `social` skill owns delivery guidance; the evidence guide owns
lesson text; explicit user approval owns changes to either. Do not invent a
default when authority is absent — ask.

## Approval

Read-only work needs no approval. Publishing, connecting a network, or changing
the global skill or guide needs explicit owner approval. Done means the
requested file is correct and the relevant index is current.
