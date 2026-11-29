-- Video Poker, called "Draw Poker" on screen like the apps (feature 15): a port of the
-- Mac's VideoPokerViewModel.swift (shared/VideoPoker/) and the shared
-- PokerHandEvaluator.swift. Free play only, like the iOS app (Leah, 2026-11-28): no
-- credits, bets, payouts, Rebuy or money stats; the player just sees the hand's name.
-- Single Play only (the Mac hides Triple Play too). Three types, picked in Options:
-- Jacks or Better, Deuces Wild and Bonus Poker.
--
-- A hand: Deal gives 5 cards from a fresh shuffled deck, the player holds any of them,
-- Draw replaces the rest and the hand is scored against the type's list of winning hands
-- (the Mac's pay table, walked from the top; only the hand's name is used here).
--
-- Pure game logic, like Game/Klondike.lua. Cards are { id, suit, rank, up = true }, ranks
-- 1 (Ace) to 13. The scoring must match the shared vectors
-- (shared/VideoPoker/TestVectors/videopoker_hand_vectors.json; tests/smoke_videopoker.lua).
local _, ns = ...

local VP = {}
ns.VideoPoker = VP

---------------------------------------------------------------------------
-- Hand ranks and the hand evaluator (PokerHandEvaluator.swift)
---------------------------------------------------------------------------
local HIGH_CARD, ONE_PAIR, TWO_PAIR, THREE, STRAIGHT, FLUSH, FULL_HOUSE, FOUR, STRAIGHT_FLUSH, ROYAL =
    0, 1, 2, 3, 4, 5, 6, 7, 8, 9
VP.RANK = {
    highCard = HIGH_CARD, onePair = ONE_PAIR, twoPair = TWO_PAIR, threeOfAKind = THREE,
    straight = STRAIGHT, flush = FLUSH, fullHouse = FULL_HOUSE, fourOfAKind = FOUR,
    straightFlush = STRAIGHT_FLUSH, royalFlush = ROYAL,
}

-- Swift's lexicographicallyPrecedes on two kicker lists.
local function kickersBefore(a, b)
    local n = math.min(#a, #b)
    for i = 1, n do
        if a[i] ~= b[i] then return a[i] < b[i] end
    end
    return #a < #b
end

-- PokerHandResult's `>`: rank first, then the kickers.
local function better(a, b)
    if a.rank ~= b.rank then return a.rank > b.rank end
    return kickersBefore(b.kickers, a.kickers)
end

-- PokerHandEvaluator.evaluate: exactly 5 cards. Returns { rank, kickers } (Ace as 14).
function VP.evaluate(five)
    local ranks, suits = {}, {}
    for i, c in ipairs(five) do
        ranks[i] = c.rank == 1 and 14 or c.rank
        suits[c.suit] = true
    end
    table.sort(ranks, function(a, b) return a > b end)
    local suitCount = 0
    for _ in pairs(suits) do suitCount = suitCount + 1 end
    local isFlush = suitCount == 1

    -- Straights, including the ace-low wheel (A-2-3-4-5).
    local freq = {}
    for _, r in ipairs(ranks) do freq[r] = (freq[r] or 0) + 1 end
    local distinct = 0
    for _ in pairs(freq) do distinct = distinct + 1 end
    local isStraight, straightHigh
    if ranks[1] == 14 and ranks[2] == 5 and ranks[3] == 4 and ranks[4] == 3 and ranks[5] == 2 then
        isStraight, straightHigh = true, 5
    else
        isStraight = ranks[1] - ranks[5] == 4 and distinct == 5
        straightHigh = ranks[1]
    end

    -- Groups: biggest count first, then highest rank.
    local groups = {}
    for r, n in pairs(freq) do groups[#groups + 1] = { key = r, value = n } end
    table.sort(groups, function(a, b)
        if a.value ~= b.value then return a.value > b.value end
        return a.key > b.key
    end)
    local counts = {}
    for i, g in ipairs(groups) do counts[i] = g.value end
    local shape = table.concat(counts, ",")

    if isFlush and isStraight then
        if straightHigh == 14 then return { rank = ROYAL, kickers = { straightHigh } } end
        return { rank = STRAIGHT_FLUSH, kickers = { straightHigh } }
    end
    -- Five of a kind (only reachable with wild cards): four of a kind with a 15 kicker.
    if shape == "5" then return { rank = FOUR, kickers = { groups[1].key, 15 } } end
    if shape == "4,1" then return { rank = FOUR, kickers = { groups[1].key, groups[2].key } } end
    if shape == "3,2" then return { rank = FULL_HOUSE, kickers = { groups[1].key, groups[2].key } } end
    if isFlush then return { rank = FLUSH, kickers = ranks } end
    if isStraight then return { rank = STRAIGHT, kickers = { straightHigh } } end
    if shape == "3,1,1" then
        local a, b = groups[2].key, groups[3].key
        if b > a then a, b = b, a end
        return { rank = THREE, kickers = { groups[1].key, a, b } }
    end
    if shape == "2,2,1" then
        return { rank = TWO_PAIR, kickers = { groups[1].key, groups[2].key, groups[3].key } }
    end
    if shape == "2,1,1,1" then
        local k = { groups[2].key, groups[3].key, groups[4].key }
        table.sort(k, function(x, y) return x > y end)
        return { rank = ONE_PAIR, kickers = { groups[1].key, k[1], k[2], k[3] } }
    end
    return { rank = HIGH_CARD, kickers = ranks }
end

-- PokerHandEvaluator.evaluateWithDeuces: 2s are wild. Four 2s score as four of a kind of
-- 2s; for 1-3 of them every rank is tried in their place and the best hand kept (all in
-- the naturals' suit when they share one, else one dummy suit: no flush is possible).
function VP.evaluateWithDeuces(five)
    local naturals, wilds = {}, 0
    for _, c in ipairs(five) do
        if c.rank == 2 then wilds = wilds + 1 else naturals[#naturals + 1] = c end
    end
    if wilds == 0 or wilds >= 4 then return VP.evaluate(five) end
    local shareSuit = #naturals > 0
    for _, c in ipairs(naturals) do
        if c.suit ~= naturals[1].suit then shareSuit = false end
    end
    local suit = shareSuit and naturals[1].suit or "S"
    local best = { rank = HIGH_CARD, kickers = {} }
    local current = {}
    for i, c in ipairs(naturals) do current[i] = c end
    local function fill(remaining)
        if remaining == 0 then
            local r = VP.evaluate(current)
            if better(r, best) then best = r end
            return
        end
        for rank = 1, 13 do
            current[#current + 1] = { suit = suit, rank = rank }
            fill(remaining - 1)
            current[#current] = nil
        end
    end
    fill(wilds)
    return best
end

---------------------------------------------------------------------------
-- The three types and their winning hands (the Mac's pay tables, best first; the
-- coin columns aren't needed in free play). Names stay English inside the game, as on
-- the Mac; the screen shows them in the player's language.
---------------------------------------------------------------------------
VP.VARIANTS = { "jacksOrBetter", "deucesWild", "bonusPoker" }
-- The types' names are English in every language, as in the app
-- (localizedVariantName: the real names of these casino games).
VP.VARIANT_NAMES = { jacksOrBetter = "Jacks or Better", deucesWild = "Deuces Wild", bonusPoker = "Bonus Poker" }

-- qualifier: nil, "jacks" (the pair must be J, Q, K or A), "deuces" (holds a 2), or
-- bonus = n (four of rank n; 4 means four 2s, 3s or 4s).
VP.TABLES = {
    jacksOrBetter = {
        { name = "Royal Flush", rank = ROYAL },
        { name = "Straight Flush", rank = STRAIGHT_FLUSH },
        { name = "Four of a Kind", rank = FOUR },
        { name = "Full House", rank = FULL_HOUSE },
        { name = "Flush", rank = FLUSH },
        { name = "Straight", rank = STRAIGHT },
        { name = "Three of a Kind", rank = THREE },
        { name = "Two Pair", rank = TWO_PAIR },
        { name = "Jacks or Better", rank = ONE_PAIR, qualifier = "jacks" },
    },
    deucesWild = {
        { name = "Natural Royal Flush", rank = ROYAL },
        { name = "Four Deuces", rank = FOUR, bonus = 2 },
        { name = "Wild Royal Flush", rank = ROYAL, qualifier = "deuces" },
        { name = "Five of a Kind", rank = FOUR, qualifier = "deuces" },
        { name = "Straight Flush", rank = STRAIGHT_FLUSH },
        { name = "Four of a Kind", rank = FOUR },
        { name = "Full House", rank = FULL_HOUSE },
        { name = "Flush", rank = FLUSH },
        { name = "Straight", rank = STRAIGHT },
        { name = "Three of a Kind", rank = THREE },
    },
    bonusPoker = {
        { name = "Royal Flush", rank = ROYAL },
        { name = "Straight Flush", rank = STRAIGHT_FLUSH },
        { name = "Four Aces", rank = FOUR, bonus = 1 },
        { name = "Four 2s–4s", rank = FOUR, bonus = 4 },
        { name = "Four of a Kind", rank = FOUR },
        { name = "Full House", rank = FULL_HOUSE },
        { name = "Flush", rank = FLUSH },
        { name = "Straight", rank = STRAIGHT },
        { name = "Three of a Kind", rank = THREE },
        { name = "Two Pair", rank = TWO_PAIR },
        { name = "Jacks or Better", rank = ONE_PAIR, qualifier = "jacks" },
    },
}
VP.NO_WIN = "No Win"

local function rankCounts(hand)
    local freq = {}
    for _, c in ipairs(hand) do freq[c.rank] = (freq[c.rank] or 0) + 1 end
    return freq
end

-- The Mac's matches(result:hand:entry:variant:).
local function matches(result, hand, entry, variant)
    if result.rank ~= entry.rank then return false end
    if entry.bonus then
        local freq = rankCounts(hand)
        if entry.bonus == 4 then return freq[2] == 4 or freq[3] == 4 or freq[4] == 4 end
        return freq[entry.bonus] == 4
    end
    if entry.qualifier == "jacks" then
        local freq = rankCounts(hand)
        for _, r in ipairs({ 1, 11, 12, 13 }) do
            if (freq[r] or 0) >= 2 then return true end
        end
        return false
    end
    local hasDeuce = (rankCounts(hand)[2] or 0) > 0
    if entry.qualifier == "deuces" then
        if entry.name == "Five of a Kind" then
            return #result.kickers == 2 and result.kickers[2] == 15
        end
        return hasDeuce
    end
    -- No qualifier: in Deuces Wild a natural royal flush has no 2 in it.
    if variant == "deucesWild" and entry.rank == ROYAL then return not hasDeuce end
    return true
end

-- The Mac's scoreHand: the hand's name and whether it wins (its rank), or "No Win".
function VP.score(hand, variant)
    if #hand ~= 5 then return VP.NO_WIN, nil end
    local tbl = VP.TABLES[variant] or VP.TABLES.jacksOrBetter
    local result = variant == "deucesWild" and VP.evaluateWithDeuces(hand) or VP.evaluate(hand)
    for _, entry in ipairs(tbl) do
        if matches(result, hand, entry, variant) then return entry.name, entry.rank end
    end
    return VP.NO_WIN, nil
end

---------------------------------------------------------------------------
-- Saved data (HoneycombDB.videopoker): the type and the statistics
---------------------------------------------------------------------------
local STAT_FIELDS = { "handsPlayed", "handsWon", "currentStreak", "longestStreak", "royalFlushCount" }

local function validVariant(v) return VP.TABLES[v] ~= nil end

function VP.db()
    HoneycombDB.videopoker = HoneycombDB.videopoker or {}
    local d = HoneycombDB.videopoker
    d.options = d.options or {}
    if not validVariant(d.options.variant) then d.options.variant = "jacksOrBetter" end
    d.stats = d.stats or {}
    for _, k in ipairs(STAT_FIELDS) do d.stats[k] = tonumber(d.stats[k]) or 0 end
    return d
end
function VP.options() return VP.db().options end
function VP.stats() return VP.db().stats end
function VP.variant() return VP.options().variant end

function VP.resetStats()
    VP.db().stats = {}
    VP.db()
end

---------------------------------------------------------------------------
-- A game. state.phase: "deal" (waiting for Deal), "holding" (cards dealt, choosing what to
-- hold) or "result" (drawn and scored).
---------------------------------------------------------------------------
local Game = {}
Game.__index = Game
VP.Game = Game

local function freshState()
    return { phase = "deal", deck = {}, hand = {}, held = {}, lastHandName = "" }
end

function VP.new(random)
    local g = setmetatable({}, Game)
    g.random = random or math.random
    g.state = freshState()
    return g
end

function Game:canDeal() return self.state.phase ~= "holding" end

-- Deal: a fresh shuffled deck and its top 5 cards.
function Game:deal()
    if not self:canDeal() then return false end
    local st = VP.stats()
    -- The very first hand ever: the screen shows its banner (feature 12).
    if st.handsPlayed == 0 then self.firstEver = true end
    st.handsPlayed = st.handsPlayed + 1
    local deck = {}
    for _, suit in ipairs({ "H", "D", "S", "C" }) do
        for rank = 1, 13 do deck[#deck + 1] = { id = #deck + 1, suit = suit, rank = rank, up = true } end
    end
    for i = #deck, 2, -1 do
        local j = self.random(1, i)
        deck[i], deck[j] = deck[j], deck[i]
    end
    local s = self.state
    s.hand = {}
    for i = 1, 5 do s.hand[i] = table.remove(deck, 1) end
    s.deck = deck
    s.held = {}
    s.lastHandName = ""
    s.phase = "holding"
    return true
end

function Game:isHeld(i) return self.state.held[i] == true end

function Game:toggleHold(i)
    local s = self.state
    if s.phase ~= "holding" or i < 1 or i > 5 then return false end
    s.held[i] = not s.held[i] or nil
    return true
end

function Game:holdAll()
    if self.state.phase ~= "holding" then return end
    for i = 1, 5 do self.state.held[i] = true end
end

function Game:clearHolds()
    if self.state.phase ~= "holding" then return end
    self.state.held = {}
end

-- Draw: the cards not held are replaced from the deck, then the hand is scored. A win
-- (any hand on the type's list) adds to the streak; anything else ends it. Sets
-- self.justWon for the screen's sound and milestone banner.
function Game:draw()
    local s = self.state
    if s.phase ~= "holding" then return false end
    for i = 1, 5 do
        if not s.held[i] and #s.deck > 0 then s.hand[i] = table.remove(s.deck, 1) end
    end
    local name, rank = VP.score(s.hand, VP.variant())
    s.lastHandName = name
    s.phase = "result"
    local st = VP.stats()
    if rank then
        st.currentStreak = st.currentStreak + 1
        if st.currentStreak > st.longestStreak then st.longestStreak = st.currentStreak end
        st.handsWon = st.handsWon + 1
        if rank == ROYAL then st.royalFlushCount = st.royalFlushCount + 1 end
        self.justWon = true
    else
        st.currentStreak = 0
    end
    return true
end

function Game:won() return self.state.phase == "result" and self.state.lastHandName ~= VP.NO_WIN end

-- Back to the Deal screen without touching the stats (the Mac's resetHandDisplay): after
-- a type change, or coming back to a finished hand from another tab.
function Game:resetHandDisplay()
    self.state = freshState()
end

-- Throwing away a hand being held (a type change mid-hand) ends the win streak, so a bad
-- deal can't be dodged for free (the Mac's startNewGame).
function Game:abandon()
    if self.state.phase == "holding" then VP.stats().currentStreak = 0 end
    self:resetHandDisplay()
end

---------------------------------------------------------------------------
-- Saving an unfinished hand. Only a hand being held is kept; a finished one goes back to
-- the Deal screen after /reload.
---------------------------------------------------------------------------
VP.SAVE_VERSION = 1

local function copyCards(list)
    local out = {}
    for i, c in ipairs(list) do out[i] = { id = c.id, suit = c.suit, rank = c.rank, up = true } end
    return out
end

function VP.save(g)
    if not g or g.state.phase ~= "holding" then return nil end
    local held = {}
    for i = 1, 5 do held[i] = g.state.held[i] == true end
    return { v = VP.SAVE_VERSION, hand = copyCards(g.state.hand), deck = copyCards(g.state.deck), held = held }
end

function VP.load(t, random)
    if type(t) ~= "table" or t.v ~= VP.SAVE_VERSION or type(t.hand) ~= "table" or type(t.deck) ~= "table" then
        return nil
    end
    if #t.hand ~= 5 or #t.hand + #t.deck ~= 52 then return nil end
    local seen = {}
    for _, list in ipairs({ t.hand, t.deck }) do
        for _, c in ipairs(list) do
            -- Same card check as Solitaire's (ids 1-52 and a real rank and suit).
            if not ns.Klondike.validCard(c) or seen[c.id] then return nil end
            seen[c.id] = true
        end
    end
    local g = VP.new(random)
    local s = g.state
    s.hand, s.deck = copyCards(t.hand), copyCards(t.deck)
    if type(t.held) == "table" then
        for i = 1, 5 do if t.held[i] == true then s.held[i] = true end end
    end
    s.phase = "holding"
    return g
end
