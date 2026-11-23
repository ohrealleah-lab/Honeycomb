-- SPIKE ONLY: in-game timing of the Honeycomb AI, plus a combat/flight event logger.
-- Throwaway code to answer two questions before the real addon is built:
--   1. How deep can Ultra Hard (and the hint) search on WoW without freezing the game?
--   2. Do combat start/end and flight start/end reach the addon on Forever and Retail?
--
-- Commands (also /honeycomb):
--   /hc aitest                     run the standard timing plan (split across frames)
--   /hc aitest <position> <plies> [hint] [nosplit]
--                                  one search; position = opening | second
--   /hc budget <ms>                thinking time allowed per frame (default 16)
--   /hc stop                       cancel the running test
--   /hc results                    reprint saved results
--   /hc clear                      forget saved results
--   /hc events on|off              print combat/flight events in chat (default on)
-- Results are also saved in WTF/.../SavedVariables/Honeycomb.lua after /reload or logout.

local addonName, ns = ...
local AI, P = ns.AI, ns.Positions

local budgetMs = AI.FRAME_BUDGET_MS
local printEvents = true
local inCombat = false
local onTaxi = false

local function now()
    if GetTimePreciseSec then return GetTimePreciseSec() * 1000 end
    return debugprofilestop()
end

local function say(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cffffcc00Honeycomb spike:|r " .. msg)
end

local function clientInfo()
    local version, build, date, interface = GetBuildInfo()
    return {
        version = version, build = build, date = date, interface = interface,
        project = WOW_PROJECT_ID,
    }
end

local function record(kind, data)
    HoneycombSpikeDB = HoneycombSpikeDB or {}
    HoneycombSpikeDB[kind] = HoneycombSpikeDB[kind] or {}
    data.client = clientInfo()
    data.time = date("%Y-%m-%d %H:%M:%S")
    local list = HoneycombSpikeDB[kind]
    list[#list + 1] = data
end

---------------------------------------------------------------------------
-- AI timing
---------------------------------------------------------------------------

-- WoW's depths (decided 2026-11-23): Hard 4, Ultra Hard 5, hint 5. Each search runs
-- with a different amount of thinking per frame (ms): more per frame = shorter wait
-- but a lower frame rate while the computer thinks. 4 moves ahead stands in for Hard.
local STANDARD_PLAN = {
    { "opening", "ultra", 4, 16 },
    { "opening", "ultra", 5, 8 },
    { "opening", "ultra", 5, 16 },
    { "opening", "ultra", 5, 25 },
    { "second", "ultra", 5, 16 },
    { "opening", "hint", 5, 16 },
}

local queue = {}
local job = nil
local runner = CreateFrame("Frame")
runner:Hide()

local function describe(j)
    local s = ("%s %s, %d moves ahead"):format(j.name, j.kind == "hint" and "hint" or "Ultra Hard", j.plies)
    if j.budget then s = s .. (", %d ms/frame"):format(j.budget) end
    return s
end

local function checkScore(j)
    local expected = P.expected and P.expected[j.name .. "/" .. j.kind .. "/" .. j.plies]
    if expected == nil then return "" end
    if expected == j.score then return " (score matches offline)" end
    return (" |cffff4444SCORE MISMATCH: expected %s|r"):format(tostring(expected))
end

local function finish(j, err)
    local wall = now() - j.start
    local line
    if err then
        line = ("%s: |cffff4444stopped with an error after %.1f s:|r %s"):format(describe(j), wall / 1000, tostring(err))
    else
        line = ("%s: %.1f s wait (%.1f s thinking) over %d frames, slowest frame %.1f ms, lowest %.0f fps, %d positions, score %s%s")
            :format(describe(j), wall / 1000, j.cpu / 1000, j.frames, j.worst, j.minFps, AI.nodes,
                tostring(j.score), checkScore(j))
        if j.pausedFrames > 0 then
            line = line .. (" [paused %d frames for combat]"):format(j.pausedFrames)
        end
    end
    say(line)
    record("aitest", {
        name = j.name, kind = j.kind, plies = j.plies, split = true, budgetMs = j.budget,
        waitMs = wall, thinkMs = j.cpu, frames = j.frames, worstFrameMs = j.worst,
        minFps = j.minFps, nodes = AI.nodes, score = j.score, error = err and tostring(err) or nil,
        pausedFrames = j.pausedFrames,
    })
end

local function startNext()
    job = table.remove(queue, 1)
    if not job then
        AI.slice = nil
        runner:Hide()
        say("timing finished. Type /hc results to see them again.")
        return
    end
    job.budget = job.budget or budgetMs
    AI.slice = { budgetMs = job.budget, clock = now }
    AI.nodes = 0
    job.start, job.cpu, job.frames, job.worst, job.minFps, job.pausedFrames = now(), 0, 0, 0, 999, 0
    local j = job
    j.co = coroutine.create(function() j.score = P.search(j.name, j.kind, j.plies) end)
    say("thinking: " .. describe(j) .. " ...")
    runner:Show()
end

runner:SetScript("OnUpdate", function()
    local j = job
    if not j then runner:Hide() return end
    -- Product decision: the game pauses in combat. The search simply waits.
    if inCombat then j.pausedFrames = j.pausedFrames + 1 return end
    local t0 = now()
    AI.beginSlice()
    local ok, err = coroutine.resume(j.co)
    local dt = now() - t0
    j.cpu = j.cpu + dt
    j.frames = j.frames + 1
    if dt > j.worst then j.worst = dt end
    local fps = GetFramerate()
    if fps < j.minFps then j.minFps = fps end
    if not ok then
        finish(j, err)
        startNext()
    elseif coroutine.status(j.co) == "dead" then
        finish(j)
        startNext()
    end
end)

-- Runs one search in a single go, the way the Swift app does. May freeze the game.
local function runNoSplit(name, kind, plies)
    AI.slice = nil
    AI.nodes = 0
    say(("thinking WITHOUT splitting: %s %s, %d moves ahead. The game may freeze until it's done."):format(
        name, kind == "hint" and "hint" or "Ultra Hard", plies))
    local t0 = now()
    local ok, result = pcall(P.search, name, kind, plies)
    local ms = now() - t0
    local j = { name = name, kind = kind, plies = plies, score = ok and result or nil }
    if ok then
        say(("%s (no split): froze the game for %.1f s, %d positions, score %s%s"):format(
            describe(j), ms / 1000, AI.nodes, tostring(result), checkScore(j)))
    else
        say(("%s (no split): |cffff4444stopped after %.1f s:|r %s"):format(describe(j), ms / 1000, tostring(result)))
    end
    record("aitest", {
        name = name, kind = kind, plies = plies, split = false, waitMs = ms, thinkMs = ms,
        nodes = AI.nodes, score = ok and result or nil, error = (not ok) and tostring(result) or nil,
    })
end

---------------------------------------------------------------------------
-- Combat and flight events
---------------------------------------------------------------------------
local function logEvent(what, extra)
    if printEvents then say(what) end
    record("events", { what = what, extra = extra })
end

local function readTaxi()
    local ok, v = pcall(UnitOnTaxi, "player")
    if not ok then return nil, "UnitOnTaxi error: " .. tostring(v) end
    if issecretvalue and issecretvalue(v) then return nil, "UnitOnTaxi returned a secret value" end
    return v and true or false
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("PLAYER_CONTROL_GAINED")
if events.RegisterUnitEvent then
    events:RegisterUnitEvent("UNIT_FLAGS", "player")
else
    events:RegisterEvent("UNIT_FLAGS")
end

events:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" and arg1 == addonName then
        HoneycombSpikeDB = HoneycombSpikeDB or {}
        local c = clientInfo()
        say(("loaded on %s build %s, interface %s, project %s. Type /hc for commands.")
            :format(tostring(c.version), tostring(c.build), tostring(c.interface), tostring(c.project)))
    elseif event == "PLAYER_REGEN_DISABLED" then
        inCombat = true
        logEvent("combat started" .. (job and " - AI test paused" or "") .. " (Honeycomb would hide and pause here)")
    elseif event == "PLAYER_REGEN_ENABLED" then
        inCombat = false
        logEvent("combat ended" .. (job and " - AI test resumed" or ""))
    elseif event == "UNIT_FLAGS" and (arg1 == "player" or arg1 == nil) then
        local taxi, problem = readTaxi()
        if problem then
            logEvent("flight check problem: " .. problem)
        elseif taxi and not onTaxi then
            onTaxi = true
            logEvent("flight started (Honeycomb would pop up here)")
        end
    elseif event == "PLAYER_CONTROL_GAINED" then
        if onTaxi then
            local taxi = readTaxi()
            if not taxi then
                onTaxi = false
                logEvent("flight ended")
            end
        end
    end
end)

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------
local function printResults()
    local list = HoneycombSpikeDB and HoneycombSpikeDB.aitest
    if not list or #list == 0 then say("no saved results yet.") return end
    for _, r in ipairs(list) do
        say(("%s %s %s %d%s: %s%.1f s wait, %.1f s thinking, lowest %s fps, score %s%s"):format(
            r.client and r.client.interface or "?", r.name, r.kind, r.plies,
            r.budgetMs and (" @%dms"):format(r.budgetMs) or "",
            r.split and "" or "NO SPLIT ", (r.waitMs or 0) / 1000, (r.thinkMs or 0) / 1000,
            r.minFps and ("%.0f"):format(r.minFps) or "-",
            tostring(r.score), r.error and (" ERROR " .. r.error) or ""))
    end
end

local function help()
    say("/hc aitest - run the standard AI timing plan")
    say("/hc aitest <opening|second> <plies> [hint] [nosplit] - one search")
    say("/hc budget <ms> - thinking time per frame (now " .. budgetMs .. ")")
    say("/hc stop - cancel   /hc results - show saved results   /hc clear - forget them")
    say("/hc events on|off - print combat/flight events (now " .. (printEvents and "on" or "off") .. ")")
end

SLASH_HONEYCOMBSPIKE1 = "/hc"
SLASH_HONEYCOMBSPIKE2 = "/honeycomb"
SlashCmdList.HONEYCOMBSPIKE = function(msg)
    local args = {}
    for word in string.gmatch(string.lower(msg or ""), "%S+") do args[#args + 1] = word end
    local cmd = args[1]
    if cmd == "aitest" then
        if job then say("a test is already running. /hc stop cancels it.") return end
        if args[2] then
            local name, plies = args[2], tonumber(args[3])
            if (name ~= "opening" and name ~= "second") or not plies or plies < 1 or plies > 9 then
                say("usage: /hc aitest <opening|second> <plies 1-9> [hint] [nosplit]")
                return
            end
            local kind, split = "ultra", true
            for k = 4, #args do
                if args[k] == "hint" then kind = "hint" end
                if args[k] == "nosplit" then split = false end
            end
            if split then
                queue = { { name = name, kind = kind, plies = plies } }
                startNext()
            else
                runNoSplit(name, kind, plies)
            end
        else
            queue = {}
            for _, step in ipairs(STANDARD_PLAN) do
                queue[#queue + 1] = { name = step[1], kind = step[2], plies = step[3], budget = step[4] }
            end
            say(("running %d timing tests. Watch how smooth the game feels during each one; /hc stop cancels.")
                :format(#queue))
            startNext()
        end
    elseif cmd == "budget" then
        local ms = tonumber(args[2])
        if ms and ms >= 1 and ms <= 100 then
            budgetMs = ms
            say("thinking budget set to " .. ms .. " ms per frame.")
        else
            say("usage: /hc budget <1-100>")
        end
    elseif cmd == "stop" then
        queue, job = {}, nil
        AI.slice = nil
        runner:Hide()
        say("stopped.")
    elseif cmd == "results" then
        printResults()
    elseif cmd == "clear" then
        HoneycombSpikeDB = {}
        say("saved results cleared.")
    elseif cmd == "events" then
        printEvents = args[2] ~= "off"
        say("event printing " .. (printEvents and "on" or "off") .. ".")
    else
        help()
    end
end
