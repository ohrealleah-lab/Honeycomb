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

local PLAYER_COLOR = { 0.1, 0.1, 0.1 }
local OPPONENT_COLOR = { 0.8, 0.1, 0.1 }
CardView.SELECT_COLOR = { 1, 0.85, 0 }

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

    b.ring = cardTexture(b, "OVERLAY", "card_ring.tga", 7)
    b.ring:SetVertexColor(unpack(CardView.SELECT_COLOR))
    b.ring:Hide()

    b.SetCard = CardView.setCard
    b.SetSelected = CardView.setSelected
    return b
end

-- data = card data or nil (hides the card); owner = Board.PLAYER/OPPONENT;
-- faceDown = show the back; mod = Pollination/Smoked Out modifier (stage 4 shows it).
function CardView.setCard(b, data, owner, faceDown, mod)
    b.data, b.owner, b.faceDown = data, owner, faceDown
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
        return
    end
    b.face:Show()
    b.back:Hide()
    local color = owner == Board.OPPONENT and OPPONENT_COLOR or PLAYER_COLOR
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
        fs:Show()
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
