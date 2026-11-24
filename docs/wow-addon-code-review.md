# Honeycomb WoW addon: code review

*Reviewed 2026-11-23, commits d07d4d83 to a3cc8f49. Review only: no code was changed.*
*Baseline: `make test` in `wow/` passes (800 capture vectors, 200 AI vectors, all six smoke tests).*

> **Status (2026-11-23): all 14 findings fixed**, with tests in `wow/tests/smoke_review.lua`.
> Finding 7 was first settled by matching the Mac, which also made the end of every Capped
> Brood match pause ~3 s for a reveal. Leah reversed that on 2026-11-24: the reveal happens
> mid-match only, the end doesn't pause, and the side that didn't place last starts a Swarm
> to the Death restart (WoW only; the Mac still pauses). In-game check 3 below is out of
> date: the flip was rebuilt (no Scale animation) after this review.

## 1. Summary

The addon is in good shape. The rules engine and the computer opponent match the Mac exactly (the shared test vectors prove it), and the match flow, roulette, opponent decks, stealing, steal protection, Rematch, Undo, Hint, stats and No Stress Mode all follow the Mac closely. The code is clean Lua 5.1, it makes no accidental globals, and the frame-by-frame AI is built safely.

The real problems cluster around **Nectar Exchange** (the Swap rule). After any Nectar Exchange, one of the opponent's hand cards turns invisible and stays invisible for the rest of the session. When the opponent moves first, it plans that first move from its hand *before* the trade. Quitting during the trade leaves two cards floating on screen. Each fix is small. I confirmed all three in the fake WoW.

The other findings are smaller: two Mac banners WoW never shows, the after-match box covering banners, a possible stray card play if combat starts mid-drag, and a handful of things only the real game can answer (listed in section 4).

## 2. Findings

| # | Severity | Where | Problem | Fix |
|---|---|---|---|---|
| 1 | bug | `UI/MainFrame.lua:680` | After Nectar Exchange, one opponent hand slot stays invisible for the whole session | Reset opponent card alpha in `UI.refresh`, like the player's |
| 2 | bug (parity) | `UI/MainFrame.lua:731`, `:595` | Opponent moving first under Nectar Exchange plans its move from the hand before the trade | Start the opponent's search after `applySwap` |
| 3 | bug | `UI/MainFrame.lua:686`, `:704`, `:746` | Quit or New Match during the trade leaves both gliding cards stuck on screen | Hide the flyers and reset alphas in `startMatch` and `quitMatch` |
| 4 | parity gap | `UI/MainFrame.lua:70`, `wow/PLAN.md` notes | "Same difficulty 5 times in a row" and "first launch ever" banners never show; the Mac does show them | Add both, after a quick Mac check |
| 5 | parity gap | `UI/MainFrame.lua:411` | After-match box shows at 1.5 s even if a banner is still up; with Manually Dismiss Banners a banner gets stuck under it | Wait for the banner queue to empty, as the Mac does |
| 6 | risk | `UI/MainFrame.lua:1094` | Combat or Escape during a drag may place the dragged card | On hide, cancel the drag without playing |
| 7 | parity gap | `Game/Match.lua:509` | Capped Brood + Swarm to the Death: a different side starts the restart than on Mac | Leah's call; the Mac looks like the one that's wrong |
| 8 | risk | `Game/AIRunner.lua:61` | If the AI ever errors, the opponent never moves and the match hangs | Fall back to a simple move |
| 9 | risk | `Data/Cards.lua`, `Game/Profile.lua:29` | Saved data stores card ids only; re-running `make cards` after release would quietly change everyone's cards | Save a pool version and check it on load |
| 10 | parity gap | `Game/Profile.lua:116`, `:123` | Deck-name limit counts bytes, so accented Spanish names hit 20 early | Count characters |
| 11 | nit | `UI/MainFrame.lua:725` | First hint after a Nectar Exchange isn't searched ahead | Clear `busy` before `onPlayerTurnStart` |
| 12 | nit | `UI/MainFrame.lua:1078` | Quit confirm still works after the match has ended; accepting throws away the result box and the steal | Check the match is still being played in `OnAccept` |
| 13 | nit | `Honeycomb.lua:47` | Manage Decks / Stats hidden by combat don't come back after it | Remember and reopen them |
| 14 | nit | `UI/Banner.lua:29` | Banners keep counting down while the window is hidden, so they're missed | Optional: pause or replay on show |

Clean (checked, nothing found): Lua 5.1 syntax and the `bit`-free bitmasks; globals (only `HoneycombDB`, `SLASH_HONEYCOMB1`, `Honeycomb_OnAddonCompartmentClick`, three named frames and four `HONEYCOMB_*` popups); the AI coroutines (no yields across `pcall`, metamethods or C calls, and only one runner thinks at a time); per-frame work (`OnUpdate` only runs while something is moving or thinking); stale timers (every delayed step checks it's still the same match); roulette odds, rule exclusions and rerolls; opponent decks, Favor New Cards and Killer Bee's Pollination cover; stealing and steal protection; Rematch's frozen deck and alternating starter; stats fields and win rate; Undo snapshots; hint inputs; No Stress Mode locking; Honey Mode gating; loading-banner choice.

## 3. Details

### 1. An opponent hand card turns invisible after Nectar Exchange (bug)

`playSwap` hides both real cards while the copies glide (`MainFrame.lua:679-680`: `playerCards[pi]:SetAlpha(0)`, `opponentCards[oi]:SetAlpha(0)`). The player's card comes back because `UI.refresh` sets every player card's alpha each time (`:193`). Nothing ever sets an opponent card's alpha back, so that slot stays at 0 **for every later match too**, until `/reload`. Whatever opponent card sits in that slot is invisible: no back, no face, even under Clear Skies.

**Repro:** Rules → Play Nectar Exchange → Start Match → wait for the trade to land. One opponent card spot is empty, while the opponent's count still says 5. Confirmed offline: after a full trade, `opponentCards[2]:GetAlpha()` is 0.

**Fix:** in `UI.refresh`, add `oc:SetAlpha(1)` next to the player-card line, or reset both alphas in the landing step (`:685`).

### 2. With Nectar Exchange, the opponent's first move is planned before the trade (bug, parity)

`startMatch` calls `startOpponentTurn(firstMoveDelay)` straight away (`:731`), and `startOpponentTurn` takes its snapshot with `m:aiRequest()` at once (`:595`). When there's a pending trade, that snapshot still holds the card the opponent is about to give away, not the one it will receive. About 4.4 s later the move lands on the traded hand by index, so if the AI chose the traded slot it plays your old card, which it never evaluated. Its view of your hand (which cards it may see) is also from before the trade. The Mac starts the AI only after the trade finishes (`HoneycombViewModel.swift:769` waits `swapAnimationCompleteDelay`, then `startFirstMove` → `aiPlayTurn`).

There's a side effect too: the single AI timer usually fires a frame or two before the swap's chain of four timers ends, so the swap's last step sets `busy = false` (`:695`) in the middle of the opponent's placement animation. `awaitingFinish` still blocks your moves, so this is harmless today, but fragile.

**Repro:** Play Nectar Exchange, Start Match until the opponent moves first. Confirmed offline: the request's opponent deck still contains `pendingSwap.opponentCard` and not `pendingSwap.playerCard`.

**Fix:** when `m.pendingSwap` exists and the opponent starts, call `startOpponentTurn` from the swap's landing step (after `m:applySwap()`, `:688`). Give it the time that's left (`T.swapLand + T.swapHold`) as its minimum delay, and clear `busy` before calling it.

### 3. Quit / New Match during the trade leaves two cards floating (bug)

`fly()` shows two `flyers`, and only the later step at `:685-687` hides them. That step checks `match() == m`, so after Quit (`:756`, `UI.match = nil`) or a new match it never runs. Both cards stay drawn over the board. A Start Match also leaves the alpha-0 slots from finding 1.

**Repro:** Play Nectar Exchange → Start Match → as the two cards glide (about 2.5 s in), click Quit Match → Quit. Confirmed offline: 2 flyer cards still shown afterwards.

**Fix:** in `startMatch` and `UI.quitMatch`, hide both flyers, clear their `OnUpdate`, and set all hand-card alphas to 1.

### 4. Two Mac banners are missing (parity gap)

`PLAN.md` says the Mac queues the "first launch ever" and "same opponent 5 times" banners and then the start banner clears them, so WoW leaves them out. The current Mac code does the opposite: `finishMatchSetup` clears the queue first (`HoneycombViewModel.swift:743`), then queues the start banner, then the first-launch banner (`:748`, when `gamesPlayed == 0`), then `checkSameDifficultyStreak()` (`:751`, the 5th match in a rematch chain at the same difficulty). So on the Mac they show right after the start banner. WoW keeps `streak.sameDifficulty` / `lastDifficulty` (`MainFrame.lua:70`) but never uses them.

**Repro (Mac):** Honeycomb → Options → View Stats → Reset Stats → Start Match. After the "first move" banner, a "Welcome to the colony!" banner should follow. WoW shows only the first one.

**Fix:** if the Mac shows them, queue both in `startMatch` after the start banner. The same-difficulty count goes up only on rematches and resets on a new match (Swift `checkSameDifficultyStreak`). Correct the PLAN.md note either way.

### 5. The after-match box covers banners (parity gap)

`finishMatch` always opens the result box 1.5 s later (`:411`). The box sits above the banner (frame level +45 vs +40) and is bigger, so any banner still showing is hidden behind it: a last-move combo, a 10/100/1000-wins milestone, a rematch-streak line. With **Manually Dismiss Banners** on, the hidden banner never times out and can't be clicked, so the rest of the queue waits behind it until the next match. The Mac holds the box back while any banner is up (`HoneycombView.swift:481`).

**Repro:** Options → Manually Dismiss Banners on. Win a match whose last move triggers a combo (or your 10th win). The banner is hidden under the result box and can't be dismissed.

**Fix:** have `Banner` report when its queue empties. Show the box at 1.5 s only if nothing is showing, or else as soon as the queue drains.

### 6. Combat or Escape during a drag may play the card (risk, needs an in-game check)

`frame:SetScript("OnHide", ...)` calls `onDragStop()` (`:1094-1096`), which looks for the cell under the cursor with `IsMouseOver()` and plays the card there. If WoW reports `IsMouseOver` by position even for a hidden frame, a combat start (or Escape) while you're holding a card over the board places it without you letting go.

**Repro:** see in-game check 6.

**Fix:** on hide, end the drag without playing: `dragging = nil; ghost:Hide()`.

### 7. Capped Brood + Swarm to the Death: who starts the restart (parity gap, Leah's call)

On the Mac, when the board fills with Capped Brood cards still face down, the turn is handed over *before* the delayed reveal settles the draw. In `finishPlacement` (`:1909`) `checkWinCondition` starts the 3-second reveal, then the completion flips `isPlayerTurn` (`:1752-1753`, `:2132-2133`) because the state is still `.playing`. Then `triggerSuddenDeath` toggles it again (`:2548`). So with Capped Brood **the side that placed last starts the restart**. Without Capped Brood, the other side starts. WoW always gives the restart to the side that didn't place last (`Match.lua:509`).

**Repro (Mac vs WoW):** Play Capped Brood + Swarm to the Death and draw a match. Note who placed the last card and who opens the restart.

**Fix:** WoW's behavior looks like the intended rule and the Mac like an accident of timing. Recommend fixing the Mac (set `isPlayerTurn` only in a settled-or-next step), not copying it. Your decision.

### 8. An AI error hangs the match (risk)

`AIRunner` cancels the job and re-raises the error (`AIRunner.lua:61-64`), so `onDone` never runs. The opponent's turn never ends, and the only way out is Quit (which counts as a loss). Nothing in the vectors suggests this can happen, but a stuck game is the worst way to fail.

**Fix:** on error, report it once and still call `onDone` with `AI.greedyMove(...)` (or the first legal move).

### 9. Saved cards are tied to the generated pool (risk)

`HoneycombDB` stores card ids (`unlocked`, `decks`, `favorites`), and `Data/Cards.lua` is generated from the app's generator with a fixed seed. If `make cards` is ever re-run after release (new seed, or a generator change on the Mac side), every player keeps the same ids but gets different stats, with no warning. `db.version` exists (`Profile.lua:29`) but nothing checks the pool.

**Fix:** write the pool's seed into `Data/Cards.lua` and into `HoneycombDB` on load. If they ever differ, decide then (migrate or Start Over). Also note in `wow/README.md` that `make cards` must not run after release.

### 10. Deck names: bytes vs letters (parity gap)

`Profile.deckError` and `canSaveDeck` use `#name` (`Profile.lua:116`, `:123`), which counts bytes. The Mac counts letters (`HoneycombDecksView.swift:545`, `:570`). Accented letters (á, ñ) take 2 bytes, so "Mazo Pequeñín Ágil" (18 letters, 21 bytes) is refused on WoW but accepted on the Mac.

**Fix:** count UTF-8 letters: `select(2, name:gsub("[^\128-\191]", ""))`.

### 11. First hint after a Nectar Exchange isn't searched ahead (nit)

When you move first under Nectar Exchange, `onPlayerTurnStart` runs on its own timer (`:725`). At that moment the swap chain hasn't cleared `busy` yet, so `UI.hintsAvailable()` is false and no hint search starts. The first Hint press then starts the search and waits. The Mac warms the hint in `startFirstMove` (`:801`).

**Fix:** call `onPlayerTurnStart` from the swap's last step (after `busy = false`, `:695`) instead of its own timer. This pairs naturally with fix 2.

### 12. Quit after the match already ended (nit)

`HONEYCOMB_QUIT_MATCH`'s `OnAccept` calls `UI.quitMatch()` with no state check. If the opponent's last move ends the match while the confirm is open, clicking Quit clears the board and hides the result box, so you lose Steal a Card and the Rematch box. The result is still recorded correctly. The Mac has the same gap.

**Fix:** in `OnAccept`, quit only if the match is still `playing` or `suddenDeath`.

### 13. Manage Decks and Stats don't return after combat (nit)

`combatStarted` hides them (`Honeycomb.lua:52-54`), but only the main window is remembered for reopening. **Fix:** remember which were shown and reopen them in `combatEnded`.

### 14. Banners run down while the window is hidden (nit)

Banner timers keep going while the window is closed (Escape) or hidden by combat, so banners are missed. The Mac replays the current banner when the board reappears (`replayCurrentBanner`, `HoneycombViewModel.swift:319`). Optional.

## 4. Needs an in-game check

No test file is needed. Do each on **Forever** and on **Retail** after `make install` and `/reload`. Type `/console scriptErrors 1` once so Lua errors pop up.

1. **Title and buttons:** Type `/honeycomb`. The title bar says "Honeycomb", the buttons along the bottom have their text, and the six Options checkboxes have ticks you can toggle. *(Checks `BasicFrameTemplateWithInset.TitleText`, `UIPanelButtonTemplate`, `UICheckButtonTemplate`.)*
2. **Addon menu on Forever:** Click WoW's addon button by the minimap. Honeycomb is listed with its icon, and clicking it opens the window. *(`AddonCompartmentFunc` may not exist on Forever.)*
3. **Flip and pop:** Start a match. Each of your cards squashes sideways, turns over and opens back to full size. A capturing card grows and shrinks back to exactly its normal size. Do 3 matches and look for any card left too thin or too big. *(Scale animations built with `SetScale`.)*
4. **Text pictures:** With WoW set to Spanish, open Manage Decks and click Favorites. A small red heart shows before the word, and banners with ★ show a little star, not a box. In English, look for boxes in banners that use "…" or "—". *(`|T|t` codes and font glyphs.)*
5. **Popups:** Click Quit Match during a match. The confirm appears above the Honeycomb window, and Cancel and Quit both work. Do the same with Start Over and Reset Stats. Afterwards, enter combat and check that no "Interface action blocked" message appears. *(StaticPopup on Retail 12.x and Forever, and taint.)*
6. **Drag into combat:** Stand next to a training dummy or an easy mob. Start a match, press and hold on one of your cards, drag it over an empty board cell, and while still holding, let a mob hit you (or press Escape). When combat ends and the window comes back, the card should still be in your hand, not on the board. *(Finding 6.)*
7. **Flight on Forever:** Take a flight path on Forever. The window opens as you take off. *(`UNIT_FLAGS` + `UnitOnTaxi` were only tried on Retail.)*
8. **Search box typing:** In Manage Decks, click the top box on the search card and type 7. Matching cards come first. Press Enter, then W: your character walks (the box let go of the keyboard). *(Plain `EditBox` focus.)*
9. **Memory after Killer Bee:** Play one match against Killer Bee. On Retail type `/dump C_AddOns.GetAddOnMemoryUsage("Honeycomb")` after `/run UpdateAddOnMemoryUsage()`, before and after the opponent's first move. Note the numbers; anything under ~50 MB that drops back later is fine. *(The AI's lookup table grows during a search.)*
10. **Saved data reload:** Steal a card, save a deck named "Ñandú", set it active, then `/reload`. The card, the deck name and the active deck are all still there. *(SavedVariables round-trip with accented text.)*

## 5. Tests worth adding

What the fake WoW can't catch: anything visual (alpha, frame levels, what covers what), real templates and animation APIs, fonts and glyphs, taint, `IsMouseOver` on hidden frames, real timer drift, memory, and SavedVariables reloads. The smoke tests mostly check game logic and button text, so visual-state bugs like findings 1 and 3 slip through.

1. **After a Nectar Exchange match, every hand widget's alpha is 1** and the flyers are hidden (catches finding 1).
2. **Opponent starts under Nectar Exchange:** wrap `AIRunner.start` and check the request's opponent deck contains the card it received, not the one it gave (finding 2).
3. **Quit and New Match at each point of the trade** (lift, mid-flight, landing): no flyers shown and all alphas 1 (finding 3).
4. **Hide during a drag:** start a drag, set a cell's mouse-over, hide the frame, and check no card was played (finding 6). Also make the fake `IsMouseOver` return false for hidden frames, so tests don't depend on it.
5. **Result box vs banners:** with Manually Dismiss Banners on, finish a match with a banner up and check the box waits (finding 5).
6. **Banner sequence at match start:** with stats reset, the welcome banner follows the start banner. On the 5th same-difficulty rematch, the rivalry banner shows (finding 4, once decided).
7. **Timer drift in the fake:** add an option to delay each `C_Timer.After` by one extra frame, and rerun the swap and Capped Brood tests. Chains of timers vs single timers is where races hide.
8. **Accented deck names:** "Pequeñín" counts as 8 letters (finding 10).
9. **AI error path:** make `Match.computeAIMove` throw once and check the match still finishes (finding 8, once fixed).
