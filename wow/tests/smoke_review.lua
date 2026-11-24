-- Tests for the code review's findings (docs/wow-addon-code-review.md), so they can't
-- come back. Run from wow/:  luajit tests/smoke_review.lua
package.path = "tests/?.lua;" .. package.path
local W = require("fakewow")
W.install()
math.randomseed(31)

local ns = W.loadAddon()
W.fire("ADDON_LOADED", "Honeycomb")
local Board, L, UI, Match, Stats, Banner, Profile =
    ns.Board, ns.L, ns.UI, ns.Match, ns.Stats, ns.Banner, ns.Profile
local T = UI._test
local PLAYER, OPPONENT = Board.PLAYER, Board.OPPONENT
local checks = 0
local function check(cond, msg)
    checks = checks + 1
    if not cond then error(msg, 2) end
end
local opts = HoneycombDB.options
SlashCmdList.HONEYCOMB("")

local function allAlphasOne()
    for k = 1, 5 do
        if T.playerCards[k]:GetAlpha() ~= 1 or T.opponentCards[k]:GetAlpha() ~= 1 then return false end
    end
    return true
end

-- Finding 1: after a Nectar Exchange every hand card is visible again.
opts.forceNormalMode, opts.selectedRules = false, { swap = true }
UI.newMatch()
W.advance(6)
check(UI.match.pendingSwap == nil, "the trade happened")
check(allAlphasOne(), "finding 1: every hand card shows after the trade")

-- Finding 2: an opponent moving first plans with the hand it holds after the trade.
do
    local captured
    local realStart = ns.AIRunner.start
    ns.AIRunner.start = function(req, delay, done) captured = captured or req; return realStart(req, delay, done) end
    local m
    for _ = 1, 30 do
        UI.newMatch()
        m = UI.match
        if not m.playerStarted then break end
    end
    check(not m.playerStarted, "need the opponent to start")
    local received = m.pendingSwap.playerCard.data
    local gave = m.pendingSwap.opponentCard.data
    captured = nil
    W.advance(3)
    check(captured == nil, "finding 2: the opponent doesn't start thinking during the trade")
    W.advance(4)
    check(captured, "the opponent thinks after the trade")
    local hasReceived, hasGiven = false, false
    for _, d in ipairs(captured.opponentDeck) do
        if d == received then hasReceived = true end
        if d == gave then hasGiven = true end
    end
    check(hasReceived and not hasGiven, "finding 2: it plans with the card it received")
    ns.AIRunner.start = realStart
end

-- Finding 3: Quit or New Match mid-glide leaves nothing floating.
for _, action in ipairs({ "quit", "new" }) do
    UI.newMatch()
    W.advance(2.0 + 0.2 + 0.5 + 0.3)   -- the deal, then into the glide
    check(T.flyers[1]:IsShown() and T.flyers[2]:IsShown(), "mid-glide")
    if action == "quit" then UI.quitMatch() else UI.newMatch() end
    check(not T.flyers[1]:IsShown() and not T.flyers[2]:IsShown(), "finding 3: no cards left floating after " .. action)
    check(allAlphasOne(), "finding 3: hand cards visible after " .. action)
end
UI.quitMatch()

-- Finding 6: hiding the window mid-drag doesn't play the card.
opts.selectedRules, opts.forceNormalMode = {}, true
for _ = 1, 30 do
    UI.newMatch()
    W.advance(2.2)
    if UI.match:isPlayerTurn() then break end
end
local m = UI.match
check(m:isPlayerTurn(), "need your turn")
local before = #m.playerHand
T.onDragStart(1)
local empty = Board.empties(m.board)[1]
T.cells[empty]._mouseOver = true
HoneycombFrame:Hide()
T.cells[empty]._mouseOver = false
check(#m.playerHand == before, "finding 6: hiding mid-drag doesn't play the card")
HoneycombFrame:Show()

-- Finding 14: a banner hidden with the window shows again when it's back.
Banner.clear()
Banner.enqueue("Test banner")
HoneycombFrame:Hide()
W.advance(5)
HoneycombFrame:Show()
check(Banner.isShowing(), "finding 14: the banner is shown again when the window is back")
W.advance(2.1)
check(not Banner.isShowing(), "and then times out normally")

-- Finding 4: the welcome banner on the first match; the 5th same-opponent rematch banner.
UI.quitMatch()
Stats.reset()
local saveRand = ns.BannerCatalog.randomFloat
ns.BannerCatalog.randomFloat = function() return 0 end
local n0 = #Banner.shownTexts
UI.newMatch()
W.advance(5)
local welcome = false
for k = n0 + 1, #Banner.shownTexts do
    for _, msg in ipairs(ns.BANNERS.milestones_first_launch_ever.messages) do
        if Banner.shownTexts[k] == msg then welcome = true end
    end
end
check(welcome, "finding 4: the welcome banner shows after the start banner")
local function sawRival(from)
    for k = from + 1, #Banner.shownTexts do
        for _, msg in ipairs(ns.BANNERS.gameplay_player_plays_against_the_same_ai_difficulty_5_times_in_a_row.messages) do
            if Banner.shownTexts[k] == msg then return true end
        end
    end
    return false
end
local seenAt
for r = 1, 5 do
    local from = #Banner.shownTexts
    UI.rematch()
    W.advance(5)
    if sawRival(from) then seenAt = r end
end
check(seenAt == 5, "finding 4: the same-opponent banner shows on the 5th rematch (saw " .. tostring(seenAt) .. ")")
ns.BannerCatalog.randomFloat = saveRand

-- Finding 5: with Manually Dismiss Banners, the result box waits until the banner goes.
UI.quitMatch()
Profile.settings().manuallyDismissBanners = true
UI.applySettings()
UI.newMatch()
m = UI.match
local steps = 0
while m.state ~= "over" do
    steps = steps + 1
    check(steps < 5000, "match stuck")
    if Banner.isShowing() then Banner.dismiss() end
    if m:isPlayerTurn() and not T.isBusy() and not T.playerCards[1].back:IsShown() then
        T.onHandClick(1)
        T.onCellClick(Board.empties(m.board)[1])
    end
    W.advance(0.1)
end
Banner.enqueue("A last banner")
W.advance(2)
check(Banner.isShowing() and not T.postGame():IsShown(), "finding 5: the result box waits for the banner")
Banner.dismiss()
check(T.postGame():IsShown(), "finding 5: then shows")
Profile.settings().manuallyDismissBanners = false
UI.applySettings()

-- Finding 12: Quit's confirm does nothing once the match is over.
StaticPopup_Show("HONEYCOMB_QUIT_MATCH")
W.acceptPopup("HONEYCOMB_QUIT_MATCH")
check(UI.match == m and T.postGame():IsShown(), "finding 12: an ended match isn't thrown away")

-- Finding 8: an error in the computer's search still ends its turn.
do
    local real = Match.computeAIMove
    local threw = false
    Match.computeAIMove = function(req)
        if not threw then threw = true; error("test error") end
        return real(req)
    end
    for _ = 1, 30 do
        UI.newMatch()
        if not UI.match.playerStarted then break end
    end
    local mm = UI.match
    W.advance(4)
    check(threw and #mm.opponentHand == 4, "finding 8: the opponent still moved after an error")
    Match.computeAIMove = real
end

-- Finding 10: deck names count letters, not bytes.
check(Profile.nameLength("Pequeñín") == 8, "finding 10: accented letters count once")
check(Profile.deckError({}, "Mazo Pequeñín Ágil") == nil, "finding 10: an 18-letter accented name is fine")
check(Profile.deckError({}, string.rep("ñ", 21)) == "errNameTooLong", "finding 10: 21 letters is too long")

-- Finding 9: saved data remembers its card pool.
check(HoneycombDB.cardPoolSeed == ns.CARD_POOL_SEED and not Profile.poolMismatch, "finding 9: pool stamped")

-- Finding 13: Manage Decks comes back after combat.
UI.quitMatch()
ns.DecksWindow.open()
W.fire("PLAYER_REGEN_DISABLED")
check(not HoneycombDecksFrame:IsShown(), "hidden in combat")
W.fire("PLAYER_REGEN_ENABLED")
check(HoneycombDecksFrame:IsShown(), "finding 13: Manage Decks comes back after combat")
HoneycombDecksFrame:Hide()

-- Finding 7: with Capped Brood, a draw's restart is started by the side that placed
-- last (the Mac's behavior: with Capped Brood the end always takes the reveal step).
do
    local seen = false
    for _ = 1, 400 do
        local deck = {}
        for i = 1, 5 do deck[i] = ns.CARDS[math.random(#ns.CARDS)] end
        local mm = Match.new({ playerDeck = deck, opponentDeck = deck, difficulty = "medium",
                               ruleList = { "bombShelter", "suddenDeath" } })
        local guard = 0
        while mm.state == "playing" do
            guard = guard + 1
            if guard > 300 then break end
            local side = mm.turn
            local k = mm:eligible(side)[1]
            local cell = Board.empties(mm.board)[math.random(#Board.empties(mm.board))]
            mm:place(side, k, cell)
            local due = mm:tickCappedBrood(cell)
            if #due > 0 then mm:revealCells(due) end
            local step = mm:afterPlacement()
            if step == "endReveal" then
                local first, second = mm:endRevealGroups()
                mm:revealCells(first); mm:revealCells(second)
                if mm:settle() == "suddenDeath" then
                    mm:startSuddenDeath()
                    check(mm.turn == side, "finding 7: the side that placed last starts the restart")
                    seen = true
                end
            elseif step == "suddenDeath" then
                mm:startSuddenDeath()
                check(mm.turn ~= side, "without a pending reveal the other side starts")
            end
        end
        if seen then break end
    end
    check(seen, "never saw a Capped Brood draw")
end

print(("Review tests passed (%d checks)"):format(checks))
print("REVIEW SMOKE TEST PASSED")
