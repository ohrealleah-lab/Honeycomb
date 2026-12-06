-- The Honeycomb window: a standard WoW frame with the app's felt inside (Felt Green, or
-- the Background chosen in Options), the rules bar on top, your hand on the left (2-2-1,
-- like the app), the 3x3 board in the middle and the opponent's hand on the right. Play
-- a card by clicking it then a cell, or by dragging it onto the board.
--
-- This file runs the match's pacing the way HoneycombViewModel.swift does: the deal,
-- Nectar Exchange's trade, the opponent's 2.5 s pause, Capped Brood reveals and Swarm
-- to the Death restarts, with the same delays.
local _, ns = ...
local L, Board, Match, AIRunner, CardView, Profile, Sound, Rules, Banner, RulesPanel, Session, DecksWindow =
    ns.L, ns.Board, ns.Match, ns.AIRunner, ns.CardView, ns.Profile, ns.Sound, ns.Rules, ns.Banner, ns.RulesPanel,
    ns.Session, ns.DecksWindow
local Stats, Catalog, MatchBanners, OptionsPanel, StatsWindow, AI =
    ns.Stats, ns.BannerCatalog, ns.MatchBanners, ns.OptionsPanel, ns.StatsWindow, ns.AI
local PLAYER, OPPONENT = Board.PLAYER, Board.OPPONENT

local UI = {}
ns.UI = UI

-- Layout (WoW UI units). Cards keep the app's 128:181 shape.
local CARD_W, CARD_H = 72, 102
local BOARD_GAP, HAND_GAP = 8, 4
local MARGIN, COL_GAP = 16, 20
local HEADER_H, FOOTER_H = 64, 44
local HAND_W = 2 * CARD_W + HAND_GAP
local BOARD_W = 3 * CARD_W + 2 * BOARD_GAP
local BOARD_H = 3 * CARD_H + 2 * BOARD_GAP
local CONTENT_W = 2 * MARGIN + 2 * HAND_W + 2 * COL_GAP + BOARD_W
local CONTENT_H = HEADER_H + BOARD_H + FOOTER_H
local HAND_LEFT = MARGIN
local BOARD_LEFT = MARGIN + HAND_W + COL_GAP
local OPP_LEFT = BOARD_LEFT + BOARD_W + COL_GAP
local RULES_BAR_H = 22
local RULES_BAR_PAD = 16                       -- space each side of the rules text
local RULES_BAR_MAX_W = CONTENT_W - 2 * MARGIN -- stops at the old edge-to-edge width

-- The app's timings (seconds).
local T = {
    opponentMove = 2.5,      -- pause before the opponent's move
    dealStagger = 0.4,       -- one card turns over every 0.4 s
    swapPostDeal = 0.2,      -- Nectar Exchange starts this long after the deal
    swapLift = 0.5, swapFlight = 0.8, swapLand = 0.4, swapHold = 0.3,
    revealWait = 1.0,        -- Capped Brood: wait before a card turns over
    bannerPause = 1.44,      -- hold on a banner before the captures it announces
    suddenDeath = 2.5,       -- pause on "Draw" before Swarm to the Death restarts
}
UI.TIMING = T

local frame, content
local felt                   -- the background colour (Options > Background)
local vignette               -- Felt Vignette: soft dark edges over the felt
local feltPictures           -- a WoW picture over the felt (Options > Look > Picture, feature 16)
local windowBacking = {}     -- the WoW frame's own dark fill, hidden for Transparent felt
local cells, playerCards, opponentCards = {}, {}, {}
local ghost, statusText, playerLabel, opponentLabel, mainButton, rulesButton, rulesBar
local flyers = {}
local selected, dragging, justDragged = nil, nil, false
local busy = false           -- an animation sequence is running: no moves
local stealing = false       -- choosing a card to steal after a win
local postGame, stealStrip, decksButton
local boardBee               -- the faint bee behind the board (Hide the Bee)
local POST_GAME_DELAY = 1.5  -- the app shows the after-match box 1.5 s after the result
local POST_GAME_H = 190      -- the result box's height without the Change Deck row
local postGameWanted = false -- the result box is due (it waits while a banner is up)
local swapping = nil         -- the two cards Nectar Exchange is trading (highlighted)
local flying = nil           -- {player = slot, opponent = slot}: hidden while their copies glide
local shown = {}             -- what each board cell shows, so owner changes can flip
local revealed = {}          -- hand cards that have turned face up after the deal
local heldOwners = nil       -- captured cells still showing their old owner (banner pause)
local holdBoard = false      -- the board isn't redrawn until a pending reveal commits
local pointHighlight = nil   -- Honey Mode: {cell, dirs} stats that just captured, in gold
local hintButton, undoButton, rematchButton, statsButton
local undoStack = {}         -- snapshots from before each of your moves this round
local lastPlayerMove, pendingUndoRepeat = nil, nil
local hintRunner = AIRunner.new()
local hintCache, hintShown, hintRequested = nil, nil, false
local hintUses = 0
local turnToken = 0          -- changes whenever the position changes (hints go stale)
local idleToken = 0
local streak = { rematchWins = 0, rematchLosses = 0, sameDifficulty = 0, lastDifficulty = nil }
local loadingShown = false
local IDLE_DELAY = 60        -- the app's idle nudge after a minute without a move
local HINT_TIME = 2.0        -- a hint stays highlighted for 2 seconds
local HONEY_HIGHLIGHT = 0.5  -- Honey Mode: capturing stats glow gold this long first

local function match() return UI.match end
-- Before a match both hands show five card backs, like the app.
local PLACEHOLDER = {}
local function opponentName(m) return L.difficultyNames[(m and m.difficulty) or Profile.options().difficulty] end

-- Hand slot k's offset from the hand column's top-left (2 on top, 2 below, 1 centered).
local function handOffset(k)
    local col = (k - 1) % 2
    local row = math.floor((k - 1) / 2)
    if k == 5 then return (CARD_W + HAND_GAP) / 2, -2 * (CARD_H + HAND_GAP) end
    return col * (CARD_W + HAND_GAP), -row * (CARD_H + HAND_GAP)
end

local function slotPoint(side, k)
    local dx, dy = handOffset(k)
    return (side == PLAYER and HAND_LEFT or OPP_LEFT) + dx, -HEADER_H + dy
end

-- Runs fn after `seconds`, but only if `m` is still the current match.
local function later(m, seconds, fn)
    C_Timer.After(seconds, function()
        if match() == m then fn() end
    end)
end

---------------------------------------------------------------------------
-- Rules bar (the app's "Rules:" box) and its hover explanations
---------------------------------------------------------------------------
local function rulesBarLines()
    local m = match()
    if m and m.state ~= "over" then
        if #m.ruleList == 0 then return { L.ruleLineNormal } end
        local lines = {}
        for _, r in ipairs(m.ruleList) do lines[#lines + 1] = Rules.line(r, m.adSuits) end
        return lines
    end
    local o = Profile.options()
    if o.forceNormalMode then return { L.ruleLineNormal } end
    if next(o.selectedRules) then
        local lines = {}
        for _, r in ipairs(Rules.ALL) do if o.selectedRules[r] then lines[#lines + 1] = Rules.name(r) end end
        return lines
    end
    return { L.ruleLineRoulette }
end

-- Puts `text` in the rules bar and sizes the box to fit it: text plus a little space each
-- side, never wider than the old edge-to-edge bar (longer text ends in "...").
local function setRulesText(text)
    local fs = rulesBar.text
    fs:SetWidth(0)   -- measure the text at its natural width
    fs:SetText(text)
    local textW = (fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth()) or fs:GetStringWidth() or 0
    local w = math.min(math.ceil(textW) + 2 * RULES_BAR_PAD, RULES_BAR_MAX_W)
    -- Only text too long for the full width is limited (and ends in "..."); otherwise the
    -- text keeps its natural width, so measuring at odd UI scales can't clip it (review 2, #4).
    if w == RULES_BAR_MAX_W then fs:SetWidth(w - 2 * RULES_BAR_PAD) end
    rulesBar:SetWidth(w)
end

local function showRulesTooltip(owner)
    local m = match()
    local o = Profile.options()
    local inMatch = m and m.state ~= "over"
    GameTooltip:SetOwner(owner, "ANCHOR_BOTTOM")
    GameTooltip:SetText(L.rulesBannerTitle, 1, 0.8, 0)
    local list, suits
    if inMatch then
        list, suits = m.ruleList, m.adSuits
    elseif not o.forceNormalMode and next(o.selectedRules) == nil then
        GameTooltip:AddLine(L.rouletteColonPrefix .. L.rulesRandomizedAtStart, 1, 1, 1, true)
        GameTooltip:Show()
        return
    else
        list = {}
        for _, r in ipairs(Rules.ALL) do if o.selectedRules[r] then list[#list + 1] = r end end
    end
    if #list == 0 then GameTooltip:AddLine(L.ruleLineNormal, 1, 1, 1) end
    for _, r in ipairs(list) do
        GameTooltip:AddLine(L.ruleNameColonFmt:format(Rules.name(r)) .. Rules.explanation(r, suits), 1, 1, 1, true)
    end
    GameTooltip:Show()
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------
function UI.refresh()
    if not frame then return end
    local m = match()
    local playing = m and m.state == "playing"

    local shownPlayerCells = 0
    for i = 1, 9 do
        local card = cells[i].card
        if not holdBoard then
            local data, owner, mod, fd
            if m then
                local d, o, _, md, f = Board.cell(m.board, i)
                data, owner, mod, fd = d or nil, o, md, f
                -- During a banner pause captured cards keep their old owner a moment.
                if heldOwners and heldOwners[i] then owner = heldOwners[i] end
            end
            local s = shown[i]
            if s and data and s.data == data and (s.owner ~= owner or s.fd ~= fd) then
                -- Same card, new owner (a capture) or turned over: flip it like the app.
                card:Flip(function()
                    card:SetCard(data, owner, fd, mod)
                    if pointHighlight and pointHighlight.cell == i then card:HighlightStats(pointHighlight.dirs) end
                end)
            elseif not (s and s.data == data and s.mod == mod) then
                card:CancelFlip()
                card:SetCard(data, owner, fd, mod)
            end
            -- Pollination/Smoked Out changed on a card already there: pulse it, like the app.
            if s and data and s.data == data and (s.mod or 0) ~= (mod or 0) then
                if s.owner ~= owner or s.fd ~= fd then
                    C_Timer.After(0.4, function() card:PulseModifier() end)   -- after the flip
                else
                    card:PulseModifier()
                end
            end
            shown[i] = data and { data = data, owner = owner, fd = fd, mod = mod } or nil
        end
        if shown[i] and shown[i].owner == PLAYER then shownPlayerCells = shownPlayerCells + 1 end
        card:HighlightStats(pointHighlight and pointHighlight.cell == i and pointHighlight.dirs or nil)
        card:SetRequired(stealing and m and Session.isStealEligible(m, i) or false, true)   -- yellow, like the Mac
        if hintShown and hintShown.cell == i then cells[i].hintRing:Show() else cells[i].hintRing:Hide() end
    end

    local pMandated = playing and m:mandated(PLAYER)
    local oMandated = playing and m:mandated(OPPONENT)
    -- After a win the opponent's cards are shown while the result box is due, including
    -- while stealing; closing the box with its X hides them again (like the app).
    local winReveal = postGameWanted and m and m.state == "over" and m.outcome == "win"
    -- After the match your hand shows the deck you started with (as in the app).
    local playerShown = m and (m.state == "over" and m.playerStartingDeck or m.playerHand)
    for k = 1, 5 do
        local pc, oc = playerCards[k], opponentCards[k]
        local p = playerShown and playerShown[k] or nil
        if m then
            pc:SetCard(p and p.data, PLAYER, p and m.state ~= "over" and not revealed[p])
        else
            pc:SetCard(PLACEHOLDER, PLAYER, true)
        end
        pc:SetSelected(selected == k)
        pc:SetRequired((p and pMandated == k) or (p and swapping and swapping[p])
            or (p and hintShown and hintShown.k == k) or false)
        if flying and flying.player == k then pc:SetAlpha(0)
        else pc:SetAlpha(dragging == k and 0.35 or 1) end
        local o = m and m.opponentHand[k] or nil
        local faceUp = o and (winReveal or (m:isOpponentCardVisible(o) and revealed[o]))
        if m then
            oc:SetCard(o and o.data, OPPONENT, not faceUp)
        else
            oc:SetCard(PLACEHOLDER, OPPONENT, true)
        end
        oc:SetAlpha((flying and flying.opponent == k) and 0 or 1)
        oc:SetRequired((o and oMandated == k) or (o and swapping and swapping[o]) or false)
    end

    setRulesText(L.rulesBannerTitle .. "  " .. table.concat(rulesBarLines(), "  \194\183  "))
    if stealing then stealStrip:Show() else stealStrip:Hide() end

    -- Toolbar: Hint is hidden against Killer Bee or with Hide Hint Button on.
    local settings = Profile.settings()
    local difficulty = (m and m.difficulty) or Profile.options().difficulty
    -- Hint and Undo are only there during a match; once it's over Rematch takes their place
    -- (like the app), so it's still there after the result box is closed.
    local over = m ~= nil and m.state == "over"
    local inMatch = m ~= nil and not over
    hintButton:SetShown(inMatch and difficulty ~= "ultraHard" and not settings.hideHintButton)
    undoButton:SetShown(inMatch)
    rematchButton:SetShown(over and Session.canRematch() and true or false)
    -- Manage Decks is for between matches, and not for No Stress Mode (which picks the deck
    -- itself), like the app.
    decksButton:SetShown(not (m and m.state ~= "over") and not settings.noStressMode)
    mainButton:SetText((not m and L.startMatch) or (over and L.newMatch) or L.toolbarQuitMatch)
    ns.Games.centerRow(UI.toolbar, 10)
    hintButton:SetEnabled(UI.hintsAvailable() and true or false)
    undoButton:SetEnabled(UI.canUndo() and true or false)

    if not m then
        playerLabel:SetText(Profile.rankName())
        opponentLabel:SetText(opponentName(nil))
        statusText:SetText(L.pressStart)
        return
    end
    -- Scores as shown (a capture held back for its banner isn't counted yet).
    local p, o = m:scores()
    if heldOwners then
        local onBoard = 0
        for i = 1, 9 do if Board.cell(m.board, i) then onBoard = onBoard + 1 end end
        p = shownPlayerCells + #m.playerHand
        o = (onBoard - shownPlayerCells) + #m.opponentHand
    end
    playerLabel:SetText(("%s  |cffffffff%d|r"):format(Profile.rankName(), p))
    opponentLabel:SetText(("%s  |cffffffff%d|r"):format(opponentName(m), o))
    if m.state == "over" then
        statusText:SetText(m.outcome == "win" and L.youWin or (m.outcome == "loss" and L.youLose or L.tie))
    elseif m.state == "suddenDeath" then
        statusText:SetText(L.drawSuddenDeathFmt:format(Rules.name("suddenDeath")))
    elseif m.turn == PLAYER then
        statusText:SetText(L.yourTurn)
    else
        statusText:SetText(L.opponentTurnFmt:format(opponentName(m)))
    end
end

---------------------------------------------------------------------------
-- Turns
---------------------------------------------------------------------------
local startOpponentTurn, continueTurn

---------------------------------------------------------------------------
-- Hint, Undo and the idle nudge
---------------------------------------------------------------------------
function UI.hintsAvailable()
    local m = match()
    return m and m.state == "playing" and m:isPlayerTurn() and not busy and #m.playerHand > 0
        and #Board.empties(m.board) > 0 and m.difficulty ~= "ultraHard"
        and not Profile.settings().hideHintButton
end

function UI.canUndo()
    local m = match()
    return m and m.state == "playing" and m:isPlayerTurn() and not busy and #undoStack > 0
end

local function clearHint()
    hintRunner.cancel()
    hintCache, hintShown, hintRequested = nil, nil, false
end

local function showHint(h, cell)
    local m = match()
    hintShown = { k = h, cell = cell }
    UI.refresh()
    local token = turnToken
    later(m, HINT_TIME, function()
        if turnToken == token then hintShown = nil; UI.refresh() end
    end)
end

-- The best move for you, searched like Killer Bee would (using only the opponent cards
-- you can see), spread over frames. Starts as soon as your turn begins.
local function searchHint(m)
    local token = turnToken
    local hands = m:eligible(PLAYER)
    local plDeck, oppDeck, unknown = {}, {}, 0
    for i, c in ipairs(m.playerHand) do plDeck[i] = c.data end
    for _, c in ipairs(m.opponentHand) do
        if m:isOpponentCardVisible(c) then oppDeck[#oppDeck + 1] = c.data else unknown = unknown + 1 end
    end
    local board, empties, rules = Board.copy(m.board), Board.empties(m.board), m.rules
    hintRunner.run(function()
        local h, cell = AI.computeHint(board, plDeck, oppDeck, unknown, hands, empties, rules)
        if not h then h, cell = hands[1], empties[1] end
        return h, cell
    end, 0, function(h, cell)
        if match() ~= m or turnToken ~= token then return end
        hintCache = { token = token, h = h, cell = cell }
        if hintRequested then
            hintRequested = false
            showHint(h, cell)
        end
    end, function() return hands[1], empties[1] end)
end

function UI.hint()
    local m = match()
    if not UI.hintsAvailable() then return end
    hintUses = hintUses + 1
    if hintUses == 3 then Banner.enqueue(Catalog.fire("gameplay_3_hints_used_in_one_match")) end
    if hintCache and hintCache.token == turnToken then
        showHint(hintCache.h, hintCache.cell)
    else
        hintRequested = true
        if not hintRunner.isRunning() then searchHint(m) end
    end
end

-- The idle nudge: a banner after a full minute of your turn with no move. Starting again
-- cancels the minute already counting. It only counts while Honeycomb is on screen
-- (coming back starts a fresh minute): a fight ending while the window was closed used
-- to start it anyway, and every fight added another nudge to the waiting banners, all
-- shown in a row when the window next opened (Leah, 2026-12-05).
local function startIdleMinute(m)
    idleToken = idleToken + 1
    if not (content and content:IsVisible()) then return end
    local mine = idleToken
    later(m, IDLE_DELAY, function()
        if idleToken == mine and content:IsVisible() and m.state == "playing" and m:isPlayerTurn() then
            Banner.enqueue(Catalog.fire("idle_action_no_action_taken_for_one_minute"))
        end
    end)
end

-- Your turn begins: get a hint ready and start the idle nudge's minute.
local function onPlayerTurnStart(m)
    m.stable = m:snapshot()   -- where a /reload or logout picks the match back up
    turnToken = turnToken + 1
    clearHint()
    if UI.hintsAvailable() then searchHint(m) end
    startIdleMinute(m)
end

-- Undo puts back the position before your last move (your move and the opponent's
-- answer both go away).
function UI.undo()
    local m = match()
    if not UI.canUndo() then return end
    local snap = table.remove(undoStack)
    AIRunner.cancel()
    m:restore(snap)
    Banner.clear()
    pointHighlight, heldOwners, holdBoard, selected = nil, nil, false, nil
    pendingUndoRepeat = lastPlayerMove
    Banner.enqueue(Catalog.fire("gameplay_undo_used_immediately_after_a_placement"))
    onPlayerTurnStart(m)
    UI.refresh()
end

---------------------------------------------------------------------------
-- After the match: the result box with New Game / Rematch / Steal a Card
---------------------------------------------------------------------------
local function showPostGame()
    local m = match()
    if not m or m.state ~= "over" then return end
    local title, lines = postGame.title, {}
    if m.outcome == "win" then
        title:SetText(m.hasStolen and L.cardAddedToBank or L.youWin)
        title:SetTextColor(1, 0.85, 0)
        -- A No Stress match collects no cards, so it says nothing about them (like the app).
        if m.noStress then
            lines = {}
        elseif Profile.isBankFull() then
            lines = { L.cardBankFullLine1, L.cardBankFullLine2 }
        elseif Session.hasObtainedAllOpponentCards() then
            lines = { L.obtainedAllCardsFmt:format(opponentName(m)) }
        elseif m.hasStolen then
            local left = Session.opponentCardsRemaining()
            lines = { L.rematchToTakeAnother, left == 1 and L.cardToSteal or L.cardsToStealFmt:format(left) }
        elseif Session.stealProtectionActive() and Session.hasStealableCard(m) then
            lines = { L.stealProtectionLine }
        end
    elseif m.outcome == "tie" then
        title:SetText(L.tie)
        title:SetTextColor(1, 0.85, 0)
    else
        title:SetText(L.notTodayPartner)
        title:SetTextColor(1, 0.85, 0)
    end
    ns.Celebrate.glow(postGame, m.outcome == "win")   -- a gold glow on wins, like the app
    if m.flavor then table.insert(lines, 1, m.flavor) end
    postGame.lines:SetText(table.concat(lines, "\n"))
    if Session.canRematch() then postGame.rematch:Show() else postGame.rematch:Hide() end
    if Session.canSteal(m) then postGame.steal:Show() else postGame.steal:Hide() end
    -- Change Deck only when your own deck will be used: No Stress Mode picks one at random
    -- (Leah). It follows the current setting, not the finished match's (review 2, #7).
    -- With it, the box is a row taller and the other buttons move up.
    local change = not Profile.settings().noStressMode
    postGame.changeDeck:SetShown(change)
    postGame.rematch:ClearAllPoints()
    postGame.rematch:SetPoint("BOTTOM", postGame, "BOTTOM", 0, change and 50 or 16)
    postGame:SetHeight(change and POST_GAME_H + 34 or POST_GAME_H)
    postGameWanted = true
    UI.updatePostGame()
    UI.refresh()   -- after a win the opponent's cards turn face up
end

-- Like the app, the result box shows only when no banner is up and you're not choosing
-- a card to steal; a banner that appears hides it until the banner is done. It also
-- waits while Manage Decks is open (Change Deck), coming back when that closes.
function UI.updatePostGame()
    if not postGame then return end
    local m = match()
    if postGameWanted and m and m.state == "over" and not stealing and not Banner.isShowing()
       and not DecksWindow.isOpen() then
        postGame:Show()
    else
        postGame:Hide()
    end
end

-- Manage Decks opened or closed: the result box waits while it's open, and when it
-- closes the box is rebuilt (Start Over or a new deck can change its message and Steal
-- button; review 2, #2).
function UI.onDecksShownChanged()
    local m = match()
    if postGameWanted and m and m.state == "over" and not DecksWindow.isOpen() then
        showPostGame()
    else
        UI.updatePostGame()
    end
end

-- The match is decided (settleMatch): statistics, flavor text, streak banners, then the
-- result box 1.5 s later.
local function finishMatch(m)
    busy = false
    clearHint()
    idleToken = idleToken + 1
    local p, o = m:scores()
    local f = Board.flags(m.board)
    local tokens = { OpponentName = opponentName(m) }
    Stats.recordGame(m.outcome, m.capturedThisMatch, f.samePlus, m.outcome == "win" and o == 0, m.difficulty, f.aceCaps)
    m.recorded = true
    m.flavor = MatchBanners.resultFlavor(m, p, o)
    if m.outcome == "win" then
        Sound.play("victory")
        local won = Stats.get().matchesWon
        local milestone = ({ [10] = "milestones_player_reaches_10_total_wins",
            [100] = "milestones_player_reaches_100_total_wins",
            [1000] = "milestones_player_reaches_1000_total_wins" })[won]
        if milestone then Banner.enqueue(Catalog.fire(milestone)) end
        Session.onWin(m)
        streak.rematchLosses = 0
        streak.rematchWins = streak.rematchWins + 1
        if streak.rematchWins == 3 then
            Banner.enqueue(Catalog.fire("gameplay_3_rematch_wins_in_a_row_against_the_same_opponent", tokens))
        end
    elseif m.outcome == "loss" then
        streak.rematchWins = 0
        streak.rematchLosses = streak.rematchLosses + 1
        if streak.rematchLosses == 3 then
            Banner.enqueue(Catalog.fire("gameplay_3_rematch_losses_in_a_row_against_the_same_opponent", tokens))
        end
    else
        streak.rematchWins, streak.rematchLosses = 0, 0
    end
    UI.refresh()
    later(m, POST_GAME_DELAY, showPostGame)
end

-- A match left before it ended (Quit, or a new match) counts as a loss.
local function recordAbandoned(m)
    if not m or m.recorded or (m.state ~= "playing" and m.state ~= "suddenDeath") then return end
    local f = Board.flags(m.board)
    Stats.recordGame("loss", m.capturedThisMatch, f.samePlus, false, nil, f.aceCaps)
    m.recorded = true
end

-- Steal mode: eligible cards get a yellow border; double-click one to take it.
local function startStealing()
    stealing = true
    UI.updatePostGame()
    UI.refresh()
end

local function stopStealing()
    stealing = false
    UI.refresh()
    showPostGame()
end

local function onCellDoubleClick(i)
    local m = match()
    if not stealing or not m or not Session.isStealEligible(m, i) then return end
    ns.Confirm.show("HONEYCOMB_CONFIRM_STEAL", { match = m, cell = i })
end

-- Swarm to the Death: show "Draw - Swarm to the Death!", then restart with the cards
-- each side owns.
local function suddenDeath(m)
    UI.refresh()
    later(m, T.suddenDeath, function()
        Banner.enqueue(Rules.name("suddenDeath") .. "!")
        Stats.add("suddenDeathCount")
        m:startSuddenDeath()
        undoStack = {}
        for _, c in ipairs(m.playerHand) do revealed[c] = true end
        for _, c in ipairs(m.opponentHand) do revealed[c] = true end
        busy = false
        if m.turn == PLAYER then onPlayerTurnStart(m) end
        UI.refresh()
        startOpponentTurn()
    end)
end

-- Board full under Capped Brood: the starting side's hidden cards turn over, then the
-- other side's, a second apart, then the match is decided.
local function endReveal(m)
    local first, second = m:endRevealGroups()
    later(m, T.revealWait, function()
        local function revealGroup(group)
            if #group == 0 then return end
            local flips = m:revealCells(group)
            UI.refresh()
            if #flips > 0 then Sound.play("snap") end
            local combo = MatchBanners.comboText(m.board)
            if combo then later(m, 0.5, function() Banner.enqueue(combo) end) end
        end
        revealGroup(first)
        later(m, T.revealWait, function()
            revealGroup(second)
            later(m, T.revealWait, function()
                if m:settle() == "suddenDeath" then suddenDeath(m) else finishMatch(m) end
            end)
        end)
    end)
end

-- Ends the turn once any Capped Brood reveal is done.
function continueTurn(m)
    local step = m:afterPlacement()
    if step == "next" then
        busy = false
        if m.turn == PLAYER then onPlayerTurnStart(m) end
        UI.refresh()
        startOpponentTurn()
    elseif step == "endReveal" then
        UI.refresh()
        endReveal(m)
    elseif step == "suddenDeath" then
        suddenDeath(m)
    else
        finishMatch(m)
    end
end

-- Capped Brood timers tick after each placement; a card whose time is up turns over a
-- second later, with its banner (and any combo) shown first, before the turn ends.
local function finishPlacement(m, cell)
    local due = m:tickCappedBrood(cell)
    if #due == 0 then
        continueTurn(m)
        return
    end
    later(m, T.revealWait, function()
        -- Reveal in the rules, but keep the board as it was until the banners have shown.
        holdBoard = true
        local allAttackers = {}
        for _, c in ipairs(due) do
            local owner = m:cellOwner(c)
            local _, attackers = m:revealCells({ c })
            for _, a in ipairs(attackers) do allAttackers[#allAttackers + 1] = a end
            local line = MatchBanners.swarmLine(m, owner)
            local combo = MatchBanners.comboText(m.board)
            Banner.enqueue(combo and (line .. " " .. combo) or line)
        end
        later(m, T.bannerPause, function()
            holdBoard = false
            UI.refresh()
            for _, c in ipairs(allAttackers) do cells[c].card:Pop() end
            Sound.play("snap")
            continueTurn(m)
        end)
    end)
end

-- After any card lands (either side), as in the app's applyPlacement: the card shows,
-- the capturing card pops; with Honey Mode its capturing stats glow gold for 0.5 s;
-- a banner (Symmetry!, Math Bee!, HIVE MIND...) holds the captures back 1.44 s; then the
-- captured cards flip and the snap sounds.
-- `before` holds each cell's owner from just before the move.
local function afterPlacement(m, cell, flips, before)
    busy = true
    turnToken = turnToken + 1
    clearHint()
    idleToken = idleToken + 1
    local data, owner = Board.cell(m.board, cell)
    local dirs, seen = {}, {}
    for dir = 1, 4 do
        local nb = Board.NEIGHBOR[cell][dir]
        if nb and not seen[nb] then
            for _, f in ipairs(flips) do
                if f == nb then dirs[#dirs + 1] = dir; seen[nb] = true; break end
            end
        end
    end
    local banner = MatchBanners.placementBanner(m, data, owner, flips, #dirs)
    if #flips > 0 then
        heldOwners = {}
        for _, f in ipairs(flips) do heldOwners[f] = heldOwners[f] or before[f] end
    end
    UI.refresh()
    if #flips > 0 then cells[cell].card:Pop() end

    local function commit()
        heldOwners = nil
        UI.refresh()
        Sound.play("snap")
        finishPlacement(m, cell)
    end
    local function stage()
        if banner and #flips > 0 then
            Banner.enqueue(banner)
            later(m, T.bannerPause, commit)
        else
            if banner then Banner.enqueue(banner) end
            commit()
        end
    end
    if Profile.settings().honeyMode and #dirs > 0 then
        pointHighlight = { cell = cell, dirs = dirs }
        UI.refresh()
        later(m, HONEY_HIGHLIGHT, function()
            pointHighlight = nil
            UI.refresh()
            stage()
        end)
    else
        stage()
    end
end

local function ownersNow(m)
    local t = {}
    for i = 1, 9 do t[i] = select(2, Board.cell(m.board, i)) end
    return t
end

function startOpponentTurn(minDelay)
    local m = match()
    if not m or m.state ~= "playing" or m.turn ~= OPPONENT then return end
    m.stable = m:snapshot()   -- where a /reload or logout picks the match back up
    AIRunner.start(m:aiRequest(), minDelay or T.opponentMove, function(h, cell)
        if match() ~= m or m.state ~= "playing" then return end
        -- About to place the last card while two ahead.
        local p, o = m:scores()
        if #Board.empties(m.board) == 1 and o - p == 2 then
            Banner.enqueue(Catalog.fire("gameplay_opponent_is_winning_by_two_cards_and_is_about_to_place_the",
                { OpponentName = opponentName(m) }))
        end
        local before = ownersNow(m)
        local flips = m:place(OPPONENT, h, cell)
        if flips then afterPlacement(m, cell, flips, before) end
    end)
end

---------------------------------------------------------------------------
-- Match start: deal, banner, Nectar Exchange
---------------------------------------------------------------------------

-- Deal: your cards turn over one by one, then any of the opponent's an Open rule shows.
-- Returns how long the deal takes (the app's dealFlipTotalDuration).
local function deal(m)
    local function turn(cards, side, card, delay)
        later(m, delay, function()
            for k = 1, 5 do
                if cards[k] == card then
                    local widget = side == PLAYER and playerCards[k] or opponentCards[k]
                    widget:Flip(function()
                        if match() ~= m then return end
                        revealed[card] = true
                        UI.refresh()
                    end)
                    return
                end
            end
            revealed[card] = true   -- already played or traded: just mark it
        end)
    end
    for i, c in ipairs(m.playerHand) do turn(m.playerHand, PLAYER, c, (i - 1) * T.dealStagger) end
    local anyOpen = false
    for i, c in ipairs(m.opponentHand) do
        if m:isOpponentCardVisible(c) then
            anyOpen = true
            turn(m.opponentHand, OPPONENT, c, (5 + i - 1) * T.dealStagger)
        end
    end
    return anyOpen and 4.0 or 2.0
end

-- A card shape gliding from one hand slot to the other (Nectar Exchange).
local function fly(flyer, data, owner, faceDown, fromX, fromY, toX, toY, duration)
    flyer:SetCard(data, owner, faceDown)
    flyer:ClearAllPoints()
    flyer:SetPoint("TOPLEFT", content, "TOPLEFT", fromX, fromY)
    flyer:Show()
    local t = 0
    flyer:SetScript("OnUpdate", function(self, elapsed)
        t = t + elapsed
        local f = math.min(t / duration, 1)
        f = f * f * (3 - 2 * f)   -- ease in and out
        self:ClearAllPoints()
        self:SetPoint("TOPLEFT", content, "TOPLEFT", fromX + (toX - fromX) * f, fromY + (toY - fromY) * f)
        if t >= duration then self:SetScript("OnUpdate", nil) end
    end)
end

-- Stops Nectar Exchange's glide: the copies go away and the real cards show again.
local function stopFlying()
    flying = nil
    for _, f in ipairs(flyers) do
        f:SetScript("OnUpdate", nil)
        f:Hide()
    end
end

-- Nectar Exchange: after the deal the two cards light up, lift (shuffle sound), glide
-- past each other, and land (snap). Then the first move: like the app, the opponent
-- starts thinking only once the trade is done, with the hand it actually holds.
local function playSwap(m, dealTime)
    local s = m.pendingSwap
    swapping = { [s.playerCard] = true, [s.opponentCard] = true }
    local start = dealTime + T.swapPostDeal
    later(m, start, function()
        Sound.play("shuffle")
        local pi, oi
        for k = 1, 5 do
            if m.playerHand[k] == s.playerCard then pi = k end
            if m.opponentHand[k] == s.opponentCard then oi = k end
        end
        if pi then playerCards[pi]:Pop() end
        if oi then opponentCards[oi]:Pop() end
        later(m, T.swapLift, function()
            if pi and oi then
                local px, py = slotPoint(PLAYER, pi)
                local ox, oy = slotPoint(OPPONENT, oi)
                flying = { player = pi, opponent = oi }
                UI.refresh()
                fly(flyers[1], s.playerCard.data, PLAYER, false, px, py, ox, oy, T.swapFlight)
                fly(flyers[2], s.opponentCard.data, OPPONENT, not m:isOpponentCardVisible(s.opponentCard),
                    ox, oy, px, py, T.swapFlight)
            end
            later(m, T.swapFlight, function()
                stopFlying()
                m:applySwap()
                revealed[s.opponentCard] = true   -- it's in your hand now, face up
                revealed[s.playerCard] = true
                UI.refresh()
                Sound.play("snap")
                later(m, T.swapLand + T.swapHold, function()
                    swapping = nil
                    busy = false
                    if m.turn == PLAYER then onPlayerTurnStart(m) end
                    UI.refresh()
                    startOpponentTurn(0)
                end)
            end)
        end)
    end)
end

local function startMatch(m, isRematch)
    recordAbandoned(match())
    AIRunner.cancel()
    clearHint()
    Banner.clear()
    selected, dragging, swapping, busy, stealing = nil, nil, nil, false, false
    heldOwners, holdBoard, pointHighlight = nil, false, nil
    undoStack, lastPlayerMove, pendingUndoRepeat, hintUses = {}, nil, nil, 0
    stopFlying()
    if not isRematch then streak.rematchWins, streak.rematchLosses = 0, 0 end
    postGameWanted = false
    if postGame then postGame:Hide() end
    revealed = {}
    UI.match = m
    Sound.play("shuffle")
    Banner.enqueue(MatchBanners.startBanner(m))
    -- Then, like the app: a welcome on the very first match (or the first after a stats
    -- reset), and a nod on the 5th rematch in a row against the same opponent.
    if Stats.get().gamesPlayed == 0 then
        Banner.enqueue(Catalog.fire("milestones_first_launch_ever"))
    end
    if not isRematch then
        streak.sameDifficulty, streak.lastDifficulty = 0, nil
    elseif m.difficulty == streak.lastDifficulty then
        streak.sameDifficulty = streak.sameDifficulty + 1
    else
        streak.lastDifficulty, streak.sameDifficulty = m.difficulty, 1
    end
    if streak.sameDifficulty == 5 then
        Banner.enqueue(Catalog.fire("gameplay_player_plays_against_the_same_ai_difficulty_5_times_in_a_row"))
    end
    UI.refresh()
    local dealTime = deal(m)
    if m.pendingSwap then
        busy = true
        playSwap(m, dealTime)   -- the first move waits for the trade
        UI.refresh()
        return
    end
    if m.turn == PLAYER then onPlayerTurnStart(m) end
    UI.refresh()
    startOpponentTurn(T.opponentMove)
end

-- A match saved at logout or /reload comes back (Game/Resume.lua): the position at the
-- start of that turn, cards face up, and whoever's turn it was carries on.
function UI.resumeMatch(m)
    AIRunner.cancel()
    clearHint()
    Banner.clear()
    selected, dragging, swapping, busy, stealing = nil, nil, nil, false, false
    heldOwners, holdBoard, pointHighlight = nil, false, nil
    undoStack, lastPlayerMove, pendingUndoRepeat, hintUses = {}, nil, nil, 0
    stopFlying()
    postGameWanted = false
    if postGame then postGame:Hide() end
    revealed = {}
    for _, c in ipairs(m.playerHand) do revealed[c] = true end
    for _, c in ipairs(m.opponentHand) do revealed[c] = true end
    shown = {}
    UI.match = m
    if m.turn == PLAYER then onPlayerTurnStart(m) end
    UI.refresh()
    startOpponentTurn(T.opponentMove)
end

function UI.newMatch()
    if RulesPanel.isOpen() then return end
    startMatch(Session.newMatch())
end

-- The same opponent cards and rules again (whoever didn't start last time starts).
function UI.rematch()
    if RulesPanel.isOpen() then return end
    startMatch(Session.rematch(), true)
end

-- Quit Match (after confirming): the match counts as a loss and the board clears.
function UI.quitMatch()
    local m = match()
    if not m then return end
    recordAbandoned(m)
    AIRunner.cancel()
    clearHint()
    Banner.clear()
    idleToken = idleToken + 1
    busy, stealing, heldOwners, holdBoard, pointHighlight, swapping = false, false, nil, false, nil, nil
    stopFlying()
    postGameWanted = false
    if postGame then postGame:Hide() end
    UI.match = nil
    UI.refresh()
end

-- The toolbar's main button: Start Match / Quit Match (asks first) / New Match.
local function onMainButton()
    local m = match()
    if m and (m.state == "playing" or m.state == "suddenDeath") then
        ns.Confirm.show("HONEYCOMB_QUIT_MATCH")
    else
        UI.newMatch()
    end
end

---------------------------------------------------------------------------
-- Your moves
---------------------------------------------------------------------------
local function playerPlay(k, cell)
    local m = match()
    if busy or not m or not m:isPlayerTurn() then return end
    local card = m.playerHand[k]
    local snap = m:snapshot()
    local before = ownersNow(m)
    local flips = m:place(PLAYER, k, cell)
    if not flips then return end
    undoStack[#undoStack + 1] = snap
    -- Undid, thought about it, and made the very same move again.
    if pendingUndoRepeat and pendingUndoRepeat.id == card.data.id and pendingUndoRepeat.cell == cell then
        Banner.enqueue(Catalog.fire("gameplay_player_uses_undo_thinks_about_it_and_then_makes_the_exact"))
    end
    pendingUndoRepeat = nil
    lastPlayerMove = { id = card.data.id, cell = cell }
    selected = nil
    afterPlacement(m, cell, flips, before)
end

-- Only face-up cards you're allowed to play, on your turn, with nothing animating.
local function canPlay(m, k)
    if busy or RulesPanel.isOpen() then return false end
    local card = m and m.playerHand[k]
    if not card or not revealed[card] or not m:isPlayerTurn() then return false end
    local mandated = m:mandated(PLAYER)
    return mandated == nil or mandated == k
end

-- With Manually Dismiss Banners on, clicking a card or the board dismisses a banner.
local function dismissBannerOnClick()
    if Banner.manual and Banner.isShowing() then Banner.dismiss() end
end

local function onHandClick(k)
    dismissBannerOnClick()
    if justDragged then return end
    local m = match()
    if not canPlay(m, k) then return end
    selected = k
    UI.refresh()
end

local function onCellClick(i)
    dismissBannerOnClick()
    local m = match()
    if selected and canPlay(m, selected) and not Board.cell(m.board, i) then
        playerPlay(selected, i)
    end
end

---------------------------------------------------------------------------
-- Dragging a hand card onto the board
---------------------------------------------------------------------------
local function moveGhostToCursor()
    local x, y = GetCursorPosition()
    local s = ghost:GetEffectiveScale()
    ghost:ClearAllPoints()
    ghost:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / s, y / s)
end

local function onDragStart(k)
    local m = match()
    if not canPlay(m, k) then return end
    dragging = k
    selected = nil
    ghost:SetScale(content:GetEffectiveScale() / UIParent:GetEffectiveScale())
    ghost:SetCard(m.playerHand[k].data, PLAYER, false)
    moveGhostToCursor()
    ghost:Show()
    UI.refresh()
end

local function onDragStop()
    local k = dragging
    if not k then return end
    dragging = nil
    ghost:Hide()
    -- Some clients also send a click when the drag ends; ignore it for this frame.
    justDragged = true
    C_Timer.After(0, function() justDragged = false end)
    local target
    for i = 1, 9 do
        if cells[i]:IsMouseOver() then target = i break end
    end
    local m = match()
    if target and m and not Board.cell(m.board, target) then
        playerPlay(k, target)
    end
    UI.refresh()
end

---------------------------------------------------------------------------
-- Building the window
---------------------------------------------------------------------------
-- The felt, the vignette over it, and the window's dark fill (hidden for Transparent).
local function createBackground()
    -- The stage: the inside of the window, shared by every game (Games.lua). The felt,
    -- vignette and Options live here; each game's panel sits on top.
    UI.stage = CreateFrame("Frame", nil, frame)
    UI.stage:SetPoint("TOPLEFT", 6, -26)
    UI.stage:SetPoint("BOTTOMRIGHT", -6, 6)
    felt = UI.stage:CreateTexture(nil, "BACKGROUND", nil, -1)
    felt:SetAllPoints()
    feltPictures = ns.Felt.pictureTextures(UI.stage, "BACKGROUND", -1)
    -- The app's GameWatermarkView for Solitaire and Beecell: the faint bee on the table,
    -- above the felt and under the vignette, like the Mac. Each game sets its size and
    -- place (its `bee` in Games.lua); Honeycomb keeps its own bee behind its board.
    UI.tableBee = UI.stage:CreateTexture(nil, "BACKGROUND", nil, 0)
    UI.tableBee:SetTexture(CardView.MEDIA .. "board_bee.tga")
    UI.tableBee:SetAlpha(0.15)
    UI.tableBee:Hide()
    -- The app's FeltVignetteView: just above the felt, under the board bee, slots and cards.
    vignette = UI.stage:CreateTexture(nil, "BACKGROUND", nil, 1)
    vignette:SetAllPoints()
    vignette:SetTexture(CardView.MEDIA .. "felt_vignette.tga")
    -- The frame template's dark fill behind the felt (from BasicFrameTemplateWithInset):
    -- the frame's own Bg and the inner marble panel with its thin inner line. Retail keeps
    -- that panel in a child frame (Inset); Forever puts its picture and lines straight on
    -- the window (InsetBg, InsetBorder...), as Leah's in-game check showed. Each piece is
    -- looked up, so a client without one still works. The outer border and title bar stay.
    local function backing(key)
        local r = rawget(frame, key) or _G["HoneycombFrame" .. key]
        if type(r) == "table" and r.SetShown then windowBacking[#windowBacking + 1] = r end
    end
    for _, key in ipairs({ "Bg", "Inset", "InsetBg", "InsetBorderTopLeft", "InsetBorderTopRight",
                           "InsetBorderBottomLeft", "InsetBorderBottomRight", "InsetBorderTop",
                           "InsetBorderBottom", "InsetBorderLeft", "InsetBorderRight" }) do
        backing(key)
    end
end

local function createRulesBar()
    -- Rules bar: a centred dark box with round corners, one line, just wide enough for the
    -- match's rules (sized in setRulesText); hover for explanations. Like the app's box,
    -- which hugs its text, but on one line so the board doesn't move down (Leah).
    rulesBar = CreateFrame("Frame", nil, content)
    rulesBar:SetPoint("TOP", content, "TOP", 0, -6)
    rulesBar:SetSize(RULES_BAR_MAX_W, RULES_BAR_H)
    rulesBar:EnableMouse(true)
    -- Three pieces of the rounded box picture: round ends and a stretchy middle.
    local function boxPiece(l, r)
        local t = rulesBar:CreateTexture(nil, "BACKGROUND")
        t:SetTexture(CardView.MEDIA .. "rules_box.tga")
        t:SetTexCoord(l, r, 0, 1)
        t:SetVertexColor(0, 0, 0, 0.75)
        return t
    end
    local leftEnd, middle, rightEnd = boxPiece(0, 0.25), boxPiece(0.25, 0.75), boxPiece(0.75, 1)
    local capW = RULES_BAR_H / 2   -- a quarter of the 64 x 32 picture, at the bar's height
    leftEnd:SetPoint("TOPLEFT"); leftEnd:SetPoint("BOTTOMLEFT"); leftEnd:SetWidth(capW)
    rightEnd:SetPoint("TOPRIGHT"); rightEnd:SetPoint("BOTTOMRIGHT"); rightEnd:SetWidth(capW)
    middle:SetPoint("TOPLEFT", leftEnd, "TOPRIGHT"); middle:SetPoint("BOTTOMRIGHT", rightEnd, "BOTTOMLEFT")
    rulesBar.text = rulesBar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    rulesBar.text:SetPoint("CENTER")
    rulesBar.text:SetTextColor(1, 0.82, 0)
    rulesBar.text:SetWordWrap(false)
    rulesBar:SetScript("OnEnter", showRulesTooltip)
    rulesBar:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local helpButton
local function updateHelpButton()
    if helpButton then helpButton:SetShown(ns.HelpPanel.has(ns.Games.currentKey())) end
end

-- The games (Games.lua): Honeycomb's panel first, then Solitaire and Beecell, their tabs,
-- and the game played last. Each picks up a game saved at the last logout or /reload.
local function createGames()
    -- The computer thinks only while Honeycomb's panel is on screen (review 3, #3). Set
    -- before the panels are built: a match brought back from a save starts the computer.
    AIRunner.onScreen = function() return content:IsVisible() end
    ns.Games.register({
        key = "honeycomb", label = L.title, order = 1, panel = content,
        save = function() return ns.Resume.saveHoneycomb(UI.match) end,
        load = function(t)
            local m = ns.Resume.loadHoneycomb(t)
            if not m then return end
            -- If bringing it back fails part way, drop the match too, so logout doesn't
            -- save the same broken match again (review 3, #8).
            local ok, err = pcall(UI.resumeMatch, m)
            if not ok then
                AIRunner.cancel()
                UI.match = nil
                error(err, 0)
            end
        end,
    })
    ns.Games.buildPanels(UI.stage)
    ns.Games.createTabs(frame)
    -- The table bee and the "?" follow the game.
    ns.Games.onSelected = function()
        UI.updateTableBee()
        updateHelpButton()
    end
    local last = ns.Games.byKey[HoneycombDB.lastGame or ""]
    ns.Games.select(last and not last.page and last.key or "honeycomb")
end

-- The table bee (see createBackground): shown for a game with a `bee` ({ size, y }: the
-- Mac's watermark size and offset, scaled to WoW's window), unless Hide the Bee is on.
function UI.updateTableBee()
    local bee = UI.tableBee
    if not bee then return end
    local g = ns.Games.byKey[ns.Games.currentKey() or ""]
    if g and g.bee and not Profile.settings().hideBee then
        bee:SetSize(g.bee.size, g.bee.size)
        bee:ClearAllPoints()
        bee:SetPoint("CENTER", UI.stage, "CENTER", 0, g.bee.y)
        bee:Show()
    else
        bee:Hide()
    end
end

-- The labels over each hand and the board, the faint bee behind the board, and the nine
-- board cells: a dark card-shaped slot that a card sits on.
local function createBoard()
    local top = -HEADER_H
    playerLabel = content:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    playerLabel:SetPoint("TOP", content, "TOPLEFT", HAND_LEFT + HAND_W / 2, -38)
    opponentLabel = content:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    opponentLabel:SetPoint("TOP", content, "TOPLEFT", OPP_LEFT + HAND_W / 2, -38)
    statusText = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    statusText:SetPoint("TOP", content, "TOPLEFT", BOARD_LEFT + BOARD_W / 2, -38)

    -- Board cells: a dark card-shaped slot that a card sits on.
    local boardArea = CreateFrame("Frame", nil, content)
    boardArea:SetPoint("TOPLEFT", content, "TOPLEFT", BOARD_LEFT, top)
    boardArea:SetSize(BOARD_W, BOARD_H)
    -- The app's 15% bee behind the board: above the felt, under the slots and cards.
    boardBee = content:CreateTexture(nil, "BORDER")
    boardBee:SetTexture(CardView.MEDIA .. "board_bee.tga")
    boardBee:SetSize(253, 253)
    boardBee:SetPoint("CENTER", boardArea, "CENTER")
    boardBee:SetAlpha(0.15)
    for i = 1, 9 do
        local row, col = math.floor((i - 1) / 3), (i - 1) % 3
        local cell = CreateFrame("Button", nil, content)
        cell:SetSize(CARD_W, CARD_H)
        cell:SetPoint("TOPLEFT", content, "TOPLEFT",
            BOARD_LEFT + col * (CARD_W + BOARD_GAP), top - row * (CARD_H + BOARD_GAP))
        local slot = cell:CreateTexture(nil, "BACKGROUND")
        slot:SetTexture(CardView.MEDIA .. "card_mask.tga")
        slot:SetTexCoord(0, 1, 0, 362 / 512)
        slot:SetAllPoints()
        slot:SetVertexColor(0, 0, 0, 0.2)
        cell.card = CardView.create(cell, CARD_W, CARD_H)
        cell.card:SetAllPoints()
        cell.card:EnableMouse(false)
        -- The hint's gold outline on the suggested empty cell.
        cell.hintRing = cell:CreateTexture(nil, "OVERLAY", nil, 7)
        cell.hintRing:SetTexture(CardView.MEDIA .. "card_ring_thick.tga")
        cell.hintRing:SetTexCoord(0, 1, 0, 362 / 512)
        cell.hintRing:SetAllPoints()
        ns.CardColors.paint(cell.hintRing, "hint")   -- Hint Highlight (feature 21)
        cell.hintRing:Hide()
        cell:SetScript("OnClick", function() onCellClick(i) end)
        cell:SetScript("OnDoubleClick", function() onCellDoubleClick(i) end)
        cells[i] = cell
    end
    return boardArea
end

-- Your hand (click or drag a card), the opponent's, the two cards that glide during
-- Nectar Exchange, and the card that follows the cursor while dragging.
local function createHands()
    for k = 1, 5 do
        local px, py = slotPoint(PLAYER, k)
        local pc = CardView.create(content, CARD_W, CARD_H)
        pc:SetPoint("TOPLEFT", content, "TOPLEFT", px, py)
        pc:RegisterForClicks("LeftButtonUp")
        pc:RegisterForDrag("LeftButton")
        pc:SetScript("OnClick", function() onHandClick(k) end)
        pc:SetScript("OnDragStart", function() onDragStart(k) end)
        pc:SetScript("OnDragStop", onDragStop)
        playerCards[k] = pc

        local ox, oy = slotPoint(OPPONENT, k)
        local oc = CardView.create(content, CARD_W, CARD_H)
        oc:SetPoint("TOPLEFT", content, "TOPLEFT", ox, oy)
        oc:EnableMouse(false)
        opponentCards[k] = oc
    end

    -- Cards that glide between hands during Nectar Exchange.
    for k = 1, 2 do
        local f = CardView.create(content, CARD_W, CARD_H)
        f:SetFrameLevel(content:GetFrameLevel() + 30)
        f:EnableMouse(false)
        f:Hide()
        flyers[k] = f
    end

    -- The card that follows the cursor while dragging.
    ghost = CardView.create(UIParent, CARD_W, CARD_H)
    ghost:SetFrameStrata("TOOLTIP")
    ghost:EnableMouse(false)
    ghost:Hide()
    ghost:SetScript("OnUpdate", moveGhostToCursor)
end

-- Toolbar: Rules, Hint, Undo, Start/Quit/New Match, Rematch, Manage Decks, View Stats.
local function createToolbar()
    local function toolButton(text, w)
        local b = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
        b:SetSize(w, 26)
        b:SetText(text)
        return ns.Games.fitButton(b, w)
    end
    mainButton = toolButton(L.startMatch, 104)
    mainButton:SetPoint("BOTTOM", content, "BOTTOM", 0, 10)
    mainButton:SetScript("OnClick", onMainButton)
    rematchButton = toolButton(L.rematch, 80)
    rematchButton:SetScript("OnClick", function() UI.rematch() end)
    rematchButton:Hide()
    undoButton = toolButton(L.undo, 56)
    undoButton:SetPoint("RIGHT", mainButton, "LEFT", -6, 0)
    undoButton:SetScript("OnClick", function() UI.undo() end)
    hintButton = toolButton(L.hint, 56)
    hintButton:SetPoint("RIGHT", undoButton, "LEFT", -6, 0)
    hintButton:SetScript("OnClick", function() UI.hint() end)
    rulesButton = toolButton(L.toolbarRules, 64)
    rulesButton:SetPoint("RIGHT", hintButton, "LEFT", -6, 0)
    rulesButton:SetScript("OnClick", function() RulesPanel.open() end)
    decksButton = toolButton(L.manageDecks, 110)
    decksButton:SetPoint("LEFT", mainButton, "RIGHT", 6, 0)
    decksButton:SetScript("OnClick", function() DecksWindow.open() end)
    -- No Options button: Honeycomb has no variants; its settings are on the Themes and
    -- Settings tabs. View Stats sits where Options was (Leah, 2026-11-28).
    statsButton = toolButton(L.viewStats, 90)
    statsButton:SetScript("OnClick", function() StatsWindow.open() end)
    -- One row, centred along the bottom (Leah, 2026-11-28); UI.refresh re-centres it when
    -- a button comes or goes.
    UI.toolbar = { rulesButton, hintButton, undoButton, mainButton, rematchButton, decksButton, statsButton }
    ns.Games.centerRow(UI.toolbar, 10)
    DecksWindow.onChange = UI.refresh
    DecksWindow.onShownChanged = UI.onDecksShownChanged
end

-- The after-match box, over the board.
local function createPostGame(boardArea)
    postGame = CreateFrame("Frame", nil, content)
    postGame:SetSize(BOARD_W + 150, POST_GAME_H)
    postGame:SetPoint("CENTER", boardArea, "CENTER")
    postGame:SetFrameLevel(content:GetFrameLevel() + 45)
    postGame:EnableMouse(true)
    ns.Banner.roundedBox(postGame, 0.8)   -- round corners, like the banners (Leah, 2026-11-28)
    postGame.title = postGame:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    postGame.title:SetPoint("TOP", 0, -22)
    postGame.lines = postGame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    postGame.lines:SetPoint("TOP", postGame.title, "BOTTOM", 0, -12)
    postGame.lines:SetWidth(BOARD_W + 120)
    postGame.newGame = CreateFrame("Button", nil, postGame, "UIPanelButtonTemplate")
    postGame.newGame:SetSize(110, 26)
    postGame.newGame:SetText(L.newGame)
    ns.Games.fitButton(postGame.newGame)
    postGame.newGame:SetScript("OnClick", function() UI.newMatch() end)
    postGame.rematch = CreateFrame("Button", nil, postGame, "UIPanelButtonTemplate")
    postGame.rematch:SetSize(110, 26)
    postGame.rematch:SetText(L.rematch)
    ns.Games.fitButton(postGame.rematch)
    postGame.rematch:SetScript("OnClick", function() UI.rematch() end)
    postGame.steal = CreateFrame("Button", nil, postGame, "UIPanelButtonTemplate")
    postGame.steal:SetSize(110, 26)
    postGame.steal:SetText(L.stealCard)
    ns.Games.fitButton(postGame.steal)
    postGame.steal:SetScript("OnClick", startStealing)
    -- Change Deck (Leah: WoW first, every platform later), on its own row under the others:
    -- opens Manage Decks; the box hides while that's open and comes back when it closes.
    postGame.changeDeck = CreateFrame("Button", nil, postGame, "UIPanelButtonTemplate")
    postGame.changeDeck:SetSize(110, 26)
    postGame.changeDeck:SetText(L.changeDeck)
    ns.Games.fitButton(postGame.changeDeck)
    postGame.changeDeck:SetPoint("BOTTOM", postGame, "BOTTOM", 0, 16)
    postGame.changeDeck:SetScript("OnClick", function() DecksWindow.open() end)
    postGame.rematch:SetPoint("BOTTOM", postGame, "BOTTOM", 0, 16)
    postGame.newGame:SetPoint("RIGHT", postGame.rematch, "LEFT", -8, 0)
    postGame.steal:SetPoint("LEFT", postGame.rematch, "RIGHT", 8, 0)
    local close = CreateFrame("Button", nil, postGame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 2, 2)
    -- Closed with its X, it stays closed (Manage Decks or a banner won't bring it back).
    close:SetScript("OnClick", function()
        postGameWanted = false
        postGame:Hide()
        UI.refresh()
    end)
    postGame:Hide()
end

-- Steal instructions, over the rules bar, with a Cancel button.
local function createStealStrip()
    stealStrip = CreateFrame("Frame", nil, content)
    stealStrip:SetPoint("TOPLEFT", MARGIN, -2)
    stealStrip:SetPoint("TOPRIGHT", -MARGIN, -2)
    stealStrip:SetHeight(HEADER_H - 6)
    stealStrip:SetFrameLevel(content:GetFrameLevel() + 20)
    stealStrip:EnableMouse(true)
    ns.Banner.roundedBox(stealStrip, 0.85)   -- round corners, like the banners (Leah, 2026-11-28)
    local ssText = stealStrip:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    ssText:SetPoint("LEFT", 12, 0)
    ssText:SetJustifyH("LEFT")
    ssText:SetText(L.stealInstruction)
    local ssCancel = CreateFrame("Button", nil, stealStrip, "UIPanelButtonTemplate")
    ssCancel:SetSize(90, 24)
    ssCancel:SetPoint("RIGHT", -10, 0)
    ssCancel:SetText(L.cancel)
    ns.Games.fitButton(ssCancel)
    ssCancel:SetScript("OnClick", stopStealing)
    stealStrip:Hide()
end

-- Questions inside the window (UI/Confirm.lua), not WoW's pop-ups.
local function registerQuestions()
    ns.Confirm.register("HONEYCOMB_CONFIRM_STEAL", {
        parent = content, title = L.confirmStealTitle, accept = L.ok, cancel = L.cancel,
        onAccept = function(data)
            if data and data.match == match() and Session.steal(data.match, data.cell) then
                stopStealing()
            end
        end,
    })
    ns.Confirm.register("HONEYCOMB_QUIT_MATCH", {
        parent = content, title = L.quitMatchConfirmTitle, body = L.quitMatchConfirmBody,
        accept = L.quitButton, cancel = L.cancel,
        onAccept = function()
            -- Only if the match is still going (it may have ended while this was open).
            local m = match()
            if m and (m.state == "playing" or m.state == "suddenDeath") then UI.quitMatch() end
        end,
    })
end

-- Help (UI/HelpPanel.lua) and its "?" by the window's close button: the guide for the game
-- on screen; no "?" on the Themes and Settings tabs (Leah, 2026-11-29).
local function createHelp()
    ns.HelpPanel.create(UI.stage)
    helpButton = CreateFrame("Button", nil, frame)
    helpButton:SetSize(20, 20)
    local close = rawget(frame, "CloseButton")
    if close and close.GetObjectType then
        helpButton:SetPoint("RIGHT", close, "LEFT", 0, 0)
    else
        helpButton:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -26, -2)
    end
    helpButton:SetFrameLevel(frame:GetFrameLevel() + 100)
    local text = helpButton:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    text:SetPoint("CENTER", 0, 0)
    text:SetText("?")
    helpButton:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    helpButton:SetScript("OnClick", function() ns.HelpPanel.toggle() end)
    helpButton:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(ns.HelpPanel.titleFor(ns.Games.currentKey()) or "", 1, 1, 1)
        GameTooltip:Show()
    end)
    helpButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local function create()
    frame = CreateFrame("Frame", "HoneycombFrame", UIParent, "BasicFrameTemplateWithInset")
    frame:SetSize(CONTENT_W + 12, CONTENT_H + 32)
    frame:SetFrameStrata("HIGH")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:Hide()
    tinsert(UISpecialFrames, "HoneycombFrame")   -- Escape closes it
    -- The corner grip, the saved zoom and place, and saving the place after a move.
    ns.Zoom.attach(frame)

    local title = frame.TitleText
    if not title then
        title = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        title:SetPoint("TOP", 0, -5)
    end
    title:SetText(L.title)

    createBackground()
    content = CreateFrame("Frame", nil, UI.stage)   -- Honeycomb's own panel
    content:SetAllPoints()

    createRulesBar()
    local boardArea = createBoard()
    createHands()
    createToolbar()
    createPostGame(boardArea)
    createStealStrip()
    registerQuestions()

    Banner.create(content, boardArea, BOARD_W + 120)
    Banner.onChange = UI.updatePostGame
    RulesPanel.create(content)
    RulesPanel.onClose = UI.refresh
    createHelp()
    OptionsPanel.create(UI.stage)
    OptionsPanel.onApply = UI.applySettings
    UI.applySettings()

    -- Hidden (Escape, the close button, combat): a card being dragged goes back to your
    -- hand without being played, and the banner waits; it shows again when you're back.
    -- Also when you switch to another game's tab: the match waits, paused. (The computer
    -- stops thinking whenever this panel is off screen: AIRunner.onScreen, set in
    -- createGames.)
    content:SetScript("OnHide", function()
        if dragging then
            dragging = nil
            ghost:Hide()
            UI.refresh()
        end
        Banner.pause()
        idleToken = idleToken + 1   -- the idle minute only counts while Honeycomb is on screen
    end)
    content:SetScript("OnShow", function()
        Banner.resume()
        UI.loadingBanner()
        -- Back on screen on your turn: a fresh minute, so the nudge doesn't greet you
        -- (review 3, #15; like Solitaire and Beecell's idle banner).
        local m = match()
        if m and m.state == "playing" and m:isPlayerTurn() and not busy then startIdleMinute(m) end
    end)
    createGames()

    UI.refresh()
end

function UI.getFrame()
    if not frame then create() end
    return frame
end

-- Combat started (true) or ended (false): the window is hidden while the computer's
-- thinking is paused; the idle nudge restarts its minute afterwards.
function UI.onCombat(started)
    idleToken = idleToken + 1
    local m = match()
    if not started and m and m.state == "playing" and m:isPlayerTurn() and not busy then
        onPlayerTurnStart(m)
    end
end

-- Background: the chosen felt colour, or Transparent: no felt and no dark window fill, so
-- the game world shows behind the cards (border and title bar stay). On Transparent the
-- words that sit straight on the felt get a dark outline so they read over the world.
local function applyFelt()
    local s = Profile.settings()
    local c = ns.Felt.color(s.felt, s.customFelt)
    -- A WoW picture covers the colour (feature 16); the stage is the window less its edges.
    -- Transparent (in the Picture list) shows no felt at all.
    local picture = ns.Felt.drawPicture(feltPictures, s.feltPicture, CONTENT_W, CONTENT_H)
    local clear = ns.Felt.isClear(s.feltPicture)
    if picture then
        felt:Hide()
    elseif clear then
        felt:Hide()
    else
        felt:SetColorTexture(c[1], c[2], c[3])
        felt:Show()
    end
    for _, t in ipairs(windowBacking) do t:SetShown(not clear) end
    -- Like the app: never on Transparent (nothing to darken, Leah 2026-11-25).
    vignette:SetShown(s.feltVignette and not clear)
    for _, fs in ipairs({ playerLabel, opponentLabel, statusText }) do
        local font, size = fs:GetFont()
        if font then fs:SetFont(font, size, clear and "OUTLINE" or "") end
    end
end

-- Settings from the Options screen that change how things behave right away.
function UI.applySettings()
    local s = Profile.settings()
    Sound.enabled = s.sound
    Catalog.honeyMode = s.honeyMode
    Banner.manual = s.manuallyDismissBanners
    if boardBee then
        if s.hideBee then boardBee:Hide() else boardBee:Show() end
    end
    UI.updateTableBee()
    if felt then applyFelt() end
    ns.CardFont.set(s.cardFont)   -- before the games redraw, so playing cards pick it up
    ns.CardColors.apply()         -- Custom Card Colors (feature 21)
    CardView.setBack(s.cardBack)
    if ns.MinimapButton then ns.MinimapButton.apply() end
    for _, g in ipairs(ns.Games.list) do if g.applySettings then g.applySettings() end end
    if DecksWindow.refresh then DecksWindow.refresh() end
    -- A result box that's due is redrawn: Change Deck follows No Stress Mode as it is now
    -- (review 2, #7; review 3, #5). It still waits for banners and Manage Decks.
    local m = match()
    if postGameWanted and m and m.state == "over" then showPostGame() end
    UI.refresh()
end

-- The first time Honeycomb is on screen in a play session (a login or /reload): the
-- loading banner (holidays, time of day, or a plain welcome). Like the app, each game
-- has its own, when it first appears (Catalog.loadingBanner, feature 12).
function UI.loadingBanner()
    if loadingShown then return end
    loadingShown = true
    Banner.enqueue(Catalog.loadingBanner())
end

function UI.toggle()
    local f = UI.getFrame()
    if f:IsShown() then
        f:Hide()
    else
        f:Show()
    end
end

-- For the offline tests.
UI._test = { finishMatch = finishMatch, cells = cells, playerCards = playerCards, opponentCards = opponentCards,
             onHandClick = onHandClick, onCellClick = onCellClick,
             onDragStart = onDragStart, onDragStop = onDragStop,
             isBusy = function() return busy end,
             getStatus = function() return statusText:GetText() end,
             getRulesBar = function() return rulesBar.text:GetText() end,
             rulesBarWidget = function() return rulesBar end,
             postGameFrame = function() return postGame end,
             showPostGame = function() showPostGame() end,
             getButtonText = function() return mainButton:GetText() end,
             postGame = function() return postGame end,
             statsButton = function() return statsButton end,
             flyers = flyers,
             boardBee = function() return boardBee end,
             felt = function() return felt end,
             feltPictures = function() return feltPictures end,
             statusTextWidget = function() return statusText end,
             vignette = function() return vignette end,
             hintButton = function() return hintButton end,
             undoButton = function() return undoButton end,
             mainButton = function() return mainButton end,
             decksButton = function() return decksButton end,
             rematchButton = function() return rematchButton end,
             hintShown = function() return hintShown end,
             undoDepth = function() return #undoStack end,
             heldOwners = function() return heldOwners end,
             isStealing = function() return stealing end,
             onCellDoubleClick = function(i) onCellDoubleClick(i) end,
             openRules = function() RulesPanel.open() end,
             helpButton = function() return helpButton end }
