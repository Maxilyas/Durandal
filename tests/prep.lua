-- Before a fight: what is missing, the click that does it, the list under the
-- mouse, and the block that can be moved.
TESTDIR, ADDONDIR = arg[1], arg[2]
dofile(TESTDIR .. "/boot.lua")
local M, check = MOCK, BOOT.check
BOOT.setup("shockadin")
local ns = BOOT.load()
DurandalCharDB.modules = { group = false }        -- without the blessings panel, the reminders show all
M.weaponTypes = { [12345] = 4 }                  -- a mace
M.player.coatings = {}
M.fire("PLAYER_LOGIN")
M.advance(1)
local prep = ns.modules.prep
local marks = prep.marks
local MIGHT, WISDOM, KINGS, DEVOTION, RETRIBUTION, FURY = 25291, 25290, 20217, 10293, 10301, 25780
local function mark(kind) return marks[kind][kind == "oil" and 16 or 1] end
local function missing()
    M.advance(2.1)
    local out = {}
    for _, kind in ipairs({ "blessing", "aura", "fury", "oil" }) do
        if mark(kind):IsShown() then out[#out + 1] = kind .. (mark(kind).low and "!" or "") end
    end
    return table.concat(out, " ")
end
local function expect(label, wanted) local got = missing() check(label, got == wanted, '"' .. got .. '"') end
local function buff(id, left, source) M.player.auras[id] = { left and M.time + left, left and 3600 or 0, source } end
local USED
M.onUse = function(kind, id, where)
    USED = kind .. " " .. id .. " on " .. tostring(where)
    if kind == "spell" then
        for _, list in ipairs({ ns.BLESSINGS, ns.PALADIN_AURAS }) do
            local mine = false
            for _, key in ipairs(list) do if ns.SpellKey(id) == key then mine = true end end
            if mine then for _, key in ipairs(list) do for _, other in ipairs(ns.AuraIDs(key)) do M.player.auras[other] = nil end end end
        end
        buff(id, 3600)
    else
        for _, oil in ipairs(ns.OILS) do if oil.item == id then M.player.coatings = { [0] = { { 2, oil.enchant, 1800000 } } } end end
    end
end
local function click(kind, which) USED = nil return mark(kind).button and M.secureClick(mark(kind).button, which) and USED end

expect("nothing on: a blessing and an aura", "blessing aura")
check("no Righteous Fury for a healer", not ns.ReminderOn("fury"))
check("the blessing of the build, on the player", click("blessing") == "spell " .. WISDOM .. " on player", USED)
check("its aura", click("aura") == "spell " .. RETRIBUTION .. " on player", USED)
expect("done", "")
buff(WISDOM, 200)
expect("five minutes before the end: orange", "blessing!")
M.player.auras = {}
buff(KINGS, 3000, "nobody") buff(DEVOTION, nil, "party1")
expect("a blessing or an aura from another paladin is not mine", "blessing aura")
M.player.auras = { }
buff(MIGHT, 3000) buff(RETRIBUTION)
expect("the player blesses with something else", "")
M.player.auras = {}
missing()
check("that one is offered next time", click("blessing") == "spell " .. MIGHT .. " on player", USED)

-- The oil
M.bags = { [20749] = 3, [12404] = 5, [12643] = 4 }
expect("an oil carried, none on the weapon", "aura oil")
check("the oil on the main hand", click("oil") == "item 20749 on 16", USED)
expect("then not", "aura")
M.player.coatings = { [0] = { { 1, 1900, 0 } } }
expect("a permanent enchantment is not an oil", "aura oil")
M.player.coatings = { [0] = { { 0, 803 } } }
expect("whatever the game calls it", "aura oil")
M.player.coatings = nil
expect("no answer at all for a bare weapon", "aura oil")
M.bags = { [3824] = 6 }
expect("Shadow Oil, seen in the author's bags", "aura oil")
check("offered", mark("oil").choice.item == 3824)
M.bags = { [20749] = 3, [12404] = 5, [12643] = 4 }
M.player.coatings = {}
missing()

-- The list under the mouse
M.point(mark("oil").button)
local list = ns.Click.list
local function shown() local out = {} for _, b in ipairs(list.buttons) do if b.__shown then out[#out + 1] = b.action end end return table.concat(out, " ") end
check("the oil and the stone that fits a mace", list and list:IsShown() and shown() == "item:20749 item:12643", list and shown())
M.point(mark("aura").button)
check("every aura known", shown() == "spell:10293@player spell:10301@player spell:19746@player", shown())
M.point(list.buttons[3])
USED = nil M.secureClick(list.buttons[3])
check("one click on the one wanted", USED == "spell 19746 on player" and not list:IsShown(), USED)
M.point(nil)
M.player.auras = {}
missing()
check("and it is the usual one", mark("aura").choice.value == "concentrationAura")
M.point(mark("blessing").button)
USED = nil M.secureClick(list.buttons[3], "RightButton")
check("right click: chosen, not cast", USED == nil and mark("blessing").choice.value == "blessingOfKings")
M.point(nil) M.advance(1)

-- In a fight
M.setCombat(true) M.advance(3)
check("gone, and nothing the game refuses was tried", missing() == "" and not click("blessing") and #M.blocked == 0, table.concat(M.blocked, " "))
M.setCombat(false)
expect("back afterwards", "blessing aura oil")
M.restricted = true
expect("hidden by the game: no guess", "")
M.restricted = false
M.player.dead = true
expect("not when dead", "")
M.player.dead = false

-- Settings
ns.db.prep.blessing = false ns.RequestRebuild()
expect("a kind switched off", "aura oil")
ns.db.prep.blessing, ns.db.oils = true, "instance" ns.RequestRebuild()
expect("oils in dungeons only", "blessing aura")
local outside = IsInInstance
IsInInstance = function() return true, "raid" end
expect("in a raid", "blessing aura oil")
IsInInstance = outside
ns.db.oils = "always"

-- A tank
M.player.talents, M.player.shield = BOOT.talents.protection, true
BOOT.know({ 20928 })
M.fire("PLAYER_TALENT_UPDATE") M.advance(1)
expect("a tank: no Righteous Fury unless asked for", "blessing aura oil")
ns.db.track.fury = "red"
expect("asked for", "blessing aura fury oil")
check("cast with a click", click("fury") == "spell " .. FURY .. " on player", USED)
expect("done", "blessing aura oil")

-- Moved with the mouse
ns.db.locked = false ns.Fire("LOCK", false) M.advance(0.1)
local handle = ns.Edit.RowHandles.prep
check("a handle, and no click meanwhile", handle and handle:IsShown() and not mark("blessing").button:IsShown())
local function drag(f, x, y) M.cursor.x, M.cursor.y = x, y f.__scripts.OnDragStart(f) f.__scripts.OnDragStop(f) M.advance(0.2) end
drag(mark("aura"), 700, 300)
check("one icon on its own", ns.ReminderPlace("aura") ~= nil and ns.ReminderPlace("blessing") == nil)
local x, y = mark("blessing"):GetCenter()
drag(mark("oil"), x, y + 14)
check("another one before the rest", ns.ReminderOrder()[1] == "oil", table.concat(ns.ReminderOrder(), " "))
ns.db.locked = true ns.Fire("LOCK", true) M.advance(0.1)
missing()
local bx = mark("aura").button:GetCenter()
check("its button follows", math.abs(bx - 700) < 1, bx)
local text = ns.ExportSettings()
ns.db.reminderPlaces = {}
ns.ImportSettings(text)
check("in the text to share, the habits are not", ns.ReminderPlace("aura") ~= nil and ns.ReminderOrder()[1] == "oil" and type(ns.db.prepMemory) == "table" and not text:find("prepMemory"))
SlashCmdList["DURANDAL"]("diag")
BOOT.finish("prep")
