# Social workspace skill index

Read this when the task is to find popular posts, mine a hashtag, or filter results by media type. Workers are plain Markdown usable by any agent with filesystem and shell access; slash commands, MCP integrations, and a particular harness are not prerequisites.

The canonical router is `<config>/misc/skills/social/SKILL.md`; it owns delivery and listening guidance. Gates stay in the workspace [AGENTS.md](../AGENTS.md). Provider facts are declared in `<config>/misc/providers/`; a worker points to them instead of restating them.

This folder holds workers: things that ask, run commands, and produce a short list or a record. Read a worker only when the task names it.

| Task | Worker |
| --- | --- |
| Fetch popular posts, mine a hashtag, filter by carousel / reel / photo / video / shorts | [search-posts](search-posts/SKILL.md) |

Nested files: `SKILL.md` is the entry. Its `references/` files are read only when it names them, always with that `SKILL.md` first. This index is for choosing a worker, not part of the read chain.
