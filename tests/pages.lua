-- Every page of "My HUD", for a paladin who starts out and for other builds: no
-- error, cards that fill their lines, and no page to scroll.
TESTDIR, ADDONDIR = arg[1], arg[2]
dofile(TESTDIR .. "/boot.lua")
local M, check = MOCK, BOOT.check
local kind = arg[3]
if kind == "new" then
    M.player.level, M.noTraits = 1, true
    BOOT.know({ 635, 20154 })
else
    BOOT.setup(kind)
end
M.locale = arg[4]
local ns = BOOT.load()
M.fire("PLAYER_LOGIN") M.advance(1)
SlashCmdList["DURANDAL"]("") M.advance(0.1)
local function visible(f) while f and f ~= UIParent do if not f.__shown then return false end f = f.__parent end return true end
local function part(key)
    for _, f in ipairs(M.frames) do if rawget(f, "key") == key and rawget(f, "mark") and visible(f) then return f end end
end
-- The scrolling area of the settings: its size, and the height of what it holds.
local function area()
    for _, f in ipairs(M.frames) do
        if f.__kind == "ScrollFrame" and rawget(f, "child") and visible(f) then return f:GetWidth() - 6, f:GetHeight(), f.child:GetHeight() end
    end
end
local highest, which = 0, nil
local function look(what)
    for _, key in ipairs({ "castbar", "threat", "buffs", "tiles", "seal", "mana", "swing", "main", "util", "items", "prep", "trinket", "group" }) do
        local button = part(key)
        if button then
            M.click(button) M.advance(0.1)
            local width, room, height = area()
            local lines, wrong = {}, nil          -- [block, height of the line] = width used
            for _, f in ipairs(M.frames) do
                if rawget(f, "spec") and visible(f) then
                    local at = tostring(f.__parent) .. f.__points[1][5]
                    lines[at] = (lines[at] or -8) + f:GetWidth() + 8
                    if (f.name.__text or "") == "" then wrong = "a card without a name" end
                    M.click(f, "OnEnter") M.click(f, "OnLeave")
                end
            end
            for _, used in pairs(lines) do if math.abs(used - width) > 0.1 then wrong = used end end
            check(key .. what, wrong == nil, wrong)
            check(key .. what .. ": nothing to scroll", height <= room, math.ceil(height) .. " for " .. room)
            if height > highest then highest, which = height, key .. what end
        end
    end
end
look("")
-- As someone who changed everything: rows apart, icons chosen by hand.
for _, layout in pairs(ns.db.rowLayout) do layout.mode, layout.x, layout.y = "row", 100, -50 end
for key in pairs(ns.SPELLS) do ns.BuildDB().spells[key] = true end
ns.db.groupCombat, ns.db.track.fury = true, "red"
ns.RequestRebuild() M.advance(0.2)
look(", all apart")
ns.db.modules.group = false ns.RequestRebuild() M.advance(0.2)
look(", without the panel")
print("       highest page: " .. tostring(which) .. ", " .. math.ceil(highest))
BOOT.finish("pages " .. kind)
