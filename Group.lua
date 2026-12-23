-- Durandal: the blessings panel, out of combat (where effects can be read).
-- One line each: the player's aura, Righteous Fury, who has Oath of Light,
-- the player, then every ally of the group, with the blessing that the player
-- gave them and the time it has left. A click gives the usual one again; the
-- mouse over it lists the others.
--   gold edge   active          red     missing
--   amber edge  about to end    grey    missing, without a warning
-- Which lines there are, and red or grey: ns.db.track, the same for each.
local _, ns = ...

local UI = ns.UI
local L = ns.L
local Click = ns.Click
local Call, Num, Bool = ns.Call, ns.Num, ns.Bool

local group = { key = "group" }
ns.modules.group = group

local GAP, LOW = 3, 300                        -- LOW: seconds left worth renewing
local UNITS = { "player", "party1", "party2", "party3", "party4" }       -- in a raid: the player's own subgroup
local LINES = { "aura", "fury", "oath", "player", "party1", "party2", "party3", "party4" }
local KIND = { aura = "aura", fury = "fury", oath = "oath" }              -- [line] in ns.TRACKED; the others: "blessing"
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

local function usualAura()
    return type(ns.db.prepMemory) == "table" and ns.db.prepMemory.aura or (ns.build and ns.build.aura)
end
-- What stands for a kind of line in the options window, or nil without the spell.
function group.Sample(kind)
    if kind == "aura" then return (pick(known(ns.PALADIN_AURAS), usualAura())) end
    if kind == "blessing" then return (pick(known(ns.BLESSINGS), usual("player"))) end
    return known({ kind == "fury" and "righteousFury" or "oathOfLight" })[1]
end

local function followed(kind) return ns.db.track[kind] ~= "never" end

local function auraLine(effects)
    if not followed("aura") then return nil end
    local list = known(ns.PALADIN_AURAS)
    if #list == 0 then return nil end
    local memory = type(ns.db.prepMemory) == "table" and ns.db.prepMemory or {}
    ns.db.prepMemory = memory
    local key, left = active(effects, ns.PALADIN_AURAS)
    if key and seen.aura ~= key then memory.aura = key end
    seen.aura = key
    local choice, following = pick(list, usualAura())
    return { choice = choice, next = following, choices = list, left = left, active = key,
        idle = key ~= nil and key == choice.value }           -- casting it again could take it off
end
local function furyLine(effects)
    local list = followed("fury") and known({ "righteousFury" }) or {}
    if #list == 0 then return nil end
    local left = effects.righteousFury
    return { choice = list[1], choices = list, left = left, active = left and "righteousFury" }
end

-- Oath of Light: one person at a time has it, the player included. The
-- choices are people: the last one given it, else a tank, else the player.
local oathWish
local function keyOf(unit) return (nameOf(unit)) or unit end
local function oathLine(effects)
    local id = followed("oath") and ns.KnownSpell("oathOfLight")
    if not id then return nil end
    local list, on, left = {}, nil, nil
    for _, unit in ipairs(UNITS) do
        if effects[unit] then
            local choice = { value = keyOf(unit), spell = id, unit = unit }
            list[#list + 1] = choice
            if effects[unit].oathOfLight then on, left = choice, effects[unit].oathOfLight end
        end
    end
    if #list == 0 then return nil end
    if on and seen.oath ~= on.value then oathWish = on.value end
    seen.oath = on and on.value or nil
    local wanted, there = oathWish, false
    for _, choice in ipairs(list) do there = there or choice.value == wanted end
    if not there then
        wanted = keyOf("player")
        for _, choice in ipairs(list) do
            if ns.Plain(Call(UnitGroupRolesAssigned, choice.unit)) == "TANK" then wanted = choice.value break end
        end
    end
    local choice, following = pick(list, wanted)
    return { choice = choice, next = following, choices = list, left = left, active = on and on.value, who = (on or choice).unit }
end

local function allyLine(unit, effects)
    local list = known(ns.BLESSINGS)
    if #list == 0 or not effects then return nil end
    local key, left = active(effects, ns.BLESSINGS)
    local name = keyOf(unit)
    if key and seen[unit] ~= name .. key then remember(unit, key) end
    seen[unit] = key and name .. key or nil
    local choice, following = pick(list, usual(unit))
    local away = Bool(Call(UnitIsConnected, unit)) == false or Bool(Call(UnitIsDeadOrGhost, unit)) == true
    if not away and unit ~= "player" and choice and C_Spell and C_Spell.IsSpellInRange then
        local reach = Call(C_Spell.IsSpellInRange, choice.spell, unit)
        away = not ns.IsSecret(reach) and reach == false
    end
    return { choice = choice, next = following, choices = list, left = left, active = key, unit = unit, who = unit, away = away }
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------
local function paintEdge(mark)
    if mark.hovered then mark:SetBorderColor(1, 1, 1, 1)
    elseif mark.state == "missing" then mark:SetBorderColor(1, 0.16, 0.14, 1)
    elseif mark.state == "low" then mark:SetBorderColor(1, 0.62, 0.1, 1)
    elseif mark.state == "on" then mark:SetBorderColor(UI.ThemeAccent())
    else mark:SetBorderColor(0, 0, 0, 1) end
end
local function classColor(unit)
    local class = unit and classOf(unit)
    local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if c then return c.r, c.g, c.b end
    return 0.92, 0.92, 0.94
end
local function lines(mark)
    if mark.who then
        local _, raw = nameOf(mark.who)
        if ns.Present(raw) then pcall(GameTooltip.AddLine, GameTooltip, raw, classColor(mark.who)) end
    end
    if mark.state == "missing" then GameTooltip:AddLine(L.GROUP_MISSING, 1, 0.3, 0.26)
    elseif mark.state == "off" then GameTooltip:AddLine(L.GROUP_OFF, 0.7, 0.7, 0.7)
    else GameTooltip:AddLine(L.GROUP_ON, 1, 0.84, 0.36) end
    if mark.line == "oath" then
        GameTooltip:AddLine(L.OATH_TIP, 0.6, 1, 0.75, true)
    elseif mark.line == "aura" then
        GameTooltip:AddLine(mark.idle and L.AURA_TIP_ON or L.PREP_TIP_SPELL, 0.6, 1, 0.75, true)
    elseif mark.unit and mark.unit ~= "player" then
        GameTooltip:AddLine(L.GROUP_TIP, 0.6, 1, 0.75, true)
    else
        GameTooltip:AddLine(L.PREP_TIP_SPELL, 0.6, 1, 0.75, true)
    end
    if mark.next and mark.line ~= "oath" then GameTooltip:AddLine(string.format(L.PREP_TIP_NEXT, Click.NameOf(mark.next)), 0.7, 0.7, 0.7, true) end
end

local NAME_WIDTH = 92
local TAG = 9
local NAME_CELL, NAME_BELOW = 48, 12             -- as a row, the names are under the icons
local function timeText(left)
    if left == nil or left == true then return "" end
    if left >= 60 then return math.floor(left / 60 + 0.5) .. "m" end
    return math.floor(left) .. "s"
end

-- Who a line is about, or which effect. Also used by the cells of a fight.
local function writeName(text, key, line, state)
    local name
    if line.who then
        local _, raw = nameOf(line.who)
        name = raw
        text:SetTextColor(classColor(line.who))
    else
        -- As a row there is little room, and the picture tells which one it is.
        name = ns.RowLayout("group").mode == "row" and L["MARK_" .. key] or ns.SpellName(ns.KnownSpell(line.active or line.choice.value))
        if state == "missing" then text:SetTextColor(1, 0.4, 0.36)
        elseif state == "off" then text:SetTextColor(0.6, 0.6, 0.62)
        else text:SetTextColor(0.92, 0.92, 0.94) end
    end
    if line.text then text:SetText(line.text)
    elseif ns.Present(name) and key == "oath" and ns.RowLayout("group").mode ~= "row" then
        pcall(text.SetFormattedText, text, L.OATH_ON, name)       -- the same name has a line of its own below
    elseif ns.Present(name) then pcall(text.SetText, text, name)
    else text:SetText("") end
end

local function paint(mark, line)
    mark.choice, mark.choices, mark.next, mark.unit, mark.idle = line.choice, line.choices, line.next, line.unit, line.idle
    mark.active, mark.who = line.active, line.who
    mark.state = not line.active and (line.quiet and "off" or "missing") or (line.left ~= true and line.left and line.left < LOW and "low") or "on"
    local missing = mark.state == "missing"
    -- What is up, or what a click would give. For Oath of Light, active is a person.
    local shown = line.active and ns.SPELLS[line.active] and { spell = ns.KnownSpell(line.active) } or line.choice
    local texture = Click.Picture(shown)
    if not (texture and pcall(mark.icon.SetTexture, mark.icon, texture)) then mark.icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark") end
    ns.Method(mark.icon, "SetDesaturated", missing or mark.state == "off")
    if mark.state == "off" then mark.icon:SetVertexColor(0.45, 0.45, 0.48) else mark.icon:SetVertexColor(1, 1, 1) end
    mark.wash:SetShown(missing)
    -- An aura has no time left to show that it is up.
    mark.check:SetShown(line.active ~= nil and line.left == true)
    mark.label:SetText(line.active and timeText(line.left) or "")
    if mark.state == "low" then mark.label:SetTextColor(1, 0.7, 0.25) else mark.label:SetTextColor(1, 1, 1) end
    mark.badge:SetShown(line.who ~= nil and ns.db.groupClass and UI.ClassIcon(mark.badge.icon, line.class or classOf(line.who)))
    writeName(mark.name, mark.line, line, mark.state)
    mark:SetAlpha(line.away and 0.4 or 1)
    paintEdge(mark)
end

-- While the HUD is being moved: a full group.
local function examples()
    local out = {}
    local auras, blessings = known(ns.PALADIN_AURAS), known(ns.BLESSINGS)
    if auras[1] and followed("aura") then out.aura = { choice = auras[1], left = true, active = auras[1].value } end
    if followed("fury") and ns.KnownSpell("righteousFury") then
        out.fury = { choice = known({ "righteousFury" })[1], left = 1500, active = "righteousFury" }
    end
    if followed("oath") and ns.KnownSpell("oathOfLight") then
        out.oath = { choice = { value = "party1", spell = ns.KnownSpell("oathOfLight") }, left = 2400, active = "party1", who = "party1",
            text = string.format(L.OATH_ON, L.GROUP_ALLY .. " 1"), class = "WARRIOR" }
    end
    local CLASSES = { "PALADIN", "WARRIOR", "HUNTER", "MAGE", "PRIEST" }
    for i, unit in ipairs(UNITS) do
        local one = blessings[(i - 1) % math.max(1, #blessings) + 1]
        if one then out[unit] = { choice = one, left = 3000 - i * 400, active = i ~= 3 and one.value or nil, who = unit, class = CLASSES[i],
            text = i == 1 and L.GROUP_ME or L.GROUP_ALLY .. " " .. i - 1 } end
    end
    return out
end
group.Examples = examples

-- Sizes and steps of a block of icons with their names: beside them, or under
-- those of a row. room: what follows each icon (Cleanse.lua), or nil.
function group.Grid(key, room)
    local layout, size = ns.RowLayout(key), ns.db.sizes[key]
    local detached = layout.mode ~= "stack"
    local row, names = layout.mode == "row", ns.db.groupNames and true or false
    local beside, below = names and not row and NAME_WIDTH or 0, names and row and NAME_BELOW or 0
    local stepX, stepY = size + GAP + beside, size + GAP + below
    if below > 0 then stepX = math.max(stepX, NAME_CELL + GAP) end
    local shift = below > 0 and (stepX - GAP - size) / 2 or 0
    -- Oath of Light has a second word under its name.
    if key == "group" and below > 0 and detached and (tonumber(layout.perLine) or 0) > 0 and followed("oath") and ns.KnownSpell("oathOfLight") then stepY = stepY + TAG end
    if room and row then stepY = stepY + room elseif room then stepX = stepX + room end
    return { size = size, row = row, names = names, beside = beside, below = below, stepX = stepX, stepY = stepY, shift = shift,
        perLine = detached and tonumber(layout.perLine) or 0, toLeft = ns.GrowsLeft(key) }
end
-- As a row, two people of the same name would follow each other: the one who
-- has Oath of Light, and the blessing of that same one. icon.tag says it.
function group.PlaceName(text, icon, grid)
    local under = grid.below > 0
    UI.SetFont(text, under and 9 or math.max(9, math.floor(grid.size * 0.5)))
    text:ClearAllPoints()
    if under then text:SetPoint("TOP", icon, "BOTTOM", 0, -1) else text:SetPoint("LEFT", icon, "RIGHT", 5, 0) end
    text:SetWidth(under and NAME_CELL or NAME_WIDTH - 8)
    text:SetJustifyH(under and "CENTER" or "LEFT")
    if (icon.line or icon.unit) ~= "oath" then return end
    if not icon.tag then
        icon.tag = UI.Text(icon.over or icon, 8)
        icon.tag:SetTextColor(0.75, 0.75, 0.78)
        icon.tag:SetText(L.OATH_TAG)
    end
    icon.tag:ClearAllPoints()
    icon.tag:SetPoint("TOP", text, "BOTTOM", 0, 0)
    icon.tag:SetShown(under and grid.names)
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
        local effects = {}
        for _, unit in ipairs(UNITS) do
            if Bool(Call(UnitExists, unit)) == true then effects[unit] = ns.MyEffects(unit) end
        end
        if effects.player then
            wanted.aura, wanted.fury, wanted.oath = auraLine(effects.player), furyLine(effects.player), oathLine(effects)
            for _, unit in ipairs(UNITS) do wanted[unit] = allyLine(unit, effects[unit]) end
        end
    end
    -- Missing: in red, or in grey for who does not want to be warned.
    for key, line in pairs(wanted) do line.quiet = ns.db.track[KIND[key] or "blessing"] ~= "red" end
    local grid = group.Grid("group", ns.modules.cleanse:Beside())
    local size, names, row, perLine, shift = grid.size, grid.names, grid.row, grid.perLine, grid.shift
    local beside, below, stepX, stepY = grid.beside, grid.below, grid.stepX, grid.stepY
    local count, columns, rows, at = 0, 0, 0, {}
    for _, key in ipairs(LINES) do
        local mark, line = marks[key], wanted[key]
        if line then
            mark.size, mark.reach, mark.below = size, beside, below
            mark:SetIconSize(size)
            paint(mark, line)
            mark.name:SetShown(names)
            group.PlaceName(mark.name, mark, grid)
            UI.CornerSize(mark, size)
            local along, across = count, 0
            if perLine > 0 then along, across = count % perLine, math.floor(count / perLine) end
            local column, line_ = across, along
            if row then column, line_ = along, across end
            columns, rows, count = math.max(columns, column + 1), math.max(rows, line_ + 1), count + 1
            at[#at + 1] = { mark = mark, column = column, line = line_ }
            mark:Show()
        else
            mark:Hide()
            mark.choice, mark.choices, mark.next, mark.hovered = nil, nil, nil, nil
        end
    end
    local toLeft = grid.toLeft
    group.grid = grid
    -- What a fight keeps (Fight.lua): the lines as they were, and their places.
    local keep = not moving and wanted.player ~= nil and {} or nil
    local shape = table.concat({ size, stepX, stepY, shift, columns, tostring(toLeft) }, " ")
    for _, one in ipairs(at) do
        local column = toLeft and columns - 1 - one.column or one.column
        if keep then
            local line = wanted[one.mark.line]
            keep[one.mark.line] = { line = line, state = one.mark.state, x = column * stepX + shift, y = -one.line * stepY }
            shape = shape .. " " .. one.mark.line
        end
        one.mark:ClearAllPoints()
        one.mark:SetPoint("TOPLEFT", f, "TOPLEFT", column * stepX + shift, -one.line * stepY)
    end
    group.inBlock = count
    f:SetSize(math.max(1, columns) * stepX - GAP, math.max(1, rows) * stepY - GAP)
    -- Readable at rest, and gone with the rest of the HUD.
    local alpha = ns.HudAlpha()
    f:SetAlpha(alpha > 0 and math.max(0.85, alpha) or 0)
    group.wanted = wanted
    Click.CoverAll()
    if keep then
        local same = shape == group.shape
        group.last, group.shape, group.lastWidth = keep, shape, f:GetWidth()
        ns.modules.fight:Follow(same)
        ns.modules.cleanse:Follow(same)
    end
end
group.Update = function() update() end

-- The left edge of the lines kept for a fight (group.last). The panel can have
-- another width when this is asked: a full group of examples while it is moved,
-- nothing for the dead. Growing to the left, only its right edge stays in place.
function group.KeptLeft()
    local right = group.byRight and group.lastWidth and group.frame:GetRight()
    return right and right - group.lastWidth or group.frame:GetLeft()
end
group.UNITS, group.GAP, group.LOW = UNITS, GAP, LOW
group.ClassOf, group.ClassColor, group.WriteName, group.LINES = classOf, classColor, writeName, LINES

ns.Listen("INIT", function()
    local f = CreateFrame("Frame", nil, ns.root)
    group.frame = f
    f:SetSize(1, 1)
    ns.Method(f, "SetIgnoreParentAlpha", true)
    for _, key in ipairs(LINES) do
        local mark = UI.Icon(f, ns.db.sizes.group)
        ns.Method(mark.cd, "Hide")
        mark.name = UI.Text(mark.over, 11)
        mark.name:SetWordWrap(false)
        UI.Corners(mark)
        mark:Hide()
        mark.line, mark.kind = key, key
        mark.PaintEdge, mark.Lines, mark.Refresh = paintEdge, lines, group.Update
        mark.Remember = function(value)
            if key == "aura" then
                if type(ns.db.prepMemory) ~= "table" then ns.db.prepMemory = {} end
                ns.db.prepMemory.aura = value
            elseif key == "oath" then
                oathWish = value
            elseif key ~= "fury" then
                remember(key, value)
            end
        end
        marks[key] = mark
        Click.Register(mark)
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
    self.byRight = false
    if self.detached and type(layout.x) == "number" and type(layout.y) == "number" then
        self.byRight = ns.GrowsLeft("group")
        f:SetPoint(self.byRight and "TOPRIGHT" or "TOPLEFT", ns.root, "TOP", layout.x, layout.y)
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
