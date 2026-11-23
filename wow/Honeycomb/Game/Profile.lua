-- Saved player data (HoneycombDB, per account), mirroring HoneycombProfileManager in
-- HoneycombDeck.swift. Stage 2 only needs the starter cards and deck; the Card Bank,
-- deck builder and favorites arrive in stage 5.
local _, ns = ...
local Cards = ns.Cards
local Profile = {}
ns.Profile = Profile

local function sortedCopy(list)
    local copy = {}
    for k = 1, #list do copy[k] = list[k] end
    table.sort(copy)
    return copy
end

-- Called once HoneycombDB has been loaded by WoW (ADDON_LOADED).
function Profile.load()
    HoneycombDB = HoneycombDB or {}
    local db = HoneycombDB
    db.version = db.version or 1
    if not db.unlocked then
        -- Starter cards: three 1-star and two 2-star cards.
        local ids = {}
        for _, c in ipairs(Cards.randomCards(1, 3)) do ids[#ids + 1] = c.id end
        for _, c in ipairs(Cards.randomCards(2, 2)) do ids[#ids + 1] = c.id end
        db.unlocked = {}
        for _, id in ipairs(ids) do db.unlocked[id] = true end
        -- 5 deck slots; the starters go in slot 1, "Default" (sorted, like the app).
        db.decks = {}
        for k = 1, 5 do db.decks[k] = { name = "", cardIds = {} } end
        db.decks[1] = { name = "Default", cardIds = sortedCopy(ids) }
        db.activeDeck = 1
    end
    db.decks = db.decks or {}
    db.activeDeck = db.activeDeck or 1
    db.window = db.window or {}
    -- Match options from the Rules screen (the app's HoneycombOptions).
    db.options = db.options or {}
    local o = db.options
    o.difficulty = o.difficulty or "medium"
    o.forceNormalMode = o.forceNormalMode or false
    o.selectedRules = o.selectedRules or {}
    o.bannedRules = o.bannedRules or {}
end

function Profile.options() return HoneycombDB.options end

-- Set of card ids the player owns.
function Profile.owned() return HoneycombDB.unlocked end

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
