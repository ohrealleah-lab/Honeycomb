-- Help for every game (Leah, 2026-11-27 Honeycomb; 2026-11-29 the rest): opened with the
-- "?" by the window's close button, it shows the guide for the game on screen. Each is the
-- app's Help guide fitted to WoW, without the Mac's keyboard shortcuts, ending in a short
-- "In World of Warcraft" section. Draw Poker and Blackjack use iOS's betting-free text (no
-- No Stress section). Honeycomb's has a WoW-only subtitle (the app's names a game we must
-- not name). Text comes from the app (Spanish too); the section titles' emoji are left
-- out, since WoW's fonts have none.
local _, ns = ...
local L = ns.L

local HelpPanel = {}
ns.HelpPanel = HelpPanel

local panel, scroll, child, slider, title
local current            -- the game whose guide is showing
local blocks = {}       -- the font strings, in order
local PAD = 16

-- A section title without the app's leading emoji (and its space).
local function plainTitle(s) return (s or ""):gsub("^[^%a]+", "") end

-- Every rule, as the app lists them: "• Name: explanation".
local function rulesText()
    local lines = {}
    for _, r in ipairs(ns.Rules.ALL) do
        lines[#lines + 1] = "• " .. (L.ruleNames[r] or r) .. ": " .. (L.ruleExplanations[r] or "")
    end
    return table.concat(lines, "\n")
end

-- "In World of Warcraft": the game's own lines, then the ones every game shares.
local function wowText(key)
    return function() return L[key] .. "\n" .. L.helpWowCommonText end
end

local OBJECTIVE, SETUP, RULES, STRATEGY, NOSTRESS =
    "helpOverviewObjectiveTitle", "helpSetupLayoutTitle", "helpRulesHowToPlayTitle",
    "helpStrategyProTipsTitle", "helpNoStressModeTitle"

-- Per game (the keys of UI/Games.lua): { title, subtitle, sections = { { heading, body } } },
-- all of them L keys; a body may be a function.
local GUIDES = {
    honeycomb = { title = "helpHoneycomb", subtitle = "helpHoneycombSubtitleWow", sections = {
        { OBJECTIVE, "helpHoneycombObjective" },
        { "helpCoreGameplayMechanicsTitle", "helpHoneycombMechanics" },
        { "helpMatchModifiersTitle", rulesText },
        { "helpCardBankStealingTitle", "helpHoneycombCardBankWow" },
        { NOSTRESS, "helpHoneycombNoStressWow" },
        { "helpWowTitle", "helpWowText" },
    } },
    solitaire = { title = "helpKlondike", subtitle = "helpKlondikeSubtitle", sections = {
        { OBJECTIVE, "helpKlondikeObjective" },
        { SETUP, "helpKlondikeLayout" },
        { RULES, "helpKlondikeRulesWow" },
        { STRATEGY, "helpKlondikeStrategy" },
        { NOSTRESS, "helpKlondikeNoStressWow" },
        { "helpWowTitle", wowText("helpSolitaireWowText") },
    } },
    beecell = { title = "helpBeecell", subtitle = "helpBeecellSubtitle", sections = {
        { OBJECTIVE, "helpBeecellObjective" },
        { SETUP, "helpBeecellLayout" },
        { RULES, "helpBeecellRules" },
        { STRATEGY, "helpBeecellStrategy" },
        { NOSTRESS, "helpKlondikeNoStressWow" },   -- as the app, Solitaire's line
        { "helpWowTitle", wowText("helpBeecellWowText") },
    } },
    videopoker = { title = "helpVideopoker", subtitle = "helpVideopokerSubtitleIos", sections = {
        { OBJECTIVE, "helpVideopokerObjectiveIos" },
        { "helpHowToPlayVariantsTitle", "helpVideopokerHowToPlayWow" },
        { STRATEGY, "helpVideopokerStrategyIos" },
        { "helpWowTitle", wowText("helpVideopokerWowText") },
    } },
    blackjack = { title = "helpBlackjack", subtitle = "helpBlackjackSubtitle", sections = {
        { OBJECTIVE, "helpBlackjackObjective" },
        { "helpRulesOptionsTitle", "helpBlackjackRulesWow" },
        { STRATEGY, "helpBlackjackStrategyIos" },
        { "helpWowTitle", wowText("helpBlackjackWowText") },
    } },
}

function HelpPanel.has(key) return GUIDES[key] ~= nil end
function HelpPanel.titleFor(key) return GUIDES[key] and L[GUIDES[key].title] end

-- The guide's { title, text } pairs; Honeycomb's if no game is named.
function HelpPanel.sections(key)
    local out = {}
    for _, s in ipairs(GUIDES[key or "honeycomb"].sections) do
        local body = type(s[2]) == "function" and s[2]() or L[s[2]]
        out[#out + 1] = { plainTitle(L[s[1]]), body }
    end
    return out
end

-- Text piece n: made the first time Help opens, then reused every time after (WoW never
-- frees font strings, so making new ones each time piled them up; code review 4, #5).
local function addText(n, font, text, y, width, r, g, b)
    local fs = blocks[n]
    if not fs then
        fs = child:CreateFontString(nil, "OVERLAY", font)
        fs:SetJustifyH("LEFT")
        if fs.SetWordWrap then fs:SetWordWrap(true) end
        if r then fs:SetTextColor(r, g, b) end
        blocks[n] = fs
    end
    fs:ClearAllPoints()
    fs:SetPoint("TOPLEFT", 0, y)
    fs:SetWidth(width)
    fs:SetText(text)
    fs:Show()
    return y - (fs:GetStringHeight() or 14)
end

-- Lays the text out top to bottom and sizes the scroll range to it.
local function layout()
    local width = (panel:GetWidth() or 600) - 2 * PAD - 24
    local y, n = 0, 1
    y = addText(n, "GameFontHighlight", L[GUIDES[current].subtitle], y, width, 0.85, 0.85, 0.85) - 14
    for _, s in ipairs(HelpPanel.sections(current)) do
        y = addText(n + 1, "GameFontNormalLarge", s[1], y, width) - 6
        y = addText(n + 2, "GameFontHighlight", s[2], y, width) - 16
        n = n + 2
    end
    -- A shorter guide than the last one: the spare pieces are put away.
    for k = n + 1, #blocks do blocks[k]:Hide() end
    child:SetSize(width, -y)
    local range = math.max(0, -y - (scroll:GetHeight() or 300))
    slider:SetMinMaxValues(0, range)
    slider:SetValue(0)
    slider:SetShown(range > 0)
end

-- Builds the panel covering `parent` (the window's stage), over whichever game is there:
-- above its boxes and banners, Options (+190) and the Statistics boxes (+200).
function HelpPanel.create(parent)
    panel = CreateFrame("Frame", nil, parent)
    panel:SetAllPoints()
    panel:SetFrameLevel(parent:GetFrameLevel() + 210)
    panel:EnableMouse(true)   -- keep clicks off the game underneath
    local bg = panel:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.05, 0.05, 0.05, 0.95)
    panel:Hide()

    title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", PAD, -12)

    -- The text scrolls with the mouse wheel or the bar on the right.
    scroll = CreateFrame("ScrollFrame", nil, panel)
    scroll:SetPoint("TOPLEFT", PAD, -40)
    scroll:SetPoint("BOTTOMRIGHT", -PAD - 20, 46)
    child = CreateFrame("Frame", nil, scroll)
    child:SetSize(1, 1)
    scroll:SetScrollChild(child)
    slider = CreateFrame("Slider", nil, panel)
    slider:SetPoint("TOPRIGHT", -PAD, -40)
    slider:SetPoint("BOTTOMRIGHT", -PAD, 46)
    slider:SetWidth(12)
    slider:SetOrientation("VERTICAL")
    slider:SetValueStep(1)
    local track = slider:CreateTexture(nil, "BACKGROUND")
    track:SetAllPoints()
    track:SetColorTexture(1, 1, 1, 0.08)
    slider:SetThumbTexture("Interface\\Buttons\\UI-ScrollBar-Knob")
    slider:SetScript("OnValueChanged", function(_, v) scroll:SetVerticalScroll(v) end)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(_, delta)
        local lo, hi = slider:GetMinMaxValues()
        local v = math.max(lo or 0, math.min(hi or 0, (slider:GetValue() or 0) - delta * 40))
        slider:SetValue(v)
    end)

    local done = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    done:SetSize(100, 24)
    done:SetPoint("BOTTOMRIGHT", -PAD, 12)
    done:SetText(L.done)
    ns.Games.fitButton(done)
    done:SetScript("OnClick", function() panel:Hide() end)
    HelpPanel._test = { panel = panel, done = done, blocks = function() return blocks end,
                        slider = slider, title = title }
end

-- Opens the guide for game `key` (the one on screen if not given).
function HelpPanel.open(key)
    key = key or ns.Games.currentKey()
    if not (panel and HelpPanel.has(key)) then return end
    current = key
    title:SetText(HelpPanel.titleFor(key))
    panel:Show()
    layout()
end

function HelpPanel.toggle()
    if HelpPanel.isOpen() then panel:Hide() else HelpPanel.open() end
end

function HelpPanel.isOpen() return panel and panel:IsShown() end
function HelpPanel.close() if panel then panel:Hide() end end
