-- Durandal: who the enemies attack, for a tank in a group.
-- The game tells an addon the state of each enemy's threat (not its numbers):
-- who it attacks among the group. Quiet as long as everything is on the
-- player; a line above the HUD otherwise. Enemies other than the target are
-- known by their name plates: only those on screen count.
local _, ns = ...

local UI = ns.UI
local L = ns.L
local Call, Num, Bool, IsSecret = ns.Call, ns.Num, ns.Bool, ns.IsSecret

local threat = { key = "threat" }
ns.modules.threat = threat

local INSECURE, SECURE = 2, 3                  -- the enemy attacks this one (2: about to turn away)
local PLATES = 40
local LOST, LOOSE = { 1.00, 0.36, 0.30 }, { 1.00, 0.78, 0.30 }

-- loose: the target attacks an ally who is not a tank; on: which one;
-- fragile: it is about to leave the player; others: enemies on such allies.
local now = { loose = false, fragile = false, others = 0 }
ns.threat = now
threat.hidden = false                          -- the game does not tell here

-- Is it for this player at all? The drawing of the options window follows.
function threat.For()
    return (ns.db.threat == "always" or (ns.build and ns.build.tank)) and true or false
end

---------------------------------------------------------------------------
-- The other members of the group: { unit, tank }
---------------------------------------------------------------------------
local allies = {}
local function readGroup()
    allies = {}
    local raid = IsInRaid and Bool(Call(IsInRaid)) == true
    for i = 1, raid and 40 or 4 do
        local unit = (raid and "raid" or "party") .. i
        if Bool(Call(UnitExists, unit)) ~= true then break end
        if not raid or Bool(Call(UnitIsUnit, unit, "player")) ~= true then
            allies[#allies + 1] = { unit = unit, tank = ns.Plain(Call(UnitGroupRolesAssigned, unit)) == "TANK" }
        end
    end
end

-- Status of someone against an enemy: 0 to 3, nil when they are not fighting.
local function status(unit, enemy)
    local value = Call(UnitThreatSituation, unit, enemy)
    if IsSecret(value) then threat.hidden = true return nil end
    return Num(value)
end
-- "me", "fragile", or the ally it attacks. nil: a tank, a pet, nobody known.
local function attacked(enemy)
    local mine = status("player", enemy)
    if mine and mine >= SECURE then return "me" end
    if mine and mine >= INSECURE then return "fragile" end
    for _, ally in ipairs(allies) do
        local theirs = status(ally.unit, enemy)
        if theirs and theirs >= INSECURE then return not ally.tank and ally or nil end
    end
    return nil
end

---------------------------------------------------------------------------
-- Reading and drawing
---------------------------------------------------------------------------
local function read()
    threat.hidden = false
    local on = ns.state.hostile and attacked("target") or nil
    local loose = type(on) == "table"
    local others, sameKnown = 0, true
    for i = 1, PLATES do
        local plate = "nameplate" .. i
        if Bool(Call(UnitExists, plate)) == true and Bool(Call(UnitCanAttack, "player", plate)) == true then
            local same = Call(UnitIsUnit, plate, "target")
            if IsSecret(same) then sameKnown, same = false, false end
            if Bool(same) ~= true and type(attacked(plate)) == "table" then others = others + 1 end
        end
    end
    -- The target has a name plate too: not counted twice.
    if loose and not sameKnown and others > 0 then others = others - 1 end
    return loose, on == "fragile", others, loose and on.unit or nil
end

local function write(text, form, value)
    if not pcall(text.SetFormattedText, text, form, value) then text:SetText(L.THREAT_LOST_OTHER) end
end
local function draw()
    local f = threat.frame
    -- Being moved: something to take hold of.
    if threat.enabled and ns.Edit.IsActive() then
        f:SetAlpha(1)
        f.border:SetColor(LOST[1], LOST[2], LOST[3])
        f.text:SetTextColor(LOST[1], LOST[2], LOST[3])
        f.text:SetText(L.PART_threat)
        f.more:SetText("")
        return
    end
    local shown = threat.enabled and (now.loose or now.fragile or now.others > 0)
    f:SetAlpha(shown and 1 or 0)
    threat.shown = shown and true or false
    if not shown then return end
    local color = now.loose and LOST or LOOSE
    f.border:SetColor(color[1], color[2], color[3])
    f.text:SetTextColor(color[1], color[2], color[3])
    if now.loose then
        local name = Call(UnitName, now.on)
        if ns.Present(name) then write(f.text, L.THREAT_LOST, name) else f.text:SetText(L.THREAT_LOST_OTHER) end
    elseif now.fragile then
        f.text:SetText(L.THREAT_FRAGILE)
    else
        f.text:SetText(now.others == 1 and L.THREAT_ONE or string.format(L.THREAT_MANY, now.others))
    end
    f.more:SetText((now.loose or now.fragile) and now.others > 0 and "+" .. now.others or "")
end

local function update()
    if not threat.frame or ns.testing then return end
    local loose, fragile, others, on = false, false, 0, nil
    if threat.enabled and ns.state.combat and #allies > 0 then loose, fragile, others, on = read() end
    local changed = loose ~= now.loose
    now.loose, now.fragile, now.others, now.on = loose, fragile, others, on
    draw()
    if changed then ns.Fire("THREAT") end      -- the taunt lights up (Icons.lua)
end
threat.Update = update

ns.Listen("INIT", function()
    local f = CreateFrame("Frame", nil, ns.root)
    threat.frame = f
    f:SetAlpha(0)
    local back = f:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints()
    back:SetColorTexture(0.05, 0.055, 0.07, 0.88)
    f.border = UI.Border(f, LOST[1], LOST[2], LOST[3], 1)
    f.text = UI.Text(f, 11)
    f.text:SetPoint("CENTER", f, "CENTER", 0, 0)
    f.text:SetWordWrap(false)
    f.more = UI.Text(f, 11)
    f.more:SetPoint("RIGHT", f, "RIGHT", -4, 0)
    f.more:SetTextColor(LOOSE[1], LOOSE[2], LOOSE[3])

    readGroup()
    ns.On("GROUP_ROSTER_UPDATE", function() readGroup() update() end)
    ns.Listen("COMBAT", function() readGroup() update() end)
    ns.Listen("TARGET", update)
    ns.OnUnit("UNIT_THREAT_SITUATION_UPDATE", "player", update)
    ns.Every(0.25, "threat", update)
    ns.Listen("TEST", function(on)
        if on then
            now.loose, now.fragile, now.others = false, false, 2
            draw()
        else
            update()
        end
    end)
end)

-- Above the target's cast, or where it was dropped: takes no room in the stack.
function threat:Place(width)
    local db, f = ns.db, self.frame
    self.enabled = db.modules.threat and threat.For()
    local height = db.sizes.threat
    f:ClearAllPoints()
    f:SetSize(width, height)
    local x, y = ns.BlockPlace("threat")
    if x then f:SetPoint("TOPLEFT", ns.root, "TOP", x, y) else f:SetPoint("BOTTOM", ns.root, "TOP", 0, ns.BlocksAbove("threat")) end
    UI.SetFont(f.text, math.max(8, math.floor(height * 0.75)))
    UI.SetFont(f.more, math.max(8, math.floor(height * 0.75)))
    readGroup()
    update()
    return 0
end

ns.Listen("DIAG", function()
    ns.Print("Aggro: " .. (threat.enabled and "on" or "off") .. "  allies: " .. #allies .. "  hidden by the game: " .. tostring(threat.hidden)
        .. "  target loose: " .. tostring(now.loose) .. "  others loose: " .. now.others)
end)
