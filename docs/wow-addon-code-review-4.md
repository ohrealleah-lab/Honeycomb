# Honeycomb WoW addon: code review 4

*Reviewed 2026-11-29, commits 4d552552 to ba934e10 (`git diff 4d552552..ba934e10 -- wow/`):
the review 3 fixes, features 11–19 (zoom, banners in Solitaire and Beecell, Vulpera and
Moogle backs, creature backs, Draw Poker and Video Blackjack, WoW picture backs and
backgrounds, the Options redesign, Help, Pop up when you die, the minimap button) and the
look changes of 2026-11-29. About 4,900 new lines in 33 addon files. Review only: no code was
changed.*
*Baseline: `make test` in `wow/` passes at ba934e10: 800 capture vectors and 200 AI vectors
with 0 mismatches, and all 15 smoke tests (Video Poker 9,185 checks, Blackjack 9,105, Options
200, Zoom 39, Leftovers 100, among others). The "Honeycomb AI error: … test error" line is the
review test causing an error on purpose.*

> **Status (2026-11-29): all six findings fixed**, each with a test (`smoke_blackjack.lua`,
> `smoke_options.lua`), and `make test` passes. #1 was confirmed in game by Leah on Forever.
> #2 did **not** happen in Leah's in-game test (keys still worked with a question up in a
> fight); it got the safety guard anyway at Leah's request. #3 and #4 can't be seen on
> English or Spanish Forever. The fixes were tested in game by Leah on Forever (2026-11-29).

## 1. Summary

The new games are faithful ports. I compared Blackjack line by line with
`BlackjackViewModel.swift` and Draw Poker with `VideoPokerViewModel.swift`. The rules, the
order results are decided in, the stats and the streaks all match. The new Hint scoring in
Solitaire and Beecell is the Mac's own (same points, same look-ahead), so review 3's #12 is
done. Saving is careful: a bad or old save is refused or thrown away, never left to break the
window. The addon still writes no globals besides its saved data, its two slash commands and
the addon-menu function. Every on-screen text has English and Spanish.

**Fix first: one small Blackjack bug (#1).** Clicking your face-up cards in the second after
a hand ends deals a new hand straight away. You never see the result box, and the hand you
just finished is gone. On the Mac only the face-down cards deal.

**Check first in game: question boxes in combat (#2).** Since feature 17 you can keep the
window open in combat (Auto-Close > Entering Combat off). If a question like "Quit this
match?" is up when a fight starts, it may swallow your keyboard until you answer it. That
means no abilities from your keys and no WASD. The code assumed the window always closes in
combat, which is no longer true.

**Two more risks worth a small guard (#3, #4):** the card fonts on Russian, Korean and Chinese
WoW, and the sleeping-bag check on Retail. Neither touches English or Spanish Forever.

The rest are small tidy-ups.

## 2. Findings

| # | Kind | Where | Problem | Fix |
|---|---|---|---|---|
| 1 | Bug | `UI/BlackjackPanel.lua:280-283` | Clicking face-up cards after a hand ends deals at once, skipping the result | Deal from a card click only when the cards are face down |
| 2 | Risk | `UI/Confirm.lua:73-80`, `Honeycomb.lua:78` | With Auto-Close > Entering Combat off, an open question can swallow every key during a fight | Let keys through from the moment a question shows; cancel any question when a fight starts with the window open |
| 3 | Risk | `UI/CardFont.lua:15-21`, `:40-50` | Card fonts are fixed file names; on WoW in other alphabets the default font may not exist, so the card numbers could vanish | If `SetFont` fails, use WoW's own `GameFontNormal` font |
| 4 | Risk | `Honeycomb.lua:204`, `:208`, `:234` | The sleeping-bag spell check still runs on Retail, where spell numbers can be "secret" | Register that event on Forever only, or skip secret values like `readTaxi` does |
| 5 | Tidy-up | `UI/HelpPanel.lua:53-61` | Every time Help opens it makes 13 new text pieces and keeps the old ones (WoW never frees them) | Build the text once; lay it out again only if the size changes |
| 6 | Tidy-up | `UI/BlackjackPanel.lua:264-273` | Stand plays the card "snap" sound, though no card is dealt | Play the snap only for Hit, Double and Split, like the Mac |

**Clean (checked, nothing found):**
- **Blackjack vs the Mac:** hand values (Aces 11 or 1, face-down cards not counted); one
  fresh deck per hand dealt player, dealer, player, hole card; the dealer's Blackjack found at
  the deal by rank and ending the hand a second later, with Hit and Stand greyed out; a
  player Blackjack after 1.5 s; split Aces one card each, then 1.5 s; Double only on 9–11
  with two cards (split hands too, not split Aces); Split once, same rank; any 21 or bust
  moves on, and a split hand dealt to 21 is skipped; the dealer stands on all 17s and draws
  nothing when every hand busted or you have Blackjack; results in the Mac's order (both
  Blackjack is a push; a Blackjack counts only on an unsplit hand); the round's headline in
  the Mac's order; streak +1 only when something won and nothing lost; a split counts as one
  more hand played; win rate = hands won ÷ hands played; the result box shows the dealer's
  total and your best hand's total; a finished hand is cleared when you come back.
- **Draw Poker vs the Mac:** the hand scorer passes all 9,185 shared vector checks (all three
  types, Deuces Wild's wild cards and Five of a Kind); Deal takes the top five of a fresh
  deck and Draw replaces from the top; the streak, hands won and Royal Flush count; a type
  change while holding ends the streak (the Mac's `startNewGame`) and asks first; only the
  face-down cards deal when clicked, as on the Mac.
- **Hints:** Solitaire and Beecell now score moves exactly like `GameViewModel.swift` and
  `BeecellViewModel.swift` (1000/200 to the foundation, 300 waste to column, 500 + 150 per
  hidden card for a reveal, 700 to free a Beecell column, and so on), add 80% of the best
  next move, and skip moving the last card straight back. Same as the Mac.
- **Review 3 fixes:** #1 (Hint starts from the best move), #2 (No Stress leaves a paused game's
  time alone), #3 (the computer asks whether Honeycomb is on screen each frame), #6 (drags
  can't stick), #7 (`MainFrame` split into helpers, well under Lua's limit), #8 (each saved
  game loaded inside `pcall`, a bad one dropped), #9 (no `StaticPopupDialogs` write), #10 (tab
  templates checked first) and #14 (switching games closes Options and Statistics) are all in
  place.
- **Saving:** Draw Poker and Blackjack save only a hand in progress, and refuse a save with
  the wrong version, card numbers outside 1–52, a repeated card, not exactly 52 cards, or a
  Blackjack hand sitting finished. A hand saved during Blackjack's short wait picks the wait
  up again after `/reload`.
- **WoW life:** combat, flights, campfire, sleeping bag and death each follow their Options
  switch; dying opens the game a frame later, so WoW's own death handling can't close it
  again; a battle res mid-fight doesn't reopen it afterwards. Secret values (Retail) are
  skipped for taxi and death checks.
- **Zoom:** kept between 50% and what fits on screen; the window can't be dragged off screen;
  Manage Decks and Statistics follow the zoom; Reset Size works at once.
- **Spanish:** all 271 text keys the code uses have English and Spanish. The one English line
  in Spanish (the suit names in Pollination's explanation) is on purpose, like the app.
- **Globals and load order:** the only global writes are `HoneycombDB`, `SLASH_HONEYCOMB1/2`
  and `Honeycomb_OnAddonCompartmentClick`. Every new file is in the TOC, after the files it
  needs.

## 3. Details

### 1. Blackjack: clicking your cards after a hand skips the result (Bug)

`onCardClick` deals when the cards are face down **or** the hand is over
(`showBacks or game.state.phase == "result"`). For the second before the result box
appears, and while it's up, your face-up cards are clickable and deal a fresh hand. The
result box never shows (or vanishes), and the streak line with it. On the Mac only the
face-down cards have a click (`BlackjackView.swift:464`, `:554`). Clicking the result box
itself to deal again is the Mac's too, and stays.

**When it happens (hand test, no file needed):**
1. `/hcb` → Video Blackjack tab → **Deal**.
2. Click **Stand**, then straight away click one of your own cards.
3. Wrong: a new hand is dealt and no result box appears. Expected: nothing happens; the
   result box shows a second later.

Confirmed offline: after Stand, a card click moved the game from "result" to "playing",
added a hand played, and no result box showed.

**Fix:** in `onCardClick`, deal only when `showBacks` is true. Then update the comment that
says "as on the Mac".

### 2. A question box can swallow the keyboard in combat (Risk, needs an in-game check)

Every question ("Steal this card?", "Quit this match?", "Start a new game?", "Reset
Statistics?") covers its window with a frame that takes keyboard input, so Escape can mean
Cancel. Other keys are passed on to the game with `SetPropagateKeyboardInput(true)`. That call
is blocked in combat, so the code skips it then. Its comment says this is fine because "the
windows are closed then anyway". Since feature 17 that's only true while Auto-Close >
Entering Combat is on.

A new question box starts out passing **no** keys through. If the first key you press while
it's up comes during a fight, the code can't change that, so every key goes to the box
instead of WoW. You can't cast from your keys or move with WASD until you click OK or
Cancel with the mouse.

**When it might happen (in game):**
1. Settings tab → untick **Auto-Close > Entering Combat**.
2. Start a Honeycomb match → **Quit Match** (the question shows). Don't answer it.
3. Pull a monster and press your ability keys or WASD.
4. Wrong: nothing happens until you answer the question. Expected: your keys work.

I couldn't confirm this offline (the fake WoW doesn't model key passing), so it needs one
quick try in game.

**Fix:** in `Confirm.show`, when not in combat, call `o:SetPropagateKeyboardInput(true)` so
keys pass through from the start (only Escape turns it off, for that one key). Also cancel any
open question in `combatStarted` when the window is staying open.

### 3. Card fonts on WoW in other alphabets (Risk)

`CardFont.LIST` names exact font files: `Fonts\FRIZQT__.TTF` (the default), `MORPHEUS.TTF`
and `ARIALN.TTF`. English and Spanish WoW have all three. Russian, Korean and Chinese WoW
ship different font files, and some of these names may not exist there. If `SetFont` fails,
WoW leaves the text without a font: the card numbers would be blank, and WoW can report
"Font not set" errors. Once the addon is on CurseForge, players with those clients can
install it.

**Fix:** check what `SetFont` returns in `CardFont.register` and `CardFont.set` (the playing
cards' text corners go through `register` too). If it fails, use `GameFontNormal:GetFont()`, which is WoW's own
font for that language. Honeycomb Bold (packed in the addon) always works.

### 4. Sleeping-bag check on Retail (Risk, needs a Retail check)

The In Sleeping Bag choice is hidden on Retail, but `UNIT_SPELLCAST_SUCCEEDED` is still
registered there, and every spell you cast is compared with the bag's spell number
(`arg3 == UNROLL_BAG`). On Retail 12.x some event values are "secret", and comparing a secret
value is an error. The taxi and death checks already guard against this (`issecretvalue`);
this one doesn't. If the player's own spell numbers are ever secret, every cast would show a
Lua error.

**Fix:** register the event only when `not ns.CardView.RETAIL`. The check isn't used on
Retail anyway.

### 5. Help makes new text pieces every time it opens (Tidy-up)

`layout()` hides the old text and makes 13 new font strings each time Help opens. WoW never
frees font strings, so they pile up for the session. Confirmed offline: after three opens, the
Help text frame holds 39.

**Fix:** make the text pieces once, the first time Help opens, and only move them in
`layout()`.

(A related tiny one: `Banner.shownTexts` keeps every banner's text for the session. It's
only there for the tests, so it could be filled only while testing.)

### 6. Stand plays the card sound (Tidy-up)

Every Blackjack move goes through `move(fn)`, which plays "snap". On the Mac, Hit, Double and
Split play it because a card lands. Stand plays nothing.

**Fix:** pass a flag to `move` for Stand, or play the snap inside the moves that deal a card.

## 4. Needs an in-game check

- **#2:** the question box and your keys in combat, with Auto-Close > Entering Combat off.
- **#4 on Retail:** cast a few spells with the addon loaded and check for Lua errors.
- **Retail look:** creature backs (`PlayerModel:SetDisplayInfo` with Retail's model numbers,
  the bee), the "?" next to Retail's close button, and the minimap button on Retail's
  minimap. Forever is tested; Retail hasn't been yet.
- **With Auto-Close > Entering Combat off,** the computer keeps thinking 16 ms per frame
  during a fight if a Honeycomb match is on its turn. Worth a look at your frame rate in a
  fight. It's fine to leave as is, since the player chose to keep the game open.

## 5. Tests worth adding

- Blackjack: after Stand, a click on a face-up card doesn't deal (#1).
- Help: opening Help twice doesn't add more text pieces (#5).
- Blackjack: Stand plays no snap (#6).
- Card Font: a font whose `SetFont` fails falls back to WoW's font (#3); the fake WoW can make
  `SetFont` return false for one file name.
