-- Durandal: the panel during a fight. The blessings panel only lives out of
-- combat, where effects can be read; these cells take its place.
--   cleanse       which allies can be cleansed, one line each
--   groupCombat   every line of the panel stays: aura, Righteous Fury, Oath
--                 of Light and the blessings, in red once they are gone
-- What is on an ally is hidden from addons in a fight: the game itself draws
-- the effect over a cell that shows what it looks like without it. The
-- buttons that cast are prepared before the fight.
local _, ns = ...

local UI = ns.UI
local L = ns.L
local Click = ns.Click
local Call, Bool, Method = ns.Call, ns.Bool, ns.Method

local cleanse = { key = "cleanse", cells = {} }
ns.modules.cleanse = cleanse

local REMOVABLE = "HARMFUL|RAID"               -- for the game: what this player can remove
local MINE = "HELPFUL|PLAYER"                  -- what this player has given
local REST, NAME_REST = 0.30, 0.55             -- opacity of a cell with nothing to remove
local cells = cleanse.cells                    -- [line]
local frame, holder, drive, driven
local isUnit = {}

-- The spell for it: Cleanse also removes magic.
local function spellID()
    return ns.db.cleanse and (ns.KnownSpell("cleanse") or ns.KnownSpell("purify")) or nil
end

---------------------------------------------------------------------------
-- What the game draws
---------------------------------------------------------------------------
-- An effect to remove: picture, time, and an edge in the colour of its kind
-- (magic, poison, disease).
local function styleRemovable(button, size)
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
-- An effect of the player. An aura has no time left: a tick instead.
local function styleMine(button, size, line)
    local parts = ns.StyleGameAura(button, size, "mine")
    if line == "aura" then
        local over = ns.ChildOfGameAura("Frame", button)
        local check = over and over:CreateTexture(nil, "OVERLAY", nil, 7)
        if check then
            check:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
            check:SetSize(size * 0.6, size * 0.6)
            check:SetPoint("CENTER", button, "BOTTOMRIGHT", -4, 5)
        end
    end
    return parts
end

local function idsOf(line)
    local keys = line == "aura" and ns.PALADIN_AURAS or line == "fury" and { "righteousFury" } or line == "oath" and { "oathOfLight" } or ns.BLESSINGS
    local map = {}
    for _, key in ipairs(keys) do
        for _, id in ipairs(ns.AuraIDs(key)) do map[id] = true end
    end
    return map
end

---------------------------------------------------------------------------
-- Cells
---------------------------------------------------------------------------
local function newCell(line)
    local cell = CreateFrame("Frame", nil, frame)
    cell.line, cell.unit = line, isUnit[line] and line or "player"
    cell:SetSize(22, 22)
    -- What does not come from the game: free to change in a fight.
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

-- As it is without the effect: dim for what could be removed, red (or grey
-- when it is not expected) for what the player gives.
local function paint(cell)
    local group = ns.modules.group
    local kept = cleanse.full and group.last and group.last[cell.line]
    local there
    if cleanse.full then there = kept ~= nil else there = isUnit[cell.line] and Bool(Call(UnitExists, cell.unit)) == true end
    there = cleanse.enabled and there or false
    cell.there = there
    local art = cell.art
    art:SetAlpha(there and (kept and 1 or REST) or 0)
    cell.name:SetShown(there and ns.db.groupNames and true or false)
    cell.name:SetAlpha(kept and 1 or NAME_REST)
    if not there then return end
    local who = kept and kept.line.who or not kept and cell.unit or nil
    local off = kept and (kept.line.off or cell.unsure)
    art.wash:SetShown(kept and not off or false)
    if kept and not off then art:SetBorderColor(1, 0.16, 0.14, 1) else art:SetBorderColor(0, 0, 0, 1) end
    if off then art.icon:SetVertexColor(0.45, 0.45, 0.48) else art.icon:SetVertexColor(1, 1, 1) end
    local texture = Click.Picture(kept and kept.line.choice or { spell = spellID() })
    if texture then pcall(art.icon.SetTexture, art.icon, texture) end
    Method(art.icon, "SetDesaturated", true)
    art.badge:SetShown(who ~= nil and ns.db.groupClass and UI.ClassIcon(art.badge.icon, group.ClassOf(who)))
    if kept then
        group.WriteName(cell.name, cell.line, kept.line, kept.state)
    else
        local name = Call(UnitName, cell.unit)
        if ns.Present(name) then pcall(cell.name.SetText, cell.name, name) end
        cell.name:SetTextColor(group.ClassColor(cell.unit))
    end
end

-- Left click: cleanse that ally. Right click, or left without a spell to
-- cleanse: what the panel would give.
local function actions(cell)
    local group = ns.modules.group
    local kept = cleanse.full and group.last and group.last[cell.line]
    local remove = isUnit[cell.line] and spellID()
    local give = kept and not kept.line.idle and kept.line.choice or nil
    local on = give and (give.unit or cell.unit)
    if remove then return remove, cell.unit, give and give.spell, on end
    return give and give.spell, on
end
local function tooltip(button)
    local a = button.actions
    if not (GameTooltip and a) then return end
    local function line(form, spell, unit)
        local name = ns.Plain(Call(UnitName, unit)) or unit
        GameTooltip:AddLine(string.format(form, ns.SpellName(spell) or "?", name), 0.6, 1, 0.75)
    end
    GameTooltip:SetOwner(button, "ANCHOR_TOP")
    GameTooltip:SetText("Durandal")
    if a[1] then line(L.FIGHT_LEFT, a[1], a[2]) end
    if a[3] then line(L.FIGHT_RIGHT, a[3], a[4]) end
    GameTooltip:Show()
end

-- The button over a cell. Only out of a fight; the game shows them during it.
local function cover(cell)
    if not ns.CanLayout(holder) then return end
    local button = cell.button
    local a = { actions(cell) }
    if not (cell.there and (a[1] or a[3])) then
        if button then button:Hide() end
        return
    end
    if button == nil then
        button = Click.SecureButton(holder) or false
        cell.button = button
        if button then
            button:HookScript("OnEnter", function(self) cell.edge:SetShown(true) tooltip(self) end)
            button:HookScript("OnLeave", function() cell.edge:SetShown(false) if GameTooltip then GameTooltip:Hide() end end)
            cell.edge = UI.Border(cell, 1, 1, 1, 1, "OVERLAY", -2)
            cell.edge:SetShown(false)
        end
    end
    if not button then return end
    if not driven then driven = drive() end
    local at, k = Click.BoxOf(cell, holder)
    if not at then button:Hide() return end
    local grid = ns.modules.group.grid
    button.actions = a
    local signature = string.format("%s@%s %s@%s %.1f %.1f %.1f %.1f %.1f", tostring(a[1]), tostring(a[2]), tostring(a[3]), tostring(a[4]),
        at[1], at[2], at[3], at[4], grid.beside + grid.below)
    if button.signature ~= signature then
        button.signature = signature
        button:SetFrameLevel((ns.Num(Method(cell, "GetFrameLevel")) or 1) + 40)
        button:SetSize(at[3] - at[1] + grid.beside * k, at[4] - at[2] + grid.below * k)
        button:ClearAllPoints()
        button:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", at[1], at[2] - grid.below * k)
        for n = 1, 2 do
            local spell, unit = a[n * 2 - 1], a[n * 2]
            button:SetAttribute("type" .. n, spell and "spell" or nil)
            button:SetAttribute("spell" .. n, spell)
            button:SetAttribute("unit" .. n, spell and unit or nil)
        end
    end
    button:Show()
end

---------------------------------------------------------------------------
-- When, and where
---------------------------------------------------------------------------
local function show()
    if frame then frame:SetAlpha(cleanse.enabled and ns.state.combat and not ns.testing and 1 or 0) end
end
local function refresh()
    if not frame then return end
    local free = not ns.InCombat()
    for line, cell in pairs(cells) do
        if free then cell.unsure = nil end
        paint(cell)
        if free then
            cover(cell)
            -- Oath of Light: on the one who has it.
            local kept = line == "oath" and ns.modules.group.last and ns.modules.group.last.oath
            if kept and cell.mine then ns.SetGameAura(cell.mine, cleanse.full, kept.line.who) end
        end
    end
    show()
end

ns.Listen("INIT", function()
    for _, unit in ipairs(ns.modules.group.UNITS) do isUnit[unit] = true end
    frame = CreateFrame("Frame", nil, ns.root)
    cleanse.frame = frame
    frame:SetSize(1, 1)
    frame:SetAlpha(0)
    Method(frame, "SetIgnoreParentAlpha", true)
    holder, drive = Click.NewHolder("[combat] show; hide")
    cleanse.holder = holder
    ns.On("GROUP_ROSTER_UPDATE", refresh)
    ns.Listen("COMBAT", function(inCombat)
        if inCombat then show() else refresh() end       -- after it: who came or left meanwhile
        for _, cell in pairs(cells) do
            ns.RefreshGameAura(cell.mine)
            ns.RefreshGameAura(cell.removable)
        end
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
function cleanse:Follow(same)
    if not frame or ns.InCombat() then return end
    if self.full and not same then self:Place() elseif self.full then refresh() end
end

-- Where the blessings panel is: on its lines when they all stay, else one
-- after the other from its start. Out of a fight: the game's buttons sit in
-- these cells.
function cleanse:Place()
    local group, grid = ns.modules.group, ns.modules.group.grid
    self.full = ns.db.groupCombat and true or false
    local ready = ns.GameAuraReady()
    self.enabled = ns.db.modules.group and grid ~= nil and (self.full or spellID() ~= nil) and (ready or self.made) and true or false
    local left, right, top = group.frame:GetLeft(), group.frame:GetRight(), group.frame:GetTop()
    local middle, high = ns.root:GetCenter(), ns.root:GetTop()
    if not (left and right and top and middle and high) then self.enabled = false end
    if not self.enabled then refresh() return 0 end
    local size = grid.size
    -- Whole points only in the compact form from the right edge.
    local fromRight = not self.full and grid.toLeft
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", ns.root, "TOP", (fromRight and right or left) - middle, top - high)
    for _, line in ipairs(group.LINES) do
        local kept = self.full and group.last and group.last[line]
        local rank
        for i, unit in ipairs(group.UNITS) do if unit == line then rank = i end end
        local x, y
        if kept then
            x, y = kept.x, kept.y
        elseif not self.full and rank then
            local along, across = rank - 1, 0
            if grid.perLine > 0 then along, across = (rank - 1) % grid.perLine, math.floor((rank - 1) / grid.perLine) end
            local column, row = across, along
            if grid.row then column, row = along, across end
            x, y = (fromRight and -(column + 1) * grid.stepX + group.GAP or column * grid.stepX) + grid.shift, -row * grid.stepY
        end
        local cell = cells[line] or (x and newCell(line))
        if cell and x then
            cell:SetSize(size, size)
            cell:ClearAllPoints()
            cell:SetPoint("TOPLEFT", frame, "TOPLEFT", x, y)
            cell.art:SetIconSize(size)
            UI.CornerSize(cell.art, size)
            cell.art.badge:SetFrameLevel(ns.root:GetFrameLevel() + 27)      -- over a blessing, under what can be removed
            local under = grid.below > 0
            UI.SetFont(cell.name, under and 9 or math.max(9, math.floor(size * 0.5)))
            cell.name:ClearAllPoints()
            if under then cell.name:SetPoint("TOP", cell, "BOTTOM", 0, -1) else cell.name:SetPoint("LEFT", cell, "RIGHT", 5, 0) end
            cell.name:SetWidth(under and group.NAME_CELL or group.NAME_WIDTH - 8)
            cell.name:SetJustifyH(under and "CENTER" or "LEFT")
            if ready then
                if self.full and not cell.mine then
                    cell.mine = ns.GameAura("mine_" .. line, cell.unit, cell, MINE, { includeSpellIDs = idsOf(line) },
                        function(b) cell.mineParts = styleMine(b, size, line) end, 20)
                end
                if rank and not cell.removable then
                    cell.removable = ns.GameAura("cleanse_" .. line, cell.unit, cell, REMOVABLE, nil,
                        function(b) cell.removableParts = styleRemovable(b, size) end, 30)
                end
                self.made = self.made or cell.mine ~= nil or cell.removable ~= nil
            end
        end
        if cell then
            for _, slot in ipairs({ "mine", "removable" }) do
                if cell[slot] then
                    local on = x ~= nil
                    if slot == "mine" then on = on and self.full else on = on and spellID() ~= nil end
                    ns.SetGameAura(cell[slot], on)
                    if on then ns.PlaceGameAura(cell[slot].button, cell[slot .. "Parts"], cell, size) end
                end
            end
        end
    end
    if not self.made then self.enabled = false end
    refresh()
    return 0
end

ns.Listen("DIAG", function()
    local out = {}
    for _, line in ipairs(ns.modules.group.LINES) do
        local cell = cells[line]
        if cell and cell.there then
            out[#out + 1] = line .. (cell.mine and cell.mine.on and " effect" or "") .. (cell.removable and cell.removable.on and " cleanse" or "")
                .. (cell.button and "" or " no click")
        end
    end
    ns.Print("Panel in a fight: " .. (cleanse.enabled and (cleanse.full and "every line" or "cleansing only") or "off") .. "  spell: " .. tostring(spellID())
        .. "  " .. table.concat(out, ", "))
end)
