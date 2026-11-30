-- Honeycomb Stats (the app's HoneycombStatsView): match results, streaks, wins per
-- opponent, card totals, and how much of the card pool you've collected by suit and
-- star. Reset Stats asks first.
local _, ns = ...
local L, Stats, Profile, Cards, CardView = ns.L, ns.Stats, ns.Profile, ns.Cards, ns.CardView
local StatsWindow = {}
ns.StatsWindow = StatsWindow

local frame, rows, watermark
local SUITS = { "S", "H", "D", "C" }

local function rowList()
    local s = Stats.get()
    local list = {
        { L.gamesPlayed, s.gamesPlayed }, { L.statMatchesWon, s.matchesWon },
        { L.statMatchesLost, s.matchesLost }, { L.statMatchesDrawn, s.matchesDrawn },
        { L.statSwarmsToDeath, s.suddenDeathCount }, { L.winRate, ("%.1f%%"):format(Stats.winRate()) },
        false,
        { L.statCurrentWinStreak, s.currentWinStreak }, { L.statLongestWinStreak, s.longestWinStreak },
        { L.statFlawlessVictoriesMac, s.flawlessVictories }, { L.statBabyBeeWins, s.easyWins },
        { L.statHoneyBeeWins, s.mediumWins }, { L.statQueenBeeWins, s.hardWins },
        { L.statKillerBeeWins, s.ultraHardWins },
        false,
        { L.statTotalCardsFlipped, s.cardsCaptured }, { L.statQueensFalls, s.fallenAces },
        { L.statHiveMindsTriggered, s.samePlusTriggers }, { L.statCardsStolen, s.cardsStolen },
        { L.statTimesStartedOver, s.timesStartedOver },
    }
    -- Collection
    local owned = Profile.owned()
    local total, have = Cards.count(), Profile.ownedCount()
    local right = {
        { L.statCardsUnlockedLabel, L.statCardsUnlockedValueFmt:format(have, total, ("%.0f%%"):format(have / total * 100)) },
    }
    for _, suit in ipairs(SUITS) do
        local n, h = 0, 0
        for _, c in ipairs(ns.CARDS) do
            if c.suit == suit then n = n + 1; if owned[c.id] then h = h + 1 end end
        end
        right[#right + 1] = { L.statSuitUnlockedFmt:format(L.suitFilterNames[suit]), h .. "/" .. n }
    end
    right[#right + 1] = false
    for star = 1, 5 do
        local n, h = 0, 0
        for _, c in ipairs(ns.CARDS) do
            if c.stars == star then n = n + 1; if owned[c.id] then h = h + 1 end end
        end
        right[#right + 1] = { L.statStarUnlockedFmt:format(star), h .. "/" .. n }
    end
    return list, right
end

local function makeRow(parent, x, y)
    local r = {}
    r.label = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    r.label:SetPoint("TOPLEFT", x, y)
    r.value = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    r.value:SetPoint("TOPRIGHT", parent, "TOPLEFT", x + 300, y)
    return r
end

function StatsWindow.refresh()
    if not frame then return end
    local left, right = rowList()
    local function fill(list, col)
        local y = -40
        for k = 1, #rows[col] do rows[col][k].label:SetText(""); rows[col][k].value:SetText("") end
        local k = 0
        for _, item in ipairs(list) do
            if item then
                k = k + 1
                local r = rows[col][k]
                r.label:ClearAllPoints()
                r.label:SetPoint("TOPLEFT", col == 1 and 20 or 350, y)
                r.value:ClearAllPoints()
                r.value:SetPoint("TOPRIGHT", frame, "TOPLEFT", (col == 1 and 20 or 350) + 300, y)
                r.label:SetText(item[1])
                r.value:SetText(tostring(item[2]))
                y = y - 20
            else
                y = y - 10
            end
        end
    end
    fill(left, 1)
    fill(right, 2)
    if Profile.settings().hideBee then watermark:Hide() else watermark:Show() end
end

local function create()
    frame = CreateFrame("Frame", "HoneycombStatsFrame", UIParent, "BasicFrameTemplateWithInset")
    frame:SetSize(690, 520)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("HIGH")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame:Hide()
    tinsert(UISpecialFrames, "HoneycombStatsFrame")
    ns.Zoom.track(frame)   -- follows the main window's zoom (feature 11)
    local title = frame.TitleText
    if not title then
        title = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        title:SetPoint("TOP", 0, -5)
    end
    title:SetText(L.honeycombStatistics)

    watermark = frame:CreateTexture(nil, "BACKGROUND", nil, 7)
    watermark:SetTexture(CardView.MEDIA .. "solibee_watermark.tga")
    watermark:SetSize(380, 380)
    watermark:SetPoint("CENTER", 0, -10)
    watermark:SetAlpha(0.15)

    rows = { {}, {} }
    for col = 1, 2 do
        for k = 1, 20 do rows[col][k] = makeRow(frame, 0, 0) end
    end

    local reset = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    reset:SetSize(110, 24)
    reset:SetPoint("BOTTOMLEFT", 16, 12)
    reset:SetText(L.resetStats)
    ns.Games.fitButton(reset)
    reset:SetScript("OnClick", function() ns.Confirm.show("HONEYCOMB_RESET_STATS") end)
    local close = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    close:SetSize(100, 24)
    close:SetPoint("BOTTOMRIGHT", -16, 12)
    close:SetText(L.close)
    ns.Games.fitButton(close)
    close:SetScript("OnClick", function() frame:Hide() end)
    frame:SetScript("OnShow", StatsWindow.refresh)

    -- Asked inside this window (UI/Confirm.lua), not with WoW's pop-up.
    ns.Confirm.register("HONEYCOMB_RESET_STATS", {
        parent = frame, title = L.resetStatisticsTitle, body = L.resetStatisticsBodyGeneric,
        accept = L.reset, cancel = L.cancel,
        onAccept = function() Stats.reset(); StatsWindow.refresh() end,
    })
    StatsWindow._test = { rows = rows, reset = reset, watermark = watermark }
end

function StatsWindow.open()
    if not frame then create() end
    frame:Show()
    StatsWindow.refresh()
end
