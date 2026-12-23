-- Durandal: what to do before a fight, out of combat only (where everything
-- can be read): a blessing, an aura, Righteous Fury for a tank, an oil or a
-- stone on the weapon, and a trinket to change (chosen in Trinkets.lua). One
-- small marker each, left of the mana bar or wherever the player moved them.
-- A click casts it or puts it on; the mouse over it lists the other choices.
local _, ns = ...

local UI = ns.UI
local L = ns.L
local Click = ns.Click
local Call, Num, Bool, IsSecret = ns.Call, ns.Num, ns.Bool, ns.IsSecret

local reminders = { key = "prep" }
ns.modules.prep = reminders

local LOW = { blessing = 300, aura = 0, fury = 300, oil = 300 }        -- seconds left: worth renewing
local GAP, LABEL = 4, 12
local KINDS = { "blessing", "aura", "fury", "oil", "trinket" }
ns.REMINDER_KINDS = KINDS
local SLOTS_OF = { blessing = { 1 }, aura = { 1 }, fury = { 1 }, oil = { 16 }, trinket = { 13, 14 } }
local SPELLS_OF = { blessing = ns.BLESSINGS, aura = ns.PALADIN_AURAS, fury = { "righteousFury" } }

---------------------------------------------------------------------------
-- What the player has on, cast by the player: another paladin's blessing or
-- aura does not count. Returns the spell key and the seconds left (true:
-- there, without an end); nil without one; false when the game hides it.
---------------------------------------------------------------------------
local function active(kind)
    local mine = ns.MyEffects("player")
    if not mine then return false end
    for _, key in ipairs(SPELLS_OF[kind]) do
        if mine[key] then return key, mine[key] end
    end
    return nil
end

-- Righteous Fury: a tank's, and that of whoever uses it. It is remembered
-- once seen; taken off long before its end, it is no longer wanted.
local furyEnds
local function watchFury()
    local key, left = active("fury")
    if key == false then return end                -- hidden for now
    if left then
        ns.db.prepMemory = type(ns.db.prepMemory) == "table" and ns.db.prepMemory or {}
        ns.db.prepMemory.fury = true
    elseif furyEnds and GetTime() < furyEnds - 60 and type(ns.db.prepMemory) == "table"
        and not Bool(Call(UnitIsDeadOrGhost, "player")) then
        ns.db.prepMemory.fury = false
    end
    furyEnds = left and left ~= true and GetTime() + left or nil
end
ns.WatchFury = watchFury
ns.On("PLAYER_DEAD", function() furyEnds = nil end)
function ns.FuryWanted()
    if ns.db.fury == "never" or not ns.KnownSpell("righteousFury") then return false end
    if ns.db.fury == "always" or (ns.build and ns.build.tank) then return true end
    return type(ns.db.prepMemory) == "table" and ns.db.prepMemory.fury == true
end

---------------------------------------------------------------------------
-- What is on the weapon: seconds left, true without a readable time, nil
-- when there is nothing, false when the game hides it. Then its enchantment.
-- Only an oil or a stone counts: a permanent enchantment is another matter.
---------------------------------------------------------------------------
local TYPES = (Enum and Enum.ItemEnchantType) or {}
local TEMPORARY = TYPES.Temporary or 2
local MAIN_HAND = (Enum and Enum.WeaponSlot and Enum.WeaponSlot.MainHand) or 0
local isOil = {}
for _, oil in ipairs(ns.OILS) do isOil[oil.enchant] = true end

local function onWeapon()
    if ns.Restriction() then return false end
    local get = C_Item and C_Item.GetWeaponEnchantInfo
    if get then
        local list = Call(get, MAIN_HAND)
        if IsSecret(list) then return false end
        -- One entry per enchantment; some are empty.
        for _, entry in ipairs(type(list) == "table" and list or {}) do
            local has, id = Bool(entry.hasEnchant), Num(entry.enchantID)
            if has == nil then return false end
            if has and (Num(entry.enchantType) == TEMPORARY or (id and isOil[id])) then
                local left = Num(entry.timeLeft)
                return left and left > 0 and left / 1000 or true, id
            end
        end
        if type(list) == "table" then return nil end
    end
    -- No list at all: the older function, else a bare weapon.
    if not GetWeaponEnchantInfo then return nil end
    local has, left, _, id = Call(GetWeaponEnchantInfo)
    if IsSecret(has) then return false end
    if not has then return nil end
    left = Num(left)
    return left and left / 1000 or true, Num(id)
end
-- As the game gives it, for the report.
function ns.WeaponReport()
    local out = {}
    local list = C_Item and C_Item.GetWeaponEnchantInfo and Call(C_Item.GetWeaponEnchantInfo, MAIN_HAND)
    for _, entry in ipairs(type(list) == "table" and list or {}) do
        out[#out + 1] = string.format("[%s type %s id %s left %s]", tostring(Bool(entry.hasEnchant)), tostring(Num(entry.enchantType)),
            tostring(Num(entry.enchantID)), tostring(Num(entry.timeLeft)))
    end
    return (type(list) == "table" and "" or "no list ") .. table.concat(out, " ")
end

---------------------------------------------------------------------------
-- What could be used. ns.db.prepMemory[kind] = what the player last had
-- there, or chose: offered again.
---------------------------------------------------------------------------
local function memory()
    if type(ns.db.prepMemory) ~= "table" then ns.db.prepMemory = {} end
    return ns.db.prepMemory
end
-- Only what has just been put on is learned: the player may have chosen
-- another one while the old one is still there.
local seen = {}                        -- [kind] = value; false: none; nil: not looked at yet
local function learn(kind, value)
    if value == nil then seen[kind] = false return end
    if seen[kind] == value then return end
    local first = seen[kind] == nil
    seen[kind] = value
    if not (first and memory()[kind]) then memory()[kind] = value end
end

local function weaponType()
    local itemID = Num(Call(GetInventoryItemID, "player", 16))
    if not itemID then return nil end
    local getInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    local _, _, _, _, _, classID, subclassID = Call(getInstant, itemID)
    if Num(classID) ~= 2 then return nil end          -- not a weapon
    return Num(subclassID)
end
local function carried(itemID)
    local getCount = (C_Item and C_Item.GetItemCount) or GetItemCount
    return (Num(Call(getCount, itemID)) or 0) > 0
end
local function levelOK(itemID)
    local _, _, _, _, minLevel = Call((C_Item and C_Item.GetItemInfo) or GetItemInfo, itemID)
    return (Num(minLevel) or 0) <= (Num(Call(UnitLevel, "player")) or 0)
end

-- Everything that could go there: { value (as remembered), spell or item }.
local function choices(kind)
    local list, had = {}, {}
    if kind == "oil" then
        local subclass = weaponType()
        for _, oil in ipairs(subclass and ns.OILS or {}) do
            if (not oil.fits or oil.fits[subclass]) and not had[oil.enchant] and carried(oil.item) and levelOK(oil.item) then
                had[oil.enchant] = true
                list[#list + 1] = { value = oil.enchant, item = oil.item }
            end
        end
    else
        for _, key in ipairs(SPELLS_OF[kind]) do
            local id = ns.KnownSpell(key)
            if id then list[#list + 1] = { value = key, spell = id } end
        end
    end
    return list
end

-- The usual one, else the one of the build, else the first. Then the next one
-- when there is a choice, and everything there is.
local function pick(kind)
    local list, at = choices(kind), nil
    for _, wanted in ipairs({ memory()[kind] or false, ns.build and ns.build[kind] or false }) do
        for i, choice in ipairs(list) do if not at and choice.value == wanted then at = i end end
    end
    at = at or 1
    return list[at], #list > 1 and list[at % #list + 1] or nil, list
end

-- when: "always" | "instance" (dungeon and raid) | "never"
local function wantedHere(when)
    if when == "never" then return false end
    if when == "instance" then
        local _, kind = Call(IsInInstance)
        kind = ns.Plain(kind)
        return kind == "party" or kind == "raid"
    end
    return true
end

-- Is this kind of reminder for this character? Righteous Fury: tanks only,
-- unless asked for.
function ns.ReminderOn(kind)
    if kind == "trinket" then return ns.db.modules.trinket end
    if not ns.db.modules.prep or ns.db.prep[kind] == false then return false end
    if kind ~= "oil" and ns.db.modules.group then return false end          -- the panel shows them (Group.lua)
    if kind == "fury" then return ns.FuryWanted() end
    if kind == "oil" then return ns.db.oils ~= "never" end
    return #choices(kind) > 0
end

-- Drawn in the options window, even while the part is switched off.
function ns.ReminderInPreview(kind)
    if ns.db.prep[kind] == false or (kind ~= "oil" and ns.db.modules.group) then return false end
    if kind == "fury" then return ns.FuryWanted() end
    if kind == "oil" then return ns.db.oils ~= "never" end
    return true
end

-- Pictures, also for the drawing in the options window.
local SAMPLES = { oil = 20749 }
function ns.ReminderPicture(kind)
    if kind == "trinket" then return Click.Picture({ item = ns.trinkets.Sample() }) end
    local choice = pick(kind)
    if choice then return Click.Picture(choice) end
    if SAMPLES[kind] then return Click.Picture({ item = SAMPLES[kind] }) end
    local def = ns.SPELLS[SPELLS_OF[kind][1]]
    return def and Click.Picture({ spell = def.ids[#def.ids] })
end
ns.WeaponType = weaponType
ns.TRINKET_ICON = "Interface\\Icons\\INV_Jewelry_Talisman_07"      -- when there is none to show

---------------------------------------------------------------------------
-- Markers
---------------------------------------------------------------------------
local marks = {}                                -- [kind][slot]
for _, kind in ipairs(KINDS) do marks[kind] = {} end
local update

local function paintEdge(mark)
    if mark.hovered then
        mark:SetBorderColor(1, 1, 1, 1)
    elseif mark.kind == "trinket" then
        mark:SetBorderColor(UI.ThemeAccent())
    elseif mark.low then
        mark:SetBorderColor(1, 0.75, 0.2, 1)
    else
        mark:SetBorderColor(1, 0.2, 0.18, 1)
    end
end

local function paint(mark, want)
    if not (want.picture and pcall(mark.icon.SetTexture, mark.icon, want.picture)) then
        mark.icon:SetTexture(mark.kind == "trinket" and ns.TRINKET_ICON or "Interface\\Icons\\INV_Misc_QuestionMark")
    end
    mark.choice, mark.offer, mark.low, mark.next, mark.choices = want.choice, want.offer, want.low, want.next, want.choices
    mark.label:SetText(L["MARK_" .. mark.kind])
    if mark.kind == "trinket" then mark.icon:SetVertexColor(1, 1, 1)
    elseif want.low then mark.icon:SetVertexColor(1, 0.9, 0.6)
    else mark.icon:SetVertexColor(1, 0.72, 0.70) end
    paintEdge(mark)
end

-- Where the player put this kind on its own (edit mode), or nil.
local function ownPlace(kind)
    local place = ns.GetPlace("reminder:" .. kind)
    if type(place) == "table" and place.row == "free" and type(place.x) == "number" and type(place.y) == "number" then return place end
    return nil
end
function ns.ReminderPlace(kind) return ownPlace(kind) end

-- The kinds in the order of the block.
function ns.ReminderOrder()
    local out, rank = {}, {}
    for i, kind in ipairs(KINDS) do
        local place = ns.GetPlace("reminder:" .. kind)
        out[i], rank[kind] = kind, { type(place) == "table" and tonumber(place.order) or i, i }
    end
    table.sort(out, function(a, b)
        if rank[a][1] ~= rank[b][1] then return rank[a][1] < rank[b][1] end
        return rank[a][2] < rank[b][2]
    end)
    return out
end
-- Puts a kind in the block, in front of another one (nil = at the end).
function ns.PutReminder(kind, before)
    local list = {}
    for _, other in ipairs(ns.ReminderOrder()) do
        if other == before then list[#list + 1] = kind end
        if other ~= kind then list[#list + 1] = other end
    end
    if not before then list[#list + 1] = kind end
    for i, one in ipairs(list) do
        local place = ns.GetPlace("reminder:" .. one) or {}
        place.order = i
        if one == kind then place.row = nil end
        ns.SetPlace("reminder:" .. one, place)
    end
end
-- Takes a kind out of the block: where it last was on its own, else on the
-- other side of the HUD, level with the mana bar.
function ns.TakeReminderOut(kind)
    local place = ns.GetPlace("reminder:" .. kind) or {}
    if not (type(place.x) == "number" and type(place.y) == "number") then
        local bar = ns.modules.mana
        local _, y = Call(ns.root.GetCenter, ns.root)
        if bar and bar.enabled and bar.frame then _, y = Call(bar.frame.GetCenter, bar.frame) end
        local top = Num(Call(ns.root.GetTop, ns.root))
        place.x = math.floor(ns.db.width / 2 + 8 + ns.db.sizes.prep / 2 + 0.5)
        place.y = Num(y) and top and math.floor(y - top + 0.5) or -60
    end
    place.row = "free"
    ns.SetPlace("reminder:" .. kind, place)
end

-- Places the markers shown, and gives the frame the size of the block. In
-- the HUD: a line per kind, from the bar outwards. On its own: the same block
-- (column), all in a line (row), or as many per line as the player wants.
-- A kind taken out of the block stands where it was dropped.
local function arrange(shown)
    local size, layout = ns.db.sizes.prep, ns.RowLayout("prep")
    local stepX, stepY = size + GAP, size + LABEL
    local perLine = reminders.detached and tonumber(layout.perLine) or 0
    local toRight = reminders.detached and not ns.GrowsLeft("prep")
    local corner, side = toRight and "TOPLEFT" or "TOPRIGHT", toRight and 1 or -1
    local columns, lines, kind, line, column = 0, 0, nil, -1, 0
    local rank, seen = 0, {}
    for _, mark in ipairs(shown) do
        local place = ownPlace(mark.kind)
        local nth = seen[mark.kind] or 0                 -- 0 for the first of its kind, 1 for the second
        seen[mark.kind] = nth + 1
        mark.place = place
        mark.size = place and tonumber(place.size) or size
        mark.placeShift = nth * (mark.size + GAP)
        mark:SetIconSize(mark.size)
        mark:ClearAllPoints()
        if place then
            mark:SetPoint("CENTER", ns.root, "TOP", place.x + mark.placeShift, place.y)
        else
            if perLine > 0 then
                local along, across = rank % perLine, math.floor(rank / perLine)
                if layout.mode == "column" then line, column = along, across else line, column = across, along end
            elseif reminders.detached and layout.mode == "row" then
                line, column = 0, rank
            elseif mark.kind ~= kind then
                kind, line, column = mark.kind, line + 1, 0
            else
                column = column + 1
            end
            rank = rank + 1
            columns, lines = math.max(columns, column + 1), math.max(lines, line + 1)
            mark:SetPoint(corner, reminders.frame, corner, side * column * stepX, -line * stepY)
        end
        mark:Show()
    end
    reminders.inBlock = rank                             -- how many are left in it
    columns, lines = math.max(1, columns), math.max(1, lines)
    reminders.frame:SetSize(columns * stepX - GAP, lines * stepY)
end

-- A kind dropped at cx, cy: back in the block when it is on it or right next
-- to it, in front of the first one it was dropped before. False elsewhere.
function reminders:Drop(kind, cx, cy)
    local f, size, layout = self.frame, ns.db.sizes.prep, ns.RowLayout("prep")
    local left, right, top, bottom = f:GetLeft(), f:GetRight(), f:GetTop(), f:GetBottom()
    if not (left and right and top and bottom) then return false end
    if cx < left - size / 2 or cx > right + size / 2 or cy < bottom - size / 2 or cy > top + size then return false end
    local perLine = self.detached and tonumber(layout.perLine) or 0
    local inRow, toLeft = self.detached and layout.mode == "row", self.detached and ns.GrowsLeft("prep")
    local before
    for _, other in ipairs(ns.ReminderOrder()) do
        if other ~= kind and not ownPlace(other) and not before then
            for _, slot in ipairs(SLOTS_OF[other]) do
                local mark = marks[other][slot]
                if mark:IsShown() then
                    local x, y = mark:GetCenter()
                    local half, first = size / 2 + 2, nil
                    local past = toLeft and x - cx or cx - x            -- how far along the line
                    if inRow then
                        first = cy > y + size + LABEL or (cy >= y - half and past < 0)
                    elseif perLine > 0 then
                        first = past < -half or (past <= half and cy > y)
                    else
                        first = cy > y
                    end
                    if first then before = other end
                    break
                end
            end
        end
    end
    ns.PutReminder(kind, before)
    return true
end

-- What the tooltip adds.
local function lines(mark)
    if mark.kind == "trinket" then
        local out = mark.offer and mark.offer.out
        if not ns.trinkets.forbidden then
            GameTooltip:AddLine(out and string.format(L.TRINKET_TIP, ns.trinkets.Name(out)) or L.TRINKET_TIP_EMPTY, 0.6, 1, 0.75, true)
        end
        GameTooltip:AddLine(L.TRINKET_TIP_SKIP, 0.7, 0.7, 0.7, true)
    else
        GameTooltip:AddLine(mark.kind == "oil" and L.PREP_TIP_ITEM or L.PREP_TIP_SPELL, 0.6, 1, 0.75, true)
        if mark.next then GameTooltip:AddLine(string.format(L.PREP_TIP_NEXT, Click.NameOf(mark.next)), 0.7, 0.7, 0.7, true) end
    end
end

-- A trinket: left click puts it on, right click never offers it again.
local function onTrinket(mark, button)
    local offer = mark.offer
    if not offer or not ns.db.locked or ns.InCombat() then return end
    if button == "RightButton" then
        ns.trinkets.Skip(offer.item)
        if GameTooltip then GameTooltip:Hide() end
        update()
        ns.Fire("OPTIONS_REFRESH")
    elseif button == "LeftButton" then
        ns.trinkets.Equip(mark.slot, offer.item)
    end
end

---------------------------------------------------------------------------
-- What to show
---------------------------------------------------------------------------
local function missing()
    -- [kind][slot] = { picture, choice (to use), low (about to run out), offer (trinkets) }
    local wanted = {}
    for _, kind in ipairs(KINDS) do wanted[kind] = {} end
    if ns.state.combat or Bool(Call(UnitIsDeadOrGhost, "player")) then return wanted end
    for _, kind in ipairs(KINDS) do
        if kind ~= "trinket" and ns.ReminderOn(kind) and (kind ~= "oil" or wantedHere(ns.db.oils)) then
            local value, left
            if kind == "oil" then
                left, value = onWeapon()
            else
                value, left = active(kind)
                if value == false then left = false end
            end
            if left ~= false then
                if kind ~= "fury" then learn(kind, left ~= nil and value or nil) end
                if not left or (left ~= true and left < LOW[kind]) then
                    local choice, following, list = pick(kind)
                    if choice then
                        wanted[kind][SLOTS_OF[kind][1]] = { picture = Click.Picture(choice), choice = choice, next = following,
                            choices = list, low = left ~= nil }
                    end
                end
            end
        end
    end
    -- Never where the HUD cannot be seen: this one takes the mouse.
    if ns.ReminderOn("trinket") and wantedHere(ns.db.trinkets) and ns.HudAlpha() > 0 then
        for slot, offer in pairs(ns.trinkets.Wanted()) do
            wanted.trinket[slot] = { picture = Click.Picture({ item = offer.item }), choice = { item = offer.item }, offer = offer }
        end
    end
    return wanted
end

-- While the HUD is being moved: everything that could be there.
local function examples()
    local wanted = {}
    for _, kind in ipairs(KINDS) do
        wanted[kind] = {}
        if ns.ReminderOn(kind) then wanted[kind][SLOTS_OF[kind][1]] = { picture = ns.ReminderPicture(kind) } end
    end
    return wanted
end

function update()
    if not reminders.frame then return end
    watchFury()
    local moving = not ns.db.locked and not ns.InCombat() and not ns.state.combat
    if moving and ns.Edit.IsDragging() then return end
    local wanted = moving and examples() or missing()
    local shown = {}
    for _, kind in ipairs(ns.ReminderOrder()) do
        for _, slot in ipairs(SLOTS_OF[kind]) do
            local mark, want = marks[kind][slot], wanted[kind][slot]
            if want then
                paint(mark, want)
                shown[#shown + 1] = mark
            else
                mark:Hide()
                mark.choice, mark.offer, mark.next, mark.choices, mark.hovered = nil, nil, nil, nil, nil
            end
        end
    end
    arrange(shown)
    Click.CoverAll()
    reminders.wanted = wanted
end
reminders.Update = function() update() end

ns.Listen("INIT", function()
    local f = CreateFrame("Frame", nil, ns.root)
    reminders.frame = f
    f:SetSize(1, 1)
    for _, kind in ipairs(KINDS) do
        for _, slot in ipairs(SLOTS_OF[kind]) do
            local mark = UI.Icon(f, ns.db.sizes.prep)
            ns.Method(mark.cd, "Hide")
            mark.label:ClearAllPoints()
            mark.label:SetPoint("TOP", mark, "BOTTOM", 0, -1)
            mark:Hide()
            mark.slot, mark.kind, mark.itemID = slot, kind, "reminder:" .. kind
            mark.below, mark.PaintEdge, mark.Lines = LABEL, paintEdge, lines
            mark.editTitle = "REMINDER_" .. kind
            marks[kind][slot] = mark
            ns.Edit.Register(mark, "reminder")
            if kind == "trinket" then
                mark.clickable = true                   -- outside the edit mode too
                mark:EnableMouse(true)
                ns.Method(mark, "SetHitRectInsets", -2, -2, -2, -LABEL)      -- the word under it too
                mark:HookScript("OnMouseUp", onTrinket)
                Click.Hover(mark, mark)
            else
                mark.Remember = function(value) memory()[kind] = value end
                mark.Refresh = reminders.Update
                Click.Register(mark)
            end
        end
    end
    reminders.marks = marks
    ns.OnUnit("UNIT_INVENTORY_CHANGED", "player", update)
    ns.On("WEAPON_ENCHANT_CHANGED", update)
    ns.On("BAG_UPDATE_DELAYED", update)
    ns.On("PLAYER_EQUIPMENT_CHANGED", update)
    ns.Listen("COMBAT", update)
    ns.Listen("VISIBILITY", update)
    ns.OnUnit("UNIT_AURA", "player", function() if not ns.InCombat() then update() end end)
    ns.Every(2, "prep", update)
end)
-- Before Edit.lua, which puts its handle on top of the block.
ns.Listen("LOCK", reminders.Update)

-- At the saved place; never moved: left of the HUD, level with the mana bar.
function reminders:Place(_, anchor)
    self.enabled = ns.db.modules.prep or ns.db.modules.trinket
    local layout, size = ns.RowLayout("prep"), ns.db.sizes.prep
    self.detached = layout.mode == "row" or layout.mode == "column"
    local f = self.frame
    f:ClearAllPoints()
    if self.detached and type(layout.x) == "number" and type(layout.y) == "number" then
        f:SetPoint(ns.GrowsLeft("prep") and "TOPRIGHT" or "TOPLEFT", ns.root, "TOP", layout.x, layout.y)
    else
        f:SetPoint("TOPRIGHT", anchor or ns.root, "LEFT", -8, size / 2)
    end
    update()
    return 0
end

-- /durandal diag: what the game says of each one, and what a click would use.
ns.Listen("DIAG", function()
    local parts = {}
    for _, kind in ipairs(KINDS) do
        if kind ~= "trinket" then
            local value, left
            if kind == "oil" then left, value = onWeapon() else value, left = active(kind) end
            local state = (value == false or left == false) and "hidden" or value and tostring(value) .. " (" .. (left == true and "no end" or math.floor(left or 0) .. " s") .. ")" or "none"
            local mark = marks[kind][SLOTS_OF[kind][1]]
            local button = mark.button
            parts[#parts + 1] = kind .. "=" .. state .. (button == false and " click refused"
                or button and button:IsShown() and mark.choice and " click: " .. Click.NameOf(mark.choice) or "")
        end
    end
    local layout = ns.RowLayout("prep")
    ns.Print("Before a fight: " .. table.concat(parts, "  "))
    ns.Print("  weapon type " .. tostring(weaponType()) .. "  " .. ns.WeaponReport() .. "  usable: " .. #choices("oil") .. "  place " .. tostring(layout.mode) .. "  hidden by the game in combat="
        .. tostring(Click.driven or false))
end)
