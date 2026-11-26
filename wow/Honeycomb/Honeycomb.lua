-- Start-up: load saved data; the ways to open the window (/honeycomb or /hcb, and WoW's addon
-- menu); and the WoW-life rules (Leah's decisions): the game hides and pauses when combat
-- starts and comes back when it ends, and it pops up when a flight starts. Unfinished games
-- are saved on logout or /reload and come back next time.
local addonName, ns = ...
local L = ns.L

local inCombat = false        -- in combat now
local reopenAfterCombat = false
local reopenWindows = {}      -- Manage Decks / Stats windows hidden by combat
local onTaxi = false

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

-- Combat starts: hide every Honeycomb window and pause the computer's thinking.
local function combatStarted()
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

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("PLAYER_CONTROL_GAINED")
events:RegisterEvent("PLAYER_LOGOUT")   -- also fires on /reload, just before saving
if events.RegisterUnitEvent then
    events:RegisterUnitEvent("UNIT_FLAGS", "player")
else
    events:RegisterEvent("UNIT_FLAGS")
end

events:SetScript("OnEvent", function(self, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 == addonName then
            ns.Profile.load()
            ns.Stats.load()
        end
    elseif event == "PLAYER_REGEN_DISABLED" then
        combatStarted()
    elseif event == "PLAYER_REGEN_ENABLED" then
        combatEnded()
    elseif event == "UNIT_FLAGS" and (arg1 == "player" or arg1 == nil) then
        local taxi = readTaxi()
        if taxi and not onTaxi then
            onTaxi = true
            open()   -- a flight just started
        elseif taxi == false then
            onTaxi = false
        end
    elseif event == "PLAYER_CONTROL_GAINED" then
        if onTaxi and readTaxi() == false then onTaxi = false end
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
