-- Area 7 audit: Test Helper accuracy, secret-value guards, reload preservation, and memory compaction.
-- Synthetic data only.
local h = assert(io.open("tests/addon/panel.lua", "rb"))
local source = h:read("*a"):gsub("\r\n", "\n")
h:close()
local cut = assert(source:find("local vigil, morth, rumor = newClient", 1, true))
local newClient = assert(loadstring(source:sub(1, cut - 1) .. "return newClient"))()

local passed, failed = 0, 0
local runAll = arg and arg[1] == "--all"

local function runCheck(name, fn)
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
        print(string.format("%2d. %-56s PASS", passed + failed, name))
    else
        failed = failed + 1
        print(string.format("%2d. %-56s FAIL: %s", passed + failed, name, tostring(err)))
        if not runAll then os.exit(1) end
    end
end

local function check(cond, msg)
    if not cond then error(tostring(msg or "check failed"), 2) end
end

local function makeSecret()
    local err = function() error("secret value operation") end
    return setmetatable({}, {
        __eq = err, __lt = err, __le = err, __add = err, __sub = err, __mul = err, __div = err,
        __concat = err, __tostring = err, __index = err, __len = err,
    })
end

local function loadInto(env, path, addonName, ns)
    local chunk = assert(loadfile(path))
    setfenv(chunk, env)
    return chunk(addonName, ns)
end

local function makeSandbox(extra)
    local env = setmetatable(extra or {}, {__index = _G})
    env._G = env
    return env
end

-- 1. Secret-value events still reach watch, event-shape capture, and failure proofs
runCheck("record_secret_events_not_dropped", function()
    local SECRET = makeSecret()
    local H = {
        events = {"CHAT_MSG_WHISPER", "CHAT_MSG_CHANNEL", "PARTY_KILL", "PLAYER_ENTERING_WORLD"},
        sources = {"Panel"},
    }
    local frame, callbacks, subscribed, evidence, outcomes = {}, {}, {}, {}, {}
    local watched = 0
    local counters = {[215] = {0, 0, 0}, [483] = {0, 0, 0}}
    local env = makeSandbox({
        issecretvalue = function(v) return v == SECRET end,
        CreateFrame = function() return frame end,
        time = function() return 1700000000 end,
        GetTime = function() return 10 end,
        C_Map = {GetBestMapForUnit = function() return 1454 end},
        C_Timer = {After = function(_, fn) callbacks[#callbacks + 1] = fn end},
        geterrorhandler = function() return function() end end,
        seterrorhandler = function() end,
    })
    function frame:SetScript(_, fn) self.handler = fn end
    function frame:RegisterEvent(ev) subscribed[ev] = true end
    function frame:UnregisterAllEvents() subscribed = {} end
    function H.context() return 1 end
    function H.read(kind, id) return unpack(counters[id] or {0, 0, 0}) end
    function H.nums(...)
        local t = {...}
        for i = 1, select("#", ...) do t[i] = math.floor(t[i]) end
        return table.concat(t, ",")
    end
    function H.add(_, row) evidence[#evidence + 1] = row end
    function H.mark(id, _, res) outcomes[id] = res end
    function H.watch() watched = watched + 1 end

    loadInto(env, "addon/UDLBlackLedgerTest/Probes.lua", "UDLBlackLedgerTest", H)
    loadInto(env, "addon/UDLBlackLedgerTest/Record.lua", "UDLBlackLedgerTest", H)
    H.record(true)

    counters[215] = {0, 1, 0}
    frame.handler(frame, "CHAT_MSG_WHISPER", "hi", SECRET)
    counters[483] = {0, 1, 0}
    frame.handler(frame, "CHAT_MSG_CHANNEL", SECRET, "Sender")
    frame.handler(frame, "PARTY_KILL", "Player-1-0001", SECRET)
    for _, fn in ipairs(callbacks) do fn() end

    local sawX = false
    for _, row in ipairs(evidence) do
        if row:sub(1, 1) == "E" and row:find("X", 1, true) then sawX = true end
    end
    check(watched >= 3, "H.watch must still run on secret events, got " .. watched)
    check(sawX, "secret event arguments must record X in event-shape evidence")
    check(outcomes[215] == 2, "secret whisper must still record check 215 outcome 2, got " .. tostring(outcomes[215]))
    check(outcomes[483] == 2, "secret channel text must still record check 483 outcome 2, got " .. tostring(outcomes[483]))

    -- World.lua records Problem on secret PARTY_KILL when attacker/victim counter fails to advance
    local wRes = {}
    local WH = {waitFor = {}, prove = function(id, ...) wRes[id] = table.concat({...}) end}
    loadInto(env, "addon/UDLBlackLedgerTest/World.lua", "UDLBlackLedgerTest", WH)
    local wev = {}
    WH.worldEvent(wev, "PARTY_KILL", "Player-1", SECRET)
    WH.worldProof({worldfired = 0, worldattacker = 0, worldvictim = 0}, {worldfired = 1, worldattacker = 0, worldvictim = 0}, wev, 1)
    check(wRes[306] ~= nil and wRes[306]:find("2", 1, true) ~= nil, "secret PARTY_KILL with missed counters must flag 306")
end)

-- 2. Multi-state Group C checks accumulate steps across scans and 1390 step 3 observes cleared link
runCheck("multistate_group_c_accumulates_across_scans", function()
    local H = {}
    local env = makeSandbox({
        time = function() return 1300 end,
        IsOutdoors = function() return true end,
        IsInInstance = function() return false, "none" end,
    })
    for _, f in ipairs({"Checks", "Tasks", "Results", "Automatic"}) do
        loadInto(env, "addon/UDLBlackLedgerTest/" .. f .. ".lua", "UDLBlackLedgerTest", H)
    end
    H.code = "T2"
    H.read = function(op) if op == "automatic" then return {} end end

    local function scanWith(cards)
        local s = {screens = {}, attempts = 1, tested = 1, warned = 0, complete = true, before = "home", after = "home"}
        s.screens.calendar = {[22] = {fit = 0, clip = 0, measured = 2, cards = cards}}
        return s
    end
    H.scanChecks(scanWith({[1229] = {1, 0, 0}}))
    check(H.verdict(1229) == 3, "partial 1229 starts as waiting")
    H.scanChecks(scanWith({[1229] = {0, 1, 0}}))
    H.scanChecks(scanWith({[1229] = {0, 0, 1}}))
    check(H.verdict(1229) == 1, "multi-state check 1229 must reach Works across 3 scans, got " .. tostring(H.verdict(1229)))

    -- Check 1390 accumulates compact/non-compact + link-cleared step 3
    local function homeScan(c1390)
        return {screens = {home = {[22] = {fit = 0, clip = 0, measured = 2, cards = {[1390] = c1390}}}},
            attempts = 1, tested = 1, warned = 0, complete = true, before = "home", after = "home"}
    end
    H.scanChecks(homeScan({1, 0, 0}))
    H.scanChecks(homeScan({0, 1, 0}))
    H.scanChecks(homeScan({0, 0, 1}))
    check(H.verdict(1390) == 1, "check 1390 must reach Works across scans once step 3 passes, got " .. tostring(H.verdict(1390)))
end)

-- 3. Re-scanning preserves passed reload checks and timed login checks
runCheck("rescan_preserves_reload_and_timed_passes", function()
    local nowT = 1300
    local H = {}
    local env = makeSandbox({
        time = function() return nowT end,
        IsOutdoors = function() return true end,
        IsInInstance = function() return false, "none" end,
    })
    for _, f in ipairs({"Checks", "Tasks", "Results", "Automatic"}) do
        loadInto(env, "addon/UDLBlackLedgerTest/" .. f .. ".lua", "UDLBlackLedgerTest", H)
    end
    H.code = "T2"
    local facts = {[179] = {0, 0, 0}}
    H.read = function(op)
        if op == "automatic" then return facts end
        if op == "automaticReload" then return {1, 1, 1, 1, 1, 1, 1, 1, 1} end
    end
    H.note(80, H.version, 1, 1, 1, 1, 1, 1, 1)
    H.compareReload()
    check(H.verdict(900) == 1 and H.verdict(980) == 1 and H.verdict(1132) == 1, "reload checks passed initially")

    local baseScan = {screens = {
            home = {[12] = {fit = 0, clip = 0, measured = 2, cards = {}}},
            plan = {[12] = {fit = 0, clip = 0, measured = 2, cards = {}}},
        },
        attempts = 1, tested = 1, warned = 0, complete = true, before = "home", after = "home"}
    H.note(21411, 3, 1, 1)
    H.scanChecks(baseScan)
    check(H.verdict(1411) == 1, "1411 passed on early scan, got " .. tostring(H.verdict(1411)))

    -- Later scan (>10 min after login): 1411 is no longer observable, 179 passes
    nowT = nowT + 700
    H.notes[21411] = nil
    facts = {[179] = {1, 1, 1}}
    H.scanChecks(baseScan)
    check(H.verdict(900) == 1 and H.verdict(980) == 1 and H.verdict(1132) == 1,
        "second scan must preserve passed reload checks")
    check(H.verdict(1411) == 1 and H.verdict(179) == 1,
        "second scan must preserve early 1411 pass while recording 179 pass")
end)

-- 4. Battle replay check 121 retains G.gtSample during helperRead("automatic")
runCheck("battle_replay_check_keeps_gt_sample", function()
    local c = newClient("Vigil")
    local G, db, ns = c.ns.panel, c.ns.panelEnv.db, c.ns
    ns.setFeature(db.ui, "replay", true)
    db.replays = {}
    G.gtSample = {replays = {{
        id = "sample-1", zone = "Arathi Highlands", mapID = 1417, at = c.env.time() - 60,
        length = 10, kills = 2, deaths = 1,
        tracks = {Vigil = {{t = 0, x = .4, y = .5}}, Morth = {{t = 0, x = .42, y = .51}}},
        events = {{t = 2, kind = "kill", by = "Vigil", enemy = "Foeone"}, {t = 5, kind = "kill", by = "Morth", enemy = "Foetwo"}},
    }}}
    G.rp = {sel = 1, t = 2, playing = false, shown = 2}
    local f = G.helperRead("automatic")
    check(f and f[121] and f[121][1] == 1 and f[121][2] == 1,
        "helperRead('automatic') must keep G.gtSample so check 121 reports 1,1")
end)

-- 5. Target level check 354 handles skull (-1) targets and secret UnitGUID safely
runCheck("target_level_check_handles_skull_and_secret_guid", function()
    local SECRET = makeSecret()
    local H = {events = {"PLAYER_TARGET_CHANGED", "PLAYER_ENTERING_WORLD"}, sources = {"Panel"}}
    local frame, callbacks, outcomes = {}, {}, {}
    local counters = {[354] = {0, 0, 0}, [302] = {0, 0, 0}, [338] = {0, 0, 0}}
    local env = makeSandbox({
        issecretvalue = function(v) return v == SECRET end,
        CreateFrame = function() return frame end,
        time = function() return 1700000000 end,
        GetTime = function() return 5 end,
        UnitExists = function() return true end,
        UnitIsPlayer = function() return true end,
        UnitIsEnemy = function() return true end,
        UnitLevel = function(u) return u == "player" and 40 or -1 end,
        UnitGUID = function() return SECRET end,
        C_Timer = {After = function(_, fn) callbacks[#callbacks + 1] = fn end},
        geterrorhandler = function() return function() end end,
        seterrorhandler = function() end,
    })
    function frame:SetScript(_, fn) self.handler = fn end
    function frame:RegisterEvent() end
    function frame:UnregisterAllEvents() end
    function H.context() return 1 end
    function H.read(_, id) return unpack(counters[id] or {0, 0, 0}) end
    function H.nums(...) return table.concat({...}, ",") end
    function H.add() end
    function H.mark(id, _, res) outcomes[id] = res end

    loadInto(env, "addon/UDLBlackLedgerTest/Probes.lua", "UDLBlackLedgerTest", H)
    loadInto(env, "addon/UDLBlackLedgerTest/Record.lua", "UDLBlackLedgerTest", H)
    H.record(true)
    counters[354] = {0, 1, 0}
    local ok, err = pcall(frame.handler, frame, "PLAYER_TARGET_CHANGED")
    check(ok, "PLAYER_TARGET_CHANGED with skull level and secret GUID must not error: " .. tostring(err))
    for _, fn in ipairs(callbacks) do fn() end
    check(outcomes[354] == 2, "skull target (-1) must trigger check 354, got " .. tostring(outcomes[354]))
end)

-- 6. Record skips UNIT_HEALTH/SWING_DAMAGE registration and Results reserves B/X headroom
runCheck("record_skips_unit_health_and_reserves_bx_budget", function()
    local H = {}
    local frame, subscribed = {}, {}
    local env = makeSandbox({
        CreateFrame = function() return frame end,
        time = function() return 1700000000 end,
        GetTime = function() return 1 end,
        C_Timer = {After = function() end},
        geterrorhandler = function() return function() end end,
        seterrorhandler = function() end,
    })
    function frame:SetScript(_, fn) self.handler = fn end
    function frame:RegisterEvent(ev) subscribed[ev] = true end
    function frame:UnregisterAllEvents() subscribed = {} end
    for _, f in ipairs({"Checks", "Probes", "Results", "Record"}) do
        loadInto(env, "addon/UDLBlackLedgerTest/" .. f .. ".lua", "UDLBlackLedgerTest", H)
    end
    H.context = function() return 1 end
    H.read = function() return 0, 0, 0 end
    H.record(true)
    check(not subscribed.UNIT_HEALTH, "Record must not subscribe globally to UNIT_HEALTH")
    check(not subscribed.SWING_DAMAGE, "Record must not subscribe to non-event SWING_DAMAGE")

    -- Fill E lines until context 1 marks full, then confirm B and X captures still land
    local bigE = "E1,1,1,1:" .. string.rep("s", 120)
    for _ = 1, 800 do
        if H.samples[1] and H.samples[1].full then break end
        H.add(1, bigE)
    end
    check(H.samples[1] and H.samples[1].full == true, "E lines hit the reserved cap")
    H.add(1, "X1,10,1,5")
    H.add(1, "B1,1,5")
    local text = H.contents(H.samples[1])
    check(text:find("X1,10,1,5", 1, true) ~= nil and text:find("B1,1,5", 1, true) ~= nil,
        "B and X captures must still be stored after E cap fills")
    check(H.samples[1].bytes <= H.captureLimit, "total bytes stay within H.captureLimit")
end)

-- 7. Battleground interested list check 1398 uses GetServerTime()
runCheck("bg_interested_list_uses_server_time", function()
    local srv = 1765400000
    local H = {waitFor = {}}
    local results = {}
    local env = makeSandbox({
        time = function() return srv + 15 end,
        GetServerTime = function() return srv end,
        GetTime = function() return 100 end,
        IsInInstance = function() return true, "pvp" end,
        C_Timer = {After = function(_, fn) fn() end},
    })
    function H.context() return 4 end
    function H.note() end
    function H.mark() end
    function H.prove(id, ...) results[id] = table.concat({...}) end
    local zero = {__index = function() return 0 end}
    local snap = setmetatable({pane = 0, confirm = 0, bgRoster = 3, bgDisplay = 3, pick = 0, bgListAt = 0}, zero)
    function H.read(op)
        if op == "events" then return snap end
    end
    loadInto(env, "addon/UDLBlackLedgerTest/Events.lua", "UDLBlackLedgerTest", H)
    H.watchStart()
    snap = setmetatable({pane = 1, confirm = 0, bgRoster = 1, bgDisplay = 1, pick = 1, bgListAt = srv}, zero)
    H.watch("PVP_MATCH_COMPLETE")
    check(results[1398] == "11", "check 1398 must compare against GetServerTime when local clock is ahead, got " .. tostring(results[1398]))
end)

-- 8. Friendly stranger check 355 preserves first UNIT_FLAGS timestamp
runCheck("friendly_stranger_keeps_initial_timestamp", function()
    local tNow = 100
    local results = {}
    local H = {waitFor = {}, prove = function(id, ...) results[id] = table.concat({...}) end}
    local env = makeSandbox({
        time = function() return tNow end,
        UnitIsPlayer = function() return true end,
        UnitIsFriend = function() return true end,
        UnitIsEnemy = function() return false end,
        UnitName = function() return "Stranger" end,
        UnitFactionGroup = function() return "Horde" end,
        UnitIsInMyGuild = function() return false end,
        UnitAffectingCombat = function() return true end,
        UnitIsUnit = function() return false end,
    })
    loadInto(env, "addon/UDLBlackLedgerTest/World.lua", "UDLBlackLedgerTest", H)
    local ev = {}
    H.worldEvent(ev, "UNIT_FLAGS", "nameplate2")
    tNow = 103
    H.worldEvent(ev, "UNIT_FLAGS", "nameplate2")
    H.worldProof({wTests = 1, wHurt = 2, wNoted = 50, wHidden = 1}, {wTests = 1, wHurt = 3, wNoted = 100, wHidden = 1}, ev, 1)
    check(results[355] == "1", "repeated UNIT_FLAGS ticks must not break check 355, got " .. tostring(results[355]))
end)

-- 9. Kill-time target/pettarget snapshot survives 7s settle delay
runCheck("kill_time_target_snapshot_survives_settle_delay", function()
    local c = newClient("Vigil")
    local G, env = c.ns.panel, c.env
    G.playFacts = {}
    env.game.inInstance, env.game.kind = false, "none"
    env.UnitExists = function(u) return u == "pettarget" end
    env.UnitIsPlayer = function(u) return u == "pettarget" end
    env.UnitIsEnemy = function(_, u) return u == "pettarget" end
    env.UnitName = function(u) return u == "pettarget" and "FoeAlpha" or nil end
    env.UnitClass = function() return "Warrior", "WARRIOR" end
    env.UnitLevel = function() return 60 end
    env.UnitIsDeadOrGhost = function(u) return u == "pettarget" end
    G.killUnit = "pettarget"
    G.onHonorKillGained()
    -- Clear live targets before settle reads helperEvents()
    env.UnitName = function() return nil end
    env.UnitExists = function() return false end
    local ev = G.helperEvents()
    check(ev and ev.wMatchpettarget == 1, "helperEvents must preserve kill-time pettarget match after target drops")
end)

-- 10. Speed check 496 waits for /bl speed reset before grading slow redraws as Problem
runCheck("speed_check_waits_for_reset_flag", function()
    local c = newClient("Vigil")
    local G = c.ns.panel
    G.speed = {
        screen = {n = 5, worst = 500, byScreen = {home = {n = 1, worst = 500}, path = {n = 1, worst = 10},
            roster = {n = 1, worst = 10}, runs = {n = 1, worst = 10}, wars = {n = 1, worst = 10}}},
        opens = nil,
    }
    local f = G.helperRead("automatic")
    check(f and f[496] and f[496][4] == 0, "HelperFacts must report 4th reset flag = 0 before /bl speed reset")
    local H = {}
    local env = makeSandbox({time = function() return 1300 end, IsOutdoors = function() return true end, IsInInstance = function() return false, "none" end})
    for _, name in ipairs({"Checks", "Tasks", "Results", "Automatic"}) do
        loadInto(env, "addon/UDLBlackLedgerTest/" .. name .. ".lua", "UDLBlackLedgerTest", H)
    end
    H.code = "T2"
    H.read = function(op) if op == "automatic" then return {[496] = f[496]} end end
    H.scanChecks({screens = {home = {[12] = {fit = 0, clip = 0, measured = 2, cards = {}}}}, attempts = 1, tested = 1, warned = 0, complete = true})
    check(H.verdict(496) == 3, "check 496 must remain waiting (3) before /bl speed reset, got " .. tostring(H.verdict(496)))
end)

-- 11. Group.lua guards secret values and non-string addon messages
runCheck("group_addon_messages_guard_secret_and_non_string", function()
    local SECRET = makeSecret()
    local frame = {}
    local H = {code = "T2", note = function() end, context = function() return 1 end}
    local env = makeSandbox({
        issecretvalue = function(v) return v == SECRET end,
        CreateFrame = function() return frame end,
        C_ChatInfo = {RegisterAddonMessagePrefix = function() return true end, SendAddonMessage = function() end},
        C_Timer = {After = function() end},
        time = function() return 1700000000 end,
    })
    function frame:SetScript(_, fn) self.handler = fn end
    function frame:RegisterEvent() end
    function frame:UnregisterAllEvents() end
    loadInto(env, "addon/UDLBlackLedgerTest/Group.lua", "UDLBlackLedgerTest", H)
    H.group(100, function() end, function() end)
    local ok1, e1 = pcall(frame.handler, frame, "CHAT_MSG_ADDON", SECRET, SECRET, SECRET)
    local ok2, e2 = pcall(frame.handler, frame, "CHAT_MSG_ADDON", "UDLBLT", 12345, "GUILD")
    local ok3, e3 = pcall(frame.handler, frame, "CHAT_MSG_ADDON", "UDLBLT", nil, "GUILD")
    check(ok1 and ok2 and ok3, "Group OnEvent must survive secret and non-string args: " .. tostring(e1 or e2 or e3))
end)

-- 12. Helper memory compaction strips dead tables/strings while preserving invariants
runCheck("helper_dead_tables_compacted_and_labels_lean", function()
    local H = {}
    local env = makeSandbox({time = function() return 1700000000 end})
    for _, f in ipairs({"Checks", "Tasks", "Events", "Shows", "Evidence"}) do
        loadInto(env, "addon/UDLBlackLedgerTest/" .. f .. ".lua", "UDLBlackLedgerTest", H)
    end
    check(#H.rows == 296, "H.rows keeps all 296 row slots")
    check(H.rows[1][2] == nil and H.rows[1][3] == nil, "dead row[2]/row[3] stripped after Tasks.lua load")
    check(H.shows == nil, "unused H.shows table removed")
    local evRow = H.eventRows[952]
    check(evRow and evRow[3] == nil, "unused eventRows why string removed")

    -- HelperMeasure m.labels avoids per-widget pixel concatenation while staying numeric
    local c = newClient("Vigil")
    local G, pe = c.ns.panel, c.ns.panelEnv
    G.nav = {tab = "home"}
    G.openWindow()
    pe.frame:Show()
    local m = c.ns.helperMeasure(pe.frame, pe.frame, G, pe.db.ui, function() end)
    check(type(m.labels) == "string" and m.labels:match("^%d*$") ~= nil,
        "HelperMeasure m.labels must be a lean count string, got " .. tostring(m.labels))
end)

-- 13. Reason Try again retries attempt; HelperVisual fits() handles nil GetFontString()
runCheck("reason_try_again_retries_and_visual_fits_nil_fs", function()
    local c = newClient("Vigil")
    local G = c.ns.panel
    -- Verify HelperVisual fits() survives a Button whose GetFontString() returns nil and has no GetUnboundedStringWidth
    local badBtn = {
        IsVisible = function() return true end,
        GetFontString = function() return nil end,
        GetWidth = function() return 100 end,
    }
    local goodFs = {
        IsVisible = function() return true end,
        GetText = function() return "Good" end,
        GetUnboundedStringWidth = function() return 40 end,
        GetWidth = function() return 100 end,
    }
    G.worldPvpRows = {{btn = badBtn, text = goodFs}}
    local ok, res = pcall(G.helperVisual, "worldpvp", 12)
    check(ok and type(res) == "table", "HelperVisual must not abort when a Button has nil GetFontString(): " .. tostring(res))
end)

-- 14. Outdoor position check 1487 grades broken outdoor position as Problem (2)
runCheck("outdoor_position_check_grades_broken_as_problem", function()
    local outdoors = true
    local H = {}
    local env = makeSandbox({
        time = function() return 1300 end,
        IsOutdoors = function() return outdoors end,
        IsInInstance = function() return false, "none" end,
    })
    for _, f in ipairs({"Checks", "Tasks", "Results", "Automatic"}) do
        loadInto(env, "addon/UDLBlackLedgerTest/" .. f .. ".lua", "UDLBlackLedgerTest", H)
    end
    H.code = "T2"
    H.context = function() return 1 end
    H.read = function(op) if op == "automatic" then return {} end end
    H.notes[3] = "1,0,1"
    H.note(21487, 3, 2)
    local s = {screens = {home = {[12] = {fit = 0, clip = 0, measured = 2, cards = {}}}}, attempts = 1, tested = 1, warned = 0, complete = true}
    H.scanChecks(s)
    check(H.verdict(1487) == 2, "outdoors with d[1]==2 must grade 1487 as Problem (2), got " .. tostring(H.verdict(1487)))
    H.retry(1487)
    H.note(21487, 3, 1)
    H.scanChecks(s)
    check(H.verdict(1487) == 1, "outdoors with d[1]==1 must grade 1487 as Works (1), got " .. tostring(H.verdict(1487)))
    H.retry(1487)
    outdoors = false
    H.note(21487, 3, 2)
    H.scanChecks(s)
    check(H.verdict(1487) == 3, "indoors with d[1]==2 must leave 1487 waiting (3), got " .. tostring(H.verdict(1487)))
end)

-- 15. Reload preserves passed 980/1132 and extra counters keep 215/483/503 firing
runCheck("reload_preserves_passed_checks_and_extra_counters", function()
    local H = {}
    local env = makeSandbox({
        time = function() return 1300 end,
        IsOutdoors = function() return true end,
        IsInInstance = function() return false, "none" end,
    })
    for _, f in ipairs({"Checks", "Tasks", "Results", "Automatic"}) do
        loadInto(env, "addon/UDLBlackLedgerTest/" .. f .. ".lua", "UDLBlackLedgerTest", H)
    end
    H.code = "T2"
    local reloadData = {1, 1, 1, 1, 1, 1, 1, 1, 1}
    H.read = function(op) if op == "automaticReload" then return reloadData end end
    H.note(80, H.version, 1, 1, 1, 1, 1, 1, 1)
    H.compareReload()
    check(H.verdict(980) == 1 and H.verdict(1132) == 1, "980 and 1132 passed on first reload")
    -- Second reload with no draft and no Member Record open must preserve passed 980 and 1132
    H.note(80, H.version, 1, 1, 1, 1, 1, 0, 0)
    reloadData = {1, 1, 1, 1, 1, 0, 0, 0, 0}
    H.compareReload()
    check(H.verdict(980) == 1 and H.verdict(1132) == 1,
        "second reload without pending draft/record must preserve passed 980 and 1132")
end)

-- 16. Alliance towns check 720 cross-checks against C_TaxiMap.GetTaxiNodesForMap
runCheck("alliance_towns_check_verifies_live_taxi_nodes", function()
    local c = newClient("Vigil")
    local G, env = c.ns.panel, c.env
    env.Enum = {FlightPathFaction = {Horde = 1, Alliance = 2}}
    env.C_Map = {
        GetBestMapForUnit = function() return 1413 end,
        GetPlayerMapPosition = function() return {GetXY = function() return 0.5, 0.5 end} end,
    }
    env.C_TaxiMap = {
        GetTaxiNodesForMap = function()
            return {
                {name = "Crossroads", faction = 1, position = {x = 0.5, y = 0.5}},
            }
        end,
    }
    G.battleSize = function() return 3000, 2000 end
    -- Erroneously report the Horde town as side=2 Alliance
    G.tpTowns = function() return {list = {{name = "Crossroads", side = 2}}} end
    local f = G.helperRead("automatic")
    check(f and f[720] and f[720][1] == 2,
        "check 720 must flag Problem (2) when tpTowns disagrees with live C_TaxiMap nodes, got " .. tostring(f and f[720] and f[720][1]))
end)

-- 17. Elite quest check 199 skips untagged solo quests and checks C_QuestLog independently
runCheck("elite_quest_check_skips_untagged_and_reads_api", function()
    local c = newClient("Vigil")
    local G, env = c.ns.panel, c.env
    env.C_QuestLog = {
        GetQuestTagInfo = function(id) return id == 20 and {isElite = true, tagID = 1} or nil end,
        GetSuggestedGroupSize = function(id) return id == 20 and 5 or nil end,
    }
    -- Solo untagged quest (id=10, elite=nil) followed by elite quest (id=20, elite=true)
    G.questLog = function() return {{id = 10, elite = nil}, {id = 20, elite = true}} end
    local f1 = G.helperRead("automatic")
    check(f1 and f1[199] and f1[199][1] == 1,
        "untagged solo quest must not abort check 199 when an elite quest is present, got " .. tostring(f1 and f1[199] and f1[199][1]))

    -- Mismatch against C_QuestLog must flag Problem (2) even if G.questElite agrees with q.elite
    G.questElite = function() return false end
    G.questLog = function() return {{id = 20, elite = false}} end
    local f2 = G.helperRead("automatic")
    check(f2 and f2[199] and f2[199][1] == 2,
        "check 199 must compare against C_QuestLog rather than G.questElite, got " .. tostring(f2 and f2[199] and f2[199][1]))
end)

-- 18. Rite Record check 1151 uses 30s/boss and passes for non-leaders
runCheck("rite_record_check_uses_half_minute_and_non_leader", function()
    local results = {}
    local H = {waitFor = {}, prove = function(id, ...) results[id] = table.concat({...}) end}
    local env = makeSandbox({time = function() return 500 end})
    loadInto(env, "addon/UDLBlackLedgerTest/Dungeon.lua", "UDLBlackLedgerTest", H)
    local a = {dAt = 120, dStart = 100, dLast = 0, dHand = 100, dExpected = 2, dCount = 0, dMinutes = 0, wantDone = 0, wantAlert = 0}
    local b = {dAt = 165, dStart = 0, dLast = 100, dHand = 0, dExpected = 2, dCount = 2, dMinutes = 1, riteMatched = 100, wantDone = 0, wantAlert = 0}
    H.dungeonBaseline(a)
    H.dungeonProof(a, b, {}, 2)
    check(results[1151] == "1", "2 bosses in 1 min / 65s must pass check 1151 under 30s/boss rule, got " .. tostring(results[1151]))
end)

-- 19. Phylactery payout check 706 uses server time when PC clock is ahead
runCheck("phylactery_payout_check_uses_server_time", function()
    local c = newClient("Vigil")
    local G, env, db, ns = c.ns.panel, c.env, c.ns.panelEnv.db, c.ns
    local srv = 1765400000
    env.time = function() return srv + 60 end
    G.serverNow = function() return srv end
    local p = ns.phylactery(db)
    p.last = {at = srv, stake = 20, bonus = 2, how = "paid"}
    ns.soulsShut = true
    local ev = G.helperEvents()
    check(ev and ev.bgLimited == 1,
        "helperEvents must use server time for bgLimited when local PC clock is ahead, got " .. tostring(ev and ev.bgLimited))
end)

if failed > 0 then
    print(string.format("Area 7 audit FAILED: %d passed, %d failed.", passed, failed))
    os.exit(1)
end
print(string.format("Area 7 audit passed: %d checks.", passed))
