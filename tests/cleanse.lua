-- In a fight: the allies that can be cleansed, in place of the blessings.
TESTDIR, ADDONDIR = arg[1], arg[2]
dofile(TESTDIR .. "/boot.lua")
local M, check = MOCK, BOOT.check
BOOT.setup("shockadin")
local ns = BOOT.load()
M.fire("PLAYER_LOGIN")
M.advance(1)
local cleanse = ns.modules.cleanse
local cells, group = cleanse.cells, ns.modules.group
local USED
M.onUse = function(kind, id, unit) USED = kind .. " " .. id .. " on " .. tostring(unit) end
local function near(a, b) return math.abs(a - b) <= 1.5 end
local function click(unit, which) USED = nil if cells[unit].button then M.secureClick(cells[unit].button, which) end return USED end

M.party = { { name = "Tank", class = "WARRIOR", auras = {} }, { name = "Mage", class = "MAGE", auras = {} } }
M.fire("GROUP_ROSTER_UPDATE") M.advance(1.2)
check("the game draws the effect of each one", cells.party1.removable and cells.party4.removable and cells.party1.removable.box.unit == "party1" and not cells.party1.mine)
check("nothing at rest: the blessings are there", M.visibleAlpha(cleanse.frame) == 0 and not cleanse.holder:IsShown() and group.marks.party1:IsShown())
check("no click either", click("party1") == nil)
M.setCombat(true) M.advance(1)
check("in a fight: the cells take their place", M.visibleAlpha(cleanse.frame) == 1 and not group.marks.party1:IsShown())
check("one for each member of the group", cells.player.art.__alpha > 0 and cells.party2.art.__alpha > 0 and cells.party3.art.__alpha == 0)
check("named, with the class", cells.party2.name:IsShown() and cells.party2.name.__text == "Mage" and cells.party2.art.badge:IsShown())
check("dim: nothing stands out until the game draws something", cells.party1.art.__alpha < 0.4)
check("a click cleanses that one", click("party2") == "spell 4987 on party2", USED)
check("only on those who are there", cells.party3.button == nil)
check("nothing refused by the game", #M.blocked == 0 and (M.forbiddenHits or 0) == 0, table.concat(M.blocked, " "))
local x, y = M.rect(cells.player)
local gx, _, _, _ = M.rect(group.frame)
check("where the panel starts", near(x, gx), x .. " " .. gx)
M.party[3] = { name = "Late", class = "MAGE", auras = {} }
M.fire("GROUP_ROSTER_UPDATE") M.advance(0.5)
check("someone joins in the fight: seen, nothing refused", cells.party3.art.__alpha > 0 and #M.blocked == 0, table.concat(M.blocked, " "))
M.setCombat(false) M.advance(1.2)
check("a click for them afterwards", cells.party3.button ~= nil and cells.party3.button.__attributes.unit1 == "party3")
check("gone after the fight", M.visibleAlpha(cleanse.frame) == 0 and not cleanse.holder:IsShown())

-- Purify until Cleanse is learnt
M.player.known[4987] = nil BOOT.know({ 1152 }) M.fire("SPELLS_CHANGED") M.advance(1.2)
M.setCombat(true)
check("Purify before Cleanse", click("party1") == "spell 1152 on party1", USED)
M.setCombat(false) M.advance(1)

-- Follows the panel
local function same(label)
    M.advance(1.2)
    local a, b = {}, {}
    for _, unit in ipairs({ "player", "party1", "party2", "party3" }) do
        local cx, cy = cells[unit]:GetCenter()
        a[#a + 1] = math.floor(cx) .. "," .. math.floor(cy)
        local bx, by, bw, bh = M.rect(cells[unit].button)
        b[#b + 1] = cx >= bx and cx <= bx + bw and cy >= by and cy <= by + bh
    end
    local over = true
    for _, one in ipairs(b) do over = over and one end
    check(label .. ": each button on its cell", over, table.concat(a, " "))
end
same("column")
ns.db.rowLayout.group = { mode = "row", x = 150, y = -20 } ns.RequestRebuild()
same("row")
local p, q = cells.player:GetCenter(), cells.party1:GetCenter()
check("side by side, with room for the names", q - p >= 48 and cells.party1.name.__points[1][3] == "BOTTOM")
ns.SetGrowth("group", "left") ns.RequestRebuild()
same("to the left")
p, q = cells.player:GetCenter(), cells.party1:GetCenter()
check("towards the left", q < p)

ns.db.cleanse = false ns.RequestRebuild() M.advance(1)
M.setCombat(true)
check("switched off", M.visibleAlpha(cleanse.frame) == 0 and not cells.party1.button:IsShown())
M.setCombat(false)
ns.db.cleanse = true
M.player.known[1152] = nil M.fire("SPELLS_CHANGED") M.advance(1)
M.setCombat(true)
check("no spell for it yet: nothing", M.visibleAlpha(cleanse.frame) == 0)
M.setCombat(false)

-- Every line of the panel stays, when asked for
check("not unless asked for", ns.defaults.groupCombat == false and cells.aura == nil)
BOOT.know({ 4987, 1328548 }) M.fire("SPELLS_CHANGED") M.advance(1)
ns.db.rowLayout.group = { mode = "stack" }
ns.db.groupCombat = true
M.player.auras[10293], M.player.auras[25290] = {}, { M.time + 3000, 3600 }
M.party[1].auras[1328548] = { M.time + 3000, 3600 }
ns.RequestRebuild() M.advance(1.2)
local before = {}
for _, line in ipairs(group.LINES) do if group.marks[line]:IsShown() then before[line] = { group.marks[line]:GetCenter() } end end
check("the panel at rest: unchanged", before.aura and before.fury and before.oath and before.party3 and M.visibleAlpha(cleanse.frame) == 0)
M.setCombat(true) M.advance(1)
local moved
for line, at in pairs(before) do
    local cx, cy = cells[line]:GetCenter()
    if not (near(cx, at[1]) and near(cy, at[2])) or cells[line].art.__alpha ~= 1 then moved = line end
end
check("each line at the same place in the fight", M.visibleAlpha(cleanse.frame) == 1 and moved == nil, moved)
check("the game draws the player's effects, on the right person", cells.aura.mine.box.unit == "player" and cells.party2.mine.box.unit == "party2" and cells.oath.mine.box.unit == "party1")
check("red underneath, seen once the effect is gone", cells.aura.art.wash:IsShown() and cells.party2.art.wash:IsShown())
check("Righteous Fury not used: grey underneath", cells.fury.art.__alpha == 1 and not cells.fury.art.wash:IsShown())
check("what can be removed comes over the blessing", cells.party1.removable.box.__level > cells.party1.mine.box.__level + 5)
check("named as in the panel", cells.party1.name.__text == "Tank" and cells.oath.name.__text:match("Oath|r Tank$") ~= nil and cells.aura.name.__text ~= "")
check("left click cleanses", click("party2") == "spell 4987 on party2", USED)
check("right click gives the blessing", click("party2", "RightButton") == "spell 25290 on party2", USED)
check("nothing to cleanse on the lines of the player's own effects", click("fury") == "spell 25780 on player", USED)
check("an aura that is up is not cast again by mistake", click("aura") == nil, USED)
check("nothing refused by the game", #M.blocked == 0 and (M.forbiddenHits or 0) == 0, table.concat(M.blocked, " "))
M.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 1328548) M.advance(0.1)
check("Oath of Light given to someone else meanwhile: grey, not a false alarm", not cells.oath.art.wash:IsShown())
M.party[1].auras[1328548], M.party[2].auras[1328548] = nil, { M.time + 3600, 3600 }
M.setCombat(false) M.advance(1.2)
M.setCombat(true)
check("on the new one the next time", cells.oath.mine.box.unit == "party2" and cells.oath.art.wash:IsShown())
M.setCombat(false)
M.party = {} M.fire("GROUP_ROSTER_UPDATE") M.advance(1.2)
M.setCombat(true)
check("alone: only the player's lines", cells.player.art.__alpha == 1 and cells.party1.art.__alpha == 0 and not cells.party1.button:IsShown())
M.setCombat(false)
ns.db.cleanse = false ns.RequestRebuild() M.advance(1.2)
M.setCombat(true)
check("without cleansing: left click gives", click("player") == "spell 25290 on player", USED)
check("and the game draws nothing to remove", not cells.player.removable.on)
M.setCombat(false)
ns.db.groupCombat, ns.db.cleanse = false, true ns.RequestRebuild() M.advance(1.2)
M.setCombat(true)
check("back to cleansing only", cells.aura.art.__alpha == 0 and not cells.player.mine.on and cells.player.removable.on and cells.player.art.__alpha < 0.4 and click("player") == "spell 4987 on player", USED)
M.setCombat(false)
SlashCmdList["DURANDAL"]("diag")
BOOT.finish("cleanse")
