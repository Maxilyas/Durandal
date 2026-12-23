-- The Seal, the mana bar, the effects followed and the alerts.
TESTDIR, ADDONDIR = arg[1], arg[2]
dofile(TESTDIR .. "/boot.lua")
local M, check = MOCK, BOOT.check
BOOT.setup("shockadin")
local ns = BOOT.load()
M.fire("PLAYER_LOGIN")
M.advance(1)
local seal, mana = ns.modules.seal, ns.modules.mana
local function cast(key) M.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", ns.known[key] or key) M.advance(0.15) end
local function shown(value) return MOCK.reveal and MOCK.reveal(value) or value end
local function near(a, b) return a and b and math.abs(a - b) < 0.4 end
local function icon(key)
    for _, name in ipairs({ "main", "util" }) do
        for _, i in ipairs(ns.modules[name].sets.normal) do if i.key == key then return i end end
    end
end
local function lit(key) local i = icon(key) return i and i.glowOn and true or false end

-- The Seal ------------------------------------------------------------------------
check("no Seal: said so", seal.frame.name.__text == ns.L.NO_SEAL and seal.frame.time.__text == "")
check("nothing wrong with that out of combat", not seal.frame.haloFrame:IsShown())
M.player.auras[20293] = { M.time + 22, 30 }
M.advance(1)
check("out of combat the game shows it", ns.seal and ns.seal.key == "sealOfRighteousness" and near(ns.SealLeft(), 21))
M.target = { hostile = true, guid = "Creature-1", auras = {} }
M.fire("PLAYER_TARGET_CHANGED")
M.setCombat(true)
M.advance(1)
check("still counted in combat", near(ns.SealLeft(), 20) and seal.frame.time.__text == "20", seal.frame.time.__text)
cast("judgement")
check("Judgement leaves it there", ns.seal.key == "sealOfRighteousness")
M.advance(15)
check("about to end: orange", seal.frame.haloFrame:IsShown() and seal:Alert() == "ending")
cast("sealOfCommand")
check("another Seal takes its place, for 30 seconds", ns.seal.key == "sealOfCommand" and near(ns.SealLeft(), 30) and not seal.frame.haloFrame:IsShown())
M.advance(31)
check("over, in a fight: red", ns.seal == nil and seal:Alert() == "missing" and seal.frame.haloFrame:IsShown())
ns.db.glow.missing = false M.advance(0.2)
check("unless switched off", not seal.frame.haloFrame:IsShown())
ns.db.glow.missing = true
cast(20287)
check("a lower rank is the same Seal", ns.seal and ns.seal.key == "sealOfRighteousness")
M.fire("PLAYER_DEAD")
check("lost on death", ns.seal == nil)

-- What a Judgement leaves -----------------------------------------------------------
cast("sealOfRighteousness") cast("judgement")
check("Righteousness leaves nothing on the target", ns.TimerLeft("judgement") == 0)
cast("sealOfWisdom") cast("judgement")
check("Wisdom does, for 40 seconds", near(ns.TimerLeft("judgement"), 40))
M.target = { hostile = true, guid = "Creature-2" }
M.fire("PLAYER_TARGET_CHANGED")
check("not on another target", ns.TimerLeft("judgement") == 0)

-- Alerts -----------------------------------------------------------------------------
M.unusable = { [24239] = true, [10314] = true }
M.fire("SPELL_UPDATE_USABLE") M.advance(0.2)
check("Holy Shock ready: lit", lit("holyShock"))
check("the others are not", not lit("holyStrike") and not lit("hammerOfWrath") and not lit("exorcism"))
M.unusable = { [10314] = true }
M.fire("SPELL_UPDATE_USABLE") M.advance(0.2)
check("Hammer of Wrath can be used: lit", lit("hammerOfWrath") and not lit("exorcism"))
M.cooldowns[20930] = { M.time, 10 }
cast("holyShock")
check("Holy Shock on cooldown: off", not lit("holyShock"))
M.advance(11)
check("then lit again", lit("holyShock"))
ns.db.glow.attack = false M.fire("SPELL_UPDATE_USABLE") M.advance(0.2)
check("switched off", not lit("holyShock"))
ns.db.glow.attack = true

-- Mana ---------------------------------------------------------------------------------
check("the number goes to the text as the game gives it", mana.frame.text.__text == "3000", mana.frame.text.__text)
M.player.mana = 450 M.fire("UNIT_POWER_FREQUENT", "player", "MANA") M.advance(0.2)
local function alpha() local a = mana.frame.lowFrame.__alpha return issecretvalue(a) and M.revealed(a) or a end
check("low on mana in a fight: red halo", mana.frame.lowFrame:IsShown() and alpha() == 1, alpha())
M.player.mana = 2000 M.fire("UNIT_POWER_FREQUENT", "player", "MANA") M.advance(0.2)
check("not above 20%", alpha() == 0, alpha())
M.setCombat(false) M.advance(2)
check("nor out of combat", not mana.frame.lowFrame:IsShown())
check("three Flashes of Light kept: 420 mana", mana.reserve == 420 and mana.cost == 325, tostring(mana.reserve) .. " " .. tostring(mana.cost))
local function at(tick) return tick.__points[1][4] end
check("the marks are at the right place", near(at(mana.frame.reserveTick), 1 + 226 * 420 / 3000) and near(at(mana.frame.costTick), 1 + 226 * 325 / 3000))
ns.db.reserve = 0 ns.RequestRebuild() M.advance(0.1)
check("no reserve, no mark", not mana.frame.reserveTick:IsShown() and mana.frame.costTick:IsShown())
ns.db.reserve, ns.db.manaCost = 5, false ns.RequestRebuild() M.advance(0.1)
check("five heals", mana.reserve == 700 and not mana.frame.costTick:IsShown())

-- A rank that the addon does not list is found by its name ---------------------------------
M.book = { { "Spell1311606", 999001, "Rank 9" }, { "Spell20271", 20271, "" } }
M.fire("SPELLS_CHANGED") M.advance(1)
check("found in the spellbook", ns.known.holyShock == 999001 and ns.SpellKey(999001) == "holyShock", ns.known.holyShock)

-- The report ----------------------------------------------------------------------------------
M.player.auras = { [20217] = { M.time + 3000, 3600 } }
ns.RecordCasts(true)
cast(123456)
M.player.auras[777] = { M.time + 10, 10, "player", 2 } M.advance(1)
local report = ns.Report()
check("talents, spells, effects", report:find("1311606 Spell1311606 x1 [holyShock]", 1, true) and report:find("999001 Spell1311606 Rank 9 [holyShock]", 1, true)
    and report:find("20217 Spell20217", 1, true), report)
check("casts and effects recorded, known or not", report:find("cast 123456 Spell123456 [?]", 1, true) and report:find("gained 777 Spell777  10s x2 mine", 1, true), report)
BOOT.finish("seal")
