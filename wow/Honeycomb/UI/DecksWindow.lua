-- Manage Decks (the app's HoneycombDecksView): your 5 saved decks (set one active,
-- create or edit them), the Card Bank (filter by stars, suit, favorites; click a card
-- to mark it a favorite; type stats onto the search card to find cards), Start Over,
-- and the Deck Builder.
local _, ns = ...
local L, Cards, Profile, CardView, CardGrid = ns.L, ns.Cards, ns.Profile, ns.CardView, ns.CardGrid
local DecksWindow = {}
ns.DecksWindow = DecksWindow

local WIDTH, HEIGHT = 820, 580
local LEFT_W = 260
local frame, main, builder, watermark
local deckRows = {}
local bankGrid, bankCount, statBoxes
local filter = { stars = nil, suit = nil, favorites = false }
local filterButtons = {}
local SUITS = { "S", "H", "D", "C" }
DecksWindow.onChange = nil   -- the main window refreshes when the active deck changes
DecksWindow.onShownChanged = nil  -- the main window hides/brings back its result box

local function button(parent, text, w, h)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(w, h or 22)
    b:SetText(text)
    return ns.Games.fitButton(b, w)
end

local function label(parent, template, text)
    local fs = parent:CreateFontString(nil, "OVERLAY", template)
    if text then fs:SetText(text) end
    return fs
end

---------------------------------------------------------------------------
-- Filter bar (stars, suit, favorites, clear), shared by both views
---------------------------------------------------------------------------
local function filterBar(parent, onChange)
    local bar = CreateFrame("Frame", nil, parent)
    bar:SetSize(440, 22)
    local stars = button(bar, L.allStarsFilter, 80)
    stars:SetPoint("LEFT")
    local suit = button(bar, L.allSuitsFilter, 90)
    suit:SetPoint("LEFT", stars, "RIGHT", 6, 0)
    local fav = button(bar, L.favoritesFilter, 90)
    fav:SetPoint("LEFT", suit, "RIGHT", 6, 0)
    local clear = button(bar, L.clearFilters, 60)
    clear:SetPoint("LEFT", fav, "RIGHT", 6, 0)
    function bar:Refresh()
        stars:SetText(filter.stars and L.starCountFmt:format(filter.stars) or L.allStarsFilter)
        suit:SetText(filter.suit and L.suitFilterNames[filter.suit] or L.allSuitsFilter)
        fav:SetText((filter.favorites and (ns.GLYPH.heart .. " ") or "") .. L.favoritesFilter)
        if filter.stars or filter.suit or filter.favorites then clear:Show() else clear:Hide() end
    end
    -- Each click moves to the next choice: All, 1-5 stars / All, each suit.
    stars:SetScript("OnClick", function()
        filter.stars = (filter.stars or 0) + 1
        if filter.stars > 5 then filter.stars = nil end
        onChange()
    end)
    suit:SetScript("OnClick", function()
        local i = 0
        for k, s in ipairs(SUITS) do if s == filter.suit then i = k end end
        filter.suit = SUITS[i + 1]
        onChange()
    end)
    fav:SetScript("OnClick", function() filter.favorites = not filter.favorites; onChange() end)
    clear:SetScript("OnClick", function()
        filter.stars, filter.suit, filter.favorites = nil, nil, false
        onChange()
    end)
    bar.buttons = { stars = stars, suit = suit, fav = fav, clear = clear }
    filterButtons[#filterButtons + 1] = bar
    return bar
end

---------------------------------------------------------------------------
-- Main view
---------------------------------------------------------------------------
local function statTargets()
    local t = {}
    for dir = 1, 4 do t[dir] = CardGrid.parseStat(statBoxes[dir]:GetText()) end
    return t
end

local nearSet = {}
local function refreshBank(keepPosition)
    local ids = CardGrid.filterBank(Profile.owned(), filter, Profile.isFavorite)
    ids, nearSet = CardGrid.statSearch(ids, statTargets())
    bankGrid:SetIds(ids, keepPosition)
    bankCount:SetText(L.cardBankCountFmt:format(Profile.ownedCount(), Cards.count()))
    for _, bar in ipairs(filterButtons) do bar:Refresh() end
end

local function refreshDecks()
    local active = Profile.activeIndex()
    for k, row in ipairs(deckRows) do
        local deck = Profile.deck(k)
        local filled = deck and #deck.cardIds == 5
        row.name:SetText(filled and deck.name or L.emptySlotFmt:format(k))
        if filled then row.name:SetTextColor(1, 1, 1) else row.name:SetTextColor(0.6, 0.6, 0.6) end
        row.activeBtn:SetText(active == k and L.deckActiveBadge or L.deckSetActive)
        row.activeBtn:SetEnabled(filled and active ~= k)
        if filled then row.activeBtn:Show() else row.activeBtn:Hide() end
        row.editBtn:SetText(filled and L.edit or L.deckCreate)
        for i = 1, 5 do
            local id = filled and deck.cardIds[i]
            row.minis[i]:SetCard(id and Cards.byId(id) or nil, CardView.NATURAL, false)
        end
        if active == k then row.border:Show() else row.border:Hide() end
    end
end

function DecksWindow.refresh()
    if not frame then return end
    if Profile.settings().hideBee then watermark:Hide() else watermark:Show() end
    refreshDecks()
    refreshBank(true)
end

local openBuilder

local function buildMain()
    main = CreateFrame("Frame", nil, frame)
    main:SetPoint("TOPLEFT", 8, -28)
    main:SetPoint("BOTTOMRIGHT", -8, 8)
    -- The faint SoliBee behind the Card Bank (the app's 15% watermark; Hide the Bee).
    watermark = main:CreateTexture(nil, "BACKGROUND")
    watermark:SetTexture(CardView.MEDIA .. "solibee_watermark.tga")
    watermark:SetSize(420, 420)
    watermark:SetPoint("CENTER", main, "CENTER", LEFT_W / 2, -10)
    watermark:SetAlpha(0.15)

    -- Freeform stat search: a card outline with a box on each side.
    local hint = label(main, "GameFontDisableSmall", L.statSearchHint)
    hint:SetPoint("TOPLEFT", 10, -6)
    hint:SetWidth(LEFT_W - 20)
    hint:SetJustifyH("LEFT")
    local searchCard = CreateFrame("Frame", nil, main)
    searchCard:SetSize(80, 113)
    searchCard:SetPoint("TOP", main, "TOPLEFT", LEFT_W / 2, -36)
    local face = searchCard:CreateTexture(nil, "BACKGROUND")
    face:SetTexture(CardView.MEDIA .. "card_face.tga")
    face:SetTexCoord(0, 1, 0, 362 / 512)
    face:SetAllPoints()
    local club = searchCard:CreateTexture(nil, "ARTWORK")
    club:SetTexture(CardView.MEDIA .. "icon_club.tga")
    club:SetVertexColor(0.6, 0.6, 0.6, 0.5)
    club:SetSize(34, 34)
    club:SetPoint("CENTER")
    statBoxes = {}
    local spots = { { "TOP", 0, -6 }, { "RIGHT", -6, 0 }, { "BOTTOM", 0, 6 }, { "LEFT", 6, 0 } }
    for dir = 1, 4 do
        local box = CreateFrame("EditBox", nil, searchCard)
        box:SetSize(20, 18)
        box:SetAutoFocus(false)
        box:SetMaxLetters(1)
        box:SetFontObject(ChatFontNormal)
        box:SetJustifyH("CENTER")
        box:SetTextColor(0.1, 0.1, 0.1)
        local bg = box:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(0.85, 0.85, 0.85, 1)
        local s = spots[dir]
        box:SetPoint(s[1], searchCard, s[1], s[2], s[3])
        box:SetScript("OnTextChanged", function() refreshBank(false) end)
        box:SetScript("OnEscapePressed", box.ClearFocus)
        box:SetScript("OnEnterPressed", box.ClearFocus)
        statBoxes[dir] = box
    end

    -- Saved decks.
    local header = label(main, "GameFontNormalSmall", L.savedDecksHeader)
    header:SetPoint("TOPLEFT", 10, -160)
    for k = 1, Profile.DECK_SLOTS do
        local row = CreateFrame("Frame", nil, main)
        row:SetSize(LEFT_W - 12, 58)
        row:SetPoint("TOPLEFT", 6, -174 - (k - 1) * 62)
        local bg = row:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(0.15, 0.15, 0.15, 0.8)
        row.border = row:CreateTexture(nil, "BORDER")
        row.border:SetPoint("TOPLEFT", -2, 2)
        row.border:SetPoint("BOTTOMRIGHT", 2, -2)
        row.border:SetColorTexture(1, 0.82, 0, 0.6)
        row.name = label(row, "GameFontHighlight")
        row.name:SetPoint("TOPLEFT", 6, -5)
        row.editBtn = button(row, L.edit, 56, 18)
        row.editBtn:SetPoint("TOPRIGHT", -4, -3)
        row.editBtn:SetScript("OnClick", function() openBuilder(k) end)
        row.activeBtn = button(row, L.deckSetActive, 72, 18)
        row.activeBtn:SetPoint("RIGHT", row.editBtn, "LEFT", -4, 0)
        row.activeBtn:SetScript("OnClick", function()
            Profile.setActive(k)
            refreshDecks()
            if DecksWindow.onChange then DecksWindow.onChange() end
        end)
        row.minis = {}
        for i = 1, 5 do
            local mini = CardView.create(row, 22, 31)
            mini:SetPoint("BOTTOMLEFT", 6 + (i - 1) * 25, 3)
            mini:EnableMouse(false)
            row.minis[i] = mini
        end
        deckRows[k] = row
    end

    -- Start Over.
    local startOver = button(main, L.startOver, 110)
    startOver:SetPoint("BOTTOMLEFT", 10, 6)
    startOver:SetScript("OnClick", function() ns.Confirm.show("HONEYCOMB_START_OVER") end)
    startOver:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L.startOver, 1, 0.8, 0)
        GameTooltip:AddLine(L.startOverBody, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    startOver:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- Card Bank.
    bankCount = label(main, "GameFontNormalSmall")
    bankCount:SetPoint("TOPLEFT", LEFT_W + 10, -6)
    local bar = filterBar(main, function() refreshBank(false) end)
    bar:SetPoint("TOPLEFT", LEFT_W + 10, -24)
    bankGrid = CardGrid.create(main, {
        cols = 7, rows = 4, cardW = 64, cardH = 90, gap = 8,
        onClick = function(id)
            Profile.toggleFavorite(id)
            refreshBank(true)
        end,
        decorate = function(card, id)
            if Profile.isFavorite(id) then card.heart:Show() end
            if nearSet[id] then card:SetAlpha(0.4) end
        end,
    })
    bankGrid:SetPoint("TOPLEFT", LEFT_W + 10, -54)

    local done = button(main, L.done, 100)
    done:SetPoint("BOTTOMRIGHT", -6, 6)
    done:SetScript("OnClick", function() frame:Hide() end)
    DecksWindow._test = { deckRows = deckRows, bankGrid = bankGrid, statBoxes = statBoxes, bar = bar }
end

---------------------------------------------------------------------------
-- Deck Builder
---------------------------------------------------------------------------
local editing = { index = nil, cards = {} }
local nameBox, errorText, deckCountText, deckSlots, builderGrid, saveBtn

local function refreshBuilder()
    local name = nameBox:GetText() or ""
    local err = Profile.deckError(editing.cards, name)
    errorText:SetText(err and L[err] or "")
    deckCountText:SetText(L.yourDeckCountFmt:format(#editing.cards))
    for i = 1, 5 do
        local id = editing.cards[i]
        deckSlots[i]:SetCard(id and Cards.byId(id) or nil, CardView.NATURAL, false)
    end
    saveBtn:SetEnabled(Profile.canSaveDeck(editing.cards, name))
    local ids = CardGrid.filterBank(Profile.owned(), filter, Profile.isFavorite)
    builderGrid:SetIds(ids, true)
    for _, bar in ipairs(filterButtons) do bar:Refresh() end
end

local function buildBuilder()
    builder = CreateFrame("Frame", nil, frame)
    builder:SetPoint("TOPLEFT", 8, -28)
    builder:SetPoint("BOTTOMRIGHT", -8, 8)
    builder:Hide()

    local title = label(builder, "GameFontNormalHuge", L.deckBuilderTitle)
    title:SetPoint("TOP", 0, -4)
    nameBox = CreateFrame("EditBox", nil, builder, "InputBoxTemplate")
    nameBox:SetSize(260, 22)
    nameBox:SetPoint("TOP", 0, -36)
    nameBox:SetAutoFocus(false)
    nameBox:SetMaxLetters(30)
    nameBox:SetScript("OnTextChanged", function() refreshBuilder() end)
    nameBox:SetScript("OnEscapePressed", nameBox.ClearFocus)
    nameBox:SetScript("OnEnterPressed", nameBox.ClearFocus)
    local namePlaceholder = label(builder, "GameFontDisableSmall", L.deckNamePlaceholder)
    namePlaceholder:SetPoint("BOTTOM", nameBox, "TOP", 0, 2)
    errorText = label(builder, "GameFontRedSmall")
    errorText:SetPoint("TOP", nameBox, "BOTTOM", 0, -4)

    deckCountText = label(builder, "GameFontNormal")
    deckCountText:SetPoint("TOP", 0, -86)
    deckSlots = {}
    for i = 1, 5 do
        local slot = CreateFrame("Frame", nil, builder)
        slot:SetSize(64, 90)
        slot:SetPoint("TOP", builder, "TOP", (i - 3) * 72, -104)
        local bg = slot:CreateTexture(nil, "BACKGROUND")
        bg:SetTexture(CardView.MEDIA .. "card_mask.tga")
        bg:SetTexCoord(0, 1, 0, 362 / 512)
        bg:SetAllPoints()
        bg:SetVertexColor(0.5, 0.5, 0.5, 0.3)
        local card = CardView.create(slot, 64, 90)
        card:SetAllPoints()
        card:SetScript("OnClick", function()
            if editing.cards[i] then table.remove(editing.cards, i); refreshBuilder() end
        end)
        deckSlots[i] = card
    end

    local bankLabel = label(builder, "GameFontNormal", L.cardBankTapToAdd)
    bankLabel:SetPoint("TOPLEFT", 10, -202)
    local rulesHint = label(builder, "GameFontDisableSmall", L.deckRulesHint)
    rulesHint:SetPoint("TOPLEFT", 10, -218)
    local bar = filterBar(builder, function() refreshBuilder() end)
    bar:SetPoint("TOPLEFT", 10, -234)
    builderGrid = CardGrid.create(builder, {
        cols = 10, rows = 2, cardW = 64, cardH = 90, gap = 8,
        onClick = function(id, button)
            for i, x in ipairs(editing.cards) do
                if x == id then
                    -- Right-click takes it out of the deck again, like the app.
                    if button == "RightButton" then
                        table.remove(editing.cards, i)
                        refreshBuilder()
                    end
                    return
                end
            end
            if button == "RightButton" then return end
            if #editing.cards < 5 then
                editing.cards[#editing.cards + 1] = id
                refreshBuilder()
            end
        end,
        decorate = function(card, id)
            for _, x in ipairs(editing.cards) do if x == id then card:SetAlpha(0.3) end end
        end,
    })
    builderGrid:SetPoint("TOPLEFT", 10, -262)

    local cancel = button(builder, L.cancel, 100)
    cancel:SetPoint("BOTTOM", builder, "BOTTOM", -60, 6)
    cancel:SetScript("OnClick", function() builder:Hide(); main:Show(); DecksWindow.refresh() end)
    saveBtn = button(builder, L.btnSaveDeck, 100)
    saveBtn:SetPoint("BOTTOM", builder, "BOTTOM", 60, 6)
    saveBtn:SetScript("OnClick", function()
        local name = nameBox:GetText() or ""
        if not Profile.canSaveDeck(editing.cards, name) then return end
        Profile.saveDeck(editing.index, name, editing.cards)
        builder:Hide()
        main:Show()
        DecksWindow.refresh()
        if DecksWindow.onChange then DecksWindow.onChange() end
    end)
    DecksWindow._builder = { nameBox = nameBox, slots = deckSlots, grid = builderGrid, save = saveBtn,
                             cancel = cancel, errorText = errorText, editing = editing }
end

function openBuilder(index)
    local deck = Profile.deck(index)
    editing.index = index
    editing.cards = {}
    for i, id in ipairs(deck and deck.cardIds or {}) do editing.cards[i] = id end
    nameBox:SetText(deck and deck.name or "")
    main:Hide()
    builder:Show()
    refreshBuilder()
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
local function create()
    frame = CreateFrame("Frame", "HoneycombDecksFrame", UIParent, "BasicFrameTemplateWithInset")
    frame:SetSize(WIDTH, HEIGHT)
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
    tinsert(UISpecialFrames, "HoneycombDecksFrame")
    ns.Zoom.track(frame)   -- follows the main window's zoom (feature 11)
    local title = frame.TitleText
    if not title then
        title = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        title:SetPoint("TOP", 0, -5)
    end
    title:SetText(L.sheetTitleMac)
    buildMain()
    buildBuilder()
    frame:SetScript("OnShow", function()
        builder:Hide()
        main:Show()
        DecksWindow.refresh()
        if DecksWindow.onShownChanged then DecksWindow.onShownChanged() end
    end)
    frame:SetScript("OnHide", function()
        if DecksWindow.onShownChanged then DecksWindow.onShownChanged() end
    end)

    -- Asked inside this window (UI/Confirm.lua), not with WoW's pop-up.
    ns.Confirm.register("HONEYCOMB_START_OVER", {
        parent = frame, title = L.startOverTitle, body = L.startOverAlertBody,
        accept = L.startOver, cancel = L.cancel,
        onAccept = function()
            Profile.startOver()
            ns.Stats.add("timesStartedOver")
            DecksWindow.refresh()
            if DecksWindow.onChange then DecksWindow.onChange() end
        end,
    })
end

function DecksWindow.open()
    if not frame then create() end
    frame:Show()
    DecksWindow.refresh()
end

function DecksWindow.openBuilder(index)
    DecksWindow.open()
    openBuilder(index)
end

function DecksWindow.isOpen() return frame and frame:IsShown() end
