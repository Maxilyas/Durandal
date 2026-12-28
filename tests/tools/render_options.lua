-- Draws the options window without the game: runs the addon on the mock
-- client, then writes every visible piece (place, colour, picture, text) as
-- JSON. render_options.py turns it into an image.
-- Usage: lua5.1 tests/tools/render_options.lua tests . <scene> > scene.json
TESTDIR = arg[1]
local ADDONDIR, scene = arg[2], arg[3] or "hud"
dofile(TESTDIR .. "/mock.lua")
local M = MOCK
UIParent.__w, UIParent.__h = 1366, tonumber(os.getenv("DURANDAL_TALL")) or 768
M.locale = os.getenv("DURANDAL_LOCALE") or "frFR"

-- Records what the mock leaves out ------------------------------------------
local impl = M.impl
-- The width of a text in the font it is drawn with: DURANDAL_WIDTHS has one number
-- for each character from " " to "~", for a size of 1.
local WIDTHS = {}
for one in (os.getenv("DURANDAL_WIDTHS") or ""):gmatch("[%d.]+") do WIDTHS[#WIDTHS + 1] = tonumber(one) end
local function widthOf(fs, text)
    local width = 0
    for char in tostring(text or ""):gmatch("[^\128-\191]") do width = width + (WIDTHS[char:byte() - 31] or 0.5) end
    return width * (fs.__size or 12)
end
local newTexture, newString, setLevel = impl.CreateTexture, impl.CreateFontString, impl.SetFrameLevel
function impl:CreateTexture(_, layer, _, sub) local t = newTexture(self) t.__layer, t.__sub = layer, sub return t end
function impl:CreateFontString(_, layer) local t = newString(self) t.__layer = layer return t end
function impl:SetFrameLevel(l) setLevel(self, l) self.__levelSet = true end
function impl:GetFrameLevel()
    if self.__levelSet or not self.__parent then return self.__level end
    return self.__parent:GetFrameLevel() + 1
end
function impl:SetColorTexture(r, g, b, a) self.__color, self.__texture, self.__gradient = { r, g, b, a or 1 }, nil, nil end
function impl:SetVertexColor(r, g, b, a) self.__vertex = { r, g, b, a or 1 } end
function impl:SetTextColor(r, g, b, a) self.__textColor = { r, g, b, a or 1 } end
function impl:SetTexCoord(a, b, c, d) self.__coord = { a, b, c, d } end
function impl:SetDesaturated(on) self.__gray = on and true or false end
function impl:SetIgnoreParentAlpha(on) self.__ownAlpha = on end
function impl:SetBlendMode(m) self.__blend = m end
function impl:SetFont(_, size, flags) self.__size, self.__outline = size, flags ~= nil and flags ~= "" return true end
function impl:SetJustifyH(j) self.__justify = j end
function impl:SetWordWrap(on) self.__wrap = on and true or false end
function impl:SetScrollChild(child) self.__scrollChild = child child.__points = { { "TOPLEFT", self, "TOPLEFT", 0, 0 } } end
function impl:GetStringWidth() return widthOf(self, self.__text) end
function impl:GetStringHeight()
    local lines, width = 1, self.__w or 0
    if width > 0 and self.__wrap ~= false then
        local x = 0
        for word in tostring(self.__text or ""):gmatch("%S+") do
            local w = widthOf(self, word .. " ")
            if x > 0 and x + w > width + 3 then lines, x = lines + 1, 0 end
            x = x + w
        end
    end
    return lines * (self.__size or 12) * 1.22
end

local function know(ids) for _, id in ipairs(ids) do M.player.known[id] = true end end
know({ 20271, 10333, 20924, 10314, 24239, 10308, 1020, 10310, 10278, 1044, 4987, 25292, 19943, 20293, 20308, 20349, 20357, 20164,
    25291, 25290, 20217, 10293, 10301, 19746, 25780, 20216, 20930, 20920 })
M.player.talents = { [1311606] = 1, [20216] = 1, [20224] = 5, [429144] = 2, [20375] = 1, [20049] = 3, [426065] = 2 }
if os.getenv("DURANDAL_BUILD") == "protection" then
    know({ 20928, 1311015, 1310994, 20423 })
    M.player.talents, M.player.shield = { [1328544] = 1, [20925] = 1, [20177] = 5, [20127] = 5, [1311015] = 1, [1310994] = 1 }, true
    M.player.known[20930], M.player.known[20216], M.player.known[20920] = nil, nil, nil
end
M.player.equipped = { [13] = 19024, [14] = false }
M.items = { [19024] = { name = "Bijou", spell = 9001 }, [13444] = { name = "Potion de mana", spell = 9005 }, [13446] = { name = "Potion", spell = 9002 },
    [14530] = { name = "Bandage", spell = 9003 }, [18820] = { name = "Talisman", spell = 9004, trinket = true } }
M.bags = { [13444] = 5, [13446] = 3, [14530] = 12, [20749] = 4, [12643] = 6 }
M.weaponTypes = { [12345] = 4 }
M.player.coatings = {}
M.carried = { 18820 }
if scene == "welcome-new" then               -- a paladin who starts out
    M.player.known, M.player.talents, M.noTraits, M.player.level = {}, {}, true, 1
    M.bags, M.carried, M.player.equipped = {}, {}, { [13] = false, [14] = false }
    know({ 635, 20154, 465 })
end
local NAMES = { [20930] = "Horion sacré", [20271] = "Jugement", [10333] = "Frappe sacrée", [20924] = "Consécration", [10314] = "Exorcisme",
    [24239] = "Marteau de courroux", [20216] = "Faveur divine", [10308] = "Marteau de la justice", [1020] = "Bouclier divin", [10310] = "Imposition des mains",
    [10278] = "Bénédiction de protection", [1044] = "Bénédiction de liberté", [20293] = "Sceau de piété", [20154] = "Sceau de piété", [20920] = "Sceau d'autorité", [20357] = "Sceau de sagesse",
    [19943] = "Éclair lumineux", [25292] = "Lumière sacrée", [20308] = "Sceau du Croisé", [20349] = "Sceau de lumière", [20164] = "Sceau de justice", [4987] = "Epuration",
    [20423] = "Sceau de fureur", [25291] = "Bénédiction de puissance", [25290] = "Bénédiction de sagesse", [20217] = "Bénédiction des rois", [133] = "Boule de feu",
    [10293] = "Aura de dévotion", [10301] = "Aura de vindicte", [19746] = "Aura de concentration", [25780] = "Fureur vertueuse", [1328548] = "Oath of Light" }
local plainName = C_Spell.GetSpellName
C_Spell.GetSpellName = function(id) return NAMES[id] or plainName(id) end
C_Spell.GetSpellTexture = function(id) return "spell:" .. id end
C_Item.GetItemIconByID = function(id) return "item:" .. id end
GetInventoryItemTexture = function() return "item:16" end

if not scene:find("welcome") then DurandalCharDB = { welcomed = true, language = "auto" } end
local ns = {}
for line in io.lines(ADDONDIR .. "/Durandal.toc") do
    line = line:gsub("\r", "")
    if line:match("%.lua$") and not line:match("^#") then assert(loadfile(ADDONDIR .. "/" .. line))("Durandal", ns) end
end
M.fire("PLAYER_LOGIN")
M.advance(1)

-- The scenes ------------------------------------------------------------------
local function find(test)
    for _, f in ipairs(M.frames) do if f.__kind == "Button" and f.__shown and test(f) then return f end end
end
local function clickPart(key) M.click(find(function(f) return rawget(f, "key") == key and rawget(f, "mark") end)) M.advance(0.1) end
local function clickValue(value) M.click(find(function(f) return rawget(f, "value") == value end)) M.advance(0.1) end
local function clickIcon(id)
    M.click(find(function(f) return rawget(f, "entry") and rawget(f, "entry").itemID == id end)) M.advance(0.1)
end
if scene:find("welcome") then
    M.advance(6)
    if scene == "welcome-combat" then
        M.click(find(function(f) return rawget(f, "text") and f.text.__text == ns.L.WELCOME_COMBAT end))
    end
else
    SlashCmdList["DURANDAL"]("")
    M.advance(0.1)
    if scene == "util" then
        ns.db.rowLayout.util = { mode = "column", perLine = 4 }
        ns.RequestRebuild()
        clickPart("util") clickValue("rest")
        clickIcon("blessingOfFreedom")
    elseif scene:find("^page%-") then
        local key, state = scene:match("^page%-(%a+)%-?(%a*)$")
        know({ 1328548 }) M.fire("SPELLS_CHANGED")
        if key == "free" then ns.SetPlace("hammerOfJustice", { row = "free", x = 150, y = -40 }) end
        if os.getenv("DURANDAL_PANEL") == "off" then ns.db.modules.group = false end
        ns.RequestRebuild() M.advance(1)
        clickPart(key == "cleanse" and "group" or key)
        clickValue(state ~= "" and state or "combat")
        if key == "cleanse" then M.click(find(function(f) return rawget(f, "spec") and f.spec.key == "PART_cleanse" end)) M.advance(0.1) end
    elseif scene == "order" then
        clickPart("main") clickValue(true) clickIcon("divineFavor")
    elseif scene == "items" then clickPart("items")
    elseif scene == "tiles" then clickPart("tiles")
    elseif scene == "reminders-apart" then
        ns.db.reminderPlaces.trinket = { row = "free", x = 150, y = -150, size = 30 }
        ns.RequestRebuild() clickPart("trinket") clickValue("rest")
    elseif scene == "list" or scene:find("^fight") or scene:find("^panel") then
        DurandalOptions:Hide()
        ns.seal = { key = "sealOfRighteousness", start = M.time - 8, dur = 30 }
        M.player.auras[20293] = { M.time + 22, 30 }
        M.advance(2.5)
        know({ 1328548 })
        M.party = { { name = "Brannor", class = "WARRIOR", role = "TANK", auras = { [20217] = { M.time + 3100, 3600 }, [1328548] = { M.time + 3000, 3600 } } },
            { name = "Lyselle", class = "MAGE", auras = { [25290] = { M.time + 200, 3600 } } }, { name = "Tomek", class = "HUNTER", auras = {} } }
        M.player.auras[10293], M.player.auras[25290] = {}, { M.time + 2400, 3600 }
        if scene == "panel-missing" then M.player.auras[10293], M.party[1].auras[1328548] = nil, nil end
        if scene:find("row$") then ns.db.rowLayout.group = { mode = "row", x = 125, y = -60 } end
        ns.db.groupCombat = scene:find("^fight%-all") ~= nil
        M.fire("SPELLS_CHANGED") M.advance(2.5)
        if ns.db.groupCombat then ns.RequestRebuild() M.advance(1.5) end
        if scene:find("^fight") then
            M.setCombat(true) M.advance(1)
            -- What the game would draw: a poison on one ally.
            for _, f in ipairs(M.frames) do if f.__kind == "AuraButton" then f.__shown = false end end
            local button = ns.modules.cleanse.cells.party2.slot.button
            button.__shown = true
            for line, id in pairs(ns.db.groupCombat and { aura = 10293, player = 25290, party1 = 20217, oath = 1328548 } or {}) do
                local mine = ns.modules.fight.cells[line].slot.button
                mine.__shown = true
                if ns.modules.fight.cells[line].time then ns.modules.fight.cells[line].time.__text = line == "oath" and "50m" or line == "player" and "40m" or "52m" end
                for _, f in ipairs(M.frames) do
                    if f.__parent == mine and f.__kind == "Texture" and f.__layer == "ARTWORK" then f.__texture = "spell:" .. id end
                end
            end
            for _, f in ipairs(M.frames) do
                if f.__parent == button and f.__kind == "Texture" and f.__layer == "ARTWORK" then f.__texture = "item:20844" end
            end
            M.target = { hostile = true, guid = "Creature-1", threat = { player = 1, party2 = 3 } }
            ns.db.threat = "always" ns.modules.threat.enabled = true
            M.fire("PLAYER_TARGET_CHANGED") M.advance(0.5)
            if ns.db.groupCombat then M.point(ns.modules.fight.cells.player.button) M.advance(0.1) end
        else
            M.point(ns.modules.group.marks[os.getenv("DURANDAL_KIND") or "party1"].button)
            M.advance(0.1)
        end
    elseif scene == "add" or scene == "over" then     -- behind the "+"; the mouse over an icon: its "x"
        M.book = { { "Attack", 6603 }, { "First Aid", 10846 }, { "Cooking", 2550 }, { "Fishing", 7620 }, { "Sense Undead", 5502 }, { "Mining", 2575 } }
        ns.RequestRebuild() M.advance(1)
        clickPart(scene == "add" and "main" or "util")
        for _, f in ipairs(M.frames) do
            if scene == "add" and rawget(f, "adds") == "main" and f.__shown then M.click(f) M.advance(0.1) break end
            if scene == "over" and rawget(f, "rowName") == "util" and f.entry and f.entry.itemID == "divineShield" and f.__shown then M.click(f, "OnEnter") break end
        end
    elseif scene == "trinket-first" then
        ns.PutReminder("trinket", "blessing")
        ns.RequestRebuild() clickPart("trinket") clickValue("rest")
    elseif scene == "reminders-row" then
        ns.db.rowLayout.prep = { mode = "row", x = -210, y = 90 }
        ns.db.sizes.prep = 28
        ns.RequestRebuild() clickPart("prep") clickValue("rest")
    elseif scene == "prep" then ns.trinkets.Skip(18820) clickPart("prep") clickValue("rest")
    elseif scene == "seal" then clickPart("seal")
    elseif scene == "group" then know({ 1328548 }) M.fire("SPELLS_CHANGED") M.advance(1) clickPart("group") clickValue("rest")
    elseif scene == "cleanse" or scene == "cleanse-beside" then
        ns.db.groupCombat = scene == "cleanse-beside" ns.RequestRebuild() M.advance(1)
        clickPart("group") clickValue("rest")
        M.click(find(function(f) return rawget(f, "spec") and f.spec.key == "PART_cleanse" end)) M.advance(0.1)
    elseif scene == "mana" then clickPart("mana")
    elseif scene == "report" then SlashCmdList["DURANDAL"]("report")
    elseif scene == "look" then clickValue("look")
    elseif scene == "list-hover" then               -- the mouse over a part of the list
        clickPart("castbar")
        for _, f in ipairs(M.frames) do if rawget(f, "opens") == "util" then M.click(f, "OnEnter") end end
    elseif scene == "handles" or scene == "handles-apart" then           -- "Move with the mouse", on the HUD
        DurandalOptions:Hide()
        if scene == "handles-apart" then
            ns.db.rowLayout.castbar = { mode = "column", x = 150, y = 60 }
            ns.db.rowLayout.threat = { mode = "column", x = 150, y = 40 }
            ns.db.rowLayout.items = { mode = "row", x = -218, y = 27, perLine = 3 }
            ns.RequestRebuild() M.advance(0.3)
        end
        SlashCmdList["DURANDAL"]("unlock") M.advance(0.3)
    elseif scene == "more" then clickValue("more")
    elseif scene == "share" then
        ns.db.scale, ns.db.previous = 1.2, "Durandal1"
        ns.db.rowLayout.util = { mode = "row", perLine = 2, x = -239, y = 331 }
        ns.db.glow.forgotten = true
        SlashCmdList["DURANDAL"]("share")
        for _, f in ipairs(M.frames) do
            if f.__kind == "EditBox" and f.__shown and f.__parent.__kind == "ScrollFrame" and f:GetText() == "" then f:SetText("Durandal1:0a1b2c:c2NhbGU9bjEuMg") end
        end
    elseif scene == "forgotten" then ns.db.glow.forgotten = true clickPart("util") clickPart("main")
    elseif scene == "far" then           -- a player's real screen: utilities up on the left, items over the portrait
        ns.db.rowLayout.util = { mode = "row", perLine = 2, x = -240, y = 350 }
        ns.db.rowLayout.items = { mode = "row", x = -208, y = 50 }
        ns.RequestRebuild()
        clickPart("util")
    elseif scene == "far-buffs" then     -- the same screen, another part chosen
        ns.db.rowLayout.util = { mode = "row", perLine = 2, x = -240, y = 350 }
        ns.db.rowLayout.items = { mode = "row", x = -208, y = 50 }
        ns.RequestRebuild()
        clickPart("buffs")
    elseif scene == "zoom" then
        ns.db.rowLayout.util = { mode = "row", perLine = 2, x = -240, y = 350 }
        ns.db.rowLayout.items = { mode = "row", x = -208, y = 50 }
        ns.RequestRebuild()
        clickPart("swing")
        for _ = 1, 3 do M.click(find(function(f) return rawget(f, "tip") == "ZOOM_IN" end)) M.advance(0.1) end
    elseif scene == "off" then           -- few parts, another colour, rows and icons out of the HUD
        ns.db.theme = "subtlety"
        for _, key in ipairs({ "buffs", "swing", "castbar" }) do ns.db.modules[key] = false end
        ns.db.rowLayout.main = { mode = "column", perLine = 3, x = -330, y = 0 }
        ns.db.rowLayout.items = { mode = "row" }
        ns.SetPlace("vanish", { row = "free", x = 220, y = -30 })
        ns.RequestRebuild()
        clickPart("swing")
    end
end
M.advance(0.2)

M.combat = false                             -- everything can be looked at from here on
-- Geometry with scales: rectangles in UIParent units.
local function scaleOf(f)
    local s = 1
    while f and f ~= UIParent do s = s * (f.__scale or 1) f = f.__parent end
    return s
end
local function corner(point, w, h)
    local x, y = w / 2, h / 2
    if point:find("LEFT") then x = 0 elseif point:find("RIGHT") then x = w end
    if point:find("TOP") then y = h elseif point:find("BOTTOM") then y = 0 end
    return x, y
end
local function rect(f, depth)
    depth = depth or 0
    if f == nil or f == UIParent or depth > 60 then return 0, 0, UIParent.__w, UIParent.__h end
    local s, pts = scaleOf(f), f.__points
    local w, h = f.__w * s, f.__h * s
    if #pts == 0 then local l, b = rect(f.__parent, depth + 1) return l, b, w, h end
    if pts[1][1] == "ALL" then return rect(f.__parent, depth + 1) end
    local left, right, top, bottom, cx, cy
    for _, p in ipairs(pts) do
        local point, a, b, c, d = p[1], p[2], p[3], p[4], p[5]
        local rel, relPoint, x, y = f.__parent, point, a or 0, b or 0
        if type(a) == "table" then
            rel = a
            if type(b) == "string" then relPoint, x, y = b, c or 0, d or 0 else x, y = b or 0, c or 0 end
        elseif type(a) == "string" then relPoint, x, y = a, b or 0, c or 0 end
        local rl, rb, rw, rh = rect(rel, depth + 1)
        local ax, ay = corner(relPoint, rw, rh)
        ax, ay = rl + ax + x * s, rb + ay + y * s
        if point:find("LEFT") then left = ax elseif point:find("RIGHT") then right = ax else cx = ax end
        if point:find("TOP") then top = ay elseif point:find("BOTTOM") then bottom = ay else cy = ay end
    end
    if f.__kind == "FontString" and f.__w == 0 then w = widthOf(f, f.__text) * s end
    if f.__kind == "FontString" and f.__h == 0 then h = f:GetStringHeight() * s end
    if left and right then w = right - left elseif right then left = right - w elseif not left then left = cx - w / 2 end
    if top and bottom then h = top - bottom elseif top then bottom = top - h elseif not bottom then bottom = cy - h / 2 end
    return left, bottom, w, h
end
M.rect = rect

-- Slider knobs follow their value -----------------------------------------------
for _, f in ipairs(M.frames) do
    if f.__kind == "Slider" and f.__thumb then
        local span = (f.__max or 1) - (f.__min or 0)
        local share = span > 0 and ((f.__value or 0) - (f.__min or 0)) / span or 0
        local _, _, w, h = M.rect(f)
        local t = f.__thumb
        if h > w then t.__points = { { "TOP", f, "TOP", 0, -share * (h - t.__h) } }
        else t.__points = { { "CENTER", f, "LEFT", t.__w / 2 + share * (w - t.__w), 0 } } end
    end
end

-- Pieces, from the back to the front ---------------------------------------------
local LAYER = { BACKGROUND = 1, BORDER = 2, ARTWORK = 3, OVERLAY = 4, HIGHLIGHT = 5 }
local children = {}
for index, f in ipairs(M.frames) do
    f.__index = index
    local p = f.__parent
    if p then children[p] = children[p] or {} table.insert(children[p], f) end
end
local pieces = {}
local function json(v)
    if type(v) == "string" then return '"' .. v:gsub('[\\"]', "\\%0"):gsub("\n", "\\n") .. '"' end
    if type(v) == "table" then local o = {} for i = 1, #v do o[i] = json(v[i]) end return "[" .. table.concat(o, ",") .. "]" end
    return tostring(v)
end
local function visit(f, level, alpha, clip)
    if not f.__shown then return end
    alpha = (f.__ownAlpha and 1 or alpha) * (type(f.__alpha) == "number" and f.__alpha or 1)
    local isRegion = f.__kind == "Texture" or f.__kind == "FontString"
    if f.__kind == "EditBox" and (f.__text or "") ~= "" then      -- its text, letter by letter over the width
        local l, b, w, h = M.rect(f)
        local perLine = math.max(1, math.floor(w / ((f.__size or 12) * 0.5)))
        local out, text = {}, f.__text:gsub("%s+", " "):sub(1, 2400)      -- the first lines are enough
        for i = 1, #text, perLine do out[#out + 1] = text:sub(i, i + perLine - 1) end
        local height = #out * (f.__size or 12) * 1.22
        pieces[#pieces + 1] = { level = level + 1, layer = 4, sub = 0, index = f.__index,
            out = string.format('{"x":%.2f,"y":%.2f,"w":%.2f,"h":%.2f,"scale":1,"alpha":%.3f,"color":%s,"texture":"","coord":[0,1,0,1],"gray":false,"text":%s,"size":%s,"outline":false,"justify":"LEFT","wrap":true,"clip":%s,"fixed":true}',
                l, b + h - height, w, height, alpha, json(f.__textColor or { 1, 1, 1, 1 }), json(table.concat(out, " ")), tostring(f.__size or 12), clip and json(clip) or "null") }
    end
    if f.__kind == "Line" then                   -- both ends from the middle of a frame
        local l, b, w, h = M.rect(f.__to[2])
        local x, y, s = l + w / 2, b + h / 2, scaleOf(f.__parent)
        pieces[#pieces + 1] = { level = level, layer = 4, sub = 0, index = f.__index,
            out = string.format('{"line":[%.2f,%.2f,%.2f,%.2f,%.2f],"alpha":%.3f,"color":%s,"clip":null}', x + f.__from[3] * s, y + f.__from[4] * s,
                x + f.__to[3] * s, y + f.__to[4] * s, f.__thick * s, alpha, json(f.__color)) }
        return
    end
    if isRegion then
        local l, b, w, h = M.rect(f)
        local s = scaleOf(f)
        local color = f.__kind == "FontString" and (f.__textColor or { 1, 1, 1, 1 }) or f.__color or f.__vertex or { 1, 1, 1, 1 }
        pieces[#pieces + 1] = { level = level, layer = LAYER[f.__layer or "ARTWORK"] or 3, sub = f.__sub or 0, index = f.__index,
            out = string.format('{"x":%.2f,"y":%.2f,"w":%.2f,"h":%.2f,"scale":%.4f,"alpha":%.3f,"color":%s,"texture":%s,"coord":%s,"gray":%s,"text":%s,"size":%s,"outline":%s,"justify":%s,"wrap":%s,"clip":%s,"fixed":%s}',
                l, b, w, h, s, alpha, json(color), f.__color and '"flat"' or json(tostring(f.__texture or "")), json(f.__coord or { 0, 1, 0, 1 }),
                tostring(f.__gray or false), f.__kind == "FontString" and json(f.__text or "") or "null", tostring(f.__size or 12),
                tostring(f.__outline or false), json(f.__justify or "CENTER"), tostring(f.__wrap ~= false and not (f.__kind == "FontString" and f.__w == 0 and #f.__points < 2)), clip and json(clip) or "null",
                tostring(f.__w > 0 or #f.__points >= 2)) }
        return
    end
    if f.__kind == "ScrollFrame" then local l, b, w, h = M.rect(f) clip = { l, b, w, h } end
    local own = f.__levelSet and f.__level or level
    for _, child in ipairs(children[f] or {}) do
        local region = child.__kind == "Texture" or child.__kind == "FontString"
        visit(child, region and own or (child.__levelSet and child.__level or own + 1), alpha, clip)
    end
end
local HUD = scene == "list" or scene:find("^fight") or scene:find("^panel") or scene:find("^handles")
if HUD then                                  -- the HUD itself, the mouse over a reminder
    -- Placed by screen coordinates on the mock's screen, narrower than this one.
    local point = ns.Click.list and ns.Click.list.__points[1]
    if point then point[4] = point[4] + (UIParent.__w - 1024) / 2 end
    for _, cell in pairs(ns.modules.fight.cells) do
        local at = cell.button and cell.button.list and cell.button.list.__points[1]
        if at then at[4] = at[4] + (UIParent.__w - 1024) / 2 end
    end
    visit(ns.root, 1, 1, nil)
    visit(ns.Click.holder, 60, 1, nil)
    if ns.Click.arena then ns.Click.arena.__shown = scene:find("^fight") ~= nil visit(ns.Click.arena, 80, 1, nil) end
else
    visit(DurandalOptions, 1, 1, nil)
end
table.sort(pieces, function(a, b)
    if a.level ~= b.level then return a.level < b.level end
    if a.layer ~= b.layer then return a.layer < b.layer end
    if a.sub ~= b.sub then return a.sub < b.sub end
    return a.index < b.index
end)
local l, b, w, h = M.rect(DurandalOptions)
if HUD then l, b, w, h = M.rect(ns.root) l, b, w, h = l - 60, b - 30, w + 420, h + 80 end
io.write(string.format('{"window":[%.2f,%.2f,%.2f,%.2f],"pieces":[\n', l, b, w, h))
for i, p in ipairs(pieces) do io.write(p.out, i < #pieces and ",\n" or "\n") end
io.write("]}\n")
for tag, err in pairs(ns.errors) do io.stderr:write("ERROR " .. tag .. ": " .. err .. "\n") end
for _, msg in ipairs(M.swallowed) do io.stderr:write("SWALLOWED " .. msg .. "\n") end
