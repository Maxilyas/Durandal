-- Minimal WoW Forever client mock for running Durandal under Lua 5.1.
-- Widget methods are checked against the real client's documented API
-- (apidata.lua): calling a method that does not exist there is an error.
-- Secret values are userdata that raise on arithmetic / concat / ordering /
-- indexing, and widget methods reject them unless documented as accepting.
dofile(TESTDIR .. "/apidata.lua")

local M = { time = 1000, combat = false, timers = {}, frames = {}, log = {}, unknownGlobals = {} }
MOCK = M

---------------------------------------------------------------------------
-- Secrets
---------------------------------------------------------------------------
local secretMT = {}
local function boom(op) return function() error("SECRET VALUE used in " .. op, 2) end end
for _, op in ipairs({ "__add", "__sub", "__mul", "__div", "__mod", "__pow", "__unm", "__concat", "__lt", "__le", "__call", "__index", "__newindex", "__len" }) do
    secretMT[op] = boom(op)
end
secretMT.__tostring = function() error("SECRET VALUE used in tostring", 2) end
local secrets = setmetatable({}, { __mode = "k" })
function M.secret(real)
    local u = newproxy(true)
    local mt = getmetatable(u)
    for k, v in pairs(secretMT) do mt[k] = v end
    secrets[u] = { real = real }
    return u
end
function issecretvalue(v) return type(v) == "userdata" and secrets[v] ~= nil end
local function reveal(v) if issecretvalue(v) then return secrets[v].real end return v end
M.revealed = reveal              -- for the tests only
-- Hidden values: in combat, and for the whole of a restricted place (PvP match).
local function S(v) if M.combat or M.restricted then return M.secret(v) end return v end

local ACCEPT_SECRET = {
    SetValue = true, SetMinMaxValues = true, SetFormattedText = true, SetText = true, SetAlpha = true,
    SetTexture = true, SetCooldownFromDurationObject = true, SetTimerDuration = true, SetVertexColor = true,
    SetAlphaFromBoolean = true,
}

---------------------------------------------------------------------------
-- Widgets
---------------------------------------------------------------------------
local EXTRA_METHODS = { -- valid but outside the generated widget docs (Lua mixins / legacy)
    SetShown = true, SetObeyStepOnDrag = true,
}
local Widget = {}
local function newWidget(kind, parent, name)
    local w = { __kind = kind, __parent = parent, __shown = true, __scripts = {}, __points = {}, __w = 0, __h = 0, __level = 1, __alpha = 1, __scale = 1 }
    if name then _G[name] = w end
    M.frames[#M.frames + 1] = w
    return setmetatable(w, Widget)
end

local impl = {}
M.impl = impl                -- tests/tools/render_options.lua completes it
function impl:CreateTexture() return newWidget("Texture", self) end
function impl:CreateFontString() return newWidget("FontString", self) end
function impl:CreateLine() return newWidget("Line", self) end
function impl:SetStartPoint(point, to, x, y) self.__from = { point, to, x or 0, y or 0 } end
function impl:SetEndPoint(point, to, x, y) self.__to = { point, to, x or 0, y or 0 } end
function impl:SetThickness(size) self.__thick = size end
function impl:CreateAnimationGroup()
    local group = newWidget("AnimationGroup", self)
    self.__groups = self.__groups or {}
    self.__groups[#self.__groups + 1] = group
    return group
end
function impl:CreateAnimation(kind) return newWidget(kind or "Animation", self) end
function impl:SetScript(name, fn) self.__scripts[name] = fn end
function impl:GetScript(name) return self.__scripts[name] end
function impl:HookScript(name, fn)
    local before = self.__scripts[name]
    self.__scripts[name] = before and function(...) before(...) fn(...) end or fn
end
function impl:RegisterEvent(event)
    if not API_EVENTS[event] then error("Attempt to register unknown event \"" .. tostring(event) .. "\"", 2) end
    self.__events = self.__events or {}
    self.__events[event] = true
end
function impl:RegisterUnitEvent(event, unit1, unit2)
    if not API_EVENTS[event] then error("Attempt to register unknown event \"" .. tostring(event) .. "\"", 2) end
    self.__events = self.__events or {}
    self.__events[event] = { [unit1] = true, [unit2 or unit1] = true }
end
function impl:UnregisterEvent(event) if self.__events then self.__events[event] = nil end end
function impl:Show() self.__shown = true end
function impl:Hide() self.__shown = false end
function impl:SetShown(s) self.__shown = s and true or false end
function impl:IsShown() return self.__shown end
function impl:IsVisible() return self.__shown end
function impl:SetSize(w, h) assert(type(w) == "number" and type(h) == "number", "SetSize needs numbers") self.__w, self.__h = w, h end
function impl:SetWidth(w) assert(type(w) == "number") self.__w = w end
function impl:SetHeight(h) assert(type(h) == "number") self.__h = h end
function impl:GetWidth() return self.__w end
function impl:GetHeight() return self.__h end
function impl:GetSize() return self.__w, self.__h end
function impl:SetPoint(point, ...) assert(type(point) == "string", "SetPoint: point must be a string") self.__points[#self.__points + 1] = { point, ... } end
function impl:ClearAllPoints() self.__points = {} end
function impl:SetAllPoints() self.__points = { { "ALL" } } end
function impl:GetFrameLevel() return self.__level end
function impl:SetFrameLevel(l) assert(type(l) == "number" and l >= 0, "bad frame level") self.__level = l end
function impl:SetAlpha(a) self.__alpha = a end
function impl:GetAlpha() return self.__alpha end
function impl:SetIgnoreParentAlpha(on) assert(type(on) == "boolean") self.__ownAlpha = on end
-- M.alpha255: a client where these two opacities go from 0 to 255.
function impl:SetAlphaFromBoolean(value, ifTrue, ifFalse)
    local chosen = reveal(value) and (ifTrue or 1) or (not reveal(value) and (ifFalse or 0)) or 0
    if M.alpha255 then chosen = chosen / 255 end
    chosen = math.max(0, math.min(1, chosen))
    self.__alpha = issecretvalue(value) and M.secret(chosen) or chosen
end
function impl:SetScale(s) assert(type(s) == "number" and s > 0) self.__scale = s end
function impl:GetScale() return self.__scale end
function impl:GetEffectiveScale() return self.__scale end
-- Geometry: enough of the anchoring rules to place the HUD's frames (scale 1).
local function anchorXY(point, w, h)
    local x, y = w / 2, h / 2
    if point:find("LEFT") then x = 0 elseif point:find("RIGHT") then x = w end
    if point:find("TOP") then y = h elseif point:find("BOTTOM") then y = 0 end
    return x, y
end
local function rect(f, depth)
    depth = depth or 0
    if f == UIParent or f == nil or depth > 40 then return 0, 0, 1024, 768 end
    local pts = f.__points
    if not pts or #pts == 0 then
        local l, b = rect(f.__parent, depth + 1)
        return l, b, f.__w, f.__h
    end
    if pts[1][1] == "ALL" then return rect(f.__parent, depth + 1) end
    local function resolve(p)
        local point, a, b, c, d = p[1], p[2], p[3], p[4], p[5]
        local rel, relPoint, x, y
        if type(a) == "table" then
            rel = a
            if type(b) == "string" then relPoint, x, y = b, c or 0, d or 0 else relPoint, x, y = point, b or 0, c or 0 end
        else
            rel, relPoint, x, y = f.__parent, point, a or 0, b or 0
        end
        local rl, rb, rw, rh = rect(rel, depth + 1)
        local ax, ay = anchorXY(relPoint, rw, rh)
        return rl + ax + x, rb + ay + y
    end
    local px, py = resolve(pts[1])
    local w, h = f.__w, f.__h
    if #pts >= 2 then
        local qx, qy = resolve(pts[2])
        local p1, p2 = pts[1][1], pts[2][1]
        if (p1:find("LEFT") and p2:find("RIGHT")) or (p1:find("RIGHT") and p2:find("LEFT")) then w = math.abs(qx - px) end
        if (p1:find("TOP") and p2:find("BOTTOM")) or (p1:find("BOTTOM") and p2:find("TOP")) then h = math.abs(qy - py) end
    end
    local ox, oy = anchorXY(pts[1][1], w, h)
    return px - ox, py - oy, w, h
end
M.rect = rect
function impl:GetLeft() local l = rect(self) return l end
function impl:GetBottom() local _, b = rect(self) return b end
function impl:GetRight() local l, _, w = rect(self) return l + w end
function impl:GetTop() local _, b, _, h = rect(self) return b + h end
function impl:GetCenter() local l, b, w, h = rect(self) return l + w / 2, b + h / 2 end
function impl:GetNumPoints() return #self.__points end
function impl:EnableMouse(on) self.__mouse, self.__clicks = on and true or false, on and true or false end
function impl:SetMouseClickEnabled(on) self.__clicks = on and true or false end
function impl:SetMouseMotionEnabled(on) self.__mouse = on and true or false end
function impl:EnableMouseWheel(on) self.__wheel = on and true or false end
-- M.mouse: the frame under the cursor (and so are the ones it sits in).
function impl:IsMouseOver()
    local f = M.mouse
    while f do if f == self then return true end f = f.__parent end
    return false
end
function M.point(frame)
    local old = M.mouse
    if old and old.__scripts.OnLeave then old.__scripts.OnLeave(old) end
    M.mouse = frame
    if frame and frame.__scripts.OnEnter then frame.__scripts.OnEnter(frame, true) end
end
function impl:IsMouseEnabled() return self.__mouse or false end
function impl:GetParent() return self.__parent end
function impl:GetStatusBarTexture() self.__fill = self.__fill or newWidget("Texture", self) return self.__fill end
function impl:SetStatusBarTexture(t) self.__bartex = t end
function impl:SetText(t) self.__text = t end
function impl:GetText() return self.__text or "" end
function impl:SetFormattedText(fmt, ...)
    local args = { ... }
    for i = 1, select("#", ...) do args[i] = reveal(args[i]) end
    self.__text = string.format(fmt, unpack(args, 1, select("#", ...)))
end
function impl:SetFont(file, size, flags) assert(type(file) == "string" and type(size) == "number", "SetFont args") return true end
function impl:GetFont() return "Fonts\\ARIALN.TTF", 12, "" end
function impl:SetValue(v) self.__value = v end
function impl:GetValue() return self.__value or 0 end
function impl:SetMinMaxValues(a, b) self.__min, self.__max = a, b end
function impl:Play() self.__playing = true end
function impl:Stop() self.__playing = false end
function impl:IsPlaying() return self.__playing or false end
function impl:SetCooldown(start, duration)
    assert(type(start) == "number" and type(duration) == "number", "SetCooldown needs plain numbers")
    self.__cd = { start, duration }
end
function impl:Clear() self.__cd = nil end
function impl:SetCooldownFromDurationObject(obj) assert(type(obj) == "table" and obj.__duration, "not a duration object") self.__cd = obj end
function impl:SetTimerDuration(obj) assert(type(obj) == "table" and obj.__duration, "not a duration object") self.__timer = obj end
function impl:SetTexture(t) self.__texture = t end
-- Seen in game: a texture coloured by a gradient ignores its own SetAlpha
-- (only the alpha of the frames above it counts).
function impl:SetGradient() self.__gradient = true end
-- Opacity on screen: own alpha and every parent's, 0 when hidden.
-- Seen in game too (video of a fight): a frame whose alpha is a hidden value
-- vanishes on the next frame of an animation playing on one of its parents.
function M.visibleAlpha(w)
    local alpha, hiddenValue = 1, false
    while w and w ~= UIParent do
        if not rawget(w, "__shown") then return 0 end
        if hiddenValue then
            for _, group in ipairs(rawget(w, "__groups") or {}) do
                if rawget(group, "__playing") then return 0 end
            end
        end
        if not rawget(w, "__gradient") then
            local own = rawget(w, "__alpha")
            if issecretvalue(own) then hiddenValue = true end
            alpha = alpha * reveal(own)
        end
        if rawget(w, "__ownAlpha") then return alpha end
        w = rawget(w, "__parent")
    end
    return alpha
end
function impl:SetColorTexture(r, g, b, a) assert(type(r) == "number" and type(g) == "number" and type(b) == "number", "SetColorTexture rgb") end
function impl:SetVertexColor(r, g, b, a) assert(r ~= nil and g ~= nil and b ~= nil, "SetVertexColor rgb") end
function impl:SetTextColor(r, g, b, a) assert(type(r) == "number" and type(g) == "number" and type(b) == "number", "SetTextColor rgb") end
function impl:SetStatusBarColor(r, g, b, a) assert(type(r) == "number" and type(g) == "number" and type(b) == "number", "SetStatusBarColor rgb") end
function impl:StartMoving() assert(not M.combat, "StartMoving in combat") self.__moving = true end
function impl:StopMovingOrSizing()
    if self.__moving then
        self.__moving = false
        -- the frame was following the cursor: it stays where it was dropped
        self.__points = { { "CENTER", UIParent, "BOTTOMLEFT", M.cursor.x, M.cursor.y } }
    end
end
function impl:SetThumbTexture(t) self.__thumb = t end
function impl:SetPointsOffset() end
function impl:GetObjectType() return self.__kind end

M.swallowed = {}
M.unknownMethods = {}
local function fail(msg)
    M.swallowed[#M.swallowed + 1] = msg
    error(msg, 3)
end
-- The game's aura buttons, and everything created inside them, are closed to
-- addon code while auras are hidden: in combat and for a whole PvP match.
local function forbidden(w)
    if not (M.combat or M.restricted) then return false end
    local depth = 0
    while w and depth < 20 do
        if rawget(w, "__kind") == "AuraButton" then return true end
        w = rawget(w, "__parent")
        depth = depth + 1
    end
    return false
end
local function forbid(key)
    local msg = "calling '" .. tostring(key) .. "' on bad self (Attempt to access forbidden object from code tainted by an AddOn)"
    M.forbiddenHits = (M.forbiddenHits or 0) + 1
    error(msg, 3)
end
Widget.__index = function(self, key)
    if type(key) == "string" and key:sub(1, 2) ~= "__" and (impl[key] or WIDGET_METHODS[key] or EXTRA_METHODS[key]) and forbidden(self) then
        return function() forbid(key) end
    end
    if impl[key] then
        return function(obj, ...)
            if not ACCEPT_SECRET[key] then
                for i = 1, select("#", ...) do
                    if issecretvalue((select(i, ...))) then fail("secret value passed to " .. key) end
                end
            end
            local results = { pcall(impl[key], obj, ...) }
            if not results[1] then fail(key .. ": " .. tostring(results[2])) end
            return unpack(results, 2, table.maxn(results))
        end
    end
    if type(key) == "string" and key:sub(1, 2) ~= "__" and (WIDGET_METHODS[key] or EXTRA_METHODS[key]) then
        return function(_, ...)
            if not ACCEPT_SECRET[key] then
                for i = 1, select("#", ...) do
                    if issecretvalue((select(i, ...))) then fail("secret value passed to " .. key) end
                end
            end
        end
    end
    if type(key) == "string" and key:match("^[A-Z]") then M.unknownMethods[key] = true end
    return nil
end

-- Native aura container mock --------------------------------------------
local auraButtonMethods = { SetIcon = true, SetDurationCooldown = true, SetDurationText = true, SetApplicationCount = true,
    SetDurationBar = true, SetApplicationBar = true, AddDispelTypeTexture = true }
local function newAuraButton(box)
    local b = newWidget("AuraButton", box)
    for name in pairs(auraButtonMethods) do
        b[name] = function(self, obj, options)
            if forbidden(self) then forbid(name) end
            assert(type(obj) == "table" and obj.__kind, name .. ": needs a script object")
            if name == "SetDurationText" and options ~= nil then assert(type(options) == "table") end
            if name == "SetApplicationBar" then
                assert(obj.__kind == "StatusBar" and type(options.maxApplications) == "number", "SetApplicationBar options")
                self.__applicationBar = { obj, options.minApplications or 0 }
            elseif name == "AddDispelTypeTexture" then
                assert(obj.__kind == "Texture" and options.style ~= nil, "AddDispelTypeTexture options")
            end
            M.log[#M.log + 1] = "aura." .. name
        end
    end
    return b
end
local function validateFilters(c)
    if c == nil then return end
    assert(type(c) == "table" and type(c.includeSpellIDs) == "table")
    for id, flag in pairs(c.includeSpellIDs) do assert(type(id) == "number" and flag == true, "includeSpellIDs must be a map id -> true") end
end
local function newAuraContainer(parent)
    local box = newWidget("AuraContainer", parent)
    box.slots, box.groups = {}, {}
    function box:AddAuraSlot(key, filter, options)
        assert(not M.combat, "AddAuraSlot in combat")
        assert(type(key) == "string" and key ~= "" and not self.slots[key])
        assert(filter == "HELPFUL|PLAYER" or filter == "HARMFUL|PLAYER" or filter == "HARMFUL|RAID", "filter " .. tostring(filter))
        validateFilters(options.candidateFilters)
        assert(options.sortMethod ~= nil)
        local button = newAuraButton(self)
        if options.initializeFrame then options.initializeFrame(button) end
        self.slots[key] = { button = button, enabled = true }
        return button
    end
    function box:AddAuraGroup(key, filter, options)
        assert(not M.combat, "AddAuraGroup in combat")
        assert(type(key) == "string" and not self.groups[key])
        validateFilters(options.candidateFilters)
        assert(type(options.layout) == "table")
        local group = { frames = {} }
        for i = 1, 10 do
            group.frames[i] = newAuraButton(self)
            if options.initializeFrame then options.initializeFrame(group.frames[i]) end
        end
        self.groups[key] = group
    end
    function box:SetAuraSlotEnabled(key, enabled) assert(self.slots[key], "no slot " .. tostring(key)) assert(type(enabled) == "boolean") self.slots[key].enabled = enabled end
    function box:SetAuraGroupEnabled(key, enabled) assert(self.groups[key]) assert(type(enabled) == "boolean") end
    function box:SetAuraGroupLayout(key, layout) assert(self.groups[key] and type(layout) == "table") end
    function box:SetAuraGroupCandidateFilters(key, c) assert(self.groups[key]) validateFilters(c) end
    function box:SetUnit(unit) assert(unit == "player" or unit == "target" or unit:match("^party[1-4]$")) self.unit = unit end
    function box:SetEnabled(e) self.enabled = e end
    function box:UpdateAllAuras() M.log[#M.log + 1] = "aura.UpdateAllAuras" end
    return box
end

---------------------------------------------------------------------------
-- Secure buttons. In a fight (or when the test says so) the game refuses to
-- show, hide, move, size or set up such a button, the frames it sits in and
-- the ones it is anchored to: refusals are listed in M.blocked.
---------------------------------------------------------------------------
M.blocked, M.secure, M.drivers = {}, {}, {}
local function within(frame, top)
    while frame do
        if frame == top then return true end
        frame = frame.__parent
    end
    return false
end
local function isProtected(frame)
    if frame == UIParent then return false end
    for _, button in ipairs(M.secure) do
        if within(button, frame) then return true end
        local up = button
        while up and up ~= UIParent do
            for _, p in ipairs(up.__points) do
                if type(p[2]) == "table" and p[2] ~= UIParent and within(p[2], frame) then return true end
            end
            up = up.__parent
        end
    end
    return false
end
for _, name in ipairs({ "Show", "Hide", "SetShown", "SetPoint", "ClearAllPoints", "SetAllPoints", "SetSize", "SetWidth", "SetHeight",
    "SetScale", "SetAttribute", "SetFrameLevel", "SetFrameStrata", "EnableMouse", "SetParent", "RegisterForClicks" }) do
    local plain = impl[name] or function() end
    impl[name] = function(self, ...)
        if #M.secure > 0 and (M.combat or M.protectedBlocked) and isProtected(self) then
            M.blocked[#M.blocked + 1] = name
            return
        end
        return plain(self, ...)
    end
end
local plainAttribute = impl.SetAttribute
function impl:SetAttribute(name, value)
    local before = #M.blocked
    plainAttribute(self, name, value)
    if #M.blocked == before then self.__attributes = self.__attributes or {} self.__attributes[name] = value end
end
-- "[@party1,exists] show; hide": looked at by the game whenever the group changes.
M.followers = {}
local function followGroup() for frame, n in pairs(M.followers) do frame.__shown = M.party[n] ~= nil end end
M.followGroup = followGroup
function UnregisterStateDriver(frame, state)
    assert(state == "visibility" and not M.combat)
    M.followers[frame] = nil
end
function RegisterStateDriver(frame, state, rule)
    local n = tostring(rule):match("^%[@party(%d),exists%] show; hide$")
    if n then
        assert(not M.combat, "RegisterStateDriver in combat")
        M.followers[frame] = tonumber(n)
        followGroup()
        return
    end
    assert(state == "visibility" and (rule == "[combat] hide; show" or rule == "[combat] show; hide"))
    M.drivers[#M.drivers + 1] = frame
    frame.__rule = rule
    if rule == "[combat] show; hide" then frame.__shown = M.combat end
end
-- The game's own handlers: short texts that it runs itself, also in a fight.
-- They only see frames through handles, and only those given to them.
local handles = setmetatable({}, { __mode = "k" })
local function handle(frame)
    if not frame then return nil end
    if handles[frame] then return handles[frame] end
    local h = {}
    function h:GetFrameRef(label) return handle((frame.__refs or {})[label]) end
    function h:GetAttribute(name) return (frame.__attributes or {})[name] end
    function h:GetParent() return handle(frame.__parent) end
    function h:Show() frame.__shown = true end
    function h:Hide() frame.__shown = false M.autoHide[frame] = nil end
    function h:RegisterAutoHide(ttl) assert(type(ttl) == "number") M.autoHide[frame] = { ttl = ttl, left = ttl, frames = { frame }, seen = false } end
    function h:AddToAutoHide(other) local a = M.autoHide[frame] a.frames[#a.frames + 1] = other.__frame end
    h.__frame = frame
    handles[frame] = h
    return h
end
M.autoHide = {}
local environments = setmetatable({}, { __mode = "k" })
local function run(header, arguments, body, ...)
    local env = environments[header]
    if not env then env = { tonumber = tonumber, pairs = pairs, ipairs = ipairs } env.owner = handle(header) environments[header] = env end
    local fn = assert(loadstring("local " .. arguments .. " = ... " .. body))
    return setfenv(fn, env)(...)
end
local function isSecure(frame) for _, f in ipairs(M.secure) do if f == frame then return true end end return false end
function SecureHandlerSetFrameRef(frame, label, ref)
    assert(not M.combat, "secure handlers in combat")
    assert(isSecure(frame) and isSecure(ref), "SecureHandlerSetFrameRef: protected frames only")
    frame.__refs = frame.__refs or {}
    frame.__refs[label] = ref
end
function SecureHandlerWrapScript(frame, script, header, before, after)
    assert(not M.combat, "secure handlers in combat")
    assert(isSecure(header), "Header frame must be explicitly protected")
    assert(isSecure(frame) and (script == "OnEnter" or script == "OnClick"))
    local inner = frame.__scripts[script]
    frame.__scripts[script] = function(self, a, b, ...)
        local arguments = script == "OnClick" and "self,button,down" or "self"
        local allow, message
        if script == "OnClick" or a then allow, message = run(header, arguments, before, handle(self), a, b) end
        if allow == false then return end
        if inner then inner(self, a, b, ...) end
        if after and message ~= nil then
            if script == "OnClick" then run(header, "self,message,button,down", after, handle(self), message, a, b)
            else run(header, "self,message", after, handle(self), message) end
        end
    end
end
function M.runAutoHide(elapsed)
    for frame, a in pairs(M.autoHide) do
        local over = false
        for _, f in ipairs(a.frames) do over = over or f:IsMouseOver() end
        if over then a.left, a.seen = a.ttl, true elseif a.seen then a.left = a.left - elapsed end
        if a.left <= 0 then frame.__shown = false M.autoHide[frame] = nil end
    end
end
-- A real click on one: the item is used, then the weapon is chosen.
function M.secureClick(button, which)
    local up = button
    while up do if not up.__shown then return false end up = up.__parent end
    -- Something that takes the clicks stands over it.
    for _, f in ipairs(M.frames) do
        if f.__parent == button and f.__kind == "Frame" and f.__shown and f.__clicks then
            if f.__scripts.OnMouseDown then f.__scripts.OnMouseDown(f, which or "LeftButton") end
            return true
        end
    end
    local a = button.__attributes or {}
    -- "spell1" is for the left button only, "spell" for all of them.
    local n = which == "RightButton" and "2" or "1"
    local function value(name) if a[name .. n] ~= nil then return a[name .. n] end return a[name] end
    if M.onUse then
        if value("type") == "item" then M.onUse("item", tonumber(a.item:match("^item:(%d+)$")), a["target-slot"])
        elseif value("type") == "spell" then M.onUse("spell", value("spell"), value("unit")) end
    end
    local script = button.__scripts.OnClick              -- registered for both: runs twice
    if script then script(button, which or "LeftButton", true) script(button, which or "LeftButton", false) end
    return true
end

local TEMPLATES = { SecureActionButtonTemplate = true, SecureHandlerBaseTemplate = true, CooldownFrameTemplate = true, CustomAuraContainerTemplate = true, DisableUntrustedLayoutScriptsTemplate = true }
function CreateFrame(kind, name, parent, template)
    assert(type(kind) == "string", "CreateFrame: kind")
    if template then
        for part in tostring(template):gmatch("[^,%s]+") do
            if not TEMPLATES[part] then error("CreateFrame: unknown template " .. part, 2) end
        end
    end
    if kind == "AuraContainer" then
        if M.noAuraContainer then error("Unknown frame type: AuraContainer", 2) end
        return newAuraContainer(parent)
    end
    local made = newWidget(kind, parent, name)
    if template == "SecureActionButtonTemplate" or template == "SecureHandlerBaseTemplate" then
        if M.noSecure then error("CreateFrame: refused", 2) end
        M.secure[#M.secure + 1] = made
    end
    return made
end
function CreateFont(name) local f = newWidget("Font", nil, name) return f end
C_StringUtil = { CreateNumericRuleFormatter = function()
    return { SetBreakpoints = function(self, list)
        for _, b in ipairs(list) do assert(type(b.threshold) == "number" and type(b.format) == "string" and type(b.components) == "table", "breakpoint") end
        self.breakpoints = list
    end }
end }
function CreateColor(r, g, b, a) return { r = r, g = g, b = b, a = a } end

UIParent = newWidget("Frame", nil, "UIParent")
UIParent.__w, UIParent.__h = 1024, 768
DEFAULT_CHAT_FRAME = { AddMessage = function(_, msg) M.log[#M.log + 1] = "chat: " .. tostring(msg) if M.echo then print("   [chat] " .. tostring(msg):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end end }
NumberFontNormal = newWidget("Font")
UISpecialFrames = {}
SlashCmdList = {}
STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
SOUNDKIT = { RAID_WARNING = 8959, IG_MAINMENU_OPTION_CHECKBOX_ON = 856 }
Enum = {
    AddOnRestrictionType = { Combat = 0, Encounter = 1, ChallengeMode = 2, PvPMatch = 3, Map = 4, Chat = 5 },
    PowerType = { Mana = 0 },
    PlayerSwingType = { MainHand = 0, OffHand = 1, Ranged = 2 },
    NumericRuleFormatRounding = { Nearest = 0, Up = 1, Down = 2 },
    LuaCurveType = { Linear = 0, Step = 1 },
    DurationTextBindingProperty = { RemainingDuration = 0 },
    StatusBarTimerDirection = { ElapsedTime = 0, RemainingTime = 1 },
    StatusBarInterpolation = { Immediate = 0 },
    CustomAuraButtonDispelTypeTextureStyle = { Border = 0, BorderWithIcon = 1, Icon = 2, PreserveAsset = 3, CustomAsset = 4 },
    WeaponSlot = { MainHand = 0, OffHand = 1, Ranged = 2 },
    ItemEnchantType = { None = 0, Permanent = 1, Temporary = 2, Imbue = 3 },
}
AuraContainerSortMethod = { Default = 0, Expiration = 4, ExpirationOnly = 5 }

---------------------------------------------------------------------------
-- Game state and API
---------------------------------------------------------------------------
-- known[spell id] = true; talents[spell id] = rank; auras[spell id] = { ends (nil:
-- never), duration, source, stacks }; shield: worn in the off hand.
M.player = { class = "PALADIN", level = 60, mana = 3000, maxMana = 3000, mounted = false,
    known = {}, talents = {}, auras = {}, debuffs = {}, mainHand = 12345, shield = false }
M.target = nil               -- { hostile = true, guid = "Creature-1", cast = nil }
M.cooldowns = {}             -- spellID -> { start, duration }
M.instance = false

M.cursor = { x = 0, y = 0 }
M.actions, M.macros, M.bindings = {}, {}, {}
function GetCursorPosition() return M.cursor.x, M.cursor.y end
function GetActionInfo(slot)
    local a = M.actions[slot]
    if not a then return nil end
    return a[1], a[2], a[3]
end
function GetMacroSpell(index) return M.macros[index] end
function GetBindingKey(command) return M.bindings[command] end
GameTooltip = setmetatable({}, { __index = function(_, k) return function() end end })
function GetTime() return M.time end
function GetLocale() return M.locale or "enUS" end
function GetBuildInfo() return "1.60.1", "71542", "Dec 18 2026", 16001 end
function InCombatLockdown() return M.combat end
function UnitAffectingCombat() return M.combat end
-- M.party = { { name, class, auras = {}, dead, offline, far }, ... }
M.party = {}
local function ally(unit) return M.party[tonumber(tostring(unit):match("^party(%d)$") or "")] end
function UnitClass(unit) local a = ally(unit) if a then return a.class, a.class, 1 end return "Paladin", M.player.class, 2 end
-- A character has a name and a surname, given apart.
function UnitName(unit)
    local a = ally(unit)
    if a then return M.plainNames and a.name or S(a.name), a.surname end
    if unit == "target" and M.target and not M.target.me then return S(M.target.name or "Venture Co. Surveyor") end
    return "Someone", M.player.surname
end
function UnitIsVisible(unit) local a = ally(unit) return not (a and a.elsewhere) end
function UnitIsConnected(unit) local a = ally(unit) return not (a and a.offline) end
CLASS_ICON_TCOORDS = { WARRIOR = { 0, 0.25, 0, 0.25 }, MAGE = { 0.25, 0.5, 0, 0.25 }, PALADIN = { 0, 0.25, 0.5, 0.75 }, HUNTER = { 0, 0.25, 0.25, 0.5 }, PRIEST = { 0.5, 0.75, 0.25, 0.5 } }
RAID_CLASS_COLORS = { WARRIOR = { r = 0.78, g = 0.61, b = 0.43 }, MAGE = { r = 0.25, g = 0.78, b = 0.92 }, PALADIN = { r = 0.96, g = 0.55, b = 0.73 } }
function UnitLevel() return M.player.level end
-- M.plates = { { player = status, party1 = status, target = is the target }, ... }: name plates of enemies.
-- M.target.threat = { player = status, party1 = status }
M.plates = {}
local function plate(unit) return M.plates[tonumber(tostring(unit):match("^nameplate(%d+)$") or "")] end
function UnitExists(unit) return unit == "player" or (unit == "target" and M.target ~= nil) or ally(unit) ~= nil or plate(unit) ~= nil end
function UnitCanAssist(_, unit) return unit == "target" and M.target ~= nil and not M.target.hostile and not M.target.dead end
function UnitCanAttack(_, unit) return plate(unit) ~= nil or unit == "target" and M.target ~= nil and M.target.hostile or false end
function UnitThreatSituation(unit, enemy)
    local threat = enemy == "target" and M.target and M.target.threat or plate(enemy)
    local value = threat and threat[unit]
    if M.hideThreat and value then return M.secret(value) end
    return value
end
function UnitIsUnit(a, b)
    local same = a == b or (b == "target" and plate(a) and plate(a).target) or (a == "target" and b == "player" and M.target and M.target.me) or false
    if M.instance then return M.secret(same) end
    return same
end
function UnitGroupRolesAssigned(unit) local a = ally(unit) return a and a.role or "NONE" end
function IsInRaid() return false end
function UnitAttackSpeed() return S(M.player.speed or 2.4) end
function UnitIsDeadOrGhost(unit) local a = ally(unit) if a then return a.dead or false end return M.player.dead or false end
function UnitGUID(unit)
    if unit == "target" and M.target then
        if M.instance then return M.secret(M.target.guid) end
        return M.target.guid
    end
    return "Player-1"
end
function UnitPower(_, kind)
    assert(kind == 0, "the mana of a paladin")
    return S(M.player.mana)
end
function UnitPowerMax() return M.player.maxMana end
function UnitPowerPercent(_, _, _, curve)
    local pct = M.player.mana / M.player.maxMana
    if curve then return S(curve.__eval(pct)) end
    return S(pct)
end
function IsMounted() return M.player.mounted end
function IsPlayerSpell(id) return M.player.known[id] or false end
function PlaySound() end
function GetInventoryItemID(_, slot)
    if slot == 16 then return M.player.mainHand end
    local worn = M.player.equipped and M.player.equipped[slot]
    if worn ~= nil then return worn or nil end      -- false: empty slot
    return 23456
end
function GetInventoryItemTexture() return 135641 end
function GetWeaponEnchantInfo()
    if M.combat then return M.secret(true) end
    return false
end
function UnitCastingInfo(unit)
    local t = unit == "target" and M.target
    if not t or not t.cast then return nil end
    return S("Fireball"), S("Fireball"), S(135812), S(M.time * 1000 - 500), S(M.time * 1000 + 2000), false, S("guid"), S(t.cast == "protected"), S(133)
end
function UnitChannelInfo() return nil end
function UnitCastingDuration(unit)
    if unit == "target" and M.target and M.target.cast then return { __duration = true } end
end
function UnitChannelDuration() end

C_RestrictedActions = {
    IsAddOnRestrictionActive = function(kind)
        if kind == 0 then return M.combat end
        if kind == 3 then return M.restricted or false end
        return false
    end,
    -- protected calls are refused in combat, and when the test says so
    CheckAllowProtectedFunctions = function() return not (M.combat or M.protectedBlocked) end,
}
function IsInInstance() if M.restricted then return true, "pvp" end return false, "none" end
local function auraData(id, a)
    return { spellId = id, name = "Spell" .. id, expirationTime = a[1] or 0, duration = a[2] or 0, sourceUnit = (a[3] ~= "nobody") and (a[3] or "player") or nil, applications = a[4] or 0 }
end
local function auraAt(list, index)
    local ids = {}
    for id, a in pairs(list or {}) do if not a[1] or a[1] > M.time then ids[#ids + 1] = id end end
    table.sort(ids)
    return ids[index] and auraData(ids[index], list[ids[index]]) or nil
end
C_UnitAuras = {
    GetPlayerAuraBySpellID = function(id)
        if M.combat or M.restricted then return nil end
        local a = M.player.auras[id] or M.player.debuffs[id]
        if a and (not a[1] or a[1] > M.time) then return auraData(id, a) end
        return nil
    end,
    GetBuffDataByIndex = function(unit, index)
        if M.combat or M.restricted then return nil end
        local a = ally(unit)
        return auraAt(a and (a.auras or {}) or unit == "player" and M.player.auras or nil, index)
    end,
    GetDebuffDataByIndex = function(unit, index) if M.combat or unit ~= "target" then return nil end return auraAt(M.target and M.target.auras, index) end,
}
C_CVar = { GetCVar = function() return "0" end }
C_Timer = { After = function(delay, fn) M.timers[#M.timers + 1] = { at = M.time + delay, fn = fn } end }
C_AddOns = { LoadAddOn = function() return true end, IsAddOnLoaded = function() return true end,
    GetAddOnMetadata = function(_, field) if field == "Version" then return M.tocVersion or "@project-version@" end end }
-- Tooltip lines of a worn item: M.tooltips[slot] = { "line", ... }
M.tooltips = {}
C_TooltipInfo = { GetInventoryItem = function(_, slot)
    if M.combat then return M.secret({}) end
    local lines = {}
    for i, text in ipairs(M.tooltips[slot] or {}) do lines[i] = { leftText = text } end
    return { lines = lines }
end }
-- Items: M.items[itemID] = { name, spell = use spell id or nil }.
-- M.itemCooldowns[itemID] = { start, duration } (hidden in combat).
-- M.bags[itemID] = how many are carried (hidden in combat).
M.items, M.itemCooldowns, M.bags, M.macroItems = {}, {}, {}, {}
function GetMacroItem(index)
    local id = M.macroItems[index]
    if not id then return nil end
    return "item", "|cffffffff|Hitem:" .. id .. "::::::::60:::::|h[item]|h|r"
end
function IsShiftKeyDown() return M.shift or false end
C_Item = {
    GetItemInfoInstant = function(id)
        if M.items[id] and M.items[id].trinket then return id, "Armor", "Miscellaneous", "INVTYPE_TRINKET", 1, 4, 0 end
        if id == 23456 then return id, "Armor", "Shield", M.player.shield and "INVTYPE_SHIELD" or "INVTYPE_HOLDABLE", 1, 4, M.player.shield and 6 or 0 end
        local class, subclass = 2, 7
        if M.weaponTypes and M.weaponTypes[id] ~= nil then
            subclass = M.weaponTypes[id]
            if subclass == false then class, subclass = 4, 0 end       -- not a weapon
        end
        return id, "Weapon", "Dagger", "INVTYPE_WEAPON", 1, class, subclass
    end,
    -- M.player.coatings[0 main / 1 off hand] = { { type, id, ms left, charges }, ... };
    -- without it, a client where only the older function answers.
    GetWeaponEnchantInfo = function(slot)
        if not M.player.coatings then return nil end
        local out = { { hasEnchant = S(false), enchantType = 0, timeLeft = 0, charges = 0, enchantID = 0, enchantIconID = 0 } }
        for _, c in ipairs(M.player.coatings[slot] or {}) do
            out[#out + 1] = { hasEnchant = S(true), enchantType = S(c[1]), enchantID = S(c[2]), timeLeft = S(c[3]), charges = S(c[4] or 0), enchantIconID = S(1) }
        end
        return out
    end,
    -- name, link, quality, level, minimum level... binding (1 pickup, 2 equip)
    GetItemInfo = function(id)
        local item = M.items[id]
        if not item or item.loading then return nil end
        return item.name, "link", 3, item.level or 60, item.minLevel or 0, "Armor", "Misc", 1, "INVTYPE_TRINKET", 1, 1, 4, 0, item.bind or 1
    end,
    RequestLoadItemDataByID = function(id) M.requested = id end,
    -- As the game does: the two change places, and the one put on is locked
    -- for 30 seconds. M.equipFails: nothing happens; "forbidden": refused to addons.
    EquipItemByName = function(id, slot)
        M.equipCalls = (M.equipCalls or 0) + 1
        if M.equipFails == "forbidden" then M.fire("ADDON_ACTION_FORBIDDEN", "Durandal", "UNKNOWN()") return end
        if M.combat or M.equipFails then return end
        M.wear(id, slot)
    end,
    GetItemSpell = function(id)
        local item = M.items[id]
        if item and item.spell then return "Spell" .. item.spell, item.spell end
        return nil
    end,
    GetItemCooldown = function(id)
        local cd = M.itemCooldowns[id]
        if cd == "held" then return 0, 0, 0 end      -- used, the cooldown starts later
        if not cd or cd[1] + cd[2] <= M.time then return S(0), S(0), S(1) end
        return S(cd[1]), S(cd[2]), S(1)
    end,
    GetItemCount = function(id) return S(M.bags[id] or 0) end,
    IsEquippedItem = function(id)
        for _, worn in pairs(M.player.equipped or {}) do if worn == id then return true end end
        return false
    end,
    IsUsableItem = function(id) return true, false end,
    GetItemIconByID = function(id) return 140000 + (id % 1000) end,
    GetItemNameByID = function(id) local item = M.items[id] return item and item.name or nil end,
    IsItemDataCachedByID = function() return true end,
}
-- What the bags hold, one item per place: M.carried = { itemID, ... }.
M.carried = {}
C_Container = {
    GetContainerNumSlots = function(bag) return bag == 0 and 16 or 0 end,
    GetContainerItemID = function(bag, slot) return bag == 0 and M.carried[slot] or nil end,
    GetContainerItemInfo = function(bag, slot)
        local id = bag == 0 and M.carried[slot]
        if not id then return nil end
        return { itemID = id, isBound = not (M.items[id] and M.items[id].unbound), isLocked = false }
    end,
}
function M.wear(id, slot)
    local old
    for i, carried in ipairs(M.carried) do
        if carried == id then
            old = M.player.equipped[slot]
            if old then M.carried[i] = old else table.remove(M.carried, i) end
            break
        end
    end
    M.player.equipped[slot] = id
    local cd = M.itemCooldowns[id]
    if M.items[id].spell and not (cd and cd[1] + cd[2] > M.time + 30) then M.itemCooldowns[id] = { M.time, 30 } end
    M.fire("PLAYER_EQUIPMENT_CHANGED", slot, false)
    M.fire("BAG_UPDATE_DELAYED")
end
-- The spellbook: M.book = { { name, id, rank [, passive [, itemType]] }, ... },
-- else what is known. itemType: 1 an ability, 2 one still to learn.
local function bookList()
    if M.book then return M.book end
    local list = {}
    for id in pairs(M.player.known) do list[#list + 1] = { "Spell" .. id, id, "" } end
    table.sort(list, function(a, b) return a[2] < b[2] end)
    return list
end
C_SpellBook = {
    IsSpellKnown = function(id) return M.player.known[id] or false end,
    IsSpellInSpellBook = function(id) return M.player.racials and M.player.racials[id] or false end,
    GetNumSpellBookSkillLines = function() return 1 end,
    GetSpellBookSkillLineInfo = function() return { name = "Paladin", itemIndexOffset = 0, numSpellBookItems = #bookList() } end,
    GetSpellBookItemInfo = function(index)
        local item = bookList()[index]
        return item and { name = item[1], spellID = item[2], actionID = item[2], subName = item[3], isPassive = item[4] or false,
            itemType = item[5] or 1, iconID = C_Spell.GetSpellTexture(item[2]), isOffSpec = false } or nil
    end,
}
C_ClassTalents = { GetActiveConfigID = function() if M.noTraits then return nil end return 268209 end }
C_Traits = {
    GetConfigInfo = function() return { treeIDs = { 1 } } end,
    GetTreeNodes = function()
        local nodes = {}
        for spellID in pairs(M.player.talents) do nodes[#nodes + 1] = spellID end
        return nodes
    end,
    GetNodeInfo = function(_, nodeID) return { activeRank = M.player.talents[nodeID], entryIDs = { nodeID } } end,
    GetEntryInfo = function(_, entryID) return { definitionID = entryID } end,
    GetDefinitionInfo = function(defID) return { spellID = defID } end,
}
C_CurveUtil = {
    CreateCurve = function()
        local c = { points = {} }
        function c:SetType() end
        function c:AddPoint(x, y) self.points[#self.points + 1] = { x, y } end
        c.__eval = function(x)
            local y = 0
            for _, p in ipairs(c.points) do if x >= p[1] then y = p[2] end end
            return y
        end
        return c
    end,
    CreateColorCurve = function()
        local c = {}
        function c:SetType() end
        function c:AddPoint(x, color) assert(type(color) == "table") end
        return c
    end,
}
local COSTS = { [10333] = 220, [20930] = 325, [19943] = 140, [25292] = 660 }
C_ActionBar = {
    HasAction = function(slot) return M.actions[slot] ~= nil end,
    GetBonusBarOffset = function() return M.bonusBar or 0 end,
    GetActionBarPage = function() return 1 end,
}
-- The game's own action buttons: slot held right now + binding command.
function M.makeBars()
    local bars = { { "ActionButton", "ACTIONBUTTON", 0 }, { "MultiBarBottomLeftButton", "MULTIACTIONBAR1BUTTON", 60 },
        { "MultiBarBottomRightButton", "MULTIACTIONBAR2BUTTON", 48 }, { "MultiBarRightButton", "MULTIACTIONBAR3BUTTON", 24 },
        { "MultiBarLeftButton", "MULTIACTIONBAR4BUTTON", 36 } }
    for _, bar in ipairs(bars) do
        for i = 1, 12 do
            rawset(_G, bar[1] .. i, { action = bar[3] + i, commandName = bar[2] .. i })
        end
    end
    M.barsMade = true
end
function M.pageMainBar()             -- what the game does when the bar changes
    if not M.barsMade then return end
    for i = 1, 12 do _G["ActionButton" .. i].action = ((M.bonusBar or 0) > 0 and 72 or 0) + i end
end
C_Spell = {
    GetSpellTexture = function(id) return 130000 + (id % 1000) end,
    GetSpellName = function(id) return "Spell" .. tostring(id) end,
    GetSpellPowerCost = function(id)
        local cost = (M.costs and M.costs[id]) or COSTS[id] or 50
        return { { type = 0, cost = S(cost) } }
    end,
    -- Judgement and Swift Judgement ask for a Seal.
    IsSpellUsable = function(id) if (id == 20271 or id == 1310994) and not M.hasSeal() then return false, false end if M.noPower then return false, true end return not (M.unusable and M.unusable[id]), false end,
    IsSpellInRange = function(_, unit) local a = M.party[tonumber(tostring(unit):match("^party(%d)$") or "")] if a then return not a.far end return not M.outOfRange end,
    GetSpellCooldown = function(id)
        local cd = M.cooldowns[id]
        local active = cd ~= nil and (cd[1] + cd[2] > M.time)
        if not active then cd = nil end
        return {
            startTime = S(cd and cd[1] or 0), duration = S(cd and cd[2] or 0),
            isEnabled = true, isActive = active, modRate = S(1), isOnGCD = (active and cd[2] <= 1.5) or nil,
        }
    end,
    GetSpellCooldownDuration = function(id) return { __duration = true } end,
}

---------------------------------------------------------------------------
-- Drivers
---------------------------------------------------------------------------
-- Has the player really a Seal? M.sealUp says so; else what was cast, or is shown.
local SEALS = {}
for _, id in ipairs({ 20154, 21084, 20287, 20288, 20289, 20290, 20291, 20292, 20293, 20375, 20915, 20918, 20919, 20920, 21082, 20162, 20305, 20306, 20307,
    20308, 1311649, 1311656, 20163, 20419, 20421, 20422, 20423, 20165, 20347, 20348, 20349, 20166, 20356, 20357, 20164 }) do SEALS[id] = true end
local sealEnds = 0
function M.hasSeal()
    if M.sealUp ~= nil then return M.sealUp end
    for id, a in pairs(M.player.auras) do if SEALS[id] and (not a[1] or a[1] > M.time) then return true end end
    return M.time < sealEnds
end
function M.fire(event, ...)
    if event == "UNIT_SPELLCAST_SUCCEEDED" and SEALS[(select(3, ...))] then sealEnds = M.time + 30 end
    if event == "PLAYER_DEAD" then sealEnds = 0 end
    if event == "GROUP_ROSTER_UPDATE" then M.followGroup() end
    for _, f in ipairs(M.frames) do
        local reg = f.__events and f.__events[event]
        local handler = f.__scripts.OnEvent
        if reg and handler then
            local unit = ...
            if reg == true or reg[unit] then handler(f, event, ...) end
        end
    end
end
function M.advance(seconds, step)
    step = step or 0.05
    local n = math.floor(seconds / step + 0.5)
    for _ = 1, n do
        M.time = M.time + step
        local due = {}
        for i = #M.timers, 1, -1 do
            if M.timers[i].at <= M.time then due[#due + 1] = table.remove(M.timers, i) end
        end
        for _, t in ipairs(due) do t.fn() end
        M.runAutoHide(step)
        for _, f in ipairs(M.frames) do
            local onUpdate = f.__scripts.OnUpdate
            if onUpdate then onUpdate(f, step) end
        end
    end
end
function M.setCombat(on)
    M.combat = on
    for _, frame in ipairs(M.drivers) do frame.__shown = (frame.__rule == "[combat] show; hide") == on end
    M.fire(on and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
end
-- name: who the spell is for, as the game says it when it is sent.
function M.cast(id, cooldown, name)
    if cooldown then M.cooldowns[id] = { M.time, cooldown } end
    if name then M.fire("UNIT_SPELLCAST_SENT", "player", name, "castguid", id) end
    M.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "castguid", id)
    M.fire("SPELL_UPDATE_COOLDOWN")
end
function M.click(widget, script, ...)
    local fn = widget.__scripts[script or "OnClick"]
    if fn then fn(widget, ...) end
end

-- Record reads of globals that do not exist (typos show up here).
setmetatable(_G, { __index = function(_, key)
    if type(key) == "string" then M.unknownGlobals[key] = true end
    return nil
end })
