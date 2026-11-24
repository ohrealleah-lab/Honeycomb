-- Toast banners over the board, shown one at a time from a queue for 2 seconds each
-- (the app's uniform toast time; the very first loading banner gets 3). Click one to
-- dismiss it early. With Manually Dismiss Banners on, a banner stays until clicked (or
-- until you click a card or the board). While the window is hidden the banner waits,
-- and the current one is shown again when the window comes back (the app's
-- replayCurrentBanner).
local _, ns = ...
local Banner = {}
ns.Banner = Banner

Banner.DURATION = 2.0
Banner.manual = false     -- the Manually Dismiss Banners option
Banner.onChange = nil     -- called whenever a banner appears or the last one goes away
local queue = {}
local frame, text
local current = nil       -- the banner on screen (kept while paused)
local paused = false
local token = 0
Banner.shownTexts = {}   -- every banner shown, for the offline tests

local function changed()
    if Banner.onChange then Banner.onChange() end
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
        if token == mine then Banner.dismiss() end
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

-- Builds the banner over `anchor` (the board area).
function Banner.create(parent, anchor, width)
    frame = CreateFrame("Button", nil, parent)
    frame:SetWidth(width)
    frame:SetHeight(60)
    frame:SetPoint("CENTER", anchor, "CENTER", 0, 0)
    frame:SetFrameLevel(parent:GetFrameLevel() + 40)
    local bg = frame:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0, 0, 0, 0.8)
    text = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    text:SetPoint("CENTER")
    text:SetWidth(width - 24)
    text:SetTextColor(1, 0.82, 0)
    frame:SetScript("OnClick", function() Banner.dismiss() end)
    frame:Hide()
end

function Banner.enqueue(t, duration)
    if not t or t == "" then return end
    queue[#queue + 1] = { text = t, duration = duration }
    if frame and not current and not paused then showNext() end
end

-- Dismisses the banner on screen (the next one in the queue shows).
function Banner.dismiss()
    if frame and current then showNext() end
end

-- The window was hidden: hold the current banner and the queue.
function Banner.pause()
    paused = true
    token = token + 1
end

-- The window is back: show the current banner again for its full time (or the next one).
function Banner.resume()
    if not paused then return end
    paused = false
    if not frame then return end
    if current then display(current)
    elseif #queue > 0 then showNext() end
end

-- Empties the queue and hides the banner (a new match starts fresh).
function Banner.clear()
    queue = {}
    token = token + 1
    current = nil
    if frame then frame:Hide() end
    changed()
end

function Banner.isShowing() return frame ~= nil and current ~= nil end
