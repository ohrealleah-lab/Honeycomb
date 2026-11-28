-- The Options screen (the app's HoneycombOptionsView), in two tabs (roadmap feature 17,
-- Leah 2026-11-27: a tidier page, no Mac-style themes):
--   Look:     Background (swatches, colour picker) and its Picture, Felt Vignette, Hide the
--             Bee, Card Back (dropdown and preview card) and Card Font.
--   Settings: Sound Effects, No Stress Mode, Honey Mode, Hide Hint Button, Manually Dismiss
--             Banners, Show Minimap Button, View Stats, Reset Size, the game's own options
--             (Solitaire's Draw Mode and Vegas), and Auto-Open / Auto-Close.
-- OK saves both tabs; Cancel throws the changes away. No Stress Mode takes effect from the
-- next match (the app locks it for the match in progress).
local _, ns = ...
local L, Profile, Felt = ns.L, ns.Profile, ns.Felt
local OptionsPanel = {}
ns.OptionsPanel = OptionsPanel

local SETTINGS_ITEMS = {
    { key = "sound", label = "soundEffects" },
    { key = "noStressMode", label = "noStressMode", tip = "noStressModeTooltip" },
    { key = "honeyMode", label = "honeyMode", tip = "honeyModeTooltip" },
    { key = "hideHintButton", label = "hideHintButton" },
    { key = "manuallyDismissBanners", label = "manuallyDismissBanners" },
}
-- Auto-Open and Auto-Close: a main switch each, with its choices under it.
local AUTO_GROUPS = {
    { key = "autoOpen", label = "autoOpen", items = {
        { key = "autoOpenFlight", label = "autoOpenFlight" },
        { key = "autoOpenCampfire", label = "autoOpenCampfire" },
        { key = "autoOpenSleepingBag", label = "autoOpenSleepingBag" },
        { key = "autoOpenDead", label = "autoOpenDead" } } },        -- feature 19
    { key = "autoClose", label = "autoClose", items = {
        { key = "autoCloseFlight", label = "autoCloseFlight" },
        { key = "autoCloseAlive", label = "autoCloseAlive" },        -- feature 19
        { key = "autoCloseCombat", label = "autoCloseCombat" } } },
}

local panel, lookPage, settingsPage, tabs
local boxes = {}            -- every check box, saved by its key on OK
local autoGroups = {}       -- { main = box, subs = { box, ... } }
OptionsPanel.onApply = nil     -- the main window applies the settings
OptionsPanel.onViewStats = nil

-- A check box with its label; `small` for the choices under a main switch. `x` is a
-- distance from the left edge, or { anchor = "TOP", x = n } for the right column.
local function checkBox(parent, key, label, x, y, small, tip)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    local size = small and 22 or 26
    cb:SetSize(size, size)
    if type(x) == "table" then
        cb:SetPoint("TOPLEFT", parent, x.anchor, x.x, y)
    else
        cb:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    end
    local text = parent:CreateFontString(nil, "OVERLAY", small and "GameFontHighlightSmall" or "GameFontHighlight")
    text:SetPoint("LEFT", cb, "RIGHT", 4, 0)
    text:SetText(L[label])
    cb.text = text
    if tip then
        cb:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(L[label], 1, 0.8, 0)
            GameTooltip:AddLine(L[tip], 1, 1, 1, true)
            GameTooltip:Show()
        end)
        cb:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    cb.key = key
    boxes[#boxes + 1] = cb
    return cb
end

local function setUsable(cb, usable)
    cb:SetEnabled(usable)
    if usable then cb.text:SetTextColor(1, 1, 1) else cb.text:SetTextColor(0.5, 0.5, 0.5) end
end

---------------------------------------------------------------------------
-- Look tab: Background (swatches, Leah's choice over a dropdown) and its Picture
---------------------------------------------------------------------------
local swatches, feltName
local vignetteBox
local pendingFelt, pendingCustom, pendingPicture
local pictureDropdown, picturePreview, pictureSet, pictureColor
local SWATCH = 22
local PIC_W, PIC_H = 72, 52

local pictureChecker = {}

local function refreshPicture()
    local c = Felt.color(pendingFelt, pendingCustom)
    -- The preview: the picture, a checkerboard for Transparent, or the chosen colour.
    local shown = Felt.drawPicture(pictureSet, pendingPicture, PIC_W, PIC_H)
    local clear = Felt.isClear(pendingPicture)
    for _, t in ipairs(pictureChecker) do t:SetShown(clear) end
    pictureColor:SetShown(not shown and not clear)
    pictureColor:SetColorTexture(c[1], c[2], c[3])
    pictureDropdown:Refresh()
end

local function refreshSwatches()
    for _, sw in ipairs(swatches) do
        if sw.selected then sw.selected:SetShown(sw.key == pendingFelt) end
        if sw.key == "custom" then
            sw.fill:SetColorTexture(pendingCustom[1], pendingCustom[2], pendingCustom[3])
        end
    end
    feltName:SetText(L[Felt.get(pendingFelt).label])
    -- Felt Vignette greys out while Transparent is picked (Leah's choice): there's nothing to
    -- darken. It keeps its tick for later.
    setUsable(vignetteBox, not Felt.isClear(pendingPicture))
    refreshPicture()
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

local function createSwatches(page)
    local label = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    label:SetPoint("TOPLEFT", 30, -56)
    label:SetText(L.backgroundLabel)
    swatches = {}
    local prev
    for k, f in ipairs(Felt.LIST) do
        local sw = CreateFrame("Button", nil, page)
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
        sw.fill = sw:CreateTexture(nil, "ARTWORK")
        sw.fill:SetPoint("TOPLEFT", 1, -1)
        sw.fill:SetPoint("BOTTOMRIGHT", -1, 1)
        if f.color then sw.fill:SetColorTexture(f.color[1], f.color[2], f.color[3]) end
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
    -- The chosen colour's name on its own line under the swatches (Leah, 2026-11-26).
    feltName = page:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    feltName:SetPoint("TOPLEFT", swatches[1], "BOTTOMLEFT", 0, -6)
end

-- Picks background picture `key` in Options (saved on OK).
function OptionsPanel.pickPicture(key)
    pendingPicture = Felt.picture(key).key
    refreshSwatches()
end

local function createPictureChooser(page)
    local label = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    label:SetPoint("TOPLEFT", 30, -108)
    label:SetText(L.pictureLabel)
    pictureDropdown = ns.Dropdown.new({
        parent = page, name = "HoneycombPictureDropdown", width = 170,
        items = function()
            local out = {}
            for _, p in ipairs(Felt.PICTURES) do out[#out + 1] = { key = p.key, text = L[p.label] } end
            return out
        end,
        selected = function() return pendingPicture end,
        pick = OptionsPanel.pickPicture,
    })
    pictureDropdown:PlaceUnder(label)
    picturePreview = CreateFrame("Frame", nil, page)
    picturePreview:SetSize(PIC_W, PIC_H)
    picturePreview:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 184, -4)
    local edge = picturePreview:CreateTexture(nil, "BACKGROUND", nil, -8)
    edge:SetPoint("TOPLEFT", -1, 1)
    edge:SetPoint("BOTTOMRIGHT", 1, -1)
    edge:SetColorTexture(0.6, 0.6, 0.6)
    pictureColor = picturePreview:CreateTexture(nil, "BACKGROUND", nil, -7)
    pictureColor:SetAllPoints()
    -- A grey checkerboard, the usual sign for "see-through" (Transparent).
    local cols, rows = 6, 4
    for q = 0, cols * rows - 1 do
        local t = picturePreview:CreateTexture(nil, "BACKGROUND", nil, -6)
        local x, y = q % cols, math.floor(q / cols)
        t:SetSize(PIC_W / cols, PIC_H / rows)
        t:SetPoint("TOPLEFT", x * PIC_W / cols, -y * PIC_H / rows)
        local v = ((x + y) % 2 == 0) and 0.85 or 0.55
        t:SetColorTexture(v, v, v)
        t:Hide()
        pictureChecker[#pictureChecker + 1] = t
    end
    pictureSet = Felt.pictureTextures(picturePreview, "ARTWORK", 0)
end

---------------------------------------------------------------------------
-- Look tab: Card Back (one dropdown with every back: our pictures, WoW's own pictures from
-- feature 16, then the creatures of feature 14; Leah, 2026-11-27) and a preview card
---------------------------------------------------------------------------
local backDropdown, previewPic, previewFill, previewEmblem, previewCreature, pendingBack
local PREVIEW_W, PREVIEW_H = 64, 90

local function refreshBacks()
    local CardView = ns.CardView
    previewPic:SetTexture(CardView.backFile(pendingBack))
    previewFill:SetShown(CardView.applyFill(previewFill, pendingBack))   -- the coloured window
    previewEmblem:SetShown(CardView.applyEmblem(previewEmblem, pendingBack))   -- a WoW picture (feature 16)
    if previewCreature then
        previewCreature:ShowCreature(CardView.backDisplay(pendingBack), CardView.backCamera(pendingBack))
    end
    backDropdown:Refresh()
end

-- Picks back `key` in Options (saved on OK).
function OptionsPanel.pickBack(key)
    pendingBack = ns.CardView.validBack(key)
    refreshBacks()
end

local function createBackChooser(page)
    local label = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    label:SetPoint("TOPLEFT", page, "TOP", 40, -56)
    label:SetText(L.cardBackLabel)
    backDropdown = ns.Dropdown.new({
        parent = page, name = "HoneycombCardBackDropdown", width = 160,
        items = function()
            local out = {}
            for _, bk in ipairs(ns.CardView.BACKS) do out[#out + 1] = { key = bk.key, text = L[bk.label] } end
            return out
        end,
        selected = function() return pendingBack end,
        pick = OptionsPanel.pickBack,
    })
    backDropdown:PlaceUnder(label)
    -- The preview card: the back's picture, a WoW picture, or a creature on its cream card.
    local preview = CreateFrame("Frame", nil, page)
    preview:SetSize(PREVIEW_W, PREVIEW_H)
    preview:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 172, -6)
    previewFill = preview:CreateTexture(nil, "ARTWORK", nil, -1)
    previewFill:SetTexture(ns.CardView.MEDIA .. "card_window_fill.tga")
    previewFill:SetTexCoord(0, 1, 0, 362 / 512)
    previewFill:SetAllPoints()
    previewPic = preview:CreateTexture(nil, "ARTWORK")
    previewPic:SetTexCoord(0, 1, 0, 362 / 512)
    previewPic:SetAllPoints()
    previewEmblem = preview:CreateTexture(nil, "ARTWORK", nil, 1)
    previewEmblem:SetSize(PREVIEW_W * 0.72, PREVIEW_W * 0.72)
    previewEmblem:SetPoint("CENTER")
    previewCreature = ns.CreatureBack.makeFrame(preview)
end

---------------------------------------------------------------------------
-- Look tab: Card Font (feature 17), with a sample in the chosen font
---------------------------------------------------------------------------
local fontDropdown, fontSample, pendingFont

-- Picks card font `key` in Options (saved on OK).
function OptionsPanel.pickFont(key)
    pendingFont = ns.CardFont.valid(key)
    fontSample:SetFont(ns.CardFont.file(pendingFont), 20, "")
    fontSample:SetText("A 7 10 K")
    fontDropdown:Refresh()
end

local function createFontChooser(page)
    local label = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    label:SetPoint("TOPLEFT", page, "TOP", 40, -176)
    label:SetText(L.cardFontLabel)
    fontDropdown = ns.Dropdown.new({
        parent = page, name = "HoneycombCardFontDropdown", width = 160,
        items = function()
            local out = {}
            for _, f in ipairs(ns.CardFont.LIST) do out[#out + 1] = { key = f.key, text = L[f.label] } end
            return out
        end,
        selected = function() return pendingFont end,
        pick = OptionsPanel.pickFont,
    })
    fontDropdown:PlaceUnder(label)
    fontSample = page:CreateFontString(nil, "OVERLAY")
    -- Under the dropdown, lined up with its text, so it's easy to see (Leah, 2026-11-27).
    fontSample:SetPoint("TOPLEFT", fontDropdown, "BOTTOMLEFT", fontDropdown.kind == "classic" and 20 or 4, -10)
    fontSample:SetTextColor(1, 0.97, 0.9)
end

local function createLookPage()
    lookPage = CreateFrame("Frame", nil, panel)
    lookPage:SetAllPoints()
    createSwatches(lookPage)
    createPictureChooser(lookPage)
    vignetteBox = checkBox(lookPage, "feltVignette", "feltVignetteToggle", 24, -184)
    checkBox(lookPage, "hideBee", "hideBee", 24, -216)
    createBackChooser(lookPage)
    createFontChooser(lookPage)
end

---------------------------------------------------------------------------
-- Settings tab
---------------------------------------------------------------------------
local function refreshAutoGroups()
    for _, g in ipairs(autoGroups) do
        local on = g.main:GetChecked()
        for _, cb in ipairs(g.subs) do setUsable(cb, on) end
    end
end

local function createSettingsPage()
    settingsPage = CreateFrame("Frame", nil, panel)
    settingsPage:SetAllPoints()
    local page = settingsPage
    for k, item in ipairs(SETTINGS_ITEMS) do
        checkBox(page, item.key, item.label, 24, -52 - (k - 1) * 30, false, item.tip)
    end
    checkBox(page, "minimapButton", "showMinimapButton", 24, -52 - #SETTINGS_ITEMS * 30)

    local stats = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
    stats:SetSize(120, 24)
    stats:SetPoint("TOPLEFT", 24, -248)
    stats:SetText(L.viewStats)
    stats:SetScript("OnClick", function()
        if OptionsPanel.onViewStats then OptionsPanel.onViewStats() end
    end)
    -- Reset Size (feature 11): normal size, back in the middle, right away (doesn't wait
    -- for OK; Leah's choice).
    local resetSize = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
    resetSize:SetSize(140, 24)
    resetSize:SetPoint("LEFT", stats, "RIGHT", 8, 0)
    resetSize:SetText(L.resetSize)
    resetSize:SetScript("OnClick", function() ns.Zoom.reset() end)
    OptionsPanel.statsButton, OptionsPanel.resetSizeButton = stats, resetSize

    -- Auto-Open and Auto-Close, in the right column; a main switch greys its choices.
    local y = -52
    for _, group in ipairs(AUTO_GROUPS) do
        local g = { subs = {} }
        g.main = checkBox(page, group.key, group.label, { anchor = "TOP", x = 40 }, y)
        g.main:HookScript("OnClick", refreshAutoGroups)
        y = y - 26
        for _, item in ipairs(group.items) do
            g.subs[#g.subs + 1] = checkBox(page, item.key, item.label, { anchor = "TOP", x = 64 }, y, true)
            y = y - 24
        end
        y = y - 10
        autoGroups[#autoGroups + 1] = g
    end
end

---------------------------------------------------------------------------
-- Tabs, OK and Cancel
---------------------------------------------------------------------------
local currentTab = "look"

local function showTab(key)
    currentTab = key
    lookPage:SetShown(key == "look")
    settingsPage:SetShown(key == "settings")
    for _, t in ipairs(tabs) do
        local on = t.key == key
        t.underline:SetShown(on)
        if on then t.label:SetTextColor(1, 0.82, 0) else t.label:SetTextColor(0.8, 0.8, 0.8) end
    end
end
OptionsPanel.showTab = showTab

local function createTabs()
    tabs = {}
    local prev
    for _, t in ipairs({ { key = "look", label = "optionsTabLook" }, { key = "settings", label = "optionsTabSettings" } }) do
        local b = CreateFrame("Button", nil, panel)
        b:SetSize(110, 24)
        if prev then b:SetPoint("LEFT", prev, "RIGHT", 8, 0) else b:SetPoint("TOP", panel, "TOP", -59, -10) end
        local bg = b:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(1, 1, 1, 0.06)
        b.label = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        b.label:SetPoint("CENTER")
        b.label:SetText(L[t.label])
        b.underline = b:CreateTexture(nil, "ARTWORK")
        b.underline:SetPoint("BOTTOMLEFT")
        b.underline:SetPoint("BOTTOMRIGHT")
        b.underline:SetHeight(2)
        b.underline:SetColorTexture(1, 0.82, 0)
        b.key = t.key
        b:SetScript("OnClick", function() showTab(t.key) end)
        tabs[#tabs + 1] = b
        prev = b
    end
end

local function save()
    local s = Profile.settings()
    for _, cb in ipairs(boxes) do s[cb.key] = cb:GetChecked() and true or false end
    s.felt = pendingFelt
    s.customFelt = { pendingCustom[1], pendingCustom[2], pendingCustom[3] }
    s.feltPicture = pendingPicture
    s.cardBack = pendingBack
    s.cardFont = pendingFont
    panel:Hide()
    if OptionsPanel.onApply then OptionsPanel.onApply() end
    -- The current game's own options (Solitaire's draw mode and Vegas scoring).
    local g = OptionsPanel.currentGame()
    if g and g.optionsFrame then g.options.commit(g.optionsFrame) end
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
    createTabs()
    createLookPage()
    createSettingsPage()

    local ok = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    ok:SetSize(100, 24)
    ok:SetPoint("BOTTOMRIGHT", -16, 12)
    ok:SetText(L.ok)
    ok:SetScript("OnClick", save)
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
    showTab("look")
    OptionsPanel._test = { boxes = boxes, ok = ok, cancel = cancel, swatches = swatches,
                           stats = OptionsPanel.statsButton, resetSize = OptionsPanel.resetSizeButton,
                           vignetteBox = vignetteBox, tabs = tabs, autoGroups = autoGroups,
                           backDropdown = function() return backDropdown end,
                           backPreview = function() return previewPic, previewCreature, previewEmblem end,
                           pendingBack = function() return pendingBack end,
                           fontDropdown = function() return fontDropdown end,
                           fontSample = function() return fontSample end,
                           pendingFont = function() return pendingFont end,
                           pictureDropdown = function() return pictureDropdown end,
                           picturePreview = function() return pictureSet, pictureColor end,
                           pendingPicture = function() return pendingPicture end,
                           currentTab = function() return currentTab end,
                           lookPage = function() return lookPage end,
                           settingsPage = function() return settingsPage end,
                           feltName = function() return feltName:GetText() end }
end

-- The game on screen (Games.lua), whose own options section shows on the Settings tab.
function OptionsPanel.currentGame()
    local G = ns.Games
    return G and G.byKey[G.currentKey() or ""] or nil
end

function OptionsPanel.open()
    local G = ns.Games
    for _, g in ipairs(G and G.list or {}) do if g.optionsFrame then g.optionsFrame:Hide() end end
    local g = OptionsPanel.currentGame()
    if g and g.options then
        if not g.optionsFrame then
            g.optionsFrame = g.options.create(settingsPage)
            -- On the Settings tab, under the buttons in the left column.
            g.optionsFrame:ClearAllPoints()
            g.optionsFrame:SetPoint("TOPLEFT", settingsPage, "TOPLEFT", 24, -284)
        end
        g.options.load(g.optionsFrame)
        g.optionsFrame:Show()
    end
    local s = Profile.settings()
    for _, cb in ipairs(boxes) do cb:SetChecked(s[cb.key]) end
    refreshAutoGroups()
    pendingFelt = Felt.get(s.felt).key
    pendingCustom = Felt.customColor(s.customFelt)
    pendingPicture = Felt.picture(s.feltPicture).key
    refreshSwatches()
    OptionsPanel.pickBack(s.cardBack)
    OptionsPanel.pickFont(s.cardFont)
    showTab(currentTab)
    panel:Show()
end

function OptionsPanel.isOpen() return panel and panel:IsShown() end

-- Closes Options without saving, like Cancel (a tab switch: review 3, #14).
function OptionsPanel.close() if panel then panel:Hide() end end
