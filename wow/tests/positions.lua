-- Fixed AI timing positions for the offline benchmark (wow/tests/bench.lua). They were
-- also used by the in-game timing spike (removed in stage 2), so the numbers in the
-- feasibility report refer to these exact positions.
--
-- "opening": empty board, the computer to move. Swift's comments name this the
-- slowest position there is, measured with All Open + Same + Plus.
-- "second": the same match after the player's first card (in the center).
-- All Open means the computer sees the player's whole hand (no unknown cards).

local _, ns = ...
local Board = ns.Board
local P = {}
ns.Positions = P

local function card(id, t, r, b, l, suit)
    return { id = id, stats = { t, r, b, l }, suit = suit }
end

P.rules = { same = true, plus = true }

local function aiHand()
    return {
        card(1, 7, 8, 1, 6, "S"),
        card(2, 6, 4, 8, 7, "H"),
        card(3, 9, 2, 6, 7, "D"),
        card(4, 5, 8, 7, 3, "C"),
        card(5, 8, 7, 3, 6, "S"),
    }
end

local function playerHand()
    return {
        card(6, 7, 3, 8, 6, "H"),
        card(7, 6, 7, 5, 7, "D"),
        card(8, 2, 9, 7, 6, "C"),
        card(9, 8, 5, 6, 4, "S"),
        card(10, 4, 7, 8, 5, "H"),
    }
end

P.names = { "opening", "second" }

-- Root scores from the offline run (wow/tests/bench.lua). The score doesn't depend on
-- speed or frame splitting, so the in-game test flags any mismatch as a bug.
P.expected = {
    ["opening/ultra/2"] = -10, ["opening/ultra/3"] = 31, ["opening/ultra/4"] = -20,
    ["opening/ultra/5"] = 28, ["opening/ultra/6"] = -21,
    ["opening/hint/2"] = -20, ["opening/hint/3"] = 16, ["opening/hint/4"] = -22,
    ["opening/hint/5"] = 27, ["opening/hint/6"] = -22,
    ["second/ultra/2"] = -13, ["second/ultra/3"] = 26, ["second/ultra/4"] = -14,
    ["second/ultra/5"] = 23, ["second/ultra/6"] = -10,
    ["second/hint/2"] = -14, ["second/hint/3"] = 23, ["second/hint/4"] = -17,
    ["second/hint/5"] = 21, ["second/hint/6"] = -19,
}

-- Returns board, computer hand, player hand, rules.
function P.build(name)
    local b = Board.new({})
    local ai, pl = aiHand(), playerHand()
    if name == "second" then
        Board.place(b, 5, pl[1], Board.PLAYER, P.rules)
        table.remove(pl, 1)
    end
    return b, ai, pl, P.rules
end

-- Runs one timed search on a position. `kind` is "ultra" (computer's move, Fallen Ace
-- weighed) or "hint" (the player's best move). Returns the score.
function P.search(name, kind, plies)
    local AI = ns.AI
    local b, ai, pl, rules = P.build(name)
    local empties = Board.empties(b)
    if kind == "hint" then
        local hands = {}
        for k = 1, #pl do hands[k] = k end
        return (AI.minimaxSearch(AI.mirrored(b), pl, ai, 0, hands, empties, rules, plies, true))
    end
    local hands = {}
    for k = 1, #ai do hands[k] = k end
    return (AI.minimaxSearch(b, ai, pl, 0, hands, empties, rules, plies, true))
end
