-- Banners for Solitaire and Beecell (feature 12), like the app's GameViewModel and
-- BeecellViewModel. Each game has its own banner box and queue, looking like Honeycomb's
-- and following Manually Dismiss Banners (Leah, 2026-11-26). Four kinds, as on the Mac:
--   Loading     the first time the game is on screen this session (login or /reload)
--   Idle        a full minute on screen with no move (switching tabs or closing the
--               window restarts the minute; Leah, 2026-11-26)
--   Milestones  the exact win that reaches 10, 100 or 1,000 wins of that game
--   First game  the very first deal of that game ever
-- While a banner is up, clicking the board only dismisses it (the app's tap-catcher).
local _, ns = ...
local GB = {}
ns.GameBanners = GB

GB.IDLE_DELAY = 60
local MILESTONES = {
    [10] = "milestones_player_reaches_10_total_wins",
    [100] = "milestones_player_reaches_100_total_wins",
    [1000] = "milestones_player_reaches_1000_total_wins",
}

-- `panel`: the game's screen; the banner sits over `anchor`, `width` wide.
-- `idleAllowed()`: whether an idle nudge may show now (a game on, not won).
function GB.new(panel, anchor, width, idleAllowed)
    local Catalog = ns.BannerCatalog
    local gb = {}
    local banner = ns.Banner.new()
    banner.create(panel, anchor, width, ns.Celebrate.BANNER_LEVEL)   -- above the win / Game Over boxes, like the app
    gb.banner = banner
    local loadingShown = false
    local idleToken = 0

    local function cancelIdle() idleToken = idleToken + 1 end

    -- (Re)starts the idle minute; it only counts while the game is on screen.
    function gb.scheduleIdle()
        cancelIdle()
        if not panel:IsVisible() then return end
        local mine = idleToken
        C_Timer.After(GB.IDLE_DELAY, function()
            if idleToken == mine and panel:IsVisible() and idleAllowed() then
                banner.enqueue(Catalog.fire("idle_action_no_action_taken_for_one_minute"))
            end
        end)
    end

    -- The game's panel came on screen: its banner comes back, the loading banner the
    -- first time this session, and the idle minute starts again.
    function gb.shown()
        banner.resume()
        if not loadingShown then
            loadingShown = true
            banner.enqueue(Catalog.loadingBanner())
        end
        gb.scheduleIdle()
    end

    -- Off screen (another tab, the window closed, combat): the banner waits, the idle
    -- minute stops.
    function gb.hidden()
        banner.pause()
        cancelIdle()
    end

    -- A new deal: the very first one of this game ever gets its banner.
    function gb.dealt(game)
        if game and game.firstEver then
            game.firstEver = nil
            banner.enqueue(Catalog.fire("milestones_first_launch_ever"))
        end
    end

    -- A win: the 10th, 100th or 1,000th of this game.
    function gb.won(gamesWon)
        local id = MILESTONES[gamesWon]
        if id then banner.enqueue(Catalog.fire(id)) end
    end

    -- A click on the board while a banner is up only dismisses it. True if it did.
    function gb.clickDismiss()
        if banner.isShowing() then
            banner.dismiss()
            return true
        end
        return false
    end

    return gb
end
