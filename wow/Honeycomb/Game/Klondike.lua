-- Solitaire (Klondike), a port of the Mac's GameViewModel.swift (shared/ViewModels/) and
-- the settled Klondike rules in mac/CLAUDE.md "Product rules": Draw One / Draw Three,
-- standard and Vegas scoring (Vegas passes: Draw Three 3 passes = 2 recycles, Draw One 1
-- pass), undo costs in standard scoring, the timed-win bonus, "no moves left" timing,
-- win streaks and the Vegas bankroll (starts at $0 each login or /reload).
--
-- Pure game logic: no frames. The UI (UI/SolitairePanel.lua) draws it.
-- A card is { id = 1..52, suit = "S"|"H"|"D"|"C", rank = 1..13, up = true|false }.
-- A pile reference is { kind = "stock"|"waste"|"foundation"|"tableau", i = n }.
local _, ns = ...

local K = {}
ns.Klondike = K

K.VEGAS_BUY_IN = -5200          -- $52 in cents, the app's Vegas starting score
K.SUITS = { "S", "C", "D", "H" } -- the Mac's foundation order (any suit can start any one)

local function isRed(c) return c.suit == "H" or c.suit == "D" end
K.isRed = isRed

local function copyCard(c) return { id = c.id, suit = c.suit, rank = c.rank, up = c.up } end
local function copyList(list)
    local out = {}
    for i, c in ipairs(list) do out[i] = copyCard(c) end
    return out
end

-- A full copy of a game state (undo snapshots, restart, saving).
function K.copyState(s)
    local t = {}
    for k, v in pairs(s) do t[k] = v end
    t.stock, t.waste = copyList(s.stock), copyList(s.waste)
    t.foundations, t.tableau = {}, {}
    for i = 1, 4 do t.foundations[i] = copyList(s.foundations[i]) end
    for i = 1, 7 do t.tableau[i] = copyList(s.tableau[i]) end
    return t
end

---------------------------------------------------------------------------
-- Saved data: options, statistics, high scores (HoneycombDB.klondike)
---------------------------------------------------------------------------
function K.db()
    local d = ns.Profile.tableAt(HoneycombDB, "klondike")
    ns.Profile.tableAt(d, "options")
    if d.options.drawMode ~= "one" and d.options.drawMode ~= "three" then d.options.drawMode = "three" end
    d.options.vegas = d.options.vegas == true
    ns.Profile.tableAt(d, "stats")
    for _, k in ipairs({ "gamesPlayed", "gamesWon", "currentStreak", "longestStreak", "totalWinningTime",
                         "winningGamesCount", "shortestWinTime" }) do
        d.stats[k] = tonumber(d.stats[k]) or 0
    end
    d.highScore = tonumber(d.highScore) or 0
    d.highScoreVegas = tonumber(d.highScoreVegas) or K.VEGAS_BUY_IN
    return d
end

function K.options() return K.db().options end
function K.stats() return K.db().stats end

local function noStress() return ns.Profile.settings().noStressMode end

---------------------------------------------------------------------------
-- A game
---------------------------------------------------------------------------
local Game = {}
Game.__index = Game
K.Game = Game

-- A session-long bankroll shared by every Vegas game this login (the app's vegasBankroll).
K.bankroll = 0

function K.new(random)
    local g = setmetatable({}, Game)
    g.random = random or math.random
    g.undo = {}
    g.movedThisDeal = false
    g:deal(true)
    return g
end

function Game:vegas() return K.options().vegas end
function Game:highScore()
    local d = K.db()
    if self:vegas() then return d.highScoreVegas end
    return d.highScore
end

-- Max recycles in Vegas (Draw Three: 2, Draw One: 0); nil = unlimited.
function Game:maxRecycles()
    if self:vegas() then return self.state.drawMode == "three" and 2 or 0 end
    return nil
end

function Game:canRecycle()
    local s = self.state
    if #s.waste == 0 then return false end
    local max = self:maxRecycles()
    return max == nil or s.recycles < max
end

-- New Game (the app's startNewGame). countAsNew = false for an options re-deal (Vegas on
-- or off): no game played added, but leaving a played, unwon deal still breaks the streak.
function Game:deal(countAsNew)
    local st = K.stats()
    if self.state and (self.state.moves > 0 or self.movedThisDeal) and not self.state.won then
        st.currentStreak = 0
    end
    self.movedThisDeal = false
    if countAsNew ~= false then
        -- The very first deal ever: the screen shows its banner (feature 12).
        if st.gamesPlayed == 0 then self.firstEver = true end
        st.gamesPlayed = st.gamesPlayed + 1
    end
    self.undo = {}
    self.lastMove = nil
    -- For the idle stock nudge: has the stock been used, and has it already glowed.
    self.hasDrawn, self.nudged = false, false

    local deck = {}
    for _, suit in ipairs({ "H", "D", "S", "C" }) do
        for rank = 1, 13 do deck[#deck + 1] = { id = #deck + 1, suit = suit, rank = rank, up = false } end
    end
    for i = #deck, 2, -1 do
        local j = self.random(i)
        deck[i], deck[j] = deck[j], deck[i]
    end
    local tableau, n = {}, 0
    for i = 1, 7 do
        tableau[i] = {}
        for j = 1, i do
            n = n + 1
            local c = deck[n]
            c.up = (j == i)
            tableau[i][j] = c
        end
    end
    local stock = {}
    for k = n + 1, #deck do stock[#stock + 1] = deck[k] end

    local score = 0
    if self:vegas() then
        score = K.VEGAS_BUY_IN
        K.bankroll = K.bankroll + score   -- every new deal pays the buy-in
        self.bankrollAtStart = K.bankroll
    end
    self.state = {
        stock = stock, waste = {}, foundations = { {}, {}, {}, {} }, tableau = tableau,
        score = score, moves = 0, seconds = 0, timerOn = false,
        drawMode = K.options().drawMode, won = false, recycles = 0, wasteShown = 0,
    }
    self.untimed = false
    self.stuck, self.stockExhausted, self.recyclesAtStuck = false, false, nil
    self.autocomplete = false
    self.initial = K.copyState(self.state)
    self.generation = (self.generation or 0) + 1
end

-- Restart: the same deal from the beginning (the app's restartCurrentGame).
function Game:restart()
    if not self.initial then return end
    self:stopTimer()
    self.undo = {}
    self.lastMove = nil
    self.hasDrawn, self.nudged = false, false
    if self.state.won then
        -- Replaying a won deal is a new game: counts as played; in Vegas a fresh buy-in.
        self.movedThisDeal = false
        local st = K.stats()
        st.gamesPlayed = st.gamesPlayed + 1
        if self:vegas() then
            K.bankroll = K.bankroll + K.VEGAS_BUY_IN
            self.bankrollAtStart = K.bankroll
        end
    elseif self:vegas() then
        K.bankroll = self.bankrollAtStart or K.bankroll   -- roll back this deal's gains
    end
    self.state = K.copyState(self.initial)
    self.untimed = false
    self.stuck, self.stockExhausted, self.recyclesAtStuck = false, false, nil
    self.autocomplete = false
    self.generation = (self.generation or 0) + 1
end

function Game:inProgress() return self.state.moves > 0 and not self.state.won end

---------------------------------------------------------------------------
-- Timer (ticked by the UI each second while its panel is on screen)
---------------------------------------------------------------------------
function Game:startTimer()
    if noStress() then
        self.untimed = true   -- a move made with No Stress on: this game records no time
        return
    end
    self.state.timerOn = true
end
function Game:stopTimer() self.state.timerOn = false end
function Game:tick()
    if self.state.timerOn and not self.state.won then self.state.seconds = self.state.seconds + 1 end
end

-- No Stress Mode changed (from Options) while this game was in play.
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
-- Piles
---------------------------------------------------------------------------
function Game:pile(ref)
    local s = self.state
    if ref.kind == "stock" then return s.stock end
    if ref.kind == "waste" then return s.waste end
    if ref.kind == "foundation" then return s.foundations[ref.i] end
    return s.tableau[ref.i]
end

local function top(list) return list[#list] end

-- Is moving `cards` (a list, first = the one that lands on the pile) onto `ref` allowed?
function Game:isValidMove(cards, ref)
    local first = cards[1]
    if not first then return false end
    for i = 1, #cards - 1 do
        if cards[i].rank ~= cards[i + 1].rank + 1 or isRed(cards[i]) == isRed(cards[i + 1]) then return false end
    end
    local pile = self:pile(ref)
    if ref.kind == "tableau" then
        local t = top(pile)
        if not t then return first.rank == 13 end
        return t.up and first.rank == t.rank - 1 and isRed(first) ~= isRed(t)
    elseif ref.kind == "foundation" then
        if #cards ~= 1 then return false end
        local t = top(pile)
        if not t then return first.rank == 1 end
        return first.suit == t.suit and first.rank == t.rank + 1
    end
    return false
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

local function pushUndo(self)
    self.movedThisDeal = true
    self.lastMove = nil   -- a draw or recycle clears it; move() sets it after this
    local u = self.undo
    u[#u + 1] = K.copyState(self.state)
    if #u > 200 then table.remove(u, 1) end
end

-- Draw from the stock (or, with it empty, recycle the waste: a separate click).
function Game:draw()
    local s = self.state
    if s.won then return false end
    if #s.stock == 0 then return self:recycle() end
    pushUndo(self)
    self:startTimer()
    self.hasDrawn = true
    local n = s.drawMode == "one" and 1 or math.min(3, #s.stock)
    for _ = 1, n do
        local c = table.remove(s.stock)
        c.up = true
        s.waste[#s.waste + 1] = c
    end
    s.wasteShown = n
    s.moves = s.moves + 1
    self:checkAutocomplete()
    self:checkStuck()
    return true
end

function Game:recycle()
    local s = self.state
    if #s.stock > 0 or #s.waste == 0 or not self:canRecycle() then return false end
    pushUndo(self)
    self.hasDrawn = true
    s.recycles = s.recycles + 1
    for i = #s.waste, 1, -1 do
        local c = s.waste[i]
        c.up = false
        s.stock[#s.stock + 1] = c
    end
    s.waste = {}
    s.wasteShown = 0
    s.moves = s.moves + 1
    -- No stuck check here, like the app's recycleStock(): "no moves left" shows on the next
    -- draw or move after recycling past where it was first seen (Leah, review 3, #11).
    return true
end

-- The cards a pick-up from `ref` at position `index` takes (tableau: that card and the
-- ones on it; waste/foundation: only the top card), or nil if it can't be picked up.
function Game:pickUp(ref, index)
    local pile = self:pile(ref)
    if ref.kind == "tableau" then
        local c = pile[index]
        if not c or not c.up then return nil end
        local out = {}
        for k = index, #pile do out[#out + 1] = pile[k] end
        return out
    elseif ref.kind == "waste" or ref.kind == "foundation" then
        if #pile == 0 or (index and index ~= #pile) then return nil end
        return { pile[#pile] }
    end
    return nil
end

local function scoreMove(self, from, to, revealed)
    local s = self.state
    local delta = 0
    if self:vegas() then
        if to == "foundation" and from ~= "foundation" then delta = 500
        elseif from == "foundation" and to == "tableau" then delta = -500 end
        K.bankroll = K.bankroll + delta
    else
        if to == "foundation" and from ~= "foundation" then delta = 10
        elseif (from == "stock" or from == "waste") and to == "tableau" then delta = 5
        elseif from == "foundation" and to == "tableau" then delta = -15 end
        if revealed then delta = delta + 5 end
    end
    s.score = s.score + delta
    return delta
end

-- Moves `cards` from pile `from` to pile `to`. Returns the points change (for the Honey
-- Mode popup) and the card turned face up underneath, or nil if not allowed.
function Game:move(cards, from, to)
    if self.state.won or not self:isValidMove(cards, to) then return nil end
    local s = self.state
    if not self.autoRunning then pushUndo(self) end   -- autocomplete saved one for its run
    self:startTimer()
    local src = self:pile(from)
    for _ = 1, #cards do table.remove(src) end
    local revealed
    if from.kind == "waste" then
        s.wasteShown = math.max(0, s.wasteShown - #cards)
        if s.wasteShown == 0 and #s.waste > 0 then
            s.wasteShown = s.drawMode == "one" and 1 or math.min(3, #s.waste)
        end
    elseif from.kind == "tableau" then
        local t = top(src)
        if t and not t.up then
            t.up = true
            revealed = t
        end
    end
    local dst = self:pile(to)
    for _, c in ipairs(cards) do dst[#dst + 1] = c end
    self.lastMove = { from = from, to = to }   -- Hint won't suggest moving it straight back
    local delta = scoreMove(self, from.kind, to.kind, revealed ~= nil)
    s.moves = s.moves + 1
    self:checkWin()
    self:checkAutocomplete()
    self:checkStuck()
    return delta, revealed
end

-- Double-click: send a top card to a foundation that takes it.
function Game:toFoundation(from)
    local pile = self:pile(from)
    local c = top(pile)
    if not c or not c.up then return nil end
    for i = 1, 4 do
        local to = { kind = "foundation", i = i }
        if self:isValidMove({ c }, to) then return self:move({ c }, from, to), to end
    end
    return nil
end

---------------------------------------------------------------------------
-- Undo (standard scoring: undo costs the undone move's points again)
---------------------------------------------------------------------------
function Game:canUndo() return #self.undo > 0 and not self.state.won end

function Game:undoMove()
    if self.state.won then return false end
    local prev = table.remove(self.undo)
    if not prev then return false end
    self.lastMove = nil
    local s = self.state
    local seconds, timerOn, before = s.seconds, s.timerOn, s.score
    self.state = prev
    prev.seconds, prev.timerOn = seconds, timerOn
    if not self:vegas() then
        prev.score = prev.score - math.max(0, before - prev.score)
    elseif self.initial then
        K.bankroll = (self.bankrollAtStart or 0) + (prev.score - self.initial.score)
    end
    self.stuck = false
    self:checkWin()
    self:checkAutocomplete()
    self:checkStuck()
    return true
end

---------------------------------------------------------------------------
-- Winning, autocomplete, stuck
---------------------------------------------------------------------------
function Game:recordWin(seconds)
    local st = K.stats()
    st.gamesWon = st.gamesWon + 1
    st.currentStreak = st.currentStreak + 1
    st.longestStreak = math.max(st.longestStreak, st.currentStreak)
    if seconds > 0 then
        st.winningGamesCount = st.winningGamesCount + 1
        st.totalWinningTime = st.totalWinningTime + seconds
        if st.shortestWinTime == 0 or seconds < st.shortestWinTime then st.shortestWinTime = seconds end
    end
end

function Game:checkWin()
    local s = self.state
    if s.won then return end
    local n = 0
    for i = 1, 4 do n = n + #s.foundations[i] end
    if n < 52 then return end
    s.won = true
    self:stopTimer()
    local t = self.untimed and 0 or s.seconds
    self:recordWin(t)
    if not self:vegas() and t > 0 then
        -- Standard timed win: -2 per 10 seconds (floored at 0), then 700,000 / seconds.
        s.score = math.max(0, s.score - 2 * math.floor(t / 10))
        s.score = s.score + math.floor(700000 / t)
    end
    local d = K.db()
    if self:vegas() then
        if s.score > d.highScoreVegas then d.highScoreVegas = s.score end
    elseif s.score > d.highScore then
        d.highScore = s.score
    end
    self.justWon = true
end

function Game:checkAutocomplete()
    local s = self.state
    local n = 0
    for i = 1, 7 do
        for _, c in ipairs(s.tableau[i]) do
            if not c.up then self.autocomplete = false return end
            n = n + 1
        end
    end
    for i = 1, 4 do n = n + #s.foundations[i] end
    self.autocomplete = #s.stock == 0 and #s.waste == 0 and n == 52 and not s.won
end

-- Autocomplete starts: one undo for the whole run, like the app (review 3, #13), so Undo
-- takes all of it back. Its moves save none of their own while autoRunning is set.
function Game:beginAutocomplete()
    pushUndo(self)
    self.autoRunning = true
end

-- The next card autocomplete sends to a foundation: waste first, then tableau tops.
function Game:nextFoundationMove()
    local s = self.state
    local sources = { { kind = "waste" } }
    for i = 1, 7 do sources[#sources + 1] = { kind = "tableau", i = i } end
    for _, from in ipairs(sources) do
        local c = top(self:pile(from))
        if c and c.up then
            for i = 1, 4 do
                local to = { kind = "foundation", i = i }
                if self:isValidMove({ c }, to) then return c, from, to end
            end
        end
    end
    return nil
end

-- Simulates drawing the stock through (popping like draw()), returning the waste after
-- and every card that becomes the top of the waste on the way.
function Game:simulateDraw(stock, waste)
    local batch = self.state.drawMode == "one" and 1 or 3
    local st, w, reach = {}, {}, {}
    for i, c in ipairs(stock) do st[i] = c end
    for i, c in ipairs(waste) do w[i] = c end
    while #st > 0 do
        for _ = 1, math.min(batch, #st) do w[#w + 1] = table.remove(st) end
        reach[#reach + 1] = w[#w]
    end
    return w, reach
end

function Game:anyTargetFor(card)
    for i = 1, 4 do if self:isValidMove({ card }, { kind = "foundation", i = i }) then return true end end
    for i = 1, 7 do if self:isValidMove({ card }, { kind = "tableau", i = i }) then return true end end
    return false
end

function Game:playableStockCard()
    local s = self.state
    local _, reach = self:simulateDraw(s.stock, s.waste)
    for _, c in ipairs(reach) do if self:anyTargetFor(c) then return true end end
    return false
end

function Game:playableWasteCard()
    if not self:canRecycle() then return false end
    local s = self.state
    local final = self:simulateDraw(s.stock, s.waste)
    local rev = {}
    for i = #final, 1, -1 do rev[#rev + 1] = final[i] end
    local _, reach = self:simulateDraw(rev, {})
    for _, c in ipairs(reach) do if self:anyTargetFor(c) then return true end end
    return false
end

-- A move that makes real progress (the app's isProgressiveMove).
function Game:isProgressive(cards, from, to)
    if to.kind == "foundation" then return true end
    if from.kind == "waste" then return true end
    if from.kind == "tableau" then
        local col = self.state.tableau[from.i]
        local remaining = #col - #cards
        if remaining == 0 then return #self:pile(to) > 0 end
        local exposed = col[remaining]
        if not exposed.up then return true end
        for i = 1, 4 do if self:isValidMove({ exposed }, { kind = "foundation", i = i }) then return true end end
    end
    return false
end

-- Every progressive board move: { cards, from, to }.
function Game:progressiveMoves()
    local s, out = self.state, {}
    local sources = {}
    if #s.waste > 0 then sources[#sources + 1] = { kind = "waste" } end
    for i = 1, 7 do sources[#sources + 1] = { kind = "tableau", i = i } end
    for _, from in ipairs(sources) do
        local pile = self:pile(from)
        local c = top(pile)
        if c and c.up then
            for i = 1, 4 do
                local to = { kind = "foundation", i = i }
                if self:isValidMove({ c }, to) then out[#out + 1] = { cards = { c }, from = from, to = to } break end
            end
            if from.kind == "waste" then
                for i = 1, 7 do
                    local to = { kind = "tableau", i = i }
                    if self:isValidMove({ c }, to) then out[#out + 1] = { cards = { c }, from = from, to = to } end
                end
            end
        end
        if from.kind == "tableau" then
            for k = 1, #pile do
                if pile[k].up then
                    local run = self:pickUp(from, k)
                    for i = 1, 7 do
                        if i ~= from.i then
                            local to = { kind = "tableau", i = i }
                            if self:isValidMove(run, to) and self:isProgressive(run, from, to) then
                                out[#out + 1] = { cards = run, from = from, to = to }
                            end
                        end
                    end
                end
            end
        end
    end
    return out
end

function Game:hasValidMoves()
    if #self:progressiveMoves() > 0 then return true end
    if self:playableStockCard() then return true end
    if self:canRecycle() and self:playableWasteCard() then return true end
    return false
end

-- "No moves left": at once when the deck can't be cycled any more; never while Vegas
-- allows another pass; otherwise only after recycling past where it was first seen.
function Game:checkStuck()
    local s = self.state
    if s.won or self.autocomplete then
        self.stuck, self.stockExhausted, self.recyclesAtStuck = false, false, nil
        return
    end
    self.stockExhausted = #s.stock == 0 and not self:canRecycle()
    if self:hasValidMoves() then
        self.stuck, self.recyclesAtStuck = false, nil
    elseif self.stockExhausted then
        self.stuck = true
    elseif self:vegas() then
        self.stuck = false
    else
        self.recyclesAtStuck = self.recyclesAtStuck or s.recycles
        self.stuck = s.recycles > self.recyclesAtStuck
    end
end

---------------------------------------------------------------------------
-- Hints, scored like the app's evaluateImmediateMoves/collectHints (review 3, #12): each
-- move gets points, plus 80% of the best move it opens up (one move ahead), best first;
-- never the move that undoes your last one (unless it's the only move). Moving the same card
-- again earns no bonus, and a card that can safely go up is never sent to a column first
-- (Leah, 2026-12-12).
---------------------------------------------------------------------------
-- A move up that can't strand a card: an Ace or 2, or both opposite-colour foundations
-- already hold the card below it (the app's isSafeFoundationMove).
function Game:isSafeFoundationMove(c)
    if c.rank <= 2 then return true end
    local safe = 0
    for _, f in ipairs(self.state.foundations) do
        local t = top(f)
        if t and isRed(t) ~= isRed(c) and t.rank >= c.rank - 1 then safe = safe + 1 end
    end
    return safe == 2
end

local PARK_INSTEAD_OF_UP = 10   -- a column move for a card that can safely go up instead

local function sameRef(a, b) return a.kind == b.kind and a.i == b.i end

-- Every move the app scores, as { cards, from, to, score } (or { stock = true, score }).
local function scoredMoves(self)
    local s, out = self.state, {}
    local function add(cards, from, to, score)
        out[#out + 1] = { cards = cards, from = from, to = to, score = score }
    end
    local goesUp = {}   -- cards (by id) that can safely go up right now
    -- Up to the foundations (one target per card: any of them shows the same move).
    local sources = {}
    if #s.waste > 0 then sources[#sources + 1] = { kind = "waste" } end
    for i = 1, 7 do sources[#sources + 1] = { kind = "tableau", i = i } end
    for _, from in ipairs(sources) do
        local c = top(self:pile(from))
        if c and c.up then
            for i = 1, 4 do
                local to = { kind = "foundation", i = i }
                if self:isValidMove({ c }, to) then
                    goesUp[c.id] = self:isSafeFoundationMove(c)
                    add({ c }, from, to, goesUp[c.id] and 1000 or 200)
                    break
                end
            end
        end
    end
    -- Waste onto the tableau.
    local w = top(s.waste)
    if w then
        for i = 1, 7 do
            local to = { kind = "tableau", i = i }
            if self:isValidMove({ w }, to) then
                add({ w }, { kind = "waste" }, to, goesUp[w.id] and PARK_INSTEAD_OF_UP or 300)
            end
        end
    end
    -- Tableau to tableau: every run start in the face-up part, progressive moves only.
    for i = 1, 7 do
        local col, first = s.tableau[i], nil
        for k = 1, #col do if col[k].up then first = k break end end
        if first then
            for k = first, #col do
                local run = self:pickUp({ kind = "tableau", i = i }, k)
                local from = { kind = "tableau", i = i }
                for j = 1, 7 do
                    local to = { kind = "tableau", i = j }
                    if j ~= i and run and self:isValidMove(run, to) and self:isProgressive(run, from, to) then
                        local empties = k == 1
                        local vacate = empties and 250 or 0
                        if k == #col and goesUp[col[k].id] then
                            add(run, from, to, PARK_INSTEAD_OF_UP)
                        elseif k == first and first > 1 then
                            add(run, from, to, 500 + (first - 1) * 150 + vacate)   -- turns a card over
                        elseif #s.tableau[j] > 0 then
                            add(run, from, to, 150 + vacate)
                        else
                            add(run, from, to, empties and 50 or 150)
                        end
                    end
                end
            end
        end
    end
    -- The stock, only when drawing on (or recycling) can reach a playable card.
    if #s.stock > 0 and self:playableStockCard() then
        out[#out + 1] = { stock = true, score = 50 }
    elseif self:canRecycle() and self:playableWasteCard() then
        out[#out + 1] = { stock = true, score = 20 }
    end
    return out
end

-- Board move m played on a copy, for looking one move ahead.
local function lookAhead(self, m)
    local real = self.state
    self.state = K.copyState(real)
    local src = self:pile(m.from)
    for _ = 1, #m.cards do table.remove(src) end
    local t = top(src)
    if m.from.kind == "tableau" and t and not t.up then t.up = true end
    local dst = self:pile(m.to)
    for _, c in ipairs(m.cards) do dst[#dst + 1] = c end
    local best
    for _, n in ipairs(scoredMoves(self)) do
        local sameCard = not n.stock and n.cards[1].id == m.cards[1].id
        if not sameCard and (not best or n.score > best) then best = n.score end
    end
    self.state = real
    return best
end

function Game:hints()
    local moves = scoredMoves(self)
    for _, m in ipairs(moves) do
        if not m.stock then
            local best = lookAhead(self, m)
            if best then m.score = m.score + math.floor(best * 0.8) end
        end
    end
    -- Not straight back: drop the move that reverses your last one, unless it's all there is.
    local last, kept = self.lastMove, {}
    for _, m in ipairs(moves) do
        local back = last and not m.stock and sameRef(m.from, last.to) and sameRef(m.to, last.from)
        if not back then kept[#kept + 1] = m end
    end
    if #kept == 0 then kept = moves end
    -- Best first; equal scores keep the app's order (a stable sort).
    for k, m in ipairs(kept) do m.order = k end
    table.sort(kept, function(a, b)
        if a.score ~= b.score then return a.score > b.score end
        return a.order < b.order
    end)
    return kept
end

---------------------------------------------------------------------------
-- Saving an unfinished deal (logout / reload) and loading it back
---------------------------------------------------------------------------
K.SAVE_VERSION = 1

-- A card id is also which card widget draws it, so it must be a whole number 1-52
-- (review 3, #8).
local function validCard(c)
    return type(c) == "table" and type(c.id) == "number" and c.id >= 1 and c.id <= 52
        and c.id == math.floor(c.id) and type(c.rank) == "number" and c.rank >= 1
        and c.rank <= 13 and (c.suit == "S" or c.suit == "H" or c.suit == "D" or c.suit == "C")
end
K.validCard = validCard

function K.save(g)
    if not g or not g:inProgress() then return nil end
    return { v = K.SAVE_VERSION, state = K.copyState(g.state), initial = K.copyState(g.initial),
             moved = g.movedThisDeal, untimed = g.untimed, recyclesAtStuck = g.recyclesAtStuck,
             vegas = g:vegas(), hasDrawn = g.hasDrawn, nudged = g.nudged }
end

local function validState(s)
    if type(s) ~= "table" or type(s.stock) ~= "table" or type(s.waste) ~= "table"
        or type(s.foundations) ~= "table" or type(s.tableau) ~= "table" then return false end
    local seen, n = {}, 0
    local function check(list)
        if type(list) ~= "table" then return false end
        for _, c in ipairs(list) do
            if not validCard(c) or seen[c.id] then return false end
            seen[c.id], n = true, n + 1
        end
        return true
    end
    if not check(s.stock) or not check(s.waste) then return false end
    for i = 1, 4 do if not check(s.foundations[i]) then return false end end
    for i = 1, 7 do if not check(s.tableau[i]) then return false end end
    -- The counters the game does sums with must be numbers (review 3, #8).
    for _, k in ipairs({ "score", "moves", "seconds", "recycles", "wasteShown" }) do
        if type(s[k]) ~= "number" then return false end
    end
    return n == 52 and (s.drawMode == "one" or s.drawMode == "three")
end

-- A game from K.save's table, or nil if it can't be used. The Vegas bankroll starts this
-- session with this deal's buy-in and gains (the bankroll resets each login).
function K.load(t, random)
    if type(t) ~= "table" or t.v ~= K.SAVE_VERSION or not validState(t.state) or not validState(t.initial) then
        return nil
    end
    if (t.vegas == true) ~= K.options().vegas then return nil end   -- scoring changed since
    local g = setmetatable({}, Game)
    g.random = random or math.random
    g.undo = {}
    g.state = K.copyState(t.state)
    -- A running clock carries on after /reload, as it does after a tab switch (review 3,
    -- #16), unless No Stress Mode is on now.
    g.state.timerOn = t.state.timerOn == true and not g.state.won and not noStress()
    g.initial = K.copyState(t.initial)
    g.movedThisDeal = t.moved and true or false
    g.untimed = t.untimed and true or false
    g.hasDrawn, g.nudged = t.hasDrawn == true, t.nudged == true   -- the idle stock glow
    g.recyclesAtStuck = tonumber(t.recyclesAtStuck)
    g.generation = 1
    if g:vegas() then
        g.bankrollAtStart = K.bankroll + K.VEGAS_BUY_IN
        K.bankroll = K.bankroll + g.state.score
    end
    g:checkAutocomplete()
    g:checkStuck()
    return g
end

-- "$12.50" style money for Vegas scores (cents).
function K.money(cents)
    local neg = cents < 0
    cents = math.abs(cents)
    local s = ("$%d.%02d"):format(math.floor(cents / 100), cents % 100)
    return neg and ("-" .. s) or s
end

function K.timeText(seconds)
    return ("%d:%02d"):format(math.floor(seconds / 60), seconds % 60)
end
