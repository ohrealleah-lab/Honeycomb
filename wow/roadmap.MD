# Honeycomb for WoW: roadmap

What comes after the first release. Mac Honeycomb is the reference.
The first release itself is in [PLAN.md](PLAN.md).

Started 2026-11-25 with Leah.

## Features

### 1. Themes: change the background (✅ done 2026-11-25, tested in game by Leah)
- **Built as:** a row of seven swatches in Options under "Background:" (Leah chose swatches
  over a dropdown). Waits for OK like the other options. Transparent hides the felt and the
  window's dark fill (Bg plus the inner marble panel and its thin line: a child frame
  "Inset" on Retail, "InsetBg"/"InsetBorder..." pieces on the window on Forever) but keeps
  the border and title bar, and outlines the words on the felt (You, opponent, status) so
  they read over the world. Labels and Spanish come from the app.
- **Presets:** the Mac's five felt colours: Felt Green, Crimson, Royal Blue, Charcoal, Desert.
- **Custom colour:** WoW's own colour picker (colour wheel plus brightness slider), like the
  Mac's Custom option. Works on Forever and Retail.
- **Not possible on WoW:** your own picture as the background. Addons can only use pictures
  packed inside them.
- **Transparent felt (decided: yes):** the Mac's Transparent option. No felt at all, so the
  game world shows behind the cards. Only the felt goes; cards, buttons and text stay solid.
  This is WoW's way to see the world while playing (the opacity slider was dropped, see 3).

### 2. Vignette (✅ done 2026-11-25, tested in game by Leah)
- **Built as:** a **Felt Vignette** box under Background in Options (label and Spanish from
  the app). **On by default for everyone**, like the Mac (Leah's choice). Greyed out (tick
  kept) while Transparent is picked. The picture `Media/felt_vignette.tga` is the Mac's
  gradient (clear to 45% black), scaled to the WoW felt; `make textures` draws it.
- One on/off switch in Options, like the Mac. It's one setting for the whole game, not
  saved per theme.
- Done with a small picture packed in the addon: dark at the edges, clear in the middle,
  laid over the felt.
- **Decided (2026-11-25):** no vignette when the felt is Transparent, so the game world isn't
  darkened. The switch keeps its setting and the vignette comes back with any other felt.

### 3. Opacity slider: dropped (Leah, 2026-11-25)
- Built and tried in game as a **Window Opacity** slider that faded the whole window
  (30% to 100%). It made the game too hard to see, so it was removed and never shipped.
- **Transparent felt** (feature 1) is the answer instead. Don't add an opacity slider back.

### 4. New card back: rainbow heart bee (✅ done 2026-11-25, tested in game by Leah)
- **Built as:** **Rainbow Bee** (Leah's name; Spanish "Abeja Arcoíris", hand-written for
  review). Options shows both backs as little cards, top right, under "Card Back:"; waits
  for OK. The picture is copied into `wow/tools/art/rainbow_bee.png` so `make textures`
  can redraw `Media/card_back_rainbow.tga`.
- Picture: `~/Pictures/Game logos/option_1_rainbow_heart_trans_wings_transparent.png`
  (1024×1024).
- Drawn like the SoliBee back: on a white card with the thin outline. The empty space
  around the heart is trimmed so the heart fills most of the card.
- Needs a card-back chooser in Options (SoliBee or heart bee).
- **Decided:** new players see the heart bee first. SoliBee is the other choice in Options.
- Players who already have saved data also start on the heart bee unless they pick SoliBee
  (there's no card-back setting to keep yet).

### 5. Rules bar fits its words (✅ done 2026-11-25, tested in game by Leah)
- **Built as:** the rounded box picture `Media/rules_box.tga` (`make textures`) drawn in three
  pieces so the corners stay round at any width; 16 px of space each side of the words;
  longer text than the full width ends in "...".
- **Decided:** a centred dark box with rounded corners, on one line, just wide enough for
  its text (for example "Rules: Symmetry").
- It grows as more rules are added and stops at today's full width.
- Today it always stretches edge to edge. The Mac's box also hugs its text, but stacks one
  rule per line; WoW stays on one line so the board doesn't move down.

### 6. Change Deck button on the results box (✅ done everywhere: WoW 2026-11-25; Mac, iOS, Android and Windows 2026-11-29; all tested by Leah)
- **Built as (WoW):** its own row under New Game / Rematch / Steal a Card, centred; the box
  grows one row taller (Leah's choice). **Hidden in No Stress Mode**, where the deck is
  random (Leah's choice). The result box waits while Manage Decks is open, whichever button
  opened it. "Change Deck" / "Cambiar Mazo" is in the shared xlsx (key `change_deck`) and
  generated for every platform; Title Case "Mazo" to match the app's other buttons.
- **Built as (apps, 2026-11-29, tested by Leah on all four):** a quieter white-outline button
  on Mac, iOS, Android and Windows (Leah's choice), hidden in No Stress Mode (the current
  setting, as on WoW), opening each app's existing Manage Decks; the box is still there when
  Manage Decks closes. Mac and Windows: its own centred row under the other buttons. iOS: a
  fourth full-width button under New Match. Android: the box has no New Game / Rematch (they're
  in the top bar), so Change Deck sits alone at the bottom of the box (Leah's choice), and it
  hides while picking a card to steal.
- **Decided (Leah, 2026-11-25):** a **Change Deck** button on the box that shows after every
  match (win, lose or tie), next to New Game, Rematch and Steal a Card.
- It opens the existing Manage Decks window (the same one as the toolbar button).
- When Manage Decks closes, the results box comes back, so you can press New Game or Rematch
  with the new deck.
- Works well with Rematch: Rematch already plays your currently picked deck against the same
  opponent, so you can lose, change your deck and try that opponent again.
- **Every platform gets it:** WoW first, then Mac, Windows, iOS and Android later. The Mac's
  results box doesn't have it yet.
- Text: since every platform will use it, "Change Deck" (Spanish "Cambiar mazo") goes into
  the shared `tools/Honeycomb_Localization.xlsx`, not WoW's hand-written Spanish lines.

### 7. One addon, more games: a game picker (✅ done 2026-11-25, tested in game by Leah)
- **Built so far:** `UI/Games.lua` (games, tabs, switching, saving on logout) and
  `Game/Resume.lua` (Honeycomb's match as plain saved data). The window has a shared "stage"
  (felt, vignette, Options) with each game's panel on it. Tabs show once there are two games.
  A match is saved at the start of each turn (`m.stable`) and on logout/`/reload`
  (`HoneycombDB.resume`). Honeycomb pauses whenever its panel is off screen (another tab, or
  the window closed): the computer's thinking waits, as in combat. **Change:** closing the
  window now pauses the computer too (before, it kept playing while the window was closed).
- **Decided (Leah, 2026-11-25):** Solitaire and Beecell join Honeycomb **inside the same
  addon**, like the apps. One install, one `/honeycomb`, one saved-data file.
- Needs a way to pick the game (a game picker in the window), and the background, vignette
  and card back from features 1, 2 and 4 are shared by every game.
- Each game keeps its own stats.
- Normal playing-card faces (A to K in four suits) are new pictures for WoW, made from the
  Mac's card drawing by a tool, like the Honeycomb cards (`make textures`). Honeycomb's own
  cards don't change.
- Not possible on WoW: the Mac's custom face-card pictures (addons can't load player images).
- The combat hide/pause and the flight pop-up apply to every game.
- **Decided (Leah, 2026-11-25, before the overnight build):**
  - **Tabs** along the bottom edge of the window (WoW-style, like the Character window), one
    per game. `/honeycomb` opens the game played last.
  - **Switching mid-game pauses** the game you leave; come back and carry on. A Honeycomb
    match isn't counted as a loss, and timers pause.
  - **Unfinished games come back after `/reload` or logout**: Solitaire, Beecell **and
    Honeycomb** (Leah asked for Honeycomb too). Same board, hands, rules and score; a match
    caught mid-animation picks up at the start of that turn.
  - Each feature is committed on its own overnight once its tests pass, marked "not tested
    in game yet". Nothing is pushed.
  - Fonts for feature 10: Leah OK'd downloading Noto Sans Symbols 2 (suit shapes, not shipped)
    and Nunito (a bold copy ships for the card numbers) from Google's font repository, with
    their OFL licences.

### 8. Solitaire (Klondike) (✅ done 2026-11-26, tested in game by Leah)
- **Built as:** `Game/Klondike.lua` (rules, scoring, Vegas, undo, stuck, autocomplete, hints,
  saving; a port of `GameViewModel.swift`), `UI/SolitairePanel.lua` (the screen) and
  `UI/PlayingCard.lua` (cards drawn like the Mac's `CardView`: corner rank + suit pictures in
  `Media/Cards/`, the bottom one turned round; pips in the Mac's positions; big Ace; script
  J/Q/K). Toolbar like the Mac's (New Game, Restart, Options, Hint, Undo); status bar with
  score or bankroll, moves and time (hidden in No Stress Mode, like the Mac). Options shows
  Draw Mode and Vegas Scoring Mode when Solitaire is on screen; a change mid-game asks "Start
  a new game?". View Stats shows Klondike Statistics. Its own tab (order 2); its timer waits
  while it's off screen; an unfinished deal comes back after `/reload`.
- **Chosen overnight (check with Leah):**
  - J/Q/K letters are pictures drawn from the Apple Chancery font the Windows app already
    ships (the font itself isn't in the addon). Easy to swap for a free script font.
  - No banners in Solitaire yet (the Mac's Klondike has milestone, idle and loading banners);
    Honeycomb's banners stay in Honeycomb.
  - The timer also waits while the window is closed (the Mac keeps counting in the
    background), to match "switching pauses".
  - After `/reload` a Vegas deal comes back with the bankroll set to that deal's score (the
    bankroll otherwise starts at $0 each login, as decided).
  - No status-bar on/off option: the Mac has none either (it hides in No Stress Mode).
  - No keyboard controls (the Mac's arrow-key cursor).
- **Checked with Leah (2026-11-26):**
  - **No keyboard controls**, in Solitaire or Beecell. Mouse only.
  - **The Apple Chancery J/Q/K letters are good**, and now **sit exactly where the Mac puts
    them** (Leah: match the Mac). The Mac's offsets (`mac/src/Views/CardView.swift`) are now in
    `make_textures.py`, so the Q's round part is centred and its tail hangs right. WoW's
    letters stay about two-thirds of the Mac's size. Built 2026-11-26, tested in game by Leah.
    Windows nudges its J 4 points further left than the Mac does; that's a Windows question
    for later.
  - **Banners** become their own stage (feature 12).
- **Decided (Leah, 2026-11-25):** the Mac's Klondike, called Solitaire as in the apps.
- **Vegas scoring stays in** (Leah loves Vegas mode). It's only points on screen, no gold
  and nothing real, so Blizzard's addon rules are fine with it.
- Options from the Mac: Draw 1 / Draw 3, timer, status bar, Vegas scoring, Vegas pass limits.
- Follows the Mac's settled Klondike rules in `mac/CLAUDE.md` → "Product rules": standard and
  timed scoring, undo costing points, the Vegas bankroll starting at $0 each launch (on WoW:
  each login or `/reload`), "no moves left" timing, win streaks, and asking "Start a new game?"
  before a setting change deals a new game mid-game.

### 9. Beecell (Freecell) (✅ done 2026-11-26, tested in game by Leah)
- **Built as:** `Game/Beecell.lua` (a port of `BeecellViewModel.swift`, 1 deck: supermove
  limit, +10 up / -15 back down never below 0, safe autocomplete, stuck, hints, saving) and
  `UI/BeecellPanel.lua`. Four free cells and four foundations on top, eight columns of
  slightly smaller cards (66 wide) so they fit the window. Toolbar like the Mac's Beecell
  (New Game, Options, Hint, Undo; no Restart button, but the Game Over box offers Restart
  Game). "Victory is guaranteed!" autocomplete box. Beecell Statistics. Its own tab (order
  3); timer waits off screen; an unfinished deal comes back after `/reload`.
- **Restart on the toolbar (Leah, 2026-11-29; built 2026-11-29, not tested in game yet):**
  the Mac's Beecell gained a toolbar Restart, so WoW's did too: right after New Game, always
  asking "Restart this game from the beginning?" first, like Solitaire's. The Game Over box's
  Restart Game still restarts without asking, like the Mac's.
- **Chosen overnight (check with Leah):** no Beecell options at all (1 deck only, so the
  Mac's deck picker has nothing to choose); stats title "Beecell Statistics" rather than the
  Mac's "Freecell Statistics (1 Deck)"; no banners yet, like Solitaire.
- **Decided (Leah, 2026-11-25):** called **Beecell**, like the Mac, iOS and Android.
- **1 deck only.** The Mac's 2-deck Beecell is not coming to WoW.
- Otherwise follows the Mac's Beecell (`shared/Beecell/` + `mac/src/Beecell/`).

### 10. Cards look like the Mac's (✅ done 2026-11-25, tested in game by Leah)
- **Built as:** Nunito ExtraBold (800) packed in `Media/Fonts/` with its OFL licence, one copy
  per number (no more drawing twice). Suits from Noto Sans Symbols 2 (`tools/fonts/`, not
  shipped), fitted by width like the Mac: 40% of the card wide, pictures 1:2 so the diamond
  keeps its shape; square `icon_heart`/`icon_club` for small icons and inline text. Stars
  from the same font, 12% of the card (about 20% bigger than before). Card shadow picture
  `card_shadow.tga`. Cream `#FDF8E6` for faces and under both backs. All made by `make textures`.
Compared side by side with a Mac screenshot (2026-11-25). Today's WoW cards follow the Mac's
layout but look thinner and flatter. Four changes, all following the Mac:
- **Numbers:** pack a free, game-allowed **bold font** in the addon so the numbers look solid
  and even, like the Mac's bold rounded numbers. Today WoW's narrow font is drawn twice to
  fake bold (WoW's built-in fonts have no bold).
- **Shadow:** a soft shadow under each card so it lifts off the felt, like the Mac.
- **Stars:** bigger, and laid out like the Mac: one row of up to 3 inside the suit, 4 as
  2 over 2, 5 as 3 over 2 (hearts, diamonds) or 2 over 3 (spades, clubs).
- **Suits:** redrawn smooth, chunky and bigger (the Mac's suit is 40% of the card's width).
  The Mac uses Apple's own suit symbols, which aren't allowed outside Apple devices, so
  WoW's suits were built from circles and triangles; that's why the club and diamond look
  rough. Instead, draw them once from a free font's ♠ ♥ ♦ ♣ shapes (for example Noto Sans
  Symbols 2, made to be shared) into the suit pictures. Windows and Android already use
  font suit shapes.
- **Cream cards (Leah, 2026-11-25):** card faces are a warm cream instead of pure white,
  about `#FDF8E6` (sampled from Leah's Mac screenshot). The Mac's normal cards are white;
  Leah's Mac is cream through its Custom Card Colors setting. On WoW cream is simply the
  look, with no colour setting. This is a WoW-only difference from the Mac's default.
  The heart bee and SoliBee backs sit on the same cream card.
- The same suits, number font and cream are reused for Solitaire and Beecell (features 8, 9).

### 11. Window resizing (zoom) (✅ done 2026-11-26, tested in game by Leah)
- **Built as:** `UI/Zoom.lua`. WoW's own chat-window size grip in the bottom-right corner
  scales the window (`SetScale`), so the layout never changes. Top-left stays still; a gold
  "120%" by the grip while dragging; 50% to 250% (150% until 2026-12-04, tested in game by Leah), lower if that wouldn't fit the screen
  (window plus its tabs). Saved as `HoneycombDB.zoom` and `HoneycombDB.windowPos` (our own
  save, not WoW's layout cache). Manage Decks and Statistics follow the zoom, each capped to
  fit the screen and keeping its middle still; Options, Rules and the questions sit inside
  the window, so they zoom with it. Options' **Reset Size** (WoW-only text; Spanish
  "Restablecer Tamaño" in `esES_wow.lua`) sits next to View Stats. Dragged Solitaire and
  Beecell cards now take the zoom too (Honeycomb's already did). Tests: `tests/smoke_zoom.lua`.
- `create()` was split into helpers first (review 3 #7): it now uses well under 60 outside
  names.
- **Decided (Leah, 2026-11-25):** a small **grip in the window's bottom-right corner**. Dragging
  it zooms the whole window: cards, text, buttons and felt grow or shrink together, and the
  layout stays exactly the same (WoW keeps text sharp at any zoom). Not the Mac's true
  resizing, where the layout rearranges: that would mean re-laying out every screen.
- **Remembers the size** between sessions (saved in `HoneycombDB`).
- **Limits:** roughly half size to one and a half times, so it can't get unreadably small or
  bigger than the screen.
- **Reset Size** button in Options brings it back to normal.
- Other Honeycomb windows (Manage Decks, Stats, Rules, Options) should zoom with it so they
  match. Works the same for Solitaire and Beecell later.
- **Decided (Leah, 2026-11-26):**
  - **Reset Size works right away** (doesn't wait for OK), and also puts the window back in
    the middle of the screen.
  - **The window remembers where you put it**, as well as its size (before, it always opened
    in the middle).
  - **A small percentage** (for example "120%") shows by the grip, only while dragging.
  - **The top-left corner stays still** while dragging; the grip follows the mouse.
- **First:** split `MainFrame.lua`'s `create()` (review 3 #7: it's at Lua's limit of 60 outside
  names, and the grip would push it over).

### 12. Banners in Solitaire and Beecell (✅ done 2026-11-26, tested in game by Leah)
- **Asked for by Leah (2026-11-26).** Before this, only Honeycomb showed banners.
- **Built as:** `UI/Banner.lua` now makes one banner per game (`Banner.new`; Honeycomb's is
  still `Banner` itself). `UI/GameBanners.lua` gives Solitaire and Beecell the four kinds.
  `BannerCatalog.loadingBanner()` is shared, so only the session's first loading banner gets
  the time of day, the one-year banner and 3 seconds, like the Mac. Honeycomb's own loading
  banner now comes when Honeycomb is first on screen, not when the window opens on another
  tab. Each game's banner waits while it's off screen and shows again on return.
- **Following the Mac (check with Leah):**
  - While a banner is up, a click on the board only dismisses it, like the Mac's Solitaire
    and Beecell. Toolbar buttons still work.
  - Game banners sit above the You Win! and Game Over boxes.
- **Also (Leah, 2026-11-26): the bee and vignette on Solitaire and Beecell.** The vignette
  already showed on every tab (it's on the shared table). The bee now does too: the Mac's
  watermark (`GameWatermarkView`, 15%) on the table, above the felt and under the vignette,
  sized and placed from the Mac's own numbers (Solitaire 256 px, Beecell 261 px, 45 px below
  the middle). It follows Hide the Bee. Honeycomb keeps its own bee behind its board. Built,
  tested in game by Leah.
- **What the Mac does** (`shared/ViewModels/GameViewModel.swift`,
  `shared/Beecell/ViewModels/BeecellViewModel.swift`). Both games share the same four kinds,
  taken from the shared banner catalog and shown one at a time:
  - **Loading:** once per session, the first time you open that game. A holiday banner comes
    first, then a time-of-day banner, then a general one.
  - **Idle:** after a full minute with no move. Switching games restarts the minute.
  - **Win milestones:** on the exact win that reaches 10, 100 or 1,000 wins.
  - **First game ever:** the very first deal, when nothing has been played yet.
- **Decided (Leah, 2026-11-26):**
  - **All four kinds, like the Mac.**
  - **They look the same as Honeycomb's banners**: same box, same place. They follow
    Manually Dismiss Banners.
  - **A "session" is each login or `/reload`**, the same meaning as the Vegas bankroll. So
    the Loading banner shows once per game per login or `/reload`.
  - **The Idle minute only counts while that game is on screen.** Switching tabs or
    closing the window restarts it, matching the pause.
- Their text comes from the app's catalog (already in `Data/Banners.lua`), so Spanish comes
  for free.

### 13. More card backs: Vulpera and Moogle (✅ done 2026-11-26, tested in game by Leah)
- **Built as:** `card_back_vulpera.tga` and `card_back_moogle.tga` (`make textures`), on the
  cream card with the thin outline, trimmed to fill most of the card like Rainbow Bee.
  Vulpera comes from the Mac's own file, `mac/images/backgrounds/priest.png` (the Mac's
  "Vulpera" back uses it; Windows' `vulpera.png` is the same drawing with more space
  around it). Options shows all four backs in one row, in the order Rainbow Bee, SoliBee,
  Vulpera, Moogle; hovering one shows its name.
- **Decided (Leah, 2026-11-26):**
  - **One row of four smaller cards** (44 wide instead of 54), with the chosen back's name
    on its own line underneath, like Background's colour name. Nothing else in Options moves.
  - **The Moogle is cream all over:** its white turns into the card's cream, as on the Mac
    (where it matches the white card). Only the black lines are kept.
  - **Spanish keeps the names "Vulpera" and "Moogle"**, like the Mac (not "Moguri").
  - **The Moogle's thin lines are fine** at card size (Leah, 2026-11-27): no thicker version.
- **Decided (Leah, 2026-11-26):** add the Mac's **Vulpera** and **Moogle** backs to the
  card-back chooser in Options, next to Rainbow Bee and SoliBee.
- Pictures: `windows/src/SoliBee.Desktop/Assets/vulpera.png` and
  `mac/images/backgrounds/moogle.jpg`. Drawn like the other backs: on the cream card with the
  thin outline, trimmed so the character fills most of the card. `make textures` makes them.
- **Rights:** all of Honeycomb's art was drawn by Leah's friends, with permission to use it,
  these two included. Vulpera are a Blizzard WoW race; free fan art in a free addon is
  generally fine.
- **Decided (Leah, 2026-11-26): Moogle ships publicly**, in the CurseForge zip like the other
  backs. Leah knows Moogles are a Square Enix character and accepts the risk. Don't re-raise
  it. If Square Enix or CurseForge ever asks, the fallback is to remove the Moogle back.

### 14. Creature card backs (WoW-only) (✅ done 2026-11-27, tested in game by Leah on Forever; Retail tested too (Leah, 2026-11-29))
- **Idea (Leah, 2026-11-26):** card backs that show a **WoW creature's 3D model** on the cream
  card, using WoW's own model frames (like the Dressing Room and Pet Journal). It's
  Blizzard's art inside Blizzard's game, so no rights question.
- **Moving:** the creature plays its idle animation (breathing, fidgeting). A plain back shows
  for the split second of a card flip, since 3D models can't squash, then the creature returns.
- **Options: a preview and a dropdown (Leah, 2026-11-26)**, to save space. One dropdown
  lists every card back (the picture backs from features 4 and 13, then the creatures), with
  a preview card of the chosen back next to it. This replaces the row of little cards from 13.
- **Step 1, a test first:** show one creature back in game on Forever and Retail. Check
  how it looks small, that the model and dropdown APIs work on Forever, and that about 10
  moving backs on screen at once don't slow the game.
  - **Built 2026-11-27, tested on Forever by Leah:** `UI/CreatureBack.lua` and the hidden
    command `/hcb creaturetest [number | off]`. It shows a WoW creature model (display 31,
    a Murloc, per the Warcraft Wiki's example; any display number can be tried) on every
    back you can fully see, and says in chat which needed tools this client has (models,
    the classic dropdown, the new dropdown, the new menus). This session only; Options
    unchanged. Tests in `tests/smoke_leftovers.lua`.
  - **Decided (Leah, 2026-11-27):** test first, with the Murloc; the creature stands on the
    cream card like the other backs; **only backs you can fully see** get a creature
    (Honeycomb's hand and board cards, Solitaire's stock). Partly covered cards
    (Solitaire's face-down columns) keep the plain back.
  - **Tried on Forever by Leah (2026-11-27):** all four tools exist (creature models, the
    classic dropdown, the new WowStyle1 dropdown, MenuUtil). The Murloc (display 31)
    "looks good". Fix asked for: the back picture showed behind the creature; now a plain
    cream card (the face picture) covers it under the model. Speed still to check (Retail tested too (Leah, 2026-11-29)).
- **Step 2, built 2026-11-27, tested in game by Leah on Forever; Retail tested too (Leah, 2026-11-29).** Leah's choices: **all 18** creatures
  from the list below; Claude looks up the model numbers and Leah checks them in game (the
  dropdown's preview card is the check); **one plain list**, picture backs first, then the
  creatures; **WoW's Spanish names**, hand-written in `esES_wow.lua` for review (Hogger,
  Raptor, Kodo, Infernal, Onyxia, Ragnaros are the same in Spanish).
  - `CardView.CREATURES` holds each creature's model number, read from Wowhead's Classic
    NPC pages (so Forever has them): Murloc 31 (the one Leah saw), Hogger 384, Kobold
    Vermin 10913, Moonkin 5927, Gnarlpine Ursa (furbolg) 6798, Windfury Harpy 10877,
    Bloodfen Raptor 2571, Barrens Kodo 1453, Imp 4449, Voidwalker 1132,
    Infernal 169, Crimson Whelp 505, Onyxia 8570, Ragnaros 11121, Aerie Gryphon 1149,
    Panda Cub 10990; the last entry is Honey Bee 82001 on Retail and Hive'Zora Wasp 11088
    ("Silithid Wasp") on Forever.
  - **Wisp removed (Leah, 2026-11-27):** display 10045 didn't work in game. 17 creatures now.
  - **Prairie Dog added (Leah asked 2026-11-27; built 2026-11-28, tested in game by Leah on Forever).**
    NPC 2620, display **1072** on both Classic and Retail Wowhead; after Panda Cub so the bee
    stays last. Spanish "Perro de pradera" (WoW's own name, in `esES_wow.lua` for review).
    18 creatures. TESTING.md F19. The little critters of Mulgore and the
    Barrens, so they exist on both Forever and Retail. Same steps as the
    others: Claude looks up the model number from Wowhead's Classic NPC page, Leah checks it
    in the dropdown's preview card, and WoW's own Spanish name goes in `esES_wow.lua` for
    review. That makes 18 creatures.
  - Options > Card Back is now **one dropdown** (WoW's newer dropdown; the classic one or a
    step-through button on clients without it) with a **preview card** beside it that
    shows the picture or the moving creature before OK. It replaced the row of little cards.
  - Under a creature, the card's picture is Rainbow Bee: that's what shows for a flip and on
    partly covered cards. The step 1 test command (`/hcb creaturetest`) was removed.
- **Step 2, the list:** 10 to 20 iconic creatures, chosen to exist on both Forever (the
  classic world) and Retail. Display IDs to be looked up for each flavor in the test.
  Suggested list, for Leah to trim:
  Murloc, Hogger, Kobold ("You no take candle!"), Moonkin, Furbolg, Harpy, Raptor, Kodo,
  Wisp, Imp, Voidwalker, Infernal, Dragon Whelp, Onyxia, Ragnaros, Gryphon, Panda Cub,
  and a bee for Honeycomb (a Retail bee; a silithid wasp on Forever, which has no bees).
- **Later extra:** "Use my target": target any creature in the world, press a button, and it
  becomes your back (same idea for your summoned pet or mount).

### 15. Video Poker and Blackjack (✅ done 2026-11-28, both tested in game by Leah on Forever; Retail tested too (Leah, 2026-11-29))
- **Blackjack built as (2026-11-28, tested in game by Leah on Forever 2026-11-29; TESTING.md F23):**
  `Game/Blackjack.lua` (a port of `BlackjackViewModel.swift` and `BlackjackState.swift`
  without the money: deal, Hit, Stand, Double on 9-11, one Split with split Aces getting
  one card, the dealer's Blackjack checked at the deal, the dealer standing on all 17s
  and only drawing while a hand is live, every result, streaks, stats, saving a hand being
  played) and `UI/BlackjackPanel.lua` (the screen). Called **Video Blackjack** on its tab
  like the apps (Spanish "Video Blackjack", from the xlsx). Dealer row, VS line, player
  row (two hands after a split, the one being played outlined in yellow), totals beside
  DEALER and PLAYER; Deal, or Hit / Stand (+ Double / Split when allowed); Options in the
  toolbar. The Mac's result box a second after the hand ends ("Blackjack!", "You Win!",
  "Push", "Bust!", "Not today, partner!", both totals, the streak line), face-down cards
  five seconds later; a click on the box or the cards deals again. Its own tab (order 5),
  banners like Draw Poker's (a split round that jumps 9 to 11 wins still gets the
  10-wins banner), the table bee. Blackjack Statistics: iOS's eight rows plus Reset
  Stats. No settings of its own. All text and Spanish come from the app (the touch
  buttons' Hit / Stand / Double / Split, which carry no keyboard keys).
- **Blackjack, decided (Leah, 2026-11-28):** **free play only** like Draw Poker (no
  credits, bets, chips, Rebuy or money stats); a hand being played **comes back after
  `/reload`**; built on top of the uncommitted Draw Poker work, to be committed together.
- **No shared Blackjack vectors** exist (unlike Draw Poker), so `tests/smoke_blackjack.lua`
  checks the Mac's rules hand by hand and plays 3,000 random rounds checking that no card
  is lost, the dealer draws to 17 only while a hand is live, and every hand is a win,
  loss or push.
- **Video Poker built as (2026-11-28, tested in game by Leah on Forever; TESTING.md F22):**
  `Game/VideoPoker.lua` (a port of `VideoPokerViewModel.swift` and the shared
  `PokerHandEvaluator.swift`: deal, hold, draw, the three types' winning hands, Deuces Wild's
  wild 2s, streaks, stats, saving a held hand) and `UI/VideoPokerPanel.lua` (the screen).
  Five 100-wide cards; Deal, or Hold All / Clear / Draw while holding; Options in the
  toolbar. The result box a second after the draw, face-down cards five seconds later.
  The type is in Options > Settings (Variant). Draw Poker Statistics (iOS's six rows) with
  Reset Stats. Its own tab (order 4), banners like Solitaire's (loading, idle, first hand
  ever, 10/100/1,000 wins), the table bee (380 px, from the Mac's 600-point watermark).
  `tests/smoke_videopoker.lua` replays all 3,000 shared hands in the three types (all
  match the Mac) and plays the screen. Text and Spanish come from the app; only Draw and
  Clear are WoW-only (`esES_wow.lua`: "Robar", "Borrar"). The TOC's description now
  names Draw Poker.
- **Decided (Leah, 2026-11-27):** version **1.0** will add **Video Poker** and **Blackjack**,
  like the apps. Not started; Leah will say when. This replaces the 2026-11-25 decision that
  they were out of scope.
- The first public upload is **0.8.0 beta** (Honeycomb, Solitaire and Beecell); 1.0 comes
  with these two games.
- **No CurseForge upload until the whole roadmap is done (Leah, 2026-11-28),** including both
  games and feature 6 on the other platforms. The next upload is 1.0.
- **Video Poker first, then Blackjack (Leah, 2026-11-28).** Video Poker is the simpler one,
  so it sets the pattern for adding a game.
- **Video Poker, decided (Leah, 2026-11-28), not built yet:**
  - **Free play only**, like the iOS app: no credits, bets, payouts, Rebuy or money stats.
    You just see the hand's name. Use the betting-free `*_ios` text where the app has it
    (see `mac/CLAUDE.md`), and no bet/credit/payout/jackpot wording in anything new.
  - **All three types**, picked in Options: Jacks or Better, Deuces Wild, Bonus Poker.
  - **Banners like the Mac's Video Poker**, built the same way as Solitaire's and Beecell's
    (feature 12).
  - Single Play only: the Mac hides Triple Play too (`tripleEnabled = false`).
  - Otherwise a port of the Mac's (`shared/VideoPoker/` + `mac/src/VideoPoker/`), with its own
    tab, its own stats, mouse only, and an unfinished hand coming back after `/reload`, like
    the other games.
- **Video Poker, more decisions (Leah, 2026-11-28):**
  - **Called "Draw Poker"** on its tab and stats, like every app now (Spanish "Póker de
    Descarte" from the xlsx). "Video Poker" stays the name in the code and this roadmap.
  - **No pay table and no list of winning hands**, exactly like the Mac and iOS in free play:
    just the cards and the buttons.
  - **No "?" help panel** at first; every game got one on 2026-11-29 (feature 20).
  - **Changing the type mid-hand asks "Start a new game?"** like Solitaire; yes throws the
    hand away and ends the win streak (the Mac's rule). Between hands the change just applies.
  - Following the Mac without asking (shown to Leah): Deal, Draw, Hold All and Clear buttons
    without the keyboard hints; a held card lifts; the Mac's result box ("Flush!" or "Not
    today, partner!" with the streak line), a click on it deals again; iOS's six stats rows
    plus Reset Stats; no New Game button (desktop Video Poker has none); a held hand comes
    back after `/reload`, a finished one goes back to Deal.
  - The shared vectors (`videopoker_hand_vectors.json`, 3,000 hands) are replayed by
    `make test`, like Honeycomb's.

### 16. WoW's own pictures as card backs and backgrounds (WoW-only) (✅ done 2026-11-27, tested in game by Leah on Forever; Retail tested too (Leah, 2026-11-29))
- **Class crests the other way round (Leah, 2026-11-28; tested in game by Leah on Forever):** the
  nine class crest backs now have a window that's black in the middle with the class colour
  glowing round the edges (`card_window_fill_edge.tga`). Alliance, Horde and the creatures
  keep the light middle.
- **Decided (Leah, 2026-11-27):** no separate test: pictures go straight into the dropdowns
  and Leah checks them with the preview card. **Card backs:** Darkmoon Faire cards, class
  crests, Alliance and Horde crests (not spell/item icons). **Backgrounds:** repeating
  tiles and class backdrops (not loading screens). **Feature 17's Themes page comes first**,
  so the backgrounds get a proper dropdown there; the card backs go in today's dropdown now.
- **Card backs built (2026-11-27):** `CardView.WOW_PICTURES`, 11 backs after our own four
  pictures and before the creatures: 9 class crests (WoW's class-circle sheet,
  `UI-Classes-Circles`, the classic classes), and the Alliance and Horde battle standard
  icons (`INV_BannerPVP_02` / `_01`). Each is an emblem, 72% of the card's width, in the
  middle of the plain cream card; it shows through flips. WoW's Spanish names, hand-written.
- **Darkmoon Faire cards dropped (Leah, 2026-11-27):** they were tried (8 card icons) and
  looked bad on a card (small, square icons). Don't re-add them.
- **Idea (Leah, 2026-11-27):** use pictures already inside WoW. The addon only **points to**
  them (by path or file id), so nothing is copied, the download doesn't grow, and it's
  Blizzard's art inside Blizzard's game (no rights question).
- **Card backs, Leah's headline picks:**
  - **Darkmoon Faire cards:** WoW's own playing-card art, on the cream card.
  - **Class crests:** one back per class.
  - Maybe, if they look good: Alliance and Horde crests, guild tabard emblems, any spell or
    item icon as the emblem in the middle of a cream card.
- **Backgrounds** (next to the colour swatches from feature 1):
  - Tiles that repeat well: quest-log parchment, dialog-box marble, stone, wood.
  - Class backdrops: the painted art behind the talent trees.
  - Loading screens (zones like Elwynn and Stormwind), **dimmed** with the vignette on,
    since a full scene is busy behind cards.
- **Same chooser as feature 14:** card backs go in the one dropdown with a preview card.
  Backgrounds get a matching dropdown and preview next to the swatches.
- **Step 1, a test first:** find the real paths on Forever and Retail (the names above are
  from memory; Forever's classic client has fewer pictures, some at different places), and
  check how each looks at card size. Many WoW pictures are small: tiles and loading screens
  hold up, some icons may look soft when enlarged.
- **Step 2, the lists:** a chosen list for each flavor; a picture missing on one flavor is
  just left out of that flavor's dropdown.

### 17. Options redesign: a Look page and a Settings page, plus new settings (✅ done 2026-11-27, tested in game by Leah on Forever; Retail tested too (Leah, 2026-11-29))
- **In Sleeping Bag is Forever only (Leah, 2026-11-29; tested in game by Leah on Forever;
  Retail tested too (Leah, 2026-11-29)):** Retail has no sleeping bag, so the box is hidden there.
- **Moved to tabs of their own (Leah, 2026-11-28; tested in game by Leah on Forever):** the Look
  page is now a **Themes** tab (Spanish: Temas) and the Settings page a **Settings** tab,
  after the games' tabs. Changes take effect straight away (no OK or Cancel). They're never
  remembered as the game played last. **View Stats** moved from the Settings tab to each
  game's toolbar (Leah, 2026-11-28): after Options in Solitaire and Video Poker, after
  Manage Decks in Honeycomb, after New Game in Beecell, and on its own in Blackjack. A
  game's **Options** button now opens a small box with only that game's
  variants (Solitaire's Draw Mode and Vegas, Video Poker's game), saved on OK. Honeycomb,
  Beecell and Blackjack have no variants, so no Options button.
- **Decided (Leah, 2026-11-27):** **no Mac-style themes on WoW** (no saved theme bundles):
  the goal is a tidier Options page. The tabs are **Look** and **Settings** (Spanish:
  Aspecto / Ajustes). **Everything below is built at once.**
  - **Card Font in all three games:** with a WoW font picked, Solitaire and Beecell corners
    switch from pictures to text in that font; the default keeps today's pictures.
  - **Sleeping bags:** Forever has them; detect by the bag's rest effect.
  - **The newer camp campfire (found by Leah on Forever, 2026-11-28; built, tested in
    game by Leah, 2026-12-01):** At Campfire didn't open for it, since it gives other buffs than Cozy Fire.
    Now also counts **Welcoming Campfire** (1229739), spell number read in game by Leah
    (Wowhead doesn't list it): on while you're by the fire, gone when you walk away.
    Left out on purpose: **Campfire Nearby** (1283391) stays on far from the fire (tried
    first; the window never closed), and **Camp Benefits** (1229741) lasts an hour after you
    leave. TESTING.md F21.
  - **Leaving Campfire and Leaving Sleeping Bag removed (Leah, 2026-11-28).** Auto-Close is
    now After Flight Ends, When Alive Again and Entering Combat. Walking away from a fire or
    bag leaves the window as it is. Old saved ticks are cleared.
  - **Backgrounds (feature 16):** the colour swatches stay; under them a **Picture:**
    dropdown (None, then WoW's tiles and class backdrops) with a preview. A picture covers
    the colour; None goes back to it. The vignette works on both.
  - **Minimap button:** left-click opens or closes Honeycomb, drag moves it around the
    minimap's edge (place remembered), hover shows "Honeycomb". The addon's bee icon.
- **Built (2026-11-27), tested in game by Leah on Forever** (tests in `tests/smoke_options.lua`):
  - `UI/OptionsPanel.lua` rewritten with **Look** and **Settings** tabs (gold underline on the
    chosen one; reopens on the tab used last). Look: Background swatches and colour name,
    **Picture** dropdown with a small preview, Felt Vignette, **Hide the Bee** (moved here
    from Settings: it's a look), Card Back dropdown and preview card, **Card Font** dropdown
    with a sample. Settings: Sound, No Stress, Honey Mode, Hide Hint, Manually Dismiss,
    Show Minimap Button, View Stats, Reset Size, the game's own options (left), Auto-Open
    and Auto-Close (right). `UI/Dropdown.lua` is the shared dropdown.
  - **Card Font** (`UI/CardFont.lua`): Honeycomb Bold, Friz Quadrata (the default since
    2026-11-27), Morpheus, Arial Narrow (WoW's own font files). Skurri was tried and removed
    (Leah, 2026-11-27).
  - **Pictures** (`Felt.PICTURES`): Marble and Rock tiles (`FrameGeneral`), Parchment
    (`QuestFrame\QuestBG`, stretched), and one talent backdrop per class (the classic
    four-piece talent art, scaled to cover the table keeping its shape). No wood tile:
    none known for sure on Forever.
  - **Auto-Open / Auto-Close** (`Honeycomb.lua`): the campfire is its Cozy Fire warmth
    (spells 7353, 7358); the sleeping bag is casting Cozy Sleeping Bag's Unroll Bag (spell
    429961), and walking away counts as leaving it. New triggers start off; flights still
    open it and combat still hides it by default.
  - **Minimap button** (`UI/MinimapButton.lua`), off by default (on since 2026-12-12); shown from login when on.
- **Changes asked for by Leah (2026-11-27), built, tested in game by Leah on Forever:**
  - **Crest and creature backs: a coloured window (her pick "D" from a mock-up).** The cream
    card keeps its edge, with a thin gold line and a window inside, light in the middle and
    dark at the edges: the class colour for a class crest, Alliance blue, Horde red, and
    nearly black behind creatures (navy at first; Leah wanted it darker). Two pictures (`card_window.tga`, `card_window_fill.tga`, made by
    `make textures`); WoW tints the window. Creature backs show the empty dark window for
    flips and partly covered cards (no more Rainbow Bee underneath).
  - **Defaults: Card Font Friz Quadrata, background picture Warrior: Arms.** Anyone who saved
    Options before gets them once (they came out the same day).
  - **Transparent moved from the colour swatches to the Picture list** (None, Transparent,
    then the pictures). An old saved Transparent swatch becomes the Transparent picture.
  - **The Pride swatch is now "Pink"** (Spanish "Rosa"); same colour, same saved key.
  - **Wide creatures fit the window:** WoW draws a whole model even past its frame, so the
    whelp's wings poked over the cream edge. The camera is pulled back for the wide ones
    (`camera` in `CardView.CREATURES`: Whelp, Onyxia, Gryphon 1.5x; Harpy 1.3x; Raptor,
    Kodo, Ragnaros 1.2x), set again when a model finishes loading.
  - **J/Q/K in the Card Font:** with any font but Honeycomb Bold, Solitaire and Beecell's
    Jacks, Queens and Kings show that font's own capital letter in the middle instead of the
    script pictures. Suits stay our own pictures: WoW's fonts lack the suit symbols (our
    notes already found they lack the heart; Friz Quadrata, Morpheus and Skurri are
    letter-only fonts).
    **Arial Narrow keeps the script J/Q/K pictures** (Leah, 2026-11-27); its corners are still
    text in Arial Narrow.
- **Idea (Leah, 2026-11-27):** Options is getting crowded, so split it into a **Themes** page
  and a **Settings** page. Inspired by another WoW solitaire addon's settings (Leah's
  screenshot). Items marked *decided* were Claude's proposals, approved by Leah (2026-11-27).
- **Themes page:** Background (swatches, colour picker, and feature 16's backgrounds),
  Felt Vignette, Card Back (feature 14's dropdown with a preview card), Card Font (new, below).
- **Settings page:** today's options (Sound, No Stress Mode, Honey Mode, Hide Hint Button,
  Manually Dismiss Banners, Hide the Bee, Reset Size, View Stats), each game's own options
  (Solitaire's Draw 1/3 and Vegas), and the new groups below.
- *Decided:* the two pages as **tabs at the top of one Options window**, so OK and Cancel
  still cover everything.
- **New: Card Font** (Themes page). A dropdown of fonts for the card numbers, such as WoW's
  own Friz Quadrata, Morpheus, Skurri and Arial Narrow. *Decided:* the default stays the
  bold font from feature 10. (Changed the same day: Friz Quadrata is the default and Skurri
  was removed; see above.)
- **New: Auto-Open** (Settings page). A main switch, with:
  - **On Flight:** today's behaviour (always on), made into a choice.
  - **At Campfire:** opens when you sit by a campfire (the "Cozy Fire" warmth).
  - **In Sleeping Bag:** opens when you use a sleeping bag.
  - *Decided:* it opens the **last game you played**.
- **New: Auto-Close** (Settings page). A main switch, with:
  - **After Flight Ends**, **Leaving Campfire**, **Leaving Sleeping Bag** (the last two
    removed by Leah, 2026-11-28).
  - **Entering Combat:** today's behaviour (always hides, and the computer stops
    thinking), made into a choice. *Decided:* on by default; if turned off, the game stays
    open in combat.
- **New: Show Minimap Button** (Settings page). This changes the first-release decision of
  "no minimap button". *Decided:* **off by default**, so nothing changes for anyone
  unless they want it; `/honeycomb` and the addon menu still work. **Changed 2026-12-12
  (Leah): on by default**, and turned on once for current players; hiding it sticks.
- **To check in a test:** how campfires and sleeping bags can be detected on Forever and
  Retail (usually by the warmth or rest effect they give), and whether Forever has the same
  dropdown and minimap tools.

### 18. Honeycomb Help (built 2026-11-27, tested in game by Leah on Forever; Retail tested too (Leah, 2026-11-29))
- **Wording fitted to WoW (Leah, 2026-11-29; tested in game by Leah on Forever):** No Stress
  Mode says "on the Settings tab" (WoW's own line, `helpHoneycombNoStressWow`), and the WoW
  section says the sleeping bag is Forever only.
- **Asked for by Leah (2026-11-27)** while the CurseForge listing awaited approval.
- **Decided:** **Honeycomb only** (not Solitaire or Beecell); a **"?" by the window's close
  button**, shown while Honeycomb is on screen; **the Mac's text fitted to WoW**, plus a
  short WoW section.
- **Built as:** `UI/HelpPanel.lua`, a scrolling panel over Honeycomb's board (mouse wheel or
  the bar on the right; Done or the "?" closes it). Sections as the app's
  `HoneycombHelpView`: Overview & Objective, Core Gameplay & Mechanics, Match Modifiers &
  Special Rules (every rule with its explanation), Card Bank & Stealing, No Stress Mode,
  then **In World of Warcraft** (opening it, playing a card, Auto-Open/Close and combat,
  matches that wait, window size). Left out: the Mac's keyboard shortcuts, the phone
  double-tap note, the emoji in titles (WoW's fonts have none) and the app's subtitle (it
  names Triple Triad); WoW's subtitle is "A tactical card battle on a 3×3 grid." The app's
  text and Spanish come through `export_spanish.py`; WoW-only lines are in `esES_wow.lua`.

### 19. Pop up when you die (WoW-only) (✅ done 2026-11-28, tested in game by Leah on Forever; Retail tested too (Leah, 2026-11-29))
- **Built as:** `Honeycomb.lua` listens for `PLAYER_DEAD`, `PLAYER_ALIVE` and `PLAYER_UNGHOST`
  (and later loading screens) and asks `UnitIsDeadOrGhost("player")`; from alive to dead
  opens (**When Dead**, `autoOpenDead`), from dead or ghost to alive closes (**When Alive
  Again**, `autoCloseAlive`). If WoW won't say, it goes by the event. Both at the end of
  their lists in Options > Settings, off by default. Spanish "Al morir" / "Al revivir"
  (`esES_wow.lua`, for review). Help's WoW line mentions both. TESTING.md F20; tests in
  `tests/smoke_options.lua` and `tests/smoke_leftovers.lua`.
- **WoW's death boxes:** they're WoW pop-ups on the DIALOG layer, above every Honeycomb
  window (HIGH), so they stay clickable; a test checks the layers.
- **Details following the campfire and sleeping bag (Claude's, shown to Leah 2026-11-28):**
  When Alive Again closes the window even if you opened it yourself before dying (the match
  waits); a login or `/reload` while dead doesn't open it (only the moment you die); Feign
  Death doesn't count. Dying in combat opens it as soon as combat ends, with no "opens after
  combat" chat line; a battle res mid-fight keeps it closed after combat.
- **Idea (Leah, 2026-11-28):** open Honeycomb when your character dies, so there's
  something to play while you wait for a resurrection or the spirit healer. It joins
  feature 17's Auto-Open and Auto-Close settings. All decided by Leah (2026-11-28).
- **Auto-Open: When Dead.** Opens when you die, to the last game you played.
  Off by default, like the other new triggers from feature 17.
- **Auto-Close: When Alive Again.** Closes when you're resurrected, take the spirit healer's
  resurrection, or return to your body. Off by default, so a match you're enjoying isn't
  snatched away.
- It stays open while you run back as a ghost; you can close it any time.
- **Must not block WoW's own death boxes** ("Release Spirit", "Accept" a resurrection,
  "Resurrect" at your corpse). They stay clickable above the Honeycomb window.
- **To check in a test:** that dying, releasing, running back and being resurrected are
  noticed the same way on Forever and Retail.
- Help (feature 18) gets a line for the new triggers.

### 20. Help for every game (✅ done 2026-11-29, tested in game by Leah on Forever; Retail tested too (Leah, 2026-11-29))
- **Decided (Leah, 2026-11-29):** Solitaire, Beecell, Draw Poker and Video Blackjack get Help
  like Honeycomb's (feature 18), from the same **"?"**, which shows the guide for the tab on
  screen. No "?" on Themes and Settings. Honeycomb's guide is unchanged.
- **Sections:** the Mac's guides without keyboard shortcuts, strategy tips kept, then "In World
  of Warcraft". Draw Poker and Video Blackjack use iOS's betting-free text, with no No Stress
  Mode section. Spanish comes from the app; WoW-only and reworded lines are in `esES_wow.lua`,
  for review.
- **Built as:** one panel on the window's stage (`UI/HelpPanel.lua`, `GUIDES`); switching tabs
  closes it. `Locale/Glyphs.lua` turns the app's long minus sign into a hyphen. Tests in
  `smoke_options.lua`.
- **Timers (Leah, 2026-11-29):** Solitaire's and Beecell's keep running while Help is open.

### 21. Custom Card Colors, and one big preview on the Themes tab (decided 2026-12-01)
- **Decided (Leah, 2026-12-01):** the Mac's Custom Card Colors, the colours below, every game.
  - **Five colours, not six:** Card Background, Card Outline, Black Suit Text, Red Suit Text,
    Hint Highlight. No Top Bar Buttons: WoW's toolbar keeps WoW's own red-and-gold buttons.
  - **Starts at today's cream**, not the Mac's white; Reset goes back to cream (and today's
    outline, suit and hint colours), asking first like the Mac.
  - **Card backs' cream edges follow Card Background** (class crests, creatures, the
    see-through Moogle), so fronts and backs match.
  - **Right on the Themes tab** (no extra box), in the right-hand column under Card Font,
    with the Mac's labels and Spanish.
  - Black and red text also recolour Honeycomb's owner colours (you and the opponent), like
    the Mac's `HoneycombCardView`.
- **Hero preview (Leah's idea, 2026-12-01):** one wide preview across the top of the Themes
  tab replaces the small picture preview, the card-back card and the font sample. It shows
  the table as chosen (colour or picture, vignette, the bee unless hidden) with a black Ace
  and a red card in the Card Font and card colours, a face-down card in the Card Back with
  the hint ring, and one Honeycomb card. The controls sit below in two columns.
- **Built as (2026-12-01, not tested in game yet; TESTING.md F25):** `UI/CardColors.lua`
  (the five colours, saved as `settings.cardColors`, only the changed ones; every card's
  body and edge and every hint ring registers there and is re-tinted at once). The cream is
  no longer in any picture: every card is `card_mask.tga` tinted Card Background with
  `card_edge.tga` (the thin outline) on top, face up and face down, and the backs
  (`card_back*.tga`, `card_window.tga`) are only their art (or the gold window line) on
  see-through, so the card's colour shows around them. That makes Rainbow Bee, SoliBee and
  Vulpera follow Card Background too, not only the crests, creatures and Moogle: they sat
  on the same cream. Honeycomb's steal border stays yellow (the Mac's `stealHighlight`);
  Hierarchy/Frenzy, Nectar Exchange's traded cards and every hint use Hint Highlight. The
  hero is two pairs of cards with the bee between them, so Hide the Bee shows. Manage
  Decks' search card is a card body too. Labels and Spanish from the app, except "Card
  Colors:" (WoW-only, `esES_wow.lua`). Tests: `tests/smoke_cardcolors.lua`.

### Out of scope (Leah, 2026-11-25)
Spider and Beekeeper are **not** coming to WoW. Don't plan or build them.

## Fixes

### Minimap button doesn't show (found by Leah on Forever, 2026-11-28; ✅ fixed 2026-11-28, tested in game by Leah on Forever)
- **Fixed as (Leah's go-ahead, 2026-11-28):** the default spot is now the top-left
  (`DEFAULT_ANGLE = 120`, between the north marker and the left-hand buttons) instead of the
  bottom-left (225), and the button's frame level is 20 instead of 8, so other addons' buttons
  can't cover it. Players who dragged theirs keep their place (`HoneycombDB.minimapAngle`).
  The three in-game checks below were skipped; if the button still doesn't show, start with
  check (1).
- **What Leah saw:** with Options > Settings > **Show Minimap Button** ticked and OK pressed,
  no Honeycomb button on the minimap (screenshot, Elwynn Forest). Our button should be a
  gold honeycomb hexagon (`Media/icon.tga`) in a round gold ring.
- **What's on her minimap instead:** a sun (top right), a dark star (top left), a blue gem
  (left), and a **purple orb at the bottom left**. The purple orb sits exactly where our
  button goes by default: `DEFAULT_ANGLE = 225` (bottom left) in `UI/MinimapButton.lua`.
- **Most likely cause:** another addon's button sits on the same spot and covers ours.
  Ours is `SetFrameStrata("MEDIUM")`, `SetFrameLevel(8)`, the same as most addons' buttons
  (LibDBIcon), so whichever was made last wins.
- **The code otherwise looks right:** `MinimapButton.apply()` runs at login (`ADDON_LOADED`
  in `Honeycomb.lua`) and on OK (`UI.applySettings`); the setting is `settings.minimapButton`;
  the icon file is there (64x64 RGBA). The offline test (smoke_options) passes, but the fake
  WoW can't show overlap.
- **Info needed before fixing (Leah runs these in game, with the box ticked):**
  1. `/run local b=HoneycombMinimapButton print(b, b and b:IsShown(), b and b:IsVisible(), b and b:GetFrameLevel())`
     to see whether the button exists and is shown. `nil` means it was never made, which
     would be a different bug.
  2. Hover over the purple orb and say what its tooltip says (which addon it is).
  3. Drag the purple orb a little way round the minimap (if it moves) and see if the
     honeycomb is underneath.
- **Likely fix (check with Leah first):** a default spot no other button uses (for example
  the top left, about 135°), and a higher frame level so ours is never hidden. Players
  who have already moved it keep their place (`HoneycombDB.minimapAngle`). If (1) prints
  `nil`, look at why `apply()` didn't make it instead.
- **Test after the fix:** tick Show Minimap Button, OK: the honeycomb shows on the minimap
  edge; hover says "Honeycomb"; click opens or closes Honeycomb; drag moves it and it stays
  there after /reload; untick: it goes away.

From code review 2 (`docs/wow-addon-code-review-2.md`). **Approved by Leah (2026-11-25) to fix
overnight, before Solitaire. Fixed overnight, tested in game by Leah:**
- **#1 (bug):** the result box closed with its X comes back when Manage Decks opens or closes.
  Fix: the X also clears `postGameWanted`.
- **#2 (bug):** after Manage Decks (e.g. Start Over) the result box's message and Steal button
  are out of date. Fix: rebuild the box (`showPostGame`) when Manage Decks closes.
- **#4:** the rules bar only limits its text width when the text is too long (no "..." from
  measuring at some UI scales).
- **#6:** using the colour picker picks Custom (`pendingFelt = "custom"` in `changed()`).
- **#7 (Leah's call):** Change Deck follows the **current** No Stress Mode setting, not the
  finished match's.
- **#8:** closing Options only hides the colour picker if it still has our callbacks.
- #5 and #10 are gone with feature 10 (one bold number per side). #3 (upvalues) was handled by
  moving window building into helpers; keep an eye on it. #9 and #11 are left for later.
  (Review 3 found `create()` back at 60 of 60 after these fixes; it's 59 after review 3's
  fixes. Split into helpers with feature 11, 2026-11-26.)

From code review 3 (`docs/wow-addon-code-review-3.md`). **Approved by Leah (2026-11-26).
Fixed 2026-11-26, tested in game by Leah** (each has a test in `make test`):
- **#1 (bug):** Hint skipped the best move after it had been used once (Solitaire and
  Beecell). Fix: like the Mac, Hint steps to the next move only while one is still showing;
  otherwise it starts again from the best.
- **#2 (bug):** a No Stress change in Options also reset a paused game's clock to 0:00 and
  stopped its win counting for best time. Fix: only the game on screen reacts in full; a
  paused game's clock just stops when No Stress turns on (a later move with it on makes that
  game untimed, like the Mac).
- **#3 (bug):** when the window opened on Solitaire or Beecell, Honeycomb's computer wasn't
  paused (e.g. a match brought back after `/reload` played on out of sight). Fix: the computer
  asks each frame whether Honeycomb's panel is on screen (`AIRunner.onScreen`) instead of a
  flag.
- **#4 (bug):** Solitaire's hint ring on the card to move onto vanished on the next clock
  tick. Fix: drawn in the screen refresh, like Beecell.
- **#5 (bug):** review 2 #7 finished: Options' OK redraws the result box, so Change Deck
  follows No Stress Mode at once.
- **Before the in-game pass (Leah, 2026-11-26), also fixed, tested in game by Leah:**
  - **#6 (risk):** dragging could leave a card stuck on the cursor if WoW ended the drag when
    the screen refresh hid the card. Fix: the refresh never hides a card it's drawing, and a
    drag drops by itself as soon as the mouse button is up (Solitaire and Beecell).
  - **#8 (risk):** a save that loaded but then errored could break the window every session.
    Fix: a save that fails to load is reported once and thrown away (a half-loaded Honeycomb
    match too), and Solitaire/Beecell saves must have card ids 1–52 and number counters.
  - **#9 (risk):** Solitaire no longer writes the `StaticPopupDialogs` global (taint on
    Retail); a test checks no addon file does.
  - **#11 (Leah: match the Mac):** recycling doesn't run the stuck check; "no moves left"
    shows on the next draw or move after recycling past where it was first seen.
- #7 fixed with feature 11 (2026-11-26): `create()` split into helpers.
- **The rest, approved by Leah ("fix all", 2026-11-27). Fixed 2026-11-27, tested in game
  by Leah on Forever** (tests in `tests/smoke_leftovers.lua`):
  - **#14:** switching tabs closes Options (like Cancel) and the Statistics boxes.
  - **#15:** Honeycomb's idle minute only counts while Honeycomb is on screen; coming back
    on your turn starts a fresh minute.
  - **#16:** a running Solitaire or Beecell clock carries on after `/reload` (unless No
    Stress Mode is on).
  - **#13 (match the Mac):** a move up that also turns a card over pops "+10" (the move's
    own points; score unchanged); one Undo takes back a whole autocomplete run; Solitaire's
    autocomplete box says "Victory is guaranteed!".
  - **#12 (match the Mac):** Hint scores moves like the Mac's `evaluateImmediateMoves` /
    `collectHints` in both games (points per move, plus 80% of the best move after it;
    best first) and never suggests moving your last move straight back. One difference
    kept: a card that could go up onto several empty foundations is offered once, not
    once per foundation.
  - **#10:** a tab style is only used if WoW says it exists; otherwise plain button tabs.
  - **#17:** new tests: saves through WoW's saved-data text for both card games, Vegas
    bankroll through Undo, Restart and `/reload`, and tests for each fix above.
- That finishes review 3: #1–#9 and #11 were fixed earlier.

Found in game by Leah (2026-11-27, video `draggy.mov`), **built, tested in game by Leah on Forever**:
- **Dragged cards trail the mouse a little: tried a fix, dropped (Leah, 2026-11-27).** WoW
  draws a dragged card once per frame while the Mac draws the pointer at once, so the stack
  trails on quick moves. Drawing the stack up to two frames ahead of the pointer (from its
  speed) made the cards wobble; Leah found the old way better, so it was removed. Don't
  re-add pointer prediction.
- **A drag goes through a banner** (Leah's choice; WoW-only): in Solitaire and Beecell a
  drag while a banner shows closes it and carries on. A plain click still only closes the
  banner, like the Mac.

From code review 2, **also fixed 2026-11-27** (approved with the above):
- **#9:** the test fake now lists every WoW call it only pretends to have; a new one stops
  the tests until it's checked and added to `tests/wow_calls.lua`. It now measures text
  the way WoW's rules bar does (`GetUnboundedStringWidth`) and keeps frame heights.
- **#11:** the result box uses `POST_GAME_H`; two header comments rewrapped.

Built 2026-11-26 at Leah's request, **tested in game by Leah**:
- **Options: the colour name no longer clips into the game options.** Found in game by
  Leah: the chosen Background's name (for example "Royal Blue") sat at the end of the
  swatch row and ran into Solitaire's Draw Mode. Now it's on its own line under the
  swatches; Felt Vignette and View Stats moved down 20 pixels to make room, and the
  swatches sit 1 pixel closer so all eight stay clear of the right-hand column.
- **Pride: Leah's pink as a built-in Background colour.** It's the pink she made with
  Custom, read from her saved settings: RGB 255, 95, 229 (`#FF5FE5`). It's a swatch
  between Desert and Transparent. WoW-only: "Pride" in English, "Orgullo" in Spanish
  (`Locale/esES_wow.lua`, not the shared xlsx).
- **Every question shows inside the addon's window** (`UI/Confirm.lua`), not WoW's pop-up
  at the top of the screen. That covers Steal, Quit Match, Solitaire's New Game / Restart /
  "Start a new game?", Beecell's New Game, Reset Stats (all three) and Start Over.
  Leah's choices: all of them; the You Win! box look (dark box, gold title, OK and
  Cancel), centred over its window; the window behind is blocked until you answer;
  Escape is Cancel. The addon no longer touches WoW's shared `StaticPopup` at all (a test
  checks), which also removes one possible cause of "blocked action" warnings.

Found in game by Leah (2026-11-28, on Forever), **known issue: WoW's, not ours (confirmed)**:
- **Chat error after an addon's slash command.** Typing `/hcb` gave "attempt to perform
  arithmetic on a secret number value (execution tainted by 'Honeycomb')" in
  `ChatFrameEditBox.lua` `UpdateHeader`, with the chat box in whisper mode. The window
  still works.
- **Confirmed as WoW's (Leah, 2026-11-28):** the same error came from another addon's slash
  command (tainted by 'ForeverDungeonJournal'), with the chat box in **Guild** mode. So it's
  any addon's slash command, in any chat mode, not only whispering.
- **Cause:** WoW's chat box runs an addon's slash command, then measures its own header in
  the same go. Since 12.0, WoW hides some values from any code that addon code has touched,
  so the measuring fails and the error names the addon that ran last. Honeycomb's slash
  command only opens or closes the window. Forever runs on the same engine as Retail, so
  Retail probably does the same.
- **No fix from our side:** an addon can't undo this taint. Don't re-raise it. Workaround:
  open Honeycomb from WoW's addon menu button instead of `/hcb`.

## Notes

- Banners: 2 seconds each, one at a time, the same as the Mac. The first loading banner
  stays 3 seconds. Clicking closes one early. Manually Dismiss Banners in Options keeps
  them until clicked. No change planned.
