-- Durandal: when to change Seal, with Unsealed Wrath (level 40, Retribution).
-- Each hit with a Seal stores an Echo, that hits with the other Seal release.
-- A slow weapon stores three with Command and releases them with one hit of
-- Righteousness; a fast one does the opposite. The number stored is hidden
-- from addons in a fight: the game shows the cue itself, at three; the
-- player's own casts say which Seal is up.
local _, ns = ...

local UI = ns.UI
local Call, Num, Method = ns.Call, ns.Num, ns.Method

local swap = { key = "swap", cues = {} }
ns.modules.swap = swap

local SLOW = 3.15                              -- seconds between two hits
local FULL = 3
-- from: the Seal that is up and stores this Echo; to: the one to take next.
local PAIRS = {
    { echo = 1311703, from = "sealOfCommand", to = "sealOfRighteousness" },
    { echo = 1311704, from = "sealOfRighteousness", to = "sealOfCommand" },
}
local cues = swap.cues                         -- { host, slot, from, to, atLeast }
local speed

-- The Seal to store with.
function swap.Main()
    local choice = ns.db.swap
    if choice == "command" then return "sealOfCommand" end
    if choice == "righteousness" then return "sealOfRighteousness" end
    return (speed or SLOW) >= SLOW and "sealOfCommand" or "sealOfRighteousness"
end

local function readSpeed()
    if not ns.InCombat() then speed = Num(Call(UnitAttackSpeed, "player")) or speed end
end

-- The Seal to take, in gold. Shown by the game from `atLeast` Echoes on.
local function style(button, cue, size)
    Method(button, "SetSize", size, size)
    pcall(button.EnableMouse, button, false)
    local bar = ns.ChildOfGameAura("StatusBar", button)
    bar:SetAllPoints()
    if cue.atLeast > 1 then
        bar:Hide()
        button:SetApplicationBar(bar, { maxApplications = FULL, minApplications = cue.atLeast })
    end
    local back = bar:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints()
    back:SetColorTexture(0, 0, 0, 1)
    local icon = bar:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 2, -2)
    icon:SetPoint("BOTTOMRIGHT", -2, 2)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icon:SetTexture(ns.Click.Picture({ spell = ns.KnownSpell(cue.to) }))
    UI.Border(bar, 1, 0.82, 0.25, 1, "OVERLAY", 0)
    UI.Border(bar, 1, 0.82, 0.25, 1, "OVERLAY", 1)
end

local function update()
    local seal, main = ns.seal and ns.seal.key, swap.Main()
    for _, cue in ipairs(cues) do
        local on = swap.enabled and ns.state.combat and not ns.testing and seal == cue.from
            and cue.atLeast == (cue.from == main and FULL or 1)
        cue.host:SetAlpha(on and 1 or 0)
        cue.on = on and true or false
    end
end
swap.Update = update

function swap:Place()
    readSpeed()
    local bar = ns.modules.seal
    self.enabled = ns.db.swap ~= "never" and bar.enabled and (ns.talents.unsealedWrath or 0) > 0
        and ns.KnownSpell("sealOfCommand") ~= nil and ns.KnownSpell("sealOfRighteousness") ~= nil
    if self.enabled then
        local size = math.floor(ns.db.sizes.seal * 2 + 0.5)
        if #cues == 0 and ns.GameAuraReady() then
            for _, pair in ipairs(PAIRS) do
                for _, atLeast in ipairs({ FULL, 1 }) do
                    local cue = { from = pair.from, to = pair.to, atLeast = atLeast }
                    cue.host = CreateFrame("Frame", nil, ns.root)
                    cue.host:SetSize(size, size)
                    cue.host:SetAlpha(0)
                    cue.slot = ns.GameAura("swap_" .. pair.from .. atLeast, "player", cue.host, "HELPFUL|PLAYER",
                        { includeSpellIDs = { [pair.echo] = true } }, function(b) style(b, cue, size) end)
                    cues[#cues + 1] = cue
                end
            end
        end
        -- Left of the Seal bar: the reminders stand there only out of a fight.
        for _, cue in ipairs(cues) do
            cue.host:SetSize(size, size)
            cue.host:ClearAllPoints()
            cue.host:SetPoint("RIGHT", bar.frame, "LEFT", -6, 0)
            if cue.slot then ns.PlaceGameAura(cue.slot.button, nil, cue.host, size) end
        end
    end
    update()
    return 0
end

ns.Listen("INIT", function()
    ns.Listen("SEAL", update)
    local function weapon() readSpeed() update() end
    ns.On("PLAYER_EQUIPMENT_CHANGED", weapon)
    ns.OnUnit("UNIT_ATTACK_SPEED", "player", weapon)
    ns.Listen("TEST", update)
    ns.Listen("COMBAT", function()
        readSpeed()
        update()
        for _, cue in ipairs(cues) do ns.RefreshGameAura(cue.slot) end
    end)
end)

ns.Listen("DIAG", function()
    if (ns.talents.unsealedWrath or 0) == 0 then return end
    local made = 0
    for _, cue in ipairs(cues) do if cue.slot then made = made + 1 end end
    ns.Print("Change of Seal: " .. (swap.enabled and "on" or "off") .. "  weapon speed: " .. tostring(speed) .. "  store with: " .. swap.Main()
        .. "  drawn by the game: " .. made .. "/4")
end)
