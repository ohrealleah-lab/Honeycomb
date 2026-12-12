-- Feature 17: Options as Themes and Settings tabs (2026-11-28), Card Font, background Pictures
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
local deadNow = false   -- dead or a ghost (feature 19)
UnitIsDeadOrGhost = function() return deadNow end
local campBuffs = {}   -- the newer camp campfire's buffs by spell id
C_UnitAuras = { GetPlayerAuraBySpellID = function(id)
    return ((cozy and id == 7353) or campBuffs[id]) and { spellId = id } or nil
end }

local ns = W.loadAddon()
W.fire("ADDON_LOADED", "Honeycomb")
W.fire("PLAYER_ENTERING_WORLD", true, false)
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
check(s.autoClose and s.autoCloseCombat and not s.autoCloseFlight,
      "Auto-Close: on, combat only, by default")
check(s.autoCloseCampfire == nil and s.autoCloseSleepingBag == nil,
      "Leaving Campfire and Leaving Sleeping Bag are gone (Leah, 2026-11-28)")
check(s.autoOpenDead == false and s.autoCloseAlive == false,
      "When Dead and When Alive Again are off by default (feature 19)")
check(s.minimapButton and s.cardFont == "friz" and s.feltPicture == "talentWARRIOR",
      "minimap button on (Leah, 2026-12-12), Friz Quadrata and Warrior: Arms by default")
check(ns.MinimapButton._test.button() and ns.MinimapButton._test.button():IsShown(),
      "the minimap button shows from login")

SlashCmdList.HONEYCOMB("")
local P = OP._test
local function box(key)
    for _, cb in ipairs(P.boxes) do if cb.key == key then return cb end end
end

---------------------------------------------------------------------------
-- Themes and Settings tabs, after the games (Leah, 2026-11-28)
---------------------------------------------------------------------------
local G = ns.Games
do
    local n = #G.list
    check(G.list[n - 1].key == "themes" and G.list[n].key == "settings", "Themes and Settings are the last two tabs")
    check(G.tabs[n - 1]:GetText() == L.optionsTabThemes and G.tabs[n]:GetText() == L.optionsTabSettings
          and L.optionsTabThemes == "Themes", "the tabs say Themes and Settings")
    for k = 1, n - 2 do check(not G.list[k].page, G.list[k].key .. " is a game, before them") end
end
check(box("feltVignette"):GetParent() == P.themesPage() and box("hideBee"):GetParent() == P.themesPage(),
      "Felt Vignette and Hide the Bee are on the Themes tab")
for _, key in ipairs({ "sound", "noStressMode", "honeyMode", "hideHintButton", "manuallyDismissBanners",
                       "minimapButton", "autoOpen", "autoOpenFlight", "autoCloseCombat",
                       "autoOpenDead", "autoCloseAlive" }) do
    check(box(key) and box(key):GetParent() == P.settingsPage(), key .. " is on the Settings tab")
end
G.tabs[#G.list]:GetScript("OnClick")()
check(G.currentKey() == "settings" and P.settingsPage():IsShown() and not P.themesPage():IsShown()
      and not G.byKey.honeycomb.panel:IsShown(), "clicking Settings shows the Settings tab instead of the game")
check(HoneycombDB.lastGame == "honeycomb" and G.lastPlayedKey() == "honeycomb",
      "the game played last is still Honeycomb, not Settings")
-- Changes take effect straight away: no OK.
box("sound"):SetChecked(false)
box("sound"):GetScript("OnClick")(box("sound"))
check(s.sound == false and not ns.Sound.enabled, "Sound Effects off: saved and used straight away")
box("sound"):SetChecked(true)
box("sound"):GetScript("OnClick")(box("sound"))
check(s.sound and ns.Sound.enabled, "and back on")
-- A main switch greys its choices.
box("autoOpen"):SetChecked(false)
box("autoOpen"):GetScript("OnClick")(box("autoOpen"))
check(not box("autoOpenCampfire"):IsEnabled() and box("autoCloseCombat"):IsEnabled() and s.autoOpen == false,
      "Auto-Open off greys its choices only, and is saved")
box("autoOpen"):SetChecked(true)
box("autoOpen"):GetScript("OnClick")(box("autoOpen"))
check(s.autoOpen and box("autoOpenCampfire"):IsEnabled(), "Auto-Open back on")
G.select("themes")
check(P.themesPage():IsShown() and not P.settingsPage():IsShown(), "the Themes tab")
-- The game options box: only Solitaire and Video Poker have an Options button.
G.select("solitaire")
check(ns.SolitairePanel._test.buttons.options:IsShown(), "Solitaire has an Options button")
check(not ns.BeecellPanel._test.buttons.options, "Beecell has no Options button")
check(not (ns.BlackjackPanel._test.buttons or {}).options, "Blackjack has no Options button")
OP.open()
local g = G.byKey.solitaire
check(OP.isOpen() and g.optionsFrame and g.optionsFrame:GetParent() == P.gameBox(), "Solitaire's options in their own box")
P.cancel:GetScript("OnClick")()
check(not OP.isOpen(), "Cancel closes it")
G.select("blackjack")
OP.open()
check(not OP.isOpen(), "a game with no options opens no box")
G.select("honeycomb")
-- View Stats is on each game's toolbar, not the Settings tab (Leah, 2026-11-28).
do
    local sb = UI._test.statsButton()
    check(sb and sb:GetText() == L.viewStats and sb:IsShown(), "Honeycomb's toolbar has View Stats")
    sb:GetScript("OnClick")()
    check(_G.HoneycombStatsFrame and _G.HoneycombStatsFrame:IsShown(), "it opens Honeycomb's Statistics")
    _G.HoneycombStatsFrame:Hide()
    check(P.stats == nil, "the Settings tab has no View Stats")
end
-- Every game's toolbar is one row centred along the bottom (Leah, 2026-11-28).
do
    local function centred(list, name)
        local shown, total = {}, 0
        for _, b in ipairs(list) do
            if b:IsShown() then shown[#shown + 1] = b; total = total + b:GetWidth() end
        end
        total = total + 6 * (#shown - 1)
        local p = shown[1]._point
        check(p.point == "BOTTOMLEFT" and p.relPoint == "BOTTOM" and math.abs(p.x + total / 2) < 0.01,
              name .. ": its toolbar is centred")
        for k = 2, #shown do
            check(shown[k]._point.rel == shown[k - 1], name .. ": one row, in order")
        end
    end
    centred(UI.toolbar, "Honeycomb")
    centred(ns.SolitairePanel.toolbar, "Solitaire")
    centred(ns.BeecellPanel.toolbar, "Beecell")
    local vb, bb = ns.VideoPokerPanel._test.buttons, ns.BlackjackPanel._test.buttons
    centred({ vb.options, vb.stats }, "Draw Poker")
    centred({ bb.stats }, "Video Blackjack")
    -- Hide Hint Button: the row closes up and stays centred.
    s.hideHintButton = true
    ns.SolitairePanel.refresh()
    check(not ns.SolitairePanel._test.buttons.hint:IsShown(), "Hide Hint Button hides Solitaire's Hint")
    centred(ns.SolitairePanel.toolbar, "Solitaire without Hint")
    s.hideHintButton = false
    ns.SolitairePanel.refresh()
end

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
    G.select("themes")
    OP.pickFont("morpheus")
    check(P.fontDropdown().shownText == L.cardFontMorpheus and P.fontSample():GetFont() == "Fonts\\MORPHEUS.TTF",
          "Card Font: the dropdown and sample follow the pick")
    check(s.cardFont == "morpheus" and hc.nums[1]:GetFont() == "Fonts\\MORPHEUS.TTF", "straight away: Honeycomb numbers in Morpheus")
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
    G.select("themes")
    OP.pickPicture("marble")
    local set, color = P.picturePreview()
    check(P.pictureDropdown().shownText == L.pictureMarble and set[1]:IsShown()
          and set[1]:GetTexture() == "Interface\\FrameGeneral\\UI-Background-Marble" and not color:IsShown(),
          "Picture: the preview shows marble")
    OP.pickPicture("none")
    check(not set[1]:IsShown() and color:IsShown(), "None: the preview shows the colour")
    OP.pickPicture("talentMAGE")
    check(s.feltPicture == "talentMAGE", "the picture is saved straight away")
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
    G.select("themes")
    OP.pickPicture("transparent")
    check(not set[1]:IsShown() and not color:IsShown(), "Transparent: the preview shows a checkerboard")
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
W.advance(11)
s.autoOpenCampfire = true
cozy = true
W.fire("UNIT_AURA", "player")
check(isOpen(), "At Campfire: the warmth opens it")
closeWindow()
W.fire("UNIT_AURA", "player")
check(not isOpen(), "closed by hand while still warm: it doesn't pop open again")
-- The buff refreshes: it vanishes for a moment and comes straight back (Leah, 2026-12-02).
cozy = false
W.fire("UNIT_AURA", "player")
W.advance(3)
cozy = true
W.fire("UNIT_AURA", "player")
check(not isOpen(), "a refresh of the warmth doesn't reopen a window closed by hand")
W.advance(30)
check(not isOpen(), "...not even after the grace wait runs out")
cozy = false
W.fire("UNIT_AURA", "player")
W.advance(11)   -- really gone: the visit is over
SlashCmdList.HONEYCOMB("")
W.fire("UNIT_AURA", "player")
check(isOpen(), "walking away from the fire leaves it open (Leaving Campfire removed)")
closeWindow()
-- The newer camp campfire (Forever, 2026-11-28): only Welcoming Campfire counts.
campBuffs[1229739] = true
W.fire("UNIT_AURA", "player")
check(isOpen(), "Welcoming Campfire opens it")
closeWindow()
campBuffs[1229739] = nil
W.fire("UNIT_AURA", "player")
W.advance(11)
campBuffs[1283391] = true   -- Campfire Nearby: stays on far from the fire
W.fire("UNIT_AURA", "player")
check(not isOpen(), "Campfire Nearby alone doesn't count")
campBuffs[1229739] = true
W.fire("UNIT_AURA", "player")
check(isOpen(), "coming back to the fire (Campfire Nearby still on) opens it again")
closeWindow()
campBuffs[1229739], campBuffs[1283391] = nil, nil
W.fire("UNIT_AURA", "player")
W.advance(11)
campBuffs[1229741] = true   -- Camp Benefits: lasts an hour after you leave
W.fire("UNIT_AURA", "player")
check(not isOpen(), "Camp Benefits alone doesn't count")
campBuffs[1229741] = nil
W.fire("UNIT_AURA", "player")
-- The main switch: off means none of its choices count.
s.autoOpen = false
cozy = true
W.fire("UNIT_AURA", "player")
check(not isOpen(), "Auto-Open off: the campfire doesn't open it")
cozy = false
W.fire("UNIT_AURA", "player")
s.autoOpen = true
-- Sleeping bag: unrolling it opens (walking away no longer closes it).
s.autoOpenSleepingBag = true
W.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 12345)
check(not isOpen(), "another spell doesn't count")
W.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 429961)
check(isOpen(), "In Sleeping Bag: unrolling it opens the game")
W.fire("PLAYER_STARTED_MOVING")
check(isOpen(), "walking off leaves it open (Leaving Sleeping Bag removed)")
closeWindow()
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

-- Feature 19: When Dead / When Alive Again.
do
    closeWindow()
    check(box("autoOpenDead") and box("autoCloseAlive"), "Options has When Dead and When Alive Again")
    check(box("autoOpenDead").text:GetText() == L.autoOpenDead and L.autoOpenDead == "When Dead"
          and L.autoCloseAlive == "When Alive Again", "their labels")
    local function frame() W.advance(1 / 60) end   -- one WoW frame: When Dead opens a frame later
    local function die() deadNow = true; W.fire("PLAYER_DEAD"); frame() end
    local function release() W.fire("PLAYER_ALIVE") end            -- a ghost: still dead
    local function unghost() deadNow = false; W.fire("PLAYER_UNGHOST") end
    local function resurrected() deadNow = false; W.fire("PLAYER_ALIVE") end
    die()
    check(not isOpen(), "When Dead off (default): dying doesn't open it")
    resurrected()
    s.autoOpenDead = true
    die()
    check(isOpen(), "When Dead: dying opens it")
    release()
    check(isOpen(), "releasing to a ghost: stays open")
    unghost()
    check(isOpen(), "When Alive Again off (default): back in your body, it stays open")
    s.autoCloseAlive = true
    die(); release(); unghost()
    check(not isOpen(), "When Alive Again: back at your corpse (or the spirit healer), it closes")
    die(); resurrected()
    check(not isOpen(), "When Alive Again: a resurrection closes it")
    -- WoW's own PLAYER_DEAD handler hides every UISpecialFrames window (CloseAllWindows), and
    -- may run after ours: When Dead waits a frame, so the window still ends up open.
    SlashCmdList.HONEYCOMB("")            -- playing when you die, outside combat
    deadNow = true
    W.fire("PLAYER_DEAD")
    _G.HoneycombFrame:Hide()              -- WoW's CloseAllWindows, after our handler
    check(not isOpen(), "WoW hides the window as you die")
    frame()
    check(isOpen(), "When Dead opens it again a frame later")
    resurrected()
    deadNow = true
    W.fire("PLAYER_DEAD")
    resurrected()
    frame()
    check(not isOpen(), "dead and back within the same frame: it doesn't open")
    -- Dying in combat: open as soon as combat ends, with no "opens after combat" line.
    local said = 0
    local realAdd = DEFAULT_CHAT_FRAME.AddMessage
    DEFAULT_CHAT_FRAME.AddMessage = function(self, msg, ...) said = said + 1; return realAdd(self, msg, ...) end
    W.fire("PLAYER_REGEN_DISABLED")
    die()
    check(not isOpen(), "died in combat: not open while combat lasts")
    W.fire("PLAYER_REGEN_ENABLED")
    check(isOpen() and said == 0, "it opens when combat ends, with nothing said in chat")
    resurrected()
    check(not isOpen(), "and closes on coming back")
    -- Just in case WoW ever says you died before it ends combat, and you're brought back
    -- before it does: it stays closed after combat too. (WoW normally ends combat as you
    -- die, so this order may never happen in game.)
    W.fire("PLAYER_REGEN_DISABLED")
    die(); resurrected()
    W.fire("PLAYER_REGEN_ENABLED")
    check(not isOpen(), "resurrected mid-fight: it doesn't open after combat")
    DEFAULT_CHAT_FRAME.AddMessage = realAdd
    -- The main switches count.
    s.autoOpen = false
    die()
    check(not isOpen(), "Auto-Open off: dying doesn't open it")
    s.autoOpen = true
    SlashCmdList.HONEYCOMB("")
    s.autoClose = false
    resurrected()
    check(isOpen(), "Auto-Close off: coming back doesn't close it")
    s.autoClose = true
    closeWindow()
    -- A later loading screen while dead (a ghost going through a portal): a window you
    -- closed as a ghost stays closed; coming back to life across one closes it.
    die()
    check(isOpen(), "dies again: open")
    closeWindow()
    W.fire("PLAYER_ENTERING_WORLD", false, false)
    frame()
    check(not isOpen(), "closed by hand as a ghost: a loading screen doesn't reopen it")
    SlashCmdList.HONEYCOMB("")
    deadNow = false
    W.fire("PLAYER_ENTERING_WORLD", false, false)
    check(not isOpen(), "alive after a loading screen: it closes")
    -- WoW won't say: the call fails, or (Retail) it gives a "secret" value. Go by the event.
    local SECRET = {}
    for _, how in ipairs({ "call fails", "secret value" }) do
        if how == "call fails" then
            UnitIsDeadOrGhost = function() error("blocked") end
        else
            UnitIsDeadOrGhost = function() return SECRET end
            issecretvalue = function(v) return v == SECRET end
        end
        W.fire("PLAYER_DEAD")
        frame()
        check(isOpen(), how .. ": PLAYER_DEAD still opens it")
        W.fire("PLAYER_ALIVE")
        check(isOpen(), how .. ": PLAYER_ALIVE alone (maybe a ghost) leaves it open")
        W.fire("PLAYER_UNGHOST")
        check(not isOpen(), how .. ": PLAYER_UNGHOST closes it")
    end
    issecretvalue = nil
    UnitIsDeadOrGhost = function() return deadNow end
    s.autoOpenDead, s.autoCloseAlive = false, false
    -- WoW's death boxes (Release Spirit, Accept, Resurrect) are StaticPopups on the DIALOG
    -- layer; every Honeycomb window must sit below it so they stay clickable.
    ns.DecksWindow.open()
    ns.StatsWindow.open()
    for _, name in ipairs({ "HoneycombFrame", "HoneycombDecksFrame", "HoneycombStatsFrame" }) do
        local f = _G[name]
        local strata = f and f:GetFrameStrata()
        check(f and W.STRATA[strata] < W.STRATA.DIALOG,
              name .. " exists and sits below WoW's death boxes (" .. tostring(strata) .. ")")
    end
    _G.HoneycombDecksFrame:Hide()
    _G.HoneycombStatsFrame:Hide()
end

---------------------------------------------------------------------------
-- Minimap button
---------------------------------------------------------------------------
do
    s.minimapButton = true
    UI.applySettings()
    local b = ns.MinimapButton._test.button()
    check(b and b:IsShown(), "Show Minimap Button: the button appears")
    check(b._point and b._point.rel == Minimap, "it sits on the minimap")
    check(HoneycombDB.minimapAngle == nil and b._point.x < 0 and b._point.y > 0,
          "not dragged yet: it starts at the top-left, not the bottom-left (Leah, 2026-11-28)")
    check(b:GetFrameLevel() > 8, "it sits above the usual minimap buttons (level 8)")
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
-- Help (the "?" by the close button): Honeycomb's guide first, then the other games'
---------------------------------------------------------------------------
do
    local HP = ns.HelpPanel
    local help = UI._test.helpButton()
    ns.Games.select("honeycomb")
    if not isOpen() then SlashCmdList.HONEYCOMB("") end
    check(help:IsShown(), "Help: a ? by the close button on the Honeycomb tab")
    ns.Games.select("solitaire")
    check(help:IsShown(), "Help: a ? on Solitaire too")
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
    -- Opening Help again reuses its text pieces instead of making 13 more each time
    -- (code review 4, #5).
    local textFrame = HP._test.blocks()[1]:GetParent()
    local pieces = #textFrame._children
    for _ = 1, 3 do HP.open(); HP.close() end
    check(#textFrame._children == pieces and #HP._test.blocks() == 13,
          "Help: opening it again makes no new text pieces (" .. #textFrame._children .. ")")
    HP.open()
    check(HP._test.blocks()[13]:IsShown() and HP._test.blocks()[13]:GetText() == L.helpWowText,
          "Help: reopened, the text is all there")
    HP.close()
    -- Wording fitted to WoW (Leah, 2026-11-29).
    local all = {}
    for _, sec in ipairs(HP.sections()) do all[#all + 1] = sec[2] end
    all = table.concat(all, "\n")
    check(all:find("on the Settings tab deals you", 1, true) and not all:find("in Options", 1, true),
          "Help: No Stress Mode is on the Settings tab, not in Options")
    check(all:find("sleeping bag (Forever only)", 1, true), "Help: the sleeping bag is Forever only")

    -- Every other game's guide (Leah, 2026-11-29).
    local function shownText()
        local t, n = {}, 0
        for _, fs in ipairs(HP._test.blocks()) do
            if fs:IsShown() then n = n + 1; t[n] = fs:GetText() or "" end
        end
        return table.concat(t, "\n"), n
    end
    for _, g in ipairs({ { "solitaire", 13, "Klondike Solitaire Help" }, { "beecell", 13, "Beecell Help" },
                         { "videopoker", 9, "Draw Poker Help" }, { "blackjack", 9, "Video Blackjack Help" } }) do
        local key = g[1]
        ns.Games.select(key)
        check(help:IsShown() and not HP.isOpen(), key .. " Help: a ?, closed to start")
        help:GetScript("OnClick")(help)
        check(HP.isOpen() and HP._test.title:GetText() == g[3], key .. " Help: its own title")
        local text, n = shownText()
        check(n == g[2], key .. " Help: " .. g[2] .. " pieces shown, got " .. n)
        for _, s in ipairs(HP.sections(key)) do
            check(s[1]:find("^%a") and s[2] ~= nil and s[2] ~= "", key .. " Help: section " .. s[1])
            check(not s[1]:find("[\240-\244]"), key .. " Help: no emoji in " .. s[1])
        end
        check(text:find("/honeycomb", 1, true), key .. " Help: the WoW section")
        check(not text:find("Tap ") and not text:find("phone") and not text:find("\226\140\152")
              and not text:find("in Options", 1, true) and not text:find("\226\136\146"),
              key .. " Help: worded for WoW")
        if key == "videopoker" or key == "blackjack" then
            local low = text:lower()
            for _, w in ipairs({ "%f[%a]bets?%f[%A]", "betting", "wager", "credit", "payout", "jackpot", "coin", "chips" }) do
                check(not low:find(w), key .. " Help: free play, no " .. w)
            end
        end
    end
    -- Switching games closes Help; no "?" on Themes and Settings.
    help:GetScript("OnClick")(help)
    HP.open()
    ns.Games.select("beecell")
    check(not HP.isOpen(), "Help: switching games closes it")
    for _, page in ipairs({ "themes", "settings" }) do
        ns.Games.select(page)
        check(not help:IsShown(), "Help: no ? on " .. page)
    end
    ns.Games.select("honeycomb")
    help:GetScript("OnClick")(help)
    check(HP._test.title:GetText() == L.helpHoneycomb and select(2, shownText()) == 13,
          "Help: back to Honeycomb's guide")
    HP.close()
end

-- In Sleeping Bag is Forever only (Leah, 2026-11-29): this test client is Forever, so it's there.
check(not ns.CardView.RETAIL and box("autoOpenSleepingBag") ~= nil, "Forever: In Sleeping Bag is on the Settings tab")

---------------------------------------------------------------------------
-- Banners have round corners (Leah, 2026-11-28)
---------------------------------------------------------------------------
do
    local function pieces(f)
        local n = 0
        for _, c in ipairs(f and f._children or {}) do
            if c:GetTexture() == ns.CardView.MEDIA .. "rules_box.tga" then n = n + 1 end
        end
        return n
    end
    -- Honeycomb's banner (Solitaire's, Beecell's, Video Poker's and Blackjack's are made the same way)
    check(pieces(ns.Banner.main.frame) == 9, "the banner is the rounded box in nine pieces")
    -- Video Poker's and Blackjack's result boxes too (Leah, 2026-11-28)
    for _, name in ipairs({ "VideoPokerPanel", "BlackjackPanel" }) do
        local box = ns[name] and ns[name]._test and ns[name]._test.resultBox()
        check(pieces(box) == 9, name .. ": the result box has round corners")
    end
    -- And every other dark box (Leah, 2026-11-28): Honeycomb's after-match box, and
    -- Solitaire's and Beecell's win, stuck and autocomplete boxes.
    check(pieces(UI._test.postGame()) == 9, "Honeycomb's after-match box has round corners")
    for _, name in ipairs({ "SolitairePanel", "BeecellPanel" }) do
        local n = 0
        for key, box in pairs(ns[name]._test.boxes) do
            n = n + 1
            check(pieces(box) == 9, name .. ": the " .. key .. " box has round corners")
        end
        check(n > 0, name .. ": has its boxes")
    end
end

---------------------------------------------------------------------------
-- Class crest backs: black in the middle, the class colour round the edges (Leah, 2026-11-28)
---------------------------------------------------------------------------
do
    local CV = ns.CardView
    local t = CV.makeFill(UIParent, 0)
    CV.applyFill(t, "wow:classMAGE")
    check(t:GetTexture() == CV.MEDIA .. "card_window_fill_edge.tga", "Mage crest: the edge-glow window")
    local c = t._vertex
    check(c and c[1] < c[3], "tinted the Mage's blue")
    CV.applyFill(t, "wow:horde")
    check(t:GetTexture() == CV.MEDIA .. "card_window_fill.tga", "Horde crest: the usual window")
    CV.applyFill(t, "creature:murloc")
    check(t:GetTexture() == CV.MEDIA .. "card_window_fill.tga", "creatures: the usual window")
    local f = io.open("Honeycomb/Media/card_window_fill_edge.tga", "rb")
    check(f, "the edge-glow picture exists")
    if f then f:close() end
end

---------------------------------------------------------------------------
-- Code review 4, #2: a question box never holds on to the keyboard in a fight
-- (the window can stay open in combat with Auto-Close > Entering Combat off).
---------------------------------------------------------------------------
do
    local C = ns.Confirm
    ns.Games.select("honeycomb")
    if not isOpen() then SlashCmdList.HONEYCOMB("") end
    C.show("HONEYCOMB_QUIT_MATCH")
    local o = C.current and C.current.overlay
    check(o and o:IsKeyboardEnabled() and o:GetPropagateKeyboardInput(),
          "question out of combat: it hears Escape and passes every other key on from the start")
    C.cancel()
    W.inCombat = true
    C.show("HONEYCOMB_QUIT_MATCH")
    check(C.isShown("HONEYCOMB_QUIT_MATCH") and not o:IsKeyboardEnabled(),
          "question in combat: it doesn't listen to keys at all, so they all reach the game")
    C.cancel()
    W.inCombat = false
    C.show("HONEYCOMB_QUIT_MATCH")
    check(o:IsKeyboardEnabled() and o:GetPropagateKeyboardInput(), "after the fight it listens again")
    C.cancel()
end

---------------------------------------------------------------------------
-- Code review 4, #3: if WoW can't use a card font (other alphabets ship other font files),
-- WoW's own font is used and the numbers don't go blank.
---------------------------------------------------------------------------
do
    local CF = ns.CardFont
    local savedNormal = GameFontNormal
    GameFontNormal = W.make("FontString")
    GameFontNormal:SetFont("Fonts\\LOCAL.TTF", 12, "")
    local fs = W.make("FontString")
    local real = fs.SetFont
    fs.SetFont = function(self, file, size, flags)
        if file == "Fonts\\FRIZQT__.TTF" then return false end
        real(self, file, size, flags)
        return true
    end
    CF.apply(fs, "friz", 14, "")
    check(fs:GetFont() == "Fonts\\LOCAL.TTF" and select(2, fs:GetFont()) == 14,
          "a font WoW can't load falls back to WoW's own font, same size")
    CF.apply(fs, "default", 14, "")
    check(fs:GetFont() == CF.file("default"), "a font WoW can load is used as normal")
    GameFontNormal = savedNormal
end

---------------------------------------------------------------------------
-- What draws on top of what (code review 6, #1-3)
---------------------------------------------------------------------------
do
    if not isOpen() then ns.toggle() end
    local stage = UI.stage:GetFrameLevel()
    local function above(f) return f:GetFrameLevel() - stage end
    local options = above(OP._test.gameBox():GetParent())
    -- A game's panel is one level over the stage, so its celebrations are one higher still.
    local C = ns.Celebrate
    check(options > math.max(C.BOX_LEVEL, C.BANNER_LEVEL, C.CONFETTI_LEVEL) + 1,
        "Options is over the win box, banners and confetti")
    local help = above(ns.HelpPanel._test.panel)
    for _, name in ipairs({ "SolitairePanel", "BeecellPanel", "VideoPokerPanel", "BlackjackPanel" }) do
        local stats = above(ns[name].statsBox)
        check(stats > options, name .. ": Statistics is over Options, banners and confetti")
        check(help > stats + 3, name .. ": Help is over Statistics")
    end
    check(help + 4 < 220, "Help is still under the questions")
end

-- Dropdown lists open scrolled to the chosen item (Leah, 2026-12-01).
do
    local D = ns.Dropdown
    local box = { visible = 0.5 }
    function box:GetVisibleExtentPercentage() return self.visible end
    function box:SetScrollPercentage(p) self.pct = p end
    local menu = { ScrollBox = box }
    D.scrollToChosen(menu, 1, 33)
    check(box.pct == 0, "the first item: the top of the list")
    D.scrollToChosen(menu, 33, 33)
    check(box.pct == 1, "the last item: the bottom")
    box.visible = 16 / 33   -- 16 items fit
    D.scrollToChosen(menu, 17, 33)
    check(math.abs(box.pct - 0.5) < 1e-9, "an item in the middle sits in the middle: " .. box.pct)
    D.scrollToChosen(menu, 20, 33)
    local top = box.pct * (33 - 16)   -- items above the top of the view
    check(20 > top and 20 <= top + 16, "the chosen item is in view")
    box.visible = nil
    D.scrollToChosen(menu, 12, 23)
    check(math.abs(box.pct - 0.5) < 1e-9, "without the list's size: in proportion")
    box.pct = nil
    D.scrollToChosen({}, 5, 10)
    D.scrollToChosen(menu, 1, 1)
    check(box.pct == nil, "no ScrollBox, or a one-item list: left alone")
end

-- Our lists are solid while open: a panel of our own behind WoW's menu, never drawn on the
-- menu itself (WoW forbids that: Leah's test 2026-12-01), hidden again when they close.
do
    local D = ns.Dropdown
    local menu = W.make("Frame")
    menu.CreateTexture = function() error("drew on WoW's menu frame") end
    menu:SetFrameStrata("FULLSCREEN_DIALOG")
    menu:SetFrameLevel(20)
    D.solidBacking(menu, false)
    check(D._backing == nil, "nothing made for a list we never opened")
    D.solidBacking(menu, true)
    local f = D._backing
    check(f and f:IsShown() and f.texture._color and f.texture._color[4] == 1,
        "a solid dark panel while our list is open")
    check(f:GetFrameStrata() == "FULLSCREEN_DIALOG" and f:GetFrameLevel() == 19,
        "on the menu's layer, just behind it")
    check(f._point and f._point.rel == menu, "lined up with the menu")
    D.solidBacking(menu, false)
    check(not f:IsShown(), "hidden again when it closes")
    D.solidBacking(menu, true)
    check(D._backing == f and f:IsShown(), "made once, shown again next time")
    D.solidBacking(menu, false)
    D.solidBacking({}, true)   -- not a frame: left alone
    check(not f:IsShown(), "a non-frame doesn't show it")
end

W.checkCalls()   -- no new unmodelled WoW calls (review 2, #9)
print(("Options tests passed (%d checks)"):format(checks))
print("OPTIONS SMOKE TEST PASSED")
