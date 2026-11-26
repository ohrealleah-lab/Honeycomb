-- Runs a search spread over frames, so WoW never freezes: at most AI.FRAME_BUDGET_MS of
-- thinking per frame (Leah's decision: 16 ms).
--
-- AIRunner.start(request, minDelaySeconds, onDone) runs the computer's move: it starts
-- thinking at once and calls onDone(handIndex, cell) when both the search has finished
-- AND minDelaySeconds have passed (the app's 2.5 s pause before the opponent's move;
-- thinking during the pause instead of after it makes the wait shorter without changing
-- the move). AIRunner.new() makes another runner (the hint search uses its own).
local _, ns = ...
local AI, Match = ns.AI, ns.Match
local AIRunner = {}
ns.AIRunner = AIRunner

local function now()
    if GetTimePreciseSec then return GetTimePreciseSec() * 1000 end
    return debugprofilestop()
end

AIRunner.paused = false   -- set while the game is paused (in combat, stage 7)
-- The window sets this to a function that says whether Honeycomb's panel is on screen.
-- The computer waits while it isn't (window closed, another game's tab). Asked each frame
-- rather than kept as a flag, so it's right even when the window first opens on another
-- game (review 3, #3).
AIRunner.onScreen = nil

function AIRunner.isHidden()
    return AIRunner.onScreen ~= nil and not AIRunner.onScreen()
end

-- A runner: run(fn, minDelay, onDone, fallback) runs fn() in slices and calls
-- onDone(fn's results). If fn ever errors, the error is reported (WoW's error handler)
-- and onDone gets fallback()'s results instead, so a match can never hang.
function AIRunner.new()
    local r = {}
    local frame = CreateFrame("Frame")
    frame:Hide()
    local job = nil

    function r.isRunning() return job ~= nil end

    function r.cancel()
        job = nil
        frame:Hide()
    end

    function r.run(fn, minDelaySeconds, onDone, fallback)
        r.cancel()
        local j = { readyAt = GetTime() + (minDelaySeconds or 0), onDone = onDone, fallback = fallback }
        j.co = coroutine.create(function()
            j.results = { fn() }
            j.done = true
        end)
        job = j
        frame:Show()
    end

    frame:SetScript("OnUpdate", function()
        local j = job
        if not j then frame:Hide() return end
        if AIRunner.paused or AIRunner.isHidden() then return end
        if not j.done then
            AI.slice = { budgetMs = AI.FRAME_BUDGET_MS, clock = now }
            AI.beginSlice()
            local ok, err = coroutine.resume(j.co)
            AI.slice = nil
            if not ok then
                local report = geterrorhandler and geterrorhandler() or print
                report("Honeycomb AI error: " .. tostring(err))
                j.results = j.fallback and { j.fallback() } or {}
                j.done = true
            end
        end
        if j.done and GetTime() >= j.readyAt and job == j then
            r.cancel()
            j.onDone(unpack(j.results))
        end
    end)
    return r
end

-- The opponent's runner.
local opponent = AIRunner.new()

function AIRunner.isRunning() return opponent.isRunning() end
function AIRunner.cancel() opponent.cancel() end

-- The simplest legal move: the first allowed card on the first empty cell.
local function firstLegalMove(request)
    return request.hands[1], request.empties[1]
end
AIRunner.firstLegalMove = firstLegalMove

function AIRunner.start(request, minDelaySeconds, onDone)
    opponent.run(function() return Match.computeAIMove(request) end, minDelaySeconds, onDone,
        function() return firstLegalMove(request) end)
end
