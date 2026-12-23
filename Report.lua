-- Durandal: a report to copy (/durandal report). What the game says of this
-- paladin: talents, spells, effects, weapon, and the casts recorded on
-- demand. It is how a spell that the addon does not know yet gets added.
-- Neither the character's name nor the realm is in it.
local _, ns = ...

local Call, Num, Bool = ns.Call, ns.Num, ns.Bool
local MAX_RECORDED = 150

ns.recording = false
local recorded, began = {}, 0

local function add(text)
    if #recorded < MAX_RECORDED then recorded[#recorded + 1] = ("%.1f %s"):format(GetTime() - began, text) end
end

local function effects(unit, read)
    local out = {}
    local get = C_UnitAuras and C_UnitAuras[read]
    if not get then return out end
    for i = 1, 40 do
        local aura = Call(get, unit, i)
        if type(aura) ~= "table" then break end
        local id, name = Num(aura.spellId), ns.Plain(aura.name)
        if id then
            out[#out + 1] = { id = id, text = string.format("%d %s  %ss x%s %s", id, tostring(name), tostring(Num(aura.duration) or "?"),
                tostring(Num(aura.applications) or "?"), ns.Plain(aura.sourceUnit) == "player" and "mine" or "") }
        end
    end
    return out
end

local before = {}
function ns.RecordCasts(on)
    ns.recording = on and true or false
    if on then
        recorded, began, before = {}, GetTime(), {}
        for _, aura in ipairs(effects("player", "GetBuffDataByIndex")) do before[aura.id] = true end
    end
end
ns.Listen("CAST_ANY", function(id)
    if ns.recording then add("cast " .. id .. " " .. tostring(ns.SpellName(id)) .. (ns.SpellKey(id) and " [" .. ns.SpellKey(id) .. "]" or " [?]")) end
end)
-- Effects that appear, whenever the game lets them be read.
ns.Every(0.5, "record", function()
    if not ns.recording or ns.Restriction() then return end
    for label, list in pairs({ gained = effects("player", "GetBuffDataByIndex"), target = effects("target", "GetDebuffDataByIndex") }) do
        for _, aura in ipairs(list) do
            if not before[aura.id] then
                before[aura.id] = true
                add(label .. " " .. aura.text)
            end
        end
    end
end)

function ns.Report()
    if ns.notPaladin or not ns.build then return "" end
    local lines = {}
    local function put(text) lines[#lines + 1] = text end
    local T = ns.treePoints
    put("Durandal " .. ns.version .. "  interface " .. tostring(select(4, GetBuildInfo())) .. " build " .. tostring((select(2, GetBuildInfo())))
        .. "  " .. tostring(GetLocale()) .. "  level " .. tostring(Num(Call(UnitLevel, "player"))))
    put("build: " .. ns.build.key .. "  points: " .. T.holy .. "/" .. T.protection .. "/" .. T.retribution .. "  exact: " .. tostring(ns.talentsExact)
        .. "  shield: " .. tostring(ns.shield) .. "  auras: " .. tostring(ns.auraPath))

    put("")
    put("TALENTS")
    local talentKey = {}
    for key, id in pairs(ns.TALENTS) do talentKey[id] = key end
    local taken = {}
    for id, rank in pairs(ns.traits or {}) do if rank > 0 then taken[#taken + 1] = id end end
    table.sort(taken)
    for _, id in ipairs(taken) do put(string.format("%d %s x%d [%s]", id, tostring(ns.SpellName(id)), ns.traits[id], talentKey[id] or "?")) end

    put("")
    put("SPELLS")
    for _, item in ipairs(ns.book) do
        put(string.format("%d %s %s%s [%s]", item.id, item.name, tostring(item.rank or ""), item.passive and " passive" or "", ns.SpellKey(item.id) or "?"))
    end
    local absent = {}
    for key in pairs(ns.SPELLS) do if not ns.known[key] then absent[#absent + 1] = key end end
    table.sort(absent)
    put("not known: " .. table.concat(absent, " "))

    put("")
    put("EFFECTS ON ME")
    for _, aura in ipairs(effects("player", "GetBuffDataByIndex")) do put(aura.text) end
    for _, aura in ipairs(effects("player", "GetDebuffDataByIndex")) do put("harmful " .. aura.text) end
    put("EFFECTS ON THE TARGET")
    for _, aura in ipairs(effects("target", "GetDebuffDataByIndex")) do put(aura.text) end

    put("")
    local mana = ns.modules.mana
    put("mana " .. tostring(mana.max) .. "  attack cost " .. tostring(mana.cost) .. "  reserve " .. tostring(mana.reserve))
    put("weapon type " .. tostring(ns.WeaponType()) .. "  " .. ns.WeaponReport())
    -- What is in the bags that can be used: an oil missing from the list shows here.
    local bags, useful = C_Container, {}
    for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4 do
        for slot = 1, bags and Num(Call(bags.GetContainerNumSlots, bag)) or 0 do
            local id = Num(Call(bags.GetContainerItemID, bag, slot))
            if id and ns.ItemSpell(id) then useful[id] = true end
        end
    end
    local items = {}
    for id in pairs(useful) do items[#items + 1] = id .. " " .. ns.trinkets.Name(id) end
    table.sort(items)
    put("usable items: " .. table.concat(items, ", "))
    if #recorded > 0 then
        put("")
        put("RECORDED")
        for _, text in ipairs(recorded) do put(text) end
    end
    local broken = {}
    for tag, err in pairs(ns.errors) do broken[#broken + 1] = "ERROR " .. tag .. ": " .. err end
    table.sort(broken)
    for _, text in ipairs(broken) do put(text) end
    return table.concat(lines, "\n")
end
