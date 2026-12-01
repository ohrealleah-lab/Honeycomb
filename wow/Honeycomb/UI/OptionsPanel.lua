-- Options (the app's HoneycombOptionsView). Since 2026-11-28 (Leah) it's two tabs of its
-- own after the games' tabs, and a small box for each game's own variants:
--   Themes tab:   one big preview across the top (the hero, feature 21), then Background
--                 (swatches, colour picker) and its Picture, Felt Vignette, Hide the Bee,
--                 Card Back, Card Font and Card Colors (feature 21).
--   Settings tab: Sound Effects, No Stress Mode, Honey Mode, Hide Hint Button, Manually
--                 Dismiss Banners, Show Minimap Button, Reset Size, and Auto-Open /
--                 Auto-Close. (View Stats is on each game's toolbar.)
-- Changes on the two tabs take effect straight away; there's no OK or Cancel (Leah's choice).
-- No Stress Mode takes effect from the next match (the app locks it for the match in
-- progress).
--   Game options box: a game's Options button (only games with variants: Solitaire's Draw
--                 Mode and Vegas, Video Poker's game) opens just that game's options, saved
--                 on OK, thrown away on Cancel.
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
        -- Forever's Unroll Bag; Retail has no sleeping bag, so it's hidden there (Leah, 2026-11-29).
        { key = "autoOpenSleepingBag", label = "autoOpenSleepingBag", forever = true },
        { key = "autoOpenDead", label = "autoOpenDead" } } },        -- feature 19
    { key = "autoClose", label = "autoClose", items = {
        { key = "autoCloseFlight", label = "autoCloseFlight" },
        { key = "autoCloseAlive", label = "autoCloseAlive" },        -- feature 19
        { key = "autoCloseCombat", label = "autoCloseCombat" } } },
}

local panel, box, themesPage, settingsPage   -- panel: the game options box over the stage
local boxes = {}            -- every check box, saved by its key as soon as it's clicked
local autoGroups = {}       -- { main = box, subs = { box, ... } }
OptionsPanel.onApply = nil     -- the main window applies the settings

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
    cb:HookScript("OnClick", function(self)
        Profile.settings()[key] = self:GetChecked() and true or false
        if OptionsPanel.onApply then OptionsPanel.onApply() end
    end)
    boxes[#boxes + 1] = cb
    return cb
end

local function setUsable(cb, usable)
    cb:SetEnabled(usable)
    if usable then cb.text:SetTextColor(1, 1, 1) else cb.text:SetTextColor(0.5, 0.5, 0.5) end
end

-- A tab's page on the window's stage: a dark backing and its title.
local function makePage(stage, titleKey)
    local page = CreateFrame("Frame", nil, stage)
    page:SetAllPoints()
    page:EnableMouse(true)
    local bg = page:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.05, 0.05, 0.05, 0.95)
    local title = page:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -12)
    title:SetText(L[titleKey])
    page:Hide()
    return page
end

---------------------------------------------------------------------------
-- Themes tab. Since feature 21 (Leah, 2026-12-01) one big preview, the hero, runs across
-- the top: the table as chosen (colour or picture, vignette, the bee) with a black Ace and a
-- red 7 in the Card Font and card colours, a face-down card in the Card Back with the hint
-- ring, and a Honeycomb card. It replaced the picture preview, the back's preview card and
-- the font sample. Under it, two columns: Background, Picture, Felt Vignette and Hide the
-- Bee on the left; Card Back, Card Font and Card Colors on the right.
---------------------------------------------------------------------------
local swatches, feltName
local vignetteBox, hideBeeBox
local pendingFelt, pendingCustom, pendingPicture, pendingBack, pendingFont
local pictureDropdown, backDropdown, fontDropdown
local SWATCH = 22
local HERO_W, HERO_H = 568, 112                 -- the table across the top (stage 600 wide)
local HERO_CARD_W, HERO_CARD_H = 64, 90
local TOP = -160                                -- the first row of controls, under the hero
local hero = {}                                 -- the hero's textures and cards
local colorRows = {}                            -- Card Colors: one swatch per colour

-- Redraws the hero from the Themes tab's choices.
local function refreshHero()
    local s = Profile.settings()
    local c = Felt.color(pendingFelt, pendingCustom)
    local shown = Felt.drawPicture(hero.set, pendingPicture, HERO_W, HERO_H)
    local clear = Felt.isClear(pendingPicture)
    for _, t in ipairs(hero.checker) do t:SetShown(clear) end
    hero.color:SetShown(not shown and not clear)
    hero.color:SetColorTexture(c[1], c[2], c[3])
    hero.vignette:SetShown(s.feltVignette and not clear)
    hero.bee:SetShown(not s.hideBee)
    -- The cards: the Card Font and Card Back are already applied (saved straight away).
    hero.ace:SetCard({ id = 1, suit = "S", rank = 1, up = true })
    hero.seven:SetCard({ id = 20, suit = "H", rank = 7, up = true })
    hero.back:SetCard({ id = 40, suit = "C", rank = 13, up = false })
    hero.back.hintRing:Show()
    hero.honeycomb:SetCard({ stats = { 7, 10, 4, 6 }, stars = 3, suit = "D" }, ns.Board.PLAYER, false)
end

-- Saves the Themes tab's choices and shows them straight away.
local function saveLook()
    local s = Profile.settings()
    s.felt = pendingFelt
    s.customFelt = { pendingCustom[1], pendingCustom[2], pendingCustom[3] }
    s.feltPicture = pendingPicture
    s.cardBack = pendingBack
    s.cardFont = pendingFont
    if OptionsPanel.onApply then OptionsPanel.onApply() end
    refreshHero()
end

local function createHero(page)
    local f = CreateFrame("Frame", nil, page)
    f:SetSize(HERO_W, HERO_H)
    f:SetPoint("TOP", page, "TOP", 0, -36)
    hero.frame = f
    local edge = f:CreateTexture(nil, "BACKGROUND", nil, -8)
    edge:SetPoint("TOPLEFT", -1, 1)
    edge:SetPoint("BOTTOMRIGHT", 1, -1)
    edge:SetColorTexture(0.6, 0.6, 0.6)
    hero.color = f:CreateTexture(nil, "BACKGROUND", nil, -7)
    hero.color:SetAllPoints()
    -- A grey checkerboard, the usual sign for "see-through" (Transparent).
    hero.checker = {}
    local cols, rows = 24, 5
    for q = 0, cols * rows - 1 do
        local t = f:CreateTexture(nil, "BACKGROUND", nil, -6)
        local x, y = q % cols, math.floor(q / cols)
        t:SetSize(HERO_W / cols, HERO_H / rows)
        t:SetPoint("TOPLEFT", x * HERO_W / cols, -y * HERO_H / rows)
        local v = ((x + y) % 2 == 0) and 0.85 or 0.55
        t:SetColorTexture(v, v, v)
        t:Hide()
        hero.checker[#hero.checker + 1] = t
    end
    hero.set = Felt.pictureTextures(f, "BACKGROUND", -5)
    -- The faint bee (the table's watermark) and the vignette, like the real table.
    hero.bee = f:CreateTexture(nil, "BACKGROUND", nil, -4)
    hero.bee:SetTexture(ns.CardView.MEDIA .. "board_bee.tga")
    hero.bee:SetAlpha(0.15)
    hero.bee:SetSize(HERO_H, HERO_H)
    hero.bee:SetPoint("CENTER")
    hero.vignette = f:CreateTexture(nil, "BACKGROUND", nil, -3)
    hero.vignette:SetAllPoints()
    hero.vignette:SetTexture(ns.CardView.MEDIA .. "felt_vignette.tga")
    -- Two pairs of cards with the bee between them, so Hide the Bee shows too.
    local X = { -206, -122, 122, 206 }
    local function place(card, k)
        card:SetPoint("CENTER", f, "CENTER", X[k], 0)
        card:EnableMouse(false)
    end
    hero.ace = ns.PlayingCard.create(f, HERO_CARD_W, HERO_CARD_H)
    hero.seven = ns.PlayingCard.create(f, HERO_CARD_W, HERO_CARD_H)
    hero.back = ns.PlayingCard.create(f, HERO_CARD_W, HERO_CARD_H)
    ns.CreatureBack.ensure(hero.back)   -- its creature holder exists from the start
    hero.honeycomb = ns.CardView.create(f, HERO_CARD_W, HERO_CARD_H)
    for k, card in ipairs({ hero.ace, hero.seven, hero.back, hero.honeycomb }) do place(card, k) end
end

-- Closes the colour picker, if it's still ours: another addon may have opened it since
-- (Retail keeps swatchFunc, older pickers func; review 2, #8).
local function closeOurPicker()
    local p, ours = ColorPickerFrame, OptionsPanel.pickerChanged
    if p and ours and p:IsShown() and (rawget(p, "swatchFunc") == ours or rawget(p, "func") == ours) then
        p:Hide()
    end
    OptionsPanel.pickerChanged = nil
end

-- WoW's own colour picker, starting at `start` {r, g, b}. `changed(rgb)` runs as the colour
-- changes, and with `start` again on Cancel. Retail has SetupColorPickerAndShow; older
-- clients set the picker's fields and show it.
local function openColorPicker(start, changedTo)
    local picker = ColorPickerFrame
    if not picker then return end
    start = { start[1], start[2], start[3] }
    local function changed()
        if not themesPage:IsShown() then return end
        local r, g, b = picker:GetColorRGB()
        changedTo({ r, g, b })
    end
    local function cancelled()
        if not themesPage:IsShown() then return end
        changedTo(start)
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
    pictureDropdown:Refresh()
end

-- The Custom swatch's colour picker: picking a colour picks Custom (review 2, #6).
local function pickCustomFelt()
    openColorPicker(pendingCustom, function(c)
        pendingCustom = Felt.customColor(c)
        pendingFelt = "custom"
        refreshSwatches()
        saveLook()
    end)
end

-- A colour square with a dark edge and, when `ring`, a gold ring for "chosen".
local function colorSquare(parent, size, ring)
    local sw = CreateFrame("Button", nil, parent)
    sw:SetSize(size, size)
    if ring then
        sw.selected = sw:CreateTexture(nil, "BACKGROUND")
        sw.selected:SetPoint("TOPLEFT", -2, 2)
        sw.selected:SetPoint("BOTTOMRIGHT", 2, -2)
        sw.selected:SetColorTexture(1, 0.82, 0)
    end
    local edge = sw:CreateTexture(nil, "BORDER")
    edge:SetAllPoints()
    edge:SetColorTexture(0, 0, 0)
    sw.fill = sw:CreateTexture(nil, "ARTWORK")
    sw.fill:SetPoint("TOPLEFT", 1, -1)
    sw.fill:SetPoint("BOTTOMRIGHT", -1, 1)
    return sw
end

local function createSwatches(page)
    local label = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    label:SetPoint("TOPLEFT", 30, TOP)
    label:SetText(L.backgroundLabel)
    swatches = {}
    local prev
    for k, f in ipairs(Felt.LIST) do
        local sw = colorSquare(page, SWATCH, true)
        if prev then sw:SetPoint("LEFT", prev, "RIGHT", 5, 0)
        else sw:SetPoint("LEFT", label, "RIGHT", 12, 0) end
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
            saveLook()
            if f.key == "custom" then pickCustomFelt() end
        end)
        swatches[k] = sw
        prev = sw
    end
    -- The chosen colour's name on its own line under the swatches (Leah, 2026-11-26).
    feltName = page:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    feltName:SetPoint("TOPLEFT", swatches[1], "BOTTOMLEFT", 0, -6)
end

-- Picks background picture `key` on the Themes tab (saved straight away).
function OptionsPanel.pickPicture(key)
    pendingPicture = Felt.picture(key).key
    refreshSwatches()
    saveLook()
end

local function createPictureChooser(page)
    local label = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    label:SetPoint("TOPLEFT", 30, TOP - 52)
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
end

---------------------------------------------------------------------------
-- Card Back (one dropdown with every back: our pictures, WoW's own pictures from feature 16,
-- then the creatures of feature 14; Leah, 2026-11-27), shown on the hero's face-down card
---------------------------------------------------------------------------
-- Picks back `key` on the Themes tab (saved straight away).
function OptionsPanel.pickBack(key)
    pendingBack = ns.CardView.validBack(key)
    backDropdown:Refresh()
    saveLook()
end

local function createBackChooser(page)
    local label = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    label:SetPoint("TOPLEFT", page, "TOP", 40, TOP)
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
end

---------------------------------------------------------------------------
-- Card Font (feature 17), shown on the hero's cards
---------------------------------------------------------------------------
-- Picks card font `key` on the Themes tab (saved straight away).
function OptionsPanel.pickFont(key)
    pendingFont = ns.CardFont.valid(key)
    fontDropdown:Refresh()
    saveLook()
end

local function createFontChooser(page)
    local label = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    label:SetPoint("TOPLEFT", page, "TOP", 40, TOP - 64)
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
end

---------------------------------------------------------------------------
-- Card Colors (feature 21): the Mac's colours, each a swatch that opens WoW's colour picker,
-- and Reset (asks first, like the Mac)
---------------------------------------------------------------------------
local function refreshColorRows()
    for _, row in ipairs(colorRows) do
        local c = ns.CardColors.get(row.key)
        row.fill:SetColorTexture(c[1], c[2], c[3])
    end
end

-- Sets card colour `key` to {r, g, b} on the Themes tab (saved and shown straight away).
function OptionsPanel.pickCardColor(key, c)
    ns.CardColors.set(key, c)
    refreshColorRows()
    refreshHero()
end

local function resetCardColors()
    closeOurPicker()   -- or its Cancel or Okay could bring a colour back (code review 7, #1)
    ns.CardColors.reset()
    refreshColorRows()
    refreshHero()
end

local function createCardColors(page)
    local label = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    label:SetPoint("TOPLEFT", page, "TOP", 40, TOP - 130)
    label:SetText(L.cardColorsLabel)
    local reset = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
    reset:SetSize(90, 20)
    reset:SetPoint("LEFT", label, "RIGHT", 12, 0)
    reset:SetText(L.reset)
    ns.Games.fitButton(reset)
    reset:SetScript("OnClick", function() ns.Confirm.show("HONEYCOMB_RESET_CARD_COLORS") end)
    OptionsPanel.resetColorsButton = reset
    ns.Confirm.register("HONEYCOMB_RESET_CARD_COLORS", {
        parent = page, title = L.resetCardColors, body = L.resetCardColorsConfirmBody,
        accept = L.reset, cancel = L.cancel, onAccept = resetCardColors,
    })
    for k, item in ipairs(ns.CardColors.LIST) do
        local sw = colorSquare(page, 18)
        sw:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 4, -8 - (k - 1) * 20)
        local text = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        text:SetPoint("LEFT", sw, "RIGHT", 8, 0)
        text:SetText(L[item.label])
        sw.key, sw.text = item.key, text
        sw:SetScript("OnClick", function()
            openColorPicker(ns.CardColors.get(item.key), function(c) OptionsPanel.pickCardColor(item.key, c) end)
        end)
        colorRows[k] = sw
    end
end

local function createThemesPage(stage)
    themesPage = makePage(stage, "optionsTabThemes")
    createHero(themesPage)
    createSwatches(themesPage)
    createPictureChooser(themesPage)
    vignetteBox = checkBox(themesPage, "feltVignette", "feltVignetteToggle", 24, TOP - 120)
    hideBeeBox = checkBox(themesPage, "hideBee", "hideBee", 24, TOP - 150)
    -- The hero follows these two at once (they save themselves, like the Settings tab's).
    vignetteBox:HookScript("OnClick", refreshHero)
    hideBeeBox:HookScript("OnClick", refreshHero)
    createBackChooser(themesPage)
    createFontChooser(themesPage)
    createCardColors(themesPage)
    -- Leaving the tab closes our colour picker.
    themesPage:SetScript("OnHide", closeOurPicker)
end

-- Fills the Themes tab from the saved settings (each time it's shown).
local function loadThemes()
    local s = Profile.settings()
    for _, cb in ipairs(boxes) do cb:SetChecked(s[cb.key]) end
    pendingFelt = Felt.get(s.felt).key
    pendingCustom = Felt.customColor(s.customFelt)
    pendingPicture = Felt.picture(s.feltPicture).key
    pendingBack = ns.CardView.validBack(s.cardBack)
    pendingFont = ns.CardFont.valid(s.cardFont)
    refreshSwatches()
    backDropdown:Refresh()
    fontDropdown:Refresh()
    refreshColorRows()
    refreshHero()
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

local function createSettingsPage(stage)
    settingsPage = makePage(stage, "optionsTabSettings")
    local page = settingsPage
    for k, item in ipairs(SETTINGS_ITEMS) do
        checkBox(page, item.key, item.label, 24, -52 - (k - 1) * 30, false, item.tip)
    end
    checkBox(page, "minimapButton", "showMinimapButton", 24, -52 - #SETTINGS_ITEMS * 30)

    -- Reset Size (feature 11): normal size, back in the middle, right away. (View Stats moved
    -- to each game's toolbar; Leah, 2026-11-28.)
    local resetSize = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
    resetSize:SetSize(140, 24)
    resetSize:SetPoint("TOPLEFT", 24, -248)
    resetSize:SetText(L.resetSize)
    ns.Games.fitButton(resetSize)
    resetSize:SetScript("OnClick", function() ns.Zoom.reset() end)
    OptionsPanel.resetSizeButton = resetSize

    -- Auto-Open and Auto-Close, in the right column; a main switch greys its choices.
    local y = -52
    for _, group in ipairs(AUTO_GROUPS) do
        local g = { subs = {} }
        g.main = checkBox(page, group.key, group.label, { anchor = "TOP", x = 40 }, y)
        g.main:HookScript("OnClick", refreshAutoGroups)
        y = y - 26
        for _, item in ipairs(group.items) do
            if not (item.forever and ns.CardView.RETAIL) then
                g.subs[#g.subs + 1] = checkBox(page, item.key, item.label, { anchor = "TOP", x = 64 }, y, true)
                y = y - 24
            end
        end
        y = y - 10
        autoGroups[#autoGroups + 1] = g
    end
end

-- Fills the Settings tab from the saved settings (each time it's shown).
local function loadSettings()
    local s = Profile.settings()
    for _, cb in ipairs(boxes) do cb:SetChecked(s[cb.key]) end
    refreshAutoGroups()
end

---------------------------------------------------------------------------
-- The game options box: a game's own options (its `options` = { create, load, commit })
---------------------------------------------------------------------------
local function saveGameOptions()
    local g = OptionsPanel.currentGame()
    panel:Hide()
    if g and g.optionsFrame then g.options.commit(g.optionsFrame) end
end

local function createGameBox(stage)
    panel = CreateFrame("Frame", nil, stage)
    panel:SetAllPoints()
    -- Above the win boxes, banners and confetti (UI/Celebrate.lua), under Statistics and Help.
    panel:SetFrameLevel(stage:GetFrameLevel() + 190)
    panel:EnableMouse(true)   -- keep clicks off the game underneath
    local dim = panel:CreateTexture(nil, "BACKGROUND")
    dim:SetAllPoints()
    dim:SetColorTexture(0, 0, 0, 0.45)
    panel:Hide()
    box = CreateFrame("Frame", nil, panel)
    box:SetSize(340, 200)
    box:SetPoint("CENTER", panel, "CENTER", 0, 10)
    ns.Banner.roundedBox(box, 0.9)   -- round corners, like the banners
    local title = box:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOP", 0, -14)
    title:SetText(L.options)
    local ok = CreateFrame("Button", nil, box, "UIPanelButtonTemplate")
    ok:SetSize(100, 24)
    ok:SetPoint("BOTTOMRIGHT", -16, 14)
    ok:SetText(L.ok)
    ns.Games.fitButton(ok)
    ok:SetScript("OnClick", saveGameOptions)
    local cancel = CreateFrame("Button", nil, box, "UIPanelButtonTemplate")
    cancel:SetSize(100, 24)
    cancel:SetPoint("RIGHT", ok, "LEFT", -8, 0)
    cancel:SetText(L.cancel)
    ns.Games.fitButton(cancel)
    cancel:SetScript("OnClick", function() panel:Hide() end)
    return ok, cancel
end

-- Builds the Themes and Settings tabs (after the games' tabs; Leah, 2026-11-28) and the game
-- options box, all on the window's stage. Called before the games' tabs are made.
function OptionsPanel.create(stage)
    createThemesPage(stage)
    createSettingsPage(stage)
    local ok, cancel = createGameBox(stage)
    ns.Games.register({ key = "themes", label = L.optionsTabThemes, order = 90, panel = themesPage,
                        page = true, onSelect = loadThemes })
    ns.Games.register({ key = "settings", label = L.optionsTabSettings, order = 91, panel = settingsPage,
                        page = true, onSelect = loadSettings })
    OptionsPanel._test = { boxes = boxes, ok = ok, cancel = cancel, swatches = swatches,
                           resetSize = OptionsPanel.resetSizeButton,
                           vignetteBox = vignetteBox, autoGroups = autoGroups,
                           backDropdown = function() return backDropdown end,
                           -- The hero's face-down card: its back, creature holder and emblem.
                           backPreview = function()
                               return hero.back.back, ns.CreatureBack._test.model(hero.back), hero.back.emblem
                           end,
                           pendingBack = function() return pendingBack end,
                           fontDropdown = function() return fontDropdown end,
                           fontSample = function() return hero.ace.rankTL end,   -- the hero's Ace, in the Card Font
                           pendingFont = function() return pendingFont end,
                           pictureDropdown = function() return pictureDropdown end,
                           picturePreview = function() return hero.set, hero.color end,
                           hero = function() return hero end,
                           colorRows = colorRows,
                           resetColors = function() return OptionsPanel.resetColorsButton end,
                           pendingPicture = function() return pendingPicture end,
                           themesPage = function() return themesPage end,
                           settingsPage = function() return settingsPage end,
                           gameBox = function() return box end,
                           feltName = function() return feltName:GetText() end }
    loadThemes()
    loadSettings()
end

-- The game on screen (Games.lua), whose own options the game options box shows.
function OptionsPanel.currentGame()
    local G = ns.Games
    return G and G.byKey[G.currentKey() or ""] or nil
end

-- Whether game g has options of its own (and so an Options button).
function OptionsPanel.hasOptions(g) return g ~= nil and g.options ~= nil end

-- The game's Options button: its own options in a small box, saved on OK.
function OptionsPanel.open()
    local G = ns.Games
    for _, g in ipairs(G and G.list or {}) do if g.optionsFrame then g.optionsFrame:Hide() end end
    local g = OptionsPanel.currentGame()
    if not OptionsPanel.hasOptions(g) then return end
    if not g.optionsFrame then
        g.optionsFrame = g.options.create(box)
        g.optionsFrame:ClearAllPoints()
        g.optionsFrame:SetPoint("TOPLEFT", box, "TOPLEFT", 24, -48)
    end
    local f = g.optionsFrame
    box:SetSize(math.max(340, (f:GetWidth() or 260) + 48), (f:GetHeight() or 110) + 100)
    g.options.load(f)
    f:Show()
    panel:Show()
end

-- Shows the Themes or Settings tab ("themes" / "settings").
function OptionsPanel.showTab(key) ns.Games.select(key) end

function OptionsPanel.isOpen() return panel and panel:IsShown() end

-- Closes the game options box without saving, like Cancel (a tab switch: review 3, #14).
function OptionsPanel.close() if panel then panel:Hide() end end
