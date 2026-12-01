-- A normal playing card (Solitaire, Beecell), drawn like the Mac's CardView.swift: the
-- rank and a small suit side by side in the top-left corner and turned round in the
-- bottom-right, pips for 2-10 in the Mac's positions, a big suit on the Ace, a script
-- letter on J/Q/K (the Card Font's own capital letter with a WoW font). Same card body (in
-- Custom Card Colors, UI/CardColors.lua), shadow and card back as Honeycomb's cards.
-- WoW can't turn text round, so the corners are pictures (Media/Cards, made by
-- make_textures.py) and the bottom-right one is flipped with texture coordinates.
local _, ns = ...
local CardView = ns.CardView
local PlayingCard = {}
ns.PlayingCard = PlayingCard

local MEDIA = CardView.MEDIA
local CARDS = MEDIA .. "Cards\\"
local CARD_TEX_BOTTOM = 362 / 512
local RANK = { "A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K" }
PlayingCard.RANK = RANK

-- The Mac's pip positions, in points from the middle of its 86 x 138 pip area on a
-- 128-wide card (y down); `true` = drawn upside down.
local PIPS = {
    [2] = { { 0, -42 }, { 0, 42, true } },
    [3] = { { 0, -42 }, { 0, 0 }, { 0, 42, true } },
    [4] = { { -26, -42 }, { 26, -42 }, { -26, 42, true }, { 26, 42, true } },
    [5] = { { -26, -42 }, { 26, -42 }, { 0, 0 }, { -26, 42, true }, { 26, 42, true } },
    [6] = { { -26, -42 }, { 26, -42 }, { -26, 0 }, { 26, 0 }, { -26, 42, true }, { 26, 42, true } },
    [7] = { { -26, -42 }, { 26, -42 }, { -26, 0 }, { 26, 0 }, { -26, 42, true }, { 26, 42, true }, { 0, -21 } },
    [8] = { { -26, -42 }, { 26, -42 }, { -26, 0 }, { 26, 0 }, { -26, 42, true }, { 26, 42, true }, { 0, -21 },
            { 0, 21, true } },
    [9] = { { -26, -42 }, { 26, -42 }, { -26, -14 }, { 26, -14 }, { -26, 14, true }, { 26, 14, true },
            { -26, 42, true }, { 26, 42, true }, { 0, 0 } },
    [10] = { { -26, -42 }, { 26, -42 }, { -26, -14 }, { 26, -14 }, { -26, 14, true }, { 26, 14, true },
             { -26, 42, true }, { 26, 42, true }, { 0, -27 }, { 0, 27, true } },
}

local function upright(t) t:SetTexCoord(0, 1, 0, 1) end
local function turned(t) t:SetTexCoord(1, 0, 1, 0) end   -- turned round 180 degrees

function PlayingCard.create(parent, w, h)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h)
    b.w, b.h = w, h
    local body = CreateFrame("Frame", nil, b)
    body:SetAllPoints()
    b.body = body
    local s = w / 128   -- the Mac's points to ours

    local spread = w * 12 / (256 - 24)
    b.shadow = body:CreateTexture(nil, "BACKGROUND", nil, -8)
    b.shadow:SetTexture(MEDIA .. "card_shadow.tga")
    b.shadow:SetTexCoord(0, 1, 0, CARD_TEX_BOTTOM)
    b.shadow:SetPoint("TOPLEFT", body, "TOPLEFT", -spread, spread - 1.5)
    b.shadow:SetPoint("BOTTOMRIGHT", body, "BOTTOMRIGHT", spread, -spread - 1.5)

    -- The card's body and edge in Custom Card Colors, face up and face down (feature 21).
    b.face, b.edge = ns.CardColors.makeCard(body)
    b.back = body:CreateTexture(nil, "ARTWORK", nil, 3)
    b.back:SetTexCoord(0, 1, 0, CARD_TEX_BOTTOM)
    b.back:SetAllPoints()
    CardView.registerBack(b.back)
    b.back:SetTexCoord(0, 1, 0, CARD_TEX_BOTTOM)
    b.emblem = CardView.makeEmblem(body, w, 4)   -- a WoW picture back's emblem (feature 16)
    b.backFill = CardView.makeFill(body, 2)      -- a crest or creature back's coloured window

    -- Corners: 64 x 32 pictures shown at the Mac's 8-point inset.
    local cw, ch = w * 0.42, w * 0.21
    local pad = math.max(2, 8 * s * 0.75)
    b.cornerTL = body:CreateTexture(nil, "ARTWORK")
    b.cornerTL:SetSize(cw, ch)
    b.cornerTL:SetPoint("TOPLEFT", body, "TOPLEFT", pad, -pad)
    b.cornerBR = body:CreateTexture(nil, "ARTWORK")
    b.cornerBR:SetSize(cw, ch)
    b.cornerBR:SetPoint("BOTTOMRIGHT", body, "BOTTOMRIGHT", -pad, pad)
    -- Text corners for a WoW Card Font (feature 17): the rank in that font and a small suit
    -- beside it. Both corners upright: WoW can't turn text round.
    local function textCorner(point, x, y)
        local rank = body:CreateFontString(nil, "ARTWORK")
        ns.CardFont.register(rank, math.max(8, math.floor(ch * 0.95)))
        rank:SetPoint(point, body, point, x, y)
        local suit = body:CreateTexture(nil, "ARTWORK")
        suit:SetSize(ch * 0.55, ch * 1.1)   -- the suit pictures are 1:2, the symbol filling the width
        rank:Hide()
        suit:Hide()
        return rank, suit
    end
    b.rankTL, b.suitTL = textCorner("TOPLEFT", pad, -pad)
    b.suitTL:SetPoint("LEFT", b.rankTL, "RIGHT", 1, 0)
    b.rankBR, b.suitBR = textCorner("BOTTOMRIGHT", -pad, pad)
    b.suitBR:SetPoint("RIGHT", b.rankBR, "LEFT", -1, 0)

    -- Pips (the suit pictures are 1:2 with the symbol filling their width).
    b.pips = {}
    local pipW = w * 0.15   -- the Mac's 32-point pip on a 128-wide card
    for k = 1, 10 do
        local t = body:CreateTexture(nil, "ARTWORK")
        t:SetSize(pipW, pipW * 2)
        t:Hide()
        b.pips[k] = t
    end
    b.pipScale = s
    b.ace = body:CreateTexture(nil, "ARTWORK")
    b.ace:SetSize(w * 0.42, w * 0.84)
    b.ace:SetPoint("CENTER")
    b.letter = body:CreateTexture(nil, "ARTWORK")
    b.letter:SetSize(w, w)   -- square picture; the letter sits in it where the Mac puts it
    b.letter:SetPoint("CENTER")
    -- With a WoW Card Font, J/Q/K are that font's own capital letters instead of the script
    -- pictures (Leah, 2026-11-27); Arial Narrow keeps the script pictures.
    b.letterText = body:CreateFontString(nil, "ARTWORK")
    ns.CardFont.register(b.letterText, math.floor(w * 0.6))
    b.letterText:SetPoint("CENTER")
    b.letterText:Hide()

    -- Selection and hint outlines, like Honeycomb's.
    local function ring(file, color, sub)
        local t = body:CreateTexture(nil, "OVERLAY", nil, sub)
        t:SetTexture(MEDIA .. file)
        t:SetTexCoord(0, 1, 0, CARD_TEX_BOTTOM)
        t:SetAllPoints()
        t:SetVertexColor(color[1], color[2], color[3])
        t:Hide()
        return t
    end
    b.ring = ring("card_ring.tga", CardView.SELECT_COLOR, 7)
    b.hintRing = ns.CardColors.paint(ring("card_ring_thick.tga", { 1, 1, 1 }, 6), "hint")

    b.SetCard = PlayingCard.setCard
    -- New suit colours redraw the card as it is (a card hidden on purpose stays hidden).
    ns.CardColors.register(b, function(card)
        if not card.card then return end
        local shown = card:IsShown()
        PlayingCard.setCard(card, card.card)
        if not shown then card:Hide() end
    end)
    return b
end

-- card = { suit, rank, up } or nil (hides it).
function PlayingCard.setCard(b, card)
    b.card = card
    if not card then b:Hide() return end
    b:Show()
    local up = card.up
    b.back:SetShown(not up)
    ns.CreatureBack.update(b)   -- feature 14's test (b.covered: partly hidden under others)
    for _, t in ipairs(b.pips) do t:Hide() end
    b.ace:Hide()
    b.letter:Hide()
    b.letterText:Hide()
    -- Picture corners with Honeycomb Bold, text corners with any other Card Font (feature 17).
    local pictures = ns.CardFont.usesPictures()
    b.cornerTL:SetShown(up and pictures)
    b.cornerBR:SetShown(up and pictures)
    for _, t in ipairs({ b.rankTL, b.suitTL, b.rankBR, b.suitBR }) do t:SetShown(up and not pictures) end
    if not up then return end
    local c = ns.CardColors.get((card.suit == "H" or card.suit == "D") and "redSuit" or "blackSuit")
    local suitTex = MEDIA .. "suit_" .. card.suit .. ".tga"
    if pictures then
        local corner = CARDS .. "corner_" .. card.suit .. RANK[card.rank] .. ".tga"
        for _, t in ipairs({ b.cornerTL, b.cornerBR }) do
            t:SetTexture(corner)
            t:SetVertexColor(c[1], c[2], c[3])
        end
        upright(b.cornerTL)
        turned(b.cornerBR)
    else
        for _, fs in ipairs({ b.rankTL, b.rankBR }) do
            fs:SetText(RANK[card.rank])
            fs:SetTextColor(c[1], c[2], c[3])
        end
        for _, t in ipairs({ b.suitTL, b.suitBR }) do
            t:SetTexture(suitTex)
            t:SetVertexColor(c[1], c[2], c[3])
        end
    end
    if card.rank == 1 then
        b.ace:SetTexture(suitTex)
        b.ace:SetVertexColor(c[1], c[2], c[3])
        b.ace:Show()
    elseif card.rank >= 11 and not ns.CardFont.usesScriptLetters() then
        b.letterText:SetText(RANK[card.rank])   -- the Card Font's own capital J, Q or K
        b.letterText:SetTextColor(c[1], c[2], c[3])
        b.letterText:Show()
    elseif card.rank >= 11 then
        b.letter:SetTexture(CARDS .. "face_" .. RANK[card.rank] .. ".tga")
        b.letter:SetVertexColor(c[1], c[2], c[3])
        b.letter:Show()
    else
        local s = b.pipScale
        for k, p in ipairs(PIPS[card.rank]) do
            local t = b.pips[k]
            t:SetTexture(suitTex)
            t:SetVertexColor(c[1], c[2], c[3])
            if p[3] then turned(t) else upright(t) end
            t:ClearAllPoints()
            t:SetPoint("CENTER", b.body, "CENTER", p[1] * s, -p[2] * s)
            t:Show()
        end
    end
end
