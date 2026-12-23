-- Durandal: the blessings panel, out of combat (where effects can be read).
-- One line each: the player's aura, Righteous Fury when it is used, the
-- player, then every ally of the group, with the blessing that the player
-- gave them and the time it has left. A click gives the usual one again; the
-- mouse over it lists the others.
local _, ns = ...

local UI = ns.UI
local L = ns.L
local Click = ns.Click
local Call, Num, Bool = ns.Call, ns.Num, ns.Bool

local group = { key = "group" }
ns.modules.group = group

local GAP, LOW = 3, 300                        -- LOW: seconds left worth renewing
local UNITS = { "player", "party1", "party2", "party3", "party4" }       -- in a raid: the player's own subgroup
local LINES = { "aura", "fury", "player", "party1", "party2", "party3", "party4" }
local marks = {}                               -- [line]
group.marks = marks
local update

---------------------------------------------------------------------------
-- The usual blessing of an ally: what the player last gave or chose for that
-- one (until the interface is reloaded), else for that class, else the one
-- the class is likely to want.
---------------------------------------------------------------------------
local given = {}                               -- [name] = blessing
local function nameOf(unit)
    local name = Call(UnitName, unit)
    return ns.Plain(name), name                -- readable or nil, and as the game gives it
end
local function classOf(unit)
    local _, class = Call(UnitClass, unit)
    return ns.Plain(class)
end
local function remember(unit, value)
    if unit == "player" then
        if type(ns.db.prepMemory) ~= "table" then ns.db.prepMemory = {} end
        ns.db.prepMemory.blessing = value
        return
    end
    local name, class = nameOf(unit), classOf(unit)
    if name then given[name] = value end
    if class then
        if type(ns.db.classBlessings) ~= "table" then ns.db.classBlessings = {} end
        ns.db.classBlessings[class] = value
    end
end
local function usual(unit)
    if unit == "player" then
        return type(ns.db.prepMemory) == "table" and ns.db.prepMemory.blessing or (ns.build and ns.build.blessing)
    end
    local name, class = nameOf(unit), classOf(unit)
    return name and given[name] or class and type(ns.db.classBlessings) == "table" and ns.db.classBlessings[class]
        or class and ns.CLASS_BLESSING[class]
end

local function known(keys)
    local list = {}
    for _, key in ipairs(keys) do
        local id = ns.KnownSpell(key)
        if id then list[#list + 1] = { value = key, spell = id } end
    end
    return list
end
-- The wanted one of a list (else the first), and the one after it.
local function pick(list, wanted)
    local at = 1
    for i, choice in ipairs(list) do if choice.value == wanted then at = i end end
    return list[at], #list > 1 and list[at % #list + 1] or nil
end

---------------------------------------------------------------------------
-- One line: what is active, what a click does. nil: not shown.
---------------------------------------------------------------------------
local seen = {}                                -- [line] = what was active at the last look
local function active(effects, keys)
    for _, key in ipairs(keys) do if effects[key] then return key, effects[key] end end
    return nil
end

local function auraLine(effects)
    local list = known(ns.PALADIN_AURAS)
    if #list == 0 then return nil end
    local memory = type(ns.db.prepMemory) == "table" and ns.db.prepMemory or {}
    ns.db.prepMemory = memory
    local key, left = active(effects, ns.PALADIN_AURAS)
    if key and seen.aura ~= key then memory.aura = key end
    seen.aura = key
    local choice, following = pick(list, memory.aura or (ns.build and ns.build.aura))
    return { choice = choice, next = following, choices = list, left = left, active = key,
        idle = key ~= nil and key == choice.value }           -- casting it again could take it off
end
local function furyLine(effects)
    if not ns.FuryWanted() then return nil end
    local list = known({ "righteousFury" })
    return { choice = list[1], choices = list, left = effects.righteousFury, active = effects.righteousFury and "righteousFury" }
end
local function allyLine(unit)
    if Bool(Call(UnitExists, unit)) ~= true then return nil end
    local list = known(ns.BLESSINGS)
    if #list == 0 then return nil end
    local effects = ns.MyEffects(unit)
    if not effects then return nil end
    local key, left = active(effects, ns.BLESSINGS)
    local name = nameOf(unit) or unit
    if key and seen[unit] ~= name .. key then remember(unit, key) end
    seen[unit] = key and name .. key or nil
    local choice, following = pick(list, usual(unit))
    local away = Bool(Call(UnitIsConnected, unit)) == false or Bool(Call(UnitIsDeadOrGhost, unit)) == true
    if not away and unit ~= "player" and choice and C_Spell and C_Spell.IsSpellInRange then
        local reach = Call(C_Spell.IsSpellInRange, choice.spell, unit)
        away = not ns.IsSecret(reach) and reach == false
    end
    return { choice = choice, next = following, choices = list, left = left, active = key, unit = unit, away = away,
        oath = unit ~= "player" and ns.KnownSpell("oathOfLight") and { left = effects.oathOfLight } or nil }
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------
local function paintEdge(mark)
    if mark.hovered then mark:SetBorderColor(1, 1, 1, 1)
    elseif mark.state == "missing" then mark:SetBorderColor(1, 0.2, 0.18, 1)
    elseif mark.state == "low" then mark:SetBorderColor(1, 0.75, 0.2, 1)
    else mark:SetBorderColor(0, 0, 0, 1) end
end
local function lines(mark)
    if mark.line == "aura" then
        GameTooltip:AddLine(mark.idle and L.AURA_TIP_ON or L.PREP_TIP_SPELL, 0.6, 1, 0.75, true)
    elseif mark.unit and mark.unit ~= "player" then
        GameTooltip:AddLine(L.GROUP_TIP, 0.6, 1, 0.75, true)
    else
        GameTooltip:AddLine(L.PREP_TIP_SPELL, 0.6, 1, 0.75, true)
    end
    if mark.next then GameTooltip:AddLine(string.format(L.PREP_TIP_NEXT, Click.NameOf(mark.next)), 0.7, 0.7, 0.7, true) end
end

local NAME_WIDTH = 78
local function classColor(unit)
    local class = unit and classOf(unit)
    local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if c then return c.r, c.g, c.b end
    return 0.92, 0.92, 0.94
end

local function timeText(left)
    if left == nil or left == true then return "" end
    if left >= 60 then return math.floor(left / 60 + 0.5) .. "m" end
    return math.floor(left) .. "s"
end

local function paint(mark, line)
    mark.choice, mark.choices, mark.next, mark.unit, mark.idle = line.choice, line.choices, line.next, line.unit, line.idle
    mark.state = not line.active and "missing" or (line.left ~= true and line.left and line.left < LOW and "low") or "on"
    local shown = line.active and { spell = ns.KnownSpell(line.active) } or line.choice
    local texture = Click.Picture(shown)
    if not (texture and pcall(mark.icon.SetTexture, mark.icon, texture)) then mark.icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark") end
    ns.Method(mark.icon, "SetDesaturated", mark.state == "missing")
    if mark.state == "missing" then mark.icon:SetVertexColor(1, 0.55, 0.52) else mark.icon:SetVertexColor(1, 1, 1) end
    mark.label:SetText(mark.state == "missing" and "" or timeText(line.left))
    local name
    if line.unit then
        local _, raw = nameOf(line.unit)
        name = raw
        mark.name:SetTextColor(classColor(line.unit))
    else
        name = ns.SpellName(shown and shown.spell)
        mark.name:SetTextColor(0.92, 0.92, 0.94)
    end
    if ns.Present(name) then pcall(mark.name.SetText, mark.name, name) else mark.name:SetText(line.text or "") end
    mark:SetAlpha(line.away and 0.4 or 1)
    paintEdge(mark)
end

-- While the HUD is being moved: a full group.
local function examples()
    local out = {}
    local auras, blessings = known(ns.PALADIN_AURAS), known(ns.BLESSINGS)
    if auras[1] then out.aura = { choice = auras[1], left = true, active = auras[1].value } end
    if ns.FuryWanted() then out.fury = { choice = known({ "righteousFury" })[1], left = 1500, active = "righteousFury" } end
    for i, unit in ipairs(UNITS) do
        local one = blessings[(i - 1) % math.max(1, #blessings) + 1]
        if one then out[unit] = { choice = one, left = 3000 - i * 400, active = one.value, text = i == 1 and L.GROUP_ME or L.GROUP_ALLY .. " " .. i - 1,
            oath = i > 1 and ns.KnownSpell("oathOfLight") and { left = i == 2 or nil } or nil } end
    end
    return out
end
group.Examples = examples

-- Oath of Light: one ally at a time can have it. A small icon at the end of
-- each ally's line: in colour on the one who has it, amber on all of them
-- when nobody does.
local OATH = 0.72                              -- of the size of the others
local oaths = {}                               -- [unit]
group.oaths = oaths
local function oathEdge(mark)
    if mark.hovered then mark:SetBorderColor(1, 1, 1, 1)
    elseif mark.state == "missing" or mark.state == "low" then mark:SetBorderColor(1, 0.75, 0.2, 1)
    else mark:SetBorderColor(0, 0, 0, 1) end
end
local function oathLines() GameTooltip:AddLine(L.OATH_TIP, 0.6, 1, 0.75, true) end
local function paintOaths(wanted, names, row)
    local someone = false
    for _, line in pairs(wanted) do if line.oath and line.oath.left then someone = true end end
    for unit, mark in pairs(oaths) do
        local line = wanted[unit]
        if line and line.oath then
            local host = marks[unit]
            mark.size = math.floor(host.size * OATH + 0.5)
            mark:SetIconSize(mark.size)
            mark.unit = unit
            mark.choice = { value = "oathOfLight", spell = ns.KnownSpell("oathOfLight") }
            mark.state = not someone and "missing" or line.oath.left and line.oath.left ~= true and line.oath.left < LOW and "low" or "on"
            local texture = Click.Picture(mark.choice)
            if texture then pcall(mark.icon.SetTexture, mark.icon, texture) end
            ns.Method(mark.icon, "SetDesaturated", not line.oath.left)
            if line.oath.left then mark.icon:SetVertexColor(1, 1, 1) else mark.icon:SetVertexColor(0.45, 0.45, 0.48) end
            mark:SetAlpha(line.away and 0.4 or 1)
            mark:ClearAllPoints()
            if row then mark:SetPoint("TOP", host, "BOTTOM", 0, -2)
            else mark:SetPoint("LEFT", host, "RIGHT", names and NAME_WIDTH or GAP, 0) end
            oathEdge(mark)
            mark:Show()
        else
            mark:Hide()
            mark.choice, mark.hovered = nil, nil
        end
    end
end

function update()
    local f = group.frame
    if not f then return end
    local moving = not ns.db.locked and not ns.InCombat() and not ns.state.combat
    if moving and ns.Edit.IsDragging() then return end
    local wanted = {}
    if group.enabled and moving then
        wanted = examples()
    elseif group.enabled and not ns.state.combat and not Bool(Call(UnitIsDeadOrGhost, "player")) then
        local mine = ns.MyEffects("player")
        if mine then
            ns.WatchFury()
            wanted.aura, wanted.fury = auraLine(mine), furyLine(mine)
            for _, unit in ipairs(UNITS) do wanted[unit] = allyLine(unit) end
        end
    end
    local layout, size = ns.RowLayout("group"), ns.db.sizes.group
    local row = layout.mode == "row"
    local perLine = group.detached and tonumber(layout.perLine) or 0
    local names = ns.db.groupNames and not row
    -- Room for Oath of Light: beside the names, or under the icons of a row.
    local oath = ns.KnownSpell("oathOfLight") and math.floor(size * OATH + 0.5) + GAP or 0
    local stepX, stepY = size + GAP + (names and NAME_WIDTH or 0) + (row and 0 or oath), size + GAP + (row and oath or 0)
    local count, columns, rows = 0, 0, 0
    for _, key in ipairs(LINES) do
        local mark, line = marks[key], wanted[key]
        if line then
            mark.size, mark.reach = size, names and NAME_WIDTH or 0
            mark.beside = line.oath and not row and oath or 0
            mark:SetIconSize(size)
            paint(mark, line)
            mark.name:SetShown(names)
            UI.SetFont(mark.name, math.max(9, math.floor(size * 0.5)))
            local along, across = count, 0
            if perLine > 0 then along, across = count % perLine, math.floor(count / perLine) end
            local column, line_ = across, along
            if row then column, line_ = along, across end
            columns, rows, count = math.max(columns, column + 1), math.max(rows, line_ + 1), count + 1
            mark:ClearAllPoints()
            mark:SetPoint("TOPLEFT", f, "TOPLEFT", column * stepX, -line_ * stepY)
            mark:Show()
        else
            mark:Hide()
            mark.choice, mark.choices, mark.next, mark.hovered = nil, nil, nil, nil
        end
    end
    paintOaths(wanted, names, row)
    group.inBlock = count
    f:SetSize(math.max(1, columns) * stepX - GAP, math.max(1, rows) * stepY - GAP)
    -- Readable at rest, and gone with the rest of the HUD.
    local alpha = ns.HudAlpha()
    f:SetAlpha(alpha > 0 and math.max(0.85, alpha) or 0)
    group.wanted = wanted
    Click.CoverAll()
end
group.Update = function() update() end

ns.Listen("INIT", function()
    local f = CreateFrame("Frame", nil, ns.root)
    group.frame = f
    f:SetSize(1, 1)
    ns.Method(f, "SetIgnoreParentAlpha", true)
    for _, key in ipairs(LINES) do
        local mark = UI.Icon(f, ns.db.sizes.group)
        ns.Method(mark.cd, "Hide")
        mark.name = UI.Text(mark.over, 11)
        mark.name:SetPoint("LEFT", mark, "RIGHT", 5, 0)
        mark.name:SetWidth(NAME_WIDTH - 8)
        mark.name:SetJustifyH("LEFT")
        mark.name:SetWordWrap(false)
        mark:Hide()
        mark.line, mark.kind = key, key
        mark.PaintEdge, mark.Lines, mark.Refresh = paintEdge, lines, group.Update
        mark.Remember = function(value)
            if key == "aura" then
                if type(ns.db.prepMemory) ~= "table" then ns.db.prepMemory = {} end
                ns.db.prepMemory.aura = value
            elseif key ~= "fury" then
                remember(key, value)
            end
        end
        marks[key] = mark
        Click.Register(mark)
    end
    for _, unit in ipairs(UNITS) do
        if unit ~= "player" then
            local mark = UI.Icon(f, 16)
            ns.Method(mark.cd, "Hide")
            mark:Hide()
            mark.PaintEdge, mark.Lines, mark.Refresh = oathEdge, oathLines, group.Update
            mark.Remember = function() end
            oaths[unit] = mark
            Click.Register(mark)
        end
    end
    ns.On("GROUP_ROSTER_UPDATE", update)
    for _, unit in ipairs(UNITS) do
        ns.OnUnit("UNIT_AURA", unit, function() if not ns.InCombat() then update() end end)
    end
    ns.Listen("COMBAT", update)
    ns.Listen("VISIBILITY", update)
    ns.Every(1, "group", update)
end)
-- Before Edit.lua, which puts its handle on top of the panel.
ns.Listen("LOCK", group.Update)

-- At the saved place; never moved: right of the HUD, level with the mana bar.
function group:Place(_, anchor)
    self.enabled = ns.db.modules.group
    local layout, size = ns.RowLayout("group"), ns.db.sizes.group
    self.detached = layout.mode == "row" or layout.mode == "column"
    local f = self.frame
    f:ClearAllPoints()
    if self.detached and type(layout.x) == "number" and type(layout.y) == "number" then
        f:SetPoint("TOPLEFT", ns.root, "TOP", layout.x, layout.y)
    else
        f:SetPoint("TOPLEFT", anchor or ns.root, "RIGHT", 8, size / 2)
    end
    update()
    return 0
end

ns.Listen("DIAG", function()
    local parts = {}
    for _, key in ipairs(LINES) do
        local line = group.wanted and group.wanted[key]
        if line then
            parts[#parts + 1] = key .. "=" .. tostring(line.active or "none") .. (line.left and line.left ~= true and " " .. math.floor(line.left) .. " s" or "")
                .. (line.away and " away" or "") .. (marks[key].button and marks[key].button:IsShown() and " click: " .. Click.NameOf(line.choice) or "")
        end
    end
    ns.Print("Blessings panel: " .. (#parts > 0 and table.concat(parts, "  ") or "nothing shown"))
end)
