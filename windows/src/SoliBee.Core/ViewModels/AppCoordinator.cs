using System;
using System.IO;
using CommunityToolkit.Mvvm.ComponentModel;
using CommunityToolkit.Mvvm.Input;
using CommunityToolkit.Mvvm.Messaging;
using SoliBee.Core.Models;
using SoliBee.Core.Services;

namespace SoliBee.Core.ViewModels;

public partial class AppCoordinator : ObservableObject
{
    [ObservableProperty]
    private GameViewModel _gameViewModel;

    [ObservableProperty]
    private FreecellViewModel _freecellViewModel;

    [ObservableProperty]
    private SpiderViewModel _spiderViewModel;

    [ObservableProperty]
    private VideoPokerViewModel _videoPokerViewModel;

    [ObservableProperty]
    private BlackjackViewModel _blackjackViewModel;

    [ObservableProperty]
    private HoneycombViewModel _honeycombViewModel;

    [ObservableProperty]
    private object _activeViewModel;

    // Beekeeper is created the first time it is opened (not here with the card games),
    // then lives for the whole session: its hive keeps working while another game is on
    // screen, and nothing below pauses it on a game switch. Time since its last save is
    // credited as time away when it is created, so opening it late loses nothing.
    private BeekeeperViewModel? _beekeeperViewModel;
    private readonly Func<DateTime>? _beekeeperClock;

    public BeekeeperViewModel BeekeeperViewModel =>
        _beekeeperViewModel ??= new BeekeeperViewModel(isHeadless: TestMode.IsHeadless, clock: _beekeeperClock);

    /// <summary>True once Beekeeper has been opened this session.</summary>
    public bool BeekeeperStarted => _beekeeperViewModel is not null;

    private static readonly string LastModeFile = Path.Combine(AppPaths.DataDirectory, "last_mode.txt");

    /// <param name="beekeeperClock">Lets tests control Beekeeper's clock; the app passes nothing.</param>
    public AppCoordinator(Func<DateTime>? beekeeperClock = null)
    {
        _beekeeperClock = beekeeperClock;
        GameViewModel       = new GameViewModel();
        FreecellViewModel    = new FreecellViewModel();
        SpiderViewModel     = new SpiderViewModel();
        VideoPokerViewModel = new VideoPokerViewModel();
        BlackjackViewModel  = new BlackjackViewModel();
        HoneycombViewModel  = new HoneycombViewModel(isHeadless: false);

        ActiveViewModel = LoadLastMode() switch
        {
            "Freecell"    => (object)FreecellViewModel,
            "Spider"     => (object)SpiderViewModel,
            "VideoPoker" => (object)VideoPokerViewModel,
            "Blackjack"  => (object)BlackjackViewModel,
            "Honeycomb"  => (object)HoneycombViewModel,
            "Beekeeper"  => (object)BeekeeperViewModel,
            _            => (object)GameViewModel
        };

        // Every game armed its idle nudge when it dealt its first game above, but only the
        // game on screen should be counting — otherwise a game not yet opened queues its
        // idle message and shows it the moment you switch to it.
        foreach (var vm in new object[] { GameViewModel, FreecellViewModel, SpiderViewModel, VideoPokerViewModel, BlackjackViewModel, HoneycombViewModel })
            if (!ReferenceEquals(vm, ActiveViewModel)) (vm as IIdleActionChecking)?.CancelIdleActionCheck();

        // OptionsChangedMessage is broadcast from many places (Preferences, MainWindow,
        // and each timer-having ViewModel's own No-Stress-Mode toggle) and every
        // registered listener receives it regardless of which game is actually on
        // screen — including the two ViewModels PauseTimer/ResumeTimerForSwitch above
        // never touch (only the outgoing and incoming game are paused/resumed on a
        // switch). If a third, backgrounded Klondike/Freecell/Spider still has an
        // abandoned, unfinished hand (MovesCount > 0, !HasWon) when No Stress Mode gets
        // switched off elsewhere, that ViewModel's own OptionsChangedMessage handler sets
        // State.IsTimerActive = true for itself — silently resuming its already-running
        // background _gameTimer for a screen nobody is looking at, corrupting
        // ShortestWinSeconds/TotalWinSeconds if the player returns to it later. Re-pause
        // every non-active timer-having ViewModel after any options broadcast to
        // guarantee only the active game can have a running timer, regardless of what
        // each one's own handler decided to do.
        WeakReferenceMessenger.Default.Register<OptionsChangedMessage>(this, (r, m) =>
        {
            if (ActiveViewModel != GameViewModel)      GameViewModel.PauseTimerForSwitch();
            if (ActiveViewModel != FreecellViewModel)   FreecellViewModel.PauseTimerForSwitch();
            if (ActiveViewModel != SpiderViewModel)     SpiderViewModel.PauseTimerForSwitch();
        });
    }

    public bool CanUndo => ActiveViewModel switch
    {
        GameViewModel gvm       => gvm.CanUndo,
        FreecellViewModel bvm    => bvm.CanUndo,
        SpiderViewModel svm     => svm.CanUndo,
        HoneycombViewModel hvm  => hvm.CanUndo,
        VideoPokerViewModel _   => false,
        BlackjackViewModel _    => false,
        _                       => false
    };

    // Switching games counts as player activity for the one-minute idle nudge: cancel the
    // outgoing game's pending one and restart the incoming game's. Mac parity.
    private void RearmIdleCheck(object next)
    {
        (ActiveViewModel as IIdleActionChecking)?.CancelIdleActionCheck();
        (next as IIdleActionChecking)?.ScheduleIdleActionCheck();
    }

    public void SwitchToGame()
    {
        PauseTimer(ActiveViewModel);
        RearmIdleCheck(GameViewModel);
        ActiveViewModel = GameViewModel;
        GameViewModel.ResumeTimerForSwitch();
        SaveLastMode("Klondike");
        OnPropertyChanged(nameof(CanUndo));
    }

    public void SwitchToFreecell()
    {
        PauseTimer(ActiveViewModel);
        RearmIdleCheck(FreecellViewModel);
        ActiveViewModel = FreecellViewModel;
        FreecellViewModel.ResumeTimerForSwitch();
        SaveLastMode("Freecell");
        OnPropertyChanged(nameof(CanUndo));
    }

    public void SwitchToSpider()
    {
        PauseTimer(ActiveViewModel);
        RearmIdleCheck(SpiderViewModel);
        ActiveViewModel = SpiderViewModel;
        SpiderViewModel.ResumeTimerForSwitch();
        SaveLastMode("Spider");
        OnPropertyChanged(nameof(CanUndo));
    }

    public void SwitchToVideoPoker()
    {
        PauseTimer(ActiveViewModel);
        // A finished hand still sitting in Result phase (e.g. left mid-banner on a
        // previous visit) resets the board instead of showing — and replaying the
        // banner for — a round that's already over.
        VideoPokerViewModel.ResetIfRoundOver();
        RearmIdleCheck(VideoPokerViewModel);
        ActiveViewModel = VideoPokerViewModel;
        SaveLastMode("VideoPoker");
        OnPropertyChanged(nameof(CanUndo));
    }

    public void SwitchToBlackjack()
    {
        PauseTimer(ActiveViewModel);
        BlackjackViewModel.ResetIfRoundOver();
        RearmIdleCheck(BlackjackViewModel);
        ActiveViewModel = BlackjackViewModel;
        SaveLastMode("Blackjack");
        OnPropertyChanged(nameof(CanUndo));
    }

    public void SwitchToHoneycomb()
    {
        PauseTimer(ActiveViewModel);
        RearmIdleCheck(HoneycombViewModel);
        ActiveViewModel = HoneycombViewModel;
        SaveLastMode("Honeycomb");
        OnPropertyChanged(nameof(CanUndo));
    }

    public void SwitchToBeekeeper()
    {
        PauseTimer(ActiveViewModel);
        // Beekeeper has no idle nudge, no Undo and no statistics, so there is nothing to
        // re-arm or route here, and its own timer is never paused (the hive keeps working).
        RearmIdleCheck(BeekeeperViewModel);
        ActiveViewModel = BeekeeperViewModel;
        SaveLastMode("Beekeeper");
        OnPropertyChanged(nameof(CanUndo));
    }

    /// <summary>Saves Beekeeper now if it has been opened (called when the window closes).</summary>
    public void SaveBeekeeper() => _beekeeperViewModel?.SaveNow();

    // The background game timer in GameViewModel/FreecellViewModel/SpiderViewModel keeps
    // ticking regardless of which game's View is on screen, so it must be explicitly
    // paused whenever we're about to switch away from whichever game is currently active.
    private static void PauseTimer(object? viewModel)
    {
        switch (viewModel)
        {
            case GameViewModel gvm: gvm.PauseTimerForSwitch(); break;
            case FreecellViewModel bvm: bvm.PauseTimerForSwitch(); break;
            case SpiderViewModel svm: svm.PauseTimerForSwitch(); break;
        }
    }

    [RelayCommand]
    public void Undo()
    {
        if (ActiveViewModel is GameViewModel gvm) gvm.Undo();
        else if (ActiveViewModel is FreecellViewModel bvm) bvm.Undo();
        else if (ActiveViewModel is SpiderViewModel svm) svm.Undo();
        else if (ActiveViewModel is HoneycombViewModel hvm) hvm.Undo();
        OnPropertyChanged(nameof(CanUndo));
    }

    [RelayCommand]
    public void ResetStatistics()
    {
        if (ActiveViewModel is GameViewModel gvm)
            gvm.ResetStats();
        else if (ActiveViewModel is FreecellViewModel bvm)
            bvm.ResetStats();
        else if (ActiveViewModel is SpiderViewModel svm)
            svm.ResetStats();
        else if (ActiveViewModel is BlackjackViewModel bjvm)
            bjvm.ResetStats();
        else if (ActiveViewModel is VideoPokerViewModel vpvm)
            vpvm.ResetStats();
    }

    [RelayCommand]
    public void ApplyTheme(SoliBeeTheme theme)
    {
        var options = SettingsService.LoadOptions();

        // Mirrors PreferencesView.ApplyThemeNow's two fixes for the theme-switch data-loss
        // bugs, so this second entry point into ThemeService.ApplyTheme can't reintroduce
        // them if it's ever wired up to UI: persist the outgoing theme's live face art
        // before switching, and reconstruct from a fresh disk read of `theme` rather than
        // whatever (possibly stale) object reference the caller handed in.
        if (options.ActiveThemeId.HasValue)
            ThemeService.UpdateTheme(options.ActiveThemeId.Value, options);
        theme = ThemeService.LoadThemes().Find(t => t.Id == theme.Id) ?? theme;

        ThemeService.ApplyTheme(theme, options);
        SettingsService.SaveOptions(options);
        WeakReferenceMessenger.Default.Send(new OptionsChangedMessage(options));
    }

    [RelayCommand]
    public void TriggerWinAnimation()
    {
        if (ActiveViewModel is GameViewModel gvm) gvm.State.HasWon = true;
        else if (ActiveViewModel is FreecellViewModel bvm) bvm.State.HasWon = true;
        else if (ActiveViewModel is SpiderViewModel svm) svm.State.HasWon = true;
    }

    private static string LoadLastMode()
    {
        try
        {
            var mode = File.Exists(LastModeFile) ? File.ReadAllText(LastModeFile).Trim() : "Klondike";
            return mode == "Beekeeper" && !Features.BeekeeperEnabled ? "Klondike" : mode;
        }
        catch { return "Klondike"; }
    }

    private static void SaveLastMode(string mode)
    {
        try
        {
            var dir = Path.GetDirectoryName(LastModeFile)!;
            if (!Directory.Exists(dir)) Directory.CreateDirectory(dir);
            SoliBee.Core.Services.AtomicFile.WriteAllText(LastModeFile, mode);
        }
        catch { }
    }
}

// The one-minute idle nudge every game schedules; AppCoordinator re-arms it on a game switch.
public interface IIdleActionChecking
{
    void ScheduleIdleActionCheck();
    void CancelIdleActionCheck();
}
