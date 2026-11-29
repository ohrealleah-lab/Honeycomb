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

-- The banner's dark box, with round corners (Leah, 2026-11-28; it was a plain rectangle).
-- The rules bar's rounded box picture (64 x 32, corner radius 10) in nine pieces: corners
-- that keep their size, and edges and a middle that stretch, so the corners stay round
-- whatever size the banner's words make it.
local CORNER = 20
function Banner.roundedBox(f, alpha)
    local function piece(l, r, t, b)
        local tx = f:CreateTexture(nil, "BACKGROUND")
        tx:SetTexture(ns.CardView.MEDIA .. "rules_box.tga")
        tx:SetTexCoord(l, r, t, b)
        tx:SetVertexColor(0, 0, 0, alpha)
        return tx
    end
    -- Corners are the picture's 16 x 16 corners; the stretchy parts come from its straight
    -- middle (0.45..0.55 down, where the box is full width).
    local tl, tr = piece(0, 0.25, 0, 0.5), piece(0.75, 1, 0, 0.5)
    local bl, br = piece(0, 0.25, 0.5, 1), piece(0.75, 1, 0.5, 1)
    for _, c in ipairs({ tl, tr, bl, br }) do c:SetSize(CORNER, CORNER) end
    tl:SetPoint("TOPLEFT"); tr:SetPoint("TOPRIGHT"); bl:SetPoint("BOTTOMLEFT"); br:SetPoint("BOTTOMRIGHT")
    local function between(t, a, aPoint, b, bPoint)
        t:SetPoint("TOPLEFT", a, aPoint); t:SetPoint("BOTTOMRIGHT", b, bPoint)
    end
    between(piece(0.25, 0.75, 0, 0.5), tl, "TOPRIGHT", tr, "BOTTOMLEFT")         -- top edge
    between(piece(0.25, 0.75, 0.5, 1), bl, "TOPRIGHT", br, "BOTTOMLEFT")         -- bottom edge
    between(piece(0, 0.25, 0.45, 0.55), tl, "BOTTOMLEFT", bl, "TOPRIGHT")        -- left edge
    between(piece(0.75, 1, 0.45, 0.55), tr, "BOTTOMLEFT", br, "TOPRIGHT")        -- right edge
    between(piece(0.25, 0.75, 0.45, 0.55), tl, "BOTTOMRIGHT", br, "TOPLEFT")     -- middle
end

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
        Banner.roundedBox(frame, 0.8)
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
