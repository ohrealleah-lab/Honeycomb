-- A dropdown list for Options (Card Back, Card Font, Picture). WoW's newer dropdown
-- (WowStyle1DropdownTemplate + MenuUtil) is used where the client has it (Forever does, per
-- Leah's test, 2026-11-27); else the classic UIDropDownMenu; else a plain button that steps
-- through the choices. A long list scrolls.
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
local function menuDropdown(spec)
    if not (MenuUtil and templateExists("WowStyle1DropdownTemplate")) then return nil end
    local ok, d = pcall(CreateFrame, "DropdownButton", nil, spec.parent, "WowStyle1DropdownTemplate")
    if not (ok and d and d.SetupMenu and d.GenerateMenu) then return nil end
    d.kind = "menu"
    d:SetWidth(spec.width)
    d:SetupMenu(function(_, root)
        if root.SetScrollMode then root:SetScrollMode(320) end
        for _, item in ipairs(spec.items()) do
            root:CreateRadio(item.text,
                function() return spec.selected() == item.key end,
                function() spec.pick(item.key) end)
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
