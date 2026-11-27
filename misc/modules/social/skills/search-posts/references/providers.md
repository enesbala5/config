# Providers for post discovery

Facts about access and cost. Endpoint names are in [endpoints](endpoints.md); type fields are in [type-filters](type-filters.md). Canonical setup notes live in `<config>/misc/providers/`.

## TikHub — the only provider with real popular/feed endpoints

On-demand hosted MCP for seven platforms: `instagram`, `linkedin`, `reddit`, `threads`, `tiktok`, `twitter`, `youtube` (~380 tools total).

```sh
tikhub-mcp routes                            # free, local; no key needed
tikhub-mcp tools instagram                   # free metadata; live tool names + schemas
tikhub-mcp call instagram TOOL '{"arg":"value"}'   # billed data call
```

- Wrapper: `<config>/misc/modules/marketing/providers/tikhub/`. It reads `TIKHUB_API_KEY` from `${MCP_SECRETS:-/run/agenix/mcp-secrets.json}` and passes it as a process environment variable. Never print the key or paste it into a command.
- Price: `$0.001–0.01` per request, endpoint-specific; ~50 free requests plus $0.05 free credit for new accounts, and free credit is not accepted by every endpoint. Confirm the unit price in the TikHub API Marketplace before a batch. MCP calls bill the same as direct calls.
- Every successful response carries a `cache_url` readable for 24h at no extra cost — use it to recover a mishandled response instead of repeating a paid call. Repeating a call is a new charge.
- The `tools` listing gives input schemas only. Output fields must be verified with one small live call before writing a filter.

## Treg — discovery when the source is unclear

Registered MCP server `treg` (`https://treg.to/mcp/`, OAuth grant or team bearer token) with `catalog_search` and `catalog_get`. It finds a tool; the selected tool supplies the data. CLI is not installed on this host as of 2026-11-27, so use the MCP server. Check each tool's price with `catalog_get` before invoking it; there is no single rate. Docs: `<config>/misc/providers/treg/README.md`.

## Zernio — delivery/analytics, not discovery

`zernio-mcp routes` lists configured workspaces (`coverlttr-paid`: x, linkedin; `coverlttr-free`: facebook, instagram; `personal`: x, reddit). `zernio-mcp call WORKSPACE search_tools '{"query":"..."}'` discovers tools; `metrics_get_post_metrics` reads metrics only for posts in your own workspaces. Reddit feed and search return `503 PLATFORM_DISABLED` because Reddit blocked third-party apps. Do not use Zernio to find popular posts. Docs: `<config>/misc/modules/marketing/providers/zernio/README.md`.

## Free public endpoints (no key, no charge)

From `social/references/listening.md`:

```sh
curl -s -A "listening/1.0" "https://www.reddit.com/search.json?q=KEYWORD&sort=new&t=day&limit=25" | jq '.data.children[].data'
curl -s "https://hn.algolia.com/api/v1/search_by_date?query=KEYWORD&tags=story&numericFilters=created_at_i>${SINCE}" | jq '.hits[]'
curl -s "https://public.api.bsky.app/xrpc/app.bsky.feed.searchPosts?q=KEYWORD&limit=25&sort=latest" | jq '.posts[]'
```

These are keyword search, not "popular" feeds. Observation from 2026-11-27 on this host: Reddit returned HTML instead of JSON and Bluesky returned 403; HN responded but matched loosely. Treat a blocked recipe as unavailable, not as an empty result.
