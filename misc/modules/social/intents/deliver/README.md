# Deliver social posts via Zernio

Read [the workspace approval gates](../../AGENTS.md) first. Use the installed
on-demand `zernio-mcp` CLI; setup and examples stay in
`<config>/misc/modules/marketing/providers/zernio/README.md`. Do not export
workspace keys, maintain a separate routing table, use a persistent MCP
connection, or fall back to raw REST.

1. Resolve the requested identity, platforms, and delivery mode (draft,
   schedule, or publish now). For Coverlttr brand posts and replies, read
   `misc/social/rules/delivery.md` in the Coverlttr checkout. Do not apply those
   rules to personal accounts. For Reddit, read the separate
   [personal-account rules](../../rules/personal-accounts.md) before selecting
   an identity.
2. If the request does not already identify the workspace, use
   `zernio-mcp routes [platform]` (local only) to match the requested identity
   and platform. Ask if ambiguous. Routes show configuration, not live
   connection status or account IDs.
3. Before a write, verify the target accounts in the selected workspace,
   delivery mode, and approval. Group approved targets by workspace. Create
   and verify one post per workspace group, not one per platform. Use
   `zernio-mcp call WORKSPACE TOOL 'JSON'` on demand. If the operation is
   unknown, discover it with `search_tools` and use its advertised schema
   with Zernio's `call_tool`. If a create result is uncertain, check status
   before retrying.
4. Report the outcome to the cadence owner without duplicate notifications.
   Include published platform URLs when available; distinguish scheduled or
   unverified outcomes from confirmed publication.

For a routing-only check, stop at the local routes step: no live calls,
post creation, scheduling, publishing, or account connections.
