-- Shared by the tests: the simulated client, the addon loaded on it, and a
-- small checker. dofile(TESTDIR .. "/boot.lua") after setting TESTDIR and
-- ADDONDIR; then BOOT.setup(...) and local ns = BOOT.load().
dofile(TESTDIR .. "/mock.lua")
local M = MOCK
BOOT = { fails = 0 }

-- Everything a level 60 paladin of each kind knows (highest ranks).
local COMMON = { 20271, 10333, 20924, 10314, 24239, 10308, 1020, 10310, 10278, 1044, 4987, 25292, 19943, 20293, 20308, 20349, 20357, 20164,
    25291, 25290, 20217, 10293, 10301, 19746, 25780 }
BOOT.talents = {
    vigil = { [1310911] = 1, [1311606] = 1, [20216] = 1, [426065] = 2, [20210] = 5 },
    shockadin = { [1311606] = 1, [20216] = 1, [20224] = 5, [429144] = 2, [20375] = 1, [20049] = 3, [1311084] = 5 },
    protection = { [1328544] = 1, [20925] = 1, [20177] = 5, [20127] = 5, [1311015] = 1, [1310994] = 1 },
    retEcho = { [1310735] = 1, [20375] = 1, [20049] = 3, [1311087] = 1, [20066] = 1 },
    retribution = { [20375] = 1, [20049] = 3, [25956] = 2 },
}
local SPELLS = {
    vigil = { 20930, 1311595, 20216 }, shockadin = { 20930, 20216, 20920 },
    protection = { 20928, 1311015, 1310994, 20423 }, retEcho = { 20920, 20066 }, retribution = { 20920 },
}
function BOOT.know(ids) for _, id in ipairs(ids) do M.player.known[id] = true end end
function BOOT.setup(kind)
    BOOT.know(COMMON)
    BOOT.know(SPELLS[kind] or {})
    M.player.talents = BOOT.talents[kind] or {}
    M.player.shield = kind == "protection"
end

function BOOT.load(saved)
    if saved ~= false then DurandalCharDB = saved or { welcomed = true } end
    local ns = {}
    for line in io.lines(ADDONDIR .. "/Durandal.toc") do
        line = line:gsub("\r", "")
        if line:match("%.lua$") and not line:match("^#") then assert(loadfile(ADDONDIR .. "/" .. line))("Durandal", ns) end
    end
    BOOT.ns = ns
    return ns
end
function BOOT.check(label, cond, detail)
    print((cond and "  ok   " or "  FAIL ") .. label .. ((not cond and detail ~= nil) and ("  -> " .. tostring(detail)) or ""))
    if not cond then BOOT.fails = BOOT.fails + 1 end
end
-- Errors kept by the addon, and those the game would have shown.
function BOOT.finish(name)
    local n = BOOT.fails
    for tag, err in pairs(BOOT.ns.errors) do n = n + 1 print("  ERROR " .. tag .. ": " .. err) end
    for _, msg in ipairs(M.swallowed) do n = n + 1 print("  SWALLOWED " .. msg) end
    for method in pairs(M.unknownMethods) do n = n + 1 print("  UNKNOWN METHOD " .. tostring(method)) end
    print(n == 0 and name .. ": all checks passed" or name .. ": FAILED " .. n)
    os.exit(n == 0 and 0 or 1)
end
