-- Regression tests for Settings search labels, War fronts proof wording,
-- quest switch checks, Soul cap wait wording, Hunger remaining time,
-- honorable kill claim labels, and Kill on Sight search coverage.
-- Run with Lua 5.1 from the repository root. Synthetic data only.

local h = assert(io.open("tests/addon/panel.lua", "rb"), "run from repository root")
local source = h:read("*a"):gsub("\r\n", "\n")
h:close()
local cut = assert(source:find("local vigil, morth, rumor = newClient", 1, true))
local newClient = assert(loadstring(source:sub(1, cut - 1) .. "return newClient"))()

local passed, failed = 0, {}

local function check(ok, msg)
    if not ok then error(tostring(msg or "check failed"), 2) end
end

local function runCheck(name, fn)
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
        io.write(string.format("%-58s PASS\n", name))
    else
        failed[#failed + 1] = name .. ": " .. tostring(err)
        io.write(string.format("%-58s FAIL: %s\n", name, tostring(err)))
    end
end

local function setupClient(player, rank)
    local c = newClient(player)
    local ns, env = c.ns, c.env
    local pe = ns.panelEnv
    local G = ns.panel
    local db = pe.db
    local clock = 1798500000
    env.time = function() return clock end
    env.GetTime = function() return clock - 1798000000 end
    env.GetServerTime = function() return clock end
    G.serverNow = function() return clock end
    ns.kosClock = function() return clock end
    G.realmNow = function() return ns.timestamp(clock):sub(1, 16) end
    G.today = function() return ns.timestamp(clock):sub(1, 10) end
    G.zoneName = function() return env.game.zone or "Orgrimmar" end
    pe.roster = {
        Rumor = {rank = "Inner Council", seat = "Officer", class = "WARLOCK", online = true},
        Morth = {rank = "Knight", class = "WARRIOR", online = true},
        Vigil = {rank = "Squire", class = "PRIEST", online = true},
        Hollow = {rank = "Knight", class = "ROGUE", online = true},
        Cora = {rank = "Inner Council", seat = "Officer", class = "PRIEST", online = true},
        Grave = {rank = "Inner Council", seat = "Arch Lich", class = "WARLOCK", online = true},
    }
    if rank and pe.roster[player] then
        pe.roster[player].rank = rank
    end
    pe.courier = {
        broadcast = function() end,
        post = function() end,
        release = function() end,
        leave = function() end,
    }
    G.guildOK = function() return true end
    db.ui.undo = false
    local function setClock(t) clock = t end
    local function now() return clock end
    return c, ns, env, pe, G, db, setClock, now
end

-- 1. Settings search discovers individual setting control labels and opens their section.
runCheck("settings_search_finds_control_labels_and_opens_section", function()
    local _, ns, _, _, G = setupClient("Vigil", "Squire")
    G.openWindow()
    local idx = G.findIndex()
    for _, query in ipairs({"corner size", "accent color", "window scale", "text size"}) do
        local hits = ns.findItems(idx, query, 8)
        check(#hits >= 1, "search for '" .. query .. "' must return at least 1 match")
        local hit
        for _, it in ipairs(hits) do
            if it.kind == "Setting" and it.text:lower() == query then hit = it; break end
        end
        check(hit ~= nil, "search for '" .. query .. "' must return a Setting entry for '" .. query .. "'")
        G.findGo(hit)
        check(G.nav.tab == "settings", "selecting '" .. query .. "' must open Settings")
    end
    local colorHits = ns.findItems(idx, "corner size", 8)
    check(colorHits[1].key == "Colors and shape", "Corner size must target Colors and shape, got " .. tostring(colorHits[1].key))
end)

-- 2. War fronts screen does not promise a screenshot when Capture proof is switched off.
runCheck("warfront_text_respects_capture_proof_switch", function()
    local _, ns, _, _, G, db = setupClient("Morth", "Knight")
    ns.setFeature(db.ui, "warfront", true)
    db.ui.warfrontProof = false
    G.wfPill = "all"
    G.openView("warfront")
    G.refreshWarfront()

    local shownLines = {}
    for _, r in ipairs(G.wfDetails(nil, "rows")) do
        if r:IsShown() then
            local txt = r.raw or (r.text and r.text:GetText()) or ""
            if txt ~= "" then shownLines[#shownLines + 1] = txt end
        end
    end
    local joined = table.concat(shownLines, "\n"):lower()
    check(not joined:find("a proof capture screenshot is taken", 1, true),
        "War fronts must not promise a screenshot when Capture proof is off: " .. joined)
    check(joined:find("capture proof is off", 1, true) ~= nil,
        "War fronts must tell the member Capture proof is off, got: " .. joined)

    db.ui.warfrontProof = true
    G.refreshWarfront()
    local onLines = {}
    for _, r in ipairs(G.wfDetails(nil, "rows")) do
        if r:IsShown() then
            local txt = r.raw or (r.text and r.text:GetText()) or ""
            if txt ~= "" then onLines[#onLines + 1] = txt end
        end
    end
    local onJoined = table.concat(onLines, "\n"):lower()
    check(onJoined:find("a proof capture screenshot is taken", 1, true) ~= nil,
        "War fronts must note screenshot when Capture proof is on: " .. onJoined)
end)

-- 3. Group quest commands name disabled Ledger switches instead of blaming Questie.
runCheck("quest_cmd_reports_disabled_ledger_switch", function()
    local _, ns, env, _, G, db = setupClient("Vigil", "Squire")
    env.QuestieLoader = {
        ImportModule = function(_, name)
            if name == "QuestieDB" then
                return {
                    QueryQuestSingle = function() return nil end,
                    QueryNPCSingle = function() return nil end,
                    QuestPointers = {},
                }
            elseif name == "ZoneDB" then
                return {}
            end
        end,
    }
    G.questieMods = nil
    ns.setFeature(db.ui, "questie", true)
    ns.setFeature(db.ui, "turnin", false)
    ns.setFeature(db.ui, "beforeyougo", true)

    local ok1, err1 = pcall(G.questCmd, "turnin")
    check(not ok1, "turnin command must fail when Turn-in reminder is off")
    check(tostring(err1):lower():find("turn-in reminder", 1, true) and tostring(err1):find("Settings", 1, true),
        "turnin off error must name Turn-in reminder and Settings, got: " .. tostring(err1))
    check(not tostring(err1):find("Questie is not installed", 1, true),
        "turnin off must not blame Questie, got: " .. tostring(err1))

    ns.setFeature(db.ui, "turnin", true)
    ns.setFeature(db.ui, "questie", false)
    local ok2, err2 = pcall(G.questCmd, "turnin")
    check(not ok2, "turnin command must fail when Questie quest givers switch is off")
    check(tostring(err2):find("Settings", 1, true) and not tostring(err2):find("Questie is not installed", 1, true),
        "questie switch off for turnin must name Ledger switch, got: " .. tostring(err2))

    local ok3, err3 = pcall(G.questCmd, "before deadmines")
    check(not ok3, "before command must fail when Questie quest givers switch is off")
    check(tostring(err3):find("Settings", 1, true) and not tostring(err3):find("Questie is not installed", 1, true),
        "questie switch off for before must name Ledger switch, got: " .. tostring(err3))
end)

-- 4. When the weekly Soul cap is reached alongside the daily cap, wait wording cites Monday / weekly reset.
runCheck("souls_wait_reports_weekly_reset_when_week_and_day_full", function()
    local _, ns, _, _, G, db, setClock = setupClient("Vigil", "Squire")
    ns.setFeature(db.ui, "souls", true)
    db.ui.soulsOff = false

    -- Pick a Tuesday midday timestamp so Monday is in the same reset week and tomorrow is Wednesday.
    local base = 1798500000
    while tonumber(os.date("%w", base)) ~= 2 do base = base + 86400 end
    setClock(base)

    ns.pvePart(db, "set").soulsday = {v = 50}
    ns.pvePart(db, "set").soulsweek = {v = 100}
    ns.pvePart(db, "set").runsday = {v = 20}
    local s = ns.souls(db)
    local weekStart = ns.mondayStart(ns.mondayWeek(base))
    local dayCap = ns.soulMost("soulsday")
    local weekCap = ns.soulMost("soulsweek")
    local runsCap = ns.soulMost("runsday")
    check(dayCap > 0 and weekCap > 0, "daily and weekly Soul caps are positive")

    -- Fill Monday + Tuesday so both weekly cap and daily cap are reached.
    local mon = weekStart + 3600
    local todayKey = ns.dayKey(base)
    s.log = {{at = mon, amount = weekCap - dayCap}, {at = base - 100, amount = dayCap}}
    s.room = {day = todayKey, n = {all = dayCap, runs = runsCap}}

    local msg = G.soulsWait("test|both_full", 10, 0, "Both full", "all")
    check(msg:find("Monday", 1, true) ~= nil and msg:find("this week's are earned", 1, true) ~= nil,
        "when both weekly and daily caps are full, wait must cite Monday/weekly reset, got: " .. tostring(msg))
    check(not msg:find("today's are earned", 1, true),
        "when weekly cap is full, wait must not tell member today's are earned, got: " .. tostring(msg))

    local msgRun = G.soulsWait("test|runs_both_full", 10, 0, "Run full", "runs")
    check(msgRun:find("Monday", 1, true) ~= nil and not msgRun:find("today's are earned", 1, true),
        "when weekly cap is full on runs kind, wait must cite Monday/weekly reset, got: " .. tostring(msgRun))
end)

-- 5. Late Hunger alert displays accurate remaining seconds or minutes instead of hardcoded 20 minutes.
runCheck("late_hunger_alert_shows_remaining_time", function()
    local _, ns, _, _, G, db, setClock, now = setupClient("Morth", "Knight")
    ns.setFeature(db.ui, "souls", true)
    db.ui.soulsOff = false
    db.ui.hungerAlerts = true

    local dayStart = now() - now() % 86400
    local hw = ns.hungerDay(dayStart)[1]
    local alerts = {}
    G.bigAlert = function(text) alerts[#alerts + 1] = tostring(text) end

    setClock(hw.ends - 20)
    G.hungerSeen = nil
    G.soulTick()
    check(#alerts == 1, "late Hunger alert fired")
    check(not alerts[1]:find("20 minutes", 1, true),
        "late Hunger alert with 20s left must not say 20 minutes, got: " .. alerts[1])
    check(alerts[1]:find("20 seconds", 1, true) ~= nil,
        "late Hunger alert with 20s left must say 20 seconds, got: " .. alerts[1])

    setClock(hw.ends - 60)
    G.hungerSeen = nil
    G.soulTick()
    check(#alerts == 2 and alerts[2]:find("1 minute.", 1, true) ~= nil,
        "Hunger alert with 60s left must say 1 minute, got: " .. tostring(alerts[2]))

    setClock(hw.start)
    G.hungerSeen = nil
    G.soulTick()
    check(#alerts == 3 and alerts[3]:find("20 minutes.", 1, true) ~= nil,
        "Hunger alert at start must say 20 minutes, got: " .. tostring(alerts[3]))
end)

-- 6. Honorable kill bounty claims are labeled as honorable kills rather than killing blows.
runCheck("bounty_honorable_kill_claim_labeled_accurately", function()
    local _, ns, _, _, G, _, _, now = setupClient("Vigil", "Squire")
    G.openView("bounties")
    local t = now()
    local bHk = {
        id = "B-hk-1",
        placer = "Rumor",
        target = "Ironbane",
        gold = 15,
        reason = "Raid",
        status = "Claimed",
        placedAt = ns.timestamp(t - 120),
        expiresOn = "2099-01-01",
        claim = "c1",
        claims = {
            c1 = {hunter = "Vigil", zone = "Hillsbrad", killedAt = ns.timestamp(t - 30), source = "honorable kill", witnesses = {}},
        },
        paid = true,
    }
    local state = G.bountyState(bHk, G.today())
    local detail = table.concat(G.bountyModernLines(bHk, G.today()), "\n")
    check(state:find("honorable kill", 1, true) ~= nil, "state mentions honorable kill")
    check(detail:find("Honorable kill by Vigil", 1, true) ~= nil,
        "honorable kill claim detail must say 'Honorable kill by Vigil', got: " .. detail)
    check(not detail:find("Killing blow by", 1, true),
        "honorable kill claim detail must not say 'Killing blow by', got: " .. detail)

    local bKb = {
        id = "B-kb-1",
        placer = "Rumor",
        target = "Ashbrand",
        gold = 15,
        reason = "Raid",
        status = "Claimed",
        placedAt = ns.timestamp(t - 120),
        expiresOn = "2099-01-01",
        claim = "c1",
        claims = {
            c1 = {hunter = "Morth", zone = "Alterac", killedAt = ns.timestamp(t - 30), witnesses = {}},
        },
        paid = true,
    }
    local kbDetail = table.concat(G.bountyModernLines(bKb, G.today()), "\n")
    check(kbDetail:find("Killing blow by Morth", 1, true) ~= nil,
        "killing blow claim detail must keep 'Killing blow by Morth', got: " .. kbDetail)
end)

-- 7. Kill on Sight search indexes every name in a 405-entry list without missing any.
runCheck("kos_search_finds_all_names_past_400", function()
    local _, ns, _, _, G, db, _, now = setupClient("Morth", "Knight")
    ns.setFeature(db.ui, "findmore", true)
    local g = ns.guildWar(db)
    local t = now()
    for i = 1, 405 do
        local name = string.format("Foewatch%03d", i)
        g.kos[name] = {at = t - i, by = "Morth", note = "Test"}
    end

    local extra = ns.findExtra(db)
    local idx = G.findIndex()
    local missingExtra, missingIdx = 0, 0
    for i = 1, 405 do
        local name = string.format("Foewatch%03d", i)
        local h1 = ns.findItems(extra, name, 8)
        if #h1 == 0 or h1[1].key ~= name then missingExtra = missingExtra + 1 end
        local h2 = ns.findItems(idx, name, 8)
        local found = false
        for _, it in ipairs(h2) do
            if it.kind == "Enemy" and it.key == name then found = true; break end
        end
        if not found then missingIdx = missingIdx + 1 end
    end
    check(missingExtra == 0, "ns.findExtra missed " .. missingExtra .. " of 405 Kill on Sight names")
    check(missingIdx == 0, "G.findIndex missed " .. missingIdx .. " of 405 Kill on Sight names")
end)

io.write(string.format("\nSummary: %d passed, %d failed\n", passed, #failed))
if #failed > 0 then
    for _, f in ipairs(failed) do io.write("  " .. f .. "\n") end
    os.exit(1)
end
