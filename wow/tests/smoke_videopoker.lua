-- Video Poker, called Draw Poker on screen (feature 15): the hand scoring checked against
-- the Mac's shared vectors, the deal / hold / draw rules and stats, saving a held hand, and
-- the screen in the fake WoW. Run from wow/:  luajit tests/smoke_videopoker.lua
package.path = "tests/?.lua;" .. package.path
local W = require("fakewow")
local json = require("json")
W.install()
math.randomseed(15)

local ns = W.loadAddon()
W.fire("ADDON_LOADED", "Honeycomb")
local VP, L = ns.VideoPoker, ns.L
local checks = 0
local function check(cond, msg)
    checks = checks + 1
    if not cond then error(msg, 2) end
end

-- "S1" = Ace of spades, "H13" = King of hearts; ids are made unique per call.
local nextId = 0
local function C(text)
    nextId = nextId + 1
    return { id = nextId, suit = text:sub(1, 1), rank = tonumber(text:sub(2)), up = true }
end
local function hand(...)
    local out = {}
    for i, t in ipairs({ ... }) do out[i] = C(t) end
    return out
end
-- A game holding `cards` (5), with `next` on top of the deck, then the rest of the 52.
local function rigged(cards, next)
    nextId = 0
    local g = VP.new()
    local s = g.state
    s.hand = hand(unpack(cards))
    s.deck = hand(unpack(next or {}))
    local used = {}
    for _, c in ipairs(s.hand) do used[c.suit .. c.rank] = true end
    for _, c in ipairs(s.deck) do used[c.suit .. c.rank] = true end
    for _, suit in ipairs({ "H", "D", "S", "C" }) do
        for r = 1, 13 do
            if not used[suit .. r] then s.deck[#s.deck + 1] = C(suit .. r) end
        end
    end
    s.held, s.phase, s.lastHandName = {}, "holding", ""
    return g
end

-- 1. The shared vectors: every hand's name, in all three types, matches the Mac's.
do
    local f = assert(io.open("../shared/VideoPoker/TestVectors/videopoker_hand_vectors.json"))
    local data = json.decode(f:read("*a"))
    f:close()
    local cases, bad = data.cases, 0
    check(cases.n >= 1000, "the shared Video Poker vectors are there")
    for k = 1, cases.n do
        local case, cards = cases[k], {}
        for i = 1, case.hand.n do
            local t = case.hand[i]
            cards[i] = { rank = tonumber(t:sub(1, -2)), suit = t:sub(-1) }
        end
        for _, v in ipairs(VP.VARIANTS) do
            local name = VP.score(cards, v)
            if name ~= case.expect[v][1] then
                bad = bad + 1
                if bad <= 5 then print("mismatch", v, table.concat(case.hand, " ", 1, case.hand.n), name, case.expect[v][1]) end
            end
            checks = checks + 1
        end
    end
    check(bad == 0, bad .. " Video Poker vector mismatches")
    print(("Video Poker vectors: %d hands x 3 types, all match"):format(cases.n))
end

-- 2. A few hands by name, to read easily.
do
    check(VP.score(hand("S10", "S11", "S12", "S13", "S1"), "jacksOrBetter") == "Royal Flush", "royal flush")
    check(VP.score(hand("H1", "D2", "C3", "S4", "H5"), "jacksOrBetter") == "Straight", "the wheel is a straight")
    check(VP.score(hand("H10", "D10", "C3", "S4", "H6"), "jacksOrBetter") == VP.NO_WIN, "a pair of 10s doesn't win")
    check(VP.score(hand("H11", "D11", "C3", "S4", "H6"), "jacksOrBetter") == "Jacks or Better", "a pair of Jacks wins")
    check(VP.score(hand("H11", "D11", "C3", "S4", "H6"), "deucesWild") == VP.NO_WIN, "Deuces Wild starts at three of a kind")
    check(VP.score(hand("H2", "D2", "C2", "S2", "H6"), "deucesWild") == "Four Deuces", "four deuces")
    check(VP.score(hand("H2", "D7", "C7", "S7", "H7"), "deucesWild") == "Five of a Kind", "five of a kind with a deuce")
    check(VP.score(hand("H2", "H10", "H11", "H12", "H13"), "deucesWild") == "Wild Royal Flush", "a wild royal")
    check(VP.score(hand("S1", "H1", "D1", "C1", "H6"), "bonusPoker") == "Four Aces", "four aces")
    check(VP.score(hand("S3", "H3", "D3", "C3", "H6"), "bonusPoker") == "Four 2s–4s", "four 3s")
    check(VP.score(hand("S9", "H9", "D9", "C9", "H6"), "bonusPoker") == "Four of a Kind", "four 9s")
end

-- 3. Deal, hold, draw and the stats.
do
    VP.resetStats()
    local g = VP.new()
    check(g.state.phase == "deal" and g:canDeal(), "a new game waits for Deal")
    check(g:deal() and #g.state.hand == 5 and #g.state.deck == 47, "Deal: 5 cards, 47 left")
    check(g.firstEver and VP.stats().handsPlayed == 1, "the very first hand ever, counted")
    check(not g:deal(), "no second Deal while holding")
    check(g:toggleHold(2) and g:isHeld(2), "click a card: held")
    g:toggleHold(2)
    check(not g:isHeld(2), "click again: let go")
    g:holdAll()
    check(g:isHeld(1) and g:isHeld(5), "Hold All")
    g:clearHolds()
    check(not g:isHeld(1), "Clear")

    -- A royal flush, all held: a win, a streak, a royal counted.
    local w = rigged({ "S10", "S11", "S12", "S13", "S1" })
    w:holdAll()
    check(w:draw() and w.state.phase == "result" and w.state.lastHandName == "Royal Flush", "draw: Royal Flush")
    local st = VP.stats()
    check(w:won() and w.justWon and st.handsWon == 1 and st.royalFlushCount == 1 and st.currentStreak == 1,
          "a win: hands won, royal flushes and the streak")
    check(VP.save(w) == nil, "a finished hand isn't saved")
    -- Held cards stay; the rest come from the top of the deck.
    local d = rigged({ "H11", "D11", "C3", "S4", "H6" }, { "C11", "D5", "S9" })
    d:toggleHold(1)
    d:toggleHold(2)
    d:draw()
    check(d.state.hand[1].rank == 11 and d.state.hand[3].suit == "C" and d.state.hand[3].rank == 11
          and d.state.hand[5].rank == 9, "held cards stay, the others come off the deck in order")
    check(d.state.lastHandName == "Three of a Kind" and st.currentStreak == 2 and st.longestStreak == 2, "three Jacks: streak 2")
    -- A losing hand ends the streak.
    local l = rigged({ "H2", "D5", "C9", "S3", "H7" })
    l:holdAll()
    l:draw()
    check(not l:won() and l.state.lastHandName == VP.NO_WIN and st.currentStreak == 0 and st.longestStreak == 2,
          "no win: the streak ends, the best stays")
    -- Putting a held hand away ends the streak; leaving a finished one doesn't.
    st.currentStreak = 3
    local a = rigged({ "H2", "D5", "C9", "S3", "H7" })
    a:abandon()
    check(st.currentStreak == 0 and a.state.phase == "deal", "a held hand thrown away ends the streak")
    st.currentStreak = 3
    local r = rigged({ "S10", "S11", "S12", "S13", "S1" })
    r:holdAll()
    r:draw()
    r:resetHandDisplay()
    check(st.currentStreak == 4 and r.state.phase == "deal", "a finished hand back to Deal keeps the streak")
end

-- 4. Saving a held hand.
do
    local g = rigged({ "H11", "D11", "C3", "S4", "H6" })
    g:toggleHold(1)
    local t = W.saveAndReload(VP.save(g))
    local back = VP.load(t)
    check(back and back.state.phase == "holding" and back:isHeld(1) and not back:isHeld(2)
          and back.state.hand[1].rank == 11 and #back.state.deck == 47, "a held hand comes back the same")
    local dup = VP.save(g)
    dup.deck[1].id = dup.hand[1].id
    check(VP.load(dup) == nil, "the same card twice is refused")
    local short = VP.save(g)
    short.deck[47] = nil
    check(VP.load(short) == nil, "a missing card is refused")
    local old = VP.save(g)
    old.v = 99
    check(VP.load(old) == nil, "another save version is refused")
    HoneycombDB.videopoker.options.variant = "nonsense"
    check(VP.variant() == "jacksOrBetter", "an unknown saved type falls back to Jacks or Better")
end

-- 5. The screen.
SlashCmdList.HONEYCOMB("")
local Games, VPP = ns.Games, ns.VideoPokerPanel
local P = VPP._test
check(#Games.tabs == 7 and Games.tabs[4]:GetText() == L.helpVideopokerTitle and L.helpVideopokerTitle == "Draw Poker",
      "a fourth tab: Draw Poker")
Games.select("videopoker")
check(Games.currentKey() == "videopoker" and P.game() and P.game().state.phase == "deal", "Draw Poker on screen, waiting for Deal")
do
    local b = P.banners().banner
    check(b.isShowing(), "Draw Poker's loading banner shows when it first appears")
    P.onCardClick(P.cards[1])
    check(not b.isShowing() and P.game().state.phase == "deal", "a click while a banner is up only dismisses it")
    b.clear()
end
-- Face down before the deal; Deal shows the hand and the holding buttons.
do
    check(P.showBacks() and not P.cards[1].card.up, "face-down cards before the deal")
    check(P.buttons.deal:IsShown() and not P.buttons.draw:IsShown(), "only Deal before the deal")
    P.buttons.deal:GetScript("OnClick")()
    local g = P.game()
    check(g.state.phase == "holding" and P.cards[1].card.up and P.cards[1].card == g.state.hand[1], "Deal: five cards face up")
    check(not P.buttons.deal:IsShown() and P.buttons.draw:IsShown() and P.buttons.holdAll:IsShown()
          and P.buttons.clear:IsShown(), "while holding: Hold All, Clear, Draw")
    local y0 = P.cards[3]._point.y
    P.onCardClick(P.cards[3])
    check(g:isHeld(3) and P.cards[3]._point.y == y0 + 18, "click a card: it's held and lifts")
    P.buttons.holdAll:GetScript("OnClick")()
    check(g:isHeld(1) and g:isHeld(5), "Hold All button")
    P.buttons.clear:GetScript("OnClick")()
    check(not g:isHeld(3) and P.cards[3]._point.y == y0, "Clear button: nothing held, back down")
    W.advance(0.5)
    check(P.cards[5]:GetAlpha() == 1, "the deal animation finishes")
end
-- Switching tabs mid-hand keeps the hand; /reload brings it back.
do
    local g = P.game()
    g:toggleHold(2)
    local first = g.state.hand[1].id
    Games.select("solitaire")
    Games.select("videopoker")
    check(P.game() == g and g.state.phase == "holding" and g:isHeld(2) and P.cards[1].card.id == first,
          "another tab and back: the same hand, still held")
    Games.saveAll()
    local saved = W.saveAndReload(HoneycombDB.resume.videopoker)
    check(saved and saved.v == 1, "a held hand is saved on logout")
    P.setGame(nil)
    Games.byKey.videopoker.load(saved)
    check(P.game() and P.game().state.phase == "holding" and P.game():isHeld(2) and P.game().state.hand[1].id == first,
          "and comes back after /reload")
    VPP.refresh()
end
-- Draw: the result box a second later, then face down five seconds after; a click deals.
do
    VP.resetStats()
    local g = rigged({ "S10", "S11", "S12", "S13", "S1" })
    P.setGame(g)
    VPP.refresh()
    g:holdAll()
    local played = #ns.Sound.played
    P.buttons.draw:GetScript("OnClick")()
    check(not P.resultBox():IsShown(), "no result box straight away")
    W.advance(1.1)
    check(P.resultBox():IsShown() and P.dim():IsShown(), "the result box over a darkened table")
    check(P.resultBox().title:GetText() == L.resultHandNameFmt:format(L.handRoyalFlush), "it names the hand: Royal Flush!")
    check(P.resultBox().line:GetText() == "", "no streak line for the first win")
    -- A win has confetti and a gold glow (code review 5, #17).
    check(ns.Games.byKey.videopoker.panel.confetti:IsShown() and P.resultBox().winGlow[1]:IsShown(),
        "confetti and a glowing box")
    local sounds = table.concat(ns.Sound.played, ",", played + 1)
    check(sounds:find("snap") and sounds:find("victory"), "draw and win sounds")
    W.advance(5.1)
    check(not P.resultBox():IsShown() and P.showBacks() and not P.cards[1].card.up and P.buttons.deal:IsShown(),
          "five seconds later the cards turn face down, ready to Deal")
    -- A second win in a row shows the streak; clicking the box deals.
    local g2 = rigged({ "H11", "D11", "C11", "S4", "H6" })
    P.setGame(g2)
    g2:holdAll()
    VPP.draw()
    W.advance(1.1)
    check(P.resultBox().line:GetText() == L.streakText2Fmt:format(2), "two wins in a row: the streak line")
    P.onResultClick()
    check(P.game().state.phase == "holding" and not P.resultBox():IsShown(), "clicking the result box deals again")
    -- A losing hand.
    local g3 = rigged({ "H2", "D5", "C9", "S3", "H7" })
    P.setGame(g3)
    g3:holdAll()
    VPP.draw()
    W.advance(1.1)
    check(not (P.resultBox().winGlow and P.resultBox().winGlow[1]:IsShown()), "no glow on a loss")
    check(P.resultBox().title:GetText() == L.notTodayPartner and P.resultBox().line:GetText() == "",
          "no win: Not today, partner!")
    -- Leaving a finished hand: it's back at Deal on return.
    Games.select("beecell")
    check(not P.resultBox():IsShown(), "another tab hides the result box")
    W.advance(6)
    Games.select("videopoker")
    check(P.game().state.phase == "deal" and P.showBacks() and not P.resultBox():IsShown(),
          "back on Draw Poker: a finished hand isn't shown again")
    Games.saveAll()
    check(HoneycombDB.resume.videopoker == nil, "nothing to save between hands")
end
-- Clicking the face-down cards deals, as on the Mac.
do
    local b = P.banners().banner
    check(b.isShowing(), "the stats were reset, so that deal was the first ever: its banner")
    b.clear()
    P.onCardClick(P.cards[2])
    check(P.game().state.phase == "holding", "a click on the face-down cards deals")
end
-- The 10th win: a milestone banner.
do
    local st = VP.stats()
    st.handsWon = 9
    local b = P.banners().banner
    b.clear()
    local g = rigged({ "S10", "S11", "S12", "S13", "S1" })
    P.setGame(g)
    g:holdAll()
    VPP.draw()
    check(st.handsWon == 10 and b.isShowing(), "the 10th Draw Poker win: a milestone banner")
    b.clear()
    W.advance(7)
end
-- Options: the type; mid-hand it asks first and ends the streak.
do
    HoneycombDB.videopoker.options.variant = "jacksOrBetter"
    P.game():resetHandDisplay()
    VPP.refresh()
    local O = ns.OptionsPanel
    O.open()
    local f = Games.byKey.videopoker.optionsFrame
    check(f and f:IsShown() and f.radios[1]:GetChecked() and not f.radios[2]:GetChecked(), "Options shows the type: Jacks or Better")
    f.radios[2]:GetScript("OnClick")()
    check(f.radios[2]:GetChecked() and not f.radios[1]:GetChecked(), "one type at a time")
    O._test.ok:GetScript("OnClick")()
    check(VP.variant() == "deucesWild", "between hands the new type just applies")
    -- Mid-hand: asks first; yes throws the hand away and ends the streak.
    VPP.deal()
    VP.stats().currentStreak = 4
    O.open()
    f.radios[3]:GetScript("OnClick")()
    O._test.ok:GetScript("OnClick")()
    check(VP.variant() == "deucesWild" and P.game().state.phase == "holding", "mid-hand: nothing changes before the answer")
    check(W.acceptPopup("HONEYCOMB_VIDEOPOKER_OPTIONS"), "it asks Start a new game?")
    check(VP.variant() == "bonusPoker" and P.game().state.phase == "deal" and VP.stats().currentStreak == 0,
          "yes: Bonus Poker, the hand put away, the streak ended")
    -- The hand is scored with the chosen type.
    local g = rigged({ "S1", "H1", "D1", "C1", "H6" })
    P.setGame(g)
    g:holdAll()
    VPP.draw()
    check(g.state.lastHandName == "Four Aces", "the hand is scored as Bonus Poker")
    W.advance(7)
end
-- View Stats: Draw Poker Statistics, no money rows; Reset Stats asks.
do
    check(P.buttons.stats:GetText() == L.viewStats and P.buttons.options,
          "Draw Poker's toolbar: Options, then View Stats (Leah, 2026-11-28)")
    P.buttons.stats:GetScript("OnClick")()
    local box = P.statsBox()
    check(box:IsShown(), "View Stats: Draw Poker Statistics")
    local labels = {}
    for _, r in ipairs(box.rows) do labels[#labels + 1] = r.label:GetText() end
    check(#labels == 6 and labels[1] == L.handsPlayed and labels[6] == L.royalFlushes, "the six iOS rows")
    for _, word in ipairs({ "redit", "ager", "ayout", "Paid", "Rebuy", "Bet", "Jackpot" }) do
        for _, t in ipairs(labels) do check(not t:find(word), "no money words in the stats: " .. word) end
    end
    check(box.rows[3].value:GetText():find("%%$"), "win rate as a percentage")
    Games.byKey.videopoker.hideStats()
    VPP.showStats()
    check(VP.stats().handsPlayed > 0, "there are stats to reset")
    ns.Confirm.show("HONEYCOMB_VIDEOPOKER_RESET_STATS")
    check(W.acceptPopup("HONEYCOMB_VIDEOPOKER_RESET_STATS") and VP.stats().handsPlayed == 0
          and VP.stats().longestStreak == 0 and box.rows[1].value:GetText() == "0", "Reset Stats asks, then clears them")
    VPP.statsBox:Hide()
end
-- No bet, credit, payout or jackpot wording in anything new (Leah, 2026-11-28).
do
    for _, k in ipairs({ "helpVideopokerTitle", "videoPokerStatistics", "dealButton", "holdAll", "vpDraw", "vpClear",
                         "pickerVariantLabel", "notTodayPartner", "handsPlayed", "handsWon", "royalFlushes" }) do
        local t = L[k]:lower()
        for _, word in ipairs({ "bet", "credit", "payout", "jackpot", "wager", "coin" }) do
            check(not t:find(word), "no " .. word .. " in " .. k)
        end
    end
end

print(("Video Poker tests passed (%d checks)"):format(checks))
W.checkCalls()   -- no new unmodelled WoW calls (review 2, #9)
print("VIDEO POKER SMOKE TEST PASSED")
