-- Solitaire's screen (feature 8), like the Mac's GameView: the stock, waste and four
-- foundations along the top, seven columns below, a status bar (score or bankroll, moves,
-- time; hidden in No Stress Mode) and the toolbar (New Game, Restart, Options, Hint,
-- Undo). Click a card then where it goes, or drag it; double-click sends a card to a
-- foundation; click the stock to draw. The rules are Game/Klondike.lua.
--
-- It's a game in UI/Games.lua (order 2): its timer only runs while its panel is on
-- screen, and an unfinished deal is saved on logout / reload.
local _, ns = ...
local L, K, PlayingCard, CardView = ns.L, ns.Klondike, ns.PlayingCard, ns.CardView

local SP = {}
ns.SolitairePanel = SP

-- Layout (the window's stage is 600 x 430).
local CW, CH = 72, 102
local GAP, MARGIN = 11, 15
local STATUS_Y = -6
local TOP_Y = -26                       -- the stock / waste / foundations row
local TAB_Y = TOP_Y - CH - 12           -- the columns
local BOTTOM = -(430 - 48)              -- the columns stop above the toolbar
local DOWN_GAP, UP_GAP = 7, 18          -- column fan for face-down / face-up cards
local FAN = 14                          -- Draw Three's waste fan
local HINT_TIME = 2.0

local panel, game
local cards = {}                        -- card id -> PlayingCard widget
local slots = {}                        -- "stock", "waste", "f1".."f4", "t1".."t7" -> drop/click button
local statusText, noticeText, exhausted, recycleIcon
local buttons = {}
local boxes = {}
local ghost = {}
local selected                          -- { ref, index }
local dragging                          -- { ref, index, cards, dx, dy }
local hint, hintToken = nil, 0
local nudge, nudgeToken = false, 0       -- the glow on an unused stock
local NUDGE_DELAY, NUDGE_TIME = 5, 3     -- the app's: after 5 idle seconds, for 3 seconds
local tickAcc = 0
local popup
local banners                           -- this game's banners (UI/GameBanners.lua, feature 12)

local function cardX(col) return MARGIN + (col - 1) * (CW + GAP) end
local function refKey(ref)
    if ref.kind == "foundation" then return "f" .. ref.i end
    if ref.kind == "tableau" then return "t" .. ref.i end
    return ref.kind
end
local function sameRef(a, b) return a and b and a.kind == b.kind and a.i == b.i end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------
-- The fan step for column `i`: shrinks when a long column wouldn't fit above the toolbar.
local function fanSteps(col)
    local downs, ups = 0, 0
    for k = 1, #col - 1 do
        if col[k].up then ups = ups + 1 else downs = downs + 1 end
    end
    local room = (TAB_Y - BOTTOM) - CH
    local need = downs * DOWN_GAP + ups * UP_GAP
    local f = (need > room and need > 0) and room / need or 1
    return DOWN_GAP * f, UP_GAP * f
end

local function place(w, x, y, level)
    w:ClearAllPoints()
    w:SetPoint("TOPLEFT", panel, "TOPLEFT", x, y)
    w:SetFrameLevel(panel:GetFrameLevel() + level)
end

function SP.refresh()
    if not panel or not game then return end
    local s = game.state
    local lifted, drawn = {}, {}
    if dragging then for _, c in ipairs(dragging.cards) do lifted[c.id] = true end end

    -- Cards are drawn first and only the ones not drawn are hidden afterwards, so a card on
    -- screen (the one being dragged included) is never hidden and shown again: in WoW that
    -- could end a drag (review 3, #6).
    local function show(c, x, y, level, covered)
        local w = cards[c.id]
        drawn[c.id] = true
        w.covered = covered or false   -- partly under another card: no creature back
        w:SetCard(c)
        place(w, x, y, level)
        w:SetAlpha(lifted[c.id] and 0 or 1)
        w.hintRing:Hide()
        w.ring:Hide()
        return w
    end
    -- Stock: the top card's back (empty: a recycle sign, or "Stock Exhausted").
    if #s.stock > 0 then
        local w = show(s.stock[#s.stock], cardX(1), TOP_Y, 3)
        w.ref, w.index = { kind = "stock" }, #s.stock
    end
    recycleIcon:SetShown(#s.stock == 0 and game:canRecycle())
    exhausted:SetShown(#s.stock == 0 and not game:canRecycle())
    -- Waste: Draw Three fans the last batch.
    local n = s.wasteShown > 0 and s.wasteShown or math.min(1, #s.waste)
    if s.drawMode == "one" then n = math.min(1, #s.waste) end
    for k = 1, n do
        local idx = #s.waste - n + k
        local c = s.waste[idx]
        local w = show(c, cardX(2) + (k - 1) * FAN, TOP_Y, 3 + k)
        w.ref, w.index = { kind = "waste" }, idx
    end
    -- Foundations: their top cards.
    for i = 1, 4 do
        local f = s.foundations[i]
        slots["f" .. i].ace:SetShown(#f == 0)
        if #f > 0 then
            local w = show(f[#f], cardX(3 + i), TOP_Y, 3)
            w.ref, w.index = { kind = "foundation", i = i }, #f
        end
    end
    -- Columns, fanned.
    for i = 1, 7 do
        local col = s.tableau[i]
        local down, up = fanSteps(col)
        local y = TAB_Y
        for k, c in ipairs(col) do
            local w = show(c, cardX(i), y, 3 + k, k < #col)
            w.ref, w.index = { kind = "tableau", i = i }, k
            y = y - (c.up and up or down)
        end
    end
    for id, w in pairs(cards) do if not drawn[id] then w:Hide() end end
    -- Selection outline on every picked-up card.
    if selected then
        local pile = game:pile(selected.ref)
        local last = selected.ref.kind == "tableau" and #pile or selected.index
        for k = selected.index, last do
            local c = pile[k]
            if c and cards[c.id] then cards[c.id].ring:Show() end
        end
    end
    -- The hint's rings: every card to move and the card it goes onto. Drawn here so the
    -- clock's refresh every second keeps both (review 3, #4).
    for _, c in ipairs(hint and hint.cards or {}) do
        if cards[c.id] then cards[c.id].hintRing:Show() end
    end
    if hint and hint.card2 and cards[hint.card2.id] then cards[hint.card2.id].hintRing:Show() end
    if hint and hint.target then hint.target:Show() end
    local top = s.stock[#s.stock]
    if nudge and top and cards[top.id] and not ns.Profile.settings().hideHintButton then
        cards[top.id].hintRing:Show()
    end

    -- Status bar (hidden in No Stress Mode, like the app).
    if ns.Profile.settings().noStressMode then
        statusText:SetText("")
    else
        local scorePart = game:vegas()
            and ("%s  |cffffffff%s|r"):format(L.statusBankroll, K.money(K.bankroll))
            or ("%s  |cffffffff%d|r"):format(L.scoreLabel, s.score)
        statusText:SetText(("%s      %s  |cffffffff%d|r      %s  |cffffffff%s|r"):format(
            scorePart, L.movesLabel, s.moves, L.timeLabel, K.timeText(s.seconds)))
    end
    buttons.undo:SetEnabled(game:canUndo())
    buttons.hint:SetShown(not ns.Profile.settings().hideHintButton)
    ns.Games.centerRow(SP.toolbar, 10)   -- re-centred when Hint comes or goes
    buttons.hint:SetEnabled(not s.won)
    SP.updateBoxes()
    ns.PointPopup.keepOnTop(popup, function(ref) return game:pile(ref) end)
end

---------------------------------------------------------------------------
-- End-of-game and autocomplete boxes (the app's overlays)
---------------------------------------------------------------------------
local dismissed = {}

function SP.updateBoxes()
    local s = game.state
    local winning = s.won
    boxes.win:SetShown(winning and not dismissed.win)
    if winning then
        local scorePart = game:vegas() and L.bankrollFmt:format(K.money(K.bankroll)) or L.scoreFmt:format(tostring(s.score))
        boxes.win.lines:SetText(ns.Profile.settings().noStressMode and scorePart
            or L.winSummaryWithTimeFmt:format(scorePart, K.timeText(s.seconds)))
    end
    local stuck = game.stuck and not winning and not dismissed.stuck
    boxes.stuck:SetShown(stuck)
    if stuck then
        boxes.stuck.lines:SetText(L.noMovesRemaining ..
            (game:vegas() and ("\n|cffffd100" .. L.finalBankrollFmt:format(K.money(K.bankroll)) .. "|r") or ""))
    end
    boxes.auto:SetShown(game.autocomplete and not winning and not dismissed.auto and not SP.autoRunning)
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

---------------------------------------------------------------------------
-- Actions
---------------------------------------------------------------------------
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
    if not delta or delta == 0 or not ns.Profile.settings().honeyMode or SP.autoRunning then return end
    local w = card and cards[card.id]
    if not w then return end
    local text
    if game:vegas() then
        text = (delta > 0 and "+$" or "-$") .. math.floor(math.abs(delta) / 100)
    else
        text = (delta > 0 and "+" or "") .. delta
    end
    ns.PointPopup.show(popup, w, card, text)
end

local function stopNudge()
    nudgeToken = nudgeToken + 1
    nudge = false
end

-- Never used the stock? It glows after 5 idle seconds, once a game, and not with Hide Hint
-- Button on (the app's scheduleIdleStockHint). Every move starts the 5 seconds again.
local function scheduleNudge()
    stopNudge()
    local function eligible()
        return game and not game.hasDrawn and not game.nudged and not game.state.won
            and not ns.Profile.settings().hideHintButton
    end
    if not eligible() then return end
    local mine = nudgeToken
    C_Timer.After(NUDGE_DELAY, function()
        if nudgeToken ~= mine or not panel:IsVisible() or not eligible() then return end
        game.nudged, nudge = true, true
        SP.refresh()
        C_Timer.After(NUDGE_TIME, function()
            if nudgeToken == mine then nudge = false; SP.refresh() end
        end)
    end)
end

-- The Mac's win: bouncing cards from the foundations, and confetti.
local function celebrate(foundations)
    local piles = {}
    for i = 1, 4 do
        piles[i] = { x = cardX(3 + i) + CW / 2, y = -TOP_Y + CH / 2, cards = foundations[i] }
    end
    ns.Celebrate.cascade(panel, CW, CH, piles)
    ns.Celebrate.confetti(panel)
end

-- /hcb party (Leah, 2026-12-01): the win show without a win: all 52 cards bounce off the
-- foundations, with confetti. No win box; the deal and the stats don't change.
function SP.party()
    local full = {}
    for i, suit in ipairs(ns.Klondike.SUITS) do
        full[i] = {}
        for rank = 1, 13 do full[i][rank] = { suit = suit, rank = rank } end
    end
    celebrate(full)
end

local function afterChange()
    selected = nil
    scheduleNudge()
    clearHint()
    if game.justWon then
        game.justWon = nil
        ns.Sound.play("victory")
        celebrate(game.state.foundations)
        if banners then banners.won(K.stats().gamesWon) end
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
    SP.refresh()
end

-- A click on the board while a banner is up only dismisses the banner (the app's
-- tap-catcher).
local function bannerSwallows()
    return banners and banners.clickDismiss()
end

-- What the popup shows for a move, like the app's updatePointPopup: the move's own points
-- on the moved card, which win over a card turned over underneath (one popup at a time);
-- a turned-over card's +5 only when the move itself scored nothing. So a move up that
-- also turns a card over shows +10, not +15 (review 3, #13). Points as K scores them.
local function popupFor(fromKind, toKind, moved, revealed)
    local vegas = game:vegas()
    if toKind == "foundation" and fromKind ~= "foundation" then return vegas and 500 or 10, moved end
    if fromKind == "foundation" and toKind == "tableau" then return vegas and -500 or -15, moved end
    if vegas then return nil end
    if fromKind == "waste" and toKind == "tableau" then return 5, moved end
    if revealed then return 5, revealed end
    return nil
end

local function tryMove(fromRef, index, toRef)
    local moving = game:pickUp(fromRef, index)
    if not moving or sameRef(fromRef, toRef) then return false end
    local delta, revealed = game:move(moving, fromRef, toRef)
    if not delta then return false end
    ns.Sound.play("snap")
    afterChange()
    pointPopup(popupFor(fromRef.kind, toRef.kind, moving[#moving], revealed))
    return true
end

function SP.draw()
    if not game or game.state.won then return end
    local recycling = #game.state.stock == 0
    if game:draw() then
        if recycling then ns.Sound.play("shuffle") end
        afterChange()
    end
end

local function onCardClick(w)
    if dragging or not w.ref then return end
    if bannerSwallows() then return end
    if w.ref.kind == "stock" then SP.draw() return end
    if selected then
        if sameRef(selected.ref, w.ref) then
            selected = nil
            SP.refresh()
            return
        end
        if tryMove(selected.ref, selected.index, w.ref) then return end
    end
    if game:pickUp(w.ref, w.index) then
        selected = { ref = w.ref, index = w.index }
    else
        selected = nil
    end
    SP.refresh()
end

local function onCardDoubleClick(w)
    if not w.ref or w.ref.kind == "stock" or w.ref.kind == "foundation" then return end
    if bannerSwallows() then return end
    local pile = game:pile(w.ref)
    if w.index ~= #pile then return end
    local card = pile[#pile]
    local fromKind = w.ref.kind   -- read now: the refresh moves the card's ref to the foundation
    local delta = game:toFoundation(w.ref)
    if delta then
        ns.Sound.play("snap")
        afterChange()
        pointPopup(popupFor(fromKind, "foundation", card))
    end
end

local function onSlotClick(ref)
    if bannerSwallows() then return end
    if ref.kind == "stock" then SP.draw() return end
    if selected and tryMove(selected.ref, selected.index, ref) then return end
    selected = nil
    SP.refresh()
end

---------------------------------------------------------------------------
-- Dragging: a stack of ghost cards follows the cursor; drop on a pile
---------------------------------------------------------------------------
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

-- Each frame while dragging: follow the cursor. If the mouse button is already up, the
-- drop happens here, so a missed OnDragStop can't leave a card stuck on the cursor
-- (review 3, #6). WoW's own OnDragStop then finds nothing left to do.
local function followCursor()
    if dragging and not IsMouseButtonDown("LeftButton") then
        onDragStop()
        return
    end
    moveGhost()
end

local function onDragStart(w)
    if not w.ref or w.ref.kind == "stock" or game.state.won then return end
    -- A drag closes a banner and carries on (a plain click only closes it, like the
    -- app; WoW-only, Leah 2026-11-27).
    if banners then banners.clickDismiss() end
    local moving = game:pickUp(w.ref, w.index)
    if not moving then return end
    -- The ghosts take the window's zoom (feature 11), so they match the cards on screen;
    -- everything here is in the dragged card's own units.
    local x, y = GetCursorPosition()
    local scale = w:GetEffectiveScale()
    for _, g in ipairs(ghost) do g:SetScale(scale / UIParent:GetEffectiveScale()) end
    local left, top = w:GetLeft() or 0, w:GetTop() or 0
    dragging = { ref = w.ref, index = w.index, cards = moving, dx = x / scale - left, dy = y / scale - top }
    selected = nil
    for k, g in ipairs(ghost) do
        local c = moving[k]
        if c then g:SetCard(c) g:Show() else g:Hide() end
    end
    moveGhost()
    SP.refresh()
end

-- The pile under the cursor: a slot, or any card shown on a pile.
local function pileUnderCursor()
    for key, slot in pairs(slots) do
        if slot:IsMouseOver() then return slot.ref end
    end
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
    if not (from and tryMove(d.ref, d.index + from - 1, to)) then SP.refresh() end
end

---------------------------------------------------------------------------
-- Toolbar actions
---------------------------------------------------------------------------
function SP.newGame()
    if game and game:inProgress() then
        ns.Confirm.show("HONEYCOMB_SOLITAIRE_NEW")
        return
    end
    SP.deal()
end

function SP.deal()
    SP.autoRunning, game.autoRunning = false, false
    ns.PointPopup.hide(popup)   -- card ids come back in a new deal
    game:deal(true)
    ns.Sound.play("shuffle")
    dismissed = {}
    afterChange()
end

function SP.restart()
    ns.Confirm.show("HONEYCOMB_SOLITAIRE_RESTART")
end

-- The same deal again, no question (the Game Over box, like the app's).
function SP.doRestart()
    SP.autoRunning, game.autoRunning = false, false
    ns.PointPopup.hide(popup)   -- card ids come back in a new deal
    game:restart()
    dismissed = {}
    afterChange()
end

function SP.undo()
    if game:undoMove() then
        SP.autoRunning, game.autoRunning = false, false
        ns.PointPopup.hide(popup)   -- like the Mac's undo
        afterChange()
    end
end

-- Like the app's HintCycling: pressing Hint while one is still showing steps to the next
-- move; otherwise it starts again from the best one (review 3, #1).
function SP.hint()
    local showing = hint ~= nil
    clearHint()
    local list = game:hints()
    if #list == 0 then
        showNotice(L.noHintsAvailable)
        SP.refresh()
        return
    end
    if not showing then SP.hintIndex = 0 end
    SP.hintIndex = ((SP.hintIndex or 0) % #list) + 1
    local h = list[SP.hintIndex]
    if h.stock then
        hint = { cards = { game.state.stock[#game.state.stock] } }
        if not hint.cards[1] then hint.target = slots.stock.glow end
    else
        local dest = game:pile(h.to)
        local destTop = dest[#dest]
        hint = { cards = h.cards }
        if destTop then hint.card2 = destTop else hint.target = slots[refKey(h.to)].glow end
    end
    local mine = hintToken
    SP.refresh()
    C_Timer.After(HINT_TIME, function()
        if hintToken == mine then
            clearHint()
            SP.refresh()
        end
    end)
end

-- Autocomplete: every remaining card goes up, one at a time.
function SP.autocomplete()
    if not game.autocomplete or SP.autoRunning then return end
    game:beginAutocomplete()
    SP.autoRunning = true
    boxes.auto:Hide()
    local function step()
        if not SP.autoRunning or not game then return end
        local c, from, to = game:nextFoundationMove()
        if c then
            game:move({ c }, from, to)
            ns.Sound.play("snap")
            SP.refresh()
            C_Timer.After(0.12, step)
        else
            SP.autoRunning, game.autoRunning = false, false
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
    outline:SetVertexColor(0, 0, 0, 0.2)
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
    return b
end

local function toolButton(text, w)
    local b = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    b:SetSize(w, 26)
    b:SetText(text)
    return ns.Games.fitButton(b, w)
end

function SP.create(stage)
    panel = CreateFrame("Frame", nil, stage)
    panel:SetAllPoints()

    statusText = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    statusText:SetPoint("TOP", panel, "TOP", 0, STATUS_Y)
    noticeText = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    noticeText:SetPoint("BOTTOM", panel, "BOTTOM", 0, 50)

    makeSlot("stock", { kind = "stock" }, cardX(1), TOP_Y)
    makeSlot("waste", { kind = "waste" }, cardX(2), TOP_Y)
    for i = 1, 4 do makeSlot("f" .. i, { kind = "foundation", i = i }, cardX(3 + i), TOP_Y) end
    for i = 1, 7 do makeSlot("t" .. i, { kind = "tableau", i = i }, cardX(i), TAB_Y, TAB_Y - BOTTOM) end
    recycleIcon = slots.stock:CreateTexture(nil, "ARTWORK")
    recycleIcon:SetTexture("Interface\\Buttons\\UI-RefreshButton")
    recycleIcon:SetSize(28, 28)
    recycleIcon:SetPoint("CENTER", slots.stock, "TOPLEFT", CW / 2, -CH / 2)
    recycleIcon:SetAlpha(0.6)
    exhausted = slots.stock:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    exhausted:SetPoint("CENTER", slots.stock, "TOPLEFT", CW / 2, -CH / 2)
    exhausted:SetText(L.stockExhausted)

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
    for k = 1, 13 do
        local g = PlayingCard.create(UIParent, CW, CH)
        g:SetFrameStrata("TOOLTIP")
        g:SetFrameLevel(10 + k)
        g:EnableMouse(false)
        g:Hide()
        ghost[k] = g
    end
    ghost[1]:SetScript("OnUpdate", followCursor)

    popup = ns.PointPopup.create(panel)

    -- Toolbar, like the app's: New Game, Restart, Options, Hint, Undo.
    buttons.new = toolButton(L.newGame, 100)
    buttons.restart = toolButton(L.restart, 84)
    buttons.options = toolButton(L.options, 84)
    buttons.stats = toolButton(L.viewStats, 90)   -- next to Options (Leah, 2026-11-28)
    buttons.hint = toolButton(L.hint, 64)
    buttons.undo = toolButton(L.undo, 64)
    -- One row, centred along the bottom (Leah, 2026-11-28).
    SP.toolbar = { buttons.new, buttons.restart, buttons.options, buttons.stats, buttons.hint, buttons.undo }
    ns.Games.centerRow(SP.toolbar, 10)
    buttons.new:SetScript("OnClick", SP.newGame)
    buttons.restart:SetScript("OnClick", SP.restart)
    buttons.options:SetScript("OnClick", function() ns.OptionsPanel.open() end)
    buttons.stats:SetScript("OnClick", function() SP.showStats() end)
    buttons.hint:SetScript("OnClick", SP.hint)
    buttons.undo:SetScript("OnClick", SP.undo)

    -- The app's overlays.
    boxes.win = makeBox(L.youWin, 130)
    ns.Celebrate.winBox(boxes.win)
    boxButton(boxes.win, L.playAgain, function() SP.deal() end):SetPoint("BOTTOM", 0, 16)
    closeButton(boxes.win, "win")
    boxes.stuck = makeBox(L.gameOver, 150)
    local ng = boxButton(boxes.stuck, L.newGame, function() SP.deal() end)
    ng:SetPoint("BOTTOMRIGHT", boxes.stuck, "BOTTOM", -4, 16)
    local rg = boxButton(boxes.stuck, L.restartGame, function() SP.doRestart() end)
    rg:SetPoint("BOTTOMLEFT", boxes.stuck, "BOTTOM", 4, 16)
    closeButton(boxes.stuck, "stuck")
    boxes.auto = makeBox(L.victoryGuaranteed, 130)   -- the app's title (review 3, #13)
    boxes.auto.lines:SetText(L.autocompleteBodyKlondike)
    boxButton(boxes.auto, L.autocompleteGame, SP.autocomplete):SetPoint("BOTTOM", 0, 16)
    closeButton(boxes.auto, "auto")

    -- Questions inside the window (UI/Confirm.lua), not WoW's pop-ups.
    ns.Confirm.register("HONEYCOMB_SOLITAIRE_NEW", {
        parent = panel, title = L.newGameConfirmTitle, accept = L.newGame, cancel = L.cancel,
        onAccept = function() SP.deal() end,
    })
    ns.Confirm.register("HONEYCOMB_SOLITAIRE_RESTART", {
        parent = panel, title = L.restartConfirmTitle, accept = L.restartGame, cancel = L.cancel,
        onAccept = function() SP.doRestart() end,
    })
    ns.Confirm.register("HONEYCOMB_SOLITAIRE_OPTIONS", {
        parent = panel, title = L.newGameConfirmTitle, accept = L.newGame, cancel = L.cancel,
        onAccept = function()
            local p = SP.pendingOptions
            SP.pendingOptions = nil
            if p then SP.applyOptions(p[1], p[2]) end
        end,
        onCancel = function() SP.pendingOptions = nil end,
    })

    -- The timer ticks only while this panel is on screen (another tab or a closed window
    -- pauses it, Leah's choice).
    panel:SetScript("OnUpdate", function(_, elapsed)
        if not game then return end
        tickAcc = tickAcc + elapsed
        if tickAcc >= 1 then
            tickAcc = tickAcc - 1
            local before = game.state.seconds
            game:tick()
            if game.state.seconds ~= before then SP.refresh() end
        end
    end)
    -- Banners (feature 12): above the win and Game Over boxes, like the app.
    banners = ns.GameBanners.new(panel, panel, 480, function() return game ~= nil and not game.state.won end)

    -- First time on screen: deal (an unfinished deal from last time was loaded already).
    panel:SetScript("OnShow", function()
        if not game then game = K.new() end
        banners.dealt(game)
        banners.shown()
        scheduleNudge()
        SP.refresh()
    end)
    panel:SetScript("OnHide", function()
        stopNudge()
        if dragging then
            dragging = nil
            for _, g in ipairs(ghost) do g:Hide() end
        end
        banners.hidden()
    end)
    SP.createStats(stage)
    return panel
end

---------------------------------------------------------------------------
-- Options: Draw One / Draw Three and Vegas Scoring (in the shared Options screen)
---------------------------------------------------------------------------
local function applyOptions(drawMode, vegas)
    local o = K.options()
    local vegasChanged = (o.vegas ~= vegas)
    local drawChanged = (o.drawMode ~= drawMode)
    o.drawMode, o.vegas = drawMode, vegas
    if not game then return end
    if vegasChanged then
        K.bankroll = 0               -- a fresh bankroll entering or leaving Vegas
        game:deal(false)              -- an options re-deal: not a new game played
        dismissed = {}
        afterChange()
    elseif drawChanged then
        game:deal(true)
        dismissed = {}
        afterChange()
    end
end

SP.options = {
    create = function(parent)
        local f = CreateFrame("Frame", nil, parent)
        f:SetSize(260, 110)
        f:SetPoint("TOPLEFT", parent, "TOP", 40, -186)
        local label = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        label:SetPoint("TOPLEFT", 0, 0)
        label:SetText(L.drawModeLabel)
        local function radio(text, y)
            local cb = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
            cb:SetSize(24, 24)
            cb:SetPoint("TOPLEFT", 4, y)
            local t = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            t:SetPoint("LEFT", cb, "RIGHT", 4, 0)
            t:SetText(text)
            return cb
        end
        f.one = radio(L.drawOne, -18)
        f.three = radio(L.drawThree, -42)
        f.one:SetScript("OnClick", function() f.one:SetChecked(true) f.three:SetChecked(false) end)
        f.three:SetScript("OnClick", function() f.three:SetChecked(true) f.one:SetChecked(false) end)
        f.vegas = radio(L.vegasScoringMode, -72)
        return f
    end,
    load = function(f)
        local o = K.options()
        f.one:SetChecked(o.drawMode == "one")
        f.three:SetChecked(o.drawMode ~= "one")
        f.vegas:SetChecked(o.vegas)
    end,
    -- After OK. A change that deals a new game asks "Start a new game?" first when a game
    -- is in progress (the app's rule).
    commit = function(f)
        local drawMode = f.one:GetChecked() and "one" or "three"
        local vegas = f.vegas:GetChecked() and true or false
        local o = K.options()
        if drawMode == o.drawMode and vegas == o.vegas then return end
        if game and game:inProgress() then
            SP.pendingOptions = { drawMode, vegas }
            ns.Confirm.show("HONEYCOMB_SOLITAIRE_OPTIONS")
        else
            applyOptions(drawMode, vegas)
        end
    end,
}
SP.applyOptions = applyOptions   -- for the "Start a new game?" question made in SP.create

-- Shared settings changed in Options; the timer reacts only when No Stress Mode itself
-- changed (the app's reactToNoStressModeChange). Like the app, only the game on screen
-- reacts in full. A game paused on another tab just has its clock stopped when No Stress
-- turns on (its time isn't wiped); a move made later with No Stress on marks it untimed
-- (review 3, #2).
function SP.applySettings()
    local now = ns.Profile.settings().noStressMode
    if game and SP.lastNoStress ~= nil and now ~= SP.lastNoStress then
        if panel and panel:IsVisible() then
            game:noStressChanged()
        elseif now then
            game:stopTimer()
        end
    end
    SP.lastNoStress = now
    SP.refresh()
end

---------------------------------------------------------------------------
-- Statistics (the app's Klondike Statistics)
---------------------------------------------------------------------------
local statsBox

function SP.createStats(stage)
    statsBox = CreateFrame("Frame", nil, stage)
    statsBox:SetAllPoints()
    statsBox:SetFrameLevel(stage:GetFrameLevel() + 200)
    statsBox:EnableMouse(true)
    local bg = statsBox:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.05, 0.05, 0.05, 0.95)
    local title = statsBox:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOP", 0, -16)
    title:SetText(L.klondikeStatisticsTitle)
    statsBox.rows = {}
    for k = 1, 9 do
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
    reset:SetScript("OnClick", function() ns.Confirm.show("HONEYCOMB_SOLITAIRE_RESET_STATS") end)
    local close = CreateFrame("Button", nil, statsBox, "UIPanelButtonTemplate")
    close:SetSize(100, 24)
    close:SetPoint("BOTTOMRIGHT", -16, 12)
    close:SetText(L.close)
    ns.Games.fitButton(close)
    close:SetScript("OnClick", function() statsBox:Hide() end)
    statsBox:Hide()
    ns.Confirm.register("HONEYCOMB_SOLITAIRE_RESET_STATS", {
        parent = statsBox, title = L.resetStatisticsTitle, body = L.resetStatisticsBodyGeneric,
        accept = L.reset, cancel = L.cancel,
        onAccept = function()
            local d = K.db()
            d.stats = {}
            d.highScore, d.highScoreVegas = 0, K.VEGAS_BUY_IN
            K.db()
            SP.showStats()
        end,
    })
    SP.statsBox = statsBox
end

function SP.showStats()
    local st, d = K.stats(), K.db()
    local rate = st.gamesPlayed > 0 and math.floor(st.gamesWon * 100 / st.gamesPlayed + 0.5) or 0
    local avg = st.winningGamesCount > 0 and math.floor(st.totalWinningTime / st.winningGamesCount + 0.5) or 0
    local vegas = K.options().vegas
    local rows = {
        { L.gamesPlayedColon, st.gamesPlayed }, { L.gamesWonColon, st.gamesWon },
        { L.winPercentageColon, rate .. "%" }, { L.currentStreakColon, st.currentStreak },
        { L.longestStreakColon, st.longestStreak },
        { L.fastestWinColon, st.shortestWinTime > 0 and K.timeText(st.shortestWinTime) or "-" },
        { L.avgWinningTimeColon, avg > 0 and K.timeText(avg) or "-" },
        { L.highScoreColon, vegas and K.money(d.highScoreVegas) or tostring(d.highScore) },
        vegas and { L.vegasBankrollLabel, K.money(K.bankroll) } or nil,
    }
    for k, r in ipairs(statsBox.rows) do
        local row = rows[k]
        r.label:SetText(row and row[1] or "")
        r.value:SetText(row and tostring(row[2]) or "")
    end
    statsBox:Show()
end

---------------------------------------------------------------------------
-- The game, for Games.lua
---------------------------------------------------------------------------
ns.Games.register({
    key = "solitaire", label = L.gameSolitaire, order = 2,
    -- The table bee, like the Mac's Klondike watermark (scale 1.271 of the board, 110 points
    -- below centre in its 1050 x 1087 window), scaled to WoW's 600 x 430 table.
    bee = { size = 256, y = -45 },
    create = function(stage) return SP.create(stage) end,
    save = function() return K.save(game) end,
    load = function(t)
        local g = K.load(t)
        if g then game = g end
    end,
    options = SP.options,
    showStats = function() SP.showStats() end,
    hideStats = function() if statsBox then statsBox:Hide() end end,
    applySettings = function() SP.applySettings() end,
})

-- For the offline tests.
SP._test = {
    game = function() return game end,
    setGame = function(g) game = g end,
    cards = cards, slots = slots, boxes = boxes, buttons = buttons, ghost = ghost,
    status = function() return statusText:GetText() end,
    notice = function() return noticeText:GetText() end,
    onCardClick = onCardClick, onCardDoubleClick = onCardDoubleClick, onSlotClick = onSlotClick,
    onDragStart = onDragStart, onDragStop = onDragStop,
    selected = function() return selected end,
    banners = function() return banners end,
    popup = function() return popup end,
    statsBox = function() return statsBox end,
}
