-- Feature 21: Custom Card Colors and the Themes tab's hero preview (Leah, 2026-12-01).
-- Run from wow/:  luajit tests/smoke_cardcolors.lua
package.path = "tests/?.lua;" .. package.path
local W = require("fakewow")
W.install()
math.randomseed(21)

local ns = W.loadAddon()
W.fire("ADDON_LOADED", "Honeycomb")
W.fire("PLAYER_ENTERING_WORLD", true, false)
local L, UI, Profile, OP, CC = ns.L, ns.UI, ns.Profile, ns.OptionsPanel, ns.CardColors
local checks = 0
local function check(cond, msg)
    checks = checks + 1
    if not cond then error(msg, 2) end
end
local function near(c, r, g, b)
    return c and math.abs(c[1] - r) < 0.002 and math.abs(c[2] - g) < 0.002 and math.abs(c[3] - b) < 0.002
end
local s = Profile.settings()
if not (_G.HoneycombFrame and _G.HoneycombFrame:IsShown()) then ns.toggle() end
local T = UI._test
local P = OP._test
local CREAM = { 250 / 255, 240 / 255, 214 / 255 }
local DARK = { 20 / 255, 20 / 255, 20 / 255 }

-- The colour picker (Retail style): `nextColor` is what it "picks".
local picked, nextColor = nil, { 0.2, 0.6, 0.9 }
ColorPickerFrame = W.make("Frame")
ColorPickerFrame:Hide()
ColorPickerFrame.SetupColorPickerAndShow = function(self, info)
    picked = info
    self.swatchFunc, self.cancelFunc = info.swatchFunc, info.cancelFunc
    self:Show()
end
ColorPickerFrame.GetColorRGB = function() return nextColor[1], nextColor[2], nextColor[3] end
local function click(cb)   -- ticks or unticks a check box, as a click does
    cb:SetChecked(not cb:GetChecked())
    cb:GetScript("OnClick")(cb)
end
local function row(key)
    for _, r in ipairs(P.colorRows) do if r.key == key then return r end end
end
-- Picks colour `c` for card colour `key` with its swatch on the Themes tab.
local function pickColor(key, c)
    ns.Games.select("themes")
    row(key):GetScript("OnClick")()
    nextColor = c
    picked.swatchFunc()
end

---------------------------------------------------------------------------
-- Defaults: today's cream look
---------------------------------------------------------------------------
check(type(s.cardColors) == "table" and next(s.cardColors) == nil, "nothing saved at first")
check(CC.isDefault() and near(CC.get("background"), CREAM[1], CREAM[2], CREAM[3]), "Card Background starts at cream")
check(near(CC.get("outline"), DARK[1], DARK[2], DARK[3]) and near(CC.get("blackSuit"), 0.1, 0.1, 0.1)
      and near(CC.get("redSuit"), 0.8, 0.1, 0.1) and near(CC.get("hint"), 1, 0.843, 0),
      "outline, suit text and hint start at today's colours")
check(#CC.LIST == 5, "five colours: no Top Bar Buttons on WoW")
local hand = T.playerCards[1]
local opp = T.opponentCards[1]
check(hand.face:GetTexture() == ns.CardView.MEDIA .. "card_mask.tga" and near(hand.face._vertex, CREAM[1], CREAM[2], CREAM[3]),
      "a Honeycomb card's body is the plain card shape in cream")
check(hand.edge:GetTexture() == ns.CardView.MEDIA .. "card_edge.tga" and near(hand.edge._vertex, DARK[1], DARK[2], DARK[3]),
      "its thin edge is drawn in the outline colour")
local face = ns.CardView.create(UIParent, 72, 102)
local data = { stats = { 5, 6, 7, 8 }, stars = 2, suit = "H" }
face:SetCard(data, ns.Board.PLAYER, true)
check(face.face:IsShown() and face.edge:IsShown() and face.back:IsShown(),
      "a face-down card keeps its body and edge under the back (the back's see-through parts show it)")
face:SetCard(data, ns.Board.PLAYER, false)
check(face.face:IsShown() and not face.back:IsShown(), "face up: the body, no back")

---------------------------------------------------------------------------
-- The Themes tab: the hero and the Card Colors rows
---------------------------------------------------------------------------
ns.Games.select("themes")
local hero = P.hero()
check(hero.frame:IsShown() and hero.ace:IsShown() and hero.seven:IsShown() and hero.back:IsShown()
      and hero.honeycomb:IsShown(), "the hero shows its four cards")
check(hero.ace.card.rank == 1 and hero.ace.card.suit == "S" and hero.seven.card.suit == "H"
      and not hero.back.card.up and hero.honeycomb.data.suit == "D", "a black Ace, a red 7, a face-down card, a Honeycomb card")
check(hero.back.hintRing:IsShown(), "the face-down card wears the hint ring")
for k, item in ipairs(CC.LIST) do
    local r = P.colorRows[k]
    check(r.key == item.key and r.text:GetText() == L[item.label], item.key .. ": a row with the app's name")
end
check(near(row("background").fill._color, CREAM[1], CREAM[2], CREAM[3]), "the Card Background swatch shows cream")
check(L.cardColorsLabel == "Card Colors:" and L.resetCardColors == "Reset Card Colors", "English labels")

---------------------------------------------------------------------------
-- Picking colours: saved and shown everywhere at once
---------------------------------------------------------------------------
pickColor("background", { 1, 0.37, 0.9 })
check(near(s.cardColors.background, 1, 0.37, 0.9), "Card Background saved straight away")
check(near(hand.face._vertex, 1, 0.37, 0.9) and near(opp.face._vertex, 1, 0.37, 0.9),
      "every Honeycomb card's body changes, face down too")
check(near(hero.ace.face._vertex, 1, 0.37, 0.9) and near(hero.back.face._vertex, 1, 0.37, 0.9),
      "the hero's cards change")
check(near(row("background").fill._color, 1, 0.37, 0.9), "the swatch shows the new colour")
local sol = ns.SolitairePanel._test.cards
local anySol
for _, w in pairs(sol) do anySol = w break end
check(anySol and near(anySol.face._vertex, 1, 0.37, 0.9), "Solitaire's cards change too")
check(near(ns.PlayingCard.create(UIParent, 66, 93).face._vertex, 1, 0.37, 0.9), "new cards are made in it")
-- Cancel in the picker puts it back.
row("background"):GetScript("OnClick")()
nextColor = { 0, 0, 1 }
picked.swatchFunc()
check(near(hand.face._vertex, 0, 0, 1), "the picker shows colours as they change")
picked.cancelFunc()
check(near(s.cardColors.background, 1, 0.37, 0.9) and near(hand.face._vertex, 1, 0.37, 0.9), "Cancel puts the colour back")

pickColor("outline", { 0, 0, 1 })
check(near(hand.edge._vertex, 0, 0, 1) and near(hero.seven.edge._vertex, 0, 0, 1), "Card Outline: every edge")

-- Suit text: playing cards' suits and ranks, and Honeycomb's owner colours (like the Mac).
local seven = ns.PlayingCard.create(UIParent, 66, 93)
seven:SetCard({ id = 20, suit = "H", rank = 7, up = true })
local spade = ns.PlayingCard.create(UIParent, 66, 93)
spade:SetCard({ id = 1, suit = "S", rank = 1, up = true })
local mine = ns.CardView.create(UIParent, 72, 102)
mine:SetCard(data, ns.Board.PLAYER, false)
local theirs = ns.CardView.create(UIParent, 72, 102)
theirs:SetCard(data, ns.Board.OPPONENT, false, 1)
mine:HighlightStats({ 2 })   -- Honey Mode: a gold number
pickColor("redSuit", { 0.2, 0.8, 0.2 })
check(near(seven.pips[1]._vertex, 0.2, 0.8, 0.2) and near(seven.rankTL._textColor, 0.2, 0.8, 0.2),
      "Red Suit Text: a red card's pips and corner")
check(near(hero.seven.pips[1]._vertex, 0.2, 0.8, 0.2), "the hero's red 7 changes")
check(near(theirs.suit._vertex, 0.2, 0.8, 0.2) and near(theirs.nums[1]._textColor, 0.2, 0.8, 0.2)
      and near(theirs.modText._textColor, 0.2, 0.8, 0.2), "the opponent's Honeycomb cards: suit, numbers and badge")
check(near(spade.ace._vertex, 0.1, 0.1, 0.1), "black cards keep their colour")
local hidden = ns.PlayingCard.create(UIParent, 66, 93)
hidden:SetCard({ id = 21, suit = "D", rank = 2, up = true })
hidden:Hide()
pickColor("redSuit", { 0.25, 0.8, 0.2 })
check(not hidden:IsShown() and near(hidden.pips[1]._vertex, 0.25, 0.8, 0.2), "a hidden card is recoloured but stays hidden")
pickColor("redSuit", { 0.2, 0.8, 0.2 })
pickColor("blackSuit", { 0.3, 0.2, 0.6 })
check(near(spade.ace._vertex, 0.3, 0.2, 0.6) and near(mine.suit._vertex, 0.3, 0.2, 0.6)
      and near(mine.nums[1]._textColor, 0.3, 0.2, 0.6), "Black Suit Text: black cards and your Honeycomb cards")
check(near(mine.nums[2]._textColor, 1, 0.85, 0), "Honey Mode's gold number stays gold")
check(near(hero.honeycomb.nums[1]._textColor, 0.3, 0.2, 0.6), "the hero's Honeycomb card is yours")
local bank = ns.CardView.create(UIParent, 72, 102)
bank:SetCard(data, ns.CardView.NATURAL, false)
check(near(bank.suit._vertex, 0.2, 0.8, 0.2), "Card Bank cards use their suit's colour")

-- Hint Highlight: every hint ring and Hierarchy/Frenzy's border; stealing stays yellow.
pickColor("hint", { 0, 1, 1 })
check(near(seven.hintRing._vertex, 0, 1, 1) and near(hero.back.hintRing._vertex, 0, 1, 1), "playing cards' hint ring")
check(near(T.cells[1].hintRing._vertex, 0, 1, 1), "Honeycomb's board hint")
local slot
for _, sl in pairs(ns.SolitairePanel._test.slots) do slot = sl break end
check(slot and near(slot.glow._vertex, 0, 1, 1), "Solitaire's empty-pile hint")
mine:SetRequired(true)
check(near(mine.thickRing._vertex, 0, 1, 1), "Hierarchy/Frenzy's border follows Hint Highlight")
mine:SetRequired(true, true)
check(near(mine.thickRing._vertex, 1, 0.85, 0), "a card you can steal stays yellow, like the Mac")
mine:SetRequired(true)
pickColor("hint", { 1, 0, 1 })
check(near(mine.thickRing._vertex, 1, 0, 1), "a border showing changes at once")

---------------------------------------------------------------------------
-- Saved, broken saves, and Reset
---------------------------------------------------------------------------
check(not CC.isDefault(), "not at the defaults now")
s.cardColors.outline = "oops"
s.cardColors.redSuit = { 2, -1, "x" }
check(near(CC.get("outline"), DARK[1], DARK[2], DARK[3]) and near(CC.get("redSuit"), 0.8, 0.1, 0.1),
      "a broken saved colour falls back to its default")
s.cardColors.redSuit = { 2, -1, 0.5 }
check(near(CC.get("redSuit"), 1, 0, 0.5), "colours are kept between 0 and 1")
s.cardColors = "bad"
ns.Profile.load()
check(type(Profile.settings().cardColors) == "table" and next(Profile.settings().cardColors) == nil,
      "a broken save becomes an empty table")
s = Profile.settings()
pickColor("background", { 0.5, 0.5, 0.5 })
ns.Games.select("themes")
P.resetColors():GetScript("OnClick")()
check(ns.Confirm.isShown("HONEYCOMB_RESET_CARD_COLORS"), "Reset asks first, like the Mac")
ns.Confirm.cancel()
check(near(CC.get("background"), 0.5, 0.5, 0.5), "Cancel keeps the colours")
P.resetColors():GetScript("OnClick")()
ns.Confirm.accept("HONEYCOMB_RESET_CARD_COLORS")
check(CC.isDefault() and next(s.cardColors) == nil, "Reset goes back to cream and today's colours")
check(near(hand.face._vertex, CREAM[1], CREAM[2], CREAM[3]) and near(row("background").fill._color, CREAM[1], CREAM[2], CREAM[3])
      and near(seven.hintRing._vertex, 1, 0.843, 0), "the cards and swatches show it")

---------------------------------------------------------------------------
-- Code review 7: Reset with the picker open, Cancel on a default colour, creature size
---------------------------------------------------------------------------
-- #1: Reset closes our colour picker, so its Cancel or Okay can't bring a colour back.
pickColor("background", { 1, 0.37, 0.9 })
check(ColorPickerFrame:IsShown(), "the picker is still open")
P.resetColors():GetScript("OnClick")()
check(ColorPickerFrame:IsShown(), "only asking: the picker stays")
ns.Confirm.accept("HONEYCOMB_RESET_CARD_COLORS")
check(not ColorPickerFrame:IsShown() and CC.isDefault(), "Reset closes the picker")
-- Another addon's picker is left alone.
pickColor("background", { 1, 0.37, 0.9 })
ColorPickerFrame.swatchFunc = function() end
P.resetColors():GetScript("OnClick")()
ns.Confirm.accept("HONEYCOMB_RESET_CARD_COLORS")
check(ColorPickerFrame:IsShown(), "another addon's picker stays open")
ColorPickerFrame:Hide()
-- #4: a colour at its default isn't saved (Cancel, or picking the default again).
row("hint"):GetScript("OnClick")()
picked.cancelFunc()
check(s.cardColors.hint == nil, "Cancel on a default colour saves nothing")
pickColor("background", { 0.5, 0.5, 0.5 })
pickColor("background", { CREAM[1], CREAM[2], CREAM[3] })
check(s.cardColors.background == nil, "picking the default again saves nothing")
ColorPickerFrame:Hide()
-- #3: a creature's window is sized from the card, even when WoW can't tell the width of the
-- card's inner frame yet (the card isn't placed).
local unplaced = ns.PlayingCard.create(UIParent, 200, 280)
unplaced.body.GetWidth = function() return 0 end
ns.CreatureBack.ensure(unplaced)
local model = ns.CreatureBack._test.model(unplaced).model
-- The fake keeps the last anchor: SetPoint("BOTTOMRIGHT", -inset, inset).
check(model._point and model._point.rel == -18 and model._point.relPoint == 18,
      "the creature sits inside the window (9% of the card's width in)")

---------------------------------------------------------------------------
-- The hero follows the rest of the Themes tab
---------------------------------------------------------------------------
ns.Games.select("themes")
OP.pickPicture("marble")
check(hero.set[1]:IsShown() and not hero.color:IsShown(), "a picture covers the hero's table")
OP.pickPicture("none")
check(hero.color:IsShown() and not hero.set[1]:IsShown(), "None: the hero shows the colour")
OP.pickPicture("transparent")
check(hero.checker[1]:IsShown() and not hero.vignette:IsShown(), "Transparent: a checkerboard, no vignette")
OP.pickPicture("none")
check(hero.vignette:IsShown() == (s.feltVignette and true or false), "the vignette as set")
click(P.vignetteBox)
check(not s.feltVignette and not hero.vignette:IsShown(), "Felt Vignette off: gone from the hero")
click(P.vignetteBox)
check(s.feltVignette and hero.vignette:IsShown(), "and back")
local beeBox
for _, cb in ipairs(P.boxes) do if cb.key == "hideBee" then beeBox = cb end end
click(beeBox)
check(s.hideBee and not hero.bee:IsShown(), "Hide the Bee hides the hero's bee")
click(beeBox)
check(not s.hideBee and hero.bee:IsShown(), "and shows it again")
OP.pickBack("moogle")
check(hero.back.back:GetTexture() == ns.CardView.MEDIA .. "card_back_moogle.tga", "the hero shows the Card Back")
OP.pickBack("rainbow")
OP.pickFont("morpheus")
check(hero.ace.rankTL:GetFont() == "Fonts\\MORPHEUS.TTF" and hero.ace.rankTL:IsShown(), "the hero's corners in the Card Font")
OP.pickFont("friz")

W.checkCalls()   -- no new unmodelled WoW calls (review 2, #9)
print(("Card Colors tests passed (%d checks)"):format(checks))
print("CARD COLORS SMOKE TEST PASSED")
