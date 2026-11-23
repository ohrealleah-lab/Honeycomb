-- Offline smoke test of Spike.lua with a fake WoW API: runs the slash commands and
-- drives the frame-split timing loop, so wiring bugs show up before an in-game test.
-- Run from the wow/ folder:  luajit tests/smoke_spike.lua
local clock = 0
local frames = {}
local chat = {}

DEFAULT_CHAT_FRAME = { AddMessage = function(_, msg) chat[#chat + 1] = msg; print("  chat> " .. msg) end }
GetTimePreciseSec = function() return os.clock() end
GetBuildInfo = function() return "12.1.5", "70450", "Nov 1 2026", 16001 end
GetFramerate = function() return 60 end
WOW_PROJECT_ID = 1
UnitOnTaxi = function() return false end
SlashCmdList = {}
date = os.date
CreateFrame = function()
    local f = { scripts = {}, shown = true, events = {} }
    function f:Hide() self.shown = false end
    function f:Show() self.shown = true end
    function f:SetScript(name, fn) self.scripts[name] = fn end
    function f:RegisterEvent(e) self.events[e] = true end
    function f:RegisterUnitEvent(e) self.events[e] = true end
    frames[#frames + 1] = f
    return f
end

local ns = {}
for _, path in ipairs({ "Honeycomb/Core/Board.lua", "Honeycomb/Core/AI.lua",
                        "Honeycomb/Spike/Positions.lua", "Honeycomb/Spike/Spike.lua" }) do
    assert(loadfile(path))("Honeycomb", ns)
end

local function fire(event, ...)
    for _, f in ipairs(frames) do
        if f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end
    end
end

local function runFrames(max)
    for _ = 1, max do
        local any = false
        for _, f in ipairs(frames) do
            if f.shown and f.scripts.OnUpdate then any = true; f.scripts.OnUpdate(f, 0.016) end
        end
        if not any then return end
    end
end

fire("ADDON_LOADED", "Honeycomb")
local slash = SlashCmdList.HONEYCOMBSPIKE
slash("")
slash("aitest opening 4")
runFrames(100000)
slash("aitest second 3 hint nosplit")
fire("PLAYER_REGEN_DISABLED")
slash("aitest second 4")
runFrames(5)           -- paused for combat: no progress
fire("PLAYER_REGEN_ENABLED")
runFrames(100000)
UnitOnTaxi = function() return true end
fire("UNIT_FLAGS", "player")
UnitOnTaxi = function() return false end
fire("PLAYER_CONTROL_GAINED")
slash("aitest")          -- the standard plan, with its per-test frame budgets
runFrames(1000000)
slash("results")

local text = table.concat(chat, "\n")
assert(text:find("score matches offline"), "expected a matching score")
assert(not text:find("MISMATCH"), "score mismatch")
assert(text:find("paused 5 frames for combat"), "combat pause not counted")
assert(text:find("flight started"), "flight start not logged")
assert(text:find("flight ended"), "flight end not logged")
assert(text:find("5 moves ahead, 25 ms/frame"), "standard plan budgets not applied")
assert(#HoneycombSpikeDB.aitest == 9, "expected 9 saved results")
print("SMOKE TEST PASSED")
