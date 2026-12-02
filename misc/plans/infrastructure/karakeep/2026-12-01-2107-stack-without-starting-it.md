# Plan: Stack without starting it.

- Status: in progress
- Created: 2026-12-01T23:24:51.576Z
- Project: `/home/e/config`

## Steps

- [x] 1. Stack without starting it.
- [x] 2. Template configuration.
- [x] 3. Set up routing.
- [ ] 4. Start and verify.

## Plan

I recommend **`bookmarks.enesbala.com`** for the domain and **Karakeep** for the Coolify service name. The plural reads naturally and matches `books.enesbala.com`. `bookmark.enesbala.com` is a close second; `karakeep.enesbala.com` is best if you prefer the app name in the URL.

Plan:
1. **Create the stack without starting it.** `mcp__coolify_home` confirms the `karakeep` one-click template is available on port `3000` and found no existing Karakeep service. Create it in `Tools → production` on `localhost`, using the `coolify` destination. Leaving it stopped prevents exposure before configuration is checked.
2. **Check the template configuration.** Verify the public auth URL, required template-generated secrets, and persistent storage for bookmarks, uploads, and search data. Keep Chrome and Meilisearch internal, and leave optional AI credentials unset. Missing storage can cause data loss on redeploy; an incorrect auth URL can break sign-in.
3. **Set up routing.** Confirm the chosen hostname is unused in DNS and check how the existing Cloudflare Tunnel routes `books.enesbala.com`. Follow that pattern for Karakeep, with public HTTPS and only the web component routed to port `3000`. Don’t override existing records. Keep the route private during first-account setup so nobody can register ahead of you.
4. **Start and verify.** Start the service via `mcp__coolify_home`; check container health and HTTPS, then have you create the first account and disable public signups before opening access. Save and search a test bookmark, then restart and confirm it persists. If verification fails, stop the stack or unpublish the route without deleting volumes.

**Files to modify:** None in `/home/e/config`. Execution would change Coolify service settings and, if needed, Cloudflare DNS and tunnel settings.

No changes made. Shall I proceed with `bookmarks.enesbala.com`?
