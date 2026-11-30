# Honeycomb WoW addon: what it shows, compared with the Mac

*Reviewed 2026-11-29, at commit 285bb60d. Review only: no code was changed.*

**How this was checked:** by reading the Mac and WoW screen code side by side. Nothing here has
been seen in game yet. Differences already listed as WoW exceptions in `wow/CLAUDE.md`, or
marked as Leah's choice in the code, are left out.

## Worth fixing first

| # | Game | Mac | WoW |
|---|---|---|---|
| 1 | Honeycomb | After a loss the result box says **"Not today, partner!"** | Says "You Lose" (`UI/MainFrame.lua:400`) |
| 2 | Honeycomb | After a win, the opponent's face-down cards **turn face up** while the result box is up | They stay face down (`UI/MainFrame.lua:220`) |
| 3 | Honeycomb | In No Stress Mode the win box has no card-collecting lines | Can still show "card bank full", "all cards obtained" or the steal protection line (`UI/MainFrame.lua:386-394`) |
| 4 | Honeycomb | **Manage Decks** is hidden during a match and in No Stress Mode | Always on the toolbar (`UI/MainFrame.lua:1212`) |
| 5 | Honeycomb | After closing the result box with X, a **Rematch** button is on the toolbar | No Rematch there, so closing the box loses the rematch |
| 6 | Solitaire, Beecell | Empty foundations show a faint **"A"** | Blank outlines |
| 7 | Solitaire, Beecell | A hint lights up **every card** in the stack to move | Lights only the first card of the stack |

## Smaller differences

| # | Game | Mac | WoW |
|---|---|---|---|
| 8 | Honeycomb | Your hand and score are labelled with your **rank name** (Nurse Bee up to Apiarist) | Always "You" |
| 9 | Honeycomb | Before a match, both hands show five face-down cards | Both hands are empty |
| 10 | Honeycomb | When Pollination/Smoked Out changes, the numbers pulse and the badge glows for a second | The badge changes quietly. More noticeable now that the numbers stay as printed |
| 11 | Honeycomb | Deck Builder: right-click a bank card to remove it from the deck | Remove only by clicking it in the deck row |
| 12 | Honeycomb | Hint and Undo appear only during a match | Always there, greyed out |
| 13 | Solitaire | If you never click the stock, it lights up after 5 seconds, once per game (off with Hide Hint Button) | No nudge |
| 14 | Solitaire | Game Over box: Restart happens straight away | Asks first (`UI/SolitairePanel.lua`). Beecell already matches the Mac |
| 15 | Solitaire, Beecell | The "You Win!" box can be closed with X | No X |

## Celebrations (one decision for all)

| # | Game | Mac | WoW |
|---|---|---|---|
| 16 | Solitaire, Beecell | Winning sends the cards **bouncing** down the screen, with confetti | Sound and box only |
| 17 | Draw Poker, Blackjack | Winning has confetti and a pulsing, glowing result | Sound and box only |

I found no note saying these were left out on purpose. They would be the biggest job here, and
need checking for stutter in game.

## Looks the same

Honeycomb's rules bar, banner timing, statistics, Rules screen choices, Card Bank sorting and
stat search; Solitaire's and Beecell's status bar, autocomplete and Game Over wording; Draw
Poker's and Blackjack's result wording, streak lines, hand totals and hidden dealer card.

## Not compared

Help text, banner wording (generated from the app), Options and Themes screens, Spanish,
card face artwork, and exact colours, fonts and sizes. Draw Poker, Blackjack and Beecell were
compared on their main screens and results, not every line of the Mac files.

## Suggested order

1. **1 to 3:** small fixes, and the result box is where you'd notice them.
2. **4 to 7:** small, everyday use.
3. **8 onwards:** pick the ones you care about. Some may be fine to keep as WoW's own way.
