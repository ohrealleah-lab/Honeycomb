import Foundation
import Observation

@Observable
public final class GameViewModel {
    public var state: GameState
    private let gameTimer = GameTimer()

    // True single source of truth for isSoundEnabled/noStressMode/honeyMode/
    // manuallyDismissBanners/hideHintButton — same instance AppCoordinator and every
    // other game ViewModel hold. See SharedGameOptions.swift.
    public let sharedOptions: SharedGameOptions

    public var options: GameOptions {
        didSet {
            saveOptions()
            handleOptionsChanged(oldValue: oldValue)
        }
    }

    public var statistics: GameStatistics {
        didSet {
            saveStatistics()
        }
    }
    
    public var gamesWon: Int {
        get { statistics.gamesWon }
        set {
            var newStats = statistics
            newStats.gamesWon = newValue
            statistics = newStats
            UserDefaults.standard.set(newValue, forKey: "gamesWon")
        }
    }
    
    public var gamesPlayed: Int {
        get { statistics.gamesPlayed }
        set {
            var newStats = statistics
            newStats.gamesPlayed = newValue
            statistics = newStats
            UserDefaults.standard.set(newValue, forKey: "gamesPlayed")
        }
    }
    
    public var highScore: Int = 0 {
        didSet {
            if options.isVegasScoring {
                UserDefaults.standard.set(highScore, forKey: "highScoreVegas")
            } else {
                UserDefaults.standard.set(highScore, forKey: "highScore")
            }
        }
    }

    // Vegas bankroll — cumulative score within a session only; resets on app launch
    public var vegasBankroll: Int = 0
    private var vegasBankrollAtGameStart: Int = 0

    public func resetVegasBankroll() {
        vegasBankroll = 0
    }

    public var vegasBankrollString: String {
        let dollars = Double(vegasBankroll) / 100.0
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencySymbol = "$"
        formatter.maximumFractionDigits = 2
        return formatter.string(from: NSNumber(value: dollars)) ?? String(format: "$%.2f", dollars)
    }
    
    public var highScoreString: String {
        if options.isVegasScoring {
            let dollars = Double(highScore) / 100.0
            let formatter = NumberFormatter()
            formatter.numberStyle = .currency
            formatter.currencySymbol = "$"
            formatter.maximumFractionDigits = 2
            return formatter.string(from: NSNumber(value: dollars)) ?? String(format: "$%.2f", dollars)
        } else {
            return String(highScore)
        }
    }
    
    // Auto-complete status
    public var isAutocompleteAvailable: Bool = false
    public var isAutoplayRunning: Bool = false

    // FIFO queue of banner texts (milestones, loading flavor) — mirrors the Honeycomb
    // port's bannerQueue/enqueueBanner/advanceBannerQueue (shared/Honeycomb/
    // ViewModels/HoneycombViewModel.swift), generalized here since BannerCatalog
    // itself was never Honeycomb-specific in code, just physically colocated with it.
    private var bannerQueue: [String] = []
    public var flashBanner: String? { bannerQueue.first }
    public var flashBannerTrigger: Int = 0

    private func enqueueBanner(_ text: String) {
        bannerQueue.append(text)
        if bannerQueue.count == 1 {
            flashBannerTrigger += 1
        }
    }

    // Re-announces the banner at the head of the queue. Called when this game's board
    // (re)appears: a board that wasn't on screen when the trigger last changed (the
    // player switched games mid-banner) never showed that banner, so it was never
    // dismissed either — and every later banner for this game queued up behind it,
    // silently, for the rest of the session.
    public func replayCurrentBanner() {
        if !bannerQueue.isEmpty { flashBannerTrigger += 1 }
    }

    public func advanceBannerQueue() {
        guard !bannerQueue.isEmpty else { return }
        bannerQueue.removeFirst()
        if !bannerQueue.isEmpty {
            flashBannerTrigger += 1
        }
    }

    // Fires once, exactly on the win that crosses a threshold — not "gamesWon >=
    // threshold", which would fire on every subsequent win too.
    private func checkWinMilestones() {
        let thresholds: [(Int, BannerID)] = [
            (10, .milestonesPlayerReaches10TotalWins),
            (100, .milestonesPlayerReaches100TotalWins),
            (1000, .milestonesPlayerReaches1000TotalWins),
        ]
        for (threshold, id) in thresholds where statistics.gamesWon == threshold {
            if case .message(let text) = BannerCatalog.shared.fire(id) {
                enqueueBanner(text)
            }
        }
    }

    // Fires once per app session, the first time this game's view actually appears
    // (called from GameView's .onAppear — a "loading" banner belongs to a screen
    // transition, not a gameplay action, so switching to a game you haven't visited
    // yet this session fires it; switching back to one you have doesn't). Priority:
    // named holiday > time-of-day window > generic fallback pool, since at most one
    // should show per arrival. Mirrors the Honeycomb port's checkLoadingBanner/
    // loadingBannerID.
    private var hasFiredLoadingBannerThisSession = false

    public func checkLoadingBanner() {
        guard !hasFiredLoadingBannerThisSession else { return }
        hasFiredLoadingBannerThisSession = true
        if case .message(let text) = BannerCatalog.shared.fire(BannerCatalog.loadingBannerID()) {
            enqueueBanner(text)
        }
    }

    // Ambiance/Idle nudge: fires if a full minute passes with no move. Re-armed via a
    // generation-token so an already-scheduled check from before the last move sees a
    // mismatch and silently no-ops instead of firing late. Mirrors the Honeycomb port's
    // scheduleIdleCheck (shared/Honeycomb/ViewModels/HoneycombViewModel.swift) — called
    // from GameView's .onChange(of: viewModel.state.movesCount) and from startNewGame().
    private var idleCheckGeneration: Int = 0
    private static let idleToastDelay: TimeInterval = 60

    // A game switch counts as player activity: the game being left cancels its pending
    // idle nudge (it would otherwise fire off screen and pop up on return), and the
    // game being entered restarts its minute — see AppCoordinator.gameMode.
    public func cancelIdleActionCheck() {
        idleCheckGeneration += 1
    }

    public func scheduleIdleActionCheck() {
        idleCheckGeneration += 1
        let generation = idleCheckGeneration
        guard !UISound.isHeadlessMode else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.idleToastDelay) { [weak self] in
            guard let self, self.idleCheckGeneration == generation, !self.state.hasWon else { return }
            if case .message(let text) = BannerCatalog.shared.fire(.idleActionNoActionTakenForOneMinute) {
                self.enqueueBanner(text)
            }
        }
    }

    // Point Highlights: transient "+N"/"-N" popup over the card responsible for a score
    // change — not part of `state`/undo snapshots, same precedent as isAutoplayRunning.
    public var pointPopup: CardPointPopup? = nil
    private var pointPopupGeneration: Int = 0

    // Stuck / stock exhaustion
    public var isStuck: Bool = false
    public var isStockExhausted: Bool = false
    public var recycleCountAtStuck: Int? = nil

    // Tracks whether the player has drawn/recycled the stock at least once this game —
    // drives the idle "hint" nudge on the stock pile for a player who hasn't dealt yet.
    public var hasDrawnFromStockThisGame: Bool = false
    // The idle stock nudge only ever plays once per game, even if the player keeps
    // idling without drawing afterward.
    public var hasShownIdleStockHintThisGame: Bool = false
    // Increments on every startNewGame()/restartCurrentGame() so the View can reliably
    // re-arm the idle stock hint even when movesCount happens to stay at 0 across the
    // reset (e.g. clicking New Game again before making a single move).
    public private(set) var gameGeneration: Int = 0

    // Undo stack
    private var undoStack = UndoStack<GameState>()

    // Initial state for game replay
    private var initialState: GameState?
    
    public var canUndo: Bool {
        !undoStack.isEmpty && !state.hasWon
    }
    
    public var maxRecycles: Int? {
        if options.isVegasScoring {
            return state.drawMode == .drawThree ? 2 : 0
        }
        return nil
    }
    
    public var canRecycleStock: Bool {
        guard !state.waste.isEmpty else { return false }
        if let maxRec = maxRecycles {
            return state.recyclesCount < maxRec
        }
        return true
    }
    
    public var scoreString: String {
        if options.isVegasScoring {
            let dollars = Double(state.score) / 100.0
            let formatter = NumberFormatter()
            formatter.numberStyle = .currency
            formatter.currencySymbol = "$"
            formatter.maximumFractionDigits = 2
            return formatter.string(from: NSNumber(value: dollars)) ?? String(format: "$%.2f", dollars)
        } else {
            return String(state.score)
        }
    }
    

    private func saveOptions() {
        if let encoded = try? JSONEncoder().encode(options) {
            UserDefaults.standard.set(encoded, forKey: "solitaire_options")
        }
    }
    
    // Reacts to No Stress Mode toggling. Called only by AppCoordinator, and only for
    // whichever game is currently active (see AppCoordinator.init's
    // sharedOptions.onNoStressModeChange registration) — sharedOptions is one instance
    // shared by every game, so a naive per-ViewModel self-registration here would fire
    // for backgrounded games too, spuriously resuming a stopped timer on an abandoned
    // hand nobody is looking at (the exact bug this replaced, see git history:
    // testBackgroundGameTimerDoesNotResumeFromAnotherGamesOptionsSync).
    public func reactToNoStressModeChange() {
        // Toggling mid-game (either way) means this game's clock no longer covers the
        // whole game — see untimedThisGame.
        if state.movesCount > 0 && !state.hasWon { untimedThisGame = true }
        if effectiveTimed() {
            if state.movesCount > 0 && !state.hasWon {
                startTimerIfNeeded()
            }
        } else if state.isTimerActive {
            // Only reset elapsed time when we're actually stopping a running timer
            // (this game was the foreground one). A shared-option change (e.g. No
            // Stress Mode toggled elsewhere) can reach a backgrounded game whose timer
            // is already stopped — its saved elapsed time shouldn't be wiped just
            // because it received the update.
            stopTimer()
            state.timerSeconds = 0
        }
    }

    private func handleOptionsChanged(oldValue: GameOptions) {
        if options.isVegasScoring != oldValue.isVegasScoring {
            if options.isVegasScoring {
                if UserDefaults.standard.object(forKey: "highScoreVegas") != nil {
                    self.highScore = UserDefaults.standard.integer(forKey: "highScoreVegas")
                } else {
                    self.highScore = -5200
                }
                vegasBankroll = 0  // fresh bankroll when entering Vegas mode
            } else {
                self.highScore = UserDefaults.standard.integer(forKey: "highScore")
                vegasBankroll = 0
            }
            startNewGame(countAsNewGame: false)
        } else if options.drawMode != oldValue.drawMode && state.drawMode != options.drawMode {
            // iOS's Draw 1/Draw 3 picker only changes options.drawMode — the board reads
            // state.drawMode, which was otherwise only synced at launch, so the switch did
            // nothing until the app restarted. Deal a new game in the new mode, as Mac's
            // Options OK does (Mac sets state.drawMode itself first, so this is skipped).
            state.drawMode = options.drawMode
            startNewGame()
        }
    }
    
    private func saveStatistics() {
        if let encoded = try? JSONEncoder().encode(statistics) {
            UserDefaults.standard.set(encoded, forKey: "solitaire_statistics")
        }
    }
    
    public func playSound(named name: String) {
        UISound.play(named: name, enabled: sharedOptions.isSoundEnabled)
    }
    
    public func recordWin(timeInSeconds: Int) {
        var stats = statistics
        stats.gamesWon += 1
        stats.currentStreak += 1
        stats.longestStreak = max(stats.longestStreak, stats.currentStreak)
        // No Stress Mode wins arrive with timeInSeconds == 0 (the timer never runs), so
        // counting them here would silently deflate averageWinningTime — matches
        // Beecell's/Spider's recordWin, which guard the same way.
        if timeInSeconds > 0 {
            stats.winningGamesCount += 1
            stats.totalWinningTime += timeInSeconds
            if stats.shortestWinTime == 0 || timeInSeconds < stats.shortestWinTime {
                stats.shortestWinTime = timeInSeconds
            }
        }
        statistics = stats

        UserDefaults.standard.set(stats.gamesWon, forKey: "gamesWon")
        checkWinMilestones()
    }
    
    public init(state: GameState = GameState(), sharedOptions: SharedGameOptions = SharedGameOptions()) {
        self.state = state
        self.sharedOptions = sharedOptions
        if let data = UserDefaults.standard.data(forKey: "solitaire_options"),
           let decoded = try? JSONDecoder().decode(GameOptions.self, from: data) {
            self.options = decoded
        } else {
            self.options = GameOptions()
        }

        // Load statistics and synchronize with legacy keys
        let legacyWon = UserDefaults.standard.integer(forKey: "gamesWon")
        let legacyPlayed = UserDefaults.standard.integer(forKey: "gamesPlayed")
        if let data = UserDefaults.standard.data(forKey: "solitaire_statistics"),
           var decoded = try? JSONDecoder().decode(GameStatistics.self, from: data) {
            decoded.gamesPlayed = legacyPlayed
            decoded.gamesWon = legacyWon
            self.statistics = decoded
        } else {
            self.statistics = GameStatistics(gamesPlayed: legacyPlayed, gamesWon: legacyWon)
        }
        
        if self.options.isVegasScoring {
            if UserDefaults.standard.object(forKey: "highScoreVegas") != nil {
                self.highScore = UserDefaults.standard.integer(forKey: "highScoreVegas")
            } else {
                self.highScore = -5200
            }
        } else {
            self.highScore = UserDefaults.standard.integer(forKey: "highScore")
        }

        self.vegasBankroll = 0

        self.state.drawMode = self.options.drawMode
        startNewGame()
    }

    deinit {
        stopTimer()
    }

    // MARK: - Game Setup
    
    // `countAsNewGame: false` is for options-driven re-deals (e.g. toggling Vegas
    // Scoring) that reshuffle the board without the player actually finishing or
    // abandoning a game — those shouldn't count toward gamesPlayed or break a streak.
    public func startNewGame(countAsNewGame: Bool = true) {
        stopTimer()

        // Breaking the streak on an in-progress, unwon game must run unconditionally
        // (not just when countAsNewGame) — otherwise toggling an option like Vegas
        // Scoring mid-game (countAsNewGame: false) discards the current deal for a
        // fresh one while dodging the loss, letting a losing streak be preserved
        // indefinitely just by flipping an option back and forth. Matches the Windows
        // port's InitializeGame, which checks this unconditionally at the top.
        if (state.movesCount > 0 || movedThisDeal) && !state.hasWon {
            var stats = statistics
            stats.currentStreak = 0
            statistics = stats
        }
        movedThisDeal = false

        if countAsNewGame {
            // gamesPlayed increments below at the start of every deal (not once per
            // session like Honeycomb's own gamesPlayed, which only increments at
            // match end) — checking it here, before that increment, is this game's
            // equivalent of "is this the very first deal ever."
            if statistics.gamesPlayed == 0, case .message(let text) = BannerCatalog.shared.fire(.milestonesFirstLaunchEver) {
                enqueueBanner(text)
            }

            gamesPlayed += 1
        }
        // countAsNewGame == false is an options-driven re-deal (toggling Vegas). It needs no
        // bankroll adjustment here: handleOptionsChanged already zeroed the bankroll, so the
        // deal below charges the fresh Vegas buy-in (or none when leaving Vegas) exactly once.
        // (A "refund" used to run here, but the aborted layout was a standard game that never
        // paid a buy-in, so it just cancelled the new game's buy-in.)

        undoStack.removeAll()
        playSound(named: "shuffle")
        
        // 1. Create a 52-card deck
        var deck: [Card] = []
        for suit in Card.Suit.allCases {
            for rank in 1...13 {
                deck.append(Card(suit: suit, rank: rank, faceUp: false))
            }
        }
        
        // 2. Shuffle deck
        GameDice.shuffle(&deck)
        
        // 3. Deal Tableau (7 columns)
        var tableau: [Pile] = []
        var deckIndex = 0
        for i in 0..<7 {
            var cards: [Card] = []
            for j in 0...i {
                var card = deck[deckIndex]
                deckIndex += 1
                if j == i {
                    card.faceUp = true
                }
                cards.append(card)
            }
            tableau.append(Pile(id: "tableau_\(i)", type: .tableau, cards: cards))
        }
        
        // 4. Place remainder in Stock
        var stockCards: [Card] = []
        while deckIndex < deck.count {
            stockCards.append(deck[deckIndex])
            deckIndex += 1
        }
        let stock = Pile(id: "stock", type: .stock, cards: stockCards)
        
        // 5. Initialize Piles
        let waste = Pile(id: "waste", type: .waste, cards: [])
        let foundationSuits: [Card.Suit] = [.spades, .clubs, .diamonds, .hearts]
        let foundations = foundationSuits.map { suit in
            Pile(id: "foundation_\(suit.rawValue)", type: .foundation, cards: [])
        }
        
        // 6. Set State
        let initialScore = options.isVegasScoring ? -5200 : 0
        if options.isVegasScoring {
            // Every New Game charges the full buy-in, even back-to-back re-rolls with no
            // moves made — matches the Windows port, which never refunds an abandoned deal.
            vegasBankroll += initialScore
            vegasBankrollAtGameStart = vegasBankroll
        }
        state = GameState(
            stock: stock,
            waste: waste,
            foundations: foundations,
            tableau: tableau,
            score: initialScore,
            movesCount: 0,
            timerSeconds: 0,
            isTimerActive: false,
            drawMode: state.drawMode,
            hasWon: false,
            recyclesCount: 0
        )
        
        isAutocompleteAvailable = false
        isAutoplayRunning = false
        untimedThisGame = false
        isStuck = false
        isStockExhausted = false
        recycleCountAtStuck = nil
        hasDrawnFromStockThisGame = false
        hasShownIdleStockHintThisGame = false
        gameGeneration += 1
        initialState = state
        clearHint()
        clearKeyboardCursor()
        scheduleIdleActionCheck()
    }

    public func restartCurrentGame() {
        guard let initial = initialState else { return }
        stopTimer()
        undoStack.removeAll()
        // A won game is over, so replaying its deal is a new game on the same deal: it
        // counts as played. Otherwise re-winning it adds another win (and streak) with no
        // game played, and repeating that pushes the win rate past 100%.
        // In Vegas that also means a fresh buy-in, and the won game's winnings are kept
        // rather than rolled back below.
        if state.hasWon {
            movedThisDeal = false // a fresh playthrough of the won deal
            gamesPlayed += 1
            if options.isVegasScoring {
                vegasBankroll += -5200
                vegasBankrollAtGameStart = vegasBankroll
            }
        } else if options.isVegasScoring {
            // Restore bankroll to pre-game value — restart replays the same deal, no re-deal charge
            vegasBankroll = vegasBankrollAtGameStart
        }
        state = initial
        isAutocompleteAvailable = false
        isAutoplayRunning = false
        untimedThisGame = false
        isStuck = false
        isStockExhausted = false
        recycleCountAtStuck = nil
        hasDrawnFromStockThisGame = false
        hasShownIdleStockHintThisGame = false
        gameGeneration += 1
        clearHint()
        clearKeyboardCursor()
        scheduleIdleActionCheck()
    }

    // MARK: - Core Interactions
    
    public func drawCard() {
        if state.stock.isEmpty {
            // Recycling and drawing are two separate clicks — matching the Windows port
            // and this same view model's own keyboard Space-bar path just below, neither
            // of which draws through immediately after a recycle.
            guard canRecycleStock else { return }
            recycleStock()
            return
        }

        // Drawing changes what's on top of waste — an active hint may reference a card
        // that's about to be buried. Matches moveCards/undoLastAction/startNewGame's own
        // unconditional clearHint() for the same reason (board state changed under the hint).
        clearHint()

        saveStateForUndo()
        hasDrawnFromStockThisGame = true

        startTimerIfNeeded()
        
        let count = state.drawMode == .drawOne ? 1 : min(3, state.stock.cards.count)
        var drawn: [Card] = []
        
        for _ in 0..<count {
            if var card = state.stock.cards.popLast() {
                card.faceUp = true
                drawn.append(card)
            }
        }
        
        // Drawn cards go on the waste pile
        state.waste.cards.append(contentsOf: drawn)
        state.wasteDisplayCount = drawn.count

        state.movesCount += 1

        checkAutocompleteState()
        checkStuckState()
    }

    public func recycleStock() {
        guard state.stock.isEmpty && !state.waste.isEmpty else { return }
        guard canRecycleStock else { return }

        // Recycling empties waste entirely — an active hint may reference a card that's
        // about to disappear from view. See drawCard()'s clearHint() for the same reason.
        clearHint()

        saveStateForUndo()
        state.recyclesCount += 1
        playSound(named: "shuffle")
        
        let recycled = state.waste.cards.map { card in
            var c = card
            c.faceUp = false
            return c
        }.reversed()
        
        state.stock.cards = Array(recycled)
        state.waste.cards.removeAll()
        state.wasteDisplayCount = 0
        state.movesCount += 1
        hasDrawnFromStockThisGame = true
    }
    
    // MARK: - Move Validation & Execution
    
    public func isValidMove(cards: [Card], to targetPile: Pile) -> Bool {
        guard let firstCard = cards.first else { return false }

        // A multi-card drag must itself be a valid descending-alternating-color run, not
        // just have its first card line up with the target — matches Beecell's own
        // isValidMove (shared/Beecell/ViewModels/BeecellViewModel.swift) and the Windows
        // port's CanMoveCard, which both validate the whole array natively. hasValidMoves
        // and the Hint search used to re-derive this same loop themselves before calling
        // in here; now they can just pass any candidate slice and trust this check.
        if cards.count > 1 {
            for i in 0..<(cards.count - 1) {
                if cards[i].rank != cards[i+1].rank + 1 || cards[i].isRed == cards[i+1].isRed {
                    return false
                }
            }
        }

        switch targetPile.type {
        case .tableau:
            if targetPile.isEmpty {
                return firstCard.rank == 13 // Only Kings
            } else {
                guard let topCard = targetPile.topCard else { return false }
                return firstCard.rank == topCard.rank - 1 && firstCard.isRed != topCard.isRed
            }
        case .foundation:
            // Foundations can only accept a single card at a time
            guard cards.count == 1 else { return false }

            // Foundations aren't suit-locked to a fixed slot — any empty foundation can
            // start with any suit's Ace (whichever slot the player picks), and from then
            // on it's locked to whatever suit its own top card actually is.
            if targetPile.isEmpty {
                return firstCard.rank == 1 // Only an Ace can start an empty foundation
            } else {
                guard let topCard = targetPile.topCard else { return false }
                return firstCard.suit == topCard.suit && firstCard.rank == topCard.rank + 1
            }
        case .stock, .waste, .freeCell:
            return false
        }
    }
    
    public func moveCards(_ cards: [Card], from sourcePile: Pile, to targetPile: Pile) {
        guard isValidMove(cards: cards, to: targetPile) else { return }
        // Any move can change which card is actually on top of a pile — an active hint
        // (still showing, not yet auto-cleared) may reference a card that's no longer
        // that pile's accessible top card once this move lands, e.g. a card that used
        // to be a valid hint target getting buried by a different card the player just
        // placed on top of it. Matches undoLastAction/startNewGame's own unconditional
        // clearHint() for the same reason (board state changed under the hint).
        clearHint()
        lastMoveSourceId = sourcePile.id
        lastMoveTargetId = targetPile.id
        saveStateForUndo()
        startTimerIfNeeded()
        playSound(named: "snap")

        // Remove cards from source
        let cardIDs = Set(cards.map { $0.id })
        var revealedFaceDownCard = false
        var revealedCardId: UUID? = nil

        if sourcePile.type == .stock {
            state.stock.cards.removeAll { cardIDs.contains($0.id) }
        } else if sourcePile.type == .waste {
            state.waste.cards.removeAll { cardIDs.contains($0.id) }
            state.wasteDisplayCount = max(0, state.wasteDisplayCount - cardIDs.count)
            // If the current batch is fully played but older waste cards remain,
            // re-expose the previous layer so they are visible and playable.
            if state.wasteDisplayCount == 0 && !state.waste.cards.isEmpty {
                state.wasteDisplayCount = state.drawMode == .drawOne ? 1 : min(3, state.waste.cards.count)
            }
        } else if sourcePile.type == .tableau {
            if let idx = state.tableau.firstIndex(where: { $0.id == sourcePile.id }) {
                state.tableau[idx].cards.removeAll { cardIDs.contains($0.id) }

                // Auto-flip next card if face down
                if !state.tableau[idx].cards.isEmpty && !state.tableau[idx].cards.last!.faceUp {
                    state.tableau[idx].cards[state.tableau[idx].cards.count - 1].faceUp = true
                    revealedFaceDownCard = true
                    revealedCardId = state.tableau[idx].cards.last!.id
                }
            }
        } else if sourcePile.type == .foundation {
            if let idx = state.foundations.firstIndex(where: { $0.id == sourcePile.id }) {
                state.foundations[idx].cards.removeAll { cardIDs.contains($0.id) }
            }
        }

        // Add to target
        if targetPile.type == .tableau {
            if let idx = state.tableau.firstIndex(where: { $0.id == targetPile.id }) {
                state.tableau[idx].cards.append(contentsOf: cards)
            }
        } else if targetPile.type == .foundation {
            if let idx = state.foundations.firstIndex(where: { $0.id == targetPile.id }) {
                state.foundations[idx].cards.append(contentsOf: cards)
            }
        }

        // Score adjustments
        adjustScore(from: sourcePile.type, to: targetPile.type, revealedFaceDownCard: revealedFaceDownCard)
        updatePointPopup(anchorCard: cards.last, source: sourcePile.type, target: targetPile.type,
                         revealedFaceDownCard: revealedFaceDownCard, revealedCardId: revealedCardId)

        state.movesCount += 1
        checkWinState()
        checkAutocompleteState()
        checkStuckState()
    }
    
    public func doubleClickMoveToFoundation(card: Card, from sourcePile: Pile) {
        guard sourcePile.topCard?.id == card.id else { return }
        // Match the drag-start convention: any direct mouse move relinquishes keyboard
        // focus/selection so a stale cached cardIndex can't outlive the pile it pointed
        // into if this move shrinks it.
        clearKeyboardCursor()

        for foundation in state.foundations {
            if isValidMove(cards: [card], to: foundation) {
                moveCards([card], from: sourcePile, to: foundation)
                break
            }
        }
    }
    
    private func adjustScore(from source: Pile.PileType, to target: Pile.PileType, revealedFaceDownCard: Bool = false) {
        if options.isVegasScoring {
            // Excludes source == .foundation so relocating a card between foundations (e.g.
            // reorganizing which foundation slot holds which suit's Ace) nets zero score
            // either way — otherwise a lone Ace shuffled between two empty foundations
            // would earn +500 every single move, forever, for free.
            if target == .foundation && source != .foundation {
                state.score += 500
                vegasBankroll += 500
            } else if source == .foundation && target == .tableau {
                state.score -= 500
                vegasBankroll -= 500
            }
        } else {
            if target == .foundation && source != .foundation {
                state.score += 10
            } else if (source == .stock || source == .waste) && target == .tableau {
                state.score += 5
            } else if source == .foundation && target == .tableau {
                state.score -= 15
            }
            if revealedFaceDownCard {
                state.score += 5
            }
        }
    }

    // Point Highlights: mirrors adjustScore's branching (move-type events take
    // precedence over the reveal-only case, since a single moveCards call can trigger
    // both — e.g. a tableau→foundation move that also reveals the card underneath —
    // and the popup's one slot can only show one at a time; the moved card's own event
    // is the more relevant one to show).
    private func updatePointPopup(anchorCard: Card?, source: Pile.PileType, target: Pile.PileType, revealedFaceDownCard: Bool, revealedCardId: UUID?) {
        guard sharedOptions.honeyMode, !isAutoplayRunning else { return }
        let popup: CardPointPopup?
        if options.isVegasScoring {
            if target == .foundation, source != .foundation, let anchorCard {
                popup = CardPointPopup(cardId: anchorCard.id, displayText: Self.currencyString(cents: 500), isPositive: true)
            } else if source == .foundation && target == .tableau, let anchorCard {
                popup = CardPointPopup(cardId: anchorCard.id, displayText: Self.currencyString(cents: -500), isPositive: false)
            } else {
                popup = nil
            }
        } else {
            if target == .foundation, source != .foundation, let anchorCard {
                popup = CardPointPopup(cardId: anchorCard.id, displayText: "+10", isPositive: true)
            } else if (source == .stock || source == .waste) && target == .tableau, let anchorCard {
                popup = CardPointPopup(cardId: anchorCard.id, displayText: "+5", isPositive: true)
            } else if source == .foundation && target == .tableau, let anchorCard {
                popup = CardPointPopup(cardId: anchorCard.id, displayText: "-15", isPositive: false)
            } else if revealedFaceDownCard, let revealedCardId {
                popup = CardPointPopup(cardId: revealedCardId, displayText: "+5", isPositive: true)
            } else {
                popup = nil
            }
        }
        guard let popup else { return }
        pointPopupGeneration += 1
        let generation = pointPopupGeneration
        pointPopup = popup
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
            guard let self, self.pointPopupGeneration == generation else { return }
            self.pointPopup = nil
        }
    }

    // Point Highlights only ever deals in whole-dollar amounts (±$5 today), so this
    // skips cents entirely rather than always showing "+$5.00".
    private static func currencyString(cents: Int) -> String {
        let dollars = Int(cents / 100)
        return dollars >= 0 ? "+$\(dollars)" : "-$\(abs(dollars))"
    }

    // MARK: - Timer Handling

    // `isTimed` has no UI control anymore (the old "Timed Game" toggle was replaced by
    // No Stress Mode) so it's intentionally not consulted here — honoring a persisted
    // `false` from before that change would permanently strand upgrading users with no
    // way to turn the timer back on.
    private func effectiveTimed() -> Bool {
        !sharedOptions.noStressMode
    }

    // True once any part of this game was played with No Stress Mode on (a move made
    // while it was on, or it toggled mid-game). Turning it on zeroes the timer and
    // turning it off restarts it from there, so without this a player could play most of
    // a game untimed, switch No Stress off before the last move, and record a
    // few-second Best Time — plus, in standard scoring, a six-figure 700,000/seconds
    // time bonus. Such a win still counts; it just records no time and earns no bonus,
    // the same as a win played entirely in No Stress Mode. Reset each deal/restart.
    private var untimedThisGame = false

    public func startTimerIfNeeded() {
        guard effectiveTimed() else {
            // Called on every move — a move made with No Stress on taints this game's time.
            untimedThisGame = true
            return
        }
        gameTimer.start(
            isActive: { state.isTimerActive },
            setActive: { state.isTimerActive = $0 },
            tick: { [weak self] in self?.state.timerSeconds += 1 }
        )
    }

    public func stopTimer() {
        gameTimer.stop(setActive: { state.isTimerActive = $0 })
    }

    // MARK: - Victory Verification

    public func checkWinState() {
        // Game is won when all 4 foundations have 13 cards (total 52 cards)
        let totalFoundationCards = state.foundations.reduce(0) { $0 + $1.cards.count }
        if WinDetection.hasWon(foundationCardCount: totalFoundationCards, totalCards: 52, alreadyWon: state.hasWon) {
            state.hasWon = true
            stopTimer()
            let recordedTime = untimedThisGame ? 0 : state.timerSeconds
            recordWin(timeInSeconds: recordedTime)
            playSound(named: "victory")
            if !options.isVegasScoring && recordedTime > 0 {
                // Standard-mode time scoring (Microsoft Solitaire rules), applied once on win:
                // deduct 2 points for every 10 seconds elapsed (floored at 0, matching the
                // Windows port), then add the 700,000 / seconds bonus.
                state.score = max(0, state.score - 2 * (recordedTime / 10))
                state.score += 700000 / recordedTime
            }
            if state.score > highScore {
                highScore = state.score
            }
        }
    }
    
    // MARK: - Autocomplete & Hints Check
    
    public func checkAutocompleteState() {
        // Autocomplete is available when:
        // 1. Stock and Waste piles are empty
        // 2. All cards in Tableau columns are faceUp (no faceDown cards)
        let stockEmpty = state.stock.isEmpty
        let wasteEmpty = state.waste.isEmpty
        
        let allTableauFaceUp = state.tableau.allSatisfy { pile in
            pile.cards.allSatisfy { $0.faceUp }
        }
        
        let allCardsCount = state.tableau.reduce(0) { $0 + $1.cards.count } +
                             state.foundations.reduce(0) { $0 + $1.cards.count }
        
        isAutocompleteAvailable = stockEmpty && wasteEmpty && allTableauFaceUp && allCardsCount == 52 && !state.hasWon
    }
    
    // MARK: - Stuck Detection

    // Simulates drawing a stock all the way through in `state.drawMode`-sized batches
    // (mirrors drawCard()'s popLast()-per-card, append-in-pop-order behavior exactly),
    // recording every card that becomes the top of waste along the way. In Draw Three
    // this is NOT every card: within each batch of 3, only the last card popped (the one
    // that ends up on top of that batch's contribution) ever becomes visible/selectable —
    // the other two are only ever seen fanned out behind it. Returns the resulting waste
    // pile too, so a caller can chain a simulated recycle afterward.
    private func simulateDrawThrough(stock: [Card], waste: [Card]) -> (waste: [Card], reachable: [Card]) {
        let batchSize = state.drawMode == .drawOne ? 1 : 3
        var simStock = stock
        var simWaste = waste
        var reachable: [Card] = []
        while !simStock.isEmpty {
            let take = min(batchSize, simStock.count)
            var drawn: [Card] = []
            for _ in 0..<take {
                if let c = simStock.popLast() { drawn.append(c) }
            }
            simWaste.append(contentsOf: drawn)
            if let top = simWaste.last { reachable.append(top) }
        }
        return (simWaste, reachable)
    }

    // Cards reachable by continuing to draw the current stock, no recycle needed.
    private func hasPlayableStockCard() -> Bool {
        let targets: [Pile] = state.foundations + state.tableau
        let (_, reachable) = simulateDrawThrough(stock: state.stock.cards, waste: state.waste.cards)
        return reachable.contains { card in targets.contains { isValidMove(cards: [card], to: $0) } }
    }

    // Cards reachable only by recycling the waste back into the stock and drawing again.
    // Recycling reverses the ENTIRE waste pile, not per-batch, so a full draw-through
    // followed by one recycle is its own inverse (reverse(reverse(x)) == x) — it exactly
    // reconstructs the pre-draw stock order. That means a second recycle would rediscover
    // nothing new, so simulating a single recycle+redraw here is always sufficient.
    private func hasPlayableWasteCard() -> Bool {
        guard canRecycleStock else { return false }
        let targets: [Pile] = state.foundations + state.tableau
        let (finalWaste, _) = simulateDrawThrough(stock: state.stock.cards, waste: state.waste.cards)
        let (_, reachable) = simulateDrawThrough(stock: Array(finalWaste.reversed()), waste: [])
        return reachable.contains { card in targets.contains { isValidMove(cards: [card], to: $0) } }
    }

    private func hasValidMoves() -> Bool {
        // Only count moves that make real progress; pure tableau reorganization of fully
        // face-up columns (e.g. kings shuffling between empty slots) cannot advance the
        // game and must not prevent stuck detection.
        let allSources: [Pile] = (state.waste.topCard != nil ? [state.waste] : []) + state.tableau
        let targets: [Pile] = state.foundations + state.tableau

        for source in allSources {
            guard let topCard = source.topCard else { continue }
            for target in targets where target.id != source.id {
                if isValidMove(cards: [topCard], to: target),
                   isProgressiveMove(cards: [topCard], source: source, target: target) {
                    return true
                }
            }
            // Try multi-card tableau sequences
            if source.type == .tableau {
                guard let colIdx = state.tableau.firstIndex(where: { $0.id == source.id }) else { continue }
                let col = state.tableau[colIdx]
                for startIdx in 0..<col.cards.count where col.cards[startIdx].faceUp {
                    let seq = Array(col.cards[startIdx...])
                    for target in state.tableau where target.id != source.id {
                        if isValidMove(cards: seq, to: target),
                           isProgressiveMove(cards: seq, source: source, target: target) {
                            return true
                        }
                    }
                }
            }
        }

        // No board move exists. The game is only un-stuck if a card still waiting in the
        // stock, or (if a fresh pass is still allowed) buried in the waste, can actually
        // be played — merely having cards left in the stock is not enough.
        if hasPlayableStockCard() { return true }
        if canRecycleStock && hasPlayableWasteCard() { return true }
        return false
    }

    // A move is progressive if it advances toward the win condition:
    // - Moving to a foundation pile, OR
    // - Placing the waste top card onto the tableau (it's a new card entering play), OR
    // - Revealing a face-down card in the source tableau column, OR
    // - Fully clearing a tableau column onto a NON-empty target, creating a genuinely
    //   new empty column, OR
    // - Exposing an already-face-up card that can immediately move to a foundation
    //   (it was blocked, not hidden, but freeing it is still real progress).
    // Pure tableau-to-tableau reorganization that does none of the above is not progressive.
    private func isProgressiveMove(cards: [Card], source: Pile, target: Pile) -> Bool {
        if target.type == .foundation { return true }
        if source.type == .waste { return true }
        if source.type == .tableau {
            guard let colIdx = state.tableau.firstIndex(where: { $0.id == source.id }) else { return false }
            let col = state.tableau[colIdx]
            let remainingCount = col.cards.count - cards.count
            if remainingCount == 0 {
                // Only a King-led run can move onto an empty target, so if the target is
                // ALSO empty this just relocates that King from one empty column to
                // another — net zero progress (and, left unguarded, a move that's always
                // available whenever a lone King and an empty column coexist, which would
                // make the game seem never stuck). Only count it as progress when the
                // target was occupied, so a genuinely new empty column is created.
                return !target.isEmpty
            }
            let exposedCard = col.cards[remainingCount - 1]
            if !exposedCard.faceUp { return true }
            if state.foundations.contains(where: { isValidMove(cards: [exposedCard], to: $0) }) {
                return true
            }
        }
        return false
    }

    public func checkStuckState() {
        guard !state.hasWon && !isAutocompleteAvailable else {
            isStuck = false
            isStockExhausted = false
            recycleCountAtStuck = nil
            return
        }
        isStockExhausted = state.stock.isEmpty && !canRecycleStock
        
        let hasMoves = hasValidMoves()
        if hasMoves {
            isStuck = false
            recycleCountAtStuck = nil
        } else {
            if isStockExhausted {
                isStuck = true
            } else if options.isVegasScoring {
                isStuck = false
            } else {
                if recycleCountAtStuck == nil {
                    recycleCountAtStuck = state.recyclesCount
                }
                
                if let stuckAt = recycleCountAtStuck, state.recyclesCount > stuckAt {
                    isStuck = true
                } else {
                    isStuck = false
                }
            }
        }
    }

    // MARK: - Hints & Autocomplete Execution

    public struct HintMove: Equatable {
        public let card: Card
        public let sourcePileId: String
        public let targetPileId: String
        public let description: String
    }

    public var activeHint: HintMove? = nil
    private var hintClearTask: DispatchWorkItem?
    private var hintQueue: [HintMove] = []
    private var hintQueueIndex: Int = 0
    private var lastMoveSourceId: String? = nil
    private var lastMoveTargetId: String? = nil

    @discardableResult
    public func findHint() -> Bool {
        hintClearTask?.cancel()
        return HintCycling.findHint(
            activeHint: &activeHint,
            hintQueue: &hintQueue,
            hintQueueIndex: &hintQueueIndex,
            collectHints: collectHints,
            label: { labeled($0, index: $1, total: $2) },
            noHintFallback: {
                HintMove(card: Card(suit: .spades, rank: 1, faceUp: false),
                    sourcePileId: "", targetPileId: "", description: "No such luck, friend! Try a new game!")
            },
            scheduleClear: scheduleHintClear
        )
    }

    private func labeled(_ hint: HintMove, index: Int, total: Int) -> HintMove {
        let prefix = total > 1 ? "[\(index + 1)/\(total)] " : ""
        return HintMove(card: hint.card, sourcePileId: hint.sourcePileId,
            targetPileId: hint.targetPileId, description: prefix + hint.description)
    }

    public var debugBannerRequest: DebugBannerKind? = nil

    private func isSafeFoundationMove(card: Card) -> Bool {
        if card.rank <= 2 { return true }
        let isRed = card.suit == .hearts || card.suit == .diamonds
        let reqRank = card.rank - 1
        var safeCount = 0
        for foundation in state.foundations {
            if let top = foundation.topCard {
                let topIsRed = top.suit == .hearts || top.suit == .diamonds
                if topIsRed != isRed && top.rank >= reqRank {
                    safeCount += 1
                }
            }
        }
        return safeCount == 2
    }

    /// This card can go up to a foundation right now without ever being missed.
    private func canSafelyGoUp(_ card: Card) -> Bool {
        isSafeFoundationMove(card: card) && state.foundations.contains { isValidMove(cards: [card], to: $0) }
    }

    /// A column move for a card that can safely go up instead: kept in the list, but it
    /// never comes before sending the card up (Leah, 2026-12-12).
    private static let parkInsteadOfUpScore = 10

    private func evaluateImmediateMoves(depth: Int = 0) -> [(HintMove, Int)] {
        var scored: [(HintMove, Int)] = []

        // Foundation moves
        if let topWaste = state.waste.topCard {
            for foundation in state.foundations where isValidMove(cards: [topWaste], to: foundation) {
                let score = isSafeFoundationMove(card: topWaste) ? 1000 : 200
                scored.append((HintMove(card: topWaste, sourcePileId: state.waste.id, targetPileId: foundation.id,
                    description: "Move \(topWaste.rankString)\(topWaste.suit.symbol) from Waste to Foundation."), score))
            }
        }
        for col in state.tableau {
            guard let top = col.topCard else { continue }
            for foundation in state.foundations where isValidMove(cards: [top], to: foundation) {
                let score = isSafeFoundationMove(card: top) ? 1000 : 200
                scored.append((HintMove(card: top, sourcePileId: col.id, targetPileId: foundation.id,
                    description: "Move \(top.rankString)\(top.suit.symbol) to Foundation."), score))
            }
        }

        // Waste to tableau
        if let topWaste = state.waste.topCard {
            let score = canSafelyGoUp(topWaste) ? Self.parkInsteadOfUpScore : 300
            for targetCol in state.tableau where isValidMove(cards: [topWaste], to: targetCol) {
                scored.append((HintMove(card: topWaste, sourcePileId: state.waste.id, targetPileId: targetCol.id,
                    description: "Move \(topWaste.rankString)\(topWaste.suit.symbol) from Waste to Tableau."), score))
            }
        }

        // Tableau-to-tableau — tries every sub-run starting position within the face-up
        // portion of the column (matching hasValidMoves()'s search exactly), not just the
        // entire face-up run. Without this, a board whose only progressive move is a
        // partial sub-run (e.g. peeling off the bottom few cards of a run to expose a
        // card mid-column) would show no hint at all, even though hasValidMoves() — which
        // does check every sub-run — correctly knows a move exists.
        for col in state.tableau {
            guard let firstFaceUpIdx = col.cards.firstIndex(where: { $0.faceUp }) else { continue }
            for startIdx in firstFaceUpIdx..<col.cards.count {
                let dragStack = Array(col.cards[startIdx...])
                let goesUpInstead = dragStack.count == 1 && canSafelyGoUp(dragStack[0])

                for targetCol in state.tableau where targetCol.id != col.id && isValidMove(cards: dragStack, to: targetCol) {
                    guard isProgressiveMove(cards: dragStack, source: col, target: targetCol) else { continue }

                    let emptiesColumn = (startIdx == 0)
                    let revealsHidden = (startIdx == firstFaceUpIdx && firstFaceUpIdx > 0)
                    let vacateBonus = emptiesColumn ? 250 : 0
                    
                    if revealsHidden {
                        let faceDownCount = firstFaceUpIdx
                        // The move only ever flips the single new top card, regardless of
                        // how many face-down cards sit below it — faceDownCount here is
                        // just the depth-weighted score bonus, not how many actually flip.
                        let label = "Reveal 1 face-down card."
                        scored.append((HintMove(card: dragStack.first!, sourcePileId: col.id, targetPileId: targetCol.id,
                            description: "Move \(dragStack.first!.rankString)\(dragStack.first!.suit.symbol) — \(label)"), goesUpInstead ? Self.parkInsteadOfUpScore : 500 + faceDownCount * 150 + vacateBonus))
                    } else if !targetCol.isEmpty {
                        scored.append((HintMove(card: dragStack.first!, sourcePileId: col.id, targetPileId: targetCol.id,
                            description: "Move \(dragStack.first!.rankString)\(dragStack.first!.suit.symbol) to \(targetCol.topCard!.rankString)\(targetCol.topCard!.suit.symbol)."), goesUpInstead ? Self.parkInsteadOfUpScore : 150 + vacateBonus))
                    } else {
                        let score = emptiesColumn ? 50 : 150
                        scored.append((HintMove(card: dragStack.first!, sourcePileId: col.id, targetPileId: targetCol.id,
                            description: "Move \(dragStack.first!.rankString)\(dragStack.first!.suit.symbol) to an empty column."), score))
                    }
                }
            }
        }

        // Stock / recycle — only suggest an action that can actually reach a playable
        // card, otherwise Hint would loop on "Draw from Stock" forever once every
        // remaining stock/waste card is a dead end.
        if !state.stock.isEmpty && hasPlayableStockCard() {
            scored.append((HintMove(card: Card(suit: .spades, rank: 1, faceUp: false),
                sourcePileId: state.stock.id, targetPileId: state.waste.id, description: "Draw from Stock pile."), 50))
        } else if canRecycleStock && hasPlayableWasteCard() {
            scored.append((HintMove(card: Card(suit: .spades, rank: 1, faceUp: false),
                sourcePileId: state.waste.id, targetPileId: state.stock.id, description: "Recycle Waste pile to Stock."), 20))
        }

        if depth == 0 {
            var enhancedScores: [(HintMove, Int)] = []
            let originalState = self.state
            
            for (move, baseScore) in scored {
                if move.sourcePileId.isEmpty || move.sourcePileId == state.stock.id || (move.sourcePileId == state.waste.id && move.targetPileId == state.stock.id) {
                    enhancedScores.append((move, baseScore))
                    continue
                }
                
                var validSource = false
                var dragStack: [Card] = []
                
                if move.sourcePileId == self.state.waste.id {
                    if let wasteTop = self.state.waste.cards.last, wasteTop.id == move.card.id {
                        dragStack = [wasteTop]
                        self.state.waste.cards.removeLast()
                        validSource = true
                    }
                } else if let srcIdx = self.state.tableau.firstIndex(where: { $0.id == move.sourcePileId }) {
                    if let cardIdx = self.state.tableau[srcIdx].cards.firstIndex(where: { $0.id == move.card.id }) {
                        dragStack = Array(self.state.tableau[srcIdx].cards[cardIdx...])
                        self.state.tableau[srcIdx].cards.removeSubrange(cardIdx...)
                        if let last = self.state.tableau[srcIdx].cards.last, !last.faceUp {
                            self.state.tableau[srcIdx].cards[self.state.tableau[srcIdx].cards.count - 1].faceUp = true
                        }
                        validSource = true
                    }
                }
                
                guard validSource else {
                    enhancedScores.append((move, baseScore))
                    self.state = originalState
                    continue
                }
                
                if let tgtIdx = self.state.tableau.firstIndex(where: { $0.id == move.targetPileId }) {
                    self.state.tableau[tgtIdx].cards.append(contentsOf: dragStack)
                } else if let tgtIdx = self.state.foundations.firstIndex(where: { $0.id == move.targetPileId }) {
                    self.state.foundations[tgtIdx].cards.append(contentsOf: dragStack)
                }
                
                // Moving the same card again earns nothing: parking a card on a column used to
                // be paid for the foundation move it could have made straight away.
                let nextLevel = evaluateImmediateMoves(depth: 1).filter { $0.0.card.id != move.card.id }
                if let bestNext = nextLevel.max(by: { $0.1 < $1.1 }) {
                    let futureScore = Int(Double(bestNext.1) * 0.8)
                    enhancedScores.append((move, baseScore + futureScore))
                } else {
                    enhancedScores.append((move, baseScore))
                }
                
                self.state = originalState
            }
            scored = enhancedScores
        }

        return scored
    }

    private func collectHints() -> [HintMove] {
        let scored = evaluateImmediateMoves(depth: 0)

        let filtered = scored.filter { (hint, _) in
            guard let src = lastMoveSourceId, let tgt = lastMoveTargetId else { return true }
            return !(hint.sourcePileId == tgt && hint.targetPileId == src)
        }
        let candidates = filtered.isEmpty ? scored : filtered
        return candidates.sorted { $0.1 > $1.1 }.map { $0.0 }
    }

    private func scheduleHintClear() {
        hintClearTask?.cancel()

        let clearTask = DispatchWorkItem { [weak self] in
            self?.activeHint = nil
            self?.hintQueue = []
            self?.hintQueueIndex = 0
        }
        hintClearTask = clearTask
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0, execute: clearTask)
    }

    public func clearHint() {
        hintClearTask?.cancel()
        activeHint = nil
        hintQueue = []
        hintQueueIndex = 0
        lastMoveSourceId = nil
        lastMoveTargetId = nil
    }
    
    public func runAutocomplete() {
        guard isAutocompleteAvailable && !isAutoplayRunning else { return }
        saveStateForUndo()
        // Autoplay moves cards without further cursor navigation, so a cached keyboard
        // cursor/selection could otherwise go stale (pointing past the end of a column
        // autoplay just drained) and crash on the next Space/arrow press.
        clearKeyboardCursor()
        isAutoplayRunning = true
        animateNextAutocompleteMove()
    }
    
    private func animateNextAutocompleteMove() {
        guard isAutoplayRunning else { return }
        
        if let nextMove = findNextFoundationMove() {
            moveCards([nextMove.card], from: nextMove.source, to: nextMove.target)
            
            DispatchQueue.main.asyncAfter(deadline: .now() + AutoplayPacing.stepDelay) { [weak self] in
                self?.animateNextAutocompleteMove()
            }
        } else {
            isAutoplayRunning = false
            checkWinState()
        }
    }
    
    public func findNextFoundationMove() -> (card: Card, source: Pile, target: Pile)? {
        if let topWaste = state.waste.topCard {
            for foundation in state.foundations {
                if isValidMove(cards: [topWaste], to: foundation) {
                    return (topWaste, state.waste, foundation)
                }
            }
        }
        
        for tableauColumn in state.tableau {
            if let topTab = tableauColumn.topCard {
                for foundation in state.foundations {
                    if isValidMove(cards: [topTab], to: foundation) {
                        return (topTab, tableauColumn, foundation)
                    }
                }
            }
        }
        
        return nil
    }
    
    // MARK: - Undo Implementation
    
    // Set by the player's first move of a deal and kept through Undo/Restart (both put
    // movesCount back to 0) — so undoing or restarting a losing game and then dealing a
    // new one still counts as abandoning it and breaks the streak.
    private var movedThisDeal = false

    private func saveStateForUndo() {
        guard !isAutoplayRunning else { return }
        movedThisDeal = true
        undoStack.push(state)
    }

    public func undoLastAction() {
        // Never past a recorded win: recordWin() already persisted gamesWon/streak, so
        // reverting the board and winning again would count the same game twice. The UI
        // gates this via canUndo, but the method itself shouldn't depend on that (Spider's
        // undo already guards the same way).
        guard !state.hasWon else { return }
        guard let previous = undoStack.pop() else { return }
        // The timer must keep running forward through an undo, not rewind to whatever it
        // read when the undone move's snapshot was saved.
        let currentTimerSeconds = state.timerSeconds
        let currentIsTimerActive = state.isTimerActive
        let scoreBeforeUndo = state.score
        state = previous
        state.timerSeconds = currentTimerSeconds
        state.isTimerActive = currentIsTimerActive
        // Standard-mode undo penalty: deducts the points the undone move(s) earned, on
        // top of the natural reversion the state restore above already did. Since the timer
        // no longer drains score mid-game, the difference between the pre-undo score and
        // the restored snapshot score equals exactly what the move(s) earned — no separate
        // scoreDeltaStack needed. Clamped to 0 so undoing a move that already COST points
        // (e.g. a foundation retreat) can't turn into a net reward.
        if !options.isVegasScoring {
            let pointsEarnedByUndoneMove = scoreBeforeUndo - state.score
            state.score -= max(0, pointsEarnedByUndoneMove)
        }
        // vegasBankroll isn't part of `state`, but it always tracks state.score 1:1 via
        // adjustScore()'s +500/-500 branches — recompute it to match the restored score
        // rather than leaving it stranded at its pre-undo value.
        if options.isVegasScoring, let initial = initialState {
            vegasBankroll = vegasBankrollAtGameStart + (state.score - initial.score)
        }
        isAutoplayRunning = false
        isStuck = false
        pointPopup = nil
        clearHint()
        clearKeyboardCursor()
        checkWinState()
        checkAutocompleteState()
        checkStuckState()
    }
    
    // MARK: - Board scale
    // No longer a manual, user-set value — GameView.recomputeScale() continuously derives
    // this from the window's current size to fit the board to it, replacing the old
    // manual zoom system entirely. Not persisted: it's purely a function of window size,
    // recomputed fresh every launch from whatever size the window opens at.
    public var zoomScale: CGFloat = 1.0

    public func resetStatistics() {
        // gamesWon/gamesPlayed go through their own property setters (not a direct
        // `statistics = GameStatistics()`) because init() re-derives those two fields
        // from separate legacy "gamesWon"/"gamesPlayed" UserDefaults keys on every
        // launch — bypassing the setters here would reset the in-memory value but
        // leave the legacy keys stale, silently un-resetting on next launch.
        gamesWon = 0
        gamesPlayed = 0
        var stats = statistics
        stats.currentStreak = 0
        stats.longestStreak = 0
        stats.totalWinningTime = 0
        stats.winningGamesCount = 0
        stats.shortestWinTime = 0
        statistics = stats
        // highScore's own didSet only persists the CURRENT scoring mode's key — clear
        // the other mode's stored key too so Reset Stats clears both regardless of
        // which mode is active when it's tapped.
        highScore = options.isVegasScoring ? -5200 : 0
        UserDefaults.standard.removeObject(forKey: options.isVegasScoring ? "highScore" : "highScoreVegas")
    }

    // MARK: - Keyboard Navigation
    public var activeCursor: KeyboardCursor?
    public var selectedCardsSource: String?
    public var selectedCardsIndex: Int?
    
    // Internal coordinate tracking
    private var cursorColumn: Int = 0 // tableau column
    private var topRowColumn: Int = 0 // stock/waste/foundation column
    private var cursorRow: Int = 0 // 0 = Top, 1 = Tableau

    public func enableKeyboardCursorIfNeeded() {
        if activeCursor == nil {
            activeCursor = KeyboardCursor(pileId: state.stock.id)
            topRowColumn = 0
            cursorRow = 0
        }
    }

    public func clearKeyboardCursor() {
        activeCursor = nil
        selectedCardsSource = nil
        selectedCardsIndex = nil
        // Reset coordinate trackers too, so a stale tableau column can't survive into a
        // freshly re-engaged cursor and cause a drifted/out-of-bounds focus placement.
        cursorColumn = 0
        topRowColumn = 0
        cursorRow = 0
    }

    public func moveCursorLeft() {
        enableKeyboardCursorIfNeeded()
        if cursorRow == 0 {
            var newCol = topRowColumn - 1
            if newCol < 0 { newCol = 6 }
            // Skip blank space in top row (column 2)
            if newCol == 2 { newCol = 1 }
            topRowColumn = newCol
        } else {
            var newCol = cursorColumn - 1
            if newCol < 0 { newCol = 6 }
            cursorColumn = newCol
        }
        updateCursorFromCoordinates()
    }

    public func moveCursorRight() {
        enableKeyboardCursorIfNeeded()
        if cursorRow == 0 {
            var newCol = topRowColumn + 1
            if newCol > 6 { newCol = 0 }
            // Skip blank space in top row (column 2)
            if newCol == 2 { newCol = 3 }
            topRowColumn = newCol
        } else {
            var newCol = cursorColumn + 1
            if newCol > 6 { newCol = 0 }
            cursorColumn = newCol
        }
        updateCursorFromCoordinates()
    }
    
    public func moveCursorUp() {
        enableKeyboardCursorIfNeeded()
        if cursorRow == 1 {
            // Check if we can move focus to a card higher in the tableau column
            if let active = activeCursor,
               let colIdx = state.tableau.firstIndex(where: { $0.id == active.pileId }),
               let cardIdx = active.cardIndex,
               cardIdx > 0 {
                // Find previous card in the column (only move up if it's faceUp)
                let prevIdx = cardIdx - 1
                if state.tableau[colIdx].cards[prevIdx].faceUp {
                    activeCursor?.cardIndex = prevIdx
                    return
                }
            }
            // If we can't move up further in tableau, move to top row
            cursorRow = 0
            // Adjust top column if we were on column 2 (empty space)
            topRowColumn = cursorColumn == 2 ? 1 : cursorColumn
            updateCursorFromCoordinates()
        }
    }
    
    public func moveCursorDown() {
        enableKeyboardCursorIfNeeded()
        if cursorRow == 0 {
            cursorRow = 1
            updateCursorFromCoordinates()
        } else {
            // Check if we can move focus to a card lower in the tableau column
            if let active = activeCursor,
               let colIdx = state.tableau.firstIndex(where: { $0.id == active.pileId }),
               let cardIdx = active.cardIndex {
                let col = state.tableau[colIdx]
                if cardIdx + 1 < col.cards.count {
                    activeCursor?.cardIndex = cardIdx + 1
                }
            }
        }
    }
    
    private func updateCursorFromCoordinates() {
        if cursorRow == 0 {
            switch topRowColumn {
            case 0: activeCursor = KeyboardCursor(pileId: state.stock.id)
            case 1: activeCursor = KeyboardCursor(pileId: state.waste.id)
            case 3: activeCursor = KeyboardCursor(pileId: state.foundations[0].id)
            case 4: activeCursor = KeyboardCursor(pileId: state.foundations[1].id)
            case 5: activeCursor = KeyboardCursor(pileId: state.foundations[2].id)
            case 6: activeCursor = KeyboardCursor(pileId: state.foundations[3].id)
            default: break
            }
        } else {
            let pileId = state.tableau[cursorColumn].id
            let col = state.tableau[cursorColumn]
            if col.isEmpty {
                activeCursor = KeyboardCursor(pileId: pileId, cardIndex: nil)
            } else {
                activeCursor = KeyboardCursor(pileId: pileId, cardIndex: col.cards.count - 1)
            }
        }
    }
    
    public func performSpaceAction() {
        enableKeyboardCursorIfNeeded()
        guard let cursor = activeCursor else { return }
        
        if let sourceId = selectedCardsSource {
            if sourceId == cursor.pileId {
                selectedCardsSource = nil
                selectedCardsIndex = nil
                return
            }
            
            // Find target pile
            let targetPile: Pile?
            if cursor.pileId == state.stock.id { targetPile = state.stock }
            else if cursor.pileId == state.waste.id { targetPile = state.waste }
            else if let fIdx = state.foundations.firstIndex(where: { $0.id == cursor.pileId }) { targetPile = state.foundations[fIdx] }
            else if let tIdx = state.tableau.firstIndex(where: { $0.id == cursor.pileId }) { targetPile = state.tableau[tIdx] }
            else { targetPile = nil }
            
            // Find source pile
            let sourcePile: Pile?
            if sourceId == state.stock.id { sourcePile = state.stock }
            else if sourceId == state.waste.id { sourcePile = state.waste }
            else if let fIdx = state.foundations.firstIndex(where: { $0.id == sourceId }) { sourcePile = state.foundations[fIdx] }
            else if let tIdx = state.tableau.firstIndex(where: { $0.id == sourceId }) { sourcePile = state.tableau[tIdx] }
            else { sourcePile = nil }
            
            guard let target = targetPile, let source = sourcePile else {
                selectedCardsSource = nil
                selectedCardsIndex = nil
                return
            }
            
            let cardsToMove: [Card]
            if source.type == .tableau {
                if let selIdx = selectedCardsIndex {
                    cardsToMove = Array(source.cards[selIdx..<source.cards.count])
                } else {
                    cardsToMove = source.topCard != nil ? [source.topCard!] : []
                }
            } else {
                cardsToMove = source.topCard != nil ? [source.topCard!] : []
            }
            
            if !cardsToMove.isEmpty && isValidMove(cards: cardsToMove, to: target) {
                moveCards(cardsToMove, from: source, to: target)
                if target.type == .tableau {
                    cursorRow = 1
                    updateCursorFromCoordinates()
                }
            }
            selectedCardsSource = nil
            selectedCardsIndex = nil
        } else {
            if cursor.pileId == state.stock.id {
                if state.stock.isEmpty {
                    recycleStock()
                } else {
                    drawCard()
                }
            } else {
                let sourcePile: Pile?
                if cursor.pileId == state.waste.id { sourcePile = state.waste }
                else if let fIdx = state.foundations.firstIndex(where: { $0.id == cursor.pileId }) { sourcePile = state.foundations[fIdx] }
                else if let tIdx = state.tableau.firstIndex(where: { $0.id == cursor.pileId }) { sourcePile = state.tableau[tIdx] }
                else { sourcePile = nil }
                
                guard let source = sourcePile, !source.isEmpty else { return }
                
                if source.type == .tableau {
                    if let cardIdx = cursor.cardIndex {
                        if source.cards[cardIdx].faceUp {
                            selectedCardsSource = cursor.pileId
                            selectedCardsIndex = cardIdx
                        }
                    }
                } else {
                    selectedCardsSource = cursor.pileId
                    selectedCardsIndex = source.cards.count - 1
                }
            }
        }
    }
    
    public func autoMoveFocusedCardToFoundations() {
        enableKeyboardCursorIfNeeded()
        guard let cursor = activeCursor else { return }
        
        let sourcePile: Pile?
        if cursor.pileId == state.waste.id { sourcePile = state.waste }
        else if let tIdx = state.tableau.firstIndex(where: { $0.id == cursor.pileId }) { sourcePile = state.tableau[tIdx] }
        else { sourcePile = nil }
        
        guard let source = sourcePile, let topCard = source.topCard else { return }
        
        for foundation in state.foundations {
            if isValidMove(cards: [topCard], to: foundation) {
                moveCards([topCard], from: source, to: foundation)
                selectedCardsSource = nil
                selectedCardsIndex = nil
                if source.type == .tableau {
                    updateCursorFromCoordinates()
                }
                break
            }
        }
    }
}
