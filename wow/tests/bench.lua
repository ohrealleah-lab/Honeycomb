-- Offline AI timing on the spike positions. A rough guide only: LuaJIT is faster than
-- WoW's Lua even with its compiler off (-joff), so real numbers come from /hc aitest.
-- Run from the wow/ folder:  luajit -joff tests/bench.lua [maxPlies]
local ns = dofile("tests/load.lua")
local P, AI = ns.Positions, ns.AI
local maxPlies = tonumber(arg and arg[1]) or 6

print(("%-8s %-6s %5s %10s %10s %8s"):format("position", "search", "plies", "seconds", "nodes", "score"))
for _, name in ipairs(P.names) do
    for _, kind in ipairs({ "ultra", "hint" }) do
        for plies = 2, maxPlies do
            AI.nodes = 0
            local t0 = os.clock()
            local score = P.search(name, kind, plies)
            local secs = os.clock() - t0
            print(("%-8s %-6s %5d %10.2f %10d %8s"):format(name, kind, plies, secs, AI.nodes, tostring(score)))
            io.stdout:flush()
        end
    end
end
