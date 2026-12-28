-- Options window: welcome page, preview, every setting within reach, icons
-- taken out and added, icons sorted in two clicks.
TESTDIR = arg[1]
local ADDONDIR = arg[2]
dofile(TESTDIR .. "/mock.lua")
local M = MOCK
for _, id in ipairs({ 20271, 10333, 20924, 10314, 24239, 10308, 1020, 10310, 10278, 1044, 4987, 25292, 19943, 20293, 20308, 20349, 20357, 20164,
    25291, 25290, 20217, 10293, 10301, 19746, 25780, 20930, 20920 }) do M.player.known[id] = true end
M.player.talents = { [1311606] = 1, [20049] = 3, [20127] = 5, [426065] = 2 }
M.player.equipped = { [13] = false, [14] = false }
M.items = { [13446] = { name = "Major Healing Potion", spell = 9002 }, [13444] = { name = "Mana potion", spell = 9512 } }
M.bags = { [13446] = 5 }
local ns = {}
for line in io.lines(ADDONDIR .. "/Durandal.toc") do
    line = line:gsub("\r", "")
    if line:match("%.lua$") and not line:match("^#") then assert(loadfile(ADDONDIR .. "/" .. line))("Durandal", ns) end
end
local fails = 0
local function check(label, cond, detail)
    print((cond and "  ok   " or "  FAIL ") .. label .. ((not cond and detail ~= nil) and ("  -> " .. tostring(detail)) or ""))
    if not cond then fails = fails + 1 end
end

-- Finding things in the window ---------------------------------------------------
local function visible(f)
    while f and f ~= UIParent do
        if not f.__shown then return false end
        f = f.__parent
    end
    return true
end
local function inside(f, frame)
    while f do
        if f == frame then return true end
        f = f.__parent
    end
    return false
end
local function textOf(frame)
    for _, f in ipairs(M.frames) do
        if f.__parent == frame and f.__kind == "FontString" and f.__text and f.__text ~= "" and f.__shown then return f.__text end
    end
end
local function find(test)
    for _, f in ipairs(M.frames) do
        if f.__kind == "Button" and inside(f, DurandalOptions) and visible(f) and test(f) then return f end
    end
end
local function press(f, label)
    if not f then check("found: " .. label, false) return end
    M.click(f)
    M.advance(0.1)
end
local function byText(text) return find(function(f) return textOf(f) == text end) end
local function pressText(key) press(byText(ns.L[key]), key) end
local function part(key) return find(function(f) return rawget(f, "key") == key and rawget(f, "mark") ~= nil end) end
local function pressPart(key) press(part(key), "part " .. key) end
local function cell(rowName, itemID)
    return find(function(f)
        if rawget(f, "rowName") ~= rowName then return false end
        local entry = rawget(f, "entry")
        if itemID == "+" then return entry == nil end
        return entry ~= nil and entry.itemID == itemID
    end)
end
local function count(rowName)
    local n = 0
    for _, f in ipairs(M.frames) do
        if f.__kind == "Button" and rawget(f, "rowName") == rowName and rawget(f, "entry") and visible(f) then n = n + 1 end
    end
    return n
end
local function drawn(partKey, itemID)       -- an icon of the preview
    local p = part(partKey)
    for _, icon in ipairs(p and p.icons or {}) do
        if icon.__shown and icon.item and icon.item.itemID == itemID then return icon end
    end
end
local function keys(rowName)
    local out = {}
    for _, i in ipairs(ns.Edit.RowItems(rowName)) do out[#out + 1] = i.key end
    return table.concat(out, " ")
end
local function onHud(rowName, key) return (" " .. keys(rowName) .. " "):find(" " .. key .. " ", 1, true) ~= nil end

-- Welcome page ---------------------------------------------------------------------
M.fire("PLAYER_LOGIN")
M.advance(1)
check("nothing opens right at login", DurandalOptions == nil)
UIParent:Hide()                              -- the cinematic of a new character
M.advance(20)
check("nothing opens during the cinematic", DurandalOptions == nil)
UIParent:Show()
M.advance(5)
check("welcome page opens by itself for a new character", DurandalOptions ~= nil and DurandalOptions:IsShown()
    and byText(ns.L.MODEL_essential) ~= nil)
ns.db.scale = 1.25
ns.db.prepMemory = { judges = true }
press(find(function(f) return rawget(f, "model") == "essential" end), "essential model")
local on = {}
for key, value in pairs(ns.db.modules) do if value then on[#on + 1] = key end end
table.sort(on)
check("essential: only the Seal, mana and effects", table.concat(on, " ") == "mana seal tiles", table.concat(on, " "))
check("a model leaves the other settings alone", ns.db.scale == 1.25)
check("the HUD follows the model", not ns.modules.main.frame:IsShown() and ns.modules.mana.frame:IsShown())
press(find(function(f) return rawget(f, "model") == "balanced" end), "balanced model")
check("balanced: the rotation is back, not the utilities", ns.db.modules.main and not ns.db.modules.util)
press(find(function(f) return rawget(f, "model") == "full" end), "full model")
local all = true
for key in pairs(ns.defaults.modules) do all = all and ns.db.modules[key] end
check("complete: everything is on", all)
pressText("WELCOME_GO")
check("closed by its button", not DurandalOptions:IsShown())
M.advance(10)
check("the welcome page does not come back", not DurandalOptions:IsShown())
SlashCmdList["DURANDAL"]("")
M.advance(0.1)
check("/durandal then opens the settings", DurandalOptions:IsShown() and part("main") ~= nil)
SlashCmdList["DURANDAL"]("")
check("/durandal again closes them", not DurandalOptions:IsShown())
SlashCmdList["DURANDAL"]("")
M.advance(0.1)

-- Preview ----------------------------------------------------------------------------
for _, key in ipairs({ "castbar", "buffs", "tiles", "seal", "mana", "swing", "main", "util", "items", "prep", "trinket", "group" }) do
    pressPart(key)
    check("part " .. key .. " opens its settings", byText ~= nil and part(key).mark:IsShown() and (function()
        for _, f in ipairs(M.frames) do
            if f.__kind == "FontString" and f.__text == ns.L["DESC_" .. key] and visible(f) then return true end
        end
    end)())
end
-- The list under the drawing: every part, whatever is drawn
local function chip(key) return find(function(f) return rawget(f, "opens") == key end) end
do
    local texts, wrong = {}, nil
    for _, key in ipairs({ "castbar", "buffs", "tiles", "seal", "mana", "swing", "main", "util", "items", "prep", "trinket", "group", "cleanse" }) do
        local button = chip(key)
        press(button, "in the list: " .. key)
        local open = false
        for _, f in ipairs(M.frames) do open = open or f.__kind == "FontString" and f.__text == ns.L["DESC_" .. key] and visible(f) end
        if not (open and part(key) and part(key).mark:IsShown()) then wrong = key end
        if button and texts[textOf(button)] then wrong = "twice: " .. textOf(button) end
        if button then texts[textOf(button)] = true end
    end
    check("the list opens every part", wrong == nil, wrong)
    -- The mouse over the list: the name over the drawing, the part lit, no tooltip
    local tips, show = 0, GameTooltip.Show
    GameTooltip.Show = function(...) tips = tips + 1 return show(...) end
    local function said(key) for _, f in ipairs(M.frames) do if f.__kind == "FontString" and f.__text == (key and ns.L["PART_" .. key] or ns.L.HUD_HINT) and visible(f) then return true end end return false end
    press(chip("main"), "rotation")
    M.click(chip("seal"), "OnEnter")
    check("the mouse over the list: its name over the drawing, the part lit up", said("seal") and not said(nil) and part("seal").tint:IsShown() and not part("mana").tint:IsShown())
    M.click(chip("seal"), "OnLeave") M.click(chip("mana"), "OnEnter")
    check("then the next one", said("mana") and part("mana").tint:IsShown() and not part("seal").tint:IsShown())
    M.click(chip("mana"), "OnLeave")
    check("then none, and no tooltip over the list", said(nil) and not part("mana").tint:IsShown() and tips == 0, tips)
    GameTooltip.Show = show
    check("no aggro for who is not a tank, no free icon without one", chip("threat") == nil and chip("free") == nil)
    ns.db.modules.swing = false ns.RequestRebuild() M.advance(0.1)
    press(chip("swing"), "a part switched off")
    check("even switched off", part("swing").mark:IsShown() and visible(chip("swing")))
    ns.db.modules.swing = true ns.RequestRebuild() M.advance(0.1)
end
-- The drawing goes to the moment a part is there, then comes back
local function moment(value) return find(function(f) return rawget(f, "value") == value end) end
do
    local function drawnIn(state)
        local frame = part("mana").text.__text
        return state == "rest" and frame == part("mana").text.__text and part("seal").text.__text == ns.L.NO_SEAL
            or state == "combat" and part("seal").text.__text ~= ns.L.NO_SEAL
    end
    press(moment("combat"), "in combat")
    press(chip("prep"), "the reminders")
    check("the reminders open: at rest", drawnIn("rest"))
    press(chip("castbar"), "the target's cast")
    check("the target's cast: in a fight", drawnIn("combat"))
    press(moment("rest"), "at rest")
    check("the player's own choice counts", drawnIn("rest"))
    press(chip("castbar"), "the same") press(chip("main"), "rotation")
    check("another part: the state chosen", drawnIn("rest"))
    press(moment("combat"), "in combat")

    -- The target's cast dropped over the reminders: each in its own moment
    ns.db.rowLayout.prep = { mode = "row", x = -200, y = 150 }
    ns.db.rowLayout.castbar = { mode = "column", x = -190, y = 145 }
    ns.RequestRebuild() M.advance(0.1)
    local function reminders()
        for _, one in ipairs(part("prep") and part("prep").icons or {}) do if visible(one) then return true end end
        return false
    end
    check("in a fight: the target's cast, not what it covers", part("castbar") ~= nil and not reminders())
    press(moment("rest"), "at rest")
    check("at rest: the reminders, not the target's cast", part("castbar") == nil and reminders())
    press(chip("castbar"), "the covered one")
    check("opened from the list: drawn all the same", part("castbar") ~= nil and not reminders())
    press(chip("main"), "rotation")
    ns.db.rowLayout.castbar.y = 220
    ns.RequestRebuild() M.advance(0.1)
    check("away from each other: both, at any moment", part("castbar") ~= nil and reminders())
    press(moment("combat"), "in combat")
    ns.db.rowLayout.castbar, ns.db.rowLayout.prep = { mode = "stack" }, { mode = "stack" }
    ns.RequestRebuild() M.advance(0.1)

    -- Its place, from its page
    press(chip("castbar"), "the target's cast")
    press(find(function(f) return rawget(f, "mode") == "column" end), "on its own")
    local px, py = ns.BlockPlace("castbar")
    check("on its own: it starts from where it is", px ~= nil and math.abs(px + ns.db.width / 2 - 14) <= 1 and math.abs(py - 17) <= 1, tostring(px) .. " " .. tostring(py))
    press(find(function(f) return rawget(f, "mode") == "stack" end), "above the HUD")
    check("and back above the HUD", ns.BlockPlace("castbar") == nil)
end
-- The trinket to change: a part of its own, wherever it is, even with no trinket at all
local function spot(key) return M.rect(part(key)) end
local function choose(value) press(find(function(f) return rawget(f, "mode") == value end), value) end
local function below(a, b) local _, ay = spot(a) local _, by = spot(b) return ay < by end
pressPart("prep")
check("before a fight: the trinket is not part of it", part("prep").mark:IsShown() and not part("trinket").mark:IsShown())
pressPart("trinket")
check("the trinket: framed alone", part("trinket").mark:IsShown() and not part("prep").mark:IsShown())
check("under the others to begin with", below("trinket", "prep"))
choose("first")
check("before the others, in one click", below("prep", "trinket") and ns.ReminderOrder()[1] == "trinket")
choose("free")
local tx = spot("trinket")
check("on its own, on the other side", tx > spot("mana") and ns.ReminderPlace("trinket") ~= nil)
pressPart("prep") pressPart("trinket")
check("and clicked there too", part("trinket").mark:IsShown() and part("trinket"):IsMouseEnabled() ~= nil and part("trinket").__w > 10)
choose("last")
check("back under them", below("trinket", "prep") and ns.ReminderPlace("trinket") == nil)
ns.ResetPlaces() ns.RequestRebuild() M.advance(0.1)
check("the preview holds the icons of the HUD", drawn("main", "holyShock") ~= nil and drawn("util", "hammerOfJustice") ~= nil
    and drawn("tiles", "tile:judgement") ~= nil and drawn("items", "healingPotion") ~= nil)
press(find(function(f) return rawget(f, "value") == "combat" end), "combat state")

-- A part switched off stays in the preview, faded, and leaves the HUD
pressPart("util")
local function switch()
    return find(function(f) return f.__w == 44 and f.__h == 24 end)
end
press(switch(), "switch")
check("part switched off", ns.db.modules.util == false and not ns.modules.util.frame:IsShown())
check("still in the preview, faded", part("util") ~= nil and part("util").__alpha < 0.5 and drawn("util", "hammerOfJustice") ~= nil)
press(switch(), "switch")
check("part switched back on", ns.db.modules.util == true and ns.modules.util.frame:IsShown() and part("util").__alpha == 1)

-- Place, icons per line
press(find(function(f) return rawget(f, "mode") == "column" end), "column card")
check("row placed as a column", ns.RowLayout("util").mode == "column" and ns.modules.util.detached)
local function perLine(sign)                 -- the zoom has a "+" and a "-" too, with a tooltip
    press(find(function(f) return textOf(f) == sign and rawget(f, "tip") == nil and rawget(f, "Refresh") ~= nil end), sign)
end
perLine("+") perLine("+") perLine("+") perLine("-")
check("icons per column", ns.RowLayout("util").perLine == 2)
press(find(function(f) return rawget(f, "mode") == "stack" end), "stack card")
check("row back in the HUD", not ns.modules.util.detached)
ns.RowLayout("util").perLine = 0

-- Icons taken out, icons added ---------------------------------------------------------
local spells = function() return ns.BuildDB().spells end
local function add(rowName, itemID)          -- "+", the icon, "Done"
    M.advance(0.3)                           -- not a double click
    press(find(function(f) return rawget(f, "adds") == rowName end), "+ of " .. rowName)
    press(find(function(f) return rawget(f, "action") and f.entry and f.entry.itemID == itemID end), itemID .. " behind the +")
    press(find(function(f) return rawget(f, "closes") end), "done")
    M.advance(0.3)
end
do
    local before = keys("util")
    check("only what is on the HUD", cell("util", "cleanse") == nil and count("util") == 5, count("util"))
    press(cell("util", "blessingOfFreedom"), "blessingOfFreedom")
    check("icon taken out with one click", spells().blessingOfFreedom == false and not onHud("util", "blessingOfFreedom") and drawn("util", "blessingOfFreedom") == nil)
    check("and gone from the page", cell("util", "blessingOfFreedom") == nil)
    add("util", "blessingOfFreedom")
    check("added again: automatic, at its place", spells().blessingOfFreedom == nil and keys("util") == before, keys("util"))
end
add("util", "cleanse")
check("an icon that is off by default can be added", spells().cleanse == true and onHud("util", "cleanse"))
pressText("ICONS_AUTO")
check("back to the automatic choice", spells().cleanse == nil and not onHud("util", "cleanse") and byText(ns.L.ICONS_AUTO) == nil)
pressPart("tiles")
press(cell("tiles", "tile:vengeance"), "vengeance tile")
check("effect taken out", ns.BuildDB().tiles.vengeance == false and not onHud("tiles", "vengeance"))
add("tiles", "tile:vengeance")
check("and added again", ns.BuildDB().tiles.vengeance == nil and onHud("tiles", "vengeance"))

-- Mana potion: listed even when none is carried
pressPart("items")
check("Mana potion is listed without carrying any", cell("items", "manaPotion") ~= nil and not onHud("items", "manaPotion"))
press(cell("items", "manaPotion"), "mana potion")
check("and can be taken out in advance", spells().manaPotion == false)
M.bags[13444] = 3
M.fire("BAG_UPDATE_DELAYED") M.advance(1)
check("Mana potion taken out stays out", not onHud("items", "manaPotion"))
add("items", "manaPotion")
check("added again, it is on the HUD", onHud("items", "manaPotion"), keys("items"))
check("with the cooldown of every potion", ns.items.manaPotion.group == "potion")

-- An extra spell can be taken out without losing its number
ns.db.customSpells = "20572"
ns.RequestRebuild() M.advance(0.1)
pressPart("util")
check("extra spell on the HUD", onHud("util", "custom20572"))
press(cell("util", "custom20572"), "extra spell")
check("extra spell taken out", not onHud("util", "custom20572") and ns.db.customSpells == "20572")
ns.db.customSpells = ""
ns.BuildDB().spells = {}
ns.RequestRebuild() M.advance(0.1)

-- Sorting: two clicks --------------------------------------------------------------------
SlashCmdList["DURANDAL"]("")
SlashCmdList["DURANDAL"]("layout")
M.advance(0.1)
check("/durandal layout opens the sorting", byText(ns.L.ICONS_ORDER) ~= nil and count("util") == 5 and cell("util", "+") ~= nil, count("util"))
pressPart("main")
check("only the icons of the row, plus the end", count("main") == 6 and cell("main", "+") ~= nil, count("main"))

-- Hammer of Justice, from the utilities to the front of Judgement, through the preview
press(drawn("util", "hammerOfJustice"), "hammerOfJustice in the preview")
press(cell("main", "judgement"), "judgement")
check("hammerOfJustice placed before judgement", keys("main"):match("^holyShock hammerOfJustice judgement") ~= nil, keys("main"))
check("the list follows", count("main") == 7)
press(cell("main", "consecration"), "consecration") press(cell("main", "holyShock"), "holyShock")
check("consecration first", keys("main"):match("^consecration holyShock hammerOfJustice") ~= nil, keys("main"))
press(cell("main", "exorcism"), "exorcism")
pressPart("util")
press(cell("util", "+"), "end of the utilities")
check("exorcism at the end of utility", keys("util"):match("exorcism$") ~= nil, keys("util"))
pressPart("main")
local wanted = { "holyStrike", "holyShock", "judgement", "hammerOfJustice", "hammerOfWrath", "consecration" }
for i = #wanted, 1, -1 do
    press(cell("main", wanted[i]), wanted[i])
    press(cell("main", wanted[i + 1] or "+"), wanted[i + 1] or "+")
end
check("an exact order can be built", keys("main") == table.concat(wanted, " "), keys("main"))
pressPart("tiles")
press(cell("tiles", "tile:redoubt"), "redoubt") press(cell("tiles", "tile:judgement"), "judgement tile")
check("redoubt tile first", keys("tiles"):match("^redoubt judgement") ~= nil, keys("tiles"))
press(cell("tiles", "tile:infusion"), "infusion") press(drawn("main", "holyShock"), "holyShock in the preview")
check("tile refused in a spell row", not onHud("main", "infusion") and onHud("tiles", "infusion"))
press(cell("tiles", "tile:infusion"), "infusion")
local before = keys("tiles")
press(cell("tiles", "tile:judgement"), "judgement") press(cell("tiles", "tile:judgement"), "judgement")
check("the same icon twice changes nothing", keys("tiles") == before)

-- A free icon: its own part, back into a row with two clicks, or all at once
ns.SetPlace("layOnHands", { row = "free", x = 200, y = -40 })
ns.RequestRebuild() M.advance(0.1)
check("free icon drawn on its own", drawn("free", "layOnHands") ~= nil and not onHud("util", "layOnHands"))
press(drawn("free", "layOnHands"), "layOnHands") press(drawn("util", "blessingOfProtection"), "blessing of protection")
check("free icon put back in front of blessing of protection", keys("util"):find("layOnHands blessingOfProtection") ~= nil and part("free") == nil, keys("util"))
ns.SetPlace("layOnHands", { row = "free", x = 200, y = -40 })
ns.RequestRebuild() M.advance(0.1)
press(find(function(f) return rawget(f, "value") == "look" end), "appearance")
press(find(function(f) return rawget(f, "value") == "hud" end), "my HUD")
press(drawn("free", "layOnHands"), "layOnHands")
pressText("FREE_RESET")
check("all free icons back at once", onHud("util", "layOnHands") and part("free") == nil and part("main").mark:IsShown())
check("places saved per build", DurandalCharDB.builds.shockadin.place.hammerOfJustice.row == "main")

-- Moving with the mouse closes the window, "Done" brings it back
pressPart("util")
pressText("MOVE_MOUSE")
check("the window leaves room to move the HUD", not DurandalOptions:IsShown() and ns.db.locked == false)
local done
for _, f in ipairs(M.frames) do
    if f.__kind == "Button" and textOf(f) == ns.L.EDIT_DONE and visible(f) then done = f end
end
press(done, "done")
check("Done brings the window back, on the same part", DurandalOptions:IsShown() and ns.db.locked and part("util").mark:IsShown())
pressText("MOVE_MOUSE")
SlashCmdList["DURANDAL"]("lock") M.advance(0.1)
check("so does /durandal lock", DurandalOptions:IsShown())
SlashCmdList["DURANDAL"]("")
SlashCmdList["DURANDAL"]("unlock") SlashCmdList["DURANDAL"]("lock") M.advance(0.1)
check("unlocked without the window: it stays closed", not DurandalOptions:IsShown())
SlashCmdList["DURANDAL"]("") M.advance(0.1)

-- Zoom of the preview
local function zoomButton(tip) return find(function(f) return rawget(f, "tip") == tip end) end
local function middle(key)                   -- of a part, from the middle of the drawing
    local p, frame = part(key), part(key).__parent
    local at, anchor = p.__points[1], frame.__points[1]
    return (at[4] + p.__w / 2 + anchor[4]) * frame.__scale, (at[5] - p.__h / 2 + anchor[5]) * frame.__scale
end
pressPart("swing")
local whole = part("swing").__parent.__scale
check("at first everything is drawn: no way further", zoomButton("ZOOM_OUT") == nil)
press(zoomButton("ZOOM_IN"), "closer") press(zoomButton("ZOOM_IN"), "closer")
check("two steps closer", math.abs(part("swing").__parent.__scale / whole - 2) < 0.001, part("swing").__parent.__scale / whole)
local mx, my = middle("swing")
check("on the chosen part", math.abs(mx) < 60 and math.abs(my) < 1, mx .. " " .. my)
pressPart("tiles")
mx, my = middle("tiles")
check("the zoom follows the part chosen next", math.abs(mx) < 60 and math.abs(my) < 120, mx .. " " .. my)
press(zoomButton("ZOOM_IN"), "closer") press(zoomButton("ZOOM_IN"), "closer")
check("not closer than three times", zoomButton("ZOOM_IN") == nil)
for _ = 1, 6 do local f = zoomButton("ZOOM_OUT") if f then press(f, "further") end end
check("and back to the whole HUD", part("tiles").__parent.__scale == whole and zoomButton("ZOOM_OUT") == nil)

-- The wheel zooms where the cursor is: what is under it does not move
local drawing = part("mana").__parent.__parent.__parent
local function wheel(delta) drawing.__scripts.OnMouseWheel(drawing, delta) M.advance(0.1) end
local cx, cy = drawing:GetCenter()
for _, key in ipairs({ "seal", "util", "castbar", "items" }) do
    local bx, by = middle(key)
    M.cursor.x, M.cursor.y = cx + bx, cy + by
    local off = 0
    for _, delta in ipairs({ 1, 1, 1, -1, 1 }) do
        wheel(delta)
        local ax, ay = middle(key)
        off = math.max(off, math.abs(ax - bx), math.abs(ay - by))
    end
    check("wheel on " .. key .. ": it stays under the cursor", off < 0.01, off)
    local before = part(key).__parent.__points[1][5]
    pressPart(key)
    check("choosing " .. key .. " does not move the view", part(key).__parent.__points[1][5] == before)
    for _ = 1, 6 do wheel(-1) end
    local ax, ay = middle(key)
    check("wheel back: the whole HUD again", part(key).__parent.__scale == whole and math.abs(ax - bx) < 0.01 and math.abs(ay - by) < 0.01)
end
M.cursor.x, M.cursor.y = 0, 0

-- Rows placed far from the HUD: seen in game, two of them were drawn on top
-- of each other and the HUD was pushed aside.
local function spot(p)                       -- place and size in the drawing
    local at = p.__points[1]
    return { x = at[4], y = at[5], w = p.__w, h = p.__h }
end
local function cover(a, b)
    return a.x < b.x + b.w and b.x < a.x + a.w and a.y > b.y - b.h and b.y > a.y - a.h
end
local function note()
    for _, f in ipairs(M.frames) do
        if f.__kind == "FontString" and f.__text == ns.L.PREVIEW_SHORT then return f.__shown end
    end
end
local function separate(util, items)
    ns.db.rowLayout.util = { mode = "row", perLine = 2, x = util[1], y = util[2] }
    ns.db.rowLayout.items = { mode = "row", x = items[1], y = items[2] }
    ns.RequestRebuild() M.advance(0.1)
    return spot(part("util")), spot(part("items")), spot(part("mana")), part("util").__parent.__scale
end
local u, i, hud, scale = separate({ -240, 350 }, { -208, 50 })
check("far rows do not cover each other", not cover(u, i) and not cover(u, hud) and not cover(i, hud))
check("they keep their side: utilities up on the left, items below them", u.x < hud.x and u.y - u.h >= i.y and i.x < hud.x and i.y > hud.y)
check("the HUD stays readable", scale >= 1, scale)
check("the HUD stays in the middle of the drawing", math.abs((middle("mana"))) < 0.01, (middle("mana")))
check("the window says that distances are shortened", note() == true)
check("one above the other, they share the same edge", u.x == i.x, u.x .. " " .. i.x)
pressPart("mana")
local function halo(itemID) local icon = drawn("main", itemID) or drawn("util", itemID) return icon.haloFrame ~= nil and icon.haloFrame:IsShown() end
check("mana chosen: its alert, not the others", part("mana").lowFrame:IsShown() and not halo("holyShock") and not halo("hammerOfJustice"))
pressPart("main")
check("rotation chosen: Holy Shock, not the mana", halo("holyShock") and not part("mana").lowFrame:IsShown())
pressPart("castbar")
check("target's cast chosen: Hammer of Justice", halo("hammerOfJustice") and not halo("holyShock"))
press(find(function(f) return rawget(f, "value") == "look" end), "appearance")
check("Appearance shows all of them", halo("hammerOfJustice") and halo("holyShock") and part("seal").haloFrame:IsShown())
press(find(function(f) return rawget(f, "value") == "hud" end), "my HUD")
u, i, hud = separate({ 124, 0 }, { 124, -130 })
check("near rows are drawn exactly in place", u.x == 124 and u.y == 0 and i.x == 124 and i.y == -130 and not note())
math.randomseed(7)
local covered, smallest = 0, 9
for _ = 1, 400 do
    local a, b = { math.random(-700, 650), math.random(-350, 450) }, { math.random(-700, 650), math.random(-350, 450) }
    local du, di, _, s = separate(a, b)
    local real = cover({ x = a[1], y = a[2], w = du.w, h = du.h }, { x = b[1], y = b[2], w = di.w, h = di.h })
    if cover(du, di) and not real then covered = covered + 1 end
    for _, key in ipairs({ "mana", "tiles", "main" }) do
        local own = spot(part(key))
        if cover(du, own) and not cover({ x = a[1], y = a[2], w = du.w, h = du.h }, own) then covered = covered + 1 end
        if cover(di, own) and not cover({ x = b[1], y = b[2], w = di.w, h = di.h }, own) then covered = covered + 1 end
    end
    smallest = math.min(smallest, s)
end
check("400 layouts: nothing covered that is apart on screen", covered == 0, covered)
check("400 layouts: never drawn too small", smallest >= 0.6, smallest)
ns.db.rowLayout.util, ns.db.rowLayout.items = { mode = "stack" }, { mode = "stack" }
ns.RequestRebuild() M.advance(0.1)

-- Tools: two clicks for what loses settings
press(find(function(f) return rawget(f, "value") == "more" end), "advanced")
pressText("RESET_LAYOUT")
check("one click does not reset", keys("main") == table.concat(wanted, " ") and byText(ns.L.CONFIRM) ~= nil)
M.advance(6)
check("the question goes away by itself", byText(ns.L.CONFIRM) == nil)
pressText("RESET_LAYOUT") pressText("CONFIRM")
check("two clicks give the default order back", keys("main"):match("^holyShock judgement holyStrike") ~= nil
    and keys("util"):match("^hammerOfJustice divineShield") ~= nil, keys("main"))

-- Language: at once, without reloading
press(find(function(f) return rawget(f, "value") == "frFR" end), "French")
check("texts follow the language at once", byText("Choisir un modèle") ~= nil and byText("Choose a model") == nil)
press(find(function(f) return rawget(f, "value") == "auto" and textOf(f) == "Automatique" end), "automatic language")
ns.db.language = "auto" ns.ApplyLanguage() ns.Controls.Retext()

-- In combat: kept for the end of the fight, and said in the window
press(find(function(f) return rawget(f, "value") == "hud" end), "my HUD")
pressPart("swing")
M.setCombat(true) M.advance(0.2)
press(switch(), "switch in combat")
local said = false
for _, f in ipairs(M.frames) do
    if f.__kind == "FontString" and f.__text == ns.L.COMBAT_DEFER and visible(f) then said = true end
end
check("in combat: noted, not applied", ns.db.modules.swing == false and ns.modules.swing.frame:IsShown() and said)
M.setCombat(false) M.advance(0.3)
check("applied after the fight", not ns.modules.swing.frame:IsShown())

-- Alerts are only offered for spells the player has
pressPart("main")
-- A setting is a card; tip: the text key of its tooltip, or its own name.
local function setting(tip) return find(function(f) local spec = rawget(f, "spec") return spec and (spec.tip == tip or spec.key == tip) or false end) end
check("the alerts of the row", setting("GLOW_attack") and setting("GLOW_execute"))
check("named after the spells known", setting("GLOW_execute").name.__text == ns.SpellName(24239) .. ", " .. ns.SpellName(10314), setting("GLOW_execute").name.__text)
M.player.known[10314], M.player.known[24239] = nil, nil M.fire("SPELLS_CHANGED") M.advance(2)
pressPart("util") pressPart("main")
local alone = setting("GLOW_attack")
check("neither known: no card for them, and the one left lies flat", not setting("GLOW_execute") and math.abs(alone:GetWidth() - 466) < 0.1 and alone:GetHeight() == 52, alone:GetHeight())
M.player.known[10314], M.player.known[24239] = true, true M.fire("SPELLS_CHANGED") M.advance(2)
pressPart("util") pressPart("main")

-- Each card changes its setting, and its drawing says so
local CARDS = {
    main = { { "GLOW_attack", "glow", "attack" }, { "GLOW_execute", "glow", "execute" } },
    util = { { "GLOW_interrupt", "glow", "interrupt" }, { "FORBEARANCE", nil, "forbearance" } },
    seal = { { "GLOW_missing", "glow", "missing" }, { "GLOW_expiring", "glow", "expiring" } },
    castbar = { { "GLOW_interrupt", "glow", "interrupt" }, { "SOUND_interrupt", "sound", "interrupt" } },
    mana = { { "MANA_LOW", nil, "manaLowGlow" }, { "MANA_TEXT", nil, "manaText" }, { "MANA_CAST", nil, "manaCast" }, { "MANA_RULE", nil, "manaRule" }, { "MANA_COST", nil, "manaCost" } },
    group = { { "GROUP_NAMES", nil, "groupNames" }, { "GROUP_CLASS", nil, "groupClass" }, { "GROUP_COMBAT", nil, "groupCombat" } },
}
for partKey, list in pairs(CARDS) do
    pressPart(partKey)
    local wrong
    for _, one in ipairs(list) do
        local card, store = setting(one[1]), one[2] and ns.db[one[2]] or ns.db
        local drawn = {}
        local draw = card and card.art.Draw
        if card then card.art.Draw = function(self, on) drawn[#drawn + 1] = on draw(self, on) end end
        local before = store[one[3]]
        press(card, one[1])
        if store[one[3]] ~= not before or drawn[#drawn] ~= not before then wrong = one[1] end
        press(card, one[1])
        if store[one[3]] ~= before or drawn[#drawn] ~= before then wrong = one[1] end
        if card then card.art.Draw = draw M.click(card, "OnEnter") M.click(card, "OnLeave") end
    end
    check("the cards of " .. partKey, wrong == nil, wrong)
end
pressPart("mana")
local reserve = setting("RESERVE_HELP")
local steps = {}
for _, f in ipairs(M.frames) do if f.__kind == "Button" and f.__parent == reserve.control then steps[#steps + 1] = f end end
press(steps[2], "+")
check("the heals to keep: one more", ns.db.reserve == 4)
for _ = 1, 6 do press(steps[1], "-") end
check("never under none", ns.db.reserve == 0)
ns.db.reserve = 3
pressPart("group")
press(setting("PART_cleanse"), "the card of cleansing")
check("leads to the page of cleansing", part("cleanse") and part("cleanse").mark:IsShown())
-- Without the panel, the reminders are cards too
ns.db.modules.group = false ns.RequestRebuild() M.advance(0.1)
pressPart("prep")
press(setting("PREP_blessing"), "blessing reminder") press(setting("PREP_fury"), "Righteous Fury reminder")
check("the reminders", ns.db.prep.blessing == false and ns.db.track.fury == "red" and ns.ReminderOn("fury"))
press(setting("PREP_blessing"), "blessing reminder") press(setting("PREP_fury"), "Righteous Fury reminder")
ns.db.modules.group = true ns.RequestRebuild() M.advance(0.1)

-- What the blessings panel follows: a card for each kind of line
pressPart("group")
local function card(kind) return find(function(f) return rawget(f, "kind") == kind and rawget(f, "dots") ~= nil end) end
local function dot(kind, value) for _, d in ipairs(card(kind).dots) do if d.value == value then return d end end end
check("a card for what the player has, none for Oath of Light", card("aura") and card("fury") and card("blessing") and not card("oath"))
local first, last = card("aura"), card("blessing")
check("they share the width", math.abs(first:GetWidth() * 3 + 16 - 466) < 0.1 and first:GetWidth() == last:GetWidth(), first:GetWidth())
check("each looks as in the panel: aura in red, Righteous Fury in grey", first.art.wash:IsShown() and not card("fury").art.wash:IsShown())
local went = {}
for i = 1, 3 do press(card("fury"), "the card of Righteous Fury") went[i] = ns.db.track.fury end
check("each click goes on to the next choice", table.concat(went, " ") == "never red grey", table.concat(went, " "))
press(dot("fury", "red"), "its red dot")
check("a dot is a choice of its own, and the card follows", ns.db.track.fury == "red" and card("fury").art.wash:IsShown())
press(dot("fury", "never"), "its ring")
check("hidden: faded in the window, gone from the panel", card("fury").art.__alpha < 0.5 and ns.modules.group.Examples().fury == nil)
press(dot("fury", "grey"), "its grey dot")
press(card("blessing"), "blessings") press(card("blessing"), "blessings")
check("blessings: two choices only", ns.db.track.blessing == "red" and #card("blessing").dots == 2)
pressPart("main")

-- No setting lost: press everything, and see which settings can change ---------------------
local changed = {}
local function copy(t) local o = {} for k, v in pairs(t) do o[k] = type(v) == "table" and copy(v) or v end return o end
local function compare(path, a, b, reference)
    for k, v in pairs(reference) do
        if type(v) == "table" then compare(path .. k .. ".", type(a[k]) == "table" and a[k] or {}, type(b[k]) == "table" and b[k] or {}, v)
        elseif a[k] ~= b[k] then changed[path .. k] = true end
    end
end
local function touchAll()
    for index = 1, #M.frames do
        local f = M.frames[index]
        if inside(f, DurandalOptions) and visible(f) then
            local before = copy(ns.db)
            if f.__kind == "Button" and f.__scripts.OnClick and not rawget(f, "mark") and not rawget(f, "opens") and rawget(f, "value") ~= "hud"
                and rawget(f, "value") ~= "look" and rawget(f, "value") ~= "more" then
                local text = textOf(f)
                if text ~= "X" and text ~= ns.L.MODELS_OPEN and text ~= ns.L.RESET and text ~= ns.L.RESET_POS then
                    for _ = 1, 2 do M.click(f) compare("", before, ns.db, ns.defaults) before = copy(ns.db) end
                end
            elseif f.__kind == "Slider" and f.__scripts.OnValueChanged then
                f.__scripts.OnValueChanged(f, f.__min)
                compare("", before, ns.db, ns.defaults)
                f.__scripts.OnValueChanged(f, f.__max)
            elseif f.__kind == "EditBox" then
                f.__text = "20572"
                f.__scripts.OnEnterPressed(f)
            end
            compare("", before, ns.db, ns.defaults)
            if not DurandalOptions:IsShown() then SlashCmdList["DURANDAL"]("") end
        end
    end
    M.advance(0.1)
end
for _, page in ipairs({ "hud", "look", "more" }) do
    press(find(function(f) return rawget(f, "value") == page end), page)
    if page == "hud" then
        for _, key in ipairs({ "castbar", "buffs", "tiles", "seal", "mana", "swing", "main", "util", "items", "prep", "trinket", "group" }) do
            pressPart(key)
            touchAll()
        end
        -- For a tank, for Unsealed Wrath, for who can cleanse: parts of their own.
        ns.db.threat = "always" M.player.known[1328548], M.player.known[20423], M.player.talents[1310735] = true, true, 1
        M.fire("SPELLS_CHANGED") M.fire("PLAYER_TALENT_UPDATE") M.advance(2)
        for _, key in ipairs({ "threat", "seal", "group" }) do pressPart(key) touchAll() end
        ns.db.modules.group, ns.db.modules.cleanse, ns.db.groupCombat = true, true, false
        ns.db.rowLayout.group, ns.db.rowLayout.cleanse = { mode = "stack" }, { mode = "stack" }
        ns.RequestRebuild() M.advance(0.1)
        pressPart("group")
        press(setting("PART_cleanse"), "the page of cleansing, from the panel's")
        check("cleansing has its own page", part("cleanse") and part("cleanse").mark:IsShown())
        touchAll()
        ns.db.rowLayout.cleanse = { mode = "column" } ns.RequestRebuild() M.advance(0.1)
        pressPart("cleanse") touchAll()
        -- Without the panel, the reminders have more to set.
        ns.db.modules.group = false ns.RequestRebuild() M.advance(0.1)
        pressPart("prep")
        touchAll()
        ns.db.modules.group = true ns.RequestRebuild() M.advance(0.1)
    else
        touchAll()
    end
end
local missing = {}
local OUTSIDE = { x = true, y = true, lowMana = true }      -- mouse edit mode; never had a control
local function every(path, t)
    for k, v in pairs(t) do
        if type(v) == "table" then every(path .. k .. ".", v)
        elseif not changed[path .. k] and not OUTSIDE[path .. k] then missing[#missing + 1] = path .. k end
    end
end
every("", ns.defaults)
table.sort(missing)
check("every setting can be changed in the window", #missing == 0, table.concat(missing, ", "))

-- Everything reset, with two clicks
press(find(function(f) return rawget(f, "value") == "more" end), "advanced")
pressText("RESET") pressText("CONFIRM")
check("everything reset", ns.db.scale == 1 and ns.db.modules.util == true and ns.db.customSpells == "" and next(ns.db.builds) ~= nil)
M.advance(8)
check("no welcome page after a reset", byText(ns.L.MODEL_essential) == nil)

-- A character that already used Durandal never sees the welcome page by itself
DurandalCharDB = { scale = 1.4 }
ns.LoadSettings()
check("known character: no welcome page", ns.db.welcomed == true and ns.db.scale == 1.4)

-- Both languages have the same texts
local language, texts = nil, { enUS = {}, frFR = {} }
for line in io.lines(ADDONDIR .. "/Locale.lua") do
    language = line:match("^local (%w+) = {") or language
    if texts[language] then for key in (" " .. line):gmatch("[%s,](%w+) = \"") do texts[language][key] = true end end
end
local odd = {}
for key in pairs(texts.enUS) do if not texts.frFR[key] then odd[#odd + 1] = key end end
for key in pairs(texts.frFR) do if not texts.enUS[key] then odd[#odd + 1] = key end end
check("same texts in both languages", #odd == 0 and next(texts.enUS) ~= nil, table.concat(odd, ", "))

local n = 0
for tag, err in pairs(ns.errors) do n = n + 1 print("  ERROR " .. tag .. ": " .. err) end
for _, msg in ipairs(M.swallowed) do print("  SWALLOWED " .. msg) n = n + 1 end
local um = {}
for name in pairs(M.unknownMethods) do um[#um + 1] = name end
if #um > 0 then print("  methods absent from the client API: " .. table.concat(um, ", ")) n = n + 1 end
print((fails + n) == 0 and "options: all checks passed" or ("options: FAILED " .. (fails + n)))
os.exit((fails + n) == 0 and 0 or 1)
