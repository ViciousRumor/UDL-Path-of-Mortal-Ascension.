-- Regression audit for Black List war target snapshots, quest text amendments,
-- Crimson foreground text contrast, and Watch-Inbox.ps1 opening text.

local h = assert(io.open("tests/addon/panel.lua", "rb"))
local source = h:read("*a"):gsub("\r\n", "\n")
h:close()
local cut = assert(source:find("local vigil, morth, rumor = newClient", 1, true))
local newClient = assert(loadstring(source:sub(1, cut - 1) .. "return newClient"))()

local failures = {}
local passed = 0

local function check(ok, msg)
    if not ok then error(msg, 2) end
end

local function runCheck(name, fn)
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
        io.write(string.format("%-60s PASS\n", name))
    else
        failures[#failures + 1] = name .. ": " .. tostring(err)
        io.write(string.format("%-60s FAIL: %s\n", name, tostring(err)))
    end
end

local panel = newClient("Rumor")

-- 1. Black List war counts only names known to be in the enemy guild, snapshotted at declaration, and blocks choosing the goal when none exist
runCheck("blacklist_war_snapshots_enemy_guild_targets_only", function()
    local ns = panel.ns
    local T0 = 1800000000
    local crew = {
        Grave = {rank = "Inner Council", seat = "Arch Lich"},
        Rumor = {rank = "Inner Council", seat = "Officer"},
        Kell = {rank = "Inner Council", seat = "Officer"},
    }
    local d = {
        guildWar = {enemies = {
            FoeA = {guild = "Silver Hand"},
            FoeB = {guild = "Other Guild"},
        }},
    }
    local bl1 = ns.buildBlacklist("Rumor", "add", "FoeA", "Camped recruits", T0)
    local bl2 = ns.buildBlacklist("Rumor", "add", "FoeB", "Camped Crossroads", T0 + 1)
    ns.receiveWarRecord(d, bl1, ns.decode(bl1), "Rumor", "Rumor", crew, true, T0)
    ns.receiveWarRecord(d, bl2, ns.decode(bl2), "Rumor", "Rumor", crew, true, T0 + 1)

    -- Guild with NO known Black List members cannot choose blacklist goal
    local okEmpty = pcall(ns.buildWarDeclare, "Rumor", "Third Guild", "Grievance", "blacklist", 0, nil, T0 + 10, {})
    check(not okEmpty, "buildWarDeclare must refuse blacklist goal with no targets in the enemy guild")
    local rawEmpty = ns.toJson({schema = "udl.war-declare", version = 1, id = "war-empty", by = "Rumor", guild = "Third Guild", grievance = "G", goal = "blacklist", count = 0, ends = T0 + 86400, declaredAt = T0 + 10})
    check(ns.checkWarRecord(d, ns.decode(rawEmpty), T0 + 10) == nil, "checkWarRecord must refuse blacklist war with no Black List targets in that guild")

    -- Guild with FoeA on Black List snapshots ONLY FoeA (ignoring FoeB from Other Guild)
    check(type(ns.blacklistInGuild) == "function", "ns.blacklistInGuild must exist")
    local targets = ns.blacklistInGuild(d, "Silver Hand", T0 + 10)
    check(#targets == 1 and targets[1] == "FoeA", "only FoeA is known to be in Silver Hand")

    local wj = ns.buildWarDeclare("Rumor", "Silver Hand", "Camped recruits", "blacklist", 0, nil, T0 + 10, targets)
    local k, id = ns.receiveWarRecord(d, wj, ns.decode(wj), "Rumor", "Rumor", crew, true, T0 + 10)
    check(k == "war-sealed", "war declared cleanly")
    local w = ns.warOn(d, "Silver Hand")
    check(w and type(w.targets) == "table" and #w.targets == 1 and w.targets[1] == "FoeA", "targets snapshotted at declaration")

    -- Adding FoeC later does NOT alter the already-declared war's fixed target list
    d.guildWar.enemies.FoeC = {guild = "Silver Hand"}
    local bl3 = ns.buildBlacklist("Rumor", "add", "FoeC", "Late addition", T0 + 20)
    ns.receiveWarRecord(d, bl3, ns.decode(bl3), "Rumor", "Rumor", crew, true, T0 + 20)

    -- Slaying FoeA wins the war even though FoeB (Other Guild) and FoeC (added later) are alive
    ns.warNoteEvent(d, {kind = "kill", enemy = "FoeA", guild = "Silver Hand", zone = "Ashenvale"}, "Rumor", T0 + 30)
    check(ns.warGoalMet(d, w, T0 + 30), "killing all snapshotted enemy-guild Black List targets must win the war")
end)

-- 2. Quest text amendments update evidence wording, name Inner Council as Epic judge, and fix UDL-E-0009
runCheck("quest_text_amendments_evidence_and_epic_judge", function()
    local ns = panel.ns
    for _, qid in ipairs({"UDL-I-0011", "UDL-I-0013", "UDL-S-0011", "UDL-S-0015"}) do
        local q = ns.catalog[qid]
        check(q ~= nil, qid .. " exists")
        local ev = (q.evidence or ""):lower()
        check(not ev:find("three points", 1, true) and not ev:find("account points", 1, true)
            and not ev:find("new point evidence", 1, true) and not ev:find("spending cap", 1, true),
            qid .. " evidence still quotes retired Legacy Points / Spending Cap: " .. tostring(q.evidence))
    end
    for _, qid in ipairs({"UDL-E-0001", "UDL-E-0002", "UDL-E-0003", "UDL-E-0005", "UDL-E-0006", "UDL-E-0007", "UDL-E-0008", "UDL-E-0009"}) do
        local q = ns.catalog[qid]
        check(q ~= nil, qid .. " exists")
        check(not (q.evidence or ""):find("Mentor plus two independent Knights", 1, true),
            qid .. " evidence still names Mentor + two Knights instead of Inner Council: " .. tostring(q.evidence))
        check((q.evidence or ""):find("Inner Council", 1, true) ~= nil,
            qid .. " evidence must name Inner Council as judge: " .. tostring(q.evidence))
    end
    local e9 = ns.catalog["UDL-E-0009"]
    local joined = table.concat(e9.objectives or {}, " ")
    check(not joined:find("Mortality, Creation, Blood", 1, true),
        "UDL-E-0009 objective still has unamended Legacy categories: " .. joined)
end)

-- 3. Crimson accent has a lighter foreground red (>= 4.5:1 on dark ground) while keeping dark red for borders/fills
runCheck("crimson_accent_text_contrast_and_dark_borders", function()
    local ns = panel.ns
    -- Dark red stays for borders and fills
    check(ns.ACCENTS.Crimson[1] == .353 and ns.ACCENTS.Crimson[2] == .012 and ns.ACCENTS.Crimson[3] == .004,
        "dark crimson must stay unchanged for borders and fills")
    -- Lighter red for words only, >= 4.5:1 on dark ground (#181412)
    check(type(ns.skinAccentText) == "function", "ns.skinAccentText must exist")
    local fg = ns.skinAccentText({accent = "Crimson"})
    check(type(fg) == "table" and #fg == 3, "Crimson text accent must return RGB table")
    local function lin(c) return c <= 0.03928 and (c / 12.92) or ((c + 0.055) / 1.055) ^ 2.4 end
    local function lum(rgb) return 0.2126 * lin(rgb[1]) + 0.7152 * lin(rgb[2]) + 0.0722 * lin(rgb[3]) end
    local bg = {0x1a / 255, 0x16 / 255, 0x14 / 255}
    local l1, l2 = lum(fg), lum(bg)
    if l2 > l1 then l1, l2 = l2, l1 end
    local ratio = (l1 + 0.05) / (l2 + 0.05)
    check(ratio >= 4.5, ("Crimson text contrast on dark ground must be >= 4.5:1, got %.2f:1"):format(ratio))
    -- G.theme() provides accentText alongside dark accent
    local G = ns.panelEnv.G
    local db = panel.env.UDLBlackLedgerCharDB
    local keepAcc, keepPass = db.ui.accent, G.themePass
    db.ui.accent, G.themePass = "Crimson", nil
    ns.setFeature(db.ui, "skins", true)
    local t = G.theme()
    db.ui.accent, G.themePass = keepAcc, keepPass
    check(t.accent[1] == .353 and t.accentText and t.accentText[1] == fg[1],
        "G.theme() must keep dark red on accent and expose lighter red on accentText")
end)

-- 4. Watch-Inbox.ps1 opening text reflects post-Dec-11-2026 3-seal rule (read-only check; never executed)
runCheck("watch_inbox_opening_text_matches_seal_rule", function()
    local f = assert(io.open("addon/UDLBlackLedger/Watch-Inbox.ps1", "rb"))
    local text = f:read("*a")
    f:close()
    check(not text:find("approved Paths and deed judgment JSON files", 1, true),
        "Watch-Inbox.ps1 opening text must not claim approved Paths and deed judgments are imported unsealed")
    check(text:find("three", 1, true) ~= nil or text:find("seals", 1, true) ~= nil,
        "Watch-Inbox.ps1 opening text should mention the three-seal in-game rule")
end)

if #failures > 0 then
    io.write(string.format("\nWars, quests, look, and inbox audit FAILED (%d passed, %d failed):\n", passed, #failures))
    for _, f in ipairs(failures) do io.write("  - " .. f .. "\n") end
    os.exit(1)
end
io.write(string.format("\nWars, quests, look, and inbox audit passed: %d checks.\n", passed))
