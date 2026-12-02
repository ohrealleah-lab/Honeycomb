-- Win celebrations (code review 5, #16 and #17), like the Mac's: a confetti burst
-- (WinParticleView), Solitaire's and Beecell's bouncing cards (WinAnimationView), and a
-- pulsing title in a gold glow.
local _, ns = ...
local CardView = ns.CardView
local Celebrate = {}
ns.Celebrate = Celebrate

local MEDIA = CardView.MEDIA
-- Frame levels above a game's panel: the table's cards, then the bouncing cards, the win
-- box, banners, and the confetti on top of them all.
Celebrate.CASCADE_LEVEL = 30
Celebrate.BOX_LEVEL = 150
Celebrate.BANNER_LEVEL = 160
Celebrate.CONFETTI_LEVEL = 170

---------------------------------------------------------------------------
-- Confetti
---------------------------------------------------------------------------
-- Four times the original 72, like the Mac and the other apps (Leah, 2026-11-30), in every
-- game that has confetti.
local PIECES = 288
local COLORS = { { 1, 0.9, 0 }, { 1, 0.55, 0 }, { 1, 1, 1 }, { 0.2, 0.8, 1 }, { 1, 0.84, 0 } }
local SHAPES = { "rect", "rect", "circle", "ribbon", "star" }
local SPREAD_AT, SPREAD_TIME = 0.07, 0.66    -- fly out from the middle
-- Then fade. WoW only for now (Leah, 2026-12-01): an even 1.5 s fade, about 2.4 s in all,
-- so you can watch it go (was 0.52 s, starting slow, so it seemed to vanish).
local FADE_AT, FADE_TIME = 0.88, 1.5
Celebrate.CONFETTI_FADE_AT, Celebrate.CONFETTI_FADE_TIME = FADE_AT, FADE_TIME
local CIRCLE = "Interface\\CharacterFrame\\TempPortraitAlphaMask"

local function between(a, b) return a + math.random() * (b - a) end

local function dress(bit)
    local shape = SHAPES[math.random(#SHAPES)]
    local color = COLORS[math.random(#COLORS)]
    local back = math.random() < 0.5   -- "further away": smaller and fainter
    local s = between(0.7, 1.6) * (back and 0.7 or 1)
    local t = bit.texture
    if shape == "circle" or shape == "star" then
        t:SetTexture(shape == "star" and (MEDIA .. "star.tga") or CIRCLE)
        t:SetVertexColor(color[1], color[2], color[3])
        local size = (shape == "star" and 7 or 5) * s
        t:SetSize(size, size)
    else
        t:SetColorTexture(color[1], color[2], color[3])
        t:SetVertexColor(1, 1, 1)
        if shape == "rect" then t:SetSize(7 * s, 3 * s) else t:SetSize(9 * s, 2 * s) end
    end
    t:SetAlpha(back and 0.7 or 1)
    t:SetRotation(math.rad(bit.angle))
    bit.distance = between(70, 170) * (back and 0.8 or 1)
end

local function placeConfetti(f)
    local p = math.min(1, math.max(0, (f.time - SPREAD_AT) / SPREAD_TIME))
    local out = 1 - (1 - p) * (1 - p)   -- fast, then slowing
    for _, bit in ipairs(f.bits) do
        local rad = math.rad(bit.angle)
        bit.texture:ClearAllPoints()
        bit.texture:SetPoint("CENTER", f, "CENTER", math.cos(rad) * bit.distance * out,
            -math.sin(rad) * bit.distance * out)
    end
    local q = math.min(1, math.max(0, (f.time - FADE_AT) / FADE_TIME))
    f:SetAlpha(1 - q)   -- evenly, not slow-then-fast
end

-- One burst over the middle of `panel`.
function Celebrate.confetti(panel)
    local f = panel.confetti
    if not f then
        f = CreateFrame("Frame", nil, panel)
        f:SetAllPoints()
        f.bits = {}
        for i = 1, PIECES do
            f.bits[i] = { texture = f:CreateTexture(nil, "OVERLAY"), angle = (i - 1) / PIECES * 360 }
        end
        f:SetScript("OnUpdate", function(self, elapsed)
            self.time = self.time + elapsed
            if self.time >= FADE_AT + FADE_TIME then self:Hide() return end
            placeConfetti(self)
        end)
        f:SetScript("OnHide", function(self) self:Hide() end)   -- leaving the tab ends it
        panel.confetti = f
    end
    f:SetFrameLevel(panel:GetFrameLevel() + Celebrate.CONFETTI_LEVEL)
    f.time = 0
    for _, bit in ipairs(f.bits) do dress(bit) end
    placeConfetti(f)
    f:Show()
end

---------------------------------------------------------------------------
-- Bouncing cards
---------------------------------------------------------------------------
-- The Mac's numbers, scaled to WoW's 600-wide table from the Mac's 1050.
local SCALE = 0.6
local GRAVITY = 980 * SCALE
local ELASTICITY = 0.85
local SIDE_SPEED = 240 * SCALE
local UP_SLOW, UP_FAST = 120 * SCALE, 360 * SCALE
local SPAWN_EVERY = 0.9
local MAX_ACTIVE = 12
local MAX_LIFE = 15
-- A long trail: faded copies where the card was a moment ago (WoW only). Leah, 2026-11-30:
-- nine copies 0.06 s apart. Leah, 2026-12-01: twice as long and twice as smooth, so 36
-- copies 0.03 s apart (about a second of trail), fading from half to nearly clear.
local TRAIL_COPIES = 36
local TRAIL_STEP = 0.03
local TRAIL_ALPHA = {}   -- nearest first
for k = 1, TRAIL_COPIES do TRAIL_ALPHA[k] = 0.5 * (0.04 / 0.5) ^ ((k - 1) / (TRAIL_COPIES - 1)) end
Celebrate.TRAIL_ALPHA, Celebrate.TRAIL_STEP = TRAIL_ALPHA, TRAIL_STEP

local function hideSlot(slot)
    slot.busy = false
    for _, w in ipairs(slot.widgets) do w:Hide() end
end

local function stopCascade(f)
    for _, slot in ipairs(f.slots) do hideSlot(slot) end
    f.queue, f.active = {}, {}
    f:Hide()
end

-- widgets[1] is the card; the rest are its trail, drawn underneath.
local function makeSlot(f, n)
    local slot = f.slots[n]
    if slot then return slot end
    slot = { widgets = {} }
    local copies = #TRAIL_ALPHA + 1
    -- The same levels for every bouncing card: all the cards above all the trails, nearer
    -- copies above farther ones. (A level band per card would climb past the win box,
    -- banners and Options with a trail this long.) A card's inner frame takes one more.
    local base = f:GetFrameLevel()
    for k = 1, copies do
        local w = ns.PlayingCard.create(f, f.cw, f.ch)
        w:EnableMouse(false)
        w:SetFrameLevel(base + (copies - k) * 2 + 1)
        w:SetAlpha(TRAIL_ALPHA[k - 1] or 1)
        w:Hide()
        slot.widgets[k] = w
    end
    f.slots[n] = slot
    return slot
end

local function put(f, w, x, y)
    w:ClearAllPoints()
    w:SetPoint("CENTER", f, "TOPLEFT", x, -y)
end

local function spawn(f)
    local free
    for n = 1, MAX_ACTIVE do
        if not (f.slots[n] and f.slots[n].busy) then free = n break end
    end
    if not free then return false end
    local nextCard = table.remove(f.queue, 1)
    local slot = makeSlot(f, free)
    slot.busy = true
    for _, w in ipairs(slot.widgets) do
        w:SetCard(nextCard.card)
        w:Hide()
    end
    f.active[#f.active + 1] = {
        slot = slot, x = nextCard.x, y = nextCard.y,
        vx = between(-SIDE_SPEED, SIDE_SPEED), vy = -between(UP_SLOW, UP_FAST),
        age = 0, trail = {}, sampled = 0,
    }
    return true
end

local function step(f, elapsed)
    local dt = math.min(elapsed, 1 / 30)
    f.sinceSpawn = f.sinceSpawn + dt
    if f.queue[1] and f.sinceSpawn > SPAWN_EVERY and spawn(f) then f.sinceSpawn = 0 end
    local floor = f.tall - f.ch / 2
    local keep = {}
    for _, c in ipairs(f.active) do
        if c.age - c.sampled >= TRAIL_STEP then
            c.sampled = c.age
            table.insert(c.trail, 1, { c.x, c.y })
            c.trail[#TRAIL_ALPHA + 1] = nil
        end
        c.x = c.x + c.vx * dt
        c.y = c.y + c.vy * dt
        c.vy = c.vy + GRAVITY * dt
        c.age = c.age + dt
        if c.y >= floor then
            c.y = floor
            c.vy = -math.abs(c.vy) * ELASTICITY
            c.vx = c.vx * 0.97
        end
        if c.x <= -f.cw or c.x >= f.wide + f.cw or c.age >= MAX_LIFE then
            hideSlot(c.slot)
        else
            keep[#keep + 1] = c
            put(f, c.slot.widgets[1], c.x, c.y)
            c.slot.widgets[1]:Show()
            for k, at in ipairs(c.trail) do
                put(f, c.slot.widgets[k + 1], at[1], at[2])
                c.slot.widgets[k + 1]:Show()
            end
        end
    end
    f.active = keep
    if not f.queue[1] and not keep[1] then stopCascade(f) end
end

-- The foundations' cards leap off one by one, King first. `piles` has one entry for each
-- foundation: { x, y (its middle, from the panel's top left), cards (Ace first) }.
function Celebrate.cascade(panel, cw, ch, piles)
    local f = panel.cascade
    if not f then
        f = CreateFrame("Frame", nil, panel)
        f:SetAllPoints()
        f:SetClipsChildren(true)   -- cards leave at the window's edges
        f:SetFrameLevel(panel:GetFrameLevel() + Celebrate.CASCADE_LEVEL)
        f.cw, f.ch, f.slots = cw, ch, {}
        f:SetScript("OnUpdate", step)
        f:SetScript("OnHide", stopCascade)
        panel.cascade = f
    end
    stopCascade(f)
    f.wide, f.tall = panel:GetWidth() or 600, panel:GetHeight() or 430
    for _, pile in ipairs(piles) do
        for k = #pile.cards, 1, -1 do
            local c = pile.cards[k]
            f.queue[#f.queue + 1] = { card = { suit = c.suit, rank = c.rank, up = true }, x = pile.x, y = pile.y }
        end
    end
    f.sinceSpawn = 0
    f:Show()
end

-- Ends the bouncing cards and any confetti (a new deal, an undo).
function Celebrate.stop(panel)
    if panel.cascade then stopCascade(panel.cascade) end
    if panel.confetti then panel.confetti:Hide() end
end

---------------------------------------------------------------------------
-- The pulsing title and the gold glow
---------------------------------------------------------------------------
-- Grows and shrinks over and over (`loop`), or just once.
function Celebrate.pulse(text, scale, loop)
    local g = text.winPulse
    if not g then
        g = text:CreateAnimationGroup()
        local grow = g:CreateAnimation("Scale")
        grow:SetScale(scale, scale)
        grow:SetSmoothing("IN_OUT")
        grow:SetOrder(1)
        if loop then
            grow:SetDuration(0.6)
            g:SetLooping("BOUNCE")
        else
            grow:SetDuration(0.2)
            local shrink = g:CreateAnimation("Scale")
            shrink:SetScale(1 / scale, 1 / scale)
            shrink:SetDuration(0.25)
            shrink:SetSmoothing("IN_OUT")
            shrink:SetOrder(2)
        end
        text.winPulse = g
    end
    g:Stop()
    g:Play()
end

function Celebrate.stopPulse(text)
    if text.winPulse then text.winPulse:Stop() end
end

-- A soft gold light around a box (the Mac's gold shadow). The picture is a rounded box's
-- glow, drawn 16 past each edge in eight pieces so it fits any size.
local OUT = 16
function Celebrate.glow(box, on)
    local pieces = box.winGlow
    if not pieces then
        if not on then return end
        pieces = {}
        local function piece(l, r, t, b)
            local tx = box:CreateTexture(nil, "BACKGROUND", nil, -8)
            tx:SetTexture(MEDIA .. "box_glow.tga")
            tx:SetTexCoord(l, r, t, b)
            tx:SetVertexColor(1, 0.84, 0, 0.8)
            pieces[#pieces + 1] = tx
            return tx
        end
        local tl, tr = piece(0, 0.5, 0, 0.5), piece(0.5, 1, 0, 0.5)
        local bl, br = piece(0, 0.5, 0.5, 1), piece(0.5, 1, 0.5, 1)
        for _, c in ipairs({ tl, tr, bl, br }) do c:SetSize(OUT * 2, OUT * 2) end
        tl:SetPoint("TOPLEFT", box, "TOPLEFT", -OUT, OUT)
        tr:SetPoint("TOPRIGHT", box, "TOPRIGHT", OUT, OUT)
        bl:SetPoint("BOTTOMLEFT", box, "BOTTOMLEFT", -OUT, -OUT)
        br:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", OUT, -OUT)
        local function edge(t, a, aPoint, b, bPoint)
            t:SetPoint("TOPLEFT", a, aPoint)
            t:SetPoint("BOTTOMRIGHT", b, bPoint)
        end
        edge(piece(0.45, 0.55, 0, 0.5), tl, "TOPRIGHT", tr, "BOTTOMLEFT")
        edge(piece(0.45, 0.55, 0.5, 1), bl, "TOPRIGHT", br, "BOTTOMLEFT")
        edge(piece(0, 0.5, 0.45, 0.55), tl, "BOTTOMLEFT", bl, "TOPRIGHT")
        edge(piece(0.5, 1, 0.45, 0.55), tr, "BOTTOMLEFT", br, "TOPRIGHT")
        box.winGlow = pieces
    end
    for _, t in ipairs(pieces) do t:SetShown(on) end
end

-- Solitaire's and Beecell's "You Win!" box: gold glow, and its title pulses while it's up.
function Celebrate.winBox(box)
    box:SetFrameLevel(box:GetParent():GetFrameLevel() + Celebrate.BOX_LEVEL)
    Celebrate.glow(box, true)
    box:SetScript("OnShow", function() Celebrate.pulse(box.title, 1.06, true) end)
    box:SetScript("OnHide", function() Celebrate.stopPulse(box.title) end)
end
