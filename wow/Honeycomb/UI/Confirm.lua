-- Questions inside the addon's own windows ("Steal this card?", "Quit Match?", "Start a new
-- game?", "Reset Statistics?", "Start Over?"), instead of WoW's shared pop-ups at the top of
-- the screen (Leah, 2026-11-26). Each looks like the You Win! box: a dark box with a gold
-- title, centred over its window, with OK and Cancel. While it's up the window behind it is
-- blocked; Escape counts as Cancel. Not using WoW's StaticPopup also keeps Honeycomb away
-- from Blizzard's shared pop-up code (a source of "blocked action" warnings).
--
--   Confirm.register(key, { parent = frame or function() return frame end,
--       title = "...", body = "..." (optional), accept = "OK text", cancel = "Cancel text",
--       onAccept = function(data) end, onCancel = function(data) end (optional) })
--   Confirm.show(key, data)
local _, ns = ...
local Confirm = {}
ns.Confirm = Confirm

local specs = {}
local overlays = {}   -- parent frame -> its overlay
Confirm.current = nil -- { key, data, overlay } while a question is up

local function hide(o)
    o:Hide()
    if Confirm.current and Confirm.current.overlay == o then Confirm.current = nil end
end

local function answer(o, accepted)
    local cur = Confirm.current
    hide(o)
    if not (cur and cur.overlay == o) then return end
    local spec = specs[cur.key]
    if not spec then return end
    if accepted then
        if spec.onAccept then spec.onAccept(cur.data) end
    elseif spec.onCancel then
        spec.onCancel(cur.data)
    end
end

-- One overlay per window: covers it (blocking clicks), with the question box in the middle.
local function overlayFor(parent)
    if overlays[parent] then return overlays[parent] end
    local o = CreateFrame("Frame", nil, parent)
    o:SetAllPoints()
    o:SetFrameLevel(parent:GetFrameLevel() + 220)
    o:EnableMouse(true)
    local dim = o:CreateTexture(nil, "BACKGROUND")
    dim:SetAllPoints()
    dim:SetColorTexture(0, 0, 0, 0.25)

    local box = CreateFrame("Frame", nil, o)
    box:SetWidth(340)
    box:SetPoint("CENTER", o, "CENTER", 0, 10)
    box:SetFrameLevel(o:GetFrameLevel() + 1)
    ns.Banner.roundedBox(box, 0.85)   -- round corners, like the banners (Leah, 2026-11-28)
    o.title = box:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    o.title:SetPoint("TOP", 0, -18)
    o.title:SetWidth(310)
    o.title:SetTextColor(1, 0.85, 0)
    o.body = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    o.body:SetPoint("TOP", o.title, "BOTTOM", 0, -10)
    o.body:SetWidth(310)
    o.ok = CreateFrame("Button", nil, box, "UIPanelButtonTemplate")
    o.ok:SetSize(130, 26)
    ns.Games.fitButton(o.ok)
    o.ok:SetPoint("BOTTOMRIGHT", box, "BOTTOM", -4, 16)
    o.ok:SetScript("OnClick", function() answer(o, true) end)
    o.cancel = CreateFrame("Button", nil, box, "UIPanelButtonTemplate")
    o.cancel:SetSize(130, 26)
    ns.Games.fitButton(o.cancel)
    o.cancel:SetPoint("BOTTOMLEFT", box, "BOTTOM", 4, 16)
    o.cancel:SetScript("OnClick", function() answer(o, false) end)
    o.box = box

    -- Escape answers Cancel; every other key goes on to the game (so you can still move).
    -- WoW protects the key-passing call in combat, where the window can now stay open
    -- (Auto-Close > Entering Combat off), so keys are let through from the moment a question
    -- shows (Confirm.show), not just after the first key press (code review 4, #2).
    o:EnableKeyboard(true)
    o:SetScript("OnKeyDown", function(self, key)
        local isEscape = (key == "ESCAPE")
        if self.SetPropagateKeyboardInput and not (InCombatLockdown and InCombatLockdown()) then
            self:SetPropagateKeyboardInput(not isEscape)
        end
        if isEscape then answer(o, false) end
    end)
    o:Hide()
    overlays[parent] = o
    return o
end

function Confirm.register(key, spec)
    specs[key] = spec
end

-- Shows question `key` over its window; `data` goes to its onAccept.
function Confirm.show(key, data)
    local spec = specs[key]
    if not spec then return end
    local parent = type(spec.parent) == "function" and spec.parent() or spec.parent
    if not parent then return end
    if Confirm.current then answer(Confirm.current.overlay, false) end   -- the old one: Cancel
    local o = overlayFor(parent)
    o.title:SetText(spec.title)
    o.body:SetText(spec.body or "")
    o.ok:SetText(spec.accept)
    o.cancel:SetText(spec.cancel)
    local h = 18 + o.title:GetStringHeight() + 16 + 26 + 18
    if spec.body and spec.body ~= "" then h = h + 10 + o.body:GetStringHeight() end
    o.box:SetHeight(h)
    Confirm.current = { key = key, data = data, overlay = o }
    -- Out of combat: listen for Escape, and pass every key on to the game from the start.
    -- In combat WoW won't let us set that, so the question doesn't listen to keys at all
    -- (Escape then just closes the window, as usual): a fight's keys always reach the game.
    if InCombatLockdown and InCombatLockdown() then
        pcall(o.EnableKeyboard, o, false)
    else
        o:EnableKeyboard(true)
        if o.SetPropagateKeyboardInput then o:SetPropagateKeyboardInput(true) end
    end
    o:Show()
end

function Confirm.isShown(key)
    return Confirm.current ~= nil and (key == nil or Confirm.current.key == key)
end

-- For the offline tests: answer question `key` (OK or Cancel), if it's the one up.
function Confirm.accept(key)
    local cur = Confirm.current
    if not cur or cur.key ~= key then return false end
    answer(cur.overlay, true)
    return true
end
function Confirm.cancel()
    if Confirm.current then answer(Confirm.current.overlay, false) end
end
