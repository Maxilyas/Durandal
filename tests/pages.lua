-- Every page of "My HUD" and the Appearance page, for a paladin who starts out and
-- for other builds: no error, cards that fill their lines, and no page to scroll.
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
-- From the list under the drawing: it has every part.
local function opener(key)
    for _, f in ipairs(M.frames) do if rawget(f, "opens") == key and visible(f) then return f end end
end
-- The scrolling area of the settings: its size, and the height of what it holds.
local function area()
    for _, f in ipairs(M.frames) do
        if f.__kind == "ScrollFrame" and rawget(f, "child") and visible(f) then return f:GetWidth() - 6, f:GetHeight(), f.child:GetHeight() end
    end
end
local highest, which = 0, nil
local function measure(name)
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
    check(name, wrong == nil, wrong)
    check(name .. ": nothing to scroll", height <= room, math.ceil(height) .. " for " .. room)
    if height > highest then highest, which = height, name end
end
local function look(what)
    for _, key in ipairs({ "castbar", "threat", "buffs", "tiles", "seal", "mana", "swing", "main", "util", "items", "prep", "trinket", "group", "cleanse" }) do
        local button = opener(key)
        -- For a tank only, and for who can remove something.
        check(key .. what .. ": in the list", button ~= nil or key == "threat" and kind ~= "protection" or key == "cleanse" and ns.modules.cleanse.Spell() == nil)
        if button then
            M.click(button) M.advance(0.1)
            measure(key .. what)
        end
    end
end
-- The page behind each "+": as high as it gets, with a full spellbook.
local function lookBehind(what)
    M.book = { { "First Aid", 10846 }, { "Cooking", 2550 }, { "Fishing", 7620 }, { "Mining", 2575 }, { "Smelting", 2656 }, { "Find Minerals", 2580 },
        { "Blacksmithing", 2018 }, { "Sense Undead", 5502 } }
    ns.RequestRebuild() M.advance(0.2)
    for _, key in ipairs({ "main", "util", "items" }) do
        M.click(opener("mana")) M.advance(0.1)
        M.click(opener(key)) M.advance(0.1)
        local plus
        for _, f in ipairs(M.frames) do if rawget(f, "adds") == key and visible(f) then plus = f end end
        check("+ of " .. key .. what .. ": there", plus ~= nil)
        if plus then M.click(plus) M.advance(0.1) measure("+ of " .. key .. what) end
    end
    M.book = nil
    ns.RequestRebuild() M.advance(0.2)
end
look("")
lookBehind("")
-- As someone who changed everything: rows apart, icons chosen by hand.
for _, layout in pairs(ns.db.rowLayout) do layout.mode, layout.x, layout.y = "row", 100, -50 end
for key in pairs(ns.SPELLS) do ns.BuildDB().spells[key] = true end
ns.db.groupCombat, ns.db.track.fury = true, "red"
ns.RequestRebuild() M.advance(0.2)
look(", all apart")
lookBehind(", every icon on")
do
    local shown = ns.BuildDB().spells
    ns.BuildDB().spells = {}
    for key in pairs(ns.SPELLS) do ns.BuildDB().spells[key] = false end
    lookBehind(", every icon off")
    ns.BuildDB().spells = shown
    ns.RequestRebuild() M.advance(0.2)
end
ns.db.modules.group = false ns.RequestRebuild() M.advance(0.2)
look(", without the panel")
for _, f in ipairs(M.frames) do if rawget(f, "value") == "look" and visible(f) then M.click(f) break end end
M.advance(0.1)
measure("the Appearance page")
do local _, room, height = area() print("       the Appearance page: " .. math.ceil(height) .. " for " .. room) end
print("       highest page: " .. tostring(which) .. ", " .. math.ceil(highest))
BOOT.finish("pages " .. kind)
