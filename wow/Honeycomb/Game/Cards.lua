-- The fixed card pool (Data/Cards.lua) plus lookups, mirroring HoneycombDatabase.swift.
local _, ns = ...
local Cards = {}
ns.Cards = Cards

local byId, byStars = {}, {}
for _, c in ipairs(ns.CARDS) do
    byId[c.id] = c
    byStars[c.stars] = byStars[c.stars] or {}
    table.insert(byStars[c.stars], c)
end

function Cards.byId(id) return byId[id] end

Cards.random = function(n) return math.random(n) end

-- A random shuffle of a copy of `list` (Fisher-Yates).
function Cards.shuffled(list)
    local copy = {}
    for k = 1, #list do copy[k] = list[k] end
    for k = #copy, 2, -1 do
        local j = Cards.random(k)
        copy[k], copy[j] = copy[j], copy[k]
    end
    return copy
end

-- `count` different random cards with `stars` stars (HoneycombDatabase.randomCards).
function Cards.randomCards(stars, count)
    local pool = Cards.shuffled(byStars[stars] or {})
    local out = {}
    for k = 1, math.min(count, #pool) do out[k] = pool[k] end
    return out
end

function Cards.count() return #ns.CARDS end
