-- The app's three sounds (converted to .mp3 by wow/tools/convert_sounds.sh): "shuffle"
-- when a match is dealt, "snap" when a card lands, "victory" when you win. Played on
-- WoW's Sound Effects channel, so the game's own volume settings apply.
local _, ns = ...
local Sound = {}
ns.Sound = Sound

local PATH = "Interface\\AddOns\\Honeycomb\\Media\\Sounds\\"
Sound.enabled = true   -- the Sound Effects option arrives in stage 6
Sound.played = {}      -- recent sound names, for the offline tests

function Sound.play(name)
    if not Sound.enabled then return end
    Sound.played[#Sound.played + 1] = name
    if PlaySoundFile then PlaySoundFile(PATH .. name .. ".mp3", "SFX") end
end
