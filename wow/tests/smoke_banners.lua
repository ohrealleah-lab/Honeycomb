-- Banner triggers, after the Mac's HoneycombBannerTriggerTests: every banner in the
-- catalog can still be set off by the game's own code, and the counted ones (3 hints,
-- streaks, milestones...) fire at the right count and not before.
-- Run from wow/:  luajit tests/smoke_banners.lua
package.path = "tests/?.lua;" .. package.path
local W = require("fakewow")
W.install()
math.randomseed(17)

local ns = W.loadAddon()
W.fire("ADDON_LOADED", "Honeycomb")
local Catalog, MB, Board, UI, Profile, Stats = ns.BannerCatalog, ns.MatchBanners, ns.Board, ns.UI, ns.Profile, ns.Stats
local T = UI._test
local PLAYER, OPPONENT = Board.PLAYER, Board.OPPONENT
local checks = 0
local function check(cond, msg)
    checks = checks + 1
    if not cond then error(msg, 2) end
end

-- Note every banner id the game asks for (gated ones always pass here).
Catalog.randomFloat = function() return 0 end
local fired = {}
local realFire = Catalog.fire
Catalog.fire = function(id, tokens)
    local text = realFire(id, tokens)
    fired[id] = (fired[id] or 0) + (text and 1 or 0)
    return text
end
local function count(id) return fired[id] or 0 end
-- Runs fn and returns how often `id` fired during it.
local function during(id, fn)
    local before = count(id)
    fn()
    return count(id) - before
end

---------------------------------------------------------------------------
-- Loading banners: holidays, times of day, the one-year one, the plain one
---------------------------------------------------------------------------
do
    local function load(year, month, day, hour, minute, first, oneYear)
        Catalog.fire(Catalog.loadingBannerId(
            { year = year, month = month, day = day, hour = hour or 9, min = minute or 30 }, first, oneYear))
    end
    for year = 2026, 2030 do
        for month = 1, 12 do
            for day = 1, 31 do load(year, month, day, 9, 30, false) end
        end
    end
    -- An ordinary day, through the clock.
    for _, hour in ipairs({ 2, 6, 10, 13, 15, 19, 23 }) do load(2027, 6, 9, hour, 30, true) end
    load(2027, 6, 9, 12, 0, true)
    load(2027, 6, 9, 9, 0, true, true)
    check(count("loading_first_launch_after_playing_for_one_year") == 1, "the one-year banner")
    check(count("loading_on_game_load") > 0, "the plain loading banner")
end

---------------------------------------------------------------------------
-- What a placement, the roulette and a result say (MatchBanners, from a made-up table)
---------------------------------------------------------------------------
do
    local saved = { flags = Board.flags, cell = Board.cell, full = Board.isFull, score = Board.score }
    local table_ = {}   -- cell -> { data, owner, mod }
    local flags, scores = {}, { [PLAYER] = 5, [OPPONENT] = 4 }
    Board.flags = function() return flags end
    Board.cell = function(_, i)
        local c = table_[i]
        if c then return c.data, c.owner, nil, c.mod or 0, false end
    end
    Board.isFull = function() return false end
    Board.score = function(_, owner) return scores[owner] end
    local function reset()
        table_, flags, scores = {}, { lastCombo = 0 }, { [PLAYER] = 5, [OPPONENT] = 4 }
    end
    local function data(stars, suit) return { stars = stars, suit = suit or "S", stats = { 5, 5, 5, 5 } } end
    local function match(over)
        local m = { board = {}, adSuits = {}, rules = {}, ruleList = {}, difficulty = "medium", playerStarted = true }
        for k, v in pairs(over or {}) do m[k] = v end
        return m
    end
    local function place(m, d, owner, flips, direct) MB.placementBanner(m, d, owner, flips or {}, direct or 0) end

    -- The roulette's line for each rule, the three Nectar Exchange ones, and no rules.
    for _, rule in ipairs(ns.Rules.ALL) do MB.ruleLine(match(), rule) end
    for _, swap in ipairs({ { 5, 1 }, { 1, 4 }, { 3, 2 } }) do
        MB.ruleLine(match({ pendingSwap = { playerCard = { data = data(swap[1]) }, opponentCard = { data = data(swap[2]) } } }), "swap")
    end
    MB.startBanner(match())

    -- Pollination and Smoked Out.
    reset()
    table_[1] = { data = data(2, "H"), owner = PLAYER, mod = 3 }
    place(match({ adSuits = { H = true }, rules = { ascension = true } }), data(2, "H"), PLAYER)
    table_[1].mod = -4
    place(match({ adSuits = { H = true }, rules = { descension = true } }), data(2, "H"), PLAYER)
    -- Math Bee, Queen's Fall and a big combo.
    reset()
    flags = { lastPlus = true, lastAce = true, lastCombo = 4 }
    place(match(), data(2), PLAYER)
    -- Three flips, either way; all four sides; a 1-star's big moments.
    reset()
    for i = 1, 3 do table_[i] = { data = data(5), owner = PLAYER } end
    place(match(), data(2), PLAYER, { 1, 2, 3 })
    place(match(), data(2), OPPONENT, { 1, 2, 3 })
    check(during("gameplay_a_placed_card_captures_on_all_4_sides_at_once",
        function() place(match(), data(2), PLAYER, {}, 3) end) == 0, "three sides isn't four")
    place(match(), data(1), PLAYER, { 1, 2, 3 }, 4)
    reset()
    scores = { [PLAYER] = 2, [OPPONENT] = 6 }
    place(match(), data(2), PLAYER)

    -- Under the result.
    reset()
    MB.resultFlavor(match({ outcome = "win", ruleList = { "a", "b", "c", "d" } }), 9, 0)
    MB.resultFlavor(match({ outcome = "loss" }), 0, 9)

    Board.flags, Board.cell, Board.isFull, Board.score = saved.flags, saved.cell, saved.full, saved.score
end

---------------------------------------------------------------------------
-- In the window: hints, undo, waiting, the last card, streaks and milestones
---------------------------------------------------------------------------
SlashCmdList.HONEYCOMB("")
ns.Banner.clear()
Profile.options().forceNormalMode = true

-- Your turn, with everything dealt and settled.
local function yourTurn()
    for _ = 1, 400 do
        local m = UI.match
        if m.state == "playing" and m:isPlayerTurn() and not T.isBusy() and not T.playerCards[1].back:IsShown() then
            return m
        end
        W.advance(0.1)
    end
    error("never your turn")
end
local function playOne()
    local m = yourTurn()
    for k = 1, #m.playerHand do
        local cell = ns.Board.empties(m.board)[1]
        local before = #m.playerHand
        T.onHandClick(k)
        T.onCellClick(cell)
        if #m.playerHand < before then return k, cell end
    end
    error("no card could be played")
end

check(during("milestones_first_launch_ever", UI.newMatch) == 1, "the very first match is welcomed")
yourTurn()
local hint = "gameplay_3_hints_used_in_one_match"
check(during(hint, function() UI.hint() UI.hint() end) == 0, "two hints say nothing")
check(during(hint, UI.hint) == 1, "the third hint does")

check(during("idle_action_no_action_taken_for_one_minute", function() W.advance(61) end) >= 1,
    "a minute without a move")

-- Undo, then the very same move again.
local k, cell = playOne()
yourTurn()
check(during("gameplay_undo_used_immediately_after_a_placement", UI.undo) == 1, "Undo")
check(during("gameplay_player_uses_undo_thinks_about_it_and_then_makes_the_exact", function()
    yourTurn()
    T.onHandClick(k)
    T.onCellClick(cell)
end) == 1, "the very same move again")

-- Two behind with one square left: the computer's last card gets a warning.
do
    local id = "gameplay_opponent_is_winning_by_two_cards_and_is_about_to_place_the"
    for _ = 1, 60 do
        if count(id) > 0 then break end
        UI.newMatch()
        local m = yourTurn()
        local scores = m.scores
        m.scores = function() return 4, 6 end   -- two ahead of you, whatever the table says
        while m.state == "playing" do
            if m:isPlayerTurn() and not T.isBusy() then playOne() else W.advance(0.25) end
        end
        m.scores = scores
        UI.quitMatch()
    end
    check(count(id) > 0, "the warning before the computer's last card")
end

-- The same difficulty five rematches running (not five plain new matches).
local same = "gameplay_player_plays_against_the_same_ai_difficulty_5_times_in_a_row"
check(during(same, function() for _ = 1, 6 do UI.newMatch() end end) == 0, "new matches don't count")
check(during(same, function() for _ = 1, 4 do UI.rematch() end end) == 0, "four rematches say nothing")
check(during(same, UI.rematch) == 1, "the fifth does")

-- Wins and losses against the same opponent, and the 10th, 100th and 1,000th win.
local function finish(outcome)
    local m = UI.match
    m.state, m.outcome = "over", outcome
    T.finishMatch(m)
end
for _, case in ipairs({ { "win", "gameplay_3_rematch_wins_in_a_row_against_the_same_opponent" },
                        { "loss", "gameplay_3_rematch_losses_in_a_row_against_the_same_opponent" } }) do
    local outcome, id = case[1], case[2]
    UI.newMatch()
    check(during(id, function()
        finish(outcome)
        UI.rematch()
        finish(outcome)
    end) == 0, "two in a row say nothing: " .. outcome)
    check(during(id, function()
        UI.rematch()
        finish(outcome)
    end) == 1, "the third rematch " .. outcome)
end
for _, wins in ipairs({ 10, 100, 1000 }) do
    local id = ("milestones_player_reaches_%d_total_wins"):format(wins)
    Stats.get().matchesWon = wins - 1
    UI.newMatch()
    check(during(id, function() finish("win") end) == 1, "win number " .. wins)
    UI.rematch()
    check(during(id, function() finish("win") end) == 0, "not the one after")
end

-- Solitaire and Beecell: their own first game, idle minute and milestones.
for _, key in ipairs({ "solitaire", "beecell" }) do
    local panel = key == "solitaire" and ns.SolitairePanel or ns.BeecellPanel
    local first = during("milestones_first_launch_ever", function() ns.Games.select(key) end)
    check(first == 1, key .. ": the first game ever")
    check(during("idle_action_no_action_taken_for_one_minute", function()
        panel.deal()
        W.advance(61)
    end) >= 1, key .. ": a minute without a move")
    local banners = panel._test.banners()
    for _, wins in ipairs({ 10, 100, 1000 }) do
        local id = ("milestones_player_reaches_%d_total_wins"):format(wins)
        check(during(id, function() banners.won(wins) end) == 1, key .. ": win number " .. wins)
        check(during(id, function() banners.won(wins + 1) end) == 0, key .. ": not the one after")
    end
end

---------------------------------------------------------------------------
-- Every banner in the catalog was set off by something above
---------------------------------------------------------------------------
-- WoW has no credits to run out of (Draw Poker and Blackjack are free play).
local NOT_IN_WOW = { gameplay_player_runs_out_of_credits_video_poker_blackjack = true }
local missing, total = {}, 0
for id in pairs(ns.BANNERS) do
    if not NOT_IN_WOW[id] then
        total = total + 1
        if count(id) == 0 then missing[#missing + 1] = id end
    end
end
table.sort(missing)
check(#missing == 0, "banners nothing set off:\n  " .. table.concat(missing, "\n  "))

print(("Banner tests passed (%d checks; all %d banners set off)"):format(checks, total))
W.checkCalls()
print("BANNER SMOKE TEST PASSED")
