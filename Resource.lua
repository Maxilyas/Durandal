-- Durandal: the active Seal and the mana bar.
--
-- Mana is secret in combat: the raw value goes straight to the status bar and
-- to the text (both accept secrets), and the "low on mana" glow gets its
-- opacity from the game through a step curve, never from a comparison made
-- here. The Seal is known from the player's own casts (State.lua).
local _, ns = ...

local UI = ns.UI
local Call, Num, IsSecret = ns.Call, ns.Num, ns.IsSecret
local MANA = (Enum and Enum.PowerType and Enum.PowerType.Mana) or 0

---------------------------------------------------------------------------
-- Mana
---------------------------------------------------------------------------
local mana = { key = "mana" }
ns.modules.mana = mana

-- 1 below the threshold, 0 above.
local lowCurve, lowCurveAt
local function getLowCurve(threshold)
    if lowCurve and lowCurveAt == threshold then return lowCurve end
    lowCurve, lowCurveAt = nil, threshold
    if not (C_CurveUtil and C_CurveUtil.CreateCurve and UnitPowerPercent) then return nil end
    local ok, curve = pcall(C_CurveUtil.CreateCurve)
    if not ok or not curve then return nil end
    local built = pcall(function()
        if Enum and Enum.LuaCurveType and Enum.LuaCurveType.Step ~= nil then
            curve:SetType(Enum.LuaCurveType.Step)
        end
        curve:AddPoint(0, 1)
        curve:AddPoint(threshold, 0)
        curve:AddPoint(1, 0)
    end)
    if built then lowCurve = curve end
    return lowCurve
end

-- Opacity of the light at the tip of the bar: none when the bar is empty or
-- full, where it would stay stuck on the edge. Mana is secret in combat, so
-- the game does the comparison here too.
local tipCurve
local function getTipCurve()
    if tipCurve ~= nil then return tipCurve or nil end
    tipCurve = false
    if not (C_CurveUtil and C_CurveUtil.CreateCurve and UnitPowerPercent) then return nil end
    local ok, curve = pcall(C_CurveUtil.CreateCurve)
    if not ok or not curve then return nil end
    local built = pcall(function()
        if Enum and Enum.LuaCurveType and Enum.LuaCurveType.Step ~= nil then
            curve:SetType(Enum.LuaCurveType.Step)
        end
        curve:AddPoint(0, 0)
        curve:AddPoint(0.01, 1)
        curve:AddPoint(0.99, 1)
        curve:AddPoint(1, 0)
    end)
    if built then tipCurve = curve end
    return tipCurve or nil
end

local function updateTip(f, current, maxPower)
    local mount = f.spark.mount
    local curve = getTipCurve()
    if curve then
        local ok, alpha = pcall(UnitPowerPercent, "player", MANA, false, curve)
        if ok and ns.Present(alpha) and pcall(mount.SetAlpha, mount, alpha) then return end
    end
    local c, m = Num(current), Num(maxPower)
    mount:SetAlpha((c and m and c > 0 and c < m) and 1 or 0)
end

-- What the game says a spell costs, by id. Hidden in combat: every rank of
-- the spellbook is read beforehand (healers also cast the lower ones).
local costByID = {}
local function readCost(id)
    local getCost = C_Spell and C_Spell.GetSpellPowerCost
    if not (id and getCost) then return nil end
    local costs = Call(getCost, id)
    if type(costs) ~= "table" then return nil end
    for _, entry in ipairs(costs) do
        if type(entry) == "table" then
            local kind, cost = Num(entry.type), Num(entry.cost)
            if cost and cost > 0 and (kind == nil or kind == MANA) then
                costByID[id] = cost
                return cost
            end
        end
    end
    return nil
end
local function costOf(id) return readCost(id) or costByID[id] end
local function spellCost(key) return costOf(key and ns.KnownSpell(key)) end

local function placeTick(tick, cost, maxPower, innerWidth)
    if not cost or not maxPower or maxPower <= 0 or cost >= maxPower then
        tick:Hide()
        return
    end
    tick:ClearAllPoints()
    tick:SetPoint("TOP", mana.frame, "TOPLEFT", 1 + innerWidth * cost / maxPower, -1)
    tick:SetPoint("BOTTOM", mana.frame, "BOTTOMLEFT", 1 + innerWidth * cost / maxPower, 1)
    tick:Show()
end

-- Opacity (maybe a secret from the game) of the whole halo. It is set on the
-- frame that holds the halo, because a gradient texture ignores its own
-- SetAlpha, and nothing is animated above that frame: an animation playing on
-- a parent wipes a hidden alpha on its next frame. So the halo is steady.
local function setLowAlpha(f, alpha)
    return (pcall(f.lowFrame.SetAlpha, f.lowFrame, alpha))
end

local function lowGlowWanted(inCombat)
    if inCombat == nil then inCombat = ns.state.combat end
    return (mana.enabled and mana.lowGlow and inCombat) and true or false
end

local function gateLowGlow(inCombat)
    local f = mana.frame
    if not f then return end
    if lowGlowWanted(inCombat) then
        f.lowFrame:Show()
    else
        f.lowFrame:Hide()
        setLowAlpha(f, 0)
    end
end

local function updateMana()
    local f = mana.frame
    if not f or not mana.enabled then return end
    local current = UnitPower("player", MANA)
    local maxPower = UnitPowerMax("player", MANA)
    -- Both calls accept secrets; no arithmetic is done on them here.
    pcall(f.bar.SetMinMaxValues, f.bar, 0, maxPower)
    pcall(f.bar.SetValue, f.bar, current)
    if mana.showText then pcall(f.text.SetFormattedText, f.text, "%d", current) end
    updateTip(f, current, maxPower)
    if lowGlowWanted() then
        local threshold = ns.db.lowMana or 0.2
        local curve = getLowCurve(threshold)
        local done = false
        if curve then
            local ok, alpha = pcall(UnitPowerPercent, "player", MANA, false, curve)
            if ok and ns.Present(alpha) then done = setLowAlpha(f, alpha) end
        end
        if not done then
            local c, m = Num(current), Num(maxPower)
            setLowAlpha(f, (c and m and m > 0 and c / m < threshold) and 1 or 0)
        end
    end
end

ns.Listen("INIT", function()
    local f = UI.Bar(ns.root)
    mana.frame = f
    f.spark = UI.Spark(f, 26)

    local text = UI.Text(f.over, 12)
    text:SetPoint("CENTER", f, "CENTER", 0, 0)
    f.text = text

    -- Marks: what the main attack costs, and the mana kept for healing.
    f.costTick = f.over:CreateTexture(nil, "OVERLAY", nil, 3)
    f.costTick:SetColorTexture(1, 1, 1, 0.55)
    f.costTick:SetWidth(1)
    f.reserveTick = f.over:CreateTexture(nil, "OVERLAY", nil, 3)
    f.reserveTick:SetColorTexture(1, 0.82, 0.25, 0.85)
    f.reserveTick:SetWidth(1)

    -- The spell being cast: the end of the bar that it will take, up to a
    -- line where the mana will stand, and the number. Hung on the end of the
    -- fill, whose place the game keeps to itself in combat, and cut at the
    -- edges of the bar.
    local window = CreateFrame("Frame", nil, f)
    window:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
    window:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -1, 1)
    window:SetFrameLevel(f.bar:GetFrameLevel() + 1)
    ns.Method(window, "SetClipsChildren", true)
    f.spend = window:CreateTexture(nil, "ARTWORK", nil, 2)
    f.spend:SetColorTexture(0.03, 0.04, 0.09, 0.62)
    f.landing = window:CreateTexture(nil, "ARTWORK", nil, 3)
    f.landing:SetColorTexture(1, 1, 1, 0.95)
    f.landing:SetWidth(1.5)
    f.spendText = UI.Text(f.over, 10)
    f.spendText:SetPoint("RIGHT", f, "RIGHT", -4, 0)
    f.spendText:SetTextColor(1, 0.62, 0.40)
    window:Hide()
    f.spendWindow = window

    -- The five-second rule: mana comes back in full only 5 seconds after the
    -- last spell that cost some. A thin line at the bottom fills up meanwhile.
    f.rule = f.over:CreateTexture(nil, "OVERLAY", nil, 4)
    f.rule:SetColorTexture(0.62, 0.86, 1, 0.95)
    f.rule:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 1, 1)
    f.rule:SetHeight(2)
    f.rule:Hide()

    local low = CreateFrame("Frame", nil, f)
    low:SetAllPoints(f)
    low:SetFrameLevel(f:GetFrameLevel() + 6)
    low:SetAlpha(0)
    f.lowHalo = UI.Halo(low, f)
    f.lowHalo:Paint(1, 0.20, 0.14)
    f.lowFrame = low
    low:Hide()
    ns.Listen("COMBAT", gateLowGlow)

    ns.OnUnit("UNIT_SPELLCAST_START", "player", function(_, _, spellID) mana:Spend(Num(spellID)) end)
    for _, event in ipairs({ "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED" }) do
        ns.OnUnit(event, "player", function(_, _, spellID)
            -- Another spell failing during this one changes nothing.
            if mana.casting and (Num(spellID) == nil or Num(spellID) == mana.casting) then mana:Spend(nil) end
        end)
    end
    ns.Listen("CAST_ANY", function(id)
        if costOf(id) then mana.spentAt = GetTime() end
    end)
    ns.EachFrame("fiveSeconds", function() mana:Rule() end)
    ns.Listen("POWER", updateMana)
    ns.Listen("MAXPOWER", function() ns.QueueLoadoutCheck() updateMana() end)
    ns.Every(0.1, "mana", updateMana)
end)

-- The spell being cast (nil: none).
function mana:Spend(id)
    local f = self.frame
    local cost = id and costOf(id)
    local maxPower = Num(UnitPowerMax("player", MANA)) or self.max
    if not (self.enabled and ns.db.manaCast and cost and maxPower and maxPower > 0) then
        self.casting = nil
        self:Clear(false)
        f.spendWindow:Hide()
        f.spendText:SetText("")
        return
    end
    self.casting = id
    local fill = f.bar:GetStatusBarTexture()
    local width = math.max(1, (self.innerWidth or 1) * math.min(1, cost / maxPower))
    f.spend:ClearAllPoints()
    f.spend:SetPoint("TOPRIGHT", fill, "TOPRIGHT", 0, 0)
    f.spend:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT", 0, 0)
    f.spend:SetWidth(width)
    f.landing:ClearAllPoints()
    f.landing:SetPoint("TOPRIGHT", f.spend, "TOPLEFT", 0, 0)
    f.landing:SetPoint("BOTTOMRIGHT", f.spend, "BOTTOMLEFT", 0, 0)
    f.spendText:SetText("-" .. cost)
    f.spendWindow:Show()
    self:Clear(true)
end
-- Out of a fight the HUD is faded: this bar is fully readable during a cast,
-- unless the whole HUD is hidden.
function mana:Clear(on)
    on = on and ns.HudAlpha() > 0 or false
    if self.clear == on then return end
    self.clear = on
    ns.Method(self.frame, "SetIgnoreParentAlpha", on)
end
local RULE = 5
function mana:Rule()
    local f, at = self.frame, self.spentAt
    if not f or not at then return end
    local share = (GetTime() - at) / RULE
    if share >= 1 or not self.enabled or not ns.db.manaRule then
        f.rule:Hide()
        self.spentAt = nil
        return
    end
    f.rule:SetWidth(math.max(1, (self.innerWidth or 1) * share))
    f.rule:Show()
end

-- Read while the game lets it: at each layout.
local function readCosts()
    if ns.Restriction() then return end
    for _, item in ipairs(ns.book) do if not item.passive then readCost(item.id) end end
end

-- Called by the layout (out of combat). Returns the height taken.
function mana:Place(width)
    local db = ns.db
    local f = self.frame
    self.enabled = db.modules.mana
    if not self.enabled then
        f:Hide()
        return 0
    end
    local height = db.sizes.mana
    f:SetSize(width, height)
    f:Show()

    f:SetBarColor(UI.MANA[1], UI.MANA[2], UI.MANA[3])
    f.spark:SetHeight(height * 1.7)

    self.showText = db.manaText
    f.text:SetShown(self.showText)
    UI.SetFont(f.text, math.max(9, math.floor(height * 0.72)))

    self.lowGlow = db.manaLowGlow
    f.lowHalo:Layout(math.max(4, math.floor(9 * (db.glowSize or 1) + 0.5)), 1)
    gateLowGlow(ns.state.combat)

    self.innerWidth = width - 2
    self.shownCosts = nil
    readCosts()
    UI.SetFont(f.spendText, math.max(8, math.floor(height * 0.62)))
    self:Spend(self.casting)
    self:RefreshTicks()
    updateMana()
    return height
end

-- The mana worth keeping: ns.db.reserve casts of the healing spell of the build.
function mana:Reserve()
    local spell = ns.build and not ns.build.tank and ns.build.heal
    local cost, casts = spellCost(spell), ns.db.reserve or 0
    if not cost or casts <= 0 then return nil end
    return cost * casts, spell
end

function mana:HealCost() return spellCost(ns.build and ns.build.heal) end

function mana:RefreshTicks()
    local f = self.frame
    if not f or not self.enabled then return end
    local maxPower = Num(UnitPowerMax("player", MANA))
    if not maxPower or maxPower <= 0 then
        f.costTick:Hide()
        f.reserveTick:Hide()
        return
    end
    local cost = nil
    for _, key in ipairs(ns.db.manaCost and ns.build and ns.build.cost or {}) do
        local one = spellCost(key)
        if one then cost = (cost or 0) + one end
    end
    local reserve = self:Reserve()
    local signature = tostring(cost) .. "/" .. tostring(reserve) .. "/" .. tostring(maxPower)
    if signature == self.shownCosts then return end
    self.shownCosts = signature
    self.cost, self.reserve, self.max = cost, reserve, maxPower
    placeTick(f.costTick, cost, maxPower, self.innerWidth or 1)
    placeTick(f.reserveTick, reserve, maxPower, self.innerWidth or 1)
end
ns.Every(1, "costs", function() mana:RefreshTicks() end)

---------------------------------------------------------------------------
-- The active Seal: its icon, its name and the time left, in its own colour.
---------------------------------------------------------------------------
local seal = { key = "seal" }
ns.modules.seal = seal
local ENDING = 5              -- seconds: worth casting again

function ns.SealColor(key)
    local def = key and ns.SPELLS[key]
    local c = def and def.color
    if c then return c[1], c[2], c[3] end
    return UI.ThemeAccent()
end

-- "missing": in a fight without a Seal; "ending": about to run out.
function seal:Alert()
    local state, glow = ns.state, ns.db.glow
    if not self.enabled or not state.combat or ns.testing or not self.known then return nil end
    local left = ns.SealLeft()
    if left <= 0 then return glow.missing and not ns.SealUp() and "missing" or nil end
    if left <= ENDING then return glow.expiring and "ending" or nil end
    return nil
end

local function updateSeal()
    local f = seal.frame
    if not f or not seal.enabled then return end
    local left, _, duration, unsure = ns.SealLeft()
    local key = ns.seal and ns.seal.key
    if key ~= seal.shown then
        seal.shown = key
        local id = key and ns.KnownSpell(key)
        local texture = id and C_Spell and C_Spell.GetSpellTexture and Call(C_Spell.GetSpellTexture, id)
        if ns.Present(texture) then pcall(f.icon.SetTexture, f.icon, texture) end
        f.icon:SetShown(key ~= nil)
        f:SetBarColor(ns.SealColor(key))
        local name = id and C_Spell and C_Spell.GetSpellName and Call(C_Spell.GetSpellName, id)
        if ns.Present(name) then pcall(f.name.SetText, f.name, name) else f.name:SetText(ns.L.NO_SEAL) end
        f.name:SetTextColor(key and 1 or 0.62, key and 1 or 0.62, key and 1 or 0.62)
    end
    f.bar:SetMinMaxValues(0, duration or 1)
    f.bar:SetValue(left)
    if left > 0 and not unsure then
        f.time:SetFormattedText(left < 3 and "%.1f" or "%d", left < 3 and left or math.floor(left + 0.5))
    else
        f.time:SetText("")
    end
    local alert = seal:Alert()
    if alert ~= seal.alert then
        seal.alert = alert
        if alert == "missing" then f.halo:Paint(1, 0.20, 0.14) elseif alert then f.halo:Paint(1, 0.52, 0.10) end
        f.haloFrame:SetShown(alert ~= nil)
    end
end

ns.Listen("INIT", function()
    local f = UI.Bar(ns.root)
    seal.frame = f
    f.icon = f.over:CreateTexture(nil, "ARTWORK")
    f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f.icon:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
    f.icon:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 1, 1)
    f.icon:Hide()
    f.name = UI.Text(f.over, 10)
    f.name:SetJustifyH("LEFT")
    f.name:SetWordWrap(false)
    f.name:SetText(ns.L.NO_SEAL)
    f.time = UI.Text(f.over, 11)
    f.time:SetPoint("RIGHT", f, "RIGHT", -4, 0)
    local haloFrame = CreateFrame("Frame", nil, f)
    haloFrame:SetAllPoints(f)
    haloFrame:SetFrameLevel(f:GetFrameLevel() + 6)
    haloFrame:Hide()
    f.haloFrame = haloFrame
    f.halo = UI.Halo(haloFrame, f)
    ns.Listen("SEAL", updateSeal)
    ns.Listen("COMBAT", updateSeal)
    ns.Every(0.1, "sealBar", updateSeal)
end)

function seal:Place(width)
    local db = ns.db
    local f = self.frame
    self.enabled = db.modules.seal
    self.known = false
    for _, key in ipairs(ns.SEAL_ORDER) do if ns.KnownSpell(key) then self.known = true end end
    if not self.enabled then
        f:Hide()
        return 0
    end
    local height = db.sizes.seal
    f:SetSize(width, height)
    f:Show()
    f.icon:SetWidth(height - 2)
    f.name:ClearAllPoints()
    f.name:SetPoint("LEFT", f, "LEFT", height + 4, 0)
    f.name:SetPoint("RIGHT", f, "RIGHT", -34, 0)
    UI.SetFont(f.name, math.max(8, math.floor(height * 0.62)))
    UI.SetFont(f.time, math.max(9, math.floor(height * 0.70)))
    f.halo:Layout(math.max(4, math.floor(9 * (db.glowSize or 1) + 0.5)), 1)
    self.shown = false
    updateSeal()
    return height
end

ns.Listen("TEST", function(on)
    if on then
        for _, key in ipairs(ns.SEAL_ORDER) do
            if ns.KnownSpell(key) then ns.seal = { key = key, start = GetTime() - 6, dur = ns.SEAL_TIME } break end
        end
    else
        ns.seal = nil
        ns.ReadSeal()
    end
    ns.Fire("SEAL")
end)
