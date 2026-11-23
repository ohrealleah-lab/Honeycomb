# Honeycomb for World of Warcraft

Honeycomb's card game as a WoW addon for **WoW: Forever** and **Retail**. The plan and the
product decisions are in [docs/wow-triple-triad-feasibility.md](../docs/wow-triple-triad-feasibility.md).

**Status: spike 1 (AI timing).** There's no playable game yet. The addon contains:

- `Honeycomb/Core/Board.lua`: the rules engine, a Lua port of `shared/Honeycomb/Models/HoneycombBoard.swift`.
- `Honeycomb/Core/AI.lua`: the computer opponent and hint, a port of `HoneycombAI.swift`.
- `Honeycomb/Spike/`: throwaway test code. `/hc aitest` times the AI in game, and a logger reports combat and flight events.

Mac is the source of truth. Both Lua files pass the shared vectors in
`shared/Honeycomb/TestVectors/`: 800 capture cases and 200 AI cases.

## Commands (run in this folder; needs `brew install luajit`)

```bash
make test      # shared test vectors + a fake-WoW smoke test of the spike
```

```bash
make bench     # rough offline AI timings
```

```bash
make install   # copy the addon into the Forever and Retail AddOns folders
```

LuaJIT uses the same Lua 5.1 language and `bit` library as WoW, but it runs faster than
WoW's Lua, so real timings only come from the game.

## In game

`/hc` lists the commands. `/hc aitest` runs the standard timing plan. Results print in
chat and are saved, after `/reload` or logout, to
`WTF/Account/<account>/SavedVariables/Honeycomb.lua` inside the flavor's folder
(e.g. `/Applications/World of Warcraft/_forever_/`).
