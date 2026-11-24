# Honeycomb for WoW: build plan

The first release is the **full Honeycomb game**; everything else comes later. Decisions,
research and the AI spike are in [docs/wow-triple-triad-feasibility.md](../docs/wow-triple-triad-feasibility.md).
Mac is the source of truth for rules and behavior.

## Decisions so far (Leah)

- Forever + Retail, solo against the computer, no stakes.
- One fixed card pool (generated once from the app's generator with a fixed seed).
- AI depths on WoW: Hard 4, Ultra Hard 5, hint 5, with 16 ms of thinking per frame.
- Hides and pauses in combat; pops up when a flight starts.
- SoliBee card back only.
- Opened with `/honeycomb` and WoW's addon menu (no minimap button).
- WoW window frame with Honeycomb's green felt and cards inside.
- Cards are played by click or drag, like Mac.
- The timing test (`/hc aitest`) is removed once the real game works; the offline tests stay.

## Stages

| # | Stage | What you can do at the end |
|---|---|---|
| 1 | AI spike | ✅ Done: AI timed in game, depths and frame budget chosen |
| 2 | **Walking skeleton** (built, waiting on Leah's test) | Open the window, play a whole match against Honey Bee (Medium) by click or drag, see who won, start a new match |
| 3 | Feel (built, waiting on Leah's test) | Deal, placement and capture-flip animations, capture flashes, sounds |
| 4 | Match setup and all rules (built, waiting on Leah's test) | All 4 difficulties, the rule roulette with all 13 rules (incl. Swap, Order, Chaos, Open, Capped Brood, Sudden Death), the rules bar and explanations |
| 5 | Card Bank and decks (built, waiting on Leah's test) | Unlocks, Take a Card / Steal after a win, deck builder with rarity caps, saved decks, favorites |
| 6 | Helpers and screens (built, waiting on Leah's test) | Hint, Undo, banners (from the banner catalog), statistics screen, options |
| 7 | WoW life and polish (built, waiting on Leah's test) | Hide/pause in combat, pop up on flights, English + Spanish text from the xlsx pipeline, packaging for CurseForge |

Each stage ends with offline tests passing, `make install`, and numbered test steps for Leah.

## Notes

- The "first match ever" and "same opponent 5 times in a row" banners show right after
  the start banner, as on the Mac. (An earlier note here said the Mac never shows them;
  that was wrong, caught by the code review.)
- Capped Brood's reveal happens mid-match only. The end of a match doesn't pause for it,
  and a Swarm to the Death restart is started by the side that didn't place last (Leah's
  decision 2026-11-24). The Mac always pauses ~3 s at the end with Capped Brood and gives
  the restart to the last placer; that looks accidental there (WoW-only fix for now).
- Combat: every Honeycomb window hides and the computer stops thinking; the game comes
  back when combat ends if it was open (or was asked for during combat).
- Flights: the window opens when a flight starts (after combat if you're fighting).
- Spanish follows WoW's own language setting (esES/esMX), Leah's decision 2026-11-23.
  Text comes from the app's Spanish via `make spanish`; WoW-only lines are hand-written
  in `Locale/esES_wow.lua` for review. As in the app, the suit-specific Pollination/Smoked
  Out explanation stays English.
- WoW's fonts lack ★ and ♥, so `Locale/Glyphs.lua` swaps them for tiny inline pictures.
- `make package` builds `dist/Honeycomb-<version>.zip` for a manual upload; nothing is
  uploaded automatically.
- WoW's computer opponent thinks during the 2.5 s pause instead of after it (same move,
  shorter wait). The hint is searched as soon as your turn begins, like the app's prewarm.
