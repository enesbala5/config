# TikHub: on-demand platform MCP

`tikhub-mcp` is one command for seven hosted MCP endpoints: Instagram, LinkedIn, Reddit, Threads, TikTok, X/Twitter (`twitter`), and YouTube. It uses `mcporter` on demand without registering an editor MCP server.

```sh
tikhub-mcp routes                         # local platform list; no key needed
tikhub-mcp tools instagram                # live tool names and schemas
tikhub-mcp tools tiktok
tikhub-mcp call PLATFORM TOOL '{"argument":"value"}'
```

Use the tool name and arguments from the selected platform's schema. The platform list does not verify connectivity or API-key permissions.

## Spend

TikHub data calls are subject to [request pricing and quotas](https://tikhub.io/pricing). Check the endpoint rate and account allowance before running a batch. The local `routes` command does not contact TikHub.

## Setup

Add a top-level `TIKHUB_API_KEY` string (the raw key, without `Bearer `) with `manage-secret mcp-secrets.json.age`. Apply the normal Nix configuration to install the command and activate the updated secret. The wrapper reads `${MCP_SECRETS:-/run/agenix/mcp-secrets.json}` at call time and passes the Authorization header via a process environment variable, not a command argument or generated editor config.

The [wrapper](../../modules/marketing/providers/tikhub/tikhub-mcp.sh) and its [route config](../../modules/marketing/providers/tikhub/mcporter.json) remain together at the path used by Home Manager.
