-- Honeycomb computer opponent: Lua 5.1 port of shared/Honeycomb/Models/HoneycombAI.swift.
-- wow/tests/run_vectors.lua checks it against the shared AI vectors (Medium's moves and
-- the Hard / Ultra Hard / Hint root scores).
--
-- Decks are arrays of card data; hand indices and cells are 1-based.
-- The "opponent" is the computer (maximizing side); the "player" is the human.
--
-- WoW runs addon code on the frame that draws the game, so the deep searches can be
-- run inside a coroutine: set AI.slice = { budgetMs = 8, clock = <ms clock> } and the
-- search yields whenever it has used its budget for this frame (see Spike.lua).

local _, ns = ...
local Board = ns.Board
local AI = {}
ns.AI = AI

local PLAYER, OPPONENT = Board.PLAYER, Board.OPPONENT
local W, DATA, OWNER, ORIG, FD = Board.W, Board.DATA, Board.OWNER, Board.ORIG, Board.FD
local NEIGHBOR, OPP = Board.NEIGHBOR, Board.OPP
local stat, suitCount = Board.statOf, Board.suitCount
local place, copy = Board.place, Board.copy
local NEG, POS = -math.huge, math.huge
local TERMINAL = 1000   -- dominates any heuristic score (roughly +-135 at most)

-- Search depths ("plies" = single moves looked ahead). WoW's Lua is ~3x slower than the
-- app, so by Leah's decision (2026-11-23) WoW trims both deep difficulties by one move:
-- Hard 4 (app: 5), Ultra Hard 5 on every move (app: 6, 5 on the opening). The hint
-- stays at the app's 5, the same as Ultra Hard.
AI.HARD_PLIES = 4
AI.ULTRA_PLIES = 5
AI.HINT_PLIES = 5

-- The app's depths, used only by the shared test vectors (which are generated on Mac).
AI.APP_HARD_PLIES = 5
AI.APP_ULTRA_PLIES = 6

-- Random source; replaced in game if needed. Returns 1..n.
AI.random = function(n) return math.random(n) end

---------------------------------------------------------------------------
-- Frame slicing and instrumentation
---------------------------------------------------------------------------
AI.slice = nil          -- { budgetMs = number, clock = function() -> ms }
AI.nodes = 0            -- minimax nodes visited (for timing reports)
local sliceStart = 0

function AI.beginSlice()
    if AI.slice then sliceStart = AI.slice.clock() end
end

local function yieldCheck()
    local n = AI.nodes + 1
    AI.nodes = n
    local s = AI.slice
    -- Checked every 4 positions: each one can simulate up to 45 placements, so checking
    -- less often lets a frame overrun its budget.
    if s and n % 4 == 0 then
        local now = s.clock()
        if now - sliceStart >= s.budgetMs and coroutine.running() then
            coroutine.yield()
            sliceStart = s.clock()
        end
    end
end

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
local function without(deck, h)
    local r, n = {}, 0
    for k = 1, #deck do
        if k ~= h then n = n + 1; r[n] = deck[k] end
    end
    return r
end

local function range(n)
    local r = {}
    for k = 1, n do r[k] = k end
    return r
end

local function clamp(v)
    if v > 10 then return 10 elseif v < 1 then return 1 end
    return v
end

-- Every (hand, cell) candidate for `owner`, simulated once and sorted by immediate
-- captures (strongest first, original order on ties) so alpha-beta prunes sooner.
local function orderedCandidates(deck, hands, empties, b, owner, rules)
    local list, n = {}, 0
    for _, h in ipairs(hands) do
        local d = deck[h]
        for _, cell in ipairs(empties) do
            local sim = copy(b)
            local caps = #place(sim, cell, d, owner, rules)
            n = n + 1
            list[n] = { h = h, cell = cell, caps = caps, board = sim, order = n }
        end
    end
    table.sort(list, function(x, y)
        if x.caps ~= y.caps then return x.caps > y.caps end
        return x.order < y.order
    end)
    return list
end
AI.orderedCandidates = orderedCandidates

---------------------------------------------------------------------------
-- Evaluation
---------------------------------------------------------------------------

-- How safe one exposed stat is, centered on 0 (see Swift for the full reasoning).
function AI.exposureValue(s, reverse, fallenAce)
    local strength = reverse and (11 - s) or s
    local v = strength - 5
    if fallenAce and s == (reverse and 1 or 10) then v = v - 3 end   -- toppled by an Ace
    if fallenAce and s == (reverse and 10 or 1) then v = v + 3 end   -- immune to the 10
    return v
end
local exposureValue = AI.exposureValue

-- Same/Plus chain-capture potential around each empty cell.
function AI.comboPotential(b, oppDeck, plDeck, rules)
    local same, plus = rules.same, rules.plus
    if not same and not plus then return 0 end
    local c, ad = b.c, b.ad
    local asc, desc = rules.ascension, rules.descension
    local score = 0
    local nDir, nOwner, nStat, sums = {}, {}, {}, {}
    for e = 1, 9 do
        if not c[(e - 1) * W + DATA] then
            local k = 0
            local nbrs = NEIGHBOR[e]
            for dir = 1, 4 do
                local nb = nbrs[dir]
                if nb then
                    local base = (nb - 1) * W
                    if c[base + DATA] and not c[base + FD] then
                        k = k + 1
                        nDir[k], nOwner[k], nStat[k] = dir, c[base + OWNER], stat(c, nb, OPP[dir])
                    end
                end
            end
            if k >= 2 then
                for pass = 1, 2 do
                    local target = pass == 1 and PLAYER or OPPONENT
                    local deck = target == PLAYER and oppDeck or plDeck
                    local hasSame, hasPlus = false, false
                    for _, cd in ipairs(deck) do
                        local mod = 0
                        if ad[cd.suit] then
                            local count = suitCount(c, cd.suit) + 1
                            if asc then mod = count elseif desc then mod = -count end
                        end
                        if same then
                            local matches, hit = 0, false
                            for j = 1, k do
                                if clamp(cd.stats[nDir[j]] + mod) == nStat[j] then
                                    matches = matches + 1
                                    if nOwner[j] == target then hit = true end
                                end
                            end
                            if matches >= 2 and hit then hasSame = true end
                        end
                        if plus then
                            for j = 1, k do sums[j] = clamp(cd.stats[nDir[j]] + mod) + nStat[j] end
                            for j = 1, k do
                                local count, hit = 0, false
                                for m = 1, k do
                                    if sums[m] == sums[j] then
                                        count = count + 1
                                        if nOwner[m] == target then hit = true end
                                    end
                                end
                                if count >= 2 and hit then hasPlus = true end
                            end
                        end
                        if hasSame and hasPlus then break end
                    end
                    if hasSame or hasPlus then
                        local w = (hasSame and 6 or 0) + (hasPlus and 3 or 0)
                        if target == PLAYER then score = score + w else score = score - w end
                    end
                end
            end
        end
    end
    return score
end
local comboPotential = AI.comboPotential

-- Positional heuristic, positive in the computer's favor.
function AI.positionalEvaluation(b, oppDeck, plDeck, rules, weighAce)
    local reverse = rules.reverse and true or false
    local ace = (weighAce and rules.fallenAce) and true or false
    local c = b.c
    local score = 0
    for i = 1, 9 do
        local base = (i - 1) * W
        if c[base + DATA] and not (c[base + FD] and c[base + ORIG] == PLAYER) then
            local cs = 10
            local nbrs = NEIGHBOR[i]
            for dir = 1, 4 do
                local nb = nbrs[dir]
                if nb and not c[(nb - 1) * W + DATA] then
                    cs = cs + exposureValue(stat(c, i, dir), reverse, ace)
                end
            end
            if c[base + OWNER] == OPPONENT then score = score + cs else score = score - cs end
        end
    end
    return score + comboPotential(b, oppDeck, plDeck, rules)
end
local positionalEvaluation = AI.positionalEvaluation

---------------------------------------------------------------------------
-- Search
---------------------------------------------------------------------------
local EXACT, LOWER, UPPER = 1, 2, 3

local function sortedIds(deck)
    local ids = {}
    for k = 1, #deck do ids[k] = deck[k].id end
    table.sort(ids)
    return table.concat(ids, ",")
end

-- Transposition-table key: cell contents + side to move + depth + both remaining hands.
local function ttKey(b, maxOpp, depth, oppDeck, plDeck)
    local c, parts = b.c, {}
    for i = 1, 9 do
        local base = (i - 1) * W
        local d = c[base + DATA]
        if d then
            parts[i] = d.id * 4 + (c[base + OWNER] == OPPONENT and 2 or 0) + (c[base + FD] and 1 or 0)
        else
            parts[i] = "_"
        end
    end
    return table.concat(parts, ",") .. (maxOpp and "|M|" or "|m|") .. depth
        .. "|" .. sortedIds(oppDeck) .. "|" .. sortedIds(plDeck)
end

local function minimaxScore(b, oppDeck, plDeck, unknown, maxOpp, depth, alpha, beta, rules, weighAce, tt)
    yieldCheck()
    local key = ttKey(b, maxOpp, depth, oppDeck, plDeck)
    local e = tt[key]
    if e then
        if e.flag == EXACT then return e.v end
        if e.flag == LOWER and e.v >= beta then return e.v end
        if e.flag == UPPER and e.v <= alpha then return e.v end
    end
    local originalAlpha = alpha

    -- Decided match: score by final margin (board cells + cards still in hand).
    if Board.isFull(b) then
        local margin = (Board.score(b, OPPONENT) + #oppDeck) - (Board.score(b, PLAYER) + #plDeck + unknown)
        return margin * TERMINAL
    end

    local empties = Board.empties(b)
    local active = maxOpp and oppDeck or plDeck

    -- The player still holds cards we haven't seen: score here instead of cheating.
    if not maxOpp and unknown > 0 then
        return positionalEvaluation(b, oppDeck, plDeck, rules, weighAce)
    end
    if depth <= 0 or #empties == 0 or #active == 0 then
        return positionalEvaluation(b, oppDeck, plDeck, rules, weighAce)
    end

    local owner = maxOpp and OPPONENT or PLAYER
    local cands = orderedCandidates(active, range(#active), empties, b, owner, rules)
    local best
    if maxOpp then
        best = NEG
        for _, cand in ipairs(cands) do
            local score = minimaxScore(cand.board, without(oppDeck, cand.h), plDeck, unknown,
                false, depth - 1, alpha, beta, rules, weighAce, tt)
            if score > best then best = score end
            if best > alpha then alpha = best end
            if beta <= alpha then break end
        end
    else
        best = POS
        for _, cand in ipairs(cands) do
            local score = minimaxScore(cand.board, oppDeck, without(plDeck, cand.h), unknown,
                true, depth - 1, alpha, beta, rules, weighAce, tt)
            if score < best then best = score end
            if best < beta then beta = best end
            if beta <= alpha then break end
        end
    end

    local flag
    if best <= originalAlpha then flag = UPPER
    elseif best >= beta then flag = LOWER
    else flag = EXACT end
    tt[key] = { v = best, flag = flag }
    return best
end
AI.minimaxScore = minimaxScore

-- Root of the deep search: the best score plus every move that reaches it
-- ({h, cell, caps} entries). The root score is exact whatever the move order.
function AI.minimaxSearch(b, oppDeck, plDeck, unknown, hands, empties, rules, plies, weighAce)
    if #empties == 0 or #hands == 0 then return NEG, {} end
    local bestScore, bestMoves, alpha = NEG, {}, NEG
    local tt = {}
    local cands = orderedCandidates(oppDeck, hands, empties, b, OPPONENT, rules)
    for _, cand in ipairs(cands) do
        local score = minimaxScore(cand.board, without(oppDeck, cand.h), plDeck, unknown or 0,
            false, plies - 1, alpha, POS, rules, weighAce, tt)
        if score > bestScore then
            bestScore = score
            bestMoves = { { h = cand.h, cell = cand.cell, caps = cand.caps } }
            if bestScore > alpha then alpha = bestScore end
        elseif score == bestScore then
            bestMoves[#bestMoves + 1] = { h = cand.h, cell = cand.cell, caps = cand.caps }
        end
    end
    return bestScore, bestMoves
end

-- Picks among tied best moves: most immediate captures first, then at random.
function AI.minimaxMove(...)
    local _, moves = AI.minimaxSearch(...)
    if #moves == 0 then return nil end
    local maxCaps = 0
    for _, m in ipairs(moves) do if m.caps > maxCaps then maxCaps = m.caps end end
    local top = {}
    for _, m in ipairs(moves) do if m.caps == maxCaps then top[#top + 1] = m end end
    local pick = top[AI.random(#top)]
    return pick.h, pick.cell
end

-- Medium's greedy 1-move search: best immediate capture count and every move reaching it.
function AI.greedySearch(b, oppDeck, hands, empties, rules)
    if #empties == 0 or #hands == 0 then return -1, {} end
    local bestScore, bestMoves = -1, {}
    for _, h in ipairs(hands) do
        for _, cell in ipairs(empties) do
            local sim = copy(b)
            local score = #place(sim, cell, oppDeck[h], OPPONENT, rules)
            if score > bestScore then
                bestScore, bestMoves = score, { { h = h, cell = cell } }
            elseif score == bestScore then
                bestMoves[#bestMoves + 1] = { h = h, cell = cell }
            end
        end
    end
    return bestScore, bestMoves
end

function AI.greedyMove(b, oppDeck, hands, empties, rules)
    local _, moves = AI.greedySearch(b, oppDeck, hands, empties, rules)
    if #moves == 0 then return nil end
    local m = moves[AI.random(#moves)]
    return m.h, m.cell
end

function AI.randomMove(hands, empties)
    if #hands == 0 or #empties == 0 then return nil end
    return hands[AI.random(#hands)], empties[AI.random(#empties)]
end

local GENERIC = { id = -1, stats = { 6, 6, 6, 6 }, suit = "-" }

-- difficulty: "easy" | "medium" | "hard" | "ultraHard". Returns handIndex, cell.
-- `ultraPlies` overrides Ultra Hard's depth (nil = AI.ULTRA_PLIES).
function AI.computeMove(difficulty, b, oppDeck, plDeck, unknown, hands, empties, rules, ultraPlies)
    local simPlayer = plDeck
    if unknown and unknown > 0 then
        simPlayer = {}
        for k = 1, #plDeck do simPlayer[k] = plDeck[k] end
        for _ = 1, unknown do simPlayer[#simPlayer + 1] = GENERIC end
    end
    if difficulty == "easy" then
        if AI.random(2) == 1 then return AI.greedyMove(b, oppDeck, hands, empties, rules) end
        return AI.randomMove(hands, empties)
    elseif difficulty == "medium" then
        return AI.greedyMove(b, oppDeck, hands, empties, rules)
    elseif difficulty == "hard" then
        return AI.minimaxMove(b, oppDeck, simPlayer, 0, hands, empties, rules, AI.HARD_PLIES, false)
    else
        local plies = ultraPlies or AI.ULTRA_PLIES
        return AI.minimaxMove(b, oppDeck, simPlayer, 0, hands, empties, rules, plies, true)
    end
end

-- Mirror owners (and true owners) so the same search finds the PLAYER's best move.
local function mirrored(b)
    local m = copy(b)
    local c = m.c
    for base = 0, 9 * W - 1, W do
        if c[base + DATA] then
            c[base + OWNER] = c[base + OWNER] == PLAYER and OPPONENT or PLAYER
            c[base + ORIG] = c[base + ORIG] == PLAYER and OPPONENT or PLAYER
        end
    end
    return m
end
AI.mirrored = mirrored

-- Hint: always Ultra Hard caliber, using only the opponent cards the player has seen.
function AI.computeHint(b, plDeck, oppDeck, unknownOpp, hands, empties, rules, plies)
    local simOpp = {}
    for k = 1, #oppDeck do simOpp[k] = oppDeck[k] end
    for _ = 1, (unknownOpp or 0) do simOpp[#simOpp + 1] = GENERIC end
    return AI.minimaxMove(mirrored(b), plDeck, simOpp, 0, hands, empties, rules, plies or AI.HINT_PLIES, true)
end

-- Root score of the hint search (for the shared AI vectors).
function AI.hintSearchScore(b, plDeck, oppDeck, hands, empties, rules)
    local score = AI.minimaxSearch(mirrored(b), plDeck, oppDeck, 0, hands, empties, rules, AI.HINT_PLIES, true)
    return score
end
