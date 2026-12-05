-- Window zoom (roadmap feature 11): the corner grip, its limits, the "120%" label, the
-- remembered size and place, Reset Size, the side windows following, and dragged cards
-- matching the zoom. Run from wow/:  luajit tests/smoke_zoom.lua
package.path = "tests/?.lua;" .. package.path
local W = require("fakewow")
W.install()
math.randomseed(53)

local ns = W.loadAddon()
W.fire("ADDON_LOADED", "Honeycomb")
local Zoom, UI = ns.Zoom, ns.UI
local checks = 0
local function check(cond, msg)
    checks = checks + 1
    if not cond then error(msg, 2) end
end
local function near(a, b) return a and b and math.abs(a - b) < 0.01 end

UIParent:SetScale(0.8)   -- a UI scale below 1, so pixels and UI units differ
SlashCmdList.HONEYCOMB("")
local frame = UI.getFrame()
local grip, label = Zoom._test.grip(), Zoom._test.label()
check(frame:IsShown(), "the window opens")
check(grip and grip:IsShown(), "the window has a corner grip")
check(near(frame:GetScale(), 1), "normal size at first")
check(frame._point.point == "CENTER", "in the middle at first (nothing saved)")
check(not label:IsShown(), "no percentage until you drag")

-- The drag maths: the grip follows the mouse along the line it started on.
check(near(Zoom.fromDrag(1, 100, 50, 120, 60), 1.2), "20% further along the line is 120%")
check(near(Zoom.fromDrag(1.3, 100, 50, 100, 50), 1.3), "not moving keeps the zoom")

-- Window corners in screen pixels (what GetCursorPosition gives).
local eff = UIParent:GetEffectiveScale()
local function corners()
    local s = frame:GetScale()
    local left, top = frame:GetLeft() * s, frame:GetTop() * s   -- UIParent units
    return left * eff, top * eff, left, top
end
local leftPx, topPx, left0, top0 = corners()
local W0, H0 = frame:GetWidth(), frame:GetHeight()
local startX, startY = leftPx + W0 * eff - 4, topPx - H0 * eff + 4   -- on the grip

local function dragTo(f)   -- moves the cursor to f times the starting reach, one frame
    W.cursor[1] = leftPx + f * (startX - leftPx)
    W.cursor[2] = topPx - f * (topPx - startY)
    W.advance(1 / 60)
end

-- Drag the grip out to 120%.
W.cursor[1], W.cursor[2] = startX, startY
grip._scripts.OnMouseDown(grip, "LeftButton")
check(Zoom.isDragging() and label:IsShown(), "dragging shows the percentage")
check(label:GetText() == "100%", "it starts at 100%")
dragTo(1.2)
check(near(frame:GetScale(), 1.2), "dragging out grows the window: " .. frame:GetScale())
check(label:GetText() == "120%", "the label says 120%: " .. tostring(label:GetText()))
local _, _, l1, t1 = corners()
check(near(l1, left0) and near(t1, top0), "the top-left corner stays still")
grip._scripts.OnMouseUp(grip)
check(not Zoom.isDragging() and not label:IsShown(), "letting go hides the percentage")
check(near(HoneycombDB.zoom, 1.2), "the size is saved")
check(HoneycombDB.windowPos and near(HoneycombDB.windowPos.left, left0)
      and near(HoneycombDB.windowPos.top, top0), "the place is saved")

-- Limits: never past 250% (on a screen big enough for it), never under 50%.
UIParent._width, UIParent._height = 2000, 1400
leftPx, topPx = corners()
startX, startY = leftPx + W0 * 1.2 * eff - 4, topPx - H0 * 1.2 * eff + 4
W.cursor[1], W.cursor[2] = startX, startY
grip._scripts.OnMouseDown(grip, "LeftButton")
dragTo(5)
check(near(frame:GetScale(), 2.5), "stops at 250%: " .. frame:GetScale())
check(label:GetText() == "250%", "label 250%")
dragTo(0.05)
check(near(frame:GetScale(), 0.5), "stops at 50%: " .. frame:GetScale())
-- The mouse button comes up without OnMouseUp: the drag still ends.
W.mouseDown = false
W.advance(1 / 60)
W.mouseDown = true
check(not Zoom.isDragging(), "button up ends the drag even without OnMouseUp")
check(near(HoneycombDB.zoom, 0.5), "50% saved")

-- A screen too small for 250%: the limit is what fits.
UIParent._width, UIParent._height = 1024, 600
check(near(Zoom.clamp(2.5), 600 / (H0 + 32)), "the limit keeps the window and its tabs on screen")
UIParent._height = 768

-- Manage Decks and Statistics follow the zoom, each kept small enough to fit.
Zoom.set(1.5)
ns.StatsWindow.open()
local stats = _G.HoneycombStatsFrame
check(near(stats:GetScale(), math.min(1.5, 768 / stats:GetHeight(), 1024 / stats:GetWidth())),
      "Statistics zooms too, as far as fits: " .. stats:GetScale())
ns.DecksWindow.open()
local decks = _G.HoneycombDecksFrame
check(near(decks:GetScale(), math.min(1.5, 768 / decks:GetHeight(), 1024 / decks:GetWidth())),
      "Manage Decks zooms too, as far as fits: " .. decks:GetScale())
Zoom.set(1.1)
check(near(stats:GetScale(), 1.1) and near(decks:GetScale(), 1.1), "and follows a new zoom")
decks:Hide()
stats:Hide()

-- Moving the window saves its new place (our own save, not WoW's layout cache).
frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 50, 600)
frame._scripts.OnDragStop(frame)
check(near(HoneycombDB.windowPos.left, 50 * 1.1) and near(HoneycombDB.windowPos.top, 600 * 1.1),
      "a moved window's place is saved")

-- Hiding the window mid-drag (Escape, combat) ends the drag.
grip._scripts.OnMouseDown(grip, "LeftButton")
frame:Hide()
check(not Zoom.isDragging() and not label:IsShown(), "hiding the window ends the drag")
frame:Show()

-- Dragged Solitaire and Beecell cards are drawn at the window's zoom.
Zoom.set(1.25)
ns.Games.select("solitaire")
W.advance(12)   -- its welcome banners pass (a click would only dismiss them)
do
    local P = ns.SolitairePanel._test
    local g = P.game()
    local col = g.state.tableau[7]
    local w = P.cards[col[#col].id]
    P.onDragStart(w)
    check(P.ghost[1]:IsShown(), "Solitaire: dragging shows a ghost card")
    check(near(P.ghost[1]:GetEffectiveScale(), w:GetEffectiveScale()),
          "Solitaire: the ghost is the size of the cards on screen")
    P.onDragStop()
end
ns.Games.select("beecell")
W.advance(12)
do
    local P = ns.BeecellPanel._test
    local g = P.game()
    local col = g.state.tableau[1]
    local w = P.cards[col[#col].id]
    P.onDragStart(w)
    check(P.ghost[1]:IsShown(), "Beecell: dragging shows a ghost card")
    check(near(P.ghost[1]:GetEffectiveScale(), w:GetEffectiveScale()),
          "Beecell: the ghost is the size of the cards on screen")
    P.onDragStop()
end
ns.Games.select("honeycomb")

-- Reset Size on the Settings tab: normal size and the middle, right away.
ns.StatsWindow.open()
ns.Games.select("settings")
local reset = ns.OptionsPanel._test.resetSize
check(reset and reset:GetText() == ns.L.resetSize, "Options has Reset Size")
reset._scripts.OnClick(reset)
check(near(frame:GetScale(), 1) and frame._point.point == "CENTER", "Reset Size: normal size, in the middle")
check(HoneycombDB.zoom == nil and HoneycombDB.windowPos == nil, "Reset Size forgets the saved size and place")
check(near(stats:GetScale(), 1), "Reset Size resets Statistics too")
check(ns.Games.currentKey() == "settings", "the Settings tab stays on screen")
ns.Games.select("honeycomb")
stats:Hide()

-- Next login: the window comes back at its saved size and place; bad saves are ignored.
do
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetSize(W0, H0)
    HoneycombDB.zoom, HoneycombDB.windowPos = 1.2, { left = 100, top = 700 }
    Zoom.attach(f)
    check(near(f:GetScale(), 1.2), "the saved size comes back")
    check(near(f:GetLeft() * 1.2, 100) and near(f:GetTop() * 1.2, 700), "the saved place comes back")
    local g2 = CreateFrame("Frame", nil, UIParent)
    g2:SetSize(W0, H0)
    HoneycombDB.zoom, HoneycombDB.windowPos = 9, { left = "x" }
    Zoom.attach(g2)
    check(near(g2:GetScale(), math.min(2.5, 1024 / W0, 768 / (H0 + 32))),
          "a saved size out of range is kept to what fits the screen: " .. g2:GetScale())
    check(g2._point.point == "CENTER", "a broken saved place opens in the middle")
end

print("Zoom tests passed (" .. checks .. " checks)")
W.checkCalls()   -- no new unmodelled WoW calls (review 2, #9)
print("ZOOM SMOKE TEST PASSED")
