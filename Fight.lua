-- Durandal: the auras and blessings during a fight (option groupCombat). The
-- panel of Group.lua reads effects, which is only allowed out of combat.
-- These cells stand on its lines, drawn in red as if nothing was up; the game
-- itself draws over them what the player has given, with the same look.
local _, ns = ...

local UI = ns.UI
local Click = ns.Click
local Call, Bool, Method = ns.Call, ns.Bool, ns.Method

local fight = { key = "fight", cells = {} }
ns.modules.fight = fight

local MINE = "HELPFUL|PLAYER"                  -- for the game: what this player has given
local cells = fight.cells                      -- [line of the panel]
local frame
local isUnit = {}

-- "52m", "45s", in amber under five minutes: as written by the panel.
local function timeOptions()
    local options = {}
    local util, rounding = C_StringUtil, Enum and Enum.NumericRuleFormatRounding
    if util and util.CreateNumericRuleFormatter and rounding then
        local ok, formatter = pcall(util.CreateNumericRuleFormatter)
        if ok and formatter and pcall(formatter.SetBreakpoints, formatter, {
            { threshold = 0, format = "%ds", components = { { step = 1, rounding = rounding.Down } } },
            { threshold = 60, format = "%dm", components = { { div = 60, step = 1, rounding = rounding.Nearest } } },
        }) then options.textFormatter = formatter end
    end
    local property = Enum and Enum.DurationTextBindingProperty and Enum.DurationTextBindingProperty.RemainingDuration
    if C_CurveUtil and C_CurveUtil.CreateColorCurve and CreateColor and property ~= nil then
        local ok, curve = pcall(C_CurveUtil.CreateColorCurve)
        if ok and curve and pcall(function()
            if Enum.LuaCurveType and Enum.LuaCurveType.Step ~= nil then curve:SetType(Enum.LuaCurveType.Step) end
            curve:AddPoint(0, CreateColor(1, 0.7, 0.25, 1))
            curve:AddPoint(ns.modules.group.LOW, CreateColor(1, 1, 1, 1))
        end) then options.textColor = { curve = curve, property = property } end
    end
    return options
end

-- As an icon of the panel: no sweep, the time in the corner. An aura has no
-- time left: a tick instead.
local function style(button, cell)
    pcall(button.EnableMouse, button, false)
    local back = button:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints()
    back:SetColorTexture(0, 0, 0, 1)
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 1, -1)
    icon:SetPoint("BOTTOMRIGHT", -1, 1)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    button:SetIcon(icon)
    local over = ns.ChildOfGameAura("Frame", button) or button
    if over ~= button then over:SetAllPoints() end
    cell.border = UI.Border(over, 1, 1, 1, 1)
    cell.border:SetColor(UI.ThemeAccent())
    local top = over:CreateTexture(nil, "OVERLAY", nil, 5)
    top:SetColorTexture(1, 1, 1, 0.14)
    top:SetPoint("TOPLEFT", 1, -1)
    top:SetPoint("TOPRIGHT", -1, -1)
    top:SetHeight(1)
    if cell.line == "aura" then
        cell.check = over:CreateTexture(nil, "OVERLAY", nil, 7)
        cell.check:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
        cell.check:SetPoint("CENTER", button, "BOTTOMRIGHT", -4, 5)
    else
        cell.time = UI.Text(over, 9)
        cell.time:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -1, 2)
        if not pcall(button.SetDurationText, button, cell.time, timeOptions()) then button:SetDurationText(cell.time) end
    end
end
-- Sizes and colour of what sits inside the game's button: out of a fight.
local function resize(cell, size)
    ns.PlaceGameAura(cell.slot.button, nil, cell, size)
    pcall(function()
        cell.border:SetColor(UI.ThemeAccent())
        if cell.time then UI.SetFont(cell.time, math.max(8, size * 0.30)) end
        if cell.check then
            local small = math.max(9, math.floor(size * 0.48 + 0.5)) + 2
            cell.check:SetSize(small, small)
        end
    end)
end

local function idsOf(line)
    local keys = line == "aura" and ns.PALADIN_AURAS or line == "fury" and { "righteousFury" } or line == "oath" and { "oathOfLight" } or ns.BLESSINGS
    local map = {}
    for _, key in ipairs(keys) do
        for _, id in ipairs(ns.AuraIDs(key)) do map[id] = true end
    end
    return map
end

local function newCell(line)
    local cell = CreateFrame("Frame", nil, frame)
    cell.line, cell.unit = line, isUnit[line] and line or "player"
    cell:SetSize(22, 22)
    local art = UI.Icon(cell, 22)
    art:SetPoint("CENTER", cell, "CENTER", 0, 0)
    Method(art.cd, "Hide")
    UI.Corners(art)
    cell.art = art
    cell.name = UI.Text(cell, 11)
    cell.name:SetWordWrap(false)
    cells[line] = cell
    return cell
end

local function kept(line)
    return fight.enabled and ns.modules.group.last and ns.modules.group.last[line] or nil
end

-- Without the effect: red, or grey when it is not expected.
local function paint(cell)
    local group, now, art = ns.modules.group, kept(cell.line), cell.art
    -- An ally who left during the fight goes at once, not at its end.
    if now and isUnit[cell.line] and Bool(Call(UnitExists, cell.unit)) ~= true then now = nil end
    cell.there = now ~= nil
    art:SetAlpha(now and 1 or 0)
    cell.name:SetShown(now ~= nil and ns.db.groupNames and true or false)
    if cell.tag then cell.tag:SetAlpha(now and 1 or 0) end
    if not now then return end
    local off = now.line.off or cell.unsure
    art.wash:SetShown(not off)
    if off then art:SetBorderColor(0, 0, 0, 1) art.icon:SetVertexColor(0.45, 0.45, 0.48)
    else art:SetBorderColor(1, 0.16, 0.14, 1) art.icon:SetVertexColor(1, 1, 1) end
    local texture = Click.Picture(now.line.choice)
    if texture then pcall(art.icon.SetTexture, art.icon, texture) end
    Method(art.icon, "SetDesaturated", true)
    art.badge:SetShown(now.line.who ~= nil and not cell.unsure and ns.db.groupClass and UI.ClassIcon(art.badge.icon, group.ClassOf(now.line.who)))
    group.WriteName(cell.name, cell.line, now.line, now.state)
    if cell.unsure and cell.gone then cell.name:SetText("") end
end

-- Someone came, left or changed places during the fight. Oath of Light goes on
-- with the person who had it; if that one left, nobody is said to have it.
local function regroup()
    local now, cell = kept("oath"), cells.oath
    if now and cell and now.line.who then
        local name, found = now.line.active or now.line.choice.value, nil
        for _, unit in ipairs(ns.modules.group.UNITS) do
            if Bool(Call(UnitExists, unit)) == true and ns.Plain(Call(UnitName, unit)) == name then found = unit break end
        end
        cell.gone = found == nil
        if found then
            now.line.who = found
            if cell.slot then ns.SetGameAura(cell.slot, true, found) end
        else
            cell.unsure = true
        end
    end
    for _, other in pairs(cells) do ns.RefreshGameAura(other.slot) end      -- the game does not look at the group by itself
end

local function show()
    if frame then frame:SetAlpha(fight.enabled and ns.state.combat and not ns.testing and 1 or 0) end
end
local function refresh()
    if not frame then return end
    local free, grid = not ns.InCombat(), ns.modules.group.grid
    for line, cell in pairs(cells) do
        if free then cell.unsure, cell.gone = nil, nil end
        paint(cell)
        if free then
            local now = kept(line)
            local choice = now and not now.line.idle and now.line.choice or nil
            cell.after = isUnit[line] and ns.modules.cleanse:Beside() or 0
            Click.InFight(cell, choice and choice.spell, choice and choice.unit or cell.unit, grid and grid.beside or 0, grid and grid.below or 0,
                now and now.line.choices)
            -- Oath of Light: on the one who has it.
            if line == "oath" and now and cell.slot then ns.SetGameAura(cell.slot, true, now.line.who) end
        end
    end
    show()
end

ns.Listen("INIT", function()
    for _, unit in ipairs(ns.modules.group.UNITS) do isUnit[unit] = true end
    frame = CreateFrame("Frame", nil, ns.root)
    fight.frame = frame
    frame:SetSize(1, 1)
    frame:SetAlpha(0)
    Method(frame, "SetIgnoreParentAlpha", true)
    ns.On("GROUP_ROSTER_UPDATE", function()
        if ns.InCombat() then regroup() end
        refresh()
    end)
    ns.Listen("COMBAT", function(inCombat)
        if inCombat then
            show()
        else
            Click.CloseInFight()
            refresh()
        end
        for _, cell in pairs(cells) do ns.RefreshGameAura(cell.slot) end
    end)
    -- Given to someone else during the fight: to whom is not told.
    ns.Listen("CAST", function(key)
        if key == "oathOfLight" and ns.InCombat() and cells.oath then
            cells.oath.unsure = true
            paint(cells.oath)
        end
    end)
    ns.Listen("TEST", show)
end)

-- The panel was drawn, out of a fight. same: its lines have not moved.
function fight:Follow(same)
    if not frame or not self.enabled or ns.InCombat() then return end
    if same then refresh() else self:Place() end
end

-- On the lines of the panel. Out of a fight: the game's buttons sit in these cells.
function fight:Place()
    local group, grid = ns.modules.group, ns.modules.group.grid
    local ready = ns.GameAuraReady()
    self.enabled = ns.db.modules.group and ns.db.groupCombat and grid ~= nil and (ready or self.made) and true or false
    local left, top = group.frame:GetLeft(), group.frame:GetTop()
    local middle, high = ns.root:GetCenter(), ns.root:GetTop()
    if not (left and top and middle and high) then self.enabled = false end
    if self.enabled then
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", ns.root, "TOP", left - middle, top - high)
    end
    for _, line in ipairs(group.LINES) do
        local now = kept(line)
        local cell = cells[line] or (now and newCell(line))
        if now then
            cell:SetSize(grid.size, grid.size)
            cell:ClearAllPoints()
            cell:SetPoint("TOPLEFT", frame, "TOPLEFT", now.x, now.y)
            cell.art:SetIconSize(grid.size)
            UI.CornerSize(cell.art, grid.size)
            cell.art.badge:SetFrameLevel(ns.root:GetFrameLevel() + 27)      -- over what the game draws
            group.PlaceName(cell.name, cell, grid)
            if ready and not cell.slot then
                cell.slot = ns.GameAura("mine_" .. line, cell.unit, cell, MINE, { includeSpellIDs = idsOf(line) }, function(b) style(b, cell) end, 20)
                self.made = self.made or cell.slot ~= nil
            end
            if cell.slot then resize(cell, grid.size) end
        end
        if cell and cell.slot then ns.SetGameAura(cell.slot, now ~= nil) end
    end
    if self.enabled and group.last and not self.made then self.enabled = false end
    refresh()
    return 0
end

ns.Listen("DIAG", function()
    local out = {}
    for _, line in ipairs(ns.modules.group.LINES) do
        local cell = cells[line]
        if cell and cell.there then out[#out + 1] = line .. (cell.slot and "" or " not drawn") .. (cell.button and "" or " no click") end
    end
    ns.Print("Auras and blessings in a fight: " .. (fight.enabled and "on" or "off") .. "  " .. table.concat(out, ", "))
end)
