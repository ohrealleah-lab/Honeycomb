-- Stage 4 tests: the rule logic (Match/Rules, no UI), the roulette, the opponent's
-- deck, the Rules screen, and matches with each rule played through the window.
-- Run from the wow/ folder:  luajit tests/smoke_rules.lua
package.path = "tests/?.lua;" .. package.path
local W = require("fakewow")
W.install()
math.randomseed(11)

local ns = W.loadAddon()
W.fire("ADDON_LOADED", "Honeycomb")
local Board, Match, Rules, Cards, L = ns.Board, ns.Match, ns.Rules, ns.Cards, ns.L
local PLAYER, OPPONENT = Board.PLAYER, Board.OPPONENT
local checks = 0
local function check(cond, msg)
    checks = checks + 1
    if not cond then error(msg, 2) end
end

---------------------------------------------------------------------------
-- Rules screen logic
---------------------------------------------------------------------------
do
    local o = { forceNormalMode = false, selectedRules = {}, bannedRules = {} }
    for _, r in ipairs({ "same", "plus", "reverse", "swap", "order" }) do Rules.setState("picked", r, o) end
    check(Rules.count(o.selectedRules) == 4 and not o.selectedRules.order, "at most 4 picked rules")
    Rules.setState("auto", "swap", o)
    Rules.setState("picked", "order", o)
    Rules.setState("picked", "chaos", o)
    check(o.selectedRules.chaos and not o.selectedRules.order, "picking Frenzy replaces Hierarchy")
    Rules.setState("picked", "allOpen", o)
    check(not o.selectedRules.allOpen, "a 5th rule is refused")
    Rules.setState("auto", "reverse", o)
    Rules.setState("picked", "allOpen", o)
    Rules.setState("picked", "bombShelter", o)
    check(o.selectedRules.bombShelter and not o.selectedRules.allOpen, "Capped Brood replaces Clear Skies")
    Rules.setState("picked", Rules.NORMAL, o)
    check(o.forceNormalMode and next(o.selectedRules) == nil, "Normal Mode clears picked rules")
    Rules.setState("picked", "same", o)
    check(not o.forceNormalMode, "picking a rule leaves Normal Mode")
    local refused = false
    for _, id in ipairs(Rules.ROWS) do refused = Rules.setState("banned", id, o) or refused end
    check(refused and Rules.count(o.bannedRules) == #Rules.ROWS - 1, "can't ban every row (silly bee)")
end

---------------------------------------------------------------------------
-- Roulette
---------------------------------------------------------------------------
local function rollMany(difficulty, opts, n)
    local stats = { rules = {}, counts = {}, total = 0 }
    for _ = 1, n do
        local list, suits = Rules.rollOnce(opts, difficulty)
        stats.counts[#list] = (stats.counts[#list] or 0) + 1
        local set = {}
        for _, r in ipairs(list) do
            check(not set[r], "a rule rolled twice")
            set[r] = true
            stats.rules[r] = (stats.rules[r] or 0) + 1
        end
        for _, r in ipairs(list) do
            for _, p in ipairs(Rules.partnersOf(r)) do check(not set[p], r .. " rolled with " .. p) end
        end
        local wantsSuit = set.ascension or set.descension
        check((next(suits) ~= nil) == (wantsSuit and true or false), "a suit is rolled only with Pollination/Smoked Out")
        stats.total = stats.total + #list
    end
    return stats
end
do
    local plain = { forceNormalMode = false, selectedRules = {}, bannedRules = {} }
    local easy = rollMany("easy", plain, 3000)
    check(not easy.rules.ascension and not easy.rules.descension and not easy.rules.fallenAce,
        "Baby Bee never rolls Pollination, Smoked Out or Queen's Fall")
    local medium = rollMany("medium", plain, 3000)
    check((medium.counts[3] or 0) == 0 and (medium.counts[0] or 0) > 0, "Honey Bee rolls 0-2 rules")
    local ultra = rollMany("ultraHard", plain, 3000)
    check(ultra.total / 3000 > 2.5, "Killer Bee rolls lots of rules")
    check((ultra.counts[4] or 0) > 500, "Killer Bee often rolls 4 rules")
    local banned = { forceNormalMode = false, selectedRules = {}, bannedRules = { same = true, plus = true, normal = true } }
    local b = rollMany("medium", banned, 2000)
    check(not b.rules.same and not b.rules.plus, "banned rules never roll")
    check((b.counts[0] or 0) == 0, "with Normal Mode banned there's always a rule")
    check(Rules.WEIGHT.same > Rules.WEIGHT.order, "weights")
    -- Picked rules are used as-is, in the app's order.
    local list = Rules.setup({ forceNormalMode = false, selectedRules = { swap = true, same = true }, bannedRules = {} }, "medium")
    check(#list == 2 and list[1] == "same" and list[2] == "swap", "picked rules in app order")
    local none = Rules.setup({ forceNormalMode = true, selectedRules = {}, bannedRules = {} }, "medium")
    check(#none == 0, "Normal Mode means no rules")
end

---------------------------------------------------------------------------
-- The opponent's deck
---------------------------------------------------------------------------
do
    local function starsOf(deck)
        local t = {}
        for _, c in ipairs(deck) do t[#t + 1] = c.stars end
        table.sort(t)
        return table.concat(t)
    end
    for _ = 1, 50 do
        check(starsOf(Match.rollOpponentDeck("hard", {})) == "33345", "Queen Bee: three 3, one 4, one 5")
        check(starsOf(Match.rollOpponentDeck("ultraHard", {})) == "33455", "Killer Bee: two 3, one 4, two 5")
        check(starsOf(Match.rollOpponentDeck("ultraHard", { reverse = true })) == "11111", "Killer Bee under Inversion: five 1-star")
        check(starsOf(Match.rollOpponentDeck("hard", { reverse = true })) == "11222", "Queen Bee under Inversion")
        local m = starsOf(Match.rollOpponentDeck("medium", {}))
        check(m == "22223" or m == "22224", "Honey Bee: four 2-star and a 3 or 4")
        local deck = Match.rollOpponentDeck("ultraHard", { ascension = true }, { H = true })
        local hearts = 0
        for _, c in ipairs(deck) do if c.suit == "H" then hearts = hearts + 1 end end
        check(hearts >= 3, "Killer Bee under Pollination holds 3+ of the suit")
    end
    -- Owning all 5 dealt cards swaps one for a card you don't own.
    local owned = {}
    for _, c in ipairs(ns.CARDS) do if c.stars == 2 or c.stars == 3 or c.stars == 4 then owned[c.id] = true end end
    -- You own every card except one 2-star card, X: the deal must include X.
    local owned, x = {}, nil
    for _, c in ipairs(ns.CARDS) do
        if c.stars == 2 and not x then x = c else owned[c.id] = true end
    end
    for _ = 1, 20 do
        local deck = Match.rollOpponentDeck("medium", {}, {}, owned)
        local hasX = false
        for _, c in ipairs(deck) do if c == x then hasX = true end end
        check(hasX, "a deck you fully own swaps in a card you don't own")
    end
end

---------------------------------------------------------------------------
-- Matches, rule by rule (logic only, random legal moves, all steps at once)
---------------------------------------------------------------------------
local function randomDeck()
    local d = {}
    for _ = 1, 5 do d[#d + 1] = ns.CARDS[math.random(#ns.CARDS)] end
    return d
end

local function totalCards(m)
    local n = #m.playerHand + #m.opponentHand
    for cell = 1, 9 do if Board.cell(m.board, cell) then n = n + 1 end end
    return n
end

local function playLogicMatch(ruleList, adSuits)
    local m = Match.new({ playerDeck = randomDeck(), opponentDeck = randomDeck(), difficulty = "medium",
                          ruleList = ruleList, adSuits = adSuits or {} })
    local rules = Rules.set(ruleList)
    if rules.allOpen then
        local n = 0
        for _ in pairs(m.openOpponent) do n = n + 1 end
        -- With Nectar Exchange the traded-away card is known too (5 + 1).
        check(n == (rules.swap and 6 or 5), "Clear Skies shows all 5 opponent cards")
    end
    if rules.threeOpen and not rules.swap then
        local n = 0
        for _ in pairs(m.openOpponent) do n = n + 1 end
        check(n == 3, "Scouting Party shows 3 opponent cards")
    end
    if rules.swap then
        check(m.pendingSwap ~= nil, "Nectar Exchange should be pending")
        check(not m:place(m.turn, 1, 1), "no moves until the trade happens")
        local s = m.pendingSwap
        m:applySwap()
        local found = false
        for _, c in ipairs(m.playerHand) do if c == s.opponentCard then found = true end end
        check(found and s.opponentCard.orig == OPPONENT, "you hold the traded card; it still belongs to the opponent")
        check(m.openOpponent[s.playerCard], "the card you gave away stays visible to you")
    end
    local guard, placed = 0, { [PLAYER] = 0, [OPPONENT] = 0 }
    while m.state == "playing" do
        guard = guard + 1
        check(guard < 400, "match stuck")
        local side = m.turn
        local hand = m:hand(side)
        local eligible = m:eligible(side)
        if rules.order then check(#eligible == 1 and eligible[1] == 1, "Hierarchy: only the first card") end
        if rules.chaos then check(#eligible == 1 and eligible[1] <= #hand, "Frenzy: exactly one card") end
        local k = eligible[math.random(#eligible)]
        -- A card that isn't allowed is refused.
        if #eligible == 1 and #hand > 1 then
            local other = k == 1 and 2 or 1
            check(m:place(side, other, Board.empties(m.board)[1]) == nil, "a card that isn't required is refused")
        end
        local empties = Board.empties(m.board)
        local cell = empties[math.random(#empties)]
        local firstCard = #hand == 5 or (#hand - 1 == 4)
        local wasRound = m.suddenDeathRounds
        local flips = m:playFull(side, k, cell)
        check(flips, "legal move refused")
        placed[side] = placed[side] + 1
        if rules.bombShelter and m.suddenDeathRounds == wasRound and m.state == "playing" and #hand == 4 and not Board.isFull(m.board) then
            check(select(5, Board.cell(m.board, cell)), "Capped Brood: the first card goes down face down")
        end
        check(totalCards(m) == 10, "cards are never lost or duplicated")
    end
    check(m.state == "over", "match should end")
    local p, o = m:scores()
    check(p + o == 10, "scores add up to 10")
    for cell = 1, 9 do check(not select(5, Board.cell(m.board, cell)), "no face-down cards at the end") end
    if m.outcome == "tie" then check(not rules.suddenDeath, "a draw under Swarm to the Death restarts instead") end
    return m
end

local suddenDeaths = 0
for _, r in ipairs(Rules.ALL) do
    local suits = (r == "ascension" or r == "descension") and { S = true } or {}
    for _ = 1, 40 do
        local m = playLogicMatch({ r }, suits)
        suddenDeaths = suddenDeaths + m.suddenDeathRounds
    end
end
check(suddenDeaths > 0, "never saw Swarm to the Death restart a draw")
-- Random rule combinations, as Killer Bee rolls them.
for _ = 1, 300 do
    local list, suits = Rules.rollOnce({ forceNormalMode = false, selectedRules = {}, bannedRules = {} }, "ultraHard")
    playLogicMatch(list, suits)
end

-- The computer obeys Hierarchy/Frenzy and only sees cards an Open rule shows.
do
    local m = Match.new({ playerDeck = randomDeck(), opponentDeck = randomDeck(), difficulty = "hard",
                          ruleList = { "chaos" }, playerStarts = false })
    local req = m:aiRequest()
    check(#req.hands == 1 and req.hands[1] == m:mandated(OPPONENT), "AI gets only the Frenzy card")
    check(#req.playerDeck == 0 and req.unknown == 5, "AI can't see your hand without an Open rule")
    local h = Match.computeAIMove(req)
    check(h == req.hands[1], "AI plays the required card")
    local open = Match.new({ playerDeck = randomDeck(), opponentDeck = randomDeck(), difficulty = "hard",
                             ruleList = { "allOpen" }, playerStarts = false })
    local r2 = open:aiRequest()
    check(#r2.playerDeck == 5 and r2.unknown == 0, "Clear Skies: the AI sees your whole hand")
end

---------------------------------------------------------------------------
-- Through the window: each rule, picked on the Rules screen
---------------------------------------------------------------------------
local UI, T = ns.UI, ns.UI._test
SlashCmdList.HONEYCOMB("")
local opts = HoneycombDB.options

-- The Rules screen: OK saves, Cancel discards.
do
    T.openRules()
    local P = ns.RulesPanel._test
    P.diffButtons[3]:GetScript("OnClick")()                  -- Queen Bee
    for _, row in ipairs(P.rows) do
        if row.id == "same" or row.id == "plus" then row.play:GetScript("OnClick")() end
    end
    P.cancel:GetScript("OnClick")()
    check(opts.difficulty == "medium" and next(opts.selectedRules) == nil, "Cancel keeps the old options")
    T.openRules()
    P.diffButtons[3]:GetScript("OnClick")()
    for _, row in ipairs(P.rows) do
        if row.id == "same" or row.id == "plus" then row.play:GetScript("OnClick")() end
    end
    P.ok:GetScript("OnClick")()
    check(opts.difficulty == "hard" and opts.selectedRules.same and opts.selectedRules.plus, "OK saves the options")
    check(T.getRulesBar():find(L.ruleNames.same, 1, true), "the rules bar shows the picked rules before the match")
    T.openRules()
    for _, row in ipairs(P.rows) do row.ban:GetScript("OnClick")() end
    check(P.warning:IsShown(), "silly bee warning when banning everything")
    P.cancel:GetScript("OnClick")()
end

local function playUIMatch(maxSteps)
    UI.newMatch()
    local m = UI.match
    local steps = 0
    while m.state ~= "over" do
        steps = steps + 1
        check(steps < (maxSteps or 3000), "UI match stuck")
        if m == UI.match and m:isPlayerTurn() and not T.isBusy() and m.state == "playing" then
            local k = m:mandated(PLAYER) or math.random(#m.playerHand)
            local empties = Board.empties(m.board)
            if T.playerCards[k].back:IsShown() then
                W.advance(0.25)
            else
                local mandated = m:mandated(PLAYER)
                if mandated then check(T.playerCards[mandated].thickRing:IsShown(), "required card has the thick border") end
                T.onHandClick(k)
                T.onCellClick(empties[math.random(#empties)])
            end
        else
            W.advance(0.25)
        end
        if UI.match ~= m then m = UI.match end
    end
    return m
end

local Banner = ns.Banner
local sawSuddenDeathBanner, sawSwarmBanner = false, false
for _, r in ipairs(Rules.ALL) do
    opts.difficulty = "medium"
    opts.forceNormalMode = false
    opts.selectedRules = { [r] = true }
    opts.bannedRules = {}
    for _ = 1, 4 do
        local before = #Banner.shownTexts
        local m = playUIMatch()
        check(m.ruleList[1] == r, "the picked rule is active")
        for k = before + 1, #Banner.shownTexts do
            local t = Banner.shownTexts[k]
            if t == L.ruleNames.suddenDeath .. "!" then sawSuddenDeathBanner = true end
            for _, phrase in ipairs(L.swarmRevealPlayer) do if t == phrase then sawSwarmBanner = true end end
            for _, f in ipairs(L.swarmRevealOpponentFmt) do if t == f:format(L.difficultyNames.medium) then sawSwarmBanner = true end end
        end
    end
end
check(sawSwarmBanner, "Capped Brood reveal banner never shown")

-- Swarm to the Death through the window: play until a draw restarts the match.
opts.selectedRules = { suddenDeath = true }
for _ = 1, 80 do
    if sawSuddenDeathBanner then break end
    local before = #Banner.shownTexts
    local m = playUIMatch()
    for k = before + 1, #Banner.shownTexts do
        if Banner.shownTexts[k] == L.ruleNames.suddenDeath .. "!" then sawSuddenDeathBanner = true end
    end
    if sawSuddenDeathBanner then
        check(m.suddenDeathRounds > 0, "the match restarted")
        local p, o = m:scores()
        check(p + o == 10 and p ~= o, "the restarted match ends with a winner")
    end
end
check(sawSuddenDeathBanner, "never saw Swarm to the Death in the window")

-- Clear Skies: after the deal the opponent's cards are face up.
opts.selectedRules = { allOpen = true }
UI.newMatch()
W.advance(4.5)
local faceUp = 0
for k = 1, 5 do if not T.opponentCards[k].back:IsShown() then faceUp = faceUp + 1 end end
check(faceUp == #UI.match.opponentHand, "Clear Skies shows the opponent's cards")

-- The other difficulties, with roulette rules.
opts.selectedRules = {}
for _, d in ipairs({ "easy", "hard", "ultraHard" }) do
    opts.difficulty = d
    for _ = 1, 2 do
        local m = playUIMatch(6000)
        check(m.difficulty == d, "difficulty used")
    end
end

print(("Rules tests passed (%d checks; %d Swarm to the Death restarts in logic tests; Sudden Death banner seen in window: %s)")
    :format(checks, suddenDeaths, tostring(sawSuddenDeathBanner)))
W.checkCalls()   -- no new unmodelled WoW calls (review 2, #9)
print("RULES SMOKE TEST PASSED")
