// GENERATED FILE — do not hand-edit.
// Regenerate via `python3 tools/generate_localization.py` from
// Honeycomb_Localization.xlsx.

// Stable identifier for every localizable string (mac + iOS). Mirrors the
// Windows port's StringKey (windows/src/SoliBee.Core/Localization/StringKey.cs)
// — same keys, generated from the same spreadsheet in one pass.
public enum StringKey: String, CaseIterable {
    /// File menu / toolbar button
    case newGame = "new_game"
    /// File menu / toolbar button
    case restart = "restart"
    /// File menu / toolbar button
    case undo = "undo"
    /// Button, reused across every dialog/sheet
    case cancel = "cancel"
    /// Button, reused across every dialog/sheet
    case ok = "ok"
    /// Button, reused across every dialog/sheet
    case done = "done"
    /// Toolbar button label
    case hint = "hint"
    /// Toolbar button label
    case options = "options"
    /// Options sheet title (default)
    case preferences = "preferences"
    /// Options sheet button
    case viewStats = "view_stats"
    /// Options sheet section header
    case visualThemes = "visual_themes"
    /// Options sheet section subtitle
    case visualThemesSubtitle = "visual_themes_subtitle"
    /// New Language row label, top of Options
    case language = "language"
    /// Language picker option (kept in Latin script for both languages)
    case languageEnglish = "language_english"
    /// Language picker option (kept in Spanish for both languages)
    case languageSpanish = "language_spanish"
    /// Alert title
    case resetStatisticsTitle = "reset_statistics_title"
    /// Alert body
    case resetStatisticsBody = "reset_statistics_body"
    /// Alert button
    case reset = "reset"
    /// Status bar label
    case scoreLabel = "score_label"
    /// Status bar label
    case movesLabel = "moves_label"
    /// Status bar label
    case timeLabel = "time_label"
    /// Save button, reused across many dialogs/editors (Mac Themes/Backgrounds/CardArt editors, iOS import sheets, Windows theme dialogs)
    case save = "save"
    /// Delete button, reused across many alerts/dialogs
    case delete = "delete"
    /// Remove button, reused across many dialogs (iOS FaceCardArt, background/card-back removal)
    case remove = "remove"
    /// Add… menu item / button, reused (Mac background picker, Windows theme editor)
    case add = "add"
    /// Short 'Add' button (iOS import sheets, Windows deck rows)
    case addShort = "add_short"
    /// Edit button, reused (iOS deck rows, Mac deck rows)
    case edit = "edit"
    /// Back-navigation button, reused (Mac Themes header, Windows preferences back button)
    case back = "back"
    /// Close button, reused across stats screens on Mac and Windows
    case close = "close"
    /// Generic alert title for file-import errors, reused across Mac editors
    case errorTitle = "error_title"
    /// Confirmation dialog button (Windows discard-changes dialog)
    case yes = "yes"
    /// Sound toggle label, reused across every game's Options on Mac/iOS/Windows
    case soundEffects = "sound_effects"
    /// Short 'Sound' toggle label (iOS settings sections)
    case soundShort = "sound_short"
    /// Toggle label, reused across every game's Options on Mac/iOS/Windows
    case noStressMode = "no_stress_mode"
    /// Toggle label, reused across every game's Options on Mac/iOS/Windows
    case honeyMode = "honey_mode"
    /// Toggle label, reused across games (capitalization varies slightly at call sites — treat as one string)
    case hideHintButton = "hide_hint_button"
    /// Toggle label, reused across every game's Options on Mac/iOS/Windows
    case manuallyDismissBanners = "manually_dismiss_banners"
    /// Toggle label (Windows short form; Mac/iOS use 'Vegas Scoring Mode' — separate key)
    case vegasScoring = "vegas_scoring"
    /// Toggle label, longer form used on Mac/iOS Klondike Options
    case vegasScoringMode = "vegas_scoring_mode"
    /// Toggle label (Windows Preferences; Mac's menu-bar equivalent is 'stay_on_top')
    case alwaysOnTop = "always_on_top"
    /// Timer toggle label, reused across iOS Klondike/Spider/Beecell settings
    case timed = "timed"
    /// Stepper label, %d = credit amount — reused in Blackjack/Video Poker Options
    case startingCreditsFmt = "starting_credits_fmt"
    /// Uppercase hand-area label, reused across Blackjack/Honeycomb on all 3 platforms
    case dealerLabel = "dealer_label"
    /// Uppercase hand-area label, reused across Blackjack/Honeycomb on all 3 platforms
    case playerLabel = "player_label"
    /// 'VS' divider label between dealer/player, Blackjack
    case vsDivider = "vs_divider"
    /// Win overlay headline — 'You Win!' is the majority spelling across iOS/Windows; Mac's Klondike/Beecell/Blackjack use lowercase 'You win!' (same meaning, minor copy inconsistency worth a follow-up copy pass, not blocking translation)
    case youWin = "you_win"
    /// Stuck-game overlay heading, reused across Mac/iOS games
    case gameOver = "game_over"
    /// Stuck-game overlay body, reused across Mac/iOS games
    case noMovesRemaining = "no_moves_remaining"
    /// Button, reused across Mac/iOS stuck-game overlays and confirm dialogs
    case restartGame = "restart_game"
    /// Autocomplete-available overlay headline, reused across Mac Klondike/Beecell/Spider
    case victoryGuaranteed = "victory_guaranteed"
    /// Button, reused across Mac Klondike/Beecell/Spider
    case autocompleteGame = "autocomplete_game"
    /// Win-overlay tappable label, reused across Mac Klondike/Beecell
    case playAgain = "play_again"
    /// Flash banner text, reused verbatim across Mac/iOS Klondike/Beecell/Spider/Honeycomb
    case noHintsAvailable = "no_hints_available"
    /// confirmationDialog title, reused across Mac Klondike/Beecell
    case newGameConfirmTitle = "new_game_confirm_title"
    /// Win-overlay score fragment, %@ = score string — reused across Mac/iOS Klondike/Beecell/Spider
    case scoreFmt = "score_fmt"
    /// Win-overlay bankroll fragment (Vegas mode), %@ = bankroll string — reused across Mac/iOS Klondike
    case bankrollFmt = "bankroll_fmt"
    /// Stat row label, reused across Mac/iOS/Windows stats screens (colon-suffixed variant used on Mac 'Games Played:')
    case gamesPlayed = "games_played"
    /// Stat row label, reused across Mac/iOS/Windows stats screens (colon-suffixed variant used on Mac 'Games Won:')
    case gamesWon = "games_won"
    /// Stat row label, reused across Mac/iOS stats screens (colon-suffixed variant used on Mac 'High Score:')
    case highScore = "high_score"
    /// Stat row label, Mac 'Win Percentage:'
    case winPercentage = "win_percentage"
    /// Stat row label, reused across Mac/iOS stats screens
    case currentStreak = "current_streak"
    /// Stat row label, reused across Mac/iOS stats screens
    case longestStreak = "longest_streak"
    /// Stat row label, Mac Klondike/Beecell 'Avg Winning Time:'
    case avgWinningTime = "avg_winning_time"
    /// Stat row label, reused across Mac/iOS stats screens
    case fastestWin = "fastest_win"
    /// Button, reused across every stats screen on Mac/Windows
    case resetStats = "reset_stats"
    /// Alert body, generic (non-game-specific) wording — distinct from the seeded 'reset_statistics_body' which says 'for the current game'
    case resetStatisticsBodyGeneric = "reset_statistics_body_generic"
    /// Stat row label, reused Blackjack/Video Poker
    case handsPlayed = "hands_played"
    /// Stat row label, reused Blackjack/Video Poker
    case handsWon = "hands_won"
    /// Stat row label, reused Blackjack/Video Poker/Honeycomb
    case winRate = "win_rate"
    /// Stat row label, reused Blackjack/Video Poker
    case totalWagered = "total_wagered"
    /// Stat row label, reused Blackjack/Video Poker
    case totalPaid = "total_paid"
    /// Stat row label, reused Blackjack/Video Poker
    case biggestPay = "biggest_pay"
    /// Stat row label (Return To Player %), reused Blackjack/Video Poker
    case rtpStat = "rtp_stat"
    /// Stat row label, reused Blackjack/Video Poker
    case rebuysStat = "rebuys_stat"
    /// Stat row label, Video Poker
    case royalFlushes = "royal_flushes"
    /// Interpolated deck-mode label used inside Freecell/Beecell stats title format
    case deckCount1 = "deck_count_1"
    /// Interpolated deck-mode label used inside Freecell/Beecell stats title format
    case deckCount2 = "deck_count_2"
    /// Interpolated suit-count label used inside Spider stats title format
    case suitCount1 = "suit_count_1"
    /// Interpolated suit-count label used inside Spider stats title format
    case suitCount2 = "suit_count_2"
    /// Interpolated suit-count label used inside Spider stats title format
    case suitCount4 = "suit_count_4"
    /// Button/sheet title, reused Mac/Windows Honeycomb
    case manageDecks = "manage_decks"
    /// Button, reused across Mac/iOS/Windows Honeycomb
    case rematch = "rematch"
    /// Button, Honeycomb
    case newMatch = "new_match"
    /// Loss overlay headline, reused verbatim across Mac Blackjack/Video Poker and Windows Video Poker/Honeycomb
    case notTodayPartner = "not_today_partner"
    /// Post-game overlay confirmation after a steal, reused Mac/iOS Honeycomb
    case cardAddedToBank = "card_added_to_bank"
    /// Post-game overlay note, reused Mac/iOS Honeycomb
    case cardBankFullLine1 = "card_bank_full_line1"
    /// Post-game overlay flavor line, reused Mac/iOS Honeycomb
    case cardBankFullLine2 = "card_bank_full_line2"
    /// Post-game overlay note, %@/{0} = opponent name — reused Mac/iOS/Windows Honeycomb
    case obtainedAllCardsFmt = "obtained_all_cards_fmt"
    /// Post-game overlay note, reused Mac/iOS Honeycomb
    case rematchToTakeAnother = "rematch_to_take_another"
    /// Appended below rematch_to_take_another when exactly 1 card remains uncollected from this opponent
    case cardToSteal = "card_to_steal"
    /// Appended below rematch_to_take_another when 2+ cards remain uncollected from this opponent; %d = count
    case cardsToStealFmt = "cards_to_steal_fmt"
    /// Post-game overlay flavor line, reused Mac/iOS/Windows Honeycomb
    case stealProtectionLine = "steal_protection_line"
    /// Post-game action button, shared Mac/Windows/iOS
    case stealCard = "steal_card"
    /// Steal-confirmation alert/panel title, reused Mac/iOS/Windows Honeycomb
    case confirmStealTitle = "confirm_steal_title"
    /// Steal-mode instruction banner, reused Mac/iOS/Windows Honeycomb (line break preserved)
    case stealInstruction = "steal_instruction"
    /// Ban-list guard warning, reused Mac/iOS Honeycomb
    case sillyBeeWarning = "silly_bee_warning"
    /// Destructive button, reused Mac/iOS Honeycomb deck manager
    case startOver = "start_over"
    /// Alert title, reused Mac/iOS Honeycomb deck manager
    case startOverTitle = "start_over_title"
    /// Start-over panel explainer text, reused Mac/iOS Honeycomb deck manager
    case startOverBody = "start_over_body"
    /// Start-over confirmation alert body, reused Mac/iOS Honeycomb deck manager
    case startOverAlertBody = "start_over_alert_body"
    /// Saved-deck row placeholder, %d = slot number — reused Mac/iOS Honeycomb
    case emptySlotFmt = "empty_slot_fmt"
    /// Badge/button on the currently-active saved deck, reused Mac/iOS Honeycomb
    case deckActiveBadge = "deck_active_badge"
    /// Button, reused Mac/iOS Honeycomb
    case deckSetActive = "deck_set_active"
    /// Button, reused Mac/iOS Honeycomb
    case deckCreate = "deck_create"
    /// Filter menu item/chip, reused Mac/iOS Honeycomb deck manager
    case allStarsFilter = "all_stars_filter"
    /// Filter menu item, %d = star rating — reused Mac/iOS Honeycomb deck manager
    case starCountFmt = "star_count_fmt"
    /// Filter menu item/chip, reused Mac/iOS Honeycomb deck manager
    case allSuitsFilter = "all_suits_filter"
    /// Filter/label item, reused Mac/iOS Honeycomb deck manager
    case suitSpades = "suit_spades"
    /// Filter/label item, reused Mac/iOS Honeycomb deck manager
    case suitHearts = "suit_hearts"
    /// Filter/label item, reused Mac/iOS Honeycomb deck manager
    case suitDiamonds = "suit_diamonds"
    /// Filter/label item, reused Mac/iOS Honeycomb deck manager
    case suitClubs = "suit_clubs"
    /// Filter toggle chip label, reused Mac/iOS Honeycomb deck manager
    case favoritesFilter = "favorites_filter"
    /// Clear-filters button, reused Mac/iOS Honeycomb deck manager
    case clearFilters = "clear_filters"
    /// Sheet/nav title, reused Mac/iOS Honeycomb deck manager
    case deckBuilderTitle = "deck_builder_title"
    /// Helper text, reused Mac/iOS Honeycomb deck manager
    case deckRulesHint = "deck_rules_hint"
    /// Deck validation error, reused Mac/iOS Honeycomb deck manager
    case errTooMany5star = "err_too_many_5star"
    /// Deck validation error, reused Mac/iOS Honeycomb deck manager
    case err5star4starCombo = "err_5star_4star_combo"
    /// Deck validation error, reused Mac/iOS Honeycomb deck manager
    case errTooMany4star = "err_too_many_4star"
    /// Deck validation error, reused Mac/iOS Honeycomb deck manager
    case errNameTooLong = "err_name_too_long"
    /// Section header, %d of %d = unlocked/total — reused Mac/iOS Honeycomb deck manager
    case cardBankCountFmt = "card_bank_count_fmt"
    /// Section header, %d = card count out of 5 — reused Mac/iOS Honeycomb deck manager (Mac uses '-' iOS uses '—', treated as one string)
    case yourDeckCountFmt = "your_deck_count_fmt"
    /// Section header, reused Mac/iOS Honeycomb deck manager
    case cardBankTapToAdd = "card_bank_tap_to_add"
    /// Action button, reused Blackjack/Video Poker (Mac/iOS/Windows)
    case dealButton = "deal_button"
    /// Action button, reused Blackjack/Video Poker (Mac/iOS/Windows 'Buy In')
    case rebuyButton = "rebuy_button"
    /// Action button, Windows Blackjack/Video Poker (equivalent to Mac/iOS 'Rebuy')
    case buyInButton = "buy_in_button"
    /// Idle-state nudge text, reused Windows Blackjack/Video Poker
    case hitSpaceToDeal = "hit_space_to_deal"
    /// Action button, reused Video Poker (Mac/iOS/Windows)
    case holdAll = "hold_all"
    /// Action button, reused Video Poker (Mac/iOS/Windows)
    case betMax = "bet_max"
    /// Score badge, %d = player score — Honeycomb touch view
    case scoreYouFmt = "score_you_fmt"
    /// Score badge, Honeycomb touch view — %@/{0} = opponent's difficulty name (e.g. Baby Bee), %d = opponent score
    case scoreDealerFmt = "score_dealer_fmt"
    /// Window nav title, SoliBeeApp.swift
    case appNavigationTitle = "app_navigation_title"
    /// File menu item
    case resetDefaultCardBacks = "reset_default_card_backs"
    /// View menu toggle
    case stayOnTop = "stay_on_top"
    /// Window title / Help menu item
    case helpKlondike = "help_klondike"
    /// Window title / Help menu item
    case helpFreecell = "help_freecell"
    /// Window title / Help menu item
    case helpSpider = "help_spider"
    /// Window title / Help menu item
    case helpVideopoker = "help_videopoker"
    /// Window title / Help menu item
    case helpBlackjack = "help_blackjack"
    /// Window title / Help menu item
    case helpHoneycomb = "help_honeycomb"
    /// Window title / Help menu item
    case helpThemes = "help_themes"
    /// Window title / App menu item / Windows Preferences button
    case aboutHoneycomb = "about_honeycomb"
    /// App name — proper noun, kept as-is in both languages
    case appName = "app_name"
    /// Kerned label under app name
    case cardSuiteLabel = "card_suite_label"
    /// %@ = app version string
    case versionFmt = "version_fmt"
    /// Copyright text
    case copyrightNotice = "copyright_notice"
    /// Personal dedication text
    case dedication = "dedication"
    /// Button
    case checkForUpdates = "check_for_updates"
    /// Status text
    case checkingForUpdates = "checking_for_updates"
    /// Status text
    case upToDate = "up_to_date"
    /// Button
    case checkAgain = "check_again"
    /// Error message
    case updateCheckFailed = "update_check_failed"
    /// Button
    case tryAgain = "try_again"
    /// %@ = version number
    case newerVersionAvailableFmt = "newer_version_available_fmt"
    /// Button
    case viewRelease = "view_release"
    /// Status bar label
    case statusBankroll = "status_bankroll"
    /// Overlay text on stock pile (line break preserved)
    case stockExhausted = "stock_exhausted"
    /// Stuck-game overlay, %@ = bankroll string
    case finalBankrollFmt = "final_bankroll_fmt"
    /// Autocomplete overlay body, Klondike wording
    case autocompleteBodyKlondike = "autocomplete_body_klondike"
    /// Autocomplete overlay body, Beecell/Spider wording (differs slightly from Klondike's — flagged for a copy-consistency pass, not a translation blocker)
    case autocompleteBodyOther = "autocomplete_body_other"
    /// HotkeyLegendView text
    case hotkeyLegendKlondike = "hotkey_legend_klondike"
    /// HotkeyLegendView text, Beecell
    case hotkeyLegendBeecell = "hotkey_legend_beecell"
    /// HotkeyLegendView text, Spider
    case hotkeyLegendSpider = "hotkey_legend_spider"
    /// HotkeyLegendView text, Blackjack
    case hotkeyLegendBlackjack = "hotkey_legend_blackjack"
    /// HotkeyLegendView text, Video Poker
    case hotkeyLegendVideopoker = "hotkey_legend_videopoker"
    /// confirmationDialog title, Klondike
    case restartConfirmTitle = "restart_confirm_title"
    /// confirmationDialog title, Blackjack/Video Poker (shorter wording than the common 'new_game_confirm_title')
    case newGameConfirmTitleShort = "new_game_confirm_title_short"
    /// Win overlay, generic — first %@ already contains 'Score: X' or 'Bankroll: X', second %@ = formatted time
    case winSummaryWithTimeFmt = "win_summary_with_time_fmt"
    /// Picker label
    case drawModeLabel = "draw_mode_label"
    /// Picker option
    case drawOne = "draw_one"
    /// Picker option
    case drawThree = "draw_three"
    /// Sub-screen header when Face Cards panel open
    case faceCardsTitle = "face_cards_title"
    /// Sub-screen header when Card Colors panel open
    case cardColorsTitle = "card_colors_title"
    /// Panel header fallback
    case themesPanelTitle = "themes_panel_title"
    /// Bold heading above face card art grid
    case addCustomCardArtHeading = "add_custom_card_art_heading"
    /// Suffix text next to heading
    case jpgPngAcceptedSuffix = "jpg_png_accepted_suffix"
    /// Tooltip on hero backdrop preview
    case doubleClickAdjustBackgroundTooltip = "double_click_adjust_background_tooltip"
    /// Tooltip on hero card preview
    case clickAdjustCardBackTooltip = "click_adjust_card_back_tooltip"
    /// Label next to felt ColorPicker
    case customFeltColorLabel = "custom_felt_color_label"
    /// Nav row title
    case customizeFaceCardsTitle = "customize_face_cards_title"
    /// Nav row subtitle
    case customizeFaceCardsSubtitle = "customize_face_cards_subtitle"
    /// Nav row title
    case customCardColorsTitle = "custom_card_colors_title"
    /// Nav row subtitle, Mac wording
    case customCardColorsSubtitleMac = "custom_card_colors_subtitle_mac"
    /// Nav row subtitle, Windows wording (differs slightly from Mac — 'text' vs 'suit text')
    case customCardColorsSubtitleWin = "custom_card_colors_subtitle_win"
    /// Note above the 3-card mock preview
    case livePreviewNotice = "live_preview_notice"
    /// Label next to Background picker (Mac); Windows uses plain 'Background' as a section header — merged into one key
    case backgroundLabel = "background_label"
    /// Felt preset picker option
    case feltGreen = "felt_green"
    /// Felt preset picker option
    case feltCrimson = "felt_crimson"
    /// Felt preset picker option
    case feltRoyalBlue = "felt_royal_blue"
    /// Felt preset picker option
    case feltCharcoal = "felt_charcoal"
    /// Felt preset picker option
    case feltDesert = "felt_desert"
    /// Felt preset picker option
    case feltCustomColor = "felt_custom_color"
    /// Picker menu item that opens file picker
    case addCustomBackgroundOption = "add_custom_background_option"
    /// Toggle label, reused Mac/iOS/Windows
    case feltVignetteToggle = "felt_vignette_toggle"
    /// Button to delete active custom background
    case deleteCurrentWallpaper = "delete_current_wallpaper"
    /// Inline error text under editor sheet
    case couldNotSaveBackgroundError = "could_not_save_background_error"
    /// Confirmation alert title, reused Mac/Windows
    case deleteBackgroundTitle = "delete_background_title"
    /// Alert body, reused Mac/Windows
    case deleteBackgroundBody = "delete_background_body"
    /// NSAlert message, reused twice on Mac
    case couldNotLoadSelectedImageFileError = "could_not_load_selected_image_file_error"
    /// NSAlert message for bad file type on background import
    case fileMustBeJpgPngError = "file_must_be_jpg_png_error"
    /// NSAlert title
    case imageTooLargeTitle = "image_too_large_title"
    /// NSAlert message
    case imageTooLargeMessage = "image_too_large_message"
    /// Windows-specific file validation message
    case backgroundInvalidFormatWin = "background_invalid_format_win"
    /// Editor sheet header
    case editCustomBackgroundTitle = "edit_custom_background_title"
    /// Text field label
    case backgroundNameLabel = "background_name_label"
    /// Text field placeholder
    case backgroundNamePlaceholder = "background_name_placeholder"
    /// Slider label, reused across editors
    case horizontalPositionLabel = "horizontal_position_label"
    /// Slider value display, %.0f = pixel offset, reused across editors
    case pxOffsetFmt = "px_offset_fmt"
    /// Slider label, reused across editors
    case verticalPositionLabel = "vertical_position_label"
    /// Slider label, reused across editors
    case scaleFactorLabel = "scale_factor_label"
    /// Slider value display, %.2f = scale multiplier, reused across editors
    case scaleFmt = "scale_fmt"
    /// Validation error, reused across editors
    case nameEmptyOrExistsError = "name_empty_or_exists_error"
    /// Editor sheet header when re-editing existing deck
    case editCardBackTitle = "edit_card_back_title"
    /// Editor sheet header when adding new deck
    case editCustomCardArtTitle = "edit_custom_card_art_title"
    /// Text field label
    case cardBackNameLabel = "card_back_name_label"
    /// Text field placeholder
    case cardBackNamePlaceholder = "card_back_name_placeholder"
    /// Validation error
    case addNameToSaveError = "add_name_to_save_error"
    /// Tooltip on per-deck delete button
    case deleteDeckTooltip = "delete_deck_tooltip"
    /// Alert title, reused Mac/Windows
    case deleteCardBackTitle = "delete_card_back_title"
    /// Alert body, %@ = deck name
    case deleteNamedCardBackConfirmFmt = "delete_named_card_back_confirm_fmt"
    /// Alert body, generic (non-named) variant, reused Mac/Windows
    case deleteCardBackBody = "delete_card_back_body"
    /// Bold heading above deck carousel
    case cardDeckHeading = "card_deck_heading"
    /// Suffix next to Card Deck heading
    case jpgPngGifAcceptedSuffix = "jpg_png_gif_accepted_suffix"
    /// Button that opens file picker for new deck
    case addCustomDeck = "add_custom_deck"
    /// Windows fallback message
    case cardBackLastRemaining = "card_back_last_remaining"
    /// Section heading
    case customCardColorHeading = "custom_card_color_heading"
    /// Windows panel section title (plural form)
    case customCardColorsPanelTitle = "custom_card_colors_panel_title"
    /// Button + confirmation dialog title, reused Mac/Windows
    case resetCardColors = "reset_card_colors"
    /// Confirmation dialog body, reused Mac/Windows
    case resetCardColorsConfirmBody = "reset_card_colors_confirm_body"
    /// Color row label
    case cardBackgroundLabel = "card_background_label"
    /// Color row label
    case cardOutlineLabel = "card_outline_label"
    /// Color row label
    case blackSuitTextLabel = "black_suit_text_label"
    /// Color row label
    case redSuitTextLabel = "red_suit_text_label"
    /// Color row label
    case hintHighlightLabel = "hint_highlight_label"
    /// Color row label (tints the top-bar buttons)
    case topBarButtonsLabel = "top_bar_buttons_label"
    /// Editor sheet header, %@%@ = rank label + suit symbol concatenated with no separator (e.g. 'K♠')
    case editFaceCardArtTitleFmt = "edit_face_card_art_title_fmt"
    /// Short slider label
    case scaleShortLabel = "scale_short_label"
    /// Short slider label
    case horizontalShortLabel = "horizontal_short_label"
    /// Short slider label
    case verticalShortLabel = "vertical_short_label"
    /// Tooltip on per-slot delete button
    case removeArtTooltip = "remove_art_tooltip"
    /// Alert title
    case removeArtTitle = "remove_art_title"
    /// Alert body
    case removeArtConfirmBody = "remove_art_confirm_body"
    /// NSAlert message, bad file type on card-back/face-art import — shared by CustomCardArtSectionView.swift and FaceCardArtSectionView.swift
    case fileMustBeJpgPngGifError = "file_must_be_jpg_png_gif_error"
    /// NSAlert message (shorter than Backgrounds/CardBacks variant)
    case couldNotLoadSelectedImageError = "could_not_load_selected_image_error"
    /// NSAlert message
    case couldNotReadImageDataError = "could_not_read_image_data_error"
    /// Options Picker label
    case toggleGameModeLabel = "toggle_game_mode_label"
    /// Picker option
    case option1deck = "option_1deck"
    /// Picker option
    case option2deck = "option_2deck"
    /// Stats sheet title, %@/{0} = deck mode label — reused Mac/Windows
    case freecellStatisticsFmt = "freecell_statistics_fmt"
    /// StatRowView label, Beecell/Spider (colon variant of the common 'games_played')
    case gamesPlayedColon = "games_played_colon"
    /// StatRowView label, Beecell/Spider
    case gamesWonColon = "games_won_colon"
    /// StatRowView label, Beecell/Spider
    case highScoreColon = "high_score_colon"
    /// StatRowView label, Beecell/Spider
    case winPercentageColon = "win_percentage_colon"
    /// StatRowView label, Beecell/Spider
    case currentStreakColon = "current_streak_colon"
    /// StatRowView label, Beecell/Spider
    case longestStreakColon = "longest_streak_colon"
    /// StatRowView label, Beecell/Spider
    case avgWinningTimeColon = "avg_winning_time_colon"
    /// StatRowView label, Beecell/Spider
    case fastestWinColon = "fastest_win_colon"
    /// Stats screen button, Klondike
    case resetBankrollButton = "reset_bankroll_button"
    /// Credit display label, reused Mac/iOS/Windows Blackjack/Video Poker
    case creditsLabel = "credits_label"
    /// Credit display label, Blackjack only
    case betLabel = "bet_label"
    /// Credit display label, reused Blackjack/Video Poker
    case handsLabel = "hands_label"
    /// Result banner headline
    case resultHeadlineBlackjack = "result_headline_blackjack"
    /// Result banner headline
    case resultHeadlinePush = "result_headline_push"
    /// Result banner subline
    case resultSubPush = "result_sub_push"
    /// Result banner headline
    case resultHeadlineBust = "result_headline_bust"
    /// Result subline, %d = net credits won
    case resultSubNetPositiveFmt = "result_sub_net_positive_fmt"
    /// Result subline, %d = net credits lost
    case resultSubNetNegativeFmt = "result_sub_net_negative_fmt"
    /// Result subline literal
    case resultSubEven = "result_sub_even"
    /// Result banner line, %d/{0} = dealer hand value — reused Mac/Windows
    case resultDealerValueFmt = "result_dealer_value_fmt"
    /// Result banner line, %d = player hand value
    case resultPlayerValueFmt = "result_player_value_fmt"
    /// Win-streak text, %d = streak count — reused Blackjack/Video Poker
    case streakText5plusFmt = "streak_text_5plus_fmt"
    /// Win-streak text, %d = streak count — reused Blackjack/Video Poker
    case streakText3to4Fmt = "streak_text_3to4_fmt"
    /// Win-streak text, %d = streak count — reused Blackjack/Video Poker
    case streakText2Fmt = "streak_text_2_fmt"
    /// Betting action button, Mac wording
    case btnClearBet = "btn_clear_bet"
    /// Betting action button, Windows wording (Title Case vs Mac's uppercase)
    case btnClearBetWin = "btn_clear_bet_win"
    /// Action button, Mac wording — reused Blackjack/Video Poker
    case btnDealSpace = "btn_deal_space"
    /// Action button, Windows wording
    case btnDealSpaceWin = "btn_deal_space_win"
    /// Action button, Mac uppercase wording — reused Blackjack/Video Poker
    case btnRebuyMac = "btn_rebuy_mac"
    /// Playing-phase action button, Mac wording
    case btnHit = "btn_hit"
    /// Playing-phase action button, Windows wording
    case btnHitWin = "btn_hit_win"
    /// Playing-phase action button, Mac wording
    case btnStand = "btn_stand"
    /// Playing-phase action button, Windows wording
    case btnStandWin = "btn_stand_win"
    /// Playing-phase action button, Mac wording
    case btnDouble = "btn_double"
    /// Playing-phase action button, Windows wording
    case btnDoubleWin = "btn_double_win"
    /// Playing-phase action button, Mac wording
    case btnSplit = "btn_split"
    /// Playing-phase action button, Windows wording
    case btnSplitWin = "btn_split_win"
    /// Windows key-hint label (Mac's equivalent is hotkey_legend_blackjack)
    case keyHintRowWin = "key_hint_row_win"
    /// Chip add button, %d = amount
    case chipAmountFmt = "chip_amount_fmt"
    /// Chip value button (Windows)
    case chip1 = "chip_1"
    /// Chip value button (Windows)
    case chip5 = "chip_5"
    /// Chip value button (Windows)
    case chip10 = "chip_10"
    /// Chip value button (Windows)
    case chip25 = "chip_25"
    /// Double-bet chip button (Windows)
    case chip2x = "chip_2x"
    /// Stats sheet title, reused Mac/Windows
    case blackjackStatistics = "blackjack_statistics"
    /// StatRowView label, Blackjack only
    case statHandsLost = "stat_hands_lost"
    /// StatRowView label, Blackjack only
    case statPushes = "stat_pushes"
    /// StatRowView label, Blackjack only
    case statBlackjacks = "stat_blackjacks"
    /// StatRowView label, Mac abbreviated wording
    case statCurStreakShort = "stat_cur_streak_short"
    /// StatRowView label, reused Blackjack/Video Poker
    case statBestStreak = "stat_best_streak"
    /// Alert message, Blackjack-specific wording
    case msgResetStatsBlackjack = "msg_reset_stats_blackjack"
    /// Short toast, reused Mac/Windows/iOS
    case emptyColumnDrawToast = "empty_column_draw_toast"
    /// Options Picker label
    case pickerSuitsLabel = "picker_suits_label"
    /// Picker option
    case optionSuits1 = "option_suits_1"
    /// Picker option
    case optionSuits2 = "option_suits_2"
    /// Picker option
    case optionSuits4 = "option_suits_4"
    /// Stats sheet title, %d %@/{0} = suit count + noun — reused Mac/Windows
    case spiderStatisticsFmt = "spider_statistics_fmt"
    /// Interpolated suit-count noun
    case labelSuitSingular = "label_suit_singular"
    /// Interpolated suit-count noun
    case labelSuitPlural = "label_suit_plural"
    /// Stat row label, Spider
    case statAverageWinTime = "stat_average_win_time"
    /// Time formatter fallback for 0 seconds
    case noTimePlaceholder = "no_time_placeholder"
    /// Credit label, Triple Play mode
    case betHandLabel = "bet_hand_label"
    /// Credit display label, Triple Play
    case totalBetLabel = "total_bet_label"
    /// Pay-table max-coin column header
    case payTableMaxCol = "pay_table_max_col"
    /// Win result headline, %@/{0} = hand name (e.g. 'Flush')
    case resultHandNameFmt = "result_hand_name_fmt"
    /// Win result subline, %d = payout amount
    case resultCreditsWonFmt = "result_credits_won_fmt"
    /// Loss result subline, %d = bet amount
    case resultCreditsLostFmt = "result_credits_lost_fmt"
    /// Loss row suffix text (Windows)
    case minusCreditsSuffix = "minus_credits_suffix"
    /// Bet stepper button
    case btnBetMinus = "btn_bet_minus"
    /// Action button, Mac wording
    case btnBetMaxMac = "btn_bet_max_mac"
    /// Bet stepper button
    case btnBetPlus = "btn_bet_plus"
    /// Holding-phase action button, Mac wording
    case btnHoldAllMac = "btn_hold_all_mac"
    /// Holding-phase action button, Windows wording
    case btnHoldAllWin = "btn_hold_all_win"
    /// Holding-phase action button, Mac wording
    case btnClearHoldsMac = "btn_clear_holds_mac"
    /// Holding-phase action button, Windows wording (uses Q shortcut)
    case btnClearHoldsWin = "btn_clear_holds_win"
    /// Deal button when holding
    case btnDraw = "btn_draw"
    /// Windows decrease-bet button
    case btnDrawWinMinus = "btn_draw_win_minus"
    /// Windows increase-bet button
    case btnDrawWinPlus = "btn_draw_win_plus"
    /// Result banner text during holding phase, iOS
    case tapHoldDrawHint = "tap_hold_draw_hint"
    /// 'HELD' chip over held cards, iOS
    case heldLabel = "held_label"
    /// Result banner text with payout, iOS, %@ = hand name, %d = payout
    case payoutResultFmt = "payout_result_fmt"
    /// Options Picker label
    case pickerVariantLabel = "picker_variant_label"
    /// Options Picker label
    case pickerPlaymodeLabel = "picker_playmode_label"
    /// Options Picker label
    case pickerDefaultBetLabel = "picker_default_bet_label"
    /// Picker option, %d = coin count, %@ pluralizes 'coin'/'coins'
    case optionCoinCountFmt = "option_coin_count_fmt"
    /// ComboBox item, Windows
    case variantJacksOrBetter = "variant_jacks_or_better"
    /// ComboBox item, Windows
    case variantDeucesWild = "variant_deuces_wild"
    /// ComboBox item, Windows
    case variantBonusPoker = "variant_bonus_poker"
    /// Stats sheet title, reused Mac/Windows
    case videoPokerStatistics = "video_poker_statistics"
    /// Toolbar button, reused Mac/Windows
    case toolbarStartMatch = "toolbar_start_match"
    /// Toolbar button, reused Mac/Windows
    case toolbarQuitMatch = "toolbar_quit_match"
    /// Toolbar button (Mac short form; Windows also has full 'Honeycomb Rules' title — separate row)
    case toolbarRules = "toolbar_rules"
    /// Overlay title, Windows
    case honeycombRulesTitle = "honeycomb_rules_title"
    /// StatusItemView label, reused Mac/Windows
    case statusYouLabel = "status_you_label"
    /// Rules banner heading
    case rulesBannerTitle = "rules_banner_title"
    /// Active-rules banner line when no rules active, reused Mac/iOS
    case ruleLineNormal = "rule_line_normal"
    /// Pre-game rules banner line, reused Mac/iOS
    case ruleLineRoulette = "rule_line_roulette"
    /// Rules banner line for Ascension/Descension, %@/{0} = rule name, %@/{1} = comma-joined suit names — reused Mac/iOS
    case ruleLineSuitFmt = "rule_line_suit_fmt"
    /// Hand label above player hand, iOS touch view
    case handLabelYou = "hand_label_you"
    /// Top bar button mid-match, iOS
    case quitButton = "quit_button"
    /// Top bar button pre-match, iOS
    case startButton = "start_button"
    /// Flash banner text, iOS (distinct wording from the common 'no_hints_available')
    case noHintsBanner = "no_hints_banner"
    /// Accessibility label on overlay dismiss button, iOS
    case dismissA11y = "dismiss_a11y"
    /// Settings section header (uppercase), reused across iOS games
    case settingsHeader = "settings_header"
    /// Picker label, reused Mac/iOS
    case opponentPickerLabel = "opponent_picker_label"
    /// Settings toggle, iOS
    case forceNormalRulesToggle = "force_normal_rules_toggle"
    /// Force-normal-mode toggle, Mac (fuller wording than iOS)
    case toggleNormalModeMac = "toggle_normal_mode_mac"
    /// Unified rule-list section heading, reused Mac/iOS/Windows
    case rulesColumnTitle = "rules_column_title"
    /// Helper text, reused Mac/iOS
    case matchRulesHint = "match_rules_hint"
    /// Ban-list item label, reused Mac/iOS
    case normalModeBanItem = "normal_mode_ban_item"
    /// Disabled-settings hint, iOS
    case settingsUnlockNote = "settings_unlock_note"
    /// Navigation/sheet title, reused Mac/iOS
    case statsSheetTitle = "stats_sheet_title"
    /// Stats sheet title, Mac full wording (distinct from iOS's shorter 'Honeycomb Stats')
    case honeycombStatistics = "honeycomb_statistics"
    /// Stat row label, iOS
    case statMatchesPlayed = "stat_matches_played"
    /// Stat row label, reused Mac/iOS
    case statMatchesWon = "stat_matches_won"
    /// Stat row label, reused Mac/iOS
    case statMatchesLost = "stat_matches_lost"
    /// Stat row label, reused Mac/iOS
    case statMatchesDrawn = "stat_matches_drawn"
    /// Stat row label, iOS
    case statCardsCaptured = "stat_cards_captured"
    /// Stat row label, reused Mac/iOS
    case statCardsStolen = "stat_cards_stolen"
    /// Stat row label, reused Mac/iOS
    case statCurrentWinStreak = "stat_current_win_streak"
    /// Stat row label, reused Mac/iOS
    case statLongestWinStreak = "stat_longest_win_streak"
    /// Stat row label, iOS (shorter than Mac's fuller wording)
    case statFlawlessVictoriesIos = "stat_flawless_victories_ios"
    /// Stat row label, Mac full wording
    case statFlawlessVictoriesMac = "stat_flawless_victories_mac"
    /// Stat row label, iOS
    case statSamePlusTriggers = "stat_same_plus_triggers"
    /// Section header, iOS
    case statWinsByDifficultySection = "stat_wins_by_difficulty_section"
    /// Stat row label, iOS (Mac has 'Baby Bee Wins' — separate key)
    case statBabyBee = "stat_baby_bee"
    /// Stat row label, iOS
    case statHoneyBee = "stat_honey_bee"
    /// Stat row label, iOS
    case statQueenBee = "stat_queen_bee"
    /// Stat row label, iOS
    case statKillerBee = "stat_killer_bee"
    /// Stat row label, Mac full wording
    case statBabyBeeWins = "stat_baby_bee_wins"
    /// Stat row label, Mac full wording
    case statHoneyBeeWins = "stat_honey_bee_wins"
    /// Stat row label, Mac full wording
    case statQueenBeeWins = "stat_queen_bee_wins"
    /// Stat row label, Mac full wording
    case statKillerBeeWins = "stat_killer_bee_wins"
    /// Stat row label, Mac
    case statSwarmsToDeath = "stat_swarms_to_death"
    /// Stat row label, Mac
    case statTotalCardsFlipped = "stat_total_cards_flipped"
    /// Stat row label, Mac
    case statQueensFalls = "stat_queens_falls"
    /// Stat row label, Mac
    case statHiveMindsTriggered = "stat_hive_minds_triggered"
    /// Stat row label, Mac
    case statTimesStartedOver = "stat_times_started_over"
    /// Stat row label, Mac
    case statCardsUnlockedLabel = "stat_cards_unlocked_label"
    /// Stat row value, %d/%d (%@) — unlocked, total, percent string
    case statCardsUnlockedValueFmt = "stat_cards_unlocked_value_fmt"
    /// Per-suit progress row, %@/{0} = suit name
    case statSuitUnlockedFmt = "stat_suit_unlocked_fmt"
    /// Per-star progress row, %d/{0} = star rating
    case statStarUnlockedFmt = "stat_star_unlocked_fmt"
    /// Overlay title on a tie, Windows
    case tieResult = "tie_result"
    /// Overlay subtitle, {0}/{1} = player/opponent score
    case finalScoreFmt = "final_score_fmt"
    /// Sheet title, Mac full wording
    case sheetTitleMac = "sheet_title_mac"
    /// Segmented tab, iOS
    case tabSavedDecks = "tab_saved_decks"
    /// Segmented tab, iOS
    case tabCardBank = "tab_card_bank"
    /// Freeform search helper text, Mac
    case statSearchHint = "stat_search_hint"
    /// Section header, Mac (uppercase)
    case savedDecksHeader = "saved_decks_header"
    /// TextField placeholder, Mac wording
    case deckNamePlaceholder = "deck_name_placeholder"
    /// TextField placeholder, iOS wording (lowercase 'max')
    case deckNamePlaceholderIos = "deck_name_placeholder_ios"
    /// Validation helper text, iOS
    case enterDeckNameHint = "enter_deck_name_hint"
    /// Right-click menu item, Mac
    case contextRemoveFromDeck = "context_remove_from_deck"
    /// Button, Mac
    case btnSaveDeck = "btn_save_deck"
    /// Default deck name, %d = slot number, iOS
    case deckSlotDefaultNameFmt = "deck_slot_default_name_fmt"
    /// Stats sheet title, Klondike
    case klondikeStatisticsTitle = "klondike_statistics_title"
    /// Text label, Klondike stats (Vegas mode)
    case vegasBankrollLabel = "vegas_bankroll_label"
    /// Pay table row / result banner, VideoPokerViewModel.swift handName (display-only, stored value stays English)
    case handHighCard = "hand_high_card"
    /// Pay table row / result banner
    case handOnePair = "hand_one_pair"
    /// Pay table row / result banner
    case handTwoPair = "hand_two_pair"
    /// Pay table row / result banner
    case handThreeOfAKind = "hand_three_of_a_kind"
    /// Pay table row / result banner
    case handStraightFlush = "hand_straight_flush"
    /// Pay table row / result banner
    case handFlush = "hand_flush"
    /// Pay table row / result banner
    case handStraight = "hand_straight"
    /// Pay table row / result banner
    case handFourOfAKind = "hand_four_of_a_kind"
    /// Pay table row / result banner
    case handFullHouse = "hand_full_house"
    /// Pay table row / result banner (Deuces Wild)
    case handFiveOfAKind = "hand_five_of_a_kind"
    /// Pay table row (Bonus Poker)
    case handFourAces = "hand_four_aces"
    /// Pay table row (Bonus Poker)
    case handFour2s4s = "hand_four_2s_4s"
    /// Pay table row (Deuces Wild)
    case handFourDeuces = "hand_four_deuces"
    /// Pay table row (Deuces Wild)
    case handNaturalRoyalFlush = "hand_natural_royal_flush"
    /// Pay table row (Deuces Wild)
    case handWildRoyalFlush = "hand_wild_royal_flush"
    /// Result banner when hand doesn't qualify, VideoPokerViewModel.swift evaluateHand()/lastHandName (display-only)
    case handNoWin = "hand_no_win"
    /// HoneycombDifficulty.rawValue (persisted identifier) — NOT currently rendered anywhere as raw text (only .displayName "Killer Bee" is shown); kept for reference/future use, no wiring needed today
    case difficultyUltraHardRawvalue = "difficulty_ultra_hard_rawvalue"
    /// HoneycombRule.bombShelter.rawValue — display-only translation, rawValue itself stays English
    case ruleNameCappedBrood = "rule_name_capped_brood"
    /// HoneycombRule.swap.rawValue — display-only translation, rawValue itself stays English
    case ruleNameNectarExchange = "rule_name_nectar_exchange"
    /// HoneycombRule.threeOpen.rawValue — display-only translation, rawValue itself stays English
    case ruleNameScoutingParty = "rule_name_scouting_party"
    /// HoneycombRule.suddenDeath.rawValue — display-only translation, rawValue itself stays English
    case ruleNameSwarmToTheDeath = "rule_name_swarm_to_the_death"
    /// HoneycombRule.chaos.explanation(), HoneycombBoard.swift — display-only translation, explanation() source stays English
    case ruleExplanationChaos = "rule_explanation_chaos"
    /// HoneycombRule.reverse.explanation(), HoneycombBoard.swift — display-only translation, explanation() source stays English
    case ruleExplanationReverse = "rule_explanation_reverse"
    /// Ban-list Normal Mode row tooltip fallback, HoneycombView.swift:1416
    case normalModeBanListTooltip = "normal_mode_ban_list_tooltip"
    /// GameMode.klondike.displayName — rawValue "Klondike Solitaire" stays untouched (persisted)
    case gamemodeKlondikeDisplay = "gamemode_klondike_display"
    /// GameMode.spider.displayName — rawValue "Spider Solitaire" stays untouched (persisted)
    case gamemodeSpiderDisplay = "gamemode_spider_display"
    /// VideoPokerPlayMode.single.rawValue (Options picker) — display-only translation
    case playmodeSingle = "playmode_single"
    /// VideoPokerPlayMode.triple.rawValue (Options picker, currently hidden/tripleEnabled=false) — display-only translation
    case playmodeTriple = "playmode_triple"
    /// Section label, GameUIStyles.swift:263
    case gameSelectionLabel = "game_selection_label"
    /// Hint-move description, GameViewModel.swift:1057
    case hintRecycleWasteToStock = "hint_recycle_waste_to_stock"
    /// TextField placeholder, ThemesSectionView.swift (new + rename)
    case themeNameFieldPlaceholder = "theme_name_field_placeholder"
    /// Validation error, ThemesSectionView.swift
    case themeNameEmptyError = "theme_name_empty_error"
    /// Validation error, ThemesSectionView.swift, %@ = theme name
    case themeNameExistsErrorFmt = "theme_name_exists_error_fmt"
    /// Alert title, ThemesSectionView.swift
    case renameThemeTitle = "rename_theme_title"
    /// Button, ThemesSectionView.swift
    case saveAsNewTheme = "save_as_new_theme"
    /// Empty-state text, ThemesSectionView.swift
    case noSavedThemesYet = "no_saved_themes_yet"
    /// Alert title, ThemesSectionView.swift
    case deleteThemeTitle = "delete_theme_title"
    /// Button, ThemesSectionView.swift
    case applyThemeButton = "apply_theme_button"
    /// Alert body, ThemesSectionView.swift, %@ = theme name
    case deleteThemeConfirmFmt = "delete_theme_confirm_fmt"
    /// HoneycombHelpView subtitle, HelpGuideView.swift
    case helpHoneycombSubtitle = "help_honeycomb_subtitle"
    /// RuleSection title, Honeycomb only
    case helpCoreGameplayMechanicsTitle = "help_core_gameplay_mechanics_title"
    /// RuleSection title, Video Poker only
    case helpHowToPlayVariantsTitle = "help_how_to_play_variants_title"
    /// RuleSection title, shared across Klondike/Beecell/Spider/VideoPoker/Blackjack
    case helpStrategyProTipsTitle = "help_strategy_pro_tips_title"
    /// RuleSection title, shared across all 7 Help views
    case helpOverviewObjectiveTitle = "help_overview_objective_title"
    /// Section header, shared across all 7 Help views
    case helpControlsShortcutsTitle = "help_controls_shortcuts_title"
    /// ShortcutRow action, Honeycomb only
    case helpShortcutClickDragTap = "help_shortcut_click_drag_tap"
    /// ShortcutRow action, Beecell only
    case helpShortcutNavigateSelect = "help_shortcut_navigate_select"
    /// ShortcutRow action, shared Klondike + Honeycomb
    case helpShortcutSelectPlaceCard = "help_shortcut_select_place_card"
    /// ShortcutRow action, Spider only
    case helpShortcutSelectPlaceSequence = "help_shortcut_select_place_sequence"
    /// ShortcutRow action, Honeycomb only
    case helpShortcutShowBestAiMove = "help_shortcut_show_best_ai_move"
    /// ShortcutRow action, Blackjack only
    case helpShortcutSplitPairs = "help_shortcut_split_pairs"
    /// ShortcutRow shortcut value, Klondike only (standalone; Beecell/Spider use a compound form not covered by this pass)
    case helpShortcutArrowKeys = "help_shortcut_arrow_keys"
    /// ShortcutRow shortcut value, Video Poker only
    case helpShortcutCQ = "help_shortcut_c_q"
    /// ShortcutRow shortcut value, reused Klondike/Spider/VideoPoker
    case helpShortcutSpaceEnter = "help_shortcut_space_enter"
    /// ShortcutRow shortcut value, reused Klondike/Beecell
    case helpShortcutCmdNR = "help_shortcut_cmd_n_r"
    /// ShortcutRow shortcut value, reused Klondike/Beecell/Spider
    case helpShortcutCmdZ = "help_shortcut_cmd_z"
    /// HelpShell title for BeecellHelpView — proper noun, kept as-is
    case helpBeecellTitle = "help_beecell_title"
    /// Overview RuleSection body
    case helpKlondikeObjective = "help_klondike_objective"
    /// Setup & Layout RuleSection body
    case helpKlondikeLayout = "help_klondike_layout"
    /// Rules & How to Play RuleSection body
    case helpKlondikeRules = "help_klondike_rules"
    /// Strategy & Pro Tips RuleSection body
    case helpKlondikeStrategy = "help_klondike_strategy"
    /// No Stress Mode RuleSection body (identical text also used by Beecell/Spider — separate row per file grouping, exact duplicate)
    case helpKlondikeNoStress = "help_klondike_no_stress"
    /// Overview RuleSection body
    case helpBeecellObjective = "help_beecell_objective"
    /// Setup & Layout RuleSection body
    case helpBeecellLayout = "help_beecell_layout"
    /// Rules & How to Play RuleSection body
    case helpBeecellRules = "help_beecell_rules"
    /// Strategy & Pro Tips RuleSection body
    case helpBeecellStrategy = "help_beecell_strategy"
    /// Overview RuleSection body
    case helpSpiderObjective = "help_spider_objective"
    /// Setup & Layout RuleSection body
    case helpSpiderLayout = "help_spider_layout"
    /// Rules & How to Play RuleSection body
    case helpSpiderRules = "help_spider_rules"
    /// Strategy & Pro Tips RuleSection body
    case helpSpiderStrategy = "help_spider_strategy"
    /// Overview RuleSection body
    case helpVideopokerObjective = "help_videopoker_objective"
    /// How to Play & Variants RuleSection body
    case helpVideopokerHowToPlay = "help_videopoker_how_to_play"
    /// Strategy & Pro Tips RuleSection body
    case helpVideopokerStrategy = "help_videopoker_strategy"
    /// No Stress Mode RuleSection body
    case helpVideopokerNoStress = "help_videopoker_no_stress"
    /// Overview RuleSection body
    case helpBlackjackObjective = "help_blackjack_objective"
    /// Rules & Options RuleSection body
    case helpBlackjackRules = "help_blackjack_rules"
    /// Strategy & Pro Tips RuleSection body
    case helpBlackjackStrategy = "help_blackjack_strategy"
    /// No Stress Mode RuleSection body
    case helpBlackjackNoStress = "help_blackjack_no_stress"
    /// Overview RuleSection body
    case helpHoneycombObjective = "help_honeycomb_objective"
    /// Core Gameplay & Mechanics RuleSection body
    case helpHoneycombMechanics = "help_honeycomb_mechanics"
    /// Card Bank & Stealing RuleSection body
    case helpHoneycombCardBank = "help_honeycomb_card_bank"
    /// No Stress Mode RuleSection body
    case helpHoneycombNoStress = "help_honeycomb_no_stress"
    /// Themes & Customization RuleSection body, ThemesHelpView
    case helpCustomizationThemes = "help_customization_themes"
    /// Options RuleSection body, ThemesHelpView
    case helpCustomizationOptions = "help_customization_options"
    /// HelpShell title, KlondikeHelpView
    case helpKlondikeTitle = "help_klondike_title"
    /// HelpShell subtitle, KlondikeHelpView
    case helpKlondikeSubtitle = "help_klondike_subtitle"
    /// HelpShell subtitle, BeecellHelpView
    case helpBeecellSubtitle = "help_beecell_subtitle"
    /// HelpShell title, SpiderHelpView
    case helpSpiderTitle = "help_spider_title"
    /// HelpShell subtitle, SpiderHelpView
    case helpSpiderSubtitle = "help_spider_subtitle"
    /// HelpShell title, VideoPokerHelpView (identical text to gamemode_videopoker_display — kept as separate key since one is Help chrome, one is a game-mode label)
    case helpVideopokerTitle = "help_videopoker_title"
    /// HelpShell subtitle, VideoPokerHelpView
    case helpVideopokerSubtitle = "help_videopoker_subtitle"
    /// HelpShell title, BlackjackHelpView
    case helpBlackjackTitle = "help_blackjack_title"
    /// HelpShell subtitle, BlackjackHelpView
    case helpBlackjackSubtitle = "help_blackjack_subtitle"
    /// HelpShell title, ThemesHelpView
    case helpThemesTitle = "help_themes_title"
    /// HelpShell subtitle, ThemesHelpView
    case helpThemesSubtitle = "help_themes_subtitle"
    /// RuleSection title, shared Klondike/Beecell/Spider
    case helpSetupLayoutTitle = "help_setup_layout_title"
    /// RuleSection title, shared Klondike/Beecell/Spider
    case helpRulesHowToPlayTitle = "help_rules_how_to_play_title"
    /// RuleSection title, Blackjack
    case helpRulesOptionsTitle = "help_rules_options_title"
    /// RuleSection title, Honeycomb
    case helpMatchModifiersTitle = "help_match_modifiers_title"
    /// RuleSection title, Honeycomb
    case helpCardBankStealingTitle = "help_card_bank_stealing_title"
    /// RuleSection title, ThemesHelpView
    case helpThemesCustomizationTitle = "help_themes_customization_title"
    /// RuleSection title, ThemesHelpView
    case helpOptionsTitle = "help_options_title"
    /// ShortcutRow action, Klondike
    case helpShortcutNavigateBoardCursor = "help_shortcut_navigate_board_cursor"
    /// ShortcutRow action, Klondike
    case helpShortcutClearSelection = "help_shortcut_clear_selection"
    /// ShortcutRow action, Klondike
    case helpShortcutDrawCards = "help_shortcut_draw_cards"
    /// ShortcutRow action, shared Klondike/Beecell
    case helpShortcutAutoMoveFoundation = "help_shortcut_auto_move_foundation"
    /// ShortcutRow action, shared Klondike/Beecell
    case helpShortcutNewGameRestartDeal = "help_shortcut_new_game_restart_deal"
    /// ShortcutRow action, shared Klondike/Beecell/Spider
    case helpShortcutUndoMove = "help_shortcut_undo_move"
    /// ShortcutRow shortcut label — actually this row's English is the ACTION text, not the ⌥⌘ shortcut value; Klondike only
    case helpShortcutToggleDraw = "help_shortcut_toggle_draw"
    /// ShortcutRow action, Klondike
    case helpShortcutCycleHints = "help_shortcut_cycle_hints"
    /// ShortcutRow shortcut value, shared Klondike/Beecell/Honeycomb
    case helpShortcutHintButton = "help_shortcut_hint_button"
    /// ShortcutRow action, Beecell
    case helpShortcutAutoParkFreeCell = "help_shortcut_auto_park_free_cell"
    /// ShortcutRow shortcut value, Beecell (compound form)
    case helpShortcutArrowSpaceEnter = "help_shortcut_arrow_space_enter"
    /// ShortcutRow action, Spider
    case helpShortcutDeal10Cards = "help_shortcut_deal_10_cards"
    /// ShortcutRow action, Spider
    case helpShortcut1suit2suitMode = "help_shortcut_1suit_2suit_mode"
    /// ShortcutRow action, shared Spider/(short form)
    case helpShortcutAutocomplete = "help_shortcut_autocomplete"
    /// ShortcutRow action, Video Poker
    case helpShortcutDealDraw = "help_shortcut_deal_draw"
    /// ShortcutRow action, Video Poker
    case helpShortcutHoldCard12345 = "help_shortcut_hold_card_12345"
    /// ShortcutRow shortcut value, Video Poker
    case helpShortcut12345 = "help_shortcut_12345"
    /// ShortcutRow action, Video Poker
    case helpShortcutHoldAllCards = "help_shortcut_hold_all_cards"
    /// ShortcutRow action, shared VideoPoker/Blackjack
    case helpShortcutBetMaxDeal = "help_shortcut_bet_max_deal"
    /// ShortcutRow action, Blackjack
    case helpShortcutDealBuyIn = "help_shortcut_deal_buy_in"
    /// ShortcutRow action, Blackjack
    case helpShortcutHit = "help_shortcut_hit"
    /// ShortcutRow action, Blackjack
    case helpShortcutStand = "help_shortcut_stand"
    /// ShortcutRow action, Blackjack
    case helpShortcutDoubleDown = "help_shortcut_double_down"
    /// HoneycombRule.ascension.rawValue — display-only translation, rawValue itself stays English
    case ruleNamePollination = "rule_name_pollination"
    /// HoneycombRule.descension.rawValue — display-only translation, rawValue itself stays English
    case ruleNameSmokedOut = "rule_name_smoked_out"
    /// HoneycombRule.same.rawValue — display-only translation, rawValue itself stays English
    case ruleNameSymmetry = "rule_name_symmetry"
    /// HoneycombRule.plus.rawValue — display-only translation, rawValue itself stays English
    case ruleNameMathBee = "rule_name_math_bee"
    /// HoneycombRule.fallenAce.rawValue — display-only translation, rawValue itself stays English
    case ruleNameQueensFall = "rule_name_queens_fall"
    /// HoneycombRule.reverse.rawValue — display-only translation, rawValue itself stays English
    case ruleNameInversion = "rule_name_inversion"
    /// HoneycombRule.allOpen.rawValue — display-only translation, rawValue itself stays English
    case ruleNameClearSkies = "rule_name_clear_skies"
    /// HoneycombRule.order.rawValue — display-only translation, rawValue itself stays English
    case ruleNameHierarchy = "rule_name_hierarchy"
    /// HoneycombRule.chaos.rawValue — display-only translation, rawValue itself stays English
    case ruleNameFrenzy = "rule_name_frenzy"
    /// HoneycombRule.same.explanation() — display-only translation, explanation() source stays English
    case ruleExplanationSame = "rule_explanation_same"
    /// HoneycombRule.plus.explanation() — display-only translation, explanation() source stays English
    case ruleExplanationPlus = "rule_explanation_plus"
    /// HoneycombRule.fallenAce.explanation() — display-only translation, explanation() source stays English
    case ruleExplanationFallenAce = "rule_explanation_fallen_ace"
    /// HoneycombRule.ascension.explanation() generic (no suits yet selected) variant — display-only translation, explanation() source stays English
    case ruleExplanationAscensionGeneric = "rule_explanation_ascension_generic"
    /// HoneycombRule.descension.explanation() generic (no suits yet selected) variant — display-only translation, explanation() source stays English
    case ruleExplanationDescensionGeneric = "rule_explanation_descension_generic"
    /// HoneycombRule.order.explanation() — display-only translation, explanation() source stays English
    case ruleExplanationOrder = "rule_explanation_order"
    /// HoneycombRule.allOpen.explanation() — display-only translation, explanation() source stays English
    case ruleExplanationAllOpen = "rule_explanation_all_open"
    /// HoneycombRule.threeOpen.explanation() — display-only translation, explanation() source stays English
    case ruleExplanationThreeOpen = "rule_explanation_three_open"
    /// HoneycombRule.bombShelter.explanation() — display-only translation, explanation() source stays English
    case ruleExplanationBombShelter = "rule_explanation_bomb_shelter"
    /// HoneycombRule.suddenDeath.explanation() — display-only translation, explanation() source stays English
    case ruleExplanationSuddenDeath = "rule_explanation_sudden_death"
    /// HoneycombRule.swap.explanation() — display-only translation, explanation() source stays English
    case ruleExplanationSwap = "rule_explanation_swap"
    /// HoneycombDifficulty.easy.rawValue (persisted identifier) — NOT currently rendered anywhere as raw text (only .displayName "Baby Bee" is shown); kept for reference/future use, no wiring needed today
    case difficultyEasyRawvalue = "difficulty_easy_rawvalue"
    /// HoneycombDifficulty.medium.rawValue (persisted identifier) — NOT currently rendered anywhere as raw text (only .displayName "Honey Bee" is shown); kept for reference/future use, no wiring needed today
    case difficultyMediumRawvalue = "difficulty_medium_rawvalue"
    /// HoneycombDifficulty.hard.rawValue (persisted identifier) — NOT currently rendered anywhere as raw text (only .displayName "Queen Bee" is shown); kept for reference/future use, no wiring needed today
    case difficultyHardRawvalue = "difficulty_hard_rawvalue"
    /// GameMode.beecell.displayName — rawValue "Freecell" stays untouched (persisted); translator kept proper noun as-is
    case gamemodeBeecellDisplay = "gamemode_beecell_display"
    /// RuleExplanationPopover.swift label prefix, %@ = Roulette translation not needed, plain concat
    case rouletteColonPrefix = "roulette_colon_prefix"
    /// RuleExplanationPopover.swift roulette body text
    case rulesRandomizedAtStart = "rules_randomized_at_start"
    /// RuleExplanationPopover.swift rule-name label, %@ = translated rule name
    case ruleNameColonFmt = "rule_name_colon_fmt"
    /// Helper text, HoneycombRulesView.axaml (Windows) — near-identical to matchRulesHint, kept separate since wording differs (match's vs match)
    case matchRulesHintWin = "match_rules_hint_win"
    /// Label, HoneycombRulesView.axaml (Windows) — colon variant of opponentPickerLabel
    case opponentLabelColon = "opponent_label_colon"
    /// Button, PreferencesView.axaml (Windows) — different wording from Mac's "Save as New Theme"
    case saveNewThemeEllipsisWin = "save_new_theme_ellipsis_win"
    /// Match-intro banner first line, HoneycombViewModel.swift/.cs
    case firstMovePlayer = "first_move_player"
    /// Match-intro banner first line, %@/{0} = opponent difficulty display name
    case firstMoveOpponentFmt = "first_move_opponent_fmt"
    /// RuleSection title, shared across all 7 Help views
    case helpNoStressModeTitle = "help_no_stress_mode_title"
    /// Index header, HelpWindow.axaml (Windows)
    case helpGuideContentsHeader = "help_guide_contents_header"
    /// Title bar text, HelpWindow.axaml (Windows) — distinct from per-game Help titles
    case helpGuideWindowTitle = "help_guide_window_title"
    /// Index button label, HelpWindow.axaml (Windows) — shorter than helpThemesTitle
    case helpThemesSettingsIndexLabel = "help_themes_settings_index_label"
    /// ShortcutRow action, Video Poker (Windows uses this phrasing; Mac shortens to Clear/C-Q)
    case helpShortcutClearAllHolds = "help_shortcut_clear_all_holds"
    /// Settings section header (uppercase), VideoPokerTouchView.swift
    case settingsHeaderVideopoker = "settings_header_videopoker"
    /// Pay table row / result banner, standard (non-Deuces-Wild) tables — VideoPokerViewModel.swift/.cs handName (display-only, stored value stays English)
    case handRoyalFlush = "hand_royal_flush"
    /// Pay table row / result banner, standard (non-Deuces-Wild, non-Bonus) tables base qualifying win — VideoPokerViewModel.swift/.cs handName
    case handJacksOrBetter = "hand_jacks_or_better"
    /// Random banner phrase when the player triggers a Hive Swarm reveal
    case swarmRevealPlayerHiveSwarm = "swarm_reveal_player_hive_swarm"
    /// Random banner phrase when the player triggers a Hive Swarm reveal
    case swarmRevealPlayerUnleashed = "swarm_reveal_player_unleashed"
    /// Random banner phrase when the player triggers a Hive Swarm reveal
    case swarmRevealPlayerAwakens = "swarm_reveal_player_awakens"
    /// Random banner phrase when the player triggers a Hive Swarm reveal
    case swarmRevealPlayerBuzzing = "swarm_reveal_player_buzzing"
    /// Random banner phrase when the opponent triggers a Hive Swarm reveal; %@ is the opponent/difficulty name
    case swarmRevealOpponentHiveSwarmFmt = "swarm_reveal_opponent_hive_swarm_fmt"
    /// Random banner phrase when the opponent triggers a Hive Swarm reveal; %@ is the opponent/difficulty name
    case swarmRevealOpponentUnleashedFmt = "swarm_reveal_opponent_unleashed_fmt"
    /// Random banner phrase when the opponent triggers a Hive Swarm reveal; %@ is the opponent/difficulty name
    case swarmRevealOpponentAwakensFmt = "swarm_reveal_opponent_awakens_fmt"
    /// Random banner phrase when the opponent triggers a Hive Swarm reveal; %@ is the opponent/difficulty name
    case swarmRevealOpponentBuzzingFmt = "swarm_reveal_opponent_buzzing_fmt"
    /// Chain-reaction capture combo banner; %d is the flip count (2+)
    case bannerHiveMindFmt = "banner_hive_mind_fmt"
    /// Windows Options page: Game Mode section header above the draw-mode/suit-count/deck-count picker
    case gameModeSectionHeader = "game_mode_section_header"
    /// Windows Options page: Themes sub-panel sidebar header
    case savedThemesHeader = "saved_themes_header"
    /// Windows Options page: hero preview tooltip (combined card+background, unlike Mac which has separate tooltips)
    case doubleClickCardOrBackgroundTooltip = "double_click_card_or_background_tooltip"
    /// Windows Options page: Delete Background confirmation dialog body
    case deleteBackgroundConfirmBody = "delete_background_confirm_body"
    /// Windows Options page: Save New Theme dialog title (distinct from the button which has an ellipsis)
    case saveNewThemeTitle = "save_new_theme_title"
    /// Windows Options page: Save New Theme dialog prompt text
    case enterThemeNamePrompt = "enter_theme_name_prompt"
    /// Windows Options page: Face Cards sub-panel instructional hint
    case tapTileUploadArtHint = "tap_tile_upload_art_hint"
    /// Plain suit name (no symbol prefix) — Ascension/Descension rule-bar suit list, e.g. "Ascension: Spades, Hearts"
    case suitNameSpadesPlain = "suit_name_spades_plain"
    /// Plain suit name (no symbol prefix) — Ascension/Descension rule-bar suit list
    case suitNameHeartsPlain = "suit_name_hearts_plain"
    /// Plain suit name (no symbol prefix) — Ascension/Descension rule-bar suit list
    case suitNameDiamondsPlain = "suit_name_diamonds_plain"
    /// Plain suit name (no symbol prefix) — Ascension/Descension rule-bar suit list
    case suitNameClubsPlain = "suit_name_clubs_plain"
    /// Windows About window: update download in progress
    case aboutDownloadingUpdate = "about_downloading_update"
    /// Windows About window: update download progress with percentage
    case aboutDownloadingUpdatePctFmt = "about_downloading_update_pct_fmt"
    /// Windows About window: update download failure message
    case aboutUpdateDownloadFailed = "about_update_download_failed"
    /// Windows About window: button to install a downloaded update and restart
    case installAndRestart = "install_and_restart"
    /// Windows Background editor window title when adding a new background
    case addBackgroundTitle = "add_background_title"
    /// Windows Background editor window title when editing an existing background
    case editBackgroundTitle = "edit_background_title"
    /// Windows Card Back editor: note shown instead of position sliders for fill-type card backs
    case cardBackFillNote = "card_back_fill_note"
    /// Windows Video Poker Deal/Draw toggle button, Deal state (D hotkey)
    case btnDealDHotkey = "btn_deal_d_hotkey"
    /// Windows Video Poker Deal/Draw toggle button, Draw state (D hotkey)
    case btnDrawDHotkey = "btn_draw_d_hotkey"
    /// Windows Deck Builder: right-click context menu item on a deck card
    case removeFromDeckContextMenu = "remove_from_deck_context_menu"
    /// Windows Manage Decks: star-count filter dropdown item, e.g. "1 Star"/"3 Stars"
    case starCountFilterFmt = "star_count_filter_fmt"
    /// Windows Manage Decks: empty state when the current filter selection matches no cards
    case noCardsMatchFilter = "no_cards_match_filter"
    /// Match-result overlay title on a loss (Honeycomb)
    case youLose = "you_lose"
    /// Match-result overlay title when a tied match enters Sudden Death; %@ is the localized Sudden Death rule name
    case drawSuddenDeathFmt = "draw_sudden_death_fmt"
    /// Result summary label, single-hand loss (iOS visible text)
    case resultDealerWins = "result_dealer_wins"
    /// Result summary label, multi-hand (split) win — %d is the hand number
    case resultHandWinFmt = "result_hand_win_fmt"
    /// Result summary label, multi-hand (split) loss — %d is the hand number
    case resultHandLossFmt = "result_hand_loss_fmt"
    /// Result summary label, multi-hand (split) push — %d is the hand number
    case resultHandPushFmt = "result_hand_push_fmt"
    /// Result summary label, multi-hand (split) bust — %d is the hand number
    case resultHandBustFmt = "result_hand_bust_fmt"
    /// Confirmation dialog when starting a new match mid-match
    case newMatchConfirmTitle = "new_match_confirm_title"
    /// Confirmation dialog when requesting a rematch mid-match
    case rematchConfirmTitle = "rematch_confirm_title"
    /// iOS slide-down menu segmented tab
    case menuTabGameSelection = "menu_tab_game_selection"
    /// iOS slide-down menu header title
    case menuHeaderTitle = "menu_header_title"
    /// iOS slide-down menu close-button accessibility label
    case closeMenuA11y = "close_menu_a11y"
    /// iOS slide-down menu Game Selection tab section header
    case menuSectionGame = "menu_section_game"
    /// iOS slide-down menu Themes tab felt-color section header
    case menuSectionTheme = "menu_section_theme"
    /// iOS slide-down menu Themes tab card-back section header
    case menuSectionCardBack = "menu_section_card_back"
    /// iOS slide-down menu Themes tab background section header
    case menuSectionBackground = "menu_section_background"
    /// iOS slide-down menu: clears the custom background back to felt color
    case backgroundNoneOption = "background_none_option"
    /// iOS slide-down menu: confirm removing a custom card back
    case removeCardBackAlertTitle = "remove_card_back_alert_title"
    /// iOS slide-down menu: confirm removing a custom background
    case removeBackgroundAlertTitle = "remove_background_alert_title"
    /// iOS slide-down menu: confirm removing custom face card art
    case removeFaceArtAlertTitle = "remove_face_art_alert_title"
    /// iOS slide-down menu: alert body, reused for both card-back and background removal
    case removeImportedImageBody = "remove_imported_image_body"
    /// iOS slide-down menu: Statistics destination row
    case statisticsNavRow = "statistics_nav_row"
    /// iOS slide-down menu: Help destination row
    case howToPlayNavRow = "how_to_play_nav_row"
    /// iOS slide-down menu: Face Card Art destination row
    case faceCardArtNavRow = "face_card_art_nav_row"
    /// iOS touch game views: New (deal) toolbar Label, Klondike/Spider/Beecell
    case touchNewDealLabel = "touch_new_deal_label"
    /// iOS touch game views: Undo Last Move toolbar Label, Klondike/Spider/Beecell
    case touchUndoLastMoveLabel = "touch_undo_last_move_label"
    /// iOS Spider touch view: stock pile accessibility label
    case touchDealA11y = "touch_deal_a11y"
    /// iOS Spider touch view: completed-runs tray accessibility label
    case touchCompletedRunsA11y = "touch_completed_runs_a11y"
    /// iOS Beecell touch view: deck-count Picker label
    case touchDecksPickerLabel = "touch_decks_picker_label"
    /// iOS Beecell touch view: deck-count Picker option
    case touchSingleDeckOption = "touch_single_deck_option"
    /// iOS Beecell touch view: deck-count Picker option
    case touchDoubleDeckOption = "touch_double_deck_option"
    /// iOS Spider touch view: suit-count Picker label (mislabeled "Difficulty" in source, corrected to match Mac's "Suits:")
    case touchSuitsPickerLabel = "touch_suits_picker_label"
    /// iOS Video Poker touch view: Max bet button
    case touchBetMaxButton = "touch_bet_max_button"
    /// iOS Blackjack touch view: settings-locked notice during a round
    case touchSettingsUnlockBetweenHands = "touch_settings_unlock_between_hands"
    /// iOS Video Poker touch view: settings-locked notice during a hand
    case touchSettingsUnlockHandEnds = "touch_settings_unlock_hand_ends"
    /// iOS Blackjack/Video Poker touch stats: hands-dealt row label
    case touchHandsDealtStat = "touch_hands_dealt_stat"
    /// iOS Blackjack/Video Poker touch stats: session-credits row label
    case touchSessionCreditsStat = "touch_session_credits_stat"
    /// iOS Blackjack touch view: per-hand label when split (multiple hands), %d is the hand number
    case touchHandLabelFmt = "touch_hand_label_fmt"
    /// iOS Blackjack touch view: player hand label when not split (single hand)
    case touchYouLabel = "touch_you_label"
    /// iOS Blackjack touch view: appended to a hand value when busted (leading space intentional)
    case touchBustSuffix = "touch_bust_suffix"
    /// iOS Blackjack touch view: per-hand result badge
    case touchResultWin = "touch_result_win"
    /// iOS Blackjack touch view: per-hand result badge
    case touchResultLoss = "touch_result_loss"
    /// iOS Blackjack touch view: per-hand result badge
    case touchResultPush = "touch_result_push"
    /// iOS Blackjack touch view: per-hand result badge
    case touchResultBlackjack = "touch_result_blackjack"
    /// iOS Blackjack touch view: per-hand result badge
    case touchResultBust = "touch_result_bust"
    /// iOS Blackjack touch view: action button
    case touchActionHit = "touch_action_hit"
    /// iOS Blackjack touch view: action button
    case touchActionStand = "touch_action_stand"
    /// iOS Blackjack touch view: action button
    case touchActionDouble = "touch_action_double"
    /// iOS Blackjack touch view: action button
    case touchActionSplit = "touch_action_split"
    /// iOS custom-art import sheets: Reset Position button
    case touchResetPositionButton = "touch_reset_position_button"
    /// iOS custom card-back import sheet nav title
    case touchAddCardBackTitle = "touch_add_card_back_title"
    /// Steal-mode instructional hint, iOS (touch wording — Mac/Windows use the click-based steal_instruction key)
    case stealInstructionTap = "steal_instruction_tap"
    /// Steal-mode instructional hint shown in the compact top-bar rules pill (replaces the rule name while steal mode is active) — short enough to fit that one-line pill instead of steal_instruction_tap's full two-line wording.
    case stealInstructionTapCompact = "steal_instruction_tap_compact"
    /// Placeholder/fallback text
    case touchLayoutComingSoon = "touch_layout_coming_soon"
    /// Title-case game label
    case touchBlackjackTitle = "touch_blackjack_title"
    /// All-caps banner/header label
    case touchBlackjackBanner = "touch_blackjack_banner"
    /// All-caps banner/header label
    case touchSpiderBanner = "touch_spider_banner"
    /// All-caps banner/header label
    case touchKlondikeBanner = "touch_klondike_banner"
    /// All-caps banner/header label
    case touchBeecellBanner = "touch_beecell_banner"
    /// Mac-only dev menu title
    case debugBannersMenu = "debug_banners_menu"
    /// Windows Manage Decks: display name for the slot-0 (default) deck
    case deckDefaultName = "deck_default_name"
    /// iOS Blackjack/Video Poker touch view: credits capsule label in free-play mode
    case freePlayLabel = "free_play_label"
    /// iOS custom-art import sheets: photo picker button, no image chosen yet
    case touchChoosePhoto = "touch_choose_photo"
    /// iOS custom-art import sheets: photo picker button, image already chosen
    case touchChooseDifferentPhoto = "touch_choose_different_photo"
    /// iOS custom-art import sheets: crop editor section header
    case touchPinchZoomReposition = "touch_pinch_zoom_reposition"
    /// iOS custom-art import sheets: name TextField placeholder
    case touchNameFieldPlaceholder = "touch_name_field_placeholder"
    /// iOS custom-art import sheets: duplicate-name validation error
    case touchNameAlreadyTakenError = "touch_name_already_taken_error"
    /// iOS custom face-card-art import sheet: Enabled toggle label
    case touchEnabledToggle = "touch_enabled_toggle"
    /// Auto-filled base name for a new custom card back before the user renames it (appended with ' N' for the 2nd, 3rd, ... duplicate)
    case cardBackDefaultName = "card_back_default_name"
    /// Caption on the iOS Themes sheet Background grid's Add tile (imports a photo, unlike Card Back/Face Art's plain "Add")
    case addPhotoShort = "add_photo_short"
    /// Caption on the iOS Themes sheet Background grid's Custom Felt tile — shorter than feltCustomColor ("Custom Felt Color") so it fits the narrow tile without truncating
    case feltCustomShort = "felt_custom_short"
    /// Label on the iOS Card Bank stat-filter dropdown for a card's top corner value
    case statPositionTop = "stat_position_top"
    /// Label on the iOS Card Bank stat-filter dropdown for a card's bottom corner value
    case statPositionBottom = "stat_position_bottom"
    /// Label on the iOS Card Bank stat-filter dropdown for a card's left corner value
    case statPositionLeft = "stat_position_left"
    /// Label on the iOS Card Bank stat-filter dropdown for a card's right corner value
    case statPositionRight = "stat_position_right"
    /// Default/unset option in each iOS Card Bank stat-filter dropdown (matches any value)
    case statFilterAny = "stat_filter_any"
    /// iOS Honeycomb stats sheet label for suddenDeathCount — plainer than mac's thematic "Most Swarms to the Death", matching iOS's literal stat-label style
    case statSuddenDeathCountIos = "stat_sudden_death_count_ios"
    /// iOS Honeycomb stats sheet label for fallenAces — plainer than mac's thematic "Queen's Falls", matching iOS's literal stat-label style
    case statFallenAcesIos = "stat_fallen_aces_ios"
    /// Unified rule-list per-row state control, Mac/iOS/Windows
    case ruleStateAuto = "rule_state_auto"
    /// Unified rule-list per-row state control, Mac/iOS/Windows
    case ruleStatePick = "rule_state_pick"
    /// Unified rule-list per-row state control, Mac/iOS/Windows
    case ruleStateBan = "rule_state_ban"
    /// Unified rule-list selection counter, Mac/iOS/Windows
    case rulesSelectedCountFmt = "rules_selected_count_fmt"
    /// Toast shown when the player runs out of credits, reused Blackjack/Video Poker
    case outOfCreditsToast = "out_of_credits_toast"
    /// Short "Clear" label for Blackjack landscape betting grid (fits one line at that button width)
    case btnClearShort = "btn_clear_short"
    /// iOS Options sheet section header — groups Sound/No Stress Mode/Honey Mode/Hide Hint/Manually Dismiss Banners, separate from the per-game settings section below it
    case globalOptionsSection = "global_options_section"
    /// Toggle label, reused across every game's Options on Mac/iOS/Windows
    case hideBee = "hide_bee"
    /// Tooltip for the Honey Mode toggle
    case honeyModeTooltip = "honey_mode_tooltip"
    /// Tooltip for the No Stress Mode toggle
    case noStressModeTooltip = "no_stress_mode_tooltip"
    /// Player rank, 10-19 cards collected
    case rankNurseBee = "rank_nurse_bee"
    /// Player rank, 20-49 cards collected
    case rankScoutBee = "rank_scout_bee"
    /// Player rank, 50-99 cards collected
    case rankWorkerBee = "rank_worker_bee"
    /// Player rank, 100-149 cards collected
    case rankGuardBee = "rank_guard_bee"
    /// Player rank, 150-199 cards collected
    case rankWaggleDancer = "rank_waggle_dancer"
    /// Player rank, 200-299 cards collected
    case rankCombArchitect = "rank_comb_architect"
    /// Player rank, 300-399 cards collected
    case rankRoyalAttendant = "rank_royal_attendant"
    /// Player rank, 400-499 cards collected
    case rankSwarmLeader = "rank_swarm_leader"
    /// Player rank, 500+ cards collected but not the full set
    case rankHiveMonarch = "rank_hive_monarch"
    /// Player rank, every card in the collection unlocked
    case rankApiarist = "rank_apiarist"
    /// Section header, Windows Preferences panel — global (cross-game) settings group
    case globalSettingsHeader = "global_settings_header"
    /// Stat row label, Klondike/Spider/Beecell — shortest winning-game time
    case statShortestWinTime = "stat_shortest_win_time"
    /// Stat row label, Blackjack/Video Poker
    case statTotalPaidOut = "stat_total_paid_out"
    /// Stat row label, Blackjack/Video Poker
    case statBiggestPayout = "stat_biggest_payout"
    /// Stats screen title for Beecell
    case beecellStatisticsTitle = "beecell_statistics_title"
    /// Blackjack action button
    case btnNewBet = "btn_new_bet"
    /// Casino action button to rebuy chips
    case btnRebuy = "btn_rebuy"
    /// Blackjack action button to deal again
    case btnReDeal = "btn_re_deal"
    /// Video Poker pay-table panel title (Android)
    case payTableTitle = "pay_table_title"
    /// Confirm-delete dialog title; %@ = item name (Android Themes)
    case deleteItemConfirmFmt = "delete_item_confirm_fmt"
    /// Confirm-delete dialog body for a card back/background/face art (Android Themes)
    case themeAssetDeleteBody = "theme_asset_delete_body"
    /// Themes screen top-bar button (Android)
    case importArtButton = "import_art_button"
    /// Custom art import screen title (Android)
    case importCustomArtTitle = "import_custom_art_title"
    /// Custom art import: art-type picker label (Android)
    case artTypeLabel = "art_type_label"
    /// Themes: custom card colors toggle (Android)
    case enableCustomColorsToggle = "enable_custom_colors_toggle"
    /// Edit dialog title; %@ = item name (Android)
    case editItemFmt = "edit_item_fmt"
    /// Color editor slider label (Android)
    case colorChannelRed = "color_channel_red"
    /// Color editor slider label (Android)
    case colorChannelGreen = "color_channel_green"
    /// Color editor slider label (Android)
    case colorChannelBlue = "color_channel_blue"
    /// Color editor opacity slider label (Android)
    case colorChannelAlpha = "color_channel_alpha"
    /// Deck builder: cards picked so far (Android)
    case deckSelectedCountFmt = "deck_selected_count_fmt"
    /// Saved deck row: card count (Android)
    case deckCardCountFmt = "deck_card_count_fmt"
    /// Spider hint when the stock can't be dealt yet (Android shows it as a toast)
    case hintFillEmptyColumns = "hint_fill_empty_columns"
    /// Custom card colors: shadow swatch (Android)
    case cardShadowLabel = "card_shadow_label"
    /// Fills Delete %@? for an imported card back (Android)
    case deleteTargetCustomCardBack = "delete_target_custom_card_back"
    /// Fills Delete %@? for an imported background (Android)
    case deleteTargetCustomBackground = "delete_target_custom_background"
    /// Import screen: Import tapped with no image chosen (Android)
    case selectImageFirstMessage = "select_image_first_message"
    /// Import screen: success snackbar (Android)
    case importSuccessfulMessage = "import_successful_message"
    /// Confirm before quitting a Honeycomb match in progress
    case quitMatchConfirmTitle = "quit_match_confirm_title"
    /// Body of the quit-match confirmation
    case quitMatchConfirmBody = "quit_match_confirm_body"
    /// Windows Options: cancel with unsaved changes
    case discardChangesTitle = "discard_changes_title"
    /// Windows Options: cancel with unsaved changes
    case discardChangesBody = "discard_changes_body"
    /// iOS help/game picker — betting is locked off on iOS (App Store), so no bets, coins, credits, payouts or jackpots
    case helpVideopokerSubtitleIos = "help_videopoker_subtitle_ios"
    /// iOS help/game picker — betting is locked off on iOS (App Store), so no bets, coins, credits, payouts or jackpots
    case helpVideopokerObjectiveIos = "help_videopoker_objective_ios"
    /// iOS help/game picker — betting is locked off on iOS (App Store), so no bets, coins, credits, payouts or jackpots
    case helpVideopokerHowToPlayIos = "help_videopoker_how_to_play_ios"
    /// iOS help/game picker — betting is locked off on iOS (App Store), so no bets, coins, credits, payouts or jackpots
    case helpVideopokerStrategyIos = "help_videopoker_strategy_ios"
    /// iOS help/game picker — betting is locked off on iOS (App Store), so no bets, coins, credits, payouts or jackpots
    case helpBlackjackRulesIos = "help_blackjack_rules_ios"
    /// iOS help/game picker — betting is locked off on iOS (App Store), so no bets, coins, credits, payouts or jackpots
    case helpBlackjackStrategyIos = "help_blackjack_strategy_ios"
    /// iOS Klondike rules — no Vegas scoring (betting-style; removed on iOS for the App Store)
    case helpKlondikeRulesIos = "help_klondike_rules_ios"
    /// Klondike one-liner on mobile (iOS/Android) — no Vegas scoring there
    case helpKlondikeSubtitleIos = "help_klondike_subtitle_ios"
    /// Deck validation error, Windows Honeycomb deck builder
    case errDeckNeeds5Cards = "err_deck_needs_5_cards"
    /// Deck validation error, Windows Honeycomb deck builder
    case errNameEmpty = "err_name_empty"
    /// Android screen-reader label on the Klondike stock-pile recycle icon
    case a11yRecycle = "a11y_recycle"
    /// Android screen-reader label on the options stepper minus button
    case a11yDecrease = "a11y_decrease"
    /// Android screen-reader label on the options stepper plus button
    case a11yIncrease = "a11y_increase"
    /// Game picker and Help heading; proper noun, kept as-is like Honeycomb
    case gamemodeBeekeeperDisplay = "gamemode_beekeeper_display"
    /// Big button that catches bees
    case beekeeperCatchBee = "beekeeper_catch_bee"
    /// Stats bar label (all caps)
    case beekeeperBeesLabel = "beekeeper_bees_label"
    /// Stats bar label (all caps)
    case beekeeperHoneyLabel = "beekeeper_honey_label"
    /// Stats bar label (all caps)
    case beekeeperWaxLabel = "beekeeper_wax_label"
    /// Stats bar label; Beebits is the game's made-up money, kept as-is
    case beekeeperBeebitsLabel = "beekeeper_beebits_label"
    /// Card title (all caps)
    case beekeeperShopTitle = "beekeeper_shop_title"
    /// Story log card title (all caps)
    case beekeeperLogTitle = "beekeeper_log_title"
    /// Under the bear's buttons; %@ = honey in one trade (10, or 8 under the agreement), %@ = Beebits
    case beekeeperSellHint = "beekeeper_sell_hint"
    /// Trading card, each buyer's line; %@ = buyer's name, %@ = number of trades
    case beekeeperBearTradesFmt = "beekeeper_bear_trades_fmt"
    /// Shop item already bought (shown after a tick mark)
    case beekeeperOwned = "beekeeper_owned"
    /// New Game confirmation title
    case beekeeperStartOverTitle = "beekeeper_start_over_title"
    /// New Game confirmation message
    case beekeeperStartOverBody = "beekeeper_start_over_body"
    /// Popup over Catch Bee when stung
    case beekeeperStingPopup = "beekeeper_sting_popup"
    /// Popup over Catch Bee
    case beekeeperPlusOneBee = "beekeeper_plus_one_bee"
    /// Popup over Catch Bee; %@ = bees caught (2 or more)
    case beekeeperPlusBeesFmt = "beekeeper_plus_bees_fmt"
    /// Shop item name
    case beekeeperShopGloves = "beekeeper_shop_gloves"
    /// Shop item name
    case beekeeperShopNet = "beekeeper_shop_net"
    /// Shop item name
    case beekeeperShopVacuum = "beekeeper_shop_vacuum"
    /// Shop item description; %@ = bees per click
    case beekeeperBeesPerClickFmt = "beekeeper_bees_per_click_fmt"
    /// Shop item name
    case beekeeperWaxCatcher = "beekeeper_wax_catcher"
    /// Shop item description
    case beekeeperWaxCatcherBlurb = "beekeeper_wax_catcher_blurb"
    /// Hive card; %@ = honey made per second
    case beekeeperHoneyPerSecFmt = "beekeeper_honey_per_sec_fmt"
    /// Honey row hover, under the rate; %@ = percent the free bees add
    case beekeeperHoneyFreeBeeBonusFmt = "beekeeper_honey_free_bee_bonus_fmt"
    /// Hive card, when honey storage is full
    case beekeeperCombsFull = "beekeeper_combs_full"
    /// Workbench comb row; %@ = honey a second it adds, %@ = honey room, %@ = wax room
    case beekeeperCombBlurbFmt = "beekeeper_comb_blurb_fmt"
    /// Story log
    case beekeeperLogNewGame = "beekeeper_log_new_game"
    /// Story log
    case beekeeperLogFirstBee = "beekeeper_log_first_bee"
    /// Story log
    case beekeeperLogSting = "beekeeper_log_sting"
    /// Story log
    case beekeeperLogStorageFull = "beekeeper_log_storage_full"
    /// Story log; %@ = bear's name
    case beekeeperLogBearArrivesFmt = "beekeeper_log_bear_arrives_fmt"
    /// Story log; %@ = bear's name
    case beekeeperLogSaleFmt = "beekeeper_log_sale_fmt"
    /// Story log
    case beekeeperLogFirstWax = "beekeeper_log_first_wax"
    /// Story log
    case beekeeperLogShopOpened = "beekeeper_log_shop_opened"
    /// Story log, the gloves go on
    case beekeeperLogGloves = "beekeeper_log_gloves"
    /// Story log
    case beekeeperLogNet = "beekeeper_log_net"
    /// Story log
    case beekeeperLogVacuum = "beekeeper_log_vacuum"
    /// Story log (fallback for an unknown tool)
    case beekeeperLogNewTool = "beekeeper_log_new_tool"
    /// Story log
    case beekeeperLogWaxCatcher = "beekeeper_log_wax_catcher"
    /// Story log
    case beekeeperLogCombsAvailable = "beekeeper_log_combs_available"
    /// Story log; %@ = bees that moved into the comb
    case beekeeperLogCombBuiltFmt = "beekeeper_log_comb_built_fmt"
    /// Story log on reopening the app; %@ = honey the combs made while away
    case beekeeperLogWelcomeBackFmt = "beekeeper_log_welcome_back_fmt"
    /// Story log on reopening the app when no honey was made
    case beekeeperLogWelcomeBackNothing = "beekeeper_log_welcome_back_nothing"
    /// Overview RuleSection body
    case helpBeekeeperObjective = "help_beekeeper_objective"
    /// Rules & How to Play RuleSection body
    case helpBeekeeperHowToPlay = "help_beekeeper_how_to_play"
    /// RuleSection title, Beekeeper
    case helpBeekeeperAwayTitle = "help_beekeeper_away_title"
    /// While You're Away RuleSection body
    case helpBeekeeperAway = "help_beekeeper_away"
    /// Hive card row label (Bees group): free bees, the ones not living in a comb
    case beekeeperHiveBees = "beekeeper_hive_bees"
    /// Hive card row label: honey stored / storage
    case beekeeperHiveHoney = "beekeeper_hive_honey"
    /// Hive card row label: wax held
    case beekeeperHiveWax = "beekeeper_hive_wax"
    /// Hive card row label; Beebits is the game's made-up money, kept as-is
    case beekeeperHiveBeebits = "beekeeper_hive_beebits"
    /// Hive card row label (stage 10: back, for the Hippies)
    case beekeeperHiveBeeswaxCandles = "beekeeper_hive_beeswax_candles"
    /// Hive card row label
    case beekeeperHiveRepellentCandles = "beekeeper_hive_repellent_candles"
    /// Hive card row label: herbs (from the bear)
    case beekeeperHiveSage = "beekeeper_hive_sage"
    /// Card title (all caps)
    case beekeeperWorkbenchTitle = "beekeeper_workbench_title"
    /// Workbench item name (stage 10: back, for the Hippies)
    case beekeeperBeeswaxCandle = "beekeeper_beeswax_candle"
    /// Workbench item description, after its price
    case beekeeperBeeswaxBlurb = "beekeeper_beeswax_blurb"
    /// The Workbench: 10 wax + 1 herb
    case beekeeperRepellentCandle = "beekeeper_repellent_candle"
    /// The Workbench, after the herbal candle's price; %@ = how long it burns
    case beekeeperRepellentBlurbFmt = "beekeeper_repellent_blurb_fmt"
    /// Workbench button: craft one
    case beekeeperMake = "beekeeper_make"
    /// Workbench button: light a repellent candle
    case beekeeperLight = "beekeeper_light"
    /// Price part; %@ = amount
    case beekeeperCostWaxFmt = "beekeeper_cost_wax_fmt"
    /// Price part; %@ = how many herbs (more than 1)
    case beekeeperCostSageFmt = "beekeeper_cost_sage_fmt"
    /// Under the Hippies' buttons; %@ = beeswax candles they take for one clay jar
    case beekeeperHippiesRate = "beekeeper_hippies_rate"
    /// Hippies button
    case beekeeperTradeTen = "beekeeper_trade_ten"
    /// Hippies button
    case beekeeperTradeAll = "beekeeper_trade_all"
    /// Wasp card title (all caps)
    case beekeeperWaspsTitle = "beekeeper_wasps_title"
    /// Wasp card, while a wasp is here
    case beekeeperWaspHere = "beekeeper_wasp_here"
    /// %@ = time left, e.g. 0:42
    case beekeeperTimeLeftFmt = "beekeeper_time_left_fmt"
    /// Wasp card button
    case beekeeperThrowShoe = "beekeeper_throw_shoe"
    /// Wasp card button; %@ = honey it costs
    case beekeeperBribeFmt = "beekeeper_bribe_fmt"
    /// Wasp card button
    case beekeeperLightCandle = "beekeeper_light_candle"
    /// Wasp card; %@ = time left, e.g. 14:30
    case beekeeperCandleBurningFmt = "beekeeper_candle_burning_fmt"
    /// Shop upgrade name
    case beekeeperUpgradeBiggerCombs1 = "beekeeper_upgrade_bigger_combs_1"
    /// Shop upgrade description
    case beekeeperUpgradeBiggerCombs1Blurb = "beekeeper_upgrade_bigger_combs_1_blurb"
    /// Shop upgrade name
    case beekeeperUpgradeBiggerCombs2 = "beekeeper_upgrade_bigger_combs_2"
    /// Shop upgrade description
    case beekeeperUpgradeBiggerCombs2Blurb = "beekeeper_upgrade_bigger_combs_2_blurb"
    /// Shop upgrade name
    case beekeeperUpgradeBetterWaxCatcher = "beekeeper_upgrade_better_wax_catcher"
    /// Shop upgrade description
    case beekeeperUpgradeBetterWaxCatcherBlurb = "beekeeper_upgrade_better_wax_catcher_blurb"
    /// Shop upgrade name
    case beekeeperUpgradeStrongerCandles = "beekeeper_upgrade_stronger_candles"
    /// Shop upgrade description
    case beekeeperUpgradeStrongerCandlesBlurb = "beekeeper_upgrade_stronger_candles_blurb"
    /// Story log
    case beekeeperLogWorkbenchOpened = "beekeeper_log_workbench_opened"
    /// [unused since 2026-11-11: the beeswax candle was replaced by the herbal candle] Story log
    case beekeeperLogFirstBeeswaxCandle = "beekeeper_log_first_beeswax_candle"
    /// Story log
    case beekeeperLogHippiesArrive = "beekeeper_log_hippies_arrive"
    /// Story log; %@ = sage received
    case beekeeperLogCandlesTradedFmt = "beekeeper_log_candles_traded_fmt"
    /// Story log, the first herb from the bear opens the herbal candle
    case beekeeperLogRepellentUnlocked = "beekeeper_log_repellent_unlocked"
    /// Story log; %@ = upgrade name
    case beekeeperLogUpgradeBoughtFmt = "beekeeper_log_upgrade_bought_fmt"
    /// Story log
    case beekeeperLogWaspArrives = "beekeeper_log_wasp_arrives"
    /// Story log
    case beekeeperLogShoeHit = "beekeeper_log_shoe_hit"
    /// Story log; %@ = honey taken, %@ = bees flown off [since stage 6 (spec 014) only for log lines saved before then]
    case beekeeperLogShoeMissFmt = "beekeeper_log_shoe_miss_fmt"
    /// Story log; %@ = honey taken, %@ = bees flown off [since stage 6 (spec 014) only for log lines saved before then]
    case beekeeperLogWaspRaidFmt = "beekeeper_log_wasp_raid_fmt"
    /// Story log; %@ = honey paid
    case beekeeperLogBribeFmt = "beekeeper_log_bribe_fmt"
    /// Story log: the player stepped away, nothing lost
    case beekeeperLogWaspLeft = "beekeeper_log_wasp_left"
    /// Story log
    case beekeeperLogCandleLit = "beekeeper_log_candle_lit"
    /// Story log
    case beekeeperLogCandleOut = "beekeeper_log_candle_out"
    /// RuleSection title, Beekeeper
    case helpBeekeeperWorkbenchTitle = "help_beekeeper_workbench_title"
    /// Workbench & Wasps RuleSection body
    case helpBeekeeperWorkbench = "help_beekeeper_workbench"
    /// Shop item name
    case beekeeperShopLure = "beekeeper_shop_lure"
    /// Shop item name
    case beekeeperShopCart = "beekeeper_shop_cart"
    /// Shop item name
    case beekeeperShopWhistle = "beekeeper_shop_whistle"
    /// Story log
    case beekeeperLogLure = "beekeeper_log_lure"
    /// Story log
    case beekeeperLogCart = "beekeeper_log_cart"
    /// Story log
    case beekeeperLogWhistle = "beekeeper_log_whistle"
    /// Shop upgrade name
    case beekeeperUpgradePractice = "beekeeper_upgrade_practice"
    /// Shop upgrade description
    case beekeeperUpgradePracticeBlurb = "beekeeper_upgrade_practice_blurb"
    /// Shop upgrade name
    case beekeeperUpgradeMorePractice = "beekeeper_upgrade_more_practice"
    /// Shop upgrade description
    case beekeeperUpgradeMorePracticeBlurb = "beekeeper_upgrade_more_practice_blurb"
    /// Shop upgrade name
    case beekeeperUpgradeSmoker = "beekeeper_upgrade_smoker"
    /// Shop upgrade description; %@ = honey boost percent
    case beekeeperUpgradeSmokerBlurb = "beekeeper_upgrade_smoker_blurb"
    /// RuleSection title, Beekeeper
    case helpBeekeeperSmokerTitle = "help_beekeeper_smoker_title"
    /// Catching More & the Smoker RuleSection body
    case helpBeekeeperSmoker = "help_beekeeper_smoker"
    /// Hive card row label: combs built
    case beekeeperHiveCombs = "beekeeper_hive_combs"
    /// Workbench item name
    case beekeeperComb = "beekeeper_comb"
    /// Workbench button: build a comb
    case beekeeperBuild = "beekeeper_build"
    /// Trading card title (all caps)
    case beekeeperTradingTitle = "beekeeper_trading_title"
    /// Trading card: the Hippies as a buyer
    case beekeeperHippiesName = "beekeeper_hippies_name"
    /// Hive card; %@ = wax made per second
    case beekeeperWaxPerSecFmt = "beekeeper_wax_per_sec_fmt"
    /// Card title (all caps); the starting hive
    case beekeeperHiveTitleSkep = "beekeeper_hive_title_skep"
    /// Card title (all caps); after moving
    case beekeeperHiveTitleWooden = "beekeeper_hive_title_wooden"
    /// Hive card row label
    case beekeeperHiveSeeds = "beekeeper_hive_seeds"
    /// Hive card row label [unused since stage 6 (spec 014); kept so it can come back]
    case beekeeperHiveForagers = "beekeeper_hive_foragers"
    /// Hive card row label [unused since stage 6 (spec 014); kept so it can come back]
    case beekeeperHiveGuards = "beekeeper_hive_guards"
    /// Hive card row label
    case beekeeperHivePollen = "beekeeper_hive_pollen"
    /// Hive card row label
    case beekeeperHiveBeeBread = "beekeeper_hive_bee_bread"
    /// Hive card: the upgrade to a wooden hive
    case beekeeperWoodenHiveName = "beekeeper_wooden_hive_name"
    /// Hive card; %@ = extra honey percent
    case beekeeperWoodenHiveBlurbFmt = "beekeeper_wooden_hive_blurb_fmt"
    /// Hive card button: move to the wooden hive
    case beekeeperMove = "beekeeper_move"
    /// Price part; %@ = amount
    case beekeeperCostBeeBreadFmt = "beekeeper_cost_bee_bread_fmt"
    /// Price part; %@ = amount
    case beekeeperCostPollenFmt = "beekeeper_cost_pollen_fmt"
    /// Price part; %@ = amount
    case beekeeperCostHoneyFmt = "beekeeper_cost_honey_fmt"
    /// Card title (all caps)
    case beekeeperGardenTitle = "beekeeper_garden_title"
    /// Garden button: plant a seed
    case beekeeperGardenPlant = "beekeeper_garden_plant"
    /// Garden: [unused since stage 7 (spec 015): beds name what grows; kept so it can come back]
    case beekeeperGardenGrowing = "beekeeper_garden_growing"
    /// Garden: nothing planted and no seed in hand
    case beekeeperGardenEmpty = "beekeeper_garden_empty"
    /// Garden: a plant
    case beekeeperPlantWildflowers = "beekeeper_plant_wildflowers"
    /// Garden: what the plant's specialty does (stage 6)
    case beekeeperPlantWildflowersBlurb = "beekeeper_plant_wildflowers_blurb"
    /// Garden: a plant
    case beekeeperPlantBramble = "beekeeper_plant_bramble"
    /// Garden: what the plant's specialty does (stage 6)
    case beekeeperPlantBrambleBlurb = "beekeeper_plant_bramble_blurb"
    /// Workbench row
    case beekeeperBeeBread = "beekeeper_bee_bread"
    /// Workbench row blurb
    case beekeeperBeeBreadBlurb = "beekeeper_bee_bread_blurb"
    /// Story log
    case beekeeperLogSeedGiven = "beekeeper_log_seed_given"
    /// Story log
    case beekeeperLogSeedPlanted = "beekeeper_log_seed_planted"
    /// Story log
    case beekeeperLogSeedSprouted = "beekeeper_log_seed_sprouted"
    /// Story log [unused since stage 6 (spec 014); kept so it can come back]
    case beekeeperLogPlantWildflowers = "beekeeper_log_plant_wildflowers"
    /// Story log [unused since stage 6 (spec 014); kept so it can come back]
    case beekeeperLogPlantBramble = "beekeeper_log_plant_bramble"
    /// Story log
    case beekeeperLogFirstPollen = "beekeeper_log_first_pollen"
    /// Story log: first bee bread
    case beekeeperLogBeeBread = "beekeeper_log_bee_bread"
    /// Story log
    case beekeeperLogWoodenHive = "beekeeper_log_wooden_hive"
    /// Story log; %@ = honey taken [since stage 6 (spec 014) only for log lines saved before then]
    case beekeeperLogWaspRaidGuardsFmt = "beekeeper_log_wasp_raid_guards_fmt"
    /// Story log; %@ = honey taken [since stage 6 (spec 014) only for log lines saved before then]
    case beekeeperLogShoeMissGuardsFmt = "beekeeper_log_shoe_miss_guards_fmt"
    /// RuleSection title, Beekeeper
    case helpBeekeeperGardenTitle = "help_beekeeper_garden_title"
    /// The Garden RuleSection body
    case helpBeekeeperGarden = "help_beekeeper_garden"
    /// Story log; %@ = bear name, %@ = Beebits got, %@ = honey given
    case beekeeperLogTradeBearFmt = "beekeeper_log_trade_bear_fmt"
    /// Story log, a sale that paid 1 Beebit; %@ = bear name, %@ = honey given
    case beekeeperLogTradeBearOneFmt = "beekeeper_log_trade_bear_one_fmt"
    /// Story log; %@ = clay jars got, %@ = beeswax candles given
    case beekeeperLogTradeHippiesFmt = "beekeeper_log_trade_hippies_fmt"
    /// Story log, a batch of beeswax candles; %@ = how many
    case beekeeperLogCraftedBeeswaxFmt = "beekeeper_log_crafted_beeswax_fmt"
    /// Story log; %@ = how many
    case beekeeperLogCraftedRepellentFmt = "beekeeper_log_crafted_repellent_fmt"
    /// Story log; %@ = how many
    case beekeeperLogCraftedBeeBreadFmt = "beekeeper_log_crafted_bee_bread_fmt"
    /// Workbench button: craft a batch; %@ = how many
    case beekeeperMakeTimesFmt = "beekeeper_make_times_fmt"
    /// Hive card row label (stage 5)
    case beekeeperHiveQueen = "beekeeper_hive_queen"
    /// Hive card, Queen row value
    case beekeeperQueenLaying = "beekeeper_queen_laying"
    /// Hive card, Queen row value when out of bee bread
    case beekeeperQueenResting = "beekeeper_queen_resting"
    /// Hover on Honeybees; %@ = bees the queen raises per second
    case beekeeperBeesPerSecFmt = "beekeeper_bees_per_sec_fmt"
    /// Hover on Bee bread; %@ = bee bread eaten per second
    case beekeeperBeeBreadPerSecFmt = "beekeeper_bee_bread_per_sec_fmt"
    /// Hover on Bee bread, second line; %@ = hours
    case beekeeperPantryHoursFmt = "beekeeper_pantry_hours_fmt"
    /// Hover on Bee bread, second line; %@ = minutes
    case beekeeperPantryMinutesFmt = "beekeeper_pantry_minutes_fmt"
    /// Trading card, small line under the bear
    case beekeeperAgreementLine = "beekeeper_agreement_line"
    /// [unused since stage 7.5 (spec 016): the agreement's rate hover is cut; kept so it can come back]
    case beekeeperBeebitsPerSecFmt = "beekeeper_beebits_per_sec_fmt"
    /// Story log
    case beekeeperLogQueenSettles = "beekeeper_log_queen_settles"
    /// Story log
    case beekeeperLogPantryEmpty = "beekeeper_log_pantry_empty"
    /// Story log
    case beekeeperLogQueenResumes = "beekeeper_log_queen_resumes"
    /// Story log; %@ = bear name
    case beekeeperLogTradeAgreementFmt = "beekeeper_log_trade_agreement_fmt"
    /// Story log on reopening the app; %@ = bees raised
    case beekeeperLogWelcomeBackQueenFmt = "beekeeper_log_welcome_back_queen_fmt"
    /// [unused since stage 7.5 (spec 016): the bear no longer sells honey while you are away; kept so it can come back]
    case beekeeperLogWelcomeBackBearFmt = "beekeeper_log_welcome_back_bear_fmt"
    /// Story log on reopening the app
    case beekeeperLogWelcomeBackPantry = "beekeeper_log_welcome_back_pantry"
    /// RuleSection title, Beekeeper
    case helpBeekeeperQueenTitle = "help_beekeeper_queen_title"
    /// The Queen & the Trade Agreement RuleSection body
    case helpBeekeeperQueen = "help_beekeeper_queen"
    /// Hive card group heading (stage 6)
    case beekeeperGroupBees = "beekeeper_group_bees"
    /// Hive card group heading (stage 6)
    case beekeeperGroupHive = "beekeeper_group_hive"
    /// Hive card group heading (stage 6)
    case beekeeperGroupGarden = "beekeeper_group_garden"
    /// Hive card group heading (stage 6)
    case beekeeperGroupCrafts = "beekeeper_group_crafts"
    /// Hive card group heading (stage 6)
    case beekeeperGroupTradeGoods = "beekeeper_group_trade_goods"
    /// Hive card, Bees group; %@ = pollen a minute
    case beekeeperSpecialtyForagingFmt = "beekeeper_specialty_foraging_fmt"
    /// Hive card, Bees group; %@ = extra honey percent (keep the % after it)
    case beekeeperSpecialtyGuardingFmt = "beekeeper_specialty_guarding_fmt"
    /// Garden card: the specialty a plant gives (lower case, after the plant's name)
    case beekeeperSpecialtyForaging = "beekeeper_specialty_foraging"
    /// Garden card: the specialty a plant gives (lower case, after the plant's name)
    case beekeeperSpecialtyGuarding = "beekeeper_specialty_guarding"
    /// Garden card; %@ = plant name, %@ = its specialty
    case beekeeperPlantLineFmt = "beekeeper_plant_line_fmt"
    /// Hover on Pollen; %@ = pollen gathered per second
    case beekeeperPollenPerSecFmt = "beekeeper_pollen_per_sec_fmt"
    /// Hive card row label (Trade goods)
    case beekeeperHivePaper = "beekeeper_hive_paper"
    /// Trading card: the wasps as a buyer (after the emissary)
    case beekeeperWaspsName = "beekeeper_wasps_name"
    /// Under the wasps' buttons; %@ = honey per paper
    case beekeeperWaspsRateFmt = "beekeeper_wasps_rate_fmt"
    /// Wasps button: one trade
    case beekeeperTradeOne = "beekeeper_trade_one"
    /// [unused since stage 7.5 (spec 016): saves older than version 8 start a new game; kept so it can come back]
    case beekeeperLogOldCountsSettle = "beekeeper_log_old_counts_settle"
    /// Story log: wildflowers sprout (stage 6)
    case beekeeperLogPlantWildflowersForaging = "beekeeper_log_plant_wildflowers_foraging"
    /// Story log: a bramble sprouts (stage 6)
    case beekeeperLogPlantBrambleGuarding = "beekeeper_log_plant_bramble_guarding"
    /// Story log (stage 6, raids take only honey); %@ = honey taken
    case beekeeperLogWaspRaidHoneyFmt = "beekeeper_log_wasp_raid_honey_fmt"
    /// Story log (stage 6, raids take only honey); %@ = honey taken
    case beekeeperLogShoeMissHoneyFmt = "beekeeper_log_shoe_miss_honey_fmt"
    /// Story log: the 3rd bribe in total
    case beekeeperLogBribeHint = "beekeeper_log_bribe_hint"
    /// Story log: the 5th bribe in total; raids end
    case beekeeperLogEmissary = "beekeeper_log_emissary"
    /// Story log: the first trade with the wasps
    case beekeeperLogFirstPaper = "beekeeper_log_first_paper"
    /// Story log; %@ = honey given, paper got
    case beekeeperLogTradeWaspsFmt = "beekeeper_log_trade_wasps_fmt"
    /// Hive card row label (Garden group)
    case beekeeperHivePropolis = "beekeeper_hive_propolis"
    /// Hive card row label (Crafts group)
    case beekeeperHiveBeeBoostCandles = "beekeeper_hive_bee_boost_candles"
    /// Hive card row label (Crafts group)
    case beekeeperHiveSagePropolisCandles = "beekeeper_hive_sage_propolis_candles"
    /// Hive card, Bees group; %@ = extra laying percent (keep the % after it)
    case beekeeperSpecialtyNursingFmt = "beekeeper_specialty_nursing_fmt"
    /// Hive card, Bees group; %@ = propolis a minute
    case beekeeperSpecialtyResinFmt = "beekeeper_specialty_resin_fmt"
    /// Hive card, Crafts group; %@ = time left (a phrase like 'about 7 minutes')
    case beekeeperBeeBoostBurningFmt = "beekeeper_bee_boost_burning_fmt"
    /// Hive card, Crafts group; %@ = time left (a phrase like 'about 3 hours')
    case beekeeperSagePropolisBurningFmt = "beekeeper_sage_propolis_burning_fmt"
    /// Hover on Propolis; %@ = propolis gathered per second
    case beekeeperPropolisPerSecFmt = "beekeeper_propolis_per_sec_fmt"
    /// A rough time: one minute
    case beekeeperDurationMinute = "beekeeper_duration_minute"
    /// A rough time; %@ = whole minutes
    case beekeeperDurationMinutesFmt = "beekeeper_duration_minutes_fmt"
    /// A rough time: one hour
    case beekeeperDurationHour = "beekeeper_duration_hour"
    /// A rough time; %@ = whole hours
    case beekeeperDurationHoursFmt = "beekeeper_duration_hours_fmt"
    /// Garden card: a bed with nothing growing
    case beekeeperGardenEmptyBed = "beekeeper_garden_empty_bed"
    /// Garden card; %@ = plant name, %@ = rough time left
    case beekeeperGardenBedGrowingFmt = "beekeeper_garden_bed_growing_fmt"
    /// Garden card: a seed in hand; %@ = the plant's seed name (lower case)
    case beekeeperGardenSeedFmt = "beekeeper_garden_seed_fmt"
    /// Garden card: hover on the Plant button; %@ = rough grow time
    case beekeeperGardenTakesFmt = "beekeeper_garden_takes_fmt"
    /// Garden: a plant
    case beekeeperPlantWillow = "beekeeper_plant_willow"
    /// Garden: what the plant's specialty does
    case beekeeperPlantWillowBlurb = "beekeeper_plant_willow_blurb"
    /// Garden: a plant
    case beekeeperPlantPoplar = "beekeeper_plant_poplar"
    /// Garden: what the plant's specialty does
    case beekeeperPlantPoplarBlurb = "beekeeper_plant_poplar_blurb"
    /// Garden: a plant
    case beekeeperPlantClover = "beekeeper_plant_clover"
    /// Garden: what the plant's specialty does
    case beekeeperPlantCloverBlurb = "beekeeper_plant_clover_blurb"
    /// Garden card: the specialty a plant gives (lower case, after the plant's name)
    case beekeeperSpecialtyNursing = "beekeeper_specialty_nursing"
    /// Garden card: the specialty a plant gives (lower case, after the plant's name)
    case beekeeperSpecialtyResin = "beekeeper_specialty_resin"
    /// A seed's plant, lower case, used in 'a ... seed'
    case beekeeperSeedNameWildflowers = "beekeeper_seed_name_wildflowers"
    /// A seed's plant, lower case, used in 'a ... seed'
    case beekeeperSeedNameBramble = "beekeeper_seed_name_bramble"
    /// A seed's plant, lower case, used in 'a ... seed'
    case beekeeperSeedNameWillow = "beekeeper_seed_name_willow"
    /// A seed's plant, lower case, used in 'a ... seed'
    case beekeeperSeedNamePoplar = "beekeeper_seed_name_poplar"
    /// A seed's plant, lower case, used in 'a ... seed'
    case beekeeperSeedNameClover = "beekeeper_seed_name_clover"
    /// Price part; %@ = amount
    case beekeeperCostPaperFmt = "beekeeper_cost_paper_fmt"
    /// Price part; %@ = amount
    case beekeeperCostPropolisFmt = "beekeeper_cost_propolis_fmt"
    /// Workbench: recipe name
    case beekeeperBeeBoostCandle = "beekeeper_bee_boost_candle"
    /// Workbench: recipe description; %@ = extra honey percent (keep the % after it), %@ = time
    case beekeeperBeeBoostBlurbFmt = "beekeeper_bee_boost_blurb_fmt"
    /// Workbench: recipe name
    case beekeeperSagePropolisCandle = "beekeeper_sage_propolis_candle"
    /// Workbench: recipe description; %@ = extra honey percent (keep the % after it), %@ = time
    case beekeeperSagePropolisBlurbFmt = "beekeeper_sage_propolis_blurb_fmt"
    /// Workbench button: light a bee-boost candle
    case beekeeperLightBeeBoost = "beekeeper_light_bee_boost"
    /// Workbench button: light a sage-propolis candle
    case beekeeperLightSagePropolis = "beekeeper_light_sage_propolis"
    /// Shop upgrade name
    case beekeeperUpgradeNotebook = "beekeeper_upgrade_notebook"
    /// Shop upgrade description
    case beekeeperUpgradeNotebookBlurb = "beekeeper_upgrade_notebook_blurb"
    /// Shop upgrade name
    case beekeeperUpgradeThirdBed = "beekeeper_upgrade_third_bed"
    /// Shop upgrade description
    case beekeeperUpgradeThirdBedBlurb = "beekeeper_upgrade_third_bed_blurb"
    /// Shop upgrade name
    case beekeeperUpgradePropolisSeal = "beekeeper_upgrade_propolis_seal"
    /// Shop upgrade description
    case beekeeperUpgradePropolisSealBlurb = "beekeeper_upgrade_propolis_seal_blurb"
    /// Card title (all caps)
    case beekeeperNotebookTitle = "beekeeper_notebook_title"
    /// Notebook note
    case beekeeperNoteQueen = "beekeeper_note_queen"
    /// Notebook note
    case beekeeperNoteForaging = "beekeeper_note_foraging"
    /// Notebook note
    case beekeeperNoteGuarding = "beekeeper_note_guarding"
    /// Notebook note
    case beekeeperNoteNursing = "beekeeper_note_nursing"
    /// Notebook note
    case beekeeperNoteResin = "beekeeper_note_resin"
    /// Story log; %@ = the plant's seed name (lower case)
    case beekeeperLogSeedGivenFmt = "beekeeper_log_seed_given_fmt"
    /// Story log; %@ = the plant's seed name (lower case)
    case beekeeperLogWaspSeedGivenFmt = "beekeeper_log_wasp_seed_given_fmt"
    /// Story log; %@ = the plant's seed name (lower case)
    case beekeeperLogSeedPlantedFmt = "beekeeper_log_seed_planted_fmt"
    /// Story log: the willow sprouts
    case beekeeperLogPlantWillowNursing = "beekeeper_log_plant_willow_nursing"
    /// Story log: the poplar sprouts
    case beekeeperLogPlantPoplarResin = "beekeeper_log_plant_poplar_resin"
    /// Story log: clover sprouts
    case beekeeperLogPlantCloverForaging = "beekeeper_log_plant_clover_foraging"
    /// Story log: the first propolis
    case beekeeperLogFirstPropolis = "beekeeper_log_first_propolis"
    /// Story log
    case beekeeperLogBeeBoostLit = "beekeeper_log_bee_boost_lit"
    /// Story log
    case beekeeperLogBeeBoostOut = "beekeeper_log_bee_boost_out"
    /// Story log
    case beekeeperLogSagePropolisLit = "beekeeper_log_sage_propolis_lit"
    /// Story log
    case beekeeperLogSagePropolisOut = "beekeeper_log_sage_propolis_out"
    /// Story log on reopening the app
    case beekeeperLogWelcomeBackSageOut = "beekeeper_log_welcome_back_sage_out"
    /// Story log on reopening the app; %@ = propolis gathered
    case beekeeperLogWelcomeBackPropolisFmt = "beekeeper_log_welcome_back_propolis_fmt"
    /// Story log
    case beekeeperLogNotebookBought = "beekeeper_log_notebook_bought"
    /// Story log
    case beekeeperLogThirdBedBought = "beekeeper_log_third_bed_bought"
    /// Story log
    case beekeeperLogPropolisSealBought = "beekeeper_log_propolis_seal_bought"
    /// Story log; %@ = how many
    case beekeeperLogCraftedBeeBoostFmt = "beekeeper_log_crafted_bee_boost_fmt"
    /// Story log; %@ = how many
    case beekeeperLogCraftedSagePropolisFmt = "beekeeper_log_crafted_sage_propolis_fmt"
    /// Hover on Bee bread, second line; a minute or less
    case beekeeperPantryMinute = "beekeeper_pantry_minute"
    /// Story log on reopening the app; exactly 1 bee raised
    case beekeeperLogWelcomeBackQueenOne = "beekeeper_log_welcome_back_queen_one"
    /// [unused since stage 7.5 (spec 016): the bear no longer sells honey while you are away; kept so it can come back]
    case beekeeperLogWelcomeBackBearOneFmt = "beekeeper_log_welcome_back_bear_one_fmt"
    /// Hive card, when wax storage is full (stage 7.5)
    case beekeeperWaxFull = "beekeeper_wax_full"
    /// Price part; %@ = how many free bees (they move into the comb)
    case beekeeperCostBeesFmt = "beekeeper_cost_bees_fmt"
    /// Beside a price whose wax is more than the hive can hold; %@ = the wax cap
    case beekeeperWallWaxFmt = "beekeeper_wall_wax_fmt"
    /// Beside a price whose honey is more than the hive can hold; %@ = the honey cap
    case beekeeperWallHoneyFmt = "beekeeper_wall_honey_fmt"
    /// Hover on a button held back by the wax cap
    case beekeeperWallWaxTip = "beekeeper_wall_wax_tip"
    /// Hover on a button held back by the honey cap
    case beekeeperWallHoneyTip = "beekeeper_wall_honey_tip"
    /// The Workbench: a capacity upgrade (a real beekeeping word: a box stacked on the hive)
    case beekeeperHoneySuper = "beekeeper_honey_super"
    /// The Workbench; %@ = honey room it adds, %@ = how many owned
    case beekeeperHoneySuperBlurbFmt = "beekeeper_honey_super_blurb_fmt"
    /// The Workbench: a capacity upgrade
    case beekeeperWaxTray = "beekeeper_wax_tray"
    /// The Workbench; %@ = wax room it adds, %@ = how many owned
    case beekeeperWaxTrayBlurbFmt = "beekeeper_wax_tray_blurb_fmt"
    /// Button: buy one more capacity upgrade
    case beekeeperAdd = "beekeeper_add"
    /// Story log
    case beekeeperLogWaxFull = "beekeeper_log_wax_full"
    /// Story log, once: the first price that is more than the hive can hold
    case beekeeperLogFirstWall = "beekeeper_log_first_wall"
    /// Story log
    case beekeeperLogHoneySuperBought = "beekeeper_log_honey_super_bought"
    /// Story log
    case beekeeperLogWaxTrayBought = "beekeeper_log_wax_tray_bought"
    /// Felt preset picker option; table is see-through to the desktop (Mac/Windows only)
    case feltTransparent = "felt_transparent"
    /// Slider label under Background (Mac/Windows only): how see-through the table is
    case tableOpacityLabel = "table_opacity_label"
    /// Hive card rate hover, second line: the resource is at its cap
    case beekeeperTimeToFullFull = "beekeeper_time_to_full_full"
    /// Hive card rate hover, second line; %@ = time until the cap (see the time words below)
    case beekeeperTimeToFullFmt = "beekeeper_time_to_full_fmt"
    /// Short time under a minute; %@ = seconds
    case beekeeperTimeSecFmt = "beekeeper_time_sec_fmt"
    /// Short time under an hour; %@ = minutes
    case beekeeperTimeMinFmt = "beekeeper_time_min_fmt"
    /// Short time, whole hours; %@ = hours
    case beekeeperTimeHourFmt = "beekeeper_time_hour_fmt"
    /// Short time under a day; first %@ = hours, second = minutes
    case beekeeperTimeHourMinFmt = "beekeeper_time_hour_min_fmt"
    /// Short time, whole days; %@ = days
    case beekeeperTimeDayFmt = "beekeeper_time_day_fmt"
    /// Short time, days and hours; first %@ = days, second = hours
    case beekeeperTimeDayHourFmt = "beekeeper_time_day_hour_fmt"
    /// Button: talk to a visitor (wasp first visit, Bear, Hippies)
    case beekeeperEngage = "beekeeper_engage"
    /// Visitors card title
    case beekeeperVisitorsTitle = "beekeeper_visitors_title"
    /// Rep noun used in "A %@ shows up"
    case beekeeperRepBear = "beekeeper_rep_bear"
    /// Rep noun used in "A %@ shows up"
    case beekeeperRepHippies = "beekeeper_rep_hippies"
    /// Story log; %@ = rep noun
    case beekeeperLogRepArrivesFmt = "beekeeper_log_rep_arrives_fmt"
    /// Story log; %@ = rep noun
    case beekeeperLogRepEngagedFmt = "beekeeper_log_rep_engaged_fmt"
    /// Story log; %@ = rep noun
    case beekeeperLogRepLeftFmt = "beekeeper_log_rep_left_fmt"
    /// Story log; first wasp visit, Engage
    case beekeeperLogWaspEngaged = "beekeeper_log_wasp_engaged"
    /// [unused since 2026-11-11 (herbal candles): the Shop's Bee Herbs row; kept so it can come back] Shop: Bee Herbs, bought again and again; lighting one rolls one buff
    case beekeeperBeeHerbs = "beekeeper_bee_herbs"
    /// [unused since 2026-11-11 (herbal candles): the Shop's Bee Herbs row; kept so it can come back] Shop, under Bee Herbs; %@ = how many you have, %@ = how long one burns ("5 minutes")
    case beekeeperBeeHerbsBlurbFmt = "beekeeper_bee_herbs_blurb_fmt"
    /// [unused since 2026-11-11 (herbal candles): lighting a Bee Herb; kept so it can come back] Shop button: light one Bee Herb
    case beekeeperLightBeeHerb = "beekeeper_light_bee_herb"
    /// Shop, under Bee Herbs while one burns; %@ = the buff's name, %@ = time left
    case beekeeperHerbBurningFmt = "beekeeper_herb_burning_fmt"
    /// Bee Herb buff: more honey
    case beekeeperHerbBusyBees = "beekeeper_herb_busy_bees"
    /// Bee Herb buff: more wax
    case beekeeperHerbWax = "beekeeper_herb_wax"
    /// Bee Herb buff: more Beebits from the bear
    case beekeeperHerbTrades = "beekeeper_herb_trades"
    /// Bee Herb buff: stray bees fly in
    case beekeeperHerbWanderers = "beekeeper_herb_wanderers"
    /// Bee Herb buff: Smoker clicks last longer
    case beekeeperHerbLingeringSmoke = "beekeeper_herb_lingering_smoke"
    /// Story log, a herb rolled Busy Bees; %@ = extra honey in percent
    case beekeeperLogHerbBusyBeesFmt = "beekeeper_log_herb_busy_bees_fmt"
    /// Story log, a herb rolled Wax Makers; %@ = extra wax in percent
    case beekeeperLogHerbWaxFmt = "beekeeper_log_herb_wax_fmt"
    /// Story log, a herb rolled Good Deals; %@ = extra Beebits from the bear in percent
    case beekeeperLogHerbTradesFmt = "beekeeper_log_herb_trades_fmt"
    /// Story log, a herb rolled Wanderers
    case beekeeperLogHerbWanderers = "beekeeper_log_herb_wanderers"
    /// Story log, a herb rolled Lingering Smoke; %@ = seconds a Smoker click lasts
    case beekeeperLogHerbLingeringSmokeFmt = "beekeeper_log_herb_lingering_smoke_fmt"
    /// Story log, a herb rolled nothing (rare)
    case beekeeperLogHerbDud = "beekeeper_log_herb_dud"
    /// Story log, a lit herb has burned out
    case beekeeperLogHerbOut = "beekeeper_log_herb_out"
    /// Price part when it is exactly 1 herb
    case beekeeperCostHerbOne = "beekeeper_cost_herb_one"
    /// Honey hover while the Smoker is on; %@ = extra honey in percent
    case beekeeperBoostSmokerFmt = "beekeeper_boost_smoker_fmt"
    /// Honey or wax hover while an herbal candle's buff burns; %@ = percent, %@ = the buff's name
    case beekeeperBoostHerbFmt = "beekeeper_boost_herb_fmt"
    /// Honey hover while a bee-boost candle burns; %@ = extra honey in percent
    case beekeeperBoostBeeBoostFmt = "beekeeper_boost_bee_boost_fmt"
    /// Honey hover while a herb-propolis candle burns; %@ = extra honey in percent
    case beekeeperBoostHerbPropolisFmt = "beekeeper_boost_herb_propolis_fmt"
    /// Under the bear's buttons when a trade pays exactly 1 Beebit; %@ = honey in one trade
    case beekeeperSellHintOneFmt = "beekeeper_sell_hint_one_fmt"
    /// Wax hover: the drip that gathers with no bees; %@ = per second
    case beekeeperSourceOnItsOwnFmt = "beekeeper_source_on_its_own_fmt"
    /// Wax hover; %@ = per second, %@ = how many free bees
    case beekeeperSourceFreeBeesFmt = "beekeeper_source_free_bees_fmt"
    /// Wax hover with exactly 1 free bee; %@ = per second
    case beekeeperSourceFreeBeeOneFmt = "beekeeper_source_free_bee_one_fmt"
    /// Honey hover; %@ = per second before boosts, %@ = how many combs
    case beekeeperSourceCombsFmt = "beekeeper_source_combs_fmt"
    /// Honey hover with exactly 1 comb; %@ = per second before boosts
    case beekeeperSourceCombOneFmt = "beekeeper_source_comb_one_fmt"
    /// Bees hover; %@ = bees per second the queen raises
    case beekeeperSourceQueenFmt = "beekeeper_source_queen_fmt"
    /// Bees hover while an herbal candle's buff brings bees; %@ = per second, %@ = the buff's name
    case beekeeperSourceHerbFmt = "beekeeper_source_herb_fmt"
    /// Pollen hover; %@ = pollen per second
    case beekeeperSourceForagingFmt = "beekeeper_source_foraging_fmt"
    /// Propolis hover; %@ = propolis per second
    case beekeeperSourceResinFmt = "beekeeper_source_resin_fmt"
    /// Wax hover with a Wax-Catcher; %@ = extra wax in percent
    case beekeeperBoostWaxCatcherFmt = "beekeeper_boost_wax_catcher_fmt"
    /// Honey hover in the wooden hive; %@ = extra honey in percent
    case beekeeperBoostWoodenHiveFmt = "beekeeper_boost_wooden_hive_fmt"
    /// Honey hover with guarding; %@ = extra honey in percent
    case beekeeperBoostGuardingFmt = "beekeeper_boost_guarding_fmt"
    /// Bees hover with nursing; %@ = how much faster the queen lays, in percent
    case beekeeperBoostNursingFmt = "beekeeper_boost_nursing_fmt"
    /// Story card: the gloves are found (after 100 bees caught by hand)
    case beekeeperStoryGloves = "beekeeper_story_gloves"
    /// Story card button: leave the gloves (No)
    case beekeeperStoryNo = "beekeeper_story_no"
    /// Story log, the 5th No to the gloves: bare hands for good
    case beekeeperLogGlovesGone = "beekeeper_log_gloves_gone"
    /// Story card: the old Smoker is found (at 250 bees in the hive)
    case beekeeperStorySmoker = "beekeeper_story_smoker"
    /// Story card button: repair the Smoker (free)
    case beekeeperStoryRepair = "beekeeper_story_repair"
    /// Story log, the Smoker is repaired
    case beekeeperLogSmokerRepaired = "beekeeper_log_smoker_repaired"
    /// Story card: the first sting (after 10 bees caught by hand)
    case beekeeperStoryOuch = "beekeeper_story_ouch"
    /// Story card button: read the card
    case beekeeperStoryOk = "beekeeper_story_ok"
    /// Card title (all caps); after buying the meadow
    case beekeeperHiveTitleMeadow = "beekeeper_hive_title_meadow"
    /// Hive card row label (Garden group)
    case beekeeperHiveWood = "beekeeper_hive_wood"
    /// Hover on Wood; %@ = wood per second
    case beekeeperWoodPerSecFmt = "beekeeper_wood_per_sec_fmt"
    /// Wood hover; %@ = wood per second
    case beekeeperSourceCarpenterBeeFmt = "beekeeper_source_carpenter_bee_fmt"
    /// Honey hover; %@ = honey per second
    case beekeeperSourceMeadowFmt = "beekeeper_source_meadow_fmt"
    /// Growth hover; %@ = plant name, %@ = plants after the first, %@ = extra percent
    case beekeeperBoostPlantFmt = "beekeeper_boost_plant_fmt"
    /// Price part; %@ = amount
    case beekeeperCostWoodFmt = "beekeeper_cost_wood_fmt"
    /// Garden card: seeds of one kind in hand; %@ = the plant's seed name (lower case), %@ = how many
    case beekeeperGardenSeedsFmt = "beekeeper_garden_seeds_fmt"
    /// Garden card; %@ = percent each, %@ = what it adds to (lower case), %@ = percent now
    case beekeeperPlantBonusFmt = "beekeeper_plant_bonus_fmt"
    /// What a plant's bonus adds to (lower case)
    case beekeeperBonusHoney = "beekeeper_bonus_honey"
    /// What a plant's bonus adds to (lower case)
    case beekeeperBonusWax = "beekeeper_bonus_wax"
    /// What a plant's bonus adds to (lower case)
    case beekeeperBonusWood = "beekeeper_bonus_wood"
    /// What a plant's bonus adds to (lower case)
    case beekeeperBonusPropolis = "beekeeper_bonus_propolis"
    /// The Workbench, after a candle's price; %@ = candles one craft makes
    case beekeeperMakesFmt = "beekeeper_makes_fmt"
    /// Shop upgrade name
    case beekeeperUpgradeWoodenFrames = "beekeeper_upgrade_wooden_frames"
    /// Shop upgrade description; %@ = percent less
    case beekeeperUpgradeWoodenFramesBlurb = "beekeeper_upgrade_wooden_frames_blurb"
    /// Shop upgrade name
    case beekeeperUpgradeCandleMolds = "beekeeper_upgrade_candle_molds"
    /// Shop upgrade description; %@ = candles one craft makes
    case beekeeperUpgradeCandleMoldsBlurb = "beekeeper_upgrade_candle_molds_blurb"
    /// Shop upgrade name
    case beekeeperUpgradeDippingRack = "beekeeper_upgrade_dipping_rack"
    /// Shop upgrade description; %@ = percent less
    case beekeeperUpgradeDippingRackBlurb = "beekeeper_upgrade_dipping_rack_blurb"
    /// Shop upgrade name
    case beekeeperUpgradeBeeHotel = "beekeeper_upgrade_bee_hotel"
    /// Shop upgrade description; %@ = rough time between gifts
    case beekeeperUpgradeBeeHotelBlurb = "beekeeper_upgrade_bee_hotel_blurb"
    /// Story log
    case beekeeperLogWoodenFramesBought = "beekeeper_log_wooden_frames_bought"
    /// Story log
    case beekeeperLogCandleMoldsBought = "beekeeper_log_candle_molds_bought"
    /// Story log
    case beekeeperLogDippingRackBought = "beekeeper_log_dipping_rack_bought"
    /// Story log
    case beekeeperLogBeeHotelBought = "beekeeper_log_bee_hotel_bought"
    /// Story log; %@ = how many seeds
    case beekeeperLogSeedsGivenBatchFmt = "beekeeper_log_seeds_given_batch_fmt"
    /// Story log; %@ = the plant's seed name (lower case)
    case beekeeperLogSeedJoinsRollFmt = "beekeeper_log_seed_joins_roll_fmt"
    /// Story log
    case beekeeperLogCarpenterBee = "beekeeper_log_carpenter_bee"
    /// Story log
    case beekeeperLogMeadow = "beekeeper_log_meadow"
    /// Story log; %@ = bee name (lower case), %@ = the gift
    case beekeeperLogRareBeeArrivesFmt = "beekeeper_log_rare_bee_arrives_fmt"
    /// Story log; %@ = bee name (lower case), %@ = the gift
    case beekeeperLogHotelGiftFmt = "beekeeper_log_hotel_gift_fmt"
    /// Story log on reopening the app; %@ = the gifts
    case beekeeperLogWelcomeBackHotelFmt = "beekeeper_log_welcome_back_hotel_fmt"
    /// Story log on reopening the app; %@ = wood
    case beekeeperLogWelcomeBackWoodFmt = "beekeeper_log_welcome_back_wood_fmt"
    /// A gift; %@ = the plant's seed name (lower case)
    case beekeeperGiftSeedOneFmt = "beekeeper_gift_seed_one_fmt"
    /// A gift: one seed
    case beekeeperGiftSeedOne = "beekeeper_gift_seed_one"
    /// A gift; %@ = how many seeds
    case beekeeperGiftSeedsFmt = "beekeeper_gift_seeds_fmt"
    /// A gift: one herb
    case beekeeperGiftHerbOne = "beekeeper_gift_herb_one"
    /// A gift; %@ = how many herbs
    case beekeeperGiftHerbsFmt = "beekeeper_gift_herbs_fmt"
    /// A gift; %@ = how much propolis
    case beekeeperGiftPropolisFmt = "beekeeper_gift_propolis_fmt"
    /// Joins the last two things in a list (spaces kept)
    case beekeeperListAnd = "beekeeper_list_and"
    /// Hive card: the meadow offer
    case beekeeperMeadowName = "beekeeper_meadow_name"
    /// Hive card: the meadow's price; %@ = wildflowers growing, %@ = needed, %@ = clover growing, %@ = needed
    case beekeeperMeadowNeedFmt = "beekeeper_meadow_need_fmt"
    /// Hive card; %@ = honey a second, %@ = honey room, %@ = wax room
    case beekeeperMeadowBlurbFmt = "beekeeper_meadow_blurb_fmt"
    /// Hive card button: buy the meadow
    case beekeeperMeadowButton = "beekeeper_meadow_button"
    /// Notebook tab: notes on the specialties
    case beekeeperTabNotes = "beekeeper_tab_notes"
    /// Notebook tab: every bee in the hive
    case beekeeperTabBees = "beekeeper_tab_bees"
    /// A bee, lower case
    case beekeeperBeeNameHoneybees = "beekeeper_bee_name_honeybees"
    /// A bee, lower case
    case beekeeperBeeNameQueen = "beekeeper_bee_name_queen"
    /// A bee, lower case
    case beekeeperBeeNameCarpenter = "beekeeper_bee_name_carpenter"
    /// A bee, lower case
    case beekeeperBeeNameMason = "beekeeper_bee_name_mason"
    /// A bee, lower case
    case beekeeperBeeNameLeafcutter = "beekeeper_bee_name_leafcutter"
    /// A bee, lower case
    case beekeeperBeeNameWoolCarder = "beekeeper_bee_name_wool_carder"
    /// Bees tab: what it does in the game
    case beekeeperBeeDoesHoneybees = "beekeeper_bee_does_honeybees"
    /// Bees tab: what it does in the game
    case beekeeperBeeDoesQueen = "beekeeper_bee_does_queen"
    /// Bees tab: what it does in the game
    case beekeeperBeeDoesCarpenter = "beekeeper_bee_does_carpenter"
    /// Bees tab: what it does in the game
    case beekeeperBeeDoesMason = "beekeeper_bee_does_mason"
    /// Bees tab: what it does in the game
    case beekeeperBeeDoesLeafcutter = "beekeeper_bee_does_leafcutter"
    /// Bees tab: what it does in the game
    case beekeeperBeeDoesWoolCarder = "beekeeper_bee_does_wool_carder"
    /// Bees tab: a short true fact
    case beekeeperBeeFactHoneybees1 = "beekeeper_bee_fact_honeybees_1"
    /// Bees tab: a short true fact
    case beekeeperBeeFactQueen1 = "beekeeper_bee_fact_queen_1"
    /// Bees tab: a short true fact
    case beekeeperBeeFactCarpenter1 = "beekeeper_bee_fact_carpenter_1"
    /// Bees tab: a short true fact
    case beekeeperBeeFactMason1 = "beekeeper_bee_fact_mason_1"
    /// Bees tab: a short true fact
    case beekeeperBeeFactLeafcutter1 = "beekeeper_bee_fact_leafcutter_1"
    /// Bees tab: a short true fact
    case beekeeperBeeFactWoolCarder1 = "beekeeper_bee_fact_wool_carder_1"
    /// Help heading
    case helpBeekeeperMeadowTitle = "help_beekeeper_meadow_title"
    /// Help body
    case helpBeekeeperMeadow = "help_beekeeper_meadow"
    /// Story log, one clay jar; %@ = beeswax candles given
    case beekeeperLogTradeHippiesOneFmt = "beekeeper_log_trade_hippies_one_fmt"
    /// Story card: a seed of a kind never planted; %@ = the plant's seed name (lower case)
    case beekeeperStorySeedFmt = "beekeeper_story_seed_fmt"
    /// Bee Herb buff: Catch Bee and the Smoker are x3 for a short while
    case beekeeperHerbQuickFingers = "beekeeper_herb_quick_fingers"
    /// Story log, a herb rolled Quick Fingers; %@ = how strong clicks are in percent (300), %@ = seconds it burns
    case beekeeperLogHerbQuickFingersFmt = "beekeeper_log_herb_quick_fingers_fmt"
    /// Bloom calendar: a flower's name, lower case
    case beekeeperBloomCrocus = "beekeeper_bloom_crocus"
    /// Bloom calendar: a flower's name, lower case (the clover in bloom, not a seed)
    case beekeeperBloomClover = "beekeeper_bloom_clover"
    /// Bloom calendar: a flower's name, lower case
    case beekeeperBloomLinden = "beekeeper_bloom_linden"
    /// Bloom calendar: a flower's name, lower case
    case beekeeperBloomGoldenrod = "beekeeper_bloom_goldenrod"
    /// Bloom calendar: the half-day winter, lower case
    case beekeeperBloomWinter = "beekeeper_bloom_winter"
    /// Welcome-back list item: a bloom with its article
    case beekeeperBloomTheCrocus = "beekeeper_bloom_the_crocus"
    /// Welcome-back list item: a bloom with its article
    case beekeeperBloomTheClover = "beekeeper_bloom_the_clover"
    /// Welcome-back list item: a bloom with its article
    case beekeeperBloomTheLinden = "beekeeper_bloom_the_linden"
    /// Welcome-back list item: a bloom with its article
    case beekeeperBloomTheGoldenrod = "beekeeper_bloom_the_goldenrod"
    /// Welcome-back list item: winter with its article
    case beekeeperBloomTheWinter = "beekeeper_bloom_the_winter"
    /// Garden card; %@ = the bloom (lower case), %@ = time left ("9 h", "40 min")
    case beekeeperBloomLineFmt = "beekeeper_bloom_line_fmt"
    /// Garden card in winter; %@ = time left ("5 h")
    case beekeeperBloomWinterLineFmt = "beekeeper_bloom_winter_line_fmt"
    /// Garden bloom hover, crocus, the hive has nursing (a willow)
    case beekeeperBloomTipCrocus = "beekeeper_bloom_tip_crocus"
    /// Garden bloom hover, crocus, no nursing yet
    case beekeeperBloomTipCrocusNone = "beekeeper_bloom_tip_crocus_none"
    /// Garden bloom hover, clover, the hive has foraging
    case beekeeperBloomTipClover = "beekeeper_bloom_tip_clover"
    /// Garden bloom hover, clover, no foraging yet
    case beekeeperBloomTipCloverNone = "beekeeper_bloom_tip_clover_none"
    /// Garden bloom hover, linden, the hive has guarding; %@ = guarding's extra honey now, in percent (50)
    case beekeeperBloomTipLindenFmt = "beekeeper_bloom_tip_linden_fmt"
    /// Garden bloom hover, linden, no guarding yet
    case beekeeperBloomTipLindenNone = "beekeeper_bloom_tip_linden_none"
    /// Garden bloom hover, goldenrod, the hive has resin
    case beekeeperBloomTipGoldenrod = "beekeeper_bloom_tip_goldenrod"
    /// Garden bloom hover, goldenrod, no resin yet
    case beekeeperBloomTipGoldenrodNone = "beekeeper_bloom_tip_goldenrod_none"
    /// Garden bloom hover, winter; %@ = how much slower honey comes, in percent (25)
    case beekeeperBloomTipWinterFmt = "beekeeper_bloom_tip_winter_fmt"
    /// Garden bloom hover, last line; %@ = the next bloom (lower case)
    case beekeeperBloomTipNextFmt = "beekeeper_bloom_tip_next_fmt"
    /// Growth hover; %@ = the bloom (capitalised), %@ = the specialty it favours, %@ = how much harder (2)
    case beekeeperBoostBloomFmt = "beekeeper_boost_bloom_fmt"
    /// Honey hover in winter; %@ = the honey factor (0.75)
    case beekeeperBoostWinterFmt = "beekeeper_boost_winter_fmt"
    /// Story log: the first plant starts the bloom calendar
    case beekeeperLogCalendarStarted = "beekeeper_log_calendar_started"
    /// Story log: crocus again, after winter
    case beekeeperLogBloomCrocus = "beekeeper_log_bloom_crocus"
    /// Story log: the clover bloom (not a seed or a new plant)
    case beekeeperLogBloomClover = "beekeeper_log_bloom_clover"
    /// Story log
    case beekeeperLogBloomLinden = "beekeeper_log_bloom_linden"
    /// Story log
    case beekeeperLogBloomGoldenrod = "beekeeper_log_bloom_goldenrod"
    /// Story log: winter begins
    case beekeeperLogBloomWinter = "beekeeper_log_bloom_winter"
    /// Story log on reopening the app, one bloom came out; %@ = the bloom with its article
    case beekeeperLogWelcomeBackBloomOneFmt = "beekeeper_log_welcome_back_bloom_one_fmt"
    /// Story log on reopening the app, winter came
    case beekeeperLogWelcomeBackWinterOne = "beekeeper_log_welcome_back_winter_one"
    /// Story log on reopening the app; %@ = the blooms that came and went, %@ = the bloom out now (with articles)
    case beekeeperLogWelcomeBackBloomsFmt = "beekeeper_log_welcome_back_blooms_fmt"
    /// Story log on reopening the app, and it is winter now; %@ = the blooms that came and went
    case beekeeperLogWelcomeBackBloomsWinterFmt = "beekeeper_log_welcome_back_blooms_winter_fmt"
    /// Story log on reopening the app, a winter among the blooms; %@ = what came and went, %@ = the bloom out now (with articles)
    case beekeeperLogWelcomeBackSeasonsFmt = "beekeeper_log_welcome_back_seasons_fmt"
    /// Story card: the opening of a new game (Bee's words)
    case beekeeperStoryOpening = "beekeeper_story_opening"
    /// Story card button on the opening card
    case beekeeperStoryLookAround = "beekeeper_story_look_around"
    /// Hive card row label
    case beekeeperHiveClayJars = "beekeeper_hive_clay_jars"
    /// Hive card row label
    case beekeeperHivePottedHoney = "beekeeper_hive_potted_honey"
    /// Hive card button: honey + a clay jar make potted honey
    case beekeeperPotHoney = "beekeeper_pot_honey"
    /// Hover on the Pot honey button; %@ = honey one pot takes
    case beekeeperPotHoneyTipFmt = "beekeeper_pot_honey_tip_fmt"
    /// Story log, the first potted honey
    case beekeeperLogHoneyPotted = "beekeeper_log_honey_potted"
    /// The bear's button: sell one potted honey
    case beekeeperSellPotted = "beekeeper_sell_potted"
    /// The bear's button: sell every potted honey
    case beekeeperSellAllPotted = "beekeeper_sell_all_potted"
    /// Under the bear's potted-honey buttons; %@ = Beebits for one potted honey
    case beekeeperPottedRateFmt = "beekeeper_potted_rate_fmt"
    /// Story log; %@ = bear name, %@ = Beebits got, %@ = potted honey given
    case beekeeperLogPottedSaleFmt = "beekeeper_log_potted_sale_fmt"
    /// The Hippies' button: one trade; %@ = beeswax candles for one clay jar
    case beekeeperTradeJarFmt = "beekeeper_trade_jar_fmt"
    /// Hover on the Clay jars row; %@ = jars a new game starts with, %@ = honey one jar pots
    case beekeeperClayJarsTipFmt = "beekeeper_clay_jars_tip_fmt"
    /// Hover on the Herbs row
    case beekeeperHerbsTip = "beekeeper_herbs_tip"
    /// Hover on the Beebits row, first line (then one line per source)
    case beekeeperBeebitsTip = "beekeeper_beebits_tip"
    /// Beebits hover line; %@ = honey in one trade, %@ = Beebits for it
    case beekeeperBeebitsSourcePlainFmt = "beekeeper_beebits_source_plain_fmt"
    /// Beebits hover line under the trade agreement; %@ = honey in one trade, %@ = Beebits for it
    case beekeeperBeebitsSourceAgreementFmt = "beekeeper_beebits_source_agreement_fmt"
    /// Beebits hover line; %@ = Beebits for one potted honey
    case beekeeperBeebitsSourcePottedFmt = "beekeeper_beebits_source_potted_fmt"
    /// Hover on a burning Good Deals candle; %@ = extra Beebits in percent
    case beekeeperHerbTradesTipFmt = "beekeeper_herb_trades_tip_fmt"
    /// Post-game action button that opens Manage Decks (WoW first; Mac/Windows/iOS/Android later)
    case changeDeck = "change_deck"
}
