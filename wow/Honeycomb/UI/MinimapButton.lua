-- The minimap button (roadmap feature 17; Options > Settings > Show Minimap Button, off by
-- default so nothing changes unless a player wants it). Leah's choices (2026-11-27): a click
-- opens or closes Honeycomb, dragging moves it around the minimap's edge (its place is
-- remembered in HoneycombDB.minimapAngle), and hovering shows "Honeycomb". The addon's bee
-- icon in WoW's usual round minimap-button frame.
local _, ns = ...

local MinimapButton = {}
ns.MinimapButton = MinimapButton

local button
-- Top-left of the minimap, in degrees: between the north marker and the buttons WoW and most
-- addons put on the left. It was the bottom-left (225), where another addon's button covered
-- ours on Leah's Forever minimap (2026-11-28). Players who dragged theirs keep their place.
local DEFAULT_ANGLE = 120
local LEVEL = 20   -- above the usual minimap buttons (LibDBIcon's are 8), so ours is never hidden

local function angle()
    local a = HoneycombDB and tonumber(HoneycombDB.minimapAngle)
    return a or DEFAULT_ANGLE
end

-- Puts the button on the minimap's edge at angle `a` (degrees, 0 = right, counter-clockwise).
local function place(a)
    local r = (Minimap:GetWidth() or 140) / 2 + 5
    local rad = math.rad(a)
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", math.cos(rad) * r, math.sin(rad) * r)
end

-- While dragging: follow the cursor round the edge.
local function follow()
    local mx, my = Minimap:GetCenter()
    if not mx then return end
    local x, y = GetCursorPosition()
    local s = Minimap:GetEffectiveScale()
    local a = math.deg(math.atan2(y / s - my, x / s - mx))
    if HoneycombDB then HoneycombDB.minimapAngle = a end
    place(a)
end

local function create()
    if not Minimap then return nil end
    local b = CreateFrame("Button", "HoneycombMinimapButton", Minimap)
    b:SetSize(31, 31)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(LEVEL)
    b:RegisterForClicks("LeftButtonUp")
    b:RegisterForDrag("LeftButton")
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    bg:SetSize(20, 20)
    bg:SetPoint("CENTER")
    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(ns.CardView.MEDIA .. "icon")
    icon:SetSize(20, 20)
    icon:SetPoint("CENTER")
    b.icon = icon
    local border = b:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")
    b:SetScript("OnClick", function() if ns.toggle then ns.toggle() end end)
    b:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", follow) end)
    b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(ns.L.title, 1, 1, 1)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end

-- Shows or hides the button to match Options > Settings > Show Minimap Button.
function MinimapButton.apply()
    local s = ns.Profile.settings()
    local want = s and s.minimapButton
    if want and not button then button = create() end
    if not button then return end
    if want then
        place(angle())
        button:Show()
    else
        button:Hide()
    end
end

MinimapButton._test = { button = function() return button end, follow = follow,
                         DEFAULT_ANGLE = DEFAULT_ANGLE }
