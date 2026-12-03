-- Start-up: load saved data; the ways to open the window (/honeycomb or /hcb, WoW's addon
-- menu, and the optional minimap button); and the WoW-life rules (Leah's decisions), which
-- are choices in Options > Settings since feature 17 (2026-11-27):
--   Auto-Open:  when a flight starts (on by default), at a campfire, in a sleeping bag,
--               when you die (feature 19).
--   Auto-Close: when a flight ends, when you're alive again (feature 19), and when combat
--               starts (on by default: the game hides and pauses, and comes back when combat
--               ends). Each group has a main switch. (Leaving Campfire and Leaving Sleeping
--               Bag were removed, Leah 2026-11-28.)
-- Unfinished games are saved on logout or /reload and come back next time.
local addonName, ns = ...
local L = ns.L

local inCombat = false        -- in combat now
local reopenAfterCombat = false
local reopenWindows = {}      -- Manage Decks / Stats windows hidden by combat
local onTaxi = false
local atCampfire = false      -- a campfire buff is on (so it opens once per visit)
local dead = false            -- dead or a ghost (feature 19)
local lifeKnown = false       -- the first PLAYER_ENTERING_WORLD has set `dead`
-- Campfire buffs: the Cozy Fire warmth (Wowhead Classic), and the newer camp campfire's
-- Welcoming Campfire (1229739), read in game by Leah on Forever (2026-11-28; Wowhead doesn't
-- list it): on while you're by the fire, gone when you walk away. Left out on purpose:
-- Campfire Nearby (1283391) stays on far from the fire, and Camp Benefits (1229741) lasts
-- an hour after you leave; either would make "at the campfire" stick (Leah, 2026-11-28).
local COZY_FIRE = { 7353, 7358, 1229739 }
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

-- The campfire buff refreshes about once a minute and may vanish for an instant when it does.
-- Losing it only ends the visit if it stays gone for CAMPFIRE_GRACE seconds, so a refresh
-- doesn't reopen a window you closed (Leah, 2026-12-02).
local CAMPFIRE_GRACE = 10
local leavePending = false
local function campfireChanged()
    if hasCozyFire() then
        if atCampfire then return end   -- the same visit (a refresh, or the grace wait)
        atCampfire = true
        if autoOpen("autoOpenCampfire") then open() end
    elseif atCampfire and not leavePending then
        leavePending = true
        C_Timer.After(CAMPFIRE_GRACE, function()
            leavePending = false
            if not hasCozyFire() then atCampfire = false end   -- really gone
        end)
    end
end

-- Whether the player is dead or a ghost, or nil if WoW won't say (e.g. a "secret" value).
local function readDead()
    if not UnitIsDeadOrGhost then return nil end
    local ok, v = pcall(UnitIsDeadOrGhost, "player")
    if not ok then return nil end
    if issecretvalue and issecretvalue(v) then return nil end
    return v and true or false
end

-- Feature 19 (Leah, 2026-11-28): dying opens the game (Auto-Open > When Dead); being alive
-- again closes it (Auto-Close > When Alive Again): a resurrection, the spirit healer, or
-- getting back to your corpse. Running as a ghost counts as dead, so it stays open. Feign
-- Death isn't dying (WoW sends no PLAYER_DEAD). WoW's own death boxes (Release Spirit,
-- Accept, Resurrect) are on the DIALOG layer, above our HIGH window, so they stay clickable.
-- (The spirit healer's talk window and the Return to Graveyard button are on WoW's
-- default MEDIUM layer, below ours: TESTING.md F20 checks they aren't covered.)
local function lifeChanged(event)
    local now = readDead()
    if now == nil then   -- WoW won't say: go by the event itself
        if event == "PLAYER_DEAD" then now = true
        elseif event == "PLAYER_UNGHOST" then now = false
        else return end
    end
    if now == dead then return end
    dead = now
    if now then
        if autoOpen("autoOpenDead") then
            -- Dying ends combat: open as soon as it does, without the "after combat" line.
            -- Otherwise open a frame later: WoW's own PLAYER_DEAD handler hides every window
            -- in UISpecialFrames (ours too) with CloseAllWindows, and WoW doesn't promise
            -- whether it runs before or after us (code review, 2026-11-28).
            if inCombat then
                reopenAfterCombat = true
            else
                C_Timer.After(0, function() if dead then open() end end)
            end
        end
    elseif autoClose("autoCloseAlive") then
        reopenAfterCombat = false   -- brought back mid-fight (a battle res): stay closed after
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
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_DEAD")      -- died
events:RegisterEvent("PLAYER_ALIVE")     -- released to a ghost, or resurrected before releasing
events:RegisterEvent("PLAYER_UNGHOST")   -- a ghost back in its body (corpse or spirit healer)
-- The sleeping bag's spell is only watched on Forever: Retail has no sleeping bag (its choice
-- is hidden there), and Retail's spell numbers can be "secret" values that can't be compared
-- (code review 4, #4).
local watchSpells = not ns.CardView.RETAIL
if events.RegisterUnitEvent then
    events:RegisterUnitEvent("UNIT_FLAGS", "player")
    events:RegisterUnitEvent("UNIT_AURA", "player")
    if watchSpells then events:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player") end
else
    events:RegisterEvent("UNIT_FLAGS")
    events:RegisterEvent("UNIT_AURA")
    if watchSpells then events:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED") end
end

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
        if autoOpen("autoOpenSleepingBag") then open() end
    elseif event == "PLAYER_ENTERING_WORLD" then
        -- Login or /reload: just note whether we're dead (it opens only at the moment you
        -- die). Later loading screens are checked normally, in case you came back across one.
        if lifeKnown then
            lifeChanged(event)
        else
            lifeKnown = true
            dead = readDead() or false
        end
    elseif event == "PLAYER_DEAD" or event == "PLAYER_ALIVE" or event == "PLAYER_UNGHOST" then
        lifeChanged(event)
    elseif event == "PLAYER_LOGOUT" then
        -- Unfinished games come back next time (Leah, 2026-11-25).
        ns.Games.saveAll()
    end
end)

SLASH_HONEYCOMB1 = "/honeycomb"
SLASH_HONEYCOMB2 = "/hcb"
-- "/hcb party" (Leah, 2026-12-01; not in Help): opens the window and plays the Solitaire or
-- Beecell win show without a win (Beecell's if it's on screen, else Solitaire's).
local function party()
    if inCombat then open() return end   -- the window waits for combat to end; no show
    open()
    local G = ns.Games
    if G.currentKey() == "beecell" then
        ns.BeecellPanel.party()
    else
        G.select("solitaire")
        ns.SolitairePanel.party()
    end
end

SlashCmdList.HONEYCOMB = function(msg)
    msg = (msg or ""):lower():match("^%s*(.-)%s*$")
    if msg == "party" then party() else toggle() end
end

-- Named in the TOC's AddonCompartmentFunc: WoW's addon menu button calls it.
function Honeycomb_OnAddonCompartmentClick()
    toggle()
end
