-- Durandal: live state that the game lets an addon read, plus a record of the
-- player's own casts. The target and the spell ids of the player's casts are
-- readable in combat on Forever; mana and auras are not. The cast record feeds
-- a timer model used for the active Seal, for the alert rules, and for every
-- effect when the game's own aura display is unavailable.
local _, ns = ...

local Call, Num, Bool, IsSecret = ns.Call, ns.Num, ns.Bool, ns.IsSecret
local GetTime = GetTime

local state = {
    combat = false,
    hasTarget = false,
    hostile = false,
    mounted = false,
    targetCasting = false,
    castProtected = nil, -- the target's cast cannot be interrupted (maybe a secret)
}
ns.state = state

---------------------------------------------------------------------------
-- Target, mount
---------------------------------------------------------------------------
local function updateTarget()
    local exists = Bool(Call(UnitExists, "target")) == true
    local hostile = false
    if exists then
        local dead = Bool(Call(UnitIsDeadOrGhost, "target")) == true
        hostile = (Bool(Call(UnitCanAttack, "player", "target")) == true) and not dead
    end
    if exists ~= state.hasTarget or hostile ~= state.hostile then
        state.hasTarget = exists
        state.hostile = hostile
        ns.Fire("TARGET_STATE", exists, hostile)
    end
end

local function updateMounted()
    local mounted = (IsMounted and Bool(Call(IsMounted)) == true) or false
    if mounted ~= state.mounted then
        state.mounted = mounted
        ns.Fire("VISIBILITY")
    end
end

-- Readable GUID of the target, or nil (hidden inside instances).
function ns.TargetGUID()
    local guid = Call(UnitGUID, "target")
    if IsSecret(guid) then return nil end
    return guid
end

---------------------------------------------------------------------------
-- Timer model: timers[key] = { start, dur, guid } from the player's casts.
---------------------------------------------------------------------------
local timers = {}
ns.timers = timers

local function startTimer(key, duration)
    local def = ns.AURAS[key]
    local guid = nil
    if def and def.unit == "target" then guid = ns.TargetGUID() or false end
    timers[key] = { start = GetTime(), dur = duration, guid = guid }
    ns.Fire("TIMER", key)
end

local function clearTimer(key)
    if timers[key] then
        timers[key] = nil
        ns.Fire("TIMER", key)
    end
end
ns.ClearTimer = clearTimer

-- Remaining seconds of a modelled aura on the current target / the player.
-- Returns remaining, start, duration (0 when not running).
function ns.TimerLeft(key)
    local t = timers[key]
    if not t then return 0 end
    local left = t.start + t.dur - GetTime()
    if left <= 0 then
        timers[key] = nil
        return 0
    end
    if t.guid ~= nil then
        -- A target aura: only for the unit it was cast on.
        local guid = ns.TargetGUID()
        if t.guid == false then
            if t.stale then return 0 end       -- unknown unit and the target changed since
        elseif guid ~= t.guid then
            return 0
        end
    end
    return left, t.start, t.dur
end

local function onCast(key)
    local T = ns.talents
    for auraKey, def in pairs(ns.AURAS) do
        if def.cast == key and def.dur and (not def.talent or (T[def.talent] or 0) > 0) then
            local duration = def.dur
            if type(duration) == "function" then duration = duration(T) end
            if duration then startTimer(auraKey, duration) elseif def.unit == "target" then clearTimer(auraKey) end
        end
    end
end

---------------------------------------------------------------------------
-- Forbearance on the player: counted from the casts that leave it, and
-- corrected whenever the game shows it. In a fight the one left by another
-- paladin's Blessing of Protection is not known.
---------------------------------------------------------------------------
local sent = {}                    -- the last spell sent, and the name of who it is for

-- Would a spell for an ally go to the player: no ally as target (nobody, an
-- enemy, its corpse), or the player there. nil when the game hides it.
local function goesToPlayer()
    if not state.hasTarget or Bool(Call(UnitCanAssist, "player", "target")) == false then return true end
    return Bool(Call(UnitIsUnit, "target", "player"))
end

-- Is it this unit that a sent spell names? Characters have a surname on
-- Forever: "First Last" in the event, two values from UnitName.
local function named(name, unit)
    local first, last = Call(UnitName, unit)
    first, last = ns.Plain(first), ns.Plain(last)
    if type(first) ~= "string" or first == "" then return false end
    if name == first then return true end
    local rest = name:sub(1, #first) == first and name:sub(#first + 1):match("^[ %-](.+)$")
    return rest ~= nil and rest ~= false and (type(last) ~= "string" or last == "" or rest == last)
end
local function namesAlly(name)
    if state.hasTarget and Bool(Call(UnitCanAssist, "player", "target")) and Bool(Call(UnitIsUnit, "target", "player")) == false
        and named(name, "target") then return true end
    for i = 1, 4 do if named(name, "party" .. i) then return true end end
    for i = 1, Bool(Call(IsInRaid)) and 40 or 0 do
        if named(name, "raid" .. i) and Bool(Call(UnitIsUnit, "raid" .. i, "player")) == false then return true end
    end
    return false
end

-- Who the last spell for an ally went to, for /durandal diag: never a name.
local last = "none yet"
local function leaveForbearance(key, id)
    local on = ns.FORBEARANCE.spells[key]
    if not on then return end
    if on == "ally" then
        -- The game names who receives the spell: the paladin unless it is
        -- someone else of the group (with an enemy as target, that may be the
        -- name given). Hidden, the target tells.
        local name = sent.id == id and sent.name
        local mine
        if name then mine = named(name, "player") or not namesAlly(name) else mine = goesToPlayer() end
        last = (mine and "on me" or "on an ally") .. (name and "" or ", no name given")
        if not mine then return end
    end
    startTimer("forbearance", ns.FORBEARANCE.time(ns.talents))
end

local function readForbearance()
    local get = C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID
    if not get then return end
    local aura = Call(get, ns.FORBEARANCE.id)
    if IsSecret(aura) then return end
    local ends, duration
    if type(aura) == "table" then ends, duration = Num(aura.expirationTime), Num(aura.duration) end
    local t = timers.forbearance
    if ends and duration and duration > 0 then
        if not t or math.abs(t.start + t.dur - ends) > 0.3 then timers.forbearance = { start = ends - duration, dur = duration } end
    elseif aura == nil and t and not ns.Restriction() and GetTime() - t.start > 1 then
        clearTimer("forbearance")            -- the effect comes a moment after the cast
    end
end

ns.Listen("DIAG", function()
    ns.Print("Forbearance: " .. (ns.db.forbearance and "shown" or "off") .. "  " .. math.floor(ns.TimerLeft("forbearance")) .. " s left  last Blessing of Protection: " .. last)
end)

-- Forbearance on this spell: seconds left, start, duration (0 when it can be cast).
function ns.ForbearanceLeft(key)
    local on = ns.FORBEARANCE.spells[key]
    if not on or (on == "ally" and goesToPlayer() ~= true) then return 0 end
    return ns.TimerLeft("forbearance")
end

---------------------------------------------------------------------------
-- The player's own effects on someone: { [spell key] = seconds left, or true
-- without an end }, or false when the game hides them. An effect from another
-- paladin is not one: the game then names another caster, or none at all.
---------------------------------------------------------------------------
local MAX_EFFECTS = 40
function ns.MyEffects(unit)
    local get = C_UnitAuras and C_UnitAuras.GetBuffDataByIndex
    if not get or ns.Restriction() then return false end
    local out = {}
    for i = 1, MAX_EFFECTS do
        local aura = Call(get, unit, i)
        if IsSecret(aura) then return false end
        if type(aura) ~= "table" then break end
        local id = Num(aura.spellId)
        if not id or IsSecret(aura.sourceUnit) then return false end
        local key = ns.SpellKey(id)
        if key and aura.sourceUnit == "player" then
            local ends = Num(aura.expirationTime)
            out[key] = (not ends or ends <= 0) and true or math.max(0, ends - GetTime())
        end
    end
    return out
end

-- Who a heal goes to: the target when it is an ally, else the player. nil when
-- the game hides it (inside instances).
local function healed()
    if not state.hasTarget or state.hostile then return "player" end
    return ns.TargetGUID()
end

-- Light's Vigil: used up by Holy Shock on the ally who has it. Divine Favor:
-- by the next Holy Light, Flash of Light or Holy Shock.
local vigilOn
local FAVORED = { holyLight = true, flashOfLight = true, holyShock = true }
local WITHOUT = 8                 -- Judgements in a row that left nothing: the tile goes away
local plain = 0
ns.Listen("CAST", function(key)
    if key == "lightsVigil" then
        vigilOn = healed()
    elseif key == "holyShock" and not state.hostile then
        local on = healed()
        if on == nil or vigilOn == nil or on == vigilOn then clearTimer("vigil") end
    elseif key == "judgement" and ns.seal then
        -- Does this player judge with a Seal that leaves something?
        if type(ns.db.prepMemory) ~= "table" then ns.db.prepMemory = {} end
        local memory, before = ns.db.prepMemory, ns.db.prepMemory.judges
        if ns.LASTING_JUDGEMENT[ns.seal.key] then memory.judges, plain = true, 0 else plain = plain + 1 end
        if plain >= WITHOUT then memory.judges = nil end
        if memory.judges ~= before then ns.QueueLoadoutCheck() end
    end
    if FAVORED[key] then clearTimer("divineFavor") end
end)

---------------------------------------------------------------------------
-- The active Seal. Judgement leaves it in place on Forever; another Seal, its
-- end or death takes it off. In combat it is known from the player's casts;
-- out of combat the game shows the buff itself, which corrects the record.
-- Judgement asks for a Seal: whether it can be cast, which is never hidden,
-- tells at any time that there is one.
-- ns.seal = { key, start, dur, unsure = its time left is not known } or nil.
---------------------------------------------------------------------------
local SETTLE = 1                   -- seconds: the effect comes a moment after the cast, and goes a moment after its end
local sealCast, lastSeal, sinceOver = -SETTLE, nil, nil

-- true: there is a Seal. false: there is none. nil: cannot tell.
local function sealUp()
    local id = ns.KnownSpell("judgement")
    if not (id and C_Spell and C_Spell.IsSpellUsable) then return nil end
    local usable, noPower = Call(C_Spell.IsSpellUsable, id)
    usable, noPower = Bool(usable), Bool(noPower)
    if usable then return true end
    if usable == false and noPower == false then return false end
    return nil
end
ns.SealUp = sealUp

local function setSeal(key, start, duration, unsure)
    local before = ns.seal
    if not key then
        if before then ns.seal = nil ns.Fire("SEAL") end
        return
    end
    if before and before.key == key and math.abs(before.start - start) < 0.5 and not before.unsure then return end
    ns.seal = { key = key, start = start, dur = duration, unsure = unsure }
    if not unsure then
        lastSeal = ns.seal
        if type(ns.db.prepMemory) ~= "table" then ns.db.prepMemory = {} end
        ns.db.prepMemory.seal = key               -- for a /reload in the middle of a fight
    end
    ns.Fire("SEAL")
end

-- In a fight: a Seal taken for gone while Judgement can still be cast is back,
-- with its time left if that was known.
local function recoverSeal()
    local up = sealUp()
    if ns.seal then
        if ns.seal.unsure and up == false then setSeal(nil) end
        return
    end
    local key = lastSeal and lastSeal.key or type(ns.db.prepMemory) == "table" and ns.db.prepMemory.seal
    if not up or not ns.SPELLS[key or ""] then sinceOver = nil return end
    if lastSeal and lastSeal.start + lastSeal.dur > GetTime() then
        setSeal(lastSeal.key, lastSeal.start, lastSeal.dur)
        return
    end
    sinceOver = sinceOver or GetTime()
    if GetTime() - sinceOver >= SETTLE then
        sinceOver = nil
        setSeal(key, GetTime(), ns.SEAL_TIME, true)
    end
end

local function readSeal()
    if ns.testing then return end
    if ns.Restriction() then return recoverSeal() end
    local get = C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID
    if not get or GetTime() - sealCast < SETTLE then return end
    for _, key in ipairs(ns.SEAL_ORDER) do
        for _, id in ipairs(ns.AuraIDs(key)) do
            local aura = Call(get, id)
            if type(aura) == "table" then
                local ends, duration = Num(aura.expirationTime), Num(aura.duration)
                if ends and duration and duration > 0 then
                    setSeal(key, ends - duration, duration)
                else
                    setSeal(key, ns.seal and ns.seal.key == key and ns.seal.start or GetTime(), ns.SEAL_TIME)
                end
                return
            end
        end
    end
    if ns.seal and not ns.seal.unsure and sealUp() then return end        -- not shown for a moment
    setSeal(nil)
end
ns.ReadSeal = readSeal

-- Seconds left, start, duration (0 without a Seal). A fourth value, true: there
-- is one, but its time left is not known.
function ns.SealLeft()
    local seal = ns.seal
    if not seal then return 0 end
    if seal.unsure then return ns.SEAL_TIME, GetTime(), ns.SEAL_TIME, true end
    local left = seal.start + seal.dur - GetTime()
    if left <= 0 then
        setSeal(nil)
        return 0
    end
    return left, seal.start, seal.dur
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
ns.Listen("INIT", function()
    ns.OnUnit("UNIT_SPELLCAST_SENT", "player", function(_, name, _, spellID)
        name = ns.Plain(name)
        sent.id, sent.name = Num(spellID), type(name) == "string" and name ~= "" and name or nil
    end)
    ns.OnUnit("UNIT_SPELLCAST_SUCCEEDED", "player", function(_, _, spellID)
        local id = Num(spellID)
        if not id then return end
        local key = ns.SpellKey(id)
        ns.Fire("CAST_ANY", id)
        if key then
            local def = ns.SPELLS[key]
            if def and def.seal then
                sealCast = GetTime()
                setSeal(key, sealCast, ns.SEAL_TIME)
            end
            onCast(key)
            leaveForbearance(key, id)
            ns.Fire("CAST", key, id)
        end
    end)
    ns.OnUnit("UNIT_POWER_FREQUENT", "player", function() ns.Fire("POWER") end)
    ns.OnUnit("UNIT_POWER_UPDATE", "player", function() ns.Fire("POWER") end)
    ns.OnUnit("UNIT_MAXPOWER", "player", function() ns.Fire("MAXPOWER") end)
end)

ns.On("PLAYER_TARGET_CHANGED", function()
    -- Modelled target timers with an unreadable unit cannot follow a swap.
    for _, t in pairs(timers) do
        if t.guid == false then t.stale = true end
    end
    updateTarget()
    ns.Fire("TARGET")
end)
ns.On("PLAYER_DEAD", function()
    setSeal(nil)
    lastSeal = nil
    clearTimer("forbearance")
end)

ns.Listen("COMBAT", function(inCombat)
    state.combat = inCombat
    if not inCombat then
        -- Out of combat nothing of the model is needed: the game shows all.
        for key, t in pairs(timers) do
            if t.guid ~= nil then timers[key] = nil end
        end
    end
    ns.Fire("VISIBILITY")
end)

ns.Listen("REBUILD", function()
    state.combat = ns.InCombat() or (Bool(Call(UnitAffectingCombat, "player")) == true)
    updateTarget()
    updateMounted()
    readSeal()
end)

ns.Every(0.1, "state", function()
    updateTarget()
end)
ns.Every(0.5, "seal", function()
    readSeal()
    ns.SealLeft()                -- notices the end of one
end)
ns.Every(0.5, "forbearance", readForbearance)
ns.Every(0.5, "mounted", updateMounted)
