-- Feature 17: Options in two tabs (Look and Settings), Card Font, background Pictures
-- (feature 16), Auto-Open / Auto-Close, and the minimap button.
-- Run from wow/:  luajit tests/smoke_options.lua
package.path = "tests/?.lua;" .. package.path
local W = require("fakewow")
W.install()
math.randomseed(71)
Minimap = W.make("Frame")
Minimap:SetSize(140, 140)
Minimap:SetPoint("CENTER", UIParent, "BOTTOMLEFT", 900, 650)
local taxi = false
UnitOnTaxi = function() return taxi end
local cozy = false
C_UnitAuras = { GetPlayerAuraBySpellID = function(id) return (cozy and id == 7353) and { spellId = id } or nil end }

local ns = W.loadAddon()
W.fire("ADDON_LOADED", "Honeycomb")
local L, UI, Profile, OP = ns.L, ns.UI, ns.Profile, ns.OptionsPanel
local checks = 0
local function check(cond, msg)
    checks = checks + 1
    if not cond then error(msg, 2) end
end
local function isOpen() return _G.HoneycombFrame and _G.HoneycombFrame:IsShown() end
local s = Profile.settings()

-- Defaults keep today's behaviour.
check(s.autoOpen and s.autoOpenFlight and not s.autoOpenCampfire and not s.autoOpenSleepingBag,
      "Auto-Open: on, flights only, by default")
check(s.autoClose and s.autoCloseCombat and not s.autoCloseFlight and not s.autoCloseCampfire
      and not s.autoCloseSleepingBag, "Auto-Close: on, combat only, by default")
check(not s.minimapButton and s.cardFont == "friz" and s.feltPicture == "talentWARRIOR",
      "no minimap button, Friz Quadrata and Warrior: Arms by default (Leah, 2026-11-27)")
check(not ns.MinimapButton._test.button(), "no minimap button made unless asked for")

SlashCmdList.HONEYCOMB("")
local P = OP._test
local function box(key)
    for _, cb in ipairs(P.boxes) do if cb.key == key then return cb end end
end

---------------------------------------------------------------------------
-- Two tabs
---------------------------------------------------------------------------
OP.open()
check(P.currentTab() == "look" and P.lookPage():IsShown() and not P.settingsPage():IsShown(),
      "Options opens on the Look tab")
check(P.tabs[1].label:GetText() == L.optionsTabLook and P.tabs[2].label:GetText() == L.optionsTabSettings,
      "the tabs say Look and Settings")
check(box("feltVignette"):GetParent() == P.lookPage() and box("hideBee"):GetParent() == P.lookPage(),
      "Felt Vignette and Hide the Bee are on the Look tab")
for _, key in ipairs({ "sound", "noStressMode", "honeyMode", "hideHintButton", "manuallyDismissBanners",
                       "minimapButton", "autoOpen", "autoOpenFlight", "autoCloseCombat" }) do
    check(box(key) and box(key):GetParent() == P.settingsPage(), key .. " is on the Settings tab")
end
P.tabs[2]:GetScript("OnClick")()
check(P.currentTab() == "settings" and P.settingsPage():IsShown() and not P.lookPage():IsShown(),
      "clicking Settings shows the Settings tab")
P.cancel:GetScript("OnClick")()
OP.open()
check(P.currentTab() == "settings", "Options reopens on the tab used last")
-- A main switch greys its choices.
box("autoOpen"):SetChecked(false)
box("autoOpen"):GetScript("OnClick")(box("autoOpen"))
check(not box("autoOpenCampfire"):IsEnabled() and box("autoCloseCombat"):IsEnabled(),
      "Auto-Open off greys its choices only")
P.cancel:GetScript("OnClick")()
check(s.autoOpen, "Cancel keeps Auto-Open on")
-- Solitaire's own options sit on the Settings tab.
ns.Games.select("solitaire")
OP.open()
local g = ns.Games.byKey.solitaire
check(g.optionsFrame and g.optionsFrame:GetParent() == P.settingsPage(), "Solitaire's options are on the Settings tab")
P.cancel:GetScript("OnClick")()
ns.Games.select("honeycomb")

---------------------------------------------------------------------------
-- Card Font
---------------------------------------------------------------------------
do
    local hc = ns.CardView.create(UIParent, 72, 102)
    hc:SetCard({ stats = { 5, 6, 7, 8 }, stars = 1, suit = "H" }, ns.Board.PLAYER, false)
    local pc = ns.PlayingCard.create(UIParent, 66, 93)
    pc:SetCard({ id = 3, suit = "H", rank = 12, up = true })
    check(hc.nums[1]:GetFont() == "Fonts\\FRIZQT__.TTF", "Honeycomb numbers: Friz Quadrata by default")
    check(not pc.cornerTL:IsShown() and pc.rankTL:IsShown(), "playing cards: text corners with Friz Quadrata")
    s.cardFont = "default"
    UI.applySettings()
    pc:SetCard({ id = 3, suit = "H", rank = 12, up = true })
    check(pc.cornerTL:IsShown() and not pc.rankTL:IsShown(), "Honeycomb Bold: the picture corners")
    OP.open()
    OP.pickFont("morpheus")
    check(P.fontDropdown().shownText == L.cardFontMorpheus and P.fontSample():GetFont() == "Fonts\\MORPHEUS.TTF",
          "Card Font: the dropdown and sample follow the pick")
    check(hc.nums[1]:GetFont() ~= "Fonts\\MORPHEUS.TTF", "the cards wait for OK")
    P.ok:GetScript("OnClick")()
    check(s.cardFont == "morpheus" and hc.nums[1]:GetFont() == "Fonts\\MORPHEUS.TTF", "OK: Honeycomb numbers in Morpheus")
    pc:SetCard({ id = 3, suit = "H", rank = 12, up = true })
    check(not pc.cornerTL:IsShown() and pc.rankTL:IsShown() and pc.rankTL:GetText() == "Q"
          and pc.rankTL:GetFont() == "Fonts\\MORPHEUS.TTF" and pc.suitTL:IsShown(),
          "playing cards: text corners in Morpheus, with the suit")
    check(pc.letterText:IsShown() and pc.letterText:GetText() == "Q" and pc.letterText:GetFont() == "Fonts\\MORPHEUS.TTF"
          and not pc.letter:IsShown(), "the Queen is Morpheus's own capital Q, not the script picture")
    pc:SetCard({ id = 4, suit = "S", rank = 5, up = true })
    check(not pc.letterText:IsShown(), "a 5 has no big letter")
    s.cardFont = "arialn"
    UI.applySettings()
    pc:SetCard({ id = 3, suit = "H", rank = 12, up = true })
    check(pc.rankTL:IsShown() and pc.rankTL:GetFont() == "Fonts\\ARIALN.TTF" and pc.letter:IsShown()
          and not pc.letterText:IsShown(), "Arial Narrow: text corners, but the script Q picture (Leah)")
    check(ns.CardFont.valid("skurri") == "friz", "Skurri is gone: a saved Skurri falls back to Friz Quadrata")
    s.cardFont = "morpheus"
    UI.applySettings()
    pc:SetCard({ id = 3, suit = "H", rank = 12, up = false })
    check(not pc.rankTL:IsShown() and not pc.rankBR:IsShown(), "face down: no corners")
    s.cardFont = "default"
    UI.applySettings()
    pc:SetCard({ id = 3, suit = "H", rank = 12, up = true })
    check(pc.cornerTL:IsShown() and not pc.rankTL:IsShown(), "back to Honeycomb Bold: picture corners again")
    check(pc.letter:IsShown() and not pc.letterText:IsShown(), "and the script Q picture again")
    s.cardFont = "friz"
    UI.applySettings()
end

---------------------------------------------------------------------------
-- Background pictures (feature 16)
---------------------------------------------------------------------------
do
    local Felt = ns.Felt
    check(#Felt.PICTURES == 14 and Felt.PICTURES[1].key == "none" and Felt.PICTURES[2].key == "transparent",
          "None, Transparent, three tiles and nine class backdrops")
    check(UI._test.feltPictures()[1]:IsShown() and not UI._test.felt():IsShown(), "Warrior: Arms shows from the start")
    OP.open()
    OP.pickPicture("marble")
    local set, color = P.picturePreview()
    check(P.pictureDropdown().shownText == L.pictureMarble and set[1]:IsShown()
          and set[1]:GetTexture() == "Interface\\FrameGeneral\\UI-Background-Marble" and not color:IsShown(),
          "Picture: the preview shows marble")
    OP.pickPicture("none")
    check(not set[1]:IsShown() and color:IsShown(), "None: the preview shows the colour")
    OP.pickPicture("talentMAGE")
    P.ok:GetScript("OnClick")()
    check(s.feltPicture == "talentMAGE", "OK saves the picture")
    check(not UI._test.felt():IsShown(), "a picture covers the felt colour")
    -- The class backdrop covers the whole table, keeping its shape.
    local pics = UI._test.feltPictures()
    local covered = 0
    for _, t in ipairs(pics) do
        if t:IsShown() then covered = covered + t:GetWidth() * t._height end
    end
    check(pics[1]:GetTexture() == "Interface\\TalentFrame\\MageFrost-TopLeft", "the Mage backdrop's pieces")
    check(math.abs(covered - 600 * 430) < 1, "its pieces exactly cover the table: " .. covered)
    -- Transparent is in the Picture list: no felt, no picture, no vignette.
    OP.open()
    OP.pickPicture("transparent")
    check(not set[1]:IsShown() and not color:IsShown(), "Transparent: the preview shows a checkerboard")
    P.ok:GetScript("OnClick")()
    check(not pics[1]:IsShown() and not UI._test.felt():IsShown() and not UI._test.vignette():IsShown(),
          "Transparent: no felt, picture or vignette")
    -- An old save with the Transparent swatch moves it to the Picture list.
    s.felt = "transparent"
    s.feltPicture = "none"
    ns.Profile.load()
    check(s.felt == "feltGreen" and s.feltPicture == "transparent", "an old Transparent swatch becomes the Transparent picture")
    s.felt, s.feltPicture = "feltGreen", "none"
    UI.applySettings()
    check(UI._test.felt():IsShown() and not pics[1]:IsShown(), "None: back to the felt colour")
end

---------------------------------------------------------------------------
-- Auto-Open and Auto-Close
---------------------------------------------------------------------------
local function closeWindow() if isOpen() then SlashCmdList.HONEYCOMB("") end end
closeWindow()
-- Flights: open on take-off (default); close on landing only if chosen.
taxi = true
W.fire("UNIT_FLAGS", "player")
check(isOpen(), "a flight opens it (default)")
taxi = false
W.fire("UNIT_FLAGS", "player")
check(isOpen(), "landing leaves it open by default")
s.autoCloseFlight = true
taxi = true
W.fire("UNIT_FLAGS", "player")
taxi = false
W.fire("UNIT_FLAGS", "player")
check(not isOpen(), "After Flight Ends: landing closes it")
s.autoOpenFlight = false
taxi = true
W.fire("UNIT_FLAGS", "player")
check(not isOpen(), "On Flight off: a flight doesn't open it")
taxi = false
W.fire("UNIT_FLAGS", "player")
s.autoOpenFlight, s.autoCloseFlight = true, false
-- Campfire: the Cozy Fire warmth.
cozy = true
W.fire("UNIT_AURA", "player")
check(not isOpen(), "At Campfire off (default): nothing happens")
cozy = false
W.fire("UNIT_AURA", "player")
s.autoOpenCampfire, s.autoCloseCampfire = true, true
cozy = true
W.fire("UNIT_AURA", "player")
check(isOpen(), "At Campfire: the warmth opens it")
W.fire("UNIT_AURA", "player")
check(isOpen(), "another aura change while warm: stays open")
cozy = false
W.fire("UNIT_AURA", "player")
check(not isOpen(), "Leaving Campfire: it closes")
-- The main switch: off means none of its choices count.
s.autoOpen = false
cozy = true
W.fire("UNIT_AURA", "player")
check(not isOpen(), "Auto-Open off: the campfire doesn't open it")
cozy = false
W.fire("UNIT_AURA", "player")
s.autoOpen = true
-- Sleeping bag: unrolling it opens; walking away closes.
s.autoOpenSleepingBag, s.autoCloseSleepingBag = true, true
W.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 12345)
check(not isOpen(), "another spell doesn't count")
W.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 429961)
check(isOpen(), "In Sleeping Bag: unrolling it opens the game")
W.fire("PLAYER_STARTED_MOVING")
check(not isOpen(), "Leaving Sleeping Bag: moving away closes it")
W.fire("PLAYER_STARTED_MOVING")
check(not isOpen(), "moving again does nothing more")
-- Combat: hides by default; with Entering Combat off the game stays open.
SlashCmdList.HONEYCOMB("")
W.fire("PLAYER_REGEN_DISABLED")
check(not isOpen() and ns.AIRunner.paused, "combat hides it and pauses the computer (default)")
W.fire("PLAYER_REGEN_ENABLED")
check(isOpen() and not ns.AIRunner.paused, "and it comes back after")
s.autoCloseCombat = false
W.fire("PLAYER_REGEN_DISABLED")
check(isOpen() and not ns.AIRunner.paused, "Entering Combat off: it stays open")
W.fire("PLAYER_REGEN_ENABLED")
check(isOpen(), "and nothing changes after combat")
s.autoCloseCombat = true

---------------------------------------------------------------------------
-- Minimap button
---------------------------------------------------------------------------
do
    s.minimapButton = true
    UI.applySettings()
    local b = ns.MinimapButton._test.button()
    check(b and b:IsShown(), "Show Minimap Button: the button appears")
    check(b._point and b._point.rel == Minimap, "it sits on the minimap")
    local wasOpen = isOpen()
    b:GetScript("OnClick")(b)
    check(isOpen() ~= wasOpen, "a click opens or closes Honeycomb")
    b:GetScript("OnClick")(b)
    -- Dragging moves it round the edge, and its place is remembered.
    W.cursor[1], W.cursor[2] = 900, 800   -- straight above the minimap's centre
    ns.MinimapButton._test.follow()
    check(math.abs(HoneycombDB.minimapAngle - 90) < 0.01, "dragged to the top: angle 90")
    check(math.abs(b._point.x) < 0.01 and b._point.y > 70, "it moved to the top edge")
    s.minimapButton = false
    UI.applySettings()
    check(not b:IsShown(), "turned off: the button goes away")
end

---------------------------------------------------------------------------
-- Honeycomb Help (the "?" by the close button)
---------------------------------------------------------------------------
do
    local HP = ns.HelpPanel
    local help = UI._test.helpButton()
    ns.Games.select("honeycomb")
    if not isOpen() then SlashCmdList.HONEYCOMB("") end
    check(help:IsShown(), "Help: a ? by the close button on the Honeycomb tab")
    ns.Games.select("solitaire")
    check(not help:IsShown(), "Help: no ? on Solitaire (Honeycomb only)")
    ns.Games.select("honeycomb")
    check(help:IsShown(), "Help: back on Honeycomb, the ? is back")
    help:GetScript("OnClick")(help)
    check(HP.isOpen() and HP._test.title:GetText() == L.helpHoneycomb, "Help: the ? opens Honeycomb Help")
    local all, titles = {}, 0
    for _, fs in ipairs(HP._test.blocks()) do all[#all + 1] = fs:GetText() or "" end
    local text = table.concat(all, "\n")
    check(#HP._test.blocks() == 13, "Help: a subtitle and six sections (title and text each)")
    for _, s in ipairs(HP.sections()) do
        check(not s[1]:find("[\240-\244]"), "Help: no emoji in the section title " .. s[1])
    end
    check(not text:find("Triple Triad") and not text:find("phone") and not text:find("⌘"),
          "Help: no Triple Triad, phones or Mac shortcuts")
    for _, r in ipairs(ns.Rules.ALL) do
        check(text:find(L.ruleNames[r], 1, true), "Help: the rule " .. r .. " is explained")
    end
    check(text:find("/honeycomb", 1, true) and text:find(L.helpWowTitle, 1, true), "Help: the WoW section")
    -- The text scrolls with the mouse wheel (the help is taller than the window).
    local sl = HP._test.slider
    local _, hi = sl:GetMinMaxValues()
    check(hi > 0 and sl:IsShown(), "Help: it's long enough to scroll: " .. hi)
    local scroller = sl:GetParent()   -- the panel; find its scroll frame
    for _, c in ipairs(HP._test.panel._children) do
        if c._scripts.OnMouseWheel then scroller = c end
    end
    scroller._scripts.OnMouseWheel(scroller, -1)
    local want = math.min(40, hi)   -- one wheel notch is 40, or to the end if that's nearer
    check(sl:GetValue() == want and scroller:GetVerticalScroll() == want, "Help: the mouse wheel scrolls down")
    scroller._scripts.OnMouseWheel(scroller, 5)
    check(sl:GetValue() == 0, "Help: and back up, never past the top")
    HP._test.done:GetScript("OnClick")()
    check(not HP.isOpen(), "Help: Done closes it")
    help:GetScript("OnClick")(help)
    help:GetScript("OnClick")(help)
    check(not HP.isOpen(), "Help: the ? closes it again too")
end

W.checkCalls()   -- no new unmodelled WoW calls (review 2, #9)
print(("Options tests passed (%d checks)"):format(checks))
print("OPTIONS SMOKE TEST PASSED")
