# Honeycomb: code review 7

*Reviewed 2026-12-01: the uncommitted work for feature 21 (Custom Card Colors and the Themes
tab's big preview), on top of `6b614ecb`. Review only: no code was changed.*
*Baseline: `make test` in `wow/` passes on a private copy, including the new
`smoke_cardcolors.lua` (60 checks).*

**Update, 2026-12-01: all four findings are fixed (Leah's go-ahead), not yet checked in game.**
`make test` passes on a private copy (`smoke_cardcolors.lua` now has 67 checks, with new ones
for #1, #3 and #4). For #2 the four card backs were remade and compared with the old ones: only
a few pixels at the corners still differ. The text below describes the code **before** the
fixes. Hand-test steps are F25, steps 15 to 17, in `wow/TESTING.md`.

## Summary

The feature is in good shape. Every card is made by one of two card makers (plus Manage Decks'
search card), and all of them follow the new colours. Changing colours does not show hidden
cards, and the steal border stays yellow. There are two real bugs, both small to fix, one thing
to check in game, and one tidy-up.

Nothing here has been seen in game. "Confirmed" means shown in the fake WoW, or by comparing
the old and new picture files.

## Findings

| # | Severity | Where | Problem | Suggested fix |
|---|---|---|---|---|
| 1 | bug (confirmed) | `UI/OptionsPanel.lua:404` | **Reset leaves the colour picker open, and it can undo the Reset.** With the picker open, press Reset and say yes: the cards go cream, but pressing **Cancel** in the picker (or moving it) puts an old colour back | Close our colour picker when Reset is accepted (the same check used when you leave the tab) |
| 2 | bug (confirmed in the pictures) | `tools/make_textures.py:93` | **The default card backs are not quite the same as before.** The soft edges of the art are made see-through twice, so the Moogle's and SoliBee's lines look thinner and the gold heart gets a faint grey edge. Rainbow Bee and Vulpera change a little too | Keep the art as it is and only trim it to the card shape (`putalpha` instead of `paste` with a mask), then `make textures`. Tried on a copy: the differences all but disappear |
| 3 | risk (needs a look in game) | `UI/OptionsPanel.lua:192`, `UI/CreatureBack.lua:27` | **A creature may spill over the preview's face-down card.** Its creature window is sized before the card is placed. Real WoW may report a width of 0 then, so the model would fill the whole card and cover the gold line and edge. The fake WoW can't show this | Make the creature window after the cards are placed, or size it from the card's own width (`card.w`) |
| 4 | small (confirmed) | `UI/CardColors.lua:99` | **Cancel in the picker still saves the colour**, even when it is the default. Nothing looks different today, but if the default cream is changed in a later version, that player keeps the old one | When the colour being saved equals the default, remove it instead |

## How to see them in game

No test file is needed for any of these. Run `make install` in `wow/` first, then `/reload`.

### #1: Reset and the colour picker

1. Open `/hcb` and go to the **Themes** tab.
2. Click the **Card Background** swatch and pick a pink. Press **Okay**.
3. Click the **Card Background** swatch again, so the picker is open.
4. Without closing it, click **Reset**, then **Reset** again in the question. (Drag the picker
   out of the way if it covers the button.)
5. The cards turn cream, but the picker is still there.
6. Press **Cancel** in the picker. The cards turn pink again.

Until it's fixed, close the picker before pressing Reset.

### #2: Card backs

1. On **Themes**, choose the **Moogle** back, then **SoliBee**.
2. Look closely at the lines and the gold heart on the preview's face-down card.
3. Compare with the released 1.0.0, or an old screenshot. The difference is small.

### #3: Creature on the preview card

1. `/reload`, then open `/hcb` and go to **Themes** first.
2. Set **Card Back** to **Murloc**.
3. Look at how big the Murloc is on the preview's face-down card. (The hint ring covers the
   cream edge and gold line here, so they can't be used to judge it.)
4. Compare with Solitaire's face-down deck (top left). The Murloc should be the same size for
   the size of its card. If it is clearly bigger on the preview, the bug is real.

*First look (Leah's screenshot of the preview): the Murloc is mostly inside the black window,
with one claw over the ring. Not yet compared with Solitaire, so still open.*

### #4: Nothing to see

This one only shows in the saved data.

## Checked and fine

- **Old colours left behind:** none found in Honeycomb's board and hands, the drag cards, the
  Nectar Exchange cards, Solitaire, Beecell, Draw Poker, Blackjack, the bouncing cards, the Card
  Bank and Manage Decks, the point popup or the preview. (Read in the code; not every one has
  its own test.)
- **Redrawing:** hidden cards stay hidden, face-down cards stay face down, and Honey Mode's
  gold numbers stay gold.
- **Hint colour:** matches the Mac, including Hierarchy/Frenzy. The steal border stays yellow.
- **Layer order** (from the code): card body, window colour, back art, emblem, edge, rings. A
  creature draws on top, as it did before.
- **Crest and creature backs:** the new gold-line picture matches the old look.
- **Layout** (worked out from the positions, not seen): everything fits in 600 x 430 with about
  20 to spare at the bottom, with either dropdown style. The Spanish labels have room.
- **Colour picker:** leaving the tab closes it, and another addon's picker is left alone.
- **Saved data:** broken or out-of-range colours fall back or are trimmed, old saves start with
  none, and colours are read back from the save when cards are made.
- **Speed:** dragging in the picker redraws about 200 cards each time, well under a
  millisecond offline.

## Test gaps

`smoke_cardcolors.lua` covers the main paths. It does not cover:

- Reset while the picker is open (#1).
- The older style of colour picker, and leaving the tab while picking a **card** colour.
- A real save, then `/reload`, then the colours still there.
- Beecell, Draw Poker, Blackjack, drag cards, bouncing cards, the Card Bank, Manage Decks'
  search card and the point popup. They use the same card makers, so the risk is low.

The fake WoW also can't see: the pictures themselves (#2), which layer is on top, whether the
tab's parts overlap, Spanish text widths, creature models, the size of a card before it is
placed (#3), or what WoW's real colour picker does on open, Okay and Cancel. Hand test F25 in
`wow/TESTING.md` covers most of these; adding #1 and #3 to it would close the gap.
