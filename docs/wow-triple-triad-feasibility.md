# Honeycomb as a WoW addon: feasibility report

*Investigated 2026-11-23. Report only: no addon code was written, and nothing here has been tested in game yet.*

**Scope checked:** the Honeycomb card game (Honeycomb's Triple Triad), solo play against the computer, no stakes, on **WoW: Forever** and **Retail**, reusing Honeycomb's code and art where possible.

---

## 1. Verdict

| Client | Verdict |
|---|---|
| **Forever** | **Feasible with caveats** |
| **Retail** | **Feasible with caveats** (same caveats as Forever) |

Both clients run the same modern ("Mainline") addon system. Your Bejeweled addon already proves one addon file can load on both: one `_Mainline.toc` lists Retail's interface numbers next to Forever's `16001`. Bejeweled already does most of what a card game needs on Forever: windows built from frames, custom `.tga` pictures, a custom `.ttf` font, `.mp3` sounds, mouse clicks, an animation loop and saved data. Blizzard's 2026 addon lockdown ("secret values", the combat-log ban) covers combat and unit data. A card game never touches that data.

**The main caveat is the computer opponent's speed.** Hard and Ultra Hard look 5–6 moves ahead. That takes up to about 1.5 seconds in compiled Swift. WoW runs addon code in a slower language (Lua 5.1), on the same thread that draws the game. Run as-is, it could freeze the screen for many seconds, or Blizzard could stop it with a "script ran too long" error. The usual fix is to split the search into small slices across many frames. Even then, Ultra Hard could "think" for a long time. **Decided 2026-11-23:** on WoW, Ultra Hard will look fewer moves ahead (it's already slow on PC). The first spike will set the exact depth.

The other caveats are smaller, known pieces of work:

- The Honeycomb cards are drawn with Apple's built-in symbols, which can't be shipped in an addon. New suit and star pictures are needed. They're small.
- **Decided 2026-11-23:** WoW ships one fixed card pool, so the app's 64-bit card generator doesn't need porting.
- A few card-back pictures and one font may not be ours to share.

## 2. Feature table

Effort: **S** = small, **M** = medium, **L** = large. "Proven" means Bejeweled already does it on Forever.

| Area | Forever | Retail | Effort | Risk | Source |
|---|---|---|---|---|---|
| **1. Rules engine** (captures, Same/Plus/combos, Fallen Ace, Reverse, Ascension/Descension, Capped Brood) | Yes | Yes | M | Low | `shared/Honeycomb/Models/HoneycombBoard.swift` (387 lines) uses plain loops and lists that map directly to Lua. One trap: Swift copies boards automatically; Lua needs explicit copies. Verified offline with the existing capture test vectors (`shared/Honeycomb/TestVectors/honeycomb_capture_vectors.json`). |
| **1b. Match flow** (rule roulette, deck composition, Swap, Order/Chaos, Sudden Death, Take a Card/Steal, hints, undo, banners) | Yes | Yes | L | Medium | `HoneycombViewModel.swift` is 2,767 lines. Much of it sequences animations and banners, so it gets rewritten for WoW rather than ported line by line. |
| **2. Board UI** (3×3 board, hand, click to select, click to place) | Yes, proven | Yes, likely | L | Low | Bejeweled builds its board from frames and textures (37 `CreateTexture` calls) and runs on Forever. Retail hasn't been tested since the Forever change. |
| **2b. Card art** | Partly | Partly | S–M | Low | Card faces are drawn in code (numbers, suit symbol, stars). The suit and star symbols are Apple SF Symbols (`HoneycombCardView.swift:331`), which can't ship outside Apple platforms. Replace them with ~6 small `.tga` pictures. Textures must be `.tga` or `.blp` at power-of-two sizes. PNG support is unconfirmed, so don't rely on it. |
| **3. Input** | Click: yes, proven. Drag: yes | Same | Click S, drag M | Low | Bejeweled handles clicks and reads the cursor (`GetCursorPosition`) on Forever. Drag = card follows the cursor in an update loop; there's no built-in drag-and-drop for game pieces. No protected (combat-locked) frames are needed, so no taint risk. |
| **4. Animation** (deal, flip, capture flash) | Yes | Yes | M | Low–Med | Bejeweled's update loop (`OnUpdate`) works on Forever. Flip = shrink width to 0, swap the face, grow back. `C_Timer.After` handles delays (Warcraft Wiki). Bejeweled's own board animation needed a fix on Forever (removed `MouseIsOver`), so test early. |
| **5. Computer opponent** | Easy/Medium: yes. Hard/Ultra Hard: **at risk** | Same | M to port, M–L to make smooth | **Medium** (was High; Ultra Hard will look fewer moves ahead on WoW) | `HoneycombAI.swift` (576 lines). Swift timings recorded in its comments: Ultra Hard opening ~1.5 s at 5 moves ahead, hint up to ~10 s at 6. Lua 5.1 without a compiler is many times slower (estimate; must be measured). Players report a ~100 ms per-script limit before "script ran too long" (unofficial, dated). There's also a recent Blizzard-forum thread titled "Insecure scripts exceeded execution limit for addon". Coroutines exist (Warcraft Wiki) to split the search across frames. The AI test vectors check that the result is right. |
| **6. Saved data** (card pool seed, unlocked cards, saved decks, favorites, stats, options) | Yes | Yes | S | Low | `SavedVariables` (per account) and `SavedVariablesPerCharacter`. Bejeweled uses both on Forever. Honeycomb's saved data is small lists and numbers (`HoneycombDeck.swift`, `HoneycombStats.swift`). One fan guide noted a beta bug where saved data didn't reload, fixed in build 70009. |
| **7. Randomness and card pool** | Yes | Yes | S | Low | Game dice: `math.random` is fine. **Decided:** one fixed card pool. The app generates the cards once from a fixed seed, and they ship as a Lua list. The app's generator (`HoneycombCardGenerator.swift`) uses 64-bit math WoW's Lua doesn't have, so it isn't ported. "Start Over" resets progress but keeps the same cards. |
| **8. Distribution and policy** | Yes | Yes | S | Low | Blizzard's addon policy: free, readable (not obfuscated) code, no ads or donation requests. The Midnight rules target combat advantage, so a no-stakes solo card game raises nothing. Don't use the name "Triple Triad" (a Square Enix name); "Honeycomb" is fine. CurseForge lists Forever as its own game version. |
| **9. Localization** | Yes | Yes | S | Low | `GetLocale()` returns e.g. `enUS`, `esES`, `esMX`. Strings become a Lua table. `tools/generate_localization.py` already builds Swift, C# and Kotlin strings from `Honeycomb_Localization.xlsx`, so add a Lua output. |
| **10. Assets and licensing** | Check first | Same | S | Medium | Windows assets include `Apple Chancery.ttf` (an Apple font, likely not redistributable), `moogle.jpg` and `vulpera.png` (names suggest Square Enix and Blizzard characters). Only ship art we made or have rights to. Sounds must be `.ogg` or `.mp3` (Warcraft Wiki); Honeycomb's are `.wav`, so convert them. |
| **11. Combat and flights** (hide and pause in combat; pop up when a flight starts) | Yes, likely | Yes, likely | S | Low | Bejeweled already does both. It hides its window on `PLAYER_REGEN_DISABLED` (combat starts) and opens on a flight via `UNIT_FLAGS` + `UnitOnTaxi("player")` (`Bejeweled_Mainline.lua:7906`, `:8012`). Neither path has been tested on Forever since Bejeweled's update. Pausing also stops the AI's search mid-move, which the frame-by-frame design supports. |
| **12. Card back** | Yes | Yes | S | Low | The SoliBee back (`mac/images/backgrounds/Solibee.png`, same file on Windows) is 800×1131. It needs converting to a power-of-two `.tga`, e.g. 512×512 with the card drawn in part of it. It's our own art. |
| **Sandbox assumptions** | Confirmed | Confirmed | — | — | Warcraft Wiki: "modified version of Lua 5.1"; no `io` or `os` file libraries; `bit` and `coroutine` libraries are present. No networking. |

**Where Forever and Retail differ (for this game): almost nowhere.** Differences found: the interface number in the TOC, the install folder, and the combat-log ban (which a card game doesn't use). The Retail number to list is unclear: guides disagree (120100 vs 120105), and Bejeweled lists 120001/120005/120007. Read it in game with `/dump select(4, GetBuildInfo())` on each client.

## 3. Top 3 risks, and the spike that settles each (proposals only, not built)

1. **Hard/Ultra Hard AI is too slow, or freezes the game.**
   *Spike:* port the rules engine and AI to Lua. In game on Forever, time Hard and Ultra Hard at several depths on Ultra Hard's worst position (empty board, All Open + Same + Plus) with `debugprofilestop`, run straight through and also split across frames.
   *Proves it:* finds the deepest Ultra Hard search (and hint search) that finishes with no "script ran too long" error, keeps the game smooth, and has an acceptable wait. That becomes WoW's Ultra Hard.
   *Kills it:* even Hard (5 moves ahead) is too slow, which would mean trimming Hard too.

2. **The board looks or behaves differently on Retail than on Forever.**
   *Spike:* a bare 3×3 board, a 5-card hand, click to select and click to place, one flip animation. Load the same files on Forever and Retail.
   *Proves it:* identical behavior on both with no Lua errors.

3. **The Lua rules engine plays differently from the app.**
   *Spike:* offline, outside WoW, run the Lua rules engine against `honeycomb_capture_vectors.json`.
   *Proves it:* every vector matches.
   *Note:* needs a Lua 5.1 interpreter on this Mac; none is installed today. Don't use LuaJIT for timing, since it's much faster than WoW's Lua.

*(The old risk 3, porting the 64-bit card generator, is gone: a fixed card pool was chosen on 2026-11-23.)*

## 4. Recommended first stage

> **Progress (2026-11-23):** Spike 1 is built in `wow/`. The Lua rules engine and AI pass all 800 capture vectors and all 200 AI vectors offline. Offline timings with LuaJIT's interpreter, which is faster than WoW's Lua, on the opening position: Ultra Hard 5 moves ahead ≈ 1.0 s, 6 moves ahead ≈ 5.8 s. After the first card, 6 moves ahead ≈ 2.2 s. The addon is installed in the Forever and Retail AddOns folders.
>
> **In-game results (2026-11-23, Retail 12.1.5, interface 120105, 8 ms of thinking per frame):** all 7 scores match the offline engine. WoW's Lua is about 3× slower than the offline numbers, and splitting the work across frames roughly doubles the wait:
>
> | Search | Thinking | Wait |
> |---|---|---|
> | Opening, 3 moves ahead | 0.2 s | 0.3 s |
> | Opening, 4 moves ahead | 0.8 s | 1.7 s |
> | Opening, 5 moves ahead (app's Hard, and Ultra Hard's opening) | 3.2 s | 7.0 s |
> | After first card, 5 moves ahead | 2.2 s | 3.9 s |
> | Opening hint, 5 moves ahead | 3.6 s | 5.7 s |
> | After first card, 6 moves ahead (app's Ultra Hard) | 6.3 s | 11.3 s |
> | Opening, 6 moves ahead | 17.6 s | 29.0 s |
>
> Running 5 moves ahead in one go (`nosplit`) froze the game for 2.9 s, but WoW did **not** stop it: no "script ran too long" outside combat for at least ~3 s on Retail. Combat start/end and flight start were detected (Retail). Flight end wasn't logged; it's unconfirmed whether the results were saved before landing. **Forever is not tested yet.** **Key finding:** the app's *Hard* (5 moves ahead) is also too slow on WoW today, not just Ultra Hard.
>
> **Speed work (2026-11-23):** the Lua AI is now about 1.8× faster offline (opening, 5 moves ahead: 1.00 s → 0.56 s), with identical results: the same positions searched, the same scores, and all vectors pass. The changes: hands are tracked as bitmasks instead of new lists, boards are one flat table, the table key is built with one call, leaves skip the table lookup, and the combo check is cheaper. `/hc aitest` now times WoW's real depths at 8, 16 and 25 ms of thinking per frame, to choose the trade-off between the wait and smoothness.
>
> **In game after the speed work (Retail, 2026-11-23):** WoW's thinking time fell about 1.5× (opening, 5 moves ahead: 3.2 s → 2.0–2.2 s). All scores still match. Leah said every speed "feels good".
>
> | Search | ms/frame | Wait | Lowest fps |
> |---|---|---|---|
> | Opening, Ultra Hard (5) | 8 | 3.9 s | 53 |
> | Opening, Ultra Hard (5) | 16 | 3.3 s | 40 |
> | Opening, Ultra Hard (5) | 25 | 3.0 s | 29 |
> | After first card, Ultra Hard (5) | 16 | 1.9 s | 29 |
> | Opening hint (5) | 16 | 3.0 s | 40 |


**Spike 1: rules engine and AI timing.** It's the only risk that could force a product change. The ported rules and AI become the real game's core, so none of the work is thrown away. The steps:

1. Install a Lua 5.1 interpreter on this Mac.
2. Port `HoneycombBoard` and `HoneycombAI` to Lua, and pass the capture and AI test vectors offline.
3. Load the code in a tiny Forever addon with a `/hc aitest` slash command. It times each difficulty and depth and reports whether the game stuttered. The result sets WoW's Ultra Hard depth.

You'd run the in-game step on Forever, then on Retail.

## 5. Decisions and open questions

**Decided (2026-11-23):**
- **Fixed card pool on WoW.** No card generator in the addon. "Start Over" keeps the same cards.
- **Ultra Hard looks fewer moves ahead on WoW**, because it's already slow on PC. This is a WoW-only exception to the 2026-09-28 rule that every platform uses the same search depth.
- **WoW depths (set after the Retail spike results):** Hard looks 4 moves ahead (app: 5). Ultra Hard looks 5 on every move (app: 6, or 5 on the opening). The hint stays at 5. Worst waits today: about 2 s for Hard and 7 s for Ultra Hard. Faster code and more thinking per frame should bring Ultra Hard to about 3 s.
- **Thinking per frame: 16 ms** (`AI.FRAME_BUDGET_MS`). On Retail, Ultra Hard's slowest move waits about 3.3 s and the game stays at 40+ fps. Spike 1 is complete. Leah skipped a separate Forever timing run (2026-11-23): Forever is the smaller client and is expected to run at least as fast as Retail.
- **First release = the full Honeycomb game:** every rule, all difficulties, hints, undo, banners, stats, Sudden Death, Steal/Take a Card, collection and decks. Everything else comes in later releases.
- **Combat:** the game hides and pauses when combat starts.
- **Flights:** the game pops up when a flight starts.
- **Card back:** only the SoliBee card back ships.

**Still open:** nothing blocks the first spike.

---

### Sources

- Honeycomb code: `shared/Honeycomb/Models/` (Board, Card, CardGenerator, AI, Deck, Stats), `shared/Honeycomb/Views/HoneycombCardView.swift`, `shared/Honeycomb/TestVectors/`, `windows/src/SoliBee.Desktop/Assets/`, `tools/generate_localization.py`.
- Bejeweled addon: `~/Downloads/wow_bejeweled-11.0.2-tbc/Bejeweled/` (TOC, changelog, Lua) and its digests.
- Warcraft Wiki: [Lua functions](https://warcraft.wiki.gg/wiki/Lua_functions), [Patch 12.0.0 API changes](https://warcraft.wiki.gg/wiki/Patch_12.0.0/API_changes), [Patch 12.0.5 API changes](https://warcraft.wiki.gg/wiki/Patch_12.0.5/API_changes), [Secret Values](https://warcraft.wiki.gg/wiki/Secret_Values), [PlaySoundFile](https://warcraft.wiki.gg/wiki/API_PlaySoundFile), [C_Timer.After](https://warcraft.wiki.gg/wiki/API_C_Timer.After).
- Forever (fan guides, mostly written during the beta; they disagree on some details): [WoW Forever Guides – developers](https://wowforeverguides.com/addons/developers), [ForeverMeta – addons](https://forevermeta.me/en/guides/wow-forever-addons-interface), [Bind on Forever](https://bindonforever.com/articles/do-classic-era-addons-work-in-wow-forever), [Kami-labs](https://kami-labs.fr/en/addons-wow-forever/).
- Textures: [WoWInterface thread on texture sizes](https://www.wowinterface.com/forums/showthread.php?p=249680), [AddOn Studio – BLP](https://addonstudio.org/wiki/WoW:BLP_file).
- Script time limits (unofficial): [WoWInterface](https://wowinterface.com/forums/showthread.php?p=270718), [Blizzard forums – "Insecure scripts exceeded execution limit"](https://us.forums.blizzard.com/en/wow/t/insecure-scripts-exceeded-execution-limit-for-addon/2332561), [LibAsync](https://www.curseforge.com/wow/addons/libasync).
