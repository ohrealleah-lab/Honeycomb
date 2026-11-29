# Honeycomb Card Suite for World of Warcraft

Honeycomb's card games as one WoW addon for **WoW: Forever** and **Retail**: the
**Honeycomb** card battle game, **Solitaire** (Klondike) and **Beecell** (FreeCell, 1 deck),
switched with tabs. Decisions and research:
[docs/wow-triple-triad-feasibility.md](../docs/wow-triple-triad-feasibility.md). First-release
stages: [PLAN.md](PLAN.md); everything after: [roadmap.MD](roadmap.MD). Mac is the source of
truth for rules and behavior.

**Status: 0.8.0 beta, getting ready for the first public upload.** All three games, every
roadmap feature up to 14 and all code-review fixes are built and tested in game on Forever
(Retail testing comes later). CurseForge text: [CURSEFORGE.md](CURSEFORGE.md).
Version 1.0 adds Video Poker, called **Draw Poker** like the apps (free play only; built
2026-11-28, tested in game by Leah on Forever), and Blackjack, called **Video Blackjack**
like the apps (free play only; built 2026-11-28, not tested in game yet).

## Layout

| Path | What it is |
|---|---|
| `Honeycomb/Core/Board.lua` | Rules engine, a port of `shared/Honeycomb/Models/HoneycombBoard.swift` |
| `Honeycomb/Core/AI.lua` | Computer opponent and hint, a port of `HoneycombAI.swift` (WoW depths: Hard 4, Ultra Hard 5) |
| `Honeycomb/Data/Cards.lua` | The fixed 552-card pool, **generated** by `make cards` (don't edit; never regenerate after release: saved card ids belong to this pool) |
| `Honeycomb/Locale/` | English, Spanish (**generated** by `make spanish`), WoW-only Spanish lines, symbol fix-ups |
| `Honeycomb/Data/Banners.lua` | The app's banner catalog, **generated** by `make banners` (don't edit) |
| `Honeycomb/Game/` | Card lookups, saved data (`HoneycombDB`), rules and roulette, one match's flow, rematch/steal state, the frame-by-frame AI runner |
| `Honeycomb/UI/` | Card drawing, the main window, Rules screen, Manage Decks, banners |
| `Honeycomb/Media/` | Card pictures, **generated** by `make textures` (the SoliBee back comes from the Mac app) |
| `tests/` | Shared-vector tests, a fake WoW for smoke tests, the AI benchmark |
| `tools/` | Card-pool and banner exporters, picture generator, sound converter |

Both rules files pass the shared vectors in `shared/Honeycomb/TestVectors/`: 800 capture
cases and 200 AI cases.

## Commands (run in this folder; needs `brew install luajit`)

```bash
make test      # shared vectors + the whole addon in a fake WoW, playing hundreds of matches
```

```bash
make install   # copy the addon into the Forever and Retail AddOns folders
```

```bash
make package   # run the tests, then zip the addon into dist/ for a manual upload
```

```bash
make bench     # rough offline AI timings
```

LuaJIT uses the same Lua 5.1 language and `bit` library as WoW, but it runs faster than
WoW's Lua, so real timings only come from the game.

## In game

`/honeycomb` or `/hcb`, or the Honeycomb entry in WoW's addon menu, opens and closes the window.
Escape closes it, and you can drag it by its title bar. Saved data lives in
`WTF/Account/<account>/SavedVariables/Honeycomb.lua` inside each flavor's folder.
