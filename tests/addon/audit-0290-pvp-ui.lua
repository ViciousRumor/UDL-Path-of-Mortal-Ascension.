-- Regression suite for PvP trackers, slash notes, War Room, Guild Map, links, and waypoints (0.290.0).
-- Run from repository root: lua5.1 tests/addon/audit-0290-pvp-ui.lua
-- Synthetic guild data only.

local h = assert(io.open("tests/addon/panel.lua", "rb"), "run from repository root")
local src = h:read("*a"):gsub("\r\n", "\n")
h:close()
local cut = assert(src:find("local vigil, morth, rumor = newClient", 1, true), "panel client factory missing")
local newClient = assert(loadstring(src:sub(1, cut - 1) .. "return newClient"))()

local passed, failed = 0, {}
local function check(cond, msg)
    if not cond then error(msg or "check failed", 2) end
end
local function test(name, fn)
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
        io.write(string.format("[PASS] %s\n", name))
    else
        failed[#failed + 1] = {name = name, err = tostring(err)}
        io.write(string.format("[FAIL] %s -> %s\n", name, tostring(err)))
    end
    io.flush()
end

local function setupClient(name, rankName, now)
    local c = newClient(name or "Morth", rankName or "Officer")
    local env, ns, pe, G = c.env, c.ns, c.ns.panelEnv, c.ns.panel
    local t = now or 1765500000
    env.time = function() return t end
    env.GetServerTime = function() return t end
    env.GetTime = function() return t end
    pe.time = env.time
    pe.GetTime = env.GetTime
    pe.roster[name or "Morth"] = {
        name = name or "Morth", rank = rankName or "Officer",
        level = 60, class = "Warrior", classFile = "WARRIOR", online = true, zone = "Orgrimmar",
    }
    pe.roster.Alice = {name = "Alice", rank = "Squire", level = 60, class = "Priest", classFile = "PRIEST", online = true, zone = "Orgrimmar"}
    pe.roster.Bob = {name = "Bob", rank = "Squire", level = 60, class = "Mage", classFile = "MAGE", online = true, zone = "Orgrimmar"}
    return c, env, ns, pe, G, pe.db, function(dt) t = t + (dt or 0); return t end
end

-- 1. Updating an enemy note with realm dash and spaces replaces text instead of deleting.
test("enemy_note_update_with_realm_and_spaces", function()
    local c, env, ns, pe, G, db = setupClient("Morth", "Officer")
    G.slash.note("Krag-Forever East road")
    check(ns.enemyNote(db, "Krag") == "East road", "initial note should be saved")
    G.slash.note("Krag-Forever West road")
    check(ns.enemyNote(db, "Krag") == "West road", "updating note with realm dash must save West road, got " .. tostring(ns.enemyNote(db, "Krag")))
    G.slash.note("Krag-Forever")
    check(ns.enemyNote(db, "Krag") == nil, "bare Name-Realm should remove existing note")
end)

-- 2. An unpaid repeat kill in a multi-HK batch does not suppress subsequent kills.
test("unpaid_repeat_kill_does_not_suppress_batch_hk", function()
    local c, env, ns, pe, G, db = setupClient("Morth", "Officer")
    local s = ns.souls(db)
    db.ui.soulsOff = false
    local now = G.serverNow()
    for _ = 1, ns.SOUL_SAME do
        assert(ns.soulTimes(s, "foe|Flint", ns.SOUL_SAME, now))
    end
    local heldBefore = s.held
    env.game.target = "Flint"
    env.game.targetDead = true
    env.UnitIsPlayer = function(u) return u == "target" end
    env.UnitIsEnemy = function(_, u) return u == "target" end
    env.UnitIsDeadOrGhost = function(u) return u == "target" end
    env.UnitName = function(u) if u == "target" then return "Flint" end return "Morth" end

    G.onHonorKillGained(2)
    check(s.held > heldBefore, "second HK in batch must still award Souls, heldBefore=" .. heldBefore .. " heldAfter=" .. s.held)
    check(s.recent[1] and s.recent[1].enemy == nil and (s.recent[1].gain or 0) > 0, "second HK must record positive Soul gain")
    check(ns.soulsShut == nil, "ns.soulsShut must be cleared after HK handling")
end)

-- 3. Bloodrush remaining time and kill climb reject negative elapsed / PC clock jump.
test("bloodrush_guards_negative_elapsed_and_clock_jump", function()
    local pcClock = 1765503600
    local srvClock = 1765500000
    local c = newClient("Morth", "Officer")
    local env, ns, pe, G, db = c.env, c.ns, c.ns.panelEnv, c.ns.panel, c.ns.panelEnv.db
    env.time = function() return pcClock end
    env.GetServerTime = function() return srvClock end
    pe.time = env.time
    db.ui.soulsOff = false
    local s = ns.souls(db)

    -- Kill 1 when PC clock is 1 hour ahead of server clock: Bloodrush must record server time.
    G.soulKill("Oak")
    check(s.rush.last == srvClock, "Bloodrush timestamp should use server time, got " .. tostring(s.rush.last))

    -- Simulate a stored future timestamp (now - r.last < 0): tracker must not show inflated seconds.
    s.rush = {n = 1, last = srvClock + 3000}
    G.setTracker("souls", true)
    G.drawTracker("souls")
    local tf = G.trackerFrames.souls
    local shownText = {}
    for _, fs in ipairs(tf and tf.lines or {}) do
        if fs:IsShown() then shownText[#shownText + 1] = tostring(fs:GetText() or "") end
    end
    local joined = table.concat(shownText, "\n")
    check(not joined:find("Bloodrush:", 1, true), "negative elapsed Bloodrush must not show in tracker: " .. joined)

    -- A new kill when stored r.last is in the future must reset Bloodrush to 1, not climb to Double.
    srvClock = srvClock + 600
    pcClock = srvClock
    G.soulKill("Pine")
    check(s.rush.n == 1, "kill after future rush timestamp must start at n=1, got " .. tostring(s.rush.n))
end)

-- 4. War tracker skips untagged battleground kills when battleground war credit is off.
test("war_tracker_skips_excluded_bg_tag", function()
    local c, env, ns, pe, G, db = setupClient("Morth", "Officer")
    ns.setFeature(db.ui, "wars", true)
    ns.pvePart(db, "set").warbg = {v = 0}
    local now = G.serverNow()
    local wj = ns.buildWarDeclare("Morth", "Red Hall", "Border clash", "kills", 10, now + 7 * 86400, now)
    local kind, id = ns.receiveWarRecord(db, wj, ns.decode(wj), "Morth", "Morth", pe.roster, true, now)
    check(kind == "war-sealed", "expected war-sealed, got " .. tostring(id))
    local w = ns.activeWars(db)[1]
    check(w ~= nil, "expected active war")

    local gw = ns.guildWar(db)
    gw.enemies = gw.enemies or {}
    gw.enemies.Cedar = {lastKillAt = now, lastKillBy = "Morth", lastKillNoGuild = true, lastKillBg = true, guild = ""}
    G.untagged = {{enemy = "Cedar", zone = "Warsong Gulch", at = env.time()}}

    G.setTracker("war", true)
    G.drawTracker("war")
    local tf = G.trackerFrames.war
    check(tf and tf:IsShown(), "war tracker should be shown")
    for _, fs in ipairs(tf.lines or {}) do
        if fs:IsShown() then
            check(not tostring(fs:GetText() or ""):find("Tag Cedar", 1, true), "excluded BG kill must not appear on War tracker")
        end
    end

    -- Even if onLine is invoked directly for an excluded BG tag, it must not count toward war.
    local def = G.TRACKER_BY and G.TRACKER_BY.war
    check(def and def.onLine, "war tracker definition missing")
    def.onLine("tag|Cedar|Red Hall")
    check(w.us.total == 0, "excluded BG tag must not increment war score, got " .. tostring(w.us.total))
end)

-- 5. War Room bounties panel excludes expired bounties.
test("war_room_excludes_expired_bounties", function()
    local c, env, ns, pe, G, db = setupClient("Morth", "Inner Council")
    local bj = ns.buildBounty({placer = "Morth", target = "AvisFoe", gold = 12, clock = G.serverNow(), reason = "test", days = 1, today = "2027-01-15"})
    local k = ns.receiveBounty(db, bj, ns.decode(bj), "Morth", "Morth", pe.roster)
    check(k == "bounty", "expected bounty saved")
    -- Advance server date past expiresOn (2027-01-16)
    env.C_DateAndTime = {GetCurrentCalendarTime = function() return {year = 2027, month = 1, monthDay = 17, hour = 12, minute = 0} end}
    local p = ns.WAR_PANEL_BY and ns.WAR_PANEL_BY.bounties
    check(p ~= nil, "bounties warPanel missing")
    local ctx = {db = db, now = G.serverNow(), me = "Morth", today = "2027-01-17"}
    local lines = p.lines(ctx)
    local rows = p.rows(ctx)
    check(lines[1] == "No open bounties.", "War Room bounties lines must exclude expired bounty, got " .. tostring(lines[1]))
    check(rows[1] == "No open bounties.", "War Room bounties rows must exclude expired bounty, got " .. tostring(rows[1]))
end)

-- 6. Premade invite respects One at a time and skips members already in group.
test("premade_invite_respects_invite_one_and_group", function()
    local c, env, ns, pe, G, db = setupClient("Morth", "Officer")
    ns.setFeature(db.ui, "premades", true)
    db.ui.inviteOne = true
    local invited = {}
    env.InviteUnit = function(who) invited[#invited + 1] = who end
    env.C_PartyInfo = {InviteUnit = function(who) invited[#invited + 1] = who end}
    G.wowTarget = function(rk) return rk end

    local now = G.serverNow()
    local j = ns.buildPremade("post", "Morth", {id = "Morth-1", bg = "Warsong Gulch", start = now + 300}, now)
    ns.receivePremade(db, j, ns.decode(j), "Morth", pe.roster, now)
    for _, mate in ipairs({"Alice", "Bob"}) do
        local jm = ns.buildPremade("join", mate, {id = "Morth-1"}, now + 1)
        ns.receivePremade(db, jm, ns.decode(jm), mate, pe.roster, now + 1)
    end

    local msg1 = G.premadeInvite()
    check(#invited == 1, "inviteOne must send only 1 invite per click, got " .. #invited .. " (" .. tostring(msg1) .. ")")
    local firstInvited = invited[1]
    local secondExpected = firstInvited == "Alice" and "Bob" or "Alice"

    -- Put firstInvited into the group, advance throttle past 0.4s, and invite again.
    local origGroup = G.groupGuildmates
    G.groupGuildmates = function() return {firstInvited} end
    G.premadeInvAt["Morth-1"] = G.pickNow() - 1
    invited = {}
    local msg2 = G.premadeInvite()
    G.groupGuildmates = origGroup
    check(#invited == 1 and invited[1] == secondExpected, "second click must skip grouped member and invite " .. secondExpected .. ", got " .. tostring(invited[1]) .. " (" .. tostring(msg2) .. ")")
end)

-- 7. Daily thank uses local day window (Decide 235) instead of UTC day.
test("daily_thank_uses_local_day_window", function()
    -- Fix local timezone to UTC-6 via a date shim.
    local c = newClient("Morth", "Officer")
    local env, ns, pe, G, db = c.env, c.ns, c.ns.panelEnv, c.ns.panel, c.ns.panelEnv.db
    local origDate = env.date
    local function utc6Date(fmt, t)
        t = t or env.time()
        if fmt == "*t" then return origDate("!*t", t - 6 * 3600) end
        if fmt == "!*t" then return origDate("!*t", t) end
        if type(fmt) == "string" and fmt:sub(1, 1) == "!" then return origDate(fmt, t) end
        return origDate("!" .. tostring(fmt or "%c"), t - 6 * 3600)
    end
    env.date = utc6Date
    pe.date = utc6Date
    G.offsetKept = nil

    -- 2027-02-05 05:59:00 UTC == 2027-02-04 23:59:00 local (UTC-6)
    local t1 = os.time({year = 2027, month = 2, day = 5, hour = 5, min = 59, sec = 0})
    -- Compute exact UTC epoch matching 2027-02-05 05:59:00 UTC using origDate("!*t"):
    local ref = origDate("!*t", t1)
    local shift = (ref.hour - 5) * 3600 + (ref.min - 59) * 60 + ref.sec
    local utcEpoch = t1 - shift
    -- Verify our epoch is 2027-02-05 05:59 UTC and 2027-02-04 23:59 local:
    check(origDate("!%Y-%m-%d %H:%M", utcEpoch) == "2027-02-05 05:59", "UTC epoch setup check")
    check(utc6Date("%Y-%m-%d %H:%M", utcEpoch) == "2027-02-04 23:59", "local UTC-6 setup check")

    local now = utcEpoch - 12 * 3600
    env.time = function() return now end
    pe.time = env.time
    pe.startObserver()
    ns.dailyDay(db, now)
    now = utcEpoch
    G.offsetKept = nil
    pe.roster.Alice = {name = "Alice", rank = "Squire", online = true}

    G.thankWho:SetText("Alice")
    G.thankWhy:SetText("Good run")
    G.thankButton.scripts.OnClick(G.thankButton)
    check(tostring(pe.status:GetText()):find("on their way to Alice", 1, true) ~= nil, "first thank must succeed, got: " .. tostring(pe.status:GetText()))

    -- Advance 2 minutes to 2027-02-05 00:01 local (still 2027-02-05 06:01 UTC, same UTC day!)
    now = utcEpoch + 120
    G.offsetKept = nil
    G.thankWho:SetText("Alice")
    G.thankWhy:SetText("New day")
    G.thankButton.scripts.OnClick(G.thankButton)
    check(tostring(pe.status:GetText()):find("on their way to Alice", 1, true) ~= nil, "thanking Alice after local midnight must succeed, got: " .. tostring(pe.status:GetText()))

    -- Thanking Alice again on the same local day must fail.
    now = utcEpoch + 180
    G.thankWho:SetText("Alice")
    G.thankButton.scripts.OnClick(G.thankButton)
    check(tostring(pe.status:GetText()):find("already thanked", 1, true) ~= nil, "thanking Alice twice in the same local day must be blocked, got: " .. tostring(pe.status:GetText()))
end)

-- 8. Enemy tracking never stacks multiple TomTom pins when RemoveWaypoint is unavailable and clears all pins when available.
test("tomtom_tracking_no_stacked_pins_without_remove", function()
    local c, env, ns, pe, G, db = setupClient("Morth", "Officer")
    local origTomTom, origGlobTomTom = env.TomTom, _G.TomTom
    local added, removed = 0, 0
    local ok, err = pcall(function()
        env.TomTom = {AddWaypoint = function() added = added + 1; return "pin" .. added end}
        _G.TomTom = env.TomTom
        local res1 = G.trackPlace({name = "Foe", mapID = 1413, x = 0.5, y = 0.5}, true)
        local res2 = G.trackPlace({name = "Foe", mapID = 1413, x = 0.6, y = 0.6}, false)
        check(res1 == "tomtom" and added == 1, "must not stack multiple unremovable TomTom pins when RemoveWaypoint is missing, got added=" .. tostring(added) .. " res2=" .. tostring(res2))
        env.TomTom.RemoveWaypoint = function() removed = removed + 1 end
        local res3 = G.trackPlace({name = "Foe", mapID = 1413, x = 0.7, y = 0.7}, false)
        check(res3 == "tomtom" and added == 2 and removed >= 1, "replaces TomTom pin cleanly when RemoveWaypoint exists")
        G.trackUnpin()
        check(removed >= 2, "trackUnpin removes TomTom pin")
    end)
    env.TomTom, _G.TomTom = origTomTom, origGlobTomTom
    if not ok then error(err, 0) end
end)

-- 9. Away summary counts open unexpired unclaimed bounties placed since departure.
test("away_summary_counts_open_bounties_only", function()
    local c, env, ns, pe, G, db = setupClient("Morth", "Inner Council")
    local now = env.time()
    G.spAwaySince = now - ns.SPLASH_AWAY - 600
    local today = G.today()
    local yest = ns.shiftDay(today, -1)

    local bOpen = ns.buildBounty({placer = "Morth", target = "OpenFoe", gold = 10, clock = now - 60, reason = "r1", days = 7, today = today})
    check(ns.receiveBounty(db, bOpen, ns.decode(bOpen), "Morth", "Morth", pe.roster) == "bounty", "expected open bounty saved")

    local bExpired = ns.buildBounty({placer = "Morth", target = "OldFoe", gold = 10, clock = now - 50, reason = "r2", days = 1, today = yest})
    local expRec = ns.decode(bExpired)
    expRec.expiresOn = yest
    db.bounties[expRec.id] = expRec

    local bClaimed = ns.buildBounty({placer = "Morth", target = "DeadFoe", gold = 10, clock = now - 40, reason = "r3", days = 7, today = today})
    local clmRec = ns.decode(bClaimed)
    clmRec.claim = {hunter = "Morth", at = ns.timestamp(now - 20)}
    db.bounties[clmRec.id] = clmRec

    local away = G.SP_READ.away()
    check(away and away.bounties == 1, "away summary should count 1 open bounty, got " .. tostring(away and away.bounties))
end)

-- 10. Guild Map heading and member list exclude Call to Arms markers.
test("guild_map_excludes_call_markers", function()
    local c, env, ns, pe, G, db = setupClient("Morth", "Officer")
    G.gm.setMember("Alice", {mapID = 1413, x = 0.5, y = 0.5, class = "PRIEST", level = 60})
    G.gm.setMember("Call: Morth", {mapID = 1413, x = 0.4, y = 0.4, class = "UDL_CALL", level = 0})
    G.refreshGuildMap()
    local heading = tostring(G.mapHeading:GetText() or "")
    check(heading:find("1 member sharing", 1, true) ~= nil, "heading must count 1 member, got: " .. heading)
    local rows = G.mapMembers()
    check(#rows == 1 and rows[1].name == "Alice", "mapMembers must exclude UDL_CALL marker, got count=" .. #rows)
end)

-- 11. Waypoint checks CanSetUserWaypointOnMap and Grounds tracker never falls through to Call to Arms.
test("waypoint_can_set_check_and_grounds_no_fallthrough", function()
    local c, env, ns, pe, G, db = setupClient("Morth", "Officer")
    local origTomTom, origGlobTomTom = env.TomTom, _G.TomTom
    env.TomTom, _G.TomTom = nil, nil
    local origCMap = env.C_Map
    local origUiMapPoint = env.UiMapPoint
    env.UiMapPoint = {CreateFromCoordinates = function(m, x, y) return {uiMapID = m, position = {x = x, y = y}} end}
    env.C_Map = {
        CanSetUserWaypointOnMap = function() return false end,
        SetUserWaypoint = function() return nil end,
    }
    local wp = G.waypointTo({name = "North Road", mapID = 1413, x = 0.5, y = 0.5})
    env.TomTom, _G.TomTom, env.C_Map, env.UiMapPoint = origTomTom, origGlobTomTom, origCMap, origUiMapPoint
    check(wp == nil, "G.waypointTo must return nil when CanSetUserWaypointOnMap is false, got " .. tostring(wp))

    local calls = 0
    local origRdClick, origCall = G.rdClick, G.callToArms
    G.rdClick = function() return false end
    G.callToArms = function() calls = calls + 1; return "Called" end
    local def = G.TRACKER_BY and G.TRACKER_BY.grounds
    check(def and def.onLine, "grounds tracker definition missing")
    def.onLine("road:1@Hillsbrad Foothills")
    G.rdClick, G.callToArms = origRdClick, origCall
    check(calls == 0, "clicking a road line must never fall through to G.callToArms, calls=" .. calls)
end)

-- 12. /bl link skips closed bounties and distinguishes printed links from opened chat box.
test("link_skips_closed_bounties_and_reports_print_when_chat_closed", function()
    local c, env, ns, pe, G, db = setupClient("Morth", "Inner Council")
    ns.setFeature(db.ui, "chatlinks", true)
    local today = G.today()
    local yest = ns.shiftDay(today, -1)

    local bw = ns.buildBounty({placer = "Morth", target = "Fraggle", gold = 10, clock = G.serverNow() - 30, reason = "r1", days = 7, today = today, status = "Withdrawn"})
    ns.receiveBounty(db, bw, ns.decode(bw), "Morth", "Morth", pe.roster)
    local be = ns.buildBounty({placer = "Morth", target = "Fraggle", gold = 10, clock = G.serverNow() - 20, reason = "r2", days = 1, today = yest})
    local expRec = ns.decode(be)
    expRec.expiresOn = yest
    db.bounties[expRec.id] = expRec

    local okClosed = pcall(G.linkMake, "bounty", "Fraggle")
    check(not okClosed, "linkMake must reject closed/expired-only bounties")

    local bo = ns.buildBounty({placer = "Morth", target = "Fraggle", gold = 15, clock = G.serverNow() - 10, reason = "r3", days = 7, today = today})
    ns.receiveBounty(db, bo, ns.decode(bo), "Morth", "Morth", pe.roster)

    local origUtil, origOpen, origActive = env.ChatFrameUtil, env.ChatFrame_OpenChat, env.ChatEdit_GetActiveWindow
    env.ChatFrameUtil, env.ChatFrame_OpenChat = nil, nil
    local msgPrint = G.linkMake("bounty", "Fraggle")
    check(not msgPrint:find("in your chat box", 1, true), "when openChat fails, reply must not claim chat box opened: " .. tostring(msgPrint))

    env.ChatFrameUtil = {OpenChat = function() end}
    env.ChatEdit_GetActiveWindow = function() return nil end
    check(G.openChat("test") == false, "openChat must return false when no edit box becomes active")
    env.ChatEdit_GetActiveWindow = function() return {} end
    check(G.openChat("test") == true, "openChat must return true when an edit box is active")
    env.ChatFrameUtil, env.ChatFrame_OpenChat, env.ChatEdit_GetActiveWindow = origUtil, origOpen, origActive
end)

io.write(string.format("\naudit-0290-pvp-ui: %d passed, %d failed\n", passed, #failed))
if #failed > 0 then os.exit(1) end
