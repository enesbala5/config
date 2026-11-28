# Workers

Read this when choosing a task-specific worker. A worker is plain Markdown
usable by any agent with filesystem and shell access; slash commands, MCP
integrations and a particular harness are not prerequisites.

`SKILL.md` is a worker's entry. Its `references/` files are read only when that
worker names them, with the `SKILL.md` first. This index chooses a worker; it is
not part of the read chain. The router owns intent selection and the workspace
`AGENTS.md` owns gates.

## Entries

- _{{worker name}} — what it does and which request should read it}_
