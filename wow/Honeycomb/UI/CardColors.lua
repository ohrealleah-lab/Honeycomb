-- Custom Card Colors (roadmap feature 21, Leah 2026-12-01): the Mac's CustomCardColorGroup,
-- picked on the Themes tab. Five of the Mac's six colours (no Top Bar Buttons: WoW's toolbar
-- keeps WoW's own buttons). They start at WoW's cream look, not the Mac's white, and Reset
-- goes back to it.
--   background: every card's body, face up and face down (backs are drawn over it, so their
--               see-through parts show it, like the Mac's card under its back).
--   outline:    every card's thin edge.
--   blackSuit / redSuit: the suits and numbers on playing cards, and Honeycomb's owner colours
--               (you / the opponent), like the Mac's HoneycombCardView.
--   hint:       every hint ring, and Hierarchy/Frenzy's border (the Mac's hintHighlightColor).
-- Saved as settings.cardColors = { [key] = {r, g, b} }, only the colours changed.
local _, ns = ...
local CardColors = {}
ns.CardColors = CardColors

local MEDIA = "Interface\\AddOns\\Honeycomb\\Media\\"
local CARD_TEX_BOTTOM = 362 / 512

CardColors.LIST = {
    { key = "background", label = "cardBackgroundLabel", default = { 250 / 255, 240 / 255, 214 / 255 } },  -- Leah's cream
    { key = "outline", label = "cardOutlineLabel", default = { 20 / 255, 20 / 255, 20 / 255 } },
    { key = "blackSuit", label = "blackSuitTextLabel", default = { 0.1, 0.1, 0.1 } },
    { key = "redSuit", label = "redSuitTextLabel", default = { 0.8, 0.1, 0.1 } },
    { key = "hint", label = "hintHighlightLabel", default = { 1, 0.843, 0 } },
}
local byKey = {}
for _, c in ipairs(CardColors.LIST) do byKey[c.key] = c end

local painted = setmetatable({}, { __mode = "k" })   -- texture -> colour key
local cards = setmetatable({}, { __mode = "k" })     -- card widget -> its recolour function

local function saved()
    local s = ns.Profile and ns.Profile.settings and ns.Profile.settings()
    return s and type(s.cardColors) == "table" and s.cardColors or nil
end

-- The colour {r, g, b} for `key`: the saved one if it's three numbers, else the default.
function CardColors.get(key)
    local def = byKey[key].default
    local all = saved()
    local c = all and all[key]
    if type(c) ~= "table" then return def end
    local out = {}
    for k = 1, 3 do
        local v = tonumber(c[k])
        if not v then return def end
        out[k] = math.max(0, math.min(1, v))
    end
    return out
end

-- Whether every colour is at its default (Reset has nothing to do).
function CardColors.isDefault()
    for _, c in ipairs(CardColors.LIST) do
        local v = CardColors.get(c.key)
        for k = 1, 3 do if math.abs(v[k] - c.default[k]) > 0.001 then return false end end
    end
    return true
end

-- Tints texture `t` in colour `key`, now and whenever the colour changes.
function CardColors.paint(t, key)
    painted[t] = key
    local c = CardColors.get(key)
    t:SetVertexColor(c[1], c[2], c[3])
    return t
end

-- A card's body: the plain card shape in Card Background, and its thin edge in Card Outline,
-- drawn over the back's picture (the backs' pictures are see-through around their art).
-- `body` is the frame the card is drawn on. Returns the body texture and the edge.
function CardColors.makeCard(body)
    local fill = body:CreateTexture(nil, "BACKGROUND")
    fill:SetTexture(MEDIA .. "card_mask.tga")
    fill:SetTexCoord(0, 1, 0, CARD_TEX_BOTTOM)
    fill:SetAllPoints()
    CardColors.paint(fill, "background")
    local edge = body:CreateTexture(nil, "OVERLAY", nil, 0)
    edge:SetTexture(MEDIA .. "card_edge.tga")
    edge:SetTexCoord(0, 1, 0, CARD_TEX_BOTTOM)
    edge:SetAllPoints()
    CardColors.paint(edge, "outline")
    return fill, edge
end

-- Card widget `b` redraws its suit colours with `recolor(b)` when they change.
function CardColors.register(b, recolor) cards[b] = recolor end

-- Shows the current colours on everything painted and every card.
function CardColors.apply()
    for t, key in pairs(painted) do
        local c = CardColors.get(key)
        t:SetVertexColor(c[1], c[2], c[3])
    end
    for b, recolor in pairs(cards) do recolor(b) end
end

-- Whether {r, g, b} is `key`'s default (to within half a step of 255, as a picker rounds).
local function atDefault(key, c)
    local def = byKey[key].default
    for k = 1, 3 do if math.abs(c[k] - def[k]) > 0.5 / 255 then return false end end
    return true
end

-- Saves colour `key` ({r, g, b}) and shows it. A default colour isn't saved (Cancel in the
-- picker hands it back), so a later change of default still reaches the player.
function CardColors.set(key, c)
    local s = ns.Profile.settings()
    if type(s.cardColors) ~= "table" then s.cardColors = {} end
    if atDefault(key, c) then s.cardColors[key] = nil
    else s.cardColors[key] = { c[1], c[2], c[3] } end
    CardColors.apply()
end

-- Back to WoW's cream look (the Mac's Reset).
function CardColors.reset()
    ns.Profile.settings().cardColors = {}
    CardColors.apply()
end
