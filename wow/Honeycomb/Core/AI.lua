-- Honeycomb computer opponent: Lua 5.1 port of shared/Honeycomb/Models/HoneycombAI.swift.
-- wow/tests/run_vectors.lua checks it against the shared AI vectors (Medium's moves and
-- the Hard / Ultra Hard / Hint root scores).
--
-- Decks are arrays of card data; hand indices and cells are 1-based.
-- The "opponent" is the computer (maximizing side); the "player" is the human.
--
-- WoW runs addon code on the frame that draws the game, so the deep searches can be
-- run inside a coroutine: set AI.slice = { budgetMs = 8, clock = <ms clock> } and the
-- search yields whenever it has used its budget for this frame (see Game/AIRunner.lua).
--
-- Speed notes (WoW's Lua is ~3x slower than the offline test interpreter, and slow at
-- creating tables): inside a search, each side's remaining hand is a bitmask over its
-- starting hand instead of a new list per move; the transposition-table key is one
-- short string built by a single string.char call; candidate moves live in one flat
-- array; leaves skip the table lookup entirely (Swift never stores leaves anyway).
-- None of this changes a search result; the shared vectors prove it.

local _, ns = ...
local Board = ns.Board
local AI = {}
ns.AI = AI

local PLAYER, OPPONENT = Board.PLAYER, Board.OPPONENT
local W, DATA, OWNER, ORIG, MOD, FD = Board.W, Board.DATA, Board.OWNER, Board.ORIG, Board.MOD, Board.FD
local AD = Board.AD
local NEIGHBOR, OPP = Board.NEIGHBOR, Board.OPP
local suitCount, copy, placeCount, isFull = Board.suitCount, Board.copy, Board.placeCount, Board.isFull
local char, floor = string.char, math.floor
local NEG, POS = -math.huge, math.huge
local TERMINAL = 1000   -- dominates any heuristic score (roughly +-135 at most)

-- Search depths ("plies" = single moves looked ahead). WoW's Lua is ~3x slower than the
-- app, so by Leah's decision (2026-11-23) WoW trims both deep difficulties by one move:
-- Hard 4 (app: 5), Ultra Hard 5 on every move (app: 6, 5 on the opening). The hint
-- stays at the app's 5, the same as Ultra Hard.
AI.HARD_PLIES = 4
AI.ULTRA_PLIES = 5
AI.HINT_PLIES = 5

-- Thinking time per frame for the deep searches (Leah's decision, 2026-11-23): Ultra
-- Hard's slowest move waits ~3.3 s at 40+ fps on Retail. 25 ms saved only 0.3 s more
-- but dropped to ~29 fps.
AI.FRAME_BUDGET_MS = 16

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
-- Hand bitmasks: bit k (value POW2[k]) set = the k-th card of the starting hand is
-- still in hand. Up to 10 cards per side.
---------------------------------------------------------------------------
local MAX_HAND = 10
local POW2 = {}
for k = 1, MAX_HAND + 1 do POW2[k] = 2 ^ (k - 1) end
local POPCOUNT = { [0] = 0 }
for m = 1, POW2[MAX_HAND + 1] - 1 do POPCOUNT[m] = POPCOUNT[floor(m / 2)] + m % 2 end

local function has(mask, k)
    return mask % POW2[k + 1] >= POW2[k]
end

local function fullMask(n) return POW2[n + 1] - 1 end

---------------------------------------------------------------------------
-- Search context: everything fixed for one search, so the recursion passes one table.
---------------------------------------------------------------------------
local function newContext(b, oppDeck, plDeck, unknown, rules, weighAce)
    assert(#oppDeck <= MAX_HAND and #plDeck <= MAX_HAND, "hand too large for the AI")
    -- Small number per distinct card, for the table key (one byte per cell).
    local idx, n = {}, 0
    local function add(d)
        if d and not idx[d] then n = n + 1; idx[d] = n end
    end
    for base = 0, 8 * W, W do add(b[base + DATA]) end
    for k = 1, #oppDeck do add(oppDeck[k]) end
    for k = 1, #plDeck do add(plDeck[k]) end
    assert(n <= 60, "too many distinct cards for the AI key")
    local ace = (weighAce and rules.fallenAce) and true or false
    return {
        opp = oppDeck, nOpp = #oppDeck,
        pl = plDeck, nPl = #plDeck,
        unknown = unknown or 0,
        idx = idx, tt = {},
        rules = rules,
        reverse = rules.reverse and true or false,
        ace = ace,
        -- Fallen Ace weighting: the stat an Ace can topple, and the one it can't.
        aceVulnerable = rules.reverse and 1 or 10,
        aceProtected = rules.reverse and 10 or 1,
        same = rules.same and true or false,
        plus = rules.plus and true or false,
        asc = rules.ascension and true or false,
        desc = rules.descension and true or false,
    }
end

---------------------------------------------------------------------------
-- Evaluation
---------------------------------------------------------------------------

-- How safe one exposed stat is, centered on 0 (see Swift for the full reasoning).
function AI.exposureValue(s, reverse, fallenAce)
    local v = (reverse and (11 - s) or s) - 5
    if fallenAce and s == (reverse and 1 or 10) then v = v - 3 end   -- toppled by an Ace
    if fallenAce and s == (reverse and 10 or 1) then v = v + 3 end   -- immune to the 10
    return v
end

-- Scratch for comboPotential (never re-entered, so sharing is safe).
local cDir, cOwner, cStat, cSum = {}, {}, {}, {}
local oppStats, plStats = {}, {}

-- Fills `out` with the effective stats of every card still in hand: the printed stats,
-- or (under Pollination/Smoked Out, for an affected suit) the stats the card would
-- have if placed now, clamped to 1..10. Returns the count.
local function gatherStats(out, deck, mask, n, b, useMod, asc)
    local ad = b[AD]
    local c = 0
    for pos = 1, n do
        if mask % POW2[pos + 1] >= POW2[pos] then
            local cd = deck[pos]
            local st = cd.stats
            if useMod and ad[cd.suit] then
                local count = suitCount(b, cd.suit) + 1
                local mod = asc and count or -count
                local adj = {}
                for dir = 1, 4 do
                    local a = st[dir] + mod
                    if a > 10 then a = 10 elseif a < 1 then a = 1 end
                    adj[dir] = a
                end
                st = adj
            end
            c = c + 1
            out[c] = st
        end
    end
    return c
end

-- Same/Plus chain-capture potential around each empty cell.
local function comboPotential(ctx, b, oppMask, plMask)
    local same, plus = ctx.same, ctx.plus
    local useMod = (ctx.asc or ctx.desc) and next(b[AD]) ~= nil
    local nOppStats, nPlStats   -- gathered on the first empty cell that needs them
    local score = 0
    for e = 1, 9 do
        if not b[(e - 1) * W + DATA] then
            local k = 0
            local nbrs = NEIGHBOR[e]
            for dir = 1, 4 do
                local nb = nbrs[dir]
                if nb then
                    local base = (nb - 1) * W
                    local d = b[base + DATA]
                    if d and not b[base + FD] then
                        local s = d.stats[OPP[dir]] + b[base + MOD]
                        if s > 10 then s = 10 elseif s < 1 then s = 1 end
                        k = k + 1
                        cDir[k], cOwner[k], cStat[k] = dir, b[base + OWNER], s
                    end
                end
            end
            if k >= 2 then
                if not nOppStats then
                    nOppStats = gatherStats(oppStats, ctx.opp, oppMask, ctx.nOpp, b, useMod, ctx.asc)
                    nPlStats = gatherStats(plStats, ctx.pl, plMask, ctx.nPl, b, useMod, ctx.asc)
                end
                for pass = 1, 2 do
                    -- pass 1: can the computer's hand combo the player's cards? (+)
                    -- pass 2: can the player's hand combo the computer's cards? (-)
                    local target, stats, n
                    if pass == 1 then
                        target, stats, n = PLAYER, oppStats, nOppStats
                    else
                        target, stats, n = OPPONENT, plStats, nPlStats
                    end
                    -- A combo here only counts if it would capture a `target` card, so
                    -- with no target neighbor there's nothing to check.
                    local targetHere = false
                    for j = 1, k do if cOwner[j] == target then targetHere = true break end end
                    local hasSame, hasPlus = false, false
                    for ci = 1, targetHere and n or 0 do
                        local st = stats[ci]
                        if same and not hasSame then
                            local matches, hit = 0, false
                            for j = 1, k do
                                if st[cDir[j]] == cStat[j] then
                                    matches = matches + 1
                                    if cOwner[j] == target then hit = true end
                                end
                            end
                            if matches >= 2 and hit then hasSame = true end
                        end
                        if plus and not hasPlus then
                            -- A sum group of 2+ containing a target card = some target
                            -- neighbor shares its sum with another neighbor.
                            for j = 1, k do cSum[j] = st[cDir[j]] + cStat[j] end
                            for j = 1, k do
                                if cOwner[j] == target then
                                    local sj = cSum[j]
                                    for m = 1, k do
                                        if m ~= j and cSum[m] == sj then hasPlus = true break end
                                    end
                                    if hasPlus then break end
                                end
                            end
                        end
                        if (hasSame or not same) and (hasPlus or not plus) then break end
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

-- Positional heuristic, positive in the computer's favor.
local function evaluate(ctx, b, oppMask, plMask)
    local reverse, ace = ctx.reverse, ctx.ace
    local vulnerable, protected = ctx.aceVulnerable, ctx.aceProtected
    local score = 0
    for i = 1, 9 do
        local base = (i - 1) * W
        local d = b[base + DATA]
        if d and not (b[base + FD] and b[base + ORIG] == PLAYER) then
            local cs = 10
            local nbrs, st, mod = NEIGHBOR[i], d.stats, b[base + MOD]
            for dir = 1, 4 do
                local nb = nbrs[dir]
                if nb and not b[(nb - 1) * W + DATA] then
                    local s = st[dir] + mod
                    if s > 10 then s = 10 elseif s < 1 then s = 1 end
                    local v
                    if reverse then v = 6 - s else v = s - 5 end
                    if ace then
                        if s == vulnerable then v = v - 3 elseif s == protected then v = v + 3 end
                    end
                    cs = cs + v
                end
            end
            if b[base + OWNER] == OPPONENT then score = score + cs else score = score - cs end
        end
    end
    if ctx.same or ctx.plus then
        score = score + comboPotential(ctx, b, oppMask, plMask)
    end
    return score
end

-- Array-based wrappers (same signatures as Swift), for callers outside the search.
function AI.positionalEvaluation(b, oppDeck, plDeck, rules, weighAce)
    local ctx = newContext(b, oppDeck, plDeck, 0, rules, weighAce)
    return evaluate(ctx, b, fullMask(#oppDeck), fullMask(#plDeck))
end

function AI.comboPotential(b, oppDeck, plDeck, rules)
    local ctx = newContext(b, oppDeck, plDeck, 0, rules, false)
    if not (ctx.same or ctx.plus) then return 0 end
    return comboPotential(ctx, b, fullMask(#oppDeck), fullMask(#plDeck))
end

---------------------------------------------------------------------------
-- Search
---------------------------------------------------------------------------
local EXACT, LOWER, UPPER = 1, 2, 3

local function cellCode(b, base, idx)
    local d = b[base + DATA]
    if not d then return 0 end
    return idx[d] * 4 + (b[base + OWNER] == OPPONENT and 2 or 0) + (b[base + FD] and 1 or 0)
end

-- Transposition-table key: cell contents + both remaining hands + depth + side to move.
local function ttKey(ctx, b, oppMask, plMask, maxOpp, depth)
    local idx = ctx.idx
    return char(
        cellCode(b, 0, idx), cellCode(b, 5, idx), cellCode(b, 10, idx),
        cellCode(b, 15, idx), cellCode(b, 20, idx), cellCode(b, 25, idx),
        cellCode(b, 30, idx), cellCode(b, 35, idx), cellCode(b, 40, idx),
        oppMask % 256, floor(oppMask / 256), plMask % 256, floor(plMask / 256),
        depth, maxOpp and 1 or 0)
end

-- Every (hand card, empty cell) move for `owner`, each simulated once. Returns a flat
-- array (stride 4: hand position, cell, immediate captures, resulting board), an order
-- array (most captures first, original order on ties, so alpha-beta prunes sooner),
-- and the move count. `empties` is optional (default: scan the board).
local function candidates(ctx, b, deck, hands, nHands, owner, empties)
    local rules = ctx.rules
    local cand, n = {}, 0
    for hi = 1, nHands do
        local h = hands[hi]
        local d = deck[h]
        if empties then
            for ei = 1, #empties do
                local cell = empties[ei]
                local sim = copy(b)
                cand[n + 1], cand[n + 2], cand[n + 3], cand[n + 4] = h, cell, placeCount(sim, cell, d, owner, rules), sim
                n = n + 4
            end
        else
            for cell = 1, 9 do
                if not b[(cell - 1) * W + DATA] then
                    local sim = copy(b)
                    cand[n + 1], cand[n + 2], cand[n + 3], cand[n + 4] = h, cell, placeCount(sim, cell, d, owner, rules), sim
                    n = n + 4
                end
            end
        end
    end
    local count = n / 4
    -- Stable insertion sort by captures, descending (most moves capture 0, so it's quick).
    local ord = {}
    for k = 1, count do
        local caps = cand[k * 4 - 1]
        local j = k - 1
        while j >= 1 and cand[ord[j] * 4 - 1] < caps do
            ord[j + 1] = ord[j]
            j = j - 1
        end
        ord[j + 1] = k
    end
    return cand, ord, count
end

local function handsFromMask(mask, n)
    local hands, c = {}, 0
    for k = 1, n do
        if has(mask, k) then c = c + 1; hands[c] = k end
    end
    return hands, c
end

local function minimaxScore(ctx, b, oppMask, plMask, maxOpp, depth, alpha, beta)
    yieldCheck()

    -- Decided match: score by final margin (board cells + cards still in hand).
    if isFull(b) then
        local margin = (Board.score(b, OPPONENT) + POPCOUNT[oppMask])
            - (Board.score(b, PLAYER) + POPCOUNT[plMask] + ctx.unknown)
        return margin * TERMINAL
    end
    local activeMask = maxOpp and oppMask or plMask
    -- Leaves: no lookahead left, a side out of cards, or the player holding cards we
    -- haven't seen (score here instead of cheating). Swift never stores these in its
    -- table, so skipping the lookup changes nothing.
    if depth <= 0 or activeMask == 0 or (not maxOpp and ctx.unknown > 0) then
        return evaluate(ctx, b, oppMask, plMask)
    end

    local tt = ctx.tt
    local key = ttKey(ctx, b, oppMask, plMask, maxOpp, depth)
    local e = tt[key]
    if e then
        local v, flag = e[1], e[2]
        if flag == EXACT then return v end
        if flag == LOWER and v >= beta then return v end
        if flag == UPPER and v <= alpha then return v end
    end
    local originalAlpha = alpha

    local owner, deck, n
    if maxOpp then owner, deck, n = OPPONENT, ctx.opp, ctx.nOpp else owner, deck, n = PLAYER, ctx.pl, ctx.nPl end
    local hands, nHands = handsFromMask(activeMask, n)
    local cand, ord, count = candidates(ctx, b, deck, hands, nHands, owner, nil)

    local best
    if maxOpp then
        best = NEG
        for o = 1, count do
            local k = ord[o] * 4
            local score = minimaxScore(ctx, cand[k], oppMask - POW2[cand[k - 3]], plMask,
                false, depth - 1, alpha, beta)
            if score > best then best = score end
            if best > alpha then alpha = best end
            if beta <= alpha then break end
        end
    else
        best = POS
        for o = 1, count do
            local k = ord[o] * 4
            local score = minimaxScore(ctx, cand[k], oppMask, plMask - POW2[cand[k - 3]],
                true, depth - 1, alpha, beta)
            if score < best then best = score end
            if best < beta then beta = best end
            if beta <= alpha then break end
        end
    end

    local flag
    if best <= originalAlpha then flag = UPPER
    elseif best >= beta then flag = LOWER
    else flag = EXACT end
    tt[key] = { best, flag }
    return best
end

-- Root of the deep search: the best score plus every move that reaches it
-- ({h, cell, caps} entries). The root score is exact whatever the move order.
function AI.minimaxSearch(b, oppDeck, plDeck, unknown, hands, empties, rules, plies, weighAce)
    if #empties == 0 or #hands == 0 then return NEG, {} end
    local ctx = newContext(b, oppDeck, plDeck, unknown, rules, weighAce)
    local oppFull, plFull = fullMask(#oppDeck), fullMask(#plDeck)
    local bestScore, bestMoves, alpha = NEG, {}, NEG
    local cand, ord, count = candidates(ctx, b, oppDeck, hands, #hands, OPPONENT, empties)
    for o = 1, count do
        local k = ord[o] * 4
        local h, cell, caps = cand[k - 3], cand[k - 2], cand[k - 1]
        local score = minimaxScore(ctx, cand[k], oppFull - POW2[h], plFull, false, plies - 1, alpha, POS)
        if score > bestScore then
            bestScore = score
            bestMoves = { { h = h, cell = cell, caps = caps } }
            if bestScore > alpha then alpha = bestScore end
        elseif score == bestScore then
            bestMoves[#bestMoves + 1] = { h = h, cell = cell, caps = caps }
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
            local score = placeCount(copy(b), cell, oppDeck[h], OPPONENT, rules)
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
    for base = 0, 8 * W, W do
        if m[base + DATA] then
            m[base + OWNER] = m[base + OWNER] == PLAYER and OPPONENT or PLAYER
            m[base + ORIG] = m[base + ORIG] == PLAYER and OPPONENT or PLAYER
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
