-- The Honeycomb window: a standard WoW frame with the app's green felt inside, your
-- hand on the left (2-2-1, like the app), the 3x3 board in the middle and the
-- opponent's hand on the right. Play a card by clicking it then a cell, or by dragging
-- it onto the board.
local _, ns = ...
local L, Board, Match, AIRunner, CardView, Profile = ns.L, ns.Board, ns.Match, ns.AIRunner, ns.CardView, ns.Profile
local PLAYER, OPPONENT = Board.PLAYER, Board.OPPONENT

local UI = {}
ns.UI = UI

-- Layout (WoW UI units). Cards keep the app's 128:181 shape.
local CARD_W, CARD_H = 72, 102
local BOARD_GAP, HAND_GAP = 8, 4
local MARGIN, COL_GAP = 16, 20
local HEADER_H, FOOTER_H = 44, 44
local HAND_W = 2 * CARD_W + HAND_GAP
local BOARD_W = 3 * CARD_W + 2 * BOARD_GAP
local BOARD_H = 3 * CARD_H + 2 * BOARD_GAP
local CONTENT_W = 2 * MARGIN + 2 * HAND_W + 2 * COL_GAP + BOARD_W
local CONTENT_H = HEADER_H + BOARD_H + FOOTER_H
local FELT = { 0.0, 0.5, 0.0 }   -- the app's Felt Green
local OPPONENT_MOVE_DELAY = 2.5  -- the app's pause before the opponent's move (seconds)

local frame, content
local cells, playerCards, opponentCards = {}, {}, {}
local ghost, statusText, playerLabel, opponentLabel, mainButton
local selected, dragging, justDragged = nil, nil, false
local showFirstMove = false

-- Hand slot k's offset from the hand column's top-left (2 on top, 2 below, 1 centered).
local function handOffset(k)
    local col = (k - 1) % 2
    local row = math.floor((k - 1) / 2)
    if k == 5 then return (CARD_W + HAND_GAP) / 2, -2 * (CARD_H + HAND_GAP) end
    return col * (CARD_W + HAND_GAP), -row * (CARD_H + HAND_GAP)
end

local function match() return UI.match end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------
function UI.refresh()
    if not frame then return end
    local m = match()
    for i = 1, 9 do
        local card = cells[i].card
        if m then
            local data, owner, _, mod, fd = Board.cell(m.board, i)
            card:SetCard(data or nil, owner, fd, mod)
        else
            card:SetCard(nil)
        end
    end
    for k = 1, 5 do
        local pc, oc = playerCards[k], opponentCards[k]
        pc:SetCard(m and m.playerHand[k] or nil, PLAYER, false)
        pc:SetSelected(selected == k)
        pc:SetAlpha(dragging == k and 0.35 or 1)
        -- Without the Open rules the opponent's cards stay face down.
        oc:SetCard(m and m.opponentHand[k] or nil, OPPONENT, true)
    end

    if not m then
        playerLabel:SetText(L.you)
        opponentLabel:SetText(L.honeyBee)
        statusText:SetText(L.pressStart)
        mainButton:SetText(L.startMatch)
        return
    end
    local p, o = m:scores()
    playerLabel:SetText(("%s  |cffffffff%d|r"):format(L.you, p))
    opponentLabel:SetText(("%s  |cffffffff%d|r"):format(L.honeyBee, o))
    mainButton:SetText(L.newMatch)
    if m.state == "over" then
        local text = m.outcome == "win" and L.youWin or (m.outcome == "loss" and L.youLose or L.tie)
        statusText:SetText(text)
    elseif showFirstMove then
        statusText:SetText(m.playerStarted and L.firstMovePlayer or L.firstMoveOpponentFmt:format(L.honeyBee))
    elseif m:isPlayerTurn() then
        statusText:SetText(L.yourTurn)
    else
        statusText:SetText(L.opponentTurnFmt:format(L.honeyBee))
    end
end

---------------------------------------------------------------------------
-- Turns
---------------------------------------------------------------------------
local function startOpponentTurn()
    local m = match()
    if not m or m.state ~= "playing" or m:isPlayerTurn() then return end
    AIRunner.start(m:aiRequest(), OPPONENT_MOVE_DELAY, function(h, cell)
        if match() ~= m or m.state ~= "playing" then return end
        showFirstMove = false
        m:play(OPPONENT, h, cell)
        UI.refresh()
    end)
end

function UI.newMatch()
    AIRunner.cancel()
    selected, dragging = nil, nil
    UI.match = Match.new({
        playerDeck = Profile.activeDeckCards(),
        opponentDeck = Match.rollOpponentDeck("medium"),
        difficulty = "medium",
    })
    showFirstMove = true
    UI.refresh()
    startOpponentTurn()
end

local function playerPlay(k, cell)
    local m = match()
    if not m or not m:isPlayerTurn() then return end
    if not m:playerPlay(k, cell) then return end
    selected = nil
    showFirstMove = false
    UI.refresh()
    startOpponentTurn()
end

local function onHandClick(k)
    if justDragged then return end
    local m = match()
    if not m or not m:isPlayerTurn() or not m.playerHand[k] then return end
    if selected == k then selected = nil else selected = k end
    UI.refresh()
end

local function onCellClick(i)
    local m = match()
    if selected and m and m:isPlayerTurn() and not Board.cell(m.board, i) then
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
    if not m or not m:isPlayerTurn() or not m.playerHand[k] then return end
    dragging = k
    selected = nil
    ghost:SetScale(content:GetEffectiveScale() / UIParent:GetEffectiveScale())
    ghost:SetCard(m.playerHand[k], PLAYER, false)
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
    else
        UI.refresh()
    end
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

    local handLeft = MARGIN
    local boardLeft = MARGIN + HAND_W + COL_GAP
    local oppLeft = boardLeft + BOARD_W + COL_GAP
    local top = -HEADER_H

    -- Header: who's who, scores, and the match status.
    playerLabel = content:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    playerLabel:SetPoint("TOP", content, "TOPLEFT", handLeft + HAND_W / 2, -14)
    opponentLabel = content:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    opponentLabel:SetPoint("TOP", content, "TOPLEFT", oppLeft + HAND_W / 2, -14)
    statusText = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    statusText:SetPoint("TOP", content, "TOPLEFT", boardLeft + BOARD_W / 2, -14)

    -- Board cells: a dark card-shaped slot that a card sits on.
    for i = 1, 9 do
        local row, col = math.floor((i - 1) / 3), (i - 1) % 3
        local cell = CreateFrame("Button", nil, content)
        cell:SetSize(CARD_W, CARD_H)
        cell:SetPoint("TOPLEFT", content, "TOPLEFT",
            boardLeft + col * (CARD_W + BOARD_GAP), top - row * (CARD_H + BOARD_GAP))
        local slot = cell:CreateTexture(nil, "BACKGROUND")
        slot:SetTexture(CardView.MEDIA .. "card_mask.tga")
        slot:SetTexCoord(0, 1, 0, 362 / 512)
        slot:SetAllPoints()
        slot:SetVertexColor(0, 0, 0, 0.2)
        cell.card = CardView.create(cell, CARD_W, CARD_H)
        cell.card:SetAllPoints()
        cell.card:EnableMouse(false)
        cell:SetScript("OnClick", function() onCellClick(i) end)
        cells[i] = cell
    end

    -- Hands.
    for k = 1, 5 do
        local dx, dy = handOffset(k)
        local pc = CardView.create(content, CARD_W, CARD_H)
        pc:SetPoint("TOPLEFT", content, "TOPLEFT", handLeft + dx, top + dy)
        pc:RegisterForClicks("LeftButtonUp")
        pc:RegisterForDrag("LeftButton")
        pc:SetScript("OnClick", function() onHandClick(k) end)
        pc:SetScript("OnDragStart", function() onDragStart(k) end)
        pc:SetScript("OnDragStop", onDragStop)
        playerCards[k] = pc

        local oc = CardView.create(content, CARD_W, CARD_H)
        oc:SetPoint("TOPLEFT", content, "TOPLEFT", oppLeft + dx, top + dy)
        oc:EnableMouse(false)
        opponentCards[k] = oc
    end

    -- The card that follows the cursor while dragging.
    ghost = CardView.create(UIParent, CARD_W, CARD_H)
    ghost:SetFrameStrata("TOOLTIP")
    ghost:EnableMouse(false)
    ghost:Hide()
    ghost:SetScript("OnUpdate", moveGhostToCursor)

    -- Footer: Start Match / New Match.
    mainButton = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
    mainButton:SetSize(150, 26)
    mainButton:SetPoint("BOTTOM", content, "BOTTOM", 0, 10)
    mainButton:SetScript("OnClick", UI.newMatch)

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
             getStatus = function() return statusText:GetText() end,
             getButtonText = function() return mainButton:GetText() end }
