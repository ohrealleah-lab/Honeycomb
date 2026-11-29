-- The background (felt) choices, from the app's FeltColorTheme: five colours, Pink and Custom.
-- Transparent is in the Picture list since 2026-11-27 (Leah), not a colour swatch. Saved in HoneycombDB.settings.felt (a key below) and settings.customFelt
-- ({r, g, b}). WoW can't use the player's own picture as a background (addons can only
-- use pictures packed inside them), so there's no "add your own" choice.
local _, ns = ...
local Felt = {}
ns.Felt = Felt

-- In the app's menu order, plus WoW's own Pink (named Pride until 2026-11-27; its key stays
-- "pride" for saved settings). `label` is the L key (the same names as the app's, so the
-- Spanish comes from the app; Pink's is in Locale/esES_wow.lua).
Felt.LIST = {
    { key = "feltGreen", label = "feltGreen", color = { 0.0, 0.5, 0.0 } },
    { key = "crimson", label = "feltCrimson", color = { 0.55, 0.05, 0.15 } },
    { key = "royalBlue", label = "feltRoyalBlue", color = { 0.1, 0.2, 0.5 } },
    { key = "charcoal", label = "feltCharcoal", color = { 0.18, 0.18, 0.18 } },
    { key = "desert", label = "feltDesert", color = { 0.76, 0.59, 0.48 } },
    -- WoW-only: Leah's own pink, #FF5FE5 (from her Custom colour, 2026-11-26).
    { key = "pride", label = "feltPride", color = { 1.0, 95 / 255, 229 / 255 } },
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

-- The colour {r, g, b} for a felt key.
function Felt.color(key, custom)
    local f = Felt.get(key)
    if f.key == "custom" then return Felt.customColor(custom) end
    return f.color
end

---------------------------------------------------------------------------
-- Background pictures (roadmap feature 16, WoW-only; on Options > Look under the swatches,
-- Leah 2026-11-27): WoW's own pictures, only pointed at (nothing is copied). A picture covers
-- the colour; "none" goes back to it. Leah's picks: repeating tiles and class backdrops.
-- Names are WoW's own files (Forever's modern classic interface); Leah checks each with the
-- preview in Options.
---------------------------------------------------------------------------
local TALENT = "Interface\\TalentFrame\\"
Felt.PICTURES = {
    { key = "none", label = "pictureNone" },
    -- The app's Transparent: no felt and no dark window fill, so the game world shows behind
    -- the cards (moved here from the colour swatches, Leah 2026-11-27).
    { key = "transparent", label = "feltTransparent", clear = true },
    { key = "marble", label = "pictureMarble", tile = "Interface\\FrameGeneral\\UI-Background-Marble" },
    { key = "rock", label = "pictureRock", tile = "Interface\\FrameGeneral\\UI-Background-Rock" },
    -- The parchment fills only the top-left 300 x 336 of WoW's 512 x 512 file, so only that
    -- part is stretched over the window, torn edges kept (Leah, 2026-11-29).
    { key = "parchment", label = "pictureParchment", stretch = "Interface\\QuestFrame\\QuestBG",
      coords = { 0, 300 / 512, 0, 336 / 512 } },
}
-- A class's talent-tree backdrop: four pieces (256x256, 64x256, 256x128, 64x128) making one
-- 320 x 384 picture, as WoW's talent window draws it. One tree per class.
for _, t in ipairs({ { "WARRIOR", "WarriorArms" }, { "PALADIN", "PaladinHoly" },
                     { "HUNTER", "HunterBeastMastery" }, { "ROGUE", "RogueCombat" },
                     { "PRIEST", "PriestHoly" }, { "SHAMAN", "ShamanElementalCombat" },
                     { "MAGE", "MageFrost" }, { "WARLOCK", "WarlockDestruction" },
                     { "DRUID", "DruidBalance" } }) do
    Felt.PICTURES[#Felt.PICTURES + 1] = { key = "talent" .. t[1], label = "pictureTalent" .. t[1],
                                          talent = TALENT .. t[2] }
end
local pictureByKey = {}
for _, p in ipairs(Felt.PICTURES) do pictureByKey[p.key] = p end

function Felt.picture(key) return pictureByKey[key] or pictureByKey.none end

-- Whether picture `key` is Transparent (no felt at all).
function Felt.isClear(key) return Felt.picture(key).clear == true end

-- The talent backdrop's four pieces: file suffix and the part of the 320 x 384 picture each
-- covers (x0, y0, x1, y1).
local PIECES = {
    { "-TopLeft", 0, 0, 256, 256 }, { "-TopRight", 256, 0, 320, 256 },
    { "-BottomLeft", 0, 256, 256, 384 }, { "-BottomRight", 256, 256, 320, 384 },
}

-- Draws picture `key` on the textures in `set` (made by Felt.pictureTextures) to fill an
-- area w x h: a tile repeats, a stretched picture fills it, and a talent backdrop covers it
-- keeping its shape (cropped evenly, like a photo). Returns false for "none" and
-- "transparent" (all hidden).
function Felt.drawPicture(set, key, w, h)
    local p = Felt.picture(key)
    for _, t in ipairs(set) do t:Hide() end
    if p.tile then
        local t = set[1]
        t:ClearAllPoints()
        t:SetAllPoints()
        t:SetTexture(p.tile, "REPEAT", "REPEAT")
        t:SetTexCoord(0, 1, 0, 1)
        if t.SetHorizTile then t:SetHorizTile(true) end
        if t.SetVertTile then t:SetVertTile(true) end
        t:Show()
    elseif p.stretch then
        local t = set[1]
        t:ClearAllPoints()
        t:SetAllPoints()
        t:SetTexture(p.stretch)
        if t.SetHorizTile then t:SetHorizTile(false) end
        if t.SetVertTile then t:SetVertTile(false) end
        local c = p.coords or { 0, 1, 0, 1 }
        t:SetTexCoord(c[1], c[2], c[3], c[4])
        t:Show()
    elseif p.talent then
        local scale = math.max(w / 320, h / 384)
        local vx0, vy0 = (320 - w / scale) / 2, (384 - h / scale) / 2   -- visible part's top-left
        local vx1, vy1 = vx0 + w / scale, vy0 + h / scale
        for k, piece in ipairs(PIECES) do
            local px0, py0, px1, py1 = piece[2], piece[3], piece[4], piece[5]
            local ix0, iy0 = math.max(px0, vx0), math.max(py0, vy0)
            local ix1, iy1 = math.min(px1, vx1), math.min(py1, vy1)
            if ix1 > ix0 and iy1 > iy0 then
                local t = set[k]
                if t.SetHorizTile then t:SetHorizTile(false) end
                if t.SetVertTile then t:SetVertTile(false) end
                t:SetTexture(p.talent .. piece[1])
                t:SetTexCoord((ix0 - px0) / (px1 - px0), (ix1 - px0) / (px1 - px0),
                              (iy0 - py0) / (py1 - py0), (iy1 - py0) / (py1 - py0))
                t:ClearAllPoints()
                t:SetPoint("TOPLEFT", (ix0 - vx0) * scale, -(iy0 - vy0) * scale)
                t:SetSize((ix1 - ix0) * scale, (iy1 - iy0) * scale)
                t:Show()
            end
        end
    else
        return false
    end
    return true
end

-- Four textures on `frame` for Felt.drawPicture, at the felt's layer.
function Felt.pictureTextures(frame, layer, sublevel)
    local set = {}
    for k = 1, 4 do
        set[k] = frame:CreateTexture(nil, layer or "BACKGROUND", nil, sublevel or -1)
        set[k]:Hide()
    end
    return set
end
