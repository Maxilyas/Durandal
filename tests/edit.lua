-- Key labels, drag and drop of icons and tiles.
TESTDIR = arg[1]
local ADDONDIR = arg[2]
dofile(TESTDIR .. "/mock.lua")
local M = MOCK
for _, id in ipairs({ 20271, 10333, 20924, 10314, 24239, 10308, 1020, 10310, 10278, 1044, 4987, 25292, 19943, 20293, 20308, 20349, 20357, 20164,
    25291, 25290, 20217, 10293, 10301, 19746, 25780, 20930, 20920 }) do M.player.known[id] = true end
-- Sub Death Mark with Efficient Strikes 2/2
M.player.talents = { [1311606] = 1, [20049] = 3, [20127] = 5, [426065] = 2 }
-- Action bars and bindings
M.actions[1] = { "spell", 25292 }            -- Holy Light on the main bar
M.actions[61] = { "spell", 20473 }           -- Holy Shock rank 2 on bottom-left bar (another rank than the known one)
M.actions[62] = { "macro", 7 } M.macros[7] = 10308   -- Hammer of Justice through a macro
M.actions[3] = { "spell", 20924 }            -- Consecration on the main bar
M.actions[30] = { "spell", 10310 }            -- Evasion, slot without a key
M.actions[49] = { "spell", 1020 }           -- DivineShield
M.actions[50] = { "spell", 10278 }            -- Blind
M.bindings = { ACTIONBUTTON1 = "1", ACTIONBUTTON3 = "3", MULTIACTIONBAR1BUTTON1 = "SHIFT-1", MULTIACTIONBAR1BUTTON2 = "CTRL-E",
    MULTIACTIONBAR2BUTTON1 = "BUTTON4", MULTIACTIONBAR2BUTTON2 = "ALT-CTRL-MOUSEWHEELUP" }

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
local function keys(rowName)
    local row, out = ns.modules[rowName], {}
    for _, i in ipairs(row.sets[row.activeSet] or {}) do out[#out + 1] = i.key end
    return table.concat(out, " ")
end
local function icon(rowName, key)
    local row = ns.modules[rowName]
    for _, i in ipairs(row.sets[row.activeSet] or {}) do if i.key == key then return i end end
end
local function tileKeys()
    local out = {}
    for _, t in ipairs(ns.modules.tiles.inRow or {}) do out[#out + 1] = t.key end
    return table.concat(out, " ")
end
local function tile(key)
    for _, t in ipairs(ns.modules.tiles.shown) do if t.key == key then return t end end
end
local function drag(frame, x, y)
    M.cursor.x, M.cursor.y = x, y
    frame.__scripts.OnDragStart(frame)
    frame.__scripts.OnDragStop(frame)
    M.advance(0.2)
end

DurandalCharDB = DurandalCharDB or {}
DurandalCharDB.prepMemory = { judges = true }        -- judges with a Seal that stays on the target
M.fire("PLAYER_LOGIN")
M.advance(1)
print("main: " .. keys("main") .. " | util: " .. keys("util") .. " | tiles: " .. tileKeys())

-- 1. Key labels ---------------------------------------------------------------
check("holy light bound to 1 (not shown: no icon)", ns.KeybindFor("holyLight") == "1", ns.KeybindFor("holyLight"))
check("holyShock label s-1 (other rank on the bar)", icon("main", "holyShock").keyText.__text == "s-1", icon("main", "holyShock").keyText.__text)
check("hammerOfJustice label c-E (macro)", icon("util", "hammerOfJustice").keyText.__text == "c-E", icon("util", "hammerOfJustice").keyText.__text)
check("consecration label 3", icon("main", "consecration").keyText.__text == "3", icon("main", "consecration").keyText.__text)
check("divineShield label M4", icon("util", "divineShield").keyText.__text == "M4", icon("util", "divineShield").keyText.__text)
check("protection label ac-MwU", icon("util", "blessingOfProtection").keyText.__text == "ac-MwU", icon("util", "blessingOfProtection").keyText.__text)
check("layOnHands: no key, empty label", (icon("util", "layOnHands").keyText.__text or "") == "")
M.bindings.MULTIACTIONBAR1BUTTON1 = "F"
M.fire("UPDATE_BINDINGS")
M.advance(0.5)
check("label follows a rebind", icon("main", "holyShock").keyText.__text == "F", icon("main", "holyShock").keyText.__text)
ns.db.showKeybinds = false
ns.RequestRebuild()
check("labels can be switched off", (icon("main", "holyShock").keyText.__text or "") == "")
ns.db.showKeybinds = true
ns.RequestRebuild()

-- 3. Edit mode --------------------------------------------------------------------
local holyShock, hammerOfJustice = icon("main", "holyShock"), icon("util", "hammerOfJustice")
check("icons ignore the mouse when locked", not holyShock.__mouse and not hammerOfJustice.__mouse)
SlashCmdList["DURANDAL"]("unlock")
M.advance(0.2)
check("icons take the mouse when unlocked", holyShock.__mouse == true and hammerOfJustice.__mouse == true and tile("judgement").__mouse == true)

-- Hammer of Justice from the utility row to the main row, between Holy Shock and Judgement
local gs = icon("main", "judgement")
local sx, sy = holyShock:GetCenter()
local gx = gs:GetCenter()
drag(hammerOfJustice, (sx + gx) / 2, sy)
check("hammerOfJustice moved to the main row, second", keys("main"):match("^holyShock hammerOfJustice judgement") ~= nil, keys("main"))
check("hammerOfJustice left the utility row", not keys("util"):find("hammerOfJustice"), keys("util"))
check("hammerOfJustice keeps its key label there", icon("main", "hammerOfJustice").keyText.__text == "c-E")

-- Consecration to the first place of the main row
local consecration = icon("main", "consecration")
sx, sy = icon("main", "holyShock"):GetCenter()
drag(consecration, sx - 30, sy)
check("consecration first in the main row", keys("main"):match("^consecration holyShock hammerOfJustice") ~= nil, keys("main"))

-- DivineShield dropped far from every row: free position
local divineShield = icon("util", "divineShield")
local rx = DurandalHUD:GetCenter()
local top = DurandalHUD:GetTop()
drag(divineShield, rx + 220, top - 60)
local freeDivineShield = icon("free", "divineShield")
check("divineShield is now a free icon", freeDivineShield ~= nil and not keys("util"):find("divineShield"), keys("free"))
local place = ns.GetPlace("divineShield")
check("free position stored relative to the HUD", place and place.row == "free" and place.x == 220 and place.y == -60, place and (tostring(place.x) .. "," .. tostring(place.y)))
local fx, fy = freeDivineShield:GetCenter()
check("free icon drawn where it was dropped", math.abs(fx - (rx + 220)) < 1 and math.abs(fy - (top - 60)) < 1, fx .. "," .. fy)
check("free icon takes the wheel", freeDivineShield.__wheel == true)
local before = freeDivineShield:GetWidth()
freeDivineShield.__scripts.OnMouseWheel(freeDivineShield, 1) M.advance(0.1)
check("wheel resizes a free icon", icon("free", "divineShield"):GetWidth() == before + 2, icon("free", "divineShield"):GetWidth())
-- settings survive a rebuild and a relog (same saved table)
ns.RequestRebuild()
check("places survive a rebuild", keys("main"):match("^consecration holyShock hammerOfJustice") ~= nil and icon("free", "divineShield") ~= nil)
-- right-click: back to automatic
freeDivineShield = icon("free", "divineShield")
freeDivineShield.__scripts.OnMouseUp(freeDivineShield, "RightButton") M.advance(0.1)
check("right-click sends divineShield back to the utility row", keys("util"):find("divineShield") ~= nil and icon("free", "divineShield") == nil, keys("util"))

-- Tiles: Redoubt first, Infusion of Light free
local dm, snd = tile("redoubt"), tile("judgement")
local tx, ty = snd:GetCenter()
drag(dm, tx - 30, ty)
check("redoubt tile first", tileKeys():match("^redoubt judgement") ~= nil, tileKeys())
local gar = tile("infusion")
drag(gar, rx - 240, top - 20)
check("infusion tile free", tile("infusion").isFree == true and not tileKeys():find("infusion"), tileKeys())
local slotFollows = true
check("a spell icon cannot land in the tiles row", (function()
    local v = icon("main", "consecration")
    local x, y = tile("judgement"):GetCenter()
    drag(v, x, y)
    return icon("free", "consecration") ~= nil or icon("main", "consecration") ~= nil
end)())

-- Combat ends edit mode, and brings it back afterwards
M.setCombat(true) M.advance(0.3)
check("edit mode off in combat", not icon("main", "holyShock").__mouse and not ns.Edit.IsActive())
M.setCombat(false) M.advance(0.3)
check("edit mode back after combat", icon("main", "holyShock").__mouse == true and ns.Edit.IsActive())

-- Reset of the places, then lock
ns.ResetPlaces() ns.RequestRebuild()
check("reset restores the default rows", keys("main"):match("^holyShock judgement") ~= nil and keys("util"):match("^hammerOfJustice divineShield") ~= nil and tileKeys():match("^judgement") ~= nil, keys("main") .. " | " .. keys("util") .. " | " .. tileKeys())
SlashCmdList["DURANDAL"]("lock") M.advance(0.2)
check("locked again: no mouse", not icon("main", "holyShock").__mouse)

-- Places are per build
local n = 0
for tag, err in pairs(ns.errors) do n = n + 1 print("  ERROR " .. tag .. ": " .. err) end
for _, msg in ipairs(M.swallowed) do print("  SWALLOWED " .. msg) n = n + 1 end
local um = {}
for name in pairs(M.unknownMethods) do um[#um + 1] = name end
if #um > 0 then print("  methods absent from the client API: " .. table.concat(um, ", ")) end
print((fails + n) == 0 and "edit: all checks passed" or ("edit: FAILED " .. (fails + n)))
os.exit((fails + n) == 0 and 0 or 1)
