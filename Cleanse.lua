-- Durandal: in a fight, which allies can be cleansed, and a click to do it.
-- What is on an ally is hidden from addons then: the game itself draws the
-- effect that the player can remove, over a dim icon that is always there.
--   in the HUD   in place of the blessings panel, or beside each ally when
--                that one stays on screen (Fight.lua)
--   on its own   a row or a column, placed with the mouse
local _, ns = ...

local UI = ns.UI
local L = ns.L
local Click = ns.Click
local Call, Bool, Method = ns.Call, ns.Bool, ns.Method

local cleanse = { key = "cleanse", cells = {} }
ns.modules.cleanse = cleanse

local FILTER = "HARMFUL|RAID"                  -- for the game: what this player can remove
local REST, SHADE, NAME_REST = 0.75, 0.5, 0.6  -- a cell with nothing to remove: opacity, darkness; opacity of its name
local EXAMPLES = { "PALADIN", "WARRIOR", "HUNTER", "MAGE", "PRIEST" }
local cells = cleanse.cells                    -- [unit]
local frame

-- The spell for it: Cleanse also removes magic.
function cleanse.Spell()
    return ns.KnownSpell("cleanse") or ns.KnownSpell("purify")
end
local function kept()
    return ns.db.groupCombat and ns.db.modules.group and true or false
end
-- Room that each line of the panel leaves for it, or nil.
function cleanse:Beside()
    if not (ns.db.modules.cleanse and kept() and ns.RowLayout("cleanse").mode == "stack" and cleanse.Spell()) then return nil end
    return ns.db.sizes.group + ns.modules.group.GAP
end

-- The effect as the game draws it: picture, time, and an edge in the colour
-- of its kind (magic, poison, disease).
local function style(button, size)
    local parts = ns.StyleGameAura(button, size, "cleanse")
    local over = ns.ChildOfGameAura("Frame", button)
    if not over then return parts end
    over:SetAllPoints()
    for _, inset in ipairs({ 0, -1 }) do
        for _, edge in ipairs(UI.Border(over, 1, 1, 1, 1, "OVERLAY", inset)) do
            local kinds = Enum and Enum.CustomAuraButtonDispelTypeTextureStyle
            if not (kinds and pcall(button.AddDispelTypeTexture, button, edge, { style = kinds.PreserveAsset })) then
                edge:SetColorTexture(1, 0.25, 0.85, 1)
            end
        end
    end
    return parts
end

local function newCell(unit)
    local cell = CreateFrame("Frame", nil, frame)
    cell.unit = unit
    cell:SetSize(22, 22)
    -- What does not come from the game: free to change in a fight.
    local art = UI.Icon(cell, 22)
    art:SetPoint("CENTER", cell, "CENTER", 0, 0)
    Method(art.cd, "Hide")
    UI.Corners(art)
    cell.art = art
    cell.name = UI.Text(cell, 11)
    cell.name:SetWordWrap(false)
    cells[unit] = cell
    return cell
end

-- While the HUD is being moved, a block of its own shows as with a full group.
local function moving()
    return cleanse.enabled and cleanse.detached and not ns.db.locked and not ns.InCombat() and not ns.state.combat
end

local function paint(cell, rank)
    local group, example = ns.modules.group, moving()
    cell.there = cleanse.enabled and cell.placed and (example or Bool(Call(UnitExists, cell.unit)) == true) or false
    cell.art:SetAlpha(cell.there and (example and 0.9 or REST) or 0)
    -- Beside a line of the panel, that line says who it is.
    local named = cell.there and not cleanse.beside
    cell.name:SetShown(named and ns.db.groupNames and true or false)
    cell.name:SetAlpha(example and 1 or NAME_REST)
    if not cell.there then return end
    local texture = Click.Picture({ spell = cleanse.Spell() })
    if texture then pcall(cell.art.icon.SetTexture, cell.art.icon, texture) end
    -- In its own colours: grey, the picture of the spell looks like an empty square.
    cell.art.icon:SetVertexColor(SHADE, SHADE, SHADE)
    cell.art.badge:SetShown(named and ns.db.groupClass and UI.ClassIcon(cell.art.badge.icon, example and EXAMPLES[rank] or group.ClassOf(cell.unit)))
    if example then
        cell.name:SetText(rank == 1 and L.GROUP_ME or L.GROUP_ALLY .. " " .. rank - 1)
        cell.name:SetTextColor(0.92, 0.92, 0.94)
    else
        local name = Call(UnitName, cell.unit)
        if ns.Present(name) then pcall(cell.name.SetText, cell.name, name) end
        cell.name:SetTextColor(group.ClassColor(cell.unit))
    end
end

local function show()
    if frame then frame:SetAlpha(cleanse.enabled and not ns.testing and (ns.state.combat or moving()) and 1 or 0) end
end
local function refresh()
    if not frame then return end
    local grid = cleanse.grid
    for rank, unit in ipairs(ns.modules.group.UNITS) do
        local cell = cells[unit]
        if cell then
            paint(cell, rank)
            if not ns.InCombat() then
                Click.InFight(cell, cell.there and not moving() and cleanse.Spell() or nil, unit,
                    grid and not cleanse.beside and grid.beside or 0, grid and not cleanse.beside and grid.below or 0)
            end
        end
    end
    show()
end

ns.Listen("INIT", function()
    frame = CreateFrame("Frame", nil, ns.root)
    cleanse.frame = frame
    frame:SetSize(1, 1)
    frame:SetAlpha(0)
    Method(frame, "SetIgnoreParentAlpha", true)
    ns.On("GROUP_ROSTER_UPDATE", function()
        refresh()
        for _, cell in pairs(cells) do ns.RefreshGameAura(cell.slot) end        -- the game does not look at the group by itself
    end)
    ns.Listen("COMBAT", function(inCombat)
        if inCombat then show() else refresh() end       -- after it: who came or left meanwhile
        for _, cell in pairs(cells) do ns.RefreshGameAura(cell.slot) end
    end)
    ns.Listen("TEST", show)
end)
-- Before Edit.lua, which puts its handle on top of the block.
ns.Listen("LOCK", refresh)

-- The panel was drawn, out of a fight. same: its lines have not moved.
function cleanse:Follow(same)
    if frame and self.enabled and not self.detached and not same and not ns.InCombat() then self:Place() end
end

-- Out of a fight: the game's buttons sit in these cells.
function cleanse:Place()
    local group, layout = ns.modules.group, ns.RowLayout("cleanse")
    local ready = ns.GameAuraReady()
    self.detached = layout.mode ~= "stack"
    self.beside = not self.detached and kept()
    local grid = self.detached and group.Grid("cleanse") or group.grid
    self.grid = grid
    self.enabled = ns.db.modules.cleanse and grid ~= nil and cleanse.Spell() ~= nil and (ready or self.made) and true or false
    local left, right, top = group.frame:GetLeft(), group.frame:GetRight(), group.frame:GetTop()
    local middle, high = ns.root:GetCenter(), ns.root:GetTop()
    if not (left and right and top and middle and high) then self.enabled = false end
    if not self.enabled then refresh() return 0 end

    -- The block: every place of the group, on the grid.
    local units, size = group.UNITS, grid.size
    local perLine = grid.perLine > 0 and math.min(grid.perLine, #units) or #units
    local lines = math.ceil(#units / perLine)
    local columns, rows = grid.row and perLine or lines, grid.row and lines or perLine
    local width, height = columns * grid.stepX - group.GAP, rows * grid.stepY - group.GAP
    frame:ClearAllPoints()
    if self.detached then
        frame:SetSize(width, height)
        local x, y = layout.x, layout.y
        if type(x) ~= "number" or type(y) ~= "number" then
            -- Never moved: right of the panel.
            x, y = math.floor(right - middle + 16 + (grid.toLeft and width or 0) + 0.5), math.floor(top - high + 0.5)
        end
        frame:SetPoint(grid.toLeft and "TOPRIGHT" or "TOPLEFT", ns.root, "TOP", x, y)
    else
        frame:SetSize(1, 1)
        local x = self.beside and group.KeptLeft() or left
        if grid.toLeft and not self.beside then x = right - width end
        frame:SetPoint("TOPLEFT", ns.root, "TOP", x - middle, top - high)
    end
    for rank, unit in ipairs(units) do
        local x, y
        if self.beside then
            local line = group.last and group.last[unit]
            if line and grid.row then x, y = line.x, line.y - size - grid.below - group.GAP
            elseif line then x, y = line.x + size + grid.beside + group.GAP, line.y end
        else
            local along, across = (rank - 1) % perLine, math.floor((rank - 1) / perLine)
            local column, row = across, along
            if grid.row then column, row = along, across end
            if grid.toLeft then column = columns - 1 - column end
            x, y = column * grid.stepX + grid.shift, -row * grid.stepY
        end
        local cell = cells[unit] or (x and newCell(unit))
        if cell then cell.placed = x ~= nil end
        if x then
            cell:SetSize(size, size)
            cell:ClearAllPoints()
            cell:SetPoint("TOPLEFT", frame, "TOPLEFT", x, y)
            cell.art:SetIconSize(size)
            UI.CornerSize(cell.art, size)
            group.PlaceName(cell.name, cell, grid)
            if ready and not cell.slot then
                cell.slot = ns.GameAura("cleanse_" .. unit, unit, cell, FILTER, nil, function(b) cell.parts = style(b, size) end, 20)
                self.made = self.made or cell.slot ~= nil
            end
            if cell.slot then ns.PlaceGameAura(cell.slot.button, cell.parts, cell, size) end
        end
        if cell and cell.slot then ns.SetGameAura(cell.slot, x ~= nil) end
    end
    if not self.made and (not self.beside or group.last) then self.enabled = false end
    refresh()
    return 0
end

ns.Listen("DIAG", function()
    local out = {}
    for _, unit in ipairs(ns.modules.group.UNITS) do
        local cell = cells[unit]
        if cell and cell.there then out[#out + 1] = unit .. (cell.slot and "" or " not drawn") .. (cell.button and "" or " no click") end
    end
    ns.Print("Cleansing in a fight: " .. (cleanse.enabled and (cleanse.detached and "on its own" or cleanse.beside and "beside the panel" or "in its place") or "off")
        .. "  spell: " .. tostring(cleanse.Spell()) .. "  " .. table.concat(out, ", "))
end)
