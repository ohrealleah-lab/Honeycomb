-- Blackjack's screen, called "Video Blackjack" on its tab like the apps (feature 15), after
-- the Mac's BlackjackView in free play: the dealer's cards on top with their total, a VS
-- line, the player's hand (or two hands after a split, the one being played outlined in
-- yellow) with its total, then Deal, or Hit, Stand, Double and Split while playing (Double
-- and Split only when allowed, like the Mac). A second after the hand ends the Mac's
-- result box shows "Blackjack!", "You Win!", "Push", "Bust!" or "Not today, partner!",
-- both totals and the streak, over a darkened table; clicking it (or the cards) deals
-- again. Five seconds later the cards turn face down, ready for the next Deal. No credits,
-- bets, chips or Rebuy (free play only; Leah, 2026-11-28), no keyboard keys, no New Game
-- button (desktop Blackjack has none). The rules are Game/Blackjack.lua.
--
-- A game in UI/Games.lua (order 5): its banners wait while it's off screen, and a hand
-- being played is saved on logout / reload.
local _, ns = ...
local L, BJ, PlayingCard = ns.L, ns.Blackjack, ns.PlayingCard

local BJP = {}
ns.BlackjackPanel = BJP

-- Layout on the 600 x 430 stage: cards of the app's 128:181 shape.
local CW, CH = 80, 113
local MAX_CARDS = 12                  -- the most cards one hand (or the dealer) can hold
local DEALER_LABEL_Y, DEALER_Y = -14, -34
local VS_Y = -160
local PLAYER_LABEL_Y, PLAYER_Y = -176, -196
local ACTION_Y = PLAYER_Y - CH - 22
-- The Mac's overlaps (a share of a card's width hidden under the next card).
local LIGHT, TIGHT, TIGHTEST = 0.3, 0.55, 0.75
local DEAL_STAGGER = 0.08             -- the Mac's card-by-card fade-in
local RESULT_DELAY = 1.0              -- the result box comes a second after the hand ends
local RESULT_TIME = 5.0               -- and goes five seconds later; the cards turn over

local panel, game
local dealerCards, handCards = {}, { {}, {} }
local buttons = {}
local labels = {}
local outline                         -- the yellow box round the split hand being played
local dim, resultBox
local showBacks = true                -- face-down cards (before a deal, and after a result)
local resultToken, dealToken, resolveToken = 0, 0, 0
local banners                         -- this game's banners (UI/GameBanners.lua, feature 12)
local statsBox

local BACK = { id = 1, suit = "S", rank = 1, up = false }

-- Lays out `n` cards centred on x = cx, no wider than maxW.
local function cardStep(n, overlap, maxW)
    if n < 2 then return 0 end
    local step = CW * (1 - overlap)
    local fit = (maxW - CW) / (n - 1)
    return math.min(step, fit)
end

local function placeRow(widgets, cards, cx, y, overlap, maxW)
    local n = #cards
    local step = cardStep(n, overlap, maxW)
    local width = CW + step * math.max(n - 1, 0)
    local x0 = cx - width / 2
    for i, w in ipairs(widgets) do
        if i <= n then
            w:SetCard(cards[i])
            w:ClearAllPoints()
            w:SetPoint("TOPLEFT", panel, "TOPLEFT", x0 + (i - 1) * step, y)
            w:Show()
        else
            w:Hide()
        end
    end
    return x0, width
end

local function placeOutline(x0, width)
    outline:ClearAllPoints()
    outline:SetPoint("TOPLEFT", panel, "TOPLEFT", x0 - 6, PLAYER_Y + 6)
    outline:SetSize(width + 12, CH + 12)
    outline:Show()
end

-- Shows the visible buttons in a row, centred, in this order.
local function layoutButtons(list)
    local total = 0
    for _, b in ipairs(list) do total = total + b:GetWidth() end
    total = total + 10 * math.max(#list - 1, 0)
    local x = -total / 2
    for _, b in ipairs(list) do
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", panel, "TOP", x, ACTION_Y)
        b:Show()
        x = x + b:GetWidth() + 10
    end
end

function BJP.refresh()
    if not panel or not game then return end
    local s = game.state
    local faces = not showBacks and #s.hands > 0
    outline:Hide()
    if not faces then
        placeRow(dealerCards, { BACK, BACK }, 300, DEALER_Y, LIGHT, 560)
        placeRow(handCards[1], { BACK, BACK }, 300, PLAYER_Y, LIGHT, 560)
        placeRow(handCards[2], {}, 450, PLAYER_Y, TIGHT, 270)
        labels.dealer:SetText(L.dealerLabel)
        labels.player:SetText(L.playerLabel)
    else
        placeRow(dealerCards, s.dealer, 300, DEALER_Y, #s.dealer >= 6 and TIGHT or LIGHT, 560)
        labels.dealer:SetText(L.dealerLabel .. "  " .. BJ.handValue(s.dealer))
        local values = {}
        if #s.hands == 1 then
            local n = #s.hands[1].cards
            placeRow(handCards[1], s.hands[1].cards, 300, PLAYER_Y, n >= 6 and TIGHT or LIGHT, 560)
            placeRow(handCards[2], {}, 450, PLAYER_Y, TIGHT, 270)
        else
            for h = 1, 2 do
                local cards = s.hands[h].cards
                local x0, width = placeRow(handCards[h], cards, h == 1 and 150 or 450, PLAYER_Y,
                    #cards >= 4 and TIGHTEST or TIGHT, 260)
                if h == s.active and s.phase == "playing" then placeOutline(x0, width) end
            end
        end
        for h, hand in ipairs(s.hands) do values[h] = tostring(BJ.handValue(hand.cards)) end
        labels.player:SetText(L.playerLabel .. "  " .. table.concat(values, " / "))
    end
    for _, b in ipairs({ buttons.deal, buttons.hit, buttons.stand, buttons.double, buttons.split }) do b:Hide() end
    if s.phase == "playing" then
        local list = { buttons.hit, buttons.stand }
        local canAct = game:canAct()
        buttons.hit:SetEnabled(canAct)
        buttons.stand:SetEnabled(canAct)
        if game:canDouble() then list[#list + 1] = buttons.double end
        if game:canSplit() then list[#list + 1] = buttons.split end
        layoutButtons(list)
    else
        layoutButtons({ buttons.deal })
    end
end

local function hideResult()
    if dim then dim:Hide() end
    if resultBox then resultBox:Hide() end
    if resultBox then ns.Celebrate.stopPulse(resultBox.title) end
end

local HEADLINES = {
    blackjack = "resultHeadlineBlackjack", win = "youWin", push = "resultHeadlinePush",
    bust = "resultHeadlineBust", loss = "notTodayPartner",
}

-- The Mac's result box in free play: the headline, both totals, and the streak on a win.
local function showResult()
    local s = game.state
    resultBox.title:SetText(L[HEADLINES[s.outcome] or "notTodayPartner"])
    local best = 0
    for _, h in ipairs(s.hands) do best = math.max(best, BJ.handValue(h.cards)) end
    resultBox.values:SetText(L.resultDealerValueFmt:format(BJ.handValue(s.dealer)) .. "\n"
        .. L.resultPlayerValueFmt:format(best))
    local streak = BJ.stats().currentStreak
    local line = ""
    if game:isWinRound() then
        if streak >= 5 then
            line = L.streakText5plusFmt:format(streak)
        elseif streak >= 3 then
            line = L.streakText3to4Fmt:format(streak)
        elseif streak >= 2 then
            line = L.streakText2Fmt:format(streak)
        end
    end
    resultBox.line:SetText(line)
    local width = math.max(260, (resultBox.title:GetStringWidth() or 0) + 60, (resultBox.line:GetStringWidth() or 0) + 40)
    resultBox:SetSize(width, line ~= "" and 146 or 122)
    dim:Show()
    resultBox:Show()
    local won = game:isWinRound()
    ns.Celebrate.glow(resultBox, won)
    if won then
        ns.Celebrate.confetti(panel)
        ns.Celebrate.pulse(resultBox.title, 1.06, true)
    else
        ns.Celebrate.stopPulse(resultBox.title)
    end
end

-- Stops the result box's timers (a new deal, leaving the tab).
local function cancelResult()
    resultToken = resultToken + 1
    hideResult()
end

-- The hand's result: the box a second later, then face-down cards five seconds after.
local function scheduleResult()
    cancelResult()
    local mine = resultToken
    C_Timer.After(RESULT_DELAY, function()
        if resultToken ~= mine or not panel:IsVisible() then return end
        showResult()
        C_Timer.After(RESULT_TIME, function()
            if resultToken ~= mine then return end
            hideResult()
            showBacks = true
            BJP.refresh()
        end)
    end)
end

-- The cards fade in one by one, like the Mac.
local function animateDeal()
    dealToken = dealToken + 1
    local mine = dealToken
    local order = { handCards[1][1], dealerCards[1], handCards[1][2], dealerCards[2] }
    for _, w in ipairs(order) do w:SetAlpha(0) end
    for i, w in ipairs(order) do
        C_Timer.After((i - 1) * DEAL_STAGGER, function()
            if dealToken == mine then w:SetAlpha(1) end
        end)
    end
end

local function stopDealAnimation()
    dealToken = dealToken + 1
    for _, w in ipairs(dealerCards) do w:SetAlpha(1) end
    for h = 1, 2 do for _, w in ipairs(handCards[h]) do w:SetAlpha(1) end end
end

-- After any move: if the hand just ended, its sounds, banners and result box.
local function afterMove()
    if game.state.phase == "result" then
        stopDealAnimation()
        if game.justWon then
            game.justWon = nil
            ns.Sound.play("victory")
            -- A split round can win two hands at once and jump past 10 (9 -> 11), so every
            -- count passed gets its milestone check (the Mac's checkWinMilestones).
            if banners then
                for n = (game.wonBefore or 0) + 1, BJ.stats().handsWon do banners.won(n) end
            end
        end
        scheduleResult()
    end
    BJP.refresh()
end

-- The Mac's delayed auto-resolves: a dealer Blackjack, a player Blackjack, split Aces.
local function scheduleAutoResolve()
    resolveToken = resolveToken + 1
    local delay = game and game:autoResolveDelay()
    if not delay then return end
    local mine, g = resolveToken, game
    C_Timer.After(delay, function()
        if resolveToken ~= mine or game ~= g or not panel:IsVisible() then return end
        if g:dealerTurn() then afterMove() end
    end)
end

-- A click on the board while a banner is up only dismisses the banner (the app's
-- tap-catcher).
local function bannerSwallows()
    return banners and banners.clickDismiss()
end

function BJP.deal()
    if not game:deal() then return end
    cancelResult()
    showBacks = false
    ns.Sound.play("shuffle")
    if banners then
        banners.dealt(game)
        banners.scheduleIdle()   -- a new hand restarts the idle minute
    end
    BJP.refresh()
    animateDeal()
    scheduleAutoResolve()
end

-- `snap`: the move deals a card, so it plays the card sound (Hit, Double, Split; Stand is
-- silent, like the Mac; code review 4, #6).
local function move(fn, snap)
    return function()
        if bannerSwallows() then return end
        if not fn(game) then return end
        if snap then ns.Sound.play("snap") end
        if banners then banners.scheduleIdle() end
        afterMove()
        scheduleAutoResolve()   -- split Aces
    end
end
BJP.hit = move(BJ.Game.hit, true)
BJP.stand = move(BJ.Game.stand, false)
BJP.double = move(BJ.Game.double, true)
BJP.split = move(BJ.Game.split, true)

-- Clicking the cards deals only while they're face down, as on the Mac. Face-up cards after
-- a hand don't, so the result box isn't skipped (code review 4, #1; the result box itself
-- still deals when clicked).
local function onCardClick()
    if bannerSwallows() then return end
    if showBacks then BJP.deal() end
end

-- The result box: a click deals again.
local function onResultClick()
    if bannerSwallows() then return end
    BJP.deal()
end

local function button(text, w, h)
    local b = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    b:SetSize(w, h or 26)
    b:SetText(text)
    return ns.Games.fitButton(b, w)
end

local function cardRow(list, levelBase)
    for i = 1, MAX_CARDS do
        local w = PlayingCard.create(panel, CW, CH)
        w.index = i
        w:RegisterForClicks("LeftButtonUp")
        w:SetScript("OnClick", onCardClick)
        w:SetFrameLevel(panel:GetFrameLevel() + levelBase + i)   -- later cards on top
        w:Hide()
        list[i] = w
    end
end

local function label(y)
    local t = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    t:SetPoint("TOP", panel, "TOP", 0, y)
    t:SetTextColor(1, 1, 1, 0.75)
    return t
end

function BJP.create(stage)
    panel = CreateFrame("Frame", nil, stage)
    panel:SetAllPoints()
    cardRow(dealerCards, 3)
    cardRow(handCards[1], 3)
    cardRow(handCards[2], 3)

    labels.dealer = label(DEALER_LABEL_Y)
    labels.player = label(PLAYER_LABEL_Y)
    -- The Mac's VS line: two faint rules either side of "VS".
    local vs = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    vs:SetPoint("CENTER", panel, "TOP", 0, VS_Y)
    vs:SetTextColor(1, 1, 1, 0.4)
    vs:SetText(L.vsDivider)
    for side = -1, 1, 2 do
        local rule = panel:CreateTexture(nil, "ARTWORK")
        rule:SetColorTexture(1, 1, 1, 0.12)
        rule:SetSize(240, 1)
        rule:SetPoint("CENTER", panel, "TOP", side * 144, VS_Y)
    end

    -- The yellow outline round the split hand being played (the Mac's 2-point stroke).
    outline = CreateFrame("Frame", nil, panel)
    outline:SetFrameLevel(panel:GetFrameLevel() + 2)
    -- Each edge: its two corners, and whether it runs across (2 high) or down (2 wide).
    for _, edge in ipairs({ { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true },
                            { "TOPLEFT", "BOTTOMLEFT", false }, { "TOPRIGHT", "BOTTOMRIGHT", false } }) do
        local t = outline:CreateTexture(nil, "ARTWORK")
        t:SetColorTexture(1, 0.85, 0, 0.85)
        t:SetPoint(edge[1])
        t:SetPoint(edge[2])
        if edge[3] then t:SetHeight(2) else t:SetWidth(2) end
    end
    outline:Hide()

    -- Under the cards: Deal, or Hit, Stand, Double and Split while playing (the Mac's row).
    buttons.deal = button(L.dealButton, 130, 32)
    buttons.hit = button(L.touchActionHit, 100, 32)
    buttons.stand = button(L.touchActionStand, 100, 32)
    buttons.double = button(L.touchActionDouble, 100, 32)
    buttons.split = button(L.touchActionSplit, 100, 32)
    buttons.deal:SetScript("OnClick", BJP.deal)
    buttons.hit:SetScript("OnClick", BJP.hit)
    buttons.stand:SetScript("OnClick", BJP.stand)
    buttons.double:SetScript("OnClick", BJP.double)
    buttons.split:SetScript("OnClick", BJP.split)
    -- Toolbar: View Stats only. Desktop Blackjack has no New Game or Restart, and no variants
    -- for an Options button; it sits where Options was (Leah, 2026-11-28).
    buttons.stats = button(L.viewStats, 90)
    ns.Games.centerRow({ buttons.stats }, 10)   -- centred along the bottom (Leah, 2026-11-28)
    buttons.stats:SetScript("OnClick", function() BJP.showStats() end)

    -- The result box over a darkened table (the Mac's 45% black); clicks go through the
    -- darkening to the buttons, as on the Mac.
    dim = CreateFrame("Frame", nil, panel)
    dim:SetAllPoints()
    dim:SetFrameLevel(panel:GetFrameLevel() + 40)
    local shade = dim:CreateTexture(nil, "BACKGROUND")
    shade:SetAllPoints()
    shade:SetColorTexture(0, 0, 0, 0.45)
    dim:Hide()
    resultBox = CreateFrame("Button", nil, panel)
    resultBox:SetSize(300, 122)
    resultBox:SetPoint("CENTER", panel, "CENTER", 0, 10)
    resultBox:SetFrameLevel(panel:GetFrameLevel() + 45)
    ns.Banner.roundedBox(resultBox, 0.75)   -- round corners, like the banners (Leah, 2026-11-28)
    resultBox.title = resultBox:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    resultBox.title:SetPoint("TOP", 0, -22)
    resultBox.title:SetTextColor(1, 0.85, 0)
    resultBox.values = resultBox:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    resultBox.values:SetPoint("TOP", resultBox.title, "BOTTOM", 0, -12)
    resultBox.values:SetTextColor(1, 1, 1, 0.7)
    resultBox.line = resultBox:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    resultBox.line:SetPoint("TOP", resultBox.values, "BOTTOM", 0, -10)
    resultBox.line:SetTextColor(1, 0.85, 0, 0.9)
    resultBox:SetScript("OnClick", onResultClick)
    resultBox:Hide()

    -- Banners (feature 12): above the result box, like the app.
    banners = ns.GameBanners.new(panel, panel, 480, function() return true end)

    panel:SetScript("OnShow", function()
        if not game then game = BJ.new() end
        -- A finished hand doesn't come back on return (the Mac's resetIfRoundOver).
        if game.state.phase == "result" then game:resetHandDisplay() end
        showBacks = game.state.phase ~= "playing"
        banners.shown()
        BJP.refresh()
        scheduleAutoResolve()   -- a hand left (or saved) during its short wait
    end)
    panel:SetScript("OnHide", function()
        cancelResult()
        stopDealAnimation()
        resolveToken = resolveToken + 1
        banners.hidden()
    end)
    BJP.createStats(stage)
    return panel
end

-- Card back and Card Font changes redraw the cards.
function BJP.applySettings()
    BJP.refresh()
end

---------------------------------------------------------------------------
-- Statistics (the app's Blackjack Statistics, without the money rows, like iOS)
---------------------------------------------------------------------------
function BJP.createStats(stage)
    statsBox = CreateFrame("Frame", nil, stage)
    statsBox:SetAllPoints()
    statsBox:SetFrameLevel(stage:GetFrameLevel() + 200)
    statsBox:EnableMouse(true)
    local bg = statsBox:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.05, 0.05, 0.05, 0.95)
    local title = statsBox:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOP", 0, -16)
    title:SetText(L.blackjackStatistics)
    statsBox.rows = {}
    for k = 1, 8 do
        local l = statsBox:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        l:SetPoint("TOPRIGHT", statsBox, "TOP", -8, -50 - (k - 1) * 26)
        local v = statsBox:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        v:SetPoint("TOPLEFT", statsBox, "TOP", 8, -50 - (k - 1) * 26)
        statsBox.rows[k] = { label = l, value = v }
    end
    local reset = CreateFrame("Button", nil, statsBox, "UIPanelButtonTemplate")
    reset:SetSize(110, 24)
    reset:SetPoint("BOTTOMLEFT", 16, 12)
    reset:SetText(L.resetStats)
    ns.Games.fitButton(reset)
    reset:SetScript("OnClick", function() ns.Confirm.show("HONEYCOMB_BLACKJACK_RESET_STATS") end)
    local close = CreateFrame("Button", nil, statsBox, "UIPanelButtonTemplate")
    close:SetSize(100, 24)
    close:SetPoint("BOTTOMRIGHT", -16, 12)
    close:SetText(L.close)
    ns.Games.fitButton(close)
    close:SetScript("OnClick", function() statsBox:Hide() end)
    statsBox:Hide()
    ns.Confirm.register("HONEYCOMB_BLACKJACK_RESET_STATS", {
        parent = statsBox, title = L.resetStatisticsTitle, body = L.resetStatisticsBodyGeneric,
        accept = L.reset, cancel = L.cancel,
        onAccept = function()
            BJ.resetStats()
            BJP.showStats()
        end,
    })
    BJP.statsBox = statsBox
end

function BJP.showStats()
    local st = BJ.stats()
    local rate = st.handsPlayed > 0 and st.handsWon * 100 / st.handsPlayed or 0
    local rows = {
        { L.handsPlayed, st.handsPlayed }, { L.handsWon, st.handsWon }, { L.statHandsLost, st.handsLost },
        { L.statPushes, st.pushes }, { L.statBlackjacks, st.blackjacks },
        { L.winRate, ("%.1f%%"):format(rate) }, { L.statCurStreakShort, st.currentStreak },
        { L.statBestStreak, st.longestStreak },
    }
    for k, r in ipairs(statsBox.rows) do
        r.label:SetText(rows[k][1])
        r.value:SetText(tostring(rows[k][2]))
    end
    statsBox:Show()
end

ns.Games.register({
    key = "blackjack", label = L.tabBlackjack, order = 5,
    -- The table bee, the same size and place as Draw Poker's (the Mac's 600-point
    -- watermark behind the cards).
    bee = { size = 380, y = 27 },
    create = function(stage) return BJP.create(stage) end,
    save = function() return BJ.save(game) end,
    load = function(t)
        local g = BJ.load(t)
        if g then game = g end
    end,
    showStats = function() BJP.showStats() end,
    hideStats = function() if statsBox then statsBox:Hide() end end,
    applySettings = function() BJP.applySettings() end,
})

BJP._test = {
    game = function() return game end,
    setGame = function(g) game = g end,
    dealerCards = dealerCards, handCards = handCards, buttons = buttons, labels = labels,
    outline = function() return outline end,
    resultBox = function() return resultBox end,
    dim = function() return dim end,
    showBacks = function() return showBacks end,
    setShowBacks = function(v) showBacks = v end,
    onCardClick = onCardClick, onResultClick = onResultClick,
    banners = function() return banners end,
    statsBox = function() return statsBox end,
}
