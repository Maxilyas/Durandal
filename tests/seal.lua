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

-- Reported from the game: a Seal that was up, "No Seal" in the next fight --------------
local function wisdom() return ns.seal and ns.seal.key == "sealOfWisdom" end
M.setCombat(false) M.advance(1)
cast("sealOfWisdom")
M.advance(0.9)                                   -- the effect itself comes a moment after the cast
M.setCombat(true) M.advance(0.5)
check("cast just before a fight: counted in it", wisdom() and near(ns.SealLeft(), 28.5) and seal:Alert() == nil, ns.SealLeft())
M.setCombat(false)
M.player.auras[20357] = { M.time + 20, 30 } M.advance(1)
M.player.auras[20357] = nil M.sealUp = true      -- not shown for a moment, though Judgement could be cast
M.advance(0.6)
check("not shown for a moment out of a fight: kept", wisdom())
M.setCombat(true) M.advance(0.5)
check("not shown by the game right before the fight: still there", wisdom() and near(ns.SealLeft(), 17.9), ns.SealLeft())
local alarm = false
for _ = 1, 40 do M.advance(0.5) alarm = alarm or seal.frame.haloFrame:IsShown() and seal:Alert() == "missing" end
check("never in red meanwhile", not alarm)
check("counted as over, but Judgement can still be cast: there is a Seal", wisdom() and seal:Alert() == nil and seal.frame.time.__text == "" and not seal.frame.haloFrame:IsShown(),
    tostring(ns.seal and ns.seal.key) .. " " .. tostring(seal:Alert()))
M.sealUp = false M.advance(0.7)
check("once Judgement cannot: red", ns.seal == nil and seal:Alert() == "missing")
M.sealUp = nil
cast("sealOfWisdom")
ns.Fire("TEST", true) ns.testing = true M.advance(0.2) ns.testing = false ns.Fire("TEST", false) M.advance(0.7)
check("a demonstration cut short by a fight: the real Seal is back", wisdom() and near(ns.SealLeft(), 29), ns.SealLeft())
M.setCombat(false) M.player.auras[20357] = { M.time + 20, 30 } M.advance(1)
M.player.auras[20357] = nil M.sealUp = false M.advance(1.1)
check("taken off out of a fight: said so", ns.seal == nil)
M.sealUp = nil
M.player.known[20271] = nil M.fire("SPELLS_CHANGED") M.advance(1)
cast("sealOfWisdom") M.advance(0.7)
check("before Judgement is learned: the effect has a second to come", wisdom())
M.advance(1)
check("no longer", ns.seal == nil)
M.player.known[20271] = true M.fire("SPELLS_CHANGED") M.advance(1)
M.setCombat(true)

-- What a Judgement leaves -----------------------------------------------------------
cast("sealOfRighteousness") cast("judgement")
check("Righteousness leaves nothing on the target", ns.TimerLeft("judgement") == 0)
check("so no tile for it", not ns.TileShown("judgement"))
cast("sealOfWisdom") cast("judgement")
check("Wisdom does, for 40 seconds", near(ns.TimerLeft("judgement"), 40))
check("and its tile comes, for who judges with it", ns.TileShown("judgement"))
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
check("Holy Shock on cooldown: off, Judgement next", not lit("holyShock") and lit("judgement"))
M.advance(11)
check("then lit again, and alone", lit("holyShock") and not lit("judgement"))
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

-- The spell being cast
ns.db.manaCast = true
M.fire("UNIT_SPELLCAST_START", "player", "guid", 25292) M.advance(0.1)
local f = mana.frame
check("Holy Light: the end of the bar it will take", f.spendWindow:IsShown() and near(f.spend.__w, 226 * 660 / 3000) and f.spendText.__text == "-660", f.spend.__w)
check("hung on the end of the fill", f.spend.__points[1][2] == f.bar:GetStatusBarTexture() and f.spend.__points[1][1] == "TOPRIGHT")
M.fire("UNIT_SPELLCAST_FAILED", "player", "guid", 20271)
check("another spell refused meanwhile: still there", f.spendWindow:IsShown())
M.fire("UNIT_SPELLCAST_INTERRUPTED", "player", "guid", 25292)
check("interrupted: gone", not f.spendWindow:IsShown() and f.spendText.__text == "")
M.setCombat(true)
M.fire("UNIT_SPELLCAST_START", "player", "guid", 19943) M.advance(0.1)
check("known in combat too, where the game hides the cost", f.spendWindow:IsShown() and f.spendText.__text == "-140", f.spendText.__text)
M.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 19943)
check("cast: gone", not f.spendWindow:IsShown())
M.setCombat(false) M.advance(1)
ns.db.manaCast = false
M.fire("UNIT_SPELLCAST_START", "player", "guid", 25292)
check("switched off", not f.spendWindow:IsShown())

-- Out of a fight the HUD is faded: not the mana bar while a spell is cast
ns.db.manaCast = true
local enemy = M.target
M.target = nil M.fire("PLAYER_TARGET_CHANGED") M.advance(3)
check("faded at rest", M.visibleAlpha(f) < 0.6, M.visibleAlpha(f))
M.fire("UNIT_SPELLCAST_START", "player", "guid", 25292) M.advance(0.1)
check("clear while casting", M.visibleAlpha(f) == 1 and f.spendWindow:IsShown(), M.visibleAlpha(f))
M.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 25292) M.advance(0.1)
check("then faded again", M.visibleAlpha(f) < 0.6)
ns.db.visibility = "combat" ns.Fire("VISIBILITY") M.advance(2)
M.fire("UNIT_SPELLCAST_START", "player", "guid", 25292) M.advance(0.1)
check("a hidden HUD stays hidden", M.visibleAlpha(f) == 0, M.visibleAlpha(f))
M.fire("UNIT_SPELLCAST_STOP", "player", "guid", 25292)
ns.db.visibility = "always" ns.Fire("VISIBILITY") M.advance(2)
M.target = enemy M.fire("PLAYER_TARGET_CHANGED") M.advance(1)

-- Five seconds without spending
ns.db.manaCast = true
M.advance(6)
check("nothing after five seconds", not f.rule:IsShown())
cast("holyStrike") M.advance(2)
check("the line fills up after a spell that costs mana", f.rule:IsShown() and near(f.rule.__w / 226, 0.43), f.rule.__w)
cast("holyStrike")
check("and starts again with the next one", f.rule.__w < 40, f.rule.__w)
M.advance(5)
check("gone when mana comes back in full", not f.rule:IsShown())

-- Seal of Fury: Judgement is the taunt
BOOT.know({ 20423 }) M.fire("SPELLS_CHANGED") M.advance(1)
cast("sealOfFury")
check("said on its icon", icon("judgement").label.__text == ns.L.TAUNT)
cast("sealOfWisdom")
check("not with another Seal", icon("judgement").label.__text == "")

-- Light's Vigil stays until Holy Shock goes to the one who has it
BOOT.know({ 1311595 }) M.fire("SPELLS_CHANGED") M.advance(1)
M.target = { hostile = false, guid = "Player-7" } M.fire("PLAYER_TARGET_CHANGED")
cast("lightsVigil")
M.target = { hostile = false, guid = "Player-8" } M.fire("PLAYER_TARGET_CHANGED")
cast("holyShock")
check("Holy Shock on someone else: still there", ns.TimerLeft("vigil") > 20)
M.target = { hostile = false, guid = "Player-7" } M.fire("PLAYER_TARGET_CHANGED")
cast("holyShock")
check("on that ally: used", ns.TimerLeft("vigil") == 0)
M.target = nil M.fire("PLAYER_TARGET_CHANGED")

-- A rank that the addon does not list is found by its name ---------------------------------
M.book = { { "Spell1311606", 999001, "Rank 9" }, { "Spell20271", 20271, "" } }
M.fire("SPELLS_CHANGED") M.advance(1)
check("found in the spellbook", ns.known.holyShock == 999001 and ns.SpellKey(999001) == "holyShock", ns.known.holyShock)

-- Racial abilities, in their own tab of the spellbook
M.player.racials = { [1259718] = true, [20600] = true }
M.fire("SPELLS_CHANGED") M.advance(1)
check("Will to Survive with the utilities, Perception only if ticked", icon("willToSurvive") ~= nil and icon("perception") == nil and ns.known.perception ~= nil)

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
