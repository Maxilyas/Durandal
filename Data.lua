-- Durandal: paladin data for WoW Forever (1.60.x).
-- Spell ids (every rank), talents, effects and builds. Ids, cooldowns and
-- durations come from the client's own tables (build 1.60.1.71619).
local _, ns = ...

---------------------------------------------------------------------------
-- Talents: key -> the talent's spell id (one id for every rank).
---------------------------------------------------------------------------
ns.TALENTS = {
    -- Holy
    lightsVigil = 1310911, holyShock = 1311606, divineFavor = 20216, illumination = 20210, infusionOfLight = 426065,
    spiritualFocus = 20205, healingLight = 20237, reverence = 1310899,
    oathOfLight = 1328548, improvedSeals = 20224, holyConduit = 1237268, purifyingPower = 429144, boundlessLight = 1328550,
    holyPower = 5923, consecratedGround = 1310905,
    -- Protection
    shieldsworn = 1328544, holyShield = 20925, reckoning = 20177, redoubt = 20127, templarsBulwark = 1311015,
    swiftJudgement = 1310994, ironCreed = 1311034, sacredDuty = 1224697, improvedRighteousFury = 20468,
    -- Retribution
    unsealedWrath = 1310735, sealOfCommand = 20375, vengeance = 20049, sacredArbiter = 1311087, repentance = 20066,
    championOfTheLight = 1311084, sanctifiedJudgement = 1311074, improvedJudgement = 25956, turnEvil = 1328370,
    vindication = 9452, benediction = 20101, conviction = 20117,
}

-- Which tree a talent belongs to (for the points-per-tree estimate).
ns.TALENT_TREE = {}
for tree, list in pairs({
    holy = { "lightsVigil", "holyShock", "divineFavor", "illumination", "infusionOfLight", "oathOfLight", "improvedSeals",
        "spiritualFocus", "healingLight", "reverence", "holyConduit", "purifyingPower", "boundlessLight", "holyPower", "consecratedGround" },
    protection = { "shieldsworn", "holyShield", "reckoning", "redoubt", "templarsBulwark", "swiftJudgement", "ironCreed",
        "sacredDuty", "improvedRighteousFury" },
    retribution = { "unsealedWrath", "sealOfCommand", "vengeance", "sacredArbiter", "repentance", "championOfTheLight",
        "sanctifiedJudgement", "improvedJudgement", "turnEvil", "vindication", "benediction", "conviction" },
}) do
    for _, key in ipairs(list) do ns.TALENT_TREE[key] = tree end
end

---------------------------------------------------------------------------
-- Spells. ids: every rank, lowest first (a rank missing here is still found
-- by name in the spellbook). cd: base cooldown in seconds, used only when the
-- game hides the real one and gives no duration object.
-- row / order: where the icon goes ("none": never an icon). show: default
--   "known"  shown as soon as the spell is known
--   "off"    hidden unless the player ticks it
--   function(T, build) -> boolean
---------------------------------------------------------------------------
local S = {}
ns.SPELLS = S
local function spell(key, def)
    def.key = key
    S[key] = def
end

-- Rotation row
spell("holyShock", { ids = { 1311606, 20473, 20929, 20930 }, cd = 10, row = "main", order = 1, show = "known", range = true })
spell("judgement", { ids = { 20271 }, cd = 10, row = "main", order = 2, show = "known", range = true,
    cdMod = function(cd, T) return cd - (T.improvedJudgement or 0) end })
spell("holyStrike", { ids = { 679, 678, 1866, 680, 2495, 5569, 10332, 10333 }, cd = 10, row = "main", order = 3, show = "known", range = true,
    cdMod = function(cd, T) return cd - ((T.shieldsworn or 0) > 0 and 4 or 0) end })
spell("holyShield", { ids = { 20925, 20927, 20928, 1239570 }, cd = 10, row = "main", order = 4, show = "known" })
spell("lightsVigil", { ids = { 1310911, 1311590, 1311595 }, cd = 6, row = "main", order = 5, show = "known" })
spell("consecration", { ids = { 26573, 20116, 20922, 20923, 20924 }, cd = 8, row = "main", order = 6, show = "known" })
spell("hammerOfWrath", { ids = { 24275, 24274, 24239 }, cd = 6, row = "main", order = 7, show = "known", range = true })
spell("exorcism", { ids = { 879, 5614, 5615, 10312, 10313, 10314 }, cd = 15, row = "main", order = 8, show = "known", range = true })
spell("swiftJudgement", { ids = { 1310994 }, cd = 60, row = "main", order = 9, show = "known" })
spell("divineFavor", { ids = { 20216 }, cd = 120, row = "main", order = 10, show = "known" })
spell("holyWrath", { ids = { 2812, 10318 }, cd = 60, row = "main", order = 11, show = "off" })
spell("flashOfLight", { ids = { 19750, 19939, 19940, 19941, 19942, 19943 }, row = "main", order = 20, show = "off" })
spell("holyLight", { ids = { 635, 639, 647, 1026, 1042, 3472, 10328, 10329, 25292 }, row = "main", order = 21, show = "off" })

-- Seals: they have their own bar; an icon only if ticked.
spell("sealOfRighteousness", { ids = { 20154, 21084, 20287, 20288, 20289, 20290, 20291, 20292, 20293 }, row = "main", order = 30, show = "off",
    seal = true, color = { 1.00, 0.86, 0.42 } })
spell("sealOfCommand", { ids = { 20375, 20915, 20918, 20919, 20920 }, row = "main", order = 31, show = "off", seal = true, color = { 1.00, 0.48, 0.28 } })
spell("sealOfTheCrusader", { ids = { 21082, 20162, 20305, 20306, 20307, 20308 }, row = "main", order = 32, show = "off", seal = true, color = { 0.98, 0.62, 0.22 } })
spell("sealOfFury", { ids = { 1311649, 1311656, 20163, 20419, 20421, 20422, 20423 }, row = "main", order = 33, show = "off", seal = true, color = { 0.95, 0.30, 0.34 } })
spell("sealOfLight", { ids = { 20165, 20347, 20348, 20349 }, row = "main", order = 34, show = "off", seal = true, color = { 0.98, 0.95, 0.72 } })
spell("sealOfWisdom", { ids = { 20166, 20356, 20357 }, row = "main", order = 35, show = "off", seal = true, color = { 0.40, 0.66, 1.00 } })
spell("sealOfJustice", { ids = { 20164 }, row = "main", order = 36, show = "off", seal = true, color = { 0.74, 0.62, 1.00 } })

-- Utility row
spell("hammerOfJustice", { ids = { 853, 5588, 5589, 10308 }, cd = 60, row = "util", order = 1, show = "known", range = true })
spell("repentance", { ids = { 20066 }, cd = 60, row = "util", order = 2, show = "known", range = true })
spell("divineShield", { ids = { 642, 1020 }, cd = 300, row = "util", order = 3, show = "known" })
spell("divineProtection", { ids = { 498, 5573 }, cd = 300, row = "util", order = 4,
    show = function() return not ns.known.divineShield end })          -- they share their cooldown
spell("templarsBulwark", { ids = { 1311015 }, cd = 300, row = "util", order = 5, show = "known" })
spell("layOnHands", { ids = { 633, 2800, 10310 }, cd = 1200, row = "util", order = 6, show = "known" })
spell("blessingOfProtection", { ids = { 1022, 5599, 10278 }, cd = 300, row = "util", order = 7, show = "known" })
spell("blessingOfFreedom", { ids = { 1044 }, cd = 20, row = "util", order = 8, show = "known" })
spell("voiceOfTruth", { ids = { 1310897 }, cd = 180, row = "util", order = 9, show = "known" })
spell("blessingOfSacrifice", { ids = { 6940, 20729 }, row = "util", order = 10, show = "off" })
spell("cleanse", { ids = { 4987 }, row = "util", order = 11, show = "off" })
spell("oathOfLight", { ids = { 1328548 }, row = "util", order = 15, show = "off" })
spell("purify", { ids = { 1152 }, row = "util", order = 12, show = "off" })
spell("turnUndead", { ids = { 2878, 5627, 10326, 1328374, 1328373, 1328372 }, cd = 30, row = "util", order = 13, show = "off" })
spell("divineIntervention", { ids = { 19752 }, cd = 3600, row = "util", order = 14, show = "off" })

-- Racial abilities of the races that can be a paladin: Human, Dwarf, Undead.
spell("willToSurvive", { ids = { 1259718 }, cd = 180, row = "util", order = 20, show = "known", racial = true })
spell("stoneform", { ids = { 20594 }, cd = 180, row = "util", order = 21, show = "known", racial = true })
spell("willOfTheForsaken", { ids = { 7744 }, cd = 120, row = "util", order = 22, show = "known", racial = true })
spell("perception", { ids = { 20600 }, cd = 180, row = "util", order = 23, show = "off", racial = true })
spell("cannibalize", { ids = { 20577 }, cd = 120, row = "util", order = 24, show = "off", racial = true })

-- Before a fight (Reminders.lua). greater: the group version, same effect.
spell("blessingOfMight", { ids = { 19740, 19834, 19835, 19836, 19837, 19838, 25291 }, greater = { 25782, 25916 }, row = "none", show = "off" })
spell("blessingOfWisdom", { ids = { 19742, 19850, 19852, 19853, 19854, 25290 }, greater = { 25894, 25918 }, row = "none", show = "off" })
spell("blessingOfKings", { ids = { 20217 }, greater = { 25898 }, row = "none", show = "off" })
spell("devotionAura", { ids = { 465, 10290, 643, 10291, 1032, 10292, 10293 }, row = "none", show = "off" })
spell("retributionAura", { ids = { 7294, 10298, 10299, 10300, 10301 }, row = "none", show = "off" })
spell("concentrationAura", { ids = { 19746 }, row = "none", show = "off" })
spell("shadowResistanceAura", { ids = { 19876, 19895, 19896 }, row = "none", show = "off" })
spell("frostResistanceAura", { ids = { 19888, 19897, 19898 }, row = "none", show = "off" })
spell("fireResistanceAura", { ids = { 19891, 19899, 19900 }, row = "none", show = "off" })
spell("righteousFury", { ids = { 25780 }, row = "none", show = "off" })

ns.SEAL_ORDER = { "sealOfRighteousness", "sealOfCommand", "sealOfTheCrusader", "sealOfFury", "sealOfLight", "sealOfWisdom", "sealOfJustice" }
ns.SEAL_TIME = 30
ns.BLESSINGS = { "blessingOfMight", "blessingOfWisdom", "blessingOfKings" }
-- The blessing offered to an ally until the player gives another one.
ns.CLASS_BLESSING = { WARRIOR = "blessingOfMight", ROGUE = "blessingOfMight", HUNTER = "blessingOfMight", SHAMAN = "blessingOfWisdom",
    DRUID = "blessingOfWisdom", MAGE = "blessingOfWisdom", PRIEST = "blessingOfWisdom", WARLOCK = "blessingOfWisdom", PALADIN = "blessingOfWisdom" }
-- The lines of the blessings panel, all set the same way (ns.db.track[kind]):
-- "red" or "grey" when it is missing, "never" for no line. A new kind of line
-- goes here, in ns.defaults and in the texts. Blessings always have theirs:
-- cleansing stands on them.
ns.TRACK_ORDER = { "aura", "fury", "oath", "blessing" }
ns.TRACKED = { aura = { "red", "grey", "never" }, fury = { "red", "grey", "never" }, oath = { "red", "grey", "never" }, blessing = { "red", "grey" } }
ns.PALADIN_AURAS = { "devotionAura", "retributionAura", "concentrationAura", "shadowResistanceAura", "frostResistanceAura", "fireResistanceAura" }

-- Stops the target's cast (a stun).
ns.INTERRUPT = "hammerOfJustice"
-- Forbearance (its effect id): who has it cannot receive these spells, and each
-- of them leaves it. On the paladin, or for "ally" on who receives the spell.
ns.FORBEARANCE = { id = 25771,
    time = function(T) return 60 - 5 * (T.sacredDuty or 0) end,
    spells = { divineShield = "player", divineProtection = "player", templarsBulwark = "player", blessingOfProtection = "ally" } }
-- They taunt while Seal of Fury is up.
ns.TAUNTS = { judgement = true, swiftJudgement = true }
-- On-use trinkets: one icon per trinket slot, shown while the item worn
-- there has a "Use:" effect, whatever the item. Keyed by slot ("trinket13",
-- "trinket14") so a place chosen for it survives a trinket swap. They open
-- the items row.
ns.TRINKET_SLOTS = {
    { slot = 13, key = "trinket13", order = 1 },
    { slot = 14, key = "trinket14", order = 2 },
}

-- Consumables, in the items row after the trinkets: one icon per kind,
-- shown while one is in the bags, for the first of its list found there
-- (best first; battleground-only versions last). group: kinds that share
-- one cooldown (every potion shares the potion cooldown). label: text key
-- of the kinds that the options window always lists, carried or not; the
-- others show there with the item's own name while they are carried.
ns.CONSUMABLES = {
    { key = "manaPotion", order = 3, group = "potion", label = "MANA_POTION",
        ids = { 13444, 13443, 6149, 3827, 3385, 2455, 18841, 17351, 17352 } },
    { key = "healingPotion", order = 4, group = "potion", label = "HEALING_POTION",
        ids = { 13446, 3928, 1710, 929, 858, 118, 18839, 17348, 17349 } },
    { key = "rune", order = 5, group = "rune", label = "RUNE", ids = { 20520, 12662 } },
    { key = "healthstone", order = 6, group = "healthstone", label = "HEALTHSTONE",
        ids = { 19013, 19012, 9421, 19011, 19010, 5510, 19009, 19008, 5509, 19007, 19006, 5511, 19005, 19004, 5512 } },
    { key = "bandage", order = 7, group = "bandage", label = "BANDAGE",
        ids = { 14530, 14529, 8545, 8544, 6451, 6450, 3531, 3530, 2581, 1251, 19307, 19066, 19067, 19068 } },
    { key = "freeAction", order = 8, group = "potion", ids = { 5634 } },
    { key = "invulnerability", order = 9, group = "potion", ids = { 3387 } },
    { key = "restorative", order = 10, group = "potion", ids = { 9030 } },
}

---------------------------------------------------------------------------
-- What goes on the weapon: oils, sharpening stones, weightstones. enchant:
-- the enchantment left on the weapon. The first one carried that fits is
-- offered until the player has used another one.
---------------------------------------------------------------------------
local EDGED = { [0] = true, [1] = true, [6] = true, [7] = true, [8] = true, [15] = true }      -- axes, polearms, swords, daggers
local BLUNT = { [4] = true, [5] = true, [10] = true, [13] = true }                             -- maces, staves, fist weapons
ns.OILS = {
    { item = 20749, enchant = 2628 }, { item = 20748, enchant = 2629 },                                  -- Brilliant Wizard, Brilliant Mana
    { item = 20750, enchant = 2627 }, { item = 20746, enchant = 2626 }, { item = 287979, enchant = 2626 }, -- Wizard, Lesser Wizard
    { item = 20747, enchant = 2625 }, { item = 20744, enchant = 2623 }, { item = 20745, enchant = 2624 },  -- Lesser Mana, Minor Wizard, Minor Mana
    { item = 18262, enchant = 2506 }, { item = 287980, enchant = 2506 }, { item = 211845, enchant = 7098 }, -- Elemental, Blackfathom
    { item = 12404, enchant = 1643, fits = EDGED }, { item = 7964, enchant = 483, fits = EDGED },          -- sharpening stones
    { item = 2871, enchant = 14, fits = EDGED }, { item = 2863, enchant = 13, fits = EDGED },
    { item = 2862, enchant = 40, fits = EDGED }, { item = 287978, enchant = 40, fits = EDGED },
    { item = 12643, enchant = 1703, fits = BLUNT }, { item = 7965, enchant = 484, fits = BLUNT },          -- weightstones
    { item = 3241, enchant = 21, fits = BLUNT }, { item = 3240, enchant = 20, fits = BLUNT }, { item = 3239, enchant = 19, fits = BLUNT },
    { item = 3824, enchant = 25 }, { item = 3829, enchant = 26 },                                        -- Shadow, Frost
}

-- Reverse map: any rank id -> spell key.
ns.SPELL_BY_ID = {}
for key, def in pairs(S) do
    for _, list in ipairs({ def.ids, def.greater or {} }) do
        for _, id in ipairs(list) do ns.SPELL_BY_ID[id] = key end
    end
end

---------------------------------------------------------------------------
-- Effects.
--   unit     "player" (helpful) or "target" (harmful, mine only)
--   ids      effect spell ids
--   cast     spell key whose successful cast applies it (timer model)
--   dur      seconds, or function(T) for the timer model (nil: not applied)
--   model    never read from the game: only the timer of the cast
--   icon     spell id used for the placeholder icon (defaults to ids[#ids])
---------------------------------------------------------------------------
local A = {}
ns.AURAS = A
local function aura(key, def)
    def.key = key
    A[key] = def
end

-- Only these Judgements stay on the target; the others are plain damage.
-- The player's melee hits renew them.
ns.LASTING_JUDGEMENT = { sealOfTheCrusader = 40, sealOfLight = 40, sealOfWisdom = 40, sealOfJustice = 10 }

-- Maintenance tiles (fixed slots, in this order)
aura("holyShield", { unit = "player", ids = { 20925, 20927, 20928, 1239570 }, cast = "holyShield", tile = 1, dur = 10, stacks = true })
aura("vigil", { unit = "player", ids = { 1310909, 1311593, 1311597 }, cast = "lightsVigil", tile = 2, dur = 30, icon = 1310911, model = true })
aura("judgement", { unit = "target", cast = "judgement", tile = 3, icon = 20271,
    ids = { 21183, 20188, 20300, 20301, 20302, 20303,      -- the Crusader
            20185, 20344, 20345, 20346,                    -- Light
            20186, 20354, 20355,                           -- Wisdom
            20184 },                                       -- Justice
    dur = function() return ns.seal and ns.LASTING_JUDGEMENT[ns.seal.key] end })
aura("vengeance", { unit = "player", ids = { 20050 }, tile = 4, icon = 20049, talent = "vengeance", stacks = true })
aura("echo", { unit = "player", tile = 5, icon = 1310735, talent = "unsealedWrath", stacks = true,
    ids = { 1311703, 1311704, 1311701, 1311705, 1328198, 1328206 } })
aura("reckoning", { unit = "player", ids = { 1326084 }, tile = 6, icon = 20177, talent = "reckoning", stacks = true })
aura("redoubt", { unit = "player", ids = { 20128 }, tile = 7, icon = 20127, talent = "redoubt", stacks = true })
aura("infusion", { unit = "player", ids = { 437063 }, tile = 8, icon = 426065, talent = "infusionOfLight" })

-- Active buffs (flow row, shown only while up)
aura("divineFavor", { unit = "player", ids = { 20216 }, cast = "divineFavor", dur = 3600, flow = "buffs" })      -- until used
aura("divineShield", { unit = "player", ids = { 642, 1020 }, cast = "divineShield", dur = 12, flow = "buffs" })
aura("divineProtection", { unit = "player", ids = { 498, 5573 }, cast = "divineProtection", dur = 8, flow = "buffs" })
aura("templarsBulwark", { unit = "player", ids = { 1311015 }, cast = "templarsBulwark", dur = 8, flow = "buffs" })
aura("blessingOfProtection", { unit = "player", ids = { 1022, 5599, 10278 }, flow = "buffs" })
aura("blessingOfFreedom", { unit = "player", ids = { 1044 }, flow = "buffs" })
aura("ironCreed", { unit = "player", ids = { 1311033 }, flow = "buffs", talent = "ironCreed" })
aura("shieldsworn", { unit = "player", ids = { 1328551 }, flow = "buffs", talent = "shieldsworn" })
aura("stoneform", { unit = "player", ids = { 20594 }, cast = "stoneform", dur = 8, flow = "buffs" })

-- Crowd control on the target (flow row)
aura("hammerOfJustice", { unit = "target", ids = { 853, 5588, 5589, 10308 }, cast = "hammerOfJustice", dur = 6, flow = "cc" })
aura("repentance", { unit = "target", ids = { 20066 }, cast = "repentance", dur = 6, flow = "cc" })
aura("turnUndead", { unit = "target", ids = { 2878, 5627, 10326, 1328374, 1328373, 1328372 }, cast = "turnUndead", dur = 20, flow = "cc" })
aura("justiceStun", { unit = "target", ids = { 20170 }, flow = "cc" })

ns.TILE_ORDER = { "holyShield", "vigil", "judgement", "vengeance", "echo", "reckoning", "redoubt", "infusion" }

---------------------------------------------------------------------------
-- Themes (accent colours)
---------------------------------------------------------------------------
ns.THEMES = {
    holy        = { label = "Holy",        accent = { 1.00, 0.84, 0.36 } },
    protection  = { label = "Protection",  accent = { 0.42, 0.74, 1.00 } },
    retribution = { label = "Retribution", accent = { 1.00, 0.50, 0.30 } },
    dawn        = { label = "Dawn",        accent = { 1.00, 0.95, 0.78 } },
    paladin     = { label = "Paladin",     accent = { 0.96, 0.55, 0.73 } },
    emerald     = { label = "Emerald",     accent = { 0.42, 0.90, 0.58 } },
}
ns.THEME_ORDER = { "holy", "protection", "retribution", "dawn", "paladin", "emerald" }

---------------------------------------------------------------------------
-- Builds. Detected from talents, the shield and the points per tree. Each one
-- says which effects are followed, and:
--   attacks  highlighted when ready, one at a time: the first of the list that is
--   cost     whose cost is marked on the mana bar, added up
--   heal     whose mana is kept in reserve (not for a tank)
--   blessing, aura   offered first
--   tank     aggro is followed
-- T: talent ranks (0 when absent).
---------------------------------------------------------------------------
local function has(T, key) return (T[key] or 0) > 0 end
local function most(points, tree)
    for _, other in pairs(points) do if other > points[tree] then return false end end
    return points[tree] > 0
end
-- The effects of talents: shown as soon as the talent is there.
local function tiles(list)
    local out = { vengeance = true, echo = true, reckoning = true, redoubt = true, infusion = true, judgement = "judged" }
    for _, key in ipairs(list) do out[key] = true end
    return out
end

ns.BUILDS = {
    {   key = "protection", label = "Protection", theme = "protection", tank = true,
        match = function(T, shield, points) return has(T, "shieldsworn") or (has(T, "holyShield") and (shield or most(points, "protection"))) end,
        attacks = { "holyShield", "holyShock", "holyStrike" }, cost = { "holyShield", "judgement", "holyStrike" }, heal = "flashOfLight", blessing = "blessingOfKings", aura = "retributionAura",
        tiles = tiles({ "holyShield" }) },
    {   key = "holyVigil", label = "Holy - Light's Vigil", theme = "holy",
        match = function(T) return has(T, "lightsVigil") end,
        attacks = { "holyShock" }, cost = { "lightsVigil", "holyShock" }, heal = "flashOfLight", blessing = "blessingOfWisdom", aura = "concentrationAura",
        tiles = tiles({ "vigil" }) },
    {   key = "shockadin", label = "Holy - Shockadin", theme = "holy",
        match = function(T) return has(T, "holyShock") end,
        attacks = { "holyShock", "judgement" }, cost = { "holyShock" }, heal = "flashOfLight", blessing = "blessingOfWisdom", aura = "retributionAura",
        tiles = tiles({}) },
    {   key = "retEcho", label = "Retribution - Unsealed Wrath", theme = "retribution",
        match = function(T) return has(T, "unsealedWrath") end,
        attacks = { "judgement", "holyStrike" }, cost = { "sealOfCommand", "sealOfRighteousness" }, heal = "flashOfLight", blessing = "blessingOfMight", aura = "retributionAura",
        tiles = tiles({}) },
    {   key = "retribution", label = "Retribution", theme = "retribution",
        match = function(T, _, points) return has(T, "vengeance") or has(T, "repentance") or most(points, "retribution") end,
        attacks = { "judgement", "holyStrike" }, cost = { "consecration" }, heal = "flashOfLight", blessing = "blessingOfMight", aura = "retributionAura",
        tiles = tiles({}) },
    {   key = "protectionLeveling", label = "Protection", theme = "protection", tank = true,
        match = function(_, shield, points) return shield and most(points, "protection") end,
        attacks = { "holyStrike" }, cost = { "judgement", "holyStrike" }, heal = "holyLight", blessing = "blessingOfMight", aura = "devotionAura",
        tiles = tiles({}) },
    {   key = "holy", label = "Holy", theme = "holy",
        match = function(_, _, points) return most(points, "holy") end,
        attacks = { "judgement", "holyStrike" }, cost = { "judgement", "holyStrike" }, heal = "flashOfLight", blessing = "blessingOfWisdom", aura = "devotionAura",
        tiles = tiles({}) },
    {   key = "generic", label = "Paladin", theme = "paladin",
        match = function() return true end,
        attacks = { "judgement", "holyStrike" }, cost = { "judgement", "holyStrike" }, heal = "holyLight", blessing = "blessingOfMight", aura = "devotionAura",
        tiles = tiles({}) },
}
ns.TILE_RULES = {
    -- Only for who judges with a Seal that leaves something on the target.
    judged = function() return type(ns.db.prepMemory) == "table" and ns.db.prepMemory.judges == true end,
}

-- Tiles that pulse when missing in combat (the others only dim).
ns.TILE_MAINTAIN = { holyShield = true }
