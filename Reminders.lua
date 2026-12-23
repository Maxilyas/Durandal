-- Durandal: what to do before a fight, out of combat only (where everything
-- can be read): a blessing, an aura, Righteous Fury for a tank, an oil or a
-- stone on the weapon, and a trinket to change (chosen in Trinkets.lua). One
-- small marker each, left of the mana bar or wherever the player moved them.
-- A click casts it or puts it on; the mouse over it lists the other choices.
local _, ns = ...

local UI = ns.UI
local L = ns.L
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
-- What is active on the player. Returns the spell key and the seconds left
-- (true: there, without an end); nil without one; false when the game hides it.
---------------------------------------------------------------------------
local function active(kind)
    local get = C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID
    if not get or ns.Restriction() then return false end
    for _, key in ipairs(SPELLS_OF[kind]) do
        for _, id in ipairs(ns.AuraIDs(key)) do
            local aura = Call(get, id)
            if IsSecret(aura) then return false end
            if type(aura) == "table" then
                local source = ns.Plain(aura.sourceUnit)
                -- Another paladin's aura does not replace the player's own.
                if kind ~= "aura" or source == nil or source == "player" then
                    local ends = Num(aura.expirationTime)
                    local mine = source == "player"
                    if not ends or ends <= 0 then return key, true, mine end
                    return key, math.max(0, ends - GetTime()), mine
                end
            end
        end
    end
    return nil
end

---------------------------------------------------------------------------
-- What is on the weapon: seconds left, true without a readable time, nil
-- when there is nothing, false when the game hides it. Then its enchantment.
---------------------------------------------------------------------------
local TYPES = (Enum and Enum.ItemEnchantType) or {}
local PERMANENT = TYPES.Permanent or 1
local MAIN_HAND = (Enum and Enum.WeaponSlot and Enum.WeaponSlot.MainHand) or 0

local function onWeapon()
    local get = C_Item and C_Item.GetWeaponEnchantInfo
    local list = get and Call(get, MAIN_HAND)
    if IsSecret(list) then return false end
    if type(list) == "table" then
        -- One entry per enchantment; some are empty.
        for _, entry in ipairs(list) do
            local has = Bool(entry.hasEnchant)
            if has == nil then return false end
            if has and Num(entry.enchantType) ~= PERMANENT then
                local left = Num(entry.timeLeft)
                return left and left / 1000 or true, Num(entry.enchantID)
            end
        end
        return nil
    end
    if not GetWeaponEnchantInfo then return false end
    local has, left, _, id = Call(GetWeaponEnchantInfo)
    if IsSecret(has) then return false end
    if not has then return nil end
    left = Num(left)
    return left and left / 1000 or true, Num(id)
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

local function itemPicture(itemID)
    return itemID and C_Item and C_Item.GetItemIconByID and ns.Plain(Call(C_Item.GetItemIconByID, itemID)) or nil
end
local function spellPicture(id)
    return id and C_Spell and C_Spell.GetSpellTexture and ns.Plain(Call(C_Spell.GetSpellTexture, id)) or nil
end
local function picture(choice)
    if not choice then return nil end
    return choice.item and itemPicture(choice.item) or spellPicture(choice.spell)
end

-- Is this kind of reminder for this character? Righteous Fury: tanks only,
-- unless asked for.
function ns.ReminderOn(kind)
    if kind == "trinket" then return ns.db.modules.trinket end
    if not ns.db.modules.prep or ns.db.prep[kind] == false then return false end
    if kind == "fury" then return ns.KnownSpell("righteousFury") ~= nil and (ns.build and ns.build.tank or false) end
    if kind == "oil" then return ns.db.oils ~= "never" end
    return #choices(kind) > 0
end

-- Drawn in the options window, even while the part is switched off.
function ns.ReminderInPreview(kind)
    if ns.db.prep[kind] == false then return false end
    if kind == "fury" then return ns.build and ns.build.tank or false end
    if kind == "oil" then return ns.db.oils ~= "never" end
    return true
end

-- Pictures, also for the drawing in the options window.
local SAMPLES = { oil = 20749 }
function ns.ReminderPicture(kind)
    if kind == "trinket" then return itemPicture(ns.trinkets.Sample()) end
    local choice = pick(kind)
    if choice then return picture(choice) end
    if SAMPLES[kind] then return itemPicture(SAMPLES[kind]) end
    local def = ns.SPELLS[SPELLS_OF[kind][1]]
    return def and spellPicture(def.ids[#def.ids])
end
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
    local corner = reminders.detached and "TOPLEFT" or "TOPRIGHT"
    local side = reminders.detached and 1 or -1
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
    local inRow = self.detached and layout.mode == "row"
    local before
    for _, other in ipairs(ns.ReminderOrder()) do
        if other ~= kind and not ownPlace(other) and not before then
            for _, slot in ipairs(SLOTS_OF[other]) do
                local mark = marks[other][slot]
                if mark:IsShown() then
                    local x, y = mark:GetCenter()
                    local half, first = size / 2 + 2, nil
                    if inRow then
                        first = cy > y + size + LABEL or (cy >= y - half and cx < x)
                    elseif perLine > 0 then
                        first = cx < x - half or (cx <= x + half and cy > y)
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

local function nameOf(choice)
    if choice.item then return ns.trinkets.Name(choice.item) end
    return choice.spell and C_Spell and C_Spell.GetSpellName and ns.Plain(Call(C_Spell.GetSpellName, choice.spell)) or "?"
end
local function describe(choice)
    local shown
    if choice.item then shown = pcall(GameTooltip.SetItemByID, GameTooltip, choice.item)
    else shown = pcall(GameTooltip.SetSpellByID, GameTooltip, choice.spell) end
    if not shown then GameTooltip:SetText(nameOf(choice)) end
end
local function tooltip(owner, mark)
    if not (GameTooltip and mark.choice) then return end
    GameTooltip:SetOwner(owner, mark.tipAnchor or "ANCHOR_TOP")
    describe(mark.choice)
    if mark.kind == "trinket" then
        local out = mark.offer and mark.offer.out
        if not ns.trinkets.forbidden then
            GameTooltip:AddLine(out and string.format(L.TRINKET_TIP, ns.trinkets.Name(out)) or L.TRINKET_TIP_EMPTY, 0.6, 1, 0.75, true)
        end
        GameTooltip:AddLine(L.TRINKET_TIP_SKIP, 0.7, 0.7, 0.7, true)
    else
        GameTooltip:AddLine(mark.kind == "oil" and L.PREP_TIP_ITEM or L.PREP_TIP_SPELL, 0.6, 1, 0.75, true)
        if mark.next then GameTooltip:AddLine(string.format(L.PREP_TIP_NEXT, nameOf(mark.next)), 0.7, 0.7, 0.7, true) end
    end
    GameTooltip:Show()
end
-- open: what else to do first (the list of choices).
local function hover(owner, mark, open)
    owner:HookScript("OnEnter", function()
        if not ns.db.locked then return end             -- being moved: Edit.lua
        mark.hovered = true
        paintEdge(mark)
        if open then open(mark) end
        tooltip(owner, mark)
    end)
    owner:HookScript("OnLeave", function()
        mark.hovered = nil
        paintEdge(mark)
        if GameTooltip then GameTooltip:Hide() end
    end)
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
-- Only a click on one of the game's secure buttons may cast a spell or use an
-- item. These are see-through and lie over the markers. The game locks, in
-- combat, such a button, its parents and whatever it is anchored to: they are
-- kept apart from the HUD, placed by plain coordinates on the screen, and the
-- game itself hides them during a fight.
---------------------------------------------------------------------------
local holder
local buttons = {}                              -- [kind]
reminders.buttons = buttons

local function mayTouch()
    return ns.CanLayout(holder)
end

local function secureButton(parent)
    local ok, button = pcall(CreateFrame, "Button", nil, parent, "SecureActionButtonTemplate")
    if not ok or not button then return nil end
    button:Hide()
    -- Both: which one counts is the game's own setting, unless told here.
    button:RegisterForClicks("AnyUp", "AnyDown")
    button:SetAttribute("useOnKeyDown", false)
    return button
end
-- A spell is cast on the player; an item goes on the main hand.
local function setAction(button, choice)
    local signature = choice.item and "item:" .. choice.item or "spell:" .. choice.spell
    if button.action == signature then return end
    button.action, button.choice = signature, choice
    button:SetAttribute("type1", choice.item and "item" or "spell")
    button:SetAttribute("item", choice.item and "item:" .. choice.item or nil)
    button:SetAttribute("target-slot", choice.item and 16 or nil)
    button:SetAttribute("spell", choice.spell)
    button:SetAttribute("unit", choice.spell and "player" or nil)
end

---------------------------------------------------------------------------
-- The list under the mouse: every blessing, aura or oil there is. It opens on the side where it hides the least, and closes a
-- moment after the mouse has left both the marker and the list.
---------------------------------------------------------------------------
local LINGER = 0.3
local list                                              -- the frame; list.mark: the marker it belongs to
local function mouseOn(frame)
    return frame and Bool(Call(frame.IsMouseOver, frame)) or false
end

local function closeList()
    if not list or not list.mark or not mayTouch() then return end
    list.mark.tipAnchor = nil
    list.mark = nil
    list:Hide()
end

-- left, bottom, right, top of a frame in the holder's units.
local function boxOf(frame)
    local scale, own = Num(Call(frame.GetEffectiveScale, frame)), Num(Call(holder.GetEffectiveScale, holder))
    local left, bottom = Num(Call(frame.GetLeft, frame)), Num(Call(frame.GetBottom, frame))
    local right, top = Num(Call(frame.GetRight, frame)), Num(Call(frame.GetTop, frame))
    if not (scale and own and own > 0 and left and bottom and right and top) then return nil end
    local k = scale / own
    return { left * k, bottom * k, right * k, top * k }, k
end
local function overlap(a, b)
    return a[1] < b[3] and b[1] < a[3] and a[2] < b[4] and b[2] < a[4]
end

local SIDES = { "up", "down", "left", "right" }
local TIP_OF = { up = "ANCHOR_BOTTOM", down = "ANCHOR_TOP", left = "ANCHOR_RIGHT", right = "ANCHOR_LEFT" }
local function sideFor(mark, count)
    local at, k = boxOf(mark)
    if not at then return nil end
    local size, gap = mark.size * k, GAP * k
    local length, x, y = count * size + (count - 1) * gap, (at[1] + at[3]) / 2, (at[2] + at[4]) / 2
    local boxes = {
        up = { x - size / 2, at[4] + gap, x + size / 2, at[4] + gap + length },
        down = { x - size / 2, at[2] - LABEL * k - gap - length, x + size / 2, at[2] - LABEL * k - gap },
        left = { at[1] - gap - length, y - size / 2, at[1] - gap, y + size / 2 },
        right = { at[3] + gap, y - size / 2, at[3] + gap + length, y + size / 2 },
    }
    local width, height = Num(Call(UIParent.GetWidth, UIParent)) or 0, Num(Call(UIParent.GetHeight, UIParent)) or 0
    local hud = boxOf(ns.root)
    local best, bestCost
    for _, side in ipairs(SIDES) do
        local box, cost = boxes[side], 0
        if box[1] < 0 or box[2] < 0 or box[3] > width or box[4] > height then cost = 10 end
        if hud and overlap(box, hud) then cost = cost + 4 end
        for _, kinds in pairs(marks) do
            for _, other in pairs(kinds) do
                local there = other ~= mark and other:IsShown() and boxOf(other)
                if there and overlap(box, there) then cost = cost + 1 end
            end
        end
        if not best or cost < bestCost then best, bestCost = side, cost end
    end
    return best, boxes[best], size, gap
end

local function choiceButton(i)
    local button = list.buttons[i]
    if button ~= nil then return button end
    button = secureButton(list)
    if not button then return nil end
    button:SetFrameLevel(list:GetFrameLevel() + 2)
    button.art = UI.Icon(button, 20)
    button.art:SetPoint("CENTER", button, "CENTER", 0, 0)
    ns.Method(button.art.cd, "Hide")
    button:HookScript("OnEnter", function(self)
        self.art:SetBorderColor(1, 1, 1, 1)
        local mark = list.mark
        if not (mark and GameTooltip) then return end
        GameTooltip:SetOwner(self, (list.side == "up" or list.side == "down") and "ANCHOR_RIGHT" or "ANCHOR_TOP")
        describe(self.choice)
        GameTooltip:AddLine(mark.kind == "oil" and L.PREP_TIP_ITEM or L.PREP_TIP_SPELL, 0.6, 1, 0.75, true)
        GameTooltip:AddLine(L.PREP_TIP_KEEP, 0.7, 0.7, 0.7, true)
        GameTooltip:Show()
    end)
    button:HookScript("OnLeave", function(self)
        self.paint()
        if GameTooltip then GameTooltip:Hide() end
    end)
    -- Either click makes it the usual one; the left one has also used it.
    button:HookScript("OnClick", function(self, which, down)
        local mark = list.mark
        if down or not mark or not mayTouch() then return end
        memory()[mark.kind] = self.value
        if which == "LeftButton" then
            if GameTooltip then GameTooltip:Hide() end
            closeList()
        end
        update()
    end)
    list.buttons[i] = button
    return button
end

local function openList(mark)
    if not mayTouch() then return end
    if not mark.choices or #mark.choices < 2 or not mark:IsShown() then return closeList() end      -- no choice to make
    if not list then
        list = CreateFrame("Frame", nil, holder)
        list:Hide()
        list:SetFrameLevel(holder:GetFrameLevel() + 40)
        list.buttons = {}
        local back = list:CreateTexture(nil, "BACKGROUND")
        back:SetAllPoints()
        back:SetColorTexture(0.05, 0.06, 0.08, 0.92)
        UI.Border(list, 0, 0, 0, 1)
        list:EnableMouse(true)
        list:SetScript("OnUpdate", function(self, elapsed)
            if not self.mark then return end
            if mouseOn(self) or mouseOn(buttons[self.mark.kind]) then self.away = 0 return end
            self.away = self.away + elapsed
            if self.away >= LINGER then closeList() end
        end)
        reminders.list = list
    end
    local side, box, size, gap = sideFor(mark, #mark.choices)
    if not side then return end
    if list.mark and list.mark ~= mark then list.mark.tipAnchor = nil end
    list.mark, list.side, list.away = mark, side, 0
    mark.tipAnchor = TIP_OF[side]
    local pad = gap / 2
    list:ClearAllPoints()
    list:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", box[1] - pad, box[2] - pad)
    list:SetSize(box[3] - box[1] + 2 * pad, box[4] - box[2] + 2 * pad)
    for i, choice in ipairs(mark.choices) do
        local button = choiceButton(i)
        if not button then break end
        setAction(button, choice)
        button.value = choice.value
        -- The first one is the closest to the marker.
        local along = (i - 0.5) * size + (i - 1) * gap
        button:SetSize(size, size)
        button:ClearAllPoints()
        if side == "up" then button:SetPoint("CENTER", list, "BOTTOM", 0, pad + along)
        elseif side == "down" then button:SetPoint("CENTER", list, "TOP", 0, -pad - along)
        elseif side == "left" then button:SetPoint("CENTER", list, "RIGHT", -pad - along, 0)
        else button:SetPoint("CENTER", list, "LEFT", pad + along, 0) end
        local art = button.art
        art:SetIconSize(size)
        local texture = picture(choice)
        if not (texture and pcall(art.icon.SetTexture, art.icon, texture)) then
            art.icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
        end
        local count = choice.item and Num(Call((C_Item and C_Item.GetItemCount) or GetItemCount, choice.item))
        art.label:SetText(count and count > 1 and tostring(count) or "")
        button.paint = function()
            if mark.choice and choice.value == mark.choice.value then art:SetBorderColor(UI.ThemeAccent()) else art:SetBorderColor(0, 0, 0, 1) end
        end
        if not mouseOn(button) then button.paint() end
        button:Show()
    end
    for i = #mark.choices + 1, #list.buttons do list.buttons[i]:Hide() end
    list:Show()
end

local function buttonFor(mark)
    local button = buttons[mark.kind]
    if button ~= nil then return button end
    if not holder then
        holder = CreateFrame("Frame", nil, UIParent)
        holder:SetSize(1, 1)
        holder:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 0, 0)
        ns.Method(holder, "SetFrameStrata", ns.Method(ns.root, "GetFrameStrata"))
        reminders.holder = holder
    end
    button = secureButton(holder)
    if not button then
        buttons[mark.kind] = false                      -- a reminder without the click
        return false
    end
    button:SetFrameLevel((Num(ns.Method(mark, "GetFrameLevel")) or 1) + 20)
    hover(button, mark, openList)
    -- Right click: the next one, from now on.
    button:HookScript("OnClick", function(_, which, down)
        if which ~= "RightButton" or down or not mark.next or not mayTouch() then return end
        memory()[mark.kind] = mark.next.value
        update()
        if mark.hovered then tooltip(button, mark) end
    end)
    buttons[mark.kind] = button
    if not reminders.driven and RegisterStateDriver then
        reminders.driven = pcall(RegisterStateDriver, holder, "visibility", "[combat] hide; show")
    end
    return button
end

-- on: this marker can be clicked right now.
local function cover(mark, on)
    local button = buttons[mark.kind]
    if not on then
        if button and button:IsShown() then button:Hide() end
        return
    end
    button = buttonFor(mark)
    if not button then return end
    local x, y = Call(mark.GetCenter, mark)
    local scale, own = Num(Call(mark.GetEffectiveScale, mark)), Num(Call(holder.GetEffectiveScale, holder))
    x, y = Num(x), Num(y)
    if not (x and y and scale and own and own > 0) then
        button:Hide()
        return
    end
    local k, size = scale / own, mark.size
    button:SetSize((size + 2) * k, (size + LABEL) * k)
    button:ClearAllPoints()
    button:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x * k, (y - LABEL / 2) * k)
    setAction(button, mark.choice)
    button:Show()
end

local function coverAll()
    if not mayTouch() then return end                   -- the game hides them in a fight; done again afterwards
    local open = ns.db.locked and not ns.state.combat and ns.HudAlpha() > 0
    for _, kind in ipairs(KINDS) do
        if kind ~= "trinket" then
            local mark = marks[kind][SLOTS_OF[kind][1]]
            cover(mark, open and mark:IsShown() and mark.choice ~= nil)
        end
    end
    if list and list.mark then
        if open and list.mark:IsShown() then openList(list.mark) else closeList() end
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
            local value, left, mine
            if kind == "oil" then
                left, value = onWeapon()
                mine = true
            else
                value, left, mine = active(kind)
                if value == false then left = false end
            end
            if left ~= false then
                if left == nil then learn(kind, nil) elseif mine and value then learn(kind, value) end
                if not left or (left ~= true and left < LOW[kind]) then
                    local choice, following, list = pick(kind)
                    if choice then
                        wanted[kind][SLOTS_OF[kind][1]] = { picture = picture(choice), choice = choice, next = following,
                            choices = list, low = left ~= nil }
                    end
                end
            end
        end
    end
    -- Never where the HUD cannot be seen: this one takes the mouse.
    if ns.ReminderOn("trinket") and wantedHere(ns.db.trinkets) and ns.HudAlpha() > 0 then
        for slot, offer in pairs(ns.trinkets.Wanted()) do
            wanted.trinket[slot] = { picture = itemPicture(offer.item), choice = { item = offer.item }, offer = offer }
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
    coverAll()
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
            mark.editTitle = "REMINDER_" .. kind
            marks[kind][slot] = mark
            ns.Edit.Register(mark, "reminder")
            if kind == "trinket" then
                mark.clickable = true                   -- outside the edit mode too
                mark:EnableMouse(true)
                ns.Method(mark, "SetHitRectInsets", -2, -2, -2, -LABEL)      -- the word under it too
                mark:HookScript("OnMouseUp", onTrinket)
                hover(mark, mark)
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
        f:SetPoint("TOPLEFT", ns.root, "TOP", layout.x, layout.y)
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
            local button, mark = buttons[kind], marks[kind][SLOTS_OF[kind][1]]
            parts[#parts + 1] = kind .. "=" .. state .. (button == false and " click refused"
                or button and button:IsShown() and mark.choice and " click: " .. nameOf(mark.choice) or "")
        end
    end
    local layout = ns.RowLayout("prep")
    ns.Print("Before a fight: " .. table.concat(parts, "  "))
    ns.Print("  weapon type " .. tostring(weaponType()) .. "  place " .. tostring(layout.mode) .. "  hidden by the game in combat="
        .. tostring(reminders.driven or false))
end)
