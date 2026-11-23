-- Runs the computer's search spread over frames, so WoW never freezes: at most
-- AI.FRAME_BUDGET_MS of thinking per frame (Leah's decision: 16 ms).
--
-- AIRunner.start(request, minDelaySeconds, onDone) starts thinking at once and calls
-- onDone(handIndex, cell) when both the search has finished AND minDelaySeconds have
-- passed (the app's 2.5 s pause before the opponent's move; thinking during the pause
-- instead of after it makes the wait shorter without changing the move).
local _, ns = ...
local AI, Match = ns.AI, ns.Match
local AIRunner = {}
ns.AIRunner = AIRunner

local function now()
    if GetTimePreciseSec then return GetTimePreciseSec() * 1000 end
    return debugprofilestop()
end

local frame = CreateFrame("Frame")
frame:Hide()
local job = nil
AIRunner.paused = false   -- set while the game is paused (e.g. in combat, stage 7)

function AIRunner.isRunning() return job ~= nil end

function AIRunner.cancel()
    job = nil
    AI.slice = nil
    frame:Hide()
end

function AIRunner.start(request, minDelaySeconds, onDone)
    AIRunner.cancel()
    local j = { readyAt = GetTime() + (minDelaySeconds or 0), onDone = onDone }
    j.co = coroutine.create(function()
        j.h, j.cell = Match.computeAIMove(request)
        j.done = true
    end)
    job = j
    frame:Show()
end

frame:SetScript("OnUpdate", function()
    local j = job
    if not j then frame:Hide() return end
    if AIRunner.paused then return end
    if not j.done then
        AI.slice = { budgetMs = AI.FRAME_BUDGET_MS, clock = now }
        AI.beginSlice()
        local ok, err = coroutine.resume(j.co)
        AI.slice = nil
        if not ok then
            AIRunner.cancel()
            error("Honeycomb AI error: " .. tostring(err))
        end
    end
    if j.done and GetTime() >= j.readyAt and job == j then
        AIRunner.cancel()
        j.onDone(j.h, j.cell)
    end
end)
