# Intent: popups

Design or improve the overlay itself: an email capture or lead magnet, discount,
exit offer, announcement banner, slide-in, or other interruption. If the
request concerns only form friction, choose `audit`; for post-capture nurture
choose `plan`; for a read-only experiment or claim review choose `verify`.

## Read first

Read `<config>/misc/modules/conversion/rules/README.md`, then
`<config>/misc/modules/conversion/rules/design/README.md`. Then read the
guide index at `<config>/misc/guides/conversion/README.md`. For behavior, read
`<config>/misc/guides/conversion/page-conversion/README.md` and only the
popup lessons named by the design rules that match the surface. For measurement,
read `<config>/misc/guides/conversion/experiments/README.md` and
`<config>/misc/guides/conversion/experiments/measure-popup-lift-with-guardrails.md`.

## Sequence

1. **Establish the need.** Check existing marketing context. Confirm the goal,
   audience, offer, page and traffic context, mobile split, and any current
   performance or complaints. State what evidence is missing before proposing
   a change. Consider whether an inline CTA or no interruption meets the goal.
2. **Specify the interruption.** Pick one purpose and the least intrusive
   suitable format. Match the offer to the page and the trigger to visitor
   intent (click, engagement, desktop exit, or an explicitly testable delay).
   Use a mobile alternative that leaves navigation alone. For announcements,
   define eligibility and an end date; for capture, collect only what is needed
   to deliver the value and specify what happens after submission.
3. **Define eligibility and escape.** Record targeting, exclusions, caps,
   dismissal persistence, cooldown and precedence across campaigns. Specify
   keyboard, touch and assistive-technology checks, and review consent,
   privacy notice and opt-in requirements for the deployment.
4. **Define success.** Specify the outcome, denominator, exposure and dismissal
   events, and page or funnel guardrails. If testing, state a single change,
   the control and the hypothesis; don't treat borrowed benchmarks as targets.
5. **Record and present.** Put the brief under `<repo>/misc/conversion/`. Include
   audience and offer, primary action, trigger and mobile fallback, exclusions
   and conflict rules, dismissal and accessibility checks, and measurement.
   Present it for approval before handing off final copy or visual execution.

## Handoff

- Approved messaging and visual briefs → `copy` and `design`; no publishing.
- Test or claim review → `verify` as a separate request.
