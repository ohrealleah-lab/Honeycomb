-- The Rules screen (the app's HoneycombRulesView): choose the opponent, and set each
-- rule to Ban / Auto (–) / Play. Picked rules (up to 4) are locked in; with none
-- picked the roulette decides; banned rules never come up. Hover a rule to read it.
-- OK saves the choices for the next match; Cancel throws them away.
local _, ns = ...
local L, Rules, Profile = ns.L, ns.Rules, ns.Profile
local RulesPanel = {}
ns.RulesPanel = RulesPanel

local DIFFICULTIES = { "easy", "medium", "hard", "ultraHard" }
local ROW_H = 19
local panel, working, rows, diffButtons, countText, warningText
RulesPanel.onClose = nil   -- set by the main window to refresh after OK

local function copyOptions(o)
    local c = { difficulty = o.difficulty, forceNormalMode = o.forceNormalMode, selectedRules = {}, bannedRules = {} }
    for k in pairs(o.selectedRules) do c.selectedRules[k] = true end
    for k in pairs(o.bannedRules) do c.bannedRules[k] = true end
    return c
end

-- A small flat button with a colored background when it's the current choice.
local function segment(parent, label, w, onColor)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, ROW_H - 4)
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints()
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.text:SetPoint("CENTER")
    b.text:SetText(label)
    b.onColor = onColor
    function b:SetOn(on)
        if on then
            self.bg:SetColorTexture(self.onColor[1], self.onColor[2], self.onColor[3], 0.95)
        else
            self.bg:SetColorTexture(0.25, 0.25, 0.25, 0.9)
        end
    end
    b:SetOn(false)
    return b
end

local function refresh()
    for _, b in ipairs(diffButtons) do b:SetOn(working.difficulty == b.difficulty) end
    for _, row in ipairs(rows) do
        local state = Rules.state(row.id, working)
        row.ban:SetOn(state == "banned")
        row.auto:SetOn(state == "auto")
        row.play:SetOn(state == "picked")
        if state == "banned" then row.name:SetTextColor(0.55, 0.55, 0.55) else row.name:SetTextColor(1, 1, 1) end
    end
    countText:SetText(L.rulesSelectedCountFmt:format(Rules.count(working.selectedRules)))
    if Rules.count(working.bannedRules) == #Rules.ROWS - 1 then warningText:Show() else warningText:Hide() end
end

local function setState(state, id)
    if Rules.setState(state, id, working) then warningText:Show() end
    refresh()
end

local function close(save)
    if save then
        local o = Profile.options()
        o.difficulty = working.difficulty
        o.forceNormalMode = working.forceNormalMode
        o.selectedRules = working.selectedRules
        o.bannedRules = working.bannedRules
    end
    panel:Hide()
    if RulesPanel.onClose then RulesPanel.onClose() end
end

-- Builds the panel covering `parent` (the window's content area).
function RulesPanel.create(parent)
    panel = CreateFrame("Frame", nil, parent)
    panel:SetAllPoints()
    panel:SetFrameLevel(parent:GetFrameLevel() + 50)
    panel:EnableMouse(true)   -- keep clicks off the board underneath
    local bg = panel:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.05, 0.05, 0.05, 0.95)
    panel:Hide()

    local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -12)
    title:SetText(L.toolbarRules)

    -- Opponent
    local oppLabel = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    oppLabel:SetPoint("TOPLEFT", 16, -40)
    oppLabel:SetText(L.opponentPickerLabel)
    diffButtons = {}
    for k, d in ipairs(DIFFICULTIES) do
        local b = segment(panel, L.difficultyNames[d], 90, { 0.2, 0.45, 1 })
        b:SetHeight(20)
        b:SetPoint("TOPLEFT", 90 + (k - 1) * 94, -37)
        b.difficulty = d
        b:SetScript("OnClick", function() working.difficulty = d; refresh() end)
        diffButtons[k] = b
    end

    -- Rules list
    local listTitle = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    listTitle:SetPoint("TOPLEFT", 16, -68)
    listTitle:SetText(L.rulesColumnTitle)
    countText = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    countText:SetPoint("TOPRIGHT", -16, -70)
    local hint = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint:SetPoint("TOPLEFT", 16, -84)
    hint:SetPoint("TOPRIGHT", -16, -84)
    hint:SetJustifyH("LEFT")
    hint:SetText(L.matchRulesHint .. " " .. L.rulesApplyNextMatch)
    warningText = panel:CreateFontString(nil, "OVERLAY", "GameFontRedSmall")
    warningText:SetPoint("TOPLEFT", 16, -112)
    warningText:SetText(L.sillyBeeWarning)
    warningText:Hide()

    rows = {}
    local top = -128
    for k, id in ipairs(Rules.ROWS) do
        local row = CreateFrame("Frame", nil, panel)
        row:SetHeight(ROW_H)
        row:SetPoint("TOPLEFT", 16, top - (k - 1) * ROW_H)
        row:SetPoint("TOPRIGHT", -16, top - (k - 1) * ROW_H)
        row:EnableMouse(true)
        row.id = id
        row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        row.name:SetPoint("LEFT", 4, 0)
        row.name:SetText(id == Rules.NORMAL and L.toggleNormalModeMac or Rules.name(id))
        row.play = segment(row, L.ruleStatePick, 44, { 0.2, 0.45, 1 })
        row.play:SetPoint("RIGHT", -2, 0)
        row.auto = segment(row, "\226\128\147", 30, { 0.45, 0.45, 0.45 })
        row.auto:SetPoint("RIGHT", row.play, "LEFT", -2, 0)
        row.ban = segment(row, L.ruleStateBan, 44, { 0.8, 0.15, 0.15 })
        row.ban:SetPoint("RIGHT", row.auto, "LEFT", -2, 0)
        row.ban:SetScript("OnClick", function() setState("banned", id) end)
        row.auto:SetScript("OnClick", function() setState("auto", id) end)
        row.play:SetScript("OnClick", function() setState("picked", id) end)
        local function showTip(owner)
            GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
            GameTooltip:SetText(id == Rules.NORMAL and L.normalModeBanItem or Rules.name(id), 1, 0.8, 0)
            GameTooltip:AddLine(Rules.explanation(id), 1, 1, 1, true)
            GameTooltip:Show()
        end
        local function hideTip() GameTooltip:Hide() end
        for _, w in ipairs({ row, row.ban, row.auto, row.play }) do
            w:SetScript("OnEnter", function(self) showTip(row) end)
            w:SetScript("OnLeave", hideTip)
        end
        rows[k] = row
    end

    local ok = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    ok:SetSize(100, 24)
    ok:SetPoint("BOTTOMRIGHT", -16, 12)
    ok:SetText(L.ok)
    ns.Games.fitButton(ok)
    ok:SetScript("OnClick", function() close(true) end)
    local cancel = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    cancel:SetSize(100, 24)
    cancel:SetPoint("RIGHT", ok, "LEFT", -8, 0)
    cancel:SetText(L.cancel)
    ns.Games.fitButton(cancel)
    cancel:SetScript("OnClick", function() close(false) end)
    RulesPanel._test = { rows = rows, diffButtons = diffButtons, ok = ok, cancel = cancel,
                         warning = warningText }
end

function RulesPanel.open()
    working = copyOptions(Profile.options())
    refresh()
    panel:Show()
end

function RulesPanel.isOpen() return panel and panel:IsShown() end
