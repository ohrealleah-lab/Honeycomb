-- One card on screen, drawn like the app's HoneycombCardView: white card, big suit in
-- the middle with its star rating, the four stats at the edges ("A" for 10), all
-- colored by who owns the card (black = you, red = the opponent). Face-down cards show
-- the SoliBee back.
local _, ns = ...
local Board = ns.Board
local CardView = {}
ns.CardView = CardView

local MEDIA = "Interface\\AddOns\\Honeycomb\\Media\\"
CardView.MEDIA = MEDIA
-- Card pictures fill the top 362 of their 512-tall textures (see make_textures.py).
local CARD_TEX_BOTTOM = 362 / 512
local FONT = "Fonts\\ARIALN.TTF"
local FLIP_HALF = 0.2          -- HoneycombFlipTiming: 0.4 s flip, content swaps at 0.2 s
CardView.FLIP_TIME = 2 * FLIP_HALF

local PLAYER_COLOR = { 0.1, 0.1, 0.1 }
local OPPONENT_COLOR = { 0.8, 0.1, 0.1 }
-- In the Card Bank and deck builder cards use their suit's own color instead of owner.
CardView.NATURAL = "natural"
local function naturalColor(suit)
    if suit == "H" or suit == "D" then return OPPONENT_COLOR end
    return PLAYER_COLOR
end
CardView.SELECT_COLOR = { 0.2, 0.45, 1 }     -- the app's blue selection outline
CardView.REQUIRED_COLOR = { 1, 0.85, 0 }     -- Hierarchy/Frenzy's thick yellow border

local function cardTexture(parent, layer, file, sublevel)
    local t = parent:CreateTexture(nil, layer, nil, sublevel)
    t:SetTexture(MEDIA .. file)
    t:SetTexCoord(0, 1, 0, CARD_TEX_BOTTOM)
    t:SetAllPoints()
    return t
end

local function statText(v)
    if v == 10 then return "A" end
    return tostring(v)
end

-- Star layouts from the app: rows of stars, centered on the suit.
local function starRows(count, suit)
    if count == 4 then return { 2, 2 } end
    if count == 5 then
        if suit == "H" or suit == "D" then return { 3, 2 } end
        return { 2, 3 }
    end
    return { count }
end

-- Creates a card widget (a Button, so it can be clicked and dragged) w x h big.
function CardView.create(parent, w, h)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h)
    b.w, b.h = w, h

    b.face = cardTexture(b, "BACKGROUND", "card_face.tga")
    b.back = cardTexture(b, "ARTWORK", "card_back.tga", 2)

    b.suit = b:CreateTexture(nil, "ARTWORK")
    local suitSize = w * 0.4
    b.suit:SetSize(suitSize, suitSize)
    b.suit:SetPoint("CENTER")

    b.stars = {}
    local starSize = math.max(7, math.floor(w * 0.11))
    for k = 1, 5 do
        local s = b:CreateTexture(nil, "ARTWORK", nil, 1)
        s:SetTexture(MEDIA .. "star.tga")
        s:SetSize(starSize, starSize)
        s:Hide()
        b.stars[k] = s
    end
    b.starSize = starSize

    -- Tiny cards (saved-deck previews) skip the numbers: they'd be unreadable.
    b.compact = w < 40
    local fontSize = math.max(10, math.floor(w * 0.2))
    local pad = math.floor(w * 0.06)
    b.nums = {}
    local anchors = {
        { "TOP", 0, -pad }, { "RIGHT", -pad - 1, 0 }, { "BOTTOM", 0, pad }, { "LEFT", pad + 1, 0 },
    }
    for dir = 1, 4 do
        local fs = b:CreateFontString(nil, "OVERLAY")
        fs:SetFont(FONT, fontSize, "")
        local a = anchors[dir]
        fs:SetPoint(a[1], b, a[1], a[2], a[3])
        b.nums[dir] = fs
    end

    -- Pollination/Smoked Out modifier ("+1"), top right, in the owner's color.
    b.modText = b:CreateFontString(nil, "OVERLAY")
    b.modText:SetFont(FONT, math.max(9, math.floor(w * 0.19)), "OUTLINE")
    b.modText:SetPoint("TOPRIGHT", b, "TOPRIGHT", -math.floor(w * 0.07), -math.floor(h * 0.05))
    b.modText:Hide()

    b.ring = cardTexture(b, "OVERLAY", "card_ring.tga", 7)
    b.ring:SetVertexColor(unpack(CardView.SELECT_COLOR))
    b.ring:Hide()
    b.thickRing = cardTexture(b, "OVERLAY", "card_ring_thick.tga", 6)
    b.thickRing:SetVertexColor(unpack(CardView.REQUIRED_COLOR))
    b.thickRing:Hide()

    -- Flip: the app turns a card over in 0.4 s (squash to edge-on, swap what's shown at
    -- the 0.2 s midpoint, open back up). WoW has no 3D turn, so it squashes sideways.
    -- Scale steps in one animation group add up, so each pair returns to normal size.
    b.flipAnim = b:CreateAnimationGroup()
    local closing = b.flipAnim:CreateAnimation("Scale")
    closing:SetScale(0.02, 1)
    closing:SetDuration(FLIP_HALF)
    closing:SetSmoothing("IN")
    closing:SetOrder(1)
    local opening = b.flipAnim:CreateAnimation("Scale")
    opening:SetScale(50, 1)
    opening:SetDuration(FLIP_HALF)
    opening:SetSmoothing("OUT")
    opening:SetOrder(2)

    -- Capture pop: the card that captured grows to 1.2x for about a second (the app's
    -- triggerRulePop: 0.2 s up, back down at 1.0 s).
    b.popAnim = b:CreateAnimationGroup()
    local grow = b.popAnim:CreateAnimation("Scale")
    grow:SetScale(1.2, 1.2)
    grow:SetDuration(0.2)
    grow:SetSmoothing("OUT")
    grow:SetOrder(1)
    local shrink = b.popAnim:CreateAnimation("Scale")
    shrink:SetScale(1 / 1.2, 1 / 1.2)
    shrink:SetStartDelay(0.6)
    shrink:SetDuration(0.2)
    shrink:SetSmoothing("IN")
    shrink:SetOrder(2)

    b.SetCard = CardView.setCard
    b.SetSelected = CardView.setSelected
    b.SetRequired = CardView.setRequired
    b.HighlightStats = CardView.highlightStats
    b.Flip = CardView.flip
    b.CancelFlip = CardView.cancelFlip
    b.Pop = CardView.pop
    return b
end

-- Turns the card over: `atMidpoint` runs when it's edge-on (that's when to change what
-- it shows). The change is timed separately from the animation, so the card always
-- ends up right even if WoW skips the animation.
function CardView.flip(b, atMidpoint)
    b.flipToken = (b.flipToken or 0) + 1
    local token = b.flipToken
    b.flipAnim:Stop()
    b.flipAnim:Play()
    C_Timer.After(FLIP_HALF, function()
        if b.flipToken == token then atMidpoint() end
    end)
end

-- Drops a flip in progress (its midpoint change won't happen), e.g. when the board is
-- cleared for a new match.
function CardView.cancelFlip(b)
    b.flipToken = (b.flipToken or 0) + 1
    b.flipAnim:Stop()
end

function CardView.pop(b)
    b:SetFrameLevel(b:GetParent():GetFrameLevel() + 5)  -- draw over its neighbors
    b.popAnim:Stop()
    b.popAnim:Play()
end

-- data = card data or nil (hides the card); owner = Board.PLAYER/OPPONENT;
-- faceDown = show the back; mod = Pollination/Smoked Out modifier (stage 4 shows it).
function CardView.setCard(b, data, owner, faceDown, mod)
    b.data, b.owner, b.faceDown = data, owner, faceDown
    b.highlighted = nil
    if not data then
        b:Hide()
        return
    end
    b:Show()
    if faceDown then
        b.face:Hide()
        b.back:Show()
        b.suit:Hide()
        for _, s in ipairs(b.stars) do s:Hide() end
        for _, fs in ipairs(b.nums) do fs:Hide() end
        b.modText:Hide()
        return
    end
    b.face:Show()
    b.back:Hide()
    local color
    if owner == CardView.NATURAL then color = naturalColor(data.suit)
    elseif owner == Board.OPPONENT then color = OPPONENT_COLOR
    else color = PLAYER_COLOR end
    b.color = color
    b.suit:SetTexture(MEDIA .. "suit_" .. data.suit .. ".tga")
    b.suit:SetVertexColor(color[1], color[2], color[3])
    b.suit:Show()
    mod = mod or 0
    for dir = 1, 4 do
        local v = data.stats[dir] + mod
        if v > 10 then v = 10 elseif v < 1 then v = 1 end
        local fs = b.nums[dir]
        fs:SetText(statText(v))
        fs:SetTextColor(color[1], color[2], color[3])
        if b.compact then fs:Hide() else fs:Show() end
    end
    if mod ~= 0 then
        b.modText:SetText(mod > 0 and ("+" .. mod) or tostring(mod))
        b.modText:SetTextColor(color[1], color[2], color[3])
        b.modText:Show()
    else
        b.modText:Hide()
    end
    -- Stars, centered on the suit.
    for _, s in ipairs(b.stars) do s:Hide() end
    local rows = starRows(data.stars, data.suit)
    local size, gap = b.starSize, 1
    local total = #rows * size + (#rows - 1) * gap
    local k = 0
    for r, n in ipairs(rows) do
        local y = total / 2 - (r - 1) * (size + gap) - size / 2
        local width = n * size + (n - 1) * gap
        for c = 1, n do
            k = k + 1
            local s = b.stars[k]
            s:ClearAllPoints()
            s:SetPoint("CENTER", b, "CENTER", -width / 2 + (c - 1) * (size + gap) + size / 2, y)
            s:Show()
        end
    end
end

function CardView.setSelected(b, on)
    if on then b.ring:Show() else b.ring:Hide() end
end

-- Honey Mode's point highlight: the stats that just captured turn gold (nil = normal).
local GOLD = { 1, 0.85, 0 }
function CardView.highlightStats(b, dirs)
    if not b.data or b.faceDown or not b.color then return end
    if dirs == b.highlighted then return end
    b.highlighted = dirs
    for dir = 1, 4 do
        local on = false
        for _, d in ipairs(dirs or {}) do if d == dir then on = true end end
        local c = on and GOLD or b.color
        b.nums[dir]:SetTextColor(c[1], c[2], c[3])
    end
end

-- The thick yellow border on the card Hierarchy/Frenzy says must be played (also used
-- for Nectar Exchange's traded cards).
function CardView.setRequired(b, on)
    if on then b.thickRing:Show() else b.thickRing:Hide() end
end
