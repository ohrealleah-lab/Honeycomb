package com.leah.honeycomb.klondike

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.leah.honeycomb.Card
import com.leah.honeycomb.Suit
import com.leah.honeycomb.HintCycling
import com.leah.honeycomb.HintCycleState





import com.leah.honeycomb.CardPointPopup





import com.leah.honeycomb.GameTimer
import com.leah.honeycomb.Pile
import com.leah.honeycomb.PileType
import com.leah.honeycomb.SharedGameOptions
import com.leah.honeycomb.UndoStack
import com.leah.honeycomb.WinDetection
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.flow.debounce
import kotlinx.coroutines.launch
import kotlinx.coroutines.delay
import kotlinx.coroutines.Job
import java.util.UUID

@OptIn(kotlinx.coroutines.FlowPreview::class)
class GameViewModel(
    val sharedOptions: SharedGameOptions,
    private val dataStore: androidx.datastore.core.DataStore<androidx.datastore.preferences.core.Preferences>,
    private val bannerCatalog: com.leah.honeycomb.BannerCatalog
) : ViewModel(), com.leah.honeycomb.IdleActionChecking {

    private val _state = MutableStateFlow(GameState())
    val state: StateFlow<GameState> = _state.asStateFlow()

    // FIFO banner queue (milestones, loading flavor, idle nudges) — see
    // com.leah.honeycomb.BannerQueue/BannerCatalog. Mirrors Windows' GameViewModel's
    // own BannerQueue/EnqueueBanner/CheckWinMilestones/CheckLoadingBanner.
    private val bannerQueue = com.leah.honeycomb.BannerQueue(viewModelScope) { sharedOptions.manuallyDismissBanners.value }
    val activeBanner: StateFlow<String?> = bannerQueue.active
    private fun enqueueBanner(text: String) = bannerQueue.enqueue(text)
    fun dismissBanner() = bannerQueue.dismissCurrent()

    // Fires once, exactly on the win that crosses a threshold.
    private fun checkWinMilestones(previousGamesWon: Int, newGamesWon: Int) {
        val thresholds = listOf(
            10 to com.leah.honeycomb.BannerId.MilestonesPlayerReaches10TotalWins,
            100 to com.leah.honeycomb.BannerId.MilestonesPlayerReaches100TotalWins,
            1000 to com.leah.honeycomb.BannerId.MilestonesPlayerReaches1000TotalWins
        )
        for ((threshold, id) in thresholds) {
            if (newGamesWon != threshold || previousGamesWon >= threshold) continue
            val result = bannerCatalog.fire(id)
            if (result is com.leah.honeycomb.BannerFireResult.Message) enqueueBanner(result.text)
        }
    }

    // Fires once per app session, the first time this game's view actually appears.
    private var hasFiredLoadingBannerThisSession = false
    fun checkLoadingBanner() {
        if (hasFiredLoadingBannerThisSession) return
        hasFiredLoadingBannerThisSession = true
        val result = bannerCatalog.fire(bannerCatalog.loadingBannerId())
        if (result is com.leah.honeycomb.BannerFireResult.Message) enqueueBanner(result.text)
    }

    // Ambiance/idle nudge: fires if a full minute passes with no move. Re-armed via a
    // generation token, matching Windows' ScheduleIdleActionCheck.
    private var idleCheckGeneration = 0
    // A game switch counts as player activity: the game being left cancels its pending
    // idle nudge (it would otherwise fire off screen and pop up on return), and the game
    // being entered restarts its minute — see AppContainer.rearmIdleCheck. Mac parity.
    override fun cancelIdleActionCheck() { idleCheckGeneration++ }

    override fun scheduleIdleActionCheck() {
        idleCheckGeneration++
        val generation = idleCheckGeneration
        viewModelScope.launch {
            delay(60000)
            if (idleCheckGeneration != generation || _state.value.hasWon) return@launch
            val result = bannerCatalog.fire(com.leah.honeycomb.BannerId.IdleActionNoActionTakenForOneMinute)
            if (result is com.leah.honeycomb.BannerFireResult.Message) enqueueBanner(result.text)
        }
    }

    fun updateOptions(requested: GameOptions) {
        // Vegas scoring (cash-style buy-in/bankroll) is off on Android, matching iOS.
        val newOptions = requested.copy(isVegasScoring = false)
        val oldOptions = _options.value
        _options.value = newOptions
        saveOptions(newOptions)
        // Vegas Scoring toggling invalidates the current deal (it changes what the score
        // even means) — re-deal without counting a new game, matching Swift's
        // handleOptionsChanged. A Draw Mode change deals a fresh, counted game right away,
        // matching Mac's Options OK handler (drawMode != → startNewGame()); previously
        // Android only applied it at the next deal, leaving the old mode in play.
        if (newOptions.isVegasScoring != oldOptions.isVegasScoring) {
            _vegasBankroll.value = 0
            startNewGame(countAsNewGame = false)
        } else if (newOptions.drawMode != oldOptions.drawMode && newOptions.drawMode != _state.value.drawMode) {
            startNewGame()
        }
    }

    private fun loadOptions(): GameOptions =
        com.leah.honeycomb.PreferencesHelper.getObjectSync(dataStore, "solitaire_options", GameOptions.serializer(), GameOptions())

    private fun saveOptions(options: GameOptions) {
        com.leah.honeycomb.PreferencesHelper.saveObjectAsync(dataStore, "solitaire_options", GameOptions.serializer(), options)
    }

    // Vegas scoring stays off even if an older build saved it on (see updateOptions).
    private val _options = MutableStateFlow(loadOptions().copy(isVegasScoring = false))
    val options: StateFlow<GameOptions> = _options.asStateFlow()

    private val _statistics = MutableStateFlow(run {
        val loaded = com.leah.honeycomb.PreferencesHelper.getObjectSync(dataStore, "klondike_statistics", GameStatistics.serializer(), GameStatistics())
        // One-time migration: if the new highScore/highScoreVegas fields are still at their
        // defaults (0/-5200), read the old standalone keys and fold their values in so
        // existing players don't lose their high scores on first launch after this update.
        val needsMigration = loaded.highScore == 0 || loaded.highScoreVegas == -5200
        if (needsMigration) {
            val oldHighScore = com.leah.honeycomb.PreferencesHelper.getObjectSync(
                dataStore, "high_score", kotlinx.serialization.serializer<Int>(), 0
            )
            val oldHighScoreVegas = com.leah.honeycomb.PreferencesHelper.getObjectSync(
                dataStore, "high_score_vegas", kotlinx.serialization.serializer<Int>(), -5200
            )
            val migrated = loaded.copy(
                highScore = if (loaded.highScore == 0) oldHighScore else loaded.highScore,
                highScoreVegas = if (loaded.highScoreVegas == -5200) oldHighScoreVegas else loaded.highScoreVegas
            )
            // Persist the migrated value immediately so this only runs once.
            com.leah.honeycomb.PreferencesHelper.saveObjectAsync(dataStore, "klondike_statistics", GameStatistics.serializer(), migrated)
            migrated
        } else {
            loaded
        }
    })
    val statistics: StateFlow<GameStatistics> = _statistics.asStateFlow()

    // Reacts to both _statistics changes (new high score recorded) and _options changes
    // (Vegas mode toggled) — combine() ensures re-emission on either source changing,
    // which a plain _statistics.collect{} subscriber would miss when only _options changes.
    val highScore: StateFlow<Int> = combine(_statistics, _options) { stats, opts ->
        if (opts.isVegasScoring) stats.highScoreVegas else stats.highScore
    }.stateIn(
        scope = viewModelScope,
        started = SharingStarted.Eagerly,
        initialValue = if (_options.value.isVegasScoring) _statistics.value.highScoreVegas else _statistics.value.highScore
    )

    private fun updateStatistics(transform: (GameStatistics) -> GameStatistics) {
        val newStats = transform(_statistics.value)
        _statistics.value = newStats
        com.leah.honeycomb.PreferencesHelper.saveObjectAsync(dataStore, "klondike_statistics", GameStatistics.serializer(), newStats)
    }

    private fun saveHighScore(value: Int) {
        updateStatistics { stats ->
            if (_options.value.isVegasScoring) stats.copy(highScoreVegas = value)
            else stats.copy(highScore = value)
        }
    }

    private fun currentHighScore(): Int =
        if (_options.value.isVegasScoring) _statistics.value.highScoreVegas else _statistics.value.highScore

    private val _vegasBankroll = MutableStateFlow(0)
    val vegasBankroll: StateFlow<Int> = _vegasBankroll.asStateFlow()

    private var vegasBankrollAtGameStart = 0

    private val _isAutocompleteAvailable = MutableStateFlow(false)
    val isAutocompleteAvailable: StateFlow<Boolean> = _isAutocompleteAvailable.asStateFlow()

    private val _isAutoplayRunning = MutableStateFlow(false)
    val isAutoplayRunning: StateFlow<Boolean> = _isAutoplayRunning.asStateFlow()

    private val _isStuck = MutableStateFlow(false)
    val isStuck: StateFlow<Boolean> = _isStuck.asStateFlow()

    private val _isStockExhausted = MutableStateFlow(false)
    val isStockExhausted: StateFlow<Boolean> = _isStockExhausted.asStateFlow()

    private val _pointPopup = MutableStateFlow<CardPointPopup?>(null)
    val pointPopup: StateFlow<CardPointPopup?> = _pointPopup.asStateFlow()
    private var pointPopupGeneration: Int = 0

    private val undoStack = UndoStack<GameState>()
    private var initialState: GameState? = null

    private val gameTimer = GameTimer(viewModelScope)
    
    private var recycleCountAtStuck: Int? = null
    var hasDrawnFromStockThisGame = false
    var hasShownIdleStockHintThisGame = false
    var gameGeneration = 0
        private set

    val canUndo: Boolean
        // Allowed mid-autoplay: undoLastAction() cancels it and reverts to the single
        // pre-autocomplete snapshot, matching Mac (the source of truth).
        get() = undoStack.canUndo && !_state.value.hasWon

    // Ported from shared/ViewModels/GameViewModel.swift:972-1191 — ranked/scored hint
    // candidates with 1-ply lookahead, cycling through the ranked queue on repeated taps
    // (via the shared HintCycling engine), auto-clearing after 2s.
    data class HintMove(
        val card: Card,
        val sourcePileId: String,
        val targetPileId: String,
        val description: String
    )

    private val _activeHint = MutableStateFlow<HintMove?>(null)
    val activeHint: StateFlow<HintMove?> = _activeHint.asStateFlow()

    private var hintQueue: List<HintMove> = emptyList()
    private var hintQueueIndex: Int = 0
    private var hintClearJob: Job? = null
    private var lastMoveSourceId: String? = null
    private var lastMoveTargetId: String? = null

    fun findHint() {
        hintClearJob?.cancel()
        val cycled = HintCycling.findHint(
            current = HintCycleState(activeHint = _activeHint.value, hintQueue = hintQueue, hintQueueIndex = hintQueueIndex),
            collectHints = { collectHints() },
            label = { hint, index, total -> labeled(hint, index, total) },
            noHintFallback = {
                HintMove(Card(suit = Suit.Spades, rank = 1, faceUp = false), "", "", "No such luck, friend! Try a new game!")
            }
        )
        _activeHint.value = cycled.activeHint
        hintQueue = cycled.hintQueue
        hintQueueIndex = cycled.hintQueueIndex
        scheduleHintClear()
    }

    fun clearHint() {
        hintClearJob?.cancel()
        _activeHint.value = null
        hintQueue = emptyList()
        hintQueueIndex = 0
        lastMoveSourceId = null
        lastMoveTargetId = null
    }

    private fun scheduleHintClear() {
        hintClearJob?.cancel()
        hintClearJob = viewModelScope.launch {
            delay(2000)
            _activeHint.value = null
            hintQueue = emptyList()
            hintQueueIndex = 0
        }
    }

    private fun labeled(hint: HintMove, index: Int, total: Int): HintMove {
        val prefix = if (total > 1) "[${index + 1}/$total] " else ""
        return hint.copy(description = prefix + hint.description)
    }

    private fun isSafeFoundationMove(card: Card, foundations: List<Pile>): Boolean {
        if (card.rank <= 2) return true
        val isRed = card.suit == Suit.Hearts || card.suit == Suit.Diamonds
        val reqRank = card.rank - 1
        var safeCount = 0
        for (foundation in foundations) {
            val top = foundation.topCard
            if (top != null) {
                val topIsRed = top.suit == Suit.Hearts || top.suit == Suit.Diamonds
                if (topIsRed != isRed && top.rank >= reqRank) safeCount++
            }
        }
        return safeCount == 2
    }

    // This card can go up to a foundation right now without ever being missed.
    private fun canSafelyGoUp(card: Card, foundations: List<Pile>): Boolean =
        isSafeFoundationMove(card, foundations) && foundations.any { isValidMove(listOf(card), it) }

    // A column move for a card that can safely go up instead: kept in the list, but it never
    // comes before sending the card up (same as the Mac).
    private val parkInsteadOfUpScore = 10

    // Ported from evaluateImmediateMoves(depth:) — depth 0 does the real 1-ply lookahead
    // (mutate a copy of state, recurse at depth 1, discount the best follow-up score by
    // 0.8, restore state); depth 1 is just the base scored-candidate list, no recursion.
    private fun evaluateImmediateMoves(depth: Int = 0, stateOverride: GameState? = null): List<Pair<HintMove, Int>> {
        val st = stateOverride ?: _state.value
        var scored = mutableListOf<Pair<HintMove, Int>>()

        val topWaste = st.waste.topCard
        if (topWaste != null) {
            for (foundation in st.foundations) {
                if (isValidMove(listOf(topWaste), foundation)) {
                    val score = if (isSafeFoundationMove(topWaste, st.foundations)) 1000 else 200
                    scored.add(HintMove(topWaste, st.waste.id, foundation.id, "Move ${topWaste.rankString}${topWaste.suit.symbol} from Waste to Foundation.") to score)
                }
            }
        }
        for (col in st.tableau) {
            val top = col.topCard ?: continue
            for (foundation in st.foundations) {
                if (isValidMove(listOf(top), foundation)) {
                    val score = if (isSafeFoundationMove(top, st.foundations)) 1000 else 200
                    scored.add(HintMove(top, col.id, foundation.id, "Move ${top.rankString}${top.suit.symbol} to Foundation.") to score)
                }
            }
        }

        if (topWaste != null) {
            val score = if (canSafelyGoUp(topWaste, st.foundations)) parkInsteadOfUpScore else 300
            for (targetCol in st.tableau) {
                if (isValidMove(listOf(topWaste), targetCol)) {
                    scored.add(HintMove(topWaste, st.waste.id, targetCol.id, "Move ${topWaste.rankString}${topWaste.suit.symbol} from Waste to Tableau.") to score)
                }
            }
        }

        // Tableau-to-tableau — every sub-run start within the face-up portion, matching
        // hasValidMoves()'s own search exactly (not just the whole face-up run).
        for (col in st.tableau) {
            val firstFaceUpIdx = col.cards.indexOfFirst { it.faceUp }
            if (firstFaceUpIdx == -1) continue
            for (startIdx in firstFaceUpIdx until col.cards.size) {
                val dragStack = col.cards.subList(startIdx, col.cards.size)
                val goesUpInstead = dragStack.size == 1 && canSafelyGoUp(dragStack[0], st.foundations)
                for (targetCol in st.tableau) {
                    if (targetCol.id == col.id) continue
                    if (!isValidMove(dragStack, targetCol)) continue
                    if (!isProgressiveMove(dragStack, col, targetCol, st.tableau, st.foundations)) continue

                    val emptiesColumn = startIdx == 0
                    val revealsHidden = startIdx == firstFaceUpIdx && firstFaceUpIdx > 0
                    val vacateBonus = if (emptiesColumn) 250 else 0
                    val first = dragStack.first()

                    when {
                        revealsHidden -> {
                            val faceDownCount = firstFaceUpIdx
                            scored.add(HintMove(first, col.id, targetCol.id, "Move ${first.rankString}${first.suit.symbol} — Reveal 1 face-down card.") to (if (goesUpInstead) parkInsteadOfUpScore else 500 + faceDownCount * 150 + vacateBonus))
                        }
                        !targetCol.isEmpty -> {
                            val targetTop = targetCol.topCard!!
                            scored.add(HintMove(first, col.id, targetCol.id, "Move ${first.rankString}${first.suit.symbol} to ${targetTop.rankString}${targetTop.suit.symbol}.") to (if (goesUpInstead) parkInsteadOfUpScore else 150 + vacateBonus))
                        }
                        else -> {
                            val score = if (emptiesColumn) 50 else 150
                            scored.add(HintMove(first, col.id, targetCol.id, "Move ${first.rankString}${first.suit.symbol} to an empty column.") to score)
                        }
                    }
                }
            }
        }

        // Stock / recycle — only suggested if it actually reaches a playable card.
        if (!st.stock.isEmpty && hasPlayableStockCard()) {
            scored.add(HintMove(Card(suit = Suit.Spades, rank = 1, faceUp = false), st.stock.id, st.waste.id, "Draw from Stock pile.") to 50)
        } else if (canRecycleStock && hasPlayableWasteCard()) {
            scored.add(HintMove(Card(suit = Suit.Spades, rank = 1, faceUp = false), st.waste.id, st.stock.id, "Recycle Waste pile to Stock.") to 20)
        }

        if (depth == 0) {
            val originalState = _state.value
            val enhanced = mutableListOf<Pair<HintMove, Int>>()

            for ((move, baseScore) in scored) {
                if (move.sourcePileId.isEmpty() || move.sourcePileId == st.stock.id || (move.sourcePileId == st.waste.id && move.targetPileId == st.stock.id)) {
                    enhanced.add(move to baseScore)
                    continue
                }

                var validSource = false
                var dragStack: List<Card> = emptyList()
                var working = originalState

                if (move.sourcePileId == working.waste.id) {
                    val wasteTop = working.waste.cards.lastOrNull()
                    if (wasteTop != null && wasteTop.id == move.card.id) {
                        dragStack = listOf(wasteTop)
                        working = working.copy(waste = working.waste.copy(cards = working.waste.cards.dropLast(1)))
                        validSource = true
                    }
                } else {
                    val srcIdx = working.tableau.indexOfFirst { it.id == move.sourcePileId }
                    if (srcIdx != -1) {
                        val cardIdx = working.tableau[srcIdx].cards.indexOfFirst { it.id == move.card.id }
                        if (cardIdx != -1) {
                            dragStack = working.tableau[srcIdx].cards.subList(cardIdx, working.tableau[srcIdx].cards.size)
                            val newTableau = working.tableau.toMutableList()
                            var remaining = newTableau[srcIdx].cards.subList(0, cardIdx).toMutableList()
                            if (remaining.isNotEmpty() && !remaining.last().faceUp) {
                                remaining[remaining.size - 1] = remaining.last().copy(faceUp = true)
                            }
                            newTableau[srcIdx] = newTableau[srcIdx].copy(cards = remaining)
                            working = working.copy(tableau = newTableau)
                            validSource = true
                        }
                    }
                }

                if (!validSource) {
                    enhanced.add(move to baseScore)
                    continue
                }

                val tgtTabIdx = working.tableau.indexOfFirst { it.id == move.targetPileId }
                working = if (tgtTabIdx != -1) {
                    val newTableau = working.tableau.toMutableList()
                    newTableau[tgtTabIdx] = newTableau[tgtTabIdx].copy(cards = newTableau[tgtTabIdx].cards + dragStack)
                    working.copy(tableau = newTableau)
                } else {
                    val tgtFoundIdx = working.foundations.indexOfFirst { it.id == move.targetPileId }
                    if (tgtFoundIdx != -1) {
                        val newFoundations = working.foundations.toMutableList()
                        newFoundations[tgtFoundIdx] = newFoundations[tgtFoundIdx].copy(cards = newFoundations[tgtFoundIdx].cards + dragStack)
                        working.copy(foundations = newFoundations)
                    } else working
                }

                // Moving the same card again earns nothing: parking a card on a column used to
                // be paid for the foundation move it could have made straight away.
                val nextLevel = evaluateImmediateMoves(depth = 1, stateOverride = working)
                    .filter { it.first.card.id != move.card.id }

                val bestNext = nextLevel.maxByOrNull { it.second }
                if (bestNext != null) {
                    enhanced.add(move to (baseScore + (bestNext.second * 0.8).toInt()))
                } else {
                    enhanced.add(move to baseScore)
                }
            }
            scored = enhanced
        }

        return scored
    }

    private fun collectHints(): List<HintMove> {
        val scored = evaluateImmediateMoves(depth = 0)
        val src = lastMoveSourceId
        val tgt = lastMoveTargetId
        val filtered = if (src != null && tgt != null) {
            scored.filter { (hint, _) -> !(hint.sourcePileId == tgt && hint.targetPileId == src) }
        } else scored
        val candidates = filtered.ifEmpty { scored }
        return candidates.sortedByDescending { it.second }.map { it.first }
    }

    val maxRecycles: Int?
        get() = if (_options.value.isVegasScoring) {
            if (_state.value.drawMode == DrawMode.DrawThree) 2 else 0
        } else null

    val canRecycleStock: Boolean
        get() {
            if (_state.value.waste.isEmpty) return false
            val maxRec = maxRecycles
            return if (maxRec != null) _state.value.recyclesCount < maxRec else true
        }


    init {
        val defaultState = GameState()
        val savedState = com.leah.honeycomb.PreferencesHelper.getObjectSync(
            dataStore, "klondike_saved_state", GameState.serializer(), defaultState
        )
        
        val savedInitialState = com.leah.honeycomb.PreferencesHelper.getObjectSync(
            dataStore, "klondike_saved_initial_state", GameState.serializer(), defaultState
        )

        if (savedState != defaultState && !savedState.hasWon) {
            val restoredState = savedState.copy(isTimerActive = false)
            _state.value = restoredState
            initialState = if (savedInitialState != defaultState) savedInitialState else restoredState
            
            // The Vegas bankroll starts from $0 on every launch, like classic MS Solitaire
            // (and Mac/Windows) — so the restored game is this session's first: the
            // bankroll is just its own buy-in plus what it has earned so far.
            if (_options.value.isVegasScoring) {
                vegasBankrollAtGameStart = initialState!!.score
                _vegasBankroll.value = vegasBankrollAtGameStart + (restoredState.score - initialState!!.score)
            } else {
                vegasBankrollAtGameStart = 0
                _vegasBankroll.value = 0
            }
            // Derived flags (autocomplete available, stuck) aren't persisted — recompute
            // them for the restored board, or the Autocomplete button stays hidden until
            // the player happens to make another move. Posted (not immediate) so it runs
            // after construction finishes and every property initializer below has run.
            viewModelScope.launch(kotlinx.coroutines.Dispatchers.Main) {
                checkAutocompleteState()
                checkStuckState()
            }
        } else {
            startNewGame()
        }

        viewModelScope.launch {
            _state.debounce(500).collect { currentState ->
                val toSave = if (currentState.hasWon) defaultState else currentState.copy(
                    vegasBankroll = _vegasBankroll.value,
                    vegasBankrollAtGameStart = vegasBankrollAtGameStart
                )
                com.leah.honeycomb.PreferencesHelper.saveObjectAsync(
                    dataStore, "klondike_saved_state", GameState.serializer(), toSave
                )
            }
        }
    }

    // Set by the player's first move of a deal and kept through Undo/Restart (both put
    // movesCount back to 0) — so undoing or restarting a losing game and then dealing a
    // new one still counts as abandoning it and breaks the streak. Mac's movedThisDeal.
    private var movedThisDeal = false

    private fun saveStateForUndo() {
        if (_isAutoplayRunning.value) return
        movedThisDeal = true
        undoStack.push(_state.value)
    }

    fun startTimerIfNeeded() {
        if (sharedOptions.noStressMode.value) {
            // Called on every move — a move made with No Stress on taints this game's time.
            if (!_state.value.untimedThisGame) _state.update { it.copy(untimedThisGame = true) }
            return
        }
        gameTimer.start(
            checkActive = { _state.value.isTimerActive },
            onSetActive = { active -> _state.update { it.copy(isTimerActive = active) } },
            tick = { _state.update { it.copy(timerSeconds = it.timerSeconds + 1) } }
        )
    }

    // Background pause/resume for the board's lifecycle observer. The "was running" flag
    // lives here, not in the composable, because a rotation destroys and recreates the
    // board: ON_STOP (pause) fires on the old one and ON_START on the new one, and a
    // flag held in composition would be lost in between, leaving the clock paused until
    // the next move.
    private var resumeTimerOnForeground = false

    fun pauseTimerForBackground() {
        resumeTimerOnForeground = _state.value.isTimerActive
        stopTimer()
    }

    fun resumeTimerAfterBackground() {
        if (!resumeTimerOnForeground) return
        resumeTimerOnForeground = false
        startTimerIfNeeded()
    }

    fun stopTimer() {
        gameTimer.stop(onSetActive = { active -> _state.update { it.copy(isTimerActive = active) } })
    }

    // Reacts to No Stress Mode toggling mid-game — only starts/stops the timer, never
    // touches the board. Matches Swift's reactToNoStressModeChange.
    fun reactToNoStressModeChange() {
        // Toggling mid-game (either way) means this game's clock no longer covers the whole
        // game — see GameState.untimedThisGame.
        if (_state.value.movesCount > 0 && !_state.value.hasWon) _state.update { it.copy(untimedThisGame = true) }
        if (!sharedOptions.noStressMode.value) {
            if (_state.value.movesCount > 0 && !_state.value.hasWon) {
                startTimerIfNeeded()
            }
        } else if (_state.value.isTimerActive) {
            stopTimer()
            _state.update { it.copy(timerSeconds = 0) }
        }
    }

    override fun onCleared() {
        super.onCleared()
        stopTimer()
    }

    fun startNewGame(countAsNewGame: Boolean = true) {
        stopTimer()
        clearHint()

        val currentState = _state.value
        val abandonedPlayedGame = (currentState.movesCount > 0 || movedThisDeal) && !currentState.hasWon
        movedThisDeal = false
        if (abandonedPlayedGame) {
            updateStatistics { it.copy(currentStreak = 0) }
        }

        if (countAsNewGame) {
            if (_statistics.value.gamesPlayed == 0) {
                val result = bannerCatalog.fire(com.leah.honeycomb.BannerId.MilestonesFirstLaunchEver)
                if (result is com.leah.honeycomb.BannerFireResult.Message) enqueueBanner(result.text)
            }
            updateStatistics { it.copy(gamesPlayed = it.gamesPlayed + 1) }
        } else {
            if (_options.value.isVegasScoring && currentState.movesCount > 0) {
                _vegasBankroll.update { it - -5200 }
            }
        }

        undoStack.clear()

        val deck = mutableListOf<Card>()
        for (suit in Suit.entries) {
            for (rank in 1..13) {
                deck.add(Card(id = UUID.randomUUID(), suit = suit, rank = rank, faceUp = false))
            }
        }
        deck.shuffle()
        com.leah.honeycomb.audio.UISound.play("shuffle")

        val tableau = mutableListOf<Pile>()
        var deckIndex = 0
        for (i in 0 until 7) {
            val cards = mutableListOf<Card>()
            for (j in 0..i) {
                var card = deck[deckIndex++]
                if (j == i) card = card.copy(faceUp = true)
                cards.add(card)
            }
            tableau.add(Pile(id = "tableau_$i", type = PileType.Tableau, cards = cards))
        }

        val stockCards = mutableListOf<Card>()
        while (deckIndex < deck.size) {
            stockCards.add(deck[deckIndex++])
        }
        val stock = Pile(id = "stock", type = PileType.Stock, cards = stockCards)
        val waste = Pile(id = "waste", type = PileType.Waste, cards = emptyList())
        val foundations = listOf(
            Pile(id = "foundation_Spades", type = PileType.Foundation, cards = emptyList()),
            Pile(id = "foundation_Clubs", type = PileType.Foundation, cards = emptyList()),
            Pile(id = "foundation_Diamonds", type = PileType.Foundation, cards = emptyList()),
            Pile(id = "foundation_Hearts", type = PileType.Foundation, cards = emptyList())
        )

        val initialScore = if (_options.value.isVegasScoring) -5200 else 0
        if (_options.value.isVegasScoring) {
            _vegasBankroll.update { it + initialScore }
            vegasBankrollAtGameStart = _vegasBankroll.value
        }

        val newState = GameState(
            stock = stock,
            waste = waste,
            foundations = foundations,
            tableau = tableau,
            score = initialScore,
            movesCount = 0,
            timerSeconds = 0,
            isTimerActive = false,
            drawMode = _options.value.drawMode,
            hasWon = false,
            recyclesCount = 0
        )
        
        _state.value = newState
        initialState = newState
        // No bannerQueue.clear() here (Mac parity): it wiped the first-launch banner
        // queued just above, and any win-milestone banner still waiting from the last game.
        scheduleIdleActionCheck()

        val toSaveInitial = newState.copy(
            vegasBankroll = _vegasBankroll.value,
            vegasBankrollAtGameStart = vegasBankrollAtGameStart
        )
        com.leah.honeycomb.PreferencesHelper.saveObjectAsync(
            dataStore, "klondike_saved_initial_state", GameState.serializer(), toSaveInitial
        )
        
        _isAutocompleteAvailable.value = false
        _isAutoplayRunning.value = false
        _isStuck.value = false
        _isStockExhausted.value = false
        recycleCountAtStuck = null
        hasDrawnFromStockThisGame = false
        hasShownIdleStockHintThisGame = false
        gameGeneration += 1
    }

    fun restartCurrentGame() {
        val initial = initialState ?: return
        stopTimer()
        clearHint()
        undoStack.clear()

        // A won game is over, so replaying its deal is a new game on the same deal: it
        // counts as played. Otherwise re-winning it adds another win (and streak) with no
        // game played, and repeating that pushes the win rate past 100%. (Mac parity.)
        // In Vegas that also means a fresh buy-in, and the won game's winnings are kept
        // rather than rolled back.
        if (_state.value.hasWon) {
            movedThisDeal = false // a fresh playthrough of the won deal
            updateStatistics { it.copy(gamesPlayed = it.gamesPlayed + 1) }
            if (_options.value.isVegasScoring) {
                _vegasBankroll.value += -5200
                vegasBankrollAtGameStart = _vegasBankroll.value
            }
        } else if (_options.value.isVegasScoring) {
            _vegasBankroll.value = vegasBankrollAtGameStart
        }
        _state.value = initial
        _isAutocompleteAvailable.value = false
        _isAutoplayRunning.value = false
        _isStuck.value = false
        _isStockExhausted.value = false
        recycleCountAtStuck = null
        hasDrawnFromStockThisGame = false
        hasShownIdleStockHintThisGame = false
        gameGeneration += 1
    }

    fun drawCard() {
        if (_state.value.stock.isEmpty) {
            if (!canRecycleStock) return
            recycleStock()
            return
        }

        clearHint()
        saveStateForUndo()
        hasDrawnFromStockThisGame = true
        startTimerIfNeeded()

        val currentState = _state.value
        val count = if (currentState.drawMode == DrawMode.DrawOne) 1 else minOf(3, currentState.stock.cards.size)
        val drawn = mutableListOf<Card>()

        val stockCards = currentState.stock.cards.toMutableList()
        for (i in 0 until count) {
            if (stockCards.isNotEmpty()) {
                val card = stockCards.removeLast().copy(faceUp = true)
                drawn.add(card)
            }
        }

        val wasteCards = currentState.waste.cards.toMutableList()
        wasteCards.addAll(drawn)

        _state.value = currentState.copy(
            stock = currentState.stock.copy(cards = stockCards),
            waste = currentState.waste.copy(cards = wasteCards),
            wasteDisplayCount = drawn.size,
            movesCount = currentState.movesCount + 1
        )
        scheduleIdleActionCheck()

        checkAutocompleteState()
        checkStuckState()
    }

    fun recycleStock() {
        val currentState = _state.value
        if (!currentState.stock.isEmpty || currentState.waste.isEmpty) return
        if (!canRecycleStock) return

        clearHint()
        saveStateForUndo()
        com.leah.honeycomb.audio.UISound.play("shuffle")

        val recycled = currentState.waste.cards.map { it.copy(faceUp = false) }.reversed()
        _state.value = currentState.copy(
            stock = currentState.stock.copy(cards = recycled),
            waste = currentState.waste.copy(cards = emptyList()),
            wasteDisplayCount = 0,
            movesCount = currentState.movesCount + 1,
            recyclesCount = currentState.recyclesCount + 1
        )
        scheduleIdleActionCheck()
        hasDrawnFromStockThisGame = true
        checkStuckState()
    }

    fun isValidMove(cards: List<Card>, targetPile: Pile): Boolean {
        val firstCard = cards.firstOrNull() ?: return false

        if (cards.size > 1) {
            for (i in 0 until cards.size - 1) {
                if (cards[i].rank != cards[i+1].rank + 1 || cards[i].isRed == cards[i+1].isRed) {
                    return false
                }
            }
        }

        return when (targetPile.type) {
            PileType.Tableau -> {
                if (targetPile.isEmpty) {
                    firstCard.rank == 13
                } else {
                    val topCard = targetPile.topCard ?: return false
                    firstCard.rank == topCard.rank - 1 && firstCard.isRed != topCard.isRed
                }
            }
            PileType.Foundation -> {

                if (cards.size != 1) return false
                if (targetPile.isEmpty) {
                    firstCard.rank == 1
                } else {
                    val topCard = targetPile.topCard ?: return false
                    firstCard.suit == topCard.suit && firstCard.rank == topCard.rank + 1
                }
            }
            else -> false
        }
    }

    fun moveCards(cards: List<Card>, sourcePile: Pile, targetPile: Pile): Boolean {
        if (!isValidMove(cards, targetPile)) return false
        // Board state is about to change under any still-showing hint — clear it first,
        // then record this move so the next findHint() can filter out its exact reverse.
        clearHint()
        lastMoveSourceId = sourcePile.id
        lastMoveTargetId = targetPile.id
        saveStateForUndo()
        startTimerIfNeeded()
        com.leah.honeycomb.audio.UISound.play("snap")

        val cardIds = cards.map { it.id }.toSet()
        var revealedFaceDownCard = false
        var revealedCardId: UUID? = null

        val currentState = _state.value
        val stockCards = currentState.stock.cards.toMutableList()
        val wasteCards = currentState.waste.cards.toMutableList()
        val tableau = currentState.tableau.toMutableList()
        val foundations = currentState.foundations.toMutableList()
        var newWasteDisplayCount = currentState.wasteDisplayCount

        when (sourcePile.type) {
            PileType.Stock -> stockCards.removeAll { it.id in cardIds }
            PileType.Waste -> {
                wasteCards.removeAll { it.id in cardIds }
                newWasteDisplayCount = maxOf(0, newWasteDisplayCount - cardIds.size)
                if (newWasteDisplayCount == 0 && wasteCards.isNotEmpty()) {
                    newWasteDisplayCount = if (currentState.drawMode == DrawMode.DrawOne) 1 else minOf(3, wasteCards.size)
                }
            }
            PileType.Tableau -> {
                val idx = tableau.indexOfFirst { it.id == sourcePile.id }
                if (idx != -1) {
                    val colCards = tableau[idx].cards.toMutableList()
                    colCards.removeAll { it.id in cardIds }
                    if (colCards.isNotEmpty() && !colCards.last().faceUp) {
                        colCards[colCards.size - 1] = colCards.last().copy(faceUp = true)
                        revealedFaceDownCard = true
                        revealedCardId = colCards.last().id
                    }
                    tableau[idx] = tableau[idx].copy(cards = colCards)
                }
            }
            PileType.Foundation -> {

                val idx = foundations.indexOfFirst { it.id == sourcePile.id }
                if (idx != -1) {
                    val fCards = foundations[idx].cards.toMutableList()
                    fCards.removeAll { it.id in cardIds }
                    foundations[idx] = foundations[idx].copy(cards = fCards)
                }
            }
            else -> {}
        }

        when (targetPile.type) {
            PileType.Tableau -> {
                val idx = tableau.indexOfFirst { it.id == targetPile.id }
                if (idx != -1) {
                    val colCards = tableau[idx].cards.toMutableList()
                    colCards.addAll(cards)
                    tableau[idx] = tableau[idx].copy(cards = colCards)
                }
            }
            PileType.Foundation -> {

                val idx = foundations.indexOfFirst { it.id == targetPile.id }
                if (idx != -1) {
                    val fCards = foundations[idx].cards.toMutableList()
                    fCards.addAll(cards)
                    foundations[idx] = foundations[idx].copy(cards = fCards)
                }
            }
            else -> {}
        }

        _state.value = currentState.copy(
            stock = currentState.stock.copy(cards = stockCards),
            waste = currentState.waste.copy(cards = wasteCards),
            wasteDisplayCount = newWasteDisplayCount,
            tableau = tableau,
            foundations = foundations,
            movesCount = currentState.movesCount + 1
        )
        scheduleIdleActionCheck()

        adjustScore(sourcePile.type, targetPile.type, revealedFaceDownCard)
        updatePointPopup(cards.lastOrNull(), sourcePile.type, targetPile.type, revealedFaceDownCard, revealedCardId)
        
        checkWinState()
        checkAutocompleteState()
        checkStuckState()
        return true
    }

    fun doubleClickMoveToFoundation(card: Card, sourcePile: Pile): Boolean {
        if (sourcePile.topCard?.id != card.id) return false
        for (foundation in _state.value.foundations) {
            if (isValidMove(listOf(card), foundation)) {
                return moveCards(listOf(card), sourcePile, foundation)
            }
        }
        return false
    }

    private fun adjustScore(source: PileType, target: PileType, revealedFaceDownCard: Boolean) {
        var scoreDelta = 0
        var vegasDelta = 0

        if (_options.value.isVegasScoring) {
            if (target == PileType.Foundation && source != PileType.Foundation) {
                scoreDelta = 500; vegasDelta = 500
            } else if (source == PileType.Foundation && target == PileType.Tableau) {
                scoreDelta = -500; vegasDelta = -500
            }
        } else {
            if (target == PileType.Foundation && source != PileType.Foundation) {
                scoreDelta = 10
            } else if ((source == PileType.Stock || source == PileType.Waste) && target == PileType.Tableau) {
                scoreDelta = 5
            } else if (source == PileType.Foundation && target == PileType.Tableau) {
                scoreDelta = -15
            }
            if (revealedFaceDownCard) {
                scoreDelta += 5
            }
        }

        if (scoreDelta != 0) {
            _state.update { it.copy(score = it.score + scoreDelta) }
        }
        if (vegasDelta != 0) {
            _vegasBankroll.update { it + vegasDelta }
        }
    }

    private fun updatePointPopup(anchorCard: Card?, source: PileType, target: PileType, revealedFaceDownCard: Boolean, revealedCardId: UUID?) {
        if (!sharedOptions.honeyMode.value || _isAutoplayRunning.value) return
        val popup: CardPointPopup? = if (_options.value.isVegasScoring) {
            if (target == PileType.Foundation && source != PileType.Foundation && anchorCard != null) {
                CardPointPopup(anchorCard.id, "+$5", true)
            } else if (source == PileType.Foundation && target == PileType.Tableau && anchorCard != null) {
                CardPointPopup(anchorCard.id, "-$5", false)
            } else null
        } else {
            if (target == PileType.Foundation && source != PileType.Foundation && anchorCard != null) {
                CardPointPopup(anchorCard.id, "+10", true)
            } else if ((source == PileType.Stock || source == PileType.Waste) && target == PileType.Tableau && anchorCard != null) {
                CardPointPopup(anchorCard.id, "+5", true)
            } else if (source == PileType.Foundation && target == PileType.Tableau && anchorCard != null) {
                CardPointPopup(anchorCard.id, "-15", false)
            } else if (revealedFaceDownCard && revealedCardId != null) {
                CardPointPopup(revealedCardId, "+5", true)
            } else null
        }

        if (popup != null) {
            pointPopupGeneration += 1
            val generation = pointPopupGeneration
            _pointPopup.value = popup
            viewModelScope.launch {
                delay(1000)
                if (pointPopupGeneration == generation) {
                    _pointPopup.value = null
                }
            }
        }
    }

    fun checkWinState() {
        val totalFoundationCards = _state.value.foundations.sumOf { it.cards.size }
        if (WinDetection.hasWon(totalFoundationCards, 52, _state.value.hasWon)) {
            _state.update { it.copy(hasWon = true) }
            stopTimer()
            com.leah.honeycomb.audio.UISound.play("victory")

            val timeInSeconds = if (_state.value.untimedThisGame) 0 else _state.value.timerSeconds
            if (!_options.value.isVegasScoring && timeInSeconds > 0) {
                val scorePenalty = 2 * (timeInSeconds / 10)
                var newScore = maxOf(0, _state.value.score - scorePenalty)
                newScore += 700000 / timeInSeconds
                _state.update { it.copy(score = newScore) }
            }
            if (_state.value.score > currentHighScore()) {
                saveHighScore(_state.value.score)
            }

            // Gate the time fields on timeInSeconds > 0 so a No-Stress zero-time win
            // doesn't skew averageWinningTime/shortestWinTime — matches iOS.
            val previousGamesWon = _statistics.value.gamesWon
            updateStatistics { stats ->
                val newStreak = stats.currentStreak + 1
                var updated = stats.copy(
                    gamesWon = stats.gamesWon + 1,
                    currentStreak = newStreak,
                    longestStreak = maxOf(stats.longestStreak, newStreak)
                )
                if (timeInSeconds > 0) {
                    val newShortest = if (stats.winningGamesCount == 0) timeInSeconds else minOf(stats.shortestWinTime, timeInSeconds)
                    updated = updated.copy(
                        totalWinningTime = updated.totalWinningTime + timeInSeconds,
                        winningGamesCount = updated.winningGamesCount + 1,
                        shortestWinTime = newShortest
                    )
                }
                updated
            }
            checkWinMilestones(previousGamesWon, _statistics.value.gamesWon)
        }
    }

    fun checkAutocompleteState() {
        val stockEmpty = _state.value.stock.isEmpty
        val wasteEmpty = _state.value.waste.isEmpty
        val allTableauFaceUp = _state.value.tableau.all { pile -> pile.cards.all { it.faceUp } }
        val allCardsCount = _state.value.tableau.sumOf { it.cards.size } + _state.value.foundations.sumOf { it.cards.size }
        _isAutocompleteAvailable.value = stockEmpty && wasteEmpty && allTableauFaceUp && allCardsCount == 52 && !_state.value.hasWon
    }

    fun checkStuckState() {
        if (_state.value.hasWon || _isAutocompleteAvailable.value) {
            _isStuck.value = false
            _isStockExhausted.value = false
            recycleCountAtStuck = null
            return
        }

        _isStockExhausted.value = _state.value.stock.isEmpty && !canRecycleStock

        val hasMoves = hasValidMoves()
        if (hasMoves) {
            _isStuck.value = false
            recycleCountAtStuck = null
        } else {
            if (_isStockExhausted.value) {
                _isStuck.value = true
            } else if (_options.value.isVegasScoring) {
                _isStuck.value = false
            } else {
                if (recycleCountAtStuck == null) recycleCountAtStuck = _state.value.recyclesCount
                if (_state.value.recyclesCount > (recycleCountAtStuck ?: 0)) {
                    _isStuck.value = true
                } else {
                    _isStuck.value = false
                }
            }
        }
    }

    fun undoLastAction() {
        // Never past a recorded win: recordWin() already persisted gamesWon/streak, so
        // reverting the board and winning again would count the same game twice. The UI
        // gates this via canUndo, but the method itself shouldn't depend on that (Spider's
        // undo already guards the same way).
        if (_state.value.hasWon) return
        val previous = undoStack.pop() ?: return
        clearHint()
        val currentTimerSeconds = _state.value.timerSeconds
        val currentIsTimerActive = _state.value.isTimerActive
        val scoreBeforeUndo = _state.value.score

        var restoredState = previous.copy(
            timerSeconds = currentTimerSeconds,
            isTimerActive = currentIsTimerActive,
            untimedThisGame = _state.value.untimedThisGame
        )

        if (!_options.value.isVegasScoring) {
            val pointsEarned = scoreBeforeUndo - restoredState.score
            restoredState = restoredState.copy(score = restoredState.score - maxOf(0, pointsEarned))
        }

        if (_options.value.isVegasScoring) {
            val initial = initialState
            if (initial != null) {
                _vegasBankroll.value = vegasBankrollAtGameStart + (restoredState.score - initial.score)
            }
        }

        _state.value = restoredState
        _isAutoplayRunning.value = false
        _isStuck.value = false
        _pointPopup.value = null
        
        checkWinState()
        checkAutocompleteState()
        checkStuckState()
    }
    
    // Autocomplete Logic
    fun runAutocomplete() {
        if (!_isAutocompleteAvailable.value || _isAutoplayRunning.value) return
        saveStateForUndo()
        _isAutoplayRunning.value = true
        animateNextAutocompleteMove()
    }

    private fun animateNextAutocompleteMove() {
        if (!_isAutoplayRunning.value) return
        val nextMove = findNextFoundationMove()
        if (nextMove != null) {
            moveCards(listOf(nextMove.first), nextMove.second, nextMove.third)
            viewModelScope.launch {
                delay(150)
                animateNextAutocompleteMove()
            }
        } else {
            _isAutoplayRunning.value = false
            checkWinState()
        }
    }

    private fun findNextFoundationMove(): Triple<Card, Pile, Pile>? {
        val topWaste = _state.value.waste.topCard
        if (topWaste != null) {
            for (f in _state.value.foundations) {
                if (isValidMove(listOf(topWaste), f)) return Triple(topWaste, _state.value.waste, f)
            }
        }
        for (col in _state.value.tableau) {
            val topTab = col.topCard
            if (topTab != null) {
                for (f in _state.value.foundations) {
                    if (isValidMove(listOf(topTab), f)) return Triple(topTab, col, f)
                }
            }
        }
        return null
    }

    // Advanced Stuck Detection logic
    private fun simulateDrawThrough(stock: List<Card>, waste: List<Card>): Pair<List<Card>, List<Card>> {
        val batchSize = if (_state.value.drawMode == DrawMode.DrawOne) 1 else 3
        val simStock = stock.toMutableList()
        val simWaste = waste.toMutableList()
        val reachable = mutableListOf<Card>()

        while (simStock.isNotEmpty()) {
            val take = minOf(batchSize, simStock.size)
            val drawn = mutableListOf<Card>()
            for (i in 0 until take) {
                if (simStock.isNotEmpty()) drawn.add(simStock.removeLast())
            }
            simWaste.addAll(drawn)
            simWaste.lastOrNull()?.let { reachable.add(it) }
        }
        return Pair(simWaste, reachable)
    }

    private fun hasPlayableStockCard(): Boolean {
        val targets = _state.value.foundations + _state.value.tableau
        val (_, reachable) = simulateDrawThrough(_state.value.stock.cards, _state.value.waste.cards)
        return reachable.any { card -> targets.any { isValidMove(listOf(card), it) } }
    }

    private fun hasPlayableWasteCard(): Boolean {
        if (!canRecycleStock) return false
        val targets = _state.value.foundations + _state.value.tableau
        val (finalWaste, _) = simulateDrawThrough(_state.value.stock.cards, _state.value.waste.cards)
        val (_, reachable) = simulateDrawThrough(finalWaste.reversed(), emptyList())
        return reachable.any { card -> targets.any { isValidMove(listOf(card), it) } }
    }

    private fun isProgressiveMove(
        cards: List<Card>,
        source: Pile,
        target: Pile,
        tableau: List<Pile> = _state.value.tableau,
        foundations: List<Pile> = _state.value.foundations
    ): Boolean {
        if (target.type == PileType.Foundation) return true
        if (source.type == PileType.Waste) return true
        if (source.type == PileType.Tableau) {
            val col = tableau.find { it.id == source.id } ?: return false
            val remainingCount = col.cards.size - cards.size
            if (remainingCount == 0) return !target.isEmpty
            val exposedCard = col.cards[remainingCount - 1]
            if (!exposedCard.faceUp) return true
            if (foundations.any { isValidMove(listOf(exposedCard), it) }) return true
        }
        return false
    }

    private fun hasValidMoves(): Boolean {
        val allSources = mutableListOf<Pile>()
        if (_state.value.waste.topCard != null) allSources.add(_state.value.waste)
        allSources.addAll(_state.value.tableau)
        val targets = _state.value.foundations + _state.value.tableau

        for (source in allSources) {
            val topCard = source.topCard ?: continue
            for (target in targets) {
                if (target.id != source.id && isValidMove(listOf(topCard), target) && isProgressiveMove(listOf(topCard), source, target)) {
                    return true
                }
            }
            if (source.type == PileType.Tableau) {
                val col = _state.value.tableau.find { it.id == source.id } ?: continue
                for (startIdx in col.cards.indices) {
                    if (col.cards[startIdx].faceUp) {
                        val seq = col.cards.subList(startIdx, col.cards.size)
                        for (target in _state.value.tableau) {
                            if (target.id != source.id && isValidMove(seq, target) && isProgressiveMove(seq, source, target)) {
                                return true
                            }
                        }
                    }
                }
            }
        }

        if (hasPlayableStockCard()) return true
        if (canRecycleStock && hasPlayableWasteCard()) return true
        return false
    }
}
