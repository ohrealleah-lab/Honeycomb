-- The Options screen (the app's HoneycombOptionsView): Sound Effects, No Stress Mode,
-- Honey Mode, Hide Hint Button, Manually Dismiss Banners, Hide the Bee, Background, Felt
-- Vignette, Card Back, View Stats and Reset Size. OK saves; Cancel throws the changes
-- away. No Stress Mode takes effect from the next match (the app locks it for the match
-- in progress).
local _, ns = ...
local L, Profile, Felt = ns.L, ns.Profile, ns.Felt
local OptionsPanel = {}
ns.OptionsPanel = OptionsPanel

local ITEMS = {
    { key = "sound", label = "soundEffects" },
    { key = "noStressMode", label = "noStressMode", tip = "noStressModeTooltip" },
    { key = "honeyMode", label = "honeyMode", tip = "honeyModeTooltip" },
    { key = "hideHintButton", label = "hideHintButton" },
    { key = "manuallyDismissBanners", label = "manuallyDismissBanners" },
    { key = "hideBee", label = "hideBee" },
}

local panel, boxes
OptionsPanel.onApply = nil     -- the main window applies the settings
OptionsPanel.onViewStats = nil

---------------------------------------------------------------------------
-- Background: a row of swatches (Leah's choice over a dropdown, which differs between
-- Forever and Retail). The choice waits for OK like the other options; the Options
-- screen covers the board, so the felt changes when Options closes.
---------------------------------------------------------------------------
local swatches, feltName
local vignetteBox, vignetteText
local pendingFelt, pendingCustom
local SWATCH = 22

local function refreshSwatches()
    for _, sw in ipairs(swatches) do
        if sw.selected then sw.selected:SetShown(sw.key == pendingFelt) end
        if sw.key == "custom" then
            sw.fill:SetColorTexture(pendingCustom[1], pendingCustom[2], pendingCustom[3])
        end
    end
    feltName:SetText(L[Felt.get(pendingFelt).label])
    -- Felt Vignette greys out while Transparent is picked (Leah's choice): there's no felt
    -- to darken. It keeps its tick for when a colour is picked again.
    local usable = pendingFelt ~= "transparent"
    vignetteBox:SetEnabled(usable)
    if usable then vignetteText:SetTextColor(1, 1, 1) else vignetteText:SetTextColor(0.5, 0.5, 0.5) end
end

-- WoW's own colour picker for Custom. Retail has SetupColorPickerAndShow; older clients
-- set the picker's fields and show it.
local function openColorPicker()
    local picker = ColorPickerFrame
    if not picker then return end
    local start = { pendingCustom[1], pendingCustom[2], pendingCustom[3] }
    local function changed()
        if not panel:IsShown() then return end
        local r, g, b = picker:GetColorRGB()
        pendingCustom = Felt.customColor({ r, g, b })
        pendingFelt = "custom"   -- picking a colour picks Custom (review 2, #6)
        refreshSwatches()
    end
    local function cancelled()
        if not panel:IsShown() then return end
        pendingCustom = start
        refreshSwatches()
    end
    if picker.SetupColorPickerAndShow then
        picker:SetupColorPickerAndShow({ r = start[1], g = start[2], b = start[3], hasOpacity = false,
                                         swatchFunc = changed, cancelFunc = cancelled })
    else
        picker:Hide()
        picker.hasOpacity = false
        picker.func, picker.opacityFunc, picker.cancelFunc = changed, nil, cancelled
        picker.previousValues = start
        picker:SetColorRGB(start[1], start[2], start[3])
        ShowUIPanel(picker)
    end
    OptionsPanel.pickerChanged = changed   -- so closing Options knows the picker is still ours
end

local function createSwatches(y)
    local label = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    label:SetPoint("TOPLEFT", 30, y)
    label:SetText(L.backgroundLabel)

    swatches = {}
    local prev
    for k, f in ipairs(Felt.LIST) do
        local sw = CreateFrame("Button", nil, panel)
        sw:SetSize(SWATCH, SWATCH)
        if prev then sw:SetPoint("LEFT", prev, "RIGHT", 5, 0)
        else sw:SetPoint("LEFT", label, "RIGHT", 12, 0) end
        -- Gold ring when chosen, a dark edge, then the colour.
        sw.selected = sw:CreateTexture(nil, "BACKGROUND")
        sw.selected:SetPoint("TOPLEFT", -2, 2)
        sw.selected:SetPoint("BOTTOMRIGHT", 2, -2)
        sw.selected:SetColorTexture(1, 0.82, 0)
        local edge = sw:CreateTexture(nil, "BORDER")
        edge:SetAllPoints()
        edge:SetColorTexture(0, 0, 0)
        if f.key == "transparent" then
            -- A grey checkerboard, the usual sign for "see-through".
            local half = (SWATCH - 2) / 2
            for q = 0, 3 do
                local t = sw:CreateTexture(nil, "ARTWORK")
                t:SetSize(half, half)
                t:SetPoint("TOPLEFT", 1 + (q % 2) * half, -1 - math.floor(q / 2) * half)
                local v = (q == 0 or q == 3) and 0.85 or 0.55
                t:SetColorTexture(v, v, v)
            end
        else
            sw.fill = sw:CreateTexture(nil, "ARTWORK")
            sw.fill:SetPoint("TOPLEFT", 1, -1)
            sw.fill:SetPoint("BOTTOMRIGHT", -1, 1)
            if f.color then sw.fill:SetColorTexture(f.color[1], f.color[2], f.color[3]) end
        end
        if f.key == "custom" then
            local plus = sw:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            plus:SetPoint("CENTER", 0, 1)
            plus:SetText("+")
        end
        sw.key = f.key
        sw:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(L[f.label], 1, 1, 1)
            GameTooltip:Show()
        end)
        sw:SetScript("OnLeave", function() GameTooltip:Hide() end)
        sw:SetScript("OnClick", function()
            pendingFelt = f.key
            refreshSwatches()
            if f.key == "custom" then openColorPicker() end
        end)
        swatches[k] = sw
        prev = sw
    end

    -- The chosen colour's name on its own line under the swatches, so it never runs into
    -- the game options on the right (Leah, 2026-11-26).
    feltName = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    feltName:SetPoint("TOPLEFT", swatches[1], "BOTTOMLEFT", 0, -6)
end

---------------------------------------------------------------------------
-- Card Back: one dropdown with every back (the picture backs, then the creatures of
-- roadmap feature 14, in one plain list: Leah, 2026-11-27) and a preview card of the
-- chosen one beside it. It replaced the row of little cards. Waits for OK like the other
-- options. WoW's newer dropdown (WowStyle1DropdownTemplate + MenuUtil) is used where the
-- client has it (Forever does, per Leah's test); else the classic UIDropDownMenu; else a
-- plain button that steps through the backs.
---------------------------------------------------------------------------
local backDropdown, backPreview, previewPic, previewCreature, pendingBack
local PREVIEW_W, PREVIEW_H = 64, 90

local function backLabel(key)
    for _, bk in ipairs(ns.CardView.BACKS) do
        if bk.key == key then return L[bk.label] end
    end
    return ""
end

local function refreshBacks()
    local CardView = ns.CardView
    previewPic:SetTexture(CardView.backFile(pendingBack))
    if previewCreature then previewCreature:ShowCreature(CardView.backDisplay(pendingBack)) end
    local text = backLabel(pendingBack)
    backDropdown.shownText = text
    if backDropdown.kind == "menu" then
        backDropdown:GenerateMenu()   -- shows the chosen back's name
    elseif backDropdown.kind == "classic" then
        UIDropDownMenu_SetText(backDropdown, text)
    else
        backDropdown:SetText(text)
    end
end

-- Picks back `key` in Options (saved on OK).
function OptionsPanel.pickBack(key)
    pendingBack = ns.CardView.validBack(key)
    refreshBacks()
end

local function templateExists(t)
    local X = C_XMLUtil
    if not (X and X.GetTemplateInfo) then return true end   -- can't ask: try it
    local ok, info = pcall(X.GetTemplateInfo, t)
    return ok and info ~= nil
end

-- WoW's newer dropdown, if this client has it (a long list scrolls).
local function menuDropdown()
    if not (MenuUtil and templateExists("WowStyle1DropdownTemplate")) then return nil end
    local ok, d = pcall(CreateFrame, "DropdownButton", nil, panel, "WowStyle1DropdownTemplate")
    if not (ok and d and d.SetupMenu and d.GenerateMenu) then return nil end
    d.kind = "menu"
    d:SetWidth(160)
    d:SetupMenu(function(_, root)
        if root.SetScrollMode then root:SetScrollMode(320) end
        for _, bk in ipairs(ns.CardView.BACKS) do
            root:CreateRadio(L[bk.label],
                function() return pendingBack == bk.key end,
                function() OptionsPanel.pickBack(bk.key) end)
        end
    end)
    return d
end

-- The classic dropdown (older clients).
local function classicDropdown()
    if not (UIDropDownMenu_Initialize and UIDropDownMenu_CreateInfo and UIDropDownMenu_AddButton
            and UIDropDownMenu_SetText and templateExists("UIDropDownMenuTemplate")) then return nil end
    local ok, d = pcall(CreateFrame, "Frame", "HoneycombCardBackDropdown", panel, "UIDropDownMenuTemplate")
    if not (ok and d) then return nil end
    d.kind = "classic"
    if UIDropDownMenu_SetWidth then UIDropDownMenu_SetWidth(d, 140) end
    UIDropDownMenu_Initialize(d, function(_, level)
        for _, bk in ipairs(ns.CardView.BACKS) do
            local info = UIDropDownMenu_CreateInfo()
            info.text = L[bk.label]
            info.checked = pendingBack == bk.key
            info.func = function() OptionsPanel.pickBack(bk.key) end
            UIDropDownMenu_AddButton(info, level)
        end
    end)
    return d
end

-- Last resort: a button that steps to the next back.
local function stepButton()
    local d = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    d.kind = "button"
    d:SetSize(160, 24)
    d:SetScript("OnClick", function()
        local backs = ns.CardView.BACKS
        for k, bk in ipairs(backs) do
            if bk.key == pendingBack then
                OptionsPanel.pickBack(backs[k % #backs + 1].key)
                return
            end
        end
        OptionsPanel.pickBack(backs[1].key)
    end)
    return d
end

local function createBackChooser()
    local CardView = ns.CardView
    local label = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    label:SetPoint("TOPLEFT", panel, "TOP", 40, -48)
    label:SetText(L.cardBackLabel)
    backDropdown = menuDropdown() or classicDropdown() or stepButton()
    -- The classic dropdown has wide empty edges of its own; pull it left to line up.
    backDropdown:SetPoint("TOPLEFT", label, "BOTTOMLEFT", backDropdown.kind == "classic" and -16 or 0, -8)
    -- The preview card: the back's picture, or a creature on its cream card.
    backPreview = CreateFrame("Frame", nil, panel)
    backPreview:SetSize(PREVIEW_W, PREVIEW_H)
    backPreview:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 172, -6)
    previewPic = backPreview:CreateTexture(nil, "ARTWORK")
    previewPic:SetTexCoord(0, 1, 0, 362 / 512)
    previewPic:SetAllPoints()
    previewCreature = ns.CreatureBack.makeFrame(backPreview)
    pendingBack = CardView.validBack(Profile.settings().cardBack)
    refreshBacks()
end

function OptionsPanel.create(parent)
    panel = CreateFrame("Frame", nil, parent)
    panel:SetAllPoints()
    panel:SetFrameLevel(parent:GetFrameLevel() + 50)
    panel:EnableMouse(true)
    local bg = panel:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.05, 0.05, 0.05, 0.95)
    panel:Hide()

    local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -12)
    title:SetText(L.options)

    boxes = {}
    for k, item in ipairs(ITEMS) do
        local cb = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
        cb:SetSize(26, 26)
        cb:SetPoint("TOPLEFT", 24, -44 - (k - 1) * 32)
        local text = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        text:SetPoint("LEFT", cb, "RIGHT", 6, 0)
        text:SetText(L[item.label])
        if item.tip then
            cb:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetText(L[item.label], 1, 0.8, 0)
                GameTooltip:AddLine(L[item.tip], 1, 1, 1, true)
                GameTooltip:Show()
            end)
            cb:SetScript("OnLeave", function() GameTooltip:Hide() end)
        end
        cb.key = item.key
        boxes[k] = cb
    end

    createSwatches(-44 - #ITEMS * 32 - 4)
    createBackChooser()

    -- Felt Vignette, under Background (and the colour's name) like the app's. Saved with the
    -- other boxes.
    vignetteBox = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
    vignetteBox:SetSize(26, 26)
    vignetteBox:SetPoint("TOPLEFT", 24, -44 - #ITEMS * 32 - 52)
    vignetteText = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    vignetteText:SetPoint("LEFT", vignetteBox, "RIGHT", 6, 0)
    vignetteText:SetText(L.feltVignetteToggle)
    vignetteBox.key = "feltVignette"
    boxes[#boxes + 1] = vignetteBox

    local stats = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    stats:SetSize(120, 24)
    stats:SetPoint("TOPLEFT", 24, -44 - #ITEMS * 32 - 94)
    stats:SetText(L.viewStats)
    stats:SetScript("OnClick", function()
        if OptionsPanel.onViewStats then OptionsPanel.onViewStats() end
    end)
    -- Reset Size (feature 11): normal size, back in the middle, right away (doesn't wait
    -- for OK; Leah's choice).
    local resetSize = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    resetSize:SetSize(140, 24)
    resetSize:SetPoint("LEFT", stats, "RIGHT", 8, 0)
    resetSize:SetText(L.resetSize)
    resetSize:SetScript("OnClick", function() ns.Zoom.reset() end)

    local ok = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    ok:SetSize(100, 24)
    ok:SetPoint("BOTTOMRIGHT", -16, 12)
    ok:SetText(L.ok)
    ok:SetScript("OnClick", function()
        local s = Profile.settings()
        for _, cb in ipairs(boxes) do s[cb.key] = cb:GetChecked() and true or false end
        s.felt = pendingFelt
        s.customFelt = { pendingCustom[1], pendingCustom[2], pendingCustom[3] }
        s.cardBack = pendingBack
        panel:Hide()
        if OptionsPanel.onApply then OptionsPanel.onApply() end
        -- The current game's own options (Solitaire's draw mode and Vegas scoring).
        local g = OptionsPanel.currentGame()
        if g and g.optionsFrame then g.options.commit(g.optionsFrame) end
    end)
    local cancel = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    cancel:SetSize(100, 24)
    cancel:SetPoint("RIGHT", ok, "LEFT", -8, 0)
    cancel:SetText(L.cancel)
    cancel:SetScript("OnClick", function() panel:Hide() end)
    -- Options closing (OK, Cancel, Escape, combat) closes our colour picker too.
    panel:SetScript("OnHide", function()
        -- Only if the picker is still ours (Retail keeps swatchFunc, older pickers func):
        -- another addon may have opened it since (review 2, #8).
        local p, ours = ColorPickerFrame, OptionsPanel.pickerChanged
        if p and ours and p:IsShown() and (rawget(p, "swatchFunc") == ours or rawget(p, "func") == ours) then
            p:Hide()
        end
        OptionsPanel.pickerChanged = nil
    end)
    OptionsPanel._test = { boxes = boxes, ok = ok, cancel = cancel, stats = stats, resetSize = resetSize, swatches = swatches,
                           vignetteBox = vignetteBox,
                           backDropdown = function() return backDropdown end,
                           backPreview = function() return previewPic, previewCreature end,
                           pendingBack = function() return pendingBack end,
                           feltName = function() return feltName:GetText() end }
end

-- The game on screen (Games.lua), whose own options section shows in the right column.
function OptionsPanel.currentGame()
    local G = ns.Games
    return G and G.byKey[G.currentKey() or ""] or nil
end

function OptionsPanel.open()
    local G = ns.Games
    for _, g in ipairs(G and G.list or {}) do if g.optionsFrame then g.optionsFrame:Hide() end end
    local g = OptionsPanel.currentGame()
    if g and g.options then
        g.optionsFrame = g.optionsFrame or g.options.create(panel)
        g.options.load(g.optionsFrame)
        g.optionsFrame:Show()
    end
    local s = Profile.settings()
    for _, cb in ipairs(boxes) do cb:SetChecked(s[cb.key]) end
    pendingFelt = Felt.get(s.felt).key
    pendingCustom = Felt.customColor(s.customFelt)
    refreshSwatches()
    pendingBack = ns.CardView.validBack(s.cardBack)
    refreshBacks()
    panel:Show()
end

function OptionsPanel.isOpen() return panel and panel:IsShown() end

-- Closes Options without saving, like Cancel (a tab switch: review 3, #14).
function OptionsPanel.close() if panel then panel:Hide() end end
