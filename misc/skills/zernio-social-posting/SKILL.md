---
name: zernio-social-posting
description: Existing entry point for Zernio delivery via social, including Coverlttr and personal account guardrails.
---

# Zernio social posting

Use the `social` skill for delivery. Its on-demand `zernio-mcp` command, setup and account selection are documented in `<config>/misc/modules/marketing/providers/zernio/README.md`. Do not export workspace keys or maintain a routing table. Group approved targets by workspace; create and confirm one post per group. Capture published platform URLs when available. Obtain explicit approval for new connections and for immediate publishing outside an approved cadence.

Report outcomes to the cadence owner without duplicate notifications.

For Coverlttr brand posts and replies, read `misc/social/rules/delivery.md` in the Coverlttr checkout. Those rules do not apply to personal accounts.

## Personal account guardrails

- Reddit: use personal identity unless the owner explicitly approves brand use. Respect subreddit self-promotion, flair, title and cooldown rules; prefer helpful comments, not link spam. No burners.
