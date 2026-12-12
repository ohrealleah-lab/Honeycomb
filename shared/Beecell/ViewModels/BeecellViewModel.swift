import Foundation
import Observation

@Observable
public final class BeecellViewModel {
    public var state: BeecellState
    private let gameTimer = GameTimer()

    // True single source of truth for isSoundEnabled/noStressMode/honeyMode/
    // manuallyDismissBanners/hideHintButton — same instance AppCoordinator and every
    // other game ViewModel hold. See SharedGameOptions.swift.
    public let sharedOptions: SharedGameOptions

    public var options: BeecellOptions {
        didSet {
            saveOptions()
            handleOptionsChanged(oldValue: oldValue)
        }
    }

    public var statistics: BeecellStatistics {
        didSet {
            saveStatistics()
        }
    }
    
    // Auto-complete status
    public var isAutocompleteAvailable: Bool = false
    public var isAutoplayRunning: Bool = false

    // Point Highlights: transient "+N"/"-N" popup over the card responsible for a score
    // change — not part of `state`/undo snapshots, same precedent as isAutoplayRunning.
    public var pointPopup: CardPointPopup? = nil
    private var pointPopupGeneration: Int = 0

    // Stuck detection
    public var isStuck: Bool = false
    
    // Undo stack
    private var undoStack = UndoStack<BeecellState>()
    
    // Initial state for game replay
    private var initialState: BeecellState?
    
    public var canUndo: Bool {
        !undoStack.isEmpty && !state.hasWon
    }
    
    public var currentModeKey: String {
        options.deckCount == 1 ? "1deck" : "2deck"
    }
    
    public var currentModeStats: ModeStats {
        statistics.statsByMode[currentModeKey] ?? ModeStats()
    }
    
    public var highScore: Int {
        get { currentModeStats.highScore }
        set {
            var stats = statistics
            var modeStats = stats.statsByMode[currentModeKey] ?? ModeStats()
            modeStats.highScore = newValue
            stats.statsByMode[currentModeKey] = modeStats
            statistics = stats
        }
    }
    
    public var highScoreString: String { String(highScore) }

    // Total across every deck-count mode, not just currentModeStats — "10 wins" for a
    // milestone should mean the game overall, not one specific mode.
    private var totalGamesWon: Int { statistics.statsByMode.values.reduce(0) { $0 + $1.gamesWon } }
    private var totalGamesPlayed: Int { statistics.statsByMode.values.reduce(0) { $0 + $1.gamesPlayed } }

    // FIFO queue of banner texts (milestones, loading flavor) — mirrors the Honeycomb
    // port's bannerQueue/enqueueBanner/advanceBannerQueue.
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

    // Fires once, exactly on the win that crosses a threshold — not "totalGamesWon >=
    // threshold", which would fire on every subsequent win too.
    private func checkWinMilestones() {
        let thresholds: [(Int, BannerID)] = [
            (10, .milestonesPlayerReaches10TotalWins),
            (100, .milestonesPlayerReaches100TotalWins),
            (1000, .milestonesPlayerReaches1000TotalWins),
        ]
        for (threshold, id) in thresholds where totalGamesWon == threshold {
            if case .message(let text) = BannerCatalog.shared.fire(id) {
                enqueueBanner(text)
            }
        }
    }

    // Fires once per app session, the first time this game's view actually appears
    // (called from BeecellView's .onAppear — a "loading" banner belongs to a screen
    // transition, not a gameplay action, so switching to this game for the first
    // time this session fires it; switching back to it later doesn't).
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
    // from BeecellView's .onChange(of: viewModel.state.movesCount) and from
    // startNewGame()/restartCurrentGame().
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

    public var scoreString: String { String(state.score) }
    
    // Board scale — no longer manual; BeecellView.recomputeScale() continuously derives
    // this from the window's current size. Not persisted, purely a function of window size.
    public var zoomScale: CGFloat = 1.0

    private func saveOptions() {
        if let encoded = try? JSONEncoder().encode(options) {
            UserDefaults.standard.set(encoded, forKey: "beecell_options")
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

    private func handleOptionsChanged(oldValue: BeecellOptions) {
        if options.deckCount != oldValue.deckCount {
            // options (and therefore currentModeKey) has already flipped to the NEW
            // deck count by the time this didSet fires — pass the OLD mode's key
            // explicitly so the abandoned-game streak reset below targets the mode
            // that was actually being played, not the one being switched to.
            let abandonedModeKey = oldValue.deckCount == 1 ? "1deck" : "2deck"
            startNewGame(abandonedModeKey: abandonedModeKey)
        }
    }
    
    private func saveStatistics() {
        if let encoded = try? JSONEncoder().encode(statistics) {
            UserDefaults.standard.set(encoded, forKey: "beecell_statistics")
        }
    }
    
    public func playSound(named name: String) {
        UISound.play(named: name, enabled: sharedOptions.isSoundEnabled)
    }
    
    public func recordWin(timeInSeconds: Int) {
        var stats = statistics
        var modeStats = stats.statsByMode[currentModeKey] ?? ModeStats()
        modeStats.gamesWon += 1
        modeStats.currentStreak += 1
        modeStats.longestStreak = max(modeStats.longestStreak, modeStats.currentStreak)
        if timeInSeconds > 0 {
            modeStats.totalWinningTime += timeInSeconds
            modeStats.winningGamesCount += 1
            if modeStats.shortestWinTime == 0 || timeInSeconds < modeStats.shortestWinTime {
                modeStats.shortestWinTime = timeInSeconds
            }
        }
        stats.statsByMode[currentModeKey] = modeStats
        statistics = stats
        checkWinMilestones()
    }

    public init(sharedOptions: SharedGameOptions = SharedGameOptions()) {
        self.sharedOptions = sharedOptions
        // An empty board until startNewGame() below deals one
        self.state = BeecellState(
            freeCells: [],
            foundations: [],
            tableau: [],
            score: 0,
            movesCount: 0,
            timerSeconds: 0,
            isTimerActive: false,
            hasWon: false
        )
        self.zoomScale = 1.0

        // Options and statistics are each assigned exactly once. Under @Observable a second
        // assignment in init runs didSet, and options' didSet deals a new game when the deck
        // count differs from the default — so launching with 2 decks saved used to save
        // fresh stats over the player's real ones before they were loaded.
        if let data = UserDefaults.standard.data(forKey: "beecell_options"),
           let decoded = try? JSONDecoder().decode(BeecellOptions.self, from: data) {
            self.options = decoded
        } else {
            self.options = BeecellOptions()
        }

        if let data = UserDefaults.standard.data(forKey: "beecell_statistics"),
           let decoded = try? JSONDecoder().decode(BeecellStatistics.self, from: data) {
            self.statistics = decoded
        } else {
            self.statistics = BeecellStatistics()
        }

        startNewGame()
    }

    deinit {
        stopTimer()
    }

    // MARK: - Game Setup
    
    // abandonedModeKey: which mode's streak to reset for the game being abandoned by
    // this call. Defaults to currentModeKey (the common case: the mode hasn't changed).
    // handleOptionsChanged passes the OLD mode's key explicitly, since options.didSet
    // has already applied the new value by the time it calls this — currentModeKey
    // alone would target the mode being switched TO, not the one being abandoned.
    public func startNewGame(abandonedModeKey: String? = nil) {
        stopTimer()

        // totalGamesPlayed only grows via the increment below, so checking it here,
        // before that increment, is this game's equivalent of "is this the very
        // first deal ever."
        if totalGamesPlayed == 0, case .message(let text) = BannerCatalog.shared.fire(.milestonesFirstLaunchEver) {
            enqueueBanner(text)
        }

        // Record loss / reset streak if they abandoned an active game
        if (state.movesCount > 0 || movedThisDeal) && !state.hasWon {
            var stats = statistics
            let modeKey = abandonedModeKey ?? currentModeKey
            var modeStats = stats.statsByMode[modeKey] ?? ModeStats()
            modeStats.currentStreak = 0
            stats.statsByMode[modeKey] = modeStats
            statistics = stats
        }
        movedThisDeal = false
        
        undoStack.removeAll()
        
        var stats = statistics
        var modeStats = stats.statsByMode[currentModeKey] ?? ModeStats()
        modeStats.gamesPlayed += 1
        stats.statsByMode[currentModeKey] = modeStats
        statistics = stats
        
        playSound(named: "shuffle")
        
        // 1. Create decks
        var deck: [Card] = []
        for _ in 0..<options.deckCount {
            for suit in Card.Suit.allCases {
                for rank in 1...13 {
                    // Freecell cards are always dealt face-up
                    deck.append(Card(suit: suit, rank: rank, faceUp: true))
                }
            }
        }
        
        // 2. Shuffle deck
        GameDice.shuffle(&deck)
        
        // 3. Setup pile sizes based on deck count
        let numTableaus = options.deckCount == 1 ? 8 : 10
        let numFreeCells = options.deckCount == 1 ? 4 : 8
        let numFoundations = options.deckCount == 1 ? 4 : 8
        
        // 4. Deal Tableau columns
        var tableau: [Pile] = []
        for i in 0..<numTableaus {
            tableau.append(Pile(id: "tableau_\(i)", type: .tableau, cards: []))
        }
        
        var cardIndex = 0
        while cardIndex < deck.count {
            let colIndex = cardIndex % numTableaus
            tableau[colIndex].cards.append(deck[cardIndex])
            cardIndex += 1
        }
        
        // 5. Initialize Free Cells and Foundations
        var freeCells: [Pile] = []
        for i in 0..<numFreeCells {
            freeCells.append(Pile(id: "freecell_\(i)", type: .freeCell, cards: []))
        }
        
        var foundations: [Pile] = []
        for i in 0..<numFoundations {
            foundations.append(Pile(id: "foundation_\(i)", type: .foundation, cards: []))
        }
        
        // 6. Scoring
        let initialScore = 0
        
        state = BeecellState(
            freeCells: freeCells,
            foundations: foundations,
            tableau: tableau,
            score: initialScore,
            movesCount: 0,
            timerSeconds: 0,
            isTimerActive: false,
            hasWon: false
        )
        
        isAutocompleteAvailable = false
        isAutoplayRunning = false
        untimedThisGame = false
        isStuck = false
        initialState = state
        clearHint()
        clearKeyboardCursor()
        scheduleIdleActionCheck()
    }

    public func restartCurrentGame() {
        guard let initial = initialState else { return }
        // A won game is over, so replaying its deal is a new game on the same deal: it
        // counts as played. Otherwise re-winning it adds another win (and streak) with no
        // game played, and repeating that pushes the win rate past 100%.
        if state.hasWon {
            movedThisDeal = false // a fresh playthrough of the won deal
            var stats = statistics
            var modeStats = stats.statsByMode[currentModeKey] ?? ModeStats()
            modeStats.gamesPlayed += 1
            stats.statsByMode[currentModeKey] = modeStats
            statistics = stats
        }
        stopTimer()
        undoStack.removeAll()
        state = initial
        isAutocompleteAvailable = false
        isAutoplayRunning = false
        untimedThisGame = false
        isStuck = false
        clearHint()
        clearKeyboardCursor()
        scheduleIdleActionCheck()
    }
    
    // MARK: - Sequence Limits
    
    public var emptyFreeCellsCount: Int {
        state.freeCells.filter { $0.cards.isEmpty }.count
    }
    
    public var emptyTableauColumnsCount: Int {
        state.tableau.filter { $0.cards.isEmpty }.count
    }
    
    public func maxMoveLimit(toEmptyTableau: Bool) -> Int {
        let E = emptyFreeCellsCount
        let C = emptyTableauColumnsCount
        
        if toEmptyTableau {
            // If moving to an empty column, that column doesn't count as temporary storage
            return (E + 1) * (1 << max(0, C - 1))
        } else {
            return (E + 1) * (1 << C)
        }
    }
    
    // MARK: - Move Validation & Execution
    
    // Whether `cards` (as a group, top-to-bottom drag order) forms a valid descending
    // alternating-color run — the rule governing what can be grabbed as a unit, independent
    // of where it's being dropped. Exposed publicly so drag-gesture code (iOS's
    // BeecellTouchView gates whether a stack is even grabbable) can reuse this exact rule
    // instead of re-deriving it locally — mirrors Spider's isValidDragSequence(_:).
    public func isValidDragSequence(_ cards: [Card]) -> Bool {
        guard !cards.isEmpty else { return false }
        guard cards.count > 1 else { return true }
        for i in 0..<(cards.count - 1) {
            let upper = cards[i]
            let lower = cards[i+1]
            if upper.rank != lower.rank + 1 || upper.isRed == lower.isRed {
                return false
            }
        }
        return true
    }

    public func isValidMove(cards: [Card], to targetPile: Pile) -> Bool {
        guard let firstCard = cards.first else { return false }
        guard isValidDragSequence(cards) else { return false }

        switch targetPile.type {
        case .freeCell:
            // Free Cells only accept a single card at a time and must be vacant
            return cards.count == 1 && targetPile.isEmpty
            
        case .foundation:
            // Foundations only accept a single card at a time
            guard cards.count == 1 else { return false }
            
            if targetPile.isEmpty {
                return firstCard.rank == 1 // Only Ace starts an empty foundation
            } else {
                guard let topCard = targetPile.topCard else { return false }
                return firstCard.suit == topCard.suit && firstCard.rank == topCard.rank + 1
            }
            
        case .tableau:
            let isTargetEmpty = targetPile.isEmpty
            let limit = maxMoveLimit(toEmptyTableau: isTargetEmpty)
            guard cards.count <= limit else { return false }
            
            if isTargetEmpty {
                return true // Any card/sequence can start an empty tableau column
            } else {
                guard let topCard = targetPile.topCard else { return false }
                return firstCard.rank == topCard.rank - 1 && firstCard.isRed != topCard.isRed
            }
            
        case .stock, .waste:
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
        
        let cardIDs = Set(cards.map { $0.id })
        
        // 1. Remove from source
        if sourcePile.type == .freeCell {
            if let idx = state.freeCells.firstIndex(where: { $0.id == sourcePile.id }) {
                state.freeCells[idx].cards.removeAll { cardIDs.contains($0.id) }
            }
        } else if sourcePile.type == .foundation {
            if let idx = state.foundations.firstIndex(where: { $0.id == sourcePile.id }) {
                state.foundations[idx].cards.removeAll { cardIDs.contains($0.id) }
            }
        } else if sourcePile.type == .tableau {
            if let idx = state.tableau.firstIndex(where: { $0.id == sourcePile.id }) {
                state.tableau[idx].cards.removeAll { cardIDs.contains($0.id) }
            }
        }
        
        // 2. Add to target
        if targetPile.type == .freeCell {
            if let idx = state.freeCells.firstIndex(where: { $0.id == targetPile.id }) {
                state.freeCells[idx].cards.append(contentsOf: cards)
            }
        } else if targetPile.type == .foundation {
            if let idx = state.foundations.firstIndex(where: { $0.id == targetPile.id }) {
                state.foundations[idx].cards.append(contentsOf: cards)
            }
        } else if targetPile.type == .tableau {
            if let idx = state.tableau.firstIndex(where: { $0.id == targetPile.id }) {
                state.tableau[idx].cards.append(contentsOf: cards)
            }
        }
        
        // 3. Scoring
        adjustScore(from: sourcePile.type, to: targetPile.type)
        updatePointPopup(anchorCard: cards.last, source: sourcePile.type, target: targetPile.type)

        state.movesCount += 1
        checkWinState()
        checkAutocompleteState()
        checkStuckState()
    }

    public func doubleClickMove(card: Card, from sourcePile: Pile) {
        guard sourcePile.topCard?.id == card.id else { return }
        // Match the drag-start convention: any direct mouse move relinquishes keyboard
        // focus/selection so a pending selection can't act on a pile this move changes.
        clearKeyboardCursor()

        // Try foundation first
        for foundation in state.foundations {
            if isValidMove(cards: [card], to: foundation) {
                moveCards([card], from: sourcePile, to: foundation)
                return
            }
        }
        
        // Try empty free cells second
        for cell in state.freeCells {
            if cell.isEmpty && isValidMove(cards: [card], to: cell) {
                moveCards([card], from: sourcePile, to: cell)
                return
            }
        }
        
        // Try tableau columns third
        for col in state.tableau {
            if isValidMove(cards: [card], to: col) {
                moveCards([card], from: sourcePile, to: col)
                return
            }
        }
    }
    
    private func adjustScore(from source: Pile.PileType, to target: Pile.PileType) {
        // Excludes source == .foundation from the bonus so relocating a card between
        // foundations (reorganizing which slot holds which suit) nets zero score either
        // way — otherwise a lone Ace shuffled between two empty foundations would earn
        // +10 every single move, forever, for free.
        if target == .foundation && source != .foundation {
            state.score += 10
        } else if source == .foundation && target != .foundation {
            // Penalize leaving a foundation regardless of destination (tableau or free
            // cell) — otherwise cycling a card foundation -> free cell -> foundation
            // nets a free +10 every round trip since only the tableau case was covered.
            state.score = max(0, state.score - 15)
        }
    }

    // Point Highlights: mirrors adjustScore's branching.
    private func updatePointPopup(anchorCard: Card?, source: Pile.PileType, target: Pile.PileType) {
        guard sharedOptions.honeyMode, !isAutoplayRunning, let anchorCard else { return }
        let popup: CardPointPopup?
        if target == .foundation && source != .foundation {
            popup = CardPointPopup(cardId: anchorCard.id, displayText: "+10", isPositive: true)
        } else if source == .foundation && target != .foundation {
            popup = CardPointPopup(cardId: anchorCard.id, displayText: "-15", isPositive: false)
        } else {
            popup = nil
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
    // few-second Best Time. Such a win still counts; it just records no time, the same as
    // a win played entirely in No Stress Mode. Reset each deal/restart. Mirrors Klondike.
    private var untimedThisGame = false

    public func startTimerIfNeeded() {
        guard effectiveTimed() else {
            untimedThisGame = true  // a move made with No Stress on taints this game's time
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
        let totalFoundationCards = state.foundations.reduce(0) { $0 + $1.cards.count }
        let expectedCards = options.deckCount * 52

        if WinDetection.hasWon(foundationCardCount: totalFoundationCards, totalCards: expectedCards, alreadyWon: state.hasWon) {
            state.hasWon = true
            stopTimer()
            recordWin(timeInSeconds: untimedThisGame ? 0 : state.timerSeconds)
            playSound(named: "victory")
            if state.score > highScore {
                highScore = state.score
            }
        }
    }
    
    // MARK: - Stuck Detection

    private func isProgressiveMove(cards: [Card], source: Pile, target: Pile) -> Bool {
        // Retreating a card off a foundation is never a real way to become unstuck —
        // collectHints() never suggests it either, so without this guard hasValidMoves()
        // would keep the game from ever declaring itself stuck as long as any free cell
        // is open and any foundation holds a card, even when no other move exists.
        if source.type == .foundation { return false }
        if target.type == .foundation { return true }
        if source.type == .freeCell { return true }
        if target.type == .freeCell { return true }
        if source.type == .tableau {
            let remainingCount = source.cards.count - cards.count
            if remainingCount == 0 {
                // Moving a full column onto an empty target just relocates which column
                // is empty — net zero progress unless the target was actually occupied.
                return !target.isEmpty
            }
            // Any other tableau-to-tableau move builds/extends a legal sequence without
            // fully emptying the source column — ordinary, genuine progress.
            return true
        }
        return false
    }

    private func hasValidMoves() -> Bool {
        let allPiles: [Pile] = state.freeCells + state.foundations + state.tableau

        // Check every face-up top card against every possible target
        for source in allPiles {
            guard let topCard = source.topCard else { continue }

            // Try single card to all targets
            for target in allPiles where target.id != source.id {
                if isValidMove(cards: [topCard], to: target),
                   isProgressiveMove(cards: [topCard], source: source, target: target) {
                    return true
                }
            }

            // Try sequences from tableau columns — every sub-run length, not just the
            // longest. Beecell's supermove cap (maxMoveLimit, based on empty free cells/
            // columns) can block the full run while a shorter suffix of that same run is
            // still legal and progressive, so collectHints() already tries every length;
            // this must match or isStuck can fire while Hint still finds a real move.
            if source.type == .tableau {
                var seqStart = source.cards.count - 1
                while seqStart > 0 {
                    let upper = source.cards[seqStart - 1]
                    let lower = source.cards[seqStart]
                    if upper.rank == lower.rank + 1 && upper.isRed != lower.isRed { seqStart -= 1 } else { break }
                }
                for idx in seqStart..<source.cards.count {
                    let seq = Array(source.cards[idx...])
                    for target in state.tableau where target.id != source.id {
                        if isValidMove(cards: seq, to: target),
                           isProgressiveMove(cards: seq, source: source, target: target) {
                            return true
                        }
                    }
                }
            }
        }
        return false
    }

    public func checkStuckState() {
        guard !state.hasWon && !isAutocompleteAvailable else {
            isStuck = false
            return
        }
        isStuck = !hasValidMoves()
    }

    // MARK: - Autocomplete & Hint

    public func checkAutocompleteState() {
        let expectedCards = options.deckCount * 52
        let totalFoundationCards = state.foundations.reduce(0) { $0 + $1.cards.count }
        
        if totalFoundationCards == expectedCards {
            isAutocompleteAvailable = false
            return
        }
        
        isAutocompleteAvailable = !state.hasWon && canAutocompleteToCompletion()
    }
    
    private func canAutocompleteToCompletion() -> Bool {
        var tempState = self.state
        let expectedCards = options.deckCount * 52
        
        let initialFoundationCount = tempState.foundations.reduce(0) { $0 + $1.cards.count }
        if initialFoundationCount == expectedCards {
            return false
        }
        
        while true {
            let foundationCount = tempState.foundations.reduce(0) { $0 + $1.cards.count }
            if foundationCount == expectedCards {
                return true
            }
            
            if let nextMove = findNextFoundationMove(in: tempState) {
                // Apply the move to tempState
                if let cellIdx = tempState.freeCells.firstIndex(where: { $0.id == nextMove.sourceId }) {
                    tempState.freeCells[cellIdx].cards.removeAll { $0.id == nextMove.card.id }
                } else if let tabIdx = tempState.tableau.firstIndex(where: { $0.id == nextMove.sourceId }) {
                    tempState.tableau[tabIdx].cards.removeAll { $0.id == nextMove.card.id }
                }
                
                if let fndIdx = tempState.foundations.firstIndex(where: { $0.id == nextMove.targetId }) {
                    tempState.foundations[fndIdx].cards.append(nextMove.card)
                }
            } else {
                return false
            }
        }
    }
    
    private func minFoundationRank(for suit: Card.Suit, in foundations: [Pile]) -> Int {
        let foundationsOfSuit = foundations.filter { $0.topCard?.suit == suit }
        let nonEmptyRanks = foundationsOfSuit.map { $0.topCard?.rank ?? 0 }
        
        var ranks = nonEmptyRanks
        let expectedCount = options.deckCount
        while ranks.count < expectedCount {
            ranks.append(0)
        }
        
        return ranks.min() ?? 0
    }
    
    private func isSafeFoundationMove(_ card: Card, in foundations: [Pile]) -> Bool {
        if card.rank <= 2 {
            return true
        }
        
        let oppositeSuits: [Card.Suit] = card.isRed ? [.spades, .clubs] : [.hearts, .diamonds]
        
        for suit in oppositeSuits {
            let minRank = minFoundationRank(for: suit, in: foundations)
            if minRank < card.rank - 2 {
                return false
            }
        }
        
        return true
    }

    private func findNextFoundationMove(in simState: BeecellState) -> (card: Card, sourceId: String, targetId: String)? {
        // Free cells first
        for cell in simState.freeCells {
            if let topCard = cell.topCard {
                for foundation in simState.foundations {
                    if isValidFoundationMove(card: topCard, to: foundation) {
                        if isSafeFoundationMove(topCard, in: simState.foundations) {
                            return (topCard, cell.id, foundation.id)
                        }
                    }
                }
            }
        }
        // Tableau second
        for column in simState.tableau {
            if let topCard = column.topCard {
                for foundation in simState.foundations {
                    if isValidFoundationMove(card: topCard, to: foundation) {
                        if isSafeFoundationMove(topCard, in: simState.foundations) {
                            return (topCard, column.id, foundation.id)
                        }
                    }
                }
            }
        }
        return nil
    }
    
    private func isValidFoundationMove(card: Card, to foundation: Pile) -> Bool {
        if foundation.isEmpty {
            return card.rank == 1
        } else {
            guard let topCard = foundation.topCard else { return false }
            return card.suit == topCard.suit && card.rank == topCard.rank + 1
        }
    }
    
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
                HintMove(card: Card(suit: .spades, rank: 1, faceUp: true),
                    sourcePileId: "", targetPileId: "", description: "No moves available. Try restarting or starting a new game.")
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
        // 2-per-deck: 2 opposite-color foundations in 1-deck mode, 4 in 2-deck mode.
        return safeCount == 2 * options.deckCount
    }

    private func evaluateImmediateMoves(depth: Int = 0) -> [(HintMove, Int)] {
        var scored: [(HintMove, Int)] = []

        // Foundation moves
        for cell in state.freeCells {
            guard let top = cell.topCard else { continue }
            for foundation in state.foundations where isValidMove(cards: [top], to: foundation) {
                let score = isSafeFoundationMove(card: top) ? 1000 : 200
                scored.append((HintMove(card: top, sourcePileId: cell.id, targetPileId: foundation.id,
                    description: "Move \(top.rankString)\(top.suit.symbol) from Free Cell to Foundation."), score))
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

        // Tableau to tableau
        for sourceCol in state.tableau {
            if sourceCol.isEmpty { continue }

            var maxDraggable = 1
            for i in (1..<sourceCol.cards.count).reversed() {
                if sourceCol.cards[i].rank == sourceCol.cards[i-1].rank - 1 &&
                   sourceCol.cards[i].isRed != sourceCol.cards[i-1].isRed {
                    maxDraggable += 1
                } else {
                    break
                }
            }

            for targetCol in state.tableau where targetCol.id != sourceCol.id {
                for len in (1...maxDraggable).reversed() {
                    let dragStack = Array(sourceCol.cards[(sourceCol.cards.count - len)...])
                    guard isValidMove(cards: dragStack, to: targetCol) else { continue }
                    // Must match hasValidMoves()'s isProgressiveMove check exactly — moving
                    // an entire column (any length) onto an empty target just relocates which
                    // column is empty, no real progress, and hasValidMoves() excludes it. If
                    // that were the only tableau-to-tableau "move" on the board, showing it as
                    // a hint would contradict a correctly-declared stuck/Game Over state.
                    guard isProgressiveMove(cards: dragStack, source: sourceCol, target: targetCol) else { continue }
                    let freesColumn = dragStack.count == sourceCol.cards.count
                    // Splitting an ordered run is nearly a last resort (just above parking a
                    // card in a free cell): it undoes good work (Leah, 2026-12-12).
                    let splitsRun = len < maxDraggable
                    let score = freesColumn ? 700 : splitsRun ? 150 : 400 + dragStack.count * 20
                    scored.append((HintMove(card: dragStack.first!, sourcePileId: sourceCol.id, targetPileId: targetCol.id,
                        description: "Move \(dragStack.first!.rankString)\(dragStack.first!.suit.symbol) sequence to Tableau."), score))
                    break
                }
            }
        }

        // Free cell to tableau
        for cell in state.freeCells {
            guard let top = cell.topCard else { continue }
            for targetCol in state.tableau where isValidMove(cards: [top], to: targetCol) {
                scored.append((HintMove(card: top, sourcePileId: cell.id, targetPileId: targetCol.id,
                    description: "Move \(top.rankString)\(top.suit.symbol) from Free Cell to Tableau."), 500))
            }
        }

        // Tableau to free cell (last resort)
        for sourceCol in state.tableau {
            guard let top = sourceCol.topCard else { continue }
            for cell in state.freeCells where cell.isEmpty {
                scored.append((HintMove(card: top, sourcePileId: sourceCol.id, targetPileId: cell.id,
                    description: "Move \(top.rankString)\(top.suit.symbol) to Free Cell to clear space."), 100))
                break
            }
        }

        if depth == 0 {
            var enhancedScores: [(HintMove, Int)] = []
            let originalState = self.state
            
            for (move, baseScore) in scored {
                var validSource = false
                var dragStack: [Card] = []
                
                if let cellIdx = self.state.freeCells.firstIndex(where: { $0.id == move.sourcePileId }) {
                    if let cellTop = self.state.freeCells[cellIdx].cards.last, cellTop.id == move.card.id {
                        dragStack = [cellTop]
                        self.state.freeCells[cellIdx].cards.removeLast()
                        validSource = true
                    }
                } else if let srcIdx = self.state.tableau.firstIndex(where: { $0.id == move.sourcePileId }) {
                    if let cardIdx = self.state.tableau[srcIdx].cards.firstIndex(where: { $0.id == move.card.id }) {
                        dragStack = Array(self.state.tableau[srcIdx].cards[cardIdx...])
                        self.state.tableau[srcIdx].cards.removeSubrange(cardIdx...)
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
                } else if let cellIdx = self.state.freeCells.firstIndex(where: { $0.id == move.targetPileId }) {
                    self.state.freeCells[cellIdx].cards.append(contentsOf: dragStack)
                }
                
                // Moving the same card again earns nothing: putting it straight back used to
                // count as "frees a column", so any card into an empty column looked great.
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
        // Autoplay moves cards without further cursor navigation, so a pending keyboard
        // selection could otherwise act on a pile autoplay has already changed.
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
        // Free cells first
        for cell in state.freeCells {
            if let topCard = cell.topCard {
                for foundation in state.foundations {
                    if isValidMove(cards: [topCard], to: foundation) {
                        if isSafeFoundationMove(topCard, in: state.foundations) {
                            return (topCard, cell, foundation)
                        }
                    }
                }
            }
        }
        // Tableau second
        for column in state.tableau {
            if let topCard = column.topCard {
                for foundation in state.foundations {
                    if isValidMove(cards: [topCard], to: foundation) {
                        if isSafeFoundationMove(topCard, in: state.foundations) {
                            return (topCard, column, foundation)
                        }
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
        state = previous
        state.timerSeconds = currentTimerSeconds
        state.isTimerActive = currentIsTimerActive
        isAutoplayRunning = false
        isStuck = false
        pointPopup = nil
        clearHint()
        clearKeyboardCursor()
        checkWinState()
        checkAutocompleteState()
        checkStuckState()
    }

    // Resets only the deck mode on screen — the stats panel shows one mode at a time,
    // so wiping both silently cleared the other mode's record too. Matches Spider's
    // per-suit-count reset and Windows.
    public func resetStatistics() {
        statistics.statsByMode[currentModeKey] = ModeStats()
    }

    // MARK: - Keyboard Navigation
    public var activeCursor: KeyboardCursor?
    public var selectedCardsSource: String?
    
    // Internal coordinate tracking
    private var cursorColumn: Int = 0 // tableau column
    private var topRowColumn: Int = 0 // combined free cell + foundation column
    private var cursorRow: Int = 0 // 0 = Top (Cells/Foundations), 1 = Tableau

    public func enableKeyboardCursorIfNeeded() {
        if activeCursor == nil {
            activeCursor = KeyboardCursor(pileId: state.freeCells[0].id)
            topRowColumn = 0
            cursorRow = 0
        }
    }

    public func clearKeyboardCursor() {
        activeCursor = nil
        selectedCardsSource = nil
        // Reset coordinate trackers too — enableKeyboardCursorIfNeeded() only re-inits
        // topRowColumn/cursorRow, so a stale cursorColumn from a larger board (e.g.
        // 2-deck mode's 10 tableau columns) could otherwise survive into a smaller one
        // and index out of bounds.
        cursorColumn = 0
        topRowColumn = 0
        cursorRow = 0
    }

    public func moveCursorLeft() {
        enableKeyboardCursorIfNeeded()
        if cursorRow == 0 {
            let maxCol = state.freeCells.count + state.foundations.count - 1
            var newCol = topRowColumn - 1
            if newCol < 0 { newCol = maxCol }
            topRowColumn = newCol
        } else {
            let maxCol = state.tableau.count - 1
            var newCol = cursorColumn - 1
            if newCol < 0 { newCol = maxCol }
            cursorColumn = newCol
        }
        updateCursorFromCoordinates()
    }

    public func moveCursorRight() {
        enableKeyboardCursorIfNeeded()
        if cursorRow == 0 {
            let maxCol = state.freeCells.count + state.foundations.count - 1
            var newCol = topRowColumn + 1
            if newCol > maxCol { newCol = 0 }
            topRowColumn = newCol
        } else {
            let maxCol = state.tableau.count - 1
            var newCol = cursorColumn + 1
            if newCol > maxCol { newCol = 0 }
            cursorColumn = newCol
        }
        updateCursorFromCoordinates()
    }

    public func moveCursorUp() {
        enableKeyboardCursorIfNeeded()
        if cursorRow == 1 {
            cursorRow = 0
            updateCursorFromCoordinates()
        }
    }

    public func moveCursorDown() {
        enableKeyboardCursorIfNeeded()
        if cursorRow == 0 {
            cursorRow = 1
            updateCursorFromCoordinates()
        }
    }

    private func updateCursorFromCoordinates() {
        if cursorRow == 0 {
            if topRowColumn < state.freeCells.count {
                activeCursor = KeyboardCursor(pileId: state.freeCells[topRowColumn].id)
            } else {
                activeCursor = KeyboardCursor(pileId: state.foundations[topRowColumn - state.freeCells.count].id)
            }
        } else {
            let pileId = state.tableau[cursorColumn].id
            activeCursor = KeyboardCursor(pileId: pileId)
        }
    }
    
    public func performSpaceAction() {
        enableKeyboardCursorIfNeeded()
        guard let cursor = activeCursor else { return }
        
        if let sourceId = selectedCardsSource {
            if sourceId == cursor.pileId {
                selectedCardsSource = nil
                return
            }
            
            // Find target pile
            let targetPile: Pile?
            if let cellIdx = state.freeCells.firstIndex(where: { $0.id == cursor.pileId }) { targetPile = state.freeCells[cellIdx] }
            else if let fIdx = state.foundations.firstIndex(where: { $0.id == cursor.pileId }) { targetPile = state.foundations[fIdx] }
            else if let tIdx = state.tableau.firstIndex(where: { $0.id == cursor.pileId }) { targetPile = state.tableau[tIdx] }
            else { targetPile = nil }
            
            // Find source pile
            let sourcePile: Pile?
            if let cellIdx = state.freeCells.firstIndex(where: { $0.id == sourceId }) { sourcePile = state.freeCells[cellIdx] }
            else if let fIdx = state.foundations.firstIndex(where: { $0.id == sourceId }) { sourcePile = state.foundations[fIdx] }
            else if let tIdx = state.tableau.firstIndex(where: { $0.id == sourceId }) { sourcePile = state.tableau[tIdx] }
            else { sourcePile = nil }
            
            guard let target = targetPile, let source = sourcePile else {
                selectedCardsSource = nil
                return
            }
            
            let cardsToMove: [Card]
            if source.type == .tableau {
                if let top = source.topCard {
                    var seq = [top]
                    if source.cards.count > 1 {
                        for i in stride(from: source.cards.count - 2, to: -1, by: -1) {
                            let card = source.cards[i]
                            let prev = seq.first!
                            if card.faceUp && card.rank == prev.rank + 1 && card.isRed != prev.isRed {
                                seq.insert(card, at: 0)
                            } else {
                                break
                            }
                        }
                    }
                    cardsToMove = seq
                } else {
                    cardsToMove = []
                }
            } else {
                cardsToMove = source.topCard != nil ? [source.topCard!] : []
            }
            
            if !cardsToMove.isEmpty && isValidMove(cards: cardsToMove, to: target) {
                moveCards(cardsToMove, from: source, to: target)
            }
            selectedCardsSource = nil
        } else {
            let sourcePile: Pile?
            if let cellIdx = state.freeCells.firstIndex(where: { $0.id == cursor.pileId }) { sourcePile = state.freeCells[cellIdx] }
            else if let fIdx = state.foundations.firstIndex(where: { $0.id == cursor.pileId }) { sourcePile = state.foundations[fIdx] }
            else if let tIdx = state.tableau.firstIndex(where: { $0.id == cursor.pileId }) { sourcePile = state.tableau[tIdx] }
            else { sourcePile = nil }
            
            guard let source = sourcePile, !source.isEmpty else { return }
            selectedCardsSource = cursor.pileId
        }
    }
    
    public func autoMoveFocusedCardToFoundations() {
        enableKeyboardCursorIfNeeded()
        guard let cursor = activeCursor else { return }
        
        let sourcePile: Pile?
        if let cellIdx = state.freeCells.firstIndex(where: { $0.id == cursor.pileId }) { sourcePile = state.freeCells[cellIdx] }
        else if let tIdx = state.tableau.firstIndex(where: { $0.id == cursor.pileId }) { sourcePile = state.tableau[tIdx] }
        else { sourcePile = nil }
        
        guard let source = sourcePile, let topCard = source.topCard else { return }
        
        for foundation in state.foundations {
            if isValidMove(cards: [topCard], to: foundation) {
                moveCards([topCard], from: source, to: foundation)
                break
            }
        }
    }
    
    public func autoMoveFocusedCardToFreeCell() {
        enableKeyboardCursorIfNeeded()
        guard let cursor = activeCursor else { return }
        
        let sourcePile: Pile?
        if let tIdx = state.tableau.firstIndex(where: { $0.id == cursor.pileId }) { sourcePile = state.tableau[tIdx] }
        else { sourcePile = nil }
        
        guard let source = sourcePile, let topCard = source.topCard else { return }
        
        for cell in state.freeCells {
            if cell.isEmpty && isValidMove(cards: [topCard], to: cell) {
                moveCards([topCard], from: source, to: cell)
                break
            }
        }
    }
}
