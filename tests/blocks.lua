-- The target's cast and the aggro: above the HUD, or dropped anywhere.
TESTDIR, ADDONDIR = arg[1], arg[2]
dofile(TESTDIR .. "/boot.lua")
local M, check = MOCK, BOOT.check
BOOT.setup("protection")
local ns = BOOT.load()
M.fire("PLAYER_LOGIN")
M.advance(1)
local root, cast, aggro = ns.root, ns.modules.castbar.frame, ns.modules.threat.frame
local middle, top = root:GetCenter(), root:GetTop()
local function near(a, b) return math.abs(a - b) <= 1 end
local function drag(f, x, y)
    M.cursor.x, M.cursor.y = x, y
    f.__scripts.OnDragStart(f)
    f.__scripts.OnDragStop(f)
    M.advance(0.3)
end

-- As it always was: one above the other, over the HUD
check("the target's cast stands above the HUD", near(cast:GetBottom(), top + 5) and near(cast:GetRight(), root:GetRight()))
check("the aggro above it", near(aggro:GetBottom(), top + 5 + 12 + 4) and near(aggro:GetLeft(), root:GetLeft()), aggro:GetBottom() - top)
check("nothing there to catch the mouse", not cast.__mouse and not aggro.__mouse and M.visibleAlpha(cast) == 0 and M.visibleAlpha(aggro) == 0)

-- Moving with the mouse
SlashCmdList["DURANDAL"]("unlock") M.advance(0.3)
check("being moved: both show an example", M.visibleAlpha(cast) == 1 and M.visibleAlpha(aggro) == 1 and cast.__mouse and aggro.__mouse
    and cast.text.__text == ns.L.PART_castbar and aggro.text.__text == ns.L.PART_threat)
drag(cast, middle + 250, top + 90)
local cx, cy = cast:GetCenter()
check("dropped: it stays there", near(cx, middle + 250) and near(cy, top + 90), cx - middle .. "," .. cy - top)
check("the aggro comes down in its place", near(aggro:GetBottom(), top + 5), aggro:GetBottom() - top)
drag(aggro, middle - 260, top + 40)
local ax, ay = aggro:GetCenter()
check("the aggro too", near(ax, middle - 260) and near(ay, top + 40))
local handles = ns.Edit.RowHandles
check("each one has a handle once on its own", handles.castbar:IsShown() and handles.threat:IsShown())
local size = ns.db.sizes.castbar
cast.__scripts.OnMouseWheel(cast, 1) M.advance(0.2)
check("the wheel sets its size", ns.db.sizes.castbar == size + 1 and cast:GetHeight() == size + 1)

-- Both at the same place: their handles do not cover each other
local function box(f) return { f:GetLeft(), f:GetRight(), f:GetTop(), f:GetBottom() } end
local function meet(a, b) return a[1] < b[2] and b[1] < a[2] and a[4] < b[3] and b[4] < a[3] end
drag(aggro, middle + 250, top + 90)
check("same place: two handles, one above the other", handles.castbar:IsShown() and handles.threat:IsShown() and not meet(box(handles.castbar), box(handles.threat)))
drag(aggro, middle - 260, top + 40)
-- A small row beside the HUD, its handle wider than itself: it goes to the other
-- side, not up in the air
do
    local row = ns.RowLayout("items")
    row.mode, row.x, row.y = "row", -ns.db.width / 2 - 70, 24 + 3
    ns.RequestRebuild() M.advance(0.3)
    local h, f, main = handles.items, ns.modules.items.frame, nil
    for _, one in ipairs(M.frames) do if rawget(one, "doneText") then main = one end end
    check("wider than its row, and too close to the HUD's", h:GetWidth() > f:GetWidth() and f:GetLeft() + h:GetWidth() > main:GetLeft(), h:GetWidth() .. " " .. f:GetWidth())
    check("its handle goes over to the left, just above it", near(h:GetRight(), f:GetRight()) and near(h:GetBottom(), f:GetTop() + 3) and not meet(box(h), box(main)), h:GetBottom() - f:GetTop())
    row.mode, row.x, row.y = "stack", nil, nil
    ns.RequestRebuild() M.advance(0.3)
end

-- A fight: the examples go, the real ones come at the same place
M.setCombat(true) M.advance(0.3)
check("in a fight: no example left", M.visibleAlpha(cast) == 0 and M.visibleAlpha(aggro) == 0 and not cast.__mouse and not handles.castbar:IsShown())
M.target = { hostile = true, guid = "Creature-1" }
M.fire("PLAYER_TARGET_CHANGED")
M.target.cast = true M.advance(0.3)
cx, cy = cast:GetCenter()
check("a real cast shows where the block was dropped", M.visibleAlpha(cast) == 1 and near(cx, middle + 250) and near(cy, top + 90))
M.target.cast = nil M.advance(0.3)
check("then nothing", M.visibleAlpha(cast) == 0)
M.setCombat(false) M.advance(0.3)
check("the fight is over: the examples are back", M.visibleAlpha(cast) == 1 and cast.text.__text == ns.L.PART_castbar)
SlashCmdList["DURANDAL"]("lock") M.advance(0.3)
check("locked: nothing left on screen", M.visibleAlpha(cast) == 0 and M.visibleAlpha(aggro) == 0 and not cast.__mouse and not handles.threat:IsShown())
cx = cast:GetCenter()
check("and still in its place", near(cx, middle + 250), cx - middle)

-- Kept in the settings as a text
local text = ns.ExportSettings()
local x, y = ns.BlockPlace("threat")
ns.ResetSettings()
check("by default: above the HUD", ns.BlockPlace("castbar") == nil and ns.BlockPlace("threat") == nil)
ns.ImportSettings(text) M.advance(0.3)
local newX, newY = ns.BlockPlace("threat")
check("their places come with the settings as a text", ns.BlockPlace("castbar") ~= nil and newX == x and newY == y)

-- Right-click: back above the HUD, the place kept for the next time
SlashCmdList["DURANDAL"]("unlock") M.advance(0.3)
handles.castbar.__scripts.OnMouseUp(handles.castbar, "RightButton")
aggro.__scripts.OnMouseUp(aggro, "RightButton") M.advance(0.3)
check("right-click: back above the HUD", near(cast:GetBottom(), top + 5) and near(aggro:GetBottom(), top + 5 + size + 1 + 4), aggro:GetBottom() - top)
check("no handle of their own there", not handles.castbar:IsShown() and not handles.threat:IsShown())
ns.PutBlock("castbar", true) ns.RequestRebuild() M.advance(0.3)
check("on its own again: where it was", near((cast:GetCenter()), middle + 250))
SlashCmdList["DURANDAL"]("lock")
BOOT.finish("blocks")
