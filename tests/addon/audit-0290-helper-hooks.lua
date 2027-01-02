-- Regression checks for main-addon helper hooks, scan cleanup, and evidence isolation.
-- Run from the repository root (or clean reference root) with lua5.1 tests/addon/audit-0290-helper-hooks.lua.

local h = assert(io.open("tests/addon/panel.lua", "rb"))
local source = h:read("*a"):gsub("\r\n", "\n")
h:close()
local cut = assert(source:find("local vigil, morth, rumor = newClient", 1, true))
local head = source:sub(1, cut - 1)
head = head:gsub('    c.event%("PLAYER_LOGIN"%)', [[
    env.C_AddOns.IsAddOnLoaded = function(name) return name == "UDLBlackLedgerTest" end
    env.UDLBlackLedgerTestReceiver = function(read) c.snapshot = read end
    c.event("PLAYER_LOGIN")
]], 1)
local newClient = assert(loadstring(head .. "return newClient"))()

local failures = {}
local passed = 0

local function check(ok, msg)
    if not ok then error(tostring(msg or "check failed"), 2) end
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

local function setupClient()
    local c = newClient("Rumor")
    local ns, env = c.ns, c.env
    local pe = ns.panelEnv
    local G = ns.panel
    local db = pe.db
    local clock = 1798500000
    env.time = function() return clock end
    env.GetTime = function() return clock - 1798000000 end
    env.GetServerTime = function() return clock end
    G.serverNow = function() return clock end
    local function slash(cmd)
        return env.SlashCmdList.UDLBLACKLEDGER(cmd or "")
    end
    return c, ns, env, pe, G, db, slash
end

-- 1. Tracker look overrides in v.opts are reflected in the reload hash.
runCheck("tracker_opts_reload_hash_tracks_custom_looks", function()
    local c, _, _, _, G, db = setupClient()
    G.trackerUi()
    local before = c.snapshot("automaticReload")
    check(type(before) == "table" and type(before[4]) == "number", "initial reload snapshot available")

    G.setTrackerOpt("path", "width", 420)
    G.setTrackerOpt("path", "text", 19)
    G.setTrackerOpt("path", "lines", 3)
    G.setTrackerOpt("path", "alpha", 0.6)
    G.setTrackerOpt("path", "scale", 1.5)
    local customized = c.snapshot("automaticReload")
    check(customized[4] ~= before[4], "tracker opts overrides must change reload tracks hash")

    db.ui.trackers.path.opts = nil
    local dropped = c.snapshot("automaticReload")
    check(dropped[4] ~= customized[4], "losing tracker opts must change reload tracks hash")
    check(dropped[4] == before[4], "clearing tracker opts returns tracks hash to baseline")
end)

-- 2. Streamer Mode keybind observer records two toggles whether starting ON or OFF.
runCheck("streamer_action_seen_works_from_on_and_off", function()
    local _, ns, env, _, G, db = setupClient()
    env.GetBindingKey = function(key)
        if key == "UDLBLACKLEDGER_STREAMER" then return "CTRL-S" end
    end
    G.openView("home")

    -- Case A: starts ON -> OFF -> ON
    ns.setFeature(db.ui, "streamer", true)
    G.apply()
    G.playFacts = {}
    G.actionSeen("streamStart")
    ns.setFeature(db.ui, "streamer", false)
    G.apply()
    G.actionSeen("stream")
    G.actionSeen("streamStart")
    ns.setFeature(db.ui, "streamer", true)
    G.apply()
    G.actionSeen("stream")
    local voteOn = G.playFacts.actions and G.playFacts.actions[127]
    check(voteOn and voteOn[1] == 1 and voteOn[2] == 1 and voteOn[3] == 1,
        "starting ON must record a completed toggle pair")

    -- Case B: starts OFF -> ON -> OFF
    ns.setFeature(db.ui, "streamer", false)
    G.apply()
    G.playFacts = {}
    G.actionSeen("streamStart")
    ns.setFeature(db.ui, "streamer", true)
    G.apply()
    G.actionSeen("stream")
    G.actionSeen("streamStart")
    ns.setFeature(db.ui, "streamer", false)
    G.apply()
    G.actionSeen("stream")
    local voteOff = G.playFacts.actions and G.playFacts.actions[127]
    check(voteOff and voteOff[1] == 1 and voteOff[2] == 1 and voteOff[3] == 1,
        "starting OFF must record a completed toggle pair")

    -- Case C: failure on first press while starting ON reports immediately
    ns.setFeature(db.ui, "streamer", true)
    G.apply()
    G.playFacts = {}
    G.actionSeen("streamStart")
    G.actionSeen("stream")
    local failOn = G.playFacts.actions and G.playFacts.actions[127]
    check(failOn and failOn[1] == 1 and failOn[2] == 2 and failOn[3] == 3,
        "failed first press from ON must report immediately")
end)

-- 3. Stopping scanOpen restores global font styles to the saved textSize.
runCheck("scan_open_close_restores_saved_font_size", function()
    local c, _, env, pe, G, db = setupClient()
    db.ui.textSize = 22
    G.openView("home")
    local savedSize = select(2, env.UDLFontNormal:GetFont())
    check(G.appliedText == "Guild22", "expected Guild22 before scanOpen, got " .. tostring(G.appliedText))
    pe.frame:Hide()

    local closeOpening = c.snapshot("scanOpen", nil, 12)
    check(type(closeOpening) == "function", "scanOpen must return close function")
    check(G.appliedText == "Guild12", "scanOpen must temporarily switch to Guild12")

    closeOpening()
    local restoredSize = select(2, env.UDLFontNormal:GetFont())
    check(db.ui.textSize == 22, "saved textSize must remain 22")
    check(G.appliedText == "Guild22", "closeOpening must restore appliedText to Guild22, got " .. tostring(G.appliedText))
    check(restoredSize == savedSize, "closeOpening must restore UDLFontNormal size to " .. tostring(savedSize) .. ", got " .. tostring(restoredSize))
end)

-- 4. Sample loot bars from test commands never count as real loot rule bars.
runCheck("sample_loot_bars_ignored_by_real_roll_and_show_probe", function()
    local c, ns, env, _, G, db, slash = setupClient()
    ns.setFeature(db.ui, "lootrule", true)
    ns.setFeature(db.ui, "wantedgear", true)
    G.gp = {}
    G.rlRaidRule = function() return nil end

    -- /bl test loot sample
    slash("test loot")
    check(G.ltBar and G.ltBar:IsShown(), "test loot bar should be shown")
    local _, _, seenLoot, wordsLoot = c.snapshot("show", 243, 1)
    check(seenLoot == 0 and wordsLoot == 0,
        "test loot sample must not count as a real roll bar in show probe")

    G.ltRoll("START_LOOT_ROLL", 1, 60000)
    check(not G.ltBar:IsShown(), "real roll with no rule must hide test loot sample bar")
    local _, _, seenAfter, wordsAfter = c.snapshot("show", 243, 1)
    check(seenAfter == 0 and wordsAfter == 0,
        "show probe after real roll with no rule must remain 0")

    -- /bl test wantedgear sample
    slash("test wantedgear")
    check(G.ltBar and G.ltBar:IsShown(), "test wantedgear bar should be shown")
    local _, _, seenWant, wordsWant = c.snapshot("show", 243, 1)
    check(seenWant == 0 and wordsWant == 0,
        "test wantedgear sample must not count as a real roll bar in show probe")

    G.ltRoll("START_LOOT_ROLL", 2, 60000)
    check(not G.ltBar:IsShown(), "real roll with no rule must hide test wantedgear sample bar")

    -- End-to-end with Evidence.lua rollEvidence while test loot bar was visible
    slash("test loot")
    local pending = {}
    local H = {groups = {[467] = "A"}, required = {[467] = 3}, rows = {{467}}}
    local testEnv = setmetatable({
        IsInInstance = function() return true, "party" end,
        time = function() return 1700000000 end,
        C_Timer = {After = function(_, fn) pending[#pending + 1] = fn end},
    }, {__index = _G})
    local resChunk = assert(loadfile("addon/UDLBlackLedgerTest/Results.lua"))
    setfenv(resChunk, testEnv)("UDLBlackLedgerTest", H)
    local evChunk = assert(loadfile("addon/UDLBlackLedgerTest/Evidence.lua"))
    setfenv(evChunk, testEnv)("UDLBlackLedgerTest", H)
    H.code = "T1"
    H.started = 1700000000
    H.read = c.snapshot
    H.step(467, 3, 2, 1, 0)
    G.ltRoll("START_LOOT_ROLL", 3, 60000)
    H.rollEvidence()
    for _, fn in ipairs(pending) do fn() end
    check(H.steps[467] and H.steps[467][1] and H.steps[467][1].answer == 3 and H.steps[467][1].reason == 56,
        "rollEvidence with no rule must not credit step 1 from a sample bar")

    -- Real roll with an agreed rule must still show and count
    G.gp = {loot = {rule = 1}}
    G.ltRoll("START_LOOT_ROLL", 4, 60000)
    check(G.ltBar:IsShown(), "real agreed loot rule must show on START_LOOT_ROLL")
    local _, _, seenReal, wordsReal = c.snapshot("show", 243, 1)
    check(seenReal == 1 and wordsReal == 1,
        "real agreed loot rule bar must count in show probe")
end)

-- 5. Loot check line distinguishes a roll with no agreed rule from one with a rule.
runCheck("loot_check_line_reports_no_agreed_rule", function()
    local _, ns, _, _, G, db = setupClient()
    ns.setFeature(db.ui, "lootrule", true)
    G.gp = {}
    G.rlRaidRule = function() return nil end
    G.can.lootRoll, G.can.lootRuleShown = nil, nil

    G.ltRoll("START_LOOT_ROLL", 10, 60000)
    check(G.can.lootRoll == true and not G.can.lootRuleShown,
        "roll without rule must keep lootRuleShown false")
    local lineNoRule = G.ltCheckLine()
    check(lineNoRule:find("with no agreed rule", 1, true) ~= nil,
        "expected no-agreed-rule message, got: " .. tostring(lineNoRule))
    check(lineNoRule:find("the rule shows beside it", 1, true) == nil,
        "must not claim rule shows beside roll when none agreed")

    G.gp = {loot = {rule = 1}}
    G.ltRoll("START_LOOT_ROLL", 11, 60000)
    check(G.can.lootRuleShown == true, "roll with agreed rule must set lootRuleShown true")
    local lineWithRule = G.ltCheckLine()
    check(lineWithRule:find("and the rule shows beside it", 1, true) ~= nil,
        "expected rule-shown message when rule is active, got: " .. tostring(lineWithRule))
end)

-- 6. Settings snapshot preserves fractional scale as percent and reads starter feature switch.
runCheck("settings_snapshot_reports_scale_percent_and_starter_mode", function()
    local c, ns, _, _, _, db = setupClient()
    db.ui.textSize = 15
    db.ui.scale = 0.75
    ns.setFeature(db.ui, "starter", true)
    db.shareLocation = true

    local size, scale, simple, share = c.snapshot("settings")
    check(size == 15, "expected textSize 15, got " .. tostring(size))
    check(scale == 75, "expected scale percent 75, got " .. tostring(scale))
    check(simple == 1, "expected simple/starter 1 when starter feature is on, got " .. tostring(simple))
    check(share == 1, "expected shareLocation 1, got " .. tostring(share))

    db.ui.scale = 0.95
    ns.setFeature(db.ui, "starter", false)
    local _, scale2, simple2 = c.snapshot("settings")
    check(scale2 == 95, "expected scale percent 95, got " .. tostring(scale2))
    check(simple2 == 0, "expected simple/starter 0 when starter feature is off, got " .. tostring(simple2))

    local H = {rows = {}, groups = {}, required = {}}
    assert(loadfile("addon/UDLBlackLedgerTest/Results.lua"))("UDLBlackLedgerTest", H)
    check(H.nums(c.snapshot("settings")) == "15,95,0,1",
        "Results.nums must preserve distinct scale percents")
end)

-- 7. Open New event subform is measurable so visual checks can inspect Calendar pickers.
runCheck("postevent_measurable_when_open_with_picker", function()
    local c, _, env, pe, G = setupClient()
    env.geometry = true
    G.dateMenu.IsMouseEnabled = function() return true end
    G.dateMenu.GetFrameLevel = function() return 60 end
    pe.views.postevent.GetFrameLevel = function() return 10 end
    local count = c.snapshot("count")
    local idx
    for i = 1, count do
        if c.snapshot("key", i) == "postevent" then idx = i; break end
    end
    check(idx ~= nil, "postevent key index found")

    -- Still blocked when postevent is not the open screen
    G.openView("calendar")
    local _, fitClosed, _, _, extraClosed = c.snapshot("screen", idx, 22)
    check(fitClosed == -1 and extraClosed and extraClosed.why == 3,
        "postevent must stay blocked when not open")

    -- Measurable when postevent is the open view with a picker shown
    G.newEvent()
    G.openDateMenu(env.UDLBlackLedgerEventDate, G.datePick)
    local key, fitOpen, _, _, extraOpen = c.snapshot("screen", idx, 22)
    check(key == "postevent" and fitOpen >= 0,
        "open postevent must be measurable, got fit=" .. tostring(fitOpen))
    check(extraOpen and type(extraOpen.cards) == "table" and extraOpen.cards[1229] ~= nil,
        "open postevent measurement must include visual picker observation")
    check(extraOpen.cards[1229][1] == 1,
        "open dateMenu must pass picker step 1")
end)

if #failures > 0 then
    io.stderr:write("FAILED " .. #failures .. " check(s)\n")
    os.exit(1)
end
print("All " .. passed .. " helper hook checks passed")
