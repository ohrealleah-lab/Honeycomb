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

public partial class GameViewModel : ObservableObject, ISolitaireGameViewModel, IIdleActionChecking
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

    // Flat properties for the bee watermark's RenderTransform bindings (GameView.axaml).
    // A binding path like "Options.KlondikeWatermarkScale" only refreshes when Avalonia
    // re-walks the whole path, which isn't reliable on the rapid-fire ticks the dev
    // calibration sliders send while being dragged. [ObservableProperty] on a flat double
    // gives each tick its own real equality-checked change notification instead, matching
    // HoneycombViewModel's already-working HoneycombWatermarkScale.
    [ObservableProperty]
    private double _klondikeWatermarkScale = 1.0;

    [ObservableProperty]
    private double _klondikeWatermarkOffsetX;

    [ObservableProperty]
    private double _klondikeWatermarkOffsetY;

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

    [ObservableProperty]
    private CardPointPopup? _pointPopup;

    public Pile Stock { get; } = new("Stock", PileType.Stock);
    public Pile Waste { get; } = new("Waste", PileType.Waste);
    public List<Pile> Foundations { get; } = new();
    public List<Pile> Tableaus { get; } = new();

    public event EventHandler? WasteCardDrawn;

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

    // Fires once, exactly on the win that crosses a threshold — not "GamesWon >=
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
            if (Stats.GamesWon != threshold) continue;
            var result = BannerCatalog.Fire(id);
            if (result.Kind == BannerFireKind.Message) EnqueueBanner(result.Text!);
        }
    }

    // Fires once per app session, the first time this game's view actually appears
    // (called from GameView's Loaded handler — a "loading" banner belongs to a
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
    // port's ScheduleIdleCheck — called from StartNewGame() and every move site.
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

    private readonly Stack<GameStateSnapshot> _undoStack = new();
    private List<Card> _initialDeck = new();
    private System.Threading.Timer? _gameTimer;
    private int _vegasGameStartScore;
    // Recycle count when "no moves left" was first seen with the deck still cyclable
    // (standard scoring). The banner waits until the player has recycled past it — i.e.
    // gone through the whole deck once more — before declaring the game stuck.
    // Mac/Android's recycleCountAtStuck.
    private int? _recycleCountAtStuck;

    // Set by PauseTimerForSwitch when the timer was actually running at the moment this
    // game was switched away from, so ResumeTimerForSwitch only restarts it if it was
    // genuinely paused (not, say, a fresh/unstarted or already-won game).
    private bool _timerPausedForSwitch;

    // Bankroll immediately before this deal's buy-in was subtracted, captured in
    // InitializeGame. RestartGame (replay the same deal) restores to this minus the
    // buy-in — the deal's buy-in stays paid, but in-game gains are rolled back and no
    // second buy-in is charged (Mac's restartCurrentGame). Replaying a WON deal charges
    // a fresh buy-in instead, on top of the winnings kept.
    private int _vegasBalanceBeforeDeal;

    private List<HintMove> _hintCycleList  = new();
    private int            _hintCycleIndex = 0;

    // Tracks the last card move so hints can filter out its exact reversal.
    private string? _lastMoveSourcePileId;
    private string? _lastMoveTargetPileId;

    private readonly SynchronizationContext? _syncContext;
    private int _foundationCardCount;

    private System.Threading.Timer? _autocompleteTimer;

    private System.Threading.Timer? _pointPopupTimer;
    private int _pointPopupGeneration;

    public string TimeDisplay => TimeSpan.FromSeconds(State?.TimerSeconds ?? 0).ToString(@"mm\:ss");

    public string ScoreDisplay => ScoreFormatter.FormatScore(State?.Score ?? 0, Options?.IsVegasScoring == true);

    // The MOVES stat panel binds to this rather than the raw State.MovesCount path —
    // GameState is a plain class (no INotifyPropertyChanged), so mutating
    // State.MovesCount++ in place never told the binding to re-pull it. Explicit
    // OnPropertyChanged(nameof(MovesCount)) calls at each mutation site (mirroring
    // ScoreDisplay/TimeDisplay's own pattern) are what actually refresh it — bumping
    // nameof(State) instead would also fire the View's State-change handler, which
    // resets the keyboard cursor/selection on every single move.
    public int MovesCount => State?.MovesCount ?? 0;

    // Real Vegas-scoring rules: Draw One gets a single pass through the deck (no
    // recycles at all); Draw Three gets 2 recycles (3 total passes). Canonical source
    // for this limit — every recycle-eligibility check in this file (DrawCard,
    // HasAnyLegalMoves, ComputeReachableStockWasteCardIds, EvaluateImmediateMoves) reads
    // this instead of re-deriving the mode-based limit inline, so they can't drift out
    // of sync with each other the way separate copies previously could.
    private bool IsVegasRecycleLimitReached =>
        Options.IsVegasScoring && State.RecyclesCount >= (State.Mode == DrawMode.DrawThree ? 2 : 0);

    public bool CanRecycleStock => Waste.Cards.Count > 0 && !IsVegasRecycleLimitReached;

    private void SyncVegasScore()
    {
        if (Options?.IsVegasScoring == true && State != null && Stats != null)
        {
            Stats.VegasCumulativeScore = State.Score;
        }
        OnPropertyChanged(nameof(ScoreDisplay));
    }

    partial void OnStateChanged(GameState value) => SyncVegasScore();
    partial void OnOptionsChanged(GameOptions value) => SyncVegasScore();

    public GameViewModel()
    {
        _syncContext = SynchronizationContext.Current;
        Options = SettingsService.LoadOptions();
        Stats = StatsService.LoadStats();
        Stats.VegasCumulativeScore = 0; // Clear bankroll on new app launch
        KlondikeWatermarkScale   = Options.KlondikeWatermarkScale;
        KlondikeWatermarkOffsetX = Options.KlondikeWatermarkOffsetX;
        KlondikeWatermarkOffsetY = Options.KlondikeWatermarkOffsetY;

        WeakReferenceMessenger.Default.Register<OptionsChangedMessage>(this, (r, m) =>
        {
            bool vegasChanged = m.Options.IsVegasScoring != Options.IsVegasScoring;
            // No Stress Mode's whole point is "no timer" — if it's switched on mid-game,
            // stop the timer immediately and zero the elapsed time; if switched back off,
            // resume immediately instead of leaving it frozen until the next move. Only
            // zero on the "stop" branch if the timer was actually running here — a
            // shared-option change reaching a backgrounded game (this one isn't the active
            // tab) shouldn't wipe elapsed time it already had paused.
            bool noStressJustEnabled  = m.Options.IsNoStressMode && !Options.IsNoStressMode;
            bool noStressJustDisabled = !m.Options.IsNoStressMode && Options.IsNoStressMode;
            if (m.Options.IsNoStressMode != Options.IsNoStressMode && State.MovesCount > 0 && !State.HasWon)
                _untimedThisGame = true;
            Options = m.Options;
            OnPropertyChanged(nameof(Options));
            OnPropertyChanged(nameof(HideBee));
            OnPropertyChanged(nameof(WatermarkOpacity));
            KlondikeWatermarkScale   = m.Options.KlondikeWatermarkScale;
            KlondikeWatermarkOffsetX = m.Options.KlondikeWatermarkOffsetX;
            KlondikeWatermarkOffsetY = m.Options.KlondikeWatermarkOffsetY;
            if (vegasChanged) InitializeGame(countAsNewGame: false);
            else if (noStressJustEnabled && State.IsTimerActive)
            {
                State.IsTimerActive = false;
                State.TimerSeconds = 0;
            }
            else if (noStressJustDisabled && State.MovesCount > 0 && !State.HasWon)
                State.IsTimerActive = true;
        });

        for (int i = 0; i < 4; i++)
        {
            Foundations.Add(new Pile($"Foundation_{i}", PileType.Foundation));
        }

        for (int i = 0; i < 7; i++)
        {
            Tableaus.Add(new Pile($"Tableau_{i}", PileType.Tableau));
        }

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
        if ((State.MovesCount > 0 || _movedThisDeal) && !State.HasWon)
            Stats.CurrentStreak = 0;
        _movedThisDeal = false;

        ClearHintCycle();
        PointPopup = null;
        _lastMoveSourcePileId = null;
        _lastMoveTargetPileId = null;
        _autocompleteTimer?.Dispose();
        _autocompleteTimer = null;
        IsAutoplayRunning = false;
        Stock.Cards.Clear();
        Waste.Cards.Clear();
        foreach (var f in Foundations) f.Cards.Clear();
        _foundationCardCount = 0;
        foreach (var t in Tableaus) t.Cards.Clear();
        _undoStack.Clear();

        _vegasBalanceBeforeDeal = Options.IsVegasScoring ? Stats.VegasCumulativeScore : 0;
        int startScore = Options.IsVegasScoring ? Stats.VegasCumulativeScore - 5200 : 0;
        _vegasGameStartScore = startScore;

        State = new GameState
        {
            Score = startScore,
            MovesCount = 0,
            TimerSeconds = 0,
            IsTimerActive = false,
            HasWon = false,
            RecyclesCount = 0,
            Mode = Options.IsDrawConstraintsEnabled ? DrawMode.DrawThree : DrawMode.DrawOne
        };

        // Create standard 52 card deck
        var deck = new List<Card>();
        var suits = new[] { CardSuit.Spades, CardSuit.Hearts, CardSuit.Diamonds, CardSuit.Clubs };
        foreach (var suit in suits)
        {
            for (int rank = 1; rank <= 13; rank++)
            {
                var suitName = suit.ToString().ToLower();
                var rankStr = rank switch
                {
                    1 => "A",
                    11 => "J",
                    12 => "Q",
                    13 => "K",
                    _ => rank.ToString()
                };
                deck.Add(new Card($"{suitName}_{rankStr}", suit, rank, false));
            }
        }

        // Shuffle deck - Fisher-Yates O(n)
        var rng = new Random();
        for (int i = deck.Count - 1; i > 0; i--)
        {
            int j = rng.Next(i + 1);
            (deck[i], deck[j]) = (deck[j], deck[i]);
        }

        // Save a copy of the shuffled deck for RestartGame
        _initialDeck = deck.Select(c => c with { IsFaceUp = false }).ToList();

        // Deal cards to tableau using index cursor (avoids O(n²) RemoveAt(0))
        int deckIdx = 0;
        for (int i = 0; i < 7; i++)
        {
            for (int j = 0; j <= i; j++)
            {
                var card = deck[deckIdx++];

                // Top card is face up
                if (j == i)
                {
                    card = card with { IsFaceUp = true };
                }

                Tableaus[i].Cards.Add(card);
            }
        }

        // Put remaining cards in stock
        for (int i = deckIdx; i < deck.Count; i++)
        {
            Stock.Cards.Add(deck[i]);
        }

        IsAutocompletable = false;
        HasNoMoves = false;
        _recycleCountAtStuck = null;

        if (countAsNewGame)
        {
            // Stats.GamesPlayed increments below at the start of every deal (not once
            // per session like Honeycomb's own GamesPlayed, which only increments at
            // match end) — checking it here, before that increment, is this game's
            // equivalent of "is this the very first deal ever."
            if (Stats.GamesPlayed == 0)
            {
                var firstLaunchResult = BannerCatalog.Fire(BannerId.MilestonesFirstLaunchEver);
                if (firstLaunchResult.Kind == BannerFireKind.Message) EnqueueBanner(firstLaunchResult.Text!);
            }

            Stats.GamesPlayed++;
        }
        StatsService.SaveKlondikeStats(Stats);

        // Start background timer ticking
        _gameTimer?.Dispose();
        _gameTimer = new System.Threading.Timer(_ =>
        {
            // The whole check-and-mutate runs on the UI thread via _syncContext.Post,
            // not just the notification — State is a shared mutable object also written
            // to from the UI thread (Restart/Undo/InitializeGame), so mutating
            // State.TimerSeconds directly on this background timer thread would race
            // with those writes.
            _syncContext?.Post(_ => OnTimerTick(), null);
        }, null, 1000, 1000);

        OnPropertyChanged(nameof(Stock));
        OnPropertyChanged(nameof(Waste));
        OnPropertyChanged(nameof(Foundations));
        OnPropertyChanged(nameof(Tableaus));
        OnPropertyChanged(nameof(TimeDisplay));
        OnPropertyChanged(nameof(CanUndo));
        ScheduleIdleActionCheck();
    }

    public void RestartGame()
    {
        _untimedThisGame = false;
        if (!_initialDeck.Any()) return;

        // Nothing to replay yet — the board is already at the start of this deal.
        if (State.MovesCount == 0) return;

        // A won game is over, so replaying its deal is a new game on the same deal: it
        // counts as played. Otherwise re-winning it adds another win (and streak) with no
        // game played, and repeating that pushes the win rate past 100%. (Mac parity.)
        // In Vegas that also means a fresh buy-in, charged on the bankroll including the
        // won game's winnings (which are kept, not rolled back below).
        if (State.HasWon)
        {
            _movedThisDeal = false; // a fresh playthrough of the won deal
            Stats.GamesPlayed++;
            StatsService.SaveKlondikeStats(Stats);
            if (Options.IsVegasScoring) _vegasBalanceBeforeDeal = State.Score;
        }

        _lastMoveSourcePileId = null;
        _lastMoveTargetPileId = null;
        _autocompleteTimer?.Dispose();
        _autocompleteTimer = null;
        IsAutoplayRunning = false;

        // Clear everything
        Stock.Cards.Clear();
        Waste.Cards.Clear();
        foreach (var f in Foundations) f.Cards.Clear();
        _foundationCardCount = 0;
        foreach (var t in Tableaus) t.Cards.Clear();
        _undoStack.Clear();

        // Back to this deal's starting bankroll: its buy-in stays paid, in-game foundation
        // gains are rolled back (see _vegasBalanceBeforeDeal).
        State.Score = Options.IsVegasScoring ? _vegasBalanceBeforeDeal - 5200 : 0;
        _vegasGameStartScore = State.Score;
        SyncVegasScore();
        State.MovesCount = 0;
        OnPropertyChanged(nameof(MovesCount));
        State.TimerSeconds = 0;
        State.IsTimerActive = false;
        State.HasWon = false;
        State.RecyclesCount = 0;
        State.WasteDrawBatchSize = 0;
        IsAutocompletable = false;
        HasNoMoves = false;
        _recycleCountAtStuck = null;
        ClearHintCycle();
        PointPopup = null;

        var deckCopy = _initialDeck.Select(c => c).ToList();

        // Deal cards to tableau in the exact same order using index cursor
        int copyIdx = 0;
        for (int i = 0; i < 7; i++)
        {
            for (int j = 0; j <= i; j++)
            {
                var card = deckCopy[copyIdx++];

                // Top card is face up
                if (j == i)
                {
                    card = card with { IsFaceUp = true };
                }

                Tableaus[i].Cards.Add(card);
            }
        }

        // Put remaining cards in stock
        for (int i = copyIdx; i < deckCopy.Count; i++)
        {
            Stock.Cards.Add(deckCopy[i]);
        }

        // Reset and restart background timer ticking
        _gameTimer?.Dispose();
        _gameTimer = new System.Threading.Timer(_ =>
        {
            // The whole check-and-mutate runs on the UI thread via _syncContext.Post,
            // not just the notification — State is a shared mutable object also written
            // to from the UI thread (Restart/Undo/InitializeGame), so mutating
            // State.TimerSeconds directly on this background timer thread would race
            // with those writes.
            _syncContext?.Post(_ => OnTimerTick(), null);
        }, null, 1000, 1000);

        OnPropertyChanged(nameof(Stock));
        OnPropertyChanged(nameof(Waste));
        OnPropertyChanged(nameof(Foundations));
        OnPropertyChanged(nameof(Tableaus));
        OnPropertyChanged(nameof(TimeDisplay));
        OnPropertyChanged(nameof(CanUndo));
        // RestartGame mutates the existing State object in place rather than replacing
        // it, so this is the only way the View's nameof(State) handler (which resets
        // _winTriggered and hides the victory overlay) ever fires for a restart —
        // without it, restarting a just-won game leaves the win animation stuck on
        // screen and permanently suppresses the next win's animation.
        OnPropertyChanged(nameof(State));
    }

    // Shared by both InitializeGame's and RestartGame's background timer, so the two
    // don't duplicate (and risk drifting on) this tick logic. Always advances the clock.
    private void OnTimerTick()
    {
        if (State == null || !State.IsTimerActive || State.HasWon) return;
        State.TimerSeconds++;
        OnPropertyChanged(nameof(TimeDisplay));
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

    public void DrawCard()
    {
        if (Stock.Cards.Count == 0)
        {
            // Recycle waste back to stock — guard no-ops before snapshot
            if (!CanRecycleStock) return;

            ClearHintCycle();
            SaveStateForUndo();
            State.RecyclesCount++;
            State.WasteDrawBatchSize = 0;

            // Move waste cards to stock in reverse order, turn face down
            var wasteCards = Waste.Cards.ToList();
            wasteCards.Reverse();
            foreach (var card in wasteCards)
            {
                Stock.Cards.Add(card with { IsFaceUp = false });
            }
            Waste.Cards.Clear();
            if (!State.IsTimerActive && !State.HasWon && !Options.IsNoStressMode)
                State.IsTimerActive = true;
            State.MovesCount++;
            OnPropertyChanged(nameof(MovesCount));
            ScheduleIdleActionCheck();
            CheckDeadlock();
            OnPropertyChanged(nameof(Stock));
            OnPropertyChanged(nameof(Waste));
            OnPropertyChanged(nameof(CanUndo));
            return;
        }

        ClearHintCycle();
        SaveStateForUndo();

        int drawCount = State.Mode == DrawMode.DrawThree ? 3 : 1;
        int cardsToDraw = Math.Min(drawCount, Stock.Cards.Count);

        // Pop off the top of Stock and append to Waste in that same raw pop order — no
        // within-batch reversal. The last-popped card of the batch (the one furthest
        // from the top of Stock before this draw) ends up on top of Waste.
        var drawn = new List<Card>(cardsToDraw);
        for (int i = 0; i < cardsToDraw; i++)
        {
            drawn.Add(Stock.Cards[^1] with { IsFaceUp = true });
            Stock.Cards.RemoveAt(Stock.Cards.Count - 1);
        }
        foreach (var card in drawn)
            Waste.Cards.Add(card);
        State.WasteDrawBatchSize = cardsToDraw;

        if (!State.IsTimerActive && !State.HasWon && !Options.IsNoStressMode)
            State.IsTimerActive = true;
        State.MovesCount++;
        OnPropertyChanged(nameof(MovesCount));
        ScheduleIdleActionCheck();
        CheckAutocomplete();
        CheckDeadlock();
        WasteCardDrawn?.Invoke(this, EventArgs.Empty);
        OnPropertyChanged(nameof(Stock));
        OnPropertyChanged(nameof(Waste));
        OnPropertyChanged(nameof(CanUndo));
    }

    public bool CanMoveCard(Card card, Pile targetPile)
    {
        if (targetPile == null || card == null) return false;

        // Find the source pile
        var sourcePile = FindPileContaining(card);
        if (sourcePile == null) return false;

        // If card is not face up, it cannot be moved
        if (!card.IsFaceUp) return false;

        // Check rules based on target pile type
        if (targetPile.Type == PileType.Tableau)
        {
            // Validate the sub-stack from card to the pile top is a proper alternating-color run
            if (sourcePile.Type == PileType.Tableau)
            {
                int cardIndex = sourcePile.Cards.IndexOf(card);
                for (int i = cardIndex; i < sourcePile.Cards.Count - 1; i++)
                {
                    var curr = sourcePile.Cards[i];
                    var next = sourcePile.Cards[i + 1];
                    if (!next.IsFaceUp || IsRed(curr.Suit) == IsRed(next.Suit) || curr.Rank != next.Rank + 1)
                        return false;
                }
            }

            // Only King can go to empty tableau
            if (targetPile.Cards.Count == 0)
                return card.Rank == 13;

            var targetTopCard = targetPile.Cards.Last();
            if (!targetTopCard.IsFaceUp) return false;

            bool alternates = (IsRed(card.Suit) != IsRed(targetTopCard.Suit));
            bool sequential = (targetTopCard.Rank == card.Rank + 1);

            return alternates && sequential;
        }
        else if (targetPile.Type == PileType.Foundation)
        {
            // Foundation-to-foundation is legal (players reorganize which foundation slot
            // holds which suit — the only reachable case is relocating a lone Ace between
            // two otherwise-empty foundations, since any foundation with a 2+ buries its
            // Ace for good). UpdateScoreForMove excludes this from the Vegas +500 bonus so
            // it can't be shuffled back and forth for free score — see that method.

            // Foundation can only receive single cards, not stacks
            // Check if card is the top card of its pile
            if (sourcePile.Cards.Last() != card) return false;

            if (targetPile.Cards.Count == 0)
            {
                // Must be an Ace (rank 1)
                return card.Rank == 1;
            }

            var targetTopCard = targetPile.Cards.Last();
            
            // Must be same suit and exactly 1 rank higher
            bool sameSuit = (targetTopCard.Suit == card.Suit);
            bool sequential = (card.Rank == targetTopCard.Rank + 1);

            return sameSuit && sequential;
        }

        return false;
    }

    public void MoveCard(Card card, Pile targetPile)
    {
        if (!CanMoveCard(card, targetPile)) return;

        ClearHintCycle();
        SaveStateForUndo();

        var sourcePile = FindPileContaining(card);
        int index = sourcePile.Cards.IndexOf(card);

        _lastMoveSourcePileId = sourcePile.Id;
        _lastMoveTargetPileId = targetPile.Id;

        // Extract cards from the index to the end
        var cardsToMove = sourcePile.Cards.GetRange(index, sourcePile.Cards.Count - index);
        sourcePile.Cards.RemoveRange(index, sourcePile.Cards.Count - index);

        if (sourcePile == Waste && State.Mode == DrawMode.DrawThree)
            State.WasteDrawBatchSize = Math.Max(0, State.WasteDrawBatchSize - 1);

        // Add to target pile
        foreach (var c in cardsToMove)
        {
            targetPile.Cards.Add(c);
        }
        if (targetPile.Type == PileType.Foundation) _foundationCardCount += cardsToMove.Count;
        if (sourcePile.Type == PileType.Foundation)  _foundationCardCount -= cardsToMove.Count;

        // Auto flip the new top card of the source pile if it's a tableau
        bool didFlip = false;
        string? revealedCardId = null;
        if (sourcePile.Type == PileType.Tableau && sourcePile.Cards.Count > 0)
        {
            var topCard = sourcePile.Cards.Last();
            if (!topCard.IsFaceUp)
            {
                sourcePile.Cards[sourcePile.Cards.Count - 1] = topCard with { IsFaceUp = true };
                didFlip = true;
                revealedCardId = topCard.Id;
            }
        }

        // Update score
        UpdateScoreForMove(sourcePile.Type, targetPile.Type, didFlip);

        if (!State.IsTimerActive && !State.HasWon && !Options.IsNoStressMode)
            State.IsTimerActive = true;
        State.MovesCount++;
        OnPropertyChanged(nameof(MovesCount));
        ScheduleIdleActionCheck();
        CheckVictory();
        CheckAutocomplete();
        CheckDeadlock();
        // MoveCard never touches Stock, so don't notify it — doing so made the
        // stock pile re-render (and visibly jitter) on every unrelated tableau move.
        if (sourcePile == Waste || targetPile == Waste)
            OnPropertyChanged(nameof(Waste));
        OnPropertyChanged(nameof(Foundations));
        OnPropertyChanged(nameof(Tableaus));
        OnPropertyChanged(nameof(CanUndo));

        // Deliberately last: the popup is anchored to a specific CardView the UI looks
        // up by card id once it reacts to PointPopup's own change notification. Raising
        // that notification before the Foundations/Tableaus ones above would let the UI
        // go looking for the card before the pile views have rebuilt themselves for the
        // move that just happened, landing the popup on whatever card used to sit at
        // that now-stale visual slot instead.
        UpdatePointPopup(cardsToMove.Last(), sourcePile.Type, targetPile.Type, revealedCardId);
    }

    private void UpdateScoreForMove(PileType source, PileType target, bool didFlip = false)
    {
        if (Options.IsVegasScoring)
        {
            // Excludes source==Foundation so relocating a card between foundations (e.g.
            // reorganizing which foundation slot holds which suit's Ace) nets zero score
            // either way — otherwise a lone Ace shuffled between two empty foundations
            // would earn +500 every single move, forever, for free.
            if (target == PileType.Foundation && source != PileType.Foundation)
                State.Score += 500;
            else if (source == PileType.Foundation && target == PileType.Tableau)
                State.Score -= 500;
            SyncVegasScore();
        }
        else
        {
            // Standard Klondike scoring rules:
            // Waste to Tableau: 5 pts
            // Waste to Foundation: 10 pts
            // Tableau to Foundation: 10 pts
            // Turn over Tableau card: 5 pts
            // Foundation to Tableau: -15 pts
            if (source == PileType.Waste && target == PileType.Tableau) State.Score += 5;
            else if (source == PileType.Waste && target == PileType.Foundation) State.Score += 10;
            else if (source == PileType.Tableau && target == PileType.Foundation) State.Score += 10;
            else if (source == PileType.Foundation && target == PileType.Tableau) State.Score -= 15;
            if (didFlip) State.Score += 5;
            SyncVegasScore();
        }
    }

    // Point Highlights: mirrors UpdateScoreForMove's branching. A move that only turns a
    // card face up (+5, no other scoring event) shows its +5 on the card that turned over —
    // not on the moved card — matching Mac and Android.
    private void UpdatePointPopup(Card anchorCard, PileType source, PileType target, string? revealedCardId = null)
    {
        if (!Options.HoneyMode || IsAutoplayRunning) return;

        CardPointPopup? popup;
        if (Options.IsVegasScoring)
        {
            if (target == PileType.Foundation && source != PileType.Foundation)
                popup = new CardPointPopup(anchorCard.Id, "+$5");
            else if (source == PileType.Foundation && target == PileType.Tableau)
                popup = new CardPointPopup(anchorCard.Id, "-$5");
            else
                popup = null;
        }
        else
        {
            if (target == PileType.Foundation && source != PileType.Foundation)
                popup = new CardPointPopup(anchorCard.Id, "+10");
            else if (source == PileType.Waste && target == PileType.Tableau)
                popup = new CardPointPopup(anchorCard.Id, "+5");
            else if (source == PileType.Foundation && target == PileType.Tableau)
                popup = new CardPointPopup(anchorCard.Id, "-15");
            else if (revealedCardId != null)
                popup = new CardPointPopup(revealedCardId, "+5");
            else
                popup = null;
        }

        if (popup != null) ShowPointPopup(popup);
    }

    // Auto-clears after ~1s via a generation counter (bumped on every new popup; the
    // delayed clear only applies if the generation it captured still matches), the same
    // stale-callback guard the game timer and autocomplete timer above already use via
    // _syncContext to marshal back onto the UI thread.
    private void ShowPointPopup(CardPointPopup popup)
    {
        _pointPopupGeneration++;
        int generation = _pointPopupGeneration;
        PointPopup = popup;

        _pointPopupTimer?.Dispose();
        _pointPopupTimer = new System.Threading.Timer(_ =>
        {
            _syncContext?.Post(_ =>
            {
                if (_pointPopupGeneration == generation) PointPopup = null;
            }, null);
        }, null, 1000, Timeout.Infinite);
    }

    // Set by the player's first move of a deal and kept through Undo/Restart (both put
    // MovesCount back to 0) — so undoing or restarting a losing game and then dealing a
    // new one still counts as abandoning it and breaks the streak. Mac's movedThisDeal.
    private bool _movedThisDeal;

    public void SaveStateForUndo()
    {
        // No-op during autoplay so every move it makes bundles into the single
        // pre-autocomplete snapshot already pushed when Autocomplete() started.
        if (IsAutoplayRunning) return;
        _movedThisDeal = true;

        var snapshot = new GameStateSnapshot
        {
            Score                    = State.Score,
            MovesCount               = State.MovesCount,
            TimerSeconds             = State.TimerSeconds,
            RecyclesCount            = State.RecyclesCount,
            HasWon                   = State.HasWon,
            WasteDrawBatchSize       = State.WasteDrawBatchSize,
            PileCards                = new List<List<Card>>()
        };

        // Snapshot all piles
        snapshot.PileCards.Add(Stock.Cards.ToList());
        snapshot.PileCards.Add(Waste.Cards.ToList());
        foreach (var f in Foundations) snapshot.PileCards.Add(f.Cards.ToList());
        foreach (var t in Tableaus) snapshot.PileCards.Add(t.Cards.ToList());

        _undoStack.Push(snapshot);
    }

    [RelayCommand]
    public void Undo()
    {
        if (_undoStack.Count == 0 || State.HasWon) return;
        // Undo cancels a running autocomplete and reverts to its single pre-autocomplete
        // snapshot — matches Mac (the source of truth) instead of locking Undo for good.
        _autocompleteTimer?.Dispose();
        _autocompleteTimer = null;
        IsAutoplayRunning = false;
        ClearHintCycle();
        PointPopup = null;
        _lastMoveSourcePileId = null;
        _lastMoveTargetPileId = null;

        int scoreBeforeUndo = State.Score;
        var snapshot = _undoStack.Pop();
        State.Score = snapshot.Score;

        if (!Options.IsVegasScoring)
        {
            int pointsEarnedByUndoneMove = scoreBeforeUndo - State.Score;
            State.Score -= Math.Max(0, pointsEarnedByUndoneMove);
        }

        State.MovesCount = snapshot.MovesCount;
        OnPropertyChanged(nameof(MovesCount));
        // TimerSeconds deliberately NOT restored — the timer must keep running forward
        // through an undo (matches Mac's GameViewModel.undoLastAction()). Rewinding it let
        // a player undo their way to a better Best Time.
        State.RecyclesCount = snapshot.RecyclesCount;
        State.HasWon = snapshot.HasWon;
        // IsTimerActive is deliberately NOT restored — undoing a move shouldn't stop the
        // clock; the timer keeps running regardless of undo, same as it would if the
        // player just paused to think.
        State.WasteDrawBatchSize = snapshot.WasteDrawBatchSize;

        Stock.Cards.Clear();
        foreach (var c in snapshot.PileCards[0]) Stock.Cards.Add(c);

        Waste.Cards.Clear();
        foreach (var c in snapshot.PileCards[1]) Waste.Cards.Add(c);

        int index = 2;
        for (int i = 0; i < 4; i++)
        {
            Foundations[i].Cards.Clear();
            foreach (var c in snapshot.PileCards[index]) Foundations[i].Cards.Add(c);
            index++;
        }
        _foundationCardCount = Foundations.Sum(f => f.Cards.Count);

        for (int i = 0; i < 7; i++)
        {
            Tableaus[i].Cards.Clear();
            foreach (var c in snapshot.PileCards[index]) Tableaus[i].Cards.Add(c);
            index++;
        }

        CheckDeadlock();
        CheckAutocomplete();
        OnPropertyChanged(nameof(Stock));
        OnPropertyChanged(nameof(Waste));
        OnPropertyChanged(nameof(Foundations));
        OnPropertyChanged(nameof(Tableaus));
        SyncVegasScore();
        OnPropertyChanged(nameof(CanUndo));
    }

    private void CheckAutocomplete()
    {
        if (Stock.Cards.Any() || Waste.Cards.Any()) { IsAutocompletable = false; return; }
        foreach (var t in Tableaus)
        {
            if (t.Cards.Any(c => !c.IsFaceUp)) { IsAutocompletable = false; return; }
        }
        int total = Tableaus.Sum(t => t.Cards.Count) + Foundations.Sum(f => f.Cards.Count);
        if (total != 52) { IsAutocompletable = false; return; }
        IsAutocompletable = !State.HasWon;
    }

    [RelayCommand]
    public void Autocomplete()
    {
        if (!IsAutocompletable || IsAutoplayRunning) return;

        // One bundled undo snapshot for the whole sequence — SaveStateForUndo() no-ops
        // for every move made once IsAutoplayRunning is true. Undo mid-sequence cancels
        // autoplay and reverts to that snapshot (Mac behavior, the source of truth).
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
        var move = FindNextFoundationMove();
        if (move != null)
        {
            MoveCard(move.Value.Card, move.Value.Foundation);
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

    // Waste top → foundation first, then each tableau's top card, left to right.
    private (Card Card, Pile Foundation)? FindNextFoundationMove()
    {
        if (Waste.Cards.Count > 0)
        {
            var wasteTop = Waste.Cards.Last();
            foreach (var f in Foundations)
                if (CanMoveCard(wasteTop, f)) return (wasteTop, f);
        }

        foreach (var t in Tableaus)
        {
            if (t.Cards.Count == 0) continue;
            var card = t.Cards.Last();
            foreach (var f in Foundations)
                if (CanMoveCard(card, f)) return (card, f);
        }

        return null;
    }

    public void CheckVictory()
    {
        // Win is when foundations contain all 52 cards
        if (_foundationCardCount == 52)
        {
            if (!State.HasWon)
            {
                State.HasWon = true;
                State.IsTimerActive = false;

                Stats.GamesWon++;
                Stats.CurrentStreak++;
                if (Stats.CurrentStreak > Stats.LongestStreak)
                    Stats.LongestStreak = Stats.CurrentStreak;

                // TimerSeconds only actually ticks when No Stress Mode is off (see the
                // State.IsTimerActive gating on every move above) — otherwise it stays 0
                // for the whole game. Recording that 0 here would permanently pin
                // "Fastest Win" to a bogus 0s (since no real time is ever < 0) and
                // silently deflate "Avg Winning Time", so skip both when untimed.
                if (!Options.IsNoStressMode && !_untimedThisGame)
                {
                    if (Stats.ShortestWinSeconds == 0 || State.TimerSeconds < Stats.ShortestWinSeconds)
                        Stats.ShortestWinSeconds = State.TimerSeconds;
                    Stats.TotalWinSeconds += State.TimerSeconds;
                    Stats.TimedGamesWon++;
                }

                if (Options.IsVegasScoring)
                {
                    if (State.Score > Stats.VegasHighScore)
                    {
                        Stats.VegasHighScore = State.Score;
                    }
                }
                else
                {
                    // Standard-mode time penalty and bonus are applied now that the game is over.
                    // No penalties or bonuses in No Stress Mode — TimerSeconds never advances there.
                    if (!Options.IsNoStressMode && !_untimedThisGame)
                    {
                        int timePenalty = (State.TimerSeconds / 10) * 2;
                        State.Score = Math.Max(0, State.Score - timePenalty);

                        // Classic Microsoft Solitaire bonus = 700,000 / seconds. No 30-second
                        // minimum — Mac and Android apply it to any timed win, so the same
                        // game scores the same everywhere.
                        if (State.TimerSeconds > 0)
                        {
                            State.Score += 700000 / State.TimerSeconds;
                        }
                        SyncVegasScore();
                    }

                    if (State.Score > Stats.StandardHighScore)
                    {
                        Stats.StandardHighScore = State.Score;
                    }
                }

                StatsService.SaveKlondikeStats(Stats);
                CheckWinMilestones();
            }
        }
    }

    // Reload fresh first so we don't clobber Freecell/Spider's data in the shared
    // stats file with this ViewModel's (possibly stale) in-memory snapshot.
    public void ResetStats()
    {
        var stats = StatsService.LoadStats();
        stats.GamesPlayed        = 0;
        stats.GamesWon           = 0;
        stats.CurrentStreak      = 0;
        stats.LongestStreak      = 0;
        stats.VegasHighScore     = GameStatistics.VegasHighScoreStart;
        stats.VegasCumulativeScore = 0;
        stats.StandardHighScore  = 0;
        stats.ShortestWinSeconds = 0;
        stats.TimedGamesWon      = 0;
        stats.TotalWinSeconds    = 0;
        StatsService.SaveStats(stats);
        Stats = stats;

        // State.Score for an in-progress Vegas game still carries the old cumulative
        // bankroll baked in via _vegasBalanceBeforeDeal — without this, the next move's
        // SyncVegasScore() would write that stale value straight back into the
        // VegasCumulativeScore just cleared above, silently undoing the reset.
        if (Options.IsVegasScoring)
        {
            State.Score -= _vegasBalanceBeforeDeal;
            _vegasBalanceBeforeDeal = 0;
            OnPropertyChanged(nameof(ScoreDisplay));
        }
    }

    private void CheckDeadlock()
    {
        if (State.HasWon || IsAutocompletable) { HasNoMoves = false; _recycleCountAtStuck = null; return; }
        if (HasAnyLegalMoves()) { HasNoMoves = false; _recycleCountAtStuck = null; return; }

        // No progress is possible — when to say so matches Mac/Android's checkStuckState:
        // straight away once the deck can't be cycled any more; never while Vegas still
        // allows another pass; otherwise only after the player has recycled past the
        // point where this was first detected.
        bool deckExhausted = Stock.Cards.Count == 0 && !CanRecycleStock;
        if (deckExhausted) HasNoMoves = true;
        else if (Options.IsVegasScoring) HasNoMoves = false;
        else
        {
            _recycleCountAtStuck ??= State.RecyclesCount;
            HasNoMoves = State.RecyclesCount > _recycleCountAtStuck;
        }
    }

    private bool HasAnyLegalMoves()
    {
        // Check waste top — immediately playable
        var wasteTop = Waste.Cards.Count > 0 ? Waste.Cards.Last() : null;
        if (wasteTop != null)
        {
            foreach (var f in Foundations) if (CanMoveCard(wasteTop, f)) return true;
            foreach (var t in Tableaus) if (CanMoveCard(wasteTop, t)) return true;
        }

        // Check stock and buried waste cards, but only the ones that can actually ever
        // become the real top-of-waste card — see ComputeReachableStockWasteCardIds for
        // why "it's somewhere in Stock or Waste" is not the same as "reachable" in
        // Draw-Three mode.
        var reachableIds = ComputeReachableStockWasteCardIds();
        foreach (var card in Stock.Cards)
            if (reachableIds.Contains(card.Id) && CardCanPlayAnywhere(card)) return true;

        if (CanRecycleStock && Waste.Cards.Count > 1)
        {
            for (int i = 0; i < Waste.Cards.Count - 1; i++)
                if (reachableIds.Contains(Waste.Cards[i].Id) && CardCanPlayAnywhere(Waste.Cards[i])) return true;
        }

        // Check tableau moves — a move must be both legal (CanMoveCard) and progressive
        // (IsProgressiveTableauMove) to count as evidence the player isn't stuck. Pure
        // reorganization — relocating a run to a structurally-equivalent spot that
        // changes nothing about what's playable — never counts, regardless of whether
        // Stock still has cards. (Matches the Mac original's isProgressiveMove, which
        // applies unconditionally; an earlier version of this check only filtered out
        // non-progressive moves once the deck was fully exhausted, which let a purely
        // lateral tableau shuffle — e.g. relocating a run from one same-rank top to
        // another — incorrectly count as "not stuck" any time Stock still had cards.)
        foreach (var src in Tableaus)
        {
            if (src.Cards.Count == 0) continue;
            int firstFaceUp = src.Cards.FindIndex(c => c.IsFaceUp);
            if (firstFaceUp < 0) continue;
            for (int i = firstFaceUp; i < src.Cards.Count; i++)
            {
                foreach (var f in Foundations) if (CanMoveCard(src.Cards[i], f)) return true;

                foreach (var tgt in Tableaus)
                {
                    if (tgt.Id == src.Id) continue;
                    if (!CanMoveCard(src.Cards[i], tgt)) continue;
                    if (IsProgressiveTableauMove(src, i, tgt, firstFaceUp)) return true;
                }
            }
        }

        // No progressive move anywhere — CheckDeadlock decides when to announce it.
        return false;
    }

    // A tableau-to-tableau move is "progress" — as opposed to pure reorganization that
    // changes nothing about what's ultimately playable — exactly when one of these holds
    // (matches the Mac original's isProgressiveMove):
    //   - It fully empties the source column, AND the target wasn't already empty
    //     (otherwise it's just relocating which column happens to be the empty one —
    //     e.g. shuffling a lone King back and forth between two empty columns forever).
    //   - It reveals a face-down card underneath (there's a hidden card below the run
    //     being moved).
    //   - It exposes a face-up card underneath that's now immediately playable to a
    //     foundation.
    // Everything else — reorganizing an already-fully-visible column without emptying it,
    // or without exposing anything new — is not progress.
    private bool IsProgressiveTableauMove(Pile src, int cardIndex, Pile tgt, int firstFaceUp)
    {
        if (cardIndex == 0)
            return tgt.Cards.Count > 0;

        if (cardIndex == firstFaceUp && firstFaceUp > 0)
            return true;

        // Can't use CanMoveCard(..., foundation) here — it requires the card to already
        // be its pile's actual top, but src.Cards[cardIndex-1] is still buried under the
        // cards we'd be moving away (that's the whole point of "exposes"). Guaranteed
        // face-up here since cardIndex > firstFaceUp.
        return CanReachFoundation(src.Cards[cardIndex - 1]);
    }

    // Draw-Three's fan only ever exposes the LAST-popped card of each drawn 3-card batch
    // as the real, playable top-of-waste — the other two are shown for visibility but can
    // never be selected. Recycling reverses the whole waste pile back into Stock; because
    // drawing itself no longer reorders a batch (see DrawCard), a full draw-through
    // followed by exactly one recycle reconstructs the original Stock order exactly
    // (reverse-of-reverse is the identity) — so recycling never surfaces a different card
    // out of any given batch. Only 1 of every 3 cards in a batch is EVER reachable, no
    // matter how many times the pile is recycled. Draw-One has no such restriction —
    // every card is its own batch of one and is always reachable.
    //
    // Simulated on copies of Stock/Waste (never mutates real state) by literally replaying
    // DrawCard's mechanics: draw through whatever's left in Stock, then — if recycling is
    // still allowed — simulate exactly one recycle-and-redraw on top of that. One recycle
    // is always enough (recycling further is a no-op, reproducing the same result), but
    // it must actually be simulated: if Stock is already empty (nothing left to draw
    // through on its own), skipping this step would wrongly treat every card sitting in
    // Waste as permanently unreachable even when a recycle would legitimately surface one.
    private HashSet<string> ComputeReachableStockWasteCardIds()
    {
        var reachable = new HashSet<string>();
        int batchSize = State.Mode == DrawMode.DrawThree ? 3 : 1;

        var simStock = new List<Card>(Stock.Cards);
        var simWaste = new List<Card>(Waste.Cards);

        void DrawThroughStock()
        {
            while (simStock.Count > 0)
            {
                int take = Math.Min(batchSize, simStock.Count);
                var drawn = new List<Card>(take);
                for (int i = 0; i < take; i++)
                {
                    drawn.Add(simStock[^1]);
                    simStock.RemoveAt(simStock.Count - 1);
                }
                foreach (var card in drawn)
                    simWaste.Add(card);
                reachable.Add(simWaste[^1].Id);
            }
        }

        DrawThroughStock();

        bool canRecycle = simWaste.Count > 0 && !IsVegasRecycleLimitReached;
        if (canRecycle)
        {
            var reversed = new List<Card>(simWaste);
            reversed.Reverse();
            simStock = reversed;
            simWaste = new List<Card>();
            DrawThroughStock();
        }

        return reachable;
    }

    private bool CanReachFoundation(Card card)
    {
        foreach (var f in Foundations)
        {
            if (f.Cards.Count == 0 && card.Rank == 1) return true;
            if (f.Cards.Count > 0 && f.Cards.Last().Suit == card.Suit && card.Rank == f.Cards.Last().Rank + 1) return true;
        }
        return false;
    }

    private bool CardCanPlayAnywhere(Card card)
    {
        if (CanReachFoundation(card)) return true;
        foreach (var t in Tableaus)
        {
            if (t.Cards.Count == 0 && card.Rank == 13) return true;
            if (t.Cards.Count > 0 && t.Cards.Last().IsFaceUp
                && IsRed(card.Suit) != IsRed(t.Cards.Last().Suit)
                && card.Rank == t.Cards.Last().Rank - 1) return true;
        }
        return false;
    }

    // MARK: - Hint

    public void FindHint()
    {
        // Rebuild the list on first press (or after any state change cleared it)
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

    // Public so the view can clear the queue when a hint's on-screen timer expires
    // (auto-dismiss), matching the rule that the next Hint press starts fresh.
    public void ClearHintCycle()
    {
        _hintCycleList.Clear();
        _hintCycleIndex = 0;
        ActiveHint      = null;
    }

    private bool IsSafeFoundationMove(Card card)
    {
        if (card.Rank <= 2) return true;
        bool isRed = card.Suit == CardSuit.Hearts || card.Suit == CardSuit.Diamonds;
        int reqRank = card.Rank - 1;
        int safeCount = 0;
        foreach (var foundation in Foundations)
        {
            if (foundation.Cards.Count > 0)
            {
                var top = foundation.Cards.Last();
                bool topIsRed = top.Suit == CardSuit.Hearts || top.Suit == CardSuit.Diamonds;
                if (topIsRed != isRed && top.Rank >= reqRank)
                {
                    safeCount++;
                }
            }
        }
        return safeCount == 2;
    }

    private GameStateSnapshot CreateVirtualSnapshot()
    {
        var snapshot = new GameStateSnapshot();
        snapshot.PileCards.Add(Stock.Cards.ToList());
        snapshot.PileCards.Add(Waste.Cards.ToList());
        foreach (var f in Foundations) snapshot.PileCards.Add(f.Cards.ToList());
        foreach (var t in Tableaus) snapshot.PileCards.Add(t.Cards.ToList());
        return snapshot;
    }

    private void RestoreVirtualSnapshot(GameStateSnapshot snapshot)
    {
        Stock.Cards.Clear();
        foreach (var c in snapshot.PileCards[0]) Stock.Cards.Add(c);
        
        Waste.Cards.Clear();
        foreach (var c in snapshot.PileCards[1]) Waste.Cards.Add(c);
        
        int index = 2;
        for (int i = 0; i < Foundations.Count; i++)
        {
            Foundations[i].Cards.Clear();
            foreach (var c in snapshot.PileCards[index]) Foundations[i].Cards.Add(c);
            index++;
        }
        for (int i = 0; i < Tableaus.Count; i++)
        {
            Tableaus[i].Cards.Clear();
            foreach (var c in snapshot.PileCards[index]) Tableaus[i].Cards.Add(c);
            index++;
        }
    }

    /// <summary>This card can go up to a foundation right now without ever being missed.</summary>
    private bool CanSafelyGoUp(Card card) =>
        IsSafeFoundationMove(card) && Foundations.Any(f => CanMoveCard(card, f));

    // A column move for a card that can safely go up instead: kept in the list, but it never
    // comes before sending the card up (same as the Mac).
    private const int ParkInsteadOfUpScore = 10;

    private List<(int Score, HintMove Hint)> EvaluateImmediateMoves(int depth = 0)
    {
        var scored   = new List<(int Score, HintMove Hint)>();
        var wasteTop = Waste.Cards.Count > 0 ? Waste.Cards.Last() : null;

        // Priority 1 (1000): any card (waste top or tableau top) → Foundation
        if (wasteTop != null)
            foreach (var f in Foundations)
                if (CanMoveCard(wasteTop, f))
                {
                    int score = IsSafeFoundationMove(wasteTop) ? 1000 : 200;
                    scored.Add((score, new HintMove(wasteTop, Waste.Id, f.Id,
                        $"Move {RankStr(wasteTop.Rank)}{SuitStr(wasteTop.Suit)} to Foundation.")));
                }

        foreach (var src in Tableaus)
        {
            if (src.Cards.Count == 0) continue;
            var card = src.Cards.Last();
            foreach (var f in Foundations)
                if (CanMoveCard(card, f))
                {
                    int score = IsSafeFoundationMove(card) ? 1000 : 200;
                    scored.Add((score, new HintMove(card, src.Id, f.Id,
                        $"Move {RankStr(card.Rank)}{SuitStr(card.Suit)} to Foundation.")));
                }
        }

        // Priority 2 (500 + hidden×100) / Priority 4 (150): tableau → tableau. Checks
        // every possible sub-run start within the face-up portion (i from firstFaceUp to
        // the pile's end), not just the run's very first card, and only suggests a move
        // that IsProgressiveTableauMove actually counts as progress — the identical
        // legality + progressiveness test HasAnyLegalMoves uses, so Hint and
        // stuck-detection can never disagree: if Hint has nothing to suggest here, the
        // board is also correctly flagged stuck, and vice versa (matches the Mac
        // original's guarantee). Suggesting a legal-but-purely-lateral reshuffle (e.g.
        // relocating a run between two structurally-equivalent spots) would let Hint
        // recommend something HasAnyLegalMoves correctly ignores as non-progress.
        foreach (var src in Tableaus)
        {
            if (src.Cards.Count == 0) continue;
            int firstFaceUp = src.Cards.FindIndex(c => c.IsFaceUp);
            if (firstFaceUp < 0) continue;

            for (int i = firstFaceUp; i < src.Cards.Count; i++)
            {
                var card = src.Cards[i];
                bool revealsHidden = i == firstFaceUp && firstFaceUp > 0;
                bool goesUpInstead = i == src.Cards.Count - 1 && CanSafelyGoUp(card);

                foreach (var tgt in Tableaus)
                {
                    if (tgt.Id == src.Id) continue;
                    if (!CanMoveCard(card, tgt)) continue;
                    if (!IsProgressiveTableauMove(src, i, tgt, firstFaceUp)) continue;

                    bool emptiesColumn = (i == 0);
                    int vacateBonus = emptiesColumn ? 250 : 0;

                    if (revealsHidden)
                    {
                        scored.Add((goesUpInstead ? ParkInsteadOfUpScore : 500 + firstFaceUp * 150 + vacateBonus, new HintMove(card, src.Id, tgt.Id,
                            $"Move {RankStr(card.Rank)}{SuitStr(card.Suit)} sequence.")));
                    }
                    else if (tgt.Cards.Count > 0)
                    {
                        scored.Add((goesUpInstead ? ParkInsteadOfUpScore : 150 + vacateBonus, new HintMove(card, src.Id, tgt.Id,
                            $"Move {RankStr(card.Rank)}{SuitStr(card.Suit)} sequence.")));
                    }
                    else
                    {
                        int score = emptiesColumn ? 50 : 150;
                        scored.Add((score, new HintMove(card, src.Id, tgt.Id,
                            $"Move {RankStr(card.Rank)}{SuitStr(card.Suit)} sequence.")));
                    }
                }
            }
        }

        // Priority 3 (300): waste top → tableau
        if (wasteTop != null)
            foreach (var t in Tableaus)
                if (CanMoveCard(wasteTop, t))
                    scored.Add((CanSafelyGoUp(wasteTop) ? ParkInsteadOfUpScore : 300, new HintMove(wasteTop, Waste.Id, t.Id,
                        $"Move {RankStr(wasteTop.Rank)}{SuitStr(wasteTop.Suit)} from waste.")));

        // Priority 5 (50) / 6 (20): draw from stock / recycle waste — only when a card
        // that can ACTUALLY become the real top-of-waste would land somewhere. In
        // Draw-Three, "somewhere in Stock/Waste" isn't enough: only the first and last
        // card of each drawn 3-card group can ever become the true playable top — the
        // middle card is stuck there through any number of recycles (see
        // ComputeReachableStockWasteCardIds). Suggesting a draw/recycle whenever the
        // pile is merely non-empty recommends a dead-end action forever once every
        // reachable card is a dud, even after stuck-detection has correctly given up.
        var reachableIds = ComputeReachableStockWasteCardIds();
        if (Stock.Cards.Count > 0 && Stock.Cards.Any(c => reachableIds.Contains(c.Id) && CardCanPlayAnywhere(c)))
            scored.Add((50, new HintMove(new Card("deal", CardSuit.Spades, 1, false), Stock.Id, "", "Draw from stock.")));

        if (Stock.Cards.Count == 0 && Waste.Cards.Count > 0)
        {
            if (!IsVegasRecycleLimitReached && Waste.Cards.Any(c => reachableIds.Contains(c.Id) && CardCanPlayAnywhere(c)))
                scored.Add((20, new HintMove(new Card("recycle", CardSuit.Spades, 1, false), Waste.Id, Stock.Id,
                    "Recycle waste back to stock.")));
        }

        if (depth == 0)
        {
            var enhancedScores = new List<(int Score, HintMove Hint)>();
            var originalState = CreateVirtualSnapshot();
            
            foreach (var (baseScore, move) in scored)
            {
                if (string.IsNullOrEmpty(move.SourcePileId) || move.SourcePileId == Stock.Id || (move.SourcePileId == Waste.Id && move.TargetPileId == Stock.Id))
                {
                    enhancedScores.Add((baseScore, move));
                    continue;
                }
                
                bool validSource = false;
                List<Card> dragStack = new();
                
                if (move.SourcePileId == Waste.Id)
                {
                    if (Waste.Cards.Count > 0 && Waste.Cards.Last().Id == move.Card.Id)
                    {
                        dragStack.Add(Waste.Cards.Last());
                        Waste.Cards.RemoveAt(Waste.Cards.Count - 1);
                        validSource = true;
                    }
                }
                else
                {
                    var srcCol = Tableaus.FirstOrDefault(t => t.Id == move.SourcePileId);
                    if (srcCol != null)
                    {
                        int cardIdx = srcCol.Cards.FindIndex(c => c.Id == move.Card.Id);
                        if (cardIdx >= 0)
                        {
                            dragStack = srcCol.Cards.GetRange(cardIdx, srcCol.Cards.Count - cardIdx);
                            srcCol.Cards.RemoveRange(cardIdx, dragStack.Count);
                            if (srcCol.Cards.Count > 0 && !srcCol.Cards.Last().IsFaceUp)
                            {
                                srcCol.Cards[^1] = srcCol.Cards[^1] with { IsFaceUp = true };
                            }
                            validSource = true;
                        }
                    }
                }
                
                if (!validSource)
                {
                    enhancedScores.Add((baseScore, move));
                    RestoreVirtualSnapshot(originalState);
                    continue;
                }
                
                var tgtCol = Tableaus.FirstOrDefault(t => t.Id == move.TargetPileId);
                if (tgtCol != null)
                {
                    tgtCol.Cards.AddRange(dragStack);
                }
                else
                {
                    var tgtFnd = Foundations.FirstOrDefault(f => f.Id == move.TargetPileId);
                    if (tgtFnd != null)
                    {
                        tgtFnd.Cards.AddRange(dragStack);
                    }
                }
                
                // Moving the same card again earns nothing: parking a card on a column used to
                // be paid for the foundation move it could have made straight away.
                var nextLevel = EvaluateImmediateMoves(1).Where(x => x.Hint.Card.Id != move.Card.Id).ToList();
                if (nextLevel.Count > 0)
                {
                    int bestNextScore = nextLevel.Max(x => x.Score);
                    int futureScore = (int)(bestNextScore * 0.8);
                    enhancedScores.Add((baseScore + futureScore, move));
                }
                else
                {
                    enhancedScores.Add((baseScore, move));
                }
                
                RestoreVirtualSnapshot(originalState);
            }
            scored = enhancedScores;
        }

        return scored;
    }

    private List<HintMove> CollectAllHints()
    {
        var scored = EvaluateImmediateMoves(0);
        var hints = scored.OrderByDescending(s => s.Score).Select(s => s.Hint).ToList();

        // Deliberately no "King to empty column" last-resort fallback here: that move is
        // only ever offered when it's non-progressive (an already-fully-face-up column
        // being relocated to another empty column — see IsProgressiveTableauMove), and
        // surfacing it anyway would let Hint suggest something HasAnyLegalMoves correctly
        // treats as not-a-real-move, breaking the guarantee that Hint and stuck-detection
        // never disagree (matches the Mac original, which has no such fallback either).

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

    private static string RankStr(int rank) => rank switch { 1 => "A", 11 => "J", 12 => "Q", 13 => "K", _ => rank.ToString() };
    private static string SuitStr(CardSuit suit) => suit switch
    {
        CardSuit.Spades => "♠", CardSuit.Hearts => "♥",
        CardSuit.Diamonds => "♦", CardSuit.Clubs => "♣", _ => ""
    };

    public bool CanUndo => _undoStack.Count > 0 && !State.HasWon;

    private Pile FindPileContaining(Card card)
    {
        if (Stock.Cards.Contains(card)) return Stock;
        if (Waste.Cards.Contains(card)) return Waste;
        
        var found = Foundations.FirstOrDefault(f => f.Cards.Contains(card));
        if (found != null) return found;

        return Tableaus.FirstOrDefault(t => t.Cards.Contains(card))!;
    }

    private static bool IsRed(CardSuit suit)
    {
        return suit == CardSuit.Hearts || suit == CardSuit.Diamonds;
    }

    [RelayCommand]
    public void UpdateFeltColor(FeltColorTheme theme)
    {
        Options.FeltColor = theme;
        Options.CustomFeltColorRevision++;
        SettingsService.SaveOptions(Options);
        WeakReferenceMessenger.Default.Send(new OptionsChangedMessage(Options));
    }
}

public class GameStateSnapshot
{
    public int Score { get; set; }
    public int MovesCount { get; set; }
    public int TimerSeconds { get; set; }
    public int RecyclesCount { get; set; }
    public bool HasWon { get; set; }
    public int WasteDrawBatchSize { get; set; }

    public List<List<Card>> PileCards { get; set; } = new();
}
