-- Each way to play a paladin: detected, laid out, and used in a fight.
TESTDIR, ADDONDIR = arg[1], arg[2]
local kind = arg[3]
dofile(TESTDIR .. "/boot.lua")
local M, check = MOCK, BOOT.check
local WANT = { vigil = "holyVigil", shockadin = "shockadin", protection = "protection", retEcho = "retEcho", retribution = "retribution",
    levelling = "generic", native = "shockadin", instance = "shockadin", french = "shockadin", warrior = false }
if kind == "levelling" then
    BOOT.know({ 635, 20154, 465, 19740, 20271, 679 })
    M.player.level, M.player.mana, M.player.maxMana, M.noTraits = 8, 200, 200, true
else
    BOOT.setup(BOOT.talents[kind] and kind or "shockadin")
end
if kind == "native" then M.noAuraContainer, AuraContainerSortMethod = true, nil end      -- the game's display is missing
if kind == "instance" then M.instance = true end
if kind == "french" then M.locale = "frFR" end
if kind == "warrior" then M.player.class = "WARRIOR" end
local ns = BOOT.load(false)
M.fire("PLAYER_LOGIN")
M.advance(1)
if kind == "warrior" then
    check("nothing on another class", ns.notPaladin == true and ns.build == nil)
    SlashCmdList["DURANDAL"]("") SlashCmdList["DURANDAL"]("diag") SlashCmdList["DURANDAL"]("report")
    check("no window either", DurandalOptions == nil)
    BOOT.finish("builds " .. kind)
end
check("build", ns.build.key == WANT[kind], ns.build.key)
print("  main: " .. (function() local o = {} for _, i in ipairs(ns.modules.main.sets.normal) do o[#o + 1] = i.key end return table.concat(o, " ") end)())
print("  util: " .. (function() local o = {} for _, i in ipairs(ns.modules.util.sets.normal) do o[#o + 1] = i.key end return table.concat(o, " ") end)())
print("  tiles: " .. (function() local o = {} for _, t in ipairs(ns.modules.tiles.inRow) do o[#o + 1] = t.key end return table.concat(o, " ") end)())
check("a rotation to show", #ns.modules.main.sets.normal >= 2)
check("language", ns.language == (kind == "french" and "frFR" or "enUS"))

-- A whole fight
M.target = { hostile = true, guid = "Creature-1" }
M.fire("PLAYER_TARGET_CHANGED")
local function cast(id) M.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", id) end
M.setCombat(true)
for i = 1, 8 do
    for _, key in ipairs({ "sealOfRighteousness", "judgement", "holyStrike", "holyShock", "lightsVigil", "holyShield", "consecration" }) do
        if ns.known[key] then cast(ns.known[key]) end
        M.advance(0.7)
    end
    M.player.mana = M.player.maxMana * (1 - i / 9)
    M.fire("UNIT_POWER_FREQUENT", "player", "MANA")
    if i == 4 then M.target = { hostile = true, guid = "Creature-2" } M.fire("PLAYER_TARGET_CHANGED") end
end
check("the Seal is followed", ns.seal ~= nil and ns.seal.key == "sealOfRighteousness")
M.setCombat(false)
M.advance(2)
for _, command in ipairs({ "test", "diag", "keys", "report", "unlock", "lock", "share" }) do SlashCmdList["DURANDAL"](command) M.advance(1) end
M.advance(25)
check("nothing the game refuses was tried", #M.blocked == 0, table.concat(M.blocked, " "))
BOOT.finish("builds " .. kind)
