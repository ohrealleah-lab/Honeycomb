-- Stage 5 tests: the Card Bank, deck rules, Start Over, stealing, Rematch, and the
-- Manage Decks window. Run from the wow/ folder:  luajit tests/smoke_decks.lua
package.path = "tests/?.lua;" .. package.path
local W = require("fakewow")
W.install()
math.randomseed(5)

local ns = W.loadAddon()
W.fire("ADDON_LOADED", "Honeycomb")
local Board, Cards, Profile, Session, L, AI = ns.Board, ns.Cards, ns.Profile, ns.Session, ns.L, ns.AI
local PLAYER, OPPONENT = Board.PLAYER, Board.OPPONENT
local checks = 0
local function check(cond, msg)
    checks = checks + 1
    if not cond then error(msg, 2) end
end

local function cardsWithStars(stars, n)
    local out = {}
    for _, c in ipairs(ns.CARDS) do
        if c.stars == stars and #out < n then out[#out + 1] = c.id end
    end
    return out
end

---------------------------------------------------------------------------
-- Deck rules (the app's acceptance scenario 12)
---------------------------------------------------------------------------
do
    local five, four, three = cardsWithStars(5, 2), cardsWithStars(4, 3), cardsWithStars(3, 5)
    check(Profile.deckError({ five[1], five[2], three[1], three[2], three[3] }, "x") == "errTooMany5star", "two 5-star blocked")
    check(Profile.deckError({ five[1], four[1], four[2], three[1], three[2] }, "x") == "err5star4starCombo", "5-star + two 4-star blocked")
    check(Profile.deckError({ four[1], four[2], three[1], three[2], three[3] }, "x") == nil, "two 4-star without a 5-star allowed")
    check(Profile.deckError({ four[1], four[2], four[3], three[1], three[2] }, "x") == "errTooMany4star", "three 4-star blocked")
    check(Profile.deckError({ five[1], four[1], three[1], three[2], three[3] }, "x") == nil, "one 5-star + one 4-star allowed")
    check(Profile.deckError({ three[1] }, string.rep("a", 21)) == "errNameTooLong", "name over 20 blocked")
    check(not Profile.canSaveDeck({ three[1], three[2] }, "x"), "needs 5 cards")
    check(not Profile.canSaveDeck({ three[1], three[2], three[3], three[4], three[5] }, ""), "needs a name")
    check(Profile.canSaveDeck({ three[1], three[2], three[3], three[4], three[5] }, "Mine"), "a valid deck saves")
end

---------------------------------------------------------------------------
-- Start Over
---------------------------------------------------------------------------
do
    local before = {}
    for _, id in ipairs(HoneycombDB.decks[1].cardIds) do before[#before + 1] = Cards.byId(id).stars end
    table.sort(before)
    Profile.unlock(cardsWithStars(5, 1)[1])
    Profile.toggleFavorite(HoneycombDB.decks[1].cardIds[1])
    Profile.saveDeck(2, "Two", HoneycombDB.decks[1].cardIds)
    Profile.startOver()
    local after = {}
    for _, id in ipairs(HoneycombDB.decks[1].cardIds) do after[#after + 1] = Cards.byId(id).stars end
    table.sort(after)
    check(table.concat(before) == table.concat(after), "Start Over keeps the first deck's star make-up")
    check(Profile.ownedCount() == 5, "Start Over leaves only the new deck in the bank")
    check(next(HoneycombDB.favorites) == nil, "Start Over clears favorites")
    check(#HoneycombDB.decks[2].cardIds == 0 and HoneycombDB.decks[1].name == "Default", "Start Over resets the decks")
end

---------------------------------------------------------------------------
-- Stealing and Rematch, through the window
---------------------------------------------------------------------------
local UI, T = ns.UI, ns.UI._test
SlashCmdList.HONEYCOMB("")
local opts = HoneycombDB.options
opts.forceNormalMode = true
-- A strong deck (one 5-star, one 4-star, three 3-star: legal) so wins come often.
local strong = { cardsWithStars(5, 1)[1], cardsWithStars(4, 1)[1], unpack(cardsWithStars(3, 3)) }
for _, id in ipairs(strong) do Profile.unlock(id) end
Profile.saveDeck(1, "Strong", strong)

local function playUIMatch(newFn)
    newFn()
    local m = UI.match
    local steps = 0
    while m.state ~= "over" do
        steps = steps + 1
        check(steps < 3000, "match stuck")
        if m:isPlayerTurn() and not T.isBusy() and not T.playerCards[1].back:IsShown() then
            local hand = {}
            for i, c in ipairs(m.playerHand) do hand[i] = c.data end
            local hands = {}
            for i = 1, #hand do hands[i] = i end
            local k, cell = AI.computeHint(m.board, hand, {}, #m.opponentHand, hands, Board.empties(m.board), m.rules, 3)
            T.onHandClick(k)
            T.onCellClick(cell)
            W.advance(0.05)   -- (a card still turning over can't be played yet)
        else
            W.advance(0.25)
        end
    end
    return m
end

local stole, rematchChecked, lossBoxChecked = false, false, false
local changeDeckChecked = false

-- Rules bar (feature 5): just wide enough for its words, never wider than edge to edge.
do
    local bar = T.rulesBarWidget()
    local text = T.getRulesBar()
    check(bar:GetWidth() == #text * 7 + 32, "rules bar hugs its words")
    local maxW = bar:GetWidth()
    -- A long rules line stops at the full width.
    local o = ns.Profile.options()
    local saved = o.selectedRules
    o.selectedRules, o.forceNormalMode = {}, false
    for _, r in ipairs(ns.Rules.ALL) do o.selectedRules[r] = true end
    UI.refresh()
    check(bar:GetWidth() > maxW and bar:GetWidth() <= 600 - 32, "long rules stop at the full width")
    o.selectedRules = saved
    UI.refresh()
    check(bar:GetWidth() == #T.getRulesBar() * 7 + 32, "and shrink back")
end
for _ = 1, 30 do
    local m = playUIMatch(UI.newMatch)
    check(not T.postGame():IsShown(), "the result box waits 1.5 s")
    W.advance(1.6)
    local box = T.postGame()
    check(box:IsShown(), "the result box appears")
    -- Change Deck (feature 6): on its own row; opens Manage Decks, the box waits while it's
    -- open and comes back after; hidden in No Stress Mode.
    if not changeDeckChecked then
        changeDeckChecked = true
        check(box.changeDeck:IsShown() and box.changeDeck:GetText() == L.changeDeck, "Change Deck shows")
        box.changeDeck:GetScript("OnClick")()
        check(HoneycombDecksFrame:IsShown() and not box:IsShown(), "Manage Decks opens, the box waits")
        HoneycombDecksFrame:Hide()
        check(box:IsShown(), "the box comes back when Manage Decks closes")
        -- Follows the current No Stress setting (review 2, #7).
        Profile.settings().noStressMode = true
        T.showPostGame()
        check(not box.changeDeck:IsShown() and box:IsShown(), "no Change Deck with No Stress Mode on")
        Profile.settings().noStressMode = false
        T.showPostGame()
        check(box.changeDeck:IsShown(), "back with No Stress Mode off")
        -- Options' OK redraws the box, so Change Deck follows at once (review 3, #5).
        Profile.settings().noStressMode = true
        ns.UI.applySettings()
        check(box:IsShown() and not box.changeDeck:IsShown(), "Options' OK with No Stress on: Change Deck goes")
        Profile.settings().noStressMode = false
        ns.UI.applySettings()
        check(box:IsShown() and box.changeDeck:IsShown(), "Options' OK with it off: Change Deck comes back")
        -- Coming back from Manage Decks rebuilds the box (review 2, #2).
        box.lines:SetText("stale")
        box.changeDeck:GetScript("OnClick")()
        HoneycombDecksFrame:Hide()
        check(box:IsShown() and box.lines:GetText() ~= "stale", "the box is rebuilt after Manage Decks")
        -- Closed with its X, it stays closed (review 2, #1).
        local x
        for _, c in ipairs(box._children) do if c._kind == "Button" and c:GetText() == nil then x = c end end
        x:GetScript("OnClick")()
        ns.DecksWindow.open()
        HoneycombDecksFrame:Hide()
        check(not box:IsShown(), "the box stays closed after its X")
        T.showPostGame()
    end
    -- Your hand shows your starting deck after the match.
    check(T.playerCards[5].data == m.playerStartingDeck[5].data, "hand shows the starting deck after the match")
    if m.outcome ~= "win" then
        check(not box.steal:IsShown(), "no stealing after a loss or tie")
        lossBoxChecked = true
    elseif box.steal:IsShown() then
        -- Steal: pick a captured opponent card, confirm, and it's in the bank.
        box.steal:GetScript("OnClick")()
        check(T.isStealing() and not box:IsShown(), "steal mode replaces the result box")
        local target
        for cell = 1, 9 do
            if Session.isStealEligible(m, cell) then
                target = cell
                check(T.cells[cell].card.thickRing:IsShown(), "stealable cards are outlined")
            end
        end
        check(target, "a stealable card exists")
        local data = Board.cell(m.board, target)
        check(not Profile.owns(data.id), "the card isn't owned yet")
        T.onCellDoubleClick(target)
        check(W.acceptPopup("HONEYCOMB_CONFIRM_STEAL"), "the steal asks to confirm")
        check(Profile.owns(data.id), "the stolen card is in the Card Bank")
        check(box:IsShown() and box.title:GetText() == L.cardAddedToBank, "the box says the card was added")
        check(not box.steal:IsShown(), "only one steal per match")
        check(not Session.steal(m, target), "can't steal twice")
        stole = true

        -- Rematch: same opponent cards and rules, the other side starts.
        local oldDeck = {}
        for i, c in ipairs(m.opponentStartingDeck) do oldDeck[i] = c.data end
        local oldStarter = m.playerStarted
        box.rematch:GetScript("OnClick")()
        local r = UI.match
        check(r ~= m, "a new match started")
        for i, c in ipairs(r.opponentStartingDeck) do check(c.data == oldDeck[i], "rematch keeps the opponent's cards") end
        check(r.playerStarted ~= oldStarter, "rematch hands the first move to the other side")
        rematchChecked = true
        break
    end
end
check(stole and rematchChecked, "never got to steal and rematch")

-- The result box like the app's (code review 5, #1-3).
do
    local m = playUIMatch(UI.newMatch)
    W.advance(1.6)
    local box = T.postGame()
    if #m.opponentHand == 0 then m.opponentHand[1] = { data = ns.CARDS[1] } end
    local function oppShown() return not T.opponentCards[1].back:IsShown() end

    m.outcome = "loss"
    T.showPostGame()
    check(box.title:GetText() == L.notTodayPartner, "a loss says Not today, partner!")
    check(not oppShown(), "after a loss the opponent's cards stay face down")

    m.outcome, m.flavor = "win", nil
    T.showPostGame()
    check(oppShown(), "after a win the opponent's cards turn face up")
    local x
    for _, c in ipairs(box._children) do if c._kind == "Button" and c:GetText() == nil then x = c end end
    x:GetScript("OnClick")()
    check(not oppShown(), "closing the box turns them back")

    local isFull = Profile.isBankFull
    Profile.isBankFull = function() return true end
    m.noStress = false
    T.showPostGame()
    check(box.lines:GetText() == L.cardBankFullLine1 .. "\n" .. L.cardBankFullLine2, "a full bank is mentioned")
    m.noStress = true
    T.showPostGame()
    check(box.lines:GetText() == "", "No Stress Mode: no card-collecting lines")
    Profile.isBankFull = isFull
end

-- Manage Decks shows between matches only, and never in No Stress Mode (code review 5, #4).
do
    local button = T.decksButton()
    check(UI.match.state == "over" and button:IsShown(), "Manage Decks shows after a match")
    UI.newMatch()
    check(not button:IsShown(), "no Manage Decks during a match")
    UI.quitMatch()
    check(button:IsShown(), "it comes back when the match is quit")
    Profile.settings().noStressMode = true
    ns.UI.applySettings()
    check(not button:IsShown(), "no Manage Decks in No Stress Mode")
    Profile.settings().noStressMode = false
    ns.UI.applySettings()
    check(button:IsShown(), "back with No Stress Mode off")
end

-- After a match, Rematch is on the toolbar and Hint and Undo are gone (code review 5, #5).
do
    local rematch, hint, undo = T.rematchButton(), T.hintButton(), T.undoButton()
    UI.match = nil
    UI.refresh()
    check(not rematch:IsShown() and not undo:IsShown() and not hint:IsShown(), "no match: no Hint, Undo or Rematch")
    -- Before a match both hands are five card backs (code review 5, #9).
    for k = 1, 5 do
        check(T.playerCards[k]:IsShown() and T.playerCards[k].back:IsShown(), "your hand is face down")
        check(T.opponentCards[k]:IsShown() and T.opponentCards[k].back:IsShown(), "so is theirs")
    end
    UI.newMatch()
    check(not rematch:IsShown() and undo:IsShown(), "during a match: Undo, no Rematch")
    UI.quitMatch()
    local m = playUIMatch(UI.newMatch)
    W.advance(1.6)
    check(rematch:IsShown() and not hint:IsShown() and not undo:IsShown(), "after a match: Rematch instead")
    -- The result box glows gold on a win, and only then.
    local glow = T.postGame().winGlow
    check((glow ~= nil and glow[1]:IsShown()) == (m.outcome == "win"), "glow only on a win: " .. m.outcome)
    ns.Celebrate.glow(T.postGame(), false)
    local saved = m.outcome
    for _, outcome in ipairs({ "win", "loss", "tie" }) do
        m.outcome = outcome
        UI._test.showPostGame()
        check(T.postGame().winGlow[1]:IsShown() == (outcome == "win"), "glow on " .. outcome)
    end
    m.outcome = saved
    local width, count = 0, 0
    for _, b in ipairs(UI.toolbar) do
        if b:IsShown() then width, count = width + b:GetWidth(), count + 1 end
    end
    check(width + 6 * (count - 1) <= 600, "the toolbar still fits the window: " .. width)
    rematch:GetScript("OnClick")()
    check(UI.match ~= m and UI.match.state == "playing", "Rematch starts a new match")
    check(not rematch:IsShown() and undo:IsShown(), "and leaves the toolbar")
    UI.quitMatch()
end

-- Your hand is labelled with your rank, by cards collected (code review 5, #8).
do
    local count = Profile.ownedCount
    local function rank(n)
        Profile.ownedCount = function() return n end
        return Profile.rankName()
    end
    check(rank(9) == L.playerLabel and rank(10) == "Nurse Bee" and rank(49) == "Scout Bee", "the early ranks")
    check(rank(499) == "Swarm Leader" and rank(500) == "Hive Monarch", "the late ranks")
    check(rank(ns.Cards.count()) == "Apiarist", "every card: Apiarist")
    Profile.ownedCount = count
end

-- A changed Pollination/Smoked Out badge glows for a second (code review 5, #10).
do
    local card = ns.CardView.create(UIParent, 90, 127)
    card:SetCard(ns.CARDS[1], PLAYER, false, 1)
    check(not card.modGlow:IsShown(), "no glow just from showing a card")
    card:PulseModifier()
    check(card.modGlow:IsShown(), "the badge glows")
    W.advance(1.4)
    check(not card.modGlow:IsShown(), "and stops")
    card:PulseModifier()
    card:SetCard(ns.CARDS[2], PLAYER, false, 0)
    check(not card.modGlow:IsShown(), "another card takes no glow with it")
end

-- Only captured opponent cards you don't own can be stolen (without steal protection).
do
    local m = ns.Match.new({ playerDeck = { ns.CARDS[1], ns.CARDS[2], ns.CARDS[3], ns.CARDS[4], ns.CARDS[5] },
                             opponentDeck = { ns.CARDS[300], ns.CARDS[301], ns.CARDS[302], ns.CARDS[303], ns.CARDS[304] },
                             difficulty = "medium", ruleList = {}, playerStarts = true })
    m:playFull(PLAYER, 1, 1)
    check(not Session.isStealEligible(m, 1), "your own card can't be stolen")
end

-- Steal protection: two rematch wins in a row with nothing to steal make any card you
-- don't own stealable.
do
    local st = Session.state
    st.isRematch, st.protection, st.noStealWins = true, false, 0
    local m = ns.Match.new({ playerDeck = { ns.CARDS[400], ns.CARDS[401], ns.CARDS[402], ns.CARDS[403], ns.CARDS[404] },
                             opponentDeck = { ns.CARDS[410], ns.CARDS[411], ns.CARDS[412], ns.CARDS[413], ns.CARDS[414] },
                             difficulty = "medium", ruleList = {}, playerStarts = true })
    m:playFull(PLAYER, 1, 1)   -- one card of yours on the board, nothing captured
    check(not Session.hasStealableCard(m), "nothing to steal")
    Session.onWin(m)
    check(not Session.stealProtectionActive(), "one win isn't enough")
    Session.onWin(m)
    check(Session.stealProtectionActive(), "two rematch wins with nothing to steal turn on protection")
    check(Profile.owns(ns.CARDS[400].id) or Session.isStealEligible(m, 1), "with protection any unowned card can be stolen")
    st.isRematch, st.protection, st.noStealWins = false, false, 0
end

---------------------------------------------------------------------------
-- Manage Decks window
---------------------------------------------------------------------------
local DW = ns.DecksWindow
DW.open()
local D = DW._test
check(HoneycombDecksFrame:IsShown(), "Manage Decks opens")
check(D.deckRows[1].name:GetText() == "Strong", "deck 1 is listed")
check(D.deckRows[2].name:GetText() == L.emptySlotFmt:format(2), "empty slots say so")

-- Favorites: clicking a bank card marks it; the Favorites filter shows only those.
local first = D.bankGrid.cards[1]
local favId = first.id
first:GetScript("OnClick")(first, "LeftButton")
check(Profile.isFavorite(favId), "clicking a bank card makes it a favorite")
D.bar.buttons.fav:GetScript("OnClick")()
check(#D.bankGrid.ids == 1 and D.bankGrid.ids[1] == favId, "Favorites filter")
D.bar.buttons.clear:GetScript("OnClick")()
check(#D.bankGrid.ids == Profile.ownedCount(), "Clear shows the whole bank")
-- Stars filter cycles All -> 1 star -> ...
D.bar.buttons.stars:GetScript("OnClick")()
for _, id in ipairs(D.bankGrid.ids) do check(Cards.byId(id).stars == 1, "1-star filter") end
D.bar.buttons.clear:GetScript("OnClick")()
-- Stat search: type the top stat of a card; exact matches come first.
local target = Cards.byId(D.bankGrid.ids[1])
W.type(D.statBoxes[1], target.stats[1] == 10 and "A" or tostring(target.stats[1]))
local foundTarget = false
for _, id in ipairs(D.bankGrid.ids) do if id == target.id then foundTarget = true end end
check(foundTarget, "stat search finds the card")
for _, id in ipairs(D.bankGrid.ids) do
    check(math.abs(Cards.byId(id).stats[1] - target.stats[1]) <= 2, "stat search keeps only near matches")
end
W.type(D.statBoxes[1], "")

-- Deck Builder: build deck 2 from the bank, name it, save, set it active.
D.deckRows[2].editBtn:GetScript("OnClick")()
local B = DW._builder
local added = 0
for _, card in ipairs(B.grid.cards) do
    if card.id and added < 5 then
        local before = #B.editing.cards
        card:GetScript("OnClick")(card, "LeftButton")
        if #B.editing.cards > before then added = added + 1 end
    end
end
W.type(B.nameBox, "Bees")
local ok = Profile.canSaveDeck(B.editing.cards, "Bees")
B.save:GetScript("OnClick")()
if ok then
    check(HoneycombDB.decks[2].name == "Bees" and #HoneycombDB.decks[2].cardIds == 5, "Save Deck stores deck 2")
    D.deckRows[2].activeBtn:GetScript("OnClick")()
    check(Profile.activeIndex() == 2, "Set Active")
    local dealt = Profile.activeDeckCards()
    check(dealt[1].id == HoneycombDB.decks[2].cardIds[1], "the active deck is dealt next match")
else
    check(B.errorText:GetText() ~= "", "an invalid deck shows why")
end
-- Tapping a deck slot removes that card.
DW.openBuilder(2)
local n = #B.editing.cards
B.slots[1]:GetScript("OnClick")()
check(#B.editing.cards == n - 1, "tap a deck card to remove it")
B.cancel:GetScript("OnClick")()
check(#HoneycombDB.decks[2].cardIds == n, "Cancel keeps the saved deck")
-- Right-clicking a bank card takes it out of the deck, and never adds one (code review 5, #11).
DW.openBuilder(2)
local inDeck, outside = B.editing.cards[1], nil
local function bankCard(want)
    for _, card in ipairs(B.grid.cards) do if card.id == want then return card end end
end
B.grid:SetIds({ inDeck }, false)
local card = bankCard(inDeck)
n = #B.editing.cards
card:GetScript("OnClick")(card, "RightButton")
check(#B.editing.cards == n - 1, "right-click removes it from the deck")
card:GetScript("OnClick")(card, "RightButton")
check(#B.editing.cards == n - 1, "right-click doesn't add it")
B.cancel:GetScript("OnClick")()

-- Start Over from the window asks first.
DW.open()
ns.Confirm.show("HONEYCOMB_START_OVER")   -- what the Start Over button does
check(W.acceptPopup("HONEYCOMB_START_OVER"), "Start Over confirm")
check(Profile.ownedCount() == 5, "Start Over from the window")

print(("Decks tests passed (%d checks)"):format(checks))
W.checkCalls()   -- no new unmodelled WoW calls (review 2, #9)
print("DECKS SMOKE TEST PASSED")
