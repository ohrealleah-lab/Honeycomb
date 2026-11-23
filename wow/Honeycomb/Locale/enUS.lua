-- English text. Wording matches the app's Strings.English.swift where the app has the
-- same text. Stage 7 generates this from tools/Honeycomb_Localization.xlsx (with Spanish).
local _, ns = ...
ns.L = {
    title = "Honeycomb",
    startMatch = "Start Match",
    newMatch = "New Match",
    youWin = "You Win!",
    youLose = "You Lose",
    tie = "Tie!",
    drawSuddenDeathFmt = "Draw - %s!",
    you = "You",
    firstMovePlayer = "First Move: Player!",
    firstMoveOpponentFmt = "First Move: %s!",
    yourTurn = "Your turn",
    opponentTurnFmt = "%s is thinking...",
    pressStart = "Press Start Match to play.",

    difficultyNames = {
        easy = "Baby Bee", medium = "Honey Bee", hard = "Queen Bee", ultraHard = "Killer Bee",
    },

    -- Rules
    toolbarRules = "Rules",
    rulesBannerTitle = "Rules:",
    ruleLineNormal = "Normal",
    ruleLineRoulette = "Roulette",
    ruleLineSuitFmt = "%s Suit: %s",
    rouletteColonPrefix = "Roulette: ",
    rulesRandomizedAtStart = "Rules are randomized at the start of the match.",
    ruleNameColonFmt = "%s: ",
    opponentPickerLabel = "Opponent",
    rulesColumnTitle = "Game Rules",
    rulesSelectedCountFmt = "%d of 4 selected",
    matchRulesHint = "Pick up to 4 rules to lock in, or leave empty to let roulette decide. Ban a rule to keep it out entirely. Hover over a rule to see its explanation.",
    sillyBeeWarning = "You cannot blacklist every game, silly bee.",
    toggleNormalModeMac = "Normal Mode (Force Zero Rules)",
    normalModeBanItem = "Normal Mode",
    normalModeBanListTooltip = "Forces a match with no active rules, skipping roulette.",
    ruleStateAuto = "Auto",
    ruleStatePick = "Play",
    ruleStateBan = "Ban",
    ok = "OK",
    cancel = "Cancel",
    rulesApplyNextMatch = "Changes apply from the next match.",

    ruleNames = {
        ascension = "Pollination", descension = "Smoked Out", same = "Symmetry", plus = "Math Bee",
        fallenAce = "Queen's Fall", reverse = "Inversion", allOpen = "Clear Skies",
        threeOpen = "Scouting Party", swap = "Nectar Exchange", order = "Hierarchy",
        chaos = "Frenzy", bombShelter = "Capped Brood", suddenDeath = "Swarm to the Death",
    },
    ruleExplanations = {
        same = "If 2+ touching neighbor stats match your card's facing stats, all matching neighbors are captured simultaneously.",
        plus = "If the sum of (your stat + neighbor's stat) equals the same total across 2+ neighbors, all involved cards are captured.",
        fallenAce = "A card with a stat of 1 attacking a 10 (\"A\") always captures it! If Inversion is also active, this flips: a 10 (\"A\") captures a 1 instead.",
        reverse = "Inverts all comparisons\226\128\148lower stats beat higher stats.",
        ascension = "Grants +1 to stats for all cards matching randomly selected suits as more of that suit enter the board.",
        descension = "Inflicts -1 to stats for all cards matching randomly selected suits as more of that suit enter the board.",
        order = "Forces you to play cards in exact deck sequence.",
        chaos = "Randomly mandates which card must be played each turn.",
        allOpen = "Both players' hands are completely visible.",
        threeOpen = "Three randomly selected cards from each player's hand are visible.",
        bombShelter = "Each player's first card played remains face-down for 3 turns before flipping automatically.",
        suddenDeath = "If the match ends in a draw, the cards currently owned by each player become their new hand and the match restarts immediately.",
        swap = "Before the match, one card from your hand is randomly swapped with one of the opponent's.",
    },
    -- The app's explanation once the suit is known (English in every language, as in the app).
    ruleExplanationAscensionFmt = "Grants +1 to stats for all %s cards as more of that suit enter the board.",
    ruleExplanationDescensionFmt = "Inflicts -1 to stats for all %s cards as more of that suit enter the board.",
    suitNames = { S = "Spades", H = "Hearts", D = "Diamonds", C = "Clubs" },

    -- Capped Brood reveals (one picked at random, never the same twice in a row).
    swarmRevealPlayer = {
        "Your Hive Swarms!", "Your Swarm is Unleashed!", "Your Swarm Awakens!", "Your Hive is Buzzing into Action!",
    },
    swarmRevealOpponentFmt = {
        "%s's Hive Swarms!", "%s's Swarm is Unleashed!", "%s's Swarm Awakens!", "%s's Hive is Buzzing into Action!",
    },
}
