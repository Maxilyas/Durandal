-- Forbearance: its time left on the spells it blocks (option, off by default).
TESTDIR, ADDONDIR = arg[1], arg[2]
dofile(TESTDIR .. "/boot.lua")
local M, check = MOCK, BOOT.check
BOOT.setup("protection")
local ns = BOOT.load()
M.fire("PLAYER_LOGIN")
M.advance(1)
local SHIELD, BULWARK, PROTECTION, FORBEARANCE = 1020, 1311015, 10278, 25771
local function icon(key) for _, i in ipairs(ns.IconRows.util.sets[ns.IconRows.util.activeSet]) do if i.key == key then return i end end end
-- What an icon shows: "ready", "cooling" (its own cooldown) or the length of
-- the Forbearance it counts down.
local function shows(key)
    local i = icon(key)
    if i.cdState ~= "blocked" then return i.cdState end
    return i.look == "cooling" and type(i.cd.__cd) == "table" and i.cd.__cd[2] or "?", i.cd.__cd[1]
end
local function all() M.advance(0.2) return shows("divineShield") .. " " .. shows("templarsBulwark") .. " " .. shows("blessingOfProtection") end
local function is(label, want) local got = all() check(label, got == want, got) end
local function target(t) M.target = t M.fire("PLAYER_TARGET_CHANGED") end
local function later() M.advance(400, 4) M.cooldowns = {} end          -- in large steps: nothing to watch there
local MOB = { hostile = true, guid = "Creature-1" }

-- Off: nothing changes for who already plays with the addon
check("off by default", ns.db.forbearance == false)
target(MOB)
M.setCombat(true) M.advance(1)
M.cast(SHIELD, 300)
is("off: the other spells look ready, as before", "cooling ready ready")
M.setCombat(false) later()

-- On
ns.db.forbearance = true
ns.RequestRebuild() M.advance(0.3)
is("on, nothing cast: all ready", "ready ready ready")
M.setCombat(true) M.advance(1)
M.cast(SHIELD, 300)
is("Divine Shield: its own cooldown; the others count Forbearance", "cooling 60 60")
local _, start = shows("templarsBulwark")
check("counted from the cast", math.abs(start - M.time) < 0.5, start)
local edge = {}
for _, key in ipairs({ "divineShield", "templarsBulwark" }) do
    icon(key).SetBorderColor = function(_, r, g) edge[key] = r > 0.7 and g < 0.3 end
end
M.advance(0.2)
check("with a red edge, which the cooldown does not have", edge.templarsBulwark == true and edge.divineShield == false)
M.advance(30)
_, start = shows("templarsBulwark")
check("30 seconds later: the same count goes on", all() == "cooling 60 60" and math.abs(M.time - start - 30) < 0.6, M.time - start)
M.advance(28.9)
is("just before the end", "cooling 60 60")
M.advance(1.2)
is("after a minute: ready", "cooling ready ready")
later()

M.cast(BULWARK, 300)
is("Templar's Bulwark leaves it too", "60 cooling 60")
later()

-- Whichever ends last
M.cast(SHIELD, 300)
M.advance(281, 1)                                     -- 19 seconds left of its cooldown
M.cast(BULWARK, 300)
is("the cooldown ends first: Forbearance", "60 cooling 60")
later()
M.cast(SHIELD, 300)
M.advance(100, 1)
M.cast(BULWARK, 300)
is("the cooldown ends last: the cooldown", "cooling cooling 60")
later()

-- Blessing of Protection goes to someone
M.cast(PROTECTION, 300, "Someone")
is("blessing on oneself", "60 60 cooling")
later()
-- As in game: the name comes with the surname when the spell is sent
M.player.surname = "Lightward"
M.cast(PROTECTION, 300, "Someone Lightward")
is("on oneself, named in full", "60 60 cooling")
later()
M.cast(PROTECTION, 300, "Someone-Lightward")
is("the other way to write it", "60 60 cooling")
later()
M.cast(PROTECTION, 300, "Venture Co. Surveyor")
is("the game names the enemy targeted: it went to the paladin", "60 60 cooling")
later()
M.plainNames = true
M.party = { { name = "Brannor", surname = "Stonehand", class = "WARRIOR", auras = {} }, { name = "Someone", surname = "Else", class = "MAGE", auras = {} } }
M.cast(PROTECTION, 300, "Brannor Stonehand")
is("blessing on an ally, with an enemy as target: nothing on oneself", "ready ready cooling")
later()
M.cast(PROTECTION, 300, "Someone Else")
is("on an ally of the same first name: nothing on oneself", "ready ready cooling")
later()
target({ guid = "Player-2" })
M.cast(PROTECTION, 300, "Someone")
is("on oneself, with an ally as target", "60 60 cooling")
later()
M.cast(PROTECTION, 300, M.secret("Brannor"))
is("name hidden, an ally as target: on the ally", "ready ready cooling")
later()
target({ guid = "Player-1", me = true })
M.cast(PROTECTION, 300, M.secret("Someone"))
is("name hidden, oneself as target", "60 60 cooling")
later()
target(nil)
M.cast(PROTECTION, 300)
is("nothing said, no target: on oneself", "60 60 cooling")
later()

-- The blessing is only blocked where it would go to the paladin
target(MOB)
M.cast(SHIELD, 300)
is("an enemy as target: the blessing is blocked", "cooling 60 60")
target({ guid = "Creature-1", dead = true })
is("its corpse: the same", "cooling 60 60")
target({ guid = "Player-2" })
is("an ally as target: it can be given", "cooling 60 ready")
target({ guid = "Player-1", me = true })
is("oneself: blocked", "cooling 60 60")
M.instance = true
target({ guid = "Player-2" })
is("in an instance the ally is hidden: nothing is claimed", "cooling 60 ready")
M.instance = nil
target(MOB)
is("back on the enemy", "cooling 60 60")
M.fire("PLAYER_DEAD")
is("death takes it off", "cooling ready ready")
later()

-- Sacred Duty: 5 seconds less for each point
M.setCombat(false) M.advance(0.5)
M.player.talents[1224697] = 2
M.fire("PLAYER_TALENT_UPDATE") M.advance(2)
M.setCombat(true) M.advance(1)
M.cast(SHIELD, 300)
is("Sacred Duty, two points: 50 seconds", "cooling 50 50")
M.setCombat(false) later()

-- What the game shows corrects the count
M.player.debuffs[FORBEARANCE] = { M.time + 25, 60 }
M.advance(0.6)
is("left by another paladin, seen out of a fight", "60 60 60")
_, start = shows("divineShield")
check("with its real time left", math.abs(start + 60 - M.time - 25) < 1, start and start + 60 - M.time)
M.setCombat(true) M.advance(10)
is("it goes on in the fight that follows", "60 60 60")
M.advance(16)
is("until its end", "ready ready ready")
M.setCombat(false) M.player.debuffs = {} later()
M.cast(SHIELD, 300)
local kept = true
for _ = 1, 14 do M.advance(0.05) kept = kept and shows("templarsBulwark") == 50 end      -- the game is read twice a second
check("just cast, not shown by the game yet: kept", kept)
M.player.debuffs[FORBEARANCE] = { M.time + 40, 40 }
M.advance(1.5)
is("the game says 40 seconds: 40", "cooling 40 40")
M.player.debuffs = {}
M.advance(1)
is("gone early: ready", "cooling ready ready")
later()

-- A battleground hides everything, even between two fights
M.restricted = true
M.cast(SHIELD, 300)
M.advance(5)
is("in a battleground, out of a fight: the count holds", "cooling 50 50")
M.restricted = false
later()

ns.db.forbearance = false
M.cast(SHIELD, 300)
is("off again: as before", "cooling ready ready")

BOOT.finish("forbearance")
