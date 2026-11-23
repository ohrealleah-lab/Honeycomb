-- Toast banners over the board, shown one at a time from a queue for 2 seconds each
-- (the app's uniform toast time; the very first loading banner gets 3). Click one to
-- dismiss it early. With Manually Dismiss Banners on, a banner stays until clicked (or
-- until you click a card or the board).
local _, ns = ...
local Banner = {}
ns.Banner = Banner

Banner.DURATION = 2.0
Banner.manual = false     -- the Manually Dismiss Banners option
local queue = {}
local frame, text
local token = 0
Banner.shownTexts = {}   -- every banner shown, for the offline tests

local function showNext()
    token = token + 1
    local item = table.remove(queue, 1)
    if not item then
        frame:Hide()
        return
    end
    text:SetText(item.text)
    frame:SetHeight(text:GetStringHeight() + 28)
    frame:Show()
    Banner.shownTexts[#Banner.shownTexts + 1] = item.text
    if Banner.manual then return end
    local mine = token
    C_Timer.After(item.duration or Banner.DURATION, function()
        if token == mine then showNext() end
    end)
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
    frame:SetScript("OnClick", showNext)
    frame:Hide()
end

function Banner.enqueue(t, duration)
    if not t or t == "" then return end
    queue[#queue + 1] = { text = t, duration = duration }
    if frame and not frame:IsShown() then showNext() end
end

-- Dismisses the banner on screen (the next one in the queue shows).
function Banner.dismiss()
    if frame and frame:IsShown() then showNext() end
end

-- Empties the queue and hides the banner (a new match starts fresh).
function Banner.clear()
    queue = {}
    token = token + 1
    if frame then frame:Hide() end
end

function Banner.isShowing() return frame and frame:IsShown() end
