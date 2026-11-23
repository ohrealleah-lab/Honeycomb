-- What carries between matches in one sitting: the last opponent (for Rematch), and the
-- steal state (one steal per match; after two rematch wins with nothing to steal, "steal
-- protection" lets any card you don't own be taken). Mirrors HoneycombViewModel.swift
-- (rematch, isStealEligible, applyStealProtection, confirmPendingSteal).
local _, ns = ...
local Board, Match, Rules, Profile = ns.Board, ns.Match, ns.Rules, ns.Profile
local PLAYER, OPPONENT = Board.PLAYER, Board.OPPONENT

local Session = {}
ns.Session = Session

local s = {
    rematchDeck = nil,       -- the last match's opponent card data (5)
    rematchRules = nil,
    rematchSuits = nil,
    rematchDifficulty = nil,
    isRematch = false,
    noStealWins = 0,         -- consecutive rematch wins with nothing to steal
    protection = false,      -- steal protection active
}
Session.state = s

function Session.canRematch() return s.rematchDeck ~= nil end

-- No Stress Mode (an option, fixed for the whole match): a strong random deck, and no
-- stealing.
local function playerDeck()
    if Profile.settings().noStressMode then return Profile.noStressDeck(), true end
    return Profile.activeDeckCards(), false
end

-- A brand-new match from the Rules screen's options.
function Session.newMatch()
    local o = Profile.options()
    local ruleList, adSuits = Rules.setup(o, o.difficulty)
    local deckCards, noStress = playerDeck()
    local deck = Match.rollOpponentDeck(o.difficulty, Rules.set(ruleList), adSuits, (not noStress) and Profile.owned() or nil)
    s.rematchDeck, s.rematchRules, s.rematchSuits, s.rematchDifficulty = deck, ruleList, adSuits, o.difficulty
    s.isRematch, s.noStealWins, s.protection = false, 0, false
    return Match.new({
        playerDeck = deckCards, opponentDeck = deck, difficulty = o.difficulty,
        ruleList = ruleList, adSuits = adSuits, noStress = noStress,
    })
end

-- The same opponent cards and rules again; whoever didn't start last time starts.
function Session.rematch(last)
    if not s.rematchDeck then return Session.newMatch() end
    s.isRematch = true
    local deckCards, noStress = playerDeck()
    return Match.new({
        playerDeck = deckCards, opponentDeck = s.rematchDeck,
        difficulty = s.rematchDifficulty, ruleList = s.rematchRules, adSuits = s.rematchSuits,
        playerStarts = Match.alternateStarter(), noStress = noStress,
    })
end

-- Can this board card be stolen? Never one you already own; with steal protection any
-- other card; otherwise only an opponent's card that you captured.
function Session.isStealEligible(m, cell)
    local data, owner = Board.cell(m.board, cell)
    if not data or Profile.owns(data.id) then return false end
    if s.protection then return true end
    local card = m.cellCard[cell]
    return card ~= nil and card.orig == OPPONENT and owner == PLAYER
end

function Session.hasStealableCard(m)
    for cell = 1, 9 do if Session.isStealEligible(m, cell) then return true end end
    return false
end

-- Called when a match is won: two rematch wins in a row with nothing to steal turn on
-- steal protection.
function Session.onWin(m)
    if not s.isRematch or s.protection then return end
    if Session.hasStealableCard(m) then
        s.noStealWins = 0
        return
    end
    s.noStealWins = s.noStealWins + 1
    if s.noStealWins >= 2 then
        s.noStealWins = 0
        s.protection = true
    end
end

-- Can the player steal after this match? (A win, the bank not full, not stolen yet,
-- something to steal.)
function Session.canSteal(m)
    return m.state == "over" and m.outcome == "win" and not m.noStress and not Profile.isBankFull()
        and not m.hasStolen and Session.hasStealableCard(m)
end

-- Takes the card into your Card Bank (one per match).
function Session.steal(m, cell)
    if m.noStress or m.hasStolen or not Session.isStealEligible(m, cell) then return false end
    local data = Board.cell(m.board, cell)
    Profile.unlock(data.id)
    ns.Stats.add("cardsStolen")
    m.hasStolen = true
    return true
end

-- Rematch streak banners and the same-difficulty banner need to know whether this match
-- is a rematch.
function Session.isRematch() return s.isRematch end

function Session.hasObtainedAllOpponentCards()
    if not s.rematchDeck then return false end
    for _, c in ipairs(s.rematchDeck) do if not Profile.owns(c.id) then return false end end
    return true
end

function Session.opponentCardsRemaining()
    local n = 0
    for _, c in ipairs(s.rematchDeck or {}) do if not Profile.owns(c.id) then n = n + 1 end end
    return n
end

function Session.stealProtectionActive() return s.protection end
