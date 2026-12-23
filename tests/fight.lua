-- The auras and blessings that stay in a fight (option), and the cleansing
-- beside each ally.
TESTDIR, ADDONDIR = arg[1], arg[2]
dofile(TESTDIR .. "/boot.lua")
local M, check = MOCK, BOOT.check
local BARE = arg[3] == "bare"                 -- a client without the secure handlers
if BARE then SecureHandlerWrapScript = nil end
BOOT.setup("shockadin")
BOOT.know({ 1328548 })
local ns = BOOT.load()
M.fire("PLAYER_LOGIN")
M.advance(1)
local fight, cleanse, group = ns.modules.fight, ns.modules.cleanse, ns.modules.group
local cells = fight.cells
local USED
M.onUse = function(kind, id, unit) USED = kind .. " " .. id .. " on " .. tostring(unit) end
local function near(a, b) return math.abs(a - b) <= 1.5 end
local function click(cell, which) USED = nil if cell and cell.button then M.secureClick(cell.button, which) end return USED end
M.party = { { name = "Tank", class = "WARRIOR", auras = {} }, { name = "Mage", class = "MAGE", auras = {} }, { name = "Late", class = "MAGE", auras = {} } }
M.player.auras[10293], M.player.auras[25290] = {}, { M.time + 3000, 3600 }
M.party[1].auras[1328548] = { M.time + 3000, 3600 }
M.fire("GROUP_ROSTER_UPDATE") M.advance(1.2)
check("not unless asked for", ns.defaults.groupCombat == false and cells.aura == nil and not fight.enabled)
local narrow = group.frame:GetWidth()
ns.db.groupCombat = true
ns.RequestRebuild() M.advance(1.2)
local before = {}
for _, line in ipairs(group.LINES) do if group.marks[line]:IsShown() then before[line] = { group.marks[line]:GetCenter() } end end
check("the panel at rest: nothing more", before.aura and before.fury and before.oath and before.party3 and M.visibleAlpha(fight.frame) == 0 and M.visibleAlpha(cleanse.frame) == 0)
local restSize, restEdge = group.marks.party2:GetWidth(), group.marks.party2.label.__points[1]
M.setCombat(true) M.advance(1)
local moved
for line, at in pairs(before) do
    local cx, cy = cells[line]:GetCenter()
    if not (near(cx, at[1]) and near(cy, at[2])) or cells[line].art.__alpha ~= 1 then moved = line end
end
check("each line at the same place in the fight", M.visibleAlpha(fight.frame) == 1 and moved == nil, moved)
check("the game draws the player's effects, on the right person", cells.aura.slot.box.unit == "player" and cells.party2.slot.box.unit == "party2" and cells.oath.slot.box.unit == "party1")
-- The same look as at rest: no sweep, the time in the same corner
local sweep, times = false, 0
for _, f in ipairs(M.frames) do
    local up = f.__parent
    while up and up ~= cells.party2.slot.button do up = up.__parent end
    if up and f.__kind == "Cooldown" then sweep = true end
end
check("no cooldown sweep over a blessing", not sweep)
check("the time in the same corner as at rest", cells.party2.time and cells.party2.time.__points[1][1] == restEdge[1] and cells.aura.time == nil and cells.aura.check ~= nil)
check("red underneath, seen once the effect is gone", cells.aura.art.wash:IsShown() and cells.party2.art.wash:IsShown())
check("Righteous Fury not used: grey underneath", cells.fury.art.__alpha == 1 and not cells.fury.art.wash:IsShown())
check("named as in the panel", cells.party1.name.__text == "Tank" and cells.oath.name.__text:match("Oath|r Tank$") ~= nil and cells.aura.name.__text ~= "")
check("a click gives the blessing", click(cells.party2) == "spell 25290 on party2", USED)
check("either button", click(cells.party2, "RightButton") == "spell 25290 on party2", USED)
check("Righteous Fury too", click(cells.fury) == "spell 25780 on player", USED)
check("an aura that is up is not cast again by mistake", click(cells.aura) == nil, USED)

-- Choosing another one: the mouse over it, as at rest
local function shown(cell)
    local out, frame = {}, cell.button and cell.button.list
    if not (frame and frame.__shown) then return "" end
    for _, b in ipairs(frame.buttons) do if b.__shown then out[#out + 1] = b.__attributes.spell .. "@" .. b.__attributes.unit end end
    return table.concat(out, " ")
end
local function pick(cell, n) USED = nil local b = cell.button.list.buttons[n] M.point(b) M.secureClick(b) return USED end
M.point(cells.party2.button)
if BARE then
    check("a client that cannot open lists in a fight: the click remains", shown(cells.party2) == "" and click(cells.party2) == "spell 25290 on party2")
else
    check("the mouse over a blessing in a fight: the others", shown(cells.party2) == "25291@party2 25290@party2 20217@party2", shown(cells.party2))
    local lx, ly, lw, lh = M.rect(cells.party2.button.list)
    local cx, cy, cw, ch = M.rect(cells.party2.button)
    check("beside the line, not over it", lx >= cx + cw - 1 or lx + lw <= cx + 1 or ly >= cy + ch - 1 or ly + lh <= cy + 1)
    local ox, oy, ow, oh = M.rect(cleanse.cells.party2)
    check("nor over the icon to cleanse that ally with", lx >= ox + ow - 1 or lx + lw <= ox + 1 or ly >= oy + oh - 1 or ly + lh <= oy + 1, lx .. " " .. ox + ow)
    check("one click on another one gives it", pick(cells.party2, 3) == "spell 20217 on party2", USED)
    check("and closes the list", shown(cells.party2) == "")
    M.point(cells.party1.button)
    M.point(cells.aura.button)
    check("one list at a time", shown(cells.party1) == "" and shown(cells.aura) == "10293@player 10301@player 19746@player", shown(cells.aura))
    check("another aura, even with one up", pick(cells.aura, 2) == "spell 10301 on player", USED)
    M.point(cells.oath.button)
    check("Oath of Light: the people", shown(cells.oath) == "1328548@player 1328548@party1 1328548@party2 1328548@party3", shown(cells.oath))
    check("by name", cells.oath.button.list.buttons[3].art.label.__text == "Mage")
    M.advance(0.5)
    check("open as long as the mouse is there", shown(cells.oath) ~= "")
    M.point(cells.oath.button.list.buttons[2]) M.advance(0.5)
    check("also from the icon to the list", shown(cells.oath) ~= "")
    M.point(nil) M.advance(0.2)
    check("a moment to come back", shown(cells.oath) ~= "")
    M.advance(0.3)
    check("then closed", shown(cells.oath) == "")
    M.point(cells.fury.button)
    check("nothing to choose for Righteous Fury", shown(cells.fury) == "")
    M.point(cells.party1.button)
end
check("nothing refused by the game", #M.blocked == 0 and (M.forbiddenHits or 0) == 0, table.concat(M.blocked, " "))
M.setCombat(false) M.advance(1.2)
check("closed with the fight", shown(cells.party1) == "")
M.point(nil)
M.setCombat(true) M.advance(1)
check("and not back with the next one", shown(cells.party1) == "")

-- Cleansing: beside each ally, always there
local bx, by = cleanse.cells.party2:GetCenter()
check("an icon to cleanse beside each ally, on the same line", M.visibleAlpha(cleanse.frame) == 1 and cleanse.cells.party2.art.__alpha > 0.2
    and near(by, before.party2[2]) and bx > before.party2[1] + 90, bx .. " " .. by)
check("after the name, not over it", not cleanse.cells.party2.name:IsShown() and not cleanse.cells.party2.art.badge:IsShown())
check("one click cleanses", click(cleanse.cells.party2) == "spell 4987 on party2", USED)
local l1, b1, w1, h1 = M.rect(cells.party2.button)
local l2 = M.rect(cleanse.cells.party2.button)
check("the two buttons do not overlap", l2 >= l1 + w1 - 1, l1 + w1 .. " " .. l2)
check("nothing refused by the game", #M.blocked == 0 and (M.forbiddenHits or 0) == 0, table.concat(M.blocked, " "))
M.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 1328548) M.advance(0.1)
check("Oath of Light given to someone else meanwhile: grey, not a false alarm", not cells.oath.art.wash:IsShown())
M.party[1].auras[1328548], M.party[2].auras[1328548] = nil, { M.time + 3600, 3600 }
M.setCombat(false) M.advance(1.2)
M.setCombat(true)
check("on the new one the next time", cells.oath.slot.box.unit == "party2" and cells.oath.art.wash:IsShown())
M.setCombat(false)
-- Set to grey: no red in a fight either, even for what was up when it began
ns.db.track.aura = "grey" M.advance(1.2)
M.setCombat(true) M.advance(0.2)
check("an aura set to grey: grey underneath", group.last.aura.state == "on" and cells.aura.art.__alpha == 1 and not cells.aura.art.wash:IsShown())
check("the others stay red", cells.party2.art.wash:IsShown())
M.setCombat(false)
ns.db.track.aura = "never" M.advance(1.2)
M.setCombat(true) M.advance(0.2)
check("hidden: not in the fight either, and its place is closed up", cells.aura.art.__alpha == 0 and cells.fury.art.__alpha == 1)
M.setCombat(false)
ns.db.track.aura = "red" M.advance(1.2)

-- Reported from the game: out of reach, the game casts it on the paladin instead
local told = 0
UIErrorsFrame = { AddMessage = function() told = told + 1 end }
M.setCombat(true) M.advance(0.3)
check("in reach: cast", click(cells.party2) == "spell 25290 on party2", USED)
M.party[2].far = true M.advance(0.3)
check("out of reach in a fight: nothing, and it is said", click(cells.party2) == nil and told == 1, tostring(USED) .. " " .. told)
check("nor cleansing", click(cleanse.cells.party2) == nil and told == 2, tostring(USED))
check("the others still work", click(cells.party1) ~= nil and click(cells.player) ~= nil)
if cells.party2.button.list then
    M.point(cells.party2.button) M.advance(0.2)
    USED = nil
    check("its list still opens, and gives nothing either", M.secureClick(cells.party2.button.list.buttons[1]) and USED == nil and told == 3, tostring(USED) .. " " .. told)
    M.point(nil) M.advance(1)
end
M.party[2].far = nil M.advance(0.3)
check("back in reach during the fight: cast", click(cells.party2) == "spell 25290 on party2" and click(cleanse.cells.party2) == "spell 4987 on party2", USED)
check("nothing refused by the game", #M.blocked == 0, table.concat(M.blocked, " "))
M.setCombat(false) M.advance(1.2)

-- As a row: under each ally
ns.db.rowLayout.group = { mode = "row", x = 150, y = -20 } ns.RequestRebuild() M.advance(1.2)
M.setCombat(true)
local px, py = cells.party1:GetCenter()
bx, by = cleanse.cells.party1:GetCenter()
check("as a row: under each ally", near(bx, px) and by < py - 22, bx .. " " .. by .. " / " .. px .. " " .. py)
M.setCombat(false)
ns.db.rowLayout.group = { mode = "column", x = 150, y = -20, perLine = 4 } ns.RequestRebuild() M.advance(1.2)
M.setCombat(true)
px = cells.party1:GetCenter()
local other = cells.aura:GetCenter()
bx = cleanse.cells.player:GetCenter()
check("several columns: room for it between them", bx > other and bx < px - 11, other .. " " .. bx .. " " .. px)
M.setCombat(false)
ns.db.rowLayout.group = { mode = "stack" }

-- Seen in game: an ally leaves during the fight
M.party = { { name = "Tank", class = "WARRIOR", auras = {} }, { name = "Mage", class = "MAGE", auras = { [1328548] = { M.time + 3000, 3600 } } }, { name = "Late", class = "MAGE", auras = {} } }
M.fire("GROUP_ROSTER_UPDATE") M.advance(1.2)
M.setCombat(true) M.advance(1)
check("before: everyone", cells.party3.art.__alpha == 1 and cells.party3.button:IsShown() and cells.oath.slot.box.unit == "party2")
M.plainNames = true                             -- allies can be told apart in the fight
table.remove(M.party, 1)
M.fire("GROUP_ROSTER_UPDATE") M.advance(0.3)
check("one leaves: a line less at once, the last one", cells.party3.art.__alpha == 0 and not cells.party3.name:IsShown() and cells.party2.art.__alpha == 1)
check("no button left where nobody stands", not cells.party3.button:IsShown() and cells.party2.button:IsShown())
check("nor to cleanse", cleanse.cells.party3.art.__alpha == 0 and not cleanse.cells.party3.button:IsShown())
check("the others have changed places: named again", cells.party1.name.__text == "Mage" and cells.party2.name.__text == "Late", cells.party1.name.__text)
check("Oath of Light goes on with the one who had it", cells.oath.slot.box.unit == "party1" and cells.oath.art.wash:IsShown(), cells.oath.slot.box.unit)
M.party = {}
M.fire("GROUP_ROSTER_UPDATE") M.advance(0.3)
check("all leave: only the player's lines", cells.party1.art.__alpha == 0 and cells.party2.art.__alpha == 0 and cells.player.art.__alpha == 1)
check("nobody has Oath of Light any more: grey, no name", not cells.oath.art.wash:IsShown() and cells.oath.name.__text == "" and not cells.oath.art.badge:IsShown())
check("nothing refused by the game", #M.blocked == 0 and (M.forbiddenHits or 0) == 0, table.concat(M.blocked, " "))
M.party = { { name = "Back", class = "MAGE", auras = {} } }
M.fire("GROUP_ROSTER_UPDATE") M.advance(0.3)
check("someone takes the place: back, with the button", cells.party1.art.__alpha == 1 and cells.party1.name.__text == "Back" and cells.party1.button:IsShown())
M.setCombat(false) M.advance(1.2)
M.plainNames = false                            -- the game hides who is who
M.party = { { name = "Tank", class = "WARRIOR", auras = {} }, { name = "Mage", class = "MAGE", auras = { [1328548] = { M.time + 3000, 3600 } } } }
M.fire("GROUP_ROSTER_UPDATE") M.advance(1.2)
M.setCombat(true) M.advance(1)
table.remove(M.party, 1)
M.fire("GROUP_ROSTER_UPDATE") M.advance(0.3)
check("names hidden: no guess about Oath of Light, no error", not cells.oath.art.wash:IsShown() and cells.party2.art.__alpha == 0 and cells.party1.art.__alpha == 1)
M.setCombat(false) M.advance(1.2)

M.party = {} M.fire("GROUP_ROSTER_UPDATE") ns.RequestRebuild() M.advance(1.2)
M.setCombat(true)
check("alone: only the player's lines", cells.player.art.__alpha == 1 and cells.party1.art.__alpha == 0 and not cells.party1.button:IsShown() and cleanse.cells.party1.art.__alpha == 0)
M.setCombat(false)

-- Seen in game: a row that grows to the left, moved with the mouse. It is drawn
-- with a full group then, much wider than what the fight keeps.
local function apart()                          -- how far the fight's lines are from those at rest
    M.setCombat(false) M.advance(1.2)
    local rest = {}
    for _, line in ipairs(group.LINES) do if group.marks[line]:IsShown() then rest[line] = { group.marks[line]:GetCenter() } end end
    M.setCombat(true) M.advance(0.2)
    local far = 0
    for line, at in pairs(rest) do
        local x, y = cells[line]:GetCenter()
        far = math.max(far, math.abs(x - at[1]), math.abs(y - at[2]))
        local button = cells[line].button
        if button and button:IsShown() then far = math.max(far, math.abs(button:GetCenter() - x)) end
    end
    far = math.max(far, math.abs(cleanse.cells.player:GetCenter() - rest.player[1]))
    M.setCombat(false) M.advance(0.2)
    return math.floor(far + 0.5)
end
local names = ns.db.groupNames
ns.db.groupNames = false                        -- the buttons are then as wide as the icons
for _, grow in ipairs({ "left", "right" }) do
    ns.db.rowLayout.group = { mode = "row", x = -150, y = -20, grow = grow } ns.RequestRebuild() M.advance(1.2)
    check("grows to the " .. grow .. ": in place in the fight", apart() == 0, apart())
    ns.db.locked = false ns.Fire("LOCK", false) M.advance(0.1) ns.RequestRebuild() M.advance(1.2)
    ns.db.locked = true ns.Fire("LOCK", true)
    check("after moving it: still in place", apart() == 0, apart())
    M.player.dead = true M.advance(1.2) ns.RequestRebuild() M.advance(0.2) M.player.dead = false
    check("after a layout while dead", apart() == 0, apart())
    ns.db.locked = false ns.Fire("LOCK", false) ns.RequestRebuild() M.advance(1.2)
    M.setCombat(true) M.advance(0.2) local inFight = cells.player:GetCenter() M.setCombat(false)
    ns.db.locked = true ns.Fire("LOCK", true) M.advance(1.2)
    check("a fight that starts while it is being moved", math.abs(inFight - group.marks.player:GetCenter()) < 1, inFight - group.marks.player:GetCenter())
end
ns.db.groupNames = names
ns.db.rowLayout.group = { mode = "stack" } ns.RequestRebuild() M.advance(1.2)
ns.db.modules.cleanse = false ns.RequestRebuild() M.advance(1.2)
check("without cleansing: no room lost", near(group.frame:GetWidth(), narrow))
M.setCombat(true) M.advance(1)
check("and nothing drawn for it", M.visibleAlpha(cleanse.frame) == 0 and M.visibleAlpha(fight.frame) == 1)
M.setCombat(false)
ns.db.groupCombat, ns.db.modules.cleanse = false, true ns.RequestRebuild() M.advance(1.2)
M.setCombat(true)
check("back to cleansing only, in place of the panel", M.visibleAlpha(fight.frame) == 0 and click(cells.player) == nil and near(select(1, cleanse.cells.player:GetCenter()), before.aura[1])
    and near(select(2, cleanse.cells.player:GetCenter()), before.aura[2]) and click(cleanse.cells.player) == "spell 4987 on player", USED)
M.setCombat(false)
SlashCmdList["DURANDAL"]("diag")
BOOT.finish("fight" .. (BARE and " bare" or ""))
