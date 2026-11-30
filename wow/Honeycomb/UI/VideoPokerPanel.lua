-- Video Poker's screen, called "Draw Poker" like the apps (feature 15), after the Mac's
-- VideoPokerView in free play: five cards in a row, Deal (or Hold All, Clear and Draw
-- while holding) under them, and Options in the toolbar. Click a card to hold it (it lifts,
-- like the Mac); Draw replaces the others. A second after the draw the Mac's result box
-- shows the hand's name ("Flush!", or "Not today, partner!") with the streak, over a
-- darkened table; clicking it deals again. Five seconds later the cards turn face down,
-- ready for the next Deal. No pay table, credits or bets (free play only; Leah,
-- 2026-11-28), no keyboard keys, no New Game button (desktop Video Poker has none).
-- The rules are Game/VideoPoker.lua.
--
-- A game in UI/Games.lua (order 4): its banners wait while it's off screen, and a hand
-- being held is saved on logout / reload.
local _, ns = ...
local L, VP, PlayingCard = ns.L, ns.VideoPoker, ns.PlayingCard

local VPP = {}
ns.VideoPokerPanel = VPP

-- Layout on the 600 x 430 stage: five cards of the app's 128:181 shape.
local CW, CH = 100, 141
local GAP = 14
local X0 = (600 - (5 * CW + 4 * GAP)) / 2
local CARD_Y = -92
local LIFT = 18                       -- a held card rises, like the Mac's
local ACTION_Y = CARD_Y - CH - 40
local DEAL_STAGGER = 0.06             -- the Mac's card-by-card deal
local RESULT_DELAY = 1.0              -- the result box comes a second after the draw
local RESULT_TIME = 5.0               -- and goes five seconds later; the cards turn over

local panel, game
local cards, buttons = {}, {}
local dim, resultBox
local showBacks = true                -- face-down cards (before a deal, and after a result)
local resultToken, dealToken = 0, 0
local banners                         -- this game's banners (UI/GameBanners.lua, feature 12)
local statsBox

-- The game's English hand names, shown in the player's language (the app's
-- localizedHandName).
local HAND_KEYS = {
    ["Royal Flush"] = "handRoyalFlush", ["Jacks or Better"] = "handJacksOrBetter",
    ["Two Pair"] = "handTwoPair", ["Three of a Kind"] = "handThreeOfAKind", ["Flush"] = "handFlush",
    ["Straight"] = "handStraight", ["Straight Flush"] = "handStraightFlush",
    ["Four of a Kind"] = "handFourOfAKind", ["Full House"] = "handFullHouse",
    ["Five of a Kind"] = "handFiveOfAKind", ["Four Aces"] = "handFourAces", ["Four 2s–4s"] = "handFour2s4s",
    ["Four Deuces"] = "handFourDeuces", ["Natural Royal Flush"] = "handNaturalRoyalFlush",
    ["Wild Royal Flush"] = "handWildRoyalFlush", ["No Win"] = "handNoWin",
}
function VPP.handName(name) return L[HAND_KEYS[name] or ""] or name end

local BACK = { id = 1, suit = "S", rank = 1, up = false }

local function cardX(i) return X0 + (i - 1) * (CW + GAP) end

function VPP.refresh()
    if not panel or not game then return end
    local s = game.state
    local faces = not showBacks and #s.hand == 5
    for i = 1, 5 do
        local w = cards[i]
        w:SetCard(faces and s.hand[i] or BACK)
        local lifted = faces and s.phase == "holding" and game:isHeld(i)
        w:ClearAllPoints()
        w:SetPoint("TOPLEFT", panel, "TOPLEFT", cardX(i), CARD_Y + (lifted and LIFT or 0))
    end
    local holding = s.phase == "holding"
    buttons.deal:SetShown(not holding)
    buttons.holdAll:SetShown(holding)
    buttons.clear:SetShown(holding)
    buttons.draw:SetShown(holding)
end

local function hideResult()
    if dim then dim:Hide() end
    if resultBox then resultBox:Hide() end
    if resultBox then ns.Celebrate.stopPulse(resultBox.title) end
end

-- The Mac's result box: the hand's name and the streak, or "Not today, partner!".
local function showResult()
    local s = game.state
    local streak = VP.stats().currentStreak
    local line = ""
    if game:won() then
        resultBox.title:SetText(L.resultHandNameFmt:format(VPP.handName(s.lastHandName)))
        if streak >= 5 then
            line = L.streakText5plusFmt:format(streak)
        elseif streak >= 3 then
            line = L.streakText3to4Fmt:format(streak)
        elseif streak >= 2 then
            line = L.streakText2Fmt:format(streak)
        end
    else
        resultBox.title:SetText(L.notTodayPartner)
    end
    resultBox.line:SetText(line)
    local width = math.max(260, (resultBox.title:GetStringWidth() or 0) + 60, (resultBox.line:GetStringWidth() or 0) + 40)
    resultBox:SetSize(width, line ~= "" and 104 or 80)
    dim:Show()
    resultBox:Show()
    local won = game:won()
    ns.Celebrate.glow(resultBox, won)
    if won then
        ns.Celebrate.confetti(panel)
        ns.Celebrate.pulse(resultBox.title, 1.1, false)   -- one flash, like the Mac's
    end
end

-- Stops the result box's timers (a new deal, a type change, leaving the tab).
local function cancelResult()
    resultToken = resultToken + 1
    hideResult()
end

-- The draw's result: the box a second later, then face-down cards five seconds after.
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
            VPP.refresh()
        end)
    end)
end

-- Deals the cards one by one, like the Mac.
local function animateDeal()
    dealToken = dealToken + 1
    local mine = dealToken
    for i = 1, 5 do cards[i]:SetAlpha(0) end
    for i = 1, 5 do
        C_Timer.After((i - 1) * DEAL_STAGGER, function()
            if dealToken == mine then cards[i]:SetAlpha(1) end
        end)
    end
end

local function stopDealAnimation()
    dealToken = dealToken + 1
    for i = 1, 5 do cards[i]:SetAlpha(1) end
end

-- A click on the board while a banner is up only dismisses the banner (the app's
-- tap-catcher).
local function bannerSwallows()
    return banners and banners.clickDismiss()
end

function VPP.deal()
    if not game:deal() then return end
    cancelResult()
    showBacks = false
    ns.Sound.play("shuffle")
    if banners then
        banners.dealt(game)
        banners.scheduleIdle()   -- a new hand restarts the idle minute
    end
    VPP.refresh()
    animateDeal()
end

function VPP.draw()
    if not game:draw() then return end
    stopDealAnimation()
    ns.Sound.play("snap")
    if game.justWon then
        game.justWon = nil
        ns.Sound.play("victory")
        if banners then banners.won(VP.stats().handsWon) end
    end
    if banners then banners.scheduleIdle() end
    VPP.refresh()
    scheduleResult()
end

function VPP.holdAll()
    game:holdAll()
    VPP.refresh()
end

function VPP.clearHolds()
    game:clearHolds()
    VPP.refresh()
end

-- Clicking a card holds it (or lets it go); clicking the face-down cards deals, as on the
-- Mac.
local function onCardClick(w)
    if bannerSwallows() then return end
    local s = game.state
    if s.phase == "holding" then
        game:toggleHold(w.index)
        VPP.refresh()
    elseif showBacks then
        VPP.deal()
    end
end

-- The result box: a click deals again.
local function onResultClick()
    if bannerSwallows() then return end
    VPP.deal()
end

-- Back to the Deal screen (a type change, or returning to a finished hand).
local function resetToDeal()
    cancelResult()
    stopDealAnimation()
    showBacks = true
    VPP.refresh()
end

local function button(text, w, h)
    local b = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    b:SetSize(w, h or 26)
    b:SetText(text)
    return ns.Games.fitButton(b, w)
end

function VPP.create(stage)
    panel = CreateFrame("Frame", nil, stage)
    panel:SetAllPoints()
    for i = 1, 5 do
        local w = PlayingCard.create(panel, CW, CH)
        w.index = i
        w:RegisterForClicks("LeftButtonUp")
        w:SetScript("OnClick", onCardClick)
        w:SetFrameLevel(panel:GetFrameLevel() + 3)
        cards[i] = w
    end

    -- Under the cards: Deal, or Hold All, Clear and Draw while holding (the Mac's row).
    buttons.deal = button(L.dealButton, 130, 32)
    buttons.deal:SetPoint("TOP", panel, "TOP", 0, ACTION_Y)
    buttons.holdAll = button(L.holdAll, 110, 32)
    buttons.clear = button(L.vpClear, 90, 32)
    buttons.draw = button(L.vpDraw, 130, 32)
    buttons.clear:SetPoint("TOP", panel, "TOP", -60, ACTION_Y)
    buttons.holdAll:SetPoint("RIGHT", buttons.clear, "LEFT", -6, 0)
    buttons.draw:SetPoint("LEFT", buttons.clear, "RIGHT", 18, 0)
    buttons.deal:SetScript("OnClick", VPP.deal)
    buttons.holdAll:SetScript("OnClick", VPP.holdAll)
    buttons.clear:SetScript("OnClick", VPP.clearHolds)
    buttons.draw:SetScript("OnClick", VPP.draw)
    -- Toolbar: Options and View Stats (desktop Video Poker has no New Game or Restart).
    buttons.options = button(L.options, 84)
    buttons.options:SetScript("OnClick", function() ns.OptionsPanel.open() end)
    buttons.stats = button(L.viewStats, 90)   -- next to Options (Leah, 2026-11-28)
    ns.Games.centerRow({ buttons.options, buttons.stats }, 10)   -- centred along the bottom
    buttons.stats:SetScript("OnClick", function() VPP.showStats() end)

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
    resultBox:SetSize(300, 80)
    resultBox:SetPoint("CENTER", panel, "CENTER", 0, 10)
    resultBox:SetFrameLevel(panel:GetFrameLevel() + 45)
    ns.Banner.roundedBox(resultBox, 0.75)   -- round corners, like the banners (Leah, 2026-11-28)
    resultBox.title = resultBox:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    resultBox.title:SetPoint("TOP", 0, -24)
    resultBox.title:SetTextColor(1, 0.85, 0)
    resultBox.line = resultBox:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    resultBox.line:SetPoint("TOP", resultBox.title, "BOTTOM", 0, -12)
    resultBox.line:SetTextColor(1, 0.85, 0, 0.9)
    resultBox:SetScript("OnClick", onResultClick)
    resultBox:Hide()

    -- Asked inside the window (UI/Confirm.lua): a type change while a hand is held.
    ns.Confirm.register("HONEYCOMB_VIDEOPOKER_OPTIONS", {
        parent = panel, title = L.newGameConfirmTitle, accept = L.newGame, cancel = L.cancel,
        onAccept = function()
            local v = VPP.pendingVariant
            VPP.pendingVariant = nil
            if v then VPP.applyVariant(v) end
        end,
    })

    -- Banners (feature 12): above the result box, like the app.
    banners = ns.GameBanners.new(panel, panel, 480, function() return true end)

    panel:SetScript("OnShow", function()
        if not game then game = VP.new() end
        -- A finished hand doesn't come back on return (the Mac's resetIfRoundOver).
        if game.state.phase == "result" then game:resetHandDisplay() end
        showBacks = game.state.phase ~= "holding"
        banners.shown()
        VPP.refresh()
    end)
    panel:SetScript("OnHide", function()
        cancelResult()
        stopDealAnimation()
        banners.hidden()
    end)
    VPP.createStats(stage)
    return panel
end

-- A new type: the hand on screen is put away (a held one ends the streak; the Mac's
-- startNewGame), and the next Deal uses it.
function VPP.applyVariant(v)
    if game then game:abandon() end
    VP.options().variant = v
    resetToDeal()
end

-- Card back and Card Font changes redraw the cards.
function VPP.applySettings()
    VPP.refresh()
end

---------------------------------------------------------------------------
-- Options: the type (Jacks or Better, Deuces Wild, Bonus Poker)
---------------------------------------------------------------------------
VPP.options = {
    create = function(parent)
        local f = CreateFrame("Frame", nil, parent)
        f:SetSize(260, 100)
        f:SetPoint("TOPLEFT", parent, "TOP", 40, -186)
        local label = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        label:SetPoint("TOPLEFT", 0, 0)
        label:SetText(L.pickerVariantLabel)
        f.radios = {}
        for k, v in ipairs(VP.VARIANTS) do
            local cb = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
            cb:SetSize(24, 24)
            cb:SetPoint("TOPLEFT", 4, -18 - (k - 1) * 24)
            local t = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            t:SetPoint("LEFT", cb, "RIGHT", 4, 0)
            t:SetText(VP.VARIANT_NAMES[v])   -- English in every language, like the app
            cb.variant = v
            cb:SetScript("OnClick", function()
                for _, other in ipairs(f.radios) do other:SetChecked(other == cb) end
            end)
            f.radios[k] = cb
        end
        return f
    end,
    load = function(f)
        local v = VP.variant()
        for _, cb in ipairs(f.radios) do cb:SetChecked(cb.variant == v) end
    end,
    -- After OK. While a hand is held, a new type asks "Start a new game?" first.
    commit = function(f)
        local v
        for _, cb in ipairs(f.radios) do if cb:GetChecked() then v = cb.variant end end
        if not v or v == VP.variant() then return end
        if game and game.state.phase == "holding" then
            VPP.pendingVariant = v
            ns.Confirm.show("HONEYCOMB_VIDEOPOKER_OPTIONS")
        else
            VPP.applyVariant(v)
        end
    end,
}

---------------------------------------------------------------------------
-- Statistics (the app's Draw Poker Statistics, without the money rows, like iOS)
---------------------------------------------------------------------------
function VPP.createStats(stage)
    statsBox = CreateFrame("Frame", nil, stage)
    statsBox:SetAllPoints()
    statsBox:SetFrameLevel(stage:GetFrameLevel() + 200)
    statsBox:EnableMouse(true)
    local bg = statsBox:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.05, 0.05, 0.05, 0.95)
    local title = statsBox:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOP", 0, -16)
    title:SetText(L.videoPokerStatistics)
    statsBox.rows = {}
    for k = 1, 6 do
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
    reset:SetScript("OnClick", function() ns.Confirm.show("HONEYCOMB_VIDEOPOKER_RESET_STATS") end)
    local close = CreateFrame("Button", nil, statsBox, "UIPanelButtonTemplate")
    close:SetSize(100, 24)
    close:SetPoint("BOTTOMRIGHT", -16, 12)
    close:SetText(L.close)
    ns.Games.fitButton(close)
    close:SetScript("OnClick", function() statsBox:Hide() end)
    statsBox:Hide()
    ns.Confirm.register("HONEYCOMB_VIDEOPOKER_RESET_STATS", {
        parent = statsBox, title = L.resetStatisticsTitle, body = L.resetStatisticsBodyGeneric,
        accept = L.reset, cancel = L.cancel,
        onAccept = function()
            VP.resetStats()
            VPP.showStats()
        end,
    })
    VPP.statsBox = statsBox
end

function VPP.showStats()
    local st = VP.stats()
    local rate = st.handsPlayed > 0 and st.handsWon * 100 / st.handsPlayed or 0
    local rows = {
        { L.handsPlayed, st.handsPlayed }, { L.handsWon, st.handsWon },
        { L.winRate, ("%.1f%%"):format(rate) }, { L.statCurStreakShort, st.currentStreak },
        { L.statBestStreak, st.longestStreak }, { L.royalFlushes, st.royalFlushCount },
    }
    for k, r in ipairs(statsBox.rows) do
        r.label:SetText(rows[k][1])
        r.value:SetText(tostring(rows[k][2]))
    end
    statsBox:Show()
end

ns.Games.register({
    key = "videopoker", label = L.tabPoker, order = 4,
    -- The table bee, like the Mac's Video Poker watermark (600 points, 15%, centred on the
    -- board, about 43 points above the middle of its 905 x 680 window), scaled to WoW's
    -- 600 x 430 table.
    bee = { size = 380, y = 27 },
    create = function(stage) return VPP.create(stage) end,
    save = function() return VP.save(game) end,
    load = function(t)
        local g = VP.load(t)
        if g then game = g end
    end,
    showStats = function() VPP.showStats() end,
    hideStats = function() if statsBox then statsBox:Hide() end end,
    applySettings = function() VPP.applySettings() end,
    options = VPP.options,
})

VPP._test = {
    game = function() return game end,
    setGame = function(g) game = g end,
    cards = cards, buttons = buttons,
    resultBox = function() return resultBox end,
    dim = function() return dim end,
    showBacks = function() return showBacks end,
    onCardClick = onCardClick, onResultClick = onResultClick,
    banners = function() return banners end,
    statsBox = function() return statsBox end,
}
