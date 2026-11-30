-- Old and damaged saved data (the Mac's CorruptSavedSettingsFallBackToDefaults and
-- ...DecodeOldSaves tests). Players' saves carry over into every update, so the addon must
-- open and play with a save from an earlier version, or with any one value gone.
-- Run from wow/:  luajit tests/smoke_saves.lua
package.path = "tests/?.lua;" .. package.path
math.randomseed(5)
local realPrint = print
local checks = 0
local function check(cond, msg)
    checks = checks + 1
    if not cond then error(msg, 2) end
end

-- A fresh WoW with `db` as what was saved last time.
local function boot(db)
    package.loaded.fakewow = nil
    local W = require("fakewow")
    W.install()
    HoneycombDB = db
    local ns = W.loadAddon()
    W.fire("ADDON_LOADED", "Honeycomb")
    return W, ns
end

-- A bit of everything: each tab, a move, the statistics boxes, Manage Decks, logging out.
local function use(W, ns)
    SlashCmdList.HONEYCOMB("")
    W.advance(0.5)
    ns.UI.newMatch(); W.advance(0.5)
    ns.Games.select("solitaire"); ns.SolitairePanel.draw(); ns.SolitairePanel.showStats(); W.advance(0.3)
    ns.Games.select("beecell"); ns.BeecellPanel.hint(); ns.BeecellPanel.showStats(); W.advance(0.3)
    ns.Games.select("videopoker"); ns.VideoPokerPanel.deal(); W.advance(0.3); ns.VideoPokerPanel.draw()
    W.advance(0.3); ns.VideoPokerPanel.showStats()
    ns.Games.select("blackjack"); ns.BlackjackPanel.deal(); W.advance(0.3); ns.BlackjackPanel.showStats()
    ns.Games.select("settings"); ns.Games.select("themes"); ns.Games.select("honeycomb")
    ns.DecksWindow.open()
    ns.UI.quitMatch(); ns.UI.newMatch(); W.advance(0.2)
    W.fire("PLAYER_LOGOUT")
end

local function copy(v)
    if type(v) ~= "table" then return v end
    local out = {}
    for k, x in pairs(v) do out[k] = copy(x) end
    return out
end
local function same(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    for k, v in pairs(a) do if not same(v, b[k]) then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
end

local function quietly(fn)
    print = function() end   -- the addon's chat lines
    local ok, err = pcall(fn)
    print = realPrint
    return ok, err
end

-- A well-used save to start from: some play, a few extra cards, a second deck, stats.
local base
do
    local ok, err = quietly(function()
        local W, ns = boot(nil)
        use(W, ns)
        for id = 100, 130 do ns.Profile.unlock(id) end
        ns.Profile.saveDeck(2, "Mine", { 100, 101, 102, 103, 104 })
        ns.Profile.toggleFavorite(100)
        local s = ns.Stats.get()
        s.matchesWon, s.longestWinStreak = 7, 4
        ns.Klondike.stats().gamesWon = 3
        ns.Beecell.stats().gamesWon = 2
        base = W.saveAndReload(HoneycombDB)
    end)
    check(ok, "making a save: " .. tostring(err))
end

-- What a player would hate to lose.
local function keepsProgress(db, what)
    for id in pairs(base.unlocked) do check(db.unlocked[id], what .. ": a collected card was lost") end
    check(same(db.decks[2], base.decks[2]), what .. ": a saved deck changed")
    check(db.stats.matchesWon == 7 and db.stats.longestWinStreak == 4, what .. ": Honeycomb stats were lost")
end

local function opensAndPlays(db, what, andThen)
    local ok, err = quietly(function()
        local W, ns = boot(db)
        use(W, ns)
        if andThen then andThen(ns, W.saveAndReload(HoneycombDB)) end
    end)
    check(ok, what .. ": " .. tostring(err))
end

---------------------------------------------------------------------------
-- A save from today comes back as it was
---------------------------------------------------------------------------
opensAndPlays(copy(base), "today's save", function(ns, after)
    keepsProgress(after, "today's save")
    check(ns.Profile.isFavorite(100), "a favourite is kept")
    check(ns.Klondike.stats().gamesWon == 3 and ns.Beecell.stats().gamesWon == 2, "card game stats kept")
end)

---------------------------------------------------------------------------
-- A save from before the card games and the newer settings existed
---------------------------------------------------------------------------
do
    local old = copy(base)
    for _, k in ipairs({ "klondike", "beecell", "videopoker", "blackjack", "resume", "window", "lastGame",
                         "firstPlayed", "oneYearBannerShown", "cardPoolSeed" }) do
        old[k] = nil
    end
    for _, k in ipairs({ "cardFont", "feltPicture", "lookDefaults2", "cardBack", "feltVignette", "minimapButton",
                         "autoOpen", "autoOpenFlight", "autoOpenCampfire", "autoOpenSleepingBag", "autoOpenDead",
                         "autoClose", "autoCloseFlight", "autoCloseCombat", "autoCloseAlive" }) do
        old.settings[k] = nil
    end
    old.settings.felt = "transparent"                          -- where Transparent used to be
    old.settings.autoCloseCampfire = true                      -- a setting that's gone
    old.stats.cardsStolen, old.stats.fallenAces = nil, nil     -- counters added later
    opensAndPlays(old, "an old save", function(ns, after)
        keepsProgress(after, "an old save")
        check(after.settings.feltPicture == "transparent" and after.settings.felt == "feltGreen",
            "an old Transparent choice moves to the Picture list")
        check(after.settings.autoCloseCampfire == nil, "a removed setting is cleared")
        check(after.settings.autoCloseCombat == true and after.settings.minimapButton == false, "new settings get defaults")
        check(after.stats.cardsStolen == 0 and ns.Klondike.stats().gamesWon == 0, "new counters start at 0")
    end)
end

---------------------------------------------------------------------------
-- Any one saved value gone
---------------------------------------------------------------------------
local paths = {}
for k, v in pairs(base) do
    paths[#paths + 1] = { k }
    if type(v) == "table" then
        local numbered = false
        for k2 in pairs(v) do
            if type(k2) == "string" then
                paths[#paths + 1] = { k, k2 }
            elseif not numbered then   -- one card or deck stands for all
                paths[#paths + 1], numbered = { k, k2 }, true
            end
        end
    end
end
table.sort(paths, function(a, b)
    return tostring(a[1]) .. "." .. tostring(a[2] or "") < tostring(b[1]) .. "." .. tostring(b[2] or "")
end)
for _, p in ipairs(paths) do
    local db = copy(base)
    if p[2] == nil then db[p[1]] = nil else db[p[1]][p[2]] = nil end
    opensAndPlays(db, "without " .. tostring(p[1]) .. (p[2] and "." .. tostring(p[2]) or ""))
end

---------------------------------------------------------------------------
-- Unfinished games that can't be used are dropped, not crashed on
---------------------------------------------------------------------------
for _, bad in ipairs({ "x", 7, true, {}, { v = 1 }, { v = 999 }, { v = 1, state = {}, initial = {} } }) do
    local db = copy(base)
    db.resume = { honeycomb = copy(bad), solitaire = copy(bad), beecell = copy(bad), videopoker = copy(bad),
                  blackjack = copy(bad) }
    opensAndPlays(db, "a damaged unfinished game")
end

print(("Saved data tests passed (%d checks; %d values removed one at a time)"):format(checks, #paths))
require("fakewow").checkCalls()
print("SAVES SMOKE TEST PASSED")
