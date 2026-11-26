-- Toast banners over the board, shown one at a time from a queue for 2 seconds each
-- (the app's uniform toast time; the very first loading banner gets 3). Click one to
-- dismiss it early. With Manually Dismiss Banners on, a banner stays until clicked (or
-- until you click a card or the board). While the window is hidden the banner waits,
-- and the current one is shown again when the window comes back (the app's
-- replayCurrentBanner).
--
-- Each game has its own banner and queue, like the app's view models (Banner.new):
-- Honeycomb's is the module itself (Banner.enqueue and so on); Solitaire's and Beecell's
-- come from UI/GameBanners.lua.
local _, ns = ...
local Banner = {}
ns.Banner = Banner

Banner.DURATION = 2.0
Banner.manual = false     -- the Manually Dismiss Banners option (every game's banners)
Banner.onChange = nil     -- Honeycomb's: called whenever a banner appears or the last one goes away
Banner.shownTexts = {}    -- every banner shown, for the offline tests

-- A banner with its own queue. `b.onChange`, if set, is called whenever a banner
-- appears or the last one goes away.
function Banner.new()
    local b = {}
    local queue = {}
    local frame, text
    local current = nil   -- the banner on screen (kept while paused)
    local paused = false
    local token = 0

    local function changed()
        if b.onChange then b.onChange() end
    end

    local function display(item)
        token = token + 1
        current = item
        text:SetText(item.text)
        frame:SetHeight(text:GetStringHeight() + 28)
        frame:Show()
        if Banner.manual or paused then return end
        local mine = token
        C_Timer.After(item.duration or Banner.DURATION, function()
            if token == mine then b.dismiss() end
        end)
    end

    local function showNext()
        token = token + 1
        local item = table.remove(queue, 1)
        if not item then
            current = nil
            frame:Hide()
            changed()
            return
        end
        Banner.shownTexts[#Banner.shownTexts + 1] = item.text
        display(item)
        changed()
    end

    -- Builds the banner over `anchor` (the board area). `level`: how far above `parent`.
    function b.create(parent, anchor, width, level)
        frame = CreateFrame("Button", nil, parent)
        frame:SetWidth(width)
        frame:SetHeight(60)
        frame:SetPoint("CENTER", anchor, "CENTER", 0, 0)
        frame:SetFrameLevel(parent:GetFrameLevel() + (level or 40))
        local bg = frame:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(0, 0, 0, 0.8)
        text = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
        text:SetPoint("CENTER")
        text:SetWidth(width - 24)
        text:SetTextColor(1, 0.82, 0)
        frame:SetScript("OnClick", function() b.dismiss() end)
        frame:Hide()
        b.frame = frame
    end

    function b.enqueue(t, duration)
        if not t or t == "" then return end
        queue[#queue + 1] = { text = t, duration = duration }
        if frame and not current and not paused then showNext() end
    end

    -- Dismisses the banner on screen (the next one in the queue shows).
    function b.dismiss()
        if frame and current then showNext() end
    end

    -- The window (or this game's tab) was hidden: hold the current banner and the queue.
    function b.pause()
        paused = true
        token = token + 1
    end

    -- Back on screen: show the current banner again for its full time (or the next one).
    function b.resume()
        if not paused then return end
        paused = false
        if not frame then return end
        if current then display(current)
        elseif #queue > 0 then showNext() end
    end

    -- Empties the queue and hides the banner (a new match starts fresh).
    function b.clear()
        queue = {}
        token = token + 1
        current = nil
        if frame then frame:Hide() end
        changed()
    end

    function b.isShowing() return frame ~= nil and current ~= nil end
    function b.text() return current and current.text end

    return b
end

-- Honeycomb's banner: the module's own functions.
local main = Banner.new()
main.onChange = function() if Banner.onChange then Banner.onChange() end end
Banner.main = main
for _, name in ipairs({ "create", "enqueue", "dismiss", "pause", "resume", "clear", "isShowing" }) do
    Banner[name] = main[name]
end
