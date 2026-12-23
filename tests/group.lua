-- The blessings panel: the player's aura, Righteous Fury, and the blessing
-- that the player gave to each ally.
TESTDIR, ADDONDIR = arg[1], arg[2]
dofile(TESTDIR .. "/boot.lua")
local M, check = MOCK, BOOT.check
BOOT.setup("shockadin")
local ns = BOOT.load()
M.fire("PLAYER_LOGIN")
M.advance(1)
local group = ns.modules.group
local marks = group.marks
local MIGHT, WISDOM, KINGS, DEVOTION, RETRIBUTION, CONCENTRATION, FURY = 25291, 25290, 20217, 10293, 10301, 19746, 25780
-- "aura:missing player:missing party1:blessingOfMight" (what is active, or what would be cast)
local function look()
    M.advance(1.1)
    local out = {}
    for _, line in ipairs({ "aura", "fury", "player", "party1", "party2", "party3", "party4" }) do
        local mark = marks[line]
        if mark:IsShown() then
            local active = group.wanted[line].active
            out[#out + 1] = line .. ":" .. (active or "none") .. (mark.state == "low" and "!" or "") .. (mark.__alpha < 1 and "~" or "")
        end
    end
    return table.concat(out, " ")
end
local function expect(label, wanted) local got = look() check(label, got == wanted, '"' .. got .. '"') end
local USED
M.onUse = function(kind, id, unit)
    USED = kind .. " " .. id .. " on " .. tostring(unit)
    local list = ns.BLESSINGS
    for _, key in ipairs(ns.PALADIN_AURAS) do if ns.SpellKey(id) == key then list = ns.PALADIN_AURAS end end
    if id == FURY then M.player.auras[FURY] = { M.time + 1800, 1800 } return end
    local auras = unit == "player" and M.player.auras or M.party[tonumber(unit:match("%d"))].auras
    for _, key in ipairs(list) do for _, other in ipairs(ns.AuraIDs(key)) do if auras[other] and (auras[other][3] or "player") == "player" then auras[other] = nil end end end
    auras[id] = { list == ns.BLESSINGS and M.time + 3600 or nil, 3600 }
end
local function click(line, which) USED = nil return marks[line].button and M.secureClick(marks[line].button, which) and USED end

expect("alone: the aura and me", "aura:none player:none")
check("the reminders on the left leave them to the panel", not ns.ReminderOn("blessing") and not ns.ReminderOn("aura"))
check("one click for the aura", click("aura") == "spell " .. RETRIBUTION .. " on player", USED)
check("one for the blessing", click("player") == "spell " .. WISDOM .. " on player", USED)
expect("both on", "aura:retributionAura player:blessingOfWisdom")
check("an active aura is not cast again by mistake", marks.aura.idle and click("aura") == nil)

-- As in game: Kings from a paladin who is not in the group, so without a caster
M.player.auras[WISDOM] = nil
M.player.auras[KINGS] = { M.time + 3000, 3600, "nobody" }
expect("the blessing of another paladin is not mine", "aura:retributionAura player:none")
M.player.auras[DEVOTION] = { nil, 0, "party1" }
expect("nor their aura", "aura:retributionAura player:none")
M.player.auras[DEVOTION] = nil

-- Choosing the aura
M.point(marks.aura.button)
local list = ns.Click.list
local function shown() local out = {} for _, b in ipairs(list.buttons) do if b.__shown then out[#out + 1] = b.action end end return table.concat(out, " ") end
check("the mouse over it: every aura", list and list:IsShown() and shown() == "spell:10293@player spell:10301@player spell:19746@player", list and shown())
M.point(list.buttons[3])
USED = nil M.secureClick(list.buttons[3])
check("one click on another one", USED == "spell " .. CONCENTRATION .. " on player" and not list:IsShown(), USED)
M.point(nil)
expect("it replaces the first", "aura:concentrationAura player:none")

-- A group
M.party = { { name = "Tank", class = "WARRIOR", auras = {} }, { name = "Mage", class = "MAGE", auras = {} }, { name = "Other", class = "PALADIN", auras = { [MIGHT] = { M.time + 3000, 3600, "nobody" } } } }
M.fire("GROUP_ROSTER_UPDATE")
expect("each ally has a line", "aura:concentrationAura player:none party1:none party2:none party3:none")
check("by name, in the colour of the class", marks.party1.name.__text == "Tank" and marks.party1.name:IsShown())
check("Might for a warrior, on the warrior", click("party1") == "spell " .. MIGHT .. " on party1", USED)
check("Wisdom for a mage", click("party2") == "spell " .. WISDOM .. " on party2", USED)
expect("seen on each of them", "aura:concentrationAura player:none party1:blessingOfMight party2:blessingOfWisdom party3:none")
check("with the time left", marks.party1.label.__text == "60m", marks.party1.label.__text)
M.point(marks.party1.button)
M.point(list.buttons[3])
USED = nil M.secureClick(list.buttons[3])
M.point(nil)
check("Kings instead, from the list, on that ally", USED == "spell " .. KINGS .. " on party1", USED)
M.party[1].auras = {}
expect("worn off", "aura:concentrationAura player:none party1:none party2:blessingOfWisdom party3:none")
check("the same is offered again", marks.party1.choice.value == "blessingOfKings")
M.party[1] = { name = "Another", class = "WARRIOR", auras = {} }
look()
check("and to another warrior", marks.party1.choice.value == "blessingOfKings")
M.party[2].auras[WISDOM][1] = M.time + 200
M.party[3].far = true M.party[1].offline = true
expect("about to end; out of reach; offline", "aura:concentrationAura player:none party1:none~ party2:blessingOfWisdom! party3:none~")
check("right click: the next one, without casting", click("party2", "RightButton") == nil and marks.party2.choice.value == "blessingOfKings")

-- Oath of Light: one ally at a time
check("no Oath of Light without the talent", not group.oaths.party1:IsShown())
BOOT.know({ 1328548 }) M.fire("SPELLS_CHANGED") M.advance(1)
M.party[1].offline, M.party[3].far = nil, nil
look()
local oaths = group.oaths
check("nobody has it: amber on every ally, not on me", oaths.party1:IsShown() and oaths.party1.state == "missing" and oaths.party3.state == "missing" and oaths.player == nil)
USED = nil M.secureClick(oaths.party2.button)
check("a click gives it to that one", USED == "spell 1328548 on party2", USED)
M.party[2].auras[1328548] = { M.time + 3600, 3600 }
look()
check("then on that one only", oaths.party2.state == "on" and oaths.party1.state == "on" and group.wanted.party2.oath.left and not group.wanted.party1.oath.left)
local right, _, wide = M.rect(oaths.party2)
local bx, _, bw = M.rect(marks.party2.button)
check("beside the name, not under the other button", right >= bx + bw - 1.5, right .. " " .. bx + bw)
M.point(marks.party1.button)
local lx = M.rect(ns.Click.list)
local ox, _, ow = M.rect(oaths.party1)
check("the list does not hide it", ns.Click.list:IsShown() and (ns.Click.list.side ~= "right" or lx >= ox + ow - 0.1), ns.Click.list.side .. " " .. lx .. " " .. ox + ow)
M.point(nil) M.advance(1)
M.player.known[1328548] = nil M.fire("SPELLS_CHANGED") M.advance(1)

-- Righteous Fury
M.player.auras[FURY] = { M.time + 1800, 1800 }
expect("followed as soon as it is used", "aura:concentrationAura fury:righteousFury player:none party1:none party2:none party3:none")
M.player.auras[FURY] = { M.time + 200, 1800 }
check("about to end", look():find("fury:righteousFury!", 1, true) ~= nil)
M.player.auras[FURY] = { M.time + 5, 1800 } look() M.advance(5)
check("ended by itself: asked for", look():find("fury:none", 1, true) ~= nil)
check("one click", click("fury") == "spell " .. FURY .. " on player", USED)
look()
M.player.auras[FURY] = nil
look() M.advance(2)
check("taken off by the player: no longer asked for", look():find("fury", 1, true) == nil, look())
ns.db.fury = "always" ns.RequestRebuild()
check("always", look():find("fury:none", 1, true) ~= nil)
ns.db.fury = "never" M.player.auras[FURY] = { M.time + 1800, 1800 } ns.RequestRebuild()
check("never", look():find("fury", 1, true) == nil)
ns.db.fury = "auto"

-- In a fight, hidden HUD
M.setCombat(true) M.advance(2)
check("gone in a fight, nothing refused by the game", not marks.party1:IsShown() and not click("party1") and #M.blocked == 0, table.concat(M.blocked, " "))
M.setCombat(false)
check("back after it", look():find("party1", 1, true) ~= nil)
ns.db.alphaIdle = 0 ns.Fire("VISIBILITY") M.advance(1.1)
check("no invisible button under a hidden HUD", not marks.party1.button:IsShown() and group.frame.__alpha == 0)
ns.db.alphaIdle = 0.45 ns.Fire("VISIBILITY")

-- Moved with the mouse
ns.db.locked = false ns.Fire("LOCK", false) M.advance(0.1)
local handle = ns.Edit.RowHandles.group
check("a handle, and a full group as an example", handle and handle:IsShown() and marks.party4:IsShown() and not marks.party1.button:IsShown())
local l, b, w, h = M.rect(group.frame)
M.click(handle, "OnDragStart")
M.cursor.x, M.cursor.y = 200 + w / 2, 400 - h / 2
M.click(handle, "OnDragStop") M.advance(0.2)
ns.db.locked = true ns.Fire("LOCK", true) M.advance(1.1)
l, b, w, h = M.rect(group.frame)
check("stays where it was dropped", math.abs(l - 200) <= 1 and math.abs(b + h - 400) <= 1, l .. " " .. b + h)
bx = M.rect(marks.party1.button)
check("the buttons follow", math.abs(bx - 199) <= 1, bx)
ns.db.rowLayout.group.mode = "row" ns.RequestRebuild()
look()
local ax, ay = marks.aura:GetCenter()
local px, py = marks.party1:GetCenter()
check("as a row: icons side by side, without the names", ay == py and px > ax and not marks.party1.name:IsShown())
local text = ns.ExportSettings()
check("the habits are not in the text to share", not text:find("classBlessings"))
ns.ImportSettings(text)
check("but they are kept", ns.db.classBlessings and ns.db.classBlessings.WARRIOR == "blessingOfKings" and ns.db.rowLayout.group.mode == "row")
ns.db.modules.group = false ns.RequestRebuild()
check("switched off: the reminders take over", look() == "" and ns.ReminderOn("blessing"))
SlashCmdList["DURANDAL"]("diag")
BOOT.finish("group")
