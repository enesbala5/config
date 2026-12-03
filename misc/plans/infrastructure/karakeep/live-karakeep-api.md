# Plan: Karakeep MCP over the existing gateway (stdio, no new gateway deps)

- Status: draft
- Created: 2026-12-03T12:12:53.281Z
- Project: `/home/e/config`

## Steps

- [ ] 1. Teach the gateway a generic stdio transport.
- [ ] 2. Keep the Karakeep MCP server in its own small helper, spawned on demand.
- [ ] 3. Make the helper reproducible from git, not from a machine.
- [ ] 4. Add `/karakeep` with API-key auth and the existing client token.
- [ ] 5. Test before production.

## Plan

Yes. Keep `mcp.enesbala.com` and add `/karakeep`; drop Supergateway entirely. The gateway stays a proxy with zero runtime dependencies of its own — it gains a *transport* it doesn't have yet (stdio), which its entry model already anticipates, and the Karakeep MCP package lives in a separate helper that starts per request and exits.

1. **Teach the gateway a generic stdio transport.** `MCPEntry` is already a discriminated shape for auth; extend it the same way, e.g. `transport: "http" | "stdio"` with `url` for http and `command`/`args` for stdio, and branch in `createGateway` instead of the current hard `url.protocol !== "https:"` rejection. For stdio, spawn the child per request, replay a synthetic `initialize` (the existing `sanitize` client-info logic already covers this) before piping the real message, read the framed JSON-RPC response, then SIGTERM the child; SIGKILL after a grace period. Kill on client disconnect and on the 60 s deadline, cap concurrent children (queue or 503 past the cap), and keep `/healthz` from spawning anything. No Karakeep-specific code in `src/`.
2. **Keep the Karakeep MCP server in its own small helper, spawned on demand.** Add `mcp/karakeep/` with its own `package.json` + lockfile pinning `@karakeep/mcp`, so the gateway's dependency tree stays untouched and the helper is just a locked-down spawn target: `command: "node"`, `args: ["mcp/karakeep/node_modules/@karakeep/mcp/dist/index.js"]`. Confirmed against `@karakeep/mcp@0.35.0`: stdio-only, reads exactly `KARAKEEP_API_ADDR`, `KARAKEEP_API_KEY`, and optional `KARAKEEP_CUSTOM_HEADERS`. No idle process; tradeoff is a cold start plus one `initialize` per request.
3. **Make the helper reproducible from git, not from a machine.** There is nothing to persist on any machine: the helper is source in the gateway repo, `node_modules` is produced per build from the committed lockfile, and the version pin is that lockfile. To avoid a hand-edited Coolify build command, put the helper install in the repo — a root `postinstall`/`prebuild` that runs `npm ci --prefix mcp/karakeep` — so a fresh Coolify app or a new host needs only the existing GitHub connector + branch. Record the Coolify env vars (`KARAKEEP_API_ADDR`, `KARAKEEP_API_KEY`) in agenix as well (`nix/secrets/…age`, alongside the client token), because Coolify's env editor is not in git and is the one thing a system reset loses. Nix can build the helper too, but that means moving the whole gateway image off Nixpacks — not worth it while the lockfile already pins the version.
4. **Add `/karakeep` with API-key auth and the existing client token.** OAuth is not available for this path: the only Karakeep MCP server today is the stdio package above and it has no OAuth flow — just the API key — and Karakeep's own OAuth-capable endpoint doesn't exist yet, so OAuth would mean building an authorization server inside our gateway (a different, much larger project; revisit if Karakeep ships a remote MCP endpoint). The exposure is limited, though: the key stays in Coolify/agenix and reaches only the child process, and clients authenticate with `MCP_ENESBALA_TOKEN` exactly as they do for `/refero` — one token unlocks both routes, so revoking rotates both. If you want independent revocation later, mint a second Karakeep API key; that's a two-line change. `/refero` stays unchanged.
5. **Test before production.** Staging and production hostnames point at the same Coolify app, so use an isolated preview first. Verify: unauthenticated `POST /karakeep` returns 401 and spawns nothing; a real `initialize` → `tools/list` → search round trip works and the child exits; killing the client mid-request leaves no orphan (`ps` in the container); parallel requests respect the concurrency cap; `/refero` and `/healthz` behave as before. Then add `/karakeep` to the shared client config.

**Files to change:** In `/home/e/dev/misc/tools/mcp-gateway`: `src/entries.ts`, `src/gateway.ts`, new `src/stdio.ts`, `src/gateway.test.ts`, `package.json` (helper install script only), `README.md`, plus new `mcp/karakeep/package.json` and `mcp/karakeep/package-lock.json`. In `/home/e/config`: `misc/mcp/mcp.json`, generated client settings, and a new agenix entry in `nix/secrets/` for the Karakeep API addr + key; the client token in `mcp-secrets.json.age` is reused. Coolify gets those two env vars; no DNS or tunnel changes.

Nothing changed. Want me to start with step 1 (the stdio transport plus its tests)?
