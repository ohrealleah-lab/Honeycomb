-- Banner texts for match events, mirroring HoneycombViewModel.swift (startBanner lines,
-- bannerText, comboBannerText, the Capped Brood reveal lines, the win/loss flavor text).
-- Returns plain strings; the UI decides when to show them.
local _, ns = ...
local L, Board, Rules, Catalog = ns.L, ns.Board, ns.Rules, ns.BannerCatalog
local PLAYER, OPPONENT = Board.PLAYER, Board.OPPONENT
local MB = {}
ns.MatchBanners = MB

local function opponentName(m) return L.difficultyNames[m.difficulty] end

-- The roulette's flavor line for each rule (rouletteBannerID).
local ROULETTE_ID = {
    ascension = "rule_specific_roulette_rolls_pollination",
    descension = "rule_specific_roulette_rolls_smoked_out",
    plus = "rule_specific_roulette_rolls_math_bee",
    reverse = "rule_specific_roulette_rolls_inversion",
    allOpen = "rule_specific_roulette_rolls_clear_skies",
    threeOpen = "rule_specific_roulette_rolls_scouting_party",
    chaos = "rule_specific_roulette_rolls_frenzy",
    same = "rule_specific_roulette_rolls_symmetry",
    swap = "rule_specific_roulette_rolls_nectar_exchange",
    order = "rule_specific_roulette_rolls_hierarchy",
}

-- formatRuleForBanner: the rule's name (with its suit), or now and then a flavor line.
function MB.ruleLine(m, rule)
    local default = Rules.name(rule)
    if (rule == "ascension" or rule == "descension") and next(m.adSuits) then
        local names = {}
        for s in pairs(m.adSuits) do names[#names + 1] = L.suitNames[s] end
        table.sort(names)
        default = default .. ": " .. table.concat(names, ", ")
    end
    if rule == "swap" and m.pendingSwap then
        local s = m.pendingSwap
        local tokens = { OpponentName = opponentName(m) }
        if s.playerCard.data.stars == 5 then
            return Catalog.text("rule_specific_nectar_exchange_swaps_away_the_players_5_star_card", Rules.name("swap"), tokens)
        end
        if s.opponentCard.data.stars > s.playerCard.data.stars then
            return Catalog.text("rule_specific_nectar_exchange_trades_the_players_worst_card_for_the", Rules.name("swap"), tokens)
        end
        return Catalog.text("rule_specific_roulette_rolls_nectar_exchange", Rules.name("swap"), tokens)
    end
    local id = ROULETTE_ID[rule]
    if not id then return default end
    return Catalog.text(id, default)
end

-- The opening banner: who moves first, then a line per rule (or a no-rules line).
function MB.startBanner(m)
    local lines = { m.playerStarted and L.firstMovePlayer or L.firstMoveOpponentFmt:format(opponentName(m)) }
    for _, r in ipairs(m.ruleList) do lines[#lines + 1] = MB.ruleLine(m, r) end
    if #m.ruleList == 0 then
        local zero = Catalog.fire("rule_specific_roulette_rolls_zero_extra_rules")
        if zero then lines[#lines + 1] = zero end
    end
    return table.concat(lines, "\n")
end

-- "Symmetry!", "Math Bee!", "Queen's Fall!", "HIVE MIND x3!" for what the last
-- placement or reveal triggered (comboBannerText).
function MB.comboText(board)
    local f = Board.flags(board)
    local parts = {}
    if f.lastSame then parts[#parts + 1] = Rules.name("same") .. "!" end
    if f.lastPlus then
        parts[#parts + 1] = Catalog.text("rule_specific_a_player_triggers_a_plus_combo_the_math_matches_perfectly",
            Rules.name("plus") .. "!")
    end
    if f.lastAce then
        parts[#parts + 1] = Catalog.text("rule_specific_fallen_ace_triggers_a_1_captures_a_10", Rules.name("fallenAce") .. "!")
    end
    if f.lastCombo >= 4 then
        parts[#parts + 1] = Catalog.text("gameplay_combo_x4_or_higher", L.bannerHiveMindFmt:format(f.lastCombo),
            { ComboCount = tostring(f.lastCombo) })
    elseif f.lastCombo > 0 then
        parts[#parts + 1] = L.bannerHiveMindFmt:format(f.lastCombo)
    end
    if #parts == 0 then return nil end
    return table.concat(parts, " ")
end

local function hasModifierAtLeast(board, suit, threshold)
    for cell = 1, 9 do
        local d, _, _, mod, fd = Board.cell(board, cell)
        if d and not fd and d.suit == suit and mod >= threshold then return true end
    end
    return false
end

local function hasStatClampedToOne(board, suit)
    for cell = 1, 9 do
        local d, _, _, mod, fd = Board.cell(board, cell)
        if d and not fd and d.suit == suit and mod < 0 then
            for dir = 1, 4 do if d.stats[dir] + mod <= 1 then return true end end
        end
    end
    return false
end

-- The banner after a card lands (bannerText): the suit rule, combos, big captures, and
-- a few special moments. directCount = how many sides captured directly.
function MB.placementBanner(m, data, owner, flips, directCount)
    local board = m.board
    local parts = {}
    if not Board.isFull(board) and m.adSuits[data.suit] then
        if m.rules.ascension then
            local default = Rules.name("ascension") .. "!"
            if hasModifierAtLeast(board, data.suit, 3) then
                parts[#parts + 1] = Catalog.text("rule_specific_pollination_pushes_a_cards_modifier_to_3_or_higher",
                    default, { AscensionSuit = Rules.ENGLISH_SUITS[data.suit] })
            else
                parts[#parts + 1] = default
            end
        elseif m.rules.descension then
            local default = Rules.name("descension") .. "!"
            if hasStatClampedToOne(board, data.suit) then
                parts[#parts + 1] = Catalog.text("rule_specific_smoked_out_drops_a_cards_effective_stat_to_1", default)
            else
                parts[#parts + 1] = default
            end
        end
    end
    local combo = MB.comboText(board)
    if combo then
        parts[#parts + 1] = combo
    elseif #flips >= 3 then
        local id = owner == PLAYER and "gameplay_player_flips_3_cards_in_a_single_turn"
            or "gameplay_opponent_flips_3_of_the_players_cards_in_a_single_turn_not_a"
        local t = Catalog.fire(id)
        if t then parts[#parts + 1] = t end
    end
    if directCount == 4 then
        local t = Catalog.fire("gameplay_a_placed_card_captures_on_all_4_sides_at_once")
        if t then parts[#parts + 1] = t end
    end
    if data.stars == 1 and #flips > 0 then
        if #flips >= 3 then
            local t = Catalog.fire("gameplay_a_1_star_card_captures_3_cards_in_one_move")
            if t then parts[#parts + 1] = t end
        end
        local capturedFive = false
        for _, cell in ipairs(flips) do
            local d = Board.cell(board, cell)
            if d and d.stars == 5 then capturedFive = true end
        end
        if capturedFive then
            local t = Catalog.fire("gameplay_a_1_star_card_captures_a_5_star_card_rarity_mismatch")
            if t then parts[#parts + 1] = t end
        end
    end
    if Board.score(board, PLAYER) == 2 and Board.score(board, OPPONENT) == 6 then
        local t = Catalog.fire("gameplay_player_has_only_2_cards_on_the_board_vs_opponents_6_few")
        if t then parts[#parts + 1] = t end
    end
    if #parts == 0 then return nil end
    return table.concat(parts, " ")
end

-- Capped Brood reveal lines (one of four, never the same twice in a row).
local lastSwarm = nil
function MB.swarmLine(m, owner)
    local n = #L.swarmRevealPlayer
    local choices = {}
    for k = 1, n do if k ~= lastSwarm or n == 1 then choices[#choices + 1] = k end end
    local k = choices[Rules.random(#choices)]
    lastSwarm = k
    if owner == PLAYER then return L.swarmRevealPlayer[k] end
    return L.swarmRevealOpponentFmt[k]:format(opponentName(m))
end

-- Text under "You Win!" / "You Lose" (matchResultFlavorText).
function MB.resultFlavor(m, p, o)
    local tokens = { OpponentName = opponentName(m) }
    if m.outcome == "win" then
        local parts = {}
        if o == 0 then
            local t = Catalog.fire("rule_specific_player_wins_flawless_opponent_score_0")
            if t then parts[#parts + 1] = t end
            t = Catalog.fire("gameplay_player_wins_by_the_maximum_possible_margin")
            if t then parts[#parts + 1] = t end
        end
        if #m.ruleList >= 4 then
            local t = Catalog.fire("gameplay_player_wins_a_match_with_4_rules_active_at_once")
            if t then parts[#parts + 1] = t end
        end
        if #parts > 0 then return table.concat(parts, " ") end
    elseif m.outcome == "loss" and p == 0 then
        return Catalog.fire("rule_specific_player_loses_flawless_0_captures", tokens)
    end
    return nil
end
