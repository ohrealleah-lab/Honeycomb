-- One addon, more games (feature 7): Honeycomb, Solitaire and Beecell share the window,
-- its felt, vignette and card back. Each game is a panel on the window's stage; tabs
-- along the window's bottom edge switch between them (Leah's choice, like WoW's Character
-- window). The game you leave waits, paused (its panel's OnHide pauses it), and
-- /honeycomb opens the game played last.
local _, ns = ...
local L = ns.L

local Games = { list = {}, byKey = {}, current = nil, lastPlayed = nil }
ns.Games = Games

-- A game: { key, label, order, create = function(stage) return panel end } (its panel is
-- made when the window is built) or { key, label, order, panel } for one already made,
-- plus optional save() -> table and load(table) for unfinished games. `page = true` marks a
-- tab that isn't a game (Themes and Settings, after the games; Leah, 2026-11-28): it's never
-- remembered as the game played last.
function Games.register(g)
    if Games.byKey[g.key] then return end
    Games.list[#Games.list + 1] = g
    Games.byKey[g.key] = g
end

-- Builds every game's panel on the window's stage, hidden until chosen.
-- Then each game picks up its unfinished game from the last logout or /reload, if any.
function Games.buildPanels(stage)
    table.sort(Games.list, function(a, b) return (a.order or 99) < (b.order or 99) end)
    for _, g in ipairs(Games.list) do
        if not g.panel and g.create then g.panel = g.create(stage) end
        if g.panel then g.panel:Hide() end
        g.built = true
        Games.loadSaved(g)
    end
end

-- Game g picks up its unfinished game, if one was saved. A save that fails to load is
-- reported once and thrown away, so it can't stop the window being built every session
-- (review 3, #8).
function Games.loadSaved(g)
    local resume = HoneycombDB and HoneycombDB.resume
    local t = resume and resume[g.key]
    if not (g.load and t) then return end
    local ok, err = pcall(g.load, t)
    if not ok then
        resume[g.key] = nil
        local report = geterrorhandler and geterrorhandler() or print
        report("Honeycomb: couldn't bring back the unfinished " .. tostring(g.key) .. " game: " .. tostring(err))
    end
end

-- Logout or /reload: every built game saves its unfinished game (or clears it). A game
-- whose panel was never built this session keeps what it had.
function Games.saveAll()
    if not HoneycombDB then return end
    HoneycombDB.resume = HoneycombDB.resume or {}
    for _, g in ipairs(Games.list) do
        if g.built and g.save then
            local ok, t = pcall(g.save)
            HoneycombDB.resume[g.key] = ok and t or nil
        end
    end
end

local tabs = {}

local function tabSelected(i)
    local frame = _G.HoneycombFrame
    if PanelTemplates_SetTab and frame and frame.numTabs then
        PanelTemplates_SetTab(frame, i)
    end
    for k, t in ipairs(tabs) do
        if t.plain then t:SetEnabled(k ~= i) end
    end
end

-- A WoW-style tab: Retail's PanelTabButtonTemplate, Forever's (classic)
-- CharacterFrameTabButtonTemplate, or a plain button if neither exists.
-- A template is only tried if WoW says it exists (when it can say), since a client that
-- just warns about an unknown template would make a blank, invisible tab (review 3, #10).
local function templateExists(t)
    local X = C_XMLUtil
    if not (X and X.GetTemplateInfo) then return true end   -- can't ask: try it
    local ok, info = pcall(X.GetTemplateInfo, t)
    return ok and info ~= nil
end

local function makeTab(frame, i)
    local name = "HoneycombFrameTab" .. i
    for _, template in ipairs({ "PanelTabButtonTemplate", "CharacterFrameTabButtonTemplate" }) do
        if templateExists(template) then
            local ok, tab = pcall(CreateFrame, "Button", name, frame, template)
            if ok and tab then return tab end
        end
    end
    local tab = CreateFrame("Button", name, frame, "UIPanelButtonTemplate")
    tab:SetSize(110, 24)
    tab.plain = true
    Games.fitButton(tab, 110)
    return tab
end

-- The tabs, under the window's bottom-left corner (only once there are two games or more).
function Games.createTabs(frame)
    frame.Tabs = {}
    if #Games.list < 2 then return end
    for i, g in ipairs(Games.list) do
        local tab = makeTab(frame, i)
        tab:SetID(i)
        tab:SetText(g.label)
        if PanelTemplates_TabResize and not tab.plain then pcall(PanelTemplates_TabResize, tab, 0) end
        if i == 1 then
            tab:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 12, tab.plain and -2 or 2)
        else
            tab:SetPoint("LEFT", tabs[i - 1], "RIGHT", tab.plain and 4 or -14, 0)
        end
        tab:SetScript("OnClick", function() Games.select(g.key) end)
        tab.key = g.key
        tabs[i] = tab
        frame.Tabs[i] = tab
    end
    frame.numTabs = #tabs
    if PanelTemplates_SetNumTabs then pcall(PanelTemplates_SetNumTabs, frame, #tabs) end
end

-- Shows game `key` (the others wait, paused) and remembers it for next time.
function Games.select(key)
    local g = Games.byKey[key] or Games.list[1]
    if not g then return end
    -- Moving to another game closes Options and the Statistics boxes on the shared stage,
    -- so one game's boxes never sit over another, and Options' OK can't drop the changes
    -- of a game that's no longer on screen (review 3, #14). Help closes too: it was the
    -- other game's guide.
    if Games.current and Games.current ~= g.key then
        if ns.OptionsPanel and ns.OptionsPanel.close then ns.OptionsPanel.close() end
        if ns.HelpPanel then ns.HelpPanel.close() end
        for _, other in ipairs(Games.list) do if other.hideStats then other.hideStats() end end
    end
    for i, other in ipairs(Games.list) do
        if other ~= g and other.panel then other.panel:Hide() end
        if other == g then tabSelected(i) end
    end
    Games.current = g.key
    if not g.page then
        Games.lastPlayed = g.key
        if HoneycombDB then HoneycombDB.lastGame = g.key end
    end
    if g.panel then g.panel:Show() end
    if g.onSelect then g.onSelect() end
    if Games.onSelected then Games.onSelected(g) end   -- the table bee follows the game
end

function Games.currentKey() return Games.current end

-- Keeps a button at least `min` wide (its designed size; its current one if not given)
-- and widens it when its words need more, as Spanish often does. Follows later SetText.
local BUTTON_PAD = 24
function Games.fitButton(b, min)
    min = min or b:GetWidth() or 0
    local setText = b.SetText
    local function fit()
        local fs = b:GetFontString()
        local w = fs and ((fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth()) or fs:GetStringWidth()) or 0
        b:SetWidth(math.max(min, math.ceil(w) + BUTTON_PAD))
    end
    b.SetText = function(self, text)
        setText(self, text)
        fit()
    end
    fit()
    return b
end

-- Lays a game's toolbar out as one row centred along the bottom of its panel (Leah,
-- 2026-11-28), `y` up from the bottom. Hidden buttons (Hint with Hide Hint Button on) take
-- no room, so call it again when one is shown or hidden.
function Games.centerRow(buttons, y, gap)
    if not buttons then return end   -- not built yet
    gap = gap or 6
    local shown, total = {}, 0
    for _, b in ipairs(buttons) do
        if b:IsShown() then
            shown[#shown + 1] = b
            total = total + (b:GetWidth() or 0)
        end
    end
    if #shown == 0 then return end
    total = total + gap * (#shown - 1)
    local parent = shown[1]:GetParent()
    for k, b in ipairs(shown) do
        b:ClearAllPoints()
        if k == 1 then
            b:SetPoint("BOTTOMLEFT", parent, "BOTTOM", -total / 2, y or 10)
        else
            b:SetPoint("LEFT", shown[k - 1], "RIGHT", gap, 0)
        end
    end
end

-- The game played last (never the Themes or Settings tab).
function Games.lastPlayedKey() return Games.lastPlayed end

Games.tabs = tabs
