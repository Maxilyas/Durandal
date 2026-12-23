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
    for _, line in ipairs({ "aura", "fury", "oath", "player", "party1", "party2", "party3", "party4" }) do
        local mark = marks[line]
        if mark:IsShown() then
            local active = group.wanted[line].active
            out[#out + 1] = line .. ":" .. (active or mark.state == "off" and "off" or "none") .. (mark.state == "low" and "!" or "") .. (mark.__alpha < 1 and "~" or "")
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

expect("alone: the aura and me", "aura:none fury:off player:none")
check("the reminders on the left leave them to the panel", not ns.ReminderOn("blessing") and not ns.ReminderOn("aura"))
check("one click for the aura", click("aura") == "spell " .. RETRIBUTION .. " on player", USED)
check("one for the blessing", click("player") == "spell " .. WISDOM .. " on player", USED)
expect("both on", "aura:retributionAura fury:off player:blessingOfWisdom")
check("an active aura is not cast again by mistake", marks.aura.idle and click("aura") == nil)

-- As in game: Kings from a paladin who is not in the group, so without a caster
M.player.auras[WISDOM] = nil
M.player.auras[KINGS] = { M.time + 3000, 3600, "nobody" }
expect("the blessing of another paladin is not mine", "aura:retributionAura fury:off player:none")
M.player.auras[DEVOTION] = { nil, 0, "party1" }
expect("nor their aura", "aura:retributionAura fury:off player:none")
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
expect("it replaces the first", "aura:concentrationAura fury:off player:none")

-- A group
M.party = { { name = "Tank", class = "WARRIOR", auras = {} }, { name = "Mage", class = "MAGE", auras = {} }, { name = "Other", class = "PALADIN", auras = { [MIGHT] = { M.time + 3000, 3600, "nobody" } } } }
M.fire("GROUP_ROSTER_UPDATE")
expect("each ally has a line", "aura:concentrationAura fury:off player:none party1:none party2:none party3:none")
check("by name, in the colour of the class", marks.party1.name.__text == "Tank" and marks.party1.name:IsShown())
check("Might for a warrior, on the warrior", click("party1") == "spell " .. MIGHT .. " on party1", USED)
check("Wisdom for a mage", click("party2") == "spell " .. WISDOM .. " on party2", USED)
expect("seen on each of them", "aura:concentrationAura fury:off player:none party1:blessingOfMight party2:blessingOfWisdom party3:none")
check("with the time left", marks.party1.label.__text == "60m", marks.party1.label.__text)
M.point(marks.party1.button)
M.point(list.buttons[3])
USED = nil M.secureClick(list.buttons[3])
M.point(nil)
check("Kings instead, from the list, on that ally", USED == "spell " .. KINGS .. " on party1", USED)
M.party[1].auras = {}
expect("worn off", "aura:concentrationAura fury:off player:none party1:none party2:blessingOfWisdom party3:none")
check("the same is offered again", marks.party1.choice.value == "blessingOfKings")
M.party[1] = { name = "Another", class = "WARRIOR", auras = {} }
look()
check("and to another warrior", marks.party1.choice.value == "blessingOfKings")
M.party[2].auras[WISDOM][1] = M.time + 200
M.party[3].far = true M.party[1].offline = true
expect("about to end; out of reach; offline", "aura:concentrationAura fury:off player:none party1:none~ party2:blessingOfWisdom! party3:none~")
check("right click: the next one, without casting", click("party2", "RightButton") == nil and marks.party2.choice.value == "blessingOfKings")

-- Oath of Light: one person at a time, the player included
check("no line for it without the talent", not marks.oath:IsShown())
BOOT.know({ 1328548 }) M.fire("SPELLS_CHANGED") M.advance(1)
M.party[1].offline, M.party[3].far = nil, nil
look()
check("nobody has it: red, for me when there is no tank", marks.oath:IsShown() and marks.oath.state == "missing" and marks.oath.wash:IsShown() and marks.oath.choice.unit == "player")
M.party[1].role = "TANK"
look()
check("else for the tank", marks.oath.choice.unit == "party1" and marks.oath.name.__text == "|cffffffffOath|r Another", marks.oath.name.__text)
-- As in game: the player has given it to themselves
M.player.auras[1328548] = { M.time + 3000, 3600 }
look()
check("on me: seen, with the time and who has it", marks.oath.state == "on" and marks.oath.who == "player" and marks.oath.label.__text == "50m" and marks.oath.name.__text:match("Oath|r Someone$"), marks.oath.label.__text)
M.point(marks.oath.button)
check("the mouse over it: everyone", list:IsShown() and shown() == "spell:1328548@player spell:1328548@party1 spell:1328548@party2 spell:1328548@party3", shown())
check("a tick on the one who has it", list.buttons[1].art.check:IsShown() and not list.buttons[2].art.check:IsShown())
check("told apart by class and name", list.buttons[3].art.label.__text == "Mage" and list.buttons[2].art.label.__text == "Anot", list.buttons[2].art.label.__text)
M.point(list.buttons[3])
USED = nil M.secureClick(list.buttons[3])
check("one click gives it to someone else", USED == "spell 1328548 on party2", USED)
M.point(nil)
M.player.auras[1328548] = nil M.party[2].auras[1328548] = { M.time + 3600, 3600 }
look()
check("then on that one", marks.oath.who == "party2" and marks.oath.active == "Mage" and marks.oath.name.__text:match("Oath|r Mage$"))
ns.db.track.oath = "never"
look()
check("can be switched off", not marks.oath:IsShown())
ns.db.track.oath = "red"
M.party[2].auras[1328548] = nil
M.player.known[1328548] = nil M.fire("SPELLS_CHANGED") M.advance(1)

-- What is up is told apart from what is not
M.party[2].auras[WISDOM] = { M.time + 3000, 3600 }
look()
check("an active aura: gold edge and a tick", marks.aura.state == "on" and marks.aura.check:IsShown() and not marks.aura.wash:IsShown())
check("no blessing: a red veil", marks.player.state == "missing" and marks.player.wash:IsShown() and not marks.player.check:IsShown())
check("a blessing has its time instead of a tick", not marks.party2.check:IsShown() and marks.party2.label.__text ~= "")
check("Righteous Fury not used: grey, no alarm", marks.fury.state == "off" and not marks.fury.wash:IsShown())
check("the class in the corner", marks.party1.badge:IsShown() and not marks.aura.badge:IsShown())
ns.db.groupClass = false look()
check("unless switched off", not marks.party1.badge:IsShown())
ns.db.groupClass = true
M.point(marks.aura.button)
local ticks = {}
for i, b in ipairs(list.buttons) do if b.__shown and b.art.check:IsShown() then ticks[#ticks + 1] = b.choice.value end end
check("in the list of auras too", #ticks == 1 and ticks[1] == "concentrationAura", table.concat(ticks, " "))
M.point(nil) M.advance(1)

-- Righteous Fury
M.player.auras[FURY] = { M.time + 1800, 1800 }
expect("followed as soon as it is used", "aura:concentrationAura fury:righteousFury player:none party1:none party2:blessingOfWisdom party3:none")
M.player.auras[FURY] = { M.time + 200, 1800 }
check("about to end", look():find("fury:righteousFury!", 1, true) ~= nil)
M.player.auras[FURY] = { M.time + 5, 1800 } look() M.advance(5)
check("ended: grey, no alarm by default, whatever the build", look():find("fury:off", 1, true) ~= nil and not marks.fury.wash:IsShown())
check("one click", click("fury") == "spell " .. FURY .. " on player", USED)
look()
M.player.auras[FURY] = nil

-- Every line has the same choice: red, grey or none
M.player.known[1328548] = true M.fire("SPELLS_CHANGED") M.advance(1)
local auras = {}
for id, one in pairs(M.player.auras) do auras[id] = one end
local EFFECTS = { aura = { CONCENTRATION, "aura" }, fury = { FURY, "fury" }, oath = { 1328548, "oath" }, blessing = { WISDOM, "player" } }
for _, kind in ipairs(ns.TRACK_ORDER) do
    local id, mark, was = EFFECTS[kind][1], marks[EFFECTS[kind][2]], ns.db.track[kind]
    local got = {}
    for _, how in ipairs(ns.TRACKED[kind]) do
        ns.db.track[kind] = how
        for _, up in ipairs({ false, true }) do
            M.player.auras[id] = up and { M.time + 1800, 1800 } or nil
            look()
            got[#got + 1] = mark:IsShown() and mark.state .. (mark.wash:IsShown() and "+veil" or "") or "none"
        end
    end
    local want = "missing+veil on off on" .. (kind ~= "blessing" and " none none" or "")
    check(kind .. ": red, grey" .. (kind ~= "blessing" and ", hidden" or ""), table.concat(got, " ") == want, table.concat(got, " "))
    ns.db.track[kind], M.player.auras[id] = was, auras[id]
end
check("grey only for Righteous Fury unless changed", ns.db.track.aura == "red" and ns.db.track.fury == "grey" and ns.db.track.oath == "red" and ns.db.track.blessing == "red")
M.player.known[1328548] = nil M.fire("SPELLS_CHANGED") M.advance(1)
look()

-- Reported from the game: out of reach, the game casts it on the paladin instead
local told, choices = 0, ns.db.classBlessings
ns.db.classBlessings = {}
UIErrorsFrame = { AddMessage = function() told = told + 1 end }
M.party[2].auras[WISDOM] = nil look()
check("in reach: cast on the ally", click("party2") == "spell " .. WISDOM .. " on party2", USED)
for what, sign in pairs({ ["out of reach"] = "far", dead = "dead", offline = "offline", ["in another place"] = "elsewhere" }) do
    M.party[2].auras[WISDOM], M.party[2][sign] = nil, true
    told = 0 M.advance(0.2)
    check(what .. ": a click does nothing, and says so", click("party2") == nil and told == 1, tostring(USED) .. " " .. told)
    M.point(marks.party2.button)
    local first = list.buttons[1]
    USED = nil M.secureClick(first)
    check(what .. ": nor from the list", USED == nil and told == 2, tostring(USED))
    M.point(nil) M.advance(1)
    check(what .. ": right click still chooses", marks.party2.next ~= nil and (function() local following = marks.party2.next.value click("party2", "RightButton") look() return marks.party2.choice.value == following end)())
    M.party[2][sign] = nil
    marks.party2.Remember("blessingOfWisdom") look()
end
check("back in reach: cast again", click("party2") == "spell " .. WISDOM .. " on party2", USED)
M.party[2].auras[WISDOM] = { M.time + 3000, 3600 }
check("oneself: never out of reach", (function() M.player.auras[WISDOM] = nil look() return click("player") end)() == "spell " .. WISDOM .. " on player", USED)
M.player.auras[WISDOM] = nil ns.db.classBlessings = choices look()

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
local bx = M.rect(marks.party1.button)
check("the buttons follow", math.abs(bx - 199) <= 1, bx)
ns.db.rowLayout.group.mode = "row" ns.RequestRebuild()
look()
local ax, ay = marks.aura:GetCenter()
local px, py = marks.party1:GetCenter()
check("as a row: icons side by side, the names under them", ay == py and px > ax and marks.party1.name:IsShown() and marks.party1.name.__points[1][3] == "BOTTOM")
check("with room for each name", px - ax >= 48, px - ax)
check("short words for the player's own effects", marks.aura.name.__text == ns.L.MARK_aura and marks.fury.name.__text == ns.L.MARK_fury, marks.aura.name.__text)
M.player.known[1328548] = true M.party[1].auras[1328548] = { M.time + 3000, 3600 } M.fire("SPELLS_CHANGED") M.advance(1) look()
check("Oath of Light says so under the name, the blessing of the same ally does not", marks.oath.tag and marks.oath.tag:IsShown() and marks.oath.name.__text == marks.party1.name.__text and marks.party1.tag == nil)
M.party[1].auras[1328548] = nil M.player.known[1328548] = nil M.fire("SPELLS_CHANGED") M.advance(1) look()
ns.db.groupNames = false look()
check("or without the names, closer", not marks.party1.name:IsShown() and select(1, marks.party1:GetCenter()) - select(1, marks.aura:GetCenter()) < px - ax)
ns.db.groupNames = true
-- Towards the left: the right edge stays
ns.db.rowLayout.group.mode, ns.db.rowLayout.group.perLine = "column", 3 ns.RequestRebuild() look()
local gl, _, gw = M.rect(group.frame)
check("columns towards the right", select(1, marks.party1:GetCenter()) > select(1, marks.aura:GetCenter()))
ns.SetGrowth("group", "left") ns.RequestRebuild() look()
local hl, _, hw = M.rect(group.frame)
check("towards the left: the panel does not move, its columns change sides", math.abs(hl - gl) <= 1 and select(1, marks.party1:GetCenter()) < select(1, marks.aura:GetCenter()), hl .. " " .. gl)
M.party[4] = { name = "New", class = "MAGE", auras = {} } M.fire("GROUP_ROSTER_UPDATE") look()
local il, _, iw = M.rect(group.frame)
check("one more ally: the right edge stays", math.abs(il + iw - hl - hw) <= 1, il + iw .. " " .. hl + hw)
ns.SetGrowth("group", nil) ns.db.rowLayout.group.mode = "row" ns.RequestRebuild()
local text = ns.ExportSettings()
check("the habits are not in the text to share", not text:find("classBlessings"))
ns.ImportSettings(text)
check("but they are kept", ns.db.classBlessings and ns.db.classBlessings.WARRIOR == "blessingOfKings" and ns.db.rowLayout.group.mode == "row")
ns.db.modules.group = false ns.RequestRebuild()
check("switched off: the reminders take over", look() == "" and ns.ReminderOn("blessing"))
SlashCmdList["DURANDAL"]("diag")
BOOT.finish("group")
