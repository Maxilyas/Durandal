-- Every page of "My HUD", for a paladin who starts out and for other builds:
-- no error, and cards that fill their lines.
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
local WIDTH = 386
local function visible(f) while f and f ~= UIParent do if not f.__shown then return false end f = f.__parent end return true end
local function part(key)
    for _, f in ipairs(M.frames) do if rawget(f, "key") == key and rawget(f, "mark") and visible(f) then return f end end
end
for _, panel in ipairs({ true, false }) do
    ns.db.modules.group = panel ns.RequestRebuild() M.advance(0.2)
    for _, key in ipairs({ "castbar", "threat", "buffs", "tiles", "seal", "mana", "swing", "main", "util", "items", "prep", "trinket", "group" }) do
        local button = part(key)
        if button then
            M.click(button) M.advance(0.1)
            local lines, wrong = {}, nil          -- [block, height of the line] = width used
            for _, f in ipairs(M.frames) do
                if rawget(f, "spec") and visible(f) then
                    local at = tostring(f.__parent) .. f.__points[1][5]
                    lines[at] = (lines[at] or -8) + f:GetWidth() + 8
                    if (f.name.__text or "") == "" then wrong = "a card without a name" end
                    M.click(f, "OnEnter") M.click(f, "OnLeave")
                end
            end
            for _, used in pairs(lines) do if math.abs(used - WIDTH) > 0.1 then wrong = used end end
            check(key .. (panel and "" or ", without the panel"), wrong == nil, wrong)
        end
    end
end
BOOT.finish("pages " .. kind)
