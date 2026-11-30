# Honeycomb: code review 6

*Reviewed 2026-11-30, `ba934e10..e3aa209b` (`wow/` and the Mac result box glow), plus
`8cc024fc` (Change Deck on Mac, iOS, Android and Windows). Review only: no code was changed.*
*Baseline: `make test` in `wow/` passes on a private copy of e3aa209b. The Mac, iOS, Android
and Windows parts were checked by reading the code only: not built or run.*
*Not reviewed: the uncommitted "smart drop" changes to Solitaire and Beecell that another
session was making in this checkout during the review.*

## Summary

The work is in good shape. The review 4 and 5 fixes do what they say, the WoW rank names use
the Mac's thresholds, and Change Deck looks right on all the apps (a Rematch afterwards deals
the newly chosen deck). The problems found are mostly about what draws on top of what, since
the celebrations moved the win boxes and banners much higher.

Nothing here has been seen in game. "Confirmed" means shown in the fake WoW.

## Findings

| # | Severity | Where | Problem | Suggested fix |
|---|---|---|---|---|
| 1 | bug (confirmed) | `UI/OptionsPanel.lua:471` | **Solitaire: the "You Win!" box covers Options.** After a win, press Options: the win box (level 151) draws over the middle of the Options box (level 51), over its choices | Raise the Options box above the celebration layers but below Help (stage + 190) |
| 2 | bug (confirmed levels) | `UI/VideoPokerPanel.lua:374`, `UI/BlackjackPanel.lua:441` | **Banners and confetti draw over Draw Poker's and Blackjack's Statistics.** Statistics stayed at 61 while banners moved to 161 and confetti to 171 | Use + 200, like Solitaire and Beecell |
| 3 | risk (confirmed levels) | `UI/HelpPanel.lua:137`, `UI/SolitairePanel.lua:837` | In Solitaire and Beecell, Help and Statistics are both at level 201. With Statistics open, pressing "?" may mix the two on screen | Put Help at + 210 (still under the questions at + 220) |
| 4 | small (confirmed) | `Game/Klondike.lua:737`, `:768` | **The unused-stock glow forgets after `/reload`.** The save doesn't keep "stock already used" or "already glowed", so a resumed game can glow although you've drawn | Save and load `hasDrawn` and `nudged` |
| 5 | parity gap (read only) | iOS `HoneycombTouchView.swift:1115`, Android `HoneycombMatchUI.kt:529`, Windows `HoneycombView.axaml:218` | The Mac and WoW now glow gold **on wins only**; iOS, Android and Windows still glow on losses and ties too | Glow only on a win |

## How to see #1 in game

1. Open `/hcb` and go to the Solitaire tab.
2. Win a game, and leave the "You Win!" box up.
3. Click **Options** on the toolbar.
4. The win box sits on top of the Options box.

Until it's fixed, closing the win box with its **X** first avoids it.

## Checked and fine

- Win boxes' new **X**: a won game can't be changed afterwards (moves, drags and Undo are all
  refused), and New Game still works.
- Change Deck: hidden in No Stress Mode on every app, and hidden while picking a card to
  steal (Mac, iOS and Windows hide the whole box then; Android hides the button).
- Help for all five games: reused text pieces line up for every guide, and it scrolls back to
  the top each time.
