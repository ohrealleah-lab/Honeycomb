# Honeycomb for World of Warcraft

Honeycomb's card game as a WoW addon for **WoW: Forever** and **Retail**. Decisions and
research: [docs/wow-triple-triad-feasibility.md](../docs/wow-triple-triad-feasibility.md).
Stages: [PLAN.md](PLAN.md). Mac is the source of truth for rules and behavior.

**Status: stages 2-5.** You can play full matches against all four opponents with all
13 rules (roulette, or picked/banned on the Rules screen), by clicking or dragging cards,
with the deal, capture flips and sounds; steal a card after a win, rematch, and build
decks from your Card Bank in Manage Decks. No hints, undo, stats or options yet.

## Layout

| Path | What it is |
|---|---|
| `Honeycomb/Core/Board.lua` | Rules engine, a port of `shared/Honeycomb/Models/HoneycombBoard.swift` |
| `Honeycomb/Core/AI.lua` | Computer opponent and hint, a port of `HoneycombAI.swift` (WoW depths: Hard 4, Ultra Hard 5) |
| `Honeycomb/Data/Cards.lua` | The fixed 552-card pool, **generated** by `make cards` (don't edit) |
| `Honeycomb/Game/` | Card lookups, saved data (`HoneycombDB`), rules and roulette, one match's flow, rematch/steal state, the frame-by-frame AI runner |
| `Honeycomb/UI/` | Card drawing, the main window, Rules screen, Manage Decks, banners |
| `Honeycomb/Media/` | Card pictures, **generated** by `make textures` (the SoliBee back comes from the Mac app) |
| `tests/` | Shared-vector tests, a fake WoW for smoke tests, the AI benchmark |
| `tools/` | Card-pool exporter, picture generator, sound converter |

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
make bench     # rough offline AI timings
```

LuaJIT uses the same Lua 5.1 language and `bit` library as WoW, but it runs faster than
WoW's Lua, so real timings only come from the game.

## In game

`/honeycomb`, or the Honeycomb entry in WoW's addon menu, opens and closes the window.
Escape closes it, and you can drag it by its title bar. Saved data lives in
`WTF/Account/<account>/SavedVariables/Honeycomb.lua` inside each flavor's folder.
