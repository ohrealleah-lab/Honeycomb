-- Honeycomb statistics (HoneycombStats.swift), saved in HoneycombDB.stats.
local _, ns = ...
local Stats = {}
ns.Stats = Stats

local FIELDS = {
    "gamesPlayed", "matchesWon", "matchesLost", "matchesDrawn", "cardsCaptured",
    "currentWinStreak", "longestWinStreak", "flawlessVictories", "samePlusTriggers",
    "ultraHardWins", "timesStartedOver", "easyWins", "mediumWins", "hardWins",
    "cardsStolen", "fallenAces", "suddenDeathCount",
}

function Stats.load()
    HoneycombDB.stats = HoneycombDB.stats or {}
    for _, f in ipairs(FIELDS) do HoneycombDB.stats[f] = HoneycombDB.stats[f] or 0 end
end

function Stats.get() return HoneycombDB.stats end

function Stats.reset()
    HoneycombDB.stats = {}
    Stats.load()
end

function Stats.add(field, n)
    local s = HoneycombDB.stats
    s[field] = (s[field] or 0) + (n or 1)
end

-- Wins as a percentage of decided games (draws don't count).
function Stats.winRate()
    local s = HoneycombDB.stats
    local decided = s.gamesPlayed - s.matchesDrawn
    if decided <= 0 then return 0 end
    return s.matchesWon / decided * 100
end

local WIN_FIELD = { easy = "easyWins", medium = "mediumWins", hard = "hardWins", ultraHard = "ultraHardWins" }

-- result: "win" | "loss" | "tie" (a quit or abandoned match counts as a loss).
function Stats.recordGame(result, captures, combos, flawless, difficulty, fallenAces)
    local s = HoneycombDB.stats
    s.gamesPlayed = s.gamesPlayed + 1
    s.cardsCaptured = s.cardsCaptured + (captures or 0)
    s.samePlusTriggers = s.samePlusTriggers + (combos or 0)
    s.fallenAces = s.fallenAces + (fallenAces or 0)
    if result == "tie" then
        s.matchesDrawn = s.matchesDrawn + 1
        s.currentWinStreak = 0
    elseif result == "win" then
        s.matchesWon = s.matchesWon + 1
        s.currentWinStreak = s.currentWinStreak + 1
        if s.currentWinStreak > s.longestWinStreak then s.longestWinStreak = s.currentWinStreak end
        if flawless then s.flawlessVictories = s.flawlessVictories + 1 end
        if difficulty and WIN_FIELD[difficulty] then Stats.add(WIN_FIELD[difficulty]) end
    else
        s.matchesLost = s.matchesLost + 1
        s.currentWinStreak = 0
    end
end
