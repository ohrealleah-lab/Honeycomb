-- Honeycomb rules engine: Lua 5.1 port of shared/Honeycomb/Models/HoneycombBoard.swift.
-- Mac is the source of truth; wow/tests/run_vectors.lua replays the shared capture
-- vectors against this file, so any drift from Mac fails offline.
--
-- Layout (chosen for speed, since the AI copies boards tens of thousands of times a
-- move and WoW's Lua is slow at creating tables): a board is ONE flat array, so copying
-- it is a single `{unpack(b)}`.
--   slots 1..45   the 9 cells, 5 slots each: data, owner, originalOwner, modifier, faceDown
--   slot 46       the Pollination/Smoked Out suit set (shared, never changed)
--   slots 47..52  counters and flags (see the constants below)
-- Cells and directions are 1-based:
--   cells 1..9 row by row (1 2 3 / 4 5 6 / 7 8 9)
--   directions 1=Top 2=Right 3=Bottom 4=Left (also the index into card.stats)
-- A card's immutable data is a table {id=, stats={t,r,b,l}, suit="S"|"H"|"D"|"C"}.
-- Rules are a set: {same=true, plus=true, fallenAce=true, reverse=true,
--                   ascension=true | descension=true}.

local _, ns = ...
local Board = {}
ns.Board = Board

local unpack = unpack or table.unpack

local PLAYER, OPPONENT = 1, 2
Board.PLAYER, Board.OPPONENT = PLAYER, OPPONENT

-- Slots per cell and each slot's offset.
local W = 5
local DATA, OWNER, ORIG, MOD, FD = 1, 2, 3, 4, 5
Board.W, Board.DATA, Board.OWNER, Board.ORIG, Board.MOD, Board.FD = W, DATA, OWNER, ORIG, MOD, FD
local CELLS = 9 * W

-- Whole-board slots.
local AD = 46          -- set of the 2 suits Pollination/Smoked Out affect this match
local SAME_PLUS = 47   -- sessionSamePlusTriggers
local ACE_CAPS = 48    -- sessionFallenAceCaptures
local LAST_SAME = 49   -- lastSameTriggered
local LAST_PLUS = 50   -- lastPlusTriggered
local LAST_ACE = 51    -- lastFallenAceTriggered
local LAST_COMBO = 52  -- lastComboFlipCount
local SIZE = 52
Board.AD = AD

-- NEIGHBOR[cell][dir] = neighboring cell, or false off the edge.
local NEIGHBOR = {}
for i = 1, 9 do
    local row, col = math.floor((i - 1) / 3), (i - 1) % 3
    NEIGHBOR[i] = {
        row > 0 and i - 3 or false,
        col < 2 and i + 1 or false,
        row < 2 and i + 3 or false,
        col > 0 and i - 1 or false,
    }
end
Board.NEIGHBOR = NEIGHBOR

-- The facing side: my Top meets your Bottom, my Right meets your Left.
local OPP = { 3, 4, 1, 2 }
Board.OPP = OPP

function Board.new(adSuits)
    local b = {}
    for k = 1, CELLS do b[k] = false end
    for base = 0, CELLS - 1, W do b[base + MOD] = 0 end
    b[AD] = adSuits or {}
    b[SAME_PLUS], b[ACE_CAPS] = 0, 0
    b[LAST_SAME], b[LAST_PLUS], b[LAST_ACE], b[LAST_COMBO] = false, false, false, 0
    return b
end

function Board.copy(b)
    return { unpack(b, 1, SIZE) }
end

-- Counters and flags from the most recent place/reveal, for tests and the UI.
function Board.flags(b)
    return {
        samePlus = b[SAME_PLUS], aceCaps = b[ACE_CAPS],
        lastSame = b[LAST_SAME], lastPlus = b[LAST_PLUS],
        lastAce = b[LAST_ACE], lastCombo = b[LAST_COMBO],
    }
end

-- Effective stat: printed stat + Pollination/Smoked Out modifier, clamped to 1..10
-- (an Ascension-boosted 8 behaves exactly as a 10, matching FFXIV).
local function stat(b, i, dir)
    local base = (i - 1) * W
    local v = b[base + DATA].stats[dir] + b[base + MOD]
    if v > 10 then return 10 elseif v < 1 then return 1 end
    return v
end
Board.stat = stat

-- data, owner, originalOwner, modifier, isFaceDown for one cell (data is false if empty).
function Board.cell(b, i)
    local base = (i - 1) * W
    return b[base + DATA], b[base + OWNER], b[base + ORIG], b[base + MOD], b[base + FD]
end

-- Sets a cell directly, with no captures and no modifier pass (for hand-built test boards).
function Board.setCell(b, i, data, owner, orig, mod, faceDown)
    local base = (i - 1) * W
    b[base + DATA], b[base + OWNER], b[base + ORIG] = data, owner, orig or owner
    b[base + MOD], b[base + FD] = mod or 0, faceDown and true or false
end

-- Face-down (Capped Brood) cards don't count: they exist in isolation until they flip.
local function suitCount(b, suit)
    local n = 0
    for base = 0, CELLS - 1, W do
        local d = b[base + DATA]
        if d and not b[base + FD] and d.suit == suit then n = n + 1 end
    end
    return n
end
Board.suitCount = suitCount

local function updateModifiers(b, rules)
    local asc, desc = rules.ascension, rules.descension
    -- Without either rule every modifier is (and stays) 0.
    if not asc and not desc then return end
    local ad = b[AD]
    for base = 0, CELLS - 1, W do
        local d = b[base + DATA]
        if d then
            local m = 0
            if not b[base + FD] and ad[d.suit] then
                if asc then m = suitCount(b, d.suit) else m = -suitCount(b, d.suit) end
            end
            b[base + MOD] = m
        end
    end
end

-- Can a stat of `a` capture a facing stat of `t`? Second result: won through Fallen
-- Ace's own exception (1 topples 10; under Reverse, 10 topples 1). Fallen Ace also
-- forbids the mirror-image pairing, so the normal comparison can't hand it to the 10.
local function capture(a, t, fallenAce, reverse)
    if fallenAce then
        if reverse then
            if a == 10 and t == 1 then return true, true end
            if a == 1 and t == 10 then return false, false end
        else
            if a == 1 and t == 10 then return true, true end
            if a == 10 and t == 1 then return false, false end
        end
    end
    if reverse then return a < t, false end
    return a > t, false
end

-- Scratch space for the Same/Plus check. Safe to share: that check runs only at the
-- top of a placement, before any combo recursion.
local sIdx, sSum, sSame, sTrig = {}, {}, {}, {}

-- Appends every cell flipped by the card at `idx` (and any combo cascade) to `out`.
local function resolve(b, idx, rules, isCombo, out)
    local abase = (idx - 1) * W
    local adata = b[abase + DATA]
    if not adata then return end
    local aowner, amod, astats = b[abase + OWNER], b[abase + MOD], adata.stats
    local reverse, fallenAce = rules.reverse, rules.fallenAce
    local nbrs = NEIGHBOR[idx]
    local start = #out + 1   -- this call's own flips are out[start..#out]
    local queue              -- combo queue, created only when needed

    -- Same & Plus (only on the top-level placement, never inside a combo)
    if not isCombo and (rules.same or rules.plus) then
        local k = 0
        for dir = 1, 4 do
            local t = nbrs[dir]
            if t then
                local tbase = (t - 1) * W
                local tdata = b[tbase + DATA]
                if tdata and not b[tbase + FD] then
                    local a = astats[dir] + amod
                    if a > 10 then a = 10 elseif a < 1 then a = 1 end
                    local s = tdata.stats[OPP[dir]] + b[tbase + MOD]
                    if s > 10 then s = 10 elseif s < 1 then s = 1 end
                    k = k + 1
                    sIdx[k], sSum[k], sSame[k], sTrig[k] = t, a + s, a == s, false
                end
            end
        end

        local sameFlips, plusFlips = false, false
        if rules.same then
            local matches = 0
            for j = 1, k do if sSame[j] then matches = matches + 1 end end
            if matches >= 2 then
                for j = 1, k do
                    if sSame[j] then
                        sTrig[j] = true
                        if b[(sIdx[j] - 1) * W + OWNER] ~= aowner then sameFlips = true end
                    end
                end
            end
        end
        if rules.plus then
            for j = 1, k do
                local count = 0
                for m = 1, k do if sSum[m] == sSum[j] then count = count + 1 end end
                if count >= 2 then
                    sTrig[j] = true
                    if b[(sIdx[j] - 1) * W + OWNER] ~= aowner then plusFlips = true end
                end
            end
        end
        b[LAST_SAME], b[LAST_PLUS] = sameFlips, plusFlips
        if sameFlips or plusFlips then b[SAME_PLUS] = b[SAME_PLUS] + 1 end

        for j = 1, k do
            local t = sIdx[j]
            if sTrig[j] and b[(t - 1) * W + OWNER] ~= aowner then
                b[(t - 1) * W + OWNER] = aowner
                out[#out + 1] = t
                queue = queue or {}
                queue[#queue + 1] = t
            end
        end
    end

    -- Normal captures
    for dir = 1, 4 do
        local t = nbrs[dir]
        if t then
            local tbase = (t - 1) * W
            local tdata = b[tbase + DATA]
            if tdata and not b[tbase + FD] and b[tbase + OWNER] ~= aowner then
                local already = false
                for k = start, #out do if out[k] == t then already = true break end end
                if not already then
                    local od = OPP[dir]
                    local a = astats[dir] + amod
                    if a > 10 then a = 10 elseif a < 1 then a = 1 end
                    local s = tdata.stats[od] + b[tbase + MOD]
                    if s > 10 then s = 10 elseif s < 1 then s = 1 end
                    local wins, viaAce = capture(a, s, fallenAce, reverse)
                    if wins then
                        if viaAce then b[LAST_ACE] = true end
                        -- Counts a printed 1-vs-10 edge OR a win through the rule itself.
                        if viaAce or (astats[dir] == 1 and tdata.stats[od] == 10) then
                            b[ACE_CAPS] = b[ACE_CAPS] + 1
                        end
                        b[tbase + OWNER] = aowner
                        out[#out + 1] = t
                        -- Inside a combo chain every capture keeps cascading.
                        if isCombo then
                            queue = queue or {}
                            queue[#queue + 1] = t
                            b[LAST_COMBO] = b[LAST_COMBO] + 1
                        end
                    end
                end
            end
        end
    end

    if queue then
        for q = 1, #queue do resolve(b, queue[q], rules, true, out) end
    end
end

local function resetFlags(b)
    b[LAST_SAME], b[LAST_PLUS], b[LAST_ACE], b[LAST_COMBO] = false, false, false, 0
end

local function putCard(b, i, data, owner, rules, faceDown, orig)
    local base = (i - 1) * W
    b[base + DATA], b[base + OWNER], b[base + ORIG] = data, owner, orig or owner
    b[base + MOD], b[base + FD] = 0, faceDown and true or false
    resetFlags(b)
    -- Modifiers first: the new card fights with the current suit count.
    updateModifiers(b, rules)
end

-- Places a card and resolves captures. Returns the list of flipped cells (a cell can
-- appear more than once). `orig` is the card's true owner (differs only under Swap).
function Board.place(b, i, data, owner, rules, skipCaptures, faceDown, orig)
    if i < 1 or i > 9 or b[(i - 1) * W + DATA] then return {} end
    putCard(b, i, data, owner, rules, faceDown, orig)
    local out = {}
    if skipCaptures then return out end
    resolve(b, i, rules, false, out)
    return out
end

-- Same as place (face up, true owner = owner) but only returns HOW MANY cells flipped,
-- without creating a list: the AI's hot path.
local scratchFlips = {}
function Board.placeCount(b, i, data, owner, rules)
    putCard(b, i, data, owner, rules, false, nil)
    local out = scratchFlips
    resolve(b, i, rules, false, out)
    local n = #out
    for k = 1, n do out[k] = nil end
    return n
end

-- A flipped Capped Brood card acts exactly like a card just placed from hand.
function Board.reveal(b, i, rules)
    local base = (i - 1) * W
    if i < 1 or i > 9 or not b[base + DATA] or not b[base + FD] then return {} end
    b[base + FD] = false
    resetFlags(b)
    updateModifiers(b, rules)
    local out = {}
    resolve(b, i, rules, false, out)
    return out
end

function Board.isFull(b)
    for base = 0, CELLS - 1, W do
        if not b[base + DATA] then return false end
    end
    return true
end

function Board.empties(b)
    local list = {}
    for i = 1, 9 do
        if not b[(i - 1) * W + DATA] then list[#list + 1] = i end
    end
    return list
end

-- Number of cells owned by `owner` (PLAYER or OPPONENT).
function Board.score(b, owner)
    local n = 0
    for base = 0, CELLS - 1, W do
        if b[base + DATA] and b[base + OWNER] == owner then n = n + 1 end
    end
    return n
end
