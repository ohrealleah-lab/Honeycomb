-- Creature card backs (roadmap feature 14, WoW-only): a WoW creature's moving 3D model on
-- the cream card, chosen in Options > Card Back like the picture backs (CardView.CREATURES).
-- It's Blizzard's art inside Blizzard's game, using WoW's own model frames.
--
-- Leah's choices (2026-11-27): the creature stands on a plain cream card that hides the
-- back's picture; only backs you can fully see get it (Honeycomb's hand and board cards,
-- Solitaire's stock), while partly covered cards (Solitaire's face-down columns) show the
-- picture back; for the split second of a flip the picture back shows too, since a 3D model
-- can't squash. Step 1 (an in-game test, /hcb creaturetest) showed it works and looks good.
local _, ns = ...

local CreatureBack = { displayId = nil, INSET = 3 }
ns.CreatureBack = CreatureBack

local models = setmetatable({}, { __mode = "k" })   -- card widget -> its creature frame
local cards = setmetatable({}, { __mode = "k" })    -- every card that has asked

-- A creature frame: a plain cream card (the face picture, cream with the thin outline) over
-- the card's back picture, with the moving model on it. Mouse clicks go through to the card.
function CreatureBack.makeFrame(parent)
    local h = CreateFrame("Frame", nil, parent)
    h:SetAllPoints(parent)
    h:SetFrameLevel(parent:GetFrameLevel() + 1)   -- over the card's back picture
    h:EnableMouse(false)
    local plate = h:CreateTexture(nil, "BACKGROUND")
    plate:SetTexture(ns.CardView.MEDIA .. "card_face.tga")
    plate:SetTexCoord(0, 1, 0, 362 / 512)
    plate:SetAllPoints()
    local ok, m = pcall(CreateFrame, "PlayerModel", nil, h)
    if not ok or not m then return nil end
    m:SetPoint("TOPLEFT", CreatureBack.INSET, -CreatureBack.INSET)
    m:SetPoint("BOTTOMRIGHT", -CreatureBack.INSET, CreatureBack.INSET)
    m:EnableMouse(false)
    if m.SetKeepModelOnHide then m:SetKeepModelOnHide(true) end
    h.model = m
    -- Shows creature `display` (a model number), or hides the frame for nil.
    function h:ShowCreature(display)
        if not display then self:Hide() return end
        if self.shownId ~= display then
            self.model:SetDisplayInfo(display)
            self.shownId = display
        end
        self:Show()
    end
    h:Hide()
    return h
end

-- Shows or hides card's creature: only while a creature back is chosen, the card shows its
-- back, the whole card can be seen, and it isn't mid-flip.
function CreatureBack.update(card)
    cards[card] = true
    local want = CreatureBack.displayId and card.back and card.back:IsShown()
        and not card.covered and not card.flipping
    local h = models[card]
    if want and not h then
        h = CreatureBack.makeFrame(card.body or card)
        models[card] = h
    end
    if h then h:ShowCreature(want and CreatureBack.displayId or nil) end
end

-- The chosen back's creature (a model number), or nil for a picture back.
function CreatureBack.setDisplay(display)
    CreatureBack.displayId = display
    for card in pairs(cards) do CreatureBack.update(card) end
end

CreatureBack._test = { model = function(card) return models[card] end }
