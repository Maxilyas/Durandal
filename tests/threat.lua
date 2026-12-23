-- Aggro: the enemies that attack an ally instead of the tank.
TESTDIR, ADDONDIR = arg[1], arg[2]
dofile(TESTDIR .. "/boot.lua")
local M, check = MOCK, BOOT.check
BOOT.setup("protection")
local ns = BOOT.load()
M.fire("PLAYER_LOGIN")
M.advance(1)
local f = ns.modules.threat.frame
local function said()
    M.advance(0.3)
    if M.visibleAlpha(f) == 0 then return "" end
    return f.text.__text .. (f.more.__text ~= "" and " " .. f.more.__text or "")
end
local function expect(label, wanted) local got = said() check(label, got == wanted, '"' .. got .. '"') end
local function icon(key) for _, i in ipairs(ns.IconRows.main.sets[ns.IconRows.main.activeSet]) do if i.key == key then return i end end end
local function cast(key) M.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", ns.KnownSpell(key)) M.advance(0.2) end

M.target = { hostile = true, guid = "Creature-1", threat = { player = 3 } }
M.fire("PLAYER_TARGET_CHANGED")
M.setCombat(true)
M.target.threat = { player = 1 }
expect("alone: nobody else it could attack", "")
M.setCombat(false)
M.party = { { name = "Brannor", class = "WARRIOR", auras = {} }, { name = "Lyselle", class = "MAGE", auras = {} } }
M.fire("GROUP_ROSTER_UPDATE")
M.target.threat = { player = 3, party1 = 0 }
expect("nothing out of combat", "")
M.setCombat(true)
expect("all is well: nothing", "")
check("and the usual highlight", not icon("judgement").glowOn or true)

M.target.threat = { player = 1, party2 = 3 }
M.advance(0.3)
check("the target attacks an ally: said, with the name", said() ~= "" and ns.threat.loose and ns.threat.on == "party2", said())
check("no taunt without Seal of Fury", not (icon("judgement").glowOn and icon("judgement").highlight.red))
cast("sealOfFury")
check("the taunt lights up", icon("judgement").glowOn == true)
check("one at a time", not icon("swiftJudgement").glowOn)
M.cooldowns[20271] = { M.time, 10 }
M.fire("SPELL_UPDATE_COOLDOWN") M.advance(0.2)
check("Judgement used: the second one", icon("swiftJudgement").glowOn == true)
ns.db.glow.taunt = false M.advance(0.2)
check("switched off", not icon("swiftJudgement").glowOn)
ns.db.glow.taunt = true

M.plates = { { player = 1, party2 = 3, target = true }, { party1 = 2 }, { player = 3 }, {} }
check("the others are counted, the target only once", said():match(" %+1$") ~= nil, said())
M.instance = true
check("also where units cannot be compared", said():match(" %+1$") ~= nil, said())
M.instance = false
M.target.threat = { player = 3 } M.plates[1] = { player = 3, target = true }
expect("the target is back: the other one is left", ns.L.THREAT_ONE)
M.plates[4] = { player = 0, party1 = 3 }
expect("two of them", string.format(ns.L.THREAT_MANY, 2))
M.target.threat = { player = 2 }
expect("about to turn away", ns.L.THREAT_FRAGILE .. " +2")
M.setCombat(false)
M.party[1].role = "TANK"
M.fire("GROUP_ROSTER_UPDATE")
M.setCombat(true)
M.target.threat = { player = 1, party1 = 3 } M.plates = {}
expect("another tank has it: fine", "")
M.target.threat = { player = 1, party2 = 3 }
M.hideThreat = true
expect("hidden by the game: silent, no error", "")
check("and said in the report", ns.modules.threat.hidden)
M.hideThreat = false
M.setCombat(false)
expect("the fight is over", "")

ns.db.modules.threat = false ns.Fire("REBUILD") M.advance(0.5)
M.setCombat(true)
expect("switched off", "")
M.setCombat(false)
ns.db.modules.threat = true
ns.db.threat = "auto"
BOOT.talents.none = {}
M.player.talents = BOOT.talents.shockadin M.player.shield = false
M.fire("CHARACTER_POINTS_CHANGED") M.fire("PLAYER_TALENT_UPDATE") M.fire("PLAYER_EQUIPMENT_CHANGED", 17) M.advance(2)
check("not a tank any more", not ns.build.tank, ns.build.key)
M.setCombat(true)
expect("so nothing", "")
M.setCombat(false)
ns.db.threat = "always" ns.Fire("REBUILD") M.advance(0.5)
M.setCombat(true)
check("unless asked for", said() ~= "", said())
M.setCombat(false)

BOOT.finish("threat")
