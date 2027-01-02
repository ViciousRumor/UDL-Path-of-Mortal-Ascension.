-- Regression tests for core PvP modules (Bounty, Wars, Sacrifice, WarRecord,
-- WarRoom, Warbands, Battle, Strike, Season, Premade, Duels, Match).
-- Run with C:\Lua51\lua5.1.exe from repository root.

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
        io.write(string.format("%-62s PASS\n", name))
    else
        failures[#failures + 1] = name .. ": " .. tostring(err)
        io.write(string.format("%-62s FAIL: %s\n", name, tostring(err)))
    end
end

runCheck("quick_bounties_same_second_unique_and_wire_valid", function()
    local c = newClient("Rumor")
    local ns, pe = c.ns, c.ns.panelEnv
    local db, roster = {}, pe.roster
    local T0 = 1800000000
    local today = os.date("!%Y-%m-%d", T0)

    local j1 = ns.buildBounty({placer = "Rumor", target = "Brook", gold = 5, reason = "", days = 7, today = today, clock = T0})
    local j2 = ns.buildBounty({placer = "Rumor", target = "Crow", gold = 5, reason = "", days = 7, today = today, clock = T0})
    local r1, r2 = ns.decode(j1), ns.decode(j2)

    check(type(r1.id) == "string" and #r1.id <= 120, "first bounty id valid for wire format")
    check(type(r2.id) == "string" and #r2.id <= 120, "second bounty id valid for wire format")
    check(r1.id ~= r2.id, "two bounties placed in the same second must have distinct ids")

    -- Verify exact wire invariants expected by older 0.289.0 receivers.
    for _, r in ipairs({r1, r2}) do
        check(r.placedAt:find("^%d%d%d%d%-%d%d%-%d%dT%d%d:%d%d:%d%d") ~= nil, "placedAt matches ISO prefix")
        check(r.updatedAt:find("^%d%d%d%d%-%d%d%-%d%dT%d%d:%d%d:%d%d") ~= nil, "updatedAt matches ISO prefix")
        check(r.expiresOn:find("^%d%d%d%d%-%d%d%-%d%d$") ~= nil, "expiresOn matches YYYY-MM-DD")
    end

    local k1, id1 = ns.receiveBounty(db, j1, r1, "Rumor", "Vigil", roster, today)
    local k2, id2 = ns.receiveBounty(db, j2, r2, "Rumor", "Vigil", roster, today)
    check(k1 == "bounty" and id1 == r1.id, "first quick bounty received")
    check(k2 == "bounty" and id2 == r2.id, "second quick bounty received")
    check(#ns.openBountiesOn(db, "Brook", today) == 1, "first target has 1 open bounty")
    check(#ns.openBountiesOn(db, "Crow", today) == 1, "second target has 1 open bounty")

    -- Closing or claiming the second bounty in the same second still succeeds.
    local closeJ = ns.closeBounty(j2, "Withdrawn", "Rumor", T0)
    local kc = ns.receiveBounty(db, closeJ, ns.decode(closeJ), "Rumor", "Vigil", roster, today)
    check(kc == "bounty" and db.bounties[r2.id].status == "Withdrawn", "same-second withdraw succeeds")

    -- A colliding id with a different target must never overwrite target or close the original bounty.
    local forgedOpen = ns.buildBounty({id = r1.id, placer = "Rumor", target = "Vane", gold = 5, reason = "", days = 7, today = today, clock = T0})
    ns.receiveBounty(db, forgedOpen, ns.decode(forgedOpen), "Rumor", "Vigil", roster, today)
    check(db.bounties[r1.id].target == "Brook", "colliding open bounty must keep original target")
    local forgedClose = ns.closeBounty(forgedOpen, "Withdrawn", "Rumor", T0 + 1)
    local kf = ns.receiveBounty(db, forgedClose, ns.decode(forgedClose), "Rumor", "Vigil", roster, today)
    check(kf == nil and db.bounties[r1.id].status == "Open", "receiveBounty must reject closing a colliding id with a different target")
end)

runCheck("war_ignores_events_at_or_after_deadline", function()
    local c = newClient("Rumor")
    local ns, pe = c.ns, c.ns.panelEnv
    local db, crew = {}, pe.roster
    local T0 = 1800000000
    local ends = T0 + 100

    local wj = ns.buildWarDeclare("Rumor", "Iron Hand", "Border raid", "kills", 10, ends, T0)
    local k = ns.receiveWarRecord(db, wj, ns.decode(wj), "Rumor", "Rumor", crew, true, T0)
    check(k == "war-sealed", "war declared")

    for i = 1, 9 do
        ns.warNoteEvent(db, {kind = "kill", enemy = "Foe" .. i, guild = "Iron Hand", zone = "Ashenvale"}, "Vigil", T0 + i)
    end
    local w = ns.warOn(db, "Iron Hand")
    check(w and w.us.total == 9, "9 pre-deadline kills counted")

    -- Kills at or after w.ends must not count toward war progress.
    ns.warNoteEvent(db, {kind = "kill", enemy = "FoeTen", guild = "Iron Hand", zone = "Ashenvale"}, "Vigil", ends)
    ns.warNoteEvent(db, {kind = "kill", enemy = "FoeEleven", guild = "Iron Hand", zone = "Ashenvale"}, "Vigil", ends + 4)
    check(w.us.total == 9, "kills at or after w.ends must be ignored, got " .. tostring(w.us.total))

    local ended = ns.warTick(db, ends + 30)
    check(#ended == 1 and ended[1].outcome == "Stalemate", "war ends in Stalemate when goal not reached before deadline")

    -- If the 10th kill occurred before w.ends, warTick after w.ends still awards Victory.
    local db2 = {}
    local wj2 = ns.buildWarDeclare("Rumor", "Silver Shield", "Bridge raid", "kills", 10, ends, T0)
    ns.receiveWarRecord(db2, wj2, ns.decode(wj2), "Rumor", "Rumor", crew, true, T0)
    for i = 1, 10 do
        ns.warNoteEvent(db2, {kind = "kill", enemy = "Guard" .. i, guild = "Silver Shield", zone = "Ashenvale"}, "Vigil", T0 + i)
    end
    local ended2 = ns.warTick(db2, ends + 30)
    check(#ended2 == 1 and ended2[1].outcome == "Victory", "war that met goal before deadline still wins")
end)

runCheck("sacrifice_bounty_pending_keeps_sixth_and_respects_cap", function()
    local c = newClient("Rumor")
    local ns = c.ns
    local db = {}
    local T0 = 1800000000

    for i = 1, 6 do
        local b = {id = "B-" .. i, placer = "Morth", gold = 5 + i}
        ns.bountyKill(db, b, "Vane", {}, "honorable kill", T0 + i, "Stranglethorn Vale")
    end
    local h = ns.hunt(db)
    check(#h.pending == 6, "6th open bounty on the same enemy must stay queued, got " .. tostring(#h.pending))

    -- Normal leader/hunt kills must not evict queued bounty claims.
    local oldCatalog = ns.catalog
    ns.catalog = {L1 = {name = "The Fall of Tyrande Whisperwind", activity = "PvP"}}
    for i = 1, 6 do
        local leader = ns.ALLIANCE_LEADERS[((i - 1) % #ns.ALLIANCE_LEADERS) + 1].name
        ns.leaderKill(db, leader, {Morth = "Knight"}, T0 + 10 + i, "Darnassus")
    end
    ns.catalog = oldCatalog
    local bountyCount = 0
    for _, k in ipairs(h.pending) do if k.bounty then bountyCount = bountyCount + 1 end end
    check(bountyCount == 6, "non-bounty pending trim must not drop queued bounty claims")

    -- Sensible anti-DoS cap on bounty entries.
    local dbCap = {}
    for i = 1, 65 do
        ns.bountyKill(dbCap, {id = "BC-" .. i, placer = "Morth", gold = 5}, "Vane", {}, "honorable kill", T0 + i, "Ashenvale")
    end
    check(#ns.hunt(dbCap).pending <= 50, "bounty pending queue enforces anti-DoS cap")
end)

runCheck("lastword_args_refuses_multiword_enemy", function()
    local c = newClient("Vigil")
    local ns = c.ns

    local s1, e1 = ns.lastWordArgs("20 gankor")
    local s2, e2 = ns.lastWordArgs("Gankor")
    local s3, e3 = ns.lastWordArgs("", 15)
    check(s1 == 20 and e1 == "gankor" and s2 == 10 and e2 == "Gankor" and s3 == 15 and e3 == nil,
        "valid single-word and stake arguments still parse")

    local ok1, err1 = pcall(ns.lastWordArgs, "10 Dawn Blade")
    check(not ok1 and tostring(err1):lower():find("first name", 1, true) ~= nil,
        "multi-word enemy with stake must be refused asking for first name only")

    local ok2, err2 = pcall(ns.lastWordArgs, "Dawn Blade")
    check(not ok2 and tostring(err2):lower():find("first name", 1, true) ~= nil,
        "multi-word enemy without stake must be refused asking for first name only")

    local ok3 = pcall(ns.lastWordArgs, "10 20 Dawn")
    check(not ok3, "duplicate stake numbers must be refused")
end)

runCheck("war_tag_respects_bg_setting_and_saved_kill_zone", function()
    local c = newClient("Rumor")
    local ns, pe = c.ns, c.ns.panelEnv
    local db, crew = {}, pe.roster
    local T0 = 1800000000

    local wj = ns.buildWarDeclare("Rumor", "Tag Guild", "Ambush", "kills", 10, T0 + 86400, T0)
    ns.receiveWarRecord(db, wj, ns.decode(wj), "Rumor", "Rumor", crew, true, T0)

    -- Kill happens in Arathi Highlands with no guild shown, then player moves to Hillsbrad Foothills before tagging.
    ns.noteWarEvent(db, {kind = "kill", enemy = "FoeCherry", guild = "", zone = "Arathi Highlands", at = ns.timestamp(T0 + 5)}, "Morth", T0 + 5)
    local tagJ = ns.buildWarTag("Morth", "FoeCherry", "Tag Guild", "Hillsbrad Foothills", T0 + 10)
    local kind, hits = ns.receiveWarTag(db, ns.decode(tagJ), "Morth", crew, T0 + 10)
    local w = ns.warOn(db, "Tag Guild")
    check(kind == "war-tag" and #hits == 1, "open-world tag counts")
    check(w.us.zones["Arathi Highlands"] == 1 and w.us.zones["Hillsbrad Foothills"] == nil,
        "tagged kill must credit saved kill zone instead of later zone")

    -- Battleground kill remains excluded when warbg is off.
    ns.noteWarEvent(db, {kind = "kill", enemy = "BgFoe", guild = "", zone = "Warsong Gulch", bg = 1, at = ns.timestamp(T0 + 15)}, "Morth", T0 + 15)
    local bgTagJ = ns.buildWarTag("Morth", "BgFoe", "Tag Guild", "Warsong Gulch", T0 + 16)
    local bgKind, bgHits = ns.receiveWarTag(db, ns.decode(bgTagJ), "Morth", crew, T0 + 16)
    check(bgKind == "war-tag" and #bgHits == 0 and w.us.total == 1,
        "battleground tag must not increment war score when warbg is off")
end)

runCheck("war_record_all_time_totals_grow_past_caps_and_migrate", function()
    local c = newClient("Rumor")
    local ns = c.ns
    local T0 = 1800000000

    -- Migration from pre-existing saved arrays without double counting.
    local legacyDb = {war = {kills = {}, deaths = {}, enemies = {}, streak = 0, bestStreak = 0, recaps = {}}}
    for i = 1, 150 do
        legacyDb.war.kills[i] = {at = T0 + i, enemy = "OldFoe", class = "ROGUE", zone = "Tanaris"}
    end
    for i = 1, 50 do
        legacyDb.war.deaths[i] = {at = T0 + i, killer = "OldFoe", class = "ROGUE", zone = "Tanaris", pvp = true}
    end
    local mig = ns.warTotals(legacyDb, 0)
    check(mig.kills == 150 and mig.deaths == 50 and mig.pvpDeaths == 50,
        "migrated totals match existing arrays without double counting")
    ns.warKill(legacyDb, T0 + 200, "NewFoe", "MAGE", "Tanaris", "Foes")
    check(ns.warTotals(legacyDb, 0).kills == 151, "migrated totals continue growing on new kills")

    -- Fresh db growing past 300 kills and 200 deaths while keeping arrays capped.
    local db = {}
    for i = 1, 305 do
        ns.warKill(db, T0 + i, "EnemyFoe", "WARRIOR", "Ashenvale", "Foes")
    end
    for i = 1, 205 do
        ns.warDeath(db, T0 + 500 + i, "EnemyFoe", "WARRIOR", "Ashenvale", true, "Foes")
    end
    local w = ns.warRecord(db)
    check(#w.kills == 300, "kills history stays capped at 300")
    check(#w.deaths == 200, "deaths history stays capped at 200")
    local life = ns.warTotals(db, 0)
    check(life.kills == 305 and life.deaths == 205 and life.pvpDeaths == 205,
        "all-time warTotals grows past 300 kills and 200 deaths")
    local kd = ns.kdStats(db, T0 + 1000)
    check(kd.kills == 305 and kd.deaths == 205,
        "kdStats all-time kills and deaths grow past 300 and 200")
end)

runCheck("wars_rejects_own_guild_fractional_count_and_numeric_blacklist", function()
    local c = newClient("Rumor")
    local ns, pe = c.ns, c.ns.panelEnv
    local db = {}
    local T0 = 1800000000

    check(not pcall(ns.buildWarDeclare, "Rumor", "Undead Lords", "Grievance", "kills", 10, nil, T0),
        "buildWarDeclare rejects own guild")
    check(not pcall(ns.buildWarDeclare, "Rumor", " <undead lords> ", "Grievance", "open", 0, nil, T0),
        "buildWarDeclare rejects own guild case-insensitively")
    check(not pcall(ns.buildWarDeclare, "Rumor", "Silver Hand", "Grievance", "kills", 10.9, nil, T0),
        "buildWarDeclare rejects fractional kill count")

    local badGuild = {schema = "udl.war-declare", version = 1, id = "W-OWN", by = "Rumor", guild = "undead lords",
        grievance = "Test", goal = "open", count = 0, ends = T0 + 86400, declaredAt = T0}
    check(ns.checkWarRecord(db, badGuild, T0) == nil, "checkWarRecord rejects own guild")

    local badCount = {schema = "udl.war-declare", version = 1, id = "W-FRAC", by = "Rumor", guild = "Silver Hand",
        grievance = "Test", goal = "kills", count = 10.9, ends = T0 + 86400, declaredAt = T0}
    check(ns.checkWarRecord(db, badCount, T0) == nil, "checkWarRecord rejects fractional kill count")

    check(not pcall(ns.buildBlacklist, "Rumor", "add", "123", "Bad name", T0),
        "buildBlacklist rejects numeric-only name")
    local badBl = {schema = "udl.blacklist", version = 1, id = "BL-123", by = "Rumor", op = "add",
        name = "123", reason = "Bad name", season = ns.season(T0).n, at = T0}
    check(ns.checkWarRecord(db, badBl, T0) == nil, "checkWarRecord rejects numeric-only Black List name")
end)

runCheck("warband_recap_requires_two_for_multi_member_band", function()
    local c = newClient("Vigil")
    local ns = c.ns

    local w3 = {members = {{name = "Alden"}, {name = "Bram"}, {name = "Cora"}}, record = {won = 0, lost = 0}}
    check(ns.warbandRecap(w3, {won = true}, {"Alden"}) == false and w3.record.won == 0,
        "1 solo player cannot earn a win for a 3-member warband")
    check(ns.warbandRecap(w3, {won = true}, {"Alden", "Bram"}) == true and w3.record.won == 1,
        "2 of 3 members earn the warband win")

    local w2 = {members = {{name = "Alden"}, {name = "Bram"}}, record = {won = 0, lost = 0}}
    check(ns.warbandRecap(w2, {won = true}, {"Alden"}) == false and w2.record.won == 0,
        "1 solo player cannot earn a win for a 2-member warband")
    check(ns.warbandRecap(w2, {won = true}, {"Alden", "Bram"}) == true and w2.record.won == 1,
        "2 of 2 members earn the warband win")

    local w1 = {members = {{name = "Alden"}}, record = {won = 0, lost = 0}}
    check(ns.warbandRecap(w1, {won = true}, {"Alden"}) == true and w1.record.won == 1,
        "1-member warband still counts")
end)

runCheck("battle_spot_rejects_mismatched_spot_zone", function()
    local c = newClient("Rumor")
    local ns = c.ns
    local T0 = 1800000000

    local okBad = pcall(ns.newBattle, {
        by = "Rumor", guild = "Silver Hand", zone = "Ashenvale", spotZone = "The Barrens",
        map = 1413, x = 0.5, y = 0.5, radius = 200,
        when = "2030-01-02 20:00", start = T0 + 3600, minutes = 60, team = 10, rules = "", now = T0,
    })
    check(not okBad, "newBattle rejects area spot taken in a different zone")

    local b = ns.newBattle({
        by = "Rumor", guild = "Silver Hand", zone = "Ashenvale", spotZone = "Ashenvale",
        map = 1440, x = 0.5, y = 0.5, radius = 200,
        when = "2030-01-02 20:00", start = T0 + 3600, minutes = 60, team = 10, rules = "", now = T0,
    })
    b.status = "Accepted"
    local db = {guildBattles = {[b.id] = b}}
    local found, inside = ns.battleAt(db, "Ashenvale", {1440, 0.5, 0.5}, T0 + 3610, function() return 2000, 2000 end)
    check(found == b and inside == true, "matching zone and map spot matches inside area")
end)

runCheck("strike_join_deduplicates_party_members", function()
    local c = newClient("Vigil")
    local ns, pe = c.ns, c.ns.panelEnv
    local db, crew = {}, pe.roster
    local T0 = 1800000000

    local markJ = ns.buildStrike("mark", "Morth", {id = "Morth-" .. T0, mapID = 1424, x = 0.5, y = 0.5, place = "Crossroads", land = T0 + 600}, T0)
    ns.receiveStrike(db, markJ, ns.decode(markJ), "Morth", crew, T0)

    local j1 = ns.buildStrike("join", "Morth", {id = "Morth-" .. T0, secs = 120, n = 2, mates = {"Morth", "Vigil"}}, T0 + 1)
    local j2 = ns.buildStrike("join", "Vigil", {id = "Morth-" .. T0, secs = 120, n = 2, mates = {"Morth", "Vigil"}}, T0 + 2)
    ns.receiveStrike(db, j1, ns.decode(j1), "Morth", crew, T0 + 1)
    ns.receiveStrike(db, j2, ns.decode(j2), "Vigil", crew, T0 + 2)

    check(type(ns.strikeMemberCount) == "function", "ns.strikeMemberCount must exist")
    check(ns.strikeMemberCount(db.strike) == 2, "two party members both joining count as 2, not 4")
end)

runCheck("season_note_event_dedups_group_kill", function()
    local c = newClient("Rumor")
    local ns, pe = c.ns, c.ns.panelEnv
    local db, crew = {}, pe.roster
    local T0 = 1800000000

    local bl = ns.buildBlacklist("Rumor", "add", "FoeOne", "Camping", T0)
    ns.receiveWarRecord(db, bl, ns.decode(bl), "Rumor", "Rumor", crew, true, T0)

    for i, who in ipairs({"Vigil", "Morth", "Bone"}) do
        local ev = ns.buildWarEvent(who, "kill", "FoeOne", "ROGUE", "Stranglethorn Vale", T0 + i, "Iron Hand")
        ns.noteWarEvent(db, ns.decode(ev), who, T0 + i)
    end
    local s = ns.seasonInfo(db, ns.season(T0).n)
    check(s.kills == 1, "three reports of one enemy death within 30s count as 1 season kill, got " .. tostring(s.kills))
    check(s.blSlain.foeone == true and s.executioners.Vigil and s.executioners.Morth and s.executioners.Bone,
        "Black List slay and all executioners are still recorded")

    local evLater = ns.buildWarEvent("Vigil", "kill", "FoeOne", "ROGUE", "Stranglethorn Vale", T0 + 40, "Iron Hand")
    ns.noteWarEvent(db, ns.decode(evLater), "Vigil", T0 + 40)
    check(s.kills == 2, "kill after dedup window counts as a second kill")
end)

runCheck("premade_expires_old_matches_and_keeps_realm_names", function()
    local c = newClient("Vigil")
    local ns = c.ns
    local T0 = 1800000000

    local db = {}
    ns.likelyStart(db, "Warsong Gulch", T0)
    for _, n in ipairs({"P1", "P2", "P3", "P4", "P5"}) do ns.likelySaw(db, n, T0) end
    ns.likelyClose(db, T0 + 60)

    local T31 = T0 + 31 * 86400
    ns.likelyStart(db, "Warsong Gulch", T31)
    for _, n in ipairs({"P1", "P2", "P3", "P4", "P5"}) do ns.likelySaw(db, n, T31) end
    check(#db.likely.matches == 0 and ns.likelyCount(db, T31) == 0 and ns.likelyCount(db) == 0,
        "matches older than 30 days are expired on next match start")

    local db2 = {}
    ns.likelyStart(db2, "Warsong Gulch", T0)
    for _, n in ipairs({"A-Sky", "B-Sky", "C-Sky", "D-Sky", "E-Sky"}) do ns.likelySaw(db2, n, T0) end
    ns.likelyClose(db2, T0 + 60)
    ns.likelyStart(db2, "Warsong Gulch", T0 + 3600)
    for _, n in ipairs({"A-River", "B-River", "C-River", "D-River", "E-River"}) do ns.likelySaw(db2, n, T0 + 3600) end
    check(ns.likelyCount(db2) == 0, "players on different realms do not collide")

    -- Bare same-realm name and realm-qualified name still match as before.
    local db3 = {}
    ns.likelyStart(db3, "Warsong Gulch", T0)
    ns.likelySaw(db3, "A1", T0); ns.likelySaw(db3, "B1", T0); ns.likelySaw(db3, "C1", T0)
    ns.likelyClose(db3, T0 + 60)
    ns.likelyStart(db3, "Warsong Gulch", T0 + 120)
    ns.likelySaw(db3, "a1-Realm", T0 + 120); ns.likelySaw(db3, "B1", T0 + 120); ns.likelySaw(db3, "C1", T0 + 120)
    check(ns.likelyCount(db3) == 3, "bare name and realm-qualified name still match")
end)

runCheck("tourney_rejects_oversized_rule_and_place", function()
    local c = newClient("Morth")
    local ns, pe = c.ns, c.ns.panelEnv
    local T0 = 1800000000

    local okRule = pcall(ns.buildTourney, "Morth", "Cup", "single", 1, string.rep("x", 121), "Arena", T0)
    check(not okRule, "buildTourney rejects rule longer than 120 bytes")

    local okPlace = pcall(ns.buildTourney, "Morth", "Cup", "single", 1, "No potions", string.rep("y", 61), T0)
    check(not okPlace, "buildTourney rejects place longer than 60 bytes")

    local maxRule = string.rep("x", 120)
    local maxPlace = string.rep("y", 60)
    local tj = ns.buildTourney("Morth", "Cup", "single", 1, maxRule, maxPlace, T0)
    local db = {}
    local rec = ns.decode(tj)
    ns.receiveTourney(db, rec, "Morth", pe.roster, T0)
    check(db.tourneys[rec.id].rule == maxRule and db.tourneys[rec.id].place == maxPlace,
        "exact limit rule and place are preserved without truncation")
end)

runCheck("season_ceremony_scopes_marks_to_season", function()
    local c = newClient("Morth")
    local ns = c.ns
    local db = {}
    local s1 = ns.season(1800000000).n
    local s2 = s1 + 1
    local m = ns.marks(db)
    m.counts.devoted = 1
    m.seasons[s1] = {devoted = 1}

    check(type(ns.seasonMarkTitles) == "function", "ns.seasonMarkTitles must exist")
    local t1 = ns.seasonMarkTitles(db, s1)
    local t2 = ns.seasonMarkTitles(db, s2)
    check(#t1 == 1 and t1[1] == "Myrkul's Devoted", "season 1 lists marks earned in season 1")
    check(#t2 == 0, "season 2 does not repeat season 1 personal marks")

    local text1 = ns.ceremonyText(db, s1, nil, "Morth")
    local text2 = ns.ceremonyText(db, s2, nil, "Morth")
    check(text1:find("Myrkul's Devoted", 1, true) ~= nil and text1:find("Morth", 1, true) ~= nil,
        "season 1 ceremony names whose marks are listed")
    check(text2:find("Myrkul's Devoted", 1, true) == nil,
        "season 2 ceremony omits earlier personal marks")
end)

print(string.format("\nSummary: %d passed, %d failed", passed, #failures))
if #failures > 0 then
    for _, f in ipairs(failures) do print("  - " .. f) end
    os.exit(1)
end
os.exit(0)
