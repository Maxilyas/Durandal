-- Durandal: the drawing of the HUD shown in the options window. It is made
-- from the saved settings and from what each row really holds, with the same
-- placement functions as the HUD itself (UI.CenterRow, UI.Grid): what it
-- shows is what the player gets. Nothing here comes from the fight, so no
-- hidden value is ever read.
--
-- Each part of the HUD is a button: clicking it opens its settings. While
-- ordering, the icons themselves are buttons too.
local _, ns = ...

local UI = ns.UI
local L = ns.L
local C = ns.Controls

local Preview = {}
ns.Preview = Preview

local GAP_ICON, GAP_TILE = 3, 4
local ORANGE = { 1.00, 0.52, 0.10 }
local RED = { 1.00, 0.20, 0.14 }
local QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"
local CAST_SPELL = 133                        -- Fireball, for the cast bar
local SAMPLE_TIMES = { 9, 5, 14, 18, 7, 4, 22, 8 }

---------------------------------------------------------------------------
-- What the parts hold
---------------------------------------------------------------------------
function Preview.SpellTexture(id)
    local get = C_Spell and C_Spell.GetSpellTexture
    return get and id and ns.Plain(ns.Call(get, id)) or nil
end
function Preview.SpellName(id)
    local get = C_Spell and C_Spell.GetSpellName
    return get and id and ns.Plain(ns.Call(get, id)) or nil
end

-- Picture of a maintenance tile (same rule as Auras.lua).
function Preview.TileSpell(key)
    local def = ns.AURAS[key]
    if def.icon then return def.icon end
    return (def.cast and ns.KnownSpell(def.cast)) or def.ids[#def.ids]
end

-- The tiles in their order; also right while the row is switched off.
local function tileItems()
    local tiles = ns.modules.tiles
    if tiles and tiles.enabled and tiles.inRow then return tiles.inRow end
    local list = {}
    for index, key in ipairs(ns.TILE_ORDER) do
        local place = ns.GetPlace("tile:" .. key)
        if ns.TileShown(key) and not (place and place.row == "free") then
            list[#list + 1] = { itemID = "tile:" .. key, key = key, spellID = Preview.TileSpell(key),
                order = (place and place.order) or index }
        end
    end
    table.sort(list, function(a, b)
        if a.order ~= b.order then return a.order < b.order end
        return a.key < b.key
    end)
    return list
end

-- A few of the buffs and controls the player knows, as samples.
local function flowItems(flow, count)
    local keys = {}
    for key, def in pairs(ns.AURAS) do
        if def.flow == flow and def.cast and ns.KnownSpell(def.cast) then keys[#keys + 1] = key end
    end
    table.sort(keys)
    local list = {}
    for i = 1, math.min(count, #keys) do
        list[i] = { itemID = "active:" .. keys[i], key = keys[i], spellID = ns.KnownSpell(ns.AURAS[keys[i]].cast) }
    end
    return list
end

-- Spells drawn in the models of the welcome page for a row that the player
-- cannot fill yet: a paladin who starts out knows almost none.
local SAMPLE_SPELLS = {
    main = { "holyShock", "judgement", "holyStrike", "consecration", "hammerOfWrath" },
    util = { "hammerOfJustice", "divineShield", "layOnHands", "blessingOfProtection", "blessingOfFreedom" },
    buffs = { "divineFavor", "divineShield" },
    cc = { "hammerOfJustice" },
}
local SAMPLE_TILES = { "judgement", "vengeance" }
local SAMPLE_ITEMS = { "manaPotion", "healingPotion", "bandage" }
local function samples(key)
    local list = {}
    if key == "tiles" then
        for i, tile in ipairs(SAMPLE_TILES) do
            list[i] = { itemID = "sample:" .. tile, key = tile, spellID = Preview.TileSpell(tile) }
        end
    elseif key == "items" then
        for _, def in ipairs(ns.CONSUMABLES) do
            for _, wanted in ipairs(SAMPLE_ITEMS) do
                if def.key == wanted then
                    local icon = C_Item and C_Item.GetItemIconByID
                    list[#list + 1] = { itemID = "sample:" .. wanted, key = wanted, texture = icon and ns.Plain(ns.Call(icon, def.ids[1])) }
                end
            end
        end
    else
        for i, spell in ipairs(SAMPLE_SPELLS[key]) do
            local ids = ns.SPELLS[spell].ids
            list[i] = { itemID = "sample:" .. spell, key = spell, spellID = ids[#ids] }
        end
    end
    return list
end

local function rowItems(key)
    if key == "tiles" then return tileItems() end
    return ns.Edit.RowItems(key)
end

---------------------------------------------------------------------------
-- Icons
---------------------------------------------------------------------------
local function newIcon(owner, part)
    local b = CreateFrame("Button", nil, part)
    local back = b:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints()
    back:SetColorTexture(0, 0, 0, 0.9)
    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", b, "TOPLEFT", 1, -1)
    icon:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -1, 1)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.icon = icon
    b.border = UI.Border(b, 0, 0, 0, 1)
    b.time = UI.Text(b, 12)
    b.time:SetPoint("CENTER", b, "CENTER", 0, 0)
    b:EnableMouse(false)
    b:SetScript("OnClick", function(self)
        if part.key == "prep" then
            if owner.onPart then owner.onPart(part.key) end
        elseif owner.onIcon and self.item then
            owner.onIcon(part.key, self.item)
        end
    end)
    b:SetScript("OnEnter", function(self) Preview.ItemTip(self, self.item, L.TIP_ORDER) end)
    b:SetScript("OnLeave", C.HideTip)
    return b
end

-- Tooltip of a spell or an item of the HUD, with one line of help.
function Preview.ItemTip(frame, item, line)
    if not GameTooltip or not item then return end
    GameTooltip:SetOwner(frame, "ANCHOR_TOP")
    local shown
    if item.item and item.item.slot then
        shown = pcall(GameTooltip.SetInventoryItem, GameTooltip, "player", item.item.slot)
    elseif item.item then
        shown = pcall(GameTooltip.SetItemByID, GameTooltip, item.item.itemID)
    elseif item.spellID then
        shown = pcall(GameTooltip.SetSpellByID, GameTooltip, item.spellID)
    end
    if not shown then GameTooltip:SetText(item.name or "Durandal") end
    if line then GameTooltip:AddLine(line, 0.6, 1, 0.75, true) end
    GameTooltip:Show()
    C.BackTip(line)
end

function Preview.ItemTexture(item)
    return item.iconTexture or item.texture or Preview.SpellTexture(item.spellID)
end

local function setHalo(b, size, r, g, bl)
    if not r then
        if b.haloFrame then b.haloFrame:Hide() end
        return
    end
    if not b.haloFrame then
        b.haloFrame = CreateFrame("Frame", nil, b)
        b.haloFrame:SetAllPoints()
        b.haloFrame:SetFrameLevel(b:GetFrameLevel() + 3)
        b.halo = UI.Halo(b.haloFrame, b)
    end
    b.halo:Layout(UI.HaloSize(size))
    b.halo:Paint(r, g, bl)
    b.haloFrame:Show()
end

-- look: { dim = shade 0-1, gray, text, halo = { r, g, b }, soft = quiet halo,
-- edge = { r, g, b } }
local function paintIcon(b, item, size, look)
    b.item = item
    b:SetSize(size, size)
    local texture = Preview.ItemTexture(item)
    if not (texture and pcall(b.icon.SetTexture, b.icon, texture)) then b.icon:SetTexture(QUESTION) end
    local shade = look.dim or 1
    b.icon:SetVertexColor(shade, shade, shade)
    ns.Method(b.icon, "SetDesaturated", look.gray and true or false)
    UI.SetFont(b.time, math.max(8, math.floor(size * 0.42)))
    b.time:SetText(look.text or "")
    local edge = look.edge
    b.border:SetColor(edge and edge[1] or 0, edge and edge[2] or 0, edge and edge[3] or 0, 1)
    local halo = look.halo
    setHalo(b, size, halo and halo[1], halo and halo[2], halo and halo[3])
    if b.haloFrame then b.haloFrame:SetAlpha(look.soft and 0.6 or 1) end
    b:Show()
end

---------------------------------------------------------------------------
-- Parts
---------------------------------------------------------------------------
local PreviewMixin = {}

function PreviewMixin:Part(key)
    local p = self.parts[key]
    if p then return p end
    p = CreateFrame("Button", nil, self.hud)
    p.key = key
    p.icons, p.used = {}, 0
    local tint = p:CreateTexture(nil, "BACKGROUND", nil, -6)
    tint:SetPoint("TOPLEFT", p, "TOPLEFT", -4, 3)
    tint:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", 4, -3)
    tint:SetColorTexture(1, 1, 1, 0.13)
    tint:Hide()
    p.tint = tint
    -- Outline of the part whose settings are open.
    local mark = CreateFrame("Frame", nil, p)
    mark:SetPoint("TOPLEFT", p, "TOPLEFT", -4, 3)
    mark:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", 4, -3)
    mark:SetFrameLevel(p:GetFrameLevel() + 8)
    ns.Method(mark, "SetIgnoreParentAlpha", true)       -- clear on a faded part too
    mark.border = UI.Border(mark, 1, 1, 1, 1)
    mark.border[1]:SetHeight(1.5)
    mark.border[2]:SetHeight(1.5)
    mark.border[3]:SetWidth(1.5)
    mark.border[4]:SetWidth(1.5)
    mark:Hide()
    p.mark = mark
    if self.onPart then
        p:SetScript("OnEnter", function() tint:Show() if self.onHover then self.onHover(key) end end)
        p:SetScript("OnLeave", function() tint:Hide() if self.onHover then self.onHover(nil) end end)
        p:SetScript("OnClick", function() self.onPart(key) end)
    else
        p:EnableMouse(false)
    end
    self.parts[key] = p
    return p
end

local function nextIcon(self, part)
    part.used = part.used + 1
    local b = part.icons[part.used]
    if not b then
        b = newIcon(self, part)
        part.icons[part.used] = b
    end
    b:EnableMouse(self.view.arrange and self.onIcon ~= nil or false)
    return b
end

-- Places a part and remembers the room it takes. x, y: its top-left corner
-- from the HUD's top centre.
function PreviewMixin:Put(part, x, y, w, h)
    part:SetSize(math.max(1, w), math.max(1, h))
    part:ClearAllPoints()
    part:SetPoint("TOPLEFT", self.hud, "TOP", x, y)
    -- Thin bars are easier to click than they look.
    local pad = h < 12 and -3 or 0
    part:SetHitRectInsets(0, 0, pad, pad)
    self:Grow(x, y, w, h, part.key)
    part:Show()
end
-- key: the part it belongs to; the zoom looks at the middle of a part.
function PreviewMixin:Grow(x, y, w, h, key)
    if key then
        local at = self.places[key]
        if at then
            at.left, at.right = math.min(at.left, x), math.max(at.right, x + w)
            at.top, at.bottom = math.max(at.top, y), math.min(at.bottom, y - h)
        else
            self.places[key] = { left = x, right = x + w, top = y, bottom = y - h }
        end
    end
    local box = self.box
    box.left, box.right = math.min(box.left, x), math.max(box.right, x + w)
    box.top, box.bottom = math.max(box.top, y), math.min(box.bottom, y - h)
end

-- Largest scale at which a box fits in the drawing, with the HUD in the
-- middle: as much room on the right as on the left.
local MARGIN = 8
function PreviewMixin:Fit(box, zoom)
    local margin = MARGIN
    return math.min(zoom, self.width / (2 * math.max(-box.left, box.right) + margin * 2), self.height / (box.top - box.bottom + margin * 2))
end

-- A part with nothing in it still has to be found and clicked.
local function placeholder(part, text, size)
    if not part.empty then
        part.empty = part:CreateTexture(nil, "BACKGROUND", nil, -5)
        part.empty:SetAllPoints()
        part.empty:SetColorTexture(1, 1, 1, 0.08)
        part.emptyText = C.Label(part, 9, C.COLORS.soft)
        part.emptyText:SetPoint("CENTER", part, "CENTER", 0, 0)
        part.emptyText:SetWordWrap(false)
    end
    part.empty:SetShown(text ~= nil)
    part.emptyText:SetShown(text ~= nil)
    if text then
        part.emptyText:SetText(text)
        UI.SetFont(part.emptyText, math.max(8, math.min(11, math.floor((size or 12) * 0.8))), "")
    end
end

-- In combat, only the part whose settings are open shows its alerts and
-- timers: all of them at once would hide what is being set. Hammer of Justice lights up
-- for its own row and for the target's cast. Nothing chosen: all of them.
function PreviewMixin:Lit(partKey, key)
    local selected = self.view.selected
    return selected == nil or selected == partKey or (selected == "castbar" and key == ns.INTERRUPT)
end

-- How an icon looks in the state being shown.
function PreviewMixin:Look(partKey, item, index, count)
    local view, glow = self.view, ns.db.glow
    local look = {}
    local key = item.key
    if view.arrange then
        -- Ordering: plain pictures, the chosen one framed in gold.
        if view.picked then
            if view.picked == item.itemID then look.edge = { 1, 0.82, 0.25 } look.halo = { 1, 0.78, 0.05 } else look.dim = 0.65 end
        end
        return look
    end
    if view.calm then return look end
    local combat = view.state == "combat"
    if combat and not self:Lit(partKey, key) then
        return look
    end
    if partKey == "tiles" then
        if not combat then
            look.dim, look.gray = 0.45, true
        elseif ns.TILE_MAINTAIN[key] then
            look.dim, look.gray = 0.6, true
            if glow.missing then look.edge, look.halo = RED, RED end
        else
            look.text = tostring(SAMPLE_TIMES[index] or 9)
        end
    elseif partKey == "buffs" then
        if combat then look.text = tostring(SAMPLE_TIMES[index] or 9) else look.dim, look.gray = 0.4, true end
    elseif combat then
        if ns.build and key == ns.build.attacks[1] and glow.attack or key == "hammerOfWrath" and glow.execute then
            look.halo = { UI.HighlightColor() }
        elseif key == ns.INTERRUPT and glow.interrupt then
            look.halo = RED
        elseif ns.db.forbearance and ns.FORBEARANCE.spells[key] and key ~= "divineShield" and self:Lit(partKey) then
            look.dim, look.text, look.edge = 0.35, "42", UI.COLORS.blocked      -- as after a Divine Shield
        elseif index % 3 == 2 and self:Lit(partKey) then
            look.dim, look.text = 0.35, tostring(SAMPLE_TIMES[index] or 9)
        end
    end
    if not ns.db.countdownNumbers and partKey ~= "tiles" then look.text = nil end
    return look
end

function PreviewMixin:Icons(part, items, size)
    local list = {}
    for i, item in ipairs(items) do
        local b = nextIcon(self, part)
        paintIcon(b, item, size, self:Look(part.key, item, i, #items))
        list[i] = b
    end
    return list
end

---------------------------------------------------------------------------
-- Bars
---------------------------------------------------------------------------
local function barTexture(part, field, file, layer, sub)
    if not part[field] then
        part[field] = part:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
        part[field]:SetTexture(file)
    end
    return part[field]
end

-- Dark track with a coloured fill. from: "LEFT" or "RIGHT".
local function drawBar(part, field, x, width, height, share, r, g, b, from)
    local back = barTexture(part, field .. "Back", UI.WHITE, "BACKGROUND", 0)
    back:SetVertexColor(0.035, 0.04, 0.055, 0.92)
    back:ClearAllPoints()
    back:SetPoint("TOPLEFT", part, "TOPLEFT", x, 0)
    back:SetSize(width, height)
    local fill = barTexture(part, field .. "Fill", UI.TEX.bar)
    fill:SetVertexColor(r, g, b)
    fill:ClearAllPoints()
    fill:SetSize(math.max(1, (width - 2) * share), math.max(1, height - 2))
    if from == "RIGHT" then
        fill:SetPoint("TOPRIGHT", part, "TOPLEFT", x + width - 1, -1)
    else
        fill:SetPoint("TOPLEFT", part, "TOPLEFT", x + 1, -1)
    end
    fill:SetShown(share > 0)
end

function PreviewMixin:DrawSeal(part, width, height)
    local view = self.view
    local key = ns.seal and ns.seal.key
    if not key then for _, one in ipairs(ns.SEAL_ORDER) do if not key and ns.KnownSpell(one) then key = one end end end
    key = key or "sealOfRighteousness"
    local def = ns.SPELLS[key]
    local id = ns.KnownSpell(key) or def.ids[#def.ids]
    -- In combat: about to end, as the alert shows it.
    local combat = view.state == "combat" and not view.calm
    local on = combat or view.calm
    local r, g, b = ns.SealColor(key)
    drawBar(part, "seal", 0, width, height, on and (combat and 0.13 or 0.7) or 0, r, g, b)
    local icon = barTexture(part, "sealIcon", QUESTION)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icon:SetTexture(Preview.SpellTexture(id) or QUESTION)
    icon:ClearAllPoints()
    icon:SetPoint("TOPLEFT", part, "TOPLEFT", 1, -1)
    icon:SetSize(math.max(1, height - 2), math.max(1, height - 2))
    icon:SetShown(on)
    if not part.text then
        part.text = UI.Text(part, 10)
        part.text:SetWordWrap(false)
        part.time = UI.Text(part, 11)
        part.time:SetPoint("RIGHT", part, "RIGHT", -4, 0)
    end
    part.text:ClearAllPoints()
    part.text:SetPoint("LEFT", part, "LEFT", height + 4, 0)
    UI.SetFont(part.text, math.max(8, math.floor(height * 0.62)))
    UI.SetFont(part.time, math.max(9, math.floor(height * 0.70)))
    part.text:SetText(on and Preview.SpellName(id) or L.NO_SEAL)
    part.text:SetTextColor(on and 1 or 0.62, on and 1 or 0.62, on and 1 or 0.62)
    part.time:SetText(on and (combat and "4" or "21") or "")
    if not part.haloFrame then
        part.haloFrame = CreateFrame("Frame", nil, part)
        part.haloFrame:SetAllPoints()
        part.halo = UI.Halo(part.haloFrame, part)
        part.halo:Paint(ORANGE[1], ORANGE[2], ORANGE[3])
    end
    part.halo:Layout(math.max(4, math.floor(9 * (ns.db.glowSize or 1) + 0.5)), 1)
    part.haloFrame:SetShown(combat and ns.db.glow.expiring and self:Lit("seal") and true or false)
end
function PreviewMixin:DrawMana(part, width, height)
    local db, view = ns.db, self.view
    local maxPower = ns.Num(ns.Call(UnitPowerMax, "player", 0)) or 3000
    if maxPower <= 0 then maxPower = 3000 end
    local low = view.state == "combat" and not view.calm and view.selected == "mana"
    local share = view.calm and 0.64 or (low and 0.15 or (view.state == "combat" and 0.55 or 1))
    drawBar(part, "mana", 0, width, height, share, UI.MANA[1], UI.MANA[2], UI.MANA[3])
    if not part.text then
        part.text = UI.Text(part, 12)
        part.text:SetPoint("CENTER", part, "CENTER", 0, 0)
    end
    UI.SetFont(part.text, math.max(9, math.floor(height * 0.72)))
    part.text:SetText(tostring(math.floor(maxPower * share + 0.5)))
    part.text:SetShown(db.manaText)
    local module = ns.modules.mana
    local reserve = module:Reserve() or maxPower * 0.045 * (db.reserve or 0)
    for field, cost in pairs({ costMark = db.manaCost and (module.cost or maxPower * 0.08) or 0, reserveMark = reserve }) do
        local mark = barTexture(part, field, UI.WHITE, "OVERLAY", 1)
        if field == "costMark" then mark:SetVertexColor(1, 1, 1, 0.65) else mark:SetVertexColor(1, 0.82, 0.25, 0.95) end
        mark:ClearAllPoints()
        mark:SetSize(1, math.max(1, height - 2))
        mark:SetPoint("TOPLEFT", part, "TOPLEFT", 1 + (width - 2) * math.min(1, cost / maxPower), -1)
        mark:SetShown(cost > 0 and cost < maxPower)
    end
    -- In combat: a heal being cast.
    local casting = view.state == "combat" and not view.calm and db.manaCast and self:Lit("mana")
    local cost = module:HealCost() or maxPower * 0.12
    for field, wide in pairs({ spend = (width - 2) * math.min(share, cost / maxPower), landing = 1.5 }) do
        local piece = barTexture(part, field, UI.WHITE, "ARTWORK", 3)
        if field == "spend" then piece:SetVertexColor(0.03, 0.04, 0.09, 0.62) else piece:SetVertexColor(1, 1, 1, 0.95) end
        piece:ClearAllPoints()
        piece:SetSize(math.max(1, wide), math.max(1, height - 2))
        local right = 1 + (width - 2) * share - (field == "landing" and (width - 2) * math.min(share, cost / maxPower) or 0)
        piece:SetPoint("TOPRIGHT", part, "TOPLEFT", right, -1)
        piece:SetShown(casting and true or false)
    end
    if not part.lowFrame then
        part.lowFrame = CreateFrame("Frame", nil, part)
        part.lowFrame:SetAllPoints()
        part.halo = UI.Halo(part.lowFrame, part)
        part.halo:Paint(RED[1], RED[2], RED[3])
    end
    part.halo:Layout(math.max(4, math.floor(9 * (db.glowSize or 1) + 0.5)), 1)
    part.lowFrame:SetShown(low and db.manaLowGlow and true or false)
end
function PreviewMixin:DrawSwing(part, width, height)
    local view = self.view
    local moving = view.calm or view.state == "combat"
    local r, g, b = UI.ThemeAccent()
    local both = ns.db.swingOffhand
    local half = both and (width - 3) / 2 or width
    drawBar(part, "main", 0, half, height, moving and 0.6 or 0, 0.92, 0.94, 1.0)
    drawBar(part, "off", half + 3, math.max(3, half), height, moving and 0.35 or 0, r, g, b, "RIGHT")
    part.offBack:SetShown(both)
    if not both then part.offFill:Hide() end
end

function PreviewMixin:DrawCast(part, width, height)
    local view = self.view
    local on = view.calm or view.state == "combat"
    local icon = barTexture(part, "castIcon", QUESTION)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icon:SetTexture(Preview.SpellTexture(CAST_SPELL) or QUESTION)
    icon:ClearAllPoints()
    icon:SetPoint("TOPLEFT", part, "TOPLEFT", 0, 0)
    icon:SetSize(height, height)
    icon:SetVertexColor(on and 1 or 0.4, on and 1 or 0.4, on and 1 or 0.4)
    drawBar(part, "cast", height + 2, width - height - 2, height, on and 0.62 or 0, 0.92, 0.22, 0.18)
    if not part.text then
        part.text = UI.Text(part, 10)
        part.text:SetPoint("CENTER", part, "CENTER", height / 2, 0)
        part.text:SetWordWrap(false)
    end
    UI.SetFont(part.text, math.max(8, math.floor(height * 0.8)))
    part.text:SetText(on and (Preview.SpellName(CAST_SPELL) or L.PART_castbar) or L.PART_castbar)
    part.text:SetTextColor(on and 1 or 0.62, on and 1 or 0.62, on and 1 or 0.62)
end

function PreviewMixin:DrawThreat(part, height)
    local view = self.view
    local on = view.state == "combat" and not view.calm
    if not part.edge then
        local back = part:CreateTexture(nil, "BACKGROUND")
        back:SetAllPoints()
        back:SetColorTexture(0.05, 0.055, 0.07, 0.88)
        part.edge = UI.Border(part, 0, 0, 0, 1)
        part.text = UI.Text(part, 10)
        part.text:SetPoint("CENTER", part, "CENTER", 0, 0)
        part.text:SetWordWrap(false)
    end
    UI.SetFont(part.text, math.max(8, math.floor(height * 0.75)))
    if on then part.edge:SetColor(1, 0.36, 0.30) else part.edge:SetColor(0, 0, 0) end
    part.text:SetText(on and L.THREAT_LOST_OTHER or L.PART_threat)
    if on then part.text:SetTextColor(1, 0.36, 0.30) else part.text:SetTextColor(0.62, 0.62, 0.62) end
end

---------------------------------------------------------------------------
-- Zoom. The point of the HUD under the cursor is kept for the next drawing;
-- Center() forgets it: the zoom is then on the selected part.
---------------------------------------------------------------------------
function PreviewMixin:AimAtCursor()
    local seen, frame = self.seen, self.frame
    local px, py = GetCursorPosition()
    local scale = frame:GetEffectiveScale()
    local cx, cy = frame:GetCenter()
    if not (seen and px and cx and scale and scale > 0) then return end
    local dx, dy = px / scale - cx, py / scale - cy
    self.under = { x = seen.x + dx / seen.scale, y = seen.y + dy / seen.scale, dx = dx, dy = dy }
end
-- Lights up a part, as the mouse over it does. nil: none.
function PreviewMixin:Light(key)
    for _, part in pairs(self.parts) do part.tint:SetShown(part.key == key) end
end
function PreviewMixin:Center()
    self.under, self.look = nil, nil
end

---------------------------------------------------------------------------
-- What stands away from the HUD. Drawn at its real place as long as the
-- whole stays readable. Further away, the empty space is shortened: each
-- piece keeps its side of the HUD and its order, and none covers another.
-- When that is not enough, what is above or below the HUD slides over it,
-- up to the HUD's own edge (negative shares).
---------------------------------------------------------------------------
local READABLE, EXACT = 1.05, 0.94        -- scale wanted; scale accepted to keep the real places
local SHORTER = { 1, 0.8, 0.6, 0.45, 0.3, 0.2, 0.1, 0, -0.2, -0.4, -0.6, -0.8, -1 }
local SPACE = 8                           -- least space between two pieces
local ALIGN = 24                          -- closer than this, edges are lined up

-- Empty space between two stretches of an axis; negative when they overlap.
local function between(a1, a2, b1, b2)
    return math.max(b1 - a2, a1 - b2)
end

local function shorten(low, high, from, to, share)
    share = math.max(0, share)
    if high <= from then return from - (from - high) * share - (high - low) end
    if low >= to then return to + (low - to) * share end
    return low
end

-- Some parts are for fights, others for the time between them: a player may well
-- put them at the same place. Where they cover each other, only those of the
-- moment drawn are, or the one whose settings are open. Draws what is at its
-- usual place, returns the others.
local MOMENT = { castbar = "fight", threat = "fight", cleanse = "fight", prep = "rest", trinket = "rest" }
function PreviewMixin:Sort(apart)
    local view = self.view
    local now = MOMENT[view.selected] or view.selected == "group" and "rest" or (view.state == "combat" or view.calm) and "fight" or "rest"
    local left = {}
    for _, one in ipairs(apart) do
        local covered = false
        if one.when and one.when ~= now then
            for _, other in ipairs(apart) do
                covered = covered or other.when == now and between(one.x, one.x + one.w, other.x, other.x + other.w) < 0
                    and between(one.y - one.h, one.y, other.y - other.h, other.y) < 0
            end
        end
        if covered then
            for _, icon in ipairs(one.icons or {}) do icon:Hide() end
        elseif one.usual then
            one.place(one.x, one.y)
        else
            left[#left + 1] = one
        end
    end
    return left
end

-- Returns true when distances had to be shortened.
function PreviewMixin:Spread(apart, zoom)
    if #apart == 0 then return false end
    local hud = self.box
    local alone = self:Fit(hud, zoom)
    -- Nearest to the HUD first: the others make room for them.
    for _, p in ipairs(apart) do
        p.far = math.max(0, between(p.x, p.x + p.w, hud.left, hud.right)) + math.max(0, between(p.y - p.h, p.y, hud.bottom, hud.top))
    end
    table.sort(apart, function(a, b)
        if a.far ~= b.far then return a.far < b.far end
        if a.x ~= b.x then return a.x < b.x end
        return a.y > b.y
    end)
    local best, bestScale, bestShare
    for _, share in ipairs(SHORTER) do
        local box = { left = hud.left, right = hud.right, top = hud.top, bottom = hud.bottom }
        local spots = {}
        for i, p in ipairs(apart) do
            local x = shorten(p.x, p.x + p.w, hud.left - SPACE, hud.right + SPACE, share)
            local bottom = shorten(p.y - p.h, p.y, hud.bottom - SPACE, hud.top + SPACE, share)
            if share < 0 and between(p.y - p.h, p.y, hud.bottom, hud.top) >= 0 then
                if x < hud.left then
                    x = x - share * (hud.left - x)
                elseif x + p.w > hud.right then
                    x = x + share * (x + p.w - hud.right)
                end
            end
            if share < 1 then
                for _ = 1, #apart do
                    local moved = false
                    for j = 1, i - 1 do
                        local q, spot = apart[j], spots[j]
                        local gapX = between(x, x + p.w, spot.x, spot.x + q.w)
                        local gapY = between(bottom, bottom + p.h, spot.y - q.h, spot.y)
                        if gapX < 0 and gapY < 0 then
                            -- Apart in reality: apart here, on the same side.
                            local realX = between(p.x, p.x + p.w, q.x, q.x + q.w)
                            local realY = between(p.y - p.h, p.y, q.y - q.h, q.y)
                            if realX >= 0 or realY >= 0 then
                                if realX >= realY then
                                    x = p.x < q.x and spot.x - SPACE - p.w or spot.x + q.w + SPACE
                                else
                                    bottom = p.y > q.y and spot.y + SPACE or spot.y - q.h - SPACE - p.h
                                end
                                moved = true
                            end
                        end
                    end
                    if not moved then break end
                end
            end
            -- One above the other on the same side: same outer edge.
            for j = 1, share < 1 and i - 1 or 0 do
                local q, spot = apart[j], spots[j]
                if between(bottom, bottom + p.h, spot.y - q.h, spot.y) >= 0 then
                    local lined = x
                    if p.x + p.w / 2 < 0 and q.x + q.w / 2 < 0 then
                        lined = spot.x
                    elseif p.x + p.w / 2 > 0 and q.x + q.w / 2 > 0 then
                        lined = spot.x + q.w - p.w
                    end
                    -- Only if the way is free.
                    local free = math.abs(lined - x) < ALIGN and (between(lined, lined + p.w, hud.left, hud.right) >= 0
                        or between(bottom, bottom + p.h, hud.bottom, hud.top) >= 0)
                    for k = 1, i - 1 do
                        local other = spots[k]
                        if between(lined, lined + p.w, other.x, other.x + apart[k].w) < 0
                            and between(bottom, bottom + p.h, other.y - apart[k].h, other.y) < 0 then free = false end
                    end
                    if free then x = lined end
                end
            end
            spots[i] = { x = x, y = bottom + p.h }
            box.left, box.right = math.min(box.left, x), math.max(box.right, x + p.w)
            box.top, box.bottom = math.max(box.top, bottom + p.h), math.min(box.bottom, bottom)
        end
        local scale = self:Fit(box, zoom)
        if not best or scale > bestScale then best, bestScale, bestShare = spots, scale, share end
        if scale >= math.min(alone, share == 1 and EXACT or READABLE) then break end
    end
    for i, p in ipairs(apart) do p.place(best[i].x, best[i].y) end
    return bestShare < 1
end

---------------------------------------------------------------------------
-- Drawing
--   view.state     "rest" | "combat"
--   view.calm      no alert and no timer (the models of the welcome page)
--   view.modules   parts switched on (default: the player's)
--   view.all       parts switched off are drawn too, faded
--   view.selected  part whose settings are open
--   view.arrange   ordering icons; view.picked: the icon chosen
--   view.opacity   opacity of the whole
--   view.zoom      largest scale, instead of the drawing's own
--   view.magnify   1 = everything fits; more: closer, on the selected part
--                  or where the wheel was turned
---------------------------------------------------------------------------
local OFF = 0.28          -- opacity of a part that is switched off

local function perLineOf(layout)
    return math.max(0, tonumber(layout.perLine) or 0)
end

function PreviewMixin:Draw(view)
    self.view = view
    if view.arrange then view.calm = true end
    self.sampled = false            -- true when a model shows spells not learnt yet
    local db = ns.db
    local modules = view.modules or db.modules
    local sizes, width = db.sizes, db.width
    self.box = { left = -width / 2, right = width / 2, top = 0, bottom = 0 }
    self.places = {}
    for _, p in pairs(self.parts) do
        p:Hide()
        p.used = 0
        for _, icon in ipairs(p.icons) do icon:Hide() end
    end
    local function wanted(key)
        return modules[key] or view.all
    end
    local function finish(part)
        part:SetAlpha(modules[part.key] and 1 or OFF)
        part.mark:SetShown(view.selected == part.key)
        part.mark.border:SetColor(C.Accent())
    end

    -- What stands beside the stack: { x, y (top-left corner, from the HUD's top
    -- centre), w, h, place(x, y), when = "fight" or "rest" (nil: both), usual =
    -- true at its usual place, icons = to hide if it is not drawn }.
    local apart = {}

    -- Above the HUD, or on its own: the target's cast. Its picture is on the left
    -- of what its place says.
    if wanted("castbar") then
        local part, height = self:Part("castbar"), sizes.castbar
        local x, y = nil, nil
        if not view.modules then x, y = ns.BlockPlace("castbar") end
        apart[#apart + 1] = { x = x and x - height - 2 or -width / 2, y = y or height + 5, w = width, h = height, when = "fight", usual = x == nil,
            place = function(px, py)
                self:DrawCast(part, width, height)
                self:Put(part, px, py, width, height)
                finish(part)
            end }
    end

    -- Above it: the aggro. For a tank, or whoever asked for it.
    if wanted("threat") and ns.modules.threat.For() then
        local part, height = self:Part("threat"), sizes.threat
        local x, y = nil, nil
        if not view.modules then x, y = ns.BlockPlace("threat") end
        local under = wanted("castbar") and (view.modules or not ns.BlockPlace("castbar")) and sizes.castbar + 4 or 0
        apart[#apart + 1] = { x = x or -width / 2, y = y or height + 5 + under, w = width, h = height, when = "fight", usual = x == nil,
            place = function(px, py)
                self:DrawThreat(part, height)
                self:Put(part, px, py, width, height)
                finish(part)
            end }
    end

    -- The stack, as in Layout.lua.
    local y, manaY = 0, nil
    local detached = {}
    for _, key in ipairs(ns.STACK) do
        if wanted(key) then
            local part, size, height = self:Part(key), sizes[key], 0
            if key == "seal" or key == "mana" or key == "swing" then
                height = size
                if key == "seal" then self:DrawSeal(part, width, height)
                elseif key == "mana" then self:DrawMana(part, width, height) manaY = y
                else self:DrawSwing(part, width, height) end
                self:Put(part, -width / 2, -y, width, height)
            elseif key == "buffs" then
                -- Own buffs from the left, controls from the middle.
                local half = width / 2
                local each = math.max(1, math.min(3, math.floor((half - 6) / (size + GAP_ICON))))
                local left, right = flowItems("buffs", each), flowItems("cc", each)
                if view.modules and #left + #right == 0 then
                    left, right = samples("buffs"), samples("cc")
                    self.sampled = true
                end
                local both = {}
                for _, item in ipairs(left) do both[#both + 1] = item end
                for _, item in ipairs(right) do both[#both + 1] = item end
                for i, b in ipairs(self:Icons(part, both, size)) do
                    b:ClearAllPoints()
                    if i <= #left then
                        b:SetPoint("TOPLEFT", part, "TOPLEFT", (i - 1) * (size + GAP_ICON), 0)
                    else
                        b:SetPoint("TOPLEFT", part, "TOP", 6 + (i - #left - 1) * (size + GAP_ICON), 0)
                    end
                end
                placeholder(part, #both == 0 and L.PART_buffs or nil, size)
                height = size
                self:Put(part, -width / 2, -y, width, height)
            else
                local items = rowItems(key)
                if view.modules and #items == 0 then
                    items = samples(key)
                    self.sampled = true
                end
                local layout = key ~= "tiles" and ns.RowLayout(key) or {}
                local gap = key == "tiles" and GAP_TILE or GAP_ICON
                local count = #items
                if layout.mode == "row" or layout.mode == "column" then
                    if count > 0 or view.all then
                        detached[#detached + 1] = { key = key, part = part, layout = layout, y = y, items = items, size = size }
                    end
                elseif count == 0 then
                    if view.all then
                        placeholder(part, L["PART_" .. key], size)
                        height = math.min(size, 18)
                        self:Put(part, -width / 2, -y, width, height)
                    end
                else
                    placeholder(part, nil)
                    local perLine = perLineOf(layout)
                    if perLine == 0 then perLine = math.max(1, math.floor((width + gap) / (size + gap))) end
                    perLine = math.min(perLine, count)
                    local rowWidth = perLine * size + (perLine - 1) * gap
                    height = UI.CenterRow(part, self:Icons(part, items, size), size, gap, rowWidth)
                    self:Put(part, -rowWidth / 2, -y, rowWidth, height)
                end
            end
            finish(part)
            if height > 0 then y = y + height + ns.STACK_GAP[key] end
        end
    end

    -- Left of the mana bar, or where they were moved: the reminders
    -- between fights. The trinket is a part of its own.
    do
        local size, layout = sizes.prep, ns.RowLayout("prep")
        local resting = view.state ~= "combat" or view.calm
        local block = {}                    -- { icon, part }, in order
        local function draw(kind, key, texture)
            local part = self:Part(key)
            local place = not view.modules and ns.ReminderPlace(kind) or nil
            local own = place and place.size or size
            local edge = kind == "trinket" and { UI.ThemeAccent() } or RED
            if place and key == "prep" and view.selected == key then edge = { C.Accent() } end
            local b = nextIcon(self, part)
            paintIcon(b, { itemID = "reminder:" .. kind, texture = texture }, own,
                { gray = not resting, dim = resting and 1 or 0.45, edge = resting and edge or nil })
            b:EnableMouse(false)
            if not place then
                block[#block + 1] = { icon = b, part = part }
                return
            end
            apart[#apart + 1] = { x = place.x - own / 2, y = place.y + own / 2, w = own, h = own, when = "rest", icons = { b }, place = function(px, py)
                b:ClearAllPoints()
                if key == "trinket" then
                    b:SetPoint("TOPLEFT", part, "TOPLEFT", 0, 0)
                    self:Put(part, px, py, own, own)
                    finish(part)
                else
                    -- The part stays with the block: this one is clicked itself.
                    b:EnableMouse(self.onPart ~= nil)
                    b:SetPoint("TOPLEFT", self.hud, "TOP", px, py)
                    self:Grow(px, py, own, own, key)
                end
            end }
        end
        for _, kind in ipairs(ns.ReminderOrder()) do
            if kind == "trinket" then
                local texture = ns.ReminderPicture("trinket") or (not view.modules and ns.TRINKET_ICON)
                if wanted("trinket") and texture then draw(kind, "trinket", texture) end
            elseif wanted("prep") and ns.ReminderInPreview(kind) then
                draw(kind, "prep", ns.ReminderPicture(kind) or QUESTION)
            end
        end
        if wanted("prep") then
            -- Shown even with nothing left in the block: its icons are its children.
            local part = self:Part("prep")
            part:SetSize(1, 1)
            part:ClearAllPoints()
            part:SetPoint("TOPLEFT", self.hud, "TOP", 0, 0)
            part:Show()
            finish(part)
            part.mark:Hide()
        end
        local step = size + 4
        local perLine = layout.mode ~= "stack" and perLineOf(layout) or 0
        if perLine == 0 then perLine = math.max(1, #block) end
        local columns, lines = 0, 0
        for i, one in ipairs(block) do
            local along, across = (i - 1) % perLine, math.floor((i - 1) / perLine)
            if layout.mode == "row" then one.column, one.line = along, across else one.column, one.line = across, along end
            columns, lines = math.max(columns, one.column + 1), math.max(lines, one.line + 1)
        end
        local w, h = columns * step - 4, lines * step - 4
        local toLeft = layout.mode ~= "stack" and layout.grow == "left"
        if toLeft then for _, one in ipairs(block) do one.column = columns - 1 - one.column end end
        local function putBlock(px, py)
            for _, key in ipairs({ "prep", "trinket" }) do
                local part, left, right, top, bottom = self:Part(key), nil, nil, nil, nil
                for _, one in ipairs(block) do
                    if one.part == part then
                        left, right = math.min(left or one.column, one.column), math.max(right or one.column, one.column)
                        top, bottom = math.min(top or one.line, one.line), math.max(bottom or one.line, one.line)
                    end
                end
                if left then
                    for _, one in ipairs(block) do
                        if one.part == part then
                            one.icon:ClearAllPoints()
                            one.icon:SetPoint("TOPLEFT", part, "TOPLEFT", (one.column - left) * step, -(one.line - top) * step)
                        end
                    end
                    self:Put(part, px + left * step, py - top * step, (right - left + 1) * step - 4, (bottom - top + 1) * step - 4)
                    finish(part)
                end
            end
        end
        if #block > 0 then
            -- The trinket may stand between two others.
            self:Part("trinket"):SetFrameLevel(self:Part("prep"):GetFrameLevel() + 6)
            local moved = layout.mode ~= "stack" and type(layout.x) == "number" and type(layout.y) == "number"
            local icons = {}
            for i, one in ipairs(block) do icons[i] = one.icon end
            apart[#apart + 1] = { x = moved and layout.x - (toLeft and w or 0) or -width / 2 - 8 - w, y = moved and layout.y or -(manaY or 0) - sizes.mana / 2 + size / 2,
                w = w, h = h, when = "rest", usual = not moved, icons = icons, place = putBlock }
        end
    end

    -- Cleansing, in a fight: with the panel (drawn beside its lines here, so
    -- that both can be clicked), or on its own. at: the place of each ally's
    -- icon in the part, from its corner.
    local fighting = view.state == "combat" and not view.calm or view.selected == "cleanse"
    local cleansing = wanted("cleanse") and ns.modules.cleanse.Spell() and ns.RowLayout("cleanse") or nil
    local with = cleansing and cleansing.mode == "stack" and (fighting or db.groupCombat and modules.group)
    local beside = with and wanted("group")
    local function drawCleansing(size, at)
        local part, w, h = self:Part("cleanse"), 0, 0
        for i, spot in ipairs(at) do
            local b = nextIcon(self, part)
            -- One of them has something to remove.
            local hit = i == 2 and fighting
            paintIcon(b, { itemID = "cleanse:" .. i, texture = Preview.SpellTexture(ns.modules.cleanse.Spell()) }, size,
                { dim = hit and 1 or 0.45 })
            if hit then b.border:SetColor(0.25, 0.9, 0.35, 1) end
            b:EnableMouse(false)
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", part, "TOPLEFT", spot[1], -spot[2])
            w, h = math.max(w, spot[1] + size), math.max(h, spot[2] + size)
        end
        return part, w, h
    end
    -- Three allies, along the lines of a row or a column.
    local function spots(layout, size)
        local at, perLine = {}, layout.mode ~= "stack" and perLineOf(layout) or 0
        if perLine == 0 then perLine = 3 end
        local lines = math.ceil(3 / perLine)
        local columns = layout.mode == "row" and math.min(3, perLine) or lines
        for i = 0, 2 do
            local along, across = i % perLine, math.floor(i / perLine)
            local column, line = across, along
            if layout.mode == "row" then column, line = along, across end
            if layout.mode ~= "stack" and layout.grow == "left" then column = columns - 1 - column end
            at[#at + 1] = { column * (size + 3), line * (size + 3) }
        end
        return at
    end
    if cleansing and cleansing.mode ~= "stack" then
        local size = sizes.cleanse
        local part, w, h = drawCleansing(size, spots(cleansing, size))
        local x, y = cleansing.x, cleansing.y
        if type(x) == "number" and type(y) == "number" then x = x - (cleansing.grow == "left" and w or 0)
        else x, y = width / 2 + 8 + sizes.group + 16, -(manaY or 0) - sizes.mana / 2 + sizes.group / 2 end
        apart[#apart + 1] = { x = x, y = y, w = w, h = h, when = "fight", place = function(px, py) self:Put(part, px, py, w, h) finish(part) end }
    elseif with and not beside then
        local size, layout = sizes.group, ns.RowLayout("group")
        local part, w, h = drawCleansing(size, spots(layout, size))
        local moved = layout.mode ~= "stack" and type(layout.x) == "number" and type(layout.y) == "number"
        apart[#apart + 1] = { x = moved and layout.x - (layout.grow == "left" and w or 0) or width / 2 + 8,
            y = moved and layout.y or -(manaY or 0) - sizes.mana / 2 + size / 2, w = w, h = h, when = "fight", usual = not moved,
            place = function(px, py) self:Put(part, px, py, w, h) finish(part) end }
    end

    -- Right of the mana bar, or where it was moved: the blessings panel, with
    -- two allies.
    if wanted("group") then
        local part, size, layout = self:Part("group"), sizes.group, ns.RowLayout("group")
        local resting = view.state ~= "combat" or view.calm or db.groupCombat
        local row = layout.mode == "row"
        -- The names only while it is being set: they would make the whole smaller.
        local names = db.groupNames and not row and view.selected == "group"
        local examples, icons, people = ns.modules.group.Examples(), {}, {}
        part.names = part.names or {}
        for _, text in ipairs(part.names) do text:Hide() end
        for _, key in ipairs({ "aura", "fury", "oath", "player", "party1", "party2" }) do
            local line = examples[key]
            if line then
                local b = nextIcon(self, part)
                paintIcon(b, { itemID = "group:" .. key, texture = ns.Click.Picture(line.choice) }, size,
                    { gray = not resting, dim = resting and 1 or 0.45 })
                b:EnableMouse(false)
                icons[#icons + 1] = b
                people[#icons] = key == "player" or key == "party1" or key == "party2"
                if names then
                    local text = part.names[#icons]
                    if not text then
                        text = UI.Text(part, 11)
                        text:SetJustifyH("LEFT")
                        text:SetWordWrap(false)
                        part.names[#icons] = text
                    end
                    text:ClearAllPoints()
                    text:SetPoint("LEFT", b, "RIGHT", 5, 0)
                    text:SetWidth(84)
                    UI.SetFont(text, math.max(9, math.floor(size * 0.5)))
                    text:SetText(line.text or ns.SpellName(line.choice.spell) or "")
                    text:SetAlpha(resting and 1 or 0.45)
                    text:Show()
                end
            end
        end
        if #icons > 0 then
            local perLine = layout.mode ~= "stack" and perLineOf(layout) or 0
            if perLine == 0 then perLine = #icons end
            local reach = names and 92 or 0
            local most, others = math.min(perLine, #icons), math.ceil(#icons / perLine)
            local columns, lines = row and most or others, row and others or most
            local toLeft = layout.mode ~= "stack" and layout.grow == "left"
            local stepX, stepY = size + 3 + reach + (beside and not row and size + 3 or 0), size + 3 + (beside and row and size + 3 or 0)
            local at = {}
            for i, b in ipairs(icons) do
                local along, across = (i - 1) % perLine, math.floor((i - 1) / perLine)
                local column, line = across, along
                if row then column, line = along, across end
                if toLeft then column = columns - 1 - column end
                b:ClearAllPoints()
                b:SetPoint("TOPLEFT", part, "TOPLEFT", column * stepX, -line * stepY)
                if people[i] then at[#at + 1] = { column * stepX + (row and 0 or size + 3 + reach), line * stepY + (row and size + 3 or 0) } end
            end
            local w, h = columns * stepX - 3, lines * stepY - 3
            -- The icons to cleanse with are a part of their own, over the room left for them.
            local extra = beside and #at > 0 and drawCleansing(size, at) or nil
            local function putExtra(px, py)
                if not extra then return end
                local left, top = at[1][1], at[1][2]
                for _, spot in ipairs(at) do left, top = math.min(left, spot[1]), math.min(top, spot[2]) end
                local right, bottom = left, top
                for i, spot in ipairs(at) do
                    extra.icons[i]:ClearAllPoints()
                    extra.icons[i]:SetPoint("TOPLEFT", extra, "TOPLEFT", spot[1] - left, -(spot[2] - top))
                    right, bottom = math.max(right, spot[1] + size), math.max(bottom, spot[2] + size)
                end
                self:Put(extra, px + left, py - top, right - left, bottom - top)
                extra:SetFrameLevel(self:Part("group"):GetFrameLevel() + 6)
                finish(extra)
            end
            local moved = layout.mode ~= "stack" and type(layout.x) == "number" and type(layout.y) == "number"
            apart[#apart + 1] = { x = moved and layout.x - (toLeft and w or 0) or width / 2 + 8, y = moved and layout.y or -(manaY or 0) - sizes.mana / 2 + size / 2,
                w = w, h = h, when = not (db.groupCombat or beside) and "rest" or nil, usual = not moved, icons = icons, place = function(px, py)
                    self:Put(part, px, py, w, h)
                    finish(part)
                    putExtra(px, py)
                end }
        end
    end

    -- What stands on its own: detached rows, and icons dropped anywhere.
    for _, d in ipairs(detached) do
        local size, part = d.size, d.part
        local w, h = size, size
        placeholder(part, #d.items == 0 and "..." or nil, size)
        if #d.items > 0 then
            local perLine = perLineOf(d.layout)
            w, h = UI.Grid(part, self:Icons(part, d.items, size), size, GAP_ICON, perLine > 0 and perLine or #d.items,
                d.layout.mode == "column", d.layout.grow)
        end
        local x, top = d.layout.x, d.layout.y
        if type(x) == "number" and d.layout.grow == "left" then x = x - w end       -- its right edge is the one saved
        if type(x) ~= "number" or type(top) ~= "number" then
            -- Never moved: beside the HUD, as in Icons.lua.
            local half = width / 2 + 16
            top = 0
            if d.key == "main" then x = -half - w elseif d.key == "items" then x, top = -w / 2, -d.y - 16 else x = half end
        end
        apart[#apart + 1] = { x = x, y = top, w = w, h = h, place = function(px, py)
            self:Put(part, px, py, w, h)
            finish(part)
        end }
    end
    local free = ns.Edit.RowItems("free")
    if #free > 0 and not view.modules then
        local part = self:Part("free")
        part:SetSize(1, 1)
        part:ClearAllPoints()
        part:SetPoint("TOPLEFT", self.hud, "TOP", 0, 0)
        part:SetAlpha(1)
        part.mark:Hide()
        part:Show()
        for i, item in ipairs(free) do
            local place = item.place or {}
            local size = place.size or (string.sub(item.itemID, 1, 5) == "tile:" and sizes.tiles or sizes.main)
            local b = nextIcon(self, part)
            if self.onPart then b:EnableMouse(true) end
            paintIcon(b, item, size, self:Look("free", item, i, #free))
            if view.selected == "free" and not view.arrange then
                local r, g, bl = C.Accent()
                b.border:SetColor(r, g, bl, 1)
            end
            apart[#apart + 1] = { x = (place.x or 0) - size / 2, y = (place.y or 0) + size / 2, w = size, h = size,
                place = function(px, py)
                    b:ClearAllPoints()
                    b:SetPoint("TOPLEFT", self.hud, "TOP", px, py)
                    self:Grow(px, py, size, size, "free")
                end }
        end
    end
    local zoom = view.zoom or self.zoom
    self.shortened = self:Spread(self:Sort(apart), zoom)

    -- Scale: everything drawn fits, and never larger than the zoom.
    local scale = self:Fit(self.box, zoom)
    local box, hud = self.box, self.hud
    box.right = math.max(-box.left, box.right)
    box.left = -box.right
    local x, y = 0, (box.top + box.bottom) / 2
    if (view.magnify or 1) > 1 then
        local at, under, look = view.selected and self.places[view.selected], self.under, self.look
        local close = scale * view.magnify
        local wantX, wantY = x, y
        if under then
            -- The wheel: what is under the cursor stays under it.
            wantX, wantY = under.x - under.dx / close, under.y - under.dy / close
        elseif look then
            wantX, wantY = look.x, look.y
        elseif at then
            wantX, wantY = (at.left + at.right) / 2, (at.top + at.bottom) / 2
        end
        -- Never past what is seen without zoom.
        local function within(middle, want, room)
            local reach = room / 2 * (1 / scale - 1 / close)
            return math.max(middle - reach, math.min(middle + reach, want))
        end
        x, y = within(x, wantX, self.width), within(y, wantY, self.height)
        if under or look then self.look = { x = x, y = y } end
        scale = close
    else
        self.look = nil
    end
    self.under = nil
    self.seen = { x = x, y = y, scale = scale }
    hud:SetScale(scale)
    hud:ClearAllPoints()
    hud:SetPoint("TOP", self.canvas, "CENTER", -x, -y)
    hud:SetAlpha(view.opacity or 1)
end

-- options: zoom (largest scale), onPart(key), onHover(key or nil),
-- onIcon(key, item), onWheel(delta).
function Preview.New(parent, width, height, options)
    local self = { parts = {}, width = width, height = height, zoom = 1.3 }
    for k, v in pairs(PreviewMixin) do self[k] = v end
    for k, v in pairs(options or {}) do self[k] = v end
    -- A scroll frame: what goes past its edges is neither drawn nor clickable.
    local frame = CreateFrame("ScrollFrame", nil, parent)
    frame:SetSize(width, height)
    self.frame = frame
    local canvas = CreateFrame("Frame", nil, frame)
    canvas:SetSize(width, height)
    frame:SetScrollChild(canvas)
    self.canvas = canvas
    if self.onWheel then
        frame:EnableMouseWheel(true)
        frame:SetScript("OnMouseWheel", function(_, delta)
            self:AimAtCursor()
            self.onWheel(delta)
        end)
    end
    local hud = CreateFrame("Frame", nil, canvas)
    hud:SetSize(1, 1)
    self.hud = hud
    return self
end
