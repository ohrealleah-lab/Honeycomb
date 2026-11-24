-- One Honeycomb match: setup, hands, turns, placements, the rules that live outside the
-- capture engine (Nectar Exchange, Clear Skies/Scouting Party, Hierarchy/Frenzy,
-- Capped Brood, Swarm to the Death) and the result. No UI here, so it runs in the
-- offline tests. Mirrors HoneycombViewModel.swift.
--
-- A turn is a few steps, so the UI can pause between them for animations, as the app
-- does:  place  ->  tickCappedBrood / revealCells  ->  afterPlacement.
-- `playFull` runs all the steps at once (the app's headless mode; used by the tests).
local _, ns = ...
local Board, AI, Cards, Rules = ns.Board, ns.AI, ns.Cards, ns.Rules
local PLAYER, OPPONENT = Board.PLAYER, Board.OPPONENT

local Match = {}
Match.__index = Match
ns.Match = Match

local function other(side) return side == PLAYER and OPPONENT or PLAYER end
Match.other = other

-- Who moved first last match, for the app's "no more than 3 in a row" coin toss.
local lastStarterWasPlayer, starterStreak = nil, 0

-- A card in a hand: its data plus its true owner (which differs from the side holding
-- it only after Nectar Exchange). Each is a unique table, so it identifies the card even
-- when both sides hold the same card data.
local function newCard(data, owner) return { data = data, orig = owner } end

local function copyList(list)
    local out = {}
    for k = 1, #list do out[k] = list[k] end
    return out
end

local function indexOf(list, item)
    for k = 1, #list do if list[k] == item then return k end end
    return nil
end

---------------------------------------------------------------------------
-- The opponent's deck (rollOpponentDeck)
---------------------------------------------------------------------------

-- Each difficulty's normal star make-up (normalComposition).
function Match.composition(difficulty)
    local r = Rules.randomFloat() < 0.2
    if difficulty == "easy" then
        return { { 1, 3 }, { 2, 1 }, { r and 3 or 2, 1 } }
    elseif difficulty == "medium" then
        return { { 2, 4 }, { r and 4 or 3, 1 } }
    elseif difficulty == "hard" then
        return { { 3, 3 }, { 4, 1 }, { 5, 1 } }
    else
        return { { 3, 2 }, { 4, 1 }, { 5, 2 } }
    end
end

-- Under Inversion low stats win, so the opponent's deck comes from low tiers
-- (reverseComposition).
function Match.reverseComposition(difficulty)
    if difficulty == "hard" then return { { 1, 2 }, { 2, 3 } } end
    if difficulty == "ultraHard" then return { { 1, 5 } } end
    return Match.composition(difficulty)
end

-- Picks `count` cards of a star tier, favoring cards that are strong under the
-- current rules and spreading their strongest sides (HoneycombDatabase.rulesAwareCards).
function Match.rulesAwareCards(stars, count, preferLowStats)
    local pool = {}
    for _, c in ipairs(ns.CARDS) do if c.stars == stars then pool[#pool + 1] = c end end
    if #pool == 0 then return {} end
    local function score(st)
        local total = st[1] + st[2] + st[3] + st[4]
        local mean = total / 4
        local var = 0
        for k = 1, 4 do var = var + (st[k] - mean) ^ 2 end
        return total + var / 4
    end
    local remaining = {}
    local minS, maxS = math.huge, -math.huge
    for _, c in ipairs(pool) do
        local s = score(c.stats)
        remaining[#remaining + 1] = { c = c, s = s }
        if s < minS then minS = s end
        if s > maxS then maxS = s end
    end
    local range = math.max(maxS - minS, 0.0001)
    local function suitability(s)
        local n = (s - minS) / range
        return 0.2 + (preferLowStats and (1 - n) or n)
    end
    local function dominantEdge(c)
        local best = 1
        for k = 2, 4 do if c.stats[k] > c.stats[best] then best = k end end
        return best
    end
    local edgeCounts = { 0, 0, 0, 0 }
    local out = {}
    for _ = 1, count do
        if #remaining == 0 then
            out[#out + 1] = pool[Rules.random(#pool)]
        else
            local weights, total = {}, 0
            for k, e in ipairs(remaining) do
                weights[k] = suitability(e.s) / (edgeCounts[dominantEdge(e.c)] + 1)
                total = total + weights[k]
            end
            local r = Rules.randomFloat() * total
            local chosen = #remaining
            for k, w in ipairs(weights) do
                if r < w then chosen = k break end
                r = r - w
            end
            local c = table.remove(remaining, chosen).c
            edgeCounts[dominantEdge(c)] = edgeCounts[dominantEdge(c)] + 1
            out[#out + 1] = c
        end
    end
    return out
end

-- owned: set of card ids the player owns (nil to skip the "something new to win" swap).
function Match.rollOpponentDeck(difficulty, ruleSet, adSuits, owned)
    ruleSet = ruleSet or {}
    local preferLow = ruleSet.reverse and true or false
    local comp = preferLow and Match.reverseComposition(difficulty) or Match.composition(difficulty)
    -- Merge repeated tiers so one tier is drawn in one go.
    local tiers, order = {}, {}
    for _, part in ipairs(comp) do
        if not tiers[part[1]] then tiers[part[1]] = 0; order[#order + 1] = part[1] end
        tiers[part[1]] = tiers[part[1]] + part[2]
    end
    local deck = {}
    for _, stars in ipairs(order) do
        for _, c in ipairs(Match.rulesAwareCards(stars, tiers[stars], preferLow)) do deck[#deck + 1] = c end
    end
    deck = Cards.shuffled(deck)

    -- If you already own all 5, swap one for a card you don't own, so a win can pay off.
    if owned then
        local allOwned = true
        for _, c in ipairs(deck) do if not owned[c.id] then allOwned = false end end
        if allOwned then
            for i, c in ipairs(deck) do
                local unowned = {}
                for _, x in ipairs(ns.CARDS) do
                    if x.stars == c.stars and not owned[x.id] then unowned[#unowned + 1] = x end
                end
                if #unowned > 0 then
                    deck[i] = unowned[Rules.random(#unowned)]
                    break
                end
            end
        end
    end

    -- Killer Bee under Pollination holds at least 3 cards of the boosted suit.
    if difficulty == "ultraHard" and ruleSet.ascension and adSuits and next(adSuits) then
        local matching = 0
        for _, c in ipairs(deck) do if adSuits[c.suit] then matching = matching + 1 end end
        if matching < 3 then
            local idx = {}
            for i, c in ipairs(deck) do if not adSuits[c.suit] then idx[#idx + 1] = i end end
            table.sort(idx, function(a, b)
                if deck[a].stars ~= deck[b].stars then return deck[a].stars < deck[b].stars end
                return a < b
            end)
            for _, i in ipairs(idx) do
                if matching >= 3 then break end
                local used = {}
                for _, c in ipairs(deck) do used[c.id] = true end
                local candidates = {}
                for _, x in ipairs(ns.CARDS) do
                    if x.stars == deck[i].stars and adSuits[x.suit] and not used[x.id] then
                        candidates[#candidates + 1] = x
                    end
                end
                if #candidates > 0 then
                    deck[i] = candidates[Rules.random(#candidates)]
                    matching = matching + 1
                end
            end
        end
    end
    return deck
end

---------------------------------------------------------------------------
-- Setup
---------------------------------------------------------------------------

-- Fair coin toss, except the same side never starts more than 3 matches in a row.
local function tossForFirstMove()
    local playerStarts
    if starterStreak >= 3 and lastStarterWasPlayer ~= nil then
        playerStarts = not lastStarterWasPlayer
    else
        playerStarts = Rules.random(2) == 1
    end
    if lastStarterWasPlayer ~= nil and lastStarterWasPlayer == playerStarts then
        starterStreak = starterStreak + 1
    else
        starterStreak = 1
    end
    lastStarterWasPlayer = playerStarts
    return playerStarts
end

-- A rematch hands the first move to whoever didn't have it last match.
function Match.alternateStarter()
    local playerStarts = true
    if lastStarterWasPlayer ~= nil then playerStarts = not lastStarterWasPlayer end
    if lastStarterWasPlayer ~= nil and lastStarterWasPlayer == playerStarts then
        starterStreak = starterStreak + 1
    else
        starterStreak = 1
    end
    lastStarterWasPlayer = playerStarts
    return playerStarts
end

-- Clear Skies shows every card; Scouting Party shows 3 random ones. `eventual` is the
-- hand as it will be after Nectar Exchange.
local function openSet(ruleSet, eventual)
    local set = {}
    if ruleSet.allOpen then
        for _, c in ipairs(eventual) do set[c] = true end
    elseif ruleSet.threeOpen then
        for k, c in ipairs(Cards.shuffled(eventual)) do if k <= 3 then set[c] = true end end
    end
    return set
end

-- opts: playerDeck, opponentDeck (lists of card data), difficulty, ruleList (rule names
-- in order), adSuits (Pollination/Smoked Out suit set), playerStarts (optional).
function Match.new(opts)
    local m = setmetatable({}, Match)
    m.difficulty = opts.difficulty or "medium"
    m.ruleList = copyList(opts.ruleList or {})
    m.rules = Rules.set(m.ruleList)
    m.adSuits = opts.adSuits or {}
    m.board = Board.new(m.adSuits)
    m.playerHand, m.opponentHand = {}, {}
    for _, d in ipairs(opts.playerDeck) do m.playerHand[#m.playerHand + 1] = newCard(d, PLAYER) end
    for _, d in ipairs(opts.opponentDeck) do m.opponentHand[#m.opponentHand + 1] = newCard(d, OPPONENT) end
    m.playerStartingDeck = copyList(m.playerHand)
    m.opponentStartingDeck = copyList(m.opponentHand)
    m.cellCard = {}          -- cell -> the hand card placed there
    m.bombTimers = {}        -- cell -> turns left before a Capped Brood card flips
    m.chaos = {}             -- side -> the hand index Frenzy requires this turn
    m.suddenDeathRounds = 0
    m.capturedThisMatch = 0
    m.noStress = opts.noStress or false   -- No Stress Mode for this match (no stealing)

    -- Nectar Exchange: one random card from each hand trades places before the first turn.
    if m.rules.swap and #m.playerHand > 0 and #m.opponentHand > 0 then
        local p = m.playerHand[Rules.random(#m.playerHand)]
        local o = m.opponentHand[Rules.random(#m.opponentHand)]
        m.pendingSwap = { playerCard = p, opponentCard = o }
    end
    local eventualOpp, eventualPl = copyList(m.opponentHand), copyList(m.playerHand)
    if m.pendingSwap then
        local s = m.pendingSwap
        eventualOpp[indexOf(eventualOpp, s.opponentCard)] = s.playerCard
        eventualPl[indexOf(eventualPl, s.playerCard)] = s.opponentCard
    end
    -- openOpponent: the opponent's cards you can see. openPlayer: yours the computer can see.
    m.openOpponent = openSet(m.rules, eventualOpp)
    m.openPlayer = openSet(m.rules, eventualPl)
    if m.pendingSwap then
        -- A traded card stays known to the side that gave it away.
        local s = m.pendingSwap
        local visible = m.openOpponent[s.playerCard]
        m.openOpponent[s.playerCard] = true
        if visible then m.openOpponent[s.opponentCard] = true end
        visible = m.openPlayer[s.opponentCard]
        m.openPlayer[s.opponentCard] = true
        if visible then m.openPlayer[s.playerCard] = true end
    end

    local starts = opts.playerStarts
    if starts == nil then starts = tossForFirstMove() end
    m.playerStarted = starts
    m.turn = starts and PLAYER or OPPONENT
    m.state = "playing"      -- "playing" | "suddenDeath" (waiting to restart) | "over"
    m.outcome = nil          -- "win" | "loss" | "tie"
    m:rerollChaos(m.turn)
    return m
end

-- Carries out Nectar Exchange's trade (the UI calls this when its animation lands).
function Match:applySwap()
    local s = self.pendingSwap
    if not s then return end
    local pi, oi = indexOf(self.playerHand, s.playerCard), indexOf(self.opponentHand, s.opponentCard)
    if pi and oi then
        self.playerHand[pi], self.opponentHand[oi] = s.opponentCard, s.playerCard
    end
    self.swapResult = s
    self.pendingSwap = nil
end

function Match:hand(side) return side == PLAYER and self.playerHand or self.opponentHand end

---------------------------------------------------------------------------
-- Undo: a snapshot from before your move, restored whole (your move and the
-- opponent's answer both go away), like the app's HoneycombSnapshot.
---------------------------------------------------------------------------
local function copySet(set)
    local out = {}
    for k, v in pairs(set) do out[k] = v end
    return out
end

function Match:snapshot()
    return {
        board = Board.copy(self.board),
        playerHand = copyList(self.playerHand), opponentHand = copyList(self.opponentHand),
        openOpponent = copySet(self.openOpponent), openPlayer = copySet(self.openPlayer),
        turn = self.turn, chaos = copySet(self.chaos), cellCard = copySet(self.cellCard),
        bombTimers = copySet(self.bombTimers), captured = self.capturedThisMatch,
        lastPlacer = self.lastPlacer,
    }
end

function Match:restore(s)
    self.board = Board.copy(s.board)
    self.playerHand, self.opponentHand = copyList(s.playerHand), copyList(s.opponentHand)
    self.openOpponent, self.openPlayer = copySet(s.openOpponent), copySet(s.openPlayer)
    self.turn, self.chaos, self.cellCard = s.turn, copySet(s.chaos), copySet(s.cellCard)
    self.bombTimers, self.capturedThisMatch = copySet(s.bombTimers), s.captured
    self.lastPlacer = s.lastPlacer
    self.awaitingFinish = false
end
function Match:isPlayerTurn() return self.state == "playing" and self.turn == PLAYER and not self.awaitingFinish end

-- Can the player see this card of the opponent's? / Can the computer see this one of yours?
function Match:isOpponentCardVisible(card) return self.openOpponent[card] == true end
function Match:isPlayerCardVisibleToOpponent(card) return self.openPlayer[card] == true end

---------------------------------------------------------------------------
-- Hierarchy (Order) and Frenzy (Chaos)
---------------------------------------------------------------------------
function Match:rerollChaos(side)
    if not self.rules.chaos then return end
    local n = #self:hand(side)
    self.chaos[side] = n > 0 and Rules.random(n) or nil
end

-- The one hand index `side` must play this turn, or nil if any card may be played.
function Match:mandated(side)
    if self.rules.order then return #self:hand(side) > 0 and 1 or nil end
    if self.rules.chaos then return self.chaos[side] end
    return nil
end

function Match:eligible(side)
    local k = self:mandated(side)
    if k then return { k } end
    local out = {}
    for i = 1, #self:hand(side) do out[i] = i end
    return out
end

---------------------------------------------------------------------------
-- A turn
---------------------------------------------------------------------------

-- Step 1: puts hand card `k` of `side` on `cell`. Returns the flipped cells, or nil if
-- the move isn't allowed. Under Capped Brood each side's first card goes down face
-- down for 3 turns and captures nothing yet.
function Match:place(side, k, cell)
    if self.state ~= "playing" or self.turn ~= side or self.awaitingFinish or self.pendingSwap then return nil end
    local hand = self:hand(side)
    local card = hand[k]
    if not card or not cell or cell < 1 or cell > 9 or Board.cell(self.board, cell) then return nil end
    local mandated = self:mandated(side)
    if mandated and mandated ~= k then return nil end
    table.remove(hand, k)
    if self.rules.chaos then self.chaos[side] = nil end
    local cappedBrood = self.rules.bombShelter and #hand == 4
    local flips = Board.place(self.board, cell, card.data, side, self.rules, cappedBrood, cappedBrood, card.orig)
    if cappedBrood then self.bombTimers[cell] = 3 end
    self.cellCard[cell] = card
    self.lastPlacer = side
    self.lastMove = { side = side, cell = cell, card = card, cappedBrood = cappedBrood }
    -- Cards flipped this match by either side's placements (the app's
    -- sessionCardsCaptured, the "Total Cards Flipped" statistic).
    self.capturedThisMatch = (self.capturedThisMatch or 0) + #flips
    self.awaitingFinish = true
    return flips
end

-- Step 2: counts down every face-down Capped Brood card except the one just placed.
-- Returns the cells whose card should turn over now.
function Match:tickCappedBrood(exceptCell)
    local due = {}
    for cell = 1, 9 do
        local t = self.bombTimers[cell]
        if t and cell ~= exceptCell then
            local _, _, _, _, fd = Board.cell(self.board, cell)
            if fd then
                if t - 1 <= 0 then
                    due[#due + 1] = cell
                    self.bombTimers[cell] = nil
                else
                    self.bombTimers[cell] = t - 1
                end
            end
        end
    end
    return due
end

-- Turns face-down cards over; each captures like a card just placed. Returns all flipped
-- cells and the cells whose reveal captured something.
function Match:revealCells(cells)
    local flips, attackers = {}, {}
    for _, cell in ipairs(cells) do
        self.bombTimers[cell] = nil
        local f = Board.reveal(self.board, cell, self.rules)
        if #f > 0 then attackers[#attackers + 1] = cell end
        for _, x in ipairs(f) do flips[#flips + 1] = x end
    end
    return flips, attackers
end

-- Who owns each face-down cell, for the reveal banners.
function Match:cellOwner(cell) return select(2, Board.cell(self.board, cell)) end

-- Cards on the board owned by each side plus cards still in hand.
function Match:scores()
    return Board.score(self.board, PLAYER) + #self.playerHand,
           Board.score(self.board, OPPONENT) + #self.opponentHand
end

function Match:settle()
    local p, o = self:scores()
    if p > o then
        self.state, self.outcome = "over", "win"
    elseif p < o then
        self.state, self.outcome = "over", "loss"
    elseif self.rules.suddenDeath then
        self.state = "suddenDeath"
    else
        self.state, self.outcome = "over", "tie"
    end
    return self.state
end

-- Step 3: ends the turn. Returns "next" (the other side's turn), "endReveal" (board full
-- with Capped Brood cards still face down: reveal them, then settle), "over", or
-- "suddenDeath" (a draw under Swarm to the Death: restart with startSuddenDeath).
function Match:afterPlacement()
    self.awaitingFinish = false
    if Board.isFull(self.board) then
        if self.rules.bombShelter then
            -- Like the Mac (checkWinCondition): with Capped Brood the end always goes
            -- through the reveal step, even with nothing left face down. The turn passes
            -- before it settles there, so if it ends in a draw the side that placed last
            -- starts the restart (Mac is the reference; it looks accidental there).
            self.lastPlacerStartsRestart = true
            return "endReveal"
        end
        return self:settle()
    end
    self.turn = other(self.lastPlacer)
    self:rerollChaos(self.turn)
    return "next"
end

-- When the board fills, face-down cards are revealed: the starting side's first, then
-- the other side's. The side with no cards left in hand is the one that started.
function Match:endRevealGroups()
    local starter = #self.playerHand == 0 and PLAYER or OPPONENT
    local first, second = {}, {}
    for cell = 1, 9 do
        local _, owner, _, _, fd = Board.cell(self.board, cell)
        if fd then
            if owner == starter then first[#first + 1] = cell else second[#second + 1] = cell end
        end
    end
    return first, second
end

-- Swarm to the Death: the cards each side owns become its new hand and the match
-- restarts, the side that didn't place the last card going first.
function Match:startSuddenDeath()
    local p, o = {}, {}
    for cell = 1, 9 do
        local _, owner = Board.cell(self.board, cell)
        local card = self.cellCard[cell]
        if card then
            if owner == PLAYER then p[#p + 1] = card else o[#o + 1] = card end
        end
    end
    for _, c in ipairs(self.playerHand) do p[#p + 1] = c end
    for _, c in ipairs(self.opponentHand) do o[#o + 1] = c end
    -- Cards that were on the board (or already shown) stay known to both sides.
    local known = {}
    for c in pairs(self.openOpponent) do known[c] = true end
    for c in pairs(self.openPlayer) do known[c] = true end
    for cell = 1, 9 do if self.cellCard[cell] then known[self.cellCard[cell]] = true end end
    self.openOpponent, self.openPlayer = {}, {}
    for _, c in ipairs(o) do if known[c] then self.openOpponent[c] = true end end
    for _, c in ipairs(p) do if known[c] then self.openPlayer[c] = true end end

    self.playerHand, self.opponentHand = p, o
    self.board = Board.new(self.adSuits)
    self.cellCard, self.bombTimers, self.chaos = {}, {}, {}
    self.suddenDeathRounds = self.suddenDeathRounds + 1
    self.state = "playing"
    if self.lastPlacerStartsRestart then self.turn = self.lastPlacer else self.turn = other(self.lastPlacer) end
    self.lastPlacerStartsRestart = nil
    self:rerollChaos(self.turn)
end

-- Every step of a turn at once, including Capped Brood reveals and Sudden Death
-- restarts. Returns the flips of the placement, or nil if the move isn't allowed.
function Match:playFull(side, k, cell)
    local flips = self:place(side, k, cell)
    if not flips then return nil end
    local due = self:tickCappedBrood(cell)
    if #due > 0 then self:revealCells(due) end
    local step = self:afterPlacement()
    if step == "endReveal" then
        local first, second = self:endRevealGroups()
        self:revealCells(first)
        self:revealCells(second)
        step = self:settle()
    end
    if step == "suddenDeath" then self:startSuddenDeath() end
    return flips
end

---------------------------------------------------------------------------
-- The computer's move
---------------------------------------------------------------------------

-- A snapshot of everything the computer needs (so the search can run over several
-- frames). It sees only the player's cards that an Open rule has shown; the rest count
-- as unknown (the app's fairness rule).
function Match:aiRequest()
    local visible, unknown = {}, 0
    for _, c in ipairs(self.playerHand) do
        if self.openPlayer[c] then visible[#visible + 1] = c.data else unknown = unknown + 1 end
    end
    local deck = {}
    for k, c in ipairs(self.opponentHand) do deck[k] = c.data end
    return {
        difficulty = self.difficulty,
        board = Board.copy(self.board),
        opponentDeck = deck,
        playerDeck = visible,
        unknown = unknown,
        hands = self:eligible(OPPONENT),
        empties = Board.empties(self.board),
        rules = self.rules,
    }
end

-- Runs the computer's search for a request (call inside a coroutine to spread it over
-- frames). Returns handIndex, cell.
function Match.computeAIMove(req)
    return AI.computeMove(req.difficulty, req.board, req.opponentDeck, req.playerDeck,
        req.unknown, req.hands, req.empties, req.rules)
end
