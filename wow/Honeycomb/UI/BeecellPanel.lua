-- Beecell's screen (feature 9), like the Mac's BeecellView: four free cells and four
-- foundations along the top, eight columns below, a status bar (score, moves, time;
-- hidden in No Stress Mode) and the toolbar (New Game, Restart, View Stats, Hint, Undo). Click a card
-- then where it goes, or drag it; double-click sends a card up, else to a free cell, else
-- to a column. The rules are Game/Beecell.lua. 1 deck only on WoW, so no Beecell options.
--
-- A game in UI/Games.lua (order 3): its timer only runs while it's on screen, and an
-- unfinished deal is saved on logout / reload.
local _, ns = ...
local L, B, K, PlayingCard, CardView = ns.L, ns.Beecell, ns.Klondike, ns.PlayingCard, ns.CardView

local BP = {}
ns.BeecellPanel = BP

-- Layout: 8 columns of 66-wide cards (the app's 128:181 shape) across the 600-wide stage.
local CW, CH = 66, 93
local GAP, MARGIN = 6, 15
local STATUS_Y = -6
local TOP_Y = -26
local TAB_Y = TOP_Y - CH - 12
local BOTTOM = -(430 - 48)
local UP_GAP = 18
local HINT_TIME = 2.0

local panel, game
local cards, slots, buttons, boxes, ghost = {}, {}, {}, {}, {}
local statusText, noticeText, popup
local selected, dragging, hint
local hintToken, tickAcc = 0, 0
local dismissed = {}
local banners                           -- this game's banners (UI/GameBanners.lua, feature 12)

local function colX(i) return MARGIN + (i - 1) * (CW + GAP) end
local function refKey(ref) return (ref.kind == "cell" and "c" or ref.kind == "foundation" and "f" or "t") .. ref.i end
local function sameRef(a, b) return a and b and a.kind == b.kind and a.i == b.i end

local function place(w, x, y, level)
    w:ClearAllPoints()
    w:SetPoint("TOPLEFT", panel, "TOPLEFT", x, y)
    w:SetFrameLevel(panel:GetFrameLevel() + level)
end

-- A column's fan step, shrunk when a long column wouldn't fit above the toolbar.
local function fanStep(col)
    local room = (TAB_Y - BOTTOM) - CH
    local need = (#col - 1) * UP_GAP
    return (need > room and need > 0) and UP_GAP * room / need or UP_GAP
end

function BP.refresh()
    if not panel or not game then return end
    local s = game.state
    local lifted, drawn = {}, {}
    if dragging then for _, c in ipairs(dragging.cards) do lifted[c.id] = true end end
    -- Drawn first, then only the cards not drawn are hidden: a card on screen (the dragged
    -- one included) is never hidden and shown again (review 3, #6).
    local function show(c, x, y, level, ref, index)
        local w = cards[c.id]
        drawn[c.id] = true
        w:SetCard(c)
        place(w, x, y, level)
        w:SetAlpha(lifted[c.id] and 0 or 1)
        w.ring:Hide()
        w.hintRing:Hide()
        w.ref, w.index = ref, index
        return w
    end
    for i = 1, 4 do
        local c = s.cells[i][1]
        if c then show(c, colX(i), TOP_Y, 3, { kind = "cell", i = i }, 1) end
        local f = s.foundations[i]
        slots["f" .. i].ace:SetShown(#f == 0)
        if #f > 0 then show(f[#f], colX(4 + i), TOP_Y, 3, { kind = "foundation", i = i }, #f) end
    end
    for i = 1, 8 do
        local col = s.tableau[i]
        local step = fanStep(col)
        for k, c in ipairs(col) do
            show(c, colX(i), TAB_Y - (k - 1) * step, 3 + k, { kind = "tableau", i = i }, k)
        end
    end
    for id, w in pairs(cards) do if not drawn[id] then w:Hide() end end
    if selected then
        local pile = game:pile(selected.ref)
        for k = selected.index, #pile do
            local c = pile[k]
            if c and cards[c.id] then cards[c.id].ring:Show() end
        end
    end
    if hint then
        for _, c in ipairs(hint.cards) do
            if cards[c.id] then cards[c.id].hintRing:Show() end
        end
        if hint.card2 and cards[hint.card2.id] then cards[hint.card2.id].hintRing:Show() end
        if hint.target then hint.target:Show() end
    end
    if ns.Profile.settings().noStressMode then
        statusText:SetText("")
    else
        statusText:SetText(("%s  |cffffffff%d|r      %s  |cffffffff%d|r      %s  |cffffffff%s|r"):format(
            L.scoreLabel, s.score, L.movesLabel, s.moves, L.timeLabel, K.timeText(s.seconds)))
    end
    buttons.undo:SetEnabled(game:canUndo())
    buttons.hint:SetShown(not ns.Profile.settings().hideHintButton)
    ns.Games.centerRow(BP.toolbar, 10)   -- re-centred when Hint comes or goes
    buttons.hint:SetEnabled(not s.won)
    -- The app's boxes.
    boxes.win:SetShown(s.won and not dismissed.win)
    if s.won then
        local scorePart = L.scoreFmt:format(tostring(s.score))
        boxes.win.lines:SetText(ns.Profile.settings().noStressMode and scorePart
            or L.winSummaryWithTimeFmt:format(scorePart, K.timeText(s.seconds)))
    end
    boxes.stuck:SetShown(game.stuck and not s.won and not dismissed.stuck)
    boxes.auto:SetShown(game.autocomplete and not s.won and not dismissed.auto and not BP.autoRunning)
    ns.PointPopup.keepOnTop(popup, function(ref) return game:pile(ref) end)
end

local function clearHint()
    hintToken = hintToken + 1
    if hint and hint.target then hint.target:Hide() end
    hint = nil
end

local function showNotice(text)
    noticeText:SetText(text)
    noticeText.token = (noticeText.token or 0) + 1
    local mine = noticeText.token
    C_Timer.After(HINT_TIME, function() if noticeText.token == mine then noticeText:SetText("") end end)
end

-- Honey Mode's "+10" style popup on the card that scored (UI/PointPopup.lua).
local function pointPopup(delta, card)
    if not delta or delta == 0 or not ns.Profile.settings().honeyMode or BP.autoRunning then return end
    local w = card and cards[card.id]
    if not w then return end
    ns.PointPopup.show(popup, w, card, (delta > 0 and "+" or "") .. delta)
end

-- The Mac's win: bouncing cards from the foundations, and confetti.
local function celebrate(foundations)
    local piles = {}
    for i = 1, 4 do
        piles[i] = { x = colX(4 + i) + CW / 2, y = -TOP_Y + CH / 2, cards = foundations[i] }
    end
    ns.Celebrate.cascade(panel, CW, CH, piles)
    ns.Celebrate.confetti(panel)
end

-- /hcb party (Leah, 2026-12-01): the win show without a win: all 52 cards bounce off the
-- foundations, with confetti. No win box; the deal and the stats don't change.
function BP.party()
    local full = {}
    for i, suit in ipairs(ns.Klondike.SUITS) do
        full[i] = {}
        for rank = 1, 13 do full[i][rank] = { suit = suit, rank = rank } end
    end
    celebrate(full)
end

local function afterChange()
    selected = nil
    clearHint()
    if game.justWon then
        game.justWon = nil
        ns.Sound.play("victory")
        celebrate(game.state.foundations)
        if banners then banners.won(B.stats().gamesWon) end
    end
    if banners then
        banners.dealt(game)
        banners.scheduleIdle()   -- a move (or a new deal) restarts the idle minute
    end
    if not game.state.won then
        dismissed.win = nil
        ns.Celebrate.stop(panel)
    end
    if not game.stuck then dismissed.stuck = nil end
    if not game.autocomplete then dismissed.auto = nil end
    BP.refresh()
end

-- A click on the board while a banner is up only dismisses the banner (the app's
-- tap-catcher).
local function bannerSwallows()
    return banners and banners.clickDismiss()
end

local function tryMove(fromRef, index, toRef)
    local moving = game:pickUp(fromRef, index)
    if not moving or sameRef(fromRef, toRef) then return false end
    local delta = game:move(moving, fromRef, toRef)
    if not delta then return false end
    ns.Sound.play("snap")
    afterChange()
    pointPopup(delta, moving[#moving])
    return true
end

local function onCardClick(w)
    if dragging or not w.ref then return end
    if bannerSwallows() then return end
    if selected then
        if sameRef(selected.ref, w.ref) then
            selected = nil
            BP.refresh()
            return
        end
        if tryMove(selected.ref, selected.index, w.ref) then return end
    end
    selected = game:pickUp(w.ref, w.index) and { ref = w.ref, index = w.index } or nil
    BP.refresh()
end

local function onCardDoubleClick(w)
    if not w.ref or w.ref.kind == "foundation" then return end
    if bannerSwallows() then return end
    local pile = game:pile(w.ref)
    if w.index ~= #pile then return end
    local card = pile[#pile]
    local delta = game:quickMove(w.ref)
    if delta then
        ns.Sound.play("snap")
        afterChange()
        pointPopup(delta, card)
    end
end

local function onSlotClick(ref)
    if bannerSwallows() then return end
    if selected and tryMove(selected.ref, selected.index, ref) then return end
    selected = nil
    BP.refresh()
end

-- Dragging: a ghost stack follows the cursor; drop on a pile.
local onDragStop

local function moveGhost()
    if not dragging then return end
    local x, y = GetCursorPosition()
    local scale = ghost[1]:GetEffectiveScale()
    for k, g in ipairs(ghost) do
        if dragging.cards[k] then
            g:ClearAllPoints()
            g:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale - dragging.dx, y / scale - dragging.dy - (k - 1) * UP_GAP)
        end
    end
end

-- Each frame while dragging: follow the cursor, or drop if the mouse button is already up,
-- so a missed OnDragStop can't leave a card stuck on the cursor (review 3, #6).
local function followCursor()
    if dragging and not IsMouseButtonDown("LeftButton") then
        onDragStop()
        return
    end
    moveGhost()
end

local function onDragStart(w)
    if not w.ref or game.state.won then return end
    -- A drag closes a banner and carries on (a plain click only closes it, like the
    -- app; WoW-only, Leah 2026-11-27).
    if banners then banners.clickDismiss() end
    local moving = game:dragStack(w.ref, w.index)
    if not moving then return end
    -- The ghosts take the window's zoom (feature 11), so they match the cards on screen;
    -- everything here is in the dragged card's own units.
    local x, y = GetCursorPosition()
    local scale = w:GetEffectiveScale()
    for _, g in ipairs(ghost) do g:SetScale(scale / UIParent:GetEffectiveScale()) end
    dragging = { ref = w.ref, index = w.index, cards = moving,
                 dx = x / scale - (w:GetLeft() or 0), dy = y / scale - (w:GetTop() or 0) }
    selected = nil
    for k, g in ipairs(ghost) do
        local c = moving[k]
        if c then g:SetCard(c) g:Show() else g:Hide() end
    end
    moveGhost()
    BP.refresh()
end

local function pileUnderCursor()
    for _, slot in pairs(slots) do if slot:IsMouseOver() then return slot.ref end end
    for _, w in pairs(cards) do
        if w:IsShown() and w.ref and w:IsMouseOver() then return w.ref end
    end
    return nil
end

function onDragStop()
    if not dragging then return end
    local d = dragging
    dragging = nil
    for _, g in ipairs(ghost) do g:Hide() end
    local to = pileUnderCursor()
    local from = to and game:smartStart(d.cards, to)   -- only the part that fits moves
    if not (from and tryMove(d.ref, d.index + from - 1, to)) then BP.refresh() end
end

---------------------------------------------------------------------------
-- Toolbar actions
---------------------------------------------------------------------------
function BP.deal()
    BP.autoRunning = false
    game.autoRunning = false
    ns.PointPopup.hide(popup)   -- card ids come back in a new deal
    game:deal()
    ns.Sound.play("shuffle")
    dismissed = {}
    afterChange()
end

function BP.newGame()
    if game and game:inProgress() then
        ns.Confirm.show("HONEYCOMB_BEECELL_NEW")
        return
    end
    BP.deal()
end

function BP.restart()
    BP.autoRunning = false
    game.autoRunning = false
    ns.PointPopup.hide(popup)   -- card ids come back in a new deal
    game:restart()
    dismissed = {}
    afterChange()
end

-- The toolbar's Restart always asks first, like Solitaire's (Leah, 2026-11-29). The Game
-- Over box's Restart doesn't ask, like the Mac's.
function BP.askRestart()
    ns.Confirm.show("HONEYCOMB_BEECELL_RESTART")
end

function BP.undo()
    if game:undoMove() then
        BP.autoRunning = false
        game.autoRunning = false
        ns.PointPopup.hide(popup)   -- like the Mac's undo
        afterChange()
    end
end

-- Like the app's HintCycling: pressing Hint while one is still showing steps to the next
-- move; otherwise it starts again from the best one (review 3, #1).
function BP.hint()
    local showing = hint ~= nil
    clearHint()
    local list = game:hints()
    if #list == 0 then
        showNotice(L.noHintsAvailable)
        BP.refresh()
        return
    end
    if not showing then BP.hintIndex = 0 end
    BP.hintIndex = ((BP.hintIndex or 0) % #list) + 1
    local h = list[BP.hintIndex]
    local dest = game:pile(h.to)
    hint = { cards = h.cards }
    if dest[#dest] then hint.card2 = dest[#dest] else hint.target = slots[refKey(h.to)].glow end
    local mine = hintToken
    BP.refresh()
    C_Timer.After(HINT_TIME, function()
        if hintToken == mine then
            clearHint()
            BP.refresh()
        end
    end)
end

function BP.autocomplete()
    if not game.autocomplete or BP.autoRunning then return end
    game.movedThisDeal = true
    game.undo[#game.undo + 1] = B.copyState(game.state)
    BP.autoRunning, game.autoRunning = true, true
    boxes.auto:Hide()
    local function step()
        if not BP.autoRunning or not game then return end
        local c, from, to = game:nextFoundationMove()
        if c then
            game:move({ c }, from, to)
            ns.Sound.play("snap")
            BP.refresh()
            C_Timer.After(0.12, step)
        else
            BP.autoRunning, game.autoRunning = false, false
            afterChange()
        end
    end
    step()
end

---------------------------------------------------------------------------
-- Building the screen
---------------------------------------------------------------------------
local function makeSlot(key, ref, x, y, h)
    local b = CreateFrame("Button", nil, panel)
    b:SetSize(CW, h or CH)
    b:SetPoint("TOPLEFT", panel, "TOPLEFT", x, y)
    b:SetFrameLevel(panel:GetFrameLevel() + 1)
    local outline = b:CreateTexture(nil, "BACKGROUND")
    outline:SetTexture(CardView.MEDIA .. "card_mask.tga")
    outline:SetTexCoord(0, 1, 0, 362 / 512)
    outline:SetPoint("TOPLEFT")
    outline:SetSize(CW, CH)
    outline:SetVertexColor(0, 0, 0, ref.kind == "cell" and 0.3 or 0.2)
    b.glow = b:CreateTexture(nil, "OVERLAY")
    b.glow:SetTexture(CardView.MEDIA .. "card_ring_thick.tga")
    b.glow:SetTexCoord(0, 1, 0, 362 / 512)
    b.glow:SetPoint("TOPLEFT")
    b.glow:SetSize(CW, CH)
    ns.CardColors.paint(b.glow, "hint")   -- an empty pile's hint ring, in Hint Highlight (feature 21)
    b.glow:Hide()
    -- The app's faint "A" on an empty foundation (51 points on its 128-wide card).
    if ref.kind == "foundation" then
        b.ace = b:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        local font = b.ace:GetFont()
        if font then b.ace:SetFont(font, math.floor(CW * 51 / 128), "") end
        b.ace:SetPoint("CENTER", b, "TOPLEFT", CW / 2, -CH / 2)
        b.ace:SetTextColor(1, 1, 1, 0.2)
        b.ace:SetText("A")
    end
    b.ref = ref
    b:SetScript("OnClick", function() onSlotClick(ref) end)
    slots[key] = b
end

local function makeBox(title, height)
    local b = CreateFrame("Frame", nil, panel)
    b:SetSize(340, height)
    b:SetPoint("CENTER", panel, "CENTER", 0, 10)
    b:SetFrameLevel(panel:GetFrameLevel() + 45)
    b:EnableMouse(true)
    ns.Banner.roundedBox(b, 0.8)   -- round corners, like the banners (Leah, 2026-11-28)
    b.title = b:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    b.title:SetPoint("TOP", 0, -18)
    b.title:SetText(title)
    b.title:SetTextColor(1, 0.85, 0)
    b.lines = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    b.lines:SetPoint("TOP", b.title, "BOTTOM", 0, -10)
    b.lines:SetWidth(310)
    b:Hide()
    return b
end

local function boxButton(box, text, onClick)
    local btn = CreateFrame("Button", nil, box, "UIPanelButtonTemplate")
    btn:SetSize(130, 26)
    btn:SetText(text)
    ns.Games.fitButton(btn, 130)
    btn:SetScript("OnClick", onClick)
    return btn
end

local function closeButton(box, key)
    local x = CreateFrame("Button", nil, box, "UIPanelCloseButton")
    x:SetPoint("TOPRIGHT", 2, 2)
    x:SetScript("OnClick", function()
        dismissed[key] = true
        box:Hide()
    end)
end

function BP.create(stage)
    panel = CreateFrame("Frame", nil, stage)
    panel:SetAllPoints()
    statusText = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    statusText:SetPoint("TOP", panel, "TOP", 0, STATUS_Y)
    noticeText = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    noticeText:SetPoint("BOTTOM", panel, "BOTTOM", 0, 50)
    for i = 1, 4 do
        makeSlot("c" .. i, { kind = "cell", i = i }, colX(i), TOP_Y)
        makeSlot("f" .. i, { kind = "foundation", i = i }, colX(4 + i), TOP_Y)
    end
    for i = 1, 8 do makeSlot("t" .. i, { kind = "tableau", i = i }, colX(i), TAB_Y, TAB_Y - BOTTOM) end
    for id = 1, 52 do
        local w = PlayingCard.create(panel, CW, CH)
        w:RegisterForClicks("LeftButtonUp")
        w:RegisterForDrag("LeftButton")
        w:SetScript("OnClick", onCardClick)
        w:SetScript("OnDoubleClick", onCardDoubleClick)
        w:SetScript("OnDragStart", onDragStart)
        w:SetScript("OnDragStop", onDragStop)
        w:Hide()
        cards[id] = w
    end
    for k = 1, 19 do   -- a whole column: 7 dealt and a run built on them
        local g = PlayingCard.create(UIParent, CW, CH)
        g:SetFrameStrata("TOOLTIP")
        g:SetFrameLevel(10 + k)
        g:EnableMouse(false)
        g:Hide()
        ghost[k] = g
    end
    ghost[1]:SetScript("OnUpdate", followCursor)
    popup = ns.PointPopup.create(panel)

    -- Toolbar, like the app's Beecell: New Game, Restart, Options, Hint, Undo.
    local function toolButton(text, w)
        local b = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
        b:SetSize(w, 26)
        b:SetText(text)
        return ns.Games.fitButton(b, w)
    end
    -- No Options button: Beecell has no variants; View Stats instead (Leah, 2026-11-28).
    buttons.new = toolButton(L.newGame, 100)
    buttons.restart = toolButton(L.restart, 84)   -- after New Game, like Solitaire (Leah, 2026-11-29)
    buttons.stats = toolButton(L.viewStats, 90)
    buttons.hint = toolButton(L.hint, 64)
    buttons.undo = toolButton(L.undo, 64)
    -- One row, centred along the bottom (Leah, 2026-11-28).
    BP.toolbar = { buttons.new, buttons.restart, buttons.stats, buttons.hint, buttons.undo }
    ns.Games.centerRow(BP.toolbar, 10)
    buttons.new:SetScript("OnClick", BP.newGame)
    buttons.restart:SetScript("OnClick", BP.askRestart)
    buttons.stats:SetScript("OnClick", function() BP.showStats() end)
    buttons.hint:SetScript("OnClick", BP.hint)
    buttons.undo:SetScript("OnClick", BP.undo)

    boxes.win = makeBox(L.youWin, 130)
    ns.Celebrate.winBox(boxes.win)
    boxButton(boxes.win, L.playAgain, function() BP.deal() end):SetPoint("BOTTOM", 0, 16)
    closeButton(boxes.win, "win")
    boxes.stuck = makeBox(L.gameOver, 140)
    boxes.stuck.lines:SetText(L.noMovesRemaining)
    boxButton(boxes.stuck, L.newGame, function() BP.deal() end):SetPoint("BOTTOMRIGHT", boxes.stuck, "BOTTOM", -4, 16)
    boxButton(boxes.stuck, L.restartGame, function() BP.restart() end):SetPoint("BOTTOMLEFT", boxes.stuck, "BOTTOM", 4, 16)
    closeButton(boxes.stuck, "stuck")
    boxes.auto = makeBox(L.victoryGuaranteed, 130)
    boxes.auto.lines:SetText(L.autocompleteBodyOther)
    boxButton(boxes.auto, L.autocompleteGame, BP.autocomplete):SetPoint("BOTTOM", 0, 16)
    closeButton(boxes.auto, "auto")

    -- Asked inside the window (UI/Confirm.lua), not with WoW's pop-up.
    ns.Confirm.register("HONEYCOMB_BEECELL_NEW", {
        parent = panel, title = L.newGameConfirmTitle, accept = L.newGame, cancel = L.cancel,
        onAccept = function() BP.deal() end,
    })
    ns.Confirm.register("HONEYCOMB_BEECELL_RESTART", {
        parent = panel, title = L.restartConfirmTitle, accept = L.restartGame, cancel = L.cancel,
        onAccept = function() BP.restart() end,
    })
    panel:SetScript("OnUpdate", function(_, elapsed)
        if not game then return end
        tickAcc = tickAcc + elapsed
        if tickAcc >= 1 then
            tickAcc = tickAcc - 1
            local before = game.state.seconds
            game:tick()
            if game.state.seconds ~= before then BP.refresh() end
        end
    end)
    -- Banners (feature 12): above the win and Game Over boxes, like the app.
    banners = ns.GameBanners.new(panel, panel, 480, function() return game ~= nil and not game.state.won end)

    panel:SetScript("OnShow", function()
        if not game then game = B.new() end
        banners.dealt(game)
        banners.shown()
        BP.refresh()
    end)
    panel:SetScript("OnHide", function()
        if dragging then
            dragging = nil
            for _, g in ipairs(ghost) do g:Hide() end
        end
        banners.hidden()
    end)
    BP.createStats(stage)
    return panel
end

-- Only the game on screen reacts in full to a No Stress change; a paused one just has
-- its clock stopped when it turns on (review 3, #2; see SolitairePanel.applySettings).
function BP.applySettings()
    local now = ns.Profile.settings().noStressMode
    if game and BP.lastNoStress ~= nil and now ~= BP.lastNoStress then
        if panel and panel:IsVisible() then
            game:noStressChanged()
        elseif now then
            game:stopTimer()
        end
    end
    BP.lastNoStress = now
    BP.refresh()
end

---------------------------------------------------------------------------
-- Statistics (the app's Beecell Statistics)
---------------------------------------------------------------------------
local statsBox

function BP.createStats(stage)
    statsBox = CreateFrame("Frame", nil, stage)
    statsBox:SetAllPoints()
    statsBox:SetFrameLevel(stage:GetFrameLevel() + 200)
    statsBox:EnableMouse(true)
    local bg = statsBox:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.05, 0.05, 0.05, 0.95)
    local title = statsBox:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOP", 0, -16)
    title:SetText(L.beecellStatisticsTitle)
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
    reset:SetScript("OnClick", function() ns.Confirm.show("HONEYCOMB_BEECELL_RESET_STATS") end)
    local close = CreateFrame("Button", nil, statsBox, "UIPanelButtonTemplate")
    close:SetSize(100, 24)
    close:SetPoint("BOTTOMRIGHT", -16, 12)
    close:SetText(L.close)
    ns.Games.fitButton(close)
    close:SetScript("OnClick", function() statsBox:Hide() end)
    statsBox:Hide()
    ns.Confirm.register("HONEYCOMB_BEECELL_RESET_STATS", {
        parent = statsBox, title = L.resetStatisticsTitle, body = L.resetStatisticsBodyGeneric,
        accept = L.reset, cancel = L.cancel,
        onAccept = function()
            B.db().stats = {}
            B.db()
            BP.showStats()
        end,
    })
    BP.statsBox = statsBox
end

function BP.showStats()
    local st = B.stats()
    local rate = st.gamesPlayed > 0 and math.floor(st.gamesWon * 100 / st.gamesPlayed + 0.5) or 0
    local avg = st.winningGamesCount > 0 and math.floor(st.totalWinningTime / st.winningGamesCount + 0.5) or 0
    local rows = {
        { L.gamesPlayedColon, st.gamesPlayed }, { L.gamesWonColon, st.gamesWon },
        { L.winPercentageColon, rate .. "%" }, { L.currentStreakColon, st.currentStreak },
        { L.longestStreakColon, st.longestStreak },
        { L.fastestWinColon, st.shortestWinTime > 0 and K.timeText(st.shortestWinTime) or "-" },
        { L.avgWinningTimeColon, avg > 0 and K.timeText(avg) or "-" },
        { L.highScoreColon, st.highScore },
    }
    for k, r in ipairs(statsBox.rows) do
        local row = rows[k]
        r.label:SetText(row and row[1] or "")
        r.value:SetText(row and tostring(row[2]) or "")
    end
    statsBox:Show()
end

ns.Games.register({
    key = "beecell", label = L.gamemodeBeecellDisplay, order = 3,
    -- The table bee, like the Mac's Beecell watermark (scale 1.297 of the board, 110 points
    -- below centre in its 1190 x 1091 window), scaled to WoW's 600 x 430 table.
    bee = { size = 261, y = -45 },
    create = function(stage) return BP.create(stage) end,
    save = function() return B.save(game) end,
    load = function(t)
        local g = B.load(t)
        if g then game = g end
    end,
    showStats = function() BP.showStats() end,
    hideStats = function() if statsBox then statsBox:Hide() end end,
    applySettings = function() BP.applySettings() end,
})

BP._test = {
    game = function() return game end,
    setGame = function(g) game = g end,
    cards = cards, slots = slots, boxes = boxes, buttons = buttons, ghost = ghost,
    status = function() return statusText:GetText() end,
    onCardClick = onCardClick, onCardDoubleClick = onCardDoubleClick, onSlotClick = onSlotClick,
    onDragStart = onDragStart, onDragStop = onDragStop,
    selected = function() return selected end,
    banners = function() return banners end,
    popup = function() return popup end,
    statsBox = function() return statsBox end,
}
