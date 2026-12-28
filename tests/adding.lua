-- A row in the settings: an "x" takes an icon out, "+" adds an ability, from
-- what is off, another row or the rest of the spellbook.
TESTDIR, ADDONDIR = arg[1], arg[2]
dofile(TESTDIR .. "/boot.lua")
local M, check = MOCK, BOOT.check
BOOT.setup("shockadin")
BOOT.know({ 2812, 6940, 10326 })
M.player.known[20930] = nil                  -- its rank is only in the spellbook, below
M.items[5512] = { name = "Minor Healthstone", spell = 6262 }
M.bags[5512] = 1
-- { name, id, rank, passive, itemType }; "Spell<id>" is the name the client gives an id.
local BOOK = { { "Sense Undead", 5502 }, { "Parry", 3127, "", true }, { "Attack", 6603 }, { "Cooking", 2549 }, { "Cooking", 2550 },
    { "Spell642", 1020 }, { "Spell1311606", 999000 }, { "Spell1311606", 999001 }, { "Fishing", 7620, "", false, 2 },
    { "Spell19740", 25291 }, { "Spell19740", 999002 }, { "Spell25782", 999003 }, { "Spell25782", 999004 }, { "Spell465", 10293 }, { "Spell25780", 25780 } }
M.book = BOOK
local ns = BOOT.load()
M.fire("PLAYER_LOGIN") M.advance(1)
SlashCmdList["DURANDAL"]("") M.advance(0.1)

local function visible(f) while f and f ~= UIParent do if not f.__shown then return false end f = f.__parent end return true end
local function find(test) for _, f in ipairs(M.frames) do if f.__kind == "Button" and visible(f) and test(f) then return f end end end
local function press(f) if f then M.click(f) M.advance(0.3) else check("found what to press", false, debug.traceback()) end end
local function open(key) press(find(function(f) return rawget(f, "opens") == key end)) end
local function plus(row) return find(function(f) return rawget(f, "adds") == row end) end
local function offered(id) return find(function(f) return rawget(f, "action") and f.entry and f.entry.itemID == id end) end
local function inRow(id) return find(function(f) return rawget(f, "rowName") and not rawget(f, "action") and f.entry and f.entry.itemID == id end) end
local function keys(rowName)
    local out = {}
    for _, i in ipairs(ns.Edit.RowItems(rowName)) do out[#out + 1] = i.itemID end
    return table.concat(out, " ")
end
local function has(rowName, id) return (" " .. keys(rowName) .. " "):find(" " .. id .. " ", 1, true) ~= nil end
local function text(s) for _, f in ipairs(M.frames) do if f.__kind == "FontString" and f.__text == s and visible(f) then return true end end return false end
local function done() press(find(function(f) return rawget(f, "closes") end)) end

local first = { main = keys("main"), util = keys("util"), items = keys("items"), tiles = keys("tiles") }
for _, key in ipairs({ "main", "util", "items" }) do
    open(key)
    check("a + for " .. key, plus(key) ~= nil)
end
open("mana")
check("none for a bar", find(function(f) return rawget(f, "adds") end) == nil)

-- What is offered ------------------------------------------------------------------
open("main")
press(plus("main"))
check("it opens the choice", text(ns.L.ADD_TITLE:format(ns.L.PART_main)) and text(ns.L.ADD_OFF))
check("what is off, what is in the other rows", offered("holyWrath") ~= nil and offered("sealOfLight") ~= nil and offered("cleanse") ~= nil
    and offered("divineShield") ~= nil and offered("healthstone") ~= nil)
check("nothing of its own row", offered("judgement") == nil and offered("holyShock") == nil)
check("the rest of the spellbook, by its last rank", offered("custom5502") ~= nil and offered("custom2550") ~= nil and offered("custom2549") == nil)
check("not what is passive, still to learn, or the attack", offered("custom3127") == nil and offered("custom7620") == nil and offered("custom6603") == nil)
check("no spell twice for a rank that Durandal does not list", ns.KnownSpell("holyShock") == 999001 and offered("custom999001") == nil and offered("custom999000") == nil)
do
    local wrong
    for _, key in ipairs({ "blessingOfMight", "blessingOfWisdom", "blessingOfKings", "devotionAura", "retributionAura", "concentrationAura", "righteousFury" }) do
        if ns.KnownSpell(key) == nil or offered(key) then wrong = key end
    end
    for _, id in ipairs({ 25291, 999002, 999003, 999004, 10293, 25780 }) do if offered("custom" .. id) then wrong = id end end
    check("no blessing, aura or Righteous Fury: the panel has them", wrong == nil, wrong)
    check("but Freedom, Protection and Sacrifice are", offered("blessingOfFreedom") and offered("blessingOfProtection") and offered("blessingOfSacrifice"))
end
check("the HUD has not changed", keys("main") == first.main and keys("util") == first.util and keys("items") == first.items and keys("tiles") == first.tiles)

-- Adding ---------------------------------------------------------------------------
press(offered("divineShield"))
check("Divine Shield joins the end of the rotation", keys("main") == first.main .. " divineShield", keys("main"))
check("and leaves the utilities", not has("util", "divineShield"), keys("util"))
check("still choosing, without it", offered("divineShield") == nil and offered("hammerOfJustice") ~= nil)
press(offered("cleanse"))
check("one that was off shows", keys("main") == first.main .. " divineShield cleanse", keys("main"))
press(offered("custom5502"))
check("an ability of the spellbook", keys("main") == first.main .. " divineShield cleanse custom5502" and ns.db.customSpells == "5502", keys("main"))
check("offered no more", offered("custom5502") == nil and offered("custom2550") ~= nil)
done()
check("Done: back to the rotation", plus("main") ~= nil and text(ns.L.DESC_main))

-- The "x" ----------------------------------------------------------------------------
do
    local cleanse = inRow("cleanse")
    M.click(cleanse, "OnEnter")
    check("an x under the mouse", cleanse.cross:IsShown())
    M.click(cleanse) M.click(cleanse)
    M.advance(0.3)
    check("a double click takes out only one", keys("main") == first.main .. " divineShield custom5502", keys("main"))
    check("the x stays on what is now under the mouse", inRow("custom5502") == cleanse and cleanse.cross:IsShown())
    M.click(cleanse, "OnLeave")
    check("and leaves with it", not cleanse.cross:IsShown())
    check("no place kept in a row that is not its own", ns.GetPlace("cleanse") == nil)
end
press(plus("main"))
check("it waits behind the +", offered("cleanse") ~= nil)
done()
press(inRow("judgement")) press(plus("main")) press(offered("judgement"))
check("one of this row takes its place again", keys("main") == first.main .. " divineShield custom5502", keys("main"))
done()
press(inRow("custom5502"))
check("an ability of the spellbook taken out", not has("main", "custom5502"), keys("main"))
press(plus("main"))
check("it waits there too", offered("custom5502") ~= nil)
press(offered("custom5502"))
check("and its number is not written twice", ns.db.customSpells == "5502" and has("main", "custom5502"), ns.db.customSpells)

-- A new rank of an ability already followed
press(offered("custom2550"))
do
    local was = C_Spell.GetSpellName
    C_Spell.GetSpellName = function(id) return (id == 2550 or id == 3413) and "Cooking" or was(id) end
    BOOK[#BOOK + 1] = { "Cooking", 3413 }
    ns.RequestRebuild() M.advance(0.3)
    check("a later rank is not offered beside it", has("main", "custom2550") and offered("custom3413") == nil)
    C_Spell.GetSpellName = was
    BOOK[#BOOK] = nil
    ns.RequestRebuild() M.advance(0.3)
end

-- The other rows ---------------------------------------------------------------------
open("util") press(plus("util")) press(offered("divineShield"))
check("Divine Shield sent back", not has("main", "divineShield") and keys("util"):find("divineShield$") ~= nil, keys("util"))
open("util")
check("a click on the part closes the choice", plus("util") ~= nil)
open("main") press(plus("main")) press(offered("healthstone"))
check("a consumable in the rotation", has("main", "healthstone") and not has("items", "healthstone"), keys("main"))
open("items")
check("another part closes it too", plus("items") ~= nil and offered("judgement") == nil)
press(plus("items")) press(offered("hammerOfJustice"))
check("Hammer of Justice with the trinkets", keys("items"):find("hammerOfJustice$") ~= nil, keys("items"))
SlashCmdList["DURANDAL"]("") SlashCmdList["DURANDAL"]("") M.advance(0.1)
check("closed and opened again: the settings", plus("items") ~= nil)

-- An icon placed outside the rows goes back to its own once taken out
ns.SetPlace("layOnHands", { row = "free", x = 100, y = 0 })
ns.RequestRebuild() M.advance(0.3)
open("util") press(inRow("layOnHands"))
check("a free icon taken out keeps no place", ns.GetPlace("layOnHands") == nil and not has("free", "layOnHands") and not has("util", "layOnHands"))

-- Effects ----------------------------------------------------------------------------
for key in pairs(ns.AURAS) do ns.BuildDB().tiles[key] = true end
ns.RequestRebuild() M.advance(0.3) open("mana") open("tiles")
check("effects: no + while they are all there", plus("tiles") == nil)
ns.BuildDB().tiles.vengeance = false
ns.RequestRebuild() M.advance(0.3) open("mana") open("tiles")
press(plus("tiles"))
do
    local only = offered("tile:vengeance") ~= nil
    for _, f in ipairs(M.frames) do
        if rawget(f, "action") and rawget(f, "entry") and visible(f) and f.entry.itemID ~= "tile:vengeance" then only = false end
    end
    check("one is off: the + offers it, and nothing else", only and not text(ns.L.ADD_BOOK))
end
press(offered("tile:vengeance"))
check("added among the effects", has("tiles", "tile:vengeance"), keys("tiles"))

-- In a fight, the HUD waits -------------------------------------------------------------
open("main")
M.setCombat(true) M.advance(0.3)
press(plus("main")) press(offered("holyWrath"))
M.setCombat(false) M.advance(1)
check("chosen in a fight: there after it, at its own place", has("main", "holyWrath"), keys("main"))

-- Kept: the text of the settings carries it all
local mine = keys("main")
local shared = ns.ExportSettings()
ns.ResetSettings() ns.RequestRebuild() M.advance(0.3)
check("after a reset, as at first", keys("main") == first.main and keys("util") == first.util, keys("main"))
ns.ImportSettings(shared) ns.RequestRebuild() M.advance(0.3)
check("back with the text", keys("main") == mine and has("items", "hammerOfJustice"), keys("main"))

-- The game writes the tooltip of a spell again once it knows it: our words come back
do
    local words, was = {}, GameTooltip
    GameTooltip = setmetatable({ shown = false,
        SetOwner = function() words = {} end, SetSpellByID = function() words = { "Repentance" } end,
        AddLine = function(_, line) words[#words + 1] = line end, NumLines = function() return #words end,
        Show = function(self) self.shown = true end, Hide = function(self) self.shown = false end, IsShown = function(self) return self.shown end,
    }, { __index = function() return function() end end })
    for i = 1, 6 do _G["GameTooltipTextLeft" .. i] = { GetText = function() return words[i] end } end
    open("util")
    local cell = inRow("blessingOfFreedom")
    M.click(cell, "OnEnter")
    check("our words at the end of the tooltip", words[#words] == ns.L.TIP_HIDE)
    M.advance(0.2)
    check("once", #words == 2, #words)
    words = { "Blessing of Freedom", "Mana", "Spell ID" }
    M.advance(0.2)
    check("lost, they come back", #words == 4 and words[4] == ns.L.TIP_HIDE, table.concat(words, " | "))
    M.click(cell, "OnLeave")
    check("and the tooltip goes", not GameTooltip:IsShown())
    GameTooltip = was
end

-- A client without that spellbook
C_SpellBook.GetNumSpellBookSkillLines = nil
ns.RequestRebuild() M.advance(0.3)
open("main") press(plus("main"))
check("no spellbook to read: the other rows all the same", offered("blessingOfFreedom") ~= nil and not text(ns.L.ADD_BOOK))
BOOT.finish("adding")
