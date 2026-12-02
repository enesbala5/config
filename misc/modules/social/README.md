# Social workspace

Global workspace for the `social` module. It is deliberately minimal: the
router is `<config>/misc/skills/social/SKILL.md` and the evidence guide is
`<config>/misc/guides/social/README.md` (link-preview metadata). This workspace
holds no per-project state.

## Records

Per-project records and content learnings live in the working repository at
`<repo>/misc/social/`. For Coverlttr, `<repo>/misc/social/learnings/` holds
reverse-engineered social-content lessons derived from
`<repo>/misc/marketing/instagram-top-posts/`. Projects in other repositories
keep their own records there; never read across repositories from here.

## Workers

[`skills/`](skills/README.md) holds workers for discovery tasks the router does
not own: plain Markdown usable by any agent with filesystem and shell access.
The current worker is `search-posts` (popular posts and media-type filtering).
The global `social` skill stays the router; a worker never relaxes its gates.

## Delivery

- [Deliver via Zernio](intents/deliver/README.md) — routing, workspace batching,
  verification, and reporting.
- [Approval gates](AGENTS.md) — checks before writes and owner approvals.
- [Personal-account rules](rules/personal-accounts.md) — separate from project
  brand rules. Coverlttr brand and cadence rules live in its checkout at
  `misc/social/rules/delivery.md`.

Zernio provider setup stays under
`<config>/misc/modules/marketing/providers/zernio/README.md`.

## Findings

No `LEARNINGS.md` yet: a finding is recorded only after a lesson has been
applied in real work.
