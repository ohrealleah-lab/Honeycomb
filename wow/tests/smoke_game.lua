-- Loads the whole addon in a fake WoW and plays matches through the UI's own click and
-- drag handlers. Run from the wow/ folder:  luajit tests/smoke_game.lua
package.path = "tests/?.lua;" .. package.path
local W = require("fakewow")
W.install()
math.randomseed(7)

local ns = W.loadAddon()
local Board, L = ns.Board, ns.L
W.fire("ADDON_LOADED", "Honeycomb")

-- First run: starter deck of three 1-star and two 2-star cards in slot 1, "Default".
local deck = HoneycombDB.decks[1]
assert(deck.name == "Default" and #deck.cardIds == 5, "starter deck missing")
local stars = {}
for _, id in ipairs(deck.cardIds) do
    local c = ns.Cards.byId(id)
    stars[c.stars] = (stars[c.stars] or 0) + 1
end
assert(stars[1] == 3 and stars[2] == 2, "starter deck should be three 1-star + two 2-star")
assert(#ns.CARDS == 552, "card pool should have 552 cards")

-- Defaults: Honey Bee, roulette. The first part of this test plays plain matches.
local opts = HoneycombDB.options
assert(opts.difficulty == "medium" and not opts.forceNormalMode, "default options")
opts.forceNormalMode = true

-- /honeycomb (or /hcb) opens the window; Escape can close it.
assert(SLASH_HONEYCOMB1 == "/honeycomb" and SLASH_HONEYCOMB2 == "/hcb", "both slash commands")
SlashCmdList.HONEYCOMB("")
assert(HoneycombFrame:IsShown(), "/honeycomb should open the window")
local escapable = false
for _, name in ipairs(UISpecialFrames) do if name == "HoneycombFrame" then escapable = true end end
assert(escapable, "Escape should close the window")

local T = ns.UI._test
assert(T.getStatus() == L.pressStart and T.getButtonText() == L.startMatch, "setup screen text")

local Sound = ns.Sound
local function countSound(name)
    local n = 0
    for _, s in ipairs(Sound.played) do if s == name then n = n + 1 end end
    return n
end

local results, opponentDelayChecked, captureChecked = {}, false, false
for matchNo = 1, 30 do
    local shuffles = countSound("shuffle")
    ns.UI.newMatch()
    local m = ns.UI.match
    assert(countSound("shuffle") == shuffles + 1, "a new match should play the shuffle sound")
    assert(T.getButtonText() == L.toolbarQuitMatch, "during a match the main button is Quit Match")
    -- The deal: your cards start face down and can't be played until they turn over.
    assert(T.playerCards[5].back:IsShown(), "cards should start face down")
    if m:isPlayerTurn() then
        T.onHandClick(5)
        assert(not T.playerCards[5].ring:IsShown(), "a face-down card can't be selected")
    end
    W.advance(2.0)
    assert(not T.playerCards[5].back:IsShown(), "all 5 cards should be face up after the deal")
    local guard = 0
    while m.state == "playing" do
        guard = guard + 1
        assert(guard < 2000, "match stuck")
        if m:isPlayerTurn() then
            W.advance(0.3)   -- let the opponent's capture flips finish, as a person would
            local k = math.random(#m.playerHand)
            local empties = Board.empties(m.board)
            local cell = empties[math.random(#empties)]
            local handBefore = #m.playerHand
            local snaps = countSound("snap")
            local pops = T.cells[cell].card.popAnim._plays or 0
            local boardBefore = {}
            for i = 1, 9 do boardBefore[i] = select(2, Board.cell(m.board, i)) end
            if matchNo % 2 == 0 then
                -- Click a card, then a cell.
                T.onHandClick(k)
                assert(T.playerCards[k].ring:IsShown(), "clicked card should be highlighted")
                T.onCellClick(cell)
            else
                -- Drag a card onto a cell.
                T.onDragStart(k)
                T.cells[cell]._mouseOver = true
                T.onDragStop()
                T.cells[cell]._mouseOver = false
                W.advance(1 / 60)
            end
            assert(Board.cell(m.board, cell), "card should be on the board")
            assert(#m.playerHand == handBefore - 1, "card should leave the hand")
            assert(T.cells[cell].card:IsShown(), "board cell should show the card")
            -- Captures: the placed card pops at once; the captured cards keep their old
            -- color through Honey Mode's 0.5 s gold highlight (and any banner's 1.44 s),
            -- then flip, changing color at the flip's midpoint; the snap sounds then.
            local captured = {}
            for i = 1, 9 do
                if i ~= cell and boardBefore[i] and boardBefore[i] ~= select(2, Board.cell(m.board, i)) then
                    captured[#captured + 1] = i
                end
            end
            local c = #captured > 0 and T.cells[captured[1]].card
            if c then
                assert((T.cells[cell].card.popAnim._plays or 0) == pops + 1, "the capturing card should pop")
                assert(c.owner == ns.Board.OPPONENT, "captured card keeps its color during the pause")
                assert(T.heldOwners() ~= nil, "captures are held back for the highlight")
            end
            local waited = 0
            while countSound("snap") == snaps and waited < 3 do W.advance(0.05); waited = waited + 0.05 end
            assert(countSound("snap") == snaps + 1, "a placed card should snap")
            if c then
                assert(waited >= 0.45, "Honey Mode holds the captures at least 0.5 s")
                -- While it turns, the numbers and suit are faded out (WoW smears text
                -- that's squeezed sideways); they're back once it's flat again.
                assert(c.nums[1]:GetAlpha() == 0 and c.suit:GetAlpha() == 0, "details fade out during the flip")
                W.advance(0.25)
                assert(c.owner == ns.Board.PLAYER, "captured card should show its new owner after the flip")
                W.advance(0.25)
                assert(c.nums[1]:GetAlpha() == 1 and c.suit:GetAlpha() == 1 and not c.flipping,
                    "details come back after the flip")
                captureChecked = true
            end
            if m.state == "playing" and not opponentDelayChecked then
                -- The app pauses 2.5 s before the opponent moves.
                W.advance(2.0)
                assert(not m:isPlayerTurn(), "opponent moved before the 2.5 s pause")
                opponentDelayChecked = true
            end
        else
            W.advance(0.5)
        end
    end
    assert(m.outcome, "match should have a result")
    local p, o = m:scores()
    assert(p + o == 10, "scores should add up to 10")
    local expected = m.outcome == "win" and L.youWin or (m.outcome == "loss" and L.youLose or L.tie)
    assert(T.getStatus() == expected, "status should show the result")
    results[m.outcome] = (results[m.outcome] or 0) + 1
end
assert(opponentDelayChecked, "never checked the opponent delay")
assert(captureChecked, "never saw a capture")
assert(countSound("victory") == (results.win or 0), "each win should play the victory sound once")
local victoriesBefore = countSound("victory")

-- A strong deck (five 5-star cards) and the hint search's moves should win, with the
-- victory sound.
local strong = {}
for _, c in ipairs(ns.CARDS) do if c.stars == 5 and #strong < 5 then strong[#strong + 1] = c.id end end
local savedDeck = HoneycombDB.decks[1].cardIds
HoneycombDB.decks[1].cardIds = strong
local strongWins = 0
for _ = 1, 4 do
    ns.UI.newMatch()
    local sm = ns.UI.match
    W.advance(2.0)
    while sm.state == "playing" do
        if sm:isPlayerTurn() then
            W.advance(0.3)
            local hands = {}
            for k = 1, #sm.playerHand do hands[k] = k end
            local handData = {}
            for i, c in ipairs(sm.playerHand) do handData[i] = c.data end
            local k, cell = ns.AI.computeHint(sm.board, handData, {}, #sm.opponentHand, hands,
                Board.empties(sm.board), sm.rules, 3)
            T.onHandClick(k)
            T.onCellClick(cell)
        else
            W.advance(0.5)
        end
    end
    if sm.outcome == "win" then
        strongWins = strongWins + 1
        assert(T.getStatus() == L.youWin)
    end
end
HoneycombDB.decks[1].cardIds = savedDeck
assert(strongWins > 0, "a five 5-star deck should win sometimes")
assert(countSound("victory") == victoriesBefore + strongWins, "each win should play the victory sound once")

-- Starting a new match while the opponent is thinking cancels its move.
ns.UI.newMatch()
while ns.UI.match:isPlayerTurn() do ns.UI.newMatch() end
local m1 = ns.UI.match
ns.UI.newMatch()
W.advance(3)
assert(m1.state == "playing" and #m1.opponentHand == 5, "the old match's opponent must not move")

-- Dropping a dragged card outside the board leaves it in the hand.
local m = ns.UI.match
W.advance(2.0)
while not m:isPlayerTurn() do W.advance(0.5) end
local before = #m.playerHand
T.onDragStart(1)
T.onDragStop()
assert(#m.playerHand == before, "dropping off the board should not play the card")

-- WoW's addon menu button toggles the window.
Honeycomb_OnAddonCompartmentClick()
assert(not HoneycombFrame:IsShown(), "addon menu should close the window")
Honeycomb_OnAddonCompartmentClick()
assert(HoneycombFrame:IsShown(), "addon menu should open the window")

print(("Played 30 matches against Honey Bee: %d wins, %d losses, %d ties (random moves)")
    :format(results.win or 0, results.loss or 0, results.tie or 0))
W.checkCalls()   -- no new unmodelled WoW calls (review 2, #9)
print("GAME SMOKE TEST PASSED")
