# Treg

## Supplies

A searchable catalog of third-party tools and access to tools registered by
your team. Use it to discover tools by task, such as finding public social
profiles or trends. The selected tool supplies the data, not the catalog itself.

## Reached through

Use the `treg` MCP server already registered in
[the shared MCP config](../../mcp/mcp.json). The endpoint is
`https://treg.to/mcp/` and requires an OAuth grant or a per-team bearer token.
Treg documents `catalog_search` to find tools and `catalog_get` to inspect a
tool's schema and price. A 401 means you need an authorized team grant or token;
tool access depends on the team's permissions.

Without an MCP client, install the vendor CLI using the
[official setup instructions](https://treg.to/llms.txt), run `treg login`, then
use `treg catalog search "<task>"` and `treg catalog get <id>` to verify access
and inspect a candidate without running it.

## Spend

Catalog execution can be billed per call. Check the individual tool's price and
team allowance before invoking it; there is no single rate for all tools.
