-- Streamer speed, nearby scaling, and cache bounds audit
local _orig_exit = os.exit
local _total_failures = 0
local function _run_section(name, fn)
    local section_failed = false
    os.exit = function(code) if code and code ~= 0 then section_failed = true end end
    local ok, err = pcall(fn)
    os.exit = _orig_exit
    if not ok then
        section_failed = true
        io.write("SECTION ERROR [" .. name .. "]: " .. tostring(err) .. "\n")
    end
    if section_failed then _total_failures = _total_failures + 1 end
end

_run_section("perf", function()
-- Speed and memory bounds regression suite.
-- Run from repository root: lua5.1 path/to/check.lua
-- Synthetic guild data only.

local h = assert(io.open("tests/addon/panel.lua", "rb"), "run from repository root")
local src = h:read("*a"):gsub("\r\n", "\n")
h:close()
local cut = assert(src:find("local vigil, morth, rumor = newClient", 1, true), "panel client factory missing")
local newClient = assert(loadstring(src:sub(1, cut - 1) .. "return newClient"))()

local clock = os.clock

local function measureWork(fn)
    local k = 0
    debug.sethook(function() k = k + 1 end, "", 1000)
    local ok, err = pcall(fn)
    debug.sethook()
    if not ok then error(err, 2) end
    return k
end

local function measureMsGC(fn, reps)
    reps = reps or 1
    collectgarbage("collect")
    collectgarbage("collect")
    collectgarbage("stop")
    local bMem, bT = collectgarbage("count"), clock()
    local ok, err = pcall(function()
        for _ = 1, reps do fn() end
    end)
    local ms = ((clock() - bT) * 1000) / reps
    local gc = (collectgarbage("count") - bMem) / reps
    collectgarbage("restart")
    if not ok then error(err, 2) end
    return ms, gc
end

local function countEntries(t)
    if type(t) ~= "table" then return 0 end
    local n = 0
    for _ in pairs(t) do n = n + 1 end
    return n
end

local c = newClient("Rumor")
local env, ns, pe, G = c.env, c.ns, c.ns.panelEnv, c.ns.panel
local db, courier = pe.db, pe.courier

-- Seed a 500-member synthetic guild (250 two-word surnames + 250 single-word names) and warm views.
do
    local roster = pe.roster
    local classes = {"WARRIOR", "ROGUE", "MAGE", "PRIEST", "WARLOCK", "HUNTER", "DRUID", "SHAMAN"}
    local ranks = {"Squire", "Initiate", "Recruit", "Knight", "Inner Council"}
    local zones = {"Undercity", "Durotar", "Hillsbrad Foothills", "Arathi Highlands", "Stranglethorn Vale"}
    local existing = countEntries(roster)
    for i = existing + 1, 500 do
        local name = (i % 2 == 0)
            and string.format("Synthetic%03d Dusk%03d", i, i)
            or string.format("Member%03d", i)
        local rank = ranks[(i % 5) + 1]
        local cls = classes[(i % #classes) + 1]
        roster[name] = {
            rank = rank,
            level = 20 + (i % 41),
            class = cls:sub(1, 1) .. cls:sub(2):lower(),
            classFile = cls,
            online = (i % 3 ~= 0),
            zone = zones[(i % #zones) + 1],
            note = "",
            officerNote = "",
            full = name:match("^(%S+)") .. "-Forever",
            display = name,
        }
    end
    local list = {}
    for name, m in pairs(roster) do list[#list + 1] = {name = name, m = m} end
    table.sort(list, function(a, b) return a.name < b.name end)
    env.GetNumGuildMembers = function() return #list, #list end
    env.GetGuildRosterInfo = function(idx)
        local row = list[idx]
        if not row then return nil end
        local m = row.m
        local rIdx = m.rank == "Inner Council" and 0 or m.rank == "Knight" and 2 or m.rank == "Squire" and 3 or m.rank == "Initiate" and 4 or 5
        return row.name .. "-Forever", m.rank, rIdx, m.level or 60, m.class or "Warrior", m.zone or "Undercity", "", "", m.online, 0, m.classFile or "WARRIOR"
    end
    c.event("GUILD_ROSTER_UPDATE")

    ns.setFeature(db.ui, "starter", false)
    ns.setFeature(db.ui, "merges", false)
    db.ui.tourOffered, db.ui.tourDone = true, true
    G.nav = {tab = "home"}
    G.openWindow()
    local views = {}
    for k in pairs(pe.views) do if k ~= "examine" then views[#views + 1] = k end end
    table.sort(views)
    for _, k in ipairs(views) do G.openView(k) end
    G.openView("roster")
end

local passed, failed = 0, 0
local function check(name, fn)
    local ok, res = pcall(fn)
    if ok then
        passed = passed + 1
        io.write(string.format("[PASS] %s: %s\n", name, tostring(res or "ok")))
    else
        failed = failed + 1
        io.write(string.format("[FAIL] %s: %s\n", name, tostring(res)))
    end
    io.flush()
end

local syncMs, syncGc, syncWork = 0, 0, 0

-- 1. Streamer Mode 1 Hz sync stays light when window is open, while still masking new names immediately.
check("streamer_sync_1hz", function()
    ns.setFeature(db.ui, "streamer", true)
    G.openView("roster")
    G.stSync(true)
    syncWork = measureWork(function() G.vcTick() end)
    syncMs, syncGc = measureMsGC(function() G.vcTick() end, 5)
    -- Mutate roster in place and verify a floating FontString is masked immediately on stSync.
    pe.roster["Freshjoiner Ash"] = {rank = "Recruit", level = 12, class = "Mage", classFile = "MAGE", online = true, zone = "Durotar", display = "Freshjoiner Ash"}
    local floatFrame = pe.CreateFrame("Frame", nil, env.UIParent)
    local label = floatFrame:CreateFontString(nil, "OVERLAY")
    label:SetText("Freshjoiner Ash arrived")
    floatFrame:Show()
    G.stSync(true)
    local after = label:GetText()
    floatFrame:Hide()
    pe.roster["Freshjoiner Ash"] = nil
    G.stSync(true)
    assert(not after:find("Freshjoiner", 1, true), "new roster member leaked unmasked: " .. tostring(after))
    assert(syncWork <= 120 and syncGc <= 60,
        string.format("1Hz stSync too heavy: work=%dk, wall=%.2f ms/s, gc=%.1f KB/s", syncWork, syncMs, syncGc))
    return string.format("work=%dk, wall=%.2f ms/s, gc=%.1f KB/s", syncWork, syncMs, syncGc)
end)

-- 2. Streamer Mode 4 Hz pulse caches masked FontStrings and stays light on a 500-member Roster.
check("streamer_pulse_4hz", function()
    ns.setFeature(db.ui, "streamer", true)
    G.openView("roster")
    G.stSync(true)
    local pulseFn = G.stPulseFrame and G.stPulseFrame:GetScript("OnUpdate")
    assert(type(pulseFn) == "function", "stPulseFrame OnUpdate missing")
    pulseFn(G.stPulseFrame, 0.25) -- warmup
    local w1 = measureWork(function() pulseFn(G.stPulseFrame, 0.25) end)
    local ms1, gc1 = measureMsGC(function() pulseFn(G.stPulseFrame, 0.25) end, 8)
    local pw, pm, pg = w1 * 4, ms1 * 4, gc1 * 4
    -- Verify newly created unmasked FontString is masked on the next 0.25s pulse even with window closed.
    env.UDLBlackLedgerFrame:Hide()
    local popup = pe.CreateFrame("Frame", nil, env.UIParent)
    local txt = popup:CreateFontString(nil, "OVERLAY")
    txt:SetText("Vigil spotted")
    popup:Show()
    pulseFn(G.stPulseFrame, 0.25)
    local masked = txt:GetText()
    popup:Hide()
    env.UDLBlackLedgerFrame:Show()
    io.write(string.format("  [STREAMER 500-ROSTER COMBINED/SEC] stSync(1Hz)=%.2f ms / %.1f KB (%dk) + stPulse(4Hz)=%.2f ms / %.1f KB (%dk) => TOTAL=%.2f ms/s, %.1f KB/s (%dk insns/s)\n",
        syncMs, syncGc, syncWork, pm, pg, pw, syncMs + pm, syncGc + pg, syncWork + pw))
    io.flush()
    ns.setFeature(db.ui, "streamer", false)
    G.stSync(true)
    assert(not masked:find("Vigil", 1, true), "closed-window floating label leaked: " .. tostring(masked))
    assert(pw <= 200 and pg <= 60,
        string.format("4Hz stPulseFrame too heavy: per-sec work=%dk, wall=%.2f ms/s, gc=%.1f KB/s", pw, pm, pg))
    return string.format("per-sec work=%dk, wall=%.2f ms/s, gc=%.1f KB/s", pw, pm, pg)
end)

-- 3. Nearby enemy scoring scales in O(N log N) and matches brute-force counts and order bit-for-bit.
check("intel_nearby_scaling_and_exactness", function()
    local now = env.time()
    G.nearby = {}
    local raw = {}
    for i = 1, 250 do
        local name = string.format("CrowdFoe%03d", i)
        local seenAt = now - ((i * 7) % 55)
        ns.noteEnemy(G.nearby, {name = name, class = (i % 2 == 0) and "ROGUE" or "MAGE", level = 55 + (i % 6), guild = "Alliance", source = "nameplate"}, seenAt)
        raw[#raw + 1] = {name = name, lastSeen = seenAt}
    end
    -- Brute-force reference for exact e.together counts
    local refTogether = {}
    for _, a in ipairs(raw) do
        local t = 0
        for _, b in ipairs(raw) do
            if a ~= b and math.abs(a.lastSeen - b.lastSeen) <= ns.INTEL_TOGETHER then t = t + 1 end
        end
        refTogether[a.name] = t
    end
    local w250 = measureWork(function() ns.intelNearby(G.nearby, db, now, 60) end)
    local ms250, gc250 = measureMsGC(function() ns.intelNearby(G.nearby, db, now, 60) end, 5)
    local out = ns.intelNearby(G.nearby, db, now, 60)
    assert(#out == 250, "expected 250 nearby entries, got " .. #out)
    for i, e in ipairs(out) do
        assert(e.together == refTogether[e.name],
            string.format("together mismatch for %s: got %s expected %s", e.name, tostring(e.together), tostring(refTogether[e.name])))
        if i > 1 then
            local prev = out[i - 1]
            assert(prev.score > e.score or (prev.score == e.score and prev.name < e.name), "sort order mismatch at " .. i)
        end
    end
    G.nearby = {}
    assert(w250 <= 250, string.format("intelNearby(250) too slow: work=%dk, wall=%.2f ms", w250, ms250))
    return string.format("work=%dk, wall=%.2f ms, gc=%.1f KB (exact match on all 250)", w250, ms250, gc250)
end)

-- 4. Broadcast dedupe cache ignores invalid frames and stays capped within 1h TTL via CHAT_MSG_ADDON -> ns.receive.
check("courier_heard_cap", function()
    courier.heard = {}
    -- Flood 1500 invalid/empty B: frames via real CHAT_MSG_ADDON path
    for i = 1, 1500 do
        local who = string.format("Member%03d-Forever", (i % 50) * 2 + 1)
        c.event("CHAT_MSG_ADDON", ns.PREFIX, string.format('B:%08x:1:1:{}', 0x60000 + i), "GUILD", who)
    end
    courier.pump()
    local afterInvalid = countEntries(courier.heard)
    -- Also verify valid broadcasts dedupe and cap after pump
    local now = env.time()
    for i = 1, 1200 do
        local who = string.format("Member%03d-Forever", (i % 50) * 2 + 1)
        local short = string.format("Member%03d", (i % 50) * 2 + 1)
        local msg = string.format('B:%08x:1:1:{"schema":"udl.sights","version":1,"by":"%s","at":%d,"g":[],"z":["Durotar"],"e":["Foe%d|60|1|0|1|1411|500|500|5"]}',
            0x70000 + i, short, now, i)
        c.event("CHAT_MSG_ADDON", ns.PREFIX, msg, "GUILD", who)
    end
    courier.pump()
    local afterValid = countEntries(courier.heard)
    courier.heard = {}
    assert(afterInvalid == 0, "invalid B: frames polluted courier.heard: " .. afterInvalid)
    assert(afterValid > 0 and afterValid <= 1000, "valid courier.heard out of bounds: " .. afterValid)
    return string.format("afterInvalid=%d, afterValid=%d (<=1000)", afterInvalid, afterValid)
end)

-- 5. Unseen-badge cache drops obsolete IDs and survives reload.
check("ui_seen_pruned", function()
    db.ui.seen = {}
    local origB = db.bounties
    for round = 1, 5 do
        db.bounties = {}
        for i = 1, 50 do
            local id = string.format("ob_%d_%d", round, i)
            db.bounties[id] = {id = id, status = "Open", target = "Foe", gold = 1, placer = "Rumor", placedAt = "2026-12-01", expiresOn = "2099-01-01"}
        end
        G.markSeen("bounties")
    end
    db.bounties = {keep1 = {id = "keep1", status = "Open", target = "Foe", gold = 1, placer = "Rumor", placedAt = "2026-12-01", expiresOn = "2099-01-01"}}
    G.markSeen("bounties")
    local nKeep = countEntries(db.ui.seen.bounties)
    local packed = ns.packRecords(db)
    local reloaded = ns.mendSaved(ns.unpackRecords(packed))
    local nReload = countEntries(reloaded.ui and reloaded.ui.seen and reloaded.ui.seen.bounties)
    db.bounties = {}
    G.markSeen("bounties")
    local nEmpty = countEntries(db.ui.seen.bounties)
    db.bounties = origB
    db.ui.seen = {}
    assert(nKeep == 1 and nReload == 1 and nEmpty == 0,
        string.format("db.ui.seen.bounties leaked obsolete IDs: keep=%d reload=%d empty=%d", nKeep, nReload, nEmpty))
    return string.format("keep=%d, reload=%d, empty=%d", nKeep, nReload, nEmpty)
end)

-- 6. Personal enemy sightings respect SIGHT_MAX without waiting for incoming guild broadcasts.
check("sight_mine_cap", function()
    local now = env.time()
    db.sights = {}
    for i = 1, 500 do
        ns.sightMine(db, "Rumor", {name = string.format("MineFoe%03d", i), level = 60, classFile = "MAGE"},
            {zone = "Hillsbrad Foothills", mapID = 1424, x = 0.5, y = 0.5}, now + math.floor(i / 50))
    end
    local n = countEntries(db.sights)
    local newest = db.sights["minefoe500"]
    db.sights = {}
    assert(n <= ns.SIGHT_MAX, string.format("db.sights exceeded SIGHT_MAX: %d > %d", n, ns.SIGHT_MAX))
    assert(newest ~= nil, "newest sighting was dropped during prune")
    return string.format("count=%d (limit %d)", n, ns.SIGHT_MAX)
end)

-- 7. Alert cooldown map prunes expired subject keys while preserving active long cooldowns.
check("alert_last_pruned", function()
    local now = env.time()
    G.alertLast = {}
    local origCd = db.ui.alerts and db.ui.alerts.pvpguide and db.ui.alerts.pvpguide.cd
    db.ui.alerts = db.ui.alerts or {}
    db.ui.alerts.pvpguide = {on = true, cd = 3600}
    -- Fire one long-cooldown alert and 600 short-cooldown enemy alerts
    assert(ns.alertGate(db.ui, "pvpguide", now, 12, G.alertLast, "once") ~= nil, "long alert should fire once")
    for i = 1, 600 do
        ns.alertGate(db.ui, "enemyseen", now, 12, G.alertLast, "Foe" .. i)
    end
    -- Advance +600s: enemyseen entries are expired, pvpguide (3600s) is still active
    ns.alertGate(db.ui, "enemyseen", now + 600, 12, G.alertLast, "FreshFoe")
    local n = countEntries(G.alertLast)
    local longBlocked, why = ns.alertGate(db.ui, "pvpguide", now + 600, 12, G.alertLast, "once")
    G.alertLast = {}
    if origCd ~= nil then db.ui.alerts.pvpguide.cd = origCd else db.ui.alerts.pvpguide = nil end
    assert(n <= 50, string.format("G.alertLast retained %d expired subject keys", n))
    assert(longBlocked == nil and why == "cooldown", "active long cooldown was pruned early: " .. tostring(why))
    return string.format("count after expiry=%d, active 3600s cooldown preserved", n)
end)

io.write(string.format("\n=== checks: %d passed, %d failed ===\n", passed, failed))
if failed > 0 then os.exit(1) end
end)

if _total_failures > 0 then
    error("Streamer speed, nearby scaling, and cache bounds audit: " .. _total_failures .. " section(s) failed")
end
print("Streamer speed, nearby scaling, and cache bounds audit: all sections passed.")
