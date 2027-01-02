-- Regression checks for Test Helper engine, recording, inspection, and results.
-- Run from repo root (or clean-0.289.0 root) with lua5.1 tests/addon/audit-0290-helper-engine.lua.

local function run(name, fn)
    local ok, err = pcall(fn)
    if not ok then
        io.stderr:write("FAIL [" .. name .. "]: " .. tostring(err) .. "\n")
        os.exit(1)
    end
end

local function loadHelper(files, envOverrides)
    local H = {}
    local env = setmetatable(envOverrides or {}, {__index = _G})
    env.time = env.time or function() return 1700000000 end
    env.GetTime = env.GetTime or function() return 100 end
    env.IsInInstance = env.IsInInstance or function() return false, "none" end
    env.IsOutdoors = env.IsOutdoors or function() return true end
    env.InCombatLockdown = env.InCombatLockdown or function() return false end
    env.GetBuildInfo = env.GetBuildInfo or function() return nil, "71619", nil, 16001 end
    env.GetLocale = env.GetLocale or function() return "enUS" end
    env.GetScreenWidth = env.GetScreenWidth or function() return 1920 end
    env.GetScreenHeight = env.GetScreenHeight or function() return 1080 end
    env.UIParent = env.UIParent or {GetEffectiveScale = function() return 1 end}
    for _, f in ipairs(files) do
        local chunk, err = loadfile("addon/UDLBlackLedgerTest/" .. f .. ".lua")
        assert(chunk, err)
        setfenv(chunk, env)
        chunk("UDLBlackLedgerTest", H)
    end
    return H, env
end

-- 1. Unchanged reload checks must not dirty sent state or append history.
run("reload_unchanged_preserves_sent_state", function()
    local H = loadHelper({"Checks", "Tasks", "Results", "Automatic"})
    H.code = "T1"
    local reloadData = {12, 1, 2, 3, 4, 1, 1, 1, 1}
    H.read = function(op)
        if op == "automaticReload" then return reloadData end
    end
    H.note(80, H.version, 12, 1, 2, 3, 4, 1, 1)
    H.compareReload()
    assert(H.verdict(900) == 1 and H.verdict(980) == 1 and H.verdict(1132) == 1)

    H.note(13, 1)
    local beforeBytes = H.historyBytes
    local beforeAttempts = H.attempts[900]
    H.note(80, H.version, 12, 1, 2, 3, 4, 1, 1)
    H.compareReload()
    assert(H.notes[13] == "1", "unchanged reload dirtied sent state: " .. tostring(H.notes[13]))
    assert(H.historyBytes == beforeBytes, "unchanged reload appended duplicate history")
    assert(H.attempts[900] == beforeAttempts, "unchanged reload incremented attempts")

    -- Changed settings must still update and mark sent state stale.
    H.note(80, H.version, 12, 1, 2, 3, 4, 1, 1)
    reloadData = {15, 1, 2, 3, 4, 1, 1, 1, 1}
    H.compareReload()
    assert(H.verdict(900) == 2, "changed reload settings should fail check 900")
    assert(H.notes[13] == "2", "changed reload should mark sent state stale")
end)

-- 2. Deferred reload comparison must only evaluate check 900 on actual /reload.
run("deferred_reload_ignores_character_switch", function()
    local H = loadHelper({"Checks", "Tasks", "Results", "Automatic"})
    H.code = "T1"
    local reloadData = {12, 1, 2, 3, 4, 1, 1, 1, 1}
    H.read = function(op)
        if op == "automaticReload" then return reloadData end
    end
    H.note(80, H.version, 22, 1, 2, 3, 4, 1, 1)
    -- Alt login: different settings, isReload = false
    H.compareReload(true)
    assert(H.verdict(900) == 3, "check 900 must stay deferred before world entry")
    assert(H.notes[81] == nil, "D81 must not be set before world entry")
    H.reloadWorld(false)
    assert(H.verdict(900) == 3, "alt login (isReload=false) must not fail check 900")
    assert(H.notes[81] == nil, "alt login must leave D81 nil")

    -- Subsequent scan must not pick up a stale D81 from alt login
    H.scanChecks({screens = {}, attempts = 1, tested = 1, warned = 0, complete = true, before = "home", after = "home"})
    assert(H.verdict(900) == 3, "scan after alt login must leave check 900 open")

    -- Real /reload: isReload = true with matching settings passes 900, 980, 1132
    H.note(80, H.version, 12, 1, 2, 3, 4, 1, 1)
    H.compareReload(true)
    H.reloadWorld(true)
    assert(H.verdict(900) == 1 and H.verdict(980) == 1 and H.verdict(1132) == 1,
        "actual UI reload (isReload=true) must evaluate 900, 980, and 1132")
end)

-- 3. Human answers respect H.chosenPlace when valid; helper/unset keeps actualPlace.
run("chosen_place_recorded_for_human_answers", function()
    local H = loadHelper({"Checks", "Tasks", "Results"})
    H.code = "T1"
    H.chosenPlace = 3
    local human = H.step(398, 1, 2, 2, 0, 1)
    assert(human and human.place == 3, "human step should record chosenPlace 3, got " .. tostring(human and human.place))

    local auto = H.step(215, 1, 1, 1, 401, 2)
    assert(auto and auto.place == 1, "helper step should still record actualPlace 1, got " .. tostring(auto and auto.place))

    H.chosenPlace = nil
    local defaultHuman = H.step(397, 1, 2, 1, 0, 1)
    assert(defaultHuman and defaultHuman.place == 1, "nil chosenPlace should fall back to actualPlace 1")
end)

-- 4. Results keeps helper version separate and Check 1 catches mismatched Ledger release.
run("version_mismatch_detected_by_check_1", function()
    local H = loadHelper({"Checks", "Tasks", "Results", "Automatic"}, {
        C_AddOns = {
            GetAddOnMetadata = function(name, key)
                if key == "Version" then
                    if name == "UDLBlackLedger" then return "0.288.0" end
                    if name == "UDLBlackLedgerTest" then return "0.289.0" end
                end
            end
        }
    })
    H.code = "T1"
    assert(H.version == 2890, "H.version must reflect UDLBlackLedgerTest (2890), got " .. tostring(H.version))
    H.note(20001, 3, 16001, 0, 288, 0)
    H.scanChecks({
        screens = {settings = {[12] = {fit = 0, clip = 0, measured = 2, cards = {}}}},
        attempts = 1, tested = 1, warned = 0, complete = true, before = "home", after = "home"
    })
    assert(H.verdict(1) == 2, "Check 1 must fail when Ledger version (2880) mismatches helper (2890), got " .. tostring(H.verdict(1)))

    assert(H.retry(1))
    H.note(20001, 3, 16001, 0, 289, 0)
    H.scanChecks({
        screens = {settings = {[12] = {fit = 0, clip = 0, measured = 2, cards = {}}}},
        attempts = 1, tested = 1, warned = 0, complete = true, before = "home", after = "home"
    })
    assert(H.verdict(1) == 1, "Check 1 must pass when Ledger and helper versions match")
end)

-- 5. Snapshot preserves fractional window scale as integer percent.
run("snapshot_preserves_window_scale_percent", function()
    local scaleValue = 0.75
    local H = loadHelper({"Checks", "Tasks", "Results"})
    H.code = "T1"
    H.read = function(op)
        if op == "profile" then return 1, 60 end
        if op == "settings" then return 12, scaleValue, 0, 0 end
    end
    H.snapshot()
    assert(H.notes[2] == "12,75,0,0", "0.75 scale should export as 75, got " .. tostring(H.notes[2]))
    scaleValue = 95
    H.snapshot()
    assert(H.notes[2] == "12,95,0,0", "95 percent scale should export as 95, got " .. tostring(H.notes[2]))
end)

-- 6. User navigation mid-scan leaves Check 168 step 2 open while real failure still fails.
run("user_navigation_during_scan_does_not_fail_168", function()
    local now, pending, place = 1000, nil, "roster/guild/true"
    local failRestore = false
    local H = loadHelper({"Checks", "Tasks", "Results", "Automatic", "Inspect"}, {
        time = function() return now end,
        GetBindingKey = function() return nil end,
        C_Timer = {
            After = function(delay, fn)
                pending = fn
                now = now + delay
            end
        },
        PlaySoundFile = function() return true, 1 end,
        StopSound = function() end,
    })
    H.code = "T1"
    H.media = {"Dummy.ogg"}
    H.bindings = {"Dummy"}
    H.readDiagnostics = function() return 0 end
    local movedOnce = false
    H.read = function(op, i, size)
        if op == "profile" then return 1, 60 end
        if op == "settings" then return 12 end
        if op == "count" then return 2 end
        if op == "scanPlace" then return place end
        if op == "screen" then
            if failRestore then place = "home/home/true" end
            return "screen" .. i, 0, 0, "", {order = 1}
        end
    end

    local function runScan(simulateUserMove)
        pending = nil
        H.inspect(false, function() end)
        local step = 0
        while pending do
            step = step + 1
            local fn = pending
            pending = nil
            if simulateUserMove and not movedOnce and step == 4 then
                movedOnce = true
                place = "calendar/guild/true"
            end
            fn()
        end
    end

    runScan(true)
    assert(H.verdict(168) == 3, "user page switch during scan must leave 168 open, got " .. tostring(H.verdict(168)))
    assert(H.steps[168][1].answer == 1 and H.steps[168][2].answer == 3)

    -- Real restoration failure without user navigation must still fail step 2.
    assert(H.retry(168))
    place = "roster/guild/true"
    failRestore = true
    runScan(false)
    assert(H.verdict(168) == 2, "unrestored page without user navigation must fail 168, got " .. tostring(H.verdict(168)))
end)

-- 7. Error capture distinguishes main addon vs helper Group and Guild files without renumbering.
run("error_capture_distinguishes_addon_and_helper_sources", function()
    local handler = function() end
    local frame = {}
    function frame:SetScript(_, fn) self.handler = fn end
    function frame:RegisterEvent() end
    function frame:UnregisterAllEvents() end
    local H, env = loadHelper({"Checks", "Probes", "Results", "Record"}, {
        CreateFrame = function() return frame end,
        geterrorhandler = function() return handler end,
        seterrorhandler = function(f) handler = f end,
    })
    H.code = "T1"
    -- Existing indices up to 181 must remain untouched.
    assert(H.sources[39] == "Group" and H.sources[41] == "Guild" and H.sources[181] == "Controls")
    H.record(true)
    handler("Interface/AddOns/UDLBlackLedger/Group.lua:17: attempt to index a nil value")
    handler("Interface/AddOns/UDLBlackLedgerTest/Group.lua:23: attempt to index a nil value")
    handler("Interface/AddOns/UDLBlackLedger/Guild.lua:31: attempt to perform arithmetic on a number")
    handler("Interface/AddOns/UDLBlackLedgerTest/Guild.lua:45: bad argument")
    H.record(false)

    local rows = {}
    for item in H.contents(H.samples[1]):gmatch("[^;]+") do
        local idx, ln = item:match("^X(%d+),(%d+),")
        if idx then rows[#rows + 1] = {tonumber(idx), tonumber(ln)} end
    end
    assert(#rows == 4, "expected 4 error rows, got " .. #rows)
    assert(rows[1][1] ~= rows[2][1], "main Group and helper Group must have distinct source indices")
    assert(rows[3][1] ~= rows[4][1], "main Guild and helper Guild must have distinct source indices")
    assert(rows[1][1] == 39 and rows[3][1] == 41, "main addon Group/Guild indices must match first entries")
    assert(H.sources[rows[2][1]] == "Test/Group" and H.sources[rows[4][1]] == "Test/Guild")
end)

-- 8. Later elite quest retry after initial failure increments attempts and clears 'No later test'.
run("elite_quest_retry_updates_review_retest", function()
    local H = loadHelper({"Checks", "Tasks", "Results", "Lines", "Inspect", "Evidence", "Review", "Automatic"})
    H.code = "T1"
    local facts = {[199] = {2}}
    H.read = function(op)
        if op == "automatic" then return facts end
        if op == "title" then return "Test" end
    end
    local baseScan = {screens = {}, attempts = 1, tested = 1, warned = 0, complete = true, before = "home", after = "home"}

    H.note(20199, 3, 0, 1, 0)
    H.scanChecks(baseScan)
    assert(H.verdict(199) == 2 and (H.attempts[199] or 1) == 1)

    -- Retry succeeds later: yes=2, no=1, last=1, live check=1.
    H.note(20199, 3, 2, 1, 1)
    facts = {[199] = {1}}
    H.scanChecks(baseScan)
    assert((H.attempts[199] or 1) == 2, "later elite retry must increment attempts[199]")
    assert(H.verdict(199) == 1, "later elite retry must pass verdict(199)")

    local rev = H.review()
    local prob
    for _, p in ipairs(rev.problems) do
        if p.id == 199 then prob = p; break end
    end
    assert(prob, "prior failure must remain listed in problems")
    assert(prob.retest ~= "No later test" and prob.retest:find("worked", 1, true),
        "review retest should report worked, got: " .. tostring(prob.retest))
end)

print("All Test Helper engine regression checks passed")
