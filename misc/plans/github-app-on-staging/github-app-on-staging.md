# Plan: GitHub app on staging.

- Status: draft
- Created: 2026-12-02T18:20:52.892Z
- Project: `/home/e/config`

## Steps

- [ ] 1. GitHub app on staging.
- [ ] 2. Move the production hostname to the GitHub app.
- [ ] 3. Production, then stop the old app.

## Plan

Coolify Home has both apps running: the **Dockerfile app** still owns `mcp.enesbala.com`, while **MCP Gateway (GitHub)** deploys `enesbala5/mcp-gateway` from `main` via Nixpacks on the staging hostname. `mcp__Refero` points to the production hostname, so deploying the GitHub app didn’t switch Refero over.

Plan:
1. **Verify the GitHub app on staging.** Confirm the deployed commit, port `8080`, and `/healthz`. Check that `REFERO_MCP_TOKEN` and `REFERO_GATEWAY_TOKEN` are runtime-only and that the gateway token matches what Refero clients already use. Test unauthenticated rejection and an authenticated MCP `initialize` → `notifications/initialized` → `tools/list` exchange. A healthy process alone won’t catch missing or mismatched credentials.
2. **Move the production hostname to the GitHub app in Coolify only.** The existing Cloudflare wildcard tunnel already routes `mcp.enesbala.com` to Coolify; no Cloudflare DNS or tunnel changes are needed. Remove `http://mcp.enesbala.com` from the Dockerfile app and assign it to the GitHub app. Keep the public HTTPS URL and `/refero` path unchanged. Avoid assigning the same hostname to both apps; expect a brief routing gap if the changes aren’t atomic.
3. **Verify production, then stop the old app.** Open a fresh Refero MCP connection and repeat the protocol test through the existing production URL. If it fails, restore the hostname to the Dockerfile app. If it passes, stop the old app but leave it undeleted for rollback.

**Files to modify:** None expected. This is a Coolify configuration change; `misc/mcp/mcp.json` and the GitHub repo stay unchanged. No changes made.
