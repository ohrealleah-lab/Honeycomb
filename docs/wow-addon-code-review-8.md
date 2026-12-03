# Honeycomb: code review 8

*Reviewed 2026-12-02: three commits that no earlier review covered, `6db18956` (smart drop in
Solitaire and Beecell), `921ba36c` (review 6 fixes) and `6b614ecb` (point popups, longer
trails, 4x confetti). Review only: no code was changed.*
*Baseline: `make test` in `wow/` passes on a private copy of the current checkout (including
`smoke_monkey.lua`: 45,131 random steps, 75 smart drops, no errors).*
*Not reviewed: `264ff5f7` (36-copy trails, `/hcb party`) and `a3b32bee` (WoW 1.0.1: drop-down
lists, slower confetti fade). They came after these three, and they changed `UI/Celebrate.lua`
again, so the trail and confetti code below is the 6b614ecb version. They are the next thing
to review (review 9).*

**Update, 2026-12-02: Leah chose to leave the grip covered while Options, Statistics and Help
are open.** Only the out-of-date comment in `UI/Zoom.lua` was reworded (#2). No behaviour
changed.

## Summary

These three commits are in good shape. Smart drop does what the Mac does, the point popup sits
at the right height, and a damaged save no longer breaks the addon. There is one small thing:
when Options or a Statistics box is open, it now covers the corner resize grip. That is a side
effect of review 6's "what draws on top" fix, and it may be fine by you.

Nothing here has been seen in game. "Confirmed" means shown by reading the code or in the fake
WoW.

## Findings

| # | Severity | Where | Problem | Suggested fix |
|---|---|---|---|---|
| 1 | small (confirmed by reading; Leah's call) | `UI/Zoom.lua:183`, `UI/OptionsPanel.lua:549`, Statistics boxes at `UI/SolitairePanel.lua:845` (also Beecell, Draw Poker, Blackjack) | **Options and Statistics now cover the resize grip.** The grip is at level 100 (its comment says "above every game's panel and Options"). Review 6 raised Options from 50 to 190 and Statistics from 61 to 200. Both boxes fill the whole inside of the window, so while one is open the grip is under the dark cover and can't be dragged. Only a 3-pixel sliver outside the cover still works | Either leave it (it works like a pop-up that has to be closed first) and fix the old comment, or lift the grip above those two boxes (level 195 or so, still under Help) |
| 2 | tidy-up | `UI/Zoom.lua:183` | The comment is now wrong (see #1) | Reword it with whichever choice you make |

Help (210) has covered the grip since before review 6, so nobody has been able to resize with
Help open. That looks intentional, so it is only here for completeness.

## How to see #1 in game

No test file is needed. Run `make install` in `wow/`, then `/reload`.

1. Open `/hcb` and drag the little corner grip at the bottom right a little. The window
   resizes. Good.
2. Press **Options**. The game goes dark and the Options box shows.
3. Try to drag the corner grip again. Nothing happens (that is the finding), and the grip
   looks dimmed.
4. Close Options. The grip works again.
5. Repeat with **Statistics** in Solitaire.

## Checked and fine

- **Smart drop** (`Game:smartStart` in Solitaire, `Game:dragStack` in Beecell): finds the
  longest end part of the dragged stack that can legally move, the same as the Mac's
  `SmartDrop.resolve`. The panels use the card the player picked up and move it with the
  right index. The monkey test exercises it (75 smart drops), and each game's own smoke
  test has a "drag one card too many" case.
- **Drag ghosts in Beecell** (level 19): above the columns and cells, as intended.
- **Point popup** (`UI/PointPopup.lua`): sits at panel + 28, above the cards (3 and up) and
  under the cascade (panel + 30), the win box (150), banners and confetti. Hiding and
  re-showing keeps it on top. The suit colour follows Card Colors.
- **Damaged saves** (`Game/Profile.lua`): a bank or deck with odd ids, wrong types or missing
  parts falls back to defaults instead of erroring. I fed it strange ids to check, and it
  held. `smoke_saves.lua` removes 75 values one at a time and still passes.
- **Unused-stock glow** (`K.save`/`K.load`): `hasDrawn` and `nudged` are saved and read back, so
  the glow no longer comes back after `/reload`.
- **Stacking order** (every `SetFrameLevel` in the addon): cards 3+, popup 28, cascade 30,
  win box 150, banners 160, confetti 170, Options 190, Statistics 200, Help 210, questions
  220. No other pair is in the wrong order. The `?` button is in the title bar, outside the
  stage, so it is not covered by anything.
- **Trails and confetti (6b614ecb version):** counts are fixed and reused, not made again each
  win, so there is no leak. (The newer commits changed these numbers; review 9 should check
  them again.)

## Test gaps

- The fake WoW can't show overlaps of real frames, so #1 was found by reading levels, not by a
  test. A test could check that the grip's level is above or below each box on purpose.
- It can't show how the trails, confetti or popup look or how smooth they are, or what a
  real drag feels like on Forever or Retail.
- Smart drop has one direct case per game ("one card too many"). Other shapes (an empty
  column, a free cell) are only reached by the random monkey test.

## For Leah

One question only: do you want the grip to stay covered while Options and Statistics are open
(nothing to change but a comment), or work always? I would leave it covered. It matches how
Help already works, and it keeps a half-hidden dark screen from being resized by accident.
