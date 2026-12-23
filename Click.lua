-- Durandal: icons that cast a spell or use an item when clicked, and the list
-- of the other choices under the mouse. Used by the reminders before a fight
-- and by the blessings panel.
--
-- Only a click on one of the game's secure buttons may do that. These are
-- see-through and lie over the icons. The game locks, in combat, such a
-- button, its parents and whatever it is anchored to: they are kept apart
-- from the HUD, placed by plain coordinates on the screen, and the game
-- itself hides them during a fight.
--
-- A mark is an icon (UI.Icon) with:
--   size, below, reach   its size; height of the text under it and width of
--                        the text beside it, that are clicked too
--   choice               { value, spell or item [, unit] } a left click uses;
--                        unit: the choice is a person
--   active               value of the choice that is up now
--   choices, next        everything there is, and what a right click takes
--   unit                 who the spell is for (default: the player)
--   idle                 already active: a left click does nothing
--   Remember(value)      another choice was made
--   Refresh()            draw it again after that
--   PaintEdge(mark)      its border, mark.hovered included
--   Lines(mark)          what the tooltip adds
local _, ns = ...

local UI = ns.UI
local L = ns.L
local Call, Num, Bool = ns.Call, ns.Num, ns.Bool

local Click = { marks = {} }
ns.Click = Click

local GAP = 4
local LINGER = 0.3                             -- the list stays that long without the mouse
local holder, list

function Click.MayTouch()
    return ns.CanLayout(holder)
end
local mayTouch = Click.MayTouch

---------------------------------------------------------------------------
-- Pictures and names of a choice
---------------------------------------------------------------------------
function Click.Picture(choice)
    if not choice then return nil end
    if choice.item then return C_Item and C_Item.GetItemIconByID and ns.Plain(Call(C_Item.GetItemIconByID, choice.item)) or nil end
    return choice.spell and C_Spell and C_Spell.GetSpellTexture and ns.Plain(Call(C_Spell.GetSpellTexture, choice.spell)) or nil
end
function Click.NameOf(choice)
    if choice.item then return ns.trinkets.Name(choice.item) end
    return ns.SpellName(choice.spell) or "?"
end
local function describe(choice)
    local shown
    if choice.item then shown = pcall(GameTooltip.SetItemByID, GameTooltip, choice.item)
    else shown = pcall(GameTooltip.SetSpellByID, GameTooltip, choice.spell) end
    if not shown then GameTooltip:SetText(Click.NameOf(choice)) end
end
function Click.Tooltip(owner, mark)
    if not (GameTooltip and mark.choice) then return end
    GameTooltip:SetOwner(owner, mark.tipAnchor or "ANCHOR_TOP")
    describe(mark.choice)
    mark:Lines()
    GameTooltip:Show()
end

-- first: what else to do when the mouse comes (the list).
function Click.Hover(owner, mark, first)
    owner:HookScript("OnEnter", function()
        if not ns.db.locked then return end             -- being moved: Edit.lua
        mark.hovered = true
        mark:PaintEdge()
        if first then first(mark) end
        Click.Tooltip(owner, mark)
    end)
    owner:HookScript("OnLeave", function()
        mark.hovered = nil
        mark:PaintEdge()
        if GameTooltip then GameTooltip:Hide() end
    end)
end

---------------------------------------------------------------------------
-- Secure buttons
---------------------------------------------------------------------------
local function secureButton(parent)
    local ok, button = pcall(CreateFrame, "Button", nil, parent, "SecureActionButtonTemplate")
    if not ok or not button then return nil end
    button:Hide()
    -- Both: which one counts is the game's own setting, unless told here.
    button:RegisterForClicks("AnyUp", "AnyDown")
    button:SetAttribute("useOnKeyDown", false)
    return button
end

-- Can this spell not go to that ally now? The game would then cast it on the
-- paladin instead (its option "Auto Self Cast").
local function outOfReach(spell, unit)
    if not spell or not unit or unit == "player" then return false end
    if Bool(Call(UnitIsDeadOrGhost, unit)) or Bool(Call(UnitIsConnected, unit)) == false or Bool(Call(UnitIsVisible, unit)) == false then return true end
    local reach = C_Spell and C_Spell.IsSpellInRange and Call(C_Spell.IsSpellInRange, spell, unit)
    return not ns.IsSecret(reach) and reach == false
end
-- As the game says it for a spell cast from its own bars.
local function tellOutOfReach()
    if UIErrorsFrame then ns.Method(UIErrorsFrame, "AddMessage", SPELL_FAILED_OUT_OF_RANGE or L.OUT_OF_REACH, 1, 0.12, 0.12) end
end
-- In a fight a secure button cannot be changed, but a plain frame may stand in
-- front of it: it takes the clicks, and lets the mouse over through.
local shields = {}
local function shield(button)
    if button.shield then return end
    local s = CreateFrame("Frame", nil, button)
    s:SetAllPoints(button)
    s:SetFrameLevel((Num(ns.Method(button, "GetFrameLevel")) or 1) + 30)
    ns.Method(s, "SetMouseClickEnabled", true)
    ns.Method(s, "SetMouseMotionEnabled", false)
    s:SetScript("OnMouseDown", tellOutOfReach)
    s:Hide()
    button.shield = s
    shields[#shields + 1] = button
end

-- A spell is cast on the unit; an item goes on the main hand.
local function setAction(button, choice, unit, idle)
    unit = unit or "player"
    button.unit, button.idle = unit, idle
    button.far = not idle and outOfReach(choice.spell, unit)
    idle = idle or button.far
    local signature = idle and "idle" or choice.item and "item:" .. choice.item or "spell:" .. choice.spell .. "@" .. unit
    button.choice = choice
    if button.action == signature then return end
    button.action = signature
    button:SetAttribute("type1", not idle and (choice.item and "item" or "spell") or nil)
    button:SetAttribute("item", choice.item and "item:" .. choice.item or nil)
    button:SetAttribute("target-slot", choice.item and 16 or nil)
    button:SetAttribute("spell", choice.spell)
    button:SetAttribute("unit", choice.spell and unit or nil)
end

-- Where secure buttons live: placed by coordinates on the screen, shown and
-- hidden by the game itself. rule: "[combat] hide; show" or the opposite.
local function newHolder(rule)
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:SetSize(1, 1)
    frame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 0, 0)
    ns.Method(frame, "SetFrameStrata", ns.Method(ns.root, "GetFrameStrata"))
    return frame, function() return RegisterStateDriver ~= nil and (pcall(RegisterStateDriver, frame, "visibility", rule)) end
end
Click.NewHolder, Click.SecureButton = newHolder, secureButton

-- left, bottom, right, top of a frame in the holder's units.
local function boxOf(frame, holder)
    holder = holder or Click.holder
    local scale, own = Num(Call(frame.GetEffectiveScale, frame)), Num(Call(holder.GetEffectiveScale, holder))
    local left, bottom = Num(Call(frame.GetLeft, frame)), Num(Call(frame.GetBottom, frame))
    local right, top = Num(Call(frame.GetRight, frame)), Num(Call(frame.GetTop, frame))
    if not (scale and own and own > 0 and left and bottom and right and top) then return nil end
    local k = scale / own
    return { left * k, bottom * k, right * k, top * k }, k
end
Click.BoxOf = boxOf

---------------------------------------------------------------------------
-- The list under the mouse. It opens on the side where it hides the least,
-- and closes a moment after the mouse has left both the icon and the list.
---------------------------------------------------------------------------
local function mouseOn(frame)
    return frame and Bool(Call(frame.IsMouseOver, frame)) or false
end

function Click.Close()
    if not list or not list.mark or not mayTouch() then return end
    list.mark.tipAnchor = nil
    list.mark = nil
    list:Hide()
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
    local below, reach = (mark.below or 0) * k, (mark.reach or 0) * k
    local length, x, y = count * size + (count - 1) * gap, (at[1] + at[3]) / 2, (at[2] + at[4]) / 2
    local boxes = {
        up = { x - size / 2, at[4] + gap, x + size / 2, at[4] + gap + length },
        down = { x - size / 2, at[2] - below - gap - length, x + size / 2, at[2] - below - gap },
        left = { at[1] - gap - length, y - size / 2, at[1] - gap, y + size / 2 },
        right = { at[3] + reach + gap, y - size / 2, at[3] + reach + gap + length, y + size / 2 },
    }
    local width, height = Num(Call(UIParent.GetWidth, UIParent)) or 0, Num(Call(UIParent.GetHeight, UIParent)) or 0
    local hud = boxOf(ns.root)
    local best, bestCost
    for _, side in ipairs(SIDES) do
        local box, cost = boxes[side], 0
        if box[1] < 0 or box[2] < 0 or box[3] > width or box[4] > height then cost = 10 end
        if hud and overlap(box, hud) then cost = cost + 4 end
        for _, other in ipairs(Click.marks) do
            local there, scale = nil, nil
            if other ~= mark and other:IsShown() then there, scale = boxOf(other) end
            if there then
                there[3] = there[3] + (other.reach or 0) * scale
                if overlap(box, there) then cost = cost + 1 end
            end
        end
        if not best or cost < bestCost then best, bestCost = side, cost end
    end
    return best, boxes[best], size, gap
end

-- The first letters of a name; a letter with an accent takes two bytes.
local function short(name)
    local out = ""
    for letter in tostring(name):gmatch("[%z\1-\127\194-\244][\128-\191]*") do
        out = out .. letter
        if select(2, out:gsub("[^\128-\191]", "")) >= 4 then break end
    end
    return out
end

-- The frame of a list, and one of its buttons.
local function dressList(frame)
    local back = frame:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints()
    back:SetColorTexture(0.05, 0.06, 0.08, 0.92)
    UI.Border(frame, 0, 0, 0, 1)
    frame:EnableMouse(true)
end
local function newChoice(parent)
    local button = secureButton(parent)
    if not button then return nil end
    button:SetFrameLevel(parent:GetFrameLevel() + 2)
    button.art = UI.Icon(button, 20)
    button.art:SetPoint("CENTER", button, "CENTER", 0, 0)
    UI.Corners(button.art)
    ns.Method(button.art.cd, "Hide")
    return button
end
-- A spell or an item, or a person: the class, and the first letters of the name.
local function dressChoice(art, choice, size)
    art:SetIconSize(size)
    UI.CornerSize(art, size)
    local texture = Click.Picture(choice)
    art.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local _, class = Call(UnitClass, choice.unit or "player")
    if not (choice.unit and UI.ClassIcon(art.icon, ns.Plain(class))) and not (texture and pcall(art.icon.SetTexture, art.icon, texture)) then
        art.icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
    end
    local count = choice.item and Num(Call((C_Item and C_Item.GetItemCount) or GetItemCount, choice.item))
    art.label:SetText(count and count > 1 and tostring(count) or choice.unit and short(choice.value) or "")
end
-- The first one is the closest to the icon.
local function placeChoice(button, parent, side, i, size, gap)
    local along = gap / 2 + (i - 0.5) * size + (i - 1) * gap
    button:SetSize(size, size)
    button:ClearAllPoints()
    if side == "up" then button:SetPoint("CENTER", parent, "BOTTOM", 0, along)
    elseif side == "down" then button:SetPoint("CENTER", parent, "TOP", 0, -along)
    elseif side == "left" then button:SetPoint("CENTER", parent, "RIGHT", -along, 0)
    else button:SetPoint("CENTER", parent, "LEFT", along, 0) end
end
local function placeList(frame, box, gap)
    local pad = gap / 2
    frame:ClearAllPoints()
    frame:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", box[1] - pad, box[2] - pad)
    frame:SetSize(box[3] - box[1] + 2 * pad, box[4] - box[2] + 2 * pad)
end
-- unit: who the list is about. last: one more line.
local function choiceTip(button, side, unit, last)
    local choice = button.choice
    if not (GameTooltip and choice) then return end
    GameTooltip:SetOwner(button, (side == "up" or side == "down") and "ANCHOR_RIGHT" or "ANCHOR_TOP")
    describe(choice)
    if choice.unit then GameTooltip:AddLine(tostring(choice.value), 1, 1, 1) end
    GameTooltip:AddLine(choice.item and L.PREP_TIP_ITEM or unit and unit ~= "player" and L.GROUP_TIP or L.PREP_TIP_SPELL, 0.6, 1, 0.75, true)
    if last then GameTooltip:AddLine(last, 0.7, 0.7, 0.7, true) end
    GameTooltip:Show()
end

local function choiceButton(i)
    local button = list.buttons[i]
    if button ~= nil then return button end
    button = newChoice(list)
    if not button then return nil end
    button:HookScript("OnEnter", function(self)
        self.art:SetBorderColor(1, 1, 1, 1)
        if list.mark then choiceTip(self, list.side, list.mark.unit, L.PREP_TIP_KEEP) end
    end)
    button:HookScript("OnLeave", function(self)
        self.paint()
        if GameTooltip then GameTooltip:Hide() end
    end)
    -- Either click makes it the usual one; the left one has also used it.
    button:HookScript("OnClick", function(self, which, down)
        local mark = list.mark
        if down or not mark or not mayTouch() then return end
        if which == "LeftButton" and self.far then return tellOutOfReach() end
        mark.Remember(self.choice.value)
        if which == "LeftButton" then
            if GameTooltip then GameTooltip:Hide() end
            Click.Close()
        end
        mark.Refresh()
    end)
    list.buttons[i] = button
    return button
end

function Click.Open(mark)
    if not mayTouch() then return end
    if not mark.choices or #mark.choices < 2 or not mark:IsShown() then return Click.Close() end      -- no choice to make
    if not list then
        list = CreateFrame("Frame", nil, holder)
        list:Hide()
        list:SetFrameLevel(holder:GetFrameLevel() + 40)
        list.buttons = {}
        dressList(list)
        list:SetScript("OnUpdate", function(self, elapsed)
            if not self.mark then return end
            if mouseOn(self) or mouseOn(self.mark.button) then self.away = 0 return end
            self.away = self.away + elapsed
            if self.away >= LINGER then Click.Close() end
        end)
        Click.list = list
    end
    local side, box, size, gap = sideFor(mark, #mark.choices)
    if not side then return end
    if list.mark and list.mark ~= mark then list.mark.tipAnchor = nil end
    list.mark, list.side, list.away = mark, side, 0
    mark.tipAnchor = TIP_OF[side]
    placeList(list, box, gap)
    for i, choice in ipairs(mark.choices) do
        local button = choiceButton(i)
        if not button then break end
        setAction(button, choice, choice.unit or mark.unit)
        placeChoice(button, list, side, i, size, gap)
        local art = button.art
        dressChoice(art, choice, size)
        art.check:SetShown(mark.active ~= nil and mark.active == choice.value)
        button.paint = function()
            if mark.choice and choice.value == mark.choice.value then art:SetBorderColor(UI.ThemeAccent()) else art:SetBorderColor(0, 0, 0, 1) end
        end
        if not mouseOn(button) then button.paint() end
        button:Show()
    end
    for i = #mark.choices + 1, #list.buttons do list.buttons[i]:Hide() end
    list:Show()
end

---------------------------------------------------------------------------
-- Covering a mark
---------------------------------------------------------------------------
function Click.Register(mark)
    Click.marks[#Click.marks + 1] = mark
end

local function buttonFor(mark)
    if mark.button ~= nil then return mark.button end
    if not holder then
        holder, Click.drive = newHolder("[combat] hide; show")
        Click.holder = holder
    end
    local button = secureButton(holder)
    if not button then
        mark.button = false                            -- shown, without the click
        return false
    end
    button:SetFrameLevel((Num(ns.Method(mark, "GetFrameLevel")) or 1) + 20)
    Click.Hover(button, mark, Click.Open)
    -- Right click: the next one, from now on.
    button:HookScript("OnClick", function(self, which, down)
        if which == "LeftButton" and self.far and not down then tellOutOfReach() end
        if which ~= "RightButton" or down or not mark.next or not mayTouch() then return end
        mark.Remember(mark.next.value)
        mark.Refresh()
        if mark.hovered then Click.Tooltip(button, mark) end
    end)
    mark.button = button
    if not Click.driven then Click.driven = Click.drive() end
    return button
end

local function cover(mark, on)
    local button = mark.button
    if not on then
        if button and button:IsShown() then button:Hide() end
        return
    end
    button = buttonFor(mark)
    if not button then return end
    local at, k = boxOf(mark)
    if not at then button:Hide() return end
    local below, reach = (mark.below or 0) * k, (mark.reach or 0) * k
    button:SetSize(at[3] - at[1] + reach + 2 * k, at[4] - at[2] + below)
    button:ClearAllPoints()
    button:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", at[1] - k, at[2] - below)
    setAction(button, mark.choice, mark.choice.unit or mark.unit, mark.idle)
    button:Show()
end

-- Every mark shown and usable gets its button; the others lose it. The game
-- hides them all in a fight: done again afterwards.
function Click.CoverAll()
    if not mayTouch() then return end
    local open = ns.db.locked and not ns.state.combat and ns.HudAlpha() > 0
    for _, mark in ipairs(Click.marks) do cover(mark, open and mark:IsShown() and mark.choice ~= nil) end
    if list and list.mark then
        if open and list.mark:IsShown() then Click.Open(list.mark) else Click.Close() end
    end
end

---------------------------------------------------------------------------
-- During a fight: a button over a cell, and the list of its other choices.
-- Addons may not show, move or set up such buttons then: everything is made
-- ready before, one list for each cell. The game opens a list itself when the
-- mouse comes (its "secure handlers": the short texts below are run by the
-- game, not by the addon), and closes it once the mouse has left.
---------------------------------------------------------------------------
local arena, drive, driven, keeper
local lists = {}
local OPEN = [[
    local list = self:GetFrameRef("list")
    if opened and opened ~= list then opened:Hide() end
    opened = list
    if list and self:GetAttribute("choices") then
        list:Show()
        list:RegisterAutoHide(]] .. LINGER .. [[)
        list:AddToAutoHide(self)
    end
]]
local BEFORE, AFTER = [[ return nil, true ]], [[ if not down then self:GetParent():Hide() end ]]

-- A button for an ally goes away with them, also in a fight: the game looks
-- after it. unit nil: it no longer depends on anybody.
local function follow(button, unit)
    if unit and not unit:match("^party%d$") then unit = nil end
    if button.follows == unit then return end
    if button.follows and UnregisterStateDriver then pcall(UnregisterStateDriver, button, "visibility") end
    button.follows = unit
    if unit and RegisterStateDriver then pcall(RegisterStateDriver, button, "visibility", "[@" .. unit .. ",exists] show; hide") end
end
local function putAway(button)
    follow(button, nil)
    button:Hide()
end

-- The list of a cell. nil: this client cannot do it, the click remains.
local function fightList(button)
    if button.list ~= nil then return button.list or nil end
    button.list = false
    if not (SecureHandlerWrapScript and SecureHandlerSetFrameRef) then return nil end
    if keeper == nil then
        local ok, frame = pcall(CreateFrame, "Frame", nil, arena, "SecureHandlerBaseTemplate")
        keeper = ok and frame or false
    end
    local ok, frame = pcall(CreateFrame, "Frame", nil, arena, "SecureHandlerBaseTemplate")
    if not (keeper and ok and frame) then return nil end
    frame:Hide()
    frame:SetFrameLevel(arena:GetFrameLevel() + 80)
    frame.buttons = {}
    dressList(frame)
    if not (pcall(SecureHandlerSetFrameRef, button, "list", frame) and pcall(SecureHandlerWrapScript, button, "OnEnter", keeper, OPEN)) then return nil end
    lists[#lists + 1] = frame
    button.list = frame
    return frame
end

local function fillList(button, cell, choices, unit)
    local frame = fightList(button)
    if not frame then return end
    local side, box, length, gap = sideFor(cell, #choices)
    button:SetAttribute("choices", side and #choices or nil)
    if not side then return end
    frame.side, frame.unit = side, unit
    placeList(frame, box, gap)
    for i, choice in ipairs(choices) do
        local one = frame.buttons[i]
        if one == nil then
            one = newChoice(frame)
            if not one then break end
            pcall(SecureHandlerWrapScript, one, "OnClick", keeper, BEFORE, AFTER)
            shield(one)
            one:HookScript("OnEnter", function(self)
                self.art:SetBorderColor(1, 1, 1, 1)
                choiceTip(self, frame.side, frame.unit)
            end)
            one:HookScript("OnLeave", function(self)
                self.art:SetBorderColor(0, 0, 0, 1)
                if GameTooltip then GameTooltip:Hide() end
            end)
            frame.buttons[i] = one
        end
        one.choice = choice
        one.spell, one.unit = choice.spell, choice.unit or unit
        placeChoice(one, frame, side, i, length, gap)
        dressChoice(one.art, choice, length)
        one.art:SetBorderColor(0, 0, 0, 1)
        one:SetAttribute("type", "spell")
        one:SetAttribute("spell", choice.spell)
        one:SetAttribute("unit", choice.unit or unit)
        one:Show()
        follow(one, choice.unit)
    end
    for i = #choices + 1, #frame.buttons do putAway(frame.buttons[i]) end
end

-- wide, high: what is clicked too, right of the cell and under it. Without a
-- spell, the button only opens the list; without a list either: no button.
function Click.InFight(cell, spell, unit, wide, high, choices)
    if not arena then
        arena, drive = newHolder("[combat] show; hide")
        Click.arena = arena
    end
    if not ns.CanLayout(arena) then return end
    choices = choices and #choices > 1 and choices or nil
    local button = cell.button
    if not (spell or choices) then
        if button then putAway(button) end
        return
    end
    if button == nil then
        button = secureButton(arena) or false
        cell.button = button
        if button then
            shield(button)
            cell.edge = UI.Border(cell, 1, 1, 1, 1, "OVERLAY", -2)
            cell.edge:SetShown(false)
            if choices then fightList(button) end               -- before the rest: the game's part comes first
            button:HookScript("OnEnter", function(self)
                cell.edge:SetShown(true)
                if not (GameTooltip and self.spell) then return end
                GameTooltip:SetOwner(self, cell.tipAnchor or "ANCHOR_TOP")
                GameTooltip:SetText(ns.SpellName(self.spell) or "?")
                GameTooltip:AddLine(string.format(L.FIGHT_TIP, ns.Plain(Call(UnitName, self.unit)) or self.unit), 0.6, 1, 0.75)
                GameTooltip:Show()
            end)
            button:HookScript("OnLeave", function()
                cell.edge:SetShown(false)
                if GameTooltip then GameTooltip:Hide() end
            end)
        end
    end
    if not button then return end
    if not driven then driven = drive() end
    local at, k = boxOf(cell, arena)
    if not at then putAway(button) return end
    local shown = 0
    for _, mark in ipairs(Click.marks) do if mark:IsShown() then shown = shown + 1 end end
    local parts = { string.format("%s@%s %.1f %.1f %.1f %.1f %d %d %d", tostring(spell), unit, at[1], at[2], at[3], at[4], wide, high, choices and shown + (cell.after or 0) * 100 or 0) }
    for _, choice in ipairs(choices or {}) do parts[#parts + 1] = choice.spell .. "@" .. (choice.unit or unit) .. tostring(choice.value) end
    local signature = table.concat(parts, " ")
    if button.signature ~= signature then
        button.signature, button.spell, button.unit = signature, spell, unit
        button:SetFrameLevel((Num(ns.Method(cell, "GetFrameLevel")) or 1) + 40)
        button:SetSize(at[3] - at[1] + wide * k, at[4] - at[2] + high * k)
        button:ClearAllPoints()
        button:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", at[1], at[2] - high * k)
        button:SetAttribute("type", spell and "spell" or nil)                  -- either button of the mouse
        button:SetAttribute("spell", spell)
        button:SetAttribute("unit", unit)
        button:SetAttribute("choices", nil)
        if choices then
            -- What stands right after it (cell.after) must not be hidden by the list.
            local after = cell.after or 0
            cell.size = Num(Call(cell.GetHeight, cell)) or 22
            cell.reach, cell.below = wide + (high == 0 and after or 0), high + (high > 0 and after or 0)
            fillList(button, cell, choices, unit)
            cell.tipAnchor = button.list and TIP_OF[button.list.side] or nil
        end
    end
    button:Show()
    follow(button, cell.unit)
end
-- Who is out of reach changes all the time, in a fight or not.
ns.Every(0.1, "reach", function()
    if ns.state.combat then
        for _, button in ipairs(shields) do button.shield:SetShown(outOfReach(button.spell, button.unit)) end
    elseif mayTouch() then
        local function again(button) if button and button.choice and button:IsShown() then setAction(button, button.choice, button.unit, button.idle) end end
        for _, mark in ipairs(Click.marks) do again(mark.button) end
        for _, button in ipairs(list and list:IsShown() and list.buttons or {}) do again(button) end
    end
end)

-- Left open at the end of a fight: closed for the next one.
function Click.CloseInFight()
    if not arena or not ns.CanLayout(arena) then return end
    for _, frame in ipairs(lists) do frame:Hide() end
end
