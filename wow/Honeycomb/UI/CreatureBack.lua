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

local CreatureBack = { displayId = nil, INSET_PART = 0.09 }   -- the model's inset, of the card's width
ns.CreatureBack = CreatureBack

local models = setmetatable({}, { __mode = "k" })   -- card widget -> its creature frame
local cards = setmetatable({}, { __mode = "k" })    -- every card that has asked

-- A creature frame over the card's back (the cream edge and the navy window, Leah's pick
-- "D"), with the moving model inside the window. Mouse clicks go through to the card.
function CreatureBack.makeFrame(parent, width)
    local h = CreateFrame("Frame", nil, parent)
    h:SetAllPoints(parent)
    h:SetFrameLevel(parent:GetFrameLevel() + 1)   -- over the card's back picture
    h:EnableMouse(false)
    local ok, m = pcall(CreateFrame, "PlayerModel", nil, h)
    if not ok or not m then return nil end
    -- Inside the window. The card's own width is used: WoW may not know the width of a card's
    -- inner frame before the card is placed (code review 7, #3).
    local inset = math.floor((width or parent:GetWidth() or 72) * CreatureBack.INSET_PART + 0.5)
    m:SetPoint("TOPLEFT", inset, -inset)
    m:SetPoint("BOTTOMRIGHT", -inset, inset)
    m:EnableMouse(false)
    if m.SetKeepModelOnHide then m:SetKeepModelOnHide(true) end
    -- A model that finishes loading may reset the camera: set it again then.
    if m.HasScript and m:HasScript("OnModelLoaded") then
        m:SetScript("OnModelLoaded", function(self)
            if self.SetCamDistanceScale then self:SetCamDistanceScale(h.camera or 1) end
        end)
    end
    h.model = m
    -- Shows creature `display` (a model number) with the camera `camera` times further back
    -- than WoW's own framing (wide creatures fit the window), or hides the frame for nil.
    function h:ShowCreature(display, camera)
        if not display then self:Hide() return end
        if self.shownId ~= display then
            self.model:SetDisplayInfo(display)
            self.shownId = display
        end
        if self.model.SetCamDistanceScale then self.model:SetCamDistanceScale(camera or 1) end
        self.camera = camera or 1
        self:Show()
    end
    h:Hide()
    return h
end

-- Shows or hides card's creature: only while a creature back is chosen, the card shows its
-- back, the whole card can be seen, and it isn't mid-flip.
function CreatureBack.update(card)
    cards[card] = true
    -- A WoW picture back's emblem (feature 16) and a coloured window show whenever the back does.
    local backShown = card.back and card.back:IsShown() or false
    if card.emblem then card.emblem:SetShown(card.emblem.hasPicture and backShown or false) end
    if card.backFill then card.backFill:SetShown(card.backFill.hasWindow and backShown or false) end
    local want = CreatureBack.displayId and card.back and card.back:IsShown()
        and not card.covered and not card.flipping
    local h = models[card]
    if want and not h then
        h = CreatureBack.makeFrame(card.body or card, card.w)
        models[card] = h
    end
    if h then h:ShowCreature(want and CreatureBack.displayId or nil, CreatureBack.camera) end
end

-- Makes card `card`'s creature holder now (hidden) rather than when a creature first shows:
-- the Themes tab's hero keeps one handle to it (feature 21).
function CreatureBack.ensure(card)
    if not models[card] then models[card] = CreatureBack.makeFrame(card.body or card, card.w) end
    CreatureBack.update(card)
end

-- The chosen back's creature (a model number), or nil for a picture back. Every card is
-- refreshed, which also shows or hides WoW picture emblems for the new back.
function CreatureBack.setDisplay(display, camera)
    CreatureBack.displayId, CreatureBack.camera = display, camera or 1
    for card in pairs(cards) do CreatureBack.update(card) end
end

CreatureBack._test = { model = function(card) return models[card] end }
