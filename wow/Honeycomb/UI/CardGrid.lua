-- A page of cards from a long list (the Card Bank), scrolled with the mouse wheel or
-- the arrow buttons. Only one page of card widgets exists, so 552 cards stay cheap.
local _, ns = ...
local L, Cards, CardView = ns.L, ns.Cards, ns.CardView
local CardGrid = {}
ns.CardGrid = CardGrid

-- opts: cols, rows, cardW, cardH, gap, onClick(id, button), decorate(cardWidget, id)
function CardGrid.create(parent, opts)
    local g = CreateFrame("Frame", nil, parent)
    g.cols, g.rows = opts.cols, opts.rows
    g.ids, g.first = {}, 1
    local gap = opts.gap or 6
    g:SetSize(opts.cols * (opts.cardW + gap) - gap, opts.rows * (opts.cardH + gap) - gap + 22)
    g.cards = {}
    for r = 1, opts.rows do
        for c = 1, opts.cols do
            local card = CardView.create(g, opts.cardW, opts.cardH)
            card:SetPoint("TOPLEFT", (c - 1) * (opts.cardW + gap), -(r - 1) * (opts.cardH + gap))
            card:RegisterForClicks("LeftButtonUp", "RightButtonUp")
            card:SetScript("OnClick", function(self, button)
                if self.id and opts.onClick then opts.onClick(self.id, button) end
            end)
            -- A small red heart for favorites.
            card.heart = card.body:CreateTexture(nil, "OVERLAY", nil, 5)
            card.heart:SetTexture(CardView.MEDIA .. "icon_heart.tga")
            card.heart:SetVertexColor(0.9, 0.1, 0.15)
            card.heart:SetSize(14, 14)
            card.heart:SetPoint("TOPRIGHT", -3, -3)
            card.heart:Hide()
            g.cards[#g.cards + 1] = card
        end
    end
    g.pageText = g:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    g.pageText:SetPoint("BOTTOM", 0, 2)
    g.up = CreateFrame("Button", nil, g, "UIPanelButtonTemplate")
    g.up:SetSize(26, 18)
    g.up:SetText("<")
    g.up:SetPoint("RIGHT", g.pageText, "LEFT", -8, 0)
    g.down = CreateFrame("Button", nil, g, "UIPanelButtonTemplate")
    g.down:SetSize(26, 18)
    g.down:SetText(">")
    g.down:SetPoint("LEFT", g.pageText, "RIGHT", 8, 0)

    local perPage = opts.cols * opts.rows
    function g:Render()
        for k, card in ipairs(self.cards) do
            local id = self.ids[self.first + k - 1]
            card.id = id
            if id then
                card:SetCard(Cards.byId(id), CardView.NATURAL, false)
                card:SetAlpha(1)
                card.heart:Hide()
                if opts.decorate then opts.decorate(card, id) end
            else
                card:SetCard(nil)
            end
        end
        local n = #self.ids
        if n == 0 then
            self.pageText:SetText("")
        else
            self.pageText:SetText(L.pageFmt:format(self.first, math.min(n, self.first + perPage - 1), n))
        end
    end
    -- Scrolls by whole rows.
    function g:Scroll(rows)
        local maxFirst = math.max(1, (math.ceil(#self.ids / self.cols) - self.rows) * self.cols + 1)
        self.first = math.min(maxFirst, math.max(1, self.first + rows * self.cols))
        self:Render()
    end
    function g:SetIds(ids, keepPosition)
        self.ids = ids
        if not keepPosition then self.first = 1 end
        self:Scroll(0)
    end
    g.up:SetScript("OnClick", function() g:Scroll(-g.rows) end)
    g.down:SetScript("OnClick", function() g:Scroll(g.rows) end)
    g:EnableMouseWheel(true)
    g:SetScript("OnMouseWheel", function(self, delta) self:Scroll(-delta) end)
    return g
end

---------------------------------------------------------------------------
-- Card Bank filters and sorting (HoneycombDecksView.filteredCardBank)
---------------------------------------------------------------------------
local SUIT_ORDER = { S = 1, H = 2, D = 3, C = 4 }

-- filter = { stars = n|nil, suit = "S"|nil, favorites = bool }; isFavorite(id) -> bool
function CardGrid.filterBank(owned, filter, isFavorite)
    local out = {}
    for id in pairs(owned) do
        local c = Cards.byId(id)
        if c and (not filter.stars or c.stars == filter.stars) and (not filter.suit or c.suit == filter.suit)
            and (not filter.favorites or isFavorite(id)) then
            out[#out + 1] = id
        end
    end
    table.sort(out, function(a, b)
        local ca, cb = Cards.byId(a), Cards.byId(b)
        if ca.stars ~= cb.stars then return ca.stars > cb.stars end
        if SUIT_ORDER[ca.suit] ~= SUIT_ORDER[cb.suit] then return SUIT_ORDER[ca.suit] < SUIT_ORDER[cb.suit] end
        return a < b
    end)
    return out
end

-- The freeform stat search: targets[dir] = 1..10 or nil. Exact matches first, then
-- "near" ones (every set side within 2); returns the list and the near set.
function CardGrid.statSearch(ids, targets)
    local any = false
    for dir = 1, 4 do if targets[dir] then any = true end end
    if not any then return ids, {} end
    local exact, near, nearSet = {}, {}, {}
    for _, id in ipairs(ids) do
        local c = Cards.byId(id)
        local isNear, ok = false, true
        for dir = 1, 4 do
            local t = targets[dir]
            if t then
                local diff = math.abs(c.stats[dir] - t)
                if diff > 2 then ok = false break end
                if diff > 0 then isNear = true end
            end
        end
        if ok then
            if isNear then near[#near + 1] = id; nearSet[id] = true else exact[#exact + 1] = id end
        end
    end
    for _, id in ipairs(near) do exact[#exact + 1] = id end
    return exact, nearSet
end

-- A typed stat box: "1"-"9", or "A" for 10; anything else is ignored.
function CardGrid.parseStat(text)
    text = (text or ""):gsub("%s", "")
    if text == "" then return nil end
    if text:upper() == "A" then return 10 end
    local v = tonumber(text)
    if v and v >= 1 and v <= 9 and v == math.floor(v) then return v end
    return nil
end
