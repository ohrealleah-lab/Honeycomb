-- Card Font (roadmap feature 17, Options > Look): the font for the card numbers, in all three
-- games (Leah, 2026-11-27). The default is WoW's Friz Quadrata (Leah, 2026-11-27); the bold
-- Nunito from feature 10 ("Honeycomb Bold") and other WoW fonts are the other choices.
-- Honeycomb's numbers are text, so they just change font. Solitaire and Beecell corners are
-- pictures drawn in the bold font, used with Honeycomb Bold; with any other font they're
-- text in that font (PlayingCard.lua). WoW can't turn text round, so then the bottom-right
-- corner is upright too. Skurri was tried and removed (Leah, 2026-11-27).
local _, ns = ...

local CardFont = {}
ns.CardFont = CardFont

CardFont.DEFAULT = "friz"
CardFont.BOLD = "default"   -- Honeycomb Bold: the font the corner pictures are drawn in
CardFont.LIST = {
    { key = "default", label = "cardFontDefault", file = "Interface\\AddOns\\Honeycomb\\Media\\Fonts\\Nunito-ExtraBold.ttf" },
    { key = "friz", label = "cardFontFriz", file = "Fonts\\FRIZQT__.TTF" },
    { key = "morpheus", label = "cardFontMorpheus", file = "Fonts\\MORPHEUS.TTF" },
    -- Arial Narrow keeps the script J/Q/K pictures (Leah, 2026-11-27).
    { key = "arialn", label = "cardFontArialNarrow", file = "Fonts\\ARIALN.TTF", scriptLetters = true },
}
local byKey = {}
for _, f in ipairs(CardFont.LIST) do byKey[f.key] = f end

local current = CardFont.DEFAULT
local strings = setmetatable({}, { __mode = "k" })   -- font string -> { size, flags }

function CardFont.valid(key) return byKey[key] and key or CardFont.DEFAULT end
function CardFont.file(key) return byKey[CardFont.valid(key or current)].file end
-- Whether playing cards use their corner pictures (only with Honeycomb Bold).
function CardFont.usesPictures() return current == CardFont.BOLD end
-- Whether J/Q/K show the script letter pictures (Honeycomb Bold and Arial Narrow) rather
-- than the font's own capital letter.
function CardFont.usesScriptLetters()
    return current == CardFont.BOLD or byKey[current].scriptLetters == true
end
function CardFont.current() return current end

-- Font string fs uses the card font at `size` from now on, and follows later changes.
function CardFont.register(fs, size, flags)
    strings[fs] = { size, flags or "" }
    fs:SetFont(CardFont.file(), size, flags or "")
end

-- Switches every registered font string to font `key`. Playing cards pick it up when their
-- game redraws (each game's applySettings).
function CardFont.set(key)
    current = CardFont.valid(key)
    for fs, f in pairs(strings) do fs:SetFont(CardFont.file(), f[1], f[2]) end
end
