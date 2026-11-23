-- Replays the shared Honeycomb test vectors (generated from Mac's Swift engine) against
-- the Lua port. Run from the wow/ folder:  luajit tests/run_vectors.lua
package.path = "tests/?.lua;" .. package.path
local json = require("json")
local ns = dofile("tests/load.lua")
local Board, AI = ns.Board, ns.AI
local null = json.null
local PLAYER, OPPONENT = Board.PLAYER, Board.OPPONENT
local VECTORS = "../shared/Honeycomb/TestVectors/"

local function ruleSet(list)
    local r = {}
    for k = 1, list.n do r[list[k]] = true end
    return r
end

local function suitSet(list)
    local s = {}
    for k = 1, list.n do s[list[k]] = true end
    return s
end

local function cardData(d)
    return { id = d.id, stats = { d.stats[1], d.stats[2], d.stats[3], d.stats[4] }, suit = d.suit }
end

local function ownerOf(s) return s == "player" and PLAYER or OPPONENT end

local function show(v)
    if type(v) ~= "table" or v == null then return tostring(v) end
    local parts = {}
    for k = 1, v.n or #v do parts[k] = show(v[k]) end
    return "[" .. table.concat(parts, ",") .. "]"
end

local function same(a, b)
    if type(a) == "table" and a ~= null then
        if type(b) ~= "table" or b == null then return false end
        local na, nb = a.n or #a, b.n or #b
        if na ~= nb then return false end
        for k = 1, na do if not same(a[k], b[k]) then return false end end
        return true
    end
    return a == b
end

local failures = 0
local function fail(name, field, expected, actual)
    failures = failures + 1
    if failures <= 15 then
        print(("  FAIL %s %s: expected %s, got %s"):format(name, field, show(expected), show(actual)))
    end
end

---------------------------------------------------------------------------
-- Capture vectors
---------------------------------------------------------------------------
local capture = json.readFile(VECTORS .. "honeycomb_capture_vectors.json")
local t0 = os.clock()
for _, case in ipairs(capture.cases) do
    local rules = ruleSet(case.rules)
    local b = Board.new(suitSet(case.ascensionSuits))
    -- Hand-built boards are set directly (no captures, no modifier pass), like Swift.
    local c = b.c
    for i = 1, 9 do
        local d = case.board[i]
        if d ~= null then
            local base = (i - 1) * Board.W
            c[base + Board.DATA] = cardData(d)
            c[base + Board.OWNER] = ownerOf(d.owner)
            c[base + Board.ORIG] = ownerOf(d.owner)
            c[base + Board.MOD] = 0
            c[base + Board.FD] = d.faceDown
        end
    end
    local op = case.op
    local flips
    if op.kind == "reveal" then
        flips = Board.reveal(b, op.index + 1, rules)
    else
        local d = op.card
        flips = Board.place(b, op.index + 1, cardData(d), ownerOf(d.owner), rules, false, d.faceDown)
    end

    local owners, mods, fds = { n = 9 }, { n = 9 }, { n = 9 }
    for i = 1, 9 do
        local data, owner, _, mod, fd = Board.cell(b, i)
        if data then
            owners[i] = owner == PLAYER and "player" or "opponent"
            mods[i], fds[i] = mod, fd
        else
            owners[i], mods[i], fds[i] = null, null, null
        end
    end
    local zeroBased = {}
    for k = 1, #flips do zeroBased[k] = flips[k] - 1 end
    table.sort(zeroBased)

    local e, name = case.expect, case.name
    if not same(e.owners, owners) then fail(name, "owners", e.owners, owners) end
    if not same(e.modifiers, mods) then fail(name, "modifiers", e.modifiers, mods) end
    if not same(e.faceDown, fds) then fail(name, "faceDown", e.faceDown, fds) end
    if not same(e.flips, zeroBased) then fail(name, "flips", e.flips, zeroBased) end
    if e.sameTriggered ~= b.lastSame then fail(name, "sameTriggered", e.sameTriggered, b.lastSame) end
    if e.plusTriggered ~= b.lastPlus then fail(name, "plusTriggered", e.plusTriggered, b.lastPlus) end
    if e.fallenAceTriggered ~= b.lastAce then fail(name, "fallenAceTriggered", e.fallenAceTriggered, b.lastAce) end
    if e.comboFlipCount ~= b.lastCombo then fail(name, "comboFlipCount", e.comboFlipCount, b.lastCombo) end
    if e.samePlusTriggers ~= b.samePlus then fail(name, "samePlusTriggers", e.samePlusTriggers, b.samePlus) end
    if e.fallenAceCaptures ~= b.aceCaps then fail(name, "fallenAceCaptures", e.fallenAceCaptures, b.aceCaps) end
end
local captureFailures = failures
print(("Capture vectors: %d cases, %d mismatches (%.2fs)"):format(#capture.cases, captureFailures, os.clock() - t0))

---------------------------------------------------------------------------
-- AI vectors
---------------------------------------------------------------------------
local ai = json.readFile(VECTORS .. "honeycomb_ai_vectors.json")
t0 = os.clock()
for _, case in ipairs(ai.cases) do
    local rules = ruleSet(case.rules)
    local b = Board.new(suitSet(case.ascensionSuits))
    -- Like Swift's withModifiers: re-place each card (captures skipped) so modifiers are live.
    for i = 1, 9 do
        local d = case.board[i]
        if d ~= null then
            Board.place(b, i, cardData(d), ownerOf(d.owner), rules, true, d.faceDown)
        end
    end
    local aiHand, playerHand = {}, {}
    for k = 1, case.aiHand.n do aiHand[k] = cardData(case.aiHand[k]) end
    for k = 1, case.playerHand.n do playerHand[k] = cardData(case.playerHand[k]) end
    local empties = Board.empties(b)
    local aiIdx, plIdx = {}, {}
    for k = 1, #aiHand do aiIdx[k] = k end
    for k = 1, #playerHand do plIdx[k] = k end

    local mediumScore, mediumMoves = AI.greedySearch(b, aiHand, aiIdx, empties, rules)
    local moves = {}
    for k, m in ipairs(mediumMoves) do moves[k] = { m.h - 1, m.cell - 1, n = 2 } end
    table.sort(moves, function(x, y)
        if x[1] ~= y[1] then return x[1] < y[1] end
        return x[2] < y[2]
    end)
    moves.n = #moves
    -- The vectors hold the app's depths; WoW plays shallower (see AI.lua) but must
    -- compute the same score at the same depth.
    local hard = AI.minimaxSearch(b, aiHand, playerHand, 0, aiIdx, empties, rules, AI.APP_HARD_PLIES, false)
    local ultra = AI.minimaxSearch(b, aiHand, playerHand, 0, aiIdx, empties, rules, AI.APP_ULTRA_PLIES, true)
    local hint = AI.hintSearchScore(b, playerHand, aiHand, plIdx, empties, rules)

    local e, name = case.expect, case.name
    if e.mediumScore ~= mediumScore then fail(name, "mediumScore", e.mediumScore, mediumScore) end
    if not same(e.mediumMoves, moves) then fail(name, "mediumMoves", e.mediumMoves, moves) end
    if e.hardScore ~= hard then fail(name, "hardScore", e.hardScore, hard) end
    if e.ultraHardScore ~= ultra then fail(name, "ultraHardScore", e.ultraHardScore, ultra) end
    if e.hintScore ~= hint then fail(name, "hintScore", e.hintScore, hint) end
end
print(("AI vectors: %d cases, %d mismatches (%.2fs)"):format(#ai.cases, failures - captureFailures, os.clock() - t0))

if failures > 0 then
    print("FAILED")
    os.exit(1)
end
print("ALL PASSED")
