# Plan: Spacing

- Status: complete
- Created: 2026-12-03T20:03:48.770Z
- Project: `/home/e/config`

## Steps

- [x] 1. Spacing
- [x] 2. Model + effort in the input line (restores the ...
- [x] 3. Verify

## Plan

Answers first: the model indicator was never removed — it's still the footer's right side (and `/model`, the footer's context line), but it moved visually because the input gained its own top border, pushing content up. No half-space character exists in Unicode that terminals advance by half a cell; the closest are the fixed-width spaces (U+2005 ` `, U+2009 ` `) which I'll use instead.

Findings:
- Top border: my `ModeBadgeEditor` renders the base editor's borders; `embedWorkingStatus: true` draws the *spin row* in the top border. Default editor has no top border → drop the top border and pass `embedWorkingStatus: false` so the spinner row stays as the default separate row. In fullscreen the transcript/dock boundary will be blank otherwise, so keep a bottom-only border.
- Weight: pi's style API only emits `bold` (SGR 1) / `dim` (SGR 2) — no semibold. Current badge is `bold`, so it becomes normal weight, colored.
- Tint: `mixColors(surface, tone, 0.05, "srgb")` (5%).
- Model: only derivable from `ctx.model` / `pi.getThinkingLevel()`; extensions can't read the routing info the built-in footer uses, so no exact replica is possible.

Plan:

1. **`modes/index.ts` → `renderBadge`** — drop `bold: true`; tint `0.05` for both appearances; keep `fg: tone` on `mixColors(theme.colors.toolPendingBg, theme.colors[tone], 0.05, "srgb")`. No other color changes.

2. **`modes/badge-editor.ts` → no top border, no extra top edge**
   - Construct with `{ embedWorkingStatus: false }`, so the working row stays the default standalone row directly above the input.
   - `renderTopBorder()` returns `super.renderTopBorder(...)` (one border row) but then the render loop blanks that row (`this.borderColor(" ".repeat(width))`) and drops the `" ↑ N more "` overflow marker into the bottom border instead (append the label to `renderBottomBorder` when hidden lines exist), so nothing is lost.
   - Bottom border stays as it is now (full width, badge shown there only if you want it emphasized — keep it plain).

3. **Spacing** — prefix becomes `chip + U+2009` (thin space, ~0.2em in your font) instead of `chip + " "` for the gap to the text; `prefixWidth` is measured with `visibleWidth`, so layout/mouse math is unaffected. Icon→label gap inside the chip gets U+2005 (four-per-em) so it reads slightly tighter than a full space.

4. **Model + effort in the input line (restores the indicator you're missing)** — extend the badge to `⚒ build   gpt-6.2-sol · medium`: model short id from `ctx.model` (strip provider, `no model` when absent) and `pi.getThinkingLevel()`, both in `muted` on the same 5% surface so they read as secondary to the mode name, followed by the thin space and a normal-text-input start. When the terminal is too narrow, the model segment drops first (`prefixWidth + label + model` overflow check), then the mode label, then the whole chip falls back to the plain editor as today.

5. **Verify** — node layout test (equal widths, wrapping indent, narrow fallback), pty runs in `circus` and `circus-light`: input has no top border line above it, no `bold`/`semibold` SGR on the badge, tint ≈ `5%` mix, model + effort visible before the cursor, working spinner still shows during a turn, `/mode` cycling updates the label.

Files: `modes/index.ts`, `modes/badge-editor.ts`. ~20 minutes.

Risks: dropping the top border means the input box is delimited only below (that's what you asked for, but `↑ N more` now needs the bottom-border marker); a virtual/routed model can't be shown, only the configured one; thin-space glyphs depend on font coverage (fall back to two normal spaces, measured the same way).
