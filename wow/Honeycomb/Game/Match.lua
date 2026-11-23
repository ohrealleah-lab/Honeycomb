-- One Honeycomb match: hands, turns, placements and the result. No UI here, so it runs
-- in the offline tests. Mirrors the flow in HoneycombViewModel.swift.
--
-- Stage 2 covers a plain match (no rules) against Honey Bee (Medium). Rules, the other
-- difficulties, Sudden Death, Take a Card and the rest arrive in later stages.
local _, ns = ...
local Board, AI, Cards = ns.Board, ns.AI, ns.Cards
local PLAYER, OPPONENT = Board.PLAYER, Board.OPPONENT

local Match = {}
Match.__index = Match
ns.Match = Match

-- Who moved first last match, for the app's "no more than 3 in a row" coin toss.
local lastStarterWasPlayer, starterStreak = nil, 0

local function copyList(list)
    local out = {}
    for k = 1, #list do out[k] = list[k] end
    return out
end

-- Each difficulty's normal star make-up (HoneycombViewModel.normalComposition).
function Match.composition(difficulty)
    local r = Cards.random(100) <= 20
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

function Match.rollOpponentDeck(difficulty)
    local deck = {}
    for _, part in ipairs(Match.composition(difficulty)) do
        for _, c in ipairs(Cards.randomCards(part[1], part[2])) do deck[#deck + 1] = c end
    end
    return Cards.shuffled(deck)
end

-- Fair coin toss, except the same side never starts more than 3 matches in a row.
local function tossForFirstMove()
    local playerStarts
    if starterStreak >= 3 and lastStarterWasPlayer ~= nil then
        playerStarts = not lastStarterWasPlayer
    else
        playerStarts = Cards.random(2) == 1
    end
    if lastStarterWasPlayer ~= nil and lastStarterWasPlayer == playerStarts then
        starterStreak = starterStreak + 1
    else
        starterStreak = 1
    end
    lastStarterWasPlayer = playerStarts
    return playerStarts
end

-- opts: playerDeck, opponentDeck (lists of card data), difficulty, rules (set),
-- playerStarts (optional; otherwise the coin toss).
function Match.new(opts)
    local m = setmetatable({}, Match)
    m.difficulty = opts.difficulty or "medium"
    m.rules = opts.rules or {}
    m.board = Board.new(opts.adSuits)
    m.playerHand = copyList(opts.playerDeck)
    m.opponentHand = copyList(opts.opponentDeck)
    m.playerStartingDeck = copyList(opts.playerDeck)
    m.opponentStartingDeck = copyList(opts.opponentDeck)
    local starts = opts.playerStarts
    if starts == nil then starts = tossForFirstMove() end
    m.playerStarted = starts
    m.turn = starts and PLAYER or OPPONENT
    m.state = "playing"
    m.outcome = nil         -- "win" | "loss" | "tie" once the board is full
    m.lastFlips = {}
    return m
end

function Match:isPlayerTurn() return self.state == "playing" and self.turn == PLAYER end

-- Cards on the board owned by each side plus cards still in hand.
function Match:scores()
    return Board.score(self.board, PLAYER) + #self.playerHand,
           Board.score(self.board, OPPONENT) + #self.opponentHand
end

function Match:settle()
    if not Board.isFull(self.board) then return end
    local p, o = self:scores()
    self.state = "over"
    if p > o then self.outcome = "win" elseif p < o then self.outcome = "loss" else self.outcome = "tie" end
end

-- Plays hand card `handIndex` of `side` into `cell`. Returns the flipped cells, or
-- nil if the move isn't allowed.
function Match:play(side, handIndex, cell)
    if self.state ~= "playing" or self.turn ~= side then return nil end
    local hand = side == PLAYER and self.playerHand or self.opponentHand
    local card = hand[handIndex]
    if not card or not cell or cell < 1 or cell > 9 or Board.cell(self.board, cell) then return nil end
    table.remove(hand, handIndex)
    local flips = Board.place(self.board, cell, card, side, self.rules)
    self.lastFlips = flips
    self.lastMove = { side = side, cell = cell, card = card }
    self.turn = side == PLAYER and OPPONENT or PLAYER
    self:settle()
    return flips
end

function Match:playerPlay(handIndex, cell) return self:play(PLAYER, handIndex, cell) end

-- Everything the computer needs to pick its move, as of now (a snapshot, so the
-- search can run over several frames while nothing else changes).
-- Without the Open rules the computer can't see the player's hand (the app's fairness
-- rule): those cards count as unknown.
function Match:aiRequest()
    local hands = {}
    for k = 1, #self.opponentHand do hands[k] = k end
    return {
        difficulty = self.difficulty,
        board = Board.copy(self.board),
        opponentDeck = copyList(self.opponentHand),
        playerDeck = {},
        unknown = #self.playerHand,
        hands = hands,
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
