TESTDIR = arg[1]
local ADDONDIR = arg[2]
dofile(TESTDIR .. "/mock.lua")
local M = MOCK
for _, id in ipairs({ 20271, 10333, 20930, 20357, 20293 }) do M.player.known[id] = true end
local ns = {}
for line in io.lines(ADDONDIR .. "/Durandal.toc") do
    line = line:gsub("\r", "")
    if line:match("%.lua$") and not line:match("^#") then assert(loadfile(ADDONDIR .. "/" .. line))("Durandal", ns) end
end
M.combat = true                      -- login / reload in the middle of a fight
M.target = { hostile = true, guid = "Creature-A" }
M.fire("PLAYER_LOGIN")
M.fire("PLAYER_ENTERING_WORLD", false, true)
M.advance(1)
print("in combat  -> path:", ns.auraPath, " hud height:", DurandalHUD:GetHeight(), " tiles:", #(ns.modules.tiles.shown or {}))
M.cast(20357) M.cast(20271) M.advance(1)
print("judgement left:", string.format("%.1f", ns.TimerLeft("judgement")), " seal:", ns.seal and ns.seal.key)
SlashCmdList["DURANDAL"]("scale 1.3") M.advance(0.3)
print("scale still:", DurandalHUD:GetScale())
M.setCombat(false) M.advance(1)
print("after combat -> path:", ns.auraPath, " scale:", DurandalHUD:GetScale())
local n = 0
for tag, err in pairs(ns.errors) do n = n + 1 print("ERROR", tag, err) end
for _, msg in ipairs(M.swallowed) do n = n + 1 print("SWALLOWED", msg) end
local good = n == 0 and ns.auraPath == "native" and math.abs(DurandalHUD:GetScale() - 1.3) < 0.001
print(good and "combat login: ok" or "combat login: FAILED")
os.exit(good and 0 or 1)
