# Workers

Read this when choosing a task-specific worker. A worker is plain Markdown
usable by any agent with filesystem and shell access; slash commands, MCP
integrations and a particular harness are not prerequisites.

`SKILL.md` is a worker's entry. Its `references/` files are read only when that
worker names them, with the `SKILL.md` first. This index chooses a worker; it is
not part of the read chain. The router owns intent selection and the workspace
`AGENTS.md` owns gates.

## Entries

- `seo-report` — the single output contract for every research intent; read whenever
  a run finishes research and needs a saved report.
  `<config>/misc/modules/seo/skills/seo-report/SKILL.md`
- `seo-fundamentals` — tool-agnostic technical and on-page checklist; read when a page
  or site needs review without OpenSEO data.
  `<config>/misc/modules/seo/skills/seo-fundamentals/SKILL.md`
