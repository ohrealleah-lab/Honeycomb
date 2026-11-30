using System;
using Avalonia;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Interactivity;
using Avalonia.Media;
using Avalonia.Threading;
using CommunityToolkit.Mvvm.Messaging;
using SoliBee.Core.Localization;
using SoliBee.Core.Models;
using SoliBee.Core.Services;
using SoliBee.Core.ViewModels;
using SoliBee.Desktop.Services;
using System.Collections.Generic;
using System.ComponentModel;
using System.Linq;
using System.Threading.Tasks;

namespace SoliBee.Desktop.Views;


public partial class HoneycombView : UserControl
{
    // See GameView.UpdateBoardScrim — tells MainWindow whether this view's post-match
    // OverlayPanel or steal-confirmation dialog is up so it can extend the darkening
    // over the toolbar too. StealConfirmationPanel doubles as its own scrim (it's the
    // Background="#80000000" Border the confirmation card sits inside) but, unlike
    // OverlayPanelScrim, was never sized to the real game area — it only ever
    // Stretch-filled its parent's tight-fit content size, missing the side margins
    // around a centered board and (since GameAreaGrid excludes the toolbar row) the
    // menu bar strip, which is what the BoardScrimRequestMessage send below covers.
    private void UpdateBoardScrim()
    {
        OverlayPanelScrim.IsVisible = OverlayPanel.IsVisible;
        if (TopLevel.GetTopLevel(this) is MainWindow mw)
        {
            mw.SizeElementToGameArea(OverlayPanelScrim);
            if (StealConfirmationPanel.IsVisible) mw.SizeElementToGameArea(StealConfirmationPanel);
        }
        WeakReferenceMessenger.Default.Send(new BoardScrimRequestMessage(this,
            OverlayPanel.IsVisible || StealConfirmationPanel.IsVisible));
    }

    private AppLanguage _language = AppLanguage.English;
    private HoneycombViewModel? _vm;
    private int _selectedHandIndex = -1;
    
    // Keyboard Cursor State
    private enum CursorZone { PlayerHand, Board, OpponentHand }
    private CursorZone _cursorZone = CursorZone.PlayerHand;
    private int _cursorIndex = 0;
    private bool _isKeyboardCursorActive = false;

    private bool _isStealingCard = false;
    private bool _overlayDismissed = false;
    private bool _bannerActive = false;

    private int _lastEmptyCells = 9;
    private bool _resultSoundPlayed = false;


    // Pointer-capture drag state (same approach as CardView)
    private Point? _dragStartPoint;
    private bool _isDragging;
    private int _dragHandIndex = -1;        // which hand card is being dragged
    private Border? _dragGhost;             // floating ghost card shown during drag
    private Canvas? _dragCanvas;            // top-level overlay canvas
    // Static origin the ghost's Canvas.Left/Top is set to once at creation —
    // _dragGhostTx carries the per-mousemove delta from here instead of Canvas.Left/
    // Top being rewritten on every move, so tracking the cursor skips layout.
    private TranslateTransform? _dragGhostTx;
    private Point _dragGhostOrigin;

    // Board-cell background colors — shared static instances instead of allocating a
    // new SolidColorBrush on every Refresh() (called on every PropertyChanged), same
    // pattern as CardView's _brush* static fields.
    private static readonly SolidColorBrush _brushCellDefault = new(Color.Parse("#59000000"));
    // .Color kept in sync with CardView._hintHighlightColor by CardView.ApplyThemeColors.
    internal static readonly SolidColorBrush _brushCellHintHighlight = new(Color.Parse("#80FFD700"));

    private readonly Border[] _boardCells = new Border[9];
    private readonly HoneycombCardView[] _boardCards = new HoneycombCardView[9];
    
    private readonly HoneycombCardView[] _playerHandViews;
    private readonly HoneycombCardView[] _opponentHandViews;

    public HoneycombView()
    {
        InitializeComponent();

        _playerHandViews = new[] { PlayerHand0, PlayerHand1, PlayerHand2, PlayerHand3, PlayerHand4 };
        _opponentHandViews = new[] { OpponentHand0, OpponentHand1, OpponentHand2, OpponentHand3, OpponentHand4 };

        for (int i = 0; i < 5; i++)
        {
            _playerHandViews[i].OnCardClicked += HandCard_Clicked;
            _opponentHandViews[i].OnCardClicked += HandCard_Clicked;
        }

        for (int i = 0; i < 9; i++)
        {
            var cellBorder = new Border
            {
                Background = _brushCellDefault,
                CornerRadius = new Avalonia.CornerRadius(16),
                Margin = new Avalonia.Thickness(4),
                Width = 195,
                Height = 276,
                Tag = i
            };
            cellBorder.PointerPressed += Cell_PointerPressed;
            Grid.SetRow(cellBorder, i / 3);
            Grid.SetColumn(cellBorder, i % 3);
            BoardGrid.Children.Add(cellBorder);
            _boardCells[i] = cellBorder;

            var cardView = new HoneycombCardView
            {
                Margin = new Avalonia.Thickness(4),
                IsHitTestVisible = true // Changed to allow pointer events on board cards for Steal flow
            };
            cardView.OnRuleAnimationScaleChanged += (isAnimating) =>
            {
                cardView.ZIndex = isAnimating ? 100 : 0;
            };
            Grid.SetRow(cardView, i / 3);
            Grid.SetColumn(cardView, i % 3);
            BoardGrid.Children.Add(cardView);
            _boardCards[i] = cardView;
        }

        SetupDragAndDrop();

        _language = SettingsService.LoadOptions().Language;
        ApplyLocalization();
        // Keep this view's static text in sync with a language change made while it's open
        // (e.g. Preferences opened over the running game) — mirrors MainWindow's own
        // OptionsChangedMessage -> ApplyLocalization hookup.
        WeakReferenceMessenger.Default.Register<OptionsChangedMessage>(this, (r, m) =>
        {
            if (m.Options.Language != _language)
            {
                _language = m.Options.Language;
                ApplyLocalization();
                if (_vm != null) Refresh(_vm);
            }
        });

        RuleToast.OnDismissed += () => {
            _bannerActive = false;
            BannerTapCatcher.IsHitTestVisible = false;
            // Reveals whatever's queued behind the banner that just finished (if
            // anything) — Vm_OnFlashBanner picks it up via OnFlashBanner and flips
            // _bannerActive back to true, so the win/lose overlay (gated on
            // !_bannerActive) stays held back until the whole queue has drained.
            _vm?.AdvanceBannerQueue();
            if (_vm != null) Refresh(_vm);
        };

        Loaded += (s, e) =>
        {
            _vm = DataContext as HoneycombViewModel;
            if (_vm != null)
            {
                _vm.PropertyChanged += Vm_PropertyChanged;
                _vm.OnFlashBanner += Vm_OnFlashBanner;
                _vm.ReplayCurrentBanner(); // show a banner that became current while this view was detached
                _vm.OnSwapLifting += Vm_OnSwapLifting;
                _vm.OnSwapLanded += Vm_OnSwapLanded;
                _vm.CheckLoadingBanner();
                Refresh(_vm);
            }
        };

        // MainWindow caches and reattaches this view on every game switch, so Loaded
        // fires again on every reattach — without this, each switch back to Honeycomb
        // stacked another set of subscriptions onto the same VM instance.
        Unloaded += (s, e) =>
        {
            if (_vm != null)
            {
                _vm.PropertyChanged -= Vm_PropertyChanged;
                _vm.OnFlashBanner -= Vm_OnFlashBanner;
                _vm.OnSwapLifting -= Vm_OnSwapLifting;
                _vm.OnSwapLanded -= Vm_OnSwapLanded;
            }
            // A Nectar Exchange lift in progress when the player switches games never
            // gets its OnSwapLanded (unsubscribed above), which is what clears the lift —
            // the two cards would come back still scaled up with a shadow.
            foreach (var v in _playerHandViews) ClearLift(v);
            foreach (var v in _opponentHandViews) ClearLift(v);
        };
    }
    
    // Applies the current language to every static button/label in this view. Runs once at
    // construction and again whenever OptionsChangedMessage reports a language change,
    // matching MainWindow's ApplyLocalization pattern. Dynamic strings built elsewhere in
    // this file (rule names, overlay title/subtitle, "obtained all cards" line) also read
    // Strings.Get(..., _language) at the point they're built, so they pick up the current
    // language too.
    private void ApplyLocalization()
    {
        // PlayerHandLabel (like OpponentHandLabel) is driven by RefreshCore, not a
        // static localized string — see the comment there. It shows a rank tied to
        // lifetime cards collected, not just "Player" for everyone.

        RulesTitle.Text          = Strings.Get(StringKey.RulesBannerTitle, _language);
        StealInstructionText.Text = Strings.Get(StringKey.StealInstruction, _language);
        CancelStealText.Text      = Strings.Get(StringKey.Cancel, _language);

        NewGameButtonText.Text  = Strings.Get(StringKey.NewGame, _language);
        RematchButtonText.Text  = Strings.Get(StringKey.Rematch, _language);
        StealCardButtonText.Text = Strings.Get(StringKey.StealCard, _language);
        ChangeDeckButtonText.Text = Strings.Get(StringKey.ChangeDeck, _language);

        OverlayLoseTitle.Text = Strings.Get(StringKey.NotTodayPartner, _language);

        BankFullWarningText.Text       = Strings.Get(StringKey.CardBankFullLine1, _language);
        AllSecretsWarningText.Text     = Strings.Get(StringKey.CardBankFullLine2, _language);
        AlreadyStolenWarningText.Text  = Strings.Get(StringKey.RematchToTakeAnother, _language);
        StealProtectionText.Text       = Strings.Get(StringKey.StealProtectionLine, _language);

        StealConfirmationTitleText.Text = Strings.Get(StringKey.ConfirmStealTitle, _language);
        CancelStealDialogButton.Content = Strings.Get(StringKey.Cancel, _language);
        ConfirmStealDialogButton.Content = Strings.Get(StringKey.Ok, _language);
    }

    private void Vm_OnFlashBanner(string message, bool isLongDuration)
    {
        // All toasts are a uniform 2s now (isLongDuration no longer distinguishes
        // anything display-wise — kept on the event/queue only because removing it
        // would mean touching every EnqueueBanner call site in HoneycombViewModel for
        // no behavioral gain). The one exception: Avalonia's startup cost (unlike Mac's
        // native AppKit path) eats into the very first loading banner's visible time
        // before the window is even on screen, so that one banner alone gets 3s.
        var duration = BannerCatalog.ConsumeAppLaunchLoadingFlag() ? TimeSpan.FromSeconds(3) : TimeSpan.FromSeconds(2);
        var manualDismiss = SettingsService.LoadOptions().ManuallyDismissBanners;
        Dispatcher.UIThread.Post(() => {
            _bannerActive = true;
            RuleToast.Flash(message, duration, manualDismiss);
            BannerTapCatcher.IsHitTestVisible = true;
        });
    }

    // Board-wide tap-catcher: while a manually-dismissed toast is up, the game is
    // "paused" — any board/hand click (not just the toast itself) dismisses it instead
    // of being forwarded to the card underneath.
    private void BannerTapCatcher_PointerPressed(object? sender, PointerPressedEventArgs e)
    {
        if (RuleToast.IsVisible) RuleToast.Dismiss();
    }

    // Beat 1 (Lift) of the Nectar Exchange 3-beat sequence — scales the two
    // pre-swap cards up in place with a shadow, matching the Swift port's
    // SwapLiftEffect modifier (swapAnimationPhase == .lifting). Runs before any
    // data change, so it operates on the real hand-slot views, not ghosts.
    private void Vm_OnSwapLifting(int playerIndex, int opponentIndex)
    {
        Dispatcher.UIThread.Post(() =>
        {
            SoundService.PlayShuffle();
            if (playerIndex >= 0 && playerIndex < _playerHandViews.Length) ApplyLift(_playerHandViews[playerIndex]);
            if (opponentIndex >= 0 && opponentIndex < _opponentHandViews.Length) ApplyLift(_opponentHandViews[opponentIndex]);
        });
    }

    private static void ApplyLift(Control view, bool instant = false)
    {
        var scale = new ScaleTransform(instant ? 1.5 : 1.0, instant ? 1.5 : 1.0);
        view.RenderTransform = scale;
        view.ZIndex = 100;
        var effect = new Avalonia.Media.DropShadowEffect { Color = Colors.Black, OffsetX = 0, OffsetY = 0, BlurRadius = instant ? 20 : 0, Opacity = instant ? 0.5 : 0.0 };
        view.Effect = effect;

        if (!instant)
        {
            var liftEase = new Avalonia.Animation.Easings.CubicEaseInOut();
            scale.Transitions = new Avalonia.Animation.Transitions
            {
                new Avalonia.Animation.DoubleTransition { Property = ScaleTransform.ScaleXProperty, Duration = TimeSpan.FromMilliseconds(300), Easing = liftEase },
                new Avalonia.Animation.DoubleTransition { Property = ScaleTransform.ScaleYProperty, Duration = TimeSpan.FromMilliseconds(300), Easing = liftEase }
            };
            effect.Transitions = new Avalonia.Animation.Transitions
            {
                new Avalonia.Animation.DoubleTransition { Property = Avalonia.Media.DropShadowEffect.BlurRadiusProperty, Duration = TimeSpan.FromMilliseconds(300), Easing = liftEase },
                new Avalonia.Animation.DoubleTransition { Property = Avalonia.Media.DropShadowEffect.OpacityProperty, Duration = TimeSpan.FromMilliseconds(300), Easing = liftEase }
            };

            scale.ScaleX = 1.5;
            scale.ScaleY = 1.5;
            effect.BlurRadius = 20;
            effect.Opacity = 0.5;
        }
    }

    private static void ClearLift(Control view)
    {
        view.RenderTransform = null;
        view.ZIndex = 0;
        view.Effect = null;
    }

    // Nectar Exchange (Swap) trade landed — the ViewModel already applied it (and
    // NotifyStateChanged will snap the two real slots to their new content), so
    // this plays a floating ghost of each pre-swap card sliding across to the
    // other side's slot, matching the Swift port's matchedGeometryEffect-driven
    // cross-position animation (mac/shared HoneycombView.swift /
    // HoneycombViewModel.stageSwapAnimation) instead of Windows' previous in-place
    // flip, which didn't visually cross hands at all.
    private void Vm_OnSwapLanded(HoneycombCard preSwapPlayerCard, HoneycombCard preSwapOpponentCard, int playerIndex, int opponentIndex)
    {
        // Hide and un-scale the real slots synchronously before the UI thread can draw 
        // the newly swapped cards that the ViewModel just applied! 
        if (playerIndex >= 0 && playerIndex < _playerHandViews.Length) 
        {
            ClearLift(_playerHandViews[playerIndex]);
            _playerHandViews[playerIndex].Opacity = 0;
        }
        if (opponentIndex >= 0 && opponentIndex < _opponentHandViews.Length) 
        {
            ClearLift(_opponentHandViews[opponentIndex]);
            _opponentHandViews[opponentIndex].Opacity = 0;
        }
        _ = PlaySwapSlideAnimation(preSwapPlayerCard, preSwapOpponentCard, playerIndex, opponentIndex);
    }

    // Slides a floating ghost of each pre-swap card from its original hand slot to
    // the slot it now occupies in the other player's row — 0.9s ease-in-out,
    // matching the Swift port's withAnimation(.easeInOut(duration: 0.9)). The two
    // real slot views are hidden for the duration so the instant data-level swap
    // already applied by NotifyStateChanged isn't visible underneath, then revealed
    // once the ghosts land.
    private async Task PlaySwapSlideAnimation(HoneycombCard preSwapPlayerCard, HoneycombCard preSwapOpponentCard, int playerIndex, int opponentIndex)
    {
        // Vm_OnSwapLanded hid both real slots before calling this — every exit path,
        // including the early bail-outs below (no canvas, slots not laid out), must
        // show them again, or those two hand cards stay invisible for the rest of the match.
        try
        {
            await PlaySwapSlideAnimationCore(preSwapPlayerCard, preSwapOpponentCard, playerIndex, opponentIndex);
        }
        finally
        {
            if (playerIndex >= 0 && playerIndex < _playerHandViews.Length) _playerHandViews[playerIndex].Opacity = 1;
            if (opponentIndex >= 0 && opponentIndex < _opponentHandViews.Length) _opponentHandViews[opponentIndex].Opacity = 1;
        }
    }

    private async Task PlaySwapSlideAnimationCore(HoneycombCard preSwapPlayerCard, HoneycombCard preSwapOpponentCard, int playerIndex, int opponentIndex)
    {
        if (_dragCanvas == null) _dragCanvas = this.FindControl<Canvas>("HoneycombDragCanvas");
        if (_dragCanvas == null) return;
        if (playerIndex < 0 || playerIndex >= _playerHandViews.Length) return;
        if (opponentIndex < 0 || opponentIndex >= _opponentHandViews.Length) return;

        var playerSlot = _playerHandViews[playerIndex];
        var opponentSlot = _opponentHandViews[opponentIndex];

        // Clear Lift FIRST so that TranslatePoint gets the true layout coordinates, 
        // avoiding a double-scale offset jerk when the ghost scales itself up.
        ClearLift(playerSlot);
        ClearLift(opponentSlot);

        var playerPos = playerSlot.TranslatePoint(new Point(0, 0), _dragCanvas);
        var opponentPos = opponentSlot.TranslatePoint(new Point(0, 0), _dragCanvas);
        if (playerPos == null || opponentPos == null) return;

        var size = playerSlot.Bounds.Size;

        HoneycombCardView MakeGhost(HoneycombCard card, Point start)
        {
            var ghost = new HoneycombCardView { Width = size.Width, Height = size.Height, IsHitTestVisible = false };
            _ = ghost.RenderCard(card);
            
            var scale = new ScaleTransform(1.5, 1.5);
            var translate = new TranslateTransform(0, 0);
            var group = new TransformGroup();
            group.Children.Add(scale);
            group.Children.Add(translate);
            ghost.RenderTransform = group;
            ghost.ZIndex = 100;
            ghost.Effect = new Avalonia.Media.DropShadowEffect { Color = Colors.Black, OffsetX = 0, OffsetY = 0, BlurRadius = 20, Opacity = 0.5 };

            Canvas.SetLeft(ghost, start.X);
            Canvas.SetTop(ghost, start.Y);
            _dragCanvas.Children.Add(ghost);
            return ghost;
        }

        var playerGhost = MakeGhost(preSwapPlayerCard, playerPos.Value);
        var opponentGhost = MakeGhost(preSwapOpponentCard, opponentPos.Value);

        playerSlot.Opacity = 0;
        opponentSlot.Opacity = 0;

        // Force a layout/render pass so the newly-spawned ghosts' initial positions 
        // are firmly established in the compositor before we attach Transitions and 
        // change their destination. This prevents Avalonia from flickering or 
        // skipping the animation if it processes creation and movement in the same frame.
        await Task.Delay(16);

        // Beat 2: Flight — ghosts glide across the board at full 1.5x lift scale.
        // We use TranslateTransform instead of Canvas.Left/Top so the transition runs
        // on the compositor (GPU) at 60+ FPS without forcing a CPU layout pass every frame.
        const int flightMs = 800;
        var flightEase = new Avalonia.Animation.Easings.CubicEaseInOut();

        var playerTranslate = (TranslateTransform)((TransformGroup)playerGhost.RenderTransform!).Children[1];
        var opponentTranslate = (TranslateTransform)((TransformGroup)opponentGhost.RenderTransform!).Children[1];

        playerTranslate.Transitions = new Avalonia.Animation.Transitions
        {
            new Avalonia.Animation.DoubleTransition { Property = TranslateTransform.XProperty, Duration = TimeSpan.FromMilliseconds(flightMs), Easing = flightEase },
            new Avalonia.Animation.DoubleTransition { Property = TranslateTransform.YProperty, Duration = TimeSpan.FromMilliseconds(flightMs), Easing = flightEase }
        };
        opponentTranslate.Transitions = new Avalonia.Animation.Transitions
        {
            new Avalonia.Animation.DoubleTransition { Property = TranslateTransform.XProperty, Duration = TimeSpan.FromMilliseconds(flightMs), Easing = flightEase },
            new Avalonia.Animation.DoubleTransition { Property = TranslateTransform.YProperty, Duration = TimeSpan.FromMilliseconds(flightMs), Easing = flightEase }
        };

        playerTranslate.X = opponentPos.Value.X - playerPos.Value.X;
        playerTranslate.Y = opponentPos.Value.Y - playerPos.Value.Y;

        opponentTranslate.X = playerPos.Value.X - opponentPos.Value.X;
        opponentTranslate.Y = playerPos.Value.Y - opponentPos.Value.Y;

        await Task.Delay(flightMs);

        // Beat 3: Touchdown — scale/shadow ease back down to normal at the
        // destination slot, with a landing "snap".
        SoundService.PlaySnap();
        const int landMs = 400;
        var landEase = new Avalonia.Animation.Easings.CubicEaseInOut();

        var playerScale = (ScaleTransform)((TransformGroup)playerGhost.RenderTransform!).Children[0];
        var opponentScale = (ScaleTransform)((TransformGroup)opponentGhost.RenderTransform!).Children[0];
        var playerEffect = (Avalonia.Media.DropShadowEffect)playerGhost.Effect!;
        var opponentEffect = (Avalonia.Media.DropShadowEffect)opponentGhost.Effect!;

        playerScale.Transitions = new Avalonia.Animation.Transitions
        {
            new Avalonia.Animation.DoubleTransition { Property = ScaleTransform.ScaleXProperty, Duration = TimeSpan.FromMilliseconds(landMs), Easing = landEase },
            new Avalonia.Animation.DoubleTransition { Property = ScaleTransform.ScaleYProperty, Duration = TimeSpan.FromMilliseconds(landMs), Easing = landEase }
        };
        opponentScale.Transitions = new Avalonia.Animation.Transitions
        {
            new Avalonia.Animation.DoubleTransition { Property = ScaleTransform.ScaleXProperty, Duration = TimeSpan.FromMilliseconds(landMs), Easing = landEase },
            new Avalonia.Animation.DoubleTransition { Property = ScaleTransform.ScaleYProperty, Duration = TimeSpan.FromMilliseconds(landMs), Easing = landEase }
        };

        playerEffect.Transitions = new Avalonia.Animation.Transitions
        {
            new Avalonia.Animation.DoubleTransition { Property = Avalonia.Media.DropShadowEffect.BlurRadiusProperty, Duration = TimeSpan.FromMilliseconds(landMs), Easing = landEase },
            new Avalonia.Animation.DoubleTransition { Property = Avalonia.Media.DropShadowEffect.OpacityProperty, Duration = TimeSpan.FromMilliseconds(landMs), Easing = landEase }
        };
        opponentEffect.Transitions = new Avalonia.Animation.Transitions
        {
            new Avalonia.Animation.DoubleTransition { Property = Avalonia.Media.DropShadowEffect.BlurRadiusProperty, Duration = TimeSpan.FromMilliseconds(landMs), Easing = landEase },
            new Avalonia.Animation.DoubleTransition { Property = Avalonia.Media.DropShadowEffect.OpacityProperty, Duration = TimeSpan.FromMilliseconds(landMs), Easing = landEase }
        };

        playerScale.ScaleX = 1.0;
        playerScale.ScaleY = 1.0;
        opponentScale.ScaleX = 1.0;
        opponentScale.ScaleY = 1.0;

        playerEffect.BlurRadius = 0;
        playerEffect.Opacity = 0;
        opponentEffect.BlurRadius = 0;
        opponentEffect.Opacity = 0;

        await Task.Delay(landMs);

        _dragCanvas.Children.Remove(playerGhost);
        _dragCanvas.Children.Remove(opponentGhost);
        playerSlot.Opacity = 1;
        opponentSlot.Opacity = 1;
    }

    private void Vm_PropertyChanged(object? sender, PropertyChangedEventArgs e)
    {
        Dispatcher.UIThread.Post(() => { if (_vm != null) Refresh(_vm); });
    }

    // NotifyStateChanged() fires several PropertyChanged events per call (State,
    // IsPlaying, CanUndo, ActiveHint, PlayerScoreDisplay, OpponentScoreDisplay), each
    // dispatching its own Refresh() call, and this method itself awaits per-cell flip
    // animations — so without this guard, multiple Refresh() passes can run
    // concurrently and race on the same card views. A stale, still-in-flight pass
    // finishing after a newer one has already rendered current state can clobber it
    // (e.g. re-applying a Point Highlight the newer pass had already cleared, leaving
    // it stuck on screen). Coalesce into a single pass at a time, queuing one more
    // to run immediately after if state changed again while a pass was in flight.
    private bool _isRefreshing = false;
    private bool _refreshQueued = false;

    public async void Refresh(HoneycombViewModel vm)
    {
        if (_isRefreshing)
        {
            _refreshQueued = true;
            return;
        }

        _isRefreshing = true;
        try
        {
            await RefreshCore(vm);
        }
        finally
        {
            _isRefreshing = false;
        }

        if (_refreshQueued)
        {
            _refreshQueued = false;
            Refresh(vm);
        }
    }

    private async Task RefreshCore(HoneycombViewModel vm)
    {
        var state = vm.State;

        // Not "Dealer" — Honeycomb's opponent is a named AI difficulty (e.g. "Baby
        // Bee"), not a card-game dealer role like Blackjack's. Refreshed here (every
        // Refresh() pass) rather than only in ApplyLocalization, since the opponent can
        // change (a different difficulty picked in Options) without the language
        // changing — OpponentNameDisplay's own PropertyChanged notification is what
        // drives Vm_PropertyChanged -> Refresh() in that case.
        OpponentHandLabel.Text = vm.OpponentNameDisplay;

        // Refreshed here rather than only in ApplyLocalization, same reasoning as
        // OpponentHandLabel above — the player's rank can change (a new card
        // unlocked) without the language changing. totalCards read live rather than
        // hardcoded so it can't drift if the generated collection's size ever
        // changes. Mirrors the Mac/iOS ports' identical treatment.
        PlayerHandLabel.Text = HoneycombRuleLocalization.LocalizedPlayerRankName(
            HoneycombProfileManager.Shared.UnlockedCardIds.Count,
            HoneycombDatabase.Shared.AllCards.Count,
            _language);

        if (vm.IsPlaying) 
        {
            _overlayDismissed = false;
            _resultSoundPlayed = false;
        }
        else if (state.Phase == HoneycombPhase.PreMatch)
        {
            _isStealingCard = false;
            _bannerActive = false;
            _selectedHandIndex = -1;
        }

        int currentEmptyCells = state.Board.Cells.Count(c => c.IsEmpty);
        if (currentEmptyCells < _lastEmptyCells)
        {
            SoundService.PlaySnap();
        }
        _lastEmptyCells = currentEmptyCells;

        
        OverlayPanel.IsVisible = !vm.IsPlaying && state.Phase == HoneycombPhase.Result && state.ShowPostGamePrompt && !_isStealingCard && !_overlayDismissed;
        UpdateBoardScrim();
        if (!vm.IsPlaying && state.Phase == HoneycombPhase.Result && state.ShowPostGamePrompt)
        {
            OverlayTitle.IsVisible = true;
            OverlayLoseTitle.IsVisible = false;
            // The gold glow is for wins only, like mac.
            OverlayPanel.Classes.Set("banner-glow", state.PlayerScore > state.OpponentScore);
            
            if (state.PlayerScore > state.OpponentScore) {
                // The win overlay reappears after a steal is confirmed (Steal Card is
                // now gone, since HasStolenThisMatch is true) — a repeat "You Win!" would
                // read as stale, so it confirms what just happened instead.
                OverlayTitle.FontSize = state.HasStolenThisMatch ? 28 : 40;
                OverlayTitle.Text = state.HasStolenThisMatch ? Strings.Get(StringKey.CardAddedToBank, _language) : Strings.Get(StringKey.YouWin, _language);
            } else if (state.PlayerScore < state.OpponentScore) {
                OverlayTitle.IsVisible = false;
                OverlayLoseTitle.IsVisible = true;
            } else {
                // Sudden Death is now opt-in, so a tie with it off is a final result
                // (matches mac's "Tie!" wording) rather than the old always-continues
                // "Draw" that used to be unreachable here (SettleMatch used to route
                // every tie into TriggerSuddenDeathAsync before this could show).
                OverlayTitle.FontSize = 40;
                OverlayTitle.Text = Strings.Get(StringKey.TieResult, _language);
            }
            OverlaySubtitle.Text = string.Format(Strings.Get(StringKey.FinalScoreFmt, _language), state.PlayerScore, state.OpponentScore);
            OverlayFlavorText.Text = vm.MatchResultFlavorText ?? "";
            OverlayFlavorText.IsVisible = !string.IsNullOrEmpty(vm.MatchResultFlavorText);
            // Change Deck: hidden in No Stress Mode (random deck there) — the current
            // setting, like mac/WoW and the toolbar's Manage Decks button.
            ChangeDeckButton.IsVisible = !SettingsService.LoadOptions().IsNoStressMode;

            if (!_resultSoundPlayed)
            {
                _resultSoundPlayed = true;
                if (state.PlayerScore > state.OpponentScore)
                {
                    SoundService.PlaySolitaireWin();
                }
            }
            
            // Show Steal Card button if they haven't stolen, and card bank isn't full, and not no-stress, and they won.
            bool won = state.PlayerScore > state.OpponentScore;
            bool canSteal = !state.NoStressModeThisMatch && !state.HasStolenThisMatch && won;
            bool bankFull = HoneycombProfileManager.Shared.UnlockedCardIds.Count >= HoneycombDatabase.Shared.AllCards.Count;
            bool obtainedAllOpponentCards = !bankFull && vm.HasObtainedAllOpponentCards();

            if (canSteal)
            {
                // Check if bank full — mirrors the Swift port's isCardBankFull
                // (unlockedCardIds.count >= allCards.count), not a hardcoded guess.
                
                // Also require at least one card on the board that's actually stealable —
                // otherwise the button led into a steal flow with nothing on the board
                // selectable. IsStealEligible widens this under Steal Protection.
                bool hasStealableCard = false;
                for (int i = 0; i < 9; i++)
                {
                    var cell = state.Board.Cells[i];
                    if (cell.IsEmpty) continue;
                    if (vm.IsStealEligible(cell.Card!))
                    {
                        hasStealableCard = true;
                        break;
                    }
                }

                StealCardButton.IsVisible = !bankFull && hasStealableCard;
                BankFullWarningText.IsVisible = bankFull;
                AllSecretsWarningText.IsVisible = bankFull;
                AlreadyStolenWarningText.IsVisible = false;
                CardsToStealText.IsVisible = false;
                // Distinct from the bank-full case above: every card FROM THIS OPPONENT
                // specifically is already owned, even though the player's overall bank
                // isn't full. hasStealableCard is necessarily false whenever this is
                // true (see HasObtainedAllOpponentCards' comment), so it never competes
                // with the Steal Protection text below.
                ObtainedAllOpponentCardsText.Text = Strings.Get(StringKey.ObtainedAllCardsFmt, _language).Replace("%@", vm.OpponentNameDisplay);
                ObtainedAllOpponentCardsText.IsVisible = obtainedAllOpponentCards;
                // Shown alongside the Steal Card button while protection is active and
                // there's still something to take (not once the bank's already full).
                // StealProtectionActive alone doesn't guarantee hasStealableCard — it
                // only widens eligibility to any not-yet-unlocked board card, but if
                // every card left on this board is already unlocked, there's still
                // nothing to offer, and this text shouldn't claim otherwise.
                StealProtectionText.IsVisible = !bankFull && state.StealProtectionActive && hasStealableCard;
            }
            else
            {
                StealCardButton.IsVisible = false;
                BankFullWarningText.IsVisible = !state.NoStressModeThisMatch && won && bankFull;
                AllSecretsWarningText.IsVisible = !state.NoStressModeThisMatch && won && bankFull;
                StealProtectionText.IsVisible = false;

                ObtainedAllOpponentCardsText.Text = Strings.Get(StringKey.ObtainedAllCardsFmt, _language).Replace("%@", vm.OpponentNameDisplay);
                ObtainedAllOpponentCardsText.IsVisible = !state.NoStressModeThisMatch && won && obtainedAllOpponentCards;

                // Only the "already stolen" scenario gets its own message here — a
                // loss/draw or No Stress Mode has nothing steal-related to explain.
                bool showAlreadyStolen = !state.NoStressModeThisMatch && won && state.HasStolenThisMatch && !bankFull && !obtainedAllOpponentCards;
                AlreadyStolenWarningText.IsVisible = showAlreadyStolen;
                // Says how many of this opponent's cards are still left to steal across
                // future rematches — mirrors the Swift port's opponentCardsRemainingCount.
                int remaining = vm.OpponentCardsRemainingCount();
                CardsToStealText.Text = remaining == 1
                    ? Strings.Get(StringKey.CardToSteal, _language)
                    : Strings.Get(StringKey.CardsToStealFmt, _language).Replace("%d", remaining.ToString());
                CardsToStealText.IsVisible = showAlreadyStolen;
            }
        }
        
        StealInstructionBar.IsVisible = _isStealingCard;
        RulesBannerBar.IsVisible = !_isStealingCard;

        StealConfirmationPanel.IsVisible = vm.PendingSteal != null;

        OverlayPanel.IsVisible = !vm.IsPlaying && state.Phase == HoneycombPhase.Result && state.ShowPostGamePrompt && !_isStealingCard && !_overlayDismissed && !_bannerActive;
        UpdateBoardScrim();

        List<string> ruleNames;
        if (vm.IsPlaying)
        {
            ruleNames = state.ActiveRules.Select(r =>
            {
                var name = HoneycombRuleLocalization.LocalizedRuleName(r, _language);
                if ((r == HoneycombRule.Ascension || r == HoneycombRule.Descension) && state.Board.AscensionDescensionSuits.Count > 0)
                {
                    var suitNames = state.Board.AscensionDescensionSuits.Select(s => HoneycombCardData.LocalizedSuitName(s, _language));
                    return FormatRuleLineSuit(name, string.Join(", ", suitNames));
                }
                return name;
            }).ToList();
            if (ruleNames.Count == 0) ruleNames.Add(Strings.Get(StringKey.RuleLineNormal, _language));
        }
        else if (vm.Options.ForceNormalRules)
        {
            ruleNames = new List<string> { Strings.Get(StringKey.RuleLineNormal, _language) };
        }
        else if (vm.Options.ManualRules != null && vm.Options.ManualRules.Count > 0)
        {
            ruleNames = vm.Options.ManualRules
                .Select(r => HoneycombRuleLocalization.LocalizedRuleName(r, _language))
                .ToList();
        }
        else
        {
            ruleNames = new List<string> { Strings.Get(StringKey.RuleLineRoulette, _language) };
        }
        RulesList.ItemsSource = ruleNames;
        

        bool isOrder = state.ActiveRules.Contains(HoneycombRule.Order);
        bool isChaos = state.ActiveRules.Contains(HoneycombRule.Chaos);

        // Render Player Hand
        var displayPlayerHand = state.Phase == HoneycombPhase.Result ? state.PlayerStartingDeck : state.PlayerHand;
        var placeholderData = new HoneycombCardData { Name = "", Stars = 1, Stats = new[] { 1, 1, 1, 1 }, Suit = "S", Id = -1 };
        
        for (int i = 0; i < 5; i++)
        {
            bool highlight = false;
            if (state.Phase == HoneycombPhase.PreMatch)
            {
                var pCard = new HoneycombCard(placeholderData, 1);
                await _playerHandViews[i].RenderCard(pCard, faceDown: true, hIdx: i, cIdx: -1);
            }
            else if (i < displayPlayerHand.Count)
            {
                await _playerHandViews[i].RenderCard(displayPlayerHand[i], faceDown: false, hIdx: i, cIdx: -1);
                
                if (state.Phase == HoneycombPhase.Playing)
                {
                    if (isOrder && i == 0) highlight = true;
                    else if (isChaos && state.PlayerChaosIndex.HasValue && state.PlayerChaosIndex.Value == i) highlight = true;
                }
                
                if (vm.ActiveHint.HasValue && vm.ActiveHint.Value.handIndex == i) highlight = true;
            }
            else
            {
                await _playerHandViews[i].RenderCard(null);
            }
            
            _playerHandViews[i].StealHighlight = highlight;
        }

        // Render Opponent Hand
        for (int i = 0; i < 5; i++)
        {
            bool highlight = false;
            if (state.Phase == HoneycombPhase.PreMatch)
            {
                var oCard = new HoneycombCard(placeholderData, 2);
                await _opponentHandViews[i].RenderCard(oCard, faceDown: true, hIdx: i, cIdx: -1);
            }
            else if (i < state.OpponentHand.Count)
            {
                bool isPostWinReveal = state.Phase == HoneycombPhase.Result && state.ShowPostGamePrompt && state.PlayerScore > state.OpponentScore;
                bool hidden = !isPostWinReveal 
                              && !state.ActiveRules.Contains(HoneycombRule.AllOpen) 
                              && !state.OpponentRevealedIds.Contains(state.OpponentHand[i].UniqueInstanceId);
                // In a real game, AI cards are hidden unless revealed. The spec says All Open / Three Open reveals symmetrically.
                // For now, render faceDown if hidden.
                await _opponentHandViews[i].RenderCard(state.OpponentHand[i], faceDown: hidden, hIdx: i, cIdx: -1);
                
                if (state.Phase == HoneycombPhase.Playing)
                {
                    if (isOrder && i == 0) highlight = true;
                    else if (isChaos && state.OpponentChaosIndex.HasValue && state.OpponentChaosIndex.Value == i) highlight = true;
                }
            }
            else
            {
                await _opponentHandViews[i].RenderCard(null);
            }
            
            _opponentHandViews[i].StealHighlight = highlight;
        }

        for (int i = 0; i < 9; i++)
        {
            var cell = state.Board.Cells[i];
            if (cell.IsEmpty)
            {
                await _boardCards[i].RenderCard(null);
                
                // Highlight Hint if applicable
                if (vm.ActiveHint.HasValue && vm.ActiveHint.Value.cellIndex == i)
                    _boardCells[i].Background = _brushCellHintHighlight;
                else
                    _boardCells[i].Background = _brushCellDefault;

                _boardCards[i].StealHighlight = false;
                _boardCards[i].SetStatHighlight(null);
            }
            else
            {
                await _boardCards[i].RenderCard(cell.Card, faceDown: cell.Card!.IsFaceDown, hIdx: -1, cIdx: i,
                    isCaptureAttacker: state.CaptureAttackerIds.Contains(cell.Card.UniqueInstanceId));

                // Highlight cards eligible to be double-clicked and stolen
                _boardCells[i].Background = _brushCellDefault;
                _boardCards[i].StealHighlight = _isStealingCard && cell.Card != null && vm.IsStealEligible(cell.Card);

                // Point Highlights: flash the just-placed card's winning stat edge(s)
                // for a beat before the capture visually flips (see ExecutePlacement).
                _boardCards[i].SetStatHighlight(state.PointHighlightCellIndex == i ? state.PointHighlightStatIndices : null);
            }
        }
        
        PlayerTurnIndicator.IsVisible = vm.IsPlaying && state.CurrentTurn == 1;
        OpponentTurnIndicator.IsVisible = vm.IsPlaying && state.CurrentTurn == -1;
        

    }

    // RuleLineSuitFmt has two positional %@ placeholders whose surrounding literal text
    // is reordered per language (English "%@ Suit: %@", Spanish "Palo %@: %@") but whose
    // argument order stays the same (rule name, then suit list) — so each %@ token is
    // replaced in the order it appears in the template, not with a blanket Replace(),
    // which would stomp the second placeholder with the first's value.
    private string FormatRuleLineSuit(string ruleName, string suitList)
    {
        string template = Strings.Get(StringKey.RuleLineSuitFmt, _language);
        int first = template.IndexOf("%@", StringComparison.Ordinal);
        if (first < 0) return $"{ruleName} {suitList}";
        string withFirst = template.Substring(0, first) + ruleName + template.Substring(first + 2);
        int second = withFirst.IndexOf("%@", first, StringComparison.Ordinal);
        if (second < 0) return withFirst;
        return withFirst.Substring(0, second) + suitList + withFirst.Substring(second + 2);
    }

    private int CountPlayerCards(HoneycombState state)
    {
        int total = state.PlayerHand.Count;
        for (int i=0; i<9; i++)
            if (!state.Board.Cells[i].IsEmpty && state.Board.Cells[i].Card!.Owner == 1) total++;
        return total;
    }

    private int CountOpponentCards(HoneycombState state)
    {
        int total = state.OpponentHand.Count;
        for (int i=0; i<9; i++)
            if (!state.Board.Cells[i].IsEmpty && state.Board.Cells[i].Card!.Owner == -1) total++;
        return total;
    }

    private void HandCard_Clicked(object? sender, (int handIndex, int cellIndex) args)
    {
        if (_vm == null) return;
        
        if (_vm.IsPlaying && _vm.State.CurrentTurn == 1)
        {
            if (args.handIndex >= 0 && args.cellIndex == -1)
            {
                if (_playerHandViews.Contains(sender))
                {
                    _selectedHandIndex = args.handIndex;
                    Refresh(_vm);
                }
            }
        }
    }

    private void Cell_PointerPressed(object? sender, PointerPressedEventArgs e)
    {
        if (_vm == null) return;

        if (e.GetCurrentPoint(this).Properties.IsLeftButtonPressed && sender is Border b && b.Tag is int cellIndex)
        {
            if (_vm.IsPlaying && _vm.State.CurrentTurn == 1)
            {
                if (_selectedHandIndex >= 0)
                {
                    _vm.PlayCard(_selectedHandIndex, cellIndex);
                    _selectedHandIndex = -1;
                }
            }
        }
    }

    // Steal mode: double-click an eligible captured opponent card on the board to
    // steal it — a single step straight to the confirmation dialog, since stealing no
    // longer targets a hand slot to replace.
    private void BoardCard_Clicked(object? sender, PointerPressedEventArgs e)
    {
        if (_vm == null) return;
        var point = e.GetCurrentPoint(this);
        if (point.Properties.IsLeftButtonPressed && e.ClickCount == 2 && sender is HoneycombCardView cardView)
        {
            int cellIndex = Array.IndexOf(_boardCards, cardView);
            if (cellIndex >= 0 && _isStealingCard && _vm.State.Phase == HoneycombPhase.Result)
            {
                _vm.RequestSteal(cellIndex);
                Refresh(_vm);
            }
        }
    }

    private void StealCard_Click(object? sender, RoutedEventArgs e)
    {
        _isStealingCard = true;
        if (_vm != null) Refresh(_vm);
    }

    private void CancelSteal_Click(object? sender, RoutedEventArgs e)
    {
        _isStealingCard = false;
        if (_vm != null) Refresh(_vm);
    }

    private void ConfirmStealDialog_Click(object? sender, RoutedEventArgs e)
    {
        if (_vm != null) {
            _vm.ConfirmPendingSteal();
            _isStealingCard = false;
            // Falls straight back to the win overlay (still Result phase, nothing else
            // hides it) rather than the separate Rematch/New Game prompt — its title
            // switches to the steal confirmation below since Steal Card is now gone.
            Refresh(_vm);
        }
    }

    private void CancelStealDialog_Click(object? sender, RoutedEventArgs e)
    {
        _vm?.CancelPendingSteal();
        if (_vm != null) Refresh(_vm);
    }

    private void NewGame_Click(object? sender, RoutedEventArgs e)
    {
        _overlayDismissed = false;
        _isStealingCard = false;
        if (_vm != null) {
            _vm.InitializeGame();
            SoundService.PlayShuffle();
        }
    }

    private void Rematch_Click(object? sender, RoutedEventArgs e)
    {
        _overlayDismissed = false;
        _isStealingCard = false;
        if (_vm != null) {
            _vm.RematchGame();
            SoundService.PlayShuffle();
        }
    }

    // Change Deck: opens MainWindow's Manage Decks overlay (the toolbar button's). This
    // box is left as it is, so it's still here when Done closes Manage Decks
    // (CloseManageDecks_Click refreshes this view, which keeps it showing).
    private void ChangeDeck_Click(object? sender, RoutedEventArgs e)
    {
        if (TopLevel.GetTopLevel(this) is MainWindow mw) mw.OpenManageDecks();
    }

    private void CloseOverlay_Click(object? sender, RoutedEventArgs e)
    {
        _overlayDismissed = true;
        OverlayPanel.IsVisible = false;
        UpdateBoardScrim();
    }

    protected override void OnAttachedToVisualTree(VisualTreeAttachmentEventArgs e)
    {
        base.OnAttachedToVisualTree(e);
        TopLevel.GetTopLevel(this)?.AddHandler(InputElement.KeyDownEvent, OnKeyDown, RoutingStrategies.Tunnel);
        if (DataContext is HoneycombViewModel vm)
        {
            Refresh(vm);
        }
    }

    protected override void OnDetachedFromVisualTree(VisualTreeAttachmentEventArgs e)
    {
        base.OnDetachedFromVisualTree(e);
        TopLevel.GetTopLevel(this)?.RemoveHandler(InputElement.KeyDownEvent, OnKeyDown);
    }

    private void SetupDragAndDrop()
    {
        // Player hand cards: pointer-capture drag to board cells
        foreach (var hv in _playerHandViews)
        {
            hv.PointerPressed  += Drag_PointerPressed;
            hv.PointerMoved    += Drag_PointerMoved;
            hv.PointerReleased += Drag_PointerReleased;
        }

        // Board cards: pointer-capture drag to hand slots (steal mode) + click
        foreach (var bc in _boardCards)
        {
            bc.PointerPressed  += BoardCard_Clicked;
        }
    }

    private void Drag_PointerPressed(object? sender, PointerPressedEventArgs e)
    {
        if (!e.GetCurrentPoint(this).Properties.IsLeftButtonPressed) return;
        if (_vm == null) return;

        if (sender is HoneycombCardView hv && _playerHandViews.Contains(hv))
        {
            int handIdx = Array.IndexOf(_playerHandViews, hv);
            if (handIdx >= 0 && _vm.IsPlaying && _vm.State.CurrentTurn == 1
                && handIdx < _vm.State.PlayerHand.Count)
            {
                _dragStartPoint = e.GetPosition(this);
                _dragHandIndex  = handIdx;
                _isDragging     = false; // becomes true once we exceed threshold in Moved
                e.Pointer.Capture(hv);
            }
        }
    }

    private void Drag_PointerMoved(object? sender, PointerEventArgs e)
    {
        if (_dragStartPoint == null) return;

        var pos = e.GetPosition(this);
        double dx = Math.Abs(pos.X - _dragStartPoint.Value.X);
        double dy = Math.Abs(pos.Y - _dragStartPoint.Value.Y);

        // Activate drag once threshold is exceeded
        if (!_isDragging && (dx > 6 || dy > 6))
        {
            _isDragging = true;
            ShowDragGhost(pos);
        }

        if (_isDragging && _dragGhost != null && _dragCanvas != null && _dragGhostTx != null)
        {
            _dragGhostTx.X = (pos.X - 98) - _dragGhostOrigin.X;
            _dragGhostTx.Y = (pos.Y - 138) - _dragGhostOrigin.Y;
        }

        if (_isDragging) e.Handled = true;
    }

    private void Drag_PointerReleased(object? sender, PointerReleasedEventArgs e)
    {
        e.Pointer.Capture(null);

        bool wasDragging = _isDragging;
        _isDragging     = false;
        _dragStartPoint = null;
        HideDragGhost();

        if (!wasDragging || _vm == null) return;

        var dropPos = e.GetPosition(this);

        if (_dragHandIndex >= 0)
        {
            int dropCell = HitTestBoardCell(dropPos);
            if (dropCell >= 0 && _vm.IsPlaying && _vm.State.CurrentTurn == 1)
            {
                _vm.PlayCard(_dragHandIndex, dropCell);
            }
            _dragHandIndex = -1;
        }
    }

    // Returns the board cell index (0–8) that contains the point, or -1.
    private int HitTestBoardCell(Point p)
    {
        for (int i = 0; i < 9; i++)
        {
            var origin = _boardCells[i].TranslatePoint(new Point(0, 0), this);
            if (!origin.HasValue) continue;
            var r = new Rect(origin.Value, _boardCells[i].Bounds.Size);
            if (r.Contains(p)) return i;
        }
        return -1;
    }

    private void ShowDragGhost(Point pos)
    {
        // Find (or lazily create) the overlay canvas — it lives in the root Grid
        if (_dragCanvas == null)
        {
            _dragCanvas = this.FindControl<Canvas>("HoneycombDragCanvas");
        }
        if (_dragCanvas == null || _vm == null) return;

        HideDragGhost();

        var ghostCard = new HoneycombCardView
        {
            Width = 195,
            Height = 276,
            IsHitTestVisible = false
        };

        // Determine which card we are dragging
        HoneycombCard? cardToRender = null;
        if (_dragHandIndex >= 0 && _dragHandIndex < _vm.State.PlayerHand.Count)
        {
            cardToRender = _vm.State.PlayerHand[_dragHandIndex];
        }

        if (cardToRender != null)
        {
            _ = ghostCard.RenderCard(cardToRender);
        }

        _dragGhostTx = new TranslateTransform();
        _dragGhost = new Border
        {
            Child = ghostCard,
            IsHitTestVisible = false,
            BoxShadow = Avalonia.Media.BoxShadows.Parse("0 8 24 4 #80000000"),
            CornerRadius = new Avalonia.CornerRadius(16),
            RenderTransform = _dragGhostTx
        };

        _dragGhostOrigin = new Point(pos.X - 98, pos.Y - 138);
        Canvas.SetLeft(_dragGhost, _dragGhostOrigin.X);
        Canvas.SetTop (_dragGhost, _dragGhostOrigin.Y);
        _dragCanvas.Children.Add(_dragGhost);
    }

    private void HideDragGhost()
    {
        if (_dragGhost != null && _dragCanvas != null)
        {
            _dragCanvas.Children.Remove(_dragGhost);
            _dragGhost = null;
        }
        _dragGhostTx = null;
    }

    public void DebugShowResultBanner(string kind)
    {
        if (kind == "Same" || kind == "Plus" || kind == "FallenAce" || kind == "Combo" || kind == "SuddenDeath")
        {
            _bannerActive = true;
            if (kind == "FallenAce") RuleToast.Flash($"{HoneycombRuleLocalization.LocalizedRuleName(HoneycombRule.FallenAce, _language)}!");
            else if (kind == "Combo") RuleToast.Flash("HIVE MIND x2!");
            else if (kind == "SuddenDeath") RuleToast.Flash($"{HoneycombRuleLocalization.LocalizedRuleName(HoneycombRule.SuddenDeath, _language)}!");
            else if (kind == "Same") RuleToast.Flash($"{HoneycombRuleLocalization.LocalizedRuleName(HoneycombRule.Same, _language)}!");
            else if (kind == "Plus") RuleToast.Flash($"{HoneycombRuleLocalization.LocalizedRuleName(HoneycombRule.Plus, _language)}!");
            else RuleToast.Flash($"{kind}!");
            return;
        }

        _overlayDismissed = false;
        OverlayPanel.IsVisible = true;
        OverlayPanel.Classes.Set("banner-glow", kind != "Loss" && kind != "Draw");
        UpdateBoardScrim();

        switch (kind)
        {
            case "Win":
                OverlayTitle.IsVisible = true;
                OverlayLoseTitle.IsVisible = false;
                OverlayTitle.FontSize = 40;
                OverlayTitle.Text = Strings.Get(StringKey.YouWin, _language);
                OverlaySubtitle.Text = "Final Score: 10 - 5";
                break;
            case "Loss":
                OverlayTitle.IsVisible = false;
                OverlayLoseTitle.IsVisible = true;
                OverlaySubtitle.Text = "Final Score: 5 - 10";
                break;
            case "Draw":
                OverlayTitle.IsVisible = true;
                OverlayLoseTitle.IsVisible = false;
                OverlayTitle.FontSize = 40;
                OverlayTitle.Text = Strings.Get(StringKey.TieResult, _language);
                OverlaySubtitle.Text = "Final Score: 7 - 7";
                break;
            default:
                OverlayTitle.IsVisible = true;
                OverlayLoseTitle.IsVisible = false;
                OverlayTitle.FontSize = 28;
                OverlayTitle.Text = kind;
                OverlaySubtitle.Text = "Debug preview";
                break;
        }
    }

    // Dev-only banner-catalog preview — wired to the toolbar's local-only "Banners"
    // dropdown's "Banner Catalog" section (see MainWindow.DebugBannerCategory_Click).
    public void DebugFlashToast(string message)
    {
        _bannerActive = true;
        RuleToast.Flash(message, TimeSpan.FromSeconds(2));
    }

    private void OnKeyDown(object? sender, KeyEventArgs e)
    {
        if (DataContext is not HoneycombViewModel vm) return;
        if (TopLevel.GetTopLevel(this)?.FocusManager?.GetFocusedElement() is TextBox) return;
        if (DialogGuard.IsDialogOpen(this)) return;

        switch (e.Key)
        {
            case Key.Escape:
                // Only claim Escape when it actually did something here (cancel steal
                // mode / clear hand selection) — marking it Handled unconditionally would
                // swallow it even when neither applies (e.g. Preferences/Rules open on
                // top of Honeycomb), silently blocking MainWindow's own Escape-closes-
                // overlay handling with nothing to show for it.
                if (_isStealingCard) { CancelSteal_Click(null, new RoutedEventArgs()); e.Handled = true; }
                else if (_selectedHandIndex != -1) { _selectedHandIndex = -1; Refresh(vm); e.Handled = true; }
                break;
            case Key.Up:    MoveCursor(-1, 0); e.Handled = true; break;
            case Key.Down:  MoveCursor(1, 0);  e.Handled = true; break;
            case Key.Left:  MoveCursor(0, -1); e.Handled = true; break;
            case Key.Right: MoveCursor(0, 1);  e.Handled = true; break;
            case Key.Space: case Key.Enter:
                ActivateCursor(); e.Handled = true; break;
        }
    }

    private void MoveCursor(int dy, int dx)
    {
        if (!_isKeyboardCursorActive)
        {
            _isKeyboardCursorActive = true;
            UpdateCursorVisual();
            return;
        }

        // Logic for navigation
        if (_cursorZone == CursorZone.PlayerHand)
        {
            if (dx > 0) { _cursorZone = CursorZone.Board; _cursorIndex = 0; }
            else if (dy != 0)
            {
                // Simple cycle 0-4
                _cursorIndex = (_cursorIndex + dy + 5) % 5;
            }
        }
        else if (_cursorZone == CursorZone.Board)
        {
            int r = _cursorIndex / 3;
            int c = _cursorIndex % 3;
            
            if (dx < 0 && c == 0) { _cursorZone = CursorZone.PlayerHand; _cursorIndex = 2; }
            else if (dx > 0 && c == 2 && _isStealingCard) { _cursorZone = CursorZone.OpponentHand; _cursorIndex = 2; }
            else
            {
                r = Math.Clamp(r + dy, 0, 2);
                c = Math.Clamp(c + dx, 0, 2);
                _cursorIndex = r * 3 + c;
            }
        }
        else if (_cursorZone == CursorZone.OpponentHand)
        {
            if (dx < 0) { _cursorZone = CursorZone.Board; _cursorIndex = 2; }
            else if (dy != 0)
            {
                _cursorIndex = (_cursorIndex + dy + 5) % 5;
            }
        }
        UpdateCursorVisual();
    }

    private void ActivateCursor()
    {
        if (!_isKeyboardCursorActive || _vm == null) return;
        
        if (_cursorZone == CursorZone.PlayerHand)
        {
            if (_cursorIndex < _vm.State.PlayerHand.Count && !_isStealingCard)
            {
                _selectedHandIndex = _cursorIndex;
                Refresh(_vm);
            }
        }
        else if (_cursorZone == CursorZone.Board)
        {
            if (_selectedHandIndex != -1 && !_isStealingCard)
            {
                _vm.PlayCard(_selectedHandIndex, _cursorIndex);
                _selectedHandIndex = -1;
                Refresh(_vm);
            }
            else if (_isStealingCard && _vm.State.Phase == HoneycombPhase.Result)
            {
                var card = _vm.State.Board.Cells[_cursorIndex].Card;
                if (card != null && _vm.IsStealEligible(card))
                {
                    _vm.RequestSteal(_cursorIndex);
                    Refresh(_vm);
                }
            }
        }
    }

    public class RuleExplanationItem
    {
        public string Name { get; set; } = "";
        public string Explanation { get; set; } = "";
    }

    private void RulesBannerBar_PointerEntered(object? sender, PointerEventArgs e)
    {
        if (_vm == null) return;

        bool isPreGame = _vm.State.Phase != HoneycombPhase.Playing;
        bool isRoulette = isPreGame && !_vm.Options.ForceNormalRules && _vm.Options.ManualRules.Count == 0;
        var effectiveRules = isPreGame && !isRoulette
            ? _vm.Options.ManualRules.ToList()
            : _vm.State.ActiveRules;

        var items = new List<RuleExplanationItem>();

        if (isRoulette)
        {
            items.Add(new RuleExplanationItem
            {
                Name = Strings.Get(StringKey.RuleLineRoulette, _language),
                Explanation = Strings.Get(StringKey.RulesRandomizedAtStart, _language)
            });
        }

        var activeSuits = new HashSet<string>(_vm.State.Board.AscensionDescensionSuits);
        foreach (var rule in effectiveRules)
        {
            items.Add(new RuleExplanationItem
            {
                Name = HoneycombRuleLocalization.LocalizedRuleName(rule, _language),
                Explanation = HoneycombRuleLocalization.LocalizedRuleExplanation(rule, activeSuits, _language)
            });
        }
        
        if (items.Count > 0)
        {
            RulesExplanationList.ItemsSource = items;
            RulesExplanationPopup.IsOpen = true;
        }
    }

    private void RulesBannerBar_PointerExited(object? sender, PointerEventArgs e)
    {
        RulesExplanationPopup.IsOpen = false;
    }

    private void UpdateCursorVisual()
    {
        if (!_isKeyboardCursorActive)
        {
            CursorHighlightBorder.IsVisible = false;
            return;
        }

        Control? targetElement = null;
        if (_cursorZone == CursorZone.PlayerHand) targetElement = _playerHandViews[_cursorIndex];
        else if (_cursorZone == CursorZone.Board) targetElement = _boardCells[_cursorIndex];
        else if (_cursorZone == CursorZone.OpponentHand) targetElement = _opponentHandViews[_cursorIndex];

        if (targetElement != null)
        {
            CursorHighlightBorder.IsVisible = true;
            // Get position relative to the drag canvas (which covers the whole view)
            var p = targetElement.TranslatePoint(new Point(0, 0), HoneycombDragCanvas);
            if (p.HasValue)
            {
                CursorHighlightBorder.Width = targetElement.Bounds.Width;
                CursorHighlightBorder.Height = targetElement.Bounds.Height;
                Canvas.SetLeft(CursorHighlightBorder, p.Value.X);
                Canvas.SetTop(CursorHighlightBorder, p.Value.Y);
            }
        }
    }
}
