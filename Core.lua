-- Durandal: core. Namespace, secret-value helpers, saved settings, events,
-- ticker, message bus and slash commands.
--
-- WoW Forever (client 1.60.x, interface 16001) runs the modern engine: in
-- combat most combat values (health, mana, auras, cooldown numbers) reach
-- addons as "secret values". A secret can be stored and handed to widgets
-- (StatusBar:SetValue, FontString:SetFormattedText, Cooldown from a duration
-- object...) but any comparison, arithmetic or concatenation raises an error.
-- Rule followed everywhere: a value coming from the game is never compared
-- or computed with before ns.IsSecret() has cleared it.
local ADDON, ns = ...

ns.name = ADDON
ns.version = "dev"           -- replaced below by the version written in the .toc
ns.modules = {}

---------------------------------------------------------------------------
-- Secret-safe helpers
---------------------------------------------------------------------------
local issecretvalue = issecretvalue
local type, pcall, select, tostring = type, pcall, select, tostring

function ns.IsSecret(v)
    if issecretvalue then
        return issecretvalue(v) == true
    end
    return false
end
local IsSecret = ns.IsSecret

-- The value when readable, nil when secret.
function ns.Plain(v)
    if IsSecret(v) then return nil end
    return v
end

-- A readable number, else nil.
function ns.Num(v)
    if IsSecret(v) then return nil end
    if type(v) == "number" then return v end
    return nil
end

-- true / false for a readable flag (nil counts as false); nil when secret.
function ns.Bool(v)
    if IsSecret(v) then return nil end
    return v and true or false
end

-- "Something is there": a secret counts as present, without testing it.
function ns.Present(v)
    if IsSecret(v) then return true end
    return v ~= nil
end

-- pcall that returns the results, or nothing on error.
local function finish(ok, ...)
    if ok then return ... end
    return nil
end
function ns.Call(fn, ...)
    if type(fn) ~= "function" then return nil end
    return finish(pcall(fn, ...))
end
local Call = ns.Call

-- obj:method(...) only when the method exists; errors swallowed.
function ns.Method(obj, name, ...)
    if not obj then return nil end
    local fn = obj[name]
    if type(fn) ~= "function" then return nil end
    return finish(pcall(fn, obj, ...))
end

-- The version is written once, in the .toc, by the release packager (from
-- the git tag). A working copy still holds the placeholder: shown as "dev".
do
    local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    local version = get and ns.Plain(ns.Call(get, ADDON, "Version"))
    if type(version) == "string" and version ~= "" and not version:find("@", 1, true) then
        ns.version = version
    end
end

---------------------------------------------------------------------------
-- Chat output and guarded execution
---------------------------------------------------------------------------
local PREFIX = "|cfff5d76eDurandal|r: "
function ns.Print(msg)
    local frame = DEFAULT_CHAT_FRAME
    if frame and frame.AddMessage then
        frame:AddMessage(PREFIX .. tostring(msg))
    elseif print then
        print(PREFIX .. tostring(msg))
    end
end

ns.errors = {}
local errorCount = {}
local MAX_ERRORS = 5

-- Wraps fn: an error is recorded, reported once, and after MAX_ERRORS the
-- function is switched off so one broken module never takes the HUD down.
function ns.Guard(tag, fn)
    return function(...)
        local n = errorCount[tag] or 0
        if n >= MAX_ERRORS then return end
        local ok, err = pcall(fn, ...)
        if not ok then
            n = n + 1
            errorCount[tag] = n
            local text = IsSecret(err) and "(secret error)" or tostring(err)
            ns.errors[tag] = text
            if n == 1 then
                ns.Print("|cffff6060" .. tag .. "|r: " .. text)
            elseif n == MAX_ERRORS then
                ns.Print("|cffff6060" .. tag .. "|r disabled after repeated errors. /durandal diag")
            end
        end
    end
end

---------------------------------------------------------------------------
-- Message bus (addon-internal)
---------------------------------------------------------------------------
local listeners = {}
function ns.Listen(msg, fn)
    local list = listeners[msg]
    if not list then list = {} listeners[msg] = list end
    list[#list + 1] = ns.Guard("msg:" .. msg .. "#" .. (#list + 1), fn)
end
function ns.Fire(msg, ...)
    local list = listeners[msg]
    if not list then return end
    for i = 1, #list do list[i](...) end
end

---------------------------------------------------------------------------
-- Game events
---------------------------------------------------------------------------
local eventFrame = CreateFrame("Frame")
local handlers = {}
ns.eventFrame = eventFrame

function ns.On(event, fn)
    local list = handlers[event]
    if not list then
        list = {}
        handlers[event] = list
        -- An event unknown to this client raises: keep going without it.
        if not pcall(eventFrame.RegisterEvent, eventFrame, event) then
            ns.missingEvents = ns.missingEvents or {}
            ns.missingEvents[event] = true
        end
    end
    list[#list + 1] = ns.Guard("event:" .. event .. "#" .. (#list + 1), fn)
end

eventFrame:SetScript("OnEvent", function(_, event, ...)
    local list = handlers[event]
    if not list then return end
    for i = 1, #list do list[i](...) end
end)

-- Unit-filtered events (their own frame each: RegisterUnitEvent replaces
-- earlier registrations of the same event on a frame).
function ns.OnUnit(event, unit, fn, unit2)
    local frame = CreateFrame("Frame")
    local ok
    if unit2 then
        ok = pcall(frame.RegisterUnitEvent, frame, event, unit, unit2)
    else
        ok = pcall(frame.RegisterUnitEvent, frame, event, unit)
    end
    if not ok then
        ns.missingEvents = ns.missingEvents or {}
        ns.missingEvents[event] = true
        return nil
    end
    local guarded = ns.Guard("unit:" .. event .. ":" .. unit, fn)
    frame:SetScript("OnEvent", function(_, _, ...) guarded(...) end)
    return frame
end

---------------------------------------------------------------------------
-- Ticker: one OnUpdate for the whole addon
---------------------------------------------------------------------------
local tickers = {}
function ns.Every(interval, tag, fn)
    tickers[#tickers + 1] = { interval = interval, left = 0, fn = ns.Guard("tick:" .. tag, fn) }
end
local frameFns = {}
function ns.EachFrame(tag, fn)
    frameFns[#frameFns + 1] = ns.Guard("frame:" .. tag, fn)
end

local updateFrame = CreateFrame("Frame")
updateFrame:SetScript("OnUpdate", function(_, elapsed)
    if not ns.ready then return end
    for i = 1, #frameFns do frameFns[i](elapsed) end
    for i = 1, #tickers do
        local t = tickers[i]
        t.left = t.left - elapsed
        if t.left <= 0 then
            t.left = t.interval
            t.fn()
        end
    end
end)

---------------------------------------------------------------------------
-- Saved settings
---------------------------------------------------------------------------
ns.defaults = {
    locked = true,
    x = 0, y = -118,            -- offset of the HUD's top centre from the screen centre
    scale = 1.0,
    width = 228,
    alphaCombat = 1.0,
    alphaIdle = 0.45,           -- out of combat with no hostile target
    visibility = "always",      -- "always" | "target" | "combat"
    hideMounted = true,
    theme = "auto",             -- "auto" | theme key (see Data.THEMES)
    language = "auto",          -- "auto" | "enUS" | "frFR"
    auraMode = "auto",          -- "auto" | "native" | "model"
    modules = {
        buffs = true,           -- active buffs + crowd control row
        tiles = true,           -- maintenance tiles (Slice and Dice, Rupture...)
        seal = true,            -- the active Seal and its time left
        mana = true,
        swing = true,
        main = true,            -- rotation / burst icons
        util = true,            -- utility icons
        items = true,           -- trinkets, potions, bandages, healthstones
        castbar = true,         -- target cast + interrupt alert
        threat = true,          -- enemies that attack an ally (for a tank)
        group = true,           -- blessings panel: aura, Righteous Fury, own blessing on each ally
        cleanse = true,         -- in a fight: which allies can be cleansed, and a click to do it
        prep = true,            -- before a fight: oil (and the above without the panel)
        trinket = true,         -- the same: trinket to change
    },
    prep = { blessing = true, aura = true },       -- which of them, without the panel
    track = { aura = "red", fury = "grey", oath = "red", blessing = "red" },       -- each line of the panel, when missing: see ns.TRACKED
    groupNames = true,          -- names beside the icons of the panel
    groupClass = true,          -- and the class, in a corner of the icon
    groupCombat = false,        -- the panel stays in a fight
    forbearance = false,        -- its time left, on the spells it blocks
    swap = "auto",              -- when to change Seal; which one stores: "auto" (weapon speed) | "command" | "righteousness" | "never"
    threat = "auto",            -- for whom: "auto" (a tank) | "always"
    oils = "always",            -- weapon oils and stones: "always" | "instance" | "never"
    trinkets = "always",        -- trinket to change: "always" | "instance"
    -- Where the player put each reminder ("blessing", "aura", "trinket"...),
    -- whatever the build: { order = rank in their block } or, on its own,
    -- { row = "free", x, y, size } (as for the spells).
    reminderPlaces = {},
    sizes = {
        buffs = 22, tiles = 34, seal = 16, mana = 15, swing = 5, main = 30, util = 25, items = 25, castbar = 12, threat = 16, prep = 22, group = 22, cleanse = 22,
    },
    -- Where the icon rows go: "stack" (inside the HUD, the default), or
    -- detached as a "row" or a "column" whose top-left corner sits at x, y
    -- from the HUD's top centre (nil until first moved: beside the HUD).
    -- perLine: icons per line, or per column (0 = automatic).
    rowLayout = { main = { mode = "stack" }, util = { mode = "stack" }, items = { mode = "stack" }, prep = { mode = "stack" }, group = { mode = "stack" }, cleanse = { mode = "stack" },
        castbar = { mode = "stack" }, threat = { mode = "stack" } },
    manaText = true,
    manaCost = true,            -- mark the cost of the main attack
    manaCast = true,            -- show what the spell being cast will take
    manaRule = true,            -- the five-second rule
    reserve = 3,                -- mark the mana of this many heals (0 = no mark)
    manaLowGlow = true,
    lowMana = 0.2,
    countdownNumbers = true,
    showKeybinds = true,
    glow = {
        attack = true,          -- the main attack of the build is ready
        execute = true,         -- Hammer of Wrath and Exorcism, when they can be used
        taunt = true,           -- the target attacks an ally and the taunt is ready
        missing = true, expiring = true, interrupt = true,
    },
    glowColor = "gold",         -- highlight colour: see Widgets.HIGHLIGHTS, or "theme"
    glowSize = 1.0,             -- halo size multiplier
    sound = { interrupt = false },
    -- Per-build overrides: builds[buildKey].spells[key] / .tiles[key] = true / false
    builds = {},
    customBuffs = "",           -- extra spell ids (self buffs) for the buff row
    customSpells = "",          -- extra spell ids (cooldowns) for the utility row
    customItems = "",           -- extra item ids for the items row (shown while carried or worn)
}

local function mergeDefaults(dst, src)
    for k, v in pairs(src) do
        if type(v) == "table" then
            if type(dst[k]) ~= "table" then dst[k] = {} end
            mergeDefaults(dst[k], v)
        elseif dst[k] == nil then
            dst[k] = v
        end
    end
end

ns.MergeDefaults = mergeDefaults

function ns.LoadSettings()
    -- A character that never ran Durandal sees the welcome page once.
    local fresh = type(DurandalCharDB) ~= "table" or next(DurandalCharDB) == nil
    if type(DurandalCharDB) ~= "table" then DurandalCharDB = {} end
    if type(DurandalDB) ~= "table" then DurandalDB = {} end
    mergeDefaults(DurandalCharDB, ns.defaults)
    ns.db = DurandalCharDB
    if type(ns.db.cleanse) == "boolean" then ns.db.modules.cleanse, ns.db.cleanse = ns.db.cleanse, nil end      -- 0.2.1
    -- 1.6.1: these two had settings of their own. "auto" was the default: grey now.
    if ns.db.fury == "always" then ns.db.track.fury = "red" elseif ns.db.fury == "never" then ns.db.track.fury = "never" end
    if ns.db.oath == false then ns.db.track.oath = "never" end
    ns.db.fury, ns.db.oath = nil, nil
    if not fresh and ns.db.welcomed == nil then ns.db.welcomed = true end
end

function ns.ResetSettings()
    local keep = DurandalCharDB
    for k in pairs(keep) do keep[k] = nil end
    mergeDefaults(keep, ns.defaults)
    keep.welcomed = true
    ns.db = keep
end

---------------------------------------------------------------------------
-- When may the HUD be laid out? Its frames host the game's protected aura
-- buttons: moving or resizing them is refused in combat, and in any other
-- state where the client refuses protected calls. Layout work is done when
-- allowed, and queued otherwise.
---------------------------------------------------------------------------
function ns.InCombat()
    return InCombatLockdown and InCombatLockdown() and true or false
end

local RESTRICTIONS = { "Combat", "Encounter", "ChallengeMode", "PvPMatch" }

-- Name of an active restriction (fight, boss encounter, PvP match...) during
-- which the client hides combat data from addons, or nil. A battleground
-- keeps "PvPMatch" active for the whole match, in and out of combat.
function ns.Restriction()
    local RA = C_RestrictedActions
    local types = Enum and Enum.AddOnRestrictionType
    if RA and RA.IsAddOnRestrictionActive and types then
        for _, name in ipairs(RESTRICTIONS) do
            local kind = types[name]
            if kind ~= nil and ns.Bool(ns.Call(RA.IsAddOnRestrictionActive, kind)) == true then
                return name
            end
        end
    end
    if ns.InCombat() then return "Combat" end
    return nil
end

-- frame: the one to ask about, instead of the HUD.
function ns.CanLayout(frame)
    if ns.InCombat() then return false end
    local RA = C_RestrictedActions
    frame = frame or ns.root
    if RA and RA.CheckAllowProtectedFunctions and frame then
        local allowed = ns.Call(RA.CheckAllowProtectedFunctions, frame, true)
        if not ns.IsSecret(allowed) and allowed == false then return false end
    end
    return true
end

local pendingRebuild = false
local builtOnce = false
function ns.RequestRebuild()
    if not ns.ready then
        pendingRebuild = true
        return
    end
    local blocked = not ns.CanLayout()
    if blocked and builtOnce then
        pendingRebuild = true
        return
    end
    -- The very first build may run while blocked (login or /reload in the
    -- middle of a fight): nothing protected exists yet. It is done again
    -- later, to attach the game's aura display.
    pendingRebuild = blocked
    builtOnce = true
    ns.Fire("REBUILD")
end

local function retryRebuild()
    if pendingRebuild and ns.ready and ns.CanLayout() then
        pendingRebuild = false
        ns.Fire("REBUILD")
    end
end
function ns.RebuildPending()
    return pendingRebuild
end

---------------------------------------------------------------------------
-- Startup
---------------------------------------------------------------------------
local function isPaladin()
    local _, class = UnitClass("player")
    return ns.Plain(class) == "PALADIN"
end

local started = false
local function start()
    if started then return end
    started = true
    ns.LoadSettings()
    if not isPaladin() then
        ns.notPaladin = true
        return
    end
    ns.Fire("INIT")          -- modules create their frames
    ns.ready = true
    ns.RequestRebuild()
end

ns.On("PLAYER_LOGIN", start)
ns.On("PLAYER_ENTERING_WORLD", function()
    start()
    if ns.ready then ns.RequestRebuild() end
end)
ns.On("PLAYER_REGEN_ENABLED", function()
    ns.Fire("COMBAT", false)
    retryRebuild()
end)
ns.On("PLAYER_REGEN_DISABLED", function()
    ns.Fire("COMBAT", true)
end)
ns.On("ADDON_RESTRICTION_STATE_CHANGED", function()
    ns.Fire("RESTRICTION")
    retryRebuild()
end)
ns.Every(2, "pendingRebuild", retryRebuild)

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------
local function diag()
    ns.Print("v" .. ns.version .. "  interface " .. tostring(select(4, GetBuildInfo())))
    if ns.notPaladin then ns.Print("Not a paladin: HUD inactive.") return end
    local b = ns.build
    if b then ns.Print("Build: " .. tostring(b.label) .. "  tree points " .. ns.treePoints.holy .. "/" .. ns.treePoints.protection .. "/" .. ns.treePoints.retribution) end
    ns.Print("Secrets API: " .. tostring(issecretvalue ~= nil) .. "  auras: " .. tostring(ns.auraPath or "?"))
    local inInstance, instanceType = ns.Call(IsInInstance)
    ns.Print("Restriction: " .. tostring(ns.Restriction() or "none") .. "  combat lockdown: " .. tostring(ns.InCombat())
        .. "  layout allowed: " .. tostring(ns.CanLayout()) .. "  rebuild waiting: " .. tostring(ns.RebuildPending())
        .. "  instance: " .. tostring(ns.Plain(instanceType) or ns.Plain(inInstance)))
    ns.Print("Talents read exactly: " .. tostring(ns.talentsExact))
    if ns.auraNotes then
        for k, v in pairs(ns.auraNotes) do ns.Print("  aura " .. k .. ": " .. tostring(v)) end
    end
    if ns.missingEvents then
        local list = {}
        for e in pairs(ns.missingEvents) do list[#list + 1] = e end
        ns.Print("Unknown events: " .. table.concat(list, ", "))
    end
    local any = false
    for tag, err in pairs(ns.errors) do
        any = true
        ns.Print("|cffff6060" .. tag .. "|r x" .. tostring(errorCount[tag]) .. ": " .. err)
    end
    if not any then ns.Print("No errors recorded.") end
    ns.Fire("DIAG")
end

SLASH_DURANDAL1 = "/durandal"
SLASH_DURANDAL2 = "/dur"
SlashCmdList["DURANDAL"] = function(msg)
    msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    local cmd, arg = msg:match("^(%S+)%s*(.*)$")
    cmd = cmd or ""
    if ns.notPaladin then ns.Print("This character is not a paladin.") return end
    if cmd == "" or cmd == "options" or cmd == "config" then
        ns.Fire("OPTIONS")
    elseif cmd == "layout" or cmd == "ordre" or cmd == "order" then
        ns.Fire("OPTIONS", "layout")
    elseif cmd == "share" or cmd == "copy" or cmd == "partage" then
        ns.Fire("OPTIONS", "share")
    elseif cmd == "lock" then
        ns.db.locked = true
        ns.Fire("LOCK", true)
    elseif cmd == "unlock" or cmd == "move" then
        ns.db.locked = false
        ns.Fire("LOCK", false)
    elseif cmd == "test" then
        ns.Fire("TEST_TOGGLE")
    elseif cmd == "reset" then
        ns.ResetSettings()
        ns.RequestRebuild()
        ns.Print("Settings reset.")
    elseif cmd == "scale" and tonumber(arg) then
        ns.db.scale = math.max(0.5, math.min(2.5, tonumber(arg)))
        ns.RequestRebuild()
    elseif cmd == "auras" and (arg == "auto" or arg == "native" or arg == "model") then
        ns.db.auraMode = arg
        ns.RequestRebuild()
        ns.Print("Aura display: " .. arg)
    elseif cmd == "keys" then
        ns.Fire("KEYS_DIAG")
    elseif cmd == "diag" then
        diag()
    elseif cmd == "report" or cmd == "rapport" then
        ns.Fire("OPTIONS", "report")
    else
        ns.Print("/durandal  |  layout  |  share  |  lock  |  unlock  |  test  |  scale <0.5-2.5>  |  auras auto/native/model  |  keys  |  reset  |  diag  |  report")
    end
end
