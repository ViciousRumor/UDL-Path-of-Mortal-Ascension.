-- Exercise the optional recorder with the synthetic client only.
-- budget.lua supplies the same cold 40-enemy fixture as the unrecorded run.
local crowd, work, garbage, measure, limits = ...
local file = assert(io.open("tests/addon/panel.lua", "rb"))
local source = file:read("*a")
file:close()
source = source:sub(1, assert(source:find("local vigil, morth, rumor = newClient", 1, true)) - 1)
source = source:gsub('    c.event%("PLAYER_LOGIN"%)', [[
    env.C_AddOns.IsAddOnLoaded = function(name) return name == "UDLBlackLedgerTest" and enabled end
    env.UDLBlackLedgerTestReceiver = function(read) c.snapshot = read end
    c.event("PLAYER_LOGIN")
]], 1)
-- The game shares widget methods. Avoid charging each texture for an
-- entire fresh Lua implementation of the synthetic game API.
source = source:gsub("local function widget%(kind, name%)", "local shared\n    local function widget(kind, name)", 1)
source = source:gsub("local methods = {}", "local methods = shared or {}\n        if not shared then shared = methods", 1)
source = source:gsub("setmetatable%(w, {__index", "end\n        setmetatable(w, {__index", 1)
source = source:gsub("function methods:SetTexture", "function methods:GetTexture() return self.texturePath end\n        function methods:SetTexture", 1)
local factory = assert(loadstring("local enabled = ...\n" .. source ..
    "return newClient('Rumor'), function(n) clock = clock + n end", "=recording budget"))
local function memory()
    collectgarbage("collect")
    collectgarbage("collect")
    return collectgarbage("count")
end
local function client(report)
    local c, advance = factory(true)
    local e, H = c.env, {}
    assert(c.snapshot, "missing test receiver")
    e.GetLocale = function() return "enUS" end
    e.GetScreenWidth = function() return 1920 end
    e.GetScreenHeight = function() return 1080 end
    e.UIParent.GetEffectiveScale = function() return 1 end
    e.InCombatLockdown = function() return false end
    e.PlaySoundFile = function() return true, 1 end
    e.StopSound = function() end
    e.GetBindingKey = function() return "F1" end
    e.IsInInstance = function() return false, "none" end
    e.GetTime, e.UISpecialFrames = e.time, {}
    -- Only helper timers run while the rest of the synthetic client is idle.
    local timers = {}
    e.C_Timer.NewTicker = function(seconds, fn)
        assert(seconds >= 1, "helper polling too frequently")
        local ticker = {period = seconds, next = e.time() + seconds, run = fn}
        function ticker:Cancel() timers[self] = nil end
        timers[ticker] = true
        return ticker
    end
    e.C_Timer.After = function(seconds, fn)
        local once = {next = e.time() + seconds, run = fn}
        timers[once] = true
    end
    local function tick(seconds)
        advance(seconds)
        local due = {}
        for timer in pairs(timers) do
            if timer.next <= e.time() then
                if timer.period then timer.next = timer.next + timer.period
                else timers[timer] = nil end
                due[#due + 1] = timer.run
            end
        end
        for _,fn in ipairs(due) do fn() end
    end
    local first = #e.frames + 1
    local start = memory()
    e.UDLBlackLedgerTestDB = report
    for line in io.lines("addon/UDLBlackLedgerTest/UDLBlackLedgerTest.toc") do
        local name = line:match("^([%w_]+%.lua)%s*$")
        if name then
            setfenv(assert(loadfile("addon/UDLBlackLedgerTest/" .. name)), e)("UDLBlackLedgerTest", H)
        end
    end
    e.UDLBlackLedgerTestReceiver(c.snapshot)
    local function dispatch(event, ...)
        for i = first, #e.frames do
            local f = e.frames[i]
            if f.events and f.events[event] then f.scripts.OnEvent(f, event, ...) end
        end
    end
    dispatch("ADDON_LOADED", "UDLBlackLedgerTest")
    dispatch("PLAYER_LOGIN")
    if not report then H.code = "T1"; H.record(true) end
    assert(H.recording and H.started and H.code == "T1" and not H.invalid)
    local scans = 0
    local read = H.read
    H.read = function(op, ...)
        if op == "screen" then scans = scans + 1 end
        return read(op, ...)
    end
    local function check(label, quiet)
        assert(scans == 0 and not H.running, "full scan while recording")
        for i = first, #e.frames do
            assert(not e.frames[i].scripts.OnUpdate, "helper doing work every frame")
        end
        -- The input string preceded the second client's baseline.
        local used = math.ceil(memory() - start + (report and #report / 1024 or 0))
        if not quiet then print(label, used, "of 2000 KB") end
        assert(used <= 2000, label .. " exceeded helper budget")
    end
    return c, H, dispatch, tick, check
end

local disabled = factory(false)
assert(not disabled.snapshot and not disabled.ns.panel.helperTrial)
if type(crowd) == "function" then
    local function wave()
        local c, H, dispatch = client()
        local base = c.event
        c.event = function(event, ...)
            base(event, ...)
            dispatch(event, ...)
        end
        local run = crowd(c)
        c.env.InCombatLockdown = function() return true end
        dispatch("PLAYER_REGEN_DISABLED")
        return run, H
    end
    local function verify(H)
        local index
        for i, event in ipairs(H.events) do
            if event == "NAME_PLATE_UNIT_ADDED" then index = i end
        end
        local _, count = H.contents(assert(H.samples[1])):gsub("E" .. assert(index) .. ",", "")
        assert(count == 40, "missed or repeated enemy records")
    end
    local run, H = wave()
    measure("40 enemies recording", work(run), limits.work, "thousand")
    verify(H)
    run, H = wave()
    measure("40 enemies recording garbage", garbage(run), limits.garbage, "KB")
    verify(H)
end

-- A four-hour recording. The buffer must stop growing without dropping the first wave.
local function session()
    local c, H, dispatch, advance, check = client()
    H.record(false)
    -- Keep a synthetic five-size scan and its warning details resident. Real
    -- measurement tests run separately without replacing the read function.
    local live = H.read
    -- The first paint is part of the same simulated 73-screen client.
    -- helper-fade.lua exercises the real Ledger opening and restoration.
    local openings, closed = 0, 0
    H.read = function(op, i, size)
        if op == "scanOpen" then
            openings = openings + 1
            return function() closed = closed + 1 end
        end
        if op == "settings" then return 13, 1, 0, 0 end
        if op == "count" then return 73 end
        if op == "screen" then
            local details = {}
            for j = 1, 8 do details[j] = {i * 8 + j, 1, size, 5, 200, 120} end
            return "page" .. i, 8, 0, string.rep("23.11.33,", 32) .. "24.11.33", {details = details}
        end
        return live(op, i, size)
    end
    H.inspect(true, function() end)
    for i = 1, 2000 do
        if not H.running then break end
        advance(1)
    end
    assert(openings == 1 and closed == 1, "scan must restore the opening exactly once")
    assert(not H.running and H.scanSummary().attempts == 365)
    assert(not H.samples[1].full and H.samples[1].bytes <= H.captureLimit * .75, "no space for recording after scan")
    H.read = live
    -- Retain a problem on each task and watched check, plus prior attempts.
    for id, group in pairs(H.groups) do
        if group == "A" or group == "B" then
            local n = H.required[id] or 1
            for j = 1, n do
                assert(H.step(id, j, group == "A" and j == n and 2 or 1, 2, 1))
            end
        end
    end
    for i = 1, 1600 do
        H.mark(215, 2, i % 2 + 1)
    end
    assert(H.historyBytes > 50000)
    H.record(true)
    c.env.SlashCmdList.UDLBLTEST()
    for _,f in ipairs(c.env.frames) do
        if f.kind == "Button" and f.caption == "My results" and f:IsVisible() then f.scripts.OnClick(f); break end
    end
    assert(H.page == "results")
    -- Closing the helper must not leave every problem in a button callback.
    dispatch("PLAYER_REGEN_DISABLED")
    dispatch("PLAYER_REGEN_ENABLED")
    check("Recorder on")
    local sum, elapsed = {}, 0
    for ctx, place in ipairs({"none", "party", "raid", "pvp"}) do
        c.env.IsInInstance = function() return place ~= "none", place end
        dispatch("PLAYER_ENTERING_WORLD")
        local start, first = os.clock()
        for i = 1, 3600 do
            for j = 1, 3 do
                local unit = "nameplate" .. ((i * 3 + j) % 40 + 1)
                dispatch("NAME_PLATE_UNIT_ADDED", unit)
                dispatch("NAME_PLATE_UNIT_REMOVED", unit)
            end
            if i == 1 then
                first = H.contents(assert(H.samples[ctx]))
                assert(first:find("E%d+,"), "no events recorded after scan")
            end
            advance(1)
            -- Sample retained memory every quarter hour. Exclude test collection time.
            if i % 900 == 0 then
                elapsed = elapsed + os.clock() - start
                check("Recorder at minute " .. ((ctx - 1) * 60 + i / 60), i < 3600)
                start = os.clock()
            end
        end
        elapsed = elapsed + os.clock() - start
        local samples = assert(H.samples[ctx])
        assert(samples.full and samples.bytes <= H.captureLimit)
        local bytes = samples.bytes
        dispatch("NAME_PLATE_UNIT_ADDED", "nameplate1")
        assert(samples.bytes == bytes)
        local contents = H.contents(samples)
        assert(#first > 0 and contents:sub(1, #first) == first, "oldest captures lost")
        sum[ctx] = H.checksum(contents)
    end
    print("86400 nameplate events, seconds", elapsed)
    dispatch("PLAYER_LOGOUT")
    local data = assert(c.env.UDLBlackLedgerTestDB)
    assert(#data <= 1530020 and not data:find("nameplate", 1, true))
    check("Recorder at logout")
    return data, sum
end
local report, sum = session()
local started = os.clock()
local fresh, restored, dispatch, advance, check = client(report)
fresh.env.SlashCmdList.UDLBLTEST()
print("Fresh client with recording restored, seconds", os.clock() - started)
assert(restored.duration >= 14400)
for ctx = 1, 4 do
    assert(restored.samples[ctx].full)
    assert(restored.checksum(restored.contents(restored.samples[ctx])) == sum[ctx])
end
check("Recorder after reload")
restored.record(false)
assert(not restored.recording and not restored.started)
local writes = 0
restored.add = function() writes = writes + 1 end
dispatch("NAME_PLATE_UNIT_ADDED", "nameplate1")
advance(8)
assert(writes == 0, "capture attempted after stop")
