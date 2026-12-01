# Plan: Move the TikHub definition out of marketing, bu...

- Status: complete
- Created: 2026-11-26T17:44:39.662Z
- Project: `/home/e/config`

## Steps

- [x] 1. Move the TikHub definition out of marketing, bu...
- [x] 2. Give Treg one shared definition too.
- [x] 3. Link each workflow to the shared definitions.
- [x] 4. Links and check that runtime behavior is unchan...

## Plan

Plan:

1. **Move the TikHub definition out of marketing, but keep a link there.** Put the canonical README at `misc/providers/tikhub/README.md`. Social listening is the clearest fit, but marketing research can still use public posts as audience or competitor evidence. This pass would move **only the docs**: the wrapper and its config stay together at their current path because Home Manager’s installed `tikhub-mcp` command points there. That keeps the command working without a rebuild and preserves the in-progress setup.  
   **Files:** move `misc/modules/marketing/providers/tikhub/README.md` → `misc/providers/tikhub/README.md`; leave `tikhub-mcp.sh`, `mcporter.json`, and `nix/nixos/modules/home/default.nix` unchanged.

2. **Give Treg one shared definition too.** Add `misc/providers/treg/README.md` describing the existing tool-catalog and team-tools MCP registration. Verify which discovery capabilities are available before naming them, and mark unverified pricing or permissions as unknown. Don’t present Treg as a social-data source or publishing backend.  
   **File:** `misc/providers/treg/README.md` (new). No MCP registration changes.

3. **Link each workflow to the shared definitions.** Add TikHub and Treg to the marketing provider index, with one-line “Defined at …” entries in the provider folders. Point the marketing research intent to that index when choosing sources. In the standalone `social` skill’s listening reference, link directly to the shared definitions: TikHub for public social research, Treg for tool discovery, and Zernio remains the delivery path. Leave `copy` alone for now: its `social` intent explicitly forbids platform API calls.  
   **Files:** `misc/modules/marketing/providers/README.md`, `misc/modules/marketing/providers/tikhub/README.md` (replaced by a pointer), `misc/modules/marketing/providers/treg/README.md` (new pointer), `misc/modules/marketing/intents/research/README.md`, `misc/skills/social/references/listening.md`.

4. **Verify links and check that runtime behavior is unchanged.** Run the marketing module verifier, resolve the social reference links, and run `tikhub-mcp routes` if installed. That checks local routing without credentials or paid calls; it does not prove live access. Review the diff to make sure no provider definition is duplicated and no existing setup changes were overwritten.  
   **Files:** none.

No changes made. Does **marketing + the standalone `social` skill** cover the first pass, or did you also want to change the `copy` module’s social intent?
