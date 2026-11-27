-- The Options screen (the app's HoneycombOptionsView): Sound Effects, No Stress Mode,
-- Honey Mode, Hide Hint Button, Manually Dismiss Banners, Hide the Bee, Background, Felt
-- Vignette, and View Stats. OK saves; Cancel throws the changes away. No Stress Mode takes effect from
-- the next match (the app locks it for the match in progress).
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
-- Card Back: the backs as little cards to click, top right (Rainbow Bee, SoliBee, Vulpera,
-- Moogle), in one row with the chosen back's name on its own line underneath, like
-- Background's colour name (Leah, 2026-11-26). Waits for OK like the other options.
---------------------------------------------------------------------------
local backButtons, pendingBack, backName
local THUMB_W, THUMB_H = 44, 62
local THUMB_GAP = 16

local function refreshBacks()
    for _, bb in ipairs(backButtons) do
        bb.selected:SetShown(bb.key == pendingBack)
        if bb.key == pendingBack then backName:SetText(L[bb.label]) end
    end
end

local function createBackChooser()
    local CardView = ns.CardView
    local label = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    label:SetPoint("TOPLEFT", panel, "TOP", 40, -48)
    label:SetText(L.cardBackLabel)
    backButtons = {}
    for k, bk in ipairs(CardView.BACKS) do
        local b = CreateFrame("Button", nil, panel)
        b:SetSize(THUMB_W, THUMB_H)
        b:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 6 + (k - 1) * (THUMB_W + THUMB_GAP), -12)
        -- A gold card shape just around it when chosen, then the back itself.
        b.selected = b:CreateTexture(nil, "BACKGROUND")
        b.selected:SetTexture(CardView.MEDIA .. "card_mask.tga")
        b.selected:SetTexCoord(0, 1, 0, 362 / 512)
        b.selected:SetPoint("TOPLEFT", -3, 3)
        b.selected:SetPoint("BOTTOMRIGHT", 3, -3)
        b.selected:SetVertexColor(1, 0.82, 0)
        local pic = b:CreateTexture(nil, "ARTWORK")
        pic:SetTexture(CardView.backFile(bk.key))
        pic:SetTexCoord(0, 1, 0, 362 / 512)
        pic:SetAllPoints()
        -- Hovering shows a back's name too, before it's picked.
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(L[bk.label], 1, 1, 1)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        b.key, b.label = bk.key, bk.label
        b:SetScript("OnClick", function()
            pendingBack = bk.key
            refreshBacks()
        end)
        backButtons[k] = b
    end
    backName = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    backName:SetPoint("TOPLEFT", backButtons[1], "BOTTOMLEFT", 0, -8)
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
                           vignetteBox = vignetteBox, backButtons = backButtons,
                           backName = function() return backName:GetText() end,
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
