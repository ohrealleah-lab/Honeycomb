-- Match rules: names, the roulette, and the Rules screen's Auto/Play/Ban logic.
-- Mirrors HoneycombRule (HoneycombBoard.swift), HoneycombRuleSelectionEngine.swift and
-- the roulette in HoneycombViewModel.swift (setupRules / rollRouletteOnce).
local _, ns = ...
local L = ns.L
local Rules = {}
ns.Rules = Rules

-- Every rule, in the app's order (HoneycombRule.allCases).
Rules.ALL = {
    "ascension", "descension", "same", "plus", "fallenAce", "reverse", "allOpen",
    "threeOpen", "swap", "order", "chaos", "bombShelter", "suddenDeath",
}

-- Roulette draw weights (FFXIV-like frequencies; Sudden Death high by product decision).
Rules.WEIGHT = {
    plus = 30, same = 30, suddenDeath = 30,
    swap = 15, chaos = 15, threeOpen = 15, bombShelter = 15,
    ascension = 8, allOpen = 8, fallenAce = 8,
    descension = 3, reverse = 3, order = 3,
}

Rules.MAX_PICKED = 4
Rules.NORMAL = "normal"   -- the "Normal Mode" row (force zero rules)

-- The rows of the Rules screen: Normal Mode first, then every rule.
Rules.ROWS = { Rules.NORMAL }
for _, r in ipairs(Rules.ALL) do Rules.ROWS[#Rules.ROWS + 1] = r end

Rules.random = function(n) return math.random(n) end
Rules.randomFloat = function() return math.random() end

function Rules.name(rule)
    if rule == Rules.NORMAL then return L.normalModeBanItem end
    return L.ruleNames[rule]
end

local function suitList(suits)
    local list = {}
    for s in pairs(suits or {}) do list[#list + 1] = s end
    table.sort(list)
    return list
end

-- English suit names, used where the app keeps English in every language (the
-- suit-specific Pollination/Smoked Out explanation and that banner's {AscensionSuit}).
Rules.ENGLISH_SUITS = { S = "Spades", H = "Hearts", D = "Diamonds", C = "Clubs" }

-- The rule's explanation; Pollination/Smoked Out name the suits once they're known.
function Rules.explanation(rule, suits)
    if rule == Rules.NORMAL then return L.normalModeBanListTooltip end
    if (rule == "ascension" or rule == "descension") and suits and next(suits) then
        local names = {}
        for _, s in ipairs(suitList(suits)) do names[#names + 1] = Rules.ENGLISH_SUITS[s] end
        return (rule == "ascension" and L.ruleExplanationAscensionFmt or L.ruleExplanationDescensionFmt)
            :format(table.concat(names, " and "))
    end
    return L.ruleExplanations[rule]
end

-- "Pollination Suit: Hearts" for the rules bar, or just the rule's name.
function Rules.line(rule, suits)
    if (rule == "ascension" or rule == "descension") and suits and next(suits) then
        local names = {}
        for _, s in ipairs(suitList(suits)) do names[#names + 1] = L.suitNames[s] end
        return L.ruleLineSuitFmt:format(Rules.name(rule), table.concat(names, ", "))
    end
    return Rules.name(rule)
end

-- Rules that can't be in the same match.
local function partnersOf(rule)
    if rule == "ascension" then return { "descension" } end
    if rule == "descension" then return { "ascension" } end
    if rule == "order" then return { "chaos" } end
    if rule == "chaos" then return { "order" } end
    -- Capped Brood's hidden card doesn't work when an Open rule shows every card anyway.
    if rule == "allOpen" then return { "threeOpen", "bombShelter" } end
    if rule == "threeOpen" then return { "allOpen", "bombShelter" } end
    if rule == "bombShelter" then return { "allOpen", "threeOpen" } end
    return {}
end
Rules.partnersOf = partnersOf

---------------------------------------------------------------------------
-- Rules screen: each row is "auto", "picked" or "banned".
-- opts = { forceNormalMode = bool, selectedRules = {rule=true}, bannedRules = {rule=true} }
---------------------------------------------------------------------------
local function count(set)
    local n = 0
    for _ in pairs(set) do n = n + 1 end
    return n
end
Rules.count = count

function Rules.state(id, opts)
    if opts.bannedRules[id] then return "banned" end
    if id == Rules.NORMAL then return opts.forceNormalMode and "picked" or "auto" end
    return opts.selectedRules[id] and "picked" or "auto"
end

-- Returns true if a ban was refused because it would ban every row ("silly bee").
function Rules.setState(newState, id, opts)
    if newState == "auto" then
        opts.bannedRules[id] = nil
        if id == Rules.NORMAL then opts.forceNormalMode = false else opts.selectedRules[id] = nil end
        return false
    elseif newState == "picked" then
        opts.bannedRules[id] = nil
        if id == Rules.NORMAL then
            opts.forceNormalMode = true
            opts.selectedRules = {}
        else
            local updated = {}
            for r in pairs(opts.selectedRules) do updated[r] = true end
            -- Picking a rule whose partner is picked swaps them, so do that before the cap.
            for _, p in ipairs(partnersOf(id)) do updated[p] = nil end
            if count(updated) < Rules.MAX_PICKED then
                updated[id] = true
                opts.selectedRules = updated
                opts.forceNormalMode = false
            end
        end
        return false
    elseif newState == "banned" then
        if count(opts.bannedRules) >= #Rules.ROWS - 1 and not opts.bannedRules[id] then
            return true
        end
        if id == Rules.NORMAL then opts.forceNormalMode = false else opts.selectedRules[id] = nil end
        opts.bannedRules[id] = true
        return false
    end
end

---------------------------------------------------------------------------
-- Roulette
---------------------------------------------------------------------------
local function weightedRandomRule(pool)
    local total = 0
    for _, r in ipairs(pool) do total = total + Rules.WEIGHT[r] end
    local v = Rules.random(total) - 1   -- 0 ..< total
    for _, r in ipairs(pool) do
        v = v - Rules.WEIGHT[r]
        if v < 0 then return r end
    end
    return pool[#pool]
end

local function removeFrom(pool, rule)
    for k = #pool, 1, -1 do
        if pool[k] == rule then table.remove(pool, k) end
    end
end

local function rollSuits(list)
    for _, r in ipairs(list) do
        if r == "ascension" or r == "descension" then
            local suits = { "S", "H", "D", "C" }
            return { [suits[Rules.random(4)]] = true }
        end
    end
    return {}
end

-- One roll: returns the rule list and the Pollination/Smoked Out suit set.
function Rules.rollOnce(opts, difficulty)
    local pool = {}
    for _, r in ipairs(Rules.ALL) do
        if not opts.bannedRules[r] then pool[#pool + 1] = r end
    end
    if difficulty == "easy" then
        removeFrom(pool, "ascension"); removeFrom(pool, "descension"); removeFrom(pool, "fallenAce")
    end
    local normalBanned = opts.bannedRules[Rules.NORMAL] and true or false

    local stopFirst = 1 / (#pool + 1)
    local stopSecond = (1 / 3) / (1 - stopFirst)

    local maxSlots, mustPickAll = 2, false
    if difficulty == "ultraHard" then
        local roll = Rules.randomFloat()
        if roll < 0.25 then maxSlots = 4
        elseif roll < 0.70 then maxSlots = 3
        elseif roll < 0.95 then maxSlots = 2
        elseif roll < 0.99 then maxSlots = 1
        else maxSlots = 0 end
        if maxSlots == 0 and normalBanned then maxSlots = 1 end
        mustPickAll = true
    elseif difficulty == "hard" then
        local roll = Rules.randomFloat()
        if roll < 0.01 then maxSlots, mustPickAll = 4, true
        elseif roll < 0.26 then maxSlots, mustPickAll = 3, true end
    end

    local list = {}
    for slot = 1, maxSlots do
        if #pool == 0 then break end
        local mustPick = (slot == 1 and normalBanned) or mustPickAll
        local stop = slot == 1 and stopFirst or stopSecond
        if not mustPick and Rules.randomFloat() < stop then break end
        local r = weightedRandomRule(pool)
        list[#list + 1] = r
        removeFrom(pool, r)
        for _, p in ipairs(partnersOf(r)) do removeFrom(pool, p) end
    end
    return list, rollSuits(list)
end

local function signature(list, suits)
    local names = {}
    for _, r in ipairs(list) do names[#names + 1] = r end
    table.sort(names)
    return table.concat(names, ",") .. "|" .. table.concat(suitList(suits), ",")
end

local lastSignature = nil

-- The rules for a new match: none (Normal Mode), the picked rules, or the roulette
-- (rerolled up to 5 times to avoid repeating the last match's exact roll).
function Rules.setup(opts, difficulty)
    if opts.forceNormalMode then return {}, {} end
    if next(opts.selectedRules) == nil then
        local list, suits
        for _ = 1, 5 do
            list, suits = Rules.rollOnce(opts, difficulty)
            if signature(list, suits) ~= lastSignature then break end
        end
        lastSignature = signature(list, suits)
        return list, suits
    end
    local list = {}
    for _, r in ipairs(Rules.ALL) do
        if opts.selectedRules[r] then list[#list + 1] = r end
    end
    return list, rollSuits(list)
end

-- A list of rules as a set.
function Rules.set(list)
    local set = {}
    for _, r in ipairs(list) do set[r] = true end
    return set
end
