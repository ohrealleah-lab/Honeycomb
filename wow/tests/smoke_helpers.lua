-- Stage 6 tests: banners (catalog, loading banner), statistics, Hint, Undo, Quit Match,
-- the Options screen and the Stats window. Run from wow/:  luajit tests/smoke_helpers.lua
package.path = "tests/?.lua;" .. package.path
local W = require("fakewow")
W.install()
math.randomseed(21)

local ns = W.loadAddon()
W.fire("ADDON_LOADED", "Honeycomb")
local Board, L, Stats, Catalog, Profile, Banner, Sound =
    ns.Board, ns.L, ns.Stats, ns.BannerCatalog, ns.Profile, ns.Banner, ns.Sound
local PLAYER, OPPONENT = Board.PLAYER, Board.OPPONENT
local checks = 0
local function check(cond, msg)
    checks = checks + 1
    if not cond then error(msg, 2) end
end

---------------------------------------------------------------------------
-- Every banner id the code uses exists in the exported catalog.
---------------------------------------------------------------------------
do
    local files = {}
    for line in io.lines("Honeycomb/Honeycomb_Mainline.toc") do
        if not line:match("^##") and line:match("%.lua") then files[#files + 1] = "Honeycomb/" .. line:gsub("\\", "/") end
    end
    local used = 0
    for _, path in ipairs(files) do
        if not path:match("Data/") then
            local src = io.open(path):read("*a")
            for id in src:gmatch('"((%l[%l%d]*)_[%l%d_]+)"') do
                local prefix = id:match("^(%l+)_")
                if prefix == "gameplay" or prefix == "rule" or prefix == "milestones" or prefix == "idle" or prefix == "loading" then
                    used = used + 1
                    check(ns.BANNERS[id], "banner id not in the catalog: " .. id .. " (" .. path .. ")")
                end
            end
        end
    end
    check(used > 40, "found the banner ids in the code")
end

---------------------------------------------------------------------------
-- Banner catalog
---------------------------------------------------------------------------
do
    local saveRand = Catalog.randomFloat
    Catalog.randomFloat = function() return 0 end            -- gates always pass
    check(Catalog.fire("gameplay_combo_x4_or_higher", { ComboCount = "5" }) ~= nil, "a banner fires")
    local t = Catalog.fire("gameplay_3_rematch_losses_in_a_row_against_the_same_opponent", { OpponentName = "Queen Bee" })
    check(t and not t:find("{OpponentName}", 1, true), "tokens are filled in")
    Catalog.honeyMode = false
    check(Catalog.fire("gameplay_combo_x4_or_higher") == nil, "Honey Mode off: flavor banners don't fire")
    local achievement
    for id, def in pairs(ns.BANNERS) do if def.type == "achievement" then achievement = id end end
    if achievement then check(Catalog.fire(achievement) ~= nil, "Honey Mode off: achievements still fire") end
    Catalog.honeyMode = true
    Catalog.randomFloat = function() return 0.99 end         -- gates always fail
    local gated
    for id, def in pairs(ns.BANNERS) do if def.gated then gated = id end end
    check(Catalog.fire(gated) == nil, "a gated banner can miss")
    check(Catalog.text(gated, "Default!") == "Default!", "a missed gate falls back to the plain text")
    Catalog.randomFloat = saveRand

    local function idFor(y, mo, d, h, mi, first)
        return Catalog.loadingBannerId({ year = y, month = mo, day = d, hour = h, min = mi }, first, false)
    end
    check(idFor(2026, 12, 25, 10, 0, true) == "loading_game_loads_on_christmas_dec_25", "Christmas")
    check(idFor(2026, 3, 3, 10, 0, false) == "loading_game_loads_on_holi", "Holi 2026")
    check(idFor(2026, 11, 8, 10, 0, true) == "loading_game_loads_on_diwali", "Diwali 2026")
    check(idFor(2026, 6, 2, 12, 1, true) == "loading_match_starts_within_a_minute_of_local_noon", "noon")
    check(idFor(2026, 6, 2, 3, 0, true) == "loading_match_starts_between_12_00_am_and_5_00_am_local_time", "night")
    check(idFor(2026, 6, 2, 22, 0, true) == "loading_match_starts_between_9_00_pm_and_midnight_local_time", "late")
    check(idFor(2026, 6, 2, 22, 0, false) == "loading_on_game_load", "plain loading banner")
    check(Catalog.loadingBannerId({ year = 2026, month = 6, day = 2, hour = 9, min = 0 }, true, true)
        == "loading_first_launch_after_playing_for_one_year", "one-year banner")
end

---------------------------------------------------------------------------
-- Statistics
---------------------------------------------------------------------------
do
    Stats.reset()
    Stats.recordGame("win", 3, 1, true, "hard", 1)
    Stats.recordGame("win", 2, 0, false, "easy", 0)
    Stats.recordGame("tie", 1, 0, false, "easy", 0)
    Stats.recordGame("win", 0, 0, false, "ultraHard", 0)
    local s = Stats.get()
    check(s.gamesPlayed == 4 and s.matchesWon == 3 and s.matchesDrawn == 1, "counts")
    check(s.currentWinStreak == 1 and s.longestWinStreak == 2, "a draw ends the streak")
    check(s.flawlessVictories == 1 and s.hardWins == 1 and s.easyWins == 1 and s.ultraHardWins == 1, "per-opponent wins")
    check(s.cardsCaptured == 6 and s.samePlusTriggers == 1 and s.fallenAces == 1, "totals")
    check(math.abs(Stats.winRate() - 100) < 0.001, "win rate leaves out draws")
    Stats.recordGame("loss", 0, 0, false, "hard", 0)
    check(s.currentWinStreak == 0 and math.abs(Stats.winRate() - 75) < 0.001, "a loss ends the streak")
    Stats.reset()
end

---------------------------------------------------------------------------
-- Through the window
---------------------------------------------------------------------------
local UI, T = ns.UI, ns.UI._test
SlashCmdList.HONEYCOMB("")
check(#Banner.shownTexts >= 1, "the loading banner shows when the window first opens")
local opts = HoneycombDB.options
opts.forceNormalMode = true

local function playerTurn(m)
    local n = 0
    while not (m:isPlayerTurn() and not T.isBusy() and not T.playerCards[1].back:IsShown()) do
        W.advance(0.1)
        n = n + 1
        check(n < 400, "never got a turn")
        if m.state ~= "playing" then return false end
    end
    return true
end

-- Quit Match asks first, then counts as a loss.
do
    UI.newMatch()
    check(T.mainButton():GetText() == L.toolbarQuitMatch, "Quit Match during a match")
    T.mainButton():GetScript("OnClick")()
    check(W.acceptPopup("HONEYCOMB_QUIT_MATCH"), "Quit Match asks first")
    check(UI.match == nil and T.getButtonText() == L.startMatch, "back to the start screen")
    check(Stats.get().matchesLost == 1 and Stats.get().gamesPlayed == 1, "quitting counts as a loss")
end

-- Hint: shows a card and a cell for 2 seconds; hidden against Killer Bee.
do
    local found = false
    for _ = 1, 10 do
        UI.newMatch()
        local m = UI.match
        if playerTurn(m) then
            check(T.hintButton():IsShown(), "Hint shows against Honey Bee")
            UI.hint()
            local n = 0
            while not T.hintShown() and n < 200 do W.advance(0.05); n = n + 1 end
            local h = T.hintShown()
            check(h, "the hint appears")
            check(T.playerCards[h.k].thickRing:IsShown(), "the hinted card is outlined")
            check(T.cells[h.cell].hintRing:IsShown() and not Board.cell(m.board, h.cell), "the hinted empty cell is outlined")
            W.advance(2.1)
            check(not T.hintShown() and not T.cells[h.cell].hintRing:IsShown(), "the hint clears after 2 seconds")
            found = true
            break
        end
    end
    check(found, "never tried a hint")
    opts.difficulty = "ultraHard"
    UI.quitMatch()
    UI.refresh()
    check(not T.hintButton():IsShown(), "no Hint against Killer Bee")
    opts.difficulty = "medium"
    Profile.settings().hideHintButton = true
    UI.refresh()
    check(not T.hintButton():IsShown(), "Hide Hint Button")
    Profile.settings().hideHintButton = false
    UI.refresh()
end

-- Undo: puts back the position before your move (and the opponent's answer).
do
    local tried = false
    for _ = 1, 10 do
        UI.newMatch()
        local m = UI.match
        if playerTurn(m) then
            local handBefore = #m.playerHand
            local emptiesBefore = #Board.empties(m.board)
            check(not UI.canUndo(), "nothing to undo yet")
            T.onHandClick(1)
            T.onCellClick(Board.empties(m.board)[1])
            if playerTurn(m) and m.state == "playing" then
                check(T.undoDepth() == 1 and UI.canUndo(), "one move to undo")
                UI.undo()
                check(#m.playerHand == handBefore and #Board.empties(m.board) == emptiesBefore, "undo restores the position")
                check(m:isPlayerTurn(), "still your turn after undo")
                check(not UI.canUndo(), "nothing left to undo")
                tried = true
                break
            end
        end
    end
    check(tried, "never tried undo")
end

-- Ticks or unticks an Options box, as a click does (saved straight away since 2026-11-28).
local function tick(cb, on)
    cb:SetChecked(on)
    cb:GetScript("OnClick")(cb)
end

-- Options: Sound off silences; Manually Dismiss keeps a banner up; No Stress deck.
do
    UI.quitMatch()
    local P = ns.OptionsPanel._test
    ns.Games.select("settings")
    for _, cb in ipairs(P.boxes) do
        if cb.key == "sound" then tick(cb, false) end
        if cb.key == "manuallyDismissBanners" then tick(cb, true) end
        if cb.key == "noStressMode" then tick(cb, true) end
    end
    ns.Games.select("honeycomb")
    check(not Profile.settings().sound and not Sound.enabled, "Sound off")
    local before = #Sound.played
    UI.newMatch()
    check(#Sound.played == before, "no sounds with Sound Effects off")
    -- No Stress Mode: one 5-star, one 4-star, three 3-star.
    local stars = {}
    for _, c in ipairs(UI.match.playerStartingDeck) do stars[#stars + 1] = c.data.stars end
    table.sort(stars)
    check(table.concat(stars) == "33345", "No Stress Mode deals a strong deck")
    check(UI.match.noStress, "No Stress Mode is on for this match")
    -- Manually dismissed banners stay until clicked.
    W.advance(5)
    check(Banner.isShowing(), "a banner stays up with Manually Dismiss Banners")
    Banner.dismiss()
    -- A tick takes effect straight away: there's no Cancel (Leah, 2026-11-28).
    ns.Games.select("settings")
    for _, cb in ipairs(P.boxes) do if cb.key == "sound" then tick(cb, true) end end
    check(Profile.settings().sound and Sound.enabled, "Sound back on straight away")
    ns.Games.select("honeycomb")
    -- Back to normal.
    local s = Profile.settings()
    s.sound, s.manuallyDismissBanners, s.noStressMode = true, false, false
    UI.applySettings()
end

-- Hide the Bee: the bee behind the board goes on OK and comes back.
do
    P = ns.OptionsPanel._test
    local bee = UI._test.boardBee()
    check(bee:IsShown(), "the bee is behind the board")
    local function setBee(hide)
        ns.Games.select("themes")
        for _, cb in ipairs(P.boxes) do if cb.key == "hideBee" then tick(cb, hide) end end
        ns.Games.select("honeycomb")
    end
    setBee(true)
    check(not bee:IsShown(), "Hide the Bee hides the board bee")
    setBee(false)
    check(bee:IsShown(), "unticking brings the board bee back")
end

-- Background: swatches for the app's felts, Pink and Custom; OK applies, Cancel doesn't;
-- Transparent (in the Picture list since 2026-11-27) clears the felt and the window's dark
-- fill and outlines the text.
do
    -- The default Picture (Warrior: Arms) covers the colour; these checks are about the colour.
    check(Profile.settings().feltPicture == "talentWARRIOR", "Warrior: Arms is the default picture")
    Profile.settings().feltPicture = "none"
    UI.applySettings()
    P = ns.OptionsPanel._test
    local felt, status = UI._test.felt(), UI._test.statusTextWidget()
    local function swatch(key)
        for _, sw in ipairs(P.swatches) do if sw.key == key then return sw end end
    end
    local function near(c, r, g, b)
        return math.abs(c[1] - r) < 1e-6 and math.abs(c[2] - g) < 1e-6 and math.abs(c[3] - b) < 1e-6
    end
    check(#P.swatches == 7, "seven swatches: the app's five colours, Pink and Custom (Transparent is a picture now)")
    check(Profile.settings().felt == "feltGreen" and near(felt._color, 0, 0.5, 0), "Felt Green to start")
    ns.Games.select("themes")
    check(P.feltName() == L.feltGreen and swatch("feltGreen").selected:IsShown(), "Felt Green is chosen")
    -- Crimson, then Cancel: nothing changes.
    swatch("crimson"):GetScript("OnClick")()
    check(P.feltName() == L.feltCrimson and swatch("crimson").selected:IsShown()
          and not swatch("feltGreen").selected:IsShown(), "Crimson is picked")
    check(Profile.settings().felt == "crimson", "Crimson is saved straight away")
    -- Each colour, straight away.
    for _, f in ipairs(ns.Felt.LIST) do
        if f.color then
            ns.Games.select("themes")
            swatch(f.key):GetScript("OnClick")()
                    check(near(felt._color, f.color[1], f.color[2], f.color[3]) and felt:IsShown(), "felt " .. f.key)
        end
    end
    -- Pink: Leah's pink, #FF5FE5, a swatch of its own (2026-11-26; named Pride until 2026-11-27).
    local pink = ns.Felt.get("pride")
    check(pink.key == "pride" and near(pink.color, 1, 95 / 255, 229 / 255) and L.feltPride == "Pink",
          "Pink is #FF5FE5")
    ns.Games.select("themes")
    swatch("pride"):GetScript("OnClick")()
    check(P.feltName() == "Pink", "the Pink swatch shows its name")
    check(Profile.settings().felt == "pride", "Pink is saved")
    -- Transparent (Picture list): no felt, no dark window fill, outlined text; None undoes it.
    ns.Games.select("themes")
    ns.OptionsPanel.pickPicture("transparent")
    check(not felt:IsShown(), "Transparent hides the felt")
    check(not HoneycombFrame.Bg:IsShown() and not HoneycombFrame.Inset:IsShown(), "and the window's dark fill and inner panel")
    check(not HoneycombFrame.InsetBg:IsShown() and not HoneycombFrame.InsetBorderTop:IsShown()
          and not HoneycombFrameInsetBorderLeft:IsShown(), "and Forever's inner panel picture and lines")
    check(select(3, status:GetFont()) == "OUTLINE", "text is outlined on Transparent")
    ns.Games.select("themes")
    ns.OptionsPanel.pickPicture("none")
    swatch("royalBlue"):GetScript("OnClick")()
    check(felt:IsShown() and HoneycombFrame.Bg:IsShown() and HoneycombFrame.Inset:IsShown(), "fill and inner panel come back")
    check(HoneycombFrame.InsetBg:IsShown() and HoneycombFrameInsetBorderLeft:IsShown(), "Forever's come back too")
    check(select(3, status:GetFont()) == "", "outline goes away")
    -- Custom: WoW's colour picker (Retail style), starting at the app's purple.
    local picked
    ColorPickerFrame = W.make("Frame")
    ColorPickerFrame:Hide()
    ColorPickerFrame.SetupColorPickerAndShow = function(self, info)
        picked = info
        self.swatchFunc, self.cancelFunc = info.swatchFunc, info.cancelFunc   -- like Retail's
        self:Show()
    end
    ColorPickerFrame.GetColorRGB = function() return 0.2, 0.6, 0.9 end
    ns.Games.select("themes")
    swatch("custom"):GetScript("OnClick")()
    check(picked and near({ picked.r, picked.g, picked.b }, 0.35, 0.15, 0.45), "picker starts at the app's purple")
    picked.swatchFunc()
    check(near(swatch("custom").fill._color, 0.2, 0.6, 0.9), "the Custom swatch shows the new colour")
    picked.cancelFunc()
    check(near(swatch("custom").fill._color, 0.35, 0.15, 0.45), "picker Cancel puts the colour back")
    -- Using the picker after clicking another swatch picks Custom again (review 2, #6).
    swatch("crimson"):GetScript("OnClick")()
    picked.swatchFunc()
    check(P.feltName() == L.feltCustomColor and swatch("custom").selected:IsShown(), "the picker picks Custom")
    ns.Games.select("honeycomb")
    check(not ColorPickerFrame:IsShown(), "leaving the Themes tab closes the picker")
    check(Profile.settings().felt == "custom" and near(felt._color, 0.2, 0.6, 0.9), "Custom colour saved")
    -- Another addon's picker isn't closed by Options (review 2, #8).
    ns.Games.select("themes")
    swatch("custom"):GetScript("OnClick")()
    ColorPickerFrame.swatchFunc = function() end   -- someone else opened it since
    ns.Games.select("honeycomb")
    check(ColorPickerFrame:IsShown(), "another addon's picker stays open")
    ColorPickerFrame:Hide()
    -- Older clients: the picker's fields and ShowUIPanel. (A plain table: fake widgets
    -- answer every capitalised method, so they'd look like the Retail picker.)
    local shown = false
    ColorPickerFrame = { Show = function() shown = true end, Hide = function() shown = false end,
                         IsShown = function() return shown end, SetColorRGB = function() end,
                         GetColorRGB = function() return 0.2, 0.6, 0.9 end }
    ShowUIPanel = function(f) f:Show() end
    ns.Games.select("themes")
    swatch("custom"):GetScript("OnClick")()
    check(ColorPickerFrame:IsShown() and ColorPickerFrame.func and ColorPickerFrame.cancelFunc, "older picker opens")
    ColorPickerFrame.cancelFunc()
    ns.Games.select("honeycomb")
    ColorPickerFrame, ShowUIPanel = nil, nil
    -- A broken saved value falls back to Felt Green / the app's purple.
    Profile.settings().felt, Profile.settings().customFelt = "plaid", "oops"
    UI.applySettings()
    check(near(felt._color, 0, 0.5, 0), "unknown felt shows Felt Green")
    check(near(ns.Felt.color("custom", "oops"), 0.35, 0.15, 0.45), "broken custom colour shows purple")
    Profile.settings().felt, Profile.settings().customFelt = "feltGreen", nil
    UI.applySettings()
end

-- Games (feature 7): a tab per game; the game you leave waits, paused; an unfinished
-- Honeycomb match is saved on logout/reload and comes back the same.
do
    local Games, Resume, AIRunner = ns.Games, ns.Resume, ns.AIRunner
    check(Games.byKey.honeycomb and Games.byKey.honeycomb.panel, "Honeycomb is a game")
    if #Games.list >= 2 then
        check(Games.tabs[1]:GetText() == L.title, "the first tab says Honeycomb")
    else
        check(#Games.tabs == 0, "no tabs while Honeycomb is the only game")
    end
    check(Games.currentKey() == "honeycomb" and HoneycombDB.lastGame == "honeycomb", "Honeycomb is showing")
    -- Switching away pauses Honeycomb; coming back carries on.
    local panel = Games.byKey.honeycomb.panel
    Games.register({ key = "testgame", label = "Test", order = 50, panel = W.make("Frame", UI.stage) })
    Games.select("testgame")
    check(not panel:IsShown() and AIRunner.isHidden(), "another game's tab pauses Honeycomb")
    check(HoneycombDB.lastGame == "testgame", "the last game is remembered")
    Games.select("honeycomb")
    check(panel:IsShown() and not AIRunner.isHidden(), "back on Honeycomb it carries on")
    Games.byKey.testgame, Games.list[#Games.list] = nil, nil
    -- Resume: play into a match, save as at logout, load it back.
    UI.newMatch()
    local m = UI.match
    local steps = 0
    while not (m.state == "playing" and m:isPlayerTurn() and not T.isBusy() and #Board.empties(m.board) <= 7) do
        steps = steps + 1
        check(steps < 4000, "resume: match stuck")
        if m.state ~= "playing" then UI.newMatch(); m = UI.match end
        if m:isPlayerTurn() and not T.isBusy() and not T.playerCards[1].back:IsShown() then
            local cell = Board.empties(m.board)[1]
            T.onHandClick(m:eligible(PLAYER)[1]); T.onCellClick(cell)
        end
        W.advance(0.1)
    end
    local saved = Resume.saveHoneycomb(m)
    check(saved and saved.v == Resume.VERSION, "a match in play is saved")
    local back = Resume.loadHoneycomb(saved)
    check(back, "and loads back")
    for i = 1, 9 do
        local d1, o1 = Board.cell(m.stable.board, i)
        local d2, o2 = Board.cell(back.board, i)
        check((d1 and d1.id) == (d2 and d2.id) and o1 == o2, "same board cell " .. i)
    end
    check(#back.playerHand == #m.stable.playerHand and #back.opponentHand == #m.stable.opponentHand, "same hands")
    for k, c in ipairs(back.playerHand) do check(c.data == m.stable.playerHand[k].data, "same hand card") end
    check(back.turn == m.stable.turn and back.difficulty == m.difficulty, "same turn and opponent")
    -- Through SavedVariables-style plain data and back into the window, then play it out.
    UI.resumeMatch(back)
    check(UI.match == back and back.state == "playing", "the window carries on with it")
    steps = 0
    while back.state ~= "over" do
        steps = steps + 1
        check(steps < 6000, "resumed match stuck")
        if back.state == "playing" and back:isPlayerTurn() and not T.isBusy() then
            local cell = Board.empties(back.board)[1]
            T.onHandClick(back:eligible(PLAYER)[1]); T.onCellClick(cell)
        end
        W.advance(0.1)
    end
    check(Resume.saveHoneycomb(back) == nil, "a finished match isn't saved")
    -- Logout saves into HoneycombDB.resume; a broken save is ignored.
    UI.newMatch()
    W.advance(3)
    Games.saveAll()
    check(HoneycombDB.resume.honeycomb == nil or HoneycombDB.resume.honeycomb.v == 1, "saved on logout")
    check(Resume.loadHoneycomb({ v = 1, pool = ns.CARD_POOL_SEED, cards = { { id = -5 } } }) == nil, "broken save ignored")
    check(Resume.loadHoneycomb({ v = 99 }) == nil, "other version ignored")
    UI.quitMatch()
    -- A save that fails to load is thrown away and reported, not raised, so it can't stop
    -- the window being built every session (review 3, #8).
    local realHandler, reported = geterrorhandler, nil
    geterrorhandler = function() return function(msg) reported = msg end end
    HoneycombDB.resume.broken = { v = 1 }
    Games.loadSaved({ key = "broken", load = function() error("boom") end })
    check(HoneycombDB.resume.broken == nil and reported and reported:find("boom"),
          "a save that fails to load is dropped and reported")
    -- A Honeycomb match that fails part way back is dropped too, so logout won't save it again.
    local before, realResume = UI.match, UI.resumeMatch
    HoneycombDB.resume.honeycomb = saved
    UI.resumeMatch = function(mm) UI.match = mm error("boom") end
    Games.loadSaved(Games.byKey.honeycomb)
    UI.resumeMatch, geterrorhandler = realResume, realHandler
    check(UI.match == nil and HoneycombDB.resume.honeycomb == nil, "a match that fails part way back is dropped")
    UI.match = before
end

-- Felt Vignette: on by default like the app; the switch hides it on OK; never on
-- Transparent, where the switch greys out but keeps its tick.
do
    P = ns.OptionsPanel._test
    local v, box = UI._test.vignette(), P.vignetteBox
    local function swatch(key)
        for _, sw in ipairs(P.swatches) do if sw.key == key then return sw end end
    end
    check(Profile.settings().feltVignette == true and v:IsShown(), "vignette on by default")
    ns.Games.select("themes")
    check(box:GetChecked() and box:IsEnabled(), "switch ticked and usable")
    tick(box, false)
    check(not v:IsShown() and Profile.settings().feltVignette == false, "unticking turns it off straight away")
    tick(box, true)
    ns.OptionsPanel.pickPicture("transparent")
    check(not box:IsEnabled() and box:GetChecked(), "greyed out on Transparent, tick kept")
    check(not v:IsShown() and Profile.settings().feltVignette == true, "no vignette on Transparent")
    ns.Games.select("themes")
    check(not box:IsEnabled(), "still greyed when Options reopens on Transparent")
    ns.OptionsPanel.pickPicture("none")
    swatch("desert"):GetScript("OnClick")()
    check(box:IsEnabled(), "usable again after leaving Transparent")
    check(v:IsShown(), "vignette comes back with a colour")
    Profile.settings().felt = "feltGreen"
    UI.applySettings()
end

-- Card Back: Rainbow Bee first for everyone; the others in the Themes tab's dropdown (with a
-- preview card); a pick switches every card straight away (hands, board, the drag ghost,
-- and cards made later).
do
    P = ns.OptionsPanel._test
    local CV = ns.CardView
    local pick = ns.OptionsPanel.pickBack
    local hand = T.playerCards[1]
    check(Profile.settings().cardBack == "rainbow", "Rainbow Bee by default")
    check(hand.back:GetTexture() == CV.MEDIA .. "card_back_rainbow.tga", "cards show Rainbow Bee")
    local order = {}
    for k, b in ipairs(CV.BACKS) do order[k] = b.key end
    check(#CV.BACKS == 33, "33 backs: 4 pictures, 11 WoW pictures (feature 16) and 18 creatures (feature 14)")
    check(order[32] == "creature:prairiedog" and order[33] == "creature:bee",
          "Prairie Dog comes after Panda Cub, and the bee stays last")
    check(table.concat(order, ",", 1, 5) == "rainbow,solibee,vulpera,moogle,wow:classWARRIOR"
          and order[16] == "creature:murloc",
          "one list: our pictures, then WoW's pictures (feature 16), then the creatures (feature 14)")
    ns.Games.select("themes")
    check(P.pendingBack() == "rainbow" and P.backDropdown().shownText == ns.L.cardBackRainbow,
          "the dropdown shows the chosen back")
    local pic, creature = P.backPreview()
    check(pic:GetTexture() == CV.MEDIA .. "card_back_rainbow.tga" and not creature:IsShown(),
          "the preview card shows Rainbow Bee")
    pick("solibee")
    check(P.backDropdown().shownText == ns.L.cardBackSoliBee and pic:GetTexture() == CV.MEDIA .. "card_back.tga",
          "picking SoliBee updates the dropdown and preview")
    check(hand.back:GetTexture() == CV.MEDIA .. "card_back.tga", "the cards change straight away")
    ns.Games.select("themes")
    check(P.pendingBack() == "solibee", "the Themes tab shows the saved back")
    pick("solibee")
    local soli = CV.MEDIA .. "card_back.tga"
    check(Profile.settings().cardBack == "solibee", "SoliBee saved")
    check(hand.back:GetTexture() == soli and T.opponentCards[3].back:GetTexture() == soli
          and T.cells[5].card.back:GetTexture() == soli, "every card shows SoliBee")
    check(CV.create(UIParent, 72, 102).back:GetTexture() == soli, "new cards show SoliBee too")
    -- Vulpera and Moogle (feature 13): picked, saved and shown like the others.
    for _, key in ipairs({ "vulpera", "moogle" }) do
        ns.Games.select("themes")
        pick(key)
        check(P.backDropdown().shownText == ns.L[key == "vulpera" and "cardBackVulpera" or "cardBackMoogle"], key .. ": its name shows")
            local file = CV.MEDIA .. "card_back_" .. key .. ".tga"
        check(Profile.settings().cardBack == key, key .. " saved")
        check(hand.back:GetTexture() == file and T.cells[5].card.back:GetTexture() == file, key .. ": every card shows it")
        local f = io.open("Honeycomb/Media/card_back_" .. key .. ".tga", "rb")
        check(f, key .. ": its picture exists")
        if f then f:close() end
    end
    -- Every back has a name in English, and every picture exists.
    for _, bk in ipairs(CV.BACKS) do
        check(type(ns.L[bk.label]) == "string" and ns.L[bk.label] ~= "", bk.key .. ": has a name")
        local f = io.open("Honeycomb/Media/" .. CV.backFile(bk.key):match("[^\\]+$"), "rb")
        check(f, bk.key .. ": its picture exists")
        if f then f:close() end
    end
    -- An unknown saved back falls back to Rainbow Bee.
    Profile.settings().cardBack = "plaid"
    UI.applySettings()
    check(hand.back:GetTexture() == CV.MEDIA .. "card_back_rainbow.tga", "unknown back shows Rainbow Bee")
    Profile.settings().cardBack = "rainbow"
    UI.applySettings()
end

-- Cards look like the Mac's (feature 10): numbers in the Card Font (Friz Quadrata by default
-- since 2026-11-27; the packed bold font is "Honeycomb Bold"), the suit at 40% of the card's
-- width, a shadow under the card, and every picture really exists.
do
    local CV = ns.CardView
    local c = CV.create(UIParent, 72, 102)
    c:SetCard({ stats = { 7, 8, 5, 10 }, stars = 3, suit = "D" }, ns.Board.PLAYER, false)
    check(Profile.settings().cardFont == "friz" and c.nums[1]:GetFont() == "Fonts\\FRIZQT__.TTF",
          "numbers use Friz Quadrata by default")
    Profile.settings().cardFont = "default"
    UI.applySettings()
    check(c.nums[1]:GetFont() == CV.MEDIA .. "Fonts\\Nunito-ExtraBold.ttf", "Honeycomb Bold: the packed bold font")
    Profile.settings().cardFont = "friz"
    UI.applySettings()
    check(c.nums[4]:GetText() == "A" and c.nums[1]:IsShown(), "numbers show (A for 10)")
    check(c.shadow and c.shadow:IsShown(), "a shadow under the card")
    -- Pollination/Smoked Out: printed numbers stay, the modifier is only the badge.
    for _, mod in ipairs({ 2, -2 }) do
        c:SetCard(c.data, ns.Board.PLAYER, false, mod)
        check(c.nums[1]:GetText() == "7" and c.nums[4]:GetText() == "A", "modifier leaves the numbers as printed")
        check(c.modText:IsShown() and c.modText:GetText() == (mod > 0 and "+2" or "-2"), "modifier badge")
    end
    c:SetCard(c.data, ns.Board.PLAYER, true)
    check(not c.nums[1]:IsShown(), "face down hides the numbers")
    for _, f in ipairs({ "Fonts/Nunito-ExtraBold.ttf", "Fonts/Nunito-OFL.txt", "card_shadow.tga", "suit_S.tga",
                         "suit_H.tga", "suit_D.tga", "suit_C.tga", "star.tga", "card_mask.tga", "card_edge.tga" }) do
        check(io.open("Honeycomb/Media/" .. f, "rb"), "missing Media/" .. f)
    end
end

-- Stats window: rows, and Reset Stats asks first.
do
    ns.Games.select("honeycomb")
    local sb = UI._test.statsButton()   -- on Honeycomb's toolbar (Leah, 2026-11-28)
    sb:GetScript("OnClick")(sb)
    check(HoneycombStatsFrame:IsShown(), "View Stats opens the Stats window")
    local S = ns.StatsWindow._test
    check(S.rows[1][1].label:GetText() == L.gamesPlayed, "first row")
    check(S.rows[2][1].label:GetText() == L.statCardsUnlockedLabel, "collection column")
    check(S.watermark:IsShown(), "the bee shows")
    Profile.settings().hideBee = true
    ns.StatsWindow.refresh()
    check(not S.watermark:IsShown(), "Hide the Bee")
    Profile.settings().hideBee = false
    S.reset:GetScript("OnClick")()
    check(W.acceptPopup("HONEYCOMB_RESET_STATS"), "Reset asks first")
    check(Stats.get().gamesPlayed == 0, "stats reset")
end

-- Honey Mode off: captures aren't held for the gold highlight.
do
    Profile.settings().honeyMode = false
    UI.applySettings()
    local seen = false
    for _ = 1, 20 do
        UI.newMatch()
        local m = UI.match
        while m.state == "playing" and not seen do
            if playerTurn(m) and m.state == "playing" then
                local before = {}
                for i = 1, 9 do before[i] = select(2, Board.cell(m.board, i)) end
                T.onHandClick(1)
                local cell = Board.empties(m.board)[1]
                T.onCellClick(cell)
                local flipped = false
                for i = 1, 9 do if before[i] and before[i] ~= select(2, Board.cell(m.board, i)) then flipped = true end end
                if flipped then
                    local f = Board.flags(m.board)
                    if not (f.lastSame or f.lastPlus or f.lastAce or f.lastCombo > 0) then
                        check(T.heldOwners() == nil, "no hold without Honey Mode or a banner")
                        seen = true
                    end
                end
            end
        end
        if seen then break end
    end
    check(seen, "never saw a plain capture")
    Profile.settings().honeyMode = true
    UI.applySettings()
end

-- A finished match is recorded in the statistics. (Leaving the unfinished match from
-- the test above counts as a loss, so clear the stats after that.)
do
    UI.quitMatch()
    Stats.reset()
    UI.newMatch()
    local m = UI.match
    local n = 0
    while m.state ~= "over" do
        n = n + 1
        check(n < 4000, "match stuck")
        if m:isPlayerTurn() and not T.isBusy() and not T.playerCards[1].back:IsShown() then
            T.onHandClick(1)
            T.onCellClick(Board.empties(m.board)[1])
        end
        W.advance(0.1)
    end
    local s = Stats.get()
    check(s.gamesPlayed == 1, "the match is counted")
    check(s.matchesWon + s.matchesLost + s.matchesDrawn == 1, "with its result")
    check(s.cardsCaptured == m.capturedThisMatch, "cards flipped are counted")
    W.advance(1.6)
    -- (Earlier tests' matches can queue streak banners; the box waits for them.)
    for _ = 1, 20 do if ns.Banner.isShowing() then W.advance(1) end end
    check(T.postGame():IsShown(), "result box")
end

print(("Helpers tests passed (%d checks)"):format(checks))
W.checkCalls()   -- no new unmodelled WoW calls (review 2, #9)
print("HELPERS SMOKE TEST PASSED")
