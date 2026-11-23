-- The Honeycomb window: a standard WoW frame with the app's green felt inside, the
-- rules bar on top, your hand on the left (2-2-1, like the app), the 3x3 board in the
-- middle and the opponent's hand on the right. Play a card by clicking it then a cell,
-- or by dragging it onto the board.
--
-- This file runs the match's pacing the way HoneycombViewModel.swift does: the deal,
-- Nectar Exchange's trade, the opponent's 2.5 s pause, Capped Brood reveals and Swarm
-- to the Death restarts, with the same delays.
local _, ns = ...
local L, Board, Match, AIRunner, CardView, Profile, Sound, Rules, Banner, RulesPanel, Session, DecksWindow =
    ns.L, ns.Board, ns.Match, ns.AIRunner, ns.CardView, ns.Profile, ns.Sound, ns.Rules, ns.Banner, ns.RulesPanel,
    ns.Session, ns.DecksWindow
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
local FELT = { 0.0, 0.5, 0.0 }   -- the app's Felt Green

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
local cells, playerCards, opponentCards = {}, {}, {}
local ghost, statusText, playerLabel, opponentLabel, mainButton, rulesButton, rulesBar
local flyers = {}
local selected, dragging, justDragged = nil, nil, false
local busy = false           -- an animation sequence is running: no moves
local stealing = false       -- choosing a card to steal after a win
local postGame, stealStrip, decksButton
local POST_GAME_DELAY = 1.5  -- the app shows the after-match box 1.5 s after the result
local swapping = nil         -- the two cards Nectar Exchange is trading (highlighted)
local shown = {}             -- what each board cell shows, so owner changes can flip
local revealed = {}          -- hand cards that have turned face up after the deal
local lastSwarmPhrase = nil

local function match() return UI.match end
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

    for i = 1, 9 do
        local card = cells[i].card
        local data, owner, mod, fd
        if m then
            local d, o, _, md, f = Board.cell(m.board, i)
            data, owner, mod, fd = d or nil, o, md, f
        end
        card:SetRequired(stealing and m and Session.isStealEligible(m, i) or false)
        local s = shown[i]
        if s and data and s.data == data and (s.owner ~= owner or s.fd ~= fd) then
            -- Same card, new owner (a capture) or turned over: flip it like the app.
            card:Flip(function() card:SetCard(data, owner, fd, mod) end)
        elseif not (s and s.data == data and s.mod == mod) then
            card:CancelFlip()
            card:SetCard(data, owner, fd, mod)
        end
        shown[i] = data and { data = data, owner = owner, fd = fd, mod = mod } or nil
    end

    local pMandated = playing and m:mandated(PLAYER)
    local oMandated = playing and m:mandated(OPPONENT)
    -- After the match your hand shows the deck you started with (as in the app).
    local playerShown = m and (m.state == "over" and m.playerStartingDeck or m.playerHand)
    for k = 1, 5 do
        local pc, oc = playerCards[k], opponentCards[k]
        local p = playerShown and playerShown[k] or nil
        pc:SetCard(p and p.data, PLAYER, p and m.state ~= "over" and not revealed[p])
        pc:SetSelected(selected == k)
        pc:SetRequired((p and pMandated == k) or (p and swapping and swapping[p]) or false)
        pc:SetAlpha(dragging == k and 0.35 or 1)
        local o = m and m.opponentHand[k] or nil
        local faceUp = o and m:isOpponentCardVisible(o) and revealed[o]
        oc:SetCard(o and o.data, OPPONENT, not faceUp)
        oc:SetRequired((o and oMandated == k) or (o and swapping and swapping[o]) or false)
    end

    rulesBar.text:SetText(L.rulesBannerTitle .. "  " .. table.concat(rulesBarLines(), "  \194\183  "))
    if stealing then stealStrip:Show() else stealStrip:Hide() end

    if not m then
        playerLabel:SetText(L.you)
        opponentLabel:SetText(opponentName(nil))
        statusText:SetText(L.pressStart)
        mainButton:SetText(L.startMatch)
        return
    end
    local p, o = m:scores()
    playerLabel:SetText(("%s  |cffffffff%d|r"):format(L.you, p))
    opponentLabel:SetText(("%s  |cffffffff%d|r"):format(opponentName(m), o))
    mainButton:SetText(L.newMatch)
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

local function swarmPhrase(owner, m)
    local n = #L.swarmRevealPlayer
    local choices = {}
    for k = 1, n do if k ~= lastSwarmPhrase or n == 1 then choices[#choices + 1] = k end end
    local k = choices[Rules.random(#choices)]
    lastSwarmPhrase = k
    if owner == PLAYER then return L.swarmRevealPlayer[k] end
    return L.swarmRevealOpponentFmt[k]:format(opponentName(m))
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
        if Profile.isBankFull() then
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
        title:SetText(L.youLose)
        title:SetTextColor(1, 1, 1)
    end
    postGame.lines:SetText(table.concat(lines, "\n"))
    if Session.canRematch() then postGame.rematch:Show() else postGame.rematch:Hide() end
    if Session.canSteal(m) then postGame.steal:Show() else postGame.steal:Hide() end
    postGame:Show()
end

local function finishMatch(m)
    busy = false
    if m.outcome == "win" then Session.onWin(m) end
    UI.refresh()
    if m.outcome == "win" then Sound.play("victory") end
    later(m, POST_GAME_DELAY, showPostGame)
end

-- Steal mode: eligible cards get a yellow border; double-click one to take it.
local function startStealing()
    postGame:Hide()
    stealing = true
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
    StaticPopup_Show("HONEYCOMB_CONFIRM_STEAL", nil, nil, { match = m, cell = i })
end

-- Swarm to the Death: show "Draw - Swarm to the Death!", then restart with the cards
-- each side owns.
local function suddenDeath(m)
    UI.refresh()
    later(m, T.suddenDeath, function()
        Banner.enqueue(Rules.name("suddenDeath") .. "!")
        m:startSuddenDeath()
        for _, c in ipairs(m.playerHand) do revealed[c] = true end
        for _, c in ipairs(m.opponentHand) do revealed[c] = true end
        busy = false
        UI.refresh()
        startOpponentTurn()
    end)
end

-- Board full under Capped Brood: the starting side's hidden cards turn over, then the
-- other side's, a second apart, then the match is decided.
local function endReveal(m)
    local first, second = m:endRevealGroups()
    later(m, T.revealWait, function()
        if #first > 0 then
            local flips = m:revealCells(first)
            UI.refresh()
            if #flips > 0 then Sound.play("snap") end
        end
        later(m, T.revealWait, function()
            if #second > 0 then
                local flips = m:revealCells(second)
                UI.refresh()
                if #flips > 0 then Sound.play("snap") end
            end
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

-- After any card lands (either side): the capturing card pops, captured cards flip
-- (via refresh), the snap sounds; then Capped Brood timers tick, and a card whose time
-- is up turns over a second later (with its banner first), before the turn ends.
local function afterPlacement(m, cell, flips)
    busy = true
    UI.refresh()
    if #flips > 0 then cells[cell].card:Pop() end
    Sound.play("snap")
    local due = m:tickCappedBrood(cell)
    if #due == 0 then
        continueTurn(m)
        return
    end
    UI.refresh()
    later(m, T.revealWait, function()
        for _, c in ipairs(due) do Banner.enqueue(swarmPhrase(m:cellOwner(c), m)) end
        later(m, T.bannerPause, function()
            local revealFlips, attackers = m:revealCells(due)
            UI.refresh()
            for _, c in ipairs(attackers) do cells[c].card:Pop() end
            Sound.play("snap")
            continueTurn(m)
        end)
    end)
end

function startOpponentTurn(minDelay)
    local m = match()
    if not m or m.state ~= "playing" or m.turn ~= OPPONENT then return end
    AIRunner.start(m:aiRequest(), minDelay or T.opponentMove, function(h, cell)
        if match() ~= m or m.state ~= "playing" then return end
        local flips = m:place(OPPONENT, h, cell)
        if flips then afterPlacement(m, cell, flips) end
    end)
end

---------------------------------------------------------------------------
-- Match start: deal, banner, Nectar Exchange
---------------------------------------------------------------------------

-- The opening banner: who moves first, then each rule (the app's start banner).
local function startBanner(m)
    local lines = { m.playerStarted and L.firstMovePlayer or L.firstMoveOpponentFmt:format(opponentName(m)) }
    for _, r in ipairs(m.ruleList) do
        if (r == "ascension" or r == "descension") and next(m.adSuits) then
            local names = {}
            for s in pairs(m.adSuits) do names[#names + 1] = L.suitNames[s] end
            table.sort(names)
            lines[#lines + 1] = Rules.name(r) .. ": " .. table.concat(names, ", ")
        else
            lines[#lines + 1] = Rules.name(r)
        end
    end
    Banner.enqueue(table.concat(lines, "\n"))
end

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

-- Nectar Exchange: after the deal the two cards light up, lift (shuffle sound), glide
-- past each other, and land (snap). Returns when the first move may happen.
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
                playerCards[pi]:SetAlpha(0)
                opponentCards[oi]:SetAlpha(0)
                fly(flyers[1], s.playerCard.data, PLAYER, false, px, py, ox, oy, T.swapFlight)
                fly(flyers[2], s.opponentCard.data, OPPONENT, not m:isOpponentCardVisible(s.opponentCard),
                    ox, oy, px, py, T.swapFlight)
            end
            later(m, T.swapFlight, function()
                flyers[1]:Hide()
                flyers[2]:Hide()
                m:applySwap()
                revealed[s.opponentCard] = true   -- it's in your hand now, face up
                revealed[s.playerCard] = true
                UI.refresh()
                Sound.play("snap")
                later(m, T.swapLand + T.swapHold, function()
                    swapping = nil
                    busy = false
                    UI.refresh()
                end)
            end)
        end)
    end)
    return start + T.swapLift + T.swapFlight + T.swapLand + T.swapHold
end

local function startMatch(m)
    AIRunner.cancel()
    Banner.clear()
    selected, dragging, swapping, busy, stealing = nil, nil, nil, false, false
    if postGame then postGame:Hide() end
    revealed = {}
    UI.match = m
    Sound.play("shuffle")
    startBanner(m)
    UI.refresh()
    local dealTime = deal(m)
    local firstMoveDelay = T.opponentMove
    if m.pendingSwap then
        busy = true
        firstMoveDelay = playSwap(m, dealTime)
    end
    UI.refresh()
    startOpponentTurn(firstMoveDelay)
end

function UI.newMatch()
    if RulesPanel.isOpen() then return end
    startMatch(Session.newMatch())
end

-- The same opponent cards and rules again (whoever didn't start last time starts).
function UI.rematch()
    if RulesPanel.isOpen() then return end
    startMatch(Session.rematch())
end

---------------------------------------------------------------------------
-- Your moves
---------------------------------------------------------------------------
local function playerPlay(k, cell)
    local m = match()
    if busy or not m or not m:isPlayerTurn() then return end
    local flips = m:place(PLAYER, k, cell)
    if not flips then return end
    selected = nil
    afterPlacement(m, cell, flips)
end

-- Only face-up cards you're allowed to play, on your turn, with nothing animating.
local function canPlay(m, k)
    if busy or RulesPanel.isOpen() then return false end
    local card = m and m.playerHand[k]
    if not card or not revealed[card] or not m:isPlayerTurn() then return false end
    local mandated = m:mandated(PLAYER)
    return mandated == nil or mandated == k
end

local function onHandClick(k)
    if justDragged then return end
    local m = match()
    if not canPlay(m, k) then return end
    selected = k
    UI.refresh()
end

local function onCellClick(i)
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
local function create()
    frame = CreateFrame("Frame", "HoneycombFrame", UIParent, "BasicFrameTemplateWithInset")
    frame:SetSize(CONTENT_W + 12, CONTENT_H + 32)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("HIGH")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame:Hide()
    tinsert(UISpecialFrames, "HoneycombFrame")   -- Escape closes it

    local title = frame.TitleText
    if not title then
        title = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        title:SetPoint("TOP", 0, -5)
    end
    title:SetText(L.title)

    content = CreateFrame("Frame", nil, frame)
    content:SetPoint("TOPLEFT", 6, -26)
    content:SetPoint("BOTTOMRIGHT", -6, 6)
    local felt = content:CreateTexture(nil, "BACKGROUND")
    felt:SetAllPoints()
    felt:SetColorTexture(FELT[1], FELT[2], FELT[3])

    -- Rules bar: a dark strip with the match's rules; hover for explanations.
    rulesBar = CreateFrame("Frame", nil, content)
    rulesBar:SetPoint("TOPLEFT", MARGIN, -6)
    rulesBar:SetPoint("TOPRIGHT", -MARGIN, -6)
    rulesBar:SetHeight(22)
    rulesBar:EnableMouse(true)
    local rbBg = rulesBar:CreateTexture(nil, "BACKGROUND")
    rbBg:SetAllPoints()
    rbBg:SetColorTexture(0, 0, 0, 0.75)
    rulesBar.text = rulesBar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    rulesBar.text:SetPoint("CENTER")
    rulesBar.text:SetTextColor(1, 0.82, 0)
    rulesBar:SetScript("OnEnter", showRulesTooltip)
    rulesBar:SetScript("OnLeave", function() GameTooltip:Hide() end)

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
        cell:SetScript("OnClick", function() onCellClick(i) end)
        cell:SetScript("OnDoubleClick", function() onCellDoubleClick(i) end)
        cells[i] = cell
    end

    -- Hands.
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

    -- Footer: Rules and Start Match / New Match.
    mainButton = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
    mainButton:SetSize(150, 26)
    mainButton:SetPoint("BOTTOM", content, "BOTTOM", 0, 10)
    mainButton:SetScript("OnClick", UI.newMatch)
    rulesButton = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
    rulesButton:SetSize(100, 26)
    rulesButton:SetPoint("RIGHT", mainButton, "LEFT", -10, 0)
    rulesButton:SetText(L.toolbarRules)
    rulesButton:SetScript("OnClick", function() RulesPanel.open() end)
    decksButton = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
    decksButton:SetSize(120, 26)
    decksButton:SetPoint("LEFT", mainButton, "RIGHT", 10, 0)
    decksButton:SetText(L.manageDecks)
    decksButton:SetScript("OnClick", function() DecksWindow.open() end)
    DecksWindow.onChange = UI.refresh

    -- The after-match box, over the board.
    postGame = CreateFrame("Frame", nil, content)
    postGame:SetSize(BOARD_W + 150, 190)
    postGame:SetPoint("CENTER", boardArea, "CENTER")
    postGame:SetFrameLevel(content:GetFrameLevel() + 45)
    postGame:EnableMouse(true)
    local pgBg = postGame:CreateTexture(nil, "BACKGROUND")
    pgBg:SetAllPoints()
    pgBg:SetColorTexture(0, 0, 0, 0.8)
    postGame.title = postGame:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    postGame.title:SetPoint("TOP", 0, -22)
    postGame.lines = postGame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    postGame.lines:SetPoint("TOP", postGame.title, "BOTTOM", 0, -12)
    postGame.lines:SetWidth(BOARD_W + 120)
    postGame.newGame = CreateFrame("Button", nil, postGame, "UIPanelButtonTemplate")
    postGame.newGame:SetSize(110, 26)
    postGame.newGame:SetText(L.newGame)
    postGame.newGame:SetScript("OnClick", function() UI.newMatch() end)
    postGame.rematch = CreateFrame("Button", nil, postGame, "UIPanelButtonTemplate")
    postGame.rematch:SetSize(110, 26)
    postGame.rematch:SetText(L.rematch)
    postGame.rematch:SetScript("OnClick", function() UI.rematch() end)
    postGame.steal = CreateFrame("Button", nil, postGame, "UIPanelButtonTemplate")
    postGame.steal:SetSize(110, 26)
    postGame.steal:SetText(L.stealCard)
    postGame.steal:SetScript("OnClick", startStealing)
    postGame.rematch:SetPoint("BOTTOM", postGame, "BOTTOM", 0, 16)
    postGame.newGame:SetPoint("RIGHT", postGame.rematch, "LEFT", -8, 0)
    postGame.steal:SetPoint("LEFT", postGame.rematch, "RIGHT", 8, 0)
    local close = CreateFrame("Button", nil, postGame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 2, 2)
    close:SetScript("OnClick", function() postGame:Hide() end)
    postGame:Hide()

    -- Steal instructions, over the rules bar, with a Cancel button.
    stealStrip = CreateFrame("Frame", nil, content)
    stealStrip:SetPoint("TOPLEFT", MARGIN, -2)
    stealStrip:SetPoint("TOPRIGHT", -MARGIN, -2)
    stealStrip:SetHeight(HEADER_H - 6)
    stealStrip:SetFrameLevel(content:GetFrameLevel() + 20)
    stealStrip:EnableMouse(true)
    local ssBg = stealStrip:CreateTexture(nil, "BACKGROUND")
    ssBg:SetAllPoints()
    ssBg:SetColorTexture(0, 0, 0, 0.85)
    local ssText = stealStrip:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    ssText:SetPoint("LEFT", 12, 0)
    ssText:SetJustifyH("LEFT")
    ssText:SetText(L.stealInstruction)
    local ssCancel = CreateFrame("Button", nil, stealStrip, "UIPanelButtonTemplate")
    ssCancel:SetSize(90, 24)
    ssCancel:SetPoint("RIGHT", -10, 0)
    ssCancel:SetText(L.cancel)
    ssCancel:SetScript("OnClick", stopStealing)
    stealStrip:Hide()

    StaticPopupDialogs["HONEYCOMB_CONFIRM_STEAL"] = {
        text = L.confirmStealTitle,
        button1 = L.ok,
        button2 = L.cancel,
        OnAccept = function(self, data)
            if data and data.match == match() and Session.steal(data.match, data.cell) then
                stopStealing()
            end
        end,
        timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
    }

    Banner.create(content, boardArea, BOARD_W + 120)
    RulesPanel.create(content)
    RulesPanel.onClose = UI.refresh

    frame:SetScript("OnHide", function()
        if dragging then onDragStop() end
    end)

    UI.refresh()
end

function UI.getFrame()
    if not frame then create() end
    return frame
end

function UI.toggle()
    local f = UI.getFrame()
    if f:IsShown() then f:Hide() else f:Show() end
end

-- For the offline tests.
UI._test = { cells = cells, playerCards = playerCards, opponentCards = opponentCards,
             onHandClick = onHandClick, onCellClick = onCellClick,
             onDragStart = onDragStart, onDragStop = onDragStop,
             isBusy = function() return busy end,
             getStatus = function() return statusText:GetText() end,
             getRulesBar = function() return rulesBar.text:GetText() end,
             getButtonText = function() return mainButton:GetText() end,
             postGame = function() return postGame end,
             isStealing = function() return stealing end,
             onCellDoubleClick = function(i) onCellDoubleClick(i) end,
             openRules = function() RulesPanel.open() end }
