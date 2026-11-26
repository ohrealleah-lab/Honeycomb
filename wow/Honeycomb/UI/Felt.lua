-- The background (felt) choices, from the app's FeltColorTheme: five colours, Transparent
-- and Custom. Saved in HoneycombDB.settings.felt (a key below) and settings.customFelt
-- ({r, g, b}). WoW can't use the player's own picture as a background (addons can only
-- use pictures packed inside them), so there's no "add your own" choice.
local _, ns = ...
local Felt = {}
ns.Felt = Felt

-- In the app's menu order, plus WoW's own Pride. `label` is the L key (the same names as the
-- app's, so the Spanish comes from the app; Pride's is in Locale/esES_wow.lua).
Felt.LIST = {
    { key = "feltGreen", label = "feltGreen", color = { 0.0, 0.5, 0.0 } },
    { key = "crimson", label = "feltCrimson", color = { 0.55, 0.05, 0.15 } },
    { key = "royalBlue", label = "feltRoyalBlue", color = { 0.1, 0.2, 0.5 } },
    { key = "charcoal", label = "feltCharcoal", color = { 0.18, 0.18, 0.18 } },
    { key = "desert", label = "feltDesert", color = { 0.76, 0.59, 0.48 } },
    -- WoW-only: Leah's own pink, #FF5FE5 (from her Custom colour, 2026-11-26).
    { key = "pride", label = "feltPride", color = { 1.0, 95 / 255, 229 / 255 } },
    { key = "transparent", label = "feltTransparent" },
    { key = "custom", label = "feltCustomColor" },
}
Felt.DEFAULT = "feltGreen"
-- The app's Custom colour before one is picked.
Felt.DEFAULT_CUSTOM = { 0.35, 0.15, 0.45 }

local byKey = {}
for _, f in ipairs(Felt.LIST) do byKey[f.key] = f end

function Felt.get(key) return byKey[key] or byKey[Felt.DEFAULT] end

-- A saved custom colour, kept to three numbers from 0 to 1 (the app's purple if missing).
function Felt.customColor(c)
    if type(c) ~= "table" then return Felt.DEFAULT_CUSTOM end
    local out = {}
    for k = 1, 3 do
        local v = tonumber(c[k])
        if not v then return Felt.DEFAULT_CUSTOM end
        out[k] = math.max(0, math.min(1, v))
    end
    return out
end

-- The colour {r, g, b} for a felt key, or nil for Transparent.
function Felt.color(key, custom)
    local f = Felt.get(key)
    if f.key == "transparent" then return nil end
    if f.key == "custom" then return Felt.customColor(custom) end
    return f.color
end
