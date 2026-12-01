# seo workspace

This is a workflow workspace, not a lesson library. Evidence-backed lessons stay
in `<config>/misc/guides/seo/`. This folder holds hard gates, intent entries, and findings
from applying the guides to real work.

This file holds the hard gates only: one intent, where records live, authority,
approval, and the read-chain. Everything else is loaded per intent.

## Start here

Read the router at `<config>/misc/skills/seo/SKILL.md`. It is the only `seo` entry skill
and routes to one intent:

- **audit** — `<config>/misc/modules/seo/intents/audit/README.md`
- **keywords** — `<config>/misc/modules/seo/intents/keywords/README.md`
- **clustering** — `<config>/misc/modules/seo/intents/clustering/README.md`
- **competitor** — `<config>/misc/modules/seo/intents/competitor/README.md`
- **landscape** — `<config>/misc/modules/seo/intents/landscape/README.md`
- **local** — `<config>/misc/modules/seo/intents/local/README.md`
- **links** — `<config>/misc/modules/seo/intents/links/README.md`

Shared workers are indexed at `<config>/misc/modules/seo/skills/README.md`. Read one only when
the task names it: `seo-report` owns report delivery, `seo-fundamentals` owns the tool-agnostic
technical checklist.

A rule is what must be true; a lesson in `<config>/misc/guides/seo/` is the evidence behind
it. Never mix the two roles in one file.

## Hard gates

1. **Provider before spend.** Confirm the OpenSEO connection and credits with `whoami`;
   if it is unavailable, say so and stop. Reuse research-log results under 30 days old
   instead of re-buying them. Respect an explicit budget and name what it prevented.
2. **No invented facts.** Missing metrics are `unknown` with a reason. Separate what a tool
   reported from what was verified by hand, and keep estimates labelled as estimates.
   No invented people, emails, handles, conversion rates or revenue.
3. **Confirmation before writes.** Ask before `save_keywords`, before replacing tags,
   before `update_project_context` changes supplied by the user, and before any publishing.
4. **Context is the authority.** Business, goal, markets, pages, competitors and positioning
   come from project context or the human. If a required input is absent, ask once and stop;
   never invent a default audience, offer or claim.
5. **Live checks for ranking claims.** A ranking that drives a recommendation is checked
   during the run; SERP `rank` counts every result block, so count organic listings yourself
   and record query, country, language and date.
6. **Report-only delivery.** Research is delivered through the `seo-report` worker saved to
   the project; chat gets three bullets and the link. No report body pasted into chat.
7. **One intent per request.** Do not load a second intent or a second sibling guide bucket
   for the same task. A worker never relaxes these gates.

## Nested files: read the chain

Applies to every nested tree here — `intents/`, `rules/`, `skills/`, `providers/` and the guide tree.

- A file does not link to its parents or claim a parent "applies". The reader
  loads the chain, root first, ending at the file the task names: the tree's
  index, each ancestor's index, then the file itself. Cross-file references
  use the root-anchored tokens below, never `../` chains.
- A nested file only adds or overrides. Do not restate an ancestor. If a rule
  is missing in the leaf, the nearest ancestor's rule still holds.
- Never read a whole bucket of lessons, and never open a second sibling branch
  for the same task.

## Records

This shared workspace holds no per-project state. Drafts, decisions and reviews live in `<repo>/misc/seo/` in the working repository, so projects from different repositories never mix. Name that path; never link across roots.

## Providers

External backends are declared in `<config>/misc/modules/seo/providers/README.md`. "No external providers"
is a valid declaration; a backend is added with `extend` (`target: provider`).
Gates for using one live here, not in the provider docs.

## Authority

The human's supplied inputs and the project context own the business facts: what the
company does, its goals, markets, pages, competitors and claims. Guide lessons own the
evidence; the rules in `<config>/misc/modules/seo/rules/README.md` own how this module
applies it. A provider tool supplies data, never a decision.

## Approval

Research stays a draft until the human accepts it. Reports are saved through the
`seo-report` worker; keywords are saved, tags replaced and project context changed only
with explicit confirmation. This module never publishes, schedules, sends outreach or
connects a network. A source skill is deleted only after its evidence is captured and
the user confirms its exact path.
