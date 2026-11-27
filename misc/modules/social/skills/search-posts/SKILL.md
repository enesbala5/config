---
name: search-posts
description: Fetch popular social posts and filter them by media type. Use when the user wants to find popular or trending posts, reverse-engineer top posts, mine a hashtag, or keep only carousels, reels, photos, videos or shorts. Covers TikHub, Treg tool discovery, Zernio limits and free public endpoints. Does not schedule or publish (the social skill owns delivery) and does not write social copy.
---

# Search posts

A worker for discovery, not delivery. It answers "what is popular here, and which of these are carousels/reels?" Gates stay in the workspace [AGENTS.md](../../AGENTS.md). Provider facts live in `<config>/misc/providers/`; read only the reference below that the task needs, never this whole tree.

## Cheapest path first

1. Name the platform, keyword or hashtag, and the type to keep. Ask if any are missing.
2. Stay on free reads until spend is authorized: `tikhub-mcp routes`, `tikhub-mcp tools PLATFORM`, `zernio-mcp routes`, and the public `curl` recipes in [providers](references/providers.md).
3. Paid calls need an explicit allowance. TikHub is $0.001–0.01 per request, priced per endpoint; check the endpoint price and the account's credit before a batch. Never print an API key or resolved headers — the wrapper reads `${MCP_SECRETS:-/run/agenix/mcp-secrets.json}` itself.
4. Prefer a type-specific endpoint over post-filtering a mixed feed. When a mixed feed is unavoidable, verify the type fields on one live response before trusting them at scale ([type-filters](references/type-filters.md)).
5. Report the endpoint, query, count by type, and what was spent. Treat metrics as point-in-time snapshots, not benchmarks.

## What to read

| The request | Read |
| --- | --- |
| Which provider, how it is reached, what it costs, what is free | [providers](references/providers.md) |
| Which endpoint is "popular" on each platform; exact tool names and arguments | [endpoints](references/endpoints.md) |
| How to keep only carousels / reels / photos / videos / shorts | [type-filters](references/type-filters.md) |

A saved Coverlttr sample lives at `<repo>/misc/social/records/popular-posts-sample.json`; it is a record of one audit, not a source of truth for another project.
