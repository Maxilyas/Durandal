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
check("the game draws the effect of each one", cells.party1.slot and cells.party4.slot and cells.party1.slot.box.unit == "party1")
check("nothing at rest: the blessings are there", M.visibleAlpha(cleanse.frame) == 0 and not ns.Click.arena:IsShown() and group.marks.party1:IsShown())
check("no click either", click("party1") == nil)
M.setCombat(true) M.advance(1)
check("in a fight: the cells take their place", M.visibleAlpha(cleanse.frame) == 1 and not group.marks.party1:IsShown())
check("one for each member of the group", cells.player.art.__alpha > 0 and cells.party2.art.__alpha > 0 and cells.party3.art.__alpha == 0)
check("named, with the class", cells.party2.name:IsShown() and cells.party2.name.__text == "Mage" and cells.party2.art.badge:IsShown())
check("dim, in its own colours: nothing stands out until the game draws something", cells.party1.art.__alpha < 0.8 and not cells.party1.art.icon.__gray)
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
check("a click for them afterwards", cells.party3.button ~= nil and cells.party3.button.__attributes.unit == "party3")
check("gone after the fight", M.visibleAlpha(cleanse.frame) == 0 and not ns.Click.arena:IsShown())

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

ns.db.modules.cleanse = false ns.RequestRebuild() M.advance(1)
M.setCombat(true)
check("switched off", M.visibleAlpha(cleanse.frame) == 0 and not cells.party1.button:IsShown())
M.setCombat(false)
ns.db.modules.cleanse = true
M.player.known[1152] = nil M.fire("SPELLS_CHANGED") M.advance(1)
M.setCombat(true)
check("no spell for it yet: nothing", M.visibleAlpha(cleanse.frame) == 0)
M.setCombat(false)

-- On its own: a column, moved with the mouse
BOOT.know({ 4987 }) M.fire("SPELLS_CHANGED") M.advance(1)
ns.db.rowLayout.group = { mode = "stack" }
ns.db.rowLayout.cleanse.mode = "column"
ns.db.sizes.cleanse = 30
ns.RequestRebuild() M.advance(1.2)
M.setCombat(true) M.advance(1)
local cx, cy = cells.player:GetCenter()
local _, _, pw = M.rect(cells.player)
check("a column of its own, with its size", M.visibleAlpha(cleanse.frame) == 1 and pw == 30 and cx > ({ M.rect(group.frame) })[1] + 90)
M.setCombat(false) M.advance(1)
check("not at rest", M.visibleAlpha(cleanse.frame) == 0)
ns.db.locked = false ns.Fire("LOCK", false) M.advance(1)
local handle = ns.Edit.RowHandles.cleanse
check("while moving the HUD: shown as with a full group, with a handle", handle and handle:IsShown() and M.visibleAlpha(cleanse.frame) == 1 and cells.party4.art.__alpha > 0.5)
M.click(handle, "OnDragStart")
M.cursor.x, M.cursor.y = 300, 300
M.click(handle, "OnDragStop") M.advance(0.3)
ns.db.locked = true ns.Fire("LOCK", true) M.advance(1.2)
local fx, fy, fw, fh = M.rect(cleanse.frame)
check("stays where it was dropped", near(fx + fw / 2, 300) and near(fy + fh / 2, 300), fx .. " " .. fy)
same("on its own")
M.setCombat(true)
check("and hidden places are not clicked", click("party1") == "spell 4987 on party1" and not (cells.party4.button and cells.party4.button:IsShown()), USED)
check("nothing refused by the game", #M.blocked == 0 and (M.forbiddenHits or 0) == 0, table.concat(M.blocked, " "))
M.setCombat(false)
local text = ns.ExportSettings()
ns.db.rowLayout.cleanse = { mode = "stack" }
ns.ImportSettings(text) M.advance(0.5)
check("kept in the settings to share", ns.RowLayout("cleanse").mode == "column" and ns.db.sizes.cleanse == 30)
SlashCmdList["DURANDAL"]("diag")
BOOT.finish("cleanse")
