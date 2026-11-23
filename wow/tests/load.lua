-- Loads the addon's Lua files outside WoW, the same way WoW does: each file receives
-- (addonName, namespaceTable) as its `...`. Run from the wow/ folder.
local ns = {}
local files = {
    "Honeycomb/Core/Board.lua",
    "Honeycomb/Core/AI.lua",
    "Honeycomb/Spike/Positions.lua",
}
for _, path in ipairs(files) do
    local chunk = assert(loadfile(path))
    chunk("Honeycomb", ns)
end
return ns
