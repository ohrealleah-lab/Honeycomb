-- Blackjack, called "Video Blackjack" on its tab like the apps (feature 15): a port of
-- the Mac's BlackjackViewModel.swift and BlackjackState.swift (shared/Blackjack/). Free
-- play only, like the iOS app and WoW's Draw Poker (Leah, 2026-11-28): no credits, bets,
-- payouts, Rebuy or money stats; the player just sees who won.
--
-- The Mac's rules (mac/CLAUDE.md, "Game behaviour"):
--   * one fresh shuffled deck every hand: player, dealer, player, dealer's hole card
--   * the dealer's Blackjack is checked at the deal (by rank, before the hole card turns
--     over): the hand ends a second later and the player can't act against it
--   * a player Blackjack (Ace and a 10-value card, unsplit) resolves a moment later
--   * Hit, Stand, Double (only on 9, 10 or 11 with two cards: one more card, then stand)
--     and Split (two cards of the same rank; once per round; split Aces get one card each)
--   * any 21 or bust moves on to the next hand by itself
--   * the dealer stands on all 17s and only draws while a player hand is still live
--
-- Pure game logic, like Game/VideoPoker.lua. Cards are { id, suit, rank, up }, ranks 1
-- (Ace) to 13. The short waits (the Mac's 1 s / 1.5 s auto-resolves) belong to the screen:
-- Game:autoResolveDelay() says when one is due.
local _, ns = ...

local BJ = {}
ns.Blackjack = BJ

---------------------------------------------------------------------------
-- Hand values (BlackjackState.handValue): face-up cards only, Aces 11 or 1.
---------------------------------------------------------------------------
function BJ.handValue(cards)
    local total, aces = 0, 0
    for _, c in ipairs(cards) do
        if c.up then
            local r = c.rank
            if r == 1 then
                aces = aces + 1
                total = total + 11
            elseif r >= 10 then
                total = total + 10
            else
                total = total + r
            end
        end
    end
    while total > 21 and aces > 0 do
        total = total - 10
        aces = aces - 1
    end
    return total
end

local function isBust(hand) return BJ.handValue(hand.cards) > 21 end
local function isNatural(hand) return #hand.cards == 2 and BJ.handValue(hand.cards) == 21 end
-- BlackjackHand.isComplete: no more player action is possible on this hand.
local function isComplete(hand)
    local v = BJ.handValue(hand.cards)
    return v > 21 or v == 21 or hand.doubled or hand.splitAce
end
BJ.isBust, BJ.isNatural = isBust, isNatural

---------------------------------------------------------------------------
-- Saved data (HoneycombDB.blackjack): the statistics (iOS's rows, no money ones)
---------------------------------------------------------------------------
local STAT_FIELDS = { "handsPlayed", "handsWon", "handsLost", "pushes", "blackjacks", "currentStreak", "longestStreak" }

function BJ.db()
    HoneycombDB.blackjack = HoneycombDB.blackjack or {}
    local d = HoneycombDB.blackjack
    d.stats = d.stats or {}
    for _, k in ipairs(STAT_FIELDS) do d.stats[k] = tonumber(d.stats[k]) or 0 end
    return d
end
function BJ.stats() return BJ.db().stats end

function BJ.resetStats()
    BJ.db().stats = {}
    BJ.db()
end

---------------------------------------------------------------------------
-- A game. state.phase: "deal" (waiting for Deal), "playing" (the player's turn) or
-- "result" (the dealer has played and every hand is settled). The Mac's brief
-- dealerTurn phase happens inside one call here, so it's never seen.
-- state.hands: { cards, doubled, splitAce, result } (result: "win", "loss", "push",
-- "blackjack" or "bust"); state.outcome: the round's "blackjack", "win", "push", "bust"
-- or "loss" (the Mac's resultOutcome).
---------------------------------------------------------------------------
local Game = {}
Game.__index = Game
BJ.Game = Game

local function freshState()
    return { phase = "deal", deck = {}, hands = {}, active = 1, dealer = {}, outcome = nil }
end

function BJ.new(random)
    local g = setmetatable({}, Game)
    g.random = random or math.random
    g.state = freshState()
    return g
end

local function popCard(s, up)
    local c = table.remove(s.deck)
    if not c then return nil end
    return { id = c.id, suit = c.suit, rank = c.rank, up = up }
end

function Game:canDeal() return self.state.phase ~= "playing" end

-- The dealer's two cards make Blackjack (checked by rank, the hole card still face down).
function Game:dealerHasNatural()
    local d = self.state.dealer
    if #d ~= 2 then return false end
    local ace, ten = false, false
    for _, c in ipairs(d) do
        if c.rank == 1 then ace = true elseif c.rank >= 10 then ten = true end
    end
    return ace and ten
end

-- The player's single, unsplit hand is a Blackjack.
function Game:playerHasNatural()
    local h = self.state.hands
    return #h == 1 and isNatural(h[1])
end

-- The Mac's isDealerBlackjackPending: during the wait after a dealer Blackjack is found,
-- the player can't act.
function Game:dealerNaturalPending()
    return self.state.phase == "playing" and self:dealerHasNatural()
end

-- The player may act (Hit / Stand) on the active hand now.
function Game:canAct()
    local s = self.state
    if s.phase ~= "playing" or self:dealerNaturalPending() or self:playerHasNatural() then return false end
    local hand = s.hands[s.active]
    return hand ~= nil and not hand.splitAce
end

function Game:canDouble()
    if not self:canAct() then return false end
    local hand = self.state.hands[self.state.active]
    local v = BJ.handValue(hand.cards)
    return #hand.cards == 2 and v >= 9 and v <= 11
end

function Game:canSplit()
    if not self:canAct() then return false end
    local h = self.state.hands
    return #h == 1 and #h[1].cards == 2 and h[1].cards[1].rank == h[1].cards[2].rank
end

-- When the screen should finish the hand by itself, and after how long (the Mac's
-- delayed executeDealerTurn): a dealer Blackjack (1 s), a player Blackjack (1.5 s) or
-- split Aces (1.5 s). nil when the player is to act.
function Game:autoResolveDelay()
    local s = self.state
    if s.phase ~= "playing" then return nil end
    if self:dealerHasNatural() then return 1.0 end
    if self:playerHasNatural() then return 1.5 end
    if #s.hands == 2 and s.hands[1].splitAce then return 1.5 end
    return nil
end

-- Deal: a fresh shuffled deck, two cards each, the dealer's second face down.
function Game:deal()
    if not self:canDeal() then return false end
    local st = BJ.stats()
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
    local s = freshState()
    self.state = s
    s.deck = deck
    local p1, d1, p2, d2 = popCard(s, true), popCard(s, true), popCard(s, true), popCard(s, false)
    s.hands = { { cards = { p1, p2 } } }
    s.dealer = { d1, d2 }
    s.phase = "playing"
    return true
end

-- Next hand, or the dealer's turn once every hand is done.
function Game:advanceHand()
    local s = self.state
    local nextHand = s.active + 1
    if nextHand <= #s.hands then
        s.active = nextHand
        -- A split hand can already be complete when it's dealt (a made 21).
        if isComplete(s.hands[nextHand]) then self:advanceHand() end
    else
        self:dealerTurn()
    end
end

function Game:hit()
    if not self:canAct() then return false end
    local s = self.state
    local hand = s.hands[s.active]
    local c = popCard(s, true)
    if not c then return false end
    hand.cards[#hand.cards + 1] = c
    -- Any 21 or a bust moves on: no Hit could help.
    local v = BJ.handValue(hand.cards)
    if v >= 21 then self:advanceHand() end
    return true
end

function Game:stand()
    if not self:canAct() then return false end
    self:advanceHand()
    return true
end

function Game:double()
    if not self:canDouble() then return false end
    local s = self.state
    local hand = s.hands[s.active]
    hand.doubled = true
    local c = popCard(s, true)
    if c then hand.cards[#hand.cards + 1] = c end
    self:advanceHand()
    return true
end

-- Split: two hands, each dealt a second card. It counts as one more hand played.
function Game:split()
    if not self:canSplit() then return false end
    local s = self.state
    local st = BJ.stats()
    st.handsPlayed = st.handsPlayed + 1
    local c0, c1 = s.hands[1].cards[1], s.hands[1].cards[2]
    local aces = c0.rank == 1
    local e0 = popCard(s, true) or c0
    local e1 = popCard(s, true) or c1
    s.hands = { { cards = { c0, e0 }, splitAce = aces or nil }, { cards = { c1, e1 }, splitAce = aces or nil } }
    s.active = 1
    -- Split Aces wait for the screen's auto-resolve; a made 21 moves on now.
    if not aces and BJ.handValue(s.hands[1].cards) == 21 then self:advanceHand() end
    return true
end

-- The dealer's turn (the Mac's executeDealerTurn): the hole card turns over, the dealer
-- draws to 17 while a player hand is live, then every hand is settled.
function Game:dealerTurn()
    local s = self.state
    if s.phase ~= "playing" then return false end
    if s.dealer[2] then s.dealer[2].up = true end
    local allBust = true
    for _, h in ipairs(s.hands) do if not isBust(h) then allBust = false end end
    if not self:playerHasNatural() and not allBust then
        while BJ.handValue(s.dealer) < 17 do
            local c = popCard(s, true)
            if not c then break end
            s.dealer[#s.dealer + 1] = c
        end
    end
    self:settle()
    s.phase = "result"
    return true
end

-- The Mac's evaluateAllHands, without the money. Sets self.justWon / self.wonBefore for
-- the screen's sound and milestone banners.
function Game:settle()
    local s = self.state
    local st = BJ.stats()
    local dealerValue = BJ.handValue(s.dealer)
    local dealerBJ = #s.dealer == 2 and dealerValue == 21
    self.wonBefore = st.handsWon
    local anyBJ, anyWin, allPush, allBust = false, false, #s.hands > 0, #s.hands > 0
    local roundWon, roundLost = false, false
    for _, hand in ipairs(s.hands) do
        local v = BJ.handValue(hand.cards)
        local playerBJ = isNatural(hand) and #s.hands == 1   -- only an unsplit hand
        local result
        if playerBJ and dealerBJ then
            result = "push"
        elseif playerBJ then
            result = "blackjack"
        elseif v > 21 then
            result = "bust"
        elseif dealerBJ or (dealerValue > v and dealerValue <= 21) then
            result = "loss"
        elseif dealerValue > 21 or v > dealerValue then
            result = "win"
        else
            result = "push"
        end
        hand.result = result
        if result == "push" then
            st.pushes = st.pushes + 1
        elseif result == "blackjack" then
            st.blackjacks = st.blackjacks + 1
            st.handsWon = st.handsWon + 1
        elseif result == "win" then
            st.handsWon = st.handsWon + 1
        else
            st.handsLost = st.handsLost + 1
        end
        if result == "blackjack" then anyBJ = true end
        if result == "win" or result == "blackjack" then anyWin, roundWon = true, true end
        if result == "loss" or result == "bust" then roundLost = true end
        if result ~= "push" then allPush = false end
        if v <= 21 then allBust = false end
    end
    if anyBJ then
        s.outcome = "blackjack"
    elseif anyWin then
        s.outcome = "win"
    elseif allPush then
        s.outcome = "push"
    elseif allBust then
        s.outcome = "bust"
    else
        s.outcome = "loss"
    end
    if roundWon and not roundLost then
        st.currentStreak = st.currentStreak + 1
        if st.currentStreak > st.longestStreak then st.longestStreak = st.currentStreak end
    elseif roundLost then
        st.currentStreak = 0
    end
    if anyWin then self.justWon = true end
end

-- The round is a win (the result box glows and shows the streak).
function Game:isWinRound()
    local o = self.state.outcome
    return self.state.phase == "result" and (o == "blackjack" or o == "win")
end

-- Back to the Deal screen without touching the stats (the Mac's resetIfRoundOver):
-- coming back to a finished hand from another tab.
function Game:resetHandDisplay()
    self.state = freshState()
end

---------------------------------------------------------------------------
-- Saving an unfinished hand. Only a hand being played is kept; a finished one goes back
-- to the Deal screen after /reload.
---------------------------------------------------------------------------
BJ.SAVE_VERSION = 1

local function copyCards(list)
    local out = {}
    for i, c in ipairs(list) do out[i] = { id = c.id, suit = c.suit, rank = c.rank, up = c.up and true or false } end
    return out
end

function BJ.save(g)
    if not g or g.state.phase ~= "playing" then return nil end
    local s = g.state
    local hands = {}
    for i, h in ipairs(s.hands) do
        hands[i] = { cards = copyCards(h.cards), doubled = h.doubled and true or nil, splitAce = h.splitAce and true or nil }
    end
    return { v = BJ.SAVE_VERSION, hands = hands, active = s.active, dealer = copyCards(s.dealer), deck = copyCards(s.deck) }
end

function BJ.load(t, random)
    if type(t) ~= "table" or t.v ~= BJ.SAVE_VERSION or type(t.hands) ~= "table" or type(t.dealer) ~= "table"
        or type(t.deck) ~= "table" then
        return nil
    end
    if #t.hands < 1 or #t.hands > 2 or #t.dealer ~= 2 then return nil end
    local active = tonumber(t.active)
    if not active or active < 1 or active > #t.hands then return nil end
    local seen, count = {}, 0
    local lists = { t.dealer, t.deck }
    for _, h in ipairs(t.hands) do
        if type(h) ~= "table" or type(h.cards) ~= "table" or #h.cards < 2 then return nil end
        lists[#lists + 1] = h.cards
    end
    for _, list in ipairs(lists) do
        for _, c in ipairs(list) do
            -- Same card check as Solitaire's (ids 1-52 and a real rank and suit).
            if not ns.Klondike.validCard(c) or seen[c.id] then return nil end
            seen[c.id] = true
            count = count + 1
        end
    end
    if count ~= 52 then return nil end
    local g = BJ.new(random)
    local s = g.state
    s.dealer = copyCards(t.dealer)
    s.dealer[1].up = true
    s.dealer[2].up = false   -- still the hole card: the dealer hasn't played
    s.deck = copyCards(t.deck)
    for i, h in ipairs(t.hands) do
        local cards = copyCards(h.cards)
        for _, c in ipairs(cards) do c.up = true end
        s.hands[i] = { cards = cards, doubled = h.doubled == true or nil, splitAce = h.splitAce == true or nil }
    end
    s.active = active
    s.phase = "playing"
    -- The game always moves past a finished hand at once, so a save sitting on one is
    -- refused, unless it's waiting for the screen's auto-resolve (which the screen
    -- schedules again on load).
    if isComplete(s.hands[s.active]) and not g:autoResolveDelay() then return nil end
    return g
end
