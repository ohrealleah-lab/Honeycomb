-- Blackjack, called Video Blackjack on its tab (feature 15): the Mac's rules (hand values,
-- the dealer, Double, Split, every result, the stats and streak), saving a hand being
-- played, and the screen in the fake WoW. There are no shared vectors for Blackjack, so
-- the rules are checked hand by hand against BlackjackViewModel.swift.
-- Run from wow/:  luajit tests/smoke_blackjack.lua
package.path = "tests/?.lua;" .. package.path
local W = require("fakewow")
W.install()
math.randomseed(16)

local ns = W.loadAddon()
W.fire("ADDON_LOADED", "Honeycomb")
local BJ, L = ns.Blackjack, ns.L
local checks = 0
local function check(cond, msg)
    checks = checks + 1
    if not cond then error(msg, 2) end
end

-- "S1" = Ace of spades, "H13" = King of hearts.
local function C(text, up)
    local suits = { H = 0, D = 1, S = 2, C = 3 }
    local suit, rank = text:sub(1, 1), tonumber(text:sub(2))
    return { id = suits[suit] * 13 + rank, suit = suit, rank = rank, up = up ~= false }
end
local function cards(...)
    local out = {}
    for i, t in ipairs({ ... }) do out[i] = C(t) end
    return out
end
local function value(...) return BJ.handValue(cards(...)) end

-- A game being played: the player's two cards, the dealer's two (the second face down),
-- and `next` the cards to come off the deck, in order; then the rest of the 52.
local function rigged(player, dealer, next)
    local g = BJ.new()
    local s = g.state
    s.hands = { { cards = cards(unpack(player)) } }
    s.dealer = { C(dealer[1]), C(dealer[2], false) }
    local used = {}
    for _, list in ipairs({ player, dealer, next or {} }) do
        for _, t in ipairs(list) do used[t] = true end
    end
    s.deck = {}
    for _, suit in ipairs({ "H", "D", "S", "C" }) do
        for r = 1, 13 do
            if not used[suit .. r] then s.deck[#s.deck + 1] = C(suit .. r) end
        end
    end
    -- The deck deals from its end.
    local n = next or {}
    for i = #n, 1, -1 do s.deck[#s.deck + 1] = C(n[i]) end
    s.active, s.phase = 1, "playing"
    return g
end

-- 1. Hand values.
do
    check(value("S1", "H13") == 21, "Ace and King: 21")
    check(value("S1", "H1") == 12, "two Aces: 12")
    check(value("S1", "H6", "D9") == 16, "a soft hand turns hard: A 6 9 = 16")
    check(value("S1", "H1", "D1", "C1", "S7") == 21, "four Aces and a 7: 21")
    check(value("S12", "H11", "D2") == 22, "Queen, Jack, 2: bust at 22")
    local hidden = { C("S10"), C("H9", false) }
    check(BJ.handValue(hidden) == 10, "a face-down card doesn't count")
end

-- 2. Deal.
do
    BJ.resetStats()
    local g = BJ.new()
    check(g.state.phase == "deal" and g:canDeal(), "a new game waits for Deal")
    check(g:deal() and #g.state.hands == 1 and #g.state.hands[1].cards == 2 and #g.state.dealer == 2
          and #g.state.deck == 48, "Deal: two cards each, 48 left")
    check(g.state.dealer[1].up and not g.state.dealer[2].up, "the dealer's second card is face down")
    check(g.firstEver and BJ.stats().handsPlayed == 1, "the very first hand ever, counted")
    check(not g:deal(), "no second Deal while playing")
end

-- 3. Hit, Stand, Double and the dealer.
do
    BJ.resetStats()
    -- Stand on 20 against 10 + 7: the dealer stands on 17; a win.
    local g = rigged({ "S10", "H10" }, { "D10", "C7" })
    check(g:canAct() and not g:canDouble() and g:canSplit(), "20 of two 10s: Hit, Stand and Split, no Double")
    g:stand()
    check(g.state.phase == "result" and g.state.dealer[2].up and #g.state.dealer == 2, "stand: the dealer turns over and stands on 17")
    check(g.state.hands[1].result == "win" and g.state.outcome == "win" and g.justWon, "20 beats 17: a win")
    local st = BJ.stats()
    check(st.handsWon == 1 and st.currentStreak == 1, "hands won and the streak")
    -- Hit to a bust: the hand ends, the dealer doesn't draw.
    local b = rigged({ "S10", "H6" }, { "D5", "C6" }, { "S9", "H8" })
    b:hit()
    check(b.state.phase == "result" and b.state.hands[1].result == "bust" and b.state.outcome == "bust",
          "hit to 25: bust")
    check(#b.state.dealer == 2, "every hand bust: the dealer doesn't draw")
    check(st.handsLost == 1 and st.currentStreak == 0 and st.longestStreak == 1, "a loss ends the streak")
    -- Hit to 21 moves on by itself; the dealer draws to 17 on a soft hand too.
    local t = rigged({ "S5", "H6" }, { "D1", "C5" }, { "S10", "H1" })
    t:hit()
    check(t.state.phase == "result" and BJ.handValue(t.state.hands[1].cards) == 21, "a made 21 stands by itself")
    check(BJ.handValue(t.state.dealer) == 17 and #t.state.dealer == 3, "the dealer draws A 5 A: stands on soft 17")
    check(t.state.hands[1].result == "win", "21 beats 17")
    -- Double on 11: one card, then the hand stands.
    local d = rigged({ "S5", "H6" }, { "D10", "C8" }, { "S2", "H9" })
    check(d:canDouble(), "Double on 11")
    d:double()
    check(d.state.phase == "result" and #d.state.hands[1].cards == 3 and d.state.hands[1].doubled, "Double: one card and stand")
    check(d.state.hands[1].result == "loss" and d.state.outcome == "loss", "13 loses to 18")
    check(not rigged({ "S5", "H3" }, { "D10", "C8" }):canDouble(), "no Double on 8")
    check(not rigged({ "S10", "H2" }, { "D10", "C8" }):canDouble(), "no Double on 12")
    local three = rigged({ "S2", "H3" }, { "D10", "C8" }, { "S4" })
    three:hit()
    check(not three:canDouble(), "no Double with three cards")
    -- A push: same totals.
    local p = rigged({ "S10", "H8" }, { "D10", "C8" })
    p:stand()
    check(p.state.hands[1].result == "push" and p.state.outcome == "push", "18 against 18: a push")
    check(st.pushes == 1, "pushes counted")
    -- The dealer busts.
    local db = rigged({ "S10", "H2" }, { "D10", "C6" }, { "S10" })
    db:stand()
    check(BJ.handValue(db.state.dealer) == 26 and db.state.hands[1].result == "win", "the dealer busts: a win")
end

-- 4. Blackjacks.
do
    BJ.resetStats()
    -- The player's Blackjack: no action, resolved after 1.5 s, the dealer doesn't draw.
    local n = rigged({ "S1", "H13" }, { "D5", "C6" })
    check(not n:canAct() and not n:hit() and n:autoResolveDelay() == 1.5, "a player Blackjack: no action, resolved in 1.5 s")
    n:dealerTurn()
    check(n.state.hands[1].result == "blackjack" and n.state.outcome == "blackjack" and #n.state.dealer == 2,
          "Blackjack! and the dealer doesn't draw")
    check(BJ.stats().blackjacks == 1 and BJ.stats().handsWon == 1, "Blackjacks and hands won counted")
    -- The dealer's Blackjack: found at the deal (hole card face down), resolved after 1 s.
    local dn = rigged({ "S10", "H9" }, { "D1", "C12" })
    check(dn:dealerNaturalPending() and not dn:canAct() and dn:autoResolveDelay() == 1.0,
          "a dealer Blackjack: the player can't act, resolved in 1 s")
    check(not dn:stand() and not dn:hit() and not dn:canDouble(), "nothing works against it")
    dn:dealerTurn()
    check(dn.state.hands[1].result == "loss" and dn.state.outcome == "loss", "19 loses to the dealer's Blackjack")
    -- Hole card first: a 10 up and an Ace down is a Blackjack too.
    check(rigged({ "S10", "H9" }, { "D13", "C1" }):dealerNaturalPending(), "a 10 up, Ace down: Blackjack too")
    -- Both: a push.
    local both = rigged({ "S1", "H13" }, { "D1", "C12" })
    check(both:autoResolveDelay() == 1.0, "both Blackjacks: the dealer's comes first")
    both:dealerTurn()
    check(both.state.hands[1].result == "push" and both.state.outcome == "push", "both Blackjacks: a push")
    -- 21 in three cards isn't a Blackjack.
    local t = rigged({ "S5", "H6" }, { "D10", "C9" }, { "S10" })
    t:hit()
    check(t.state.hands[1].result == "win", "21 with three cards is just a win")
end

-- 5. Split.
do
    BJ.resetStats()
    BJ.stats().handsPlayed = 1
    local g = rigged({ "S8", "H8" }, { "D10", "C7" }, { "S3", "H10", "C10" })
    check(g:canSplit(), "two 8s: Split")
    g:split()
    local s = g.state
    check(#s.hands == 2 and s.active == 1 and #s.hands[1].cards == 2 and #s.hands[2].cards == 2, "Split: two hands of two")
    check(s.hands[1].cards[2].rank == 3 and s.hands[2].cards[2].rank == 10, "each hand gets the next card")
    check(BJ.stats().handsPlayed == 2, "a split counts as one more hand played")
    check(not g:canSplit(), "only one split per round")
    check(g:canDouble(), "Double after a split on 11")
    g:hit()   -- 11 + 10 = 21: moves on
    check(s.active == 2 and s.phase == "playing", "21 on the first hand moves on to the second")
    g:stand()
    check(s.phase == "result" and s.hands[1].result == "win" and s.hands[2].result == "win", "21 and 18 beat 17")
    check(s.outcome == "win" and BJ.stats().handsWon == 2 and BJ.stats().currentStreak == 1,
          "two hands won, the streak goes up by one round")
    -- A split 21 is not a Blackjack.
    local a = rigged({ "S1", "H1" }, { "D10", "C7" }, { "S13", "H8" })
    a:split()
    check(a.state.hands[1].splitAce and not a:canAct() and not a:hit() and a:autoResolveDelay() == 1.5,
          "split Aces: one card each, no action, resolved in 1.5 s")
    a:dealerTurn()
    check(a.state.hands[1].result == "win" and a.state.hands[2].result == "win" and a.state.outcome == "win",
          "A K after a split is a win, not Blackjack")
    -- A split with one hand won and one lost: no streak change upward, the round is lost.
    BJ.stats().currentStreak = 3
    local m = rigged({ "S9", "H9" }, { "D10", "C8" }, { "S10", "H5" })
    m:split()
    m:stand()   -- 19 stands
    m:stand()   -- 14 stands
    check(m.state.hands[1].result == "win" and m.state.hands[2].result == "loss", "19 wins, 14 loses")
    check(m.state.outcome == "win" and BJ.stats().currentStreak == 0, "the headline says a win, but a lost hand ends the streak")
    check(rigged({ "S1", "H1" }, { "D10", "C7" }):canSplit(), "two Aces can split")
    check(not rigged({ "S10", "H13" }, { "D10", "C7" }):canSplit(), "10 and King aren't the same rank: no split")
    -- A split where the second hand is already 21: it's skipped.
    local q = rigged({ "S10", "H10" }, { "D10", "C7" }, { "S5", "H1" })
    q:split()
    check(q.state.active == 1, "10 5 is played first")
    q:stand()
    check(q.state.phase == "result", "the second hand (10 A = 21) needed no move: the dealer played")
    check(q.state.hands[2].result == "win", "and 21 after a split is a plain win")
    -- A second hand that isn't finished waits for the player.
    local w = rigged({ "S7", "H7" }, { "D10", "C7" }, { "S5", "H1" })
    w:split()
    w:stand()
    check(w.state.active == 2 and w.state.phase == "playing", "7 A = 18 waits for Hit or Stand")
end

-- 6. Saving a hand being played.
do
    local g = rigged({ "S8", "H8" }, { "D10", "C7" }, { "S3", "H10" })
    g:split()
    local t = W.saveAndReload(BJ.save(g))
    local back = BJ.load(t)
    check(back and back.state.phase == "playing" and #back.state.hands == 2 and back.state.active == 1
          and back.state.hands[1].cards[2].rank == 3 and #back.state.deck == 46, "a split hand comes back the same")
    check(not back.state.dealer[2].up, "the hole card is still face down")
    local dup = BJ.save(g)
    dup.deck[1].id = dup.dealer[1].id
    check(BJ.load(dup) == nil, "the same card twice is refused")
    local short = BJ.save(g)
    short.deck[#short.deck] = nil
    check(BJ.load(short) == nil, "a missing card is refused")
    local old = BJ.save(g)
    old.v = 99
    check(BJ.load(old) == nil, "another save version is refused")
    local bad = BJ.save(g)
    bad.active = 3
    check(BJ.load(bad) == nil, "a hand number that doesn't exist is refused")
    -- A player Blackjack saved during its short wait comes back waiting.
    local n = BJ.load(W.saveAndReload(BJ.save(rigged({ "S1", "H13" }, { "D5", "C6" }))))
    check(n and n:autoResolveDelay() == 1.5, "a Blackjack saved during its wait still resolves")
    local done = rigged({ "S10", "H9" }, { "D5", "C6" })
    done:stand()
    check(BJ.save(done) == nil, "a finished hand isn't saved")
end

-- 7. The screen.
SlashCmdList.HONEYCOMB("")
local Games, BJP = ns.Games, ns.BlackjackPanel
local P = BJP._test
check(#Games.tabs == 7 and Games.tabs[5]:GetText() == L.helpBlackjackTitle and L.helpBlackjackTitle == "Video Blackjack",
      "a fifth tab: Video Blackjack")
Games.select("blackjack")
check(Games.currentKey() == "blackjack" and P.game() and P.game().state.phase == "deal", "Blackjack on screen, waiting for Deal")
do
    local b = P.banners().banner
    check(b.isShowing(), "Blackjack's loading banner shows when it first appears")
    P.onCardClick()
    check(not b.isShowing() and P.game().state.phase == "deal", "a click while a banner is up only dismisses it")
    b.clear()
end
-- Face down before the deal; Deal shows the cards, totals and the playing buttons.
do
    check(P.showBacks() and not P.dealerCards[1].card.up and not P.handCards[1][1].card.up, "face-down cards before the deal")
    check(P.labels.dealer:GetText() == L.dealerLabel and P.labels.player:GetText() == L.playerLabel, "no totals before the deal")
    check(P.buttons.deal:IsShown() and not P.buttons.hit:IsShown(), "only Deal before the deal")
    local g = rigged({ "S5", "H6" }, { "D10", "C7" }, { "S2", "H3" })
    P.setGame(g)
    P.setShowBacks(false)
    BJP.refresh()
    check(P.handCards[1][1].card == g.state.hands[1].cards[1] and not P.dealerCards[2].card.up, "the cards: the hole card face down")
    check(P.labels.dealer:GetText() == L.dealerLabel .. "  10" and P.labels.player:GetText() == L.playerLabel .. "  11",
          "the totals: only the dealer's face-up card counts")
    check(not P.buttons.deal:IsShown() and P.buttons.hit:IsShown() and P.buttons.stand:IsShown()
          and P.buttons.double:IsShown() and not P.buttons.split:IsShown(), "on 11: Hit, Stand, Double; no Split")
    local heard = #ns.Sound.played
    P.buttons.hit:GetScript("OnClick")()
    check(#g.state.hands[1].cards == 3 and P.handCards[1][3]:IsShown() and not P.buttons.double:IsShown(),
          "Hit: a third card, no more Double")
    check(ns.Sound.played[heard + 1] == "snap", "Hit plays the card sound")
    P.buttons.stand:GetScript("OnClick")()
    check(g.state.phase == "result" and P.buttons.deal:IsShown() and not P.buttons.hit:IsShown(), "Stand: the hand ends, Deal is back")
    -- Clicking the face-up cards after the hand doesn't deal, so the result box isn't
    -- skipped; only face-down cards deal, as on the Mac (code review 4, #1).
    P.banners().banner.clear()
    local played = BJ.stats().handsPlayed
    P.onCardClick()
    check(P.game() == g and g.state.phase == "result" and BJ.stats().handsPlayed == played,
          "a click on face-up cards after the hand doesn't deal")
    W.advance(1.1)
    check(P.resultBox():IsShown(), "the result box still shows a second later")
    W.advance(7)
end
-- Deal through the button; the dealer's Blackjack resolves by itself.
do
    P.banners().banner.clear()
    P.buttons.deal:GetScript("OnClick")()
    local g = P.game()
    check(g.state.phase == "playing" and P.handCards[1][1].card.up, "Deal: face-up cards")
    W.advance(2)
    check(P.dealerCards[2]:GetAlpha() == 1, "the deal fade-in finishes")
    -- Rig a dealer Blackjack as if just dealt, and let the screen resolve it.
    local dn = rigged({ "S10", "H9" }, { "D1", "C12" })
    P.setGame(dn)
    Games.select("solitaire")
    Games.select("blackjack")   -- coming back schedules the short wait
    check(not P.buttons.hit:IsEnabled() and not P.buttons.stand:IsEnabled(), "against a dealer Blackjack: Hit and Stand greyed out")
    W.advance(1.1)
    check(dn.state.phase == "result" and dn.state.dealer[2].up, "a second later the dealer's Blackjack ends the hand")
    W.advance(1.1)
    check(P.resultBox():IsShown() and P.resultBox().title:GetText() == L.notTodayPartner, "the result box: Not today, partner!")
    check(not (P.resultBox().winGlow and P.resultBox().winGlow[1]:IsShown()), "no glow on a loss")
    check(P.resultBox().values:GetText() == L.resultDealerValueFmt:format(21) .. "\n" .. L.resultPlayerValueFmt:format(19),
          "both totals in the box")
    W.advance(5.1)
    check(not P.resultBox():IsShown() and P.showBacks() and not P.dealerCards[1].card.up, "five seconds later: face down")
end
-- The result box: headline, streak, a click deals.
do
    BJ.resetStats()
    P.banners().banner.clear()
    local g = rigged({ "S10", "H10" }, { "D10", "C7" })
    P.setGame(g)
    P.setShowBacks(false)
    BJP.refresh()
    local played = #ns.Sound.played
    BJP.stand()
    check(not P.resultBox():IsShown(), "no result box straight away")
    W.advance(1.1)
    check(P.resultBox():IsShown() and P.dim():IsShown() and P.resultBox().title:GetText() == L.youWin,
          "the result box over a darkened table: You Win!")
    check(P.resultBox().line:GetText() == "", "no streak line for the first win")
    -- A win has confetti and a gold glow (code review 5, #17).
    check(ns.Games.byKey.blackjack.panel.confetti:IsShown() and P.resultBox().winGlow[1]:IsShown(),
        "confetti and a glowing box")
    local sounds = table.concat(ns.Sound.played, ",", played + 1)
    check(sounds:find("victory") and not sounds:find("snap"),
          "the win sound; Stand deals no card, so no card sound (code review 4, #6)")
    local before = #ns.Sound.played
    BJP.hit()   -- the hand is over: nothing happens, no sound
    check(#ns.Sound.played == before, "a move after the hand plays nothing")
    W.advance(6)
    local g2 = rigged({ "S1", "H13" }, { "D5", "C6" })
    P.setGame(g2)
    P.setShowBacks(false)
    Games.select("beecell")
    Games.select("blackjack")
    W.advance(1.6)
    check(g2.state.phase == "result", "the player's Blackjack resolves by itself")
    W.advance(1.1)
    check(P.resultBox().title:GetText() == L.resultHeadlineBlackjack and P.resultBox().line:GetText() == L.streakText2Fmt:format(2),
          "Blackjack! and two wins in a row")
    P.onResultClick()
    check(P.game().state.phase == "playing" and not P.resultBox():IsShown(), "clicking the result box deals again")
    W.advance(3)
end
-- Split on screen: two hands, the one being played outlined.
do
    P.banners().banner.clear()
    local g = rigged({ "S8", "H8" }, { "D10", "C7" }, { "S3", "H10" })
    P.setGame(g)
    P.setShowBacks(false)
    BJP.refresh()
    check(P.buttons.split:IsShown() and not P.outline():IsShown(), "two 8s: Split shows; no outline before a split")
    P.buttons.split:GetScript("OnClick")()
    check(P.handCards[2][1]:IsShown() and P.outline():IsShown(), "two hands, the first outlined")
    check(P.labels.player:GetText() == L.playerLabel .. "  11 / 18", "both totals")
    local x1 = P.outline()._point.x
    BJP.stand()
    check(g.state.active == 2 and P.outline()._point.x > x1, "Stand: the outline moves to the second hand")
    BJP.stand()
    check(g.state.phase == "result" and not P.outline():IsShown(), "the hand ends: no outline")
    W.advance(7)
    -- Leaving a finished hand: it's back at Deal on return.
    Games.select("videopoker")
    Games.select("blackjack")
    check(P.game().state.phase == "deal" and P.showBacks(), "back on Blackjack: a finished hand isn't shown again")
    Games.saveAll()
    check(HoneycombDB.resume.blackjack == nil, "nothing to save between hands")
end
-- /reload mid-hand brings it back.
do
    BJP.deal()
    local g = P.game()
    local first = g.state.hands[1].cards[1].id
    Games.saveAll()
    local saved = W.saveAndReload(HoneycombDB.resume.blackjack)
    if g.state.phase == "playing" then
        check(saved and saved.v == 1, "a hand being played is saved on logout")
        P.setGame(nil)
        Games.byKey.blackjack.load(saved)
        check(P.game() and P.game().state.phase == "playing" and P.game().state.hands[1].cards[1].id == first,
              "and comes back after /reload")
    end
    W.advance(3)
    BJP.refresh()
end
-- A split round that passes 10 wins: the milestone banner still shows (9 -> 11).
do
    W.advance(7)
    local b = P.banners().banner
    b.clear()
    BJ.stats().handsWon = 9
    local g = rigged({ "S8", "H8" }, { "D10", "C7" }, { "S3", "H10", "C10" })
    P.setGame(g)
    P.setShowBacks(false)
    BJP.refresh()
    BJP.split()
    BJP.hit()     -- 8 3 10 = 21
    BJP.stand()   -- 8 10 = 18
    check(BJ.stats().handsWon == 11 and b.isShowing(), "two wins at once, 9 to 11: the 10-wins banner")
    b.clear()
    W.advance(7)
end
-- View Stats: Blackjack Statistics, no money rows; Reset Stats asks.
do
    local O = ns.OptionsPanel
    O.open()
    check(Games.byKey.blackjack.optionsFrame == nil and not O.isOpen(), "Blackjack has no settings of its own")
    check(P.buttons.stats:GetText() == L.viewStats and not P.buttons.options,
          "Blackjack's toolbar: View Stats, no Options (Leah, 2026-11-28)")
    P.buttons.stats:GetScript("OnClick")()
    local box = P.statsBox()
    check(box:IsShown(), "View Stats: Blackjack Statistics")
    local labels = {}
    for _, r in ipairs(box.rows) do labels[#labels + 1] = r.label:GetText() end
    check(#labels == 8 and labels[1] == L.handsPlayed and labels[5] == L.statBlackjacks and labels[8] == L.statBestStreak,
          "the eight iOS rows")
    for _, word in ipairs({ "redit", "ager", "ayout", "Paid", "Rebuy", "Bet", "Jackpot" }) do
        for _, t in ipairs(labels) do check(not t:find(word), "no money words in the stats: " .. word) end
    end
    check(box.rows[6].value:GetText():find("%%$"), "win rate as a percentage")
    Games.byKey.blackjack.hideStats()
    O._test.cancel:GetScript("OnClick")()
    BJP.showStats()
    check(BJ.stats().handsPlayed > 0, "there are stats to reset")
    ns.Confirm.show("HONEYCOMB_BLACKJACK_RESET_STATS")
    check(W.acceptPopup("HONEYCOMB_BLACKJACK_RESET_STATS") and BJ.stats().handsPlayed == 0
          and BJ.stats().longestStreak == 0 and box.rows[1].value:GetText() == "0", "Reset Stats asks, then clears them")
    BJP.statsBox:Hide()
end
-- No bet, credit, payout or jackpot wording in anything new (Leah, 2026-11-28).
do
    for _, k in ipairs({ "helpBlackjackTitle", "blackjackStatistics", "dealerLabel", "playerLabel", "touchActionHit",
                         "touchActionStand", "touchActionDouble", "touchActionSplit", "resultHeadlineBlackjack",
                         "resultHeadlinePush", "resultHeadlineBust", "resultDealerValueFmt", "resultPlayerValueFmt",
                         "statHandsLost", "statPushes", "statBlackjacks" }) do
        local t = L[k]:lower()
        for _, word in ipairs({ "bet", "credit", "payout", "jackpot", "wager", "coin" }) do
            check(not t:find(word), "no " .. word .. " in " .. k)
        end
    end
end

-- 8. Many random hands played out: the rules never break.
do
    BJ.resetStats()
    local g = BJ.new()
    local played = 0
    for _ = 1, 3000 do
        g:deal()
        local s = g.state
        local guard = 0
        while s.phase == "playing" and guard < 30 do
            guard = guard + 1
            if g:autoResolveDelay() then
                g:dealerTurn()
            else
                local r = math.random(1, 4)
                if r == 1 and g:canSplit() then g:split()
                elseif r == 2 and g:canDouble() then g:double()
                elseif r == 3 then g:stand()
                else g:hit() end
            end
        end
        check(s.phase == "result" and s.outcome, "every hand ends with a result")
        local count = #s.deck + #s.dealer
        for _, h in ipairs(s.hands) do count = count + #h.cards end
        check(count == 52, "no card lost or doubled")
        local dv = BJ.handValue(s.dealer)
        local live = false
        for _, h in ipairs(s.hands) do if BJ.handValue(h.cards) <= 21 then live = true end end
        local natural = #s.hands == 1 and BJ.isNatural(s.hands[1])
        if live and not natural then check(dv >= 17, "the dealer draws to 17 while a hand is live") end
        if not live then check(#s.dealer == 2, "no dealer draw when every hand busts") end
        played = played + #s.hands
        g.justWon = nil
    end
    local st = BJ.stats()
    check(st.handsPlayed == played and st.handsWon + st.handsLost + st.pushes == played,
          "every hand played is a win, loss or push")
    print(("Blackjack: 3,000 random rounds (%d hands) played out cleanly; won %.1f%%"):format(played, st.handsWon * 100 / played))
end

print(("Blackjack tests passed (%d checks)"):format(checks))
W.checkCalls()   -- no new unmodelled WoW calls (review 2, #9)
print("BLACKJACK SMOKE TEST PASSED")
