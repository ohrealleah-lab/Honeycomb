-- Beecell (Freecell, 1 deck only on WoW), a port of the Mac's BeecellViewModel.swift
-- (shared/Beecell/): all 52 cards dealt face up into 8 columns, 4 free cells, 4
-- foundations; runs move as far as the free cells and empty columns allow ("supermove");
-- +10 for each card up, -15 (never below 0) for taking one back down; autocomplete once
-- every remaining card can safely go up; "no moves left"; win streaks and stats.
--
-- Pure game logic, like Game/Klondike.lua. Cards are { id, suit, rank, up = true }.
-- Pile references are { kind = "cell"|"foundation"|"tableau", i = n }.
local _, ns = ...

local B = {}
ns.Beecell = B

local function isRed(c) return c.suit == "H" or c.suit == "D" end

local function copyList(list)
    local out = {}
    for i, c in ipairs(list) do out[i] = { id = c.id, suit = c.suit, rank = c.rank, up = true } end
    return out
end

function B.copyState(s)
    local t = {}
    for k, v in pairs(s) do t[k] = v end
    t.cells, t.foundations, t.tableau = {}, {}, {}
    for i = 1, 4 do t.cells[i] = copyList(s.cells[i]) end
    for i = 1, 4 do t.foundations[i] = copyList(s.foundations[i]) end
    for i = 1, 8 do t.tableau[i] = copyList(s.tableau[i]) end
    return t
end

---------------------------------------------------------------------------
-- Saved data (HoneycombDB.beecell): statistics and high score
---------------------------------------------------------------------------
function B.db()
    local d = ns.Profile.tableAt(HoneycombDB, "beecell")
    ns.Profile.tableAt(d, "stats")
    for _, k in ipairs({ "gamesPlayed", "gamesWon", "currentStreak", "longestStreak", "highScore",
                         "shortestWinTime", "totalWinningTime", "winningGamesCount" }) do
        d.stats[k] = tonumber(d.stats[k]) or 0
    end
    return d
end
function B.stats() return B.db().stats end

local function noStress() return ns.Profile.settings().noStressMode end

---------------------------------------------------------------------------
-- A game
---------------------------------------------------------------------------
local Game = {}
Game.__index = Game
B.Game = Game

function B.new(random)
    local g = setmetatable({}, Game)
    g.random = random or math.random
    g.undo = {}
    g.movedThisDeal = false
    g:deal()
    return g
end

function Game:deal()
    local st = B.stats()
    if self.state and (self.state.moves > 0 or self.movedThisDeal) and not self.state.won then
        st.currentStreak = 0
    end
    self.movedThisDeal = false
    -- The very first deal ever: the screen shows its banner (feature 12).
    if st.gamesPlayed == 0 then self.firstEver = true end
    st.gamesPlayed = st.gamesPlayed + 1
    self.undo = {}
    self.lastMove = nil
    local deck = {}
    for _, suit in ipairs({ "H", "D", "S", "C" }) do
        for rank = 1, 13 do deck[#deck + 1] = { id = #deck + 1, suit = suit, rank = rank, up = true } end
    end
    for i = #deck, 2, -1 do
        local j = self.random(i)
        deck[i], deck[j] = deck[j], deck[i]
    end
    local tableau = {}
    for i = 1, 8 do tableau[i] = {} end
    for k, c in ipairs(deck) do
        local col = tableau[(k - 1) % 8 + 1]
        col[#col + 1] = c
    end
    self.state = {
        cells = { {}, {}, {}, {} }, foundations = { {}, {}, {}, {} }, tableau = tableau,
        score = 0, moves = 0, seconds = 0, timerOn = false, won = false,
    }
    self.untimed = false
    self.stuck, self.autocomplete = false, false
    self.initial = B.copyState(self.state)
end

function Game:restart()
    if not self.initial then return end
    if self.state.won then
        self.movedThisDeal = false
        local st = B.stats()
        st.gamesPlayed = st.gamesPlayed + 1
    end
    self:stopTimer()
    self.undo = {}
    self.lastMove = nil
    self.state = B.copyState(self.initial)
    self.untimed = false
    self.stuck, self.autocomplete = false, false
end

function Game:inProgress() return self.state.moves > 0 and not self.state.won end

-- Timer (ticked by the UI while its panel is on screen).
function Game:startTimer()
    if noStress() then
        self.untimed = true
        return
    end
    self.state.timerOn = true
end
function Game:stopTimer() self.state.timerOn = false end
function Game:tick()
    if self.state.timerOn and not self.state.won then self.state.seconds = self.state.seconds + 1 end
end
function Game:noStressChanged()
    local s = self.state
    if s.moves > 0 and not s.won then self.untimed = true end
    if not noStress() then
        if s.moves > 0 and not s.won then self:startTimer() end
    elseif s.timerOn then
        self:stopTimer()
        s.seconds = 0
    end
end

---------------------------------------------------------------------------
-- Moves
---------------------------------------------------------------------------
function Game:pile(ref)
    local s = self.state
    if ref.kind == "cell" then return s.cells[ref.i] end
    if ref.kind == "foundation" then return s.foundations[ref.i] end
    return s.tableau[ref.i]
end

local function top(list) return list[#list] end

function Game:emptyCells()
    local n = 0
    for i = 1, 4 do if #self.state.cells[i] == 0 then n = n + 1 end end
    return n
end
function Game:emptyColumns()
    local n = 0
    for i = 1, 8 do if #self.state.tableau[i] == 0 then n = n + 1 end end
    return n
end

-- The longest run that can move: (empty cells + 1) x 2^(empty columns), not counting the
-- column it's going to.
function Game:maxMove(toEmpty)
    local e, c = self:emptyCells(), self:emptyColumns()
    if toEmpty then c = math.max(0, c - 1) end
    return (e + 1) * (2 ^ c)
end

function Game:isRun(cards)
    if #cards == 0 then return false end
    for i = 1, #cards - 1 do
        if cards[i].rank ~= cards[i + 1].rank + 1 or isRed(cards[i]) == isRed(cards[i + 1]) then return false end
    end
    return true
end

function Game:isValidMove(cards, ref)
    local first = cards[1]
    if not first or not self:isRun(cards) then return false end
    local pile = self:pile(ref)
    if ref.kind == "cell" then return #cards == 1 and #pile == 0 end
    if ref.kind == "foundation" then
        if #cards ~= 1 then return false end
        local t = top(pile)
        if not t then return first.rank == 1 end
        return first.suit == t.suit and first.rank == t.rank + 1
    end
    local empty = #pile == 0
    if #cards > self:maxMove(empty) then return false end
    if empty then return true end
    local t = top(pile)
    return first.rank == t.rank - 1 and isRed(first) ~= isRed(t)
end

-- The cards a pick-up at `index` takes (a column: that card down, if it's a run).
function Game:pickUp(ref, index)
    local pile = self:pile(ref)
    if #pile == 0 then return nil end
    if ref.kind ~= "tableau" then
        if index and index ~= #pile then return nil end
        return { pile[#pile] }
    end
    index = index or #pile
    local out = {}
    for k = index, #pile do out[#out + 1] = pile[k] end
    if not self:isRun(out) then return nil end
    return out
end

-- Smart drop (the app's SmartDrop): you grabbed one card too many? Where in `cards` the
-- longest part that can go to `ref` starts, trimming from the grabbed end, or nil.
function Game:smartStart(cards, ref)
    for k = 1, #cards do
        local part = {}
        for j = k, #cards do part[#part + 1] = cards[j] end
        if self:isValidMove(part, ref) then return k end
    end
    return nil
end

-- What a drag picks up. In a column that's every card from the grabbed one down, in order
-- or not, like the app: the drop moves the part that fits.
function Game:dragStack(ref, index)
    if ref.kind ~= "tableau" then return self:pickUp(ref, index) end
    local pile = self:pile(ref)
    if not index or not pile[index] then return nil end
    local out = {}
    for k = index, #pile do out[#out + 1] = pile[k] end
    return out
end

local function pushUndo(self)
    self.movedThisDeal = true
    local u = self.undo
    u[#u + 1] = B.copyState(self.state)
    if #u > 200 then table.remove(u, 1) end
end

-- Returns the points change, or nil if not allowed.
function Game:move(cards, from, to)
    if self.state.won or not self:isValidMove(cards, to) then return nil end
    if from.kind == to.kind and from.i == to.i then return nil end
    local s = self.state
    if not self.autoRunning then pushUndo(self) end
    self:startTimer()
    local src = self:pile(from)
    for _ = 1, #cards do table.remove(src) end
    local dst = self:pile(to)
    for _, c in ipairs(cards) do dst[#dst + 1] = c end
    self.lastMove = { from = from, to = to }   -- Hint won't suggest moving it straight back
    local before = s.score
    if to.kind == "foundation" and from.kind ~= "foundation" then
        s.score = s.score + 10
    elseif from.kind == "foundation" and to.kind ~= "foundation" then
        s.score = math.max(0, s.score - 15)
    end
    s.moves = s.moves + 1
    self:checkWin()
    self:checkAutocomplete()
    self:checkStuck()
    return s.score - before
end

-- Double-click: a foundation first, then an empty free cell, then a column.
function Game:quickMove(from)
    local c = top(self:pile(from))
    if not c then return nil end
    local tries = {}
    for i = 1, 4 do tries[#tries + 1] = { kind = "foundation", i = i } end
    for i = 1, 4 do tries[#tries + 1] = { kind = "cell", i = i } end
    for i = 1, 8 do tries[#tries + 1] = { kind = "tableau", i = i } end
    for _, to in ipairs(tries) do
        if not (to.kind == from.kind and to.i == from.i) and self:isValidMove({ c }, to) then
            return self:move({ c }, from, to), to
        end
    end
    return nil
end

function Game:canUndo() return #self.undo > 0 and not self.state.won end

function Game:undoMove()
    if self.state.won then return false end
    local prev = table.remove(self.undo)
    if not prev then return false end
    self.lastMove = nil
    prev.seconds, prev.timerOn = self.state.seconds, self.state.timerOn
    self.state = prev
    self.stuck = false
    self:checkWin()
    self:checkAutocomplete()
    self:checkStuck()
    return true
end

---------------------------------------------------------------------------
-- Winning, autocomplete, stuck, hints
---------------------------------------------------------------------------
function Game:checkWin()
    local s = self.state
    if s.won then return end
    local n = 0
    for i = 1, 4 do n = n + #s.foundations[i] end
    if n < 52 then return end
    s.won = true
    self:stopTimer()
    local t = self.untimed and 0 or s.seconds
    local st = B.stats()
    st.gamesWon = st.gamesWon + 1
    st.currentStreak = st.currentStreak + 1
    st.longestStreak = math.max(st.longestStreak, st.currentStreak)
    if t > 0 then
        st.totalWinningTime = st.totalWinningTime + t
        st.winningGamesCount = st.winningGamesCount + 1
        if st.shortestWinTime == 0 or t < st.shortestWinTime then st.shortestWinTime = t end
    end
    if s.score > st.highScore then st.highScore = s.score end
    self.justWon = true
end

-- A card is safe to send up when both opposite-colour suits are within 2 ranks of it
-- (the app's isSafeFoundationMove).
local function minRank(foundations, suit)
    for i = 1, 4 do
        local t = top(foundations[i])
        if t and t.suit == suit then return t.rank end
    end
    return 0
end
local function safeUp(card, foundations)
    if card.rank <= 2 then return true end
    local opp = isRed(card) and { "S", "C" } or { "H", "D" }
    for _, suit in ipairs(opp) do
        if minRank(foundations, suit) < card.rank - 2 then return false end
    end
    return true
end
local function foundationFor(card, foundations)
    for i = 1, 4 do
        local t = top(foundations[i])
        if (not t and card.rank == 1) or (t and t.suit == card.suit and t.rank == card.rank - 1) then return i end
    end
    return nil
end

-- The next safe card up: free cells first, then column tops. Works on any state table.
function B.nextUp(s)
    for i = 1, 4 do
        local c = top(s.cells[i])
        if c and safeUp(c, s.foundations) then
            local f = foundationFor(c, s.foundations)
            if f then return c, { kind = "cell", i = i }, { kind = "foundation", i = f } end
        end
    end
    for i = 1, 8 do
        local c = top(s.tableau[i])
        if c and safeUp(c, s.foundations) then
            local f = foundationFor(c, s.foundations)
            if f then return c, { kind = "tableau", i = i }, { kind = "foundation", i = f } end
        end
    end
    return nil
end

function Game:nextFoundationMove() return B.nextUp(self.state) end

function Game:checkAutocomplete()
    local s = self.state
    local n = 0
    for i = 1, 4 do n = n + #s.foundations[i] end
    if n == 52 or s.won then self.autocomplete = false return end
    local sim = B.copyState(s)
    while true do
        local count = 0
        for i = 1, 4 do count = count + #sim.foundations[i] end
        if count == 52 then self.autocomplete = true return end
        local c, from, to = B.nextUp(sim)
        if not c then self.autocomplete = false return end
        local src = from.kind == "cell" and sim.cells[from.i] or sim.tableau[from.i]
        table.remove(src)
        local dst = sim.foundations[to.i]
        dst[#dst + 1] = c
    end
end

local function progressive(self, cards, from, to)
    if from.kind == "foundation" then return false end
    if to.kind == "foundation" or from.kind == "cell" or to.kind == "cell" then return true end
    if from.kind == "tableau" then
        local remaining = #self:pile(from) - #cards
        if remaining == 0 then return #self:pile(to) > 0 end
        return true
    end
    return false
end

-- Every progressive move: { cards, from, to }.
function Game:progressiveMoves()
    local out = {}
    local piles = {}
    for i = 1, 4 do piles[#piles + 1] = { kind = "cell", i = i } end
    for i = 1, 8 do piles[#piles + 1] = { kind = "tableau", i = i } end
    local targets = {}
    for i = 1, 4 do targets[#targets + 1] = { kind = "foundation", i = i } end
    for _, p in ipairs(piles) do targets[#targets + 1] = p end
    for _, from in ipairs(piles) do
        local pile = self:pile(from)
        local c = top(pile)
        if c then
            for _, to in ipairs(targets) do
                if not (to.kind == from.kind and to.i == from.i) and self:isValidMove({ c }, to)
                    and progressive(self, { c }, from, to) then
                    out[#out + 1] = { cards = { c }, from = from, to = to }
                end
            end
            if from.kind == "tableau" then
                local start = #pile
                while start > 1 and pile[start - 1].rank == pile[start].rank + 1 and isRed(pile[start - 1]) ~= isRed(pile[start]) do
                    start = start - 1
                end
                for k = start, #pile - 1 do
                    local run = self:pickUp(from, k)
                    for i = 1, 8 do
                        local to = { kind = "tableau", i = i }
                        if i ~= from.i and self:isValidMove(run, to) and progressive(self, run, from, to) then
                            out[#out + 1] = { cards = run, from = from, to = to }
                        end
                    end
                end
            end
        end
    end
    return out
end

function Game:checkStuck()
    if self.state.won or self.autocomplete then self.stuck = false return end
    self.stuck = #self:progressiveMoves() == 0
end

-- Hints, scored like the app's BeecellViewModel evaluateImmediateMoves/collectHints
-- (review 3, #12): each move gets points, plus 80% of the best move it opens up (one move
-- ahead), best first; never the move that undoes your last one (unless it's the only move).
-- Moving the same card again earns no bonus, and splitting an ordered run is nearly a last
-- resort (Leah, 2026-12-12: Hint took a 10 off its K-Q-J run to fill the only empty column).
local function sameRef(a, b) return a.kind == b.kind and a.i == b.i end

-- An Ace or 2, or both opposite-colour foundations already hold the card below it.
local function safeFoundationMove(c, foundations)
    if c.rank <= 2 then return true end
    local safe = 0
    for i = 1, 4 do
        local t = top(foundations[i])
        if t and isRed(t) ~= isRed(c) and t.rank >= c.rank - 1 then safe = safe + 1 end
    end
    return safe == 2
end

-- Every move the app scores, as { cards, from, to, score }.
local function scoredMoves(self)
    local s, out = self.state, {}
    local function add(cards, from, to, score)
        out[#out + 1] = { cards = cards, from = from, to = to, score = score }
    end
    local cells, cols = {}, {}
    for i = 1, 4 do cells[i] = { kind = "cell", i = i } end
    for i = 1, 8 do cols[i] = { kind = "tableau", i = i } end
    -- Up to the foundations, from free cells then columns (one target per card).
    for _, list in ipairs({ cells, cols }) do
        for _, from in ipairs(list) do
            local c = top(self:pile(from))
            if c then
                for i = 1, 4 do
                    local to = { kind = "foundation", i = i }
                    if self:isValidMove({ c }, to) then
                        add({ c }, from, to, safeFoundationMove(c, s.foundations) and 1000 or 200)
                        break
                    end
                end
            end
        end
    end
    -- Column to column: for each target, the longest run from the bottom that can go and
    -- makes progress. Freeing a column scores most.
    for _, from in ipairs(cols) do
        local pile = self:pile(from)
        if #pile > 0 then
            local longest = 1
            for k = #pile, 2, -1 do
                if pile[k].rank == pile[k - 1].rank - 1 and isRed(pile[k]) ~= isRed(pile[k - 1]) then
                    longest = longest + 1
                else
                    break
                end
            end
            for _, to in ipairs(cols) do
                if to.i ~= from.i then
                    for len = longest, 1, -1 do
                        local run = self:pickUp(from, #pile - len + 1)
                        if run and self:isValidMove(run, to) and progressive(self, run, from, to) then
                            add(run, from, to, len == #pile and 700 or len < longest and 150 or 400 + len * 20)
                            break
                        end
                    end
                end
            end
        end
    end
    -- Free cell down to a column.
    for _, from in ipairs(cells) do
        local c = top(self:pile(from))
        if c then
            for _, to in ipairs(cols) do
                if self:isValidMove({ c }, to) then add({ c }, from, to, 500) end
            end
        end
    end
    -- A column's bottom card into the first empty free cell (last resort).
    for _, from in ipairs(cols) do
        local c = top(self:pile(from))
        if c then
            for _, to in ipairs(cells) do
                if #self:pile(to) == 0 then add({ c }, from, to, 100) break end
            end
        end
    end
    return out
end

-- Move m played on a copy, for looking one move ahead: the best score that follows.
local function lookAhead(self, m)
    local real = self.state
    self.state = B.copyState(real)
    local src = self:pile(m.from)
    for _ = 1, #m.cards do table.remove(src) end
    local dst = self:pile(m.to)
    for _, c in ipairs(m.cards) do dst[#dst + 1] = c end
    local best
    for _, n in ipairs(scoredMoves(self)) do
        local sameCard = n.cards[1].id == m.cards[1].id   -- like putting it straight back
        if not sameCard and (not best or n.score > best) then best = n.score end
    end
    self.state = real
    return best
end

function Game:hints()
    local moves = scoredMoves(self)
    for _, m in ipairs(moves) do
        local best = lookAhead(self, m)
        if best then m.score = m.score + math.floor(best * 0.8) end
    end
    local last, kept = self.lastMove, {}
    for _, m in ipairs(moves) do
        if not (last and sameRef(m.from, last.to) and sameRef(m.to, last.from)) then kept[#kept + 1] = m end
    end
    if #kept == 0 then kept = moves end
    for k, m in ipairs(kept) do m.order = k end
    table.sort(kept, function(a, b)
        if a.score ~= b.score then return a.score > b.score end
        return a.order < b.order
    end)
    return kept
end

---------------------------------------------------------------------------
-- Saving an unfinished deal
---------------------------------------------------------------------------
B.SAVE_VERSION = 1

local function validState(s)
    if type(s) ~= "table" or type(s.cells) ~= "table" or type(s.foundations) ~= "table"
        or type(s.tableau) ~= "table" then return false end
    local seen, n = {}, 0
    local function check(list)
        if type(list) ~= "table" then return false end
        for _, c in ipairs(list) do
            -- Same card check as Solitaire's (ids 1-52, they pick the card widget; review 3, #8).
            if not ns.Klondike.validCard(c) or seen[c.id] then return false end
            seen[c.id], n = true, n + 1
        end
        return true
    end
    for i = 1, 4 do if not check(s.cells[i]) or not check(s.foundations[i]) then return false end end
    for i = 1, 8 do if not check(s.tableau[i]) then return false end end
    for _, k in ipairs({ "score", "moves", "seconds" }) do
        if type(s[k]) ~= "number" then return false end
    end
    return n == 52
end

function B.save(g)
    if not g or not g:inProgress() then return nil end
    return { v = B.SAVE_VERSION, state = B.copyState(g.state), initial = B.copyState(g.initial),
             moved = g.movedThisDeal, untimed = g.untimed }
end

function B.load(t, random)
    if type(t) ~= "table" or t.v ~= B.SAVE_VERSION or not validState(t.state) or not validState(t.initial) then
        return nil
    end
    local g = setmetatable({}, Game)
    g.random = random or math.random
    g.undo = {}
    g.state = B.copyState(t.state)
    -- A running clock carries on after /reload, as it does after a tab switch (review 3,
    -- #16), unless No Stress Mode is on now.
    g.state.timerOn = t.state.timerOn == true and not g.state.won and not noStress()
    g.initial = B.copyState(t.initial)
    g.movedThisDeal = t.moved and true or false
    g.untimed = t.untimed and true or false
    g:checkAutocomplete()
    g:checkStuck()
    return g
end
