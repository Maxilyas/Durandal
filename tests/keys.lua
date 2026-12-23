-- A spell on ctrl-4 (side bar) and also on the other page of the main bar, at
-- index 7; slot 7 of the normal page holds something else.
TESTDIR = arg[1]
local ADDONDIR = arg[2]
local withButtons = arg[3] == "buttons"
dofile(TESTDIR .. "/mock.lua")
local M = MOCK
for _, id in ipairs({ 20271, 10333, 20924, 10314, 24239, 10308, 1020, 10310, 10278, 1044, 4987, 25292, 19943, 20293, 20308, 20349, 20357, 20164,
    25291, 25290, 20217, 10293, 10301, 19746, 25780, 20930, 20920 }) do M.player.known[id] = true end
M.player.talents = { [1311606] = 1, [20216] = 1 }
M.player.known[20216] = true
M.actions[7] = { "spell", 25292 }      -- Holy Light, key 7
M.actions[64] = { "spell", 20216 }     -- Divine Favor, bottom-left bar button 4 = ctrl-4
M.actions[79] = { "spell", 20216 }     -- Divine Favor again on the other page, index 7
M.actions[73] = { "spell", 19943 }     -- Flash of Light on the other page, index 1
M.actions[1] = { "spell", 10333 }      -- Holy Strike, key 1
M.actions[19] = { "spell", 10308 }      -- Hammer of Justice only on page 2 of the main bar (never shown)
M.bindings = { ACTIONBUTTON1 = "1", ACTIONBUTTON7 = "7", MULTIACTIONBAR1BUTTON4 = "CTRL-4" }
if withButtons then M.makeBars() end

local ns = {}
for line in io.lines(ADDONDIR .. "/Durandal.toc") do
    line = line:gsub("\r", "")
    if line:match("%.lua$") and not line:match("^#") then assert(loadfile(ADDONDIR .. "/" .. line))("Durandal", ns) end
end
local fails = 0
local function check(label, cond, detail)
    print((cond and "  ok   " or "  FAIL ") .. label .. ((not cond and detail ~= nil) and ("  -> " .. tostring(detail)) or ""))
    if not cond then fails = fails + 1 end
end
M.fire("PLAYER_LOGIN")
M.advance(1)
print("source: " .. tostring(ns.bindSource))
check("divineFavor shows c-4, not 7", ns.KeybindFor("divineFavor") == "c-4", ns.KeybindFor("divineFavor"))
check("holy light is the one on 7", ns.KeybindFor("holyLight") == "7", ns.KeybindFor("holyLight"))
check("holyStrike on 1", ns.KeybindFor("holyStrike") == "1", ns.KeybindFor("holyStrike"))
check("flashOfLight (other page only) has no key", ns.KeybindFor("flashOfLight") == nil, ns.KeybindFor("flashOfLight"))
check("hammerOfJustice on an unseen page has no key", ns.KeybindFor("hammerOfJustice") == nil, ns.KeybindFor("hammerOfJustice"))
-- the main bar swaps to its other page
M.bonusBar = 1
M.pageMainBar()
M.fire("UPDATE_BONUS_ACTIONBAR")
M.advance(0.6)
check("other page: flashOfLight now on 1", ns.KeybindFor("flashOfLight") == "1", ns.KeybindFor("flashOfLight"))
check("other page: divineFavor keeps its stable c-4", ns.KeybindFor("divineFavor") == "c-4", ns.KeybindFor("divineFavor"))
check("other page: holy light no longer reachable by 7", ns.KeybindFor("holyLight") == nil, ns.KeybindFor("holyLight"))
check("other page: holyStrike no longer on 1", ns.KeybindFor("holyStrike") == nil, ns.KeybindFor("holyStrike"))
M.bonusBar = nil
M.pageMainBar()
M.fire("UPDATE_BONUS_ACTIONBAR")
M.advance(0.6)
check("back out: divineFavor c-4, holyStrike 1, flashOfLight none", ns.KeybindFor("divineFavor") == "c-4" and ns.KeybindFor("holyStrike") == "1" and ns.KeybindFor("flashOfLight") == nil)
M.echo = true
SlashCmdList["DURANDAL"]("keys")
local n = 0
for tag, err in pairs(ns.errors) do n = n + 1 print("  ERROR " .. tag .. ": " .. err) end
for _, msg in ipairs(M.swallowed) do print("  SWALLOWED " .. msg) n = n + 1 end
print(((fails + n) == 0) and "keys: all checks passed" or ("keys: FAILED " .. (fails + n)))
os.exit((fails + n) == 0 and 0 or 1)
