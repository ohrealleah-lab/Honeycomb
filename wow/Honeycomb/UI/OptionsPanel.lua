-- The Options screen (the app's HoneycombOptionsView): Sound Effects, No Stress Mode,
-- Honey Mode, Hide Hint Button, Manually Dismiss Banners, Hide the Bee, and View Stats.
-- OK saves; Cancel throws the changes away. No Stress Mode takes effect from the next
-- match (the app locks it for the match in progress).
local _, ns = ...
local L, Profile = ns.L, ns.Profile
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

    local stats = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    stats:SetSize(120, 24)
    stats:SetPoint("TOPLEFT", 24, -44 - #ITEMS * 32 - 10)
    stats:SetText(L.viewStats)
    stats:SetScript("OnClick", function()
        if OptionsPanel.onViewStats then OptionsPanel.onViewStats() end
    end)

    local ok = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    ok:SetSize(100, 24)
    ok:SetPoint("BOTTOMRIGHT", -16, 12)
    ok:SetText(L.ok)
    ok:SetScript("OnClick", function()
        local s = Profile.settings()
        for _, cb in ipairs(boxes) do s[cb.key] = cb:GetChecked() and true or false end
        panel:Hide()
        if OptionsPanel.onApply then OptionsPanel.onApply() end
    end)
    local cancel = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    cancel:SetSize(100, 24)
    cancel:SetPoint("RIGHT", ok, "LEFT", -8, 0)
    cancel:SetText(L.cancel)
    cancel:SetScript("OnClick", function() panel:Hide() end)
    OptionsPanel._test = { boxes = boxes, ok = ok, cancel = cancel, stats = stats }
end

function OptionsPanel.open()
    local s = Profile.settings()
    for _, cb in ipairs(boxes) do cb:SetChecked(s[cb.key]) end
    panel:Show()
end

function OptionsPanel.isOpen() return panel and panel:IsShown() end
