-- Stage 7 tests: hiding and pausing in combat, opening after combat, and popping up on
-- flights. Run from wow/:  luajit tests/smoke_wowlife.lua
package.path = "tests/?.lua;" .. package.path
local W = require("fakewow")
W.install()
math.randomseed(3)
local taxi = false
UnitOnTaxi = function() return taxi end

local ns = W.loadAddon()
W.fire("ADDON_LOADED", "Honeycomb")
local Board = ns.Board
local checks = 0
local function check(cond, msg)
    checks = checks + 1
    if not cond then error(msg, 2) end
end
local function isOpen() return HoneycombFrame and HoneycombFrame:IsShown() end

HoneycombDB.options.forceNormalMode = true
SlashCmdList.HONEYCOMB("")
check(isOpen(), "opens")

-- Combat hides the window and pauses the opponent; it comes back afterwards.
local m
for _ = 1, 20 do
    ns.UI.newMatch()
    m = ns.UI.match
    if not m.playerStarted then break end
end
check(not m.playerStarted, "need a match where the opponent starts")
W.fire("PLAYER_REGEN_DISABLED")
check(not isOpen(), "combat hides the window")
check(ns.AIRunner.paused, "combat pauses the computer")
W.advance(10)
check(#m.opponentHand == 5, "the opponent doesn't move during combat")
W.fire("PLAYER_REGEN_ENABLED")
check(isOpen(), "the window comes back after combat")
check(not ns.AIRunner.paused, "unpaused")
W.advance(5)
check(#m.opponentHand == 4, "the opponent moves after combat")

-- Opening during combat waits until combat ends; Manage Decks hides too.
SlashCmdList.HONEYCOMB("")
check(not isOpen(), "closed")
ns.DecksWindow.open()
W.fire("PLAYER_REGEN_DISABLED")
check(not HoneycombDecksFrame:IsShown(), "Manage Decks hides in combat")
SlashCmdList.HONEYCOMB("")
check(not isOpen(), "can't open in combat")
W.fire("PLAYER_REGEN_ENABLED")
check(isOpen(), "opens once combat ends")

-- A flight pops the window up.
SlashCmdList.HONEYCOMB("")
check(not isOpen(), "closed before the flight")
taxi = true
W.fire("UNIT_FLAGS", "player")
check(isOpen(), "a flight opens the window")
-- Landing and taking off again: opens again (if closed).
SlashCmdList.HONEYCOMB("")
taxi = false
W.fire("PLAYER_CONTROL_GAINED")
W.fire("UNIT_FLAGS", "player")
taxi = true
W.fire("UNIT_FLAGS", "player")
check(isOpen(), "the next flight opens it again")
-- Another UNIT_FLAGS mid-flight doesn't toggle it.
W.fire("UNIT_FLAGS", "player")
check(isOpen(), "stays open during the flight")
-- A flight that starts in combat opens after combat.
SlashCmdList.HONEYCOMB("")
taxi = false
W.fire("UNIT_FLAGS", "player")
W.fire("PLAYER_REGEN_DISABLED")
taxi = true
W.fire("UNIT_FLAGS", "player")
check(not isOpen(), "not during combat")
W.fire("PLAYER_REGEN_ENABLED")
check(isOpen(), "after combat")

print(("WoW-life tests passed (%d checks)"):format(checks))
W.checkCalls()   -- no new unmodelled WoW calls (review 2, #9)
print("WOW LIFE SMOKE TEST PASSED")
