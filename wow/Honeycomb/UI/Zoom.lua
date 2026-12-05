-- Window zoom (roadmap feature 11): a grip in the window's bottom-right corner zooms the
-- whole window, so cards, text, buttons and felt grow or shrink together and the layout
-- stays the same. Leah's choices (2026-11-26): the top-left corner stays still while the
-- grip follows the mouse; a small "120%" shows by the grip while dragging; the size and
-- the window's place are remembered (HoneycombDB.zoom, HoneycombDB.windowPos); Options'
-- Reset Size works at once and puts the window back in the middle at normal size.
-- Manage Decks and Statistics follow the same zoom (Options and Rules sit inside the
-- window, so they zoom with it anyway).
local _, ns = ...

local Zoom = { MIN = 0.5, MAX = 2.5, windows = {} }
ns.Zoom = Zoom

local GRIP_TEX = "Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-"
local TABS_H = 32   -- the game tabs hang below the window's bottom edge

local main          -- the Honeycomb window
local grip, label
local drag          -- while dragging the grip: where it started

-- The biggest zoom at which a w x h window still fits on screen (UIParent units), never
-- past MAX. Nil sizes (unknown) don't limit it.
function Zoom.fitFor(w, h)
    local best = Zoom.MAX
    local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
    if sw and w and w > 0 then best = math.min(best, sw / w) end
    if sh and h and h > 0 then best = math.min(best, sh / h) end
    return math.max(Zoom.MIN, best)
end

-- z kept between half size and the most that fits the main window on screen.
function Zoom.clamp(z)
    z = tonumber(z) or 1
    local top = Zoom.MAX
    if main then
        local w, h = main:GetWidth(), main:GetHeight()
        top = Zoom.fitFor(w, h and (h + TABS_H))
    end
    return math.max(Zoom.MIN, math.min(top, z))
end

-- The saved zoom (1 = normal size).
function Zoom.get()
    return Zoom.clamp(HoneycombDB and HoneycombDB.zoom or 1)
end

-- The new zoom while dragging: the cursor's offset from the window's top-left now (dx, dy)
-- against when the drag started (sx, sy), measured along the line it started on, so the
-- grip follows the mouse and the window doesn't jump when you first grab it.
function Zoom.fromDrag(z0, sx, sy, dx, dy)
    local len2 = sx * sx + sy * sy
    if len2 <= 0 then return z0 end
    return z0 * (dx * sx + dy * sy) / len2
end

-- Sets frame f's zoom, keeping one of its points still on screen ("TOPLEFT" or "CENTER").
local function rescale(f, z, keep)
    local old = f:GetScale() or 1
    if keep == "CENTER" then
        local cx, cy = f:GetCenter()
        f:SetScale(z)
        if cx and cy then
            f:ClearAllPoints()
            f:SetPoint("CENTER", UIParent, "BOTTOMLEFT", cx * old / z, cy * old / z)
        end
    else
        local left, top = f:GetLeft(), f:GetTop()
        f:SetScale(z)
        if left and top then
            f:ClearAllPoints()
            f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left * old / z, top * old / z)
        end
    end
end

-- The main window's top-left on screen (UIParent units) is saved with the zoom, so it
-- opens where it was left. Our own save, not WoW's layout cache.
local function savePlace()
    if not (main and HoneycombDB) then return end
    local left, top = main:GetLeft(), main:GetTop()
    local s = main:GetScale() or 1
    if left and top then HoneycombDB.windowPos = { left = left * s, top = top * s } end
end

-- Puts the main window at its saved zoom and place (the middle when none is saved).
local function place()
    local z = Zoom.get()
    main:SetScale(z)
    main:ClearAllPoints()
    local pos = HoneycombDB and HoneycombDB.windowPos
    if type(pos) == "table" and tonumber(pos.left) and tonumber(pos.top) then
        main:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", pos.left / z, pos.top / z)
    else
        main:SetPoint("CENTER")
    end
end

-- Manage Decks and Statistics follow the zoom, each kept small enough to fit on screen;
-- each keeps its middle still.
local function applyToWindow(f, z)
    local w, h = f:GetWidth(), f:GetHeight()
    rescale(f, math.min(z, Zoom.fitFor(w, h)), "CENTER")
end

function Zoom.track(f)
    Zoom.windows[#Zoom.windows + 1] = f
    applyToWindow(f, Zoom.get())
end

local function applyToWindows(z)
    for _, f in ipairs(Zoom.windows) do applyToWindow(f, z) end
end

-- Zoom z right now (top-left kept still), remembered.
function Zoom.set(z)
    z = Zoom.clamp(z)
    if HoneycombDB then HoneycombDB.zoom = z end
    if main then rescale(main, z, "TOPLEFT") end
    applyToWindows(z)
    savePlace()
    return z
end

-- Options' Reset Size: normal size, back in the middle of the screen.
function Zoom.reset()
    if HoneycombDB then
        HoneycombDB.zoom = nil
        HoneycombDB.windowPos = nil
    end
    if main then place() end
    applyToWindows(1)
end

local function showLabel(z)
    label:SetText(string.format("%d%%", math.floor(z * 100 + 0.5)))
end

local function onGripUpdate()
    if not drag then return end
    if not IsMouseButtonDown("LeftButton") then Zoom.stopDrag() return end
    local px, py = GetCursorPosition()
    local z = Zoom.clamp(Zoom.fromDrag(drag.z0, drag.sx, drag.sy, px - drag.left, drag.top - py))
    if HoneycombDB then HoneycombDB.zoom = z end
    main:SetScale(z)
    main:ClearAllPoints()
    main:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", drag.leftU / z, drag.topU / z)
    applyToWindows(z)
    showLabel(z)
end

function Zoom.startDrag()
    if not main then return end
    local s = main:GetScale() or 1
    local eff = UIParent:GetEffectiveScale() or 1
    local left, top = main:GetLeft() or 0, main:GetTop() or 0
    local px, py = GetCursorPosition()
    -- Window corner in screen pixels (for the cursor) and in UIParent units (for SetPoint).
    drag = { z0 = s, leftU = left * s, topU = top * s }
    drag.left, drag.top = drag.leftU * eff, drag.topU * eff
    drag.sx, drag.sy = px - drag.left, drag.top - py
    showLabel(s)
    label:Show()
    grip:SetScript("OnUpdate", onGripUpdate)
end

function Zoom.stopDrag()
    if not drag then return end
    drag = nil
    grip:SetScript("OnUpdate", nil)
    label:Hide()
    savePlace()
end

function Zoom.isDragging() return drag ~= nil end

-- Called once the main window is built: adds the grip, the "120%" label, puts the window
-- at its saved zoom and place, and saves the place whenever the window is moved.
function Zoom.attach(frame)
    main = frame
    grip = CreateFrame("Button", nil, frame)
    grip:SetSize(16, 16)
    grip:SetPoint("BOTTOMRIGHT", -3, 3)
    grip:SetFrameLevel(frame:GetFrameLevel() + 100)   -- above the games' panels; Options, Statistics and Help cover it on purpose (review 8)
    grip:SetNormalTexture(GRIP_TEX .. "Up")
    grip:SetHighlightTexture(GRIP_TEX .. "Highlight")
    grip:SetPushedTexture(GRIP_TEX .. "Down")
    grip:SetScript("OnMouseDown", function(_, button) if button == "LeftButton" then Zoom.startDrag() end end)
    grip:SetScript("OnMouseUp", Zoom.stopDrag)
    grip:SetScript("OnHide", Zoom.stopDrag)

    label = grip:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    label:SetPoint("BOTTOMRIGHT", grip, "TOPLEFT", 2, 2)
    local font, size = label:GetFont()
    if font then label:SetFont(font, size, "OUTLINE") end
    label:Hide()

    place()
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        self:SetUserPlaced(false)   -- our saved place, not WoW's layout cache
        savePlace()
    end)
end

Zoom._test = {
    grip = function() return grip end,
    label = function() return label end,
}
