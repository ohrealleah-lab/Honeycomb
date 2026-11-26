-- Picks banner messages from the app's catalog (Data/Banners.lua), mirroring
-- BannerCatalog.swift: a gated entry only fires some of the time; with Honey Mode off
-- only achievements fire; {Tokens} are filled in.
local _, ns = ...
local Catalog = {}
ns.BannerCatalog = Catalog

Catalog.honeyMode = true       -- the Honey Mode option
Catalog.spanish = ns.SPANISH or false   -- WoW set to Spanish: the catalog's Spanish lines
Catalog.random = function(n) return math.random(n) end
Catalog.randomFloat = function() return math.random() end

local function substitute(text, tokens)
    if not tokens then return text end
    return (text:gsub("{(%w+)}", function(key) return tokens[key] or ("{" .. key .. "}") end))
end

-- Returns a message for the banner `id`, or nil if it doesn't fire this time.
function Catalog.fire(id, tokens)
    local def = ns.BANNERS[id]
    if not def then return nil end
    if not Catalog.honeyMode and def.type ~= "achievement" then return nil end
    if def.gated and def.gateChance and Catalog.randomFloat() >= def.gateChance then return nil end
    local list = def.messages
    if Catalog.spanish then
        list = {}
        for _, m in ipairs(def.messagesEs) do if m ~= "" then list[#list + 1] = m end end
    end
    if #list == 0 then return nil end
    return substitute(list[Catalog.random(#list)], tokens)
end

-- The catalog's message if it fires, otherwise `default` (bannerCatalogText).
function Catalog.text(id, default, tokens)
    return Catalog.fire(id, tokens) or default
end

---------------------------------------------------------------------------
-- The loading banner (BannerCatalog.loadingBannerID): holidays, then time of day on
-- the first match after starting the game, otherwise the plain "on game load" one.
---------------------------------------------------------------------------
local FLOATING = {
    loading_game_loads_on_holi = { "2025-3-14", "2026-3-3", "2027-3-22", "2028-3-11", "2029-3-29", "2030-3-19",
        "2031-3-8", "2032-3-25", "2033-3-15", "2034-3-4", "2035-3-22", "2036-3-12", "2037-3-1", "2038-3-19",
        "2039-3-8", "2040-3-26", "2041-3-15", "2042-3-5", "2043-3-23", "2044-3-12", "2045-3-1" },
    loading_game_loads_on_rosh_hashanah = { "2025-9-23", "2026-9-12", "2027-10-2", "2028-9-21", "2029-9-10",
        "2030-9-28", "2031-9-18", "2032-9-6", "2033-9-24", "2034-9-14", "2035-10-4", "2036-9-22", "2037-9-10",
        "2038-9-30", "2039-9-19", "2040-9-8", "2041-9-26", "2042-9-15", "2043-10-5", "2044-9-22", "2045-9-12" },
    loading_game_loads_on_diwali = { "2025-10-20", "2026-11-8", "2027-10-29", "2028-10-17", "2029-11-5",
        "2030-10-26", "2031-11-14", "2032-11-2", "2033-10-22", "2034-11-10", "2035-10-30", "2036-10-19",
        "2037-11-7", "2038-10-28", "2039-11-15", "2040-11-4", "2041-10-24", "2042-11-12", "2043-10-31",
        "2044-10-20", "2045-11-9" },
    loading_game_loads_on_eid_al_fitr = { "2025-3-30", "2026-3-19", "2027-3-9", "2028-2-26", "2029-2-14",
        "2030-2-3", "2031-1-24", "2032-1-13", "2033-1-2", "2033-12-22", "2034-12-11", "2035-11-30",
        "2036-11-18", "2037-11-8", "2038-10-29", "2039-10-18", "2040-10-6", "2041-9-26", "2042-9-15",
        "2043-9-4", "2044-8-24", "2045-8-13" },
    loading_game_loads_on_hanukkah = { "2025-12-15", "2026-12-5", "2027-12-25", "2028-12-13", "2029-12-2",
        "2030-12-21", "2031-12-10", "2032-11-28", "2033-12-17", "2034-12-7", "2035-12-26", "2036-12-14",
        "2037-12-3", "2038-12-22", "2039-12-12", "2040-11-30", "2041-12-18", "2042-12-8", "2043-12-27",
        "2044-12-15", "2045-12-4" },
}
local floatingByDate = {}
for id, dates in pairs(FLOATING) do
    for _, d in ipairs(dates) do floatingByDate[d] = id end
end

local FIXED = {
    ["5-20"] = "loading_game_loads_on_may_20th_world_bee_day",
    ["1-1"] = "loading_game_loads_on_new_years_day_jan_1",
    ["10-31"] = "loading_game_loads_on_halloween_oct_31",
    ["2-14"] = "loading_game_loads_on_valentines_day_feb_14",
    ["4-1"] = "loading_playing_on_april_fools_day_apr_1",
    ["4-22"] = "loading_game_loads_on_earth_day_apr_22",
    ["8-15"] = "loading_game_loads_on_national_honey_day_aug_15",
    ["3-14"] = "loading_game_loads_on_pi_day_mar_14",
    ["12-31"] = "loading_game_loads_on_new_years_eve_dec_31",
    ["12-25"] = "loading_game_loads_on_christmas_dec_25",
}

-- `t` is a date table (os.date("*t") / date("*t")); firstToday = the first loading
-- banner since the game started; firstPlayed = when you first played (seconds, or nil).
function Catalog.loadingBannerId(t, firstToday, oneYear)
    if firstToday and oneYear then return "loading_first_launch_after_playing_for_one_year" end
    local md = t.month .. "-" .. t.day
    if FIXED[md] then return FIXED[md] end
    local floating = floatingByDate[t.year .. "-" .. md]
    if floating then return floating end
    if firstToday then
        local minutes = t.hour * 60 + t.min
        if math.abs(minutes - 720) <= 1 then return "loading_match_starts_within_a_minute_of_local_noon" end
        local h = t.hour
        if h < 5 then return "loading_match_starts_between_12_00_am_and_5_00_am_local_time" end
        if h < 8 then return "loading_match_starts_between_5_00_am_and_8_00_am_local_time" end
        if h < 12 then return "loading_match_starts_between_8_00_am_and_12_00_pm_local_time" end
        if h < 14 then return "loading_match_starts_between_12_00_pm_and_2_00_pm_local_time" end
        if h < 17 then return "loading_match_starts_between_2_00_pm_and_5_00_pm_local_time" end
        if h < 21 then return "loading_match_starts_between_5_00_pm_and_9_00_pm_local_time" end
        return "loading_match_starts_between_9_00_pm_and_midnight_local_time"
    end
    return "loading_on_game_load"
end

-- The loading banner for a game on screen for the first time this session (each game
-- asks once; a session is a login or /reload, Leah 2026-11-26). Like the app's
-- loadingBannerID(): the first one of the session also gets the time of day, the
-- one-year banner, and 3 seconds on screen (consumeAppLaunchLoadingFlag); a later
-- game's gets holidays or the plain one, for the usual time. Returns text, duration.
local launchDone = false
function Catalog.loadingBanner()
    local launch = not launchDone
    launchDone = true
    local db = HoneycombDB
    local now = time and time() or os.time()
    db.firstPlayed = db.firstPlayed or now
    local oneYear = false
    if launch and not db.oneYearBannerShown and now - db.firstPlayed >= 365 * 24 * 3600 then
        oneYear = true
        db.oneYearBannerShown = true
    end
    local t = (date or os.date)("*t")
    return Catalog.fire(Catalog.loadingBannerId(t, launch, oneYear)), launch and 3.0 or nil
end
