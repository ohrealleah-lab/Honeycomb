-- A small fake of the WoW API, enough to load the whole addon outside the game and
-- click through it. Every widget accepts any method call (unknown ones do nothing), so
-- the tests catch Lua errors and logic bugs, not how things look. Run from wow/.
local W = {}

local clock = 0           -- seconds of fake game time
W.frames = {}             -- every frame created, in order
W.timers = {}
W.cursor = { 0, 0 }
W.calls = {}              -- WoW methods the addon called that the fake doesn't model

local function newObject(kind, parent)
    local o = { _kind = kind, _parent = parent, _shown = true, _scripts = {}, _events = {},
                _text = nil, _alpha = 1, _scale = 1, _mouseOver = false }
    return setmetatable(o, { __index = function(t, k)
        -- Any WoW method we don't model (they start with a capital) is a no-op returning
        -- nothing; any other missing field is nil, like on a real widget.
        -- Each is noted, so W.checkCalls can show a new one in review (review 2, #9).
        if type(k) == "string" and k:match("^%u") then
            W.calls[k] = true
            return function() end
        end
        return nil
    end })
end

local Widget = {}
-- Like WoW, a frame becoming visible or hidden also fires OnShow/OnHide on its shown
-- children (they become visible or hidden with it).
local function cascade(o, script)
    for _, c in ipairs(o._children or {}) do
        if c._shown then
            if c._scripts[script] then c._scripts[script](c) end
            cascade(c, script)
        end
    end
end
local function parentVisible(o) return not o._parent or not o._parent.IsVisible or o._parent:IsVisible() end
function Widget.Show(o)
    local was = o._shown
    o._shown = true
    if not was and parentVisible(o) then
        if o._scripts.OnShow then o._scripts.OnShow(o) end
        cascade(o, "OnShow")
    end
end
function Widget.Hide(o)
    local was = o._shown
    o._shown = false
    if was and parentVisible(o) then
        if o._scripts.OnHide then o._scripts.OnHide(o) end
        cascade(o, "OnHide")
    end
end
function Widget.IsShown(o) return o._shown end
function Widget.IsVisible(o) return o._shown and (not o._parent or not o._parent.IsVisible or o._parent:IsVisible()) end
function Widget.SetShown(o, v) if v then o:Show() else o:Hide() end end
function Widget.SetScript(o, name, fn) o._scripts[name] = fn end
function Widget.GetScript(o, name) return o._scripts[name] end
-- Like WoW, a hooked script runs after the one already set.
function Widget.HookScript(o, name, fn)
    local before = o._scripts[name]
    o._scripts[name] = function(...)
        if before then before(...) end
        fn(...)
    end
end
function Widget.RegisterEvent(o, e) o._events[e] = true end
function Widget.RegisterUnitEvent(o, e) o._events[e] = true end
function Widget.UnregisterEvent(o, e) o._events[e] = nil end
function Widget.SetText(o, t) o._text = t end
function Widget.SetTextColor(o, r, g, b, a) o._textColor = { r, g, b, a or 1 } end
function Widget.GetTextColor(o)
    local c = o._textColor or { 1, 1, 1, 1 }
    return c[1], c[2], c[3], c[4]
end
function Widget.GetText(o) return o._text end
function Widget.SetAlpha(o, a) o._alpha = a end
function Widget.GetAlpha(o) return o._alpha end
function Widget.SetScale(o, s) o._scale = s end
function Widget.GetScale(o) return o._scale end
-- Like WoW, a frame's effective scale is its own times its parent's.
function Widget.GetEffectiveScale(o)
    local p = o._parent
    return o._scale * (p and p.GetEffectiveScale and p:GetEffectiveScale() or 1)
end
-- Only the last anchor is kept. Position is known (GetLeft, GetTop, GetCenter, in the
-- frame's own units like WoW) for a frame anchored to UIParent's BOTTOMLEFT, or by
-- "CENTER" alone (the middle of UIParent), which is how the windows are placed.
function Widget.SetPoint(o, point, rel, relPoint, x, y)
    o._point = { point = point, rel = rel, relPoint = relPoint, x = x or 0, y = y or 0 }
end
function Widget.ClearAllPoints(o) o._point = nil end
function Widget.GetCenter(o)
    local p, w, h = o._point, o._width, o._height
    if not (p and w and h) then return nil end
    if p.point == "CENTER" and p.rel == nil then
        return UIParent._width / (2 * o._scale), UIParent._height / (2 * o._scale)
    end
    if p.rel ~= UIParent or p.relPoint ~= "BOTTOMLEFT" then return nil end
    if p.point == "TOPLEFT" then return p.x + w / 2, p.y - h / 2 end
    if p.point == "CENTER" then return p.x, p.y end
    return nil
end
function Widget.GetLeft(o)
    local cx = o:GetCenter()
    return cx and cx - o._width / 2
end
function Widget.GetTop(o)
    local _, cy = o:GetCenter()
    return cy and cy + o._height / 2
end
-- Like WoW, a hidden frame is never under the mouse.
function Widget.IsMouseOver(o) return o._mouseOver and o:IsVisible() end
function Widget.CreateTexture(o) return W.make("Texture", o) end
function Widget.CreateFontString(o) return W.make("FontString", o) end
function Widget.CreateAnimationGroup(o) return W.make("AnimationGroup", o) end
function Widget.GetParent(o) return o._parent end
function Widget.CreateAnimation(o) return W.make("Animation", o) end
function Widget.GetStringHeight(o) return 14 end
-- A button's own text, for sizing buttons to their words.
function Widget.GetFontString(o)
    return { GetStringWidth = function() return #(o._text or "") * 7 end }
end
-- About 7 units per letter, like WoW's normal font.
function Widget.GetStringWidth(o) return #(o._text or "") * 7 end
-- WoW's width of the whole text, ignoring any width limit (what the rules bar measures).
function Widget.GetUnboundedStringWidth(o) return #(o._text or "") * 7 end
function Widget.SetWidth(o, w) o._width = w end
function Widget.GetWidth(o) return o._width end
function Widget.SetSize(o, w, h) o._width, o._height = w, h end
function Widget.SetHeight(o, h) o._height = h end
function Widget.GetHeight(o) return o._height end
function Widget.EnableMouse(o, v) o._mouse = v and true or false end
function Widget.IsMouseEnabled(o) return o._mouse == true end
function Widget.SetChecked(o, v) o._checked = v and true or false end
function Widget.GetChecked(o) return o._checked == true end
function Widget.SetEnabled(o, v) o._enabled = v and true or false end
function Widget.IsEnabled(o) return o._enabled ~= false end
function Widget.AddLine(o, text) o._lines = o._lines or {}; o._lines[#o._lines + 1] = text end
function Widget.SetOwner(o) o._lines = {} end
function Widget.GetFrameLevel(o) return o._level or 1 end
function Widget.SetFrameLevel(o, l) o._level = l end
-- Layers, so a test can check WoW's own boxes (DIALOG) sit above ours (feature 19).
W.STRATA = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6,
             FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }
function Widget.SetFrameStrata(o, s) assert(W.STRATA[s], "no such strata: " .. tostring(s)); o._strata = s end
function Widget.GetFrameStrata(o) return o._strata or "MEDIUM" end
function Widget.SetColorTexture(o, r, g, b, a) o._color = { r, g, b, a or 1 } end
function Widget.SetVertexColor(o, r, g, b, a) o._vertex = { r, g, b, a or 1 } end
-- Sliders and scroll frames, like WoW's: a value kept within its range runs OnValueChanged.
function Widget.SetMinMaxValues(o, lo, hi) o._min, o._max = lo, hi end
function Widget.GetMinMaxValues(o) return o._min or 0, o._max or 0 end
function Widget.SetValue(o, v)
    v = math.max(o._min or 0, math.min(o._max or 0, v))
    o._value = v
    if o._scripts.OnValueChanged then o._scripts.OnValueChanged(o, v) end
end
function Widget.GetValue(o) return o._value or 0 end
function Widget.SetVerticalScroll(o, v) o._vscroll = v end
function Widget.GetVerticalScroll(o) return o._vscroll or 0 end
function Widget.SetTexture(o, file) o._texture = file end
function Widget.GetTexture(o) return o._texture end
function Widget.SetFont(o, font, size, flags) o._font = { font, size, flags } end
function Widget.GetFont(o)
    if o._font then return o._font[1], o._font[2], o._font[3] end
    if o._kind == "FontString" then return "Fonts\\FRIZQT__.TTF", 14, "" end
end
-- Keyboard: whether a frame listens to keys, and whether it passes them on to the game
-- (code review 4, #2).
function Widget.EnableKeyboard(o, v) o._keyboard = v and true or false end
function Widget.IsKeyboardEnabled(o) return o._keyboard == true end
function Widget.SetPropagateKeyboardInput(o, v) o._propagate = v and true or false end
function Widget.GetPropagateKeyboardInput(o) return o._propagate == true end
function Widget.Play(o) o._playing = true; o._plays = (o._plays or 0) + 1 end
function Widget.Stop(o) o._playing = false end

function W.make(kind, parent)
    local o = newObject(kind, parent)
    if parent then
        parent._children = parent._children or {}
        parent._children[#parent._children + 1] = o
    end
    for k, fn in pairs(Widget) do o[k] = fn end
    W.frames[#W.frames + 1] = o
    return o
end

-- Global WoW API used by the addon.
function W.install()
    UIParent = W.make("Frame")
    UIParent:SetSize(1024, 768)   -- WoW's usual UI size in its own units
    UISpecialFrames = {}
    GameTooltip = W.make("GameTooltip")
    StaticPopupDialogs = {}
    W.popups = {}
    StaticPopup_Show = function(name, a, b, data)
        W.popups[#W.popups + 1] = { name = name, data = data }
    end
    tinsert = table.insert
    DEFAULT_CHAT_FRAME = { AddMessage = function(_, msg) print("  chat> " .. tostring(msg)) end }
    SlashCmdList = {}
    CreateFrame = function(kind, name, parent, template)
        local f = W.make(kind, parent)
        if name then _G[name] = f end
        -- Fields real templates provide.
        if template == "BasicFrameTemplateWithInset" then
            f.TitleText = W.make("FontString", f)
            f.Bg = W.make("Texture", f)
            f.Inset = W.make("Frame", f)
            f.Inset.Bg = W.make("Texture", f.Inset)
            -- Forever's version puts the inner panel's picture and lines on the frame itself
            -- (a global-named one too, to test both lookups).
            f.InsetBg = W.make("Texture", f)
            f.InsetBorderTop = W.make("Texture", f)
            if name then _G[name .. "InsetBorderLeft"] = W.make("Texture", f) end
        end
        return f
    end
    GetTime = function() return clock end
    GetTimePreciseSec = function() return os.clock() end
    debugprofilestop = function() return os.clock() * 1000 end
    GetCursorPosition = function() return W.cursor[1], W.cursor[2] end
    -- The left mouse button: held by default, as it is while a test drags a card. A test sets
    -- W.mouseDown = false to let go without WoW's OnDragStop (review 3, #6).
    W.mouseDown = true
    IsMouseButtonDown = function() return W.mouseDown end
    -- A test sets W.inCombat = true for WoW's combat lockdown (code review 4, #2).
    InCombatLockdown = function() return W.inCombat == true end
    C_Timer = { After = function(sec, fn) W.timers[#W.timers + 1] = { at = clock + sec, fn = fn } end }
end

-- Clicks "OK" on the question of that name: the addon's own in-window question
-- (UI/Confirm.lua) if it's the one up, else the most recent WoW popup of that name.
function W.acceptPopup(name)
    if W.ns and W.ns.Confirm and W.ns.Confirm.accept(name) then return true end
    for k = #W.popups, 1, -1 do
        local p = W.popups[k]
        if p.name == name then
            table.remove(W.popups, k)
            StaticPopupDialogs[name].OnAccept(nil, p.data)
            return true
        end
    end
    return false
end

-- Types text into an edit box and fires its OnTextChanged script (as WoW does).
function W.type(box, text)
    box:SetText(text)
    if box._scripts.OnTextChanged then box._scripts.OnTextChanged(box, true) end
end

function W.fire(event, ...)
    for _, f in ipairs(W.frames) do
        if f._events[event] and f._scripts.OnEvent then f._scripts.OnEvent(f, event, ...) end
    end
end

-- Advances fake time by `seconds` in 1/60 s frames, running OnUpdate scripts of shown
-- frames and due timers.
function W.advance(seconds)
    local steps = math.max(1, math.floor(seconds * 60 + 0.5))
    for _ = 1, steps do
        clock = clock + 1 / 60
        for _, f in ipairs(W.frames) do
            if f._shown and f._scripts.OnUpdate then f._scripts.OnUpdate(f, 1 / 60) end
        end
        local due = {}
        for k = #W.timers, 1, -1 do
            if W.timers[k].at <= clock then table.insert(due, 1, table.remove(W.timers, k)) end
        end
        for _, t in ipairs(due) do t.fn() end
    end
end

-- What WoW does to saved data between sessions: the table is written out as Lua text
-- (WTF/.../SavedVariables/Honeycomb.lua) and read back at the next login. Returns the copy.
function W.saveAndReload(t)
    local function write(v, out)
        local kind = type(v)
        if kind == "table" then
            out[#out + 1] = "{"
            for k, x in pairs(v) do
                out[#out + 1] = "["
                write(k, out)
                out[#out + 1] = "]="
                write(x, out)
                out[#out + 1] = ","
            end
            out[#out + 1] = "}"
        elseif kind == "string" then
            out[#out + 1] = string.format("%q", v)
        elseif kind == "number" or kind == "boolean" then
            out[#out + 1] = tostring(v)
        else
            out[#out + 1] = "nil"   -- WoW doesn't save functions or frames
        end
    end
    local out = {}
    write(t, out)
    return assert(loadstring("return " .. table.concat(out)))()
end

-- Every WoW method the addon called that this fake only pretends to have (it does
-- nothing) must be on the list in tests/wow_calls.lua. A new one stops the test, so it gets
-- a look (does it exist on Forever and Retail? does the fake need to model it?) instead of
-- passing silently. Each smoke test calls this at its end.
function W.checkCalls()
    local known = dofile("tests/wow_calls.lua")
    local new = {}
    for k in pairs(W.calls) do if not known[k] then new[#new + 1] = k end end
    table.sort(new)
    if #new > 0 then
        error("WoW calls the fake doesn't model (check them, then add them to tests/wow_calls.lua): "
              .. table.concat(new, ", "), 2)
    end
end

-- Loads the addon the way WoW does: every file listed in the TOC, in order.
function W.loadAddon()
    local ns = {}
    for line in io.lines("Honeycomb/Honeycomb_Mainline.toc") do
        if not line:match("^##") and line:match("%S") then
            local path = "Honeycomb/" .. line:gsub("\\", "/"):gsub("%s+$", "")
            assert(loadfile(path))("Honeycomb", ns)
        end
    end
    W.ns = ns
    return ns
end

return W
