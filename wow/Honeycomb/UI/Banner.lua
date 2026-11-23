-- Toast banners over the board, shown one at a time from a queue for 2 seconds each
-- (the app's uniform toast time). Click one to dismiss it early. Stage 6 adds the
-- banner catalog's flavor texts and the Manually Dismiss Banners option.
local _, ns = ...
local Banner = {}
ns.Banner = Banner

Banner.DURATION = 2.0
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
    text:SetText(item)
    frame:SetHeight(text:GetStringHeight() + 28)
    frame:Show()
    Banner.shownTexts[#Banner.shownTexts + 1] = item
    local mine = token
    C_Timer.After(Banner.DURATION, function()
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

function Banner.enqueue(t)
    queue[#queue + 1] = t
    if frame and not frame:IsShown() then showNext() end
end

-- Empties the queue and hides the banner (a new match starts fresh).
function Banner.clear()
    queue = {}
    token = token + 1
    if frame then frame:Hide() end
end

function Banner.isShowing() return frame and frame:IsShown() end
