# Honeycomb WoW addon: code review 3

*Reviewed 2026-11-26, commits 130f1a67 to 4d552552 (`git diff 130f1a67..4d552552 -- wow/`):
feature 7 (games groundwork, 7051fb25), the code review 2 fixes (7d7f9de2), feature 8
Solitaire (95071e52) and feature 9 Beecell (4d552552). Review only: no code was changed.*
*Baseline: `make test` in `wow/` passes at 4d552552: 800 capture vectors and 200 AI vectors
with 0 mismatches, and all ten smoke tests (game, rules, decks, helpers, WoW life, Spanish,
review, Solitaire 152 checks, Beecell 44 checks). It took about 1 m 45 s. The "Honeycomb AI
error: … test error" line in the review test is that test causing an error on purpose.*

## 1. Summary

The two new games follow the Mac closely. I checked Solitaire's scoring, Vegas, undo cost,
the timed-win bonus, autocomplete and restart line by line against `GameViewModel.swift`.
I checked Beecell's supermove limit, scoring, "Victory is guaranteed!", the stuck check and
double-click order against `BeecellViewModel.swift`. They match. Saving can't wipe your
other data, every new line has Spanish, and the new card pictures are all the right sizes.

**Fix first (small bugs, all confirmed in the fake WoW):**
1. **Hint skips the best move.** After you've used Hint once, the next press shows the
   second-best move, then the third, and so on. The Mac starts from the best move again.
   This happens in both Solitaire and Beecell.
2. **No Stress Mode reaches games you aren't playing.** Turning it on in Options while
   Honeycomb is on screen sets your paused Solitaire or Beecell clock back to 0:00, and that
   game's win won't count for best time.
3. **The computer doesn't always pause.** If the window opens on Solitaire or Beecell, a
   Honeycomb match brought back after `/reload` keeps playing the computer's turn out of
   sight.
4. In Solitaire, the hint's gold ring on the target card vanishes within a second while
   the clock runs.
5. Review 2's #7 is only half done. Change Deck now follows the No Stress setting, but the
   result box isn't redrawn after Options' OK, so the button stays until something else
   redraws the box.

**Check first in game: dragging cards (#6).** Every screen refresh briefly hides and
re-shows the card you're dragging. Honeycomb's own drag never does this. If WoW ends a drag
when the card hides, the card would stay stuck on your cursor in Solitaire and Beecell.
Closing the window would clear it. There's a simple safety net either way.

**Watch: `MainFrame.lua` is at Lua's limit.** The window-building function now uses all 60
of the 60 outside names Lua allows (review 2 counted 57; the roadmap says this was handled,
but it went up). One more and the addon won't load. `make test` would catch it first.

The rest are risks to guard against and small differences from the Mac.

## 2. Findings

| # | Kind | Where | Problem | Fix |
|---|---|---|---|---|
| 1 | Bug | `UI/SolitairePanel.lua:406`, `UI/BeecellPanel.lua:284` | Hint never starts again from the best move, so later presses show worse moves | Start at the first hint unless one is still on screen (the Mac's `HintCycling`) |
| 2 | Bug | `UI/MainFrame.lua:1361`, `UI/SolitairePanel.lua:683`, `UI/BeecellPanel.lua:480` | A No Stress change resets and taints the paused games' clocks | Only the game on screen reacts (the Mac's rule) |
| 3 | Bug | `UI/MainFrame.lua:1295-1307`, `UI/Games.lua:28` | Window opening on another tab leaves the computer unpaused | Work out "Honeycomb on screen" from `content:IsVisible()` |
| 4 | Bug | `UI/SolitairePanel.lua:419`, `:128` | Solitaire hint ring on the target card disappears on the next clock tick | Show `hint.card2` inside `SP.refresh`, like Beecell |
| 5 | Bug | `UI/MainFrame.lua:403`, `:1351` | Result box not redrawn after Options' OK (review 2 #7 half done) | Redraw the box in `UI.applySettings` when it's due |
| 6 | Risk | `UI/SolitairePanel.lua:71`, `:345`; `UI/BeecellPanel.lua:52`, `:220`; `UI/PlayingCard.lua:113` | Refresh hides and re-shows the dragged card; if WoW drops the drag, the card is stuck on the cursor | Hide only cards not drawn; finish the drop when the mouse button is up |
| 7 | Risk | `UI/MainFrame.lua:1057` | `create()` uses 60 of Lua 5.1's 60 upvalues | Move more building into helpers before feature 11 |
| 8 | Risk | `UI/Games.lua:30`, `UI/MainFrame.lua:823`; `Game/Klondike.lua:600`, `Game/Beecell.lua:434` | A save that loads but then errors breaks the window, and is saved again at logout | `pcall` each load, drop the bad save; check card ids 1–52 and the numbers |
| 9 | Risk | `UI/SolitairePanel.lua:669` | Writes the global `StaticPopupDialogs` (can taint Blizzard's popups on Retail) | Delete the line |
| 10 | Risk | `UI/Games.lua:61-71` | If a tab template is missing and WoW only warns, the tab is created blank | Check the template exists before using it |
| 11 | Tidy-up | `Game/Klondike.lua:279` | "No moves left" can show one click earlier than on the Mac | Leah's call (see details) |
| 12 | Tidy-up | `Game/Klondike.lua:579`, `Game/Beecell.lua:415` | Hint order is simpler than the Mac's | Port the Mac's scoring, or accept |
| 13 | Tidy-up | `UI/SolitairePanel.lua:263`, `:437`, `:555` | Three small Solitaire differences from the Mac | See details |
| 14 | Tidy-up | `UI/Games.lua:97`, `UI/OptionsPanel.lua:255` | Options and Statistics stay open across a tab switch; OK then skips Solitaire's changes | Close them in `Games.select` |
| 15 | Tidy-up | `UI/MainFrame.lua:344-350` | Honeycomb's "no move for a minute" nudge fires as soon as you come back from another tab | Restart the minute when Honeycomb comes back on screen |
| 16 | Tidy-up | `Game/Klondike.lua:641`, `Game/Beecell.lua:468` | After `/reload` the clock stays still until your next move | Keep the saved `timerOn` |
| 17 | Tidy-up | `tests/smoke_solitaire.lua:284`, `:183-189`, `:266-274` | Tests that pass for the wrong reason, and gaps | See details |

**Clean (checked, nothing found):**
- **Solitaire vs the Mac:** dealing (7 columns, 24 in the stock), Draw One / Draw Three,
  recycling (separate click, whole waste reversed), move rules (Kings only to empty columns,
  any Ace to any empty foundation, runs checked whole), standard scoring (+10 up, +5 waste
  to column, −15 back down, +5 for turning a card), Vegas (−$52 buy-in every deal, ±$5,
  2 recycles in Draw Three and none in Draw One, the bankroll put back on Undo and on
  restarting an unwon deal, a fresh buy-in when restarting a won deal, $0 when Vegas is
  switched on or off), undo cost (the undone move's points again, never a reward), the
  timed-win bonus (−2 per 10 s floored at 0, then 700,000 ÷ seconds, nothing for an
  untimed game), win streaks and `movedThisDeal`, autocomplete (stock and waste empty, all
  face up), the stuck rules (at once when the deck can't cycle, never in Vegas while a pass
  is left), default options (Draw Three, Vegas off) and high scores kept per scoring mode.
- **Beecell vs the Mac (1 deck):** dealing into 8 columns of 7 and 6; supermove
  `(empty cells + 1) × 2^(empty columns)`, one column fewer when moving to an empty one;
  +10 up, −15 off a foundation to anywhere, never below 0; no undo cost; "Victory is
  guaranteed!" only when safe moves alone finish the game (opposite colours within 2
  ranks, same as `isSafeFoundationMove`); autocomplete keeps one undo step; stuck uses the
  same "progressive move" rules (sub-runs tried, a whole column onto an empty one doesn't
  count); double-click tries foundation, then an empty free cell, then a column.
- **Saving:** nothing writes over `HoneycombDB` as a whole. Saving only touches
  `HoneycombDB.resume`, each game's save is wrapped in `pcall`, and a game whose panel
  wasn't built this session keeps its old save. Wrong versions, other card pools, unknown
  card ids, duplicate cards and wrong counts are refused. The Honeycomb board saves card ids
  (not card tables) and uses `false`, not `nil`, so no slots are lost. `chaos` and
  `bombTimers` use number keys, which WoW saves.
- **Pausing:** both new timers tick only while their panel is on screen (another tab, the
  closed window and combat all stop them). Honeycomb's drag, banner and computer pause when
  its panel hides (apart from #3). Undo and Swarm to the Death take a fresh resume snapshot.
- **Lua 5.1:** no LuaJIT-only syntax and no 64-bit numbers. The only new global write is #9.
  `SolitairePanel` (38) and `BeecellPanel` (32) are well under the upvalue limit. Per-move
  work (stuck and autocomplete checks) is small: no "script ran too long" risk.
- **Cards:** a card can't be duplicated or lost. Every move removes from one pile and adds to
  another in the game data, and the screen draws one widget per card id from that data.
- **Review 2 fixes:** #1 (X keeps the box closed), #2 (rebuilt after Manage Decks),
  #4 (rules bar only limited when too long), #6 (wheel picks Custom) and #8 (only our
  picker is closed) are done and tested. #7: see finding 5.
- **Spanish:** all 38 new `enUS.lua` lines are covered (37 from the xlsx, "Solitario" in
  `esES_wow.lua`). Every `L.` name the new files use exists in both. I regenerated
  `esES.lua` with `make spanish` on a copy and it's identical.
- **Pictures:** all 55 new textures (and every other one in `Media/`) are power-of-two sizes (corners 64×32, J/Q/K 128×256).
- **Frame layers:** the cards are at most about 23 levels above the stage, the end-of-game
  boxes about 46, Options 50 and Statistics 60, so each draws over the one before.

## 3. Details

### 1. Hint skips the best move (Bug, both games)

`SP.hintIndex` and `BP.hintIndex` only ever count up (`(index % #list) + 1`). They're never
reset when the hint fades or when you move. The Mac's `HintCycling.findHint` steps through
the list only while a hint is still on screen. Otherwise it builds a fresh list and starts at
the best move.

**When it happens (hand test, no file needed):**
1. `/hcb` → Solitaire tab → New Game. Press **Hint** and note the card it rings.
2. Wait 3 seconds for the ring to fade. Don't move anything.
3. Press **Hint** again. Wrong: a different card is ringed. Expected: the same (best) one.
4. Repeat in Beecell.

Confirmed offline: with 4 hints available, the second fresh press uses list position 2.

**Fix:** at the start of `SP.hint`/`BP.hint`, if no hint is on screen (`hint == nil`, before
`clearHint()`), set `hintIndex = 0`. Also reset it in `afterChange()`.

### 2. No Stress Mode reaches the paused games (Bug)

Options' OK calls `UI.applySettings`, which runs every game's `applySettings`
(`MainFrame.lua:1361`). Solitaire and Beecell then call `game:noStressChanged()` even when
they're paused on another tab. A paused game still has `timerOn = true` (only its
`OnUpdate` stops), so turning No Stress **on** sets its seconds to 0 and marks it untimed.
The Mac sends this change only to the game on screen. Its comment explains why: so a
backgrounded game's clock isn't wiped (`testBackgroundGameTimerDoesNotResumeFromAnotherGamesOptionsSync`).

**When it happens (hand test, no file needed):**
1. Solitaire tab → make a few moves → wait until the clock shows about 0:30.
2. Click the Honeycomb tab → Options → tick **No Stress Mode** → OK.
3. Options → untick it → OK. Click the Solitaire tab.
4. Wrong: the clock is back at 0:00, and winning won't record a time or the time bonus.
   Expected: still about 0:30.

Confirmed offline: seconds 5 → 0 and `untimed` false → true.

**Fix:** in `SP.applySettings`/`BP.applySettings`, call `noStressChanged()` only when
`ns.Games.currentKey()` is that game. Still update `lastNoStress` either way, so the game
on screen sees only real changes.

### 3. The computer isn't paused when the window opens on another game (Bug)

`AIRunner.hidden` changes only in Honeycomb's panel `OnHide`/`OnShow`. When the window is
first built it's hidden (`frame:Hide()`, `MainFrame.lua:1069`). So `content:Hide()` in
`Games.buildPanels` fires no `OnHide`, and the flag stays `false`. If the last game was
Solitaire or Beecell, Honeycomb's panel never shows, so the flag stays wrong. A Honeycomb
match brought back from a save (`UI.resumeMatch` runs during that build) then plays the
computer's turn while you're looking at another game.

**When it happens (hand test, no file needed):**
1. Start a Honeycomb match. On the computer's turn, quickly click the Solitaire tab.
2. `/reload`, then `/hcb` (it opens on Solitaire).
3. Wait 5 seconds, then click the Honeycomb tab.
4. Wrong: the computer has already placed its card. Expected: it starts thinking now.

Confirmed offline: window opened on Solitaire, Honeycomb panel not visible,
`AIRunner.hidden == false`.

**Fix:** set `AIRunner.hidden = not content:IsVisible()` at the end of `Games.select`, or
better, have the runner ask a function (`AIRunner.onScreen = function() return
content:IsVisible() end`) instead of a flag that has to be kept in step.

### 4. Solitaire's hint ring on the target card vanishes (Bug)

`SP.hint` shows the ring on the target card (`hint.card2`) once, after `SP.refresh`
(`:419`). The clock refreshes the screen every second, and each refresh hides every ring and
re-shows only `hint.card`. Beecell does this correctly, inside its refresh.

**When it happens (hand test, no file needed):**
1. Solitaire → make one move (the clock starts) → press **Hint** on a move onto another
   card.
2. Wrong: the gold ring on the card it should go onto disappears within a second. Expected:
   both rings stay 2 seconds.

Confirmed offline: target ring shown, then gone one tick later.

**Fix:** in `SP.refresh`, next to line 128, add
`if hint and hint.card2 and cards[hint.card2.id] then cards[hint.card2.id].hintRing:Show() end`
and remove line 419.

### 5. Review 2 #7 is half done (Bug)

Change Deck now follows `Profile.settings().noStressMode` (`:403`). But review 2 also asked
to redraw the box after Options' OK, and `UI.applySettings` doesn't. The box is only redrawn
when a match ends or Manage Decks closes.

**When it happens (hand test, no file needed):**
1. Finish a Honeycomb match with No Stress Mode off. The result box shows **Change Deck**.
2. Options → tick **No Stress Mode** → OK.
3. Wrong: Change Deck is still there (and the next match uses a random deck anyway).
   Expected: it goes away. Turning No Stress off should bring it back the same way.

**Fix:** in `UI.applySettings`, after the settings are applied, call `showPostGame()` when
`postGameWanted` is true and the match is over. That's the same call `onDecksShownChanged`
uses.

### 6. Dragging could leave a card stuck on the cursor (Risk, check first in game)

`SP.refresh` and `BP.refresh` start with `for _, w in pairs(cards) do w:Hide() end`.
`PlayingCard.setCard` then `Show()`s each card again. That includes the card being dragged,
right inside `onDragStart` and on every clock tick. Honeycomb's own hand drag (tested in game)
only changes the card's alpha and never hides it. In WoW, a frame that hides usually loses
its mouse. If that ends the drag, `OnDragStop` never fires. The ghost would then follow the
cursor forever, the real cards stay invisible (alpha 0), and every card click is ignored
(`if dragging then return end`) until the window is closed. The fake WoW can't show this:
the tests call `onDragStart`/`onDragStop` directly.

**Hand test (no file needed), on both Forever and Retail:**
1. Solitaire → make a move so the clock is running.
2. Drag a card, hold it for 3 seconds (several clock ticks), drop it on a valid pile.
3. Expected: it lands and the ghost goes away. Also try dropping it on empty felt (it should
   go back). Repeat in Beecell with a run of 3 cards.

**Fix (worth doing even if the test passes):**
- In the refresh, hide only the cards that weren't drawn this time (draw first, then hide
  the rest), so a drawn card is never hidden and re-shown.
- In `moveGhost` (the ghost's `OnUpdate`), end the drag yourself when the button is up:
  `if not IsMouseButtonDown("LeftButton") then onDragStop() return end`. Then a missed
  `OnDragStop` can never leave a card stuck.

### 7. `create()` is at the 60-upvalue limit (Risk)

I counted with LuaJIT's own function info: `create()` (`MainFrame.lua:1057`) uses **60**
outside names. It was 57 at review 2, and the review 2 fixes took it to 60. The roadmap's
note "#3 was handled by moving window building into helpers" isn't true any more. Lua 5.1
(and LuaJIT) refuse 61. Feature 11 (resize grip, Reset Size) is planned for this window, and
one more name would stop `MainFrame.lua` from loading: no window at all. `make test` would
fail first, so it can't reach players by surprise, but it will block the next feature.

**Fix:** before feature 11, move whole blocks out of `create()` as review 2 suggested
(`createHands()`, `createToolbar()`, `createPostGame()`, `createStealStrip()`), or keep
widgets in one table. It would help to add the upvalue count as a `make test` check, with a
warning at 55.

### 8. A bad save can break the window for good (Risk)

`Games.buildPanels` calls each game's `load` without `pcall` (`Games.lua:30`).
`Resume.loadHoneycomb` is protected, but `UI.resumeMatch` (`:823`), which runs right after it,
isn't. If either errors, `createGames` stops before the tabs are made and before
`Games.select`, so the window opens empty. Worse, `UI.match` was already set, and at logout
`saveAll` saves that same match again. So the error comes back every session.

How a save could be "valid but bad": `K.load`/`B.load` check card shape and count, but not
that ids are 1–52 (`cards[c.id]` would be `nil` and `SetCard` errors), nor that `score`,
`moves`, `seconds`, `recycles` and `wasteShown` are numbers. A future version that changes
Honeycomb's rules or match fields without bumping `Resume.VERSION` would do the same. Today's
own saves are fine; this is about old, edited or future saves.

**Fix:** in `buildPanels`, `local ok = pcall(g.load, saved[g.key])`, and if it fails, set
`HoneycombDB.resume[g.key] = nil` and report the error once. In `validState`, also require
`c.id` to be a whole number from 1 to 52 and the state's counters to be numbers.

### 9. A global write that can cause taint on Retail (Risk)

`SolitairePanel.lua:669` runs `StaticPopupDialogs = StaticPopupDialogs or {}`. In WoW the
table already exists, so this only writes the global back to itself. But writing a
Blizzard global from addon code marks it as addon-touched ("taint"). Blizzard's own popups
read `StaticPopupDialogs`, and some of them run protected actions. Tainting it is a known
cause of "action blocked by an addon" errors on Retail. (Adding entries, as every other
popup here does, is fine.) The fake WoW already creates `StaticPopupDialogs`, so the line
isn't needed for the tests either.

**Fix:** delete line 669.

### 10. Tabs could be blank if a template is missing (Risk, check in game)

`makeTab` tries `PanelTabButtonTemplate`, then `CharacterFrameTabButtonTemplate`, inside
`pcall`. That only helps if WoW *errors* on an unknown template. If the client just logs a
warning and makes a plain button, the first try "succeeds" with no text and no size, and the
tab is invisible. I'm not sure which way each client behaves. Forever may have both
templates.

**Fix:** check first, e.g.
`if not C_XMLUtil or not C_XMLUtil.GetTemplateInfo or C_XMLUtil.GetTemplateInfo(t) then`
… try it. Also check on Forever that hovering a tab doesn't show the Character window's
key-binding tooltip (the classic character tab template has its own `OnEnter`).

### 11. "No moves left" one click early (Tidy-up, Leah's call)

The Mac's `recycleStock()` doesn't run the stuck check. In standard scoring it notices on the
next draw or move after you recycle past the point it first saw. WoW's `recycle()` checks at
once (`Klondike.lua:279`), so Game Over shows right as you recycle, one click before the
Mac. Both follow the written rule ("only after the player recycles past where it was first
detected").

**Question for Leah:** match the Mac exactly (remove `self:checkStuck()` from `recycle()`),
or keep it, since it's arguably clearer? The existing test passes either way (see #17).

### 12. Hint order is simpler than the Mac's (Tidy-up)

Both games offer the same set of moves as the Mac, but in a different order. The Mac gives
each move points (safe foundation move 1000, other foundation 200, uncovering a hidden card
500 + 150 per hidden card, …), looks one move ahead, and never suggests undoing your last
move. WoW sorts foundation moves first and keeps the rest in board order. So the first hint
can differ from the Mac's, and can suggest moving a card straight back.

**Fix:** port `evaluateImmediateMoves`/`collectHints` (both games), or accept the simpler
order. At least add the "not straight back" filter: remember the last move's from/to and
drop the hint that reverses it.

### 13. Three small Solitaire differences from the Mac (Tidy-up)

- **Points popup** (`:263`): a move to a foundation that also turns a card over shows "+15"
  on the moved card. The Mac shows "+10" (the move's own points win the one popup). The
  score is the same.
- **Undo during autocomplete** (`:437`): each autocomplete step saves its own undo, so Undo
  stops autocomplete and takes back one card. The Mac saves one undo for the whole run (like
  WoW's Beecell does), so Undo takes back all of it.
- **Autocomplete box title** (`:555`): WoW's says "Autocomplete Game". The Mac's Klondike box
  says "Victory is guaranteed!" (`victoryGuaranteed`, already translated), like Beecell's.

### 14. Options and Statistics stay open across a tab switch (Tidy-up)

Options and both Statistics boxes sit on the shared stage, and `Games.select` doesn't close
them. So you can have Solitaire's Statistics on top of Beecell. Also, Options' OK commits
the options of the game on screen *at OK time* (`OptionsPanel.lua:255`). If you change Draw
One on Solitaire, switch to Beecell and press OK, the draw change is silently dropped.

**Fix:** in `Games.select`, hide `OptionsPanel`'s panel and every game's `statsBox` (or have
the boxes belong to each game's panel).

### 15. Honeycomb's idle nudge greets you on return (Tidy-up)

The "no move for a minute" banner is timed with `later(m, 60, …)`, which keeps counting while
Honeycomb is on another tab or the window is closed. The banner waits (paused) and shows the
moment you come back, even though you just arrived. `UI.onCombat` already restarts the
minute after combat. Do the same in Honeycomb's panel `OnShow` (call `onPlayerTurnStart`, or
just bump `idleToken` and start a fresh minute, when it's your turn).

### 16. The clock stays still after `/reload` (Tidy-up)

`K.load` and `B.load` set `timerOn = false`. An unfinished deal comes back with its time, but
the clock doesn't move until your next move. On a tab switch, by contrast, it carries on
straight away. **Fix:** keep `t.state.timerOn` (unless No Stress Mode is on now).

### 17. Tests (Tidy-up)

Passing for the wrong reason:
- `smoke_solitaire.lua:284` `check(true, "hint runs")` checks nothing. Check that a hint ring
  is shown, and add a test that a second fresh press gives the same hint (#1).
- `:183-189`, "stuck after recycling past it": stuck is already true right after the first
  `recycle()`, so the test can't tell WoW's timing from the Mac's (#11). Check
  `not s3.stuck` after the recycle and `s3.stuck` after the draw, or the other way round,
  whichever Leah picks.
- The drag tests (`:266-274`, Beecell `:136-139`) call `onDragStart`/`onDragStop` directly, so
  they can't catch #6. A test that calls `onDragStart` and then checks the dragged card was
  never hidden would.

Gaps worth a test:
- Saves only round-trip in memory. Add a small "SavedVariables" round trip (write the
  table out as Lua text, load it back) for all three games, plus a broken save present at
  window build (#8).
- No Stress changed on another tab leaves Solitaire's seconds alone (#2).
- Window opened on Solitaire: `AIRunner.hidden` is true (#3).
- Vegas: Undo puts the bankroll back, restarting an unwon deal rolls it back, and a loaded
  deal's bankroll is right. All are correct today but untested.

## 4. Things only the game can answer

Nothing new has been tested in game yet (features 7–10 are "not tested in game yet"). Worth one
pass on each client:
1. **Dragging (#6):** hold a dragged card through a few clock ticks, then drop it. Do this in
   both games, on both clients.
2. **Tabs:** on Forever and Retail the three tabs show under the window with their names,
   the chosen one looks selected, and hovering shows nothing odd (#10).
3. **Spanish layout:** "¡La victoria está garantizada!" fits Beecell's box title; "Autocompletar
   Partida" and "Reiniciar Partida" fit their 130-wide box buttons; "Deshacer" fits the 64-wide
   Undo button.
4. **Retail taint (#9):** with the addon loaded, open a few Blizzard popups (start deleting an
   item and cancel, change a key binding). No "action blocked" message.
5. **The recycle picture:** `Interface\Buttons\UI-RefreshButton` shows on the empty stock on
   both clients.
