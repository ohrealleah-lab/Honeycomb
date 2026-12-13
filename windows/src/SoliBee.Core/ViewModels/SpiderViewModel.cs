using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using CommunityToolkit.Mvvm.Messaging;
using SoliBee.Core.Models;
using SoliBee.Core.Services;

namespace SoliBee.Core.ViewModels;

public partial class SpiderViewModel : ObservableObject, ISolitaireGameViewModel, IIdleActionChecking
{
    [ObservableProperty]
    private GameState _state = new();

    [ObservableProperty]
    private GameOptions _options;

    [ObservableProperty]
    private GameStatistics _stats;

    [ObservableProperty]
    private bool _isAutocompletable;

    [ObservableProperty]
    private bool _isAutoplayRunning;

    [ObservableProperty]
    private bool _hasNoMoves;

    [ObservableProperty]
    private HintMove? _activeHint;

    [ObservableProperty]
    private CardPointPopup? _pointPopup;

    // Flat properties for the bee watermark's RenderTransform bindings (SpiderView.axaml).
    // A binding path like "Options.SpiderWatermarkScale" only refreshes when Avalonia
    // re-walks the whole path, which isn't reliable on the rapid-fire ticks the dev
    // calibration sliders send while being dragged. [ObservableProperty] on a flat double
    // gives each tick its own real equality-checked change notification instead, matching
    // HoneycombViewModel's already-working HoneycombWatermarkScale.
    [ObservableProperty]
    private double _spiderWatermarkScale = 1.0;

    [ObservableProperty]
    private double _spiderWatermarkOffsetX;

    [ObservableProperty]
    private double _spiderWatermarkOffsetY;

    // Flat passthrough so MainWindow's shared Preferences/Stats overlay watermarks (used
    // by all 6 games, unlike the per-game board watermark above) can bind a single
    // "HideBee" path regardless of which game's ViewModel is currently the DataContext —
    // matching HoneycombViewModel's own top-level HideBee.
    public bool HideBee => Options.HideBee;

    // The board watermark Image binds Opacity (not IsVisible) to this — IsVisible would
    // collapse the Image out of BoardFeltGrid's layout, and since it's the only content
    // spanning that Grid's Auto rows, collapsing it shrinks those rows and shifts the
    // board itself. Opacity hides it visually while keeping its layout footprint intact.
    public double WatermarkOpacity => HideBee ? 0.0 : 0.15;

    public List<Pile> StockPiles { get; } = new();
    public List<Pile> Tableaus { get; } = new();
    public List<Pile> Foundations { get; } = new();

    // Total across every suit-count mode, not just the current SuitKey's bucket —
    // "10 wins" for a milestone should mean the game overall, not one specific mode.
    private int TotalGamesWon => Stats.SpiderStatsBySuit.Values.Sum(m => m.GamesWon);
    private int TotalGamesPlayed => Stats.SpiderStatsBySuit.Values.Sum(m => m.GamesPlayed);

    // FIFO queue of banner texts (milestones, loading flavor) — mirrors the Honeycomb
    // port's BannerQueue/EnqueueBanner/AdvanceBannerQueue.
    private readonly Queue<string> _bannerQueue = new();
    public event Action<string>? OnFlashBanner;

    private void EnqueueBanner(string text)
    {
        _bannerQueue.Enqueue(text);
        if (_bannerQueue.Count == 1) OnFlashBanner?.Invoke(text);
    }

    // Re-announces the banner at the head of the queue. Called by the view each time it
    // (re)attaches: MainWindow swaps game views on a game switch, and a view that wasn't
    // attached when a banner became current (or that detached mid-banner, dropping its
    // own dismiss timer's OnDismissed hookup) never showed or dismissed it — so every
    // later banner for this game queued behind it for the rest of the session.
    public void ReplayCurrentBanner()
    {
        if (_bannerQueue.Count > 0) OnFlashBanner?.Invoke(_bannerQueue.Peek());
    }

    public void AdvanceBannerQueue()
    {
        if (_bannerQueue.Count == 0) return;
        _bannerQueue.Dequeue();
        if (_bannerQueue.Count > 0) OnFlashBanner?.Invoke(_bannerQueue.Peek());
    }

    // Fires once, exactly on the win that crosses a threshold — not "TotalGamesWon >=
    // threshold", which would fire on every subsequent win too.
    private void CheckWinMilestones()
    {
        var thresholds = new (int Threshold, BannerId Id)[]
        {
            (10, BannerId.MilestonesPlayerReaches10TotalWins),
            (100, BannerId.MilestonesPlayerReaches100TotalWins),
            (1000, BannerId.MilestonesPlayerReaches1000TotalWins),
        };
        foreach (var (threshold, id) in thresholds)
        {
            if (TotalGamesWon != threshold) continue;
            var result = BannerCatalog.Fire(id);
            if (result.Kind == BannerFireKind.Message) EnqueueBanner(result.Text!);
        }
    }

    // Fires once per app session, the first time this game's view actually appears
    // (called from SpiderView's Loaded handler — a "loading" banner belongs to a
    // screen transition, not a gameplay action, so switching to this game for the
    // first time this session fires it; switching back to it later doesn't).
    private bool _hasFiredLoadingBannerThisSession;

    public void CheckLoadingBanner()
    {
        if (_hasFiredLoadingBannerThisSession) return;
        _hasFiredLoadingBannerThisSession = true;
        var result = BannerCatalog.Fire(BannerCatalog.LoadingBannerId());
        if (result.Kind == BannerFireKind.Message) EnqueueBanner(result.Text!);
    }

    // Ambiance/Idle nudge: fires if a full minute passes with no move. Re-armed via a
    // generation-token so an already-scheduled check from before the last move sees a
    // mismatch and silently no-ops instead of firing late. Mirrors the Honeycomb
    // port's ScheduleIdleCheck — called from InitializeGame() and every move site.
    private int _idleCheckGeneration = 0;
    private const int IdleToastDelayMs = 60000;

    // A game switch counts as player activity: the game being left cancels its pending
    // idle nudge (it would otherwise fire off screen and pop up on return), and the
    // game being entered restarts its minute — see AppCoordinator.RearmIdleCheck. Mac parity.
    public void CancelIdleActionCheck() => _idleCheckGeneration++;

    public async void ScheduleIdleActionCheck()
    {
        if (TestMode.IsHeadless) return;
        _idleCheckGeneration++;
        var generation = _idleCheckGeneration;
        await Task.Delay(IdleToastDelayMs);
        if (_idleCheckGeneration != generation || State.HasWon) return;
        var result = BannerCatalog.Fire(BannerId.IdleActionNoActionTakenForOneMinute);
        if (result.Kind == BannerFireKind.Message) EnqueueBanner(result.Text!);
    }

    private readonly Stack<SpiderSnapshot> _undoStack = new();
    private SpiderSnapshot? _initialSnapshot;
    private System.Threading.Timer? _gameTimer;
    private readonly SynchronizationContext? _syncContext;
    private int _foundationCardCount;

    // Set by PauseTimerForSwitch when the timer was actually running at the moment this
    // game was switched away from, so ResumeTimerForSwitch only restarts it if it was
    // genuinely paused (not, say, a fresh/unstarted or already-won game).
    private bool _timerPausedForSwitch;

    private List<HintMove> _hintCycleList  = new();
    private int            _hintCycleIndex = 0;

    // Tracks the last card move so hints can filter out its exact reversal.
    private string? _lastMoveSourcePileId;
    private string? _lastMoveTargetPileId;

    private System.Threading.Timer? _autocompleteTimer;

    private System.Threading.Timer? _pointPopupTimer;
    private int _pointPopupGeneration;

    // SuitKey of the game currently in progress, captured at the end of each
    // InitializeGame call. Needed because callers (suit-count change) mutate Options
    // *before* calling InitializeGame — so by the time this method recomputes SuitKey
    // to decide whether an abandoned game broke a streak, it would otherwise reflect
    // the *new* suit count being switched to, not the one just abandoned.
    private string? _lastGameSuitKey;

    public string TimeDisplay => TimeSpan.FromSeconds(State?.TimerSeconds ?? 0).ToString(@"mm\:ss");

    // Spider has no Vegas mode of its own — Options.IsVegasScoring is shared with
    // Klondike, but Spider always uses standard scoring regardless of it.
    public string ScoreDisplay => State.Score.ToString();

    // See GameViewModel.MovesCount — GameState is a plain class, so mutating
    // State.MovesCount++ in place never notifies the {Binding MovesCount} MOVES panel on
    // its own; explicit OnPropertyChanged(nameof(MovesCount)) calls at each mutation site
    // are what refresh it.
    public int MovesCount => State?.MovesCount ?? 0;

    public bool CanUndo => _undoStack.Count > 0 && !State.HasWon;

    private string SuitKey => Options.SpiderSuitCount.ToString();
    private const int TotalFoundations = 8;
    private const int WinCards = 104;

    public SpiderViewModel()
    {
        _syncContext = SynchronizationContext.Current;
        Options = SettingsService.LoadOptions();
        Stats = StatsService.LoadStats();
        SpiderWatermarkScale   = Options.SpiderWatermarkScale;
        SpiderWatermarkOffsetX = Options.SpiderWatermarkOffsetX;
        SpiderWatermarkOffsetY = Options.SpiderWatermarkOffsetY;

        WeakReferenceMessenger.Default.Register<OptionsChangedMessage>(this, (r, m) =>
        {
            var old = Options;
            // No Stress Mode's whole point is "no timer" — if it's switched on mid-game,
            // stop the timer immediately and zero the elapsed time; if switched back off,
            // resume immediately instead of leaving it frozen until the next move. Only
            // zero on the "stop" branch if the timer was actually running here — a
            // shared-option change reaching a backgrounded game shouldn't wipe elapsed
            // time it already had paused. Mirrors Mac's reactToNoStressModeChange.
            bool noStressJustEnabled  = m.Options.IsNoStressMode && !old.IsNoStressMode;
            bool noStressJustDisabled = !m.Options.IsNoStressMode && old.IsNoStressMode;
            if (m.Options.IsNoStressMode != Options.IsNoStressMode && State.MovesCount > 0 && !State.HasWon)
                _untimedThisGame = true;
            Options = m.Options;
            OnPropertyChanged(nameof(Options));
            OnPropertyChanged(nameof(HideBee));
            OnPropertyChanged(nameof(WatermarkOpacity));
            SpiderWatermarkScale   = m.Options.SpiderWatermarkScale;
            SpiderWatermarkOffsetX = m.Options.SpiderWatermarkOffsetX;
            SpiderWatermarkOffsetY = m.Options.SpiderWatermarkOffsetY;
            if (Options.SpiderSuitCount != old.SpiderSuitCount)
                InitializeGame(countAsNewGame: false);
            else if (noStressJustEnabled && State.IsTimerActive)
            {
                State.IsTimerActive = false;
                State.TimerSeconds = 0;
            }
            else if (noStressJustDisabled && State.MovesCount > 0 && !State.HasWon)
                State.IsTimerActive = true;
        });

        for (int i = 0; i < 10; i++)
            Tableaus.Add(new Pile($"Tableau_{i}", PileType.Tableau));
        for (int i = 0; i < TotalFoundations; i++)
            Foundations.Add(new Pile($"Foundation_{i}", PileType.Foundation));

        InitializeGame();
    }

    // True once any part of this game was played with No Stress Mode on (it toggled
    // mid-game — OptionsChangedMessage reaches every game, backgrounded ones included).
    // Turning it on zeroes/stops the timer and turning it off restarts it, so without
    // this a player could play most of a game untimed, switch No Stress off before the
    // last move and record a few-second Fastest Win (plus, in Klondike, the time bonus).
    // Such a win still counts; it just records no time. Mirrors Mac's untimedThisGame.
    private bool _untimedThisGame;

    public void InitializeGame(bool countAsNewGame = true)
    {
        _untimedThisGame = false;
        bool wasAbandonedGame = (State.MovesCount > 0 || _movedThisDeal) && !State.HasWon;
        _movedThisDeal = false;

        _autocompleteTimer?.Dispose();
        _autocompleteTimer = null;
        IsAutoplayRunning = false;

        _gameTimer?.Dispose();
        StockPiles.Clear();
        foreach (var t in Tableaus) t.Cards.Clear();
        foreach (var f in Foundations) f.Cards.Clear();
        _foundationCardCount = 0;
        _undoStack.Clear();

        int startScore = 500;

        State = new GameState
        {
            Score = startScore,
            MovesCount = 0,
            TimerSeconds = 0,
            IsTimerActive = false,
            HasWon = false
        };

        var deck = BuildDeck();
        var rng = new Random();
        for (int i = deck.Count - 1; i > 0; i--)
        {
            int j = rng.Next(i + 1);
            (deck[i], deck[j]) = (deck[j], deck[i]);
        }

        int deckIdx = 0;
        for (int col = 0; col < 10; col++)
        {
            int count = col < 4 ? 6 : 5;
            for (int i = 0; i < count; i++)
            {
                var card = deck[deckIdx++];
                Tableaus[col].Cards.Add(i == count - 1 ? card with { IsFaceUp = true } : card);
            }
        }

        while (deckIdx < deck.Count)
        {
            var stockPile = new Pile($"Stock_{StockPiles.Count}", PileType.Stock);
            for (int i = 0; i < 10 && deckIdx < deck.Count; i++)
            {
                stockPile.Cards.Add(deck[deckIdx++]);
            }
            StockPiles.Add(stockPile);
        }

        var stats = StatsService.LoadStats();
        if (!stats.SpiderStatsBySuit.ContainsKey(SuitKey))
            stats.SpiderStatsBySuit[SuitKey] = new ModeStats();
        if (wasAbandonedGame)
        {
            string abandonedSuitKey = _lastGameSuitKey ?? SuitKey;
            if (!stats.SpiderStatsBySuit.ContainsKey(abandonedSuitKey))
                stats.SpiderStatsBySuit[abandonedSuitKey] = new ModeStats();
            stats.SpiderStatsBySuit[abandonedSuitKey].CurrentStreak = 0;
        }
        if (countAsNewGame)
        {
            // Checked against the freshly-reloaded `stats` local, before this call's
            // own increment below — Stats (the property) still holds whatever was
            // loaded at construction time, which could already be stale by now.
            if (stats.SpiderStatsBySuit.Values.Sum(m => m.GamesPlayed) == 0)
            {
                var firstLaunchResult = BannerCatalog.Fire(BannerId.MilestonesFirstLaunchEver);
                if (firstLaunchResult.Kind == BannerFireKind.Message) EnqueueBanner(firstLaunchResult.Text!);
            }

            stats.SpiderStatsBySuit[SuitKey].GamesPlayed++;
        }
        StatsService.SaveStats(stats);
        Stats = stats;
        _lastGameSuitKey = SuitKey;

        IsAutocompletable = false;
        HasNoMoves = false;
        ClearHintCycle();
        PointPopup = null;
        _lastMoveSourcePileId = null;
        _lastMoveTargetPileId = null;
        _initialSnapshot = CaptureSnapshot();

        _gameTimer = new System.Threading.Timer(_ =>
        {
            // The whole check-and-mutate runs on the UI thread via _syncContext.Post,
            // not just the notification — State is a shared mutable object also written
            // to from the UI thread (Restart/Undo/InitializeGame), so mutating
            // State.TimerSeconds directly on this background timer thread would race
            // with those writes.
            _syncContext?.Post(_ =>
            {
                if (State != null && State.IsTimerActive && !State.HasWon)
                {
                    State.TimerSeconds++;
                    OnPropertyChanged(nameof(TimeDisplay));
                }
            }, null);
        }, null, 1000, 1000);

        OnPropertyChanged(nameof(Tableaus));
        OnPropertyChanged(nameof(StockPiles));
        OnPropertyChanged(nameof(Foundations));
        OnPropertyChanged(nameof(TimeDisplay));
        OnPropertyChanged(nameof(CanUndo));
        ScheduleIdleActionCheck();
    }

    public void RestartGame()
    {
        _untimedThisGame = false;
        if (_initialSnapshot == null) return;
        // A won game is over, so replaying its deal is a new game on the same deal: it
        // counts as played. Otherwise re-winning it adds another win (and streak) with no
        // game played, and repeating that pushes the win rate past 100%. (Mac parity.)
        if (State.HasWon)
        {
            _movedThisDeal = false; // a fresh playthrough of the won deal
            var stats = StatsService.LoadStats();
            if (!stats.SpiderStatsBySuit.ContainsKey(SuitKey))
                stats.SpiderStatsBySuit[SuitKey] = new ModeStats();
            stats.SpiderStatsBySuit[SuitKey].GamesPlayed++;
            StatsService.SaveStats(stats);
            Stats = stats;
        }
        _gameTimer?.Dispose();
        _undoStack.Clear();
        RestoreSnapshot(_initialSnapshot);
        // RestoreSnapshot keeps the clock running forward (for Undo); a restart replays
        // the deal from the top, so the timer goes back to the deal's starting value.
        State.TimerSeconds = _initialSnapshot.TimerSeconds;
        State.IsTimerActive = false;
        State.HasWon = false;
        IsAutocompletable = false;
        HasNoMoves = false;
        ClearHintCycle();
        PointPopup = null;
        _lastMoveSourcePileId = null;
        _lastMoveTargetPileId = null;
        _autocompleteTimer?.Dispose();
        _autocompleteTimer = null;
        IsAutoplayRunning = false;

        _gameTimer = new System.Threading.Timer(_ =>
        {
            // The whole check-and-mutate runs on the UI thread via _syncContext.Post,
            // not just the notification — State is a shared mutable object also written
            // to from the UI thread (Restart/Undo/InitializeGame), so mutating
            // State.TimerSeconds directly on this background timer thread would race
            // with those writes.
            _syncContext?.Post(_ =>
            {
                if (State != null && State.IsTimerActive && !State.HasWon)
                {
                    State.TimerSeconds++;
                    OnPropertyChanged(nameof(TimeDisplay));
                }
            }, null);
        }, null, 1000, 1000);

        OnPropertyChanged(nameof(Tableaus));
        OnPropertyChanged(nameof(StockPiles));
        OnPropertyChanged(nameof(Foundations));
        OnPropertyChanged(nameof(TimeDisplay));
        OnPropertyChanged(nameof(CanUndo));
        // RestartGame mutates the existing State object in place rather than replacing
        // it, so this is the only way the View's nameof(State) handler (which resets
        // _winTriggered and hides the victory overlay) ever fires for a restart —
        // without it, restarting a just-won game leaves the win animation stuck on
        // screen and permanently suppresses the next win's animation.
        OnPropertyChanged(nameof(State));
    }

    // Called by AppCoordinator when switching away to a different game — the background
    // _gameTimer keeps running regardless of which game's View is on screen, so without
    // this it silently piles up TimerSeconds for however long the player is away,
    // corrupting ShortestWinSeconds/TotalWinSeconds on the next win.
    public void PauseTimerForSwitch()
    {
        if (State.IsTimerActive)
        {
            State.IsTimerActive = false;
            _timerPausedForSwitch = true;
        }
    }

    public void ResumeTimerForSwitch()
    {
        if (_timerPausedForSwitch)
        {
            State.IsTimerActive = true;
            _timerPausedForSwitch = false;
        }
    }

    // MARK: - Deck Building

    private List<Card> BuildDeck()
    {
        var deck = new List<Card>();
        var suits = Options.SpiderSuitCount switch
        {
            4 => new[] { CardSuit.Spades, CardSuit.Hearts, CardSuit.Diamonds, CardSuit.Clubs },
            2 => new[] { CardSuit.Spades, CardSuit.Hearts },
            _ => new[] { CardSuit.Spades }
        };
        int setsPerSuit = 8 / suits.Length;

        int cardIndex = 0;
        foreach (var suit in suits)
        {
            for (int s = 0; s < setsPerSuit; s++)
            {
                for (int rank = 1; rank <= 13; rank++)
                {
                    var rankStr = rank switch { 1 => "A", 11 => "J", 12 => "Q", 13 => "K", _ => rank.ToString() };
                    deck.Add(new Card($"spider_{cardIndex++}_{suit}_{rankStr}", suit, rank, false));
                }
            }
        }
        return deck;
    }

    // MARK: - Move Validation

    public bool CanMoveSequence(List<Card> cards, Pile target)
    {
        if (cards.Count == 0) return false;
        // Only tableau columns take cards — finished runs reach the foundations by
        // themselves (TryCompleteRuns), and SpiderView's foundation slots are drop
        // targets like any other PileView. Matches Mac's isValidMove.
        if (target.Type != PileType.Tableau) return false;

        if (cards.Count > 1)
        {
            var suit = cards[0].Suit;
            for (int i = 0; i < cards.Count - 1; i++)
            {
                if (cards[i].Suit != suit || cards[i].Rank != cards[i + 1].Rank + 1)
                    return false;
            }
        }

        if (target.Cards.Count == 0) return true;
        var topCard = target.Cards.Last();
        return topCard.IsFaceUp && cards[0].Rank == topCard.Rank - 1;
    }

    public List<Card> GetMovableSequence(Pile source)
    {
        var result = new List<Card>();
        if (source.Cards.Count == 0) return result;
        result.Add(source.Cards.Last());
        for (int i = source.Cards.Count - 2; i >= 0; i--)
        {
            var upper = source.Cards[i];
            var lower = source.Cards[i + 1];
            if (upper.IsFaceUp && upper.Suit == lower.Suit && upper.Rank == lower.Rank + 1)
                result.Add(upper);
            else
                break;
        }
        result.Reverse();
        return result;
    }

    public void MoveSequence(List<Card> cards, Pile source, Pile target)
    {
        if (!CanMoveSequence(cards, target)) return;

        SaveStateForUndo();

        if (!State.IsTimerActive && !State.HasWon && !Options.IsNoStressMode)
            State.IsTimerActive = true;

        var cardIds = new HashSet<string>(cards.Select(c => c.Id));
        source.Cards.RemoveAll(c => cardIds.Contains(c.Id));

        foreach (var card in cards)
            target.Cards.Add(card);

        FlipTopCard(source);

        State.Score = Math.Max(0, State.Score - 1);
        string? movedAnchorCardId = cards.Last().Id;

        State.MovesCount++;
        OnPropertyChanged(nameof(MovesCount));
        ScheduleIdleActionCheck();
        // A completed run (+100, anchored to its Ace) is the more significant event —
        // let it win over this move's own -1 (same "later/more significant event wins"
        // rule as Klondike/Freecell's compound cases) when both happen in one move.
        string? completedRunAnchorId = TryCompleteRuns();
        CheckVictory();
        CheckAutocomplete();
        CheckDeadlock();
        ClearHintCycle();
        _lastMoveSourcePileId = source.Id;
        _lastMoveTargetPileId = target.Id;

        OnPropertyChanged(nameof(Tableaus));
        OnPropertyChanged(nameof(Foundations));
        OnPropertyChanged(nameof(CanUndo));
        OnPropertyChanged(nameof(TimeDisplay));
        OnPropertyChanged(nameof(ScoreDisplay));

        // Deliberately last — see the matching comment in GameViewModel.MoveCard: the UI
        // looks up the anchor CardView by card id in reaction to PointPopup's own change
        // notification, so it must fire after the pile notifications above.
        if (completedRunAnchorId != null) ShowPointPopup(completedRunAnchorId, "+100");
        else ShowPointPopup(movedAnchorCardId, "-1");
    }

    private void FlipTopCard(Pile pile)
    {
        if (pile.Cards.Count > 0 && !pile.Cards.Last().IsFaceUp)
            pile.Cards[pile.Cards.Count - 1] = pile.Cards.Last() with { IsFaceUp = true };
    }

    // MARK: - Deal From Stock

    public bool CanDealFromStock => StockPiles.Count > 0 && Tableaus.All(t => t.Cards.Count > 0);

    public void DealFromStock()
    {
        if (!CanDealFromStock) return;

        SaveStateForUndo();

        if (!State.IsTimerActive && !State.HasWon && !Options.IsNoStressMode)
            State.IsTimerActive = true;

        var deal = StockPiles[0];
        StockPiles.RemoveAt(0);

        for (int i = 0; i < Tableaus.Count && i < deal.Cards.Count; i++)
            Tableaus[i].Cards.Add(deal.Cards[i] with { IsFaceUp = true });

        State.Score = Math.Max(0, State.Score - 1);

        State.MovesCount++;
        OnPropertyChanged(nameof(MovesCount));
        ScheduleIdleActionCheck();
        // No popup for the deal's own -1 — there's no single card to anchor it to (it
        // affects all ten columns at once) — but a run it happens to complete still gets
        // its usual +100 popup, anchored to that run's Ace.
        string? completedRunAnchorId = TryCompleteRuns();
        CheckVictory();
        CheckAutocomplete();
        CheckDeadlock();
        ClearHintCycle();

        OnPropertyChanged(nameof(Tableaus));
        OnPropertyChanged(nameof(StockPiles));
        OnPropertyChanged(nameof(Foundations));
        OnPropertyChanged(nameof(CanUndo));
        OnPropertyChanged(nameof(ScoreDisplay));

        if (completedRunAnchorId != null) ShowPointPopup(completedRunAnchorId, "+100");
    }

    // Point Highlights: unlike Klondike/Freecell there's no single "the move scored"
    // function here — every scoring event (tableau move's flat -1, a completed run's
    // +100) calls this directly. Auto-clears after ~1s via a generation counter, same
    // stale-callback guard the game/autocomplete timers above use via _syncContext.
    private void ShowPointPopup(string cardId, string displayText)
    {
        if (!Options.HoneyMode || IsAutoplayRunning) return;

        _pointPopupGeneration++;
        int generation = _pointPopupGeneration;
        PointPopup = new CardPointPopup(cardId, displayText);

        _pointPopupTimer?.Dispose();
        _pointPopupTimer = new System.Threading.Timer(_ =>
        {
            _syncContext?.Post(_ =>
            {
                if (_pointPopupGeneration == generation) PointPopup = null;
            }, null);
        }, null, 1000, Timeout.Infinite);
    }

    // MARK: - Complete Run Detection

    // Returns the Ace card id (the card that visually lands in/on top of the
    // foundation) of the last run completed in this call, or null if none completed —
    // callers turn that into the +100 popup themselves, once their own pile-changed
    // notifications have fired (see the callers' comments for why the ordering matters).
    private string? TryCompleteRuns()
    {
        string? lastCompletedAnchorId = null;
        bool found;
        do
        {
            found = false;
            foreach (var tableau in Tableaus)
            {
                if (tableau.Cards.Count < 13) continue;
                var run = tableau.Cards.TakeLast(13).ToList();
                if (!IsCompleteRun(run)) continue;

                var emptyFoundation = Foundations.FirstOrDefault(f => f.Cards.Count == 0);
                if (emptyFoundation == null) continue;

                foreach (var card in run)
                    emptyFoundation.Cards.Add(card);
                _foundationCardCount += run.Count;
                tableau.Cards.RemoveRange(tableau.Cards.Count - 13, 13);
                FlipTopCard(tableau);

                State.Score += 100;
                // Cards is ordered bottom-to-top, so the King sits at run[0] and the Ace
                // is last.
                lastCompletedAnchorId = run.Last().Id;

                found = true;
                break;
            }
        } while (found);
        return lastCompletedAnchorId;
    }

    private static bool IsCompleteRun(List<Card> cards)
    {
        if (cards.Count != 13) return false;
        var suit = cards[0].Suit;
        for (int i = 0; i < 13; i++)
        {
            if (cards[i].Suit != suit || cards[i].Rank != 13 - i)
                return false;
        }
        return true;
    }

    // MARK: - Victory

    private void CheckVictory()
    {
        if (_foundationCardCount == WinCards && !State.HasWon)
        {
            State.HasWon = true;
            State.IsTimerActive = false;
            _gameTimer?.Dispose();

            var stats = StatsService.LoadStats();
            if (!stats.SpiderStatsBySuit.ContainsKey(SuitKey))
                stats.SpiderStatsBySuit[SuitKey] = new ModeStats();
            var ms = stats.SpiderStatsBySuit[SuitKey];
            ms.GamesWon++;
            ms.CurrentStreak++;
            if (ms.CurrentStreak > ms.LongestStreak) ms.LongestStreak = ms.CurrentStreak;
            if (State.Score > ms.HighScore) ms.HighScore = State.Score;

            // TimerSeconds only actually ticks when No Stress Mode is off (see the
            // State.IsTimerActive gating on every move above) — otherwise it stays 0
            // for the whole game. Recording that 0 here would permanently pin "Fastest
            // Win" to a bogus 0s and silently deflate "Avg Winning Time", so skip both
            // when untimed, and track timed wins separately from GamesWon so the display
            // can divide/gate on the right count (matches Mac's winningGamesCount).
            if (!Options.IsNoStressMode && !_untimedThisGame)
            {
                if (ms.ShortestWinSeconds == 0 || State.TimerSeconds < ms.ShortestWinSeconds)
                    ms.ShortestWinSeconds = State.TimerSeconds;
                ms.TotalWinSeconds += State.TimerSeconds;
                ms.TimedGamesWon++;
            }
            stats.SpiderStatsBySuit[SuitKey] = ms;
            StatsService.SaveStats(stats);
            Stats = stats;
            CheckWinMilestones();
        }
    }

    // Resets only the current suit-count bucket, leaving Klondike's and Freecell's
    // data (and Spider's other suit-count buckets) untouched.
    public void ResetStats()
    {
        var stats = StatsService.LoadStats();
        stats.SpiderStatsBySuit[SuitKey] = new ModeStats();
        StatsService.SaveStats(stats);
        Stats = stats;
    }

    // MARK: - Autocomplete

    private void CheckAutocomplete()
    {
        if (StockPiles.Count != 0 || _foundationCardCount >= WinCards) { IsAutocompletable = false; return; }
        // Offered only when playing Autocomplete through actually finishes the game (Mac/
        // Android's canSimulateAutocompleteWin) — "some autocomplete move exists" offered
        // it on boards where it would just shuttle a card back and forth forever.
        IsAutocompletable = CanSimulateAutocompleteWin();
    }

    // No real Spider finish needs anywhere near this many moves; hitting it means the
    // simulation is cycling (a lone card parked on an empty column and moved back).
    private const int MaxSimulatedAutocompleteMoves = 1000;

    // Plays FindNextAutocompleteMove's exact choices on copies of the tableau (flipping
    // newly exposed cards and sweeping completed K→A runs, as MoveSequence does) and
    // reports whether that empties the board.
    private bool CanSimulateAutocompleteWin()
    {
        var sim = Tableaus.Select(t => t.Cards.ToList()).ToList();

        static int RunLength(List<Card> col)
        {
            if (col.Count == 0 || !col[^1].IsFaceUp) return 0;
            int n = 1;
            for (int i = col.Count - 2; i >= 0; i--)
            {
                var upper = col[i];
                var lower = col[i + 1];
                if (upper.IsFaceUp && upper.Suit == lower.Suit && upper.Rank == lower.Rank + 1) n++;
                else break;
            }
            return n;
        }

        static void FlipTop(List<Card> col)
        {
            if (col.Count > 0 && !col[^1].IsFaceUp) col[^1] = col[^1] with { IsFaceUp = true };
        }

        for (int moves = 0; moves <= MaxSimulatedAutocompleteMoves; moves++)
        {
            if (sim.All(c => c.Count == 0)) return true;

            int src = -1, tgt = -1, count = 0;
            int fallbackSrc = -1, fallbackTgt = -1, fallbackCount = 0;
            for (int s = 0; s < sim.Count && src < 0; s++)
            {
                int n = RunLength(sim[s]);
                if (n == 0) continue;
                var first = sim[s][sim[s].Count - n];
                for (int t = 0; t < sim.Count; t++)
                {
                    if (t == s || sim[t].Count == 0) continue;
                    var top = sim[t][^1];
                    if (top.IsFaceUp && first.Rank == top.Rank - 1) { src = s; tgt = t; count = n; break; }
                }
                if (src < 0 && fallbackSrc < 0 && n < sim[s].Count)
                {
                    for (int t = 0; t < sim.Count; t++)
                    {
                        if (t != s && sim[t].Count == 0) { fallbackSrc = s; fallbackTgt = t; fallbackCount = n; break; }
                    }
                }
            }
            if (src < 0)
            {
                if (fallbackSrc < 0) return false;
                (src, tgt, count) = (fallbackSrc, fallbackTgt, fallbackCount);
            }

            var run = sim[src].GetRange(sim[src].Count - count, count);
            sim[src].RemoveRange(sim[src].Count - count, count);
            FlipTop(sim[src]);
            sim[tgt].AddRange(run);

            bool swept;
            do
            {
                swept = false;
                foreach (var col in sim)
                {
                    if (col.Count < 13) continue;
                    var last13 = col.GetRange(col.Count - 13, 13);
                    bool complete = true;
                    for (int j = 0; j < 13; j++)
                    {
                        if (!last13[j].IsFaceUp || last13[j].Suit != last13[0].Suit || last13[j].Rank != 13 - j) { complete = false; break; }
                    }
                    if (!complete) continue;
                    col.RemoveRange(col.Count - 13, 13);
                    FlipTop(col);
                    swept = true;
                    break;
                }
            } while (swept);
        }
        return false;
    }

    // Spider doesn't merge to foundations directly — it relocates each column's topmost
    // movable run onto a legal target, and relies on TryCompleteRuns() (called inside
    // MoveSequence) to auto-sweep any newly-formed complete K→A run. Non-empty targets are
    // tried first across every column before ever falling back to an empty column, so a
    // free column is never spent when a real target is already available — and a run is
    // only sent to an empty column if that actually uncovers something (never just to swap
    // which column happens to be empty).
    private (Pile Source, List<Card> Cards, Pile Target)? FindNextAutocompleteMove()
    {
        Pile? fallbackSource = null;
        List<Card>? fallbackCards = null;
        Pile? fallbackTarget = null;

        foreach (var src in Tableaus)
        {
            var maxSeq = GetMovableSequence(src);
            if (maxSeq.Count == 0) continue;

            foreach (var tgt in Tableaus)
            {
                if (tgt.Id == src.Id || tgt.Cards.Count == 0) continue;
                if (CanMoveSequence(maxSeq, tgt))
                    return (src, maxSeq, tgt);
            }

            if (fallbackSource == null && maxSeq.Count < src.Cards.Count)
            {
                foreach (var tgt in Tableaus)
                {
                    if (tgt.Id == src.Id || tgt.Cards.Count != 0) continue;
                    fallbackSource = src;
                    fallbackCards = maxSeq;
                    fallbackTarget = tgt;
                    break;
                }
            }
        }

        if (fallbackSource != null)
            return (fallbackSource, fallbackCards!, fallbackTarget!);

        return null;
    }

    [RelayCommand]
    public void Autocomplete()
    {
        if (!IsAutocompletable || IsAutoplayRunning) return;

        // One bundled undo snapshot for the whole sequence — SaveStateForUndo() no-ops
        // for every move made once IsAutoplayRunning is true, so a single Undo right
        // after Autocomplete cancels the whole run in one step (matches Mac, which has
        // no autocomplete-triggered lock on Undo either).
        SaveStateForUndo();
        OnPropertyChanged(nameof(CanUndo));
        IsAutoplayRunning = true;
        ScheduleNextAutocompleteMove();
    }

    private void ScheduleNextAutocompleteMove()
    {
        _autocompleteTimer?.Dispose();
        _autocompleteTimer = new System.Threading.Timer(_ =>
        {
            _syncContext?.Post(_ => AnimateNextAutocompleteMove(), null);
        }, null, 150, Timeout.Infinite);
    }

    private void AnimateNextAutocompleteMove()
    {
        // A tick that already fired and was Posted to the UI thread still runs after
        // New Game/Restart/Undo dispose the timer — without this it would start
        // auto-playing the fresh board. Mirrors iOS/Android's `guard isAutoplayRunning`.
        if (!IsAutoplayRunning) return;
        var move = FindNextAutocompleteMove();
        if (move != null)
        {
            var (src, cards, tgt) = move.Value;
            MoveSequence(cards, src, tgt);
            ScheduleNextAutocompleteMove();
        }
        else
        {
            _autocompleteTimer?.Dispose();
            _autocompleteTimer = null;
            IsAutoplayRunning = false;
            CheckVictory();
        }
    }

    // MARK: - Dead-end detection

    private void CheckDeadlock()
    {
        if (State.HasWon || IsAutocompletable) { HasNoMoves = false; return; }
        HasNoMoves = !HasAnyLegalMoves();
    }

    private bool HasAnyLegalMoves()
    {
        if (CanDealFromStock) return true;
        foreach (var src in Tableaus)
        {
            var seq = GetMovableSequence(src);
            if (seq.Count == 0) continue;
            foreach (var tgt in Tableaus)
            {
                if (tgt.Id == src.Id) continue;
                // A purely lateral move (see IsLateralMove) must be excluded here exactly as
                // EvaluateImmediateMoves excludes it from Hint — otherwise a board where only
                // such moves remain reads as "not deadlocked" to this check while Hint
                // correctly finds nothing to suggest, trapping the player without a Game Over.
                if (MoveSequenceHelper.AnySuffixMoves(seq, s => CanMoveSequence(s, tgt),
                        len => IsLateralMove(src, src.Cards.Count - len, tgt))) return true;
            }
        }
        return false;
    }

    // A move is non-progressive if the card it would expose on the source pile has the
    // same suit+rank as the target pile's current top card — with two decks in play,
    // that's a different physical card but a structurally identical stack, so relocating
    // the run there doesn't actually change anything about the board. Shared by
    // HasAnyLegalMoves and EvaluateImmediateMoves/CollectAllHints so they can't disagree
    // about whether the player has a real move available.
    private static bool IsLateralMove(Pile src, int exposedIdx, Pile tgt)
    {
        if (exposedIdx <= 0 || tgt.Cards.Count == 0) return false;
        var exposed = src.Cards[exposedIdx - 1];
        var targetTop = tgt.Cards[^1];
        return exposed.IsFaceUp && exposed.Suit == targetTop.Suit && exposed.Rank == targetTop.Rank;
    }

    // MARK: - Hint

    // Public so the view can clear the queue when a hint's on-screen timer expires
    // (auto-dismiss), matching the rule that the next Hint press starts fresh.
    public void ClearHintCycle()
    {
        _hintCycleList.Clear();
        _hintCycleIndex = 0;
        ActiveHint      = null;
    }

    [RelayCommand]
    public void FindHint()
    {
        if (_hintCycleList.Count == 0)
        {
            _hintCycleList  = CollectAllHints();
            _hintCycleIndex = 0;
        }

        if (_hintCycleList.Count == 0) { ActiveHint = null; return; }

        int shownIndex = _hintCycleIndex;
        var hint       = _hintCycleList[shownIndex];
        _hintCycleIndex = (_hintCycleIndex + 1) % _hintCycleList.Count;
        ActiveHint      = hint with { Index = shownIndex + 1, Total = _hintCycleList.Count };
    }

    // A move back to a board already seen since the last deal ranks below everything else,
    // so following Hint can't go round in circles (same as the Mac).
    private const int SeenBoardScore = 0;

    // How far back to look: the Mac's undo history holds 100 moves.
    private const int SeenBoardsLimit = 100;

    // The columns by card face, in any order: two boards that only swap whole columns, or
    // two identical cards, play the same.
    private static string BoardKey(IEnumerable<List<Card>> columns) =>
        string.Join("|", columns
            .Select(col => string.Join(",", col.Select(c => $"{(c.IsFaceUp ? "" : "#")}{(int)c.Suit}.{c.Rank}")))
            .OrderBy(col => col, StringComparer.Ordinal));

    // Read from the undo history, so a board you undid out of doesn't count as seen.
    private HashSet<string> BoardsSeenSinceLastDeal() =>
        _undoStack.Take(SeenBoardsLimit)
            .Where(s => s.StockPiles.Count == StockPiles.Count)
            .Select(s => BoardKey(s.Tableaus))
            .ToHashSet();

    private List<(int Score, HintMove Hint)> EvaluateImmediateMoves(int depth = 0)
    {
        var scored = new List<(int Score, HintMove Hint)>();

        // Evaluate every valid drag sequence in each column — every suffix of the column's
        // maximal movable run is itself a legal draggable sequence starting further down.
        foreach (var src in Tableaus)
        {
            if (src.Cards.Count == 0) continue;
            var maxSeq = GetMovableSequence(src);
            if (maxSeq.Count == 0) continue;
            int firstFaceUpIdx = src.Cards.FindIndex(c => c.IsFaceUp);

            foreach (var tgt in Tableaus)
            {
                if (tgt.Id == src.Id) continue;

                if (tgt.Cards.Count == 0)
                {
                    // Priority 5/6: sequence → empty column
                    for (int len = maxSeq.Count; len >= 1; len--)
                    {
                        var subSeq = maxSeq.GetRange(maxSeq.Count - len, len);
                        int startIdx = src.Cards.Count - len;
                        bool revealsHidden = startIdx == firstFaceUpIdx && firstFaceUpIdx > 0;
                        bool emptiesColumn = src.Cards.Count - len == 0;

                        if (revealsHidden)
                        {
                            scored.Add((350 + firstFaceUpIdx * 150, new HintMove(subSeq[0], src.Id, tgt.Id,
                                $"Move {RankStr(subSeq[0].Rank)}{SuitStr(subSeq[0].Suit)} sequence.")));
                            break;
                        }
                        if (emptiesColumn) continue; // suppressed — try a shorter, partial sequence instead
                        
                        bool breaksCrossSuit = startIdx > 0 && src.Cards[startIdx - 1].IsFaceUp && src.Cards[startIdx - 1].Suit != subSeq[0].Suit;
                        int score = breaksCrossSuit ? 150 : 50;
                        scored.Add((score, new HintMove(subSeq[0], src.Id, tgt.Id,
                            $"Move {RankStr(subSeq[0].Rank)}{SuitStr(subSeq[0].Suit)} sequence.")));
                        break;
                    }
                }
                else
                {
                    // Priority 1-4: continuation onto a non-empty column (same-suit or cross-suit)
                    for (int len = maxSeq.Count; len >= 1; len--)
                    {
                        var subSeq = maxSeq.GetRange(maxSeq.Count - len, len);
                        if (!CanMoveSequence(subSeq, tgt)) continue;

                        int startIdx = src.Cards.Count - len;
                        bool revealsHidden   = startIdx == firstFaceUpIdx && firstFaceUpIdx > 0;
                        bool emptiesColumn   = src.Cards.Count - len == 0;

                        if (IsLateralMove(src, startIdx, tgt)) continue;

                        bool sameSuit        = subSeq[0].Suit == tgt.Cards.Last().Suit;
                        // Already sitting on a card one higher: moving to another suit either splits
                        // a same-suit run or just slides sideways. Ranks below dealing unless it
                        // opens up something good (same as the Mac).
                        bool gainsNothing    = !sameSuit && startIdx > 0 && src.Cards[startIdx - 1].IsFaceUp
                            && src.Cards[startIdx - 1].Rank == subSeq[0].Rank + 1;
                        int faceDownBonus    = revealsHidden ? firstFaceUpIdx * 150 : 0;
                        int vacateBonus      = emptiesColumn ? 250 : 0;
                        
                        bool targetIsClean = true;
                        var faceUpTargetCards = tgt.Cards.Where(c => c.IsFaceUp).ToList();
                        if (faceUpTargetCards.Count > 1) {
                            for (int i = 0; i < faceUpTargetCards.Count - 1; i++) {
                                if (faceUpTargetCards[i].Suit != faceUpTargetCards[i+1].Suit) {
                                    targetIsClean = false;
                                    break;
                                }
                            }
                        }
                        int cleanStackPenalty = (!sameSuit && targetIsClean) ? -100 : 0;

                        int score = gainsNothing ? 5 : (sameSuit, revealsHidden) switch
                        {
                            (true,  true)  => 1000 + faceDownBonus + vacateBonus,
                            (true,  false) => 900 + vacateBonus,
                            (false, true)  => 600 + faceDownBonus + vacateBonus + cleanStackPenalty,
                            (false, false) => 400 + vacateBonus + cleanStackPenalty,
                        };
                        scored.Add((score, new HintMove(subSeq[0], src.Id, tgt.Id,
                            $"Move {RankStr(subSeq[0].Rank)}{SuitStr(subSeq[0].Suit)} sequence.")));
                        break;
                    }
                }
            }
        }

        // Priority 7/8: deal from stock
        if (StockPiles.Count > 0)
        {
            var dealCard = new Card("deal", CardSuit.Spades, 1, false);
            if (Tableaus.All(t => t.Cards.Count > 0))
                scored.Add((50, new HintMove(dealCard, "", "", "Deal from stock.")));
            else
                scored.Add((25, new HintMove(dealCard, "", "", "Fill all empty columns before dealing cards.")));
        }

        if (depth == 0)
        {
            var enhancedScores = new List<(int Score, HintMove Hint)>();
            var seenBoards = BoardsSeenSinceLastDeal();
            
            foreach (var (baseScore, move) in scored)
            {
                if (string.IsNullOrEmpty(move.SourcePileId) || move.Card.Id == "deal")
                {
                    enhancedScores.Add((baseScore, move));
                    continue;
                }
                
                var srcCol = Tableaus.FirstOrDefault(t => t.Id == move.SourcePileId);
                var tgtCol = Tableaus.FirstOrDefault(t => t.Id == move.TargetPileId);
                
                if (srcCol == null || tgtCol == null)
                {
                    enhancedScores.Add((baseScore, move));
                    continue;
                }
                
                int cardIdx = srcCol.Cards.FindIndex(c => c.Id == move.Card.Id);
                if (cardIdx >= 0)
                {
                    var dragStack = srcCol.Cards.GetRange(cardIdx, srcCol.Cards.Count - cardIdx);
                    srcCol.Cards.RemoveRange(cardIdx, dragStack.Count);
                    bool wasFlipped = false;
                    if (srcCol.Cards.Count > 0 && !srcCol.Cards.Last().IsFaceUp)
                    {
                        srcCol.Cards[^1] = srcCol.Cards[^1] with { IsFaceUp = true };
                        wasFlipped = true;
                    }
                    tgtCol.Cards.AddRange(dragStack);
                    
                    // Moving the same card again earns nothing: putting it straight back on its
                    // run used to count as a same-suit build.
                    bool seen = seenBoards.Contains(BoardKey(Tableaus.Select(t => t.Cards)));
                    var nextLevel = seen ? new() : EvaluateImmediateMoves(1).Where(x => x.Hint.Card.Id != move.Card.Id).ToList();
                    if (seen)
                    {
                        enhancedScores.Add((SeenBoardScore, move));
                    }
                    else if (nextLevel.Count > 0)
                    {
                        int bestNextScore = nextLevel.Max(x => x.Score);
                        int futureScore = (int)(bestNextScore * 0.8);
                        enhancedScores.Add((baseScore + futureScore, move));
                    }
                    else
                    {
                        enhancedScores.Add((baseScore, move));
                    }
                    
                    // Undo move
                    tgtCol.Cards.RemoveRange(tgtCol.Cards.Count - dragStack.Count, dragStack.Count);
                    if (wasFlipped)
                    {
                        srcCol.Cards[^1] = srcCol.Cards[^1] with { IsFaceUp = false };
                    }
                    srcCol.Cards.AddRange(dragStack);
                }
                else
                {
                    enhancedScores.Add((baseScore, move));
                }
            }
            scored = enhancedScores;
        }

        return scored;
    }

    private List<HintMove> CollectAllHints()
    {
        var scored = EvaluateImmediateMoves(0);
        var hints = scored.OrderByDescending(s => s.Score).Select(s => s.Hint).ToList();

        // Last-move filter: drop the exact reversal of the last move (source/target swapped).
        // If that empties the list, fall back to the unfiltered one so something is always shown.
        if (_lastMoveSourcePileId != null && _lastMoveTargetPileId != null)
        {
            var filtered = hints.Where(h =>
                !(h.SourcePileId == _lastMoveTargetPileId && h.TargetPileId == _lastMoveSourcePileId)).ToList();
            if (filtered.Count > 0) hints = filtered;
        }

        if (hints.Count == 0)
            hints.Add(new HintMove(new Card("no_move", CardSuit.Spades, 1, true), "", "", "No moves available."));

        return hints;
    }

    // MARK: - Undo

    [RelayCommand]
    public void Undo()
    {
        if (_undoStack.Count == 0 || State.HasWon) return;
        // Undo cancels a running autocomplete (matching iOS/Mac) — otherwise the timer
        // keeps firing and immediately re-plays every card the undo just took back.
        _autocompleteTimer?.Dispose();
        _autocompleteTimer = null;
        IsAutoplayRunning = false;
        RestoreSnapshot(_undoStack.Pop());
        ClearHintCycle();
        PointPopup = null;
        _lastMoveSourcePileId = null;
        _lastMoveTargetPileId = null;
        CheckDeadlock();

        // A win disposes _gameTimer (see CheckVictory); undoing past that win leaves
        // State.HasWon false again, so the timer must be recreated here or TimeDisplay
        // freezes for the rest of the session. Dispose is idempotent, so it's safe to
        // call again even if the timer wasn't the disposed one.
        _gameTimer?.Dispose();
        _gameTimer = new System.Threading.Timer(_ =>
        {
            // The whole check-and-mutate runs on the UI thread via _syncContext.Post,
            // not just the notification — State is a shared mutable object also written
            // to from the UI thread (Restart/Undo/InitializeGame), so mutating
            // State.TimerSeconds directly on this background timer thread would race
            // with those writes.
            _syncContext?.Post(_ =>
            {
                if (State != null && State.IsTimerActive && !State.HasWon)
                {
                    State.TimerSeconds++;
                    OnPropertyChanged(nameof(TimeDisplay));
                }
            }, null);
        }, null, 1000, 1000);

        CheckAutocomplete();
        OnPropertyChanged(nameof(Tableaus));
        OnPropertyChanged(nameof(StockPiles));
        OnPropertyChanged(nameof(Foundations));
        OnPropertyChanged(nameof(CanUndo));
        OnPropertyChanged(nameof(TimeDisplay));
        OnPropertyChanged(nameof(ScoreDisplay));
    }

    // Set by the player's first move of a deal and kept through Undo/Restart (both put
    // MovesCount back to 0) — so undoing or restarting a losing game and then dealing a
    // new one still counts as abandoning it and breaks the streak. Mac's movedThisDeal.
    private bool _movedThisDeal;

    private void SaveStateForUndo()
    {
        // No-op during autoplay so every move it makes bundles into the single
        // pre-autocomplete snapshot already pushed when Autocomplete() started.
        if (IsAutoplayRunning) return;
        _movedThisDeal = true;

        _undoStack.Push(CaptureSnapshot());
        OnPropertyChanged(nameof(CanUndo));
    }

    private SpiderSnapshot CaptureSnapshot()
    {
        return new SpiderSnapshot
        {
            Score = State.Score,
            MovesCount = State.MovesCount,
            TimerSeconds = State.TimerSeconds,
            Tableaus = Tableaus.Select(p => p.Cards.ToList()).ToList(),
            StockPiles = StockPiles.Select(p => p.Cards.ToList()).ToList(),
            Foundations = Foundations.Select(p => p.Cards.ToList()).ToList()
        };
    }

    private void RestoreSnapshot(SpiderSnapshot snapshot)
    {
        State.Score = snapshot.Score;
        State.MovesCount = snapshot.MovesCount;
        OnPropertyChanged(nameof(MovesCount));
        // TimerSeconds deliberately NOT restored — the timer must keep running forward
        // through an undo, not rewind to whatever it read when the undone move's snapshot
        // was saved (matches Mac's SpiderViewModel.undoLastAction()). Rewinding it let a
        // player undo their way to a better Best Time.
        State.HasWon = false;

        for (int i = 0; i < Tableaus.Count && i < snapshot.Tableaus.Count; i++)
        {
            Tableaus[i].Cards.Clear();
            Tableaus[i].Cards.AddRange(snapshot.Tableaus[i]);
        }

        StockPiles.Clear();
        for (int i = 0; i < snapshot.StockPiles.Count; i++)
        {
            var pile = new Pile($"Stock_{i}", PileType.Stock);
            pile.Cards.AddRange(snapshot.StockPiles[i]);
            StockPiles.Add(pile);
        }

        for (int i = 0; i < Foundations.Count && i < snapshot.Foundations.Count; i++)
        {
            Foundations[i].Cards.Clear();
            Foundations[i].Cards.AddRange(snapshot.Foundations[i]);
        }
        _foundationCardCount = Foundations.Sum(f => f.Cards.Count);
    }

    // MARK: - Felt Color

    [RelayCommand]
    public void UpdateFeltColor(FeltColorTheme theme)
    {
        Options.FeltColor = theme;
        Options.CustomFeltColorRevision++;
        SettingsService.SaveOptions(Options);
        WeakReferenceMessenger.Default.Send(new OptionsChangedMessage(Options));
    }

    // MARK: - Helpers

    private static string RankStr(int rank) => rank switch { 1 => "A", 11 => "J", 12 => "Q", 13 => "K", _ => rank.ToString() };

    private static string SuitStr(CardSuit suit) => suit switch
    {
        CardSuit.Spades => "♠",
        CardSuit.Hearts => "♥",
        CardSuit.Diamonds => "♦",
        CardSuit.Clubs => "♣",
        _ => "?"
    };

    private class SpiderSnapshot
    {
        public int Score { get; set; }
        public int MovesCount { get; set; }
        public int TimerSeconds { get; set; }
        public List<List<Card>> Tableaus { get; set; } = new();
        public List<List<Card>> StockPiles { get; set; } = new();
        public List<List<Card>> Foundations { get; set; } = new();
    }
}
