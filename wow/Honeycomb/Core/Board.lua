-- Honeycomb rules engine: Lua 5.1 port of shared/Honeycomb/Models/HoneycombBoard.swift.
-- Mac is the source of truth; wow/tests/run_vectors.lua replays the shared capture
-- vectors against this file, so any drift from Mac fails offline.
--
-- Layout (chosen for speed, since the AI copies boards thousands of times a move):
-- the 9 cells live in ONE flat array `b.c`, 5 slots per cell, so copying a board is a
-- single `{unpack(c)}`. Cells and directions are 1-based:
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
local SLOTS = 9 * W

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
    local c = {}
    for k = 1, SLOTS do c[k] = false end
    for i = 0, 8 do c[i * W + MOD] = 0 end
    return {
        c = c,
        -- The 2 suits Pollination/Smoked Out affect this match. Never mutated, so copies share it.
        ad = adSuits or {},
        samePlus = 0,     -- sessionSamePlusTriggers
        aceCaps = 0,      -- sessionFallenAceCaptures
        lastSame = false,
        lastPlus = false,
        lastAce = false,  -- lastFallenAceTriggered
        lastCombo = 0,    -- lastComboFlipCount
    }
end

function Board.copy(b)
    return {
        c = { unpack(b.c, 1, SLOTS) },
        ad = b.ad,
        samePlus = b.samePlus,
        aceCaps = b.aceCaps,
        lastSame = b.lastSame,
        lastPlus = b.lastPlus,
        lastAce = b.lastAce,
        lastCombo = b.lastCombo,
    }
end

-- Effective stat: printed stat + Pollination/Smoked Out modifier, clamped to 1..10
-- (an Ascension-boosted 8 behaves exactly as a 10, matching FFXIV).
local function stat(c, i, dir)
    local base = (i - 1) * W
    local v = c[base + DATA].stats[dir] + c[base + MOD]
    if v > 10 then return 10 elseif v < 1 then return 1 end
    return v
end
Board.statOf = stat
function Board.stat(b, i, dir) return stat(b.c, i, dir) end

-- data, owner, originalOwner, modifier, isFaceDown for one cell (data is false if empty).
function Board.cell(b, i)
    local base = (i - 1) * W
    local c = b.c
    return c[base + DATA], c[base + OWNER], c[base + ORIG], c[base + MOD], c[base + FD]
end

-- Face-down (Capped Brood) cards don't count: they exist in isolation until they flip.
local function suitCount(c, suit)
    local n = 0
    for base = 0, SLOTS - 1, W do
        local d = c[base + DATA]
        if d and not c[base + FD] and d.suit == suit then n = n + 1 end
    end
    return n
end
Board.suitCount = suitCount

local function updateModifiers(b, rules)
    local asc, desc = rules.ascension, rules.descension
    -- Without either rule every modifier is (and stays) 0.
    if not asc and not desc then return end
    local c, ad = b.c, b.ad
    for base = 0, SLOTS - 1, W do
        local d = c[base + DATA]
        if d then
            local m = 0
            if not c[base + FD] and ad[d.suit] then
                if asc then m = suitCount(c, d.suit) else m = -suitCount(c, d.suit) end
            end
            c[base + MOD] = m
        end
    end
end

-- Fallen Ace's own exception: 1 topples 10 (under Reverse, 10 topples 1).
local function isAceWin(a, t, fallenAce, reverse)
    if not fallenAce then return false end
    if reverse then return a == 10 and t == 1 end
    return a == 1 and t == 10
end

-- The mirror-image pairing Fallen Ace forbids outright, so the normal comparison
-- can't hand the losing side its usual win.
local function isAceBlocked(a, t, fallenAce, reverse)
    if not fallenAce then return false end
    if reverse then return a == 1 and t == 10 end
    return a == 10 and t == 1
end

local function canCapture(a, t, fallenAce, reverse)
    if isAceWin(a, t, fallenAce, reverse) then return true end
    if isAceBlocked(a, t, fallenAce, reverse) then return false end
    if reverse then return a < t end
    return a > t
end

-- Appends every cell flipped by the card at `idx` (and any combo cascade) to `out`.
local function resolve(b, idx, rules, isCombo, out)
    local c = b.c
    local abase = (idx - 1) * W
    local adata = c[abase + DATA]
    if not adata then return end
    local aowner = c[abase + OWNER]
    local reverse, fallenAce = rules.reverse, rules.fallenAce
    local nbrs = NEIGHBOR[idx]
    local start = #out + 1   -- this call's own flips are out[start..#out]
    local queue              -- combo queue, created only when needed

    -- Same & Plus (only on the top-level placement, never inside a combo)
    if not isCombo and (rules.same or rules.plus) then
        local nIdx, nSum, nSame, k = {}, {}, {}, 0
        for dir = 1, 4 do
            local t = nbrs[dir]
            if t then
                local tbase = (t - 1) * W
                if c[tbase + DATA] and not c[tbase + FD] then
                    local a, s = stat(c, idx, dir), stat(c, t, OPP[dir])
                    k = k + 1
                    nIdx[k], nSum[k], nSame[k] = t, a + s, a == s
                end
            end
        end

        local trig = {}          -- set of triggered neighbor cells
        local sameFlips, plusFlips = false, false
        if rules.same then
            local matches = 0
            for j = 1, k do if nSame[j] then matches = matches + 1 end end
            if matches >= 2 then
                for j = 1, k do
                    if nSame[j] then
                        trig[nIdx[j]] = true
                        if c[(nIdx[j] - 1) * W + OWNER] ~= aowner then sameFlips = true end
                    end
                end
            end
        end
        if rules.plus then
            for j = 1, k do
                local count = 0
                for m = 1, k do if nSum[m] == nSum[j] then count = count + 1 end end
                if count >= 2 then
                    trig[nIdx[j]] = true
                    if c[(nIdx[j] - 1) * W + OWNER] ~= aowner then plusFlips = true end
                end
            end
        end
        b.lastSame, b.lastPlus = sameFlips, plusFlips
        if sameFlips or plusFlips then b.samePlus = b.samePlus + 1 end

        for j = 1, k do
            local t = nIdx[j]
            if trig[t] and c[(t - 1) * W + OWNER] ~= aowner then
                c[(t - 1) * W + OWNER] = aowner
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
            local tdata = c[tbase + DATA]
            if tdata and not c[tbase + FD] and c[tbase + OWNER] ~= aowner then
                local already = false
                for k = start, #out do if out[k] == t then already = true break end end
                if not already then
                    local od = OPP[dir]
                    local a, s = stat(c, idx, dir), stat(c, t, od)
                    if canCapture(a, s, fallenAce, reverse) then
                        local viaAce = isAceWin(a, s, fallenAce, reverse)
                        if viaAce then b.lastAce = true end
                        -- Counts a printed 1-vs-10 edge OR a win through the rule itself.
                        if (adata.stats[dir] == 1 and tdata.stats[od] == 10) or viaAce then
                            b.aceCaps = b.aceCaps + 1
                        end
                        c[tbase + OWNER] = aowner
                        out[#out + 1] = t
                        -- Inside a combo chain every capture keeps cascading.
                        if isCombo then
                            queue = queue or {}
                            queue[#queue + 1] = t
                            b.lastCombo = b.lastCombo + 1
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
    b.lastSame, b.lastPlus, b.lastAce, b.lastCombo = false, false, false, 0
end

-- Places a card and resolves captures. Returns the list of flipped cells (a cell can
-- appear more than once). `orig` is the card's true owner (differs only under Swap).
function Board.place(b, i, data, owner, rules, skipCaptures, faceDown, orig)
    local c = b.c
    local base = (i - 1) * W
    if i < 1 or i > 9 or c[base + DATA] then return {} end
    c[base + DATA], c[base + OWNER], c[base + ORIG] = data, owner, orig or owner
    c[base + MOD], c[base + FD] = 0, faceDown and true or false
    resetFlags(b)
    -- Modifiers first: the new card fights with the current suit count.
    updateModifiers(b, rules)
    local out = {}
    if skipCaptures then return out end
    resolve(b, i, rules, false, out)
    return out
end

-- A flipped Capped Brood card acts exactly like a card just placed from hand.
function Board.reveal(b, i, rules)
    local c = b.c
    local base = (i - 1) * W
    if i < 1 or i > 9 or not c[base + DATA] or not c[base + FD] then return {} end
    c[base + FD] = false
    resetFlags(b)
    updateModifiers(b, rules)
    local out = {}
    resolve(b, i, rules, false, out)
    return out
end

function Board.isFull(b)
    local c = b.c
    for base = 0, SLOTS - 1, W do
        if not c[base + DATA] then return false end
    end
    return true
end

function Board.empties(b)
    local c, list = b.c, {}
    for i = 1, 9 do
        if not c[(i - 1) * W + DATA] then list[#list + 1] = i end
    end
    return list
end

-- Number of cells owned by `owner` (PLAYER or OPPONENT).
function Board.score(b, owner)
    local c, n = b.c, 0
    for base = 0, SLOTS - 1, W do
        if c[base + DATA] and c[base + OWNER] == owner then n = n + 1 end
    end
    return n
end
