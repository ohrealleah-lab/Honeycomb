# Honeycomb for WoW — CLAUDE.md

## What this is

A World of Warcraft addon of the **Honeycomb Card Suite**: **Honeycomb, the card battle game**,
**Solitaire (Klondike)** and **Beecell (Freecell, 1 deck only)**, in one window switched with
tabs (`UI/Games.lua`; `roadmap.MD` 7–9). Solitaire and Beecell follow the Mac's
`shared/ViewModels/GameViewModel.swift` and `shared/Beecell/` the same way Honeycomb does. **Video Poker and
Blackjack are planned for 1.0** (Leah, 2026-11-27; `roadmap.MD` 15). **Video Poker** is built
(2026-11-28) as `Game/VideoPoker.lua` + `UI/VideoPokerPanel.lua`, called **Draw Poker** on
screen like the apps; it is **free play only** (like iOS: no credits, bets, payouts, Rebuy or
money stats; no bet/credit/payout/jackpot wording), Single Play only, no pay table. **Every game has a "?" Help guide**
(`UI/HelpPanel.lua`, `roadmap.MD` 18 and 20). Its scoring must pass `shared/VideoPoker/TestVectors/` (`tests/smoke_videopoker.lua`).
**Blackjack** is built (2026-11-28) as `Game/Blackjack.lua` + `UI/BlackjackPanel.lua`,
called **Video Blackjack** on its tab like the apps; also **free play only** (no credits,
bets, chips, payouts, Rebuy or money stats), the Mac's rules exactly (`mac/CLAUDE.md` →
"Game behaviour"), iOS's eight stats rows, no settings of its own. There are no shared
Blackjack vectors; `tests/smoke_blackjack.lua` checks the rules hand by hand.
**Spider and Beekeeper are out of scope for WoW** (Leah, 2026-11-25): don't plan or build them.
It runs on **WoW: Forever** (Interface 16001) and **Retail** (12.x) from one
`Honeycomb_Mainline.toc`. Solo play, no real stakes (Solitaire's Vegas scoring is points only).
Written in Lua 5.1 and lives in the monorepo's `wow/` folder next to `mac/`, `windows/`,
`ios/`, `android/` and the Swift `shared/` code.

It is a **port of Mac Honeycomb**, not a separate fork:
- **Mac is the source of truth** for rules, AI, banners, stats and behaviour
  (`shared/Honeycomb/` + `mac/src/Honeycomb/`; for the planned games, Klondike in `mac/src/`
  and `shared/Beecell/` + `mac/src/Beecell/`). When WoW differs, align it to the Mac,
  unless it's one of the WoW exceptions below.
- `Core/Board.lua` and `Core/AI.lua` are ports of `HoneycombBoard.swift` and
  `HoneycombAI.swift`. Both must pass the shared vectors in `shared/Honeycomb/TestVectors/`
  (800 capture cases, 200 AI cases).
- Card pool, banners and Spanish text are **generated from the app's own data**, so they
  stay in step with the Mac.
- The settled Honeycomb product rules in `mac/CLAUDE.md` → "Product rules" apply (for example,
  Quit Match or a new match mid-game counts as a loss and ends the streak).

## WoW-only exceptions (Leah's decisions — don't copy the Mac on these)

- **One fixed card pool** (`Data/Cards.lua`, 552 cards, made once with a fixed seed). No card
  generator in the addon; "Start Over" keeps the same cards. **Never regenerate it after
  release:** saved card ids belong to this pool.
- **Shallower AI:** Hard looks 4 moves ahead, Ultra Hard 5, hint 5 (app: 5 / 6). The computer
  thinks 16 ms per frame (`AI.FRAME_BUDGET_MS`) so WoW doesn't freeze. The shared vectors still
  run at the app's depths (`AI.APP_*`). Don't re-raise "should Ultra Hard match PC".
- The computer thinks during the 2.5 s pause instead of after it (same move, shorter wait).
- **Capped Brood:** the reveal happens mid-match only. The end of a match doesn't pause for it,
  and a Swarm to the Death restart goes to the side that didn't place last (Leah, 2026-11-24).
- **Combat:** every Honeycomb window hides and the computer stops thinking; the game comes back
  after combat if it was open. **Flights:** the window pops up when a flight starts.
- **Opening:** `/honeycomb` (or `/hcb`), WoW's addon menu, and a minimap button (on by default
  since 2026-12-12, Leah; current players get it turned on once, and can hide it in Settings).
- **Look:** a WoW window frame with Honeycomb's felt (Felt Green or the Background chosen in
  Options) and cards inside. Two card backs: **Rainbow Bee** (the default for everyone) and
  SoliBee. Their names are WoW-only, with hand-written Spanish.
- **No opacity slider** (unlike the Mac's Table Opacity). A whole-window fade was tried and
  made the game too hard to see (Leah, 2026-11-25). Transparent felt (Options > Background) is
  the way to see the world: it removes only the felt, and hides the vignette.
- **Beecell is 1 deck only** on WoW (the Mac also has 2 decks). Solitaire keeps Vegas scoring;
  its bankroll "each launch" means each login or `/reload`.
- **Longer card trails:** a 36-copy trail, a copy every 0.03 s, on Solitaire's and Beecell's
  bouncing cards (Leah: 9 copies 2026-11-30, then twice as long and twice as smooth
  2026-12-01). (The 288 confetti pieces are not an exception: every app has them.)
- **Slower confetti fade:** an even 1.5 s fade, about 2.4 s in all (Leah, 2026-12-01). WoW
  first; it may go to the other apps if Leah likes it.
- **`/hcb party`** (Leah, 2026-12-01): a **hidden easter egg**, kept on purpose and left out
  of Help. It plays the Solitaire or Beecell win show (bouncing cards and confetti) without
  a win. Don't remove it or list it.
- **Spanish** follows WoW's own language setting (esES/esMX). WoW-only lines are hand-written
  in `Locale/esES_wow.lua` for review and are **not** added to the shared xlsx.

## Testing

- **Forever is Leah's focus** (2026-11-27). She tests in game on Forever first. **Retail is
  tested too** for everything up to 1.0.0 (Leah, 2026-11-29). Mark new work "tested in game by
  Leah on Forever" until Retail is checked.

## WoW limits to remember

- Lua 5.1: no 64-bit integers (that's why there's no card generator). Use the `bit` library.
- Addons can only use pictures and sounds packed inside the addon. No player-chosen images.
- WoW's fonts lack ★ and ♥: `Locale/Glyphs.lua` swaps them for tiny inline pictures.
- Don't use WoW's Scale animations for uneven scaling (like a card flip): they smear text.
- Long work on one frame risks "script ran too long" errors and stutter; spread it over frames.
- Saved data: `HoneycombDB`, in `WTF/Account/<account>/SavedVariables/Honeycomb.lua` inside
  each flavor's folder.

## Generated files (don't hand-edit)

| File | Made by |
|---|---|
| `Honeycomb/Data/Cards.lua` | `make cards` (and never again after release) |
| `Honeycomb/Data/Banners.lua` | `make banners` |
| `Honeycomb/Locale/esES.lua` | `make spanish` |
| `Honeycomb/Media/` pictures and `Media/Fonts/` (bold Nunito + licence) | `make textures` (needs Pillow and fontTools; free fonts in `tools/fonts/`) |

## Commands (run in `wow/`; needs `brew install luajit`)

```bash
make test      # shared vectors + the whole addon in a fake WoW, playing hundreds of matches
make install   # copy the addon into the Forever and Retail AddOns folders
make package   # run the tests, then zip the addon into dist/ for a manual upload
make bench     # rough offline AI timings
```

LuaJIT runs faster than WoW's Lua, so real timings only come from the game. Nothing is
uploaded automatically; `make package` only builds the zip.

## Where things are

| File | What it holds |
|---|---|
| `README.md` | Overview, folder layout, commands |
| `PLAN.md` | First-release stages and decisions |
| `roadmap.MD` | What comes after the first release |
| `TESTING.md` | Leah's hand-test steps |
| `../docs/wow-triple-triad-feasibility.md` | Original research and decisions |
| `../docs/wow-addon-code-review.md` | Code review and its fixes |
| `~/Downloads/wow_bejeweled-11.0.2-tbc/` | Bejeweled addon, the reference for WoW addon patterns |

Don't use the name "Triple Triad" in anything players see (a Square Enix name).

**Art rights:** all of Honeycomb's artwork (card backs, backgrounds, face-card art, the bees)
was drawn by Leah's friends, and Leah has permission to use all of it (Leah, 2026-11-26).
Don't re-raise who drew it. The Moogle back ships publicly although Moogles are a Square
Enix character: Leah's decision, risk accepted (2026-11-26, `roadmap.MD` 13). Don't re-raise it.
