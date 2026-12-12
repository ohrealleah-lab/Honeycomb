-- Saved player data (HoneycombDB, per account), mirroring HoneycombProfileManager in
-- HoneycombDeck.swift: the Card Bank (unlocked cards), 5 saved decks, the active deck,
-- favorites, and the Rules screen's match options.
local _, ns = ...
local Cards = ns.Cards
local Profile = {}
ns.Profile = Profile

Profile.DECK_SLOTS = 5
Profile.MAX_NAME = 20

local function sortedCopy(list)
    local copy = {}
    for k = 1, #list do copy[k] = list[k] end
    table.sort(copy)
    return copy
end

local function emptyDecks()
    local decks = {}
    for k = 1, Profile.DECK_SLOTS do decks[k] = { name = "", cardIds = {} } end
    return decks
end

-- A damaged save (the wrong kind of value) falls back to the default instead of erroring,
-- like the Mac; everything else in it is kept.
local function tableAt(t, k)
    if type(t[k]) ~= "table" then t[k] = {} end
    return t[k]
end
Profile.tableAt = tableAt

local DIFFICULTIES = { easy = true, medium = true, hard = true, ultraHard = true }

-- The Card Bank without anything that isn't a card id, or nil if no card is left.
local function readableBank(bank)
    if type(bank) ~= "table" then return nil end
    for id, v in pairs(bank) do
        if type(id) ~= "number" or v ~= true then bank[id] = nil end
    end
    return next(bank) and bank or nil
end

-- A saved deck slot as it is, or emptied if its cards can't be read.
local function readableDeck(deck)
    if type(deck) ~= "table" or type(deck.cardIds) ~= "table" then return { name = "", cardIds = {} } end
    if type(deck.name) ~= "string" then deck.name = "" end
    for _, id in pairs(deck.cardIds) do
        if type(id) ~= "number" then deck.cardIds = {} break end
    end
    return deck
end

-- Called once HoneycombDB has been loaded by WoW (ADDON_LOADED).
function Profile.load()
    if type(HoneycombDB) ~= "table" then HoneycombDB = {} end
    local db = HoneycombDB
    db.version = db.version or 1
    db.unlocked = readableBank(db.unlocked)
    if not db.unlocked then
        -- Starter cards: three 1-star and two 2-star cards.
        local ids = {}
        for _, c in ipairs(Cards.randomCards(1, 3)) do ids[#ids + 1] = c.id end
        for _, c in ipairs(Cards.randomCards(2, 2)) do ids[#ids + 1] = c.id end
        db.unlocked = {}
        for _, id in ipairs(ids) do db.unlocked[id] = true end
        -- 5 deck slots; the starters go in slot 1, "Default" (sorted, like the app).
        db.decks = emptyDecks()
        db.decks[1] = { name = "Default", cardIds = sortedCopy(ids) }
        db.activeDeck = 1
    end
    -- The card pool this data belongs to (card ids only mean something in that pool).
    db.cardPoolSeed = tonumber(db.cardPoolSeed) or ns.CARD_POOL_SEED
    if db.cardPoolSeed ~= ns.CARD_POOL_SEED then
        Profile.poolMismatch = true
        if DEFAULT_CHAT_FRAME then
            DEFAULT_CHAT_FRAME:AddMessage("|cffff4040Honeycomb: this saved data was made with a different card pool.|r")
        end
    end
    local decks = tableAt(db, "decks")
    for k = 1, Profile.DECK_SLOTS do decks[k] = readableDeck(decks[k]) end
    local active = db.activeDeck
    if not (type(active) == "number" and decks[active] and active >= 1 and active <= Profile.DECK_SLOTS) then
        db.activeDeck = 1
    end
    tableAt(db, "favorites")
    tableAt(db, "window")
    tableAt(db, "resume")   -- unfinished games by game key (Games.saveAll / Resume.lua)
    if type(db.firstPlayed) ~= "number" then db.firstPlayed = nil end   -- set again when you play
    -- Match options from the Rules screen (the app's HoneycombOptions).
    local o = tableAt(db, "options")
    if not DIFFICULTIES[o.difficulty] then o.difficulty = "medium" end
    o.forceNormalMode = o.forceNormalMode == true
    tableAt(o, "selectedRules")
    tableAt(o, "bannedRules")
    -- The Options screen (the app's SharedGameOptions), with the app's defaults.
    local st = tableAt(db, "settings")
    local defaults = { sound = true, noStressMode = false, honeyMode = true, manuallyDismissBanners = false,
                       hideHintButton = false, hideBee = false,
                       felt = "feltGreen",   -- the background (UI/Felt.lua); customFelt = {r, g, b}
                       feltVignette = true,   -- on by default, like the app (current players too)
                       cardBack = "rainbow",  -- Rainbow Bee first for everyone; SoliBee in Options
                       -- Feature 17 (Leah, 2026-11-27). Today's behaviour stays the default:
                       -- open on a flight, hide in combat; the new triggers start off.
                       cardFont = "friz",     -- UI/CardFont.lua: Friz Quadrata (Leah, 2026-11-27)
                       feltPicture = "talentWARRIOR",   -- Warrior: Arms over the colour (Leah, 2026-11-27)
                       autoOpen = true, autoOpenFlight = true, autoOpenCampfire = false,
                       autoOpenSleepingBag = false,
                       autoClose = true, autoCloseFlight = false, autoCloseCombat = true,
                       -- Feature 19 (Leah, 2026-11-28): both off by default.
                       autoOpenDead = false, autoCloseAlive = false,
                       minimapButton = true }  -- on by default (Leah, 2026-12-12; it was off)
    -- Card Font and Picture came out the same day their defaults changed (Leah, 2026-11-27);
    -- anyone who saved Options before that gets the new defaults once.
    if not st.lookDefaults2 then
        st.cardFont, st.feltPicture, st.lookDefaults2 = nil, nil, true
    end
    -- The minimap button went from off to on by default (Leah, 2026-12-12). "Off" was saved
    -- for everyone, so current players get it turned on once; hiding it after that sticks.
    if not st.minimapOnByDefault then
        st.minimapButton, st.minimapOnByDefault = nil, true
    end
    -- Transparent moved from the colour swatches to the Picture list (Leah, 2026-11-27).
    if st.felt == "transparent" then st.felt, st.feltPicture = "feltGreen", "transparent" end
    -- Leaving Campfire and Leaving Sleeping Bag were removed (Leah, 2026-11-28).
    st.autoCloseCampfire, st.autoCloseSleepingBag = nil, nil
    for k, v in pairs(defaults) do if type(st[k]) ~= type(v) then st[k] = v end end
    -- Custom Card Colors (feature 21): only the colours changed; UI/CardColors.lua checks each.
    if type(st.cardColors) ~= "table" then st.cardColors = {} end
end

function Profile.settings() return HoneycombDB.settings end

function Profile.options() return HoneycombDB.options end

---------------------------------------------------------------------------
-- Card Bank
---------------------------------------------------------------------------

-- Set of card ids the player owns.
function Profile.owned() return HoneycombDB.unlocked end
function Profile.owns(id) return HoneycombDB.unlocked[id] == true end
function Profile.unlock(id) HoneycombDB.unlocked[id] = true end

function Profile.ownedCount()
    local n = 0
    for _ in pairs(HoneycombDB.unlocked) do n = n + 1 end
    return n
end

function Profile.isBankFull() return Profile.ownedCount() >= Cards.count() end

-- The label over your hand, by cards collected (honeycombLocalizedPlayerRankName).
local RANKS = {
    { 500, "rankHiveMonarch" }, { 400, "rankSwarmLeader" }, { 300, "rankRoyalAttendant" },
    { 200, "rankCombArchitect" }, { 150, "rankWaggleDancer" }, { 100, "rankGuardBee" },
    { 50, "rankWorkerBee" }, { 20, "rankScoutBee" }, { 10, "rankNurseBee" },
}
function Profile.rankName()
    local n = Profile.ownedCount()
    if n >= Cards.count() then return ns.L.rankApiarist end
    for _, r in ipairs(RANKS) do
        if n >= r[1] then return ns.L[r[2]] end
    end
    return ns.L.playerLabel
end

function Profile.isFavorite(id) return HoneycombDB.favorites[id] == true end
function Profile.toggleFavorite(id)
    HoneycombDB.favorites[id] = (not HoneycombDB.favorites[id]) or nil
end

---------------------------------------------------------------------------
-- Decks
---------------------------------------------------------------------------
function Profile.deck(index) return HoneycombDB.decks[index] end
function Profile.activeIndex() return HoneycombDB.activeDeck end
function Profile.setActive(index)
    if HoneycombDB.decks[index] and #HoneycombDB.decks[index].cardIds == 5 then HoneycombDB.activeDeck = index end
end

function Profile.saveDeck(index, name, cardIds)
    if index < 1 or index > Profile.DECK_SLOTS then return end
    local ids = {}
    for k = 1, #cardIds do ids[k] = cardIds[k] end
    HoneycombDB.decks[index] = { name = name, cardIds = ids }
end

-- Letters in a name (UTF-8: accented letters are 2 bytes but 1 letter), as the Mac counts.
function Profile.nameLength(name)
    return select(2, (name or ""):gsub("[^\128-\191]", ""))
end

-- The deck builder's rules (validateDeck): returns the error text key, or nil if fine.
-- At most one 5-star; with a 5-star at most one 4-star; otherwise at most two 4-star.
function Profile.deckError(cardIds, name)
    local five, four = 0, 0
    for _, id in ipairs(cardIds) do
        local c = Cards.byId(id)
        if c and c.stars == 5 then five = five + 1 end
        if c and c.stars == 4 then four = four + 1 end
    end
    if five > 1 then return "errTooMany5star" end
    if five == 1 and four > 1 then return "err5star4starCombo" end
    if five == 0 and four > 2 then return "errTooMany4star" end
    if name and Profile.nameLength(name) > Profile.MAX_NAME then return "errNameTooLong" end
    return nil
end

-- Save Deck is allowed only with no error, exactly 5 cards and a name.
function Profile.canSaveDeck(cardIds, name)
    return Profile.deckError(cardIds, name) == nil and #cardIds == 5 and name ~= nil and name ~= ""
        and Profile.nameLength(name) <= Profile.MAX_NAME
end

-- The active deck's 5 cards, or 5 random 1-star cards if it isn't a valid deck (the
-- app's fallback for a corrupted saved deck).
function Profile.activeDeckCards()
    local deck = HoneycombDB.decks[HoneycombDB.activeDeck]
    local out = {}
    if deck and deck.cardIds and #deck.cardIds == 5 then
        for _, id in ipairs(deck.cardIds) do
            local c = Cards.byId(id)
            if c then out[#out + 1] = c end
        end
    end
    if #out ~= 5 then out = Cards.randomCards(1, 5) end
    return out
end

-- No Stress Mode's deck: one 5-star, one 4-star and three 3-star cards at random (the
-- strongest deck the rarity rules allow).
function Profile.noStressDeck()
    local deck = {}
    for _, part in ipairs({ { 5, 1 }, { 4, 1 }, { 3, 3 } }) do
        for _, c in ipairs(Cards.randomCards(part[1], part[2])) do deck[#deck + 1] = c end
    end
    return deck
end

-- Start Over (computeStartOverDecks / startOver): empties the decks and Card Bank,
-- clears favorites, and deals a new "Default" deck with the same star make-up as the
-- old first deck (or three 1-star and two 2-star). The card pool itself stays the same
-- on WoW (Leah's decision: one fixed pool).
function Profile.startOver()
    local db = HoneycombDB
    local stars = {}
    for _, id in ipairs(db.decks[1] and db.decks[1].cardIds or {}) do
        local c = Cards.byId(id)
        if c then stars[#stars + 1] = c.stars end
    end
    if #stars == 0 then stars = { 1, 1, 1, 2, 2 } end
    local drawn, ids = {}, {}
    for _, s in ipairs(stars) do
        local candidates = Cards.randomCards(s, 5)
        local pick
        for _, c in ipairs(candidates) do
            if not drawn[c.id] then pick = c break end
        end
        pick = pick or candidates[1]
        if pick then drawn[pick.id] = true; ids[#ids + 1] = pick.id end
    end
    db.decks = emptyDecks()
    db.decks[1] = { name = "Default", cardIds = ids }
    db.unlocked = {}
    for _, id in ipairs(ids) do db.unlocked[id] = true end
    db.favorites = {}
    db.activeDeck = 1
end
