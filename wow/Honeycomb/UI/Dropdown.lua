-- A dropdown list for Options (Card Back, Card Font, Picture). WoW's newer dropdown
-- (WowStyle1DropdownTemplate + MenuUtil) is used where the client has it (Forever does, per
-- Leah's test, 2026-11-27); else the classic UIDropDownMenu; else a plain button that steps
-- through the choices. A long list scrolls, and opens scrolled to the chosen item (Leah,
-- 2026-12-01). Our lists are solid, so Options doesn't show through them (Leah, 2026-12-01).
local _, ns = ...

local Dropdown = {}
ns.Dropdown = Dropdown

local function templateExists(t)
    local X = C_XMLUtil
    if not (X and X.GetTemplateInfo) then return true end   -- can't ask: try it
    local ok, info = pcall(X.GetTemplateInfo, t)
    return ok and info ~= nil
end

-- spec = { parent, name (a unique global name, for the classic dropdown), width,
--          items = function() return { { key, text }, ... } end,
--          selected = function() return key end, pick = function(key) end }
-- Scrolls an open menu's list so item `index` of `count` sits in the middle (or as near as
-- the list's ends allow). WoW's menu puts a long list in a ScrollBox; a client without one,
-- or a list that all fits, is left alone.
function Dropdown.scrollToChosen(menu, index, count)
    if not (menu and index and count and count > 1) then return end
    local box = menu.ScrollBox
    if not (box and box.SetScrollPercentage) then return end
    local ok, shown = pcall(function()
        return box.GetVisibleExtentPercentage and box:GetVisibleExtentPercentage() or nil
    end)
    local pct
    if ok and shown and shown > 0 and shown < 1 then
        local visible = shown * count   -- how many items fit
        pct = (index - 0.5 - visible / 2) / (count - visible)
    else
        pct = (index - 1) / (count - 1)
    end
    pcall(box.SetScrollPercentage, box, math.max(0, math.min(1, pct)))
end

-- WoW's menu is a little see-through. While one of our lists is open, a solid dark panel of
-- our own sits just behind it, inside its border. WoW won't let addons draw on its menu frames
-- ("Use of function 'CreateTexture' is disallowed", Leah's test 2026-12-01), so the panel is a
-- frame of ours, only lined up with the menu, and hidden when the list closes.
local SOLID = { 0.06, 0.06, 0.06, 1 }
local SOLID_INSET = 5
local backing
function Dropdown.solidBacking(menu, on)
    if not on then
        if backing then backing:Hide(); backing:ClearAllPoints() end
        return
    end
    if not (menu and menu.GetFrameStrata and menu.GetFrameLevel) then return end
    if not backing then
        backing = CreateFrame("Frame", nil, UIParent)
        local t = backing:CreateTexture(nil, "BACKGROUND")
        t:SetAllPoints()
        t:SetColorTexture(SOLID[1], SOLID[2], SOLID[3], SOLID[4])
        backing.texture = t
        Dropdown._backing = backing   -- for the tests
    end
    pcall(function()
        backing:SetFrameStrata(menu:GetFrameStrata())
        backing:SetFrameLevel(math.max(0, menu:GetFrameLevel() - 1))
        backing:ClearAllPoints()
        backing:SetPoint("TOPLEFT", menu, "TOPLEFT", SOLID_INSET, -SOLID_INSET)
        backing:SetPoint("BOTTOMRIGHT", menu, "BOTTOMRIGHT", -SOLID_INSET, SOLID_INSET)
        backing:Show()
    end)
end

local function menuDropdown(spec)
    if not (MenuUtil and templateExists("WowStyle1DropdownTemplate")) then return nil end
    local ok, d = pcall(CreateFrame, "DropdownButton", nil, spec.parent, "WowStyle1DropdownTemplate")
    if not (ok and d and d.SetupMenu and d.GenerateMenu) then return nil end
    d.kind = "menu"
    d:SetWidth(spec.width)
    d:SetupMenu(function(_, root)
        if root.SetScrollMode then root:SetScrollMode(320) end
        local items, chosen = spec.items(), nil
        for k, item in ipairs(items) do
            if spec.selected() == item.key then chosen = k end
            root:CreateRadio(item.text,
                function() return spec.selected() == item.key end,
                function() spec.pick(item.key) end)
        end
        -- Solid, and open at the chosen item: once the menu is made, and again a frame later
        -- when WoW has laid the list out (it may not know the list's size at first).
        if root.AddMenuAcquiredCallback then
            root:AddMenuAcquiredCallback(function(menu)
                if chosen then
                    Dropdown.scrollToChosen(menu, chosen, #items)
                    if C_Timer then
                        C_Timer.After(0, function() Dropdown.scrollToChosen(menu, chosen, #items) end)
                    end
                end
                Dropdown.solidBacking(menu, true)
            end)
        end
        if root.AddMenuReleasedCallback then
            root:AddMenuReleasedCallback(function(menu) Dropdown.solidBacking(menu, false) end)
        end
    end)
    return d
end

local function classicDropdown(spec)
    if not (UIDropDownMenu_Initialize and UIDropDownMenu_CreateInfo and UIDropDownMenu_AddButton
            and UIDropDownMenu_SetText and templateExists("UIDropDownMenuTemplate")) then return nil end
    local ok, d = pcall(CreateFrame, "Frame", spec.name, spec.parent, "UIDropDownMenuTemplate")
    if not (ok and d) then return nil end
    d.kind = "classic"
    if UIDropDownMenu_SetWidth then UIDropDownMenu_SetWidth(d, spec.width - 20) end
    UIDropDownMenu_Initialize(d, function(_, level)
        for _, item in ipairs(spec.items()) do
            local info = UIDropDownMenu_CreateInfo()
            info.text = item.text
            info.checked = spec.selected() == item.key
            info.func = function() spec.pick(item.key) end
            UIDropDownMenu_AddButton(info, level)
        end
    end)
    return d
end

local function stepButton(spec)
    local d = CreateFrame("Button", nil, spec.parent, "UIPanelButtonTemplate")
    d.kind = "button"
    d:SetSize(spec.width, 24)
    d:SetScript("OnClick", function()
        local items, now = spec.items(), spec.selected()
        for k, item in ipairs(items) do
            if item.key == now then
                spec.pick(items[k % #items + 1].key)
                return
            end
        end
        spec.pick(items[1].key)
    end)
    return d
end

function Dropdown.new(spec)
    local d = menuDropdown(spec) or classicDropdown(spec) or stepButton(spec)
    d.spec = spec
    -- Shows the chosen item's name (call after the choice changes).
    function d:Refresh()
        local text = ""
        for _, item in ipairs(spec.items()) do
            if item.key == spec.selected() then text = item.text end
        end
        self.shownText = text
        if self.kind == "menu" then
            self:GenerateMenu()
        elseif self.kind == "classic" then
            UIDropDownMenu_SetText(self, text)
        else
            self:SetText(text)
        end
    end
    -- Places it under `anchor`; the classic dropdown has wide empty edges, so it's pulled left.
    function d:PlaceUnder(anchor, y)
        self:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", self.kind == "classic" and -16 or 0, y or -8)
    end
    return d
end
