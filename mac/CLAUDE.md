# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Tools

Use the Context7 MCP server automatically for any question involving library or framework API usage, documentation, or version-specific behavior (e.g., SwiftUI). Don't wait to be asked — reach for it whenever current/accurate docs would help, instead of relying on training data.

## Commands

```bash
make build   # Compile (release), assemble Honeycomb.app bundle, codesign
make run     # build + open Honeycomb.app
make test    # Compile and run SoliBeeTests/
make clean   # Remove Honeycomb.app and .build/
```

`make build` is the only way to produce a runnable app — it compiles with `swift build -c release`, copies the binary and all resource files (images, audio, plist, icon) into `Honeycomb.app/Contents/`, and re-signs the bundle. Any new resource files added to the project root or `src/` must be manually added to the Makefile `cp` block.

Tests use a custom `TestRunner.swift` entry point (not XCTest) so the GUI `@main` is excluded from the test compile. Run individual tests by editing `TestRunner.swift` to call only the desired suite.

## Product rules (settled — every platform follows these)

Mac is the parity reference for Windows, Android and iOS (except Beekeeper, see below); the list below is what "correct" means when a port disagrees. Don't re-litigate these in reviews.

**Mobile (iOS + Android) — no betting, for app-store gambling rules**
- Video Poker/Blackjack are hard-locked free play (`isFreePlay` always true): no bets, credits, payouts, Rebuy, pay table, out-of-credits toast, or money stats rows. Klondike has no Vegas scoring.
- Help and picker text on mobile uses the betting-free `*_ios` localization keys (Video Poker/Blackjack help, Klondike rules + subtitle). Any new mobile-visible VP/BJ/Vegas text must avoid bet/credit/payout/jackpot wording.
- No Reset Stats button on mobile (desktop has it). Mobile Honeycomb stats omit the card-collection breakdown. Beecell 2-deck is desktop-only. Triple Play is hidden everywhere.

**Stats and streaks**
- Starting a new game (or changing mode) on a played, unwon game breaks the win streak. "Played" is remembered per deal (`movedThisDeal`) so Undo-to-start or Restart can't dodge it.
- Restarting a *won* game counts as a new game played (and in Vegas charges a fresh buy-in, keeping the winnings). Restarting an unwon game keeps its buy-in paid and rolls back in-game Vegas gains.
- Honeycomb: Quit Match or a new match while one is being played (incl. Sudden Death) is a loss and ends the win streak; Quit Match asks first ("Quit this match? It will count as a loss…").
- Klondike standard scoring: undo deducts the undone move's points again; a timed win gets −2/10 s then a 700,000 ÷ seconds bonus (no 30 s minimum). The Vegas bankroll starts at $0 each launch.
- Desktop Video Poker/Blackjack sessions reset credits each launch; the out-of-credits toast fires at ≤10 credits after a losing hand, once the result banner has gone.

**Game behaviour**
- Blackjack: dealer stands on all 17s and only draws while a player hand is live (not after every hand busts or a natural); dealer natural is checked at the deal; a natural pays 3:1 and only counts on an unsplit hand; one split per round, split Aces get one card.
- A settings change that deals a new game (Klondike draw mode/Vegas, Spider suits, Beecell decks) asks "Start a new game?" first when a game is in progress. Desktop Video Poker/Blackjack have no New Game/Restart (menu items/shortcuts disabled there; also during a Honeycomb match).
- Spider Autocomplete is offered only when simulating it finishes the game (capped at 1000 moves — the uncapped loop froze the app). Hint shows the "fill all empty columns" toast when that's the blocker. Hint ranks a move back to a board already seen since the last deal (from the undo history, up to 100 moves) below everything else, so it deals instead of going in circles.
- Klondike "no moves left": immediately once the deck can't be cycled; never while Vegas allows another pass; otherwise only after the player recycles past where it was first detected.
- Desktop timers keep running when the window is in the background; mobile pauses. Only Android saves a game in progress across launches (by decision — don't add it elsewhere). This covers the card games; Beekeeper is the exception below.

**Beekeeper (7th game, Windows first) — deliberate exceptions, Leah's decisions** (spec: `windows/009-beekeeper/spec.md`)
- Beekeeper saves its hive on desktop and restores it at launch.
- It earns while the app is closed, up to 3 days; nothing else in Honeycomb does. Pauses while the app is open are credited quietly; only reopening the app says "While you were away".
- Windows, not Mac, is the reference for Beekeeper's rules until a Mac version exists.
- No Undo, Hint, Restart, statistics or idle nudge. New Game asks "Start over?" only when there are bees to lose.
- Its money is "Beebits" in every language; no "-coin" names or ₿ sign (too close to crypto and gambling wording).

**Text** — every user-visible string goes through `tools/Honeycomb_Localization.xlsx` (English + Spanish) and `python3 tools/generate_localization.py`, which regenerates Mac/iOS, Windows and Android string files together. Help text must describe what the code actually does — update it with any rules change.

## Architecture

### Entry point and routing
`SoliBeeApp.swift` owns a single `@State private var coordinator = AppCoordinator()` and passes it into `AppRouterView`, which switches between the six game views (`GameView` / `BeecellView` / `SpiderView` / `VideoPokerView` / `BlackjackView` / `HoneycombView`) based on `coordinator.gameMode`. The coordinator is injected into the environment (`.environment(coordinator)`) so card views can read it.

### AppCoordinator (`src/ViewModels/AppCoordinator.swift`)
The single source of truth for which game is active. Holds all six ViewModels (`klondikeViewModel`, `beecellViewModel`, `spiderViewModel`, `videoPokerViewModel`, `blackjackViewModel`, `honeycombViewModel`) alive simultaneously — but note `AppRouterView`'s `switch` on `gameMode` (each case carrying its own `.id()`) fully unmounts/remounts the *View* on every switch; only the ViewModels themselves persist. Fields that are genuinely shared across every game — `isSoundEnabled`, `noStressMode`, `honeyMode`, `manuallyDismissBanners`, `hideHintButton` — are true single-field state via `SharedGameOptions` (`shared/Models/SharedGameOptions.swift`): one `@Observable` class instance that `AppCoordinator` and all six ViewModels hold the identical reference to (constructed once in `AppCoordinator.init()` and passed to each ViewModel's `sharedOptions:` init parameter), not six independently-synced copies. `AppCoordinator.isSoundEnabled` etc. are thin computed passthroughs (`get`/`set` forwarding to `sharedOptions.X`) kept only so every existing `coordinator.X`/`$coordinator.X` call site didn't need to change. A ViewModel reads/writes its own copy of these via `sharedOptions.X` directly — there's no `options.X` for them anymore, and no broadcast/sync step of any kind, since reading `coordinator.X` and `viewModel.sharedOptions.X` touch the literal same stored property. The one place this needs care: reacting to a change (e.g. Klondike/Beecell/Spider starting/stopping their timer when No Stress Mode toggles) must not run for *every* registered ViewModel — `SharedGameOptions.onNoStressModeChange` fires for the shared instance, so `AppCoordinator.init()` is the only place that registers a handler, and it dispatches to only the currently-active game's `reactToNoStressModeChange()` (see `SoliBeeTests/StatsRegressionTests.swift`'s `testBackgroundGameTimerDoesNotResumeFromAnotherGamesOptionsSync` for the regression this guards against — a naive per-ViewModel self-registration would spuriously resume a *backgrounded* game's stopped timer).

### Per-game structure (repeated for Klondike / Beecell / Spider)
Each game follows the same three-layer pattern:
- **Model**: `GameOptions` / `BeecellOptions` / `SpiderOptions` — `Codable` structs persisted as JSON to `UserDefaults` (`"solitaire_options"`, `"beecell_options"`, `"spider_options"`). Always use `decodeIfPresent ?? default` in `init(from:)` so new fields survive old saves without migration. Theme fields (felt color, card back, custom card colors, felt vignette, custom background) do **not** live here — see "App-wide theme" below. `isSoundEnabled`/`noStressMode`/`honeyMode`/`manuallyDismissBanners`/`hideHintButton` (where the game has that concept) don't live here either — see `SharedGameOptions` above.
- **ViewModel**: `GameViewModel` / `BeecellViewModel` / `SpiderViewModel` — `@Observable` classes, each holding a `public let sharedOptions: SharedGameOptions` (default-constructed for standalone/test use, or passed in by `AppCoordinator`). `options.didSet` saves options for that game's own (non-theme, non-shared) settings.
- **View**: `GameView` / `BeecellView` / `SpiderView` — owns the game board and an inline `OptionsView` / `BeecellOptionsView` / `SpiderOptionsView` sheet. Options sheets use local `@State` vars for every field (including the shared ones, seeded from `coordinator.X` rather than `viewModel.options.X`) so the sheet's Cancel button can still discard an in-progress edit; the OK handler pushes the shared fields through `coordinator.X = X` (this is what actually applies the edit, immediately and everywhere, since it's writing straight into `sharedOptions`) and folds the rest into an `updatedOpts` struct assigned to `viewModel.options`. Theme controls in the sheet's Themes sub-panel bind directly to `AppCoordinator` instead.

### App-wide theme (`AppCoordinator`)
`feltColor`, `cardBackTheme`, `customCardColors`, `showFeltVignette`, `customFeltRed`/`Green`/`Blue`, and `customBackgroundName` are live `@Observable` properties directly on `AppCoordinator` — a single shared value for the whole app, not per-game-mode and not synced via `NotificationCenter`. Each property's own `didSet` persists it to UserDefaults (`"global_felt_color"`, `"cardBackTheme"`, `"customCardColors"`, `"showFeltVignette"`, `"custom_felt_red"`/`"custom_felt_green"`/`"custom_felt_blue"`, `"custom_background_name"`). `AppCoordinator` is injected once at the app root (`.environment(coordinator)`) and read as a required (non-Optional) `@Environment(AppCoordinator.self)` everywhere it's needed, including inside each game's Options sheet (passed through as `@Bindable var coordinator: AppCoordinator`) so the Themes sub-panel can bind straight to it (`$coordinator.feltColor`, etc.) with no manual Optional-coalescing.

### Card rendering (`src/Views/CardView.swift`)
`CardView` reads the card-back theme from the `\.activeCardBackTheme` environment value. `CardCenterSuitView` draws the card center: Aces as a large suit symbol, J/Q/K as a script letter (Apple Chancery), numbered cards as pips. **Custom face card art** (`CustomFaceCardArtManager`) always takes priority for A/J/Q/K when an enabled entry exists. There is no dark mode — cards have one color scheme (the app's customization story is custom themes: felt color, card backs, card colors, face art).

### Custom art managers
`CustomCardBackManager`, `CustomFaceCardArtManager`, and `CustomBackgroundManager` are `@Observable` singletons (`shared`). They persist image files under `~/Library/Application Support/SoliBee/`, each in its own subfolder (`CardBacks/`, `FaceArt/`, `Backgrounds/` respectively) and store metadata in `UserDefaults`. Image caches (`imageCache`, `thumbnailCache`) are `@ObservationIgnored` to prevent SwiftUI from re-rendering all card views on every cache write. GIF card backs animate only on the stock pile (backgrounds are static images only). PNG encoding for imports is shared via `ImageEncoding.pngData(from:)`. All three managers' "is this asset referenced by a saved Theme" delete-safeguard checks go through `ThemeManager.themeReferencingCardBack(named:)` / `themeReferencingFaceArt(relativePath:)` / `themeReferencingBackground(named:)`.

### Adding a new app-wide theme field
1. Add the stored property to `AppCoordinator` with a `didSet` that persists it to UserDefaults, and load its initial value in `AppCoordinator.init()`.
2. Add it to `SoliBeeTheme` (with a sensible default so old saved themes still decode) if saved Theme presets should be able to reference/restore it, and update `AppCoordinator.applyTheme(_:)`.
3. Add a binding for it in each game's Options sheet's `ThemesOptionsView(...)` call (`$coordinator.<field>`) and revert it in that sheet's Cancel handler.

### Adding a new per-game (non-theme) option
1. If it's genuinely shared across most/all games (like `isSoundEnabled`/`noStressMode`/`hideHintButton`) rather than one-game-specific, add it to `SharedGameOptions` instead of any per-game Options struct (own UserDefaults key, `didSet` persists it) and add a computed passthrough for it on `AppCoordinator` (`get { sharedOptions.X } set { sharedOptions.X = newValue }`) so existing `coordinator.X` call sites keep working. Skip straight to step 3. One-game-specific fields (e.g. `drawMode`, `startingCredits`) go to step 2 instead; theme fields never go in either place.
2. Add the property to that one game's Options struct with a `decodeIfPresent ?? default` decoder line and a matching `CodingKeys` case.
3. For a per-game field: add `@State` + init seed + an `updatedOpts` assignment in that game's Options view, as usual. For a `SharedGameOptions` field with **no non-idempotent side effect on commit** (the common case — matches Sound/Honey Mode/Manually Dismiss Banners/Hide Hint Button): don't add local `@State` at all — bind its Toggle straight to `$coordinator.<field>` in the sheet's `content`, and add capture-in-`init`/revert-in-Cancel lines to `OptionsSheetShell.swift` itself (next to `originalIsSoundEnabled` and friends) so every sheet gets Cancel-to-discard for free, matching how the Themes sub-panel already works. For a `SharedGameOptions` field that **does** have a non-idempotent side effect when it changes (the one existing example: `noStressMode` triggers "deal a fresh hand" in Video Poker/Blackjack if toggled on mid-hand; Honeycomb instead locks it per match) — live-binding it would fire that side effect on every toggle flip during preview, including ones the player then cancels, which can't be undone. Keep that field locally buffered the old way (`@State` + init seed from `coordinator.<field>` + `coordinator.<field> = <field>` in `onOK`) instead of adding it to the shell.

### Banner/toast content pipeline
Honeycomb's in-game banner/toast messages (loading tips, achievement flavor text, idle nudges, etc.) are content-authored, not hand-coded. Source of truth is the **`BannerFlavorText`** sheet inside `tools/Honeycomb_Localization.xlsx` (columns: `Category, Trigger, Message, Type, Location, Spanish`) — the same workbook used for UI-chrome/help-text localization, so there's one file for translators to review, not two. (An earlier, now-retired version of this pipeline used a separate `Honeycomb_Fun_Messages.xlsx` workbook — deleted 2026-08-14 in favor of this merged sheet.)

To add messages to an **existing** trigger: append rows to the `BannerFlavorText` sheet with the exact same (Category, Trigger) text as the existing rows (must match byte-for-byte or it becomes a new entry), then run `python3 tools/generate_banner_catalog.py` (no args — defaults to the repo copy). This regenerates `shared/Honeycomb/Resources/HoneycombBannerCatalog.json` and rewrites `BannerID.swift`/`BannerId.cs` (Windows gets its own JSON copy since it can't reference the shared resource bundle). Never hand-edit any of those generated files — they're overwritten wholesale on every run.

To add a **brand new trigger**: just add the spreadsheet row with new trigger text and regenerate — IDs are auto-derived by slugifying `Category_Trigger` (see `slugify()` in the script), so the new enum case appears automatically in both `BannerID.swift` and `BannerId.cs`. The spreadsheet insert is separate from wiring the trigger into code — a new time-slot/event trigger still needs its condition-checking logic added at the call site (e.g. `loadingBannerID()` in `BannerCatalog.swift`/`BannerCatalog.cs`).

Rebuild + test both platforms after regenerating (`make build && make test` here; `dotnet build && dotnet test` on Windows).

### Honeycomb capture-rule parity vectors
`shared/Honeycomb/TestVectors/honeycomb_capture_vectors.json` holds ~800 board+placement cases with the exact outcome Mac's `HoneycombBoard` produces (owners, modifiers, flips, Same/Plus/Fallen Ace/combo flags). It's generated from the Swift engine by `SoliBeeTests/HoneycombGoldenVectorTests.swift` and replayed by Android (`HoneycombGoldenVectorTests.kt`) and Windows (`HoneycombGoldenVectorTests.cs`), so any port whose rules drift from Mac fails its own tests. After an **intentional** rules change on Mac, regenerate with `HONEYCOMB_REGEN_VECTORS=1 make test`, commit the JSON, then fix the other engines until their tests pass. Never hand-edit the JSON.

`honeycomb_ai_vectors.json` (same folder, same regen command, generated by `SoliBeeTests/HoneycombAIVectorTests.swift`) does the same for the AI: ~200 late-game positions with Medium's best capture count + full tie set and the Hard (5-ply) / Ultra Hard (6-ply) / Hint (5-ply) root minimax scores. The random tie-break and Easy's coin flip are deliberately not compared, and neither is the minimax tie *set* (alpha-beta bounds depend on each port's move ordering) — only the root score, which is ordering-independent. Any change to the AI's evaluation or search depth needs a regen + matching changes on Android/Windows.

Same pattern, same regen command: `shared/VideoPoker/TestVectors/videopoker_hand_vectors.json` (`VideoPokerVectorTests.swift` — hand name + payout per variant at 1 and 5 coins) and `shared/Honeycomb/TestVectors/honeycomb_card_database_vectors.json` (`HoneycombCardDatabaseVectorTests.swift` — card ids/names/stars/suits must match exactly; per-seed stat values legitimately differ by platform, see that file). Any new `TestVectors` folder under `shared/` must stay out of the app builds — `Package.swift` excludes each one explicitly and `ios/project.yml` excludes `**/TestVectors/**`.
