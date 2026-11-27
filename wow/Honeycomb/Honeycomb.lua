-- Start-up: load saved data; the ways to open the window (/honeycomb or /hcb, WoW's addon
-- menu, and the optional minimap button); and the WoW-life rules (Leah's decisions), which
-- are choices in Options > Settings since feature 17 (2026-11-27):
--   Auto-Open:  when a flight starts (on by default), at a campfire, in a sleeping bag.
--   Auto-Close: when a flight ends, on leaving the campfire or the sleeping bag, and when
--               combat starts (on by default: the game hides and pauses, and comes back
--               when combat ends). Each group has a main switch.
-- Unfinished games are saved on logout or /reload and come back next time.
local addonName, ns = ...
local L = ns.L

local inCombat = false        -- in combat now
local reopenAfterCombat = false
local reopenWindows = {}      -- Manage Decks / Stats windows hidden by combat
local onTaxi = false
local atCampfire = false      -- the campfire's Cozy Fire warmth is on
local inSleepingBag = false   -- unrolled a sleeping bag and haven't moved since
local COZY_FIRE = { 7353, 7358 }   -- the Cozy Fire warmth (Wowhead Classic)
local UNROLL_BAG = 429961          -- Cozy Sleeping Bag's "Unroll Bag" (Wowhead Classic)

-- A setting from Options > Settings: an Auto-Open or Auto-Close choice counts only while
-- its group's main switch is on.
local function autoOpen(key)
    local s = ns.Profile.settings()
    return s and s.autoOpen and s[key]
end
local function autoClose(key)
    local s = ns.Profile.settings()
    return s and s.autoClose and s[key]
end

local function say(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cffffcc00" .. L.title .. ":|r " .. msg)
end

local function isOpen()
    local f = _G.HoneycombFrame
    return f and f:IsShown()
end

-- Opens the window, or (in combat) remembers to open it when combat ends.
local function open()
    if isOpen() then return end
    if inCombat then
        if not reopenAfterCombat then say(L.opensAfterCombat) end
        reopenAfterCombat = true
        return
    end
    ns.UI.toggle()
end

local function close()
    if isOpen() then ns.UI.toggle() end
end

local function toggle()
    if isOpen() then
        ns.UI.toggle()
    elseif inCombat then
        reopenAfterCombat = not reopenAfterCombat
        if reopenAfterCombat then say(L.opensAfterCombat) end
    else
        ns.UI.toggle()
    end
end
ns.toggle = toggle

-- Combat starts: hide every Honeycomb window and pause the computer's thinking (unless
-- Auto-Close > Entering Combat is off: then the game stays open).
local function combatStarted()
    if not autoClose("autoCloseCombat") then return end
    inCombat = true
    ns.AIRunner.paused = true
    if ns.UI.onCombat then ns.UI.onCombat(true) end
    if isOpen() then
        reopenAfterCombat = true
        _G.HoneycombFrame:Hide()
    end
    for _, name in ipairs({ "HoneycombDecksFrame", "HoneycombStatsFrame" }) do
        if _G[name] and _G[name]:IsShown() then
            reopenWindows[name] = true
            _G[name]:Hide()
        end
    end
end

-- Combat ends: unpause, and bring the game back if it was open (or asked for).
local function combatEnded()
    if not inCombat then return end   -- it didn't hide for this fight
    inCombat = false
    ns.AIRunner.paused = false
    if ns.UI.onCombat then ns.UI.onCombat(false) end
    if reopenAfterCombat then
        reopenAfterCombat = false
        open()
    end
    for name in pairs(reopenWindows) do
        if _G[name] then _G[name]:Show() end
    end
    reopenWindows = {}
end

-- UnitOnTaxi, or nil if WoW won't say (e.g. a restricted "secret" value).
local function readTaxi()
    local ok, v = pcall(UnitOnTaxi, "player")
    if not ok then return nil end
    if issecretvalue and issecretvalue(v) then return nil end
    return v and true or false
end

-- Whether the campfire's Cozy Fire warmth is on the player.
local function hasCozyFire()
    for _, id in ipairs(COZY_FIRE) do
        if C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID then
            local ok, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, id)
            if ok and aura then return true end
        elseif UnitBuff then
            for i = 1, 40 do
                local name, _, _, _, _, _, _, _, _, spellId = UnitBuff("player", i)
                if not name then break end
                if spellId == id then return true end
            end
        end
    end
    return false
end

local function campfireChanged()
    local now = hasCozyFire()
    if now == atCampfire then return end
    atCampfire = now
    if now then
        if autoOpen("autoOpenCampfire") then open() end
    elseif autoClose("autoCloseCampfire") then
        close()
    end
end

local function flightEnded()
    onTaxi = false
    if autoClose("autoCloseFlight") then close() end
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("PLAYER_CONTROL_GAINED")
events:RegisterEvent("PLAYER_LOGOUT")   -- also fires on /reload, just before saving
if events.RegisterUnitEvent then
    events:RegisterUnitEvent("UNIT_FLAGS", "player")
    events:RegisterUnitEvent("UNIT_AURA", "player")
    events:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
else
    events:RegisterEvent("UNIT_FLAGS")
    events:RegisterEvent("UNIT_AURA")
    events:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
end
pcall(events.RegisterEvent, events, "PLAYER_STARTED_MOVING")   -- leaving the sleeping bag

events:SetScript("OnEvent", function(self, event, arg1, arg2, arg3)
    if event == "ADDON_LOADED" then
        if arg1 == addonName then
            ns.Profile.load()
            ns.Stats.load()
            ns.MinimapButton.apply()   -- shown from login if Show Minimap Button is on
        end
    elseif event == "PLAYER_REGEN_DISABLED" then
        combatStarted()
    elseif event == "PLAYER_REGEN_ENABLED" then
        combatEnded()
    elseif event == "UNIT_FLAGS" and (arg1 == "player" or arg1 == nil) then
        local taxi = readTaxi()
        if taxi and not onTaxi then
            onTaxi = true
            if autoOpen("autoOpenFlight") then open() end   -- a flight just started
        elseif taxi == false and onTaxi then
            flightEnded()
        end
    elseif event == "PLAYER_CONTROL_GAINED" then
        if onTaxi and readTaxi() == false then flightEnded() end
    elseif event == "UNIT_AURA" and (arg1 == "player" or arg1 == nil) then
        campfireChanged()
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" and arg1 == "player" and arg3 == UNROLL_BAG then
        inSleepingBag = true
        if autoOpen("autoOpenSleepingBag") then open() end
    elseif event == "PLAYER_STARTED_MOVING" then
        if inSleepingBag then
            inSleepingBag = false
            if autoClose("autoCloseSleepingBag") then close() end
        end
    elseif event == "PLAYER_LOGOUT" then
        -- Unfinished games come back next time (Leah, 2026-11-25).
        ns.Games.saveAll()
    end
end)

SLASH_HONEYCOMB1 = "/honeycomb"
SLASH_HONEYCOMB2 = "/hcb"
SlashCmdList.HONEYCOMB = function() toggle() end

-- Named in the TOC's AddonCompartmentFunc: WoW's addon menu button calls it.
function Honeycomb_OnAddonCompartmentClick()
    toggle()
end
