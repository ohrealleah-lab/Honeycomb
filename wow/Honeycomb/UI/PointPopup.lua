-- Honey Mode's point popup for Solitaire and Beecell ("+10", "+5", "-15", "+$5"), like the
-- Mac's CardView: bold, on the top-right corner of the card that scored, in that card's suit
-- colour (red cards red, black cards near-black; Leah, 2026-11-30) with a white glow so it
-- reads on the white card. It pops in over 0.3 s, stays until 1 s, then fades over 0.3 s.
--
-- It sits on its own frame above every card. It used to be text on the panel itself, under
-- the cards, anchored just above the card's top edge, so the card above in a column (or any
-- card) covered it and it never showed (Leah, 2026-11-30).
local _, ns = ...

local PointPopup = {}
ns.PointPopup = PointPopup

-- Above the cards (a full column tops out near level 23), below the win's bouncing cards (30)
-- and the banners and boxes.
PointPopup.LEVEL = 28
PointPopup.TIME = 1.0       -- the Mac's: gone after 1 s
PointPopup.FADE = 0.3       -- the Mac's easeOut(0.3), in and out
local SIZE = 14             -- the Mac's 24 on a 128-wide card, at WoW's 72
local PAD = 6               -- the Mac's 10 from the corner, at WoW's size
-- The white glow: the text drawn in white one step round it in every direction.
local GLOW = { { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 }, { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } }

local function newText(f, layer)
    local fs = f:CreateFontString(nil, layer)
    ns.CardFont.apply(fs, ns.CardFont.BOLD, SIZE, "")
    fs:SetJustifyH("RIGHT")
    return fs
end

function PointPopup.create(panel)
    local f = CreateFrame("Frame", nil, panel)
    f:SetSize(60, SIZE + 4)
    f:SetFrameLevel(panel:GetFrameLevel() + PointPopup.LEVEL)
    f:EnableMouse(false)   -- clicks go through to the card under it
    f.glow = {}
    for k, o in ipairs(GLOW) do
        local g = newText(f, "ARTWORK")
        g:SetPoint("TOPRIGHT", f, "TOPRIGHT", o[1], o[2])
        g:SetTextColor(1, 1, 1, 0.9)
        f.glow[k] = g
    end
    f.text = newText(f, "OVERLAY")
    f.text:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)

    -- Pops in: fades up while it grows a little, then settles back (0.3 s in all).
    f.popIn = f:CreateAnimationGroup()
    local appear = f.popIn:CreateAnimation("Alpha")
    appear:SetFromAlpha(0)
    appear:SetToAlpha(1)
    appear:SetDuration(PointPopup.FADE / 2)
    appear:SetSmoothing("OUT")
    appear:SetOrder(1)
    local grow = f.popIn:CreateAnimation("Scale")
    grow:SetScale(1.25, 1.25)
    grow:SetDuration(PointPopup.FADE / 2)
    grow:SetSmoothing("OUT")
    grow:SetOrder(1)
    local settle = f.popIn:CreateAnimation("Scale")
    settle:SetScale(1 / 1.25, 1 / 1.25)
    settle:SetDuration(PointPopup.FADE / 2)
    settle:SetSmoothing("IN")
    settle:SetOrder(2)

    -- Fades out, and is hidden the moment the fade ends so it can't flash back to full.
    f.fadeOut = f:CreateAnimationGroup()
    local vanish = f.fadeOut:CreateAnimation("Alpha")
    vanish:SetFromAlpha(1)
    vanish:SetToAlpha(0)
    vanish:SetDuration(PointPopup.FADE)
    vanish:SetSmoothing("OUT")
    f.fadeOut:SetScript("OnFinished", function() PointPopup.hide(f) end)

    f:Hide()
    return f
end

-- Shows `text` on card widget `w` (a PlayingCard showing `card`).
function PointPopup.show(f, w, card, text)
    PointPopup.hide(f)
    -- The card's suit text colour (Custom Card Colors, feature 21), like the Mac's CardView.
    local c = ns.CardColors.get((card.suit == "H" or card.suit == "D") and "redSuit" or "blackSuit")
    f.text:SetText(text)
    f.text:SetTextColor(c[1], c[2], c[3])
    for _, g in ipairs(f.glow) do g:SetText(text) end
    -- Just as wide as the words, so it grows from their middle.
    f:SetWidth(f.text:GetStringWidth() + 2)
    f:ClearAllPoints()
    f:SetPoint("TOPRIGHT", w, "TOPRIGHT", -PAD, -PAD)
    f.card = w
    f:SetAlpha(1)
    f:Show()
    f.popIn:Play()
    f.token = (f.token or 0) + 1
    local mine = f.token
    C_Timer.After(PointPopup.TIME, function()
        if f.token == mine and f:IsShown() then f.fadeOut:Play() end
    end)
    -- If WoW never finishes the fade (the window was closed mid-way), it still goes.
    C_Timer.After(PointPopup.TIME + PointPopup.FADE + 0.2, function()
        if f.token == mine then PointPopup.hide(f) end
    end)
end

function PointPopup.hide(f)
    if not f then return end
    f.token = (f.token or 0) + 1
    f.popIn:Stop()
    f.fadeOut:Stop()
    f.card = nil
    f:Hide()
end

-- After a redraw: like the Mac, the popup only shows on a card still on top of its pile.
-- `pileOf(ref)` is the game's pile for a card widget's ref.
function PointPopup.keepOnTop(f, pileOf)
    local w = f and f.card
    if not w then return end
    local pile = w:IsShown() and w.ref and pileOf(w.ref)
    if not (pile and w.index == #pile) then PointPopup.hide(f) end
end

function PointPopup.text(f) return f:IsShown() and f.text:GetText() or nil end
