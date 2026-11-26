# Honeycomb WoW addon: code review 2

*Reviewed 2026-11-25, commits e06096fc to 8c0651ba (features 1–6 in `wow/roadmap.MD`). Review
only: no code was changed. Scope: `wow/`, `tools/Honeycomb_Localization.xlsx`,
`shared/Localization`. Later commits (features 7–10) are not included.*
*Baseline: `make test` in `wow/` passes at 8c0651ba (800 capture vectors, 200 AI vectors, all
seven smoke tests, about 1,700 checks). I ran it on a private copy of that commit.*

## 1. Summary

Today's work is solid. The felt colours and their names match the Mac exactly (I checked
them against `shared/Models/GameOptions.swift`, Custom's purple included). Bad or old saved
data can't break anything: an unknown felt, a broken custom colour or an unknown card back
all fall back to the defaults. The colour picker checks which version WoW has, not which
client it's on, so it should work on both Forever and Retail. Card backs reach every card,
including the drag ghost, the Nectar Exchange cards and Manage Decks cards made later.
Every new English line has Spanish, and the generated `esES.lua` is exactly what
`make spanish` makes from the shared xlsx.

**Fix first: the result box (feature 6).** Two small state problems, both confirmed in the
fake WoW:
1. If you close the result box with its **X**, it comes back the next time Manage Decks
   opens and closes, even from the toolbar.
2. When you come back from Manage Decks, the box doesn't redo its message or buttons. After
   **Start Over** it can still say "Your card bank is full" and hide **Steal a Card**, even
   though you could now steal. The box itself tells you to do exactly that.

**Watch next: room in `MainFrame.lua`.** The function that builds the window now uses 57 of
the 60 outside names Lua 5.1 allows one function to use. Features 7–11 add buttons to that
same window. If it goes over 60 the addon won't load, so the next feature should move some
of that building into smaller pieces first. `make test` will catch it if it happens (LuaJIT
has the same limit), so it won't reach players by surprise.

The rest are small risks to check in game (rules-bar clipping, faux-bold numbers) and
tidy-ups.

## 2. Findings

| # | Kind | Where | Problem | Fix |
|---|---|---|---|---|
| 1 | Bug | `UI/MainFrame.lua:1166`, `:411` | Result box closed with X comes back when Manage Decks opens or closes | X also clears `postGameWanted` |
| 2 | Bug | `UI/MainFrame.lua:1126`, `:394-403` | After Manage Decks (e.g. Start Over) the box's message and Steal button are out of date | Rebuild the box (run `showPostGame`) when Manage Decks closes |
| 3 | Risk | `UI/MainFrame.lua:992` | `create()` uses 57 of Lua 5.1's 60 upvalues; features 7–11 will hit the limit | Split more of `create()` into helpers before adding to it |
| 4 | Risk | `UI/MainFrame.lua:132-139` | Rules bar text is boxed to its exact measured width, so it may end in "..." at some UI scales | Only limit the width when the text is too long |
| 5 | Risk | `UI/CardView.lua:120-128` | Bold numbers are two copies 0.3 apart; pixel snapping can make some cards bold and others not | Offset by one real pixel, or wait for feature 10's bold font |
| 6 | Tidy-up | `UI/OptionsPanel.lua:54-59` | Using the colour picker after clicking another swatch changes Custom's colour but doesn't pick Custom | Set `pendingFelt = "custom"` in `changed()` |
| 7 | Tidy-up | `UI/MainFrame.lua:399` | Change Deck follows the finished match's No Stress Mode, not the current setting | Leah's call (see details) |
| 8 | Tidy-up | `UI/OptionsPanel.lua:259-263` | Closing Options can close another addon's colour picker | Hide the picker only if it still has our callbacks |
| 9 | Tidy-up | `tests/fakewow.lua:16` | The fake's "any method is a no-op" means WoW's real rules-bar measuring (`GetUnboundedStringWidth`) never runs in tests | List unknown methods the fake was asked for; model the few that matter |
| 10 | Tidy-up | `UI/CardView.lua:225` | `numberCopies` makes a new little table for every number on every redraw | Build the pairs once in `create` |
| 11 | Tidy-up | `UI/MainFrame.lua:1130`, `:1-3`; `UI/OptionsPanel.lua:3-5` | Box height typed as 190 next to `POST_GAME_H`; two header comments wrap oddly | Use the constant; rewrap |

**Clean (checked, nothing found):**
- **Both clients:** `ColorPickerFrame` (Retail's `SetupColorPickerAndShow`, else the older
  fields plus `ShowUIPanel`; the picker draws above the window, DIALOG over HIGH; Cancel and
  Escape put the colour back; the picker closes with Options, on OK, Cancel, Escape and
  combat). The window's dark fill is found by name or by key, so a missing piece is
  skipped. `SetEnabled` on check buttons (the template has a greyed tick). `SetWordWrap`.
  `GetUnboundedStringWidth`, with a fallback. Texture layers: felt, then vignette
  (BACKGROUND 1), then board bee (BORDER), then slots and cards in child frames.
- **Lua 5.1:** no LuaJIT-only syntax, no 64-bit numbers, no new globals except
  `SLASH_HONEYCOMB2`. TOC order is right: `Felt.lua` loads before `OptionsPanel.lua`, which
  reads `ns.Felt` when it loads.
- **Saved data:** `felt`, `customFelt`, `feltVignette` and `cardBack` all get defaults in
  `Profile.load`. `Felt.get`, `Felt.customColor` and `CardView.validBack` handle unknown
  keys, strings and short tables. The shared default tables are never changed in place.
- **Options:** pending felt, custom colour, back and vignette are reset from saved values
  on every open. Cancel throws them away. The vignette tick is kept while greyed. The
  layout fits in English and Spanish (longest felt name "Color de Fieltro Personalizado").
- **Result box:** waits for banners, stealing and Manage Decks. Combat with Manage Decks
  open hides and brings back both windows in the right order, with no flash of the box. No
  Stress hides Change Deck. The box grows by one row, and both heights leave room for three
  lines.
- **Card backs:** every card made before Options applies is updated by `setBack`. Cards
  made later use the current back. Options' thumbnails use the same texture coordinates as
  the cards.
- **Spanish:** all 13 new `enUS.lua` lines are covered: 10 generated from the xlsx
  (`change_deck` / "Cambiar Mazo" is in the sheet and in all three Swift files) and 3
  hand-written in `esES_wow.lua`. "SoliBee" is correctly listed as English on purpose.
- **Textures:** all new pictures are power-of-two sizes (512×512, 256×512, 64×32).

## 3. Details

### 1. The result box comes back after you close it (Bug)

The box's **X** only hides the frame (`MainFrame.lua:1166`). `postGameWanted` stays true, so
the next `UI.updatePostGame()` shows it again. Today's change calls `updatePostGame` every
time Manage Decks opens or closes (`:1126`). So closing the box, then using the toolbar's
Manage Decks, brings it back unasked. Before today, only a banner ending could do this.
Banners after a match are rare, so few people would have seen it.

**When it happens (hand test, no file needed):**
1. `/hcb`, Start Match, play to the end.
2. When the result box appears, click its **X**.
3. Click **Manage Decks** on the toolbar, then close it.
4. Wrong: the result box is back. Expected: it stays closed.

Confirmed offline: after `box:Hide()` then open and close Manage Decks, `box:IsShown()` is
true.

**Fix:** in the X's `OnClick`, set `postGameWanted = false` before hiding. (Leah: if you'd
rather the X only hide it "for now", say so and this becomes a non-issue.)

### 2. The result box doesn't refresh after Manage Decks (Bug)

`showPostGame` works out the message and which buttons to show once (`:372-403`). When
Manage Decks closes, `updatePostGame` only shows the box again; it doesn't rebuild it. Start
Over in Manage Decks changes what's true:
- With a full card bank, the box says "Your card bank is full. Start over in manage decks to
  steal again." and hides Steal a Card. After Start Over you *can* steal (`Session.canSteal`
  is true), but the button stays hidden and the old message stays.
- The same happens after you've taken all five of an opponent's cards ("You've obtained all
  of …'s cards"). Start Over makes them stealable again, but the box still hides Steal a Card.

**When it happens (hand test, no file needed):**
1. Win matches against one opponent with Rematch until you've stolen all five of their
   cards. Win once more: the box says you've obtained all their cards, with no Steal a Card.
2. Click **Change Deck**. In Manage Decks click **Start Over** and confirm. Close Manage
   Decks.
3. Wrong: the box still shows the old message and no Steal a Card. Expected: the box is
   rebuilt and Steal a Card shows.

Confirmed offline (full bank, then Start Over): Steal hidden, `canSteal` true, old lines
still shown.

**Fix:** when Manage Decks closes and the box is due, rebuild it. For example,
`DecksWindow.onShownChanged = function() if postGameWanted then showPostGame() else UI.updatePostGame() end end`.
`showPostGame` ends by calling `updatePostGame`, so the "wait while Manage Decks is open"
rule still holds.

### 3. `create()` is 3 upvalues from Lua's limit (Risk)

Lua 5.1 (WoW's Lua) lets one function use at most 60 local variables from outside itself
("upvalues"). I counted every outside name that `create()` and the small functions inside it
use (from LuaJIT's bytecode listing): **57**, including today's `createBackground`,
`createRulesBar` and the Change Deck wiring. Today's helpers already took some pressure off.
But features 7 (game picker), 10 and 11 (resize grip, Reset Size) are planned for the same
window. Going over stops all of `MainFrame.lua` from loading: no window at all. LuaJIT's limit
is also 60, so `make test` will fail first, which is the good news.

**When it happens:** when a future change adds about four more outside names to `create()`.

**Fix (before feature 7 touches `create()`):** move whole sections into helpers, as
today's work did for the background and rules bar. The obvious ones are
`createHands()`, `createToolbar()`, `createPostGame()` and `createStealStrip()`. Each takes
a block of upvalues out of `create()`. Another option is to keep widgets in one table
(`ui.postGame`, `ui.stealStrip` …), which counts as a single upvalue.

### 4. The rules bar may clip its own last letters (Risk)

`setRulesText` measures the text and then sets the text's box to exactly that width,
rounded up (`:136-138`). With word wrap off, WoW adds "..." as soon as the text is even a
little wider than its box. Font rendering and UI scale can make the drawn text a fraction
wider than the measurement, so at some UI scales a rule list that fits may end in "...".
Leah's in-game check passed at her UI scale; other scales and Spanish weren't covered.

**When it happens (hand test, no file needed):**
1. Esc → Options → Graphics (or Interface): turn **UI Scale** on and set it to an unusual
   value (e.g. 0.71), then `/hcb`.
2. Rules → pick two or three rules → Start Match.
3. Look at the rules bar: the last word should be whole, with no "...". Repeat with the game
   in Spanish if you can.

**Fix:** don't set the text's width when it fits. Leave it at 0 (natural width), size only
the box, and set a width only when the text is longer than the maximum
(`RULES_BAR_MAX_W - 2 * RULES_BAR_PAD`), which is the only case that needs "...".

### 5. Faux-bold numbers can look uneven (Risk)

Each number is drawn twice, 0.3 units left and right (`CardView.lua:127-128`). WoW places
text on whole screen pixels, so depending on UI scale and where a card sits, the two copies
may land on the same pixel (looks normal weight) or one pixel apart (looks bold). Cards in
different spots could then differ, and feature 11's zoom would change it again.

**When it happens:** visible only in game. Compare the hand cards with the board cards at
UI scale 1.0 and at 0.75.

**Fix:** offset by one real pixel (`0.5 / b:GetEffectiveScale()` each way, worked out when
drawn), or leave it as is: roadmap feature 10 replaces this with a packed bold font.

### 6. The colour picker doesn't select Custom (Tidy-up)

`changed()` (`OptionsPanel.lua:54-59`) updates `pendingCustom` but not `pendingFelt`.

**When it happens (hand test, no file needed):**
1. Options → click the **+** (Custom) swatch: the colour picker opens.
2. While it's open, click **Crimson**.
3. Drag the colour wheel. The Custom swatch changes colour, but Crimson stays picked, and OK
   saves Crimson.

**Fix:** set `pendingFelt = "custom"` in `changed()`. Moving the wheel clearly means "I want
Custom", like the Mac.

### 7. Change Deck and changing No Stress Mode after the match (Tidy-up, Leah's call)

The button follows the finished match's `m.noStress` (`:399`), and the box isn't rebuilt
after Options' OK. If you finish a normal match, then turn **on** No Stress Mode in Options,
Change Deck is still offered, but the next match (and Rematch) uses a random deck. The
reverse also happens: after a No Stress match, turning it off doesn't bring the button back.

**Question for Leah:** should "hidden in No Stress Mode" follow the setting as it is now? If
yes: use `Profile.settings().noStressMode` and rebuild the box after Options' OK (the same
rebuild as finding 2). If it should follow the match just played, no change is needed.

### 8. Closing Options can close another addon's colour picker (Tidy-up)

`OptionsPanel.pickerOpen` is set when our picker opens but never cleared when it closes by
itself. If you then open some other addon's colour picker while Honeycomb's Options is still
open, closing Options hides that picker. Its owner gets no Cancel, so it keeps the last
preview colour. Rare, but harmless to guard.

**Fix:** in `OnHide`, hide the picker only if it still has our callbacks
(`ColorPickerFrame.swatchFunc == changed` on Retail, `ColorPickerFrame.func == changed` on
the older picker), and keep `changed` where `OnHide` can see it.

### 9. Tests that can't see WoW's real measuring (Tidy-up)

`fakewow.lua:16` answers any capitalised method with a do-nothing function. So
`fs.GetUnboundedStringWidth` "exists" in the fake but returns nothing, and the rules-bar
tests always run the `GetStringWidth` fallback. The line WoW actually runs is never tested.
The same blind spot covers `SetWordWrap`, `SetTexCoord`, and the box growing a row
(`SetHeight`). Today's two hidden problems came from this pattern.

**Fix:** let the fake keep a list of every unknown method name it was asked for, and have
one test print it (or check it against a short allowlist). Then a new WoW call shows up in
review instead of passing silently. Also model `GetUnboundedStringWidth` (same 7-per-letter
rule) and `SetHeight`/`GetHeight`, so the box's two heights can be checked.

### 10. Small tables on every redraw (Tidy-up)

`numberCopies(b, dir)` returns a new two-item table each call (`CardView.lua:225`). It's
called for each of the 4 sides in `setCard` and `highlightStats`, for about 19 cards, on
every `UI.refresh`. That's a few hundred throwaway tables per move: harmless today, but
avoidable garbage in a game that cares about stutter.

**Fix:** store `b.numPairs[dir] = { b.nums[dir], b.boldNums[dir] }` once in `create` and
loop over that.

### 11. Small tidy-ups (Tidy-up)

- `MainFrame.lua:1130` sets the box to `190` by hand while `POST_GAME_H = 190` exists
  (`:63`). Use the constant.
- The header comments at `MainFrame.lua:1-3` ("…chosen in Options), the" then a new line)
  and `OptionsPanel.lua:3-5` (one line runs past 100 characters) wrap oddly after edits.

## 4. Things only the game can answer

Today's in-game checks were on Leah's setup. These are worth one pass on the client that
wasn't used, plus a second UI scale:
1. **Retail colour picker:** Options → Custom → move the wheel, then press the picker's
   Cancel (colour goes back), then Escape (same), then OK. Then open the picker and click
   Options' Cancel: the picker should close and Custom should be unchanged.
2. **Retail Transparent:** the marble inner panel and its thin line go away, the border and
   title bar stay, and the words above the board get an outline.
3. **Card back switch mid-session:** switch to SoliBee and back with cards face down on
   screen (opponent's hand). The backs should keep their card shape, not look squashed
   (checks that `SetTexture` keeps the texture coordinates on both clients).
4. **Rules bar and bold numbers at a second UI scale** (findings 4 and 5).
