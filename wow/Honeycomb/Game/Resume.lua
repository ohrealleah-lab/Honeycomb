-- Unfinished games come back after /reload or logout (Leah, 2026-11-25). This turns a
-- Honeycomb match into plain saved data (card ids instead of card tables, list positions
-- instead of shared card objects) and back.
--
-- What's saved is the position at the start of the current turn (m.stable, taken when
-- each turn begins), so a match caught mid-animation picks up at the start of that turn.
-- The UI saves on logout/reload (PLAYER_LOGOUT) and loads when the window is first built.
local _, ns = ...
local Board, Match, Rules, Cards, Session = ns.Board, ns.Match, ns.Rules, ns.Cards, ns.Session

local Resume = {}
ns.Resume = Resume
Resume.VERSION = 1

local W, DATA = Board.W, Board.DATA

-- A deep copy of plain data (numbers, strings, booleans and tables of them).
local function plain(v)
    if type(v) ~= "table" then return v end
    local out = {}
    for k, x in pairs(v) do out[k] = plain(x) end
    return out
end

local function dataIds(list)
    local out = {}
    for i, d in ipairs(list or {}) do out[i] = d.id end
    return out
end

local function dataFromIds(ids)
    local out = {}
    for i, id in ipairs(ids or {}) do
        local d = Cards.byId(id)
        if not d then return nil end
        out[i] = d
    end
    return out
end

---------------------------------------------------------------------------
-- Saving
---------------------------------------------------------------------------

-- The saved form of match `m`, or nil if there's nothing worth keeping (no match, a
-- finished one, or one still dealing before its first turn).
function Resume.saveHoneycomb(m)
    if not m or m.state ~= "playing" or not m.stable then return nil end
    local s = m.stable
    -- Every card object, numbered once, so shared cards stay shared after loading.
    local objects, index = {}, {}
    local function idx(card)
        if not card then return nil end
        if not index[card] then
            objects[#objects + 1] = card
            index[card] = #objects
        end
        return index[card]
    end
    local function idxList(list)
        local out = {}
        for i, c in ipairs(list) do out[i] = idx(c) end
        return out
    end
    local function idxSet(set)
        local out = {}
        for c, on in pairs(set) do if on then out[#out + 1] = idx(c) end end
        return out
    end
    local t = {
        v = Resume.VERSION, pool = ns.CARD_POOL_SEED,
        difficulty = m.difficulty, ruleList = plain(m.ruleList), adSuits = plain(m.adSuits),
        noStress = m.noStress, playerStarted = m.playerStarted,
        suddenDeathRounds = m.suddenDeathRounds,
        playerStartingDeck = idxList(m.playerStartingDeck),
        opponentStartingDeck = idxList(m.opponentStartingDeck),
        playerHand = idxList(s.playerHand), opponentHand = idxList(s.opponentHand),
        openOpponent = idxSet(s.openOpponent), openPlayer = idxSet(s.openPlayer),
        turn = s.turn, chaos = plain(s.chaos), bombTimers = plain(s.bombTimers),
        captured = s.captured, lastPlacer = s.lastPlacer,
    }
    t.cellCard = {}
    for cell, card in pairs(s.cellCard) do t.cellCard[cell] = idx(card) end
    -- The board: card data becomes its id; the Pollination/Smoked Out suits are copied.
    t.board = {}
    for k, v in ipairs(s.board) do
        if (k - 1) % W + 1 == DATA and k <= 9 * W and type(v) == "table" then
            t.board[k] = v.id
        else
            t.board[k] = plain(v)
        end
    end
    t.cards = {}
    for i, c in ipairs(objects) do t.cards[i] = { id = c.data.id, orig = c.orig } end
    -- Rematch and steal state for this sitting.
    local ss = Session.state
    t.session = {
        rematchDeck = ss.rematchDeck and dataIds(ss.rematchDeck), rematchRules = plain(ss.rematchRules),
        rematchSuits = plain(ss.rematchSuits), rematchDifficulty = ss.rematchDifficulty,
        isRematch = ss.isRematch, noStealWins = ss.noStealWins, protection = ss.protection,
    }
    return t
end

---------------------------------------------------------------------------
-- Loading
---------------------------------------------------------------------------

-- Rebuilds a match from Resume.saveHoneycomb's table, or nil if it can't be used (an old
-- version, another card pool, or a card id that no longer exists).
function Resume.loadHoneycomb(t)
    if type(t) ~= "table" or t.v ~= Resume.VERSION or t.pool ~= ns.CARD_POOL_SEED then return nil end
    local ok, m = pcall(function()
        local objects = {}
        for i, c in ipairs(t.cards) do
            local d = Cards.byId(c.id)
            if not d then error("unknown card") end
            objects[i] = { data = d, orig = c.orig }
        end
        local function list(ids)
            local out = {}
            for i, k in ipairs(ids) do out[i] = assert(objects[k]) end
            return out
        end
        local function set(ids)
            local out = {}
            for _, k in ipairs(ids) do out[assert(objects[k])] = true end
            return out
        end
        local m = setmetatable({}, Match)
        m.difficulty = t.difficulty
        m.ruleList = plain(t.ruleList) or {}
        m.rules = Rules.set(m.ruleList)
        m.adSuits = plain(t.adSuits) or {}
        m.noStress = t.noStress or false
        m.playerStarted = t.playerStarted
        m.suddenDeathRounds = t.suddenDeathRounds or 0
        m.playerStartingDeck = list(t.playerStartingDeck)
        m.opponentStartingDeck = list(t.opponentStartingDeck)
        m.playerHand, m.opponentHand = list(t.playerHand), list(t.opponentHand)
        m.openOpponent, m.openPlayer = set(t.openOpponent), set(t.openPlayer)
        m.turn, m.lastPlacer = t.turn, t.lastPlacer
        m.chaos = plain(t.chaos) or {}
        m.bombTimers = plain(t.bombTimers) or {}
        m.capturedThisMatch = t.captured or 0
        m.cellCard = {}
        for cell, k in pairs(t.cellCard) do m.cellCard[tonumber(cell)] = assert(objects[k]) end
        local b = {}
        for k = 1, #t.board do
            local v = t.board[k]
            if (k - 1) % W + 1 == DATA and k <= 9 * W and type(v) == "number" then
                b[k] = assert(Cards.byId(v))
            else
                b[k] = plain(v)
            end
        end
        m.board = b
        m.state, m.outcome, m.awaitingFinish = "playing", nil, false
        m.stable = m:snapshot()
        return m
    end)
    if not ok then return nil end
    local ss, saved = Session.state, t.session or {}
    ss.rematchDeck = saved.rematchDeck and dataFromIds(saved.rematchDeck)
    ss.rematchRules, ss.rematchSuits = plain(saved.rematchRules), plain(saved.rematchSuits)
    ss.rematchDifficulty, ss.isRematch = saved.rematchDifficulty, saved.isRematch or false
    ss.noStealWins, ss.protection = saved.noStealWins or 0, saved.protection or false
    return m
end
