-- Random play for Solitaire and Beecell, after the Mac's "monkey test" (mac/Monkey/):
-- thousands of random but legal moves, drags, draws, undos, restarts, new deals, saves and
-- autocompletes, checking the rules after every step.
-- Run from wow/:  luajit tests/smoke_monkey.lua
-- Another set of games:  MONKEY_SEED=123 luajit tests/smoke_monkey.lua
package.path = "tests/?.lua;" .. package.path
local W = require("fakewow")
W.install()
local SEED = tonumber(os.getenv("MONKEY_SEED") or "") or 1130
math.randomseed(SEED)

local ns = W.loadAddon()
W.fire("ADDON_LOADED", "Honeycomb")
local K, B = ns.Klondike, ns.Beecell

local DEALS = 60       -- for each game and setting
local STEPS = 250      -- per deal, at most

local context, history = "", {}
local function note(text)
    history[#history + 1] = text
    if #history > 12 then table.remove(history, 1) end
end
local function fail(message)
    error(("%s\n  seed %d, %s\n  last steps: %s"):format(message, SEED, context, table.concat(history, " | ")), 0)
end
local function check(cond, message) if not cond then fail(message) end end

local function ref(kind, i) return { kind = kind, i = i } end
local function name(r) return r.kind .. (r.i or "") end
local function red(c) return c.suit == "H" or c.suit == "D" end

---------------------------------------------------------------------------
-- What each game's table looks like
---------------------------------------------------------------------------
local KLONDIKE = {
    name = "Solitaire", module = K, columns = 7,
    piles = { ref("stock"), ref("waste") }, froms = { ref("waste") }, targets = {},
}
local BEECELL = { name = "Beecell", module = B, columns = 8, piles = {}, froms = {}, targets = {} }
for i = 1, 4 do
    for _, g in ipairs({ KLONDIKE, BEECELL }) do
        g.piles[#g.piles + 1] = ref("foundation", i)
        g.froms[#g.froms + 1] = ref("foundation", i)
        g.targets[#g.targets + 1] = ref("foundation", i)
    end
    BEECELL.piles[#BEECELL.piles + 1] = ref("cell", i)
    BEECELL.froms[#BEECELL.froms + 1] = ref("cell", i)
    BEECELL.targets[#BEECELL.targets + 1] = ref("cell", i)
end
for _, g in ipairs({ KLONDIKE, BEECELL }) do
    for i = 1, g.columns do
        g.piles[#g.piles + 1] = ref("tableau", i)
        g.froms[#g.froms + 1] = ref("tableau", i)
        g.targets[#g.targets + 1] = ref("tableau", i)
    end
end

-- The table as text: every pile's cards, face up or down.
local function board(kind, game)
    local out = {}
    for _, p in ipairs(kind.piles) do
        local cards = {}
        for _, c in ipairs(game:pile(p)) do cards[#cards + 1] = c.id .. (c.up and "" or "x") end
        out[#out + 1] = name(p) .. ":" .. table.concat(cards, ",")
    end
    return table.concat(out, " ")
end

-- Every card once, and every pile a legal shape.
local function checkBoard(kind, game)
    local seen, n = {}, 0
    for _, p in ipairs(kind.piles) do
        local pile = game:pile(p)
        for k, c in ipairs(pile) do
            check(not seen[c.id], "a card is on the table twice: " .. c.suit .. c.rank)
            seen[c.id], n = true, n + 1
            if p.kind == "foundation" then
                check(c.up and c.rank == k and c.suit == pile[1].suit, "a foundation isn't Ace upward in one suit")
            elseif p.kind == "stock" then
                check(not c.up, "a stock card is face up")
            elseif p.kind == "waste" then
                check(c.up, "a waste card is face down")
            elseif kind == KLONDIKE then
                local under = pile[k - 1]
                if under and under.up then
                    check(c.up, "a face-down card is on a face-up one")
                    check(under.rank == c.rank + 1 and red(under) ~= red(c), "a Solitaire run is broken")
                end
            else
                check(c.up, "a Beecell card is face down")
            end
        end
        if p.kind == "cell" then check(#pile <= 1, "two cards in one free cell") end
        if p.kind == "tableau" and #pile > 0 then check(pile[#pile].up, "a column ends in a face-down card") end
    end
    check(n == 52, "cards on the table: " .. n)

    local s = game.state
    local home = 0
    for i = 1, 4 do home = home + #s.foundations[i] end
    check(s.won == (home == 52), "won doesn't match the foundations (" .. home .. " home)")
    if kind == KLONDIKE then
        check(s.wasteShown >= 0 and s.wasteShown <= math.min(3, #s.waste), "waste cards showing: " .. s.wasteShown)
        if game:vegas() then
            check(K.bankroll - game.bankrollAtStart == s.score - game.initial.score,
                "the Vegas bankroll and the score disagree")
        end
    else
        check(s.score >= 0, "a Beecell score below zero")
    end
end

local function checkStats(kind, expected)
    local st = kind.module.stats()
    check(st.gamesPlayed == expected.played, ("games played %d, expected %d"):format(st.gamesPlayed, expected.played))
    check(st.gamesWon == expected.won, ("games won %d, expected %d"):format(st.gamesWon, expected.won))
    check(st.currentStreak == expected.streak, ("streak %d, expected %d"):format(st.currentStreak, expected.streak))
    check(st.gamesWon <= st.gamesPlayed and st.longestStreak >= st.currentStreak, "the stats don't add up")
end

---------------------------------------------------------------------------
-- A near-finished table, so winning and autocomplete get played too
---------------------------------------------------------------------------
local function endgame(kind, game)
    local s = game.state
    local suits = { "S", "H", "D", "C" }
    local rest, id = {}, 0
    s.foundations = { {}, {}, {}, {} }
    for i, suit in ipairs(suits) do
        local height = math.random(7, 12)
        for rank = 1, 13 do
            id = id + 1
            local c = { id = id, suit = suit, rank = rank, up = true }
            if rank <= height then s.foundations[i][rank] = c else rest[#rest + 1] = c end
        end
    end
    for i = #rest, 2, -1 do
        local j = math.random(i)
        rest[i], rest[j] = rest[j], rest[i]
    end
    s.tableau = {}
    for i = 1, kind.columns do s.tableau[i] = {} end
    if kind == KLONDIKE then
        s.stock, s.waste, s.wasteShown = {}, {}, 0
        for _, c in ipairs(rest) do c.up = false; s.stock[#s.stock + 1] = c end
    else
        s.cells = { {}, {}, {}, {} }
        for k, c in ipairs(rest) do
            local col = s.tableau[(k - 1) % kind.columns + 1]
            col[#col + 1] = c
        end
    end
    game.initial = kind.module.copyState(s)
    game:checkAutocomplete()
    game:checkStuck()
end

---------------------------------------------------------------------------
-- One game, many deals
---------------------------------------------------------------------------
local totals = { steps = 0, wins = 0, autocompletes = 0, smartDrops = 0, undos = 0, reloads = 0 }

-- Every move that's allowed now: { from, index, to }.
local function legalMoves(kind, game)
    local out = {}
    for _, from in ipairs(kind.froms) do
        local pile = game:pile(from)
        local first = from.kind == "tableau" and 1 or #pile
        for index = math.max(first, 1), #pile do
            local cards = game:pickUp(from, index)
            if cards then
                for _, to in ipairs(kind.targets) do
                    if not (to.kind == from.kind and to.i == from.i) and game:isValidMove(cards, to) then
                        out[#out + 1] = { from = from, index = index, to = to }
                    end
                end
            end
        end
    end
    return out
end

local function play(kind, label)
    local module = kind.module
    local st = module.stats()
    local expected = { played = st.gamesPlayed, won = st.gamesWon, streak = st.currentStreak }
    local game = module.new(math.random)   -- deals the first game
    expected.played = expected.played + 1
    local moved = false                    -- has this deal had a move? (it then counts for the streak)
    local past = {}                        -- the table before each move, for Undo

    local function newDeal()
        if moved and not game.state.won then expected.streak = 0 end
        game:deal(true)
        expected.played = expected.played + 1
        moved, past = false, {}
    end

    -- Records a step that changed the table.
    local function changed(before, wasWon)
        moved = true
        past[#past + 1] = before
        if #past > 200 then table.remove(past, 1) end
        if game.state.won and not wasWon then
            expected.won, expected.streak = expected.won + 1, expected.streak + 1
            totals.wins = totals.wins + 1
        end
    end

    -- Tries one move the way a drag does (the part that fits), or exactly as asked.
    local function move(from, index, to)
        local before, wasWon = { board = board(kind, game), score = game.state.score }, game.state.won
        local cards = game:pickUp(from, index)
        if not cards or not game:isValidMove(cards, to) or (from.kind == to.kind and from.i == to.i) then
            return false
        end
        check(game:move(cards, from, to) ~= nil, "a legal move was refused: " .. name(from) .. " to " .. name(to))
        changed(before, wasWon)
        return true
    end

    local function autocomplete()
        local before, wasWon = { board = board(kind, game), score = game.state.score }, game.state.won
        if kind == KLONDIKE then
            game:beginAutocomplete()
        else   -- as BP.autocomplete does
            game.movedThisDeal = true
            game.undo[#game.undo + 1] = B.copyState(game.state)
            game.autoRunning = true
        end
        for _ = 1, 60 do
            local c, from, to = game:nextFoundationMove()
            if not c then break end
            game:move({ c }, from, to)
        end
        game.autoRunning = false
        check(game.state.won, "autocomplete was offered but didn't finish the game")
        changed(before, wasWon)
        totals.autocompletes = totals.autocompletes + 1
    end

    for deal = 1, DEALS do
        history = {}
        if deal > 1 then newDeal() end
        if deal % 3 == 0 then endgame(kind, game) end
        for step = 1, STEPS do
            context = ("%s, deal %d, step %d"):format(label, deal, step)
            totals.steps = totals.steps + 1
            local roll = math.random()
            if game.autocomplete and not game.state.won and roll < 0.7 then
                note("autocomplete")
                autocomplete()
            elseif game.state.won then
                if roll < 0.5 then
                    note("restart after winning")
                    check(not game:canUndo(), "Undo offered after winning")
                    game:restart()
                    expected.played = expected.played + 1
                    moved, past = false, {}
                else
                    break
                end
            elseif roll < 0.40 then
                -- Follow the game's own hint (the best, or sometimes another).
                local before = board(kind, game)
                local hints = game:hints()
                check(board(kind, game) == before, "asking for a hint changed the table")
                if hints[1] then
                    local h = hints[math.random() < 0.8 and 1 or math.random(#hints)]
                    if h.stock then
                        note("hint: draw")
                        local snap = { board = before, score = game.state.score }
                        if game:draw() then changed(snap, false) end
                    else
                        local index = #game:pile(h.from) - #h.cards + 1
                        note("hint " .. name(h.from) .. ">" .. name(h.to))
                        check(move(h.from, index, h.to), "a hint suggested a move that isn't allowed")
                    end
                end
            elseif roll < 0.55 then
                local moves = legalMoves(kind, game)
                if #moves > 0 then
                    local m = moves[math.random(#moves)]
                    note("move " .. name(m.from) .. "@" .. m.index .. ">" .. name(m.to))
                    check(move(m.from, m.index, m.to), "a legal move was refused")
                end
            elseif roll < 0.68 then
                -- A careless drag: any cards onto any pile. What moves must be the longest
                -- part that fits; if nothing fits, nothing changes.
                local from = kind.froms[math.random(#kind.froms)]
                local pile = game:pile(from)
                if #pile > 0 then
                    local index = from.kind == "tableau" and math.random(#pile) or #pile
                    local to = kind.targets[math.random(#kind.targets)]
                    local cards
                    if kind == BEECELL then cards = game:dragStack(from, index)
                    else cards = game:pickUp(from, index) end
                    if cards then
                        local start = game:smartStart(cards, to)
                        for k = 1, (start or #cards + 1) - 1 do
                            local longer = {}
                            for j = k, #cards do longer[#longer + 1] = cards[j] end
                            check(not game:isValidMove(longer, to), "smart drop skipped a longer part that fits")
                        end
                        local before = board(kind, game)
                        note("drag " .. name(from) .. "@" .. index .. ">" .. name(to))
                        if start and move(from, index + start - 1, to) then
                            if start > 1 then totals.smartDrops = totals.smartDrops + 1 end
                        else
                            check(board(kind, game) == before, "a refused drag changed the table")
                        end
                    end
                end
            elseif roll < 0.80 then
                local snap = { board = board(kind, game), score = game.state.score }
                if kind == KLONDIKE then
                    note("draw")
                    if game:draw() then changed(snap, false) end
                else
                    local from = kind.froms[math.random(#kind.froms)]
                    note("double-click " .. name(from))
                    if from.kind ~= "foundation" and game:quickMove(from) then changed(snap, false) end
                end
            elseif roll < 0.92 then
                if game:canUndo() then
                    note("undo")
                    local want = table.remove(past)
                    check(want ~= nil, "Undo offered with nothing to undo")
                    check(game:undoMove(), "Undo refused")
                    check(board(kind, game) == want.board, "Undo didn't put the table back")
                    if kind == BEECELL then check(game.state.score == want.score, "Undo didn't put the score back") end
                    totals.undos = totals.undos + 1
                end
            elseif roll < 0.97 then
                local saved = module.save(game)
                if saved then
                    note("log out and in")
                    local before = board(kind, game)
                    local loaded = module.load(W.saveAndReload(saved), math.random)
                    check(loaded ~= nil, "an unfinished game didn't load")
                    check(board(kind, loaded) == before, "the table changed over a log out")
                    game, past = loaded, {}   -- Undo history isn't saved
                    totals.reloads = totals.reloads + 1
                end
            elseif roll < 0.985 then
                note("restart")
                game:restart()
                past = {}
                check(board(kind, game) == board(kind, { pile = function(_, p)
                    local s = game.initial
                    if p.kind == "stock" then return s.stock end
                    if p.kind == "waste" then return s.waste end
                    if p.kind == "foundation" then return s.foundations[p.i] end
                    if p.kind == "cell" then return s.cells[p.i] end
                    return s.tableau[p.i]
                end }), "Restart didn't give back the deal")
            elseif roll > 0.995 then
                note("new deal")
                break
            end
            checkBoard(kind, game)
            checkStats(kind, expected)
        end
    end
end

local started = os.clock()
for _, setting in ipairs({ { "one", false }, { "three", false }, { "one", true }, { "three", true } }) do
    local o = K.options()
    o.drawMode, o.vegas = setting[1], setting[2]
    K.bankroll = 0
    play(KLONDIKE, ("Solitaire, draw %s%s"):format(setting[1], setting[2] and ", Vegas" or ""))
end
play(BEECELL, "Beecell")
play(BEECELL, "Beecell, again")

check(totals.wins > 0 and totals.autocompletes > 0 and totals.smartDrops > 0 and totals.undos > 0
    and totals.reloads > 0, "the monkey never reached some part of the games")
print(("Monkey: %d random steps, %d wins (%d by autocomplete), %d smart drops, %d undos, %d log outs (%.1fs, seed %d)")
    :format(totals.steps, totals.wins, totals.autocompletes, totals.smartDrops, totals.undos, totals.reloads,
        os.clock() - started, SEED))
print("MONKEY TEST PASSED")
