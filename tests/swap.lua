-- Unsealed Wrath: the Seal to take next, shown by the game.
TESTDIR, ADDONDIR = arg[1], arg[2]
dofile(TESTDIR .. "/boot.lua")
local M, check = MOCK, BOOT.check
BOOT.setup("retEcho")
M.player.speed = 3.6
local ns = BOOT.load()
M.fire("PLAYER_LOGIN")
M.advance(1)
local swap = ns.modules.swap
local function cast(key) M.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "guid", ns.KnownSpell(key)) M.advance(0.2) end
-- "sealOfCommand>sealOfRighteousness@3": the cues that the game may show now
local function on()
    local out = {}
    for _, cue in ipairs(swap.cues) do
        if M.visibleAlpha(cue.host) > 0 then
            local bar = cue.slot.button.__applicationBar
            out[#out + 1] = cue.from .. ">" .. cue.to .. "@" .. (bar and bar[2] or 1)
        end
    end
    return table.concat(out, " ")
end
check("four cues, drawn by the game", #swap.cues == 4 and swap.cues[1].slot and swap.cues[4].slot)
cast("sealOfCommand")
check("nothing out of a fight", on() == "")
M.setCombat(true)
cast("sealOfCommand")
check("slow weapon, Command up: Righteousness from three Echoes on", on() == "sealOfCommand>sealOfRighteousness@3", on())
cast("sealOfRighteousness")
check("Righteousness up: back to Command as soon as it has hit", on() == "sealOfRighteousness>sealOfCommand@1", on())
cast("sealOfWisdom")
check("another Seal: nothing", on() == "")
check("nothing refused", (M.forbiddenHits or 0) == 0)
M.setCombat(false)
M.player.speed = 1.8
M.fire("PLAYER_EQUIPMENT_CHANGED", 16) M.advance(1)
M.setCombat(true)
cast("sealOfRighteousness")
check("fast weapon: the opposite", on() == "sealOfRighteousness>sealOfCommand@3", on())
cast("sealOfCommand")
check("and back", on() == "sealOfCommand>sealOfRighteousness@1", on())
M.setCombat(false)
ns.db.swap = "command" ns.RequestRebuild() M.advance(0.5)
M.setCombat(true)
cast("sealOfCommand")
check("the player's own choice", on() == "sealOfCommand>sealOfRighteousness@3", on())
M.setCombat(false)
ns.db.swap = "never" ns.RequestRebuild() M.advance(0.5)
M.setCombat(true)
cast("sealOfCommand")
check("switched off", on() == "")
M.setCombat(false)
SlashCmdList["DURANDAL"]("diag")
BOOT.finish("swap")
