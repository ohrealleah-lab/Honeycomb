-- The code-review leftovers fixed on 2026-11-27 (review 3 #10, #12-#17; review 2 #9, #11),
-- so they can't come back. Run from wow/:  luajit tests/smoke_leftovers.lua
package.path = "tests/?.lua;" .. package.path
local W = require("fakewow")
W.install()
math.randomseed(61)

-- Review 3 #10: a client that doesn't know a tab template gets plain button tabs, never a
-- blank one. (Set before the window is built.)
local triedTemplates = {}
C_XMLUtil = { GetTemplateInfo = function(t) triedTemplates[#triedTemplates + 1] = t return nil end }
local realCreateFrame = CreateFrame
local madeWith = {}
CreateFrame = function(kind, name, parent, template)
    if name and name:find("^HoneycombFrameTab") then madeWith[name] = template end
    return realCreateFrame(kind, name, parent, template)
end

local ns = W.loadAddon()
W.fire("ADDON_LOADED", "Honeycomb")
local K, B, L, Profile, UI, Games = ns.Klondike, ns.Beecell, ns.L, ns.Profile, ns.UI, ns.Games
local SP, BP = ns.SolitairePanel, ns.BeecellPanel
local P, BPT = SP._test, BP._test
local checks = 0
local function check(cond, msg)
    checks = checks + 1
    if not cond then error(msg, 2) end
end

SlashCmdList.HONEYCOMB("")
check(#Games.tabs == 7, "seven tabs: five games, Themes and Settings")
check(madeWith.HoneycombFrameTab1 == "UIPanelButtonTemplate" and Games.tabs[1].plain,
      "#10: unknown tab templates aren't used; a plain button tab instead")
check(Games.tabs[2]:GetText() == L.gameSolitaire, "#10: and it has its name")
check(#triedTemplates >= 2, "#10: WoW was asked about each template first")
CreateFrame = realCreateFrame
C_XMLUtil = nil

-- Card positions, as in the Solitaire and Beecell tests: "S13" = suit + rank, "-" = face down.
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
local function run(suit, from, to)
    local out = {}
    for r = from, to do out[#out + 1] = suit .. r end
    return out
end
local function solitaire(spec)
    nextId = 0
    local g = K.new()
    local s = g.state
    s.tableau = {}
    for i = 1, 7 do s.tableau[i] = list(spec.tableau and spec.tableau[i]) end
    s.stock, s.waste = list(spec.stock), list(spec.waste)
    s.foundations = {}
    for i = 1, 4 do s.foundations[i] = list(spec.foundations and spec.foundations[i]) end
    s.wasteShown = math.min(#s.waste, s.drawMode == "one" and 1 or 3)
    g.initial = K.copyState(s)
    g:checkAutocomplete()
    return g
end
local function beecell(spec)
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
local function is(ref, kind, i) return ref and ref.kind == kind and ref.i == i end
local function hasHint(hints, from, to)
    for _, h in ipairs(hints) do
        if not h.stock and is(h.from, from.kind, from.i) and is(h.to, to.kind, to.i) then return true end
    end
    return false
end

local o = K.options()
o.drawMode, o.vegas = "three", false

---------------------------------------------------------------------------
-- Review 3 #12: hints scored like the Mac's
---------------------------------------------------------------------------
do
    -- Solitaire: turning over a card (two hidden under it: 500 + 2 x 150) beats a move up
    -- that isn't safe (200), though the old order put every move up first.
    local g = solitaire({
        tableau = { { "H5" }, { "-C3", "-D9", "S7" }, { "H8" } },
        foundations = { run("H", 1, 4) },
    })
    local h = g:hints()
    check(h[1] and is(h[1].from, "tableau", 2) and is(h[1].to, "tableau", 3) and h[1].cards[1].suit == "S",
          "#12 Solitaire: turning over a card is the best hint")
    check(hasHint(h, T(1), F(1)), "#12 Solitaire: the move up is still offered, later")
    check(h[1].score > h[#h].score, "#12 Solitaire: best first")

    -- An Ace is a safe move up (1000) and beats turning a card over.
    local g2 = solitaire({ tableau = { { "D1" }, { "-C3", "-D9", "S7" }, { "H8" } } })
    local h2 = g2:hints()
    check(is(h2[1].to, "foundation", 1) or h2[1].to.kind == "foundation", "#12 Solitaire: a safe move up first")

    -- Never straight back: after moving the 6 onto the 7, Hint won't move it back (though
    -- that move would count as progress: it frees the 7 of diamonds to go up).
    local g3 = solitaire({
        tableau = { { "S8", "H7", "C6" }, { "D7" } },
        foundations = { run("H", 1, 6), run("D", 1, 6) },
    })
    check(g3:move({ g3.state.tableau[1][3] }, T(1), T(2)), "moved the 6 of clubs onto the 7 of diamonds")
    check(not hasHint(g3:hints(), T(2), T(1)), "#12 Solitaire: Hint doesn't suggest moving it straight back")
    g3.lastMove = nil
    check(hasHint(g3:hints(), T(2), T(1)), "(that move is a hint when it isn't your last move reversed)")
    g3:draw()
    check(g3.lastMove == nil, "#12 Solitaire: a draw forgets the last move, like the app")

    -- Beecell: a free cell down to a column (500) beats a move up that isn't safe (200).
    local b = beecell({
        tableau = { { "H5" }, { "D10" } },
        cells = { { "S9" } },
        foundations = { run("H", 1, 4) },
    })
    local bh = b:hints()
    -- (Like the Mac, the 9 to an empty column scores highest: it opens up freeing a column.)
    check(is(bh[1].from, "cell", 1) and bh[1].to.kind == "tableau", "#12 Beecell: free cell to a column first")
    check(hasHint(bh, T(1), F(1)), "#12 Beecell: the move up is still offered")
    check(b:move({ b.state.cells[1][1] }, CELL(1), T(2)), "moved the 9 down")
    check(not hasHint(b:hints(), T(2), CELL(1)), "#12 Beecell: Hint doesn't suggest putting it straight back")
    b.lastMove = nil
    check(hasHint(b:hints(), T(2), CELL(1)), "(that move is a hint when it isn't your last move reversed)")
    b:undoMove()
    check(b.lastMove == nil, "#12 Beecell: Undo forgets the last move")
end

---------------------------------------------------------------------------
-- Review 3 #13: three Solitaire details like the Mac's
---------------------------------------------------------------------------
Games.select("solitaire")
W.advance(12)   -- the welcome banners pass
do
    -- A move up that also turns a card over shows +10 (the move's own points), not +15.
    local g = solitaire({ tableau = { { "-C5", "H2" } }, foundations = { { "H1" } }, stock = { "S4" } })
    P.setGame(g)
    SP.refresh()
    local two = g.state.tableau[1][2]
    local before = g.state.score
    P.onCardDoubleClick(P.cards[two.id])
    check(#g.state.foundations[1] == 2 and g.state.score == before + 15, "the score still gains 10 + 5")
    local PP = ns.PointPopup
    check(PP.text(P.popup()) == "+10", "#13: the popup says +10: " .. tostring(PP.text(P.popup())))

    -- Honey Mode's popup can be seen (Leah, 2026-11-30): it sits above every card, on the
    -- top-right corner of the card that scored, in that card's suit colour, like the Mac.
    do
        local function aboveCards(cardsT)
            for _, w in pairs(cardsT) do
                if w:IsShown() and w:GetFrameLevel() >= P.popup():GetFrameLevel() then return false end
            end
            return true
        end
        local f = P.popup()
        check(aboveCards(P.cards), "popup: above every Solitaire card")
        check(f._point.rel == P.cards[two.id] and f._point.point == "TOPRIGHT", "popup: on the scoring card's top-right corner")
        local r, gr, b = f.text:GetTextColor()
        check(r == 0.8 and gr == 0.1 and b == 0.1, "popup: a red card's popup is red")
        check(not f:IsMouseEnabled(), "popup: clicks go through it to the card")
        W.advance(PP.TIME + PP.FADE + 0.3)
        check(not f:IsShown(), "popup: gone after its second and its fade")

        -- A black card's is near-black.
        local k = solitaire({ tableau = { { "S1" } } })
        P.setGame(k)
        SP.refresh()
        P.onCardDoubleClick(P.cards[k.state.tableau[1][1].id])
        r, gr, b = f.text:GetTextColor()
        check(PP.text(f) == "+10" and r == 0.1 and gr == 0.1 and b == 0.1, "popup: a black card's popup is near-black")
        -- Undo takes it away, like the Mac's.
        SP.undo()
        check(not f:IsShown(), "popup: Undo hides it")

        -- A card put on top of the one that scored hides it (the Mac shows it on top cards only).
        local m = solitaire({ tableau = { { "H5" }, { "D3" } }, waste = { "S4" }, stock = { "C9" } })
        P.setGame(m)
        SP.refresh()
        local s4, h5, d3 = m.state.waste[1], m.state.tableau[1][1], m.state.tableau[2][1]
        P.onCardClick(P.cards[s4.id])
        P.onCardClick(P.cards[h5.id])
        check(PP.text(f) == "+5", "popup: waste to a column shows +5: " .. tostring(PP.text(f)))
        P.onCardClick(P.cards[d3.id])
        P.onCardClick(P.cards[s4.id])
        check(m.state.tableau[1][3] == d3 and not f:IsShown(), "popup: a card on top of it hides it")

        -- Honey Mode off: no popup.
        local settings = ns.Profile.settings()
        settings.honeyMode = false
        local q = solitaire({ tableau = { { "S1" } } })
        P.setGame(q)
        SP.refresh()
        P.onCardDoubleClick(P.cards[q.state.tableau[1][1].id])
        check(#q.state.foundations[1] + #q.state.foundations[2] + #q.state.foundations[3] + #q.state.foundations[4] == 1
            and not f:IsShown(), "popup: none with Honey Mode off")
        settings.honeyMode = true

        -- Beecell's is the same.
        Games.select("beecell")
        W.advance(12)   -- the welcome banners pass
        local bg = beecell({ tableau = { { "C1" } } })
        BPT.setGame(bg)
        BP.refresh()
        local ace = bg.state.tableau[1][1]
        BPT.onCardDoubleClick(BPT.cards[ace.id])
        local bf = BPT.popup()
        check(PP.text(bf) == "+10", "Beecell popup: says +10: " .. tostring(PP.text(bf)))
        check(aboveCards(BPT.cards), "Beecell popup: above every card")
        check(bf._point.rel == BPT.cards[ace.id], "Beecell popup: on the card that scored")
        r, gr, b = bf.text:GetTextColor()
        check(r == 0.1 and gr == 0.1 and b == 0.1, "Beecell popup: a black card's is near-black")
        BP.undo()
        check(not bf:IsShown(), "Beecell popup: Undo hides it")
        Games.select("solitaire")
        P.setGame(g)
        SP.refresh()
    end

    -- Undo during autocomplete takes back the whole run.
    local a = solitaire({
        tableau = { { "H13", "H12", "H11" }, { "C13" } },
        foundations = { run("H", 1, 10), run("D", 1, 13), run("S", 1, 13), run("C", 1, 12) },
    })
    P.setGame(a)
    SP.refresh()
    check(a.autocomplete, "autocomplete is offered")
    check(P.boxes.auto.title:GetText() == L.victoryGuaranteed, "#13: its box says \"Victory is guaranteed!\"")
    SP.autocomplete()
    W.advance(0.15)
    check(#a.state.tableau[1] == 1, "two cards have gone up")
    SP.undo()
    check(#a.state.tableau[1] == 3 and #a.state.tableau[2] == 1 and #a.state.foundations[1] == 10,
          "#13: Undo takes back the whole autocomplete run")
    check(not SP.autoRunning and #a.undo == 0, "autocomplete stopped; one undo was used")
end

---------------------------------------------------------------------------
-- Review 3 #14: a tab switch closes Options and the Statistics boxes
---------------------------------------------------------------------------
do
    ns.OptionsPanel.open()
    check(ns.OptionsPanel.isOpen(), "Options open on Solitaire")
    Games.select("beecell")
    check(not ns.OptionsPanel.isOpen(), "#14: switching tabs closes Options")
    BP.showStats()
    check(BPT.statsBox():IsShown(), "Beecell Statistics open")
    Games.select("solitaire")
    check(not BPT.statsBox():IsShown(), "#14: switching tabs closes Beecell's Statistics")
    SP.showStats()
    Games.select("solitaire")
    check(P.statsBox():IsShown(), "choosing the tab already on screen leaves it alone")
    Games.select("beecell")
    check(not P.statsBox():IsShown(), "#14: and Solitaire's closes too")
end

---------------------------------------------------------------------------
-- Review 3 #16: a running clock carries on after /reload (via SavedVariables text)
---------------------------------------------------------------------------
do
    local g = K.new()
    g:draw()
    check(g.state.timerOn and g:inProgress(), "a Solitaire deal with its clock running")
    g.state.seconds = 42
    local back = K.load(W.saveAndReload(K.save(g)))
    check(back and back.state.timerOn and back.state.seconds == 42, "#16 Solitaire: the clock keeps going after /reload")
    Profile.settings().noStressMode = true
    check(not K.load(W.saveAndReload(K.save(g))).state.timerOn, "#16: not if No Stress Mode is on now")
    Profile.settings().noStressMode = false

    local b = B.new()
    local moved
    for i = 1, 8 do
        if b:quickMove(T(i)) then moved = true break end
    end
    check(moved and b.state.timerOn, "a Beecell deal with its clock running")
    local bb = B.load(W.saveAndReload(B.save(b)))
    check(bb and bb.state.timerOn, "#16 Beecell: the clock keeps going after /reload")

    -- Review 3 #17: whole games through WoW's saved-data text and back, all three games.
    local ks = W.saveAndReload(K.save(g))
    check(#back.state.stock == #g.state.stock and #back.state.waste == #g.state.waste, "Solitaire: same stock and waste")
    for i = 1, 7 do
        check(#K.load(ks).state.tableau[i] == #g.state.tableau[i], "Solitaire: same column " .. i)
    end
    for i = 1, 8 do check(#bb.state.tableau[i] == #b.state.tableau[i], "Beecell: same column " .. i) end
end

---------------------------------------------------------------------------
-- Review 3 #17: Vegas bankroll through Undo, Restart and /reload
---------------------------------------------------------------------------
do
    o.vegas = true
    K.bankroll = 0
    local g = solitaire({ tableau = { { "-C5", "H2" }, { "D1" } }, foundations = { { "H1" } }, stock = { "S4" } })
    g.bankrollAtStart = K.bankroll + K.VEGAS_BUY_IN
    K.bankroll = g.bankrollAtStart
    g.state.score, g.initial.score = K.VEGAS_BUY_IN, K.VEGAS_BUY_IN
    local start = K.bankroll
    check(g:toFoundation(T(1)) == 500 and K.bankroll == start + 500, "Vegas: a card up is +$5")
    g:undoMove()
    check(K.bankroll == start, "#17 Vegas: Undo gives the $5 back")
    g:toFoundation(T(1))
    g:toFoundation(T(2))
    check(K.bankroll == start + 1000, "two cards up: +$10")
    g:restart()
    check(K.bankroll == start, "#17 Vegas: restarting an unwon deal rolls its gains back")
    -- A real deal (saves need all 52 cards) that has gained $10, through /reload.
    local d = K.new()
    d:draw()
    d.state.score = K.VEGAS_BUY_IN + 1000
    local saved = W.saveAndReload(K.save(d))
    K.bankroll = 0   -- a new login: the bankroll starts at $0
    local back = K.load(saved)
    check(back and K.bankroll == K.VEGAS_BUY_IN + 1000,
          "#17 Vegas: after /reload the bankroll is that deal's score: " .. tostring(K.bankroll))
    o.vegas = false
end

---------------------------------------------------------------------------
-- Review 3 #15: Honeycomb's "no move for a minute" waits a fresh minute on return
---------------------------------------------------------------------------
do
    local fired = 0
    local realFire = ns.BannerCatalog.fire
    ns.BannerCatalog.fire = function(key, ...)
        if key == "idle_action_no_action_taken_for_one_minute" then
            fired = fired + 1
        end
        return realFire(key, ...)
    end
    Games.select("honeycomb")
    W.advance(10)
    local T2 = UI._test
    local m
    for _ = 1, 20 do
        UI.newMatch()
        m = UI.match
        local steps = 0
        while not (m:isPlayerTurn() and not T2.isBusy() and not T2.playerCards[1].back:IsShown()) and steps < 600 do
            W.advance(0.1)
            steps = steps + 1
        end
        if m:isPlayerTurn() and m.state == "playing" then break end
    end
    check(m:isPlayerTurn(), "need your turn")
    W.advance(40)                    -- 40 s of your turn...
    Games.select("solitaire")
    W.advance(40)                    -- ...then 40 s away
    Games.select("honeycomb")
    W.advance(30)
    check(fired == 0, "#15: no idle nudge right after coming back")
    W.advance(35)
    check(fired == 1, "#15: it comes a full minute after you came back")

    -- Fights while the window is closed don't pile up idle nudges (Leah, 2026-12-05: about
    -- 15 played in a row when a flight opened the window after hours of questing).
    W.advance(10)
    SlashCmdList.HONEYCOMB("")              -- close the window, still your turn
    check(not _G.HoneycombFrame:IsShown(), "the window is closed")
    for _ = 1, 15 do                        -- 15 fights, two minutes apart
        W.fire("PLAYER_REGEN_DISABLED"); W.advance(10)
        W.fire("PLAYER_REGEN_ENABLED");  W.advance(110)
    end
    check(fired == 1, "no idle nudges while the window is closed: " .. fired)
    SlashCmdList.HONEYCOMB("")              -- a flight opens it
    W.advance(30)
    check(fired == 1, "none waiting when it opens")
    W.advance(35)
    check(fired == 2, "one, a full minute after it opened")
    ns.BannerCatalog.fire = realFire
    UI.quitMatch()
end

---------------------------------------------------------------------------
-- Review 2 #9 and #11: the result box's height and the rules bar's real measuring
---------------------------------------------------------------------------
do
    local box = UI._test.postGame()
    check(box:GetHeight() == 190, "R2 #11: the result box starts at its named height")
    local bar = UI._test.rulesBarWidget()
    check(bar:GetWidth() and bar:GetWidth() > 0, "R2 #9: the rules bar is measured with WoW's unbounded width")
end

---------------------------------------------------------------------------
-- A drag goes through a banner (Leah's video, 2026-11-27)
---------------------------------------------------------------------------
do
    -- A drag while a banner is up closes it and picks the cards up (a click only closes it).
    Games.select("beecell")
    local g = BPT.game()
    local b = BPT.banners().banner
    W.advance(12)   -- banners already waiting pass first
    b.clear()
    b.enqueue("Test banner")
    check(b.isShowing(), "a banner is up")
    local w
    for i = 1, 8 do
        local col = g.state.tableau[i]
        if #col > 0 then w = BPT.cards[col[#col].id] break end
    end
    BPT.onDragStart(w)
    check(not b.isShowing(), "banner: a drag closes it")
    check(BPT.ghost[1]:IsShown(), "banner: and the drag goes on")
    BPT.onDragStop()
end

---------------------------------------------------------------------------
-- Feature 14: creature card backs
---------------------------------------------------------------------------
do
    local CB, CV, PC = ns.CreatureBack, ns.CardView, ns.PlayingCard
    local function shown(card)
        local h = CB._test.model(card)
        return h ~= nil and h:IsShown()
    end
    local function choose(key)
        Profile.settings().cardBack = key
        UI.applySettings()
    end
    local hc = CV.create(UIParent, 72, 102)
    hc:SetCard({ stats = { 5, 5, 5, 5 }, stars = 1, suit = "H" }, ns.Board.OPPONENT, true)
    check(not shown(hc), "creature: a picture back shows no creature")
    choose("creature:murloc")
    check(CB.displayId == 31 and CV.backDisplay("creature:murloc") == 31, "creature: the Murloc is display 31")
    check(shown(hc) and CB._test.model(hc).shownId == 31, "creature: a face-down Honeycomb card shows it")
    check(hc.back:GetTexture() == CV.MEDIA .. "card_window.tga" and hc.backFill:IsShown(),
          "creature: under it (flips, covered cards) is the empty window (Leah's pick D)")
    local v = hc.backFill._vertex
    check(v and v[1] == 0 and v[2] == 0 and v[3] == 0, "creature: the window is pure black")
    hc:Flip(function() hc:SetCard(hc.data, ns.Board.OPPONENT, false) end)
    check(not shown(hc), "creature: the picture back shows during a flip")
    W.advance(0.5)
    check(not shown(hc), "creature: face up after the flip, no creature")
    hc:SetCard(hc.data, ns.Board.OPPONENT, true)
    check(shown(hc), "creature: face down again, the creature is back")

    local pc = PC.create(UIParent, 66, 93)
    pc:SetCard({ id = 1, suit = "S", rank = 5, up = false })
    check(shown(pc), "creature: a face-down playing card you can fully see shows it")
    pc.covered = true
    pc:SetCard({ id = 1, suit = "S", rank = 5, up = false })
    check(not shown(pc), "creature: a partly covered one keeps the picture back")

    -- Solitaire: the stock top gets it, the face-down column cards (always covered) don't.
    Games.select("solitaire")
    SP.deal()
    local g = P.game()
    check(shown(P.cards[g.state.stock[#g.state.stock].id]), "creature: Solitaire's stock shows it")
    check(not shown(P.cards[g.state.tableau[7][1].id]), "creature: covered column cards don't")

    -- Another creature, then back to a picture.
    choose("creature:hogger")
    check(CB._test.model(hc).shownId == 384, "creature: choosing Hogger shows Hogger")
    check(CB._test.model(hc).camera == 1, "creature: Hogger keeps WoW's own framing")
    choose("creature:whelp")
    check(CB._test.model(hc).shownId == 505 and CB._test.model(hc).camera == 1.5,
          "creature: the whelp's camera is pulled back so its wings fit the window")
    choose("creature:hogger")
    -- The preview card on the Themes tab follows the dropdown.
    ns.Games.select("themes")
    local OP = ns.OptionsPanel._test
    local _, preview = OP.backPreview()
    check(preview:IsShown() and preview.shownId == 384, "creature: the preview card shows the chosen creature")
    ns.OptionsPanel.pickBack("creature:onyxia")
    check(preview.shownId == 8570 and CB.displayId == 8570, "creature: the preview and the cards change at once")
    ns.OptionsPanel.pickBack("moogle")
    check(not preview:IsShown(), "creature: a picture back hides the preview's creature")
    choose("rainbow")
    check(not CB.displayId and not shown(hc) and not shown(pc), "creature: a picture back hides them all")
    -- The bee: a Retail bee, or a silithid wasp on Forever (this test client says Forever).
    local last = CV.CREATURES[#CV.CREATURES]
    check(last.key == "bee" and last.display == 11088 and last.label == "cardBackWasp",
          "creature: Forever gets the silithid wasp")
end

---------------------------------------------------------------------------
-- Feature 16: WoW's own pictures as card backs (an emblem on the cream card)
---------------------------------------------------------------------------
do
    local CV = ns.CardView
    local function choose(key)
        Profile.settings().cardBack = key
        UI.applySettings()
    end
    local hc = CV.create(UIParent, 72, 102)
    hc:SetCard({ stats = { 5, 5, 5, 5 }, stars = 1, suit = "H" }, ns.Board.OPPONENT, true)
    check(not hc.emblem:IsShown(), "WoW picture: none on a picture back")
    choose("wow:alliance")
    check(hc.back:GetTexture() == CV.MEDIA .. "card_window.tga" and hc.backFill:IsShown(),
          "WoW picture: on the cream edge with a coloured window (Leah's pick D)")
    check(hc.emblem:IsShown() and hc.emblem:GetTexture() == "Interface\\Icons\\INV_BannerPVP_02",
          "WoW picture: the Alliance crest in the middle")
    hc:Flip(function() end)
    check(hc.emblem:IsShown(), "WoW picture: stays through a flip (a picture can squash)")
    W.advance(0.5)
    hc:SetCard(hc.data, ns.Board.OPPONENT, false)
    check(not hc.emblem:IsShown(), "WoW picture: hidden face up")
    hc:SetCard(hc.data, ns.Board.OPPONENT, true)
    choose("wow:classMAGE")
    check(hc.emblem:IsShown() and hc.emblem:GetTexture() == "Interface\\TargetingFrame\\UI-Classes-Circles",
          "WoW picture: a class crest from WoW's class circles")
    check(hc.backFill._vertex[1] == 0.25 and hc.backFill._vertex[3] == 0.92, "WoW picture: the Mage window is Mage blue")
    local pc = ns.PlayingCard.create(UIParent, 66, 93)
    pc.covered = true
    pc:SetCard({ id = 2, suit = "S", rank = 5, up = false })
    check(pc.emblem:IsShown(), "WoW picture: on playing cards too")
    -- The Themes tab's preview card shows it.
    ns.Games.select("themes")
    local _, _, emblem = ns.OptionsPanel._test.backPreview()
    ns.OptionsPanel.pickBack("wow:horde")
    check(emblem:IsShown() and emblem:GetTexture() == "Interface\\Icons\\INV_BannerPVP_01", "WoW picture: the preview shows the Horde crest")
    ns.OptionsPanel.pickBack("creature:murloc")
    check(not emblem:IsShown(), "WoW picture: a creature hides the preview's emblem")
    choose("rainbow")
    check(not hc.emblem:IsShown() and not pc.emblem:IsShown(), "WoW picture: back to Rainbow Bee, no emblems")
end

-- Feature 19: logging in or /reload while already dead (or a ghost) doesn't open the
-- game; When Dead counts only at the moment you die.
do
    local s = ns.Profile.settings()
    if _G.HoneycombFrame and _G.HoneycombFrame:IsShown() then SlashCmdList.HONEYCOMB("") end
    s.autoOpenDead, s.autoCloseAlive = true, true
    local deadNow = true
    UnitIsDeadOrGhost = function() return deadNow end
    W.fire("PLAYER_ENTERING_WORLD", true, false)
    check(not _G.HoneycombFrame:IsShown(), "logged in as a ghost: When Dead doesn't open it")
    W.fire("PLAYER_ALIVE")
    check(not _G.HoneycombFrame:IsShown(), "still a ghost: nothing happens")
    deadNow = false
    W.fire("PLAYER_UNGHOST")
    deadNow = true
    W.fire("PLAYER_DEAD")
    W.advance(1 / 60)   -- When Dead opens a frame later (after WoW's own death handler)
    check(_G.HoneycombFrame:IsShown(), "but dying after that opens it")
    deadNow = false
    W.fire("PLAYER_UNGHOST")
    check(not _G.HoneycombFrame:IsShown(), "and coming back closes it")
    s.autoOpenDead, s.autoCloseAlive = false, false
    UnitIsDeadOrGhost = nil
end

W.checkCalls()   -- no new unmodelled WoW calls (review 2, #9)
print(("Leftovers tests passed (%d checks)"):format(checks))
print("LEFTOVERS SMOKE TEST PASSED")
