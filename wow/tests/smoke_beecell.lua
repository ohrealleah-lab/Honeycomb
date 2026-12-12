-- Beecell (feature 9): the Freecell rules and scoring ported from the Mac (1 deck), and its
-- screen in the fake WoW. Run from wow/:  luajit tests/smoke_beecell.lua
package.path = "tests/?.lua;" .. package.path
local W = require("fakewow")
W.install()
math.randomseed(51)

local ns = W.loadAddon()
W.fire("ADDON_LOADED", "Honeycomb")
local B, L, Profile = ns.Beecell, ns.L, ns.Profile
local checks = 0
local function check(cond, msg)
    checks = checks + 1
    if not cond then error(msg, 2) end
end

local nextId = 0
local function C(text)
    nextId = nextId + 1
    return { id = nextId, suit = text:sub(1, 1), rank = tonumber(text:sub(2)), up = true }
end
local function list(t)
    local out = {}
    for i, x in ipairs(t or {}) do out[i] = C(x) end
    return out
end
local function position(spec)
    nextId = 0
    local g = B.new()
    local s = g.state
    s.tableau, s.cells, s.foundations = {}, {}, {}
    for i = 1, 8 do s.tableau[i] = list(spec.tableau and spec.tableau[i]) end
    for i = 1, 4 do s.cells[i] = list(spec.cells and spec.cells[i]) end
    for i = 1, 4 do s.foundations[i] = list(spec.foundations and spec.foundations[i]) end
    g.initial = B.copyState(s)
    return g
end
local function T(i) return { kind = "tableau", i = i } end
local function F(i) return { kind = "foundation", i = i } end
local function CELL(i) return { kind = "cell", i = i } end

-- Dealing.
do
    local before = B.stats().gamesPlayed
    local g = B.new()
    local total = 0
    for i = 1, 8 do
        total = total + #g.state.tableau[i]
        check(#g.state.tableau[i] == (i <= 4 and 7 or 6), "columns of 7 and 6")
    end
    check(total == 52 and B.stats().gamesPlayed == before + 1, "52 cards dealt; a game played")
end

-- Moves, supermove limits and scoring.
do
    local g = position({ tableau = { { "H9" }, { "S8" }, {}, { "D1" }, { "C7", "H6", "S5" }, { "D8" }, { "C2" }, { "H3" } } })
    check(g:isValidMove({ g.state.tableau[2][1] }, T(1)), "black 8 on red 9")
    check(g:isValidMove({ g.state.tableau[2][1] }, T(3)), "any card starts an empty column")
    check(g:isValidMove({ g.state.tableau[2][1] }, CELL(1)), "a card to an empty free cell")
    check(g:maxMove(false) == 10 and g:maxMove(true) == 5, "supermove: (4+1) x 2^1, to the empty column (4+1) x 1")
    local run = g:pickUp(T(5), 1)
    check(run and #run == 3, "a 3-card run picks up")
    check(g:isValidMove(run, T(6)), "the run goes on the red 8")
    check(g:move({ g.state.tableau[4][1] }, T(4), F(1)) == 10 and g.state.score == 10, "a card up: +10")
    check(g:move({ g.state.foundations[1][1] }, F(1), CELL(1)) == -10 and g.state.score == 0, "taking it back: -15, never below 0")
    check(g:undoMove() and g.state.score == 10, "undo puts the score back (no extra cost in Beecell)")
    -- With no free cells and no empty columns only one card moves.
    local g2 = position({ tableau = { { "H9" }, { "C9", "D8", "S7" }, { "S1" }, { "S2" }, { "S3" }, { "S4" }, { "S5" }, { "S6" } },
                          cells = { { "C1" }, { "C2" }, { "C3" }, { "C4" } } })
    check(g2:maxMove(false) == 1, "no room: one card at a time")
    check(not g2:isValidMove({ g2.state.tableau[2][2], g2.state.tableau[2][3] }, T(1)), "so a 2-card run can't move")
    -- Double-click: up first, then a free cell, then a column.
    local g3 = position({ tableau = { { "H1" }, { "S9" }, {}, {}, {}, {}, {}, { "C5" } } })
    local d, to = g3:quickMove(T(1))
    check(d == 10 and to.kind == "foundation", "double-click sends an Ace up")
    local _, to2 = g3:quickMove(T(2))
    check(to2.kind == "cell", "otherwise to a free cell")
end

-- Winning, autocomplete, stuck.
do
    local found = {}
    for i, s in ipairs({ "S", "H", "D", "C" }) do
        found[i] = {}
        for r = 1, (s == "C" and 10 or 13) do found[i][#found[i] + 1] = s .. r end
    end
    local buried = position({ tableau = { { "C11", "C13", "C12" }, {}, {}, {}, {}, {}, {}, {} }, foundations = found })
    buried:checkAutocomplete()
    check(not buried.autocomplete, "not while the J is under the K and Q")
    local g = position({ tableau = { { "C13", "C12", "C11" }, {}, {}, {}, {}, {}, {}, {} }, foundations = found })
    g.state.moves = 3
    g:checkAutocomplete()
    check(g.autocomplete, "every card can safely go up")
    local st = B.stats()
    local won = st.gamesWon
    while true do
        local c, from, to = g:nextFoundationMove()
        if not c then break end
        g:move({ c }, from, to)
    end
    check(g.state.won and st.gamesWon == won + 1 and st.highScore >= g.state.score, "a win counts, with the high score")
    -- Stuck: nothing can move.
    local s = position({ tableau = { { "H2" }, { "H4" }, { "H6" }, { "H8" }, { "H10" }, { "H12" }, { "D2" }, { "D4" } },
                         cells = { { "S2" }, { "S4" }, { "S6" }, { "S8" } } })
    s:checkStuck()
    check(s.stuck, "no moves left")
    -- Hints put foundation moves first.
    local h = position({ tableau = { { "S1" }, { "H9" }, { "C8" }, {}, {}, {}, {}, {} } })
    check(h:hints()[1].to.kind == "foundation", "hint: the Ace up first")
    local up = position({ tableau = { { "D13" }, { "H13" }, { "C13" }, { "S13" } }, cells = { { "S2" } }, foundations = { { "S1" } } })
    check(up:hints()[1].to.kind == "foundation", "hint: straight up, not parked in an empty column first")
    -- Leah's board (2026-12-12): Hint took the 10 of hearts off its K-Q-J run to fill the only
    -- empty column, because moving it straight back scored as "frees a column".
    local run = position({
        tableau = {
            {},
            { "C13", "D12", "S11", "H10" },
            { "S3", "H2" },
            { "S13" },
            { "S5", "D4", "H4", "S9", "H6", "C8", "D7", "C6", "D5", "C4", "H3", "C2" },
            { "D13", "S12", "H11", "C10", "D9", "S8", "H7" },
            { "D11", "S6", "S4", "S2", "D8", "H13", "C12" },
            { "H12", "C1", "H1", "H9", "S7", "D10", "C9", "H8", "C7", "D6", "C5" },
        },
        cells = { { "C11" }, { "S10" }, { "C3" }, { "H5" } },
        foundations = { { "S1" }, {}, { "D1", "D2", "D3" }, {} },
    })
    local hints = run:hints()
    check(#hints == 10 and hints[1].from.kind == "cell" and hints[1].from.i == 1 and hints[1].to.i == 1,
          "hint: the Jack out of its free cell first")
    for i = 1, 4 do check(hints[i].from.kind == "cell", "hint: splitting a run comes last") end
    -- Saving.
    local g5 = B.new()
    local col = g5.state.tableau[1]
    g5:move({ col[#col] }, T(1), CELL(1))
    local t = B.save(g5)
    check(t and B.load(t) and B.load(t).state.moves == 1, "an unfinished deal saves and loads")
    check(B.load({ v = 1, state = {} }) == nil, "a broken save is ignored")
    -- Saves that look right but would break the screen are refused (review 3, #8).
    local badId = B.save(g5)
    badId.state.tableau[2][1].id = 0
    check(B.load(badId) == nil, "a card id outside 1-52 is refused")
    local badNumber = B.save(g5)
    badNumber.state.score = nil
    check(B.load(badNumber) == nil, "a missing score is refused")
end

-- The screen.
SlashCmdList.HONEYCOMB("")
local Games, BP = ns.Games, ns.BeecellPanel
local P = BP._test
check(#Games.tabs == 7 and Games.tabs[3]:GetText() == "Beecell", "a third tab: Beecell")
Games.select("beecell")
check(Games.currentKey() == "beecell" and P.game(), "Beecell on screen with a deal")
-- Banners (feature 12): Beecell has its own, starting with its loading banner. A click on
-- the board while one is up only dismisses it.
do
    local b = P.banners().banner
    check(b.isShowing(), "Beecell's loading banner shows when it first appears")
    local g = P.game()
    local col = g.state.tableau[1]
    local n = #col
    P.onCardDoubleClick(P.cards[col[n].id])
    check(#g.state.tableau[1] == n and g.state.moves == 0, "a double-click while a banner is up only dismisses it")
    b.clear()
    -- Milestones: the exact win that reaches 10.
    B.stats().gamesWon = 9
    local found = {}
    for i, s in ipairs({ "S", "H", "D", "C" }) do
        found[i] = {}
        for r = 1, (s == "C" and 12 or 13) do found[i][#found[i] + 1] = s .. r end
    end
    local w = position({ tableau = { { "C13" }, {}, {}, {}, {}, {}, {}, {} }, foundations = found })
    P.setGame(w)
    BP.refresh()
    P.onCardDoubleClick(P.cards[w.state.tableau[1][1].id])
    check(w.state.won and B.stats().gamesWon == 10 and b.isShowing(), "the 10th Beecell win: a milestone banner")
    b.clear()
end
do
    local g = position({ tableau = { { "H9" }, { "S8" }, {}, { "D1" }, { "C7", "H6", "S5" }, { "D8" }, { "C2" }, { "H3" } } })
    P.setGame(g)
    BP.refresh()
    P.onCardClick(P.cards[g.state.tableau[2][1].id])
    P.onCardClick(P.cards[g.state.tableau[1][1].id])
    check(#g.state.tableau[1] == 2, "click a card, then a column: it moves")
    P.onCardDoubleClick(P.cards[g.state.tableau[4][1].id])
    check(#g.state.foundations[1] == 1, "double-click: up")
    P.onDragStart(P.cards[g.state.tableau[5][1].id])
    P.slots.t6._mouseOver = true
    P.onDragStop()
    P.slots.t6._mouseOver = false
    check(#g.state.tableau[6] == 4, "dragging a run onto the red 8")
    P.onCardClick(P.cards[g.state.tableau[7][1].id])
    P.onSlotClick({ kind = "cell", i = 2 })
    check(#g.state.cells[2] == 1, "click a card, then a free cell")
    P.buttons.undo:GetScript("OnClick")()
    check(#g.state.cells[2] == 0, "Undo")
    -- The dragged card isn't hidden by a refresh, and letting go lands it even if WoW never
    -- sends OnDragStop (review 3, #6).
    local two = P.cards[g.state.tableau[7][1].id]
    local hidden, realHide = false, two.Hide
    two.Hide = function(self) hidden = true return realHide(self) end
    P.onDragStart(two)
    BP.refresh()
    check(not hidden and two:IsShown(), "the dragged card is never hidden mid-drag")
    P.slots.t8._mouseOver = true
    W.mouseDown = false
    W.advance(0.05)
    W.mouseDown = true
    P.slots.t8._mouseOver = false
    two.Hide = realHide
    check(#g.state.tableau[8] == 2 and not P.ghost[1]:IsShown(), "button up without OnDragStop: the 2 lands on the 3")
    check(P.status():find(L.scoreLabel), "status bar")
    local s0 = g.state.seconds
    W.advance(3)
    check(g.state.seconds > s0, "timer runs on screen")
    Games.select("solitaire")
    local s1 = g.state.seconds
    W.advance(3)
    check(g.state.seconds == s1, "and waits on another tab")
    Games.select("beecell")
    -- Hint: best move first, the next while it shows, the best again once faded (review 3, #1).
    local hg = position({ tableau = { { "H9" }, { "S8" }, {}, { "D2" }, {}, {}, {}, {} }, foundations = { { "D1" } } })
    P.setGame(hg)
    BP.refresh()
    local list = hg:hints()
    local function ringed(c) return P.cards[c.id].hintRing:IsShown() end
    BP.hint()
    check(ringed(list[1].cards[1]), "Hint rings the best move")
    BP.hint()
    check(ringed(list[2].cards[1]) and not ringed(list[1].cards[1]), "pressed again while it shows: the next move")
    W.advance(2.5)
    BP.hint()
    check(ringed(list[1].cards[1]), "pressed after it fades: the best move again")
    W.advance(2.5)
    -- Every card of a moving stack is ringed, and empty foundations show "A" (code
    -- review 5, #6 and #7).
    local sg = position({ tableau = { { "H9" }, { "S8", "H7" }, {}, {}, {}, {}, {}, {} } })
    P.setGame(sg)
    BP.refresh()
    check(P.slots.f1.ace:IsShown() and P.slots.f1.ace:GetText() == "A", "empty foundation shows A")
    local stack
    for k, h in ipairs(sg:hints()) do if #h.cards == 2 then stack = k end end
    check(stack, "a two-card move is hinted")
    for _ = 1, stack do BP.hint() end
    for _, c in ipairs(sg.state.tableau[2]) do check(ringed(c), "Hint rings every card of the stack") end
    W.advance(2.5)
    P.setGame(position({ foundations = { { "D1" } } }))
    BP.refresh()
    check(not P.slots.f1.ace:IsShown() and P.slots.f2.ace:IsShown(), "the A goes once a card is there")
end
-- Autocomplete box, win box, New Game asks mid-game, stats, saving.
do
    local found = {}
    for i, s in ipairs({ "S", "H", "D", "C" }) do
        found[i] = {}
        for r = 1, (s == "C" and 12 or 13) do found[i][#found[i] + 1] = s .. r end
    end
    local g = position({ tableau = { { "C13" }, {}, {}, {}, {}, {}, {}, {} }, foundations = found })
    g.state.moves = 4
    g:checkAutocomplete()
    P.setGame(g)
    BP.refresh()
    check(P.boxes.auto:IsShown(), "Victory is guaranteed! box")
    BP.autocomplete()
    W.advance(1)
    check(g.state.won and P.boxes.win:IsShown(), "autocomplete wins; You Win!")
    local panel = Games.byKey.beecell.panel
    check(panel.cascade:IsShown() and panel.confetti:IsShown(), "bouncing cards and confetti (code review 5, #16)")
    -- The win box has an X (code review 5, #15).
    local x
    for _, c in ipairs(P.boxes.win._children) do
        if c._kind == "Button" and c:GetText() ~= L.playAgain then x = c end
    end
    check(x, "the win box has an X")
    x:GetScript("OnClick")()
    BP.refresh()
    check(not P.boxes.win:IsShown(), "which keeps it closed")
    BP.deal()
    P.game():move({ P.game().state.tableau[1][#P.game().state.tableau[1]] }, T(1), CELL(1))
    BP.newGame()
    check(W.acceptPopup("HONEYCOMB_BEECELL_NEW") and P.game().state.moves == 0, "New Game asks first mid-game")
    -- Restart on the toolbar, after New Game, always asking first (Leah, 2026-11-29).
    check(P.buttons.restart._point.rel == P.buttons.new, "Restart sits after New Game")
    local function deal(gm)
        local ids = {}
        for i, col in ipairs(gm.state.tableau) do
            for k, c in ipairs(col) do ids[#ids + 1] = i .. ":" .. k .. ":" .. c.id end
        end
        return table.concat(ids, ",")
    end
    local fresh = deal(P.game())
    P.game():move({ P.game().state.tableau[1][#P.game().state.tableau[1]] }, T(1), CELL(1))
    P.buttons.restart:GetScript("OnClick")()
    check(ns.Confirm.isShown("HONEYCOMB_BEECELL_RESTART") and P.game().state.moves == 1, "Restart asks first")
    ns.Confirm.cancel()
    check(P.game().state.moves == 1, "Cancel keeps the game")
    P.buttons.restart:GetScript("OnClick")()
    check(W.acceptPopup("HONEYCOMB_BEECELL_RESTART") and P.game().state.moves == 0, "Restart Game: back to the start")
    check(deal(P.game()) == fresh and #P.game().state.cells[1] == 0, "the same deal")
    check(not P.game():canUndo(), "nothing to undo after Restart")
    local played = B.stats().gamesPlayed
    P.game():move({ P.game().state.tableau[1][#P.game().state.tableau[1]] }, T(1), CELL(1))
    P.buttons.restart:GetScript("OnClick")()
    W.acceptPopup("HONEYCOMB_BEECELL_RESTART")
    check(B.stats().gamesPlayed == played, "restarting an unwon game isn't a new game played")
    P.game().state.won = true
    P.buttons.restart:GetScript("OnClick")()
    W.acceptPopup("HONEYCOMB_BEECELL_RESTART")
    check(B.stats().gamesPlayed == played + 1 and not P.game().state.won and deal(P.game()) == fresh,
        "restarting a won game: the same deal, counted as a new game played")
    -- View Stats on the toolbar, after Restart (Leah, 2026-11-28 / 2026-11-29).
    check(P.buttons.stats._point.rel == P.buttons.restart, "View Stats sits after Restart")
    P.buttons.stats:GetScript("OnClick")()
    check(BP.statsBox:IsShown(), "View Stats: Beecell Statistics")
    BP.statsBox:Hide()
    P.game():move({ P.game().state.tableau[1][#P.game().state.tableau[1]] }, T(1), CELL(1))
    Games.saveAll()
    check(HoneycombDB.resume.beecell and HoneycombDB.resume.beecell.v == 1, "saved on logout")
end

-- Smart drop: dragging one card too many moves just the part that fits, like the app.
do
    Games.select("beecell")
    local function drag(card, slot)
        P.onDragStart(P.cards[card.id])
        P.slots[slot]._mouseOver = true
        P.onDragStop()
        P.slots[slot]._mouseOver = false
    end
    -- S10 H9 C8 onto a black 10: the 9 and 8 fit.
    local g = position({ tableau = { { "S10", "H9", "C8" }, { "C10" } } })
    P.setGame(g)
    BP.refresh()
    drag(g.state.tableau[1][1], "t2")
    check(#g.state.tableau[1] == 1 and #g.state.tableau[2] == 3 and g.state.tableau[2][2].rank == 9,
        "the part that fits moves; the extra card stays")
    -- Grabbed above a break in the run: the run underneath still moves.
    g = position({ tableau = { { "S2", "H9", "C8" }, { "C10" } } })
    P.setGame(g)
    BP.refresh()
    drag(g.state.tableau[1][1], "t2")
    check(#g.state.tableau[1] == 1 and #g.state.tableau[2] == 3, "a card that isn't part of the run is left behind")
    -- Onto a free cell only the bottom card fits.
    g = position({ tableau = { { "S10", "H9", "C8" } } })
    P.setGame(g)
    BP.refresh()
    drag(g.state.tableau[1][1], "c1")
    check(#g.state.cells[1] == 1 and g.state.cells[1][1].rank == 8 and #g.state.tableau[1] == 2,
        "a free cell takes the bottom card")
    BP.deal()
end

print(("Beecell tests passed (%d checks)"):format(checks))
W.checkCalls()   -- no new unmodelled WoW calls (review 2, #9)
print("BEECELL SMOKE TEST PASSED")
