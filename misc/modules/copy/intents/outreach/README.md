# Intent: outreach

Owns B2B cold-email drafts, rewrites, subject lines and outbound follow-up
sequences. This intent does not build prospect lists or run campaigns.

## Read first

1. `<config>/misc/modules/copy/README.md` for the workspace index.
2. `<config>/misc/modules/copy/rules/README.md`, then `<config>/misc/modules/copy/rules/outreach/README.md` for the cold-email checks.
3. `<config>/misc/modules/copy/rules/cross-cutting/README.md`, then `<config>/misc/modules/copy/rules/cross-cutting/claims-must-trace-to-a-source.md`.

## Sequence

1. Check for product-marketing context in `<repo>`: start with a README or
   overview in `marketing/` or `docs/marketing/`, or a project
   `product-marketing.md`. Read only relevant material for offer, buyer and voice.
2. Confirm the recipient or segment, desired response, and the problem and
   value on offer. Use inputs already supplied or explicitly confirmed by the
   human; ask once and stop if one is missing. For a rewrite, get the original
   copy; for a continuation, get prior-touch content and count. A verified
   trigger and proof point help but are optional: omit them if unavailable.
3. Choose a relevant angle and structure (e.g. observation → problem → proof
   when available → ask). Apply the outreach checks to the subject, body and
   every follow-up. For revisions, name the main issues and draft the fix. If
   performance data is supplied, separate possible causes from known facts.
4. Check against the outreach rules and the claims rule before handoff. For
   high-stakes work, use `<config>/misc/modules/copy/rules/editing/high-stakes-panel-gate.md`.
5. Use the cold-email shape in `<config>/misc/modules/copy/references/output-contracts.md`.
   Keep drafts and any decision record in `<repo>/misc/copy/`.

## Handoff

- Warm, opt-in or lifecycle nurture → refer to `conversion` → `plan`; don't
  apply cold-email patterns.
- Read-only QA → `verify`.
- A sending, scheduling or list-building request is outside this intent.
