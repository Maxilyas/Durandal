-- The target casts: Hammer of Justice lights up when it can stop it.
TESTDIR, ADDONDIR = arg[1], arg[2]
dofile(TESTDIR .. "/boot.lua")
local M, check = MOCK, BOOT.check
BOOT.setup("shockadin")
local ns = BOOT.load()
M.fire("PLAYER_LOGIN")
M.advance(1)
local STUN = 10308
local function icon() for _, i in ipairs(ns.IconRows.util.sets[ns.IconRows.util.activeSet]) do if i.key == "hammerOfJustice" then return i end end end
local function lit()
    M.advance(0.3)
    local halo = icon().interruptHalo
    return halo ~= nil and halo:IsShown() and M.visibleAlpha(halo) > 0
end
local red
local bar = ns.modules.castbar.frame
local paint = bar.SetBarColor
bar.SetBarColor = function(self, r, g, b) red = r > 0.9 and g < 0.4 paint(self, r, g, b) end
local sounds = 0
PlaySound = function() sounds = sounds + 1 end
ns.db.sound.interrupt = true
local function casts(what)
    M.target.cast = nil
    M.fire("UNIT_SPELLCAST_STOP", "target") M.advance(0.3)
    M.target.cast = what
    M.fire("UNIT_SPELLCAST_START", "target")
end

M.target = { hostile = true, guid = "Creature-1" }
M.fire("PLAYER_TARGET_CHANGED")
M.setCombat(true) M.advance(1)
check("no cast: nothing", not lit())
casts(true)
check("a cast within reach: lit, with the bar in red and the sound", lit() and red and sounds == 1, tostring(red) .. " " .. sounds)
M.outOfRange = true
check("too far: off, the bar in grey", not lit() and red == false)
M.outOfRange = false
check("close enough before the end: lit", lit() and red)
M.outOfRange = true
sounds = 0
casts(true)
check("a cast that starts too far away: no sound", not lit() and sounds == 0, sounds)
M.outOfRange = false
casts("protected")
check("a cast that cannot be stopped: off", not lit())
casts(true)
M.cooldowns[STUN] = { M.time, 60 }
M.fire("SPELL_UPDATE_COOLDOWN")
check("on cooldown: off", not lit() and red == false)
M.cooldowns[STUN] = nil
M.fire("SPELL_UPDATE_COOLDOWN")
check("ready again: lit", lit())
ns.db.glow.interrupt = false
check("switched off", not lit())
ns.db.glow.interrupt = true
M.target.cast = nil
M.fire("UNIT_SPELLCAST_STOP", "target")
check("the cast is over", not lit())
M.setCombat(false)
BOOT.finish("interrupt")
