-- Solitaire (feature 8): the Klondike rules and scoring ported from the Mac, and its screen
-- in the fake WoW (tab, clicks, drags, double-clicks, timer, Options, stats, saving).
-- Run from wow/:  luajit tests/smoke_solitaire.lua
package.path = "tests/?.lua;" .. package.path
local W = require("fakewow")
W.install()
math.randomseed(41)

local ns = W.loadAddon()
W.fire("ADDON_LOADED", "Honeycomb")
local K, L, Profile = ns.Klondike, ns.L, ns.Profile
local checks = 0
local function check(cond, msg)
    checks = checks + 1
    if not cond then error(msg, 2) end
end

-- Builds a game in a chosen position. spec: { tableau = { {cards...} x7 }, stock, waste,
-- foundations }, cards written "S13" (suit + rank), face down with a leading "-".
local nextId = 0
local function C(text)
    local up = text:sub(1, 1) ~= "-"
    if not up then text = text:sub(2) end
    nextId = nextId + 1
    return { id = nextId, suit = text:sub(1, 1), rank = tonumber(text:sub(2)), up = up }
end
local function list(t)
    local out = {}
    for i, x in ipairs(t or {}) do out[i] = C(x) end
    return out
end
local function position(spec)
    nextId = 0
    local g = K.new()
    local s = g.state
    s.tableau = {}
    for i = 1, 7 do s.tableau[i] = list(spec.tableau and spec.tableau[i]) end
    s.stock, s.waste = list(spec.stock), list(spec.waste)
    s.foundations = {}
    for i = 1, 4 do s.foundations[i] = list(spec.foundations and spec.foundations[i]) end
    s.wasteShown = math.min(#s.waste, s.drawMode == "one" and 1 or 3)
    s.score = spec.score or s.score
    g.initial = K.copyState(s)
    return g
end
local function T(i) return { kind = "tableau", i = i } end
local function F(i) return { kind = "foundation", i = i } end
local WASTE = { kind = "waste" }

local o = K.options()
o.drawMode, o.vegas = "three", false

---------------------------------------------------------------------------
-- Dealing
---------------------------------------------------------------------------
do
    local before = K.stats().gamesPlayed
    local g = K.new()
    local s = g.state
    for i = 1, 7 do
        check(#s.tableau[i] == i, "column " .. i .. " has " .. i .. " cards")
        check(s.tableau[i][i].up, "its last card is face up")
        if i > 1 then check(not s.tableau[i][1].up, "the rest face down") end
    end
    check(#s.stock == 24 and #s.waste == 0, "24 cards in the stock")
    check(K.stats().gamesPlayed == before + 1, "a deal counts as a game played")
    local seen = {}
    for i = 1, 7 do for _, c in ipairs(s.tableau[i]) do seen[c.suit .. c.rank] = true end end
    for _, c in ipairs(s.stock) do seen[c.suit .. c.rank] = true end
    local n = 0
    for _ in pairs(seen) do n = n + 1 end
    check(n == 52, "52 different cards")
    -- Draw Three, then Draw One.
    g:draw()
    check(#s.waste == 3 and #s.stock == 21 and s.wasteShown == 3 and s.moves == 1, "Draw Three draws 3")
    check(s.waste[3].up, "drawn cards face up")
    o.drawMode = "one"
    local g1 = K.new()
    g1:draw()
    check(#g1.state.waste == 1, "Draw One draws 1")
    o.drawMode = "three"
end

---------------------------------------------------------------------------
-- Move rules and standard scoring
---------------------------------------------------------------------------
do
    local g = position({
        tableau = { { "-S2", "H9" }, { "C10" }, {}, { "D1" }, { "-C3", "S5" }, {}, {} },
        waste = { "S8" }, stock = { "H2" },
    })
    check(g:isValidMove({ g.state.waste[1] }, T(1)), "black 8 on red 9")
    check(not g:isValidMove({ g.state.tableau[2][1] }, T(1)), "black 10 not on red 9")
    check(not g:isValidMove({ g.state.tableau[2][1] }, T(3)), "only a King starts an empty column")
    check(g:isValidMove({ g.state.tableau[4][1] }, F(1)), "an Ace starts a foundation")
    local d = g:move({ g.state.waste[1] }, WASTE, T(1))
    check(d == 5 and g.state.score == 5, "waste to column: +5")
    d = g:move({ g.state.tableau[4][1] }, T(4), F(1))
    check(d == 10 and g.state.score == 15, "to a foundation: +10")
    -- A run moves together; uncovering a face-down card: +5.
    local run = g:pickUp(T(1), 2)
    check(#run == 2, "the 9 and the 8 move together")
    check(not g:isValidMove(run, T(3)), "a 9 run can't start an empty column")
    -- Moving the 5 off the 3 turns the 3 over.
    g.state.tableau[6] = { { id = 90, suit = "H", rank = 6, up = true } }
    local d2, revealed = g:move({ g.state.tableau[5][2] }, T(5), T(6))
    check(d2 == 5 and revealed and revealed.rank == 3 and revealed.up, "turning a card over: +5")
    check(g.state.score == 20, "score 20")
    -- Undo costs the undone move's points again (standard scoring).
    check(g:undoMove(), "undo")
    check(g.state.score == 10, "undo: back to 15, then -5 again = 10")
    check(not g.state.tableau[5][1].up, "and the 3 is face down again")
    -- Foundation back to a column: -15.
    g.state.tableau[3] = {}
    local g2 = position({ tableau = { { "S2" }, {}, {}, {}, {}, {}, {} }, foundations = { { "H1" } } })
    check(g2:move({ g2.state.foundations[1][1] }, F(1), T(2)) == nil, "an Ace can't go to an empty column")
    local g3 = position({ tableau = { { "C2" }, {}, {}, {}, {}, {}, {} }, foundations = { { "H1" } } })
    check(g3:move({ g3.state.foundations[1][1] }, F(1), T(1)) == -15, "a red Ace can go on a black 2 (the app's rule)")
    local g4 = position({ tableau = { { "C3" }, {}, {}, {}, {}, {}, {} }, foundations = { { "H1", "H2" } } })
    check(g4:move({ g4.state.foundations[1][2] }, F(1), T(1)) == -15 and g4.state.score == -15, "foundation to column: -15")
end

---------------------------------------------------------------------------
-- Vegas: $52 buy-in, +$5 a card up, passes limited, bankroll for the session
---------------------------------------------------------------------------
do
    o.vegas = true
    K.bankroll = 0
    local g = K.new()
    check(g.state.score == -5200 and K.bankroll == -5200, "Vegas buy-in -$52")
    check(g:maxRecycles() == 2, "Draw Three: 3 passes (2 recycles)")
    local g2 = position({ tableau = { {}, {}, {}, {}, {}, {}, {} }, waste = { "S1" }, score = -5200 })
    local before = K.bankroll
    check(g2:move({ g2.state.waste[1] }, WASTE, F(1)) == 500 and K.bankroll == before + 500, "a card up: +$5")
    -- Pass limits.
    local g3 = position({ tableau = { {}, {}, {}, {}, {}, {}, {} }, waste = { "S9", "H9" } })
    check(g3:recycle(), "recycle 1")
    g3:draw()
    check(g3:recycle(), "recycle 2")
    g3:draw()
    check(not g3:recycle() and not g3:canRecycle(), "only 2 recycles in Draw Three")
    o.drawMode = "one"
    local g4 = position({ tableau = { {}, {}, {}, {}, {}, {}, {} }, waste = { "S9" } })
    check(g4:maxRecycles() == 0 and not g4:recycle(), "Draw One: 1 pass, no recycle")
    o.drawMode = "three"
    check(K.money(-5200) == "-$52.00" and K.money(1250) == "$12.50", "money looks like the app's")
    o.vegas = false
    K.bankroll = 0
end

---------------------------------------------------------------------------
-- Winning: stats, streak, time bonus; autocomplete; stuck
---------------------------------------------------------------------------
do
    local suits = { "S", "H", "D", "C" }
    local found = {}
    for i, s in ipairs(suits) do
        found[i] = {}
        for r = 1, (s == "C" and 12 or 13) do found[i][#found[i] + 1] = s .. r end
    end
    local g = position({ tableau = { { "C13" }, {}, {}, {}, {}, {}, {} }, foundations = found })
    g.state.seconds = 100
    g.state.score = 500
    local st = K.stats()
    local won, streak = st.gamesWon, st.currentStreak
    g:checkAutocomplete()
    check(g.autocomplete, "autocomplete offered: all face up, stock and waste empty")
    local c, from, to = g:nextFoundationMove()
    check(c and c.rank == 13 and to.i == 4, "the King goes up next")
    g:move({ c }, from, to)
    check(g.state.won and st.gamesWon == won + 1 and st.currentStreak == streak + 1, "a win counts")
    -- 500 + 10 = 510, minus 2 per 10 s (20) = 490, plus 700000/100 = 7000.
    check(g.state.score == 7490, "timed win bonus like the app's: " .. g.state.score)
    check(st.shortestWinTime > 0, "fastest win kept")
    check(not g:canUndo(), "no undo after a win")
    -- Stuck: no moves and the deck can't be cycled.
    o.vegas = true
    local s2 = position({ tableau = { { "S5" }, { "S7" }, {}, {}, {}, {}, {} } })
    s2:checkStuck()
    check(s2.stuck and s2.stockExhausted, "no moves left once the deck can't be cycled")
    o.vegas = false
    -- Standard scoring: stuck only after recycling past where it was first seen.
    local s3 = position({ tableau = { { "S5" }, { "S7" }, {}, {}, {}, {}, {} }, waste = { "D9" } })
    s3:checkStuck()
    check(not s3.stuck, "not yet: the waste can still be recycled")
    s3:recycle()
    check(not s3.stuck, "not on the recycle itself: the app checks on the next move (review 3, #11)")
    s3:draw()
    check(s3.stuck, "stuck on the draw after recycling past it")
    -- A new deal after playing an unwon game breaks the streak.
    local g5 = K.new()
    g5:draw()
    st.currentStreak = 3
    g5:deal(true)
    check(st.currentStreak == 0, "abandoning a played deal ends the streak")
end

---------------------------------------------------------------------------
-- Hints, restart, saving
---------------------------------------------------------------------------
do
    local g = position({ tableau = { { "H9" }, {}, {}, { "D1" }, {}, {}, {} }, waste = { "S8" }, stock = { "C4" } })
    local h = g:hints()
    check(#h >= 2 and h[1].to.kind == "foundation", "hints put foundation moves first")
    -- A card that can safely go up is never sent to a column first (Leah, 2026-12-12).
    local up = position({ tableau = { { "H4" }, { "H13" }, { "D13" }, { "C13" }, {}, {}, {} }, waste = { "C3" },
                          foundations = { { "C1", "C2" }, { "H1", "H2" }, { "D1", "D2" }, {} } })
    check(up:hints()[1].to.kind == "foundation", "hint: the 3 goes up, not onto the red 4")
    local deep = position({ tableau = { { "-C4", "-C6", "-C8", "-C10", "H1" }, { "S2" }, { "H13" }, { "D13" }, { "C13" }, {}, {} } })
    check(deep:hints()[1].to.kind == "foundation", "hint: the Ace goes up, not onto the 2 (both turn a card over)")
    -- Restart: the same deal.
    local g2 = K.new()
    local firstCard = g2.state.tableau[7][7].suit .. g2.state.tableau[7][7].rank
    g2:draw()
    g2:restart()
    check(g2.state.moves == 0 and #g2.state.waste == 0 and
          g2.state.tableau[7][7].suit .. g2.state.tableau[7][7].rank == firstCard, "Restart replays the same deal")
    -- Save and load.
    g2:draw()
    local t = K.save(g2)
    check(t and t.v == 1, "an unfinished deal is saved")
    local back = K.load(t)
    check(back and back.state.moves == 1 and #back.state.waste == #g2.state.waste, "and loads back")
    check(K.save(K.new()) == nil, "an untouched deal isn't saved")
    check(K.load({ v = 1, state = { stock = {} } }) == nil, "a broken save is ignored")
    -- Saves that look right but would break the screen are refused too (review 3, #8).
    local badId = K.save(g2)
    badId.state.tableau[7][7].id = 99
    check(K.load(badId) == nil, "a card id outside 1-52 is refused")
    local badNumber = K.save(g2)
    badNumber.state.moves = "lots"
    check(K.load(badNumber) == nil, "a counter that isn't a number is refused")
    check(K.load(K.save(g2)), "and a good save still loads")
    -- The idle stock glow isn't forgotten across /reload (code review 6, #4).
    g2.hasDrawn, g2.nudged = false, false
    local fresh = K.load(K.save(g2))
    check(not fresh.hasDrawn and not fresh.nudged, "a deal that hasn't glowed still can")
    g2.hasDrawn, g2.nudged = true, true
    local used = K.load(K.save(g2))
    check(used.hasDrawn and used.nudged, "a used stock and a shown glow are remembered")
end

---------------------------------------------------------------------------
-- The screen: tab, clicks, drags, double-clicks, timer, Options, stats, saving
---------------------------------------------------------------------------
HoneycombDB.lastGame = "solitaire"   -- the window opens on Solitaire, the game played last
SlashCmdList.HONEYCOMB("")
local Games, SP = ns.Games, ns.SolitairePanel
local P = SP._test
check(Games.currentKey() == "solitaire" and not ns.UI._test.mainButton():IsVisible(), "opens on the game played last")
check(ns.AIRunner.isHidden(), "opened on Solitaire: Honeycomb's computer waits (review 3, #3)")
check(#Games.tabs >= 2, "tabs show with two games or more")
check(Games.tabs[2]:GetText() == L.gameSolitaire, "the second tab is Solitaire")
Games.select("solitaire")
check(Games.currentKey() == "solitaire" and P.game(), "Solitaire is on screen with a deal")
check(not ns.UI._test.mainButton():IsVisible(), "Honeycomb's panel is hidden")
-- Banners (feature 12): Solitaire's loading banner shows the first time it's on screen;
-- Honeycomb's waits until Honeycomb is. A click on the board while a banner is up only
-- dismisses it (the app's tap-catcher).
do
    local b = P.banners().banner
    check(b.isShowing(), "Solitaire's loading banner shows when it first appears")
    check(not ns.Banner.isShowing(), "Honeycomb's loading banner waits for Honeycomb")
    local g = P.game()
    local before = g.state.moves
    P.onSlotClick({ kind = "stock" })
    check(g.state.moves == before, "a click while a banner is up only dismisses it")
    b.clear()
end
do
    local g = P.game()
    local before = g.state.moves
    P.onSlotClick({ kind = "stock" })
    check(g.state.moves == before + 1 and #g.state.waste == 3, "clicking the stock draws")
    check(P.status():find(L.movesLabel), "the status bar shows moves")
    -- Timer runs while on screen, waits while away.
    local s0 = g.state.seconds
    W.advance(3)
    check(g.state.seconds >= s0 + 2, "the timer runs")
    Games.select("honeycomb")
    local s1 = g.state.seconds
    W.advance(3)
    check(g.state.seconds == s1, "the timer waits while on another tab")
    -- No Stress Mode changed from another tab leaves the paused game's time alone; its
    -- clock just stops (review 3, #2).
    Profile.settings().noStressMode = true
    ns.UI.applySettings()
    check(g.state.seconds == s1 and not g.untimed and not g.state.timerOn,
          "No Stress on from another tab: the paused clock stops, its time kept")
    Profile.settings().noStressMode = false
    ns.UI.applySettings()
    check(g.state.seconds == s1 and not g.untimed, "and off again: same time, still timed")
    Games.select("solitaire")
    P.onSlotClick({ kind = "stock" })
    W.advance(2.5)
    check(g.state.seconds > s1, "the next move starts the clock again")
end
-- A crafted position for clicks, drags and double-clicks.
do
    local g = position({
        tableau = { { "H9" }, { "C10" }, {}, { "D1" }, { "S12" }, { "H13" }, {} },
        waste = { "S8" }, stock = { "C4", "H5" },
    })
    P.setGame(g)
    SP.refresh()
    local waste = P.cards[g.state.waste[1].id]
    local nine = P.cards[g.state.tableau[1][1].id]
    P.onCardClick(waste)
    check(P.selected() and waste.ring:IsShown(), "clicking a card picks it up")
    P.onCardClick(nine)
    check(#g.state.tableau[1] == 2 and #g.state.waste == 0, "clicking the 9 puts the 8 on it")
    -- Double-click the Ace up.
    P.onCardDoubleClick(P.cards[g.state.tableau[4][1].id])
    check(#g.state.foundations[1] == 1, "double-click sends the Ace up")
    -- Drag the Queen onto the King.
    local queen = P.cards[g.state.tableau[5][1].id]
    P.onDragStart(queen)
    check(P.ghost[1]:IsShown(), "a ghost card follows the cursor")
    P.slots.t6._mouseOver = true
    P.onDragStop()
    P.slots.t6._mouseOver = false
    check(#g.state.tableau[6] == 2 and #g.state.tableau[5] == 0, "dropping on the King moves the Queen")
    check(not P.ghost[1]:IsShown(), "the ghost goes away")
    -- A drop nowhere puts it back.
    P.onDragStart(P.cards[g.state.tableau[6][2].id])
    P.onDragStop()
    check(#g.state.tableau[6] == 2, "dropped nowhere, nothing moves")
    -- The dragged card is never hidden while it's dragged, not even by the clock's refresh,
    -- and letting go works even if WoW never sends OnDragStop (review 3, #6).
    local q = P.cards[g.state.tableau[6][2].id]
    local hidden, realHide = false, q.Hide
    q.Hide = function(self) hidden = true return realHide(self) end
    g.state.timerOn = true
    P.onDragStart(q)
    W.advance(1.1)   -- a clock tick refreshes the screen mid-drag
    check(not hidden and q:IsShown(), "the dragged card is never hidden mid-drag")
    W.mouseDown = false   -- the button comes up; no OnDragStop is sent
    W.advance(0.05)
    W.mouseDown = true
    q.Hide = realHide
    check(not P.ghost[1]:IsShown(), "button up without OnDragStop: the ghost goes")
    P.onCardClick(q)
    check(P.selected(), "and cards can be clicked again (nothing stuck)")
    P.onCardClick(q)
    check(#g.state.tableau[6] == 2, "the Queen stayed where it was")
    -- Undo button.
    P.buttons.undo:GetScript("OnClick")()
    check(#g.state.tableau[5] == 1, "Undo puts the Queen back")
    -- Hint: the best move first; pressed again while it shows, the next one; once it has
    -- faded, the best one again, like the app (review 3, #1).
    local hg = position({ tableau = { { "H9" }, {}, {}, { "D1" }, { "C1" }, {}, {} }, waste = { "S8" } })
    P.setGame(hg)
    SP.refresh()
    local list = hg:hints()
    local function ringed(c) return P.cards[c.id].hintRing:IsShown() end
    check(#list >= 2, "two hints or more in this position")
    SP.hint()
    check(ringed(list[1].cards[1]), "Hint rings the best move")
    SP.hint()
    check(ringed(list[2].cards[1]) and not ringed(list[1].cards[1]), "pressed again while it shows: the next move")
    W.advance(2.5)
    check(not ringed(list[2].cards[1]), "the hint fades")
    SP.hint()
    check(ringed(list[1].cards[1]), "pressed after it fades: the best move again")
    W.advance(2.5)
    -- The card it goes onto keeps its ring while the clock ticks (review 3, #4).
    local rg = position({ tableau = { { "H9" }, {}, {}, {}, {}, {}, {} }, waste = { "S8" } })
    rg.state.moves, rg.state.timerOn = 1, true
    P.setGame(rg)
    SP.refresh()
    SP.hint()
    local nine = P.cards[rg.state.tableau[1][1].id]
    check(nine.hintRing:IsShown(), "Hint rings the card the 8 goes onto")
    -- Every card of a moving stack is ringed, and empty foundations show "A" (code
    -- review 5, #6 and #7).
    W.advance(2.5)
    local sg = position({ tableau = { { "H9" }, { "S8", "H7" }, {}, {}, {}, {}, {} } })
    P.setGame(sg)
    SP.refresh()
    for i = 1, 4 do
        check(P.slots["f" .. i].ace:IsShown() and P.slots["f" .. i].ace:GetText() == "A", "empty foundation shows A")
    end
    local stack
    for k, h in ipairs(sg:hints()) do if h.cards and #h.cards == 2 then stack = k end end
    check(stack, "a two-card move is hinted")
    for _ = 1, stack do SP.hint() end
    for _, c in ipairs(sg.state.tableau[2]) do
        check(P.cards[c.id].hintRing:IsShown(), "Hint rings every card of the stack")
    end
    W.advance(2.5)
    local ag = position({ foundations = { { "S1" }, {}, {}, {} } })
    P.setGame(ag)
    SP.refresh()
    check(not P.slots.f1.ace:IsShown() and P.slots.f2.ace:IsShown(), "the A goes once a card is there")
    P.setGame(rg)
    SP.refresh()
    SP.hint()
    W.advance(1.1)
    check(rg.state.seconds >= 1 and nine.hintRing:IsShown(), "and that ring stays through a clock tick")
    W.advance(2)
end
-- Win box and autocomplete box.
do
    local found = {}
    for i, s in ipairs({ "S", "H", "D", "C" }) do
        found[i] = {}
        for r = 1, (s == "C" and 11 or 13) do found[i][#found[i] + 1] = s .. r end
    end
    local g = position({ tableau = { { "C13", "C12" }, {}, {}, {}, {}, {}, {} }, foundations = found })
    g.state.moves = 5
    g:checkAutocomplete()
    P.setGame(g)
    SP.refresh()
    check(P.boxes.auto:IsShown(), "the autocomplete box shows")
    SP.autocomplete()
    W.advance(1)
    check(g.state.won and P.boxes.win:IsShown(), "autocomplete wins; the win box shows")
    check(P.boxes.win.lines:GetText():find(L.scoreFmt:sub(1, 5)), "with the score")
    for _, c in ipairs(P.boxes.win._children) do
        if c._kind == "Button" and c:GetText() == L.playAgain then c:GetScript("OnClick")() end
    end
    check(not P.game().state.won and P.game().state.moves == 0, "Play Again deals")
end
-- New Game mid-game asks first, inside the window (UI/Confirm.lua; Leah, 2026-11-26).
do
    local Confirm = ns.Confirm
    local g = P.game()
    g:draw()
    SP.newGame()
    local o = Confirm.current and Confirm.current.overlay
    check(o and o:IsVisible() and o:GetParent() == Games.byKey.solitaire.panel,
        "the question shows inside the window, over Solitaire")
    check(o.title:GetText() == L.newGameConfirmTitle and o.ok:GetText() == L.newGame
        and o.cancel:GetText() == L.cancel, "with its title, New Game and Cancel")
    check(o:IsMouseEnabled(), "it blocks the table behind it")
    -- Escape answers Cancel; other keys go on to the game.
    o:GetScript("OnKeyDown")(o, "W")
    check(o:IsShown(), "other keys don't close it")
    o:GetScript("OnKeyDown")(o, "ESCAPE")
    check(not o:IsShown() and P.game().state.moves == 1, "Escape cancels: the game goes on")
    -- Cancel does nothing; OK deals.
    SP.newGame()
    o.cancel:GetScript("OnClick")()
    check(not o:IsShown() and P.game().state.moves == 1, "Cancel: nothing happens")
    SP.newGame()
    check(W.acceptPopup("HONEYCOMB_SOLITAIRE_NEW"), "New Game asks first mid-game")
    check(P.game().state.moves == 0 and not o:IsShown(), "then deals")
end
-- Options: Draw One asks "Start a new game?" mid-game; Vegas gives a fresh bankroll.
do
    P.game():draw()
    ns.OptionsPanel.open()
    local g = Games.byKey.solitaire
    check(g.optionsFrame and g.optionsFrame:IsShown(), "Solitaire's options show in Options")
    g.optionsFrame.one:GetScript("OnClick")()
    ns.OptionsPanel._test.ok:GetScript("OnClick")()
    check(K.options().drawMode == "three", "not changed until confirmed")
    check(W.acceptPopup("HONEYCOMB_SOLITAIRE_OPTIONS"), "asks to start a new game")
    check(K.options().drawMode == "one" and P.game().state.drawMode == "one", "Draw One now")
    ns.OptionsPanel.open()
    g.optionsFrame.vegas:SetChecked(true)
    ns.OptionsPanel._test.ok:GetScript("OnClick")()
    check(K.options().vegas and P.game().state.score == -5200 and K.bankroll == -5200, "Vegas: fresh $52 buy-in")
    check(P.status():find(L.statusBankroll), "the status bar shows the bankroll")
    ns.OptionsPanel.open()
    g.optionsFrame.vegas:SetChecked(false)
    g.optionsFrame.three:GetScript("OnClick")()
    ns.OptionsPanel._test.ok:GetScript("OnClick")()
    check(not K.options().vegas, "Vegas off")
    -- No Stress Mode hides the status bar.
    Profile.settings().noStressMode = true
    ns.UI.applySettings()
    check(P.status() == "", "No Stress Mode hides the status bar")
    Profile.settings().noStressMode = false
    ns.UI.applySettings()
    -- View Stats (on the toolbar, after Options; Leah, 2026-11-28) shows Solitaire's stats.
    local stats = SP._test.buttons.stats
    check(stats:GetText() == L.viewStats and stats._point.rel == SP._test.buttons.options, "View Stats sits after Options")
    stats:GetScript("OnClick")()
    check(SP.statsBox:IsShown() and SP.statsBox.rows[1].label:GetText() == L.gamesPlayedColon, "Klondike Statistics")
    SP.statsBox:Hide()
end
-- Saving on logout, and the card back reaching playing cards.
do
    P.game():draw()
    Games.saveAll()
    check(HoneycombDB.resume.solitaire and HoneycombDB.resume.solitaire.v == 1, "an unfinished deal is saved on logout")
    Profile.settings().cardBack = "solibee"
    ns.UI.applySettings()
    local back = P.cards[1].back:GetTexture()
    check(back == ns.CardView.MEDIA .. "card_back.tga", "playing cards show the chosen back")
    Profile.settings().cardBack = "rainbow"
    ns.UI.applySettings()
    -- Every playing card's corner picture exists.
    for _, s in ipairs({ "S", "H", "D", "C" }) do
        for _, r in ipairs(ns.PlayingCard.RANK) do
            check(io.open("Honeycomb/Media/Cards/corner_" .. s .. r .. ".tga", "rb"), "corner picture " .. s .. r)
        end
    end
end
-- No addon file uses WoW's shared pop-ups at all: every question is asked inside the
-- addon's own windows (UI/Confirm.lua; Leah, 2026-11-26). Touching StaticPopupDialogs can
-- taint Blizzard's popups on Retail (review 3, #9).
do
    local users = {}
    for line in io.lines("Honeycomb/Honeycomb_Mainline.toc") do
        local file = line:match("^([%w_\\]+%.lua)%s*$")
        if file then
            local path = "Honeycomb/" .. file:gsub("\\", "/")
            local n = 0
            for src in io.lines(path) do
                n = n + 1
                local code = src:gsub("%-%-.*$", "")
                if code:find("StaticPopup") then users[#users + 1] = path .. ":" .. n end
            end
        end
    end
    check(#users == 0, "uses WoW's StaticPopup: " .. table.concat(users, ", "))
end

-- Banners (feature 12): the idle minute (on screen only), the first game ever, and a
-- banner waiting while another tab is on screen.
do
    Games.select("solitaire")
    local b = P.banners().banner
    local Catalog = ns.BannerCatalog
    local saveRand = Catalog.randomFloat
    Catalog.randomFloat = function() return 0 end   -- gated banners always fire
    SP.deal()
    b.clear()
    W.advance(59)
    check(not b.isShowing(), "no idle banner before a minute")
    W.advance(2)
    check(b.isShowing(), "a minute on screen with no move: the idle banner")
    b.clear()
    -- A move restarts the minute, and it doesn't count while another tab is on screen.
    W.advance(30)
    SP.draw()
    W.advance(40)
    Games.select("beecell")
    W.advance(70)
    ns.BeecellPanel._test.banners().banner.clear()
    Games.select("solitaire")
    check(not b.isShowing(), "the idle minute waited while Beecell was on screen")
    W.advance(61)
    check(b.isShowing(), "and starts again on coming back")
    b.clear()
    -- The very first deal ever.
    K.stats().gamesPlayed = 0
    SP.deal()
    local first = false
    for _, m in ipairs(ns.BANNERS.milestones_first_launch_ever.messages) do
        if b.text() == m then first = true end
    end
    check(first, "the very first Solitaire deal ever: its banner")
    b.clear()
    -- A banner waits while another tab is on screen, then shows again.
    b.enqueue("Hello")
    Games.select("honeycomb")
    W.advance(5)
    Games.select("solitaire")
    check(b.text() == "Hello", "a banner waits off screen and shows again on coming back")
    b.clear()
    -- Honeycomb's loading banner came when Honeycomb was first on screen, not before.
    local loading = 0
    for _, t in ipairs(ns.Banner.shownTexts) do
        for id, def in pairs(ns.BANNERS) do
            if id:find("^loading_") then
                for _, m in ipairs(def.messages) do if m == t then loading = loading + 1 end end
            end
        end
    end
    check(loading == 3, "one loading banner each for Honeycomb, Solitaire and Beecell: " .. loading)
    Catalog.randomFloat = saveRand
end

-- The table bee and the vignette on every game (Leah, 2026-11-26): Solitaire and Beecell
-- show the faint bee like the Mac; Honeycomb keeps its own behind its board. Hide the Bee
-- hides it; the vignette (on the shared table) shows on every tab.
do
    local bee, vig = ns.UI.tableBee, ns.UI._test.vignette()
    Games.select("solitaire")
    check(bee:IsVisible() and bee:GetAlpha() == 0.15 and bee:GetWidth() == 256, "the bee on Solitaire's table")
    check(vig:IsVisible(), "the vignette on Solitaire")
    Games.select("beecell")
    check(bee:IsVisible() and bee:GetWidth() == 261, "the bee on Beecell's table")
    check(vig:IsVisible(), "the vignette on Beecell")
    Games.select("honeycomb")
    check(not bee:IsShown() and vig:IsVisible(), "Honeycomb: its own board bee instead; the vignette too")
    Games.select("solitaire")
    Profile.settings().hideBee = true
    ns.UI.applySettings()
    check(not bee:IsShown(), "Hide the Bee hides it")
    Profile.settings().hideBee = false
    ns.UI.applySettings()
    check(bee:IsShown(), "and it comes back")
end

-- An unused stock glows after 5 idle seconds, once a game (code review 5, #13).
do
    Games.select("solitaire")
    Profile.settings().hideHintButton = false
    SP.deal()
    local g = P.game()
    local function glowing()
        local top = g.state.stock[#g.state.stock]
        return P.cards[top.id].hintRing:IsShown()
    end
    W.advance(4.5)
    check(not glowing(), "not yet")
    W.advance(1)
    check(glowing(), "the stock glows after 5 seconds")
    W.advance(3)
    check(not glowing(), "for 3 seconds")
    W.advance(10)
    check(not glowing(), "once a game")
    SP.deal()
    g = P.game()
    g:draw()
    W.advance(6)
    check(not glowing(), "no nudge once you've drawn")
    Profile.settings().hideHintButton = true
    SP.deal()
    g = P.game()
    W.advance(6)
    check(not glowing(), "none with Hide Hint Button")
    Profile.settings().hideHintButton = false
end
-- The Game Over box's Restart doesn't ask (#14); the win box has an X (#15).
do
    SP.deal()
    local g = P.game()
    g:draw()
    for _, c in ipairs(P.boxes.stuck._children) do
        if c._kind == "Button" and c:GetText() == L.restartGame then c:GetScript("OnClick")() end
    end
    check(not ns.Confirm.isShown("HONEYCOMB_SOLITAIRE_RESTART") and P.game().state.moves == 0, "Restart straight away")
    g = P.game()
    g.state.won = true
    SP.refresh()
    check(P.boxes.win:IsShown(), "the win box")
    local x
    for _, c in ipairs(P.boxes.win._children) do
        if c._kind == "Button" and c:GetText() ~= L.playAgain then x = c end
    end
    check(x, "has an X")
    x:GetScript("OnClick")()
    SP.refresh()
    check(not P.boxes.win:IsShown(), "which keeps it closed")
    SP.deal()
    P.game().state.won = true
    SP.refresh()
    check(P.boxes.win:IsShown(), "the next win shows it again")
    SP.deal()
end

-- A win sends the cards bouncing, with confetti (code review 5, #16).
do
    local found = {}
    for i, s in ipairs({ "S", "H", "D", "C" }) do
        found[i] = {}
        for r = 1, (s == "C" and 11 or 13) do found[i][#found[i] + 1] = s .. r end
    end
    local g = position({ tableau = { { "C13", "C12" }, {}, {}, {}, {}, {}, {} }, foundations = found })
    g.state.moves = 5
    g:checkAutocomplete()
    P.setGame(g)
    SP.refresh()
    local panel = Games.byKey.solitaire.panel
    SP.autocomplete()
    W.advance(0.5)
    local cascade, confetti = panel.cascade, panel.confetti
    check(g.state.won and cascade and cascade:IsShown() and confetti:IsShown(), "the cards and confetti")
    W.advance(1.5)
    local a = confetti:GetAlpha()
    check(confetti:IsShown() and a > 0.1 and a < 0.9,
          "later, the confetti is still part way through its fade (Leah, 2026-12-01): alpha " .. tostring(a))
    check(#cascade.active >= 1 and cascade.slots[1].widgets[1]:IsShown(), "a card is bouncing")
    local first = cascade.slots[1].widgets[1].card
    check(#cascade.queue == 52 - 1 and first.rank == 13, "King first: queue " .. #cascade.queue .. ", rank " .. tostring(first and first.rank))
    check(cascade.slots[1].widgets[2]:IsShown(), "with its trail")
    W.advance(10)
    check(#cascade.active > 1 and #cascade.active <= 12, "one at a time, never more than 12: " .. #cascade.active)
    check(not confetti:IsShown(), "the confetti is gone after its 1.5 s fade")
    local top = 0
    for _, slot in ipairs(cascade.slots) do
        for _, w in ipairs(slot.widgets) do top = math.max(top, w:GetFrameLevel() + 1) end   -- + its inner frame
    end
    check(#cascade.slots[1].widgets == 37, "each card has a trail of 36 (Leah, 2026-12-01: twice as long and smooth)")
    local A = ns.Celebrate.TRAIL_ALPHA
    check(math.abs(A[1] - 0.5) < 1e-9 and math.abs(A[36] - 0.04) < 1e-9 and ns.Celebrate.TRAIL_STEP == 0.03,
          "the trail fades from half to nearly clear, a copy every 0.03 s")
    for k = 2, 36 do check(A[k] < A[k - 1], "each copy fainter than the one before") end
    check(top < ns.Celebrate.BOX_LEVEL, "the longer trail still stays under the win box's level")
    check(P.boxes.win:GetFrameLevel() > top, "the box is above the cards and their trails")
    check(confetti:GetFrameLevel() > top, "the confetti is above them too")
    check(#confetti.bits == 288, "four times the confetti (Leah, 2026-11-30): " .. #confetti.bits)
    SP.deal()
    check(not cascade:IsShown() and #cascade.active == 0, "a new deal stops them")
    -- Left alone, every card leaves and it finishes by itself.
    ns.Celebrate.cascade(panel, 72, 102, { { x = 300, y = 80, cards = { { suit = "S", rank = 1 } } } })
    W.advance(20)
    check(not cascade:IsShown(), "it ends once the cards are gone")
    ns.Celebrate.cascade(panel, 72, 102, { { x = 300, y = 80, cards = { { suit = "S", rank = 1 } } } })
    Games.select("honeycomb")
    check(not cascade:IsShown() or not cascade:IsVisible(), "off screen on another tab")
    Games.select("solitaire")
end

-- /hcb party (Leah, 2026-12-01): the win show without a win.
do
    local stats = ns.Klondike.db and ns.Klondike.db().stats
    local before = stats and stats.gamesWon
    local g = P.game()
    local moves = g.state.moves
    Games.select("honeycomb")
    SlashCmdList.HONEYCOMB("  Party ")
    local panel = Games.byKey.solitaire.panel
    check(Games.currentKey() == "solitaire" and panel.cascade:IsShown() and panel.confetti:IsShown(),
          "from another tab: Solitaire, bouncing cards and confetti")
    check(#panel.cascade.queue + #panel.cascade.active == 52, "all 52 cards: " .. #panel.cascade.queue)
    check(not P.boxes.win:IsShown(), "no You Win! box")
    check(P.game() == g and g.state.moves == moves and not g.state.won, "the deal is untouched")
    check((stats and stats.gamesWon) == before, "no win counted")
    for _ = 1, 12 do W.advance(10) end
    check(not panel.cascade:IsShown(), "it ends by itself")
    Games.select("beecell")
    SlashCmdList.HONEYCOMB("party")
    local bpanel = Games.byKey.beecell.panel
    check(Games.currentKey() == "beecell" and bpanel.cascade and bpanel.cascade:IsShown(), "on Beecell: Beecell's own show")
    ns.Celebrate.stop(bpanel)
    Games.select("solitaire")
    SlashCmdList.HONEYCOMB("")
    check(not (_G.HoneycombFrame and _G.HoneycombFrame:IsShown()), "plain /hcb still opens and closes the window")
    SlashCmdList.HONEYCOMB("")
end

-- Smart drop: dragging one card too many moves just the part that fits, like the app.
do
    Games.select("solitaire")
    local g = position({ tableau = { { "S10", "H9", "C8" }, { "C10" }, {}, {}, {}, {}, {} } })
    P.setGame(g)
    SP.refresh()
    local function drag(card, slot)
        P.onDragStart(P.cards[card.id])
        P.slots[slot]._mouseOver = true
        P.onDragStop()
        P.slots[slot]._mouseOver = false
    end
    drag(g.state.tableau[1][1], "t2")   -- grabbed from the black 10: the 9 and 8 fit the 10
    check(#g.state.tableau[1] == 1 and #g.state.tableau[2] == 3 and g.state.tableau[2][2].rank == 9,
        "the part that fits moves; the extra card stays")
    check(g.state.moves == 1, "as one move")
    drag(g.state.tableau[2][1], "t3")   -- nothing in this stack can go on an empty column
    check(#g.state.tableau[2] == 3 and g.state.moves == 1, "nothing fits: nothing moves")
    SP.deal()
end

print(("Solitaire tests passed (%d checks)"):format(checks))
W.checkCalls()   -- no new unmodelled WoW calls (review 2, #9)
print("SOLITAIRE SMOKE TEST PASSED")
