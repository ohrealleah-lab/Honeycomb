-- WoW's built-in fonts don't have the ★ and ♥ symbols the app's text uses, so they're
-- swapped for small inline pictures (WoW's |T...|t text codes) in every line of text,
-- English or Spanish. The app's long minus sign (in the Help guides) becomes a plain
-- hyphen, in case the font lacks it too. Runs after the locale files.
local _, ns = ...
local MEDIA = "Interface\\AddOns\\Honeycomb\\Media\\"
local STAR = "|T" .. MEDIA .. "star.tga:0|t"
-- The heart suit shape, tinted red (size 0 = the text's height).
local HEART = "|T" .. MEDIA .. "icon_heart.tga:0:0:0:0:128:128:0:128:0:128:230:26:38|t"
ns.GLYPH = { star = STAR, heart = HEART }

local function fix(s)
    return (s:gsub("\226\152\133", STAR):gsub("\226\153\165", HEART):gsub("\226\136\146", "-"))
end

local function walk(t)
    for k, v in pairs(t) do
        if type(v) == "string" then t[k] = fix(v)
        elseif type(v) == "table" then walk(v) end
    end
end
walk(ns.L)
