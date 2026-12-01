# Providers

External backends this module uses. A provider is a backend that supplies
something the work needs — a generated asset, a transcription, a hosted file.
This index says what each one supplies, how it is reached and what it costs.
Workflow rules and approval gates live in the workspace `AGENTS.md`, never here.

## Entries

| Provider | Supplies | Reached through | Spend |
| --- | --- | --- | --- |
| `openseo` | Keyword, SERP, domain, backlink, crawl and local-business research; report storage | `openseo` MCP registered in `<config>/misc/mcp/mcp.json`; verify with `whoami` | Credits. Free reads and paid research calls are listed in the provider contract; exact balances come from `whoami` |
