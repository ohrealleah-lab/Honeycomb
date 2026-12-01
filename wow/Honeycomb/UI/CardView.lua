-- One card on screen, drawn like the app's HoneycombCardView: a card in the Card Background
-- colour (Leah's cream unless changed, UI/CardColors.lua) with a soft shadow, big suit in the
-- middle with its star rating, the four stats at the edges in bold ("A" for 10), all colored
-- by who owns the card (Black Suit Text = you, Red Suit Text = the opponent). Face-down cards
-- show the chosen card back over the same card body.
local _, ns = ...
local Board = ns.Board
local CardView = {}
ns.CardView = CardView

local MEDIA = "Interface\\AddOns\\Honeycomb\\Media\\"
CardView.MEDIA = MEDIA
-- Card pictures fill the top 362 of their 512-tall textures (see make_textures.py).
local CARD_TEX_BOTTOM = 362 / 512
-- The card numbers use the Card Font (UI/CardFont.lua): by default a bold copy of Nunito
-- (free, SIL Open Font License; licence beside it in Media/Fonts), made by make_textures.py.
local FLIP_HALF = 0.2          -- HoneycombFlipTiming: 0.4 s flip, content swaps at 0.2 s
CardView.FLIP_TIME = 2 * FLIP_HALF

-- Owner colours are Custom Card Colors' suit text colours, like the Mac (feature 21).
-- In the Card Bank and deck builder cards use their suit's own color instead of owner.
CardView.NATURAL = "natural"
local function ownerColor(owner, suit)
    local CC = ns.CardColors
    if owner == CardView.NATURAL then
        return CC.get((suit == "H" or suit == "D") and "redSuit" or "blackSuit")
    end
    return CC.get(owner == Board.OPPONENT and "redSuit" or "blackSuit")
end
CardView.SELECT_COLOR = { 0.2, 0.45, 1 }     -- the app's blue selection outline
-- The thick border for a card you can steal stays yellow, like the Mac's stealHighlight;
-- Hierarchy/Frenzy's border and the hint follow Hint Highlight (feature 21).
CardView.REQUIRED_COLOR = { 1, 0.85, 0 }

local function cardTexture(parent, layer, file, sublevel)
    local t = parent:CreateTexture(nil, layer, nil, sublevel)
    t:SetTexture(MEDIA .. file)
    t:SetTexCoord(0, 1, 0, CARD_TEX_BOTTOM)
    t:SetAllPoints()
    return t
end

-- Card backs, in Options order. Rainbow Bee is the default for everyone (Leah's choice).
CardView.BACKS = {
    { key = "rainbow", label = "cardBackRainbow", file = "card_back_rainbow.tga" },
    { key = "solibee", label = "cardBackSoliBee", file = "card_back.tga" },
    -- The Mac's Vulpera and Moogle backs (roadmap feature 13).
    { key = "vulpera", label = "cardBackVulpera", file = "card_back_vulpera.tga" },
    { key = "moogle", label = "cardBackMoogle", file = "card_back_moogle.tga" },
}
-- Creature backs (roadmap feature 14, WoW-only): a WoW creature's moving 3D model on the
-- cream card (UI/CreatureBack.lua), from the roadmap's list in its order (Leah: all 18,
-- then the Wisp removed: it didn't show in game, 2026-11-27; Prairie Dog added, 18 again).
-- `display` is the model number from Wowhead (Classic data, so Forever has it too); the
-- bee is a Retail bee there and a silithid wasp on Forever, which has no bees. The Murloc
-- is display 31, the one Leah saw and liked in the step 1 test. `camera` pulls the camera
-- back on wide creatures (wings, long bodies) so they fit inside the card's window: WoW
-- draws a whole model even past its frame (Leah, 2026-11-27).
local RETAIL = GetBuildInfo ~= nil and (select(4, GetBuildInfo()) or 0) >= 100000
CardView.RETAIL = RETAIL   -- also used by Options (In Sleeping Bag is Forever only)
CardView.CREATURES = {
    { key = "murloc", label = "cardBackMurloc", display = 31 },
    { key = "hogger", label = "cardBackHogger", display = 384 },
    { key = "kobold", label = "cardBackKobold", display = 10913 },
    { key = "moonkin", label = "cardBackMoonkin", display = 5927 },
    { key = "furbolg", label = "cardBackFurbolg", display = 6798 },
    { key = "harpy", label = "cardBackHarpy", display = 10877, camera = 1.3 },
    { key = "raptor", label = "cardBackRaptor", display = 2571, camera = 1.2 },
    { key = "kodo", label = "cardBackKodo", display = 1453, camera = 1.2 },
    { key = "imp", label = "cardBackImp", display = 4449 },
    { key = "voidwalker", label = "cardBackVoidwalker", display = 1132 },
    { key = "infernal", label = "cardBackInfernal", display = 169 },
    { key = "whelp", label = "cardBackWhelp", display = 505, camera = 1.5 },
    { key = "onyxia", label = "cardBackOnyxia", display = 8570, camera = 1.5 },
    { key = "ragnaros", label = "cardBackRagnaros", display = 11121, camera = 1.2 },
    { key = "gryphon", label = "cardBackGryphon", display = 1149, camera = 1.5 },
    { key = "panda", label = "cardBackPanda", display = 10990 },
    -- Prairie Dog: the Mulgore and Barrens critter, NPC 2620 (Leah, 2026-11-27); same model on
    -- Classic and Retail Wowhead. Kept before the bee so the bee stays last.
    { key = "prairiedog", label = "cardBackPrairieDog", display = 1072 },
    RETAIL and { key = "bee", label = "cardBackBee", display = 82001 }
           or { key = "bee", label = "cardBackWasp", display = 11088 },
}
-- WoW's own pictures as card backs (roadmap feature 16, WoW-only; Leah's picks, 2026-11-27):
-- class crests, and the Alliance and Horde crests. (Darkmoon Faire cards were tried and
-- dropped: their small icons looked bad on a card, Leah 2026-11-27.) The addon only
-- points at pictures already inside WoW (nothing is copied), drawn as an emblem in the middle
-- of the plain cream card. Names from Wowhead Classic (so Forever has them); Leah checks each
-- with Options' preview card. `coords` trims an icon's own border, or picks one class out
-- of WoW's sheet of class circles.
local ICON, TRIM = "Interface\\Icons\\", { 0.07, 0.93, 0.07, 0.93 }
local CLASS_SHEET = "Interface\\TargetingFrame\\UI-Classes-Circles"
-- WoW's own positions on that sheet (its CLASS_ICON_TCOORDS), for a client without them.
local CLASS_COORDS = {
    WARRIOR = { 0, 0.25, 0, 0.25 }, MAGE = { 0.25, 0.49609375, 0, 0.25 },
    ROGUE = { 0.49609375, 0.7421875, 0, 0.25 }, DRUID = { 0.7421875, 0.98828125, 0, 0.25 },
    HUNTER = { 0, 0.25, 0.25, 0.5 }, SHAMAN = { 0.25, 0.49609375, 0.25, 0.5 },
    PRIEST = { 0.49609375, 0.7421875, 0.25, 0.5 }, WARLOCK = { 0.7421875, 0.98828125, 0.25, 0.5 },
    PALADIN = { 0, 0.25, 0.5, 0.75 },
}
-- WoW's class colours (its RAID_CLASS_COLORS), for a client without them.
local CLASS_COLORS = {
    WARRIOR = { 0.78, 0.61, 0.43 }, PALADIN = { 0.96, 0.55, 0.73 }, HUNTER = { 0.67, 0.83, 0.45 },
    ROGUE = { 1.0, 0.96, 0.41 }, PRIEST = { 1.0, 1.0, 1.0 }, SHAMAN = { 0.0, 0.44, 0.87 },
    MAGE = { 0.25, 0.78, 0.92 }, WARLOCK = { 0.53, 0.53, 0.93 }, DRUID = { 1.0, 0.49, 0.04 },
}
local function classColor(class)
    local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if c and c.r then return { c.r, c.g, c.b } end
    return CLASS_COLORS[class]
end
CardView.WOW_PICTURES = {}
for _, class in ipairs({ "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }) do
    local coords = (CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]) or CLASS_COORDS[class]
    -- Class crests: black in the middle, the class colour glowing round the edges (Leah,
    -- 2026-11-28; the other way round from the rest).
    CardView.WOW_PICTURES[#CardView.WOW_PICTURES + 1] = { key = "class" .. class,
        label = "cardBackClass" .. class, tex = CLASS_SHEET, coords = coords, window = classColor(class),
        fill = "card_window_fill_edge.tga" }
end
CardView.WOW_PICTURES[#CardView.WOW_PICTURES + 1] = { key = "alliance", label = "cardBackAlliance",
    tex = ICON .. "INV_BannerPVP_02", window = { 0.15, 0.35, 0.85 } }
CardView.WOW_PICTURES[#CardView.WOW_PICTURES + 1] = { key = "horde", label = "cardBackHorde",
    tex = ICON .. "INV_BannerPVP_01", window = { 0.8, 0.12, 0.1 } }
-- Crest and creature backs share one look (Leah's pick "D", 2026-11-27): the cream card's
-- edge, a thin gold line, and a coloured window inside, light in the middle and dark at
-- the edges (class crests the other way round: black in the middle, glowing round the edges;
-- Leah, 2026-11-28): the class colour for a class crest, Alliance blue, Horde red, and pure
-- black behind creatures. The window picture is grey so WoW tints it (card_window_fill.tga under
-- card_window.tga, made by make_textures.py).
CardView.CREATURE_WINDOW = { 0, 0, 0 }   -- pure black (Leah, 2026-11-29; was nearly black with a hint of blue)
for _, p in ipairs(CardView.WOW_PICTURES) do
    CardView.BACKS[#CardView.BACKS + 1] = { key = "wow:" .. p.key, label = p.label, file = "card_window.tga",
        emblem = { tex = p.tex, coords = p.coords or TRIM }, window = p.window, fill = p.fill }
end

-- A creature back's key is "creature:<key>". With no creature showing (the split second of a
-- flip, partly covered cards) it's the empty navy window.
for _, c in ipairs(CardView.CREATURES) do
    CardView.BACKS[#CardView.BACKS + 1] = { key = "creature:" .. c.key, label = c.label,
        file = "card_window.tga", display = c.display, camera = c.camera, window = CardView.CREATURE_WINDOW }
end
CardView.DEFAULT_BACK = "rainbow"
local backFiles, backDisplay, backEmblem, backWindow, backCamera = {}, {}, {}, {}, {}
local backFill = {}   -- the window picture, if not the usual light-middle one
for _, bk in ipairs(CardView.BACKS) do
    backFiles[bk.key], backDisplay[bk.key], backEmblem[bk.key] = bk.file, bk.display, bk.emblem
    backWindow[bk.key], backCamera[bk.key] = bk.window, bk.camera
    backFill[bk.key] = bk.fill
end
local currentBack = CardView.DEFAULT_BACK
local allBacks = setmetatable({}, { __mode = "k" })     -- every card's back texture
local allEmblems = setmetatable({}, { __mode = "k" })   -- every card's emblem texture (WoW pictures)
local allFills = setmetatable({}, { __mode = "k" })     -- every card's coloured window texture

-- A saved card back key, or the default if it's missing or unknown.
function CardView.validBack(key) return backFiles[key] and key or CardView.DEFAULT_BACK end

function CardView.backFile(key) return MEDIA .. backFiles[CardView.validBack(key)] end

-- The creature model number of back `key`, or nil for a picture back.
function CardView.backDisplay(key) return backDisplay[CardView.validBack(key)] end

-- How far back the camera is for back `key`'s creature (1 = WoW's own framing).
function CardView.backCamera(key) return backCamera[CardView.validBack(key)] or 1 end

-- Puts back `key`'s WoW picture (if it has one) on emblem texture `t`; returns whether it has.
function CardView.applyEmblem(t, key)
    local e = backEmblem[CardView.validBack(key)]
    if e then
        t:SetTexture(e.tex)
        t:SetTexCoord(e.coords[1], e.coords[2], e.coords[3], e.coords[4])
    end
    t.hasPicture = e ~= nil
    return e ~= nil
end

-- Puts back `key`'s coloured window (if it has one) on texture `t`; returns whether it has.
function CardView.applyFill(t, key)
    key = CardView.validBack(key)
    local c = backWindow[key]
    if c then
        t:SetTexture(MEDIA .. (backFill[key] or "card_window_fill.tga"))
        t:SetTexCoord(0, 1, 0, CARD_TEX_BOTTOM)
        t:SetVertexColor(c[1], c[2], c[3])
    end
    t.hasWindow = c ~= nil
    return c ~= nil
end

-- A card's coloured window, under its back picture (the cream edge with the window's hole).
-- It shows whenever the back shows and the back has a window (CreatureBack.update).
function CardView.makeFill(body, sublevel)
    local t = body:CreateTexture(nil, "ARTWORK", nil, sublevel)
    t:SetTexture(MEDIA .. "card_window_fill.tga")
    t:SetTexCoord(0, 1, 0, CARD_TEX_BOTTOM)
    t:SetAllPoints()
    t:Hide()
    allFills[t] = true
    CardView.applyFill(t, currentBack)
    return t
end

-- A card's emblem: a WoW picture in the middle of the back, 72% of the card's width. It
-- shows whenever the back shows (CreatureBack.update keeps it in step), flips included.
function CardView.makeEmblem(body, w, sublevel)
    local t = body:CreateTexture(nil, "ARTWORK", nil, sublevel)
    t:SetSize(w * 0.72, w * 0.72)
    t:SetPoint("CENTER")
    t:Hide()
    allEmblems[t] = true
    CardView.applyEmblem(t, currentBack)
    return t
end

-- Shows card back `key` on every card, now and for cards made later.
function CardView.setBack(key)
    currentBack = CardView.validBack(key)
    for t in pairs(allBacks) do t:SetTexture(CardView.backFile(currentBack)) end
    for t in pairs(allEmblems) do CardView.applyEmblem(t, currentBack) end
    for t in pairs(allFills) do CardView.applyFill(t, currentBack) end
    ns.CreatureBack.setDisplay(backDisplay[currentBack], CardView.backCamera(currentBack))
end

function CardView.currentBack() return currentBack end

-- Another card widget's back texture (Solitaire/Beecell playing cards) follows the chosen
-- card back too.
function CardView.registerBack(tex)
    allBacks[tex] = true
    tex:SetTexture(CardView.backFile(currentBack))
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
-- Everything you see is drawn on an inner frame, `body`, centered on the button, so a
-- flip can narrow it from the middle while the button itself keeps its place and size.
function CardView.create(parent, w, h)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h)
    b.w, b.h = w, h
    local body = CreateFrame("Frame", nil, b)
    body:SetPoint("CENTER")
    body:SetSize(w, h)
    b.body = body

    -- A soft shadow under the card so it lifts off the felt (the app's card shadow). Its
    -- picture is the card shape inset by 12 of 256 pixels and blurred, so it's drawn that
    -- much bigger than the card, nudged down a little like the app's.
    local spread = w * 12 / (256 - 24)
    b.shadow = body:CreateTexture(nil, "BACKGROUND", nil, -8)
    b.shadow:SetTexture(MEDIA .. "card_shadow.tga")
    b.shadow:SetTexCoord(0, 1, 0, CARD_TEX_BOTTOM)
    b.shadow:SetPoint("TOPLEFT", body, "TOPLEFT", -spread, spread - 1.5)
    b.shadow:SetPoint("BOTTOMRIGHT", body, "BOTTOMRIGHT", spread, -spread - 1.5)
    -- The card's body and edge in Custom Card Colors, face up and face down (feature 21).
    b.face, b.edge = ns.CardColors.makeCard(body)
    b.back = cardTexture(body, "ARTWORK", backFiles[currentBack], 2)
    allBacks[b.back] = true
    b.emblem = CardView.makeEmblem(body, w, 3)
    b.backFill = CardView.makeFill(body, 1)

    b.suit = body:CreateTexture(nil, "ARTWORK")
    -- The app's suit: 40% of the card's width. Its pictures are 1:2, with the symbol's
    -- width filling them, so taller suits (the diamond) keep their shape.
    b.suit:SetSize(w * 0.4, w * 0.8)
    b.suit:SetPoint("CENTER")

    b.stars = {}
    -- A little bigger than the app's, as Leah asked; a row of 3 still fits on the diamond.
    local starSize = math.max(6, math.floor(w * 0.12))
    for k = 1, 5 do
        local s = body:CreateTexture(nil, "ARTWORK", nil, 1)
        s:SetTexture(MEDIA .. "star.tga")
        s:SetSize(starSize, starSize)
        s:Hide()
        b.stars[k] = s
    end
    b.starSize = starSize

    -- Tiny cards (saved-deck previews) skip the numbers: they'd be unreadable.
    b.compact = w < 40
    local fontSize = math.max(10, math.floor(w * 0.2))
    -- Set in from the edges like the Mac's.
    local pad, sidePad = w * 0.09, w * 0.104
    b.nums = {}
    local anchors = {
        { "TOP", 0, -pad }, { "RIGHT", -sidePad, 0 }, { "BOTTOM", 0, pad }, { "LEFT", sidePad, 0 },
    }
    for dir = 1, 4 do
        local a = anchors[dir]
        local fs = body:CreateFontString(nil, "OVERLAY")
        ns.CardFont.register(fs, fontSize)   -- Options > Look > Card Font (feature 17)
        fs:SetPoint(a[1], body, a[1], a[2], a[3])
        b.nums[dir] = fs
    end

    -- Pollination/Smoked Out modifier ("+1"), top right, in the owner's color.
    b.modText = body:CreateFontString(nil, "OVERLAY")
    ns.CardFont.register(b.modText, math.max(9, math.floor(w * 0.19)), "OUTLINE")
    b.modText:SetPoint("TOPRIGHT", body, "TOPRIGHT", -math.floor(w * 0.07), -math.floor(h * 0.05))
    b.modText:Hide()
    -- A soft glow behind the badge for a second after it changes.
    b.modGlow = body:CreateTexture(nil, "ARTWORK", nil, 7)
    b.modGlow:SetTexture(MEDIA .. "badge_glow.tga")
    b.modGlow:SetPoint("CENTER", b.modText, "CENTER")
    b.modGlow:SetSize(w * 0.5, w * 0.5)
    b.modGlow:Hide()

    b.ring = cardTexture(body, "OVERLAY", "card_ring.tga", 7)
    b.ring:SetVertexColor(unpack(CardView.SELECT_COLOR))
    b.ring:Hide()
    b.thickRing = cardTexture(body, "OVERLAY", "card_ring_thick.tga", 6)
    b.thickRing:Hide()
    ns.CardColors.register(b, CardView.recolor)

    -- What fades out while the card turns over: text and small symbols can't be
    -- squeezed sideways (WoW smears them), so only the card itself narrows.
    b.details = { b.suit, b.modText, b.modGlow }
    for _, s in ipairs(b.stars) do b.details[#b.details + 1] = s end
    for _, fs in ipairs(b.nums) do b.details[#b.details + 1] = fs end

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
    b.PulseModifier = CardView.pulseModifier
    b.SetSelected = CardView.setSelected
    b.SetRequired = CardView.setRequired
    b.HighlightStats = CardView.highlightStats
    b.Flip = CardView.flip
    b.CancelFlip = CardView.cancelFlip
    b.Pop = CardView.pop
    return b
end

-- Ends a flip's look: full width, details back.
local function endFlipLook(b)
    b.body:SetScript("OnUpdate", nil)
    b.body:SetWidth(b.w)
    for _, d in ipairs(b.details) do d:SetAlpha(1) end
    b.flipping = false
    ns.CreatureBack.update(b)   -- a creature back comes back after the flip (feature 14)
end

-- Turns the card over like the app (HoneycombFlipTiming): over 0.4 s the card narrows to
-- edge-on and opens back up, and `atMidpoint` runs at 0.2 s, edge-on (that's when to
-- change what it shows). The numbers, suit and stars fade out for the turn. The midpoint
-- and the end are timed separately from the drawing, so the card always ends up right
-- even if it was hidden part-way.
function CardView.flip(b, atMidpoint)
    b.flipToken = (b.flipToken or 0) + 1
    local token = b.flipToken
    b.flipping = true
    ns.CreatureBack.update(b)   -- the plain back shows for the flip: models can't squash
    for _, d in ipairs(b.details) do d:SetAlpha(0) end
    local t = 0
    b.body:SetScript("OnUpdate", function(body, elapsed)
        t = t + elapsed
        local f
        if t < FLIP_HALF then f = 1 - t / FLIP_HALF else f = (t - FLIP_HALF) / FLIP_HALF end
        if f > 1 then f = 1 elseif f < 0 then f = 0 end
        f = f * f * (3 - 2 * f)   -- ease in and out
        body:SetWidth(math.max(1, b.w * f))
    end)
    C_Timer.After(FLIP_HALF, function()
        if b.flipToken == token then atMidpoint() end
    end)
    C_Timer.After(2 * FLIP_HALF, function()
        if b.flipToken == token then endFlipLook(b) end
    end)
end

-- Drops a flip in progress (its midpoint change won't happen), e.g. when the board is
-- cleared for a new match.
function CardView.cancelFlip(b)
    b.flipToken = (b.flipToken or 0) + 1
    if b.flipping then endFlipLook(b) end
end

function CardView.pop(b)
    b:SetFrameLevel(b:GetParent():GetFrameLevel() + 5)  -- draw over its neighbors
    b.popAnim:Stop()
    b.popAnim:Play()
end

function CardView.hideGlow(b)
    if not b.modGlow then return end
    b.glowToken = (b.glowToken or 0) + 1
    b.modGlow:Hide()
end

-- Grows to 1.4x and back: 0.15 s out, 0.2 s in (the app's stat pulse).
local function pulseAnim(region)
    local group = region:CreateAnimationGroup()
    local grow = group:CreateAnimation("Scale")
    grow:SetScale(1.4, 1.4)
    grow:SetDuration(0.15)
    grow:SetSmoothing("OUT")
    grow:SetOrder(1)
    local shrink = group:CreateAnimation("Scale")
    shrink:SetScale(1 / 1.4, 1 / 1.4)
    shrink:SetDuration(0.2)
    shrink:SetSmoothing("IN")
    shrink:SetOrder(2)
    return group
end

-- Pollination/Smoked Out changed: the numbers pulse and, while there is a badge, it glows
-- for 1 s and fades over 0.3 s (the app's card.modifier change).
function CardView.pulseModifier(b)
    if not b.data or b.faceDown or not b.color then return end
    if not b.numPulses then
        b.numPulses = {}
        for dir = 1, 4 do b.numPulses[dir] = pulseAnim(b.nums[dir]) end
        b.glowFade = b.modGlow:CreateAnimationGroup()
        local fade = b.glowFade:CreateAnimation("Alpha")
        fade:SetFromAlpha(1)
        fade:SetToAlpha(0)
        fade:SetStartDelay(1.0)
        fade:SetDuration(0.3)
        -- Hidden the moment the fade ends, so it can't flash back to full.
        b.glowFade:SetScript("OnFinished", function() b.modGlow:Hide() end)
    end
    for dir = 1, 4 do
        b.numPulses[dir]:Stop()
        b.numPulses[dir]:Play()
    end
    CardView.hideGlow(b)
    if not b.modText:IsShown() then return end
    local token = b.glowToken
    b.glowFade:Stop()
    b.modGlow:SetVertexColor(b.color[1], b.color[2], b.color[3])
    b.modGlow:Show()
    b.glowFade:Play()
    C_Timer.After(1.3, function()
        if b.glowToken == token then b.modGlow:Hide() end
    end)
end

-- data = card data or nil (hides the card); owner = Board.PLAYER/OPPONENT;
-- faceDown = show the back; mod = Pollination/Smoked Out modifier (stage 4 shows it).
function CardView.setCard(b, data, owner, faceDown, mod)
    if data ~= b.data or faceDown or (mod or 0) == 0 then CardView.hideGlow(b) end
    b.data, b.owner, b.faceDown = data, owner, faceDown
    b.highlighted = nil
    if not data then
        b:Hide()
        return
    end
    b:Show()
    if faceDown then
        b.back:Show()
        b.suit:Hide()
        for _, s in ipairs(b.stars) do s:Hide() end
        for dir = 1, 4 do b.nums[dir]:Hide() end
        b.modText:Hide()
        ns.CreatureBack.update(b)
        return
    end
    b.back:Hide()
    ns.CreatureBack.update(b)
    local color = ownerColor(owner, data.suit)
    b.color = color
    b.suit:SetTexture(MEDIA .. "suit_" .. data.suit .. ".tga")
    b.suit:SetVertexColor(color[1], color[2], color[3])
    b.suit:Show()
    mod = mod or 0
    -- Always the printed numbers, like the app: the modifier is only the corner badge.
    for dir = 1, 4 do
        local fs = b.nums[dir]
        fs:SetText(statText(data.stats[dir]))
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
            s:SetPoint("CENTER", b.body, "CENTER", -width / 2 + (c - 1) * (size + gap) + size / 2, y)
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

-- The thick border on the card Hierarchy/Frenzy says must be played, a hinted hand card and
-- Nectar Exchange's traded cards, in Hint Highlight; `steal` = a card you can steal, always
-- yellow like the Mac's.
local function ringColor(b)
    local c = b.stealRing and CardView.REQUIRED_COLOR or ns.CardColors.get("hint")
    b.thickRing:SetVertexColor(c[1], c[2], c[3])
end

function CardView.setRequired(b, on, steal)
    b.stealRing = steal and true or false
    ringColor(b)
    if on then b.thickRing:Show() else b.thickRing:Hide() end
end

-- Custom Card Colors changed: the suit, numbers and badge in the new owner colour, and the
-- border in the new hint colour.
function CardView.recolor(b)
    ringColor(b)
    if not b.data or b.faceDown or not b.color then return end
    local color = ownerColor(b.owner, b.data.suit)
    b.color = color
    b.suit:SetVertexColor(color[1], color[2], color[3])
    b.modText:SetTextColor(color[1], color[2], color[3])
    local dirs = b.highlighted
    b.highlighted = false   -- not nil, so the redraw below isn't skipped for "no highlight"
    CardView.highlightStats(b, dirs)   -- the numbers, keeping Honey Mode's gold ones
end
