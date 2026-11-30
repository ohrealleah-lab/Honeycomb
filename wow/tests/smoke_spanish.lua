-- Spanish: used when WoW is set to Spanish (esES/esMX), English otherwise. Every line
-- has a translation, format codes match, banners use the catalog's Spanish, and a match
-- plays in Spanish. Run from wow/:  luajit tests/smoke_spanish.lua
package.path = "tests/?.lua;" .. package.path
local W = require("fakewow")
W.install()
math.randomseed(9)
local checks = 0
local function check(cond, msg)
    checks = checks + 1
    if not cond then error(msg, 2) end
end

-- The English table on its own, to compare against.
local en = {}
assert(loadfile("Honeycomb/Locale/enUS.lua"))("Honeycomb", en)
en = en.L

-- English client: English text, English banners.
GetLocale = function() return "enUS" end
local nsEn = W.loadAddon()
check(not nsEn.SPANISH and nsEn.L.youWin == "You Win!", "English client stays English")
check(not nsEn.BannerCatalog.spanish, "English banners")

for _, locale in ipairs({ "esES", "esMX" }) do
    GetLocale = function() return locale end
    local ns = W.loadAddon()
    W.fire("ADDON_LOADED", "Honeycomb")
    local L = ns.L
    check(ns.SPANISH, locale .. " uses Spanish")
    check(ns.BannerCatalog.spanish, locale .. " banners use Spanish")

    -- Every line is translated (a few stay English on purpose, as in the app).
    local englishOnPurpose = { title = true, ruleExplanationAscensionFmt = true, ruleExplanationDescensionFmt = true,
                               cardBackSoliBee = true,    -- a name: "SoliBee" in both
                               cardBackVulpera = true, cardBackMoogle = true,   -- the Mac's names, kept (Leah)
                               -- Creature names Spanish WoW spells the same (feature 14)
                               cardBackHogger = true, cardBackRaptor = true, cardBackKodo = true,
                               cardBackInfernal = true, cardBackOnyxia = true, cardBackRagnaros = true,
                               -- Font names (feature 17) and a talent tree spelled the same
                               cardFontFriz = true, cardFontMorpheus = true,
                               cardFontArialNarrow = true,
                               tabBlackjack = true }   -- the same word in Spanish
    -- Lines the app's Spanish spells the same as English ("Normal", "Auto", "%d★"...):
    -- fine as long as the generated file really sets them.
    local generated = io.open("Honeycomb/Locale/esES.lua"):read("*a")
    for _, k in ipairs({ "ruleLineNormal", "ruleStateAuto", "starCountFmt", "ruleNameColonFmt",
                         "statCardsUnlockedValueFmt", "gamemodeBeecellDisplay", "handFullHouse",
                         "helpBlackjackTitle", "vsDivider", "statBlackjacks" }) do
        check(generated:find("\nL%." .. k .. " = "), "Spanish file sets " .. k)
        englishOnPurpose[k] = true
    end
    local function formats(s)
        local out = {}
        for f in s:gmatch("%%[%-%d%.]*[sdf%%]") do out[#out + 1] = f end
        return table.concat(out, " ")
    end
    for k, v in pairs(en) do
        if type(v) == "table" then
            for sub, text in pairs(v) do
                check(L[k][sub] and L[k][sub] ~= text, "untranslated: " .. k .. "." .. tostring(sub))
                check(formats(L[k][sub]) == formats(text), "format codes differ: " .. k .. "." .. tostring(sub))
            end
        elseif not englishOnPurpose[k] then
            check(L[k] ~= v, "untranslated: " .. k)
            check(formats(L[k]) == formats(v), "format codes differ: " .. k)
        end
    end

    -- A banner comes from the catalog's Spanish list.
    local saveRand = ns.BannerCatalog.randomFloat
    ns.BannerCatalog.randomFloat = function() return 0 end
    local t = ns.BannerCatalog.fire("gameplay_combo_x4_or_higher", { ComboCount = "4" })
    local isSpanish = false
    for _, m in ipairs(ns.BANNERS.gameplay_combo_x4_or_higher.messagesEs) do
        if m:gsub("{ComboCount}", "4") == t then isSpanish = true end
    end
    check(isSpanish, "banner text is Spanish")
    ns.BannerCatalog.randomFloat = saveRand

    -- The window in Spanish.
    HoneycombDB.options.forceNormalMode = true
    SlashCmdList.HONEYCOMB("")
    local T = ns.UI._test
    check(T.getStatus() == L.pressStart and T.getButtonText() == L.startMatch, "start screen in Spanish")
    -- Buttons widen to fit their Spanish words, and each bottom row still fits the window.
    local function rowFits(what, row)
        local width, count = 0, 0
        for _, b in ipairs(row) do
            if b:IsShown() then
                width, count = width + b:GetWidth(), count + 1
                check(b:GetWidth() >= #b:GetText() * 7 + 20, what .. ": words fit in " .. b:GetText())
            end
        end
        check(width + 6 * (count - 1) <= 600, what .. " fits the window: " .. (width + 6 * (count - 1)))
    end
    rowFits("Honeycomb before a match", ns.UI.toolbar)
    ns.UI.newMatch()
    rowFits("Honeycomb in a match", ns.UI.toolbar)
    for _, key in ipairs({ "solitaire", "beecell" }) do
        ns.Games.select(key)
        local panel = key == "solitaire" and ns.SolitairePanel or ns.BeecellPanel
        rowFits(key, panel.toolbar)
    end
    ns.Games.select("honeycomb")
    W.advance(3)
    local s = T.getStatus()
    check(s == L.yourTurn or s == L.opponentTurnFmt:format(L.difficultyNames.medium), "status in Spanish: " .. tostring(s))
    ns.UI.quitMatch()
    SlashCmdList.HONEYCOMB("")
end

print(("Spanish tests passed (%d checks)"):format(checks))
W.checkCalls()   -- no new unmodelled WoW calls (review 2, #9)
print("SPANISH SMOKE TEST PASSED")
