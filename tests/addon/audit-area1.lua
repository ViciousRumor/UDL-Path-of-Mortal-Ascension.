-- Run with Lua 5.1 from the repository root.
-- Regression checks for lost records, damaged saves, clock consistency,
-- progression carry-over, and everyday addon screens.
-- Synthetic guild data only.

local showAll = arg and arg[1] == "--all"

local h = assert(io.open("tests/addon/panel.lua", "rb"))
local source = h:read("*a"):gsub("\r\n", "\n")
h:close()
local cut = assert(source:find("local vigil, morth, rumor = newClient", 1, true))
local newClient = assert(loadstring(source:sub(1, cut - 1) .. "return newClient"))()

local function check(ok, msg)
    if not ok then error(tostring(msg or "check failed"), 2) end
end

local cases = {}
local function case(name, fn)
    cases[#cases + 1] = {name = name, fn = fn}
end

local function makeInitPlan(ns, who, now)
    local picks, per, have = {}, {0, 0, 0}, {}
    for _, id in ipairs(ns.pickable("Initiate")) do
        local q = ns.catalog[id]
        local b = q and ns.branchOf(q.activity)
        if b and q.activity == "Legacy" and per[b] < 5 and #picks < 3 then
            picks[#picks + 1] = id; have[id] = true; per[b] = per[b] + 1
        end
    end
    for _, id in ipairs(ns.pickable("Initiate")) do
        local q = ns.catalog[id]
        local b = q and ns.branchOf(q.activity)
        if b and not have[id] and per[b] < 5 then
            picks[#picks + 1] = id; have[id] = true; per[b] = per[b] + 1
        end
    end
    local byFavor = {}
    for _, id in ipairs(ns.questsFor("Initiate", "Elective")) do byFavor[#byFavor + 1] = id end
    table.sort(byFavor, function(a, b)
        local fa, fb = ns.catalog[a].favor, ns.catalog[b].favor
        if fa ~= fb then return fa < fb end
        return a < b
    end)
    local elec, set, favor, need = {}, {}, 0, ns.oathFloor("Initiate", true)
    for _, id in ipairs(byFavor) do
        if favor < need then
            set[id] = true
            if ns.treeValid("Initiate", set) then
                elec[#elec + 1] = id
                favor = favor + ns.catalog[id].favor
            else
                set[id] = nil
            end
        end
    end
    return ns.buildPlan({rank = "Initiate", character = who, picks = picks, electives = elec, now = now})
end

-- 1. Outgoing Inbox records wait for guild roster before posting.
case("inbox_waits_for_roster", function()
    local c = newClient("Vigil")
    local ns, env = c.ns, c.env
    local planJson = makeInitPlan(ns, "Vigil", env.time())
    local pe = ns.panelEnv
    local key = ns.decode(planJson).draftId .. "/udl.ascension-plan"
    pe.db.posted = {}
    pe.db.myPlan = nil
    local savedNum = env.GetNumGuildMembers
    env.GetNumGuildMembers = function() return 0 end
    ns.inbox = {planJson}
    pe.frame:GetScript("OnEvent")(pe.frame, "PLAYER_LOGIN")
    check(not (pe.db.posted and pe.db.posted[key]), "must not mark outgoing inbox posted when roster is empty")
    env.GetNumGuildMembers = savedNum
    pe.frame:GetScript("OnEvent")(pe.frame, "GUILD_ROSTER_UPDATE")
    check(pe.db.posted and pe.db.posted[key], "must post outgoing inbox once roster loads")
    local item = pe.db.myPlan and pe.db.outbox[pe.db.myPlan.delivery]
    check(item and next(item.to) ~= nil, "outgoing inbox delivery must have guild recipients")
end)

-- 2. Verified retired lower-row Oaths count toward Bone Tree row Favor.
case("tree_counts_retired_oaths", function()
    local c = newClient("Vigil")
    local ns = c.ns
    local verified = {["UDL-I-0004"] = true, ["UDL-I-0005"] = true, ["UDL-IE-0002"] = true, ["UDL-IE-0009"] = true}
    check(ns.treeBelow("Initiate", 3, 10, verified) == 10, "verified retired lower-row Oaths must count toward row Favor")
    local open, why = ns.treeEvidenceOpen("UDL-IE-0017", verified)
    check(open, tostring(why))
end)

-- 3. Switching fixed vs pick-15 Path keeps carried Favor credits and matching totals.
case("path_switch_carried_credit", function()
    local c = newClient("Alden")
    local ns, now = c.ns, c.env.time()
    local roster = {
        Alden = {rank = "Squire", online = true},
        Dorian = {rank = "Inner Council", seat = "Officer", online = true},
    }
    local db = {
        path = {id = "bl-1-Alden", rank = "Squire", character = "Alden", quests = {"UDL-S-0002"}, recordedAt = ns.timestamp(now - 60)},
        judgments = {["UDL-S-0002"] = {status = "Verified", reference = "R1", notes = "Verified.", recordedAt = ns.timestamp(now - 30)}},
    }
    ns.storePath(db, {id = "bl-2-Alden", rank = "Squire", character = "Alden", picks = true, mandatory = {"UDL-S-0002"}, quests = {"UDL-S-0002"}, recordedAt = ns.timestamp(now)})
    local creditJson = ns.toJson({
        schema = "udl.favor-credit", version = 1, character = "Alden", rank = "Squire",
        draftId = "bl-1-Alden", questId = "UDL-S-0002", category = "Mandatory", favor = 30,
        deedReference = "R1",
        authorization = {role = "Inner Council", reviewer = "Dorian", reference = "F1", recordedAt = ns.timestamp(now)},
        authority = "Unverified manual record",
    })
    local kind, why = ns.receive(db, creditJson, "Dorian", "Alden", roster, true)
    check(kind == "credit", "carried credit must be accepted: " .. tostring(why))
    check(ns.favorSummary(db).mandatory == 15, "favorSummary must use current Path pick Favor")
    check(ns.myReadiness(db, "Squire").creditedFavor == 15, "myReadiness must match councilReadiness")
end)

-- 4. Observer logLines keeps proofs/kills under 60-line cap, witness spans UTC midnight, group logs attach, back-to-back BGs log.
case("observer_logs_and_witness", function()
    local c = newClient("Alden")
    local ns = c.ns
    local db = {
        path = {storedAt = 1000, killsBaseline = 10},
        logState = {kills = 40},
        log = {},
        proofs = {{questId = "UDL-I-0002", at = 1050, state = "Captured", file = "WoWScrnShot_01.jpg", character = "Alden", rank = "Initiate"}},
    }
    for i = 1, 65 do
        db.log[i] = {id = ("%04x"):format(i), kind = "battleground", t = 1000 + i, detail = "Match " .. i, zone = "Warsong Gulch", with = {}}
    end
    local lines = ns.logLines(db, "UDL-I-0002", 1000)
    local hasProof, hasKills = false, false
    for _, l in ipairs(lines) do
        if l:find("^%[BL%-PROOF%]") then hasProof = true end
        if l:find("^%[BL%-KILLS%]") then hasKills = true end
    end
    check(#lines <= 60 and hasProof and hasKills, "proof and kill summaries must survive 60-line trim")

    -- Witness query across UTC midnight
    local wdb = {log = {{id = "abc1", t = 1798675170, detail = "Boss defeated: Rattlegore", with = {"Ashveil"}}}}
    local ans = ns.decode(ns.answerWitnessQuery(wdb, {id = "abc1", member = "Ashveil", detail = "Boss defeated: Rattlegore", stamp = "2026-12-31 00:00"}, "Marrow"))
    check(ans.confirmed == true, "witness query across UTC midnight must confirm")

    -- Group activity quests map to group log entries
    local gdb = {log = {{id = "a001", t = 2000, kind = "group", detail = "Grouped with Morth", zone = "Durotar", with = {"Morth"}}}}
    for _, id in ipairs({"UDL-IE-0222", "UDL-S-0110"}) do
        check(ns.logKindsFor(id).group and #ns.logLines(gdb, id, 1000) == 1, "group log must attach for " .. id)
    end

    -- Back-to-back same battleground logs both entries and finishes
    local bgDb = {}
    local obs = ns.newObserver(bgDb, {
        now = function() return 1800000000 end,
        instance = function() return true, "pvp", "Warsong Gulch" end,
        zone = function() return "Warsong Gulch" end,
        faction = function() return "Horde" end,
        group = function() return {} end,
        guild = function() return {} end,
        lifetimeKills = function() return 0 end,
        skills = function() return {} end,
    })
    obs.onEvent("PLAYER_ENTERING_WORLD", false, false)
    obs.onEvent("UPDATE_BATTLEFIELD_SCORE", 0)
    obs.onEvent("PLAYER_ENTERING_WORLD", false, false)
    obs.onEvent("UPDATE_BATTLEFIELD_SCORE", 0)
    local entered, finished = 0, 0
    for _, e in ipairs(bgDb.log) do
        if e.detail:find("^Entered battleground:") then entered = entered + 1 end
        if e.detail:find("^Battleground finished:") then finished = finished + 1 end
    end
    check(entered == 2 and finished == 2, "back-to-back BG must log both matches")
end)

-- 5. Epic rows stay deterministically sorted across table rehashes.
case("epic_rows_deterministic_sort", function()
    local c = newClient("Morth")
    local pe = c.ns.panelEnv
    pe.db.received = {}
    for i = 1, 12 do
        local name = string.char(77 - i) .. "mate" -- Lmate..Amate
        pe.db.received["draft-" .. i] = {asMentor = true, status = "Approved", character = name}
    end
    local first = pe.epicRows()
    for i = 1, #first - 1 do
        check(first[i].character < first[i + 1].character, "epicRows must sort deterministically by character")
    end
    for i = 1, 64 do pe.db.received["extra-" .. i] = {asMentor = false, status = "Draft", character = "Dorian"} end
    local second = pe.epicRows()
    check(second[1].draftId == first[1].draftId and second[2].draftId == first[2].draftId, "epicRows order must survive rehashes")
end)

-- 6. ScrollText row clicks catch asserts cleanly and report to status.
case("scrolltext_row_click_pcall", function()
    local c = newClient("Rumor")
    local pe = c.ns.panelEnv
    local writer = pe.scrollText(pe.frame, 0, 0, 300, 200, "TestArea1Scroll")
    writer("• Test action row", function()
        return function() assert(false, "Type the job in the Job box first") end
    end)
    local row = writer(nil, "rows")[1]
    local ok, err = pcall(row.scripts.OnClick, row)
    check(ok, "scrollText row click must catch asserts: " .. tostring(err))
    check(pe.status:GetText() == "Type the job in the Job box first", "caught row error must appear in status")
end)

-- 7. Death Review handles missing/non-string fields without crashing.
case("death_review_missing_fields", function()
    local c = newClient("Morth")
    local ns = c.ns
    local db = {}
    local roster = {Alden = {rank = "Initiate"}, Morth = {rank = "Knight"}}
    local kind = ns.receiveReview(db, {schema = "udl.review-ask", version = 1, id = "RV-missing", by = "Alden", to = "Morth", at = c.env.time()}, "Alden", "Morth", roster)
    check(kind == "review-ask", "review-ask stored")
    local ok, lines = pcall(ns.reviewLines, db.reviews.inbox["RV-missing"])
    check(ok and type(lines) == "table" and #lines >= 2, "reviewLines must survive omitted fields: " .. tostring(lines))
end)

-- 8. Myrkul whispers: hard fallback refusal, Seventh after streak reset, Bloodtide gating & repeat attendance, damaged whisperLine.
case("myrkul_whispers_resilience", function()
    local c = newClient("Vigil")
    local ns, G, pe = c.ns, c.ns.panel, c.ns.panelEnv
    local ok1, wsp = pcall(ns.whisperMake, "hard", {never = {}, zones = {}, dungeons = {}}, math.random, "Five souls before midnight. No fewer.")
    check(ok1 and type(wsp) == "table" and type(wsp.text) == "string", "whisperMake must not crash on sole fallback")

    local wdb = {whispers = {day = 10, kindRule = 1, streak = 7, lastDone = 10, seventhFor = 7, list = {}}}
    local roll = function() return 1 end
    ns.whisperDeal(wdb, 13, 1798600000, roll)
    check(wdb.whispers.streak == 0, "streak reset on missed days")
    wdb.whispers.streak, wdb.whispers.lastDone = 7, 19
    ns.whisperDeal(wdb, 20, 1798600000 + 7 * 86400, roll)
    check(wdb.whispers.list[4] and wdb.whispers.list[4].slot == "seventh", "Seventh Whisper must deal after reset and rebuild")

    -- Omens off must not deal Bloodtide whisper
    local dbOff = {ui = {features = {omens = false}}}
    local gapsOff = ns.whisperGaps(dbOff, 1798600000)
    for i = 1, 20 do
        local w = ns.whisperMake("strange", gapsOff, function(n) return ((i - 1) % n) + 1 end)
        check(w.on ~= "omen", "Bloodtide whisper must not be dealt when omens is off")
    end

    -- Already attended Bloodtide today still completes whisper
    local now = G.serverNow()
    local _, _, day = G.omenWindow(now)
    ns.setFeature(pe.db.ui, "omens", true)
    ns.setFeature(pe.db.ui, "whispers", true)
    ns.omenSample(pe.db, now)
    ns.omens(pe.db).attended = day
    pe.db.whispers = {day = G.localDay(now), streak = 0, done = 0, refuseRun = 0, list = {{slot = "strange", on = "omen", have = 0, text = "Stand in a zone during its Bloodtide."}}}
    c.env.game.inInstance, c.env.game.zone = false, "Hillsbrad Foothills"
    G.myrkulTickAt = 0
    G.myrkulTick()
    check(pe.db.whispers.list[1].done ~= nil, "standing in Bloodtide after prior attendance must complete whisper")

    -- Damaged whisperLine
    check(pcall(ns.whisperLine, {}), "whisperLine survives empty table")
end)

-- 9. Hunt tracker ignores bounty kills, matchOver updates with gametests off, Feign Death preserves Nobody fell.
case("pvp_hunt_matchover_feign", function()
    local c = newClient("Vigil")
    local ns, G, env, db = c.ns, c.ns.panel, c.env, c.ns.panelEnv.db
    ns.bountyKill(db, {id = "B-1", placer = "Bram", gold = 5}, "Fenn", {}, "target", env.time(), "Warsong Gulch")
    local ok, lines = pcall(G.TRACKER_BY.hunt.lines, db)
    check(ok and type(lines) == "table", "hunt tracker must not crash on bounty pending kill")
    check(G.TRACKER_BY.hunt.action(db) == nil, "hunt tracker must not show action for bounty kill")

    -- G.matchOver with gametests off
    ns.setFeature(db.ui, "gametests", true)
    G.onGameTest("PVP_MATCH_COMPLETE")
    check(G.matchOver == true, "matchOver set")
    ns.setFeature(db.ui, "gametests", false)
    G.onGameTest("PVP_MATCH_ACTIVE")
    check(G.matchOver == nil, "matchOver must clear even with gametests off")
    G.onGameTest("PVP_MATCH_COMPLETE")
    check(G.matchOver == true, "matchOver must set even with gametests off")

    -- Hunter Feign Death does not break Nobody fell
    local oldExists, oldDead, oldFeign = env.UnitExists, env.UnitIsDeadOrGhost, env.UnitIsFeignDeath
    env.UnitExists = function(u) return u == "party1" end
    env.UnitIsDeadOrGhost = function(u) return u == "party1" end
    env.UnitIsFeignDeath = function(u) return u == "party1" end
    local run = {deaths = 0}
    G.mdScan(run)
    env.UnitExists, env.UnitIsDeadOrGhost, env.UnitIsFeignDeath = oldExists, oldDead, oldFeign
    check(run.mdSaw == true and not run.mdFell, "Feign Death must not set mdFell")
end)

-- 10. Backup restore mends saved data, preserves ISO restoredAt, keeps Observer/Courier attached, and footer Undo does not destroy backupPrevious.
case("backup_restore_and_undo", function()
    local c = newClient("Vigil")
    local ns, G, db = c.ns, c.ns.panel, c.ns.panelEnv.db
    local stamp = ns.timestamp(1765400000)
    local bdb = {judgments = {}}
    ns.restoreRecords(bdb, {log = "corrupt", judgments = {}}, stamp)
    check(bdb.log ~= "corrupt", "restoreRecords must mend invalid restored fields")
    ns.mendSaved(bdb)
    check(bdb.restoredAt == stamp, "mendSaved must preserve ISO string restoredAt")

    -- Observer & Courier stay attached after restoreRecords
    local kills = 10
    local liveDb = {}
    local obs = ns.newObserver(liveDb, {
        now = function() return 1000 end, zone = function() return "Durotar" end,
        instance = function() return false end, group = function() return {} end,
        roster = function() return {} end, lifetimeKills = function() return kills end,
        skills = function() return {} end,
    })
    local wire = ns.newCourier(liveDb, {
        now = function() return 1000 end, random = function() return 1 end,
        roster = function() return {Rumor = {online = true, full = "Rumor"}} end,
        send = function() end,
    }, function() return true end)
    ns.restoreRecords(liveDb, {souls = {held = 5}, logState = {kills = 10, zones = {}, skills = {}}}, 1000)
    kills = 12
    obs.kills()
    check(liveDb.logState.kills == 12, "observer must stay attached to restored logState")
    check(pcall(obs.add, "zone", "Entered zone: Durotar", {name = "Durotar"}), "observer add works after restore")
    check(pcall(wire.pump) and pcall(wire.onMessage, ns.PREFIX, "D:a1:1:1:{}", "Rumor"), "courier works after restore")

    -- Restore button + 1s scan tick + footer Undo must not wipe backupPrevious
    local parts = ns.buildBackup({judgments = {}}, "Vigil", "2026-12-20T00:00:00.000Z")
    db.souls = {held = 42, earned = 42, spent = 0}
    c.env.UDLBlackLedgerExportBox:SetText(parts[1])
    G.restoreButton.scripts.OnClick(G.restoreButton)
    ns.souls(db)
    if G.undoPending then G.undoNow() end
    check(db.backupPrevious ~= nil, "backupPrevious must survive after restore")
    check(ns.undoRestore(db, "2026-12-20T00:01:00.000Z") and db.souls.held == 42, "Undo restore recovers pre-restore souls")
end)

-- 11. DisplayDate / localOffset / weekStart / describeSeal survive negative/zero timestamps and malformed inner records.
case("date_and_seal_guards", function()
    local c = newClient("Rumor")
    local ns, G, env = c.ns, c.ns.panel, c.env
    local winDate = function(fmt, t)
        if type(t) == "number" and (t < 0 or (fmt == "*t" and t < 86400)) then return nil end
        return os.date(fmt, t)
    end
    local ok1, out1 = pcall(ns.displayDate, 0, true, false, winDate)
    check(ok1 and out1 == "", "displayDate(0) must survive nil localtime")
    local ok2, out2 = pcall(ns.displayDate, -1, true, false, winDate)
    check(ok2 and out2 == "", "displayDate(-1) must survive nil localtime")
    local oldDate, oldKept = env.date, G.offsetKept
    env.date, G.offsetKept = winDate, nil
    local okOff = pcall(ns.ownClock, nil)
    local okSeal1 = pcall(ns.describeSeal, {json = '{"schema":"udl.war-declare","version":1,"id":"W1","guild":"Ironbound","ends":-1}', sealers = {}})
    local okSeal2 = pcall(ns.describeSeal, {json = '{"schema":"udl.recruitment-lines","version":1,"lines":[1]}', sealers = {}})
    env.date, G.offsetKept = oldDate, oldKept
    check(okOff, "ownClock(nil) must survive nil localtime")
    check(okSeal1 and okSeal2, "describeSeal must survive negative ends and bad recruitment line")
end)

-- 12. Inbox watcher script resilience and Start-Inbox execution policy.
case("inbox_watcher_scripts", function()
    local f1 = assert(io.open("addon/UDLBlackLedger/Start-Inbox.cmd", "rb"))
    local cmd = f1:read("*a"); f1:close()
    check(cmd:find("%-ExecutionPolicy%s+Bypass"), "Start-Inbox.cmd must use Bypass for downloaded scripts")
    local f2 = assert(io.open("addon/UDLBlackLedger/Watch-Inbox.ps1", "rb"))
    local ps1 = f2:read("*a"); f2:close()
    check(ps1:find("try%s*{[%s%c]*%$json%s*=%s*%[IO%.File%]::ReadAllText"), "Watch-Inbox.ps1 must wrap ReadAllText in per-file try/catch")
end)

-- 13. Roster ban reason >40 chars, Grounds/Wars filters, Warbands live/recap, out-of-order Black List removal, Resist stale timestamp.
case("roster_grounds_wars_warbands_resist", function()
    local c = newClient("Rumor")
    local ns, now = c.ns, c.env.time()
    local roster = {
        Ashveil = {rank = "Inner Council", seat = "Arch Lich"},
        Marrow  = {rank = "Inner Council", seat = "Officer"},
        Cinder  = {rank = "Inner Council", seat = "Officer"},
        Vigil   = {rank = "Knight"},
    }
    -- Ban reason > 40 chars
    local reason = "Took raid loot without roll and harassed guildmates repeatedly"
    local rj = ns.buildRosterLog("Ashveil", {kind = "banned", name = "Foe", at = now, to = reason})
    local rk, re = ns.receiveRosterLog({}, ns.decode(rj), "Ashveil", "Marrow", roster)
    check(rk == "roster-log" and re and re.to == reason, "banned rejoin log with >40-char reason must be accepted")
    check(ns.receiveRosterLog({}, {by = "Ashveil", kind = "demoted", name = "Foe", at = now, to = ("x"):rep(41)}, "Ashveil", "Marrow", roster) == nil,
        "non-banned >40 chars stays rejected")

    -- Grounds duplicate picks & duel/bg/inst filters; Wars duel filter
    local gdb = {}
    check(ns.receiveGroundsPick(gdb, {schema = "udl.grounds-pick", version = 1, by = "Ashveil", week = ns.resetWeekStart(now), zones = {"Silithus", "Silithus", "Silithus"}, at = now}, "Ashveil", roster, now) == nil,
        "duplicate ground picks must be rejected")
    ns.grounds(gdb).picks[tostring(ns.resetWeekStart(now))] = {zones = {"Silithus", "Felwood", "Ashenvale"}, by = "Ashveil", at = now}
    check(ns.groundNoteEvent(gdb, {kind = "death", enemy = "Foe", zone = "Silithus", duel = 1}, "Vigil", now) == nil, "duel ignored in grounds")
    check(ns.groundNoteEvent(gdb, {kind = "death", enemy = "Foe", zone = "Silithus", bg = 1}, "Vigil", now) == nil, "bg ignored in grounds")
    check(ns.groundNoteEvent(gdb, {kind = "death", enemy = "Foe", zone = "Silithus", inst = 1}, "Vigil", now) == nil, "inst ignored in grounds")
    local wdb = {}
    ns.wars(wdb).w1 = {id = "w1", guild = "Iron Pact", goal = "open", count = 0, ends = now + 86400, declaredAt = now - 60, status = "Active",
        us = {total = 0, members = {}, zones = {}, days = {}}, them = {total = 0, members = {}, zones = {}, days = {}}, seen = {}, slain = {}}
    local hits = ns.warNoteEvent(wdb, {kind = "death", enemy = "Foe", guild = "Iron Pact", zone = "Silithus", duel = 1}, "Vigil", now)
    check(#hits == 0 and wdb.wars.w1.them.total == 0, "duel ignored in wars")

    -- Warbands closed/expired reject join/leave
    local wbDb = {}
    local wbJ = ns.buildWarband("Ashveil", "Night Guard", "Any", 10, 0, now)
    local wbId = ns.decode(wbJ).id
    ns.receiveWarband(wbDb, ns.decode(wbJ), "Ashveil", roster, now)
    ns.receiveWarband(wbDb, ns.decode(ns.buildWarbandMove("Ashveil", wbId, "close", nil, now + 10)), "Ashveil", roster, now + 10)
    check(ns.receiveWarband(wbDb, ns.decode(ns.buildWarbandMove("Marrow", wbId, "join", "Healer", now + 20)), "Marrow", roster, now + 20) == nil,
        "closed warband must reject join")
    local wbJ2 = ns.buildWarband("Cinder", "Dawn Guard", "Any", 10, 0, now)
    local wbId2 = ns.decode(wbJ2).id
    ns.receiveWarband(wbDb, ns.decode(wbJ2), "Cinder", roster, now)
    local exp = now + ns.WARBAND_HIDE_HOURS * 3600 + 1
    check(ns.receiveWarband(wbDb, ns.decode(ns.buildWarbandMove("Marrow", wbId2, "join", "Damage", exp)), "Marrow", roster, exp) == nil, "expired warband rejects join")
    check(ns.receiveWarband(wbDb, ns.decode(ns.buildWarbandMove("Cinder", wbId2, "leave", nil, exp)), "Cinder", roster, exp) == nil, "expired warband rejects leave")

    -- Out-of-order sealed Black List removal waits for add
    local blDb = {ui = {}, judgments = {}}
    local addJson = ns.buildBlacklist("Ashveil", "add", "Valkor", "Harassment", now - 60)
    local remJson = ns.buildBlacklist("Ashveil", "remove", "Valkor", "", now)
    local function deliverSealed(inner)
        for _, sealer in ipairs({"Ashveil", "Marrow", "Cinder"}) do
            ns.receive(blDb, ns.buildSeal(inner, {Ashveil = true, Marrow = true, Cinder = true}, now), sealer, "Ashveil", roster)
        end
    end
    deliverSealed(remJson)
    deliverSealed(addJson)
    check(ns.onBlacklist(blDb, "Valkor", now) == nil, "out-of-order sealed Black List removal must clear target once add lands")

    -- Stale udl.resist-mine must not wipe newer reports
    local resDb = {}
    local function sendRes(who, fire, at)
        local r = {schema = "udl.resist-mine", version = 1, by = who, event = "MC-Night", list = {Fire = fire}, at = at}
        return ns.receivePve(resDb, ns.toJson(r), r, who, "Ashveil", roster, now)
    end
    sendRes("Ashveil", 200, now)
    sendRes("Marrow", 180, now)
    sendRes("Cinder", 0, 0)
    sendRes("Marrow", 190, now + 1)
    local told = ns.resistTold(resDb, "MC-Night")
    check(told.ashveil and told.ashveil.list.Fire == 200, "old resist-mine must not wipe other raiders")
end)

-- 14. Courier nil guards, receive* error checks, campaign quest clamp, grounds tracker onLine, Recruit welcomeBack isolation.
case("panel_guards_and_welcome", function()
    local c = newClient("Rumor")
    local ns, G, pe, db = c.ns, c.ns.panel, c.ns.panelEnv, c.ns.panelEnv.db
    -- G.goalSet refuses non-Council without broadcasting
    local sent, origB = 0, pe.courier.broadcast
    pe.courier.broadcast = function() sent = sent + 1 end
    local savedRank = pe.roster[pe.me].rank
    pe.roster[pe.me].rank = "Knight"
    G.goalTarget:SetText("100")
    G.goalSet:GetScript("OnClick")(G.goalSet)
    pe.roster[pe.me].rank = savedRank
    pe.courier.broadcast = origB
    check(sent == 0, "rejected goal must not broadcast")

    -- Missing courier guard in G.bmStop
    local savedC = pe.courier
    pe.courier = nil
    ns.bringBook(db).mine = {event = "EV1", at = G.serverNow(), full = {}}
    local okBm = pcall(G.bmStop)
    pe.courier = savedC
    check(okBm, "G.bmStop must not crash when courier is nil")

    -- Grounds tracker onLine prints error instead of swallowing
    c.env.game.zone = "Undercity"
    local beforeP = #c.env.printed
    local okRd = pcall(G.TRACKER_BY.grounds.onLine, "road:1")
    check(okRd and #c.env.printed > beforeP and c.env.printed[#c.env.printed]:find("You left the ground", 1, true),
        "grounds tracker onLine must report leaving the ground")

    -- Recruit welcomeBack isolation
    local r = newClient("Bone")
    local rG, rPe, rDb = r.ns.panel, r.ns.panelEnv, r.ns.panelEnv.db
    rPe.roster[rPe.me].rank = "Recruit"
    rDb.welcomed, rDb.welcomedBack, rDb.ui.welcomeBack = nil, nil, true
    rDb.awayMemo = {Rumor = 12}
    rPe.roster.Rumor = {rank = "Inner Council", online = true}
    rG.checkReturns()
    rPe.frame:Hide()
    rG.welcome()
    check(rG.nav.view == "firststeps" and rDb.welcomed == true, "welcomeBack must not disable Recruit First Steps welcome")
    check(type(rDb.welcomedBack) == "table" and rDb.welcomedBack.rumor ~= nil, "welcomeBack timestamps stored separately")
end)

-- 15. Proof capture race, Squire epic revision without local petition, PanelPath damaged-save guards, handsFirst cleanup.
case("panel_path_and_hands", function()
    local c = newClient("Vigil")
    local ns, G, env, pe, db = c.ns, c.ns.panel, c.env, c.ns.panelEnv, c.ns.panelEnv.db

    -- Proof capture early SCREENSHOT_SUCCEEDED race
    local queued, shots = {}, 0
    local oldAfter, oldShot = env.C_Timer.After, env.Screenshot
    env.C_Timer.After = function(delay, fn) queued[#queued + 1] = {delay = delay, fn = fn} end
    env.Screenshot = function() shots = shots + 1 end
    G.captureProof(nil, "button")
    local okEarly = pcall(G.proofDone, true)
    check(okEarly and G.proof and G.proof.mode == "stamp" and G.proof.rec == nil, "early screenshot must not crash or cancel pending proof")
    queued[1].fn()
    check(shots == 1 and G.proof.rec ~= nil and pcall(G.proofDone, true) and G.proof.rec.state == "Captured", "delayed proof capture completes cleanly")
    env.C_Timer.After, env.Screenshot = oldAfter, oldShot

    -- Squire Epic revision without local petition
    local draftId = "P-sq-1"
    db.path = {id = draftId, rank = "Squire", character = pe.me, quests = {}}
    db.epics = {[draftId] = {character = pe.me, mentor = "Morth", status = "Revision required", review = "{}", judgment = "{}"}}
    pe.refreshEpic()
    check(pe.views.epic.offer:IsShown(), "Squire must see offering controls on Revision required with judgment")
    db.epics[draftId].judgment = nil
    pe.refreshEpic()
    check(not pe.views.epic.offer:IsShown(), "chapter revision must keep Squire offering hidden")

    -- PanelPath damaged saves
    db.epics = {D1 = {customization = "123", judgment = "{}", review = "{}"}}
    check(pcall(pe.describeEpic, {draftId = "D1", own = true}), "describeEpic survives non-table JSON")
    db.chronicles = {a = {character = "Ash", text = "hi"}, b = {character = "Bone", text = "hi", week = "2026-W50"}}
    check(pcall(pe.chronicleRows), "chronicleRows survives nil week")
    check(pcall(pe.describePlan, {plan = "{}", note = "{}"}), "describePlan survives missing fields")
    check(pcall(G.describePlanBranches, {plan = "1", note = "{}"}), "describePlanBranches survives primitive JSON")
    db.path = {id = "P1", character = pe.me, rank = "Initiate", quests = {"UNKNOWN_QUEST_ID"}}
    db.judgments = nil
    check(pcall(G.pathListDraw, db.path) and pcall(pe.refreshFavor) and pcall(G.judgmentPage, "UNKNOWN_QUEST_ID", nil) and pcall(G.drawPlanTreeFull),
        "path/favor/judgment/tree views survive nil judgments and unknown quest IDs")
    db.campaigns = {op1 = {campaign = "North", leader = "Vigil"}}
    check(pcall(pe.refreshMyCampaign), "refreshMyCampaign survives nil op.status")
    local oldC = pe.courier; pe.courier = nil
    local okRec, errRec = pcall(G.askRecovery)
    pe.courier = oldC
    check(not okRec and tostring(errRec):find("Not ready yet", 1, true), "askRecovery guards nil courier")

    -- handsFirst dropped on groupRunEnd and stale prompt cannot tick new dungeon
    G.hands = nil
    ns.setFeature(db.ui, "handsfree", true)
    local oldParty = env.game.party
    env.game.party = {"Bone"}
    ns.runStart(db, 1000, "Stratholme", "party", {"Bone"})
    G.handsFirst()
    check(G.hands and #G.hands == 1 and G.hands[1].key == "firsttime", "handsFirst queued")
    local staleOpen = G.hands[1].open
    G.groupRunEnd()
    check(#G.handsNow() == 0, "groupRunEnd must drop firsttime prompt")
    ns.runStart(db, 2000, "Scholomance", "party", {"Bone"})
    G.groupRunStart()
    staleOpen()
    local yesFn = G.askNow and G.askNow.buttons[1][2]
    if yesFn then
        local okYes = pcall(yesFn)
        check(okYes and not G.groupBook().myFirst, "stale firsttime prompt must not tick new dungeon")
    end
    env.game.party = oldParty
end)

-- 16. Crown forbidden nameplate, PvPRecruit/realmIn hyphenated realm & localRealm, likelyTell pcall, afterFlush, damaged UI settings/runs/dayone.
case("pvp_pve_panel_resilience", function()
    local c = newClient("Rumor")
    local ns, G, env, pe, db = c.ns, c.ns.panel, c.env, c.ns.panelEnv, c.ns.panelEnv.db

    -- Crown forbidden nameplate
    local forbidden = setmetatable({IsForbidden = function() return true end}, {
        __index = function() error("forbidden") end, __newindex = function() error("forbidden") end,
    })
    local shown = true
    local normal = {IsForbidden = function() return false end, udlCrown = {SetShown = function(_, v) shown = v end}}
    local oldNP = env.C_NamePlate
    env.C_NamePlate = {GetNamePlateForUnit = function(u) return u == "nameplate1" and forbidden or (u == "nameplate2" and normal or nil) end}
    G.crownPlated = true; ns.crown(db).thief = nil
    local okCrown = pcall(G.crownPlates)
    env.C_NamePlate = oldNP
    check(okCrown and shown == false, "forbidden nameplate must not abort crownPlates")

    -- Hyphenated realm + rows.localRealm
    check(G.realmIn("Vigil-Azjol-Nerub") == G.realmIn("x-AzjolNerub"), "G.realmIn must normalize hyphenated realms")
    local oldR, oldNR = env.GetRealmName, env.GetNormalizedRealmName
    env.GetRealmName, env.GetNormalizedRealmName = function() return "" end, function() return "" end
    local pol = {pvpkb = 1, pvphk = 1, canAdd = true}
    G.pvpCollect({localRealm = "foreverrealm",
        {name = pe.me, full = pe.me .. "-ForeverRealm", faction = 0, kb = 5, hk = 10},
        {name = "Bracken", full = "Bracken-ForeverRealm", faction = 0, kb = 5, hk = 10}}, pol)
    check(#G.pvpMatch.list == 1 and G.pvpMatch.list[1].name == "Bracken", "pvpCollect uses rows.localRealm")
    env.GetNormalizedRealmName = function() return "AzjolNerub" end
    G.pvpCollect({
        {name = pe.me, full = pe.me .. "-Azjol-Nerub", faction = 0, kb = 5, hk = 10},
        {name = "Bracken", full = "Bracken-Azjol-Nerub", faction = 0, kb = 5, hk = 10}}, pol)
    env.GetRealmName, env.GetNormalizedRealmName = oldR, oldNR
    check(#G.pvpMatch.list == 1 and G.pvpMatch.list[1].name == "Bracken", "pvpCollect matches hyphenated realms")

    -- likelyTell pcall
    G.likelyNow = {n = 6, at = env.time()}
    local oldSend, oldChan = rawget(pe, "SendChatMessage"), G.groupChannel
    rawset(pe, "SendChatMessage", function() error("chat locked") end)
    G.groupChannel = function() return "INSTANCE_CHAT" end
    local okTell = pcall(G.likelyTell)
    rawset(pe, "SendChatMessage", oldSend); G.groupChannel = oldChan
    check(okTell and not G.likelyNow.told, "likelyTell must survive restricted chat")

    -- afterFlush preserves held answer when courier nil
    local held = {pid = G.myPid(), place = "Warsong Gulch", ended = G.serverNow() - 60, well = 1, wrong = 1}
    db.afterHeld, G.afterWaiting = held, nil
    local oldC = pe.courier; pe.courier = nil
    G.comfortDraw()
    pe.courier = oldC
    check(db.afterHeld == held, "afterFlush must keep held answer when courier is nil")

    -- Damaged UI fields
    db.ui.leadCalls = {size = "bogus", place = "bogus", color = "bogus"}
    check(pcall(G.refreshSettings), "leadSettings survives unknown pick keys")
    check(pcall(G.trackSpot, {}), "trackSpot survives empty table")
    check(pcall(G.lateText, {claim = "C1"}), "lateText survives missing claims")
    check(pcall(G.huntSend, {}, G.serverNow()), "huntSend survives missing lists")
    db.afterLast = {}
    check(pcall(G.afterFight), "afterFight survives missing ended")
    db.afterLast = {ended = G.serverNow()}
    check(pcall(G.afterPane, "battlegrounds"), "afterPane survives missing place")
    ns.pvePart(db, "rarelist")["1411"] = {}
    check(pcall(G.ztPost, 1411, {}), "ztPost survives missing old.at")

    -- Runs nil boss & damaged records
    ns.runStart(db, 1000, "The Deadmines", "party", {"Bone"})
    G.onRunEvent("ENCOUNTER_END", 1, nil, 1, 5, 1)
    check(#ns.runs(db).active.bosses == 0, "nil boss name must not log 'nil'")
    ns.runs(db).list = {{place = "The Deadmines", start = 1000}}
    db.guildRuns = {{place = "The Deadmines", by = "Bone", seen = 1000}}
    check(pcall(G.runsPartRows, "mine") and pcall(G.runsPartRows, "guild") and pcall(G.runsPartRows, "fastest"),
        "runsPartRows survives damaged records")

    -- Day One partial entry & off=true close
    ns.pvePart(db, "dayone").moltencore = {key = "moltencore", size = 40}
    check(pcall(G.ulDayBox, "moltencore") and not G.boxIs("ulgroups"), "partial dayone closes cleanly")
    ns.pvePart(db, "dayone").moltencore = {key = "moltencore", name = "Molten Core", when = "2027-02-01 20:00", size = 40, at = 100}
    G.ulDayBox("moltencore")
    check(G.boxIs("ulgroups"), "valid dayone opens")
    ns.pvePart(db, "dayone").moltencore.off = true
    G.boxFill()
    check(not G.boxIs("ulgroups"), "removed dayone closes open box")
end)

-- 17. Nights Risen dedup, Race Night ranking, Unlocks same-second toggle, Campfire target key.
case("nights_unlocks_and_campfire", function()
    local c = newClient("Rumor")
    local ns, G, pe, db = c.ns, c.ns.panel, c.ns.panelEnv, c.ns.panelEnv.db
    local now = G.serverNow()

    -- Risen second group & later boss kills
    local posted, oldPost = 0, G.pvePost
    G.pvePost = function(schema) if schema == "udl.risen" then posted = posted + 1 end end
    ns.nightRisen = {place = "The Deadmines", raid = false, new = {"Rhahk'Zor"}, full = false}
    G.ntRisenHeard({own = false, record = {place = "The Deadmines", start = 1000, who = {"Ash", "Bone"}, kills = {{n = "Rhahk'Zor", t = 1100}}}})
    G.ntPost("risenB", "udl.risen", {place = "The Deadmines", raid = 0, start = 1300, who = {pe.me, "Vigil"}, kills = {{n = "Rhahk'Zor", t = 1400}, {n = "Sneed", t = 1500}}})
    ns.pvePart(db, "nightout").risenB.due = 0
    G.ntFlush()
    check(posted == 1, "second guild group within 15 min must broadcast")
    ns.nightRisen = {place = "The Deadmines", raid = false, new = {}, full = false}
    G.ntRisenHeard({own = false, record = {place = "The Deadmines", start = 2000, who = {pe.me, "Vigil"}, kills = {{n = "Rhahk'Zor", t = 2100}}}})
    G.ntPost("risenLate", "udl.risen", {place = "The Deadmines", raid = 0, start = 2000, who = {pe.me, "Vigil"}, kills = {{n = "Rhahk'Zor", t = 2100}, {n = "Edwin VanCleef", t = 2500}}})
    ns.pvePart(db, "nightout").risenLate.due = 0
    G.ntFlush()
    G.pvePost = oldPost
    check(posted == 2, "later boss kills after early leaver must broadcast")

    -- Race Night clear ranking prefers faster secs over optional boss count
    local e = {id = "R1", kind = ns.RACE_KIND, place = "The Deadmines", from = now - 2000, to = now + 1600, ends = "2027-01-01 21:00"}
    db.events = {R1 = e}; db.signups = {R1 = {[ns.lowName(pe.me)] = {status = "Coming"}}}
    local book, out = ns.raceBook(db, e), ns.pvePart(db, "nightout")
    book.list[ns.lowName(pe.me)] = {by = pe.me, secs = 1200, n = 5, clear = true, who = {pe.me}, at = now - 500}
    out.raceR1 = nil
    G.ntRaceRun({start = c.env.time() - 1000, place = "The Deadmines", bosses = {{name = "Edwin VanCleef", at = c.env.time() - 1100}}}, {pe.me}, now - c.env.time())
    check(out.raceR1 and out.raceR1.fields.secs == 900, "faster clear with fewer optional bosses must be posted")

    -- Unlocks same-second re-share & re-add
    ns.setFeature(db.ui, "repdrive", true)
    local savedP = G.practice
    G.practice = {ulRep = {[ns.unlockKey("Timbermaw Hold")] = {standing = 5, have = 100, max = 6000}}}
    G.pvePost("udl.rep-drive", {name = "Timbermaw Hold", places = "Felwood", goal = 8})
    G.ulShare(true); G.ulShare(false); G.ulShare(true)
    G.practice = savedP
    local mine = ns.pvePart(db, "reps")[ns.lowName(pe.me)]
    check(mine and mine.standing == 5, "same-second rep re-share must take effect")

    -- Campfire extinguishing another member preserves officer's own campfire
    ns.setFeature(db.ui, "guildcamp", true)
    G.pvePost("udl.camp", {map = 1421, x = 0.4, y = 0.4, zone = "Silverpine Forest", at = now})
    ns.pvePart(db, "camps").vigil = {name = "Vigil", map = 1421, x = 0.5, y = 0.5, zone = "Silverpine Forest", at = now}
    G.ldCampOut(ns.pvePart(db, "camps").vigil)
    local keptOwn = false
    for _, raw in ipairs(ns.myPve(db, now)) do
        local rec = ns.decode(raw)
        if rec.schema == "udl.camp" and not rec.out then keptOwn = true end
    end
    check(keptOwn, "extinguishing guildmate campfire must keep own campfire")
end)

-- 18. Core module guards: Phylactery, Souls, Vows, Sacrifice hunt tally, Community/Social/Bonds/Hall, Group, Comfort, Intel, Ledger, Scribe, Features, GameTest, PANEL_FILES.
case("core_module_data_guards", function()
    local c = newClient("Rumor")
    local ns = c.ns
    local now = 1799161200

    -- Phylactery numeric strings
    local okPh, resPh = pcall(ns.phylWitness, {}, {kind = "party", place = "Scholomance", boss = "Darkmaster Gandling", made = "1000", first = "1000", finish = "1100"}, "Alder", "Alder", 1100)
    check(okPh and resPh == "no", "phylWitness survives numeric strings")

    -- Souls damaged times + monotonic day
    local dmgS = {times = {day = ns.dayKey(now)}}
    check(pcall(ns.soulTimesUsed, dmgS, "foe|alder", now) and pcall(ns.soulTimes, dmgS, "foe|alder", 1, now), "soulTimes survives damaged s.times")
    local s = {}
    check(ns.soulTimes(s, "foe|rowan", 1, now) == true and ns.soulTimes(s, "foe|rowan", 1, now - 86400) == false and ns.soulTimesUsed(s, "foe|rowan", now - 86400) == 1,
        "backward clock shift must not reset soulTimes")

    -- Vows damaged hand/offer
    local vdb = {vows = {hand = {}, offer = {}}}
    local okV, vb = pcall(ns.vowBook, vdb)
    check(okV and vb.hand == nil and vb.offer == nil, "vowBook clears damaged hand/offer")

    -- Sacrifice huntProgress respects storedAt and survives >300 kills
    local hdb = {path = {storedAt = 2000}}
    local ranks = {Alder = "Knight", Rowan = "Squire"}
    ns.huntKill(hdb, {name = "Bramble", raceToken = "Human", classToken = "PALADIN", zone = "Warsong Gulch"}, ranks, 1000)
    ns.recordHuntSacrifice(hdb, 1010, "emote")
    check(ns.huntProgress(hdb, "Human", "Squire").done == 0, "huntProgress ignores pre-Path kills")
    ns.huntKill(hdb, {name = "Thorn", raceToken = "Dwarf", classToken = "ROGUE", zone = "Warsong Gulch"}, ranks, 2005)
    ns.recordHuntSacrifice(hdb, 2010, "emote")
    for i = 1, 305 do
        ns.huntKill(hdb, {name = "Foe" .. i, raceToken = "Human", classToken = "WARRIOR", zone = "Warsong Gulch"}, ranks, 2100 + i)
        ns.recordHuntSacrifice(hdb, 2100 + i, "emote")
    end
    check(ns.huntProgress(hdb, "Dwarf", "Squire").done == 1, "rare race/class kill survives 300-entry ring buffer")

    -- Community, Social, Bonds, Hall
    check(pcall(ns.addNews, {news = {{key = "old"}}}, {key = "new", kind = "notice", text = "Hello", at = "2027-01-01T00:00:00Z"}), "addNews survives nil at")
    local okW, _, stalled = pcall(ns.watchList, {petitions = {p1 = {character = "Alder", receivedAt = 1000}}, members = {rowan = {entry = "bad-date"}}}, {Alder = {rank = "Squire"}, Rowan = {rank = "Squire"}}, nil, "2027-01-10")
    check(okW, "watchList survives nil nowSeconds")
    for _, x in ipairs(stalled) do check(x.name ~= "Rowan", "bad entry date must not report stalled") end
    check(pcall(ns.nextOathTime, "bad-date", 1800000000), "nextOathTime survives bad date")
    ns.catalog["TEST-WW-1"] = {name = "The Warden's Watch I", rank = "Squire", objectives = {"Save 35 guildmates"}}
    local bdb = {}
    for i = 1, 35 do ns.bonds(bdb).mine.saveLog[i] = {caller = "Alder", at = 2000 + i, how = "died"} end
    local blines = ns.bondLogLines(bdb, "TEST-WW-1", 1000)
    ns.catalog["TEST-WW-1"] = nil
    check(blines[1]:find(": 35", 1, true), "bondLogLines header reports full 35 count")
    check(pcall(ns.guildNotices, {guildNotices = {bad = {}}}, "2027-01-10"), "guildNotices survives nil postedAt")

    -- Group wing boss dedup
    check(not ns.handBossOK("Scarlet Monastery", "Custom Target", 7), "Scarlet Monastery has 7 unique bosses")
    check(not ns.handBossOK("Dire Maul", "Custom Target", 17), "Dire Maul has 17 unique bosses")
    check(not ns.handBossOK("Stratholme", "Custom Target", 12), "Stratholme has 12 unique bosses")

    -- Comfort own realm-suffixed echo
    local cdb = {}
    local cro = {["Alder-Realm"] = {rank = "Inner Council"}}
    ns.receive(cdb, ns.buildNews({key = "k1", kind = "notice", text = "Self test", at = "2027-01-01T00:00:00Z"}, "Alder-Realm"), "Alder-Realm", "Alder", cro)
    check(ns.heardAt(cdb, "news") == nil, "own realm-suffixed echo must not stamp Last heard")

    -- Intel non-string enemy
    check(ns.noteGank({}, {kind = "wraith", enemy = {}, zone = "Ashenvale", at = 1800000000}, "Alder", 1800000000) == nil, "noteGank rejects non-string enemy")
    check(pcall(ns.gankLabel, {by = "Alder", kind = "wraith", enemy = {}, at = 1800000000}), "gankLabel survives non-string enemy")

    -- Ledger storeJudgment
    local j = {status = "Verified", recordedAt = "2027-01-05T12:00:00Z"}
    check(pcall(ns.storeJudgment, {}, "Q1", j) and pcall(ns.storeJudgment, {judgments = {Q1 = {status = "Verified"}}}, "Q1", j), "storeJudgment guards missing table/recordedAt")

    -- Observer/Scribe/Features/GameTest damaged saves
    local odb = {logState = {}, log = {{id = "1", t = 1000, kind = "zone", detail = "Entered zone: Durotar"}}}
    local obs = ns.newObserver(odb, {now = function() return 1000 end, zone = function() return "Durotar" end, instance = function() return false end, group = function() return {} end, roster = function() return {} end, skills = function() return {Mining = 10} end})
    check(pcall(obs.onEvent, "ZONE_CHANGED_NEW_AREA") and pcall(obs.onEvent, "SKILL_LINES_CHANGED"), "observer survives damaged logState")
    check(pcall(ns.scribeNote, {}, "rite", {id = "r1", kept = {"a", "b", "c"}, cleared = true, with = {"Alder"}}, "Alder", 1800000000), "scribeNote survives missing cards/place")
    check(pcall(ns.foldAwayTrackers, {}, {"hunt"}, 1800000000), "foldAwayTrackers survives nil ui.trackers")
    local gtdb = {gameTest = {level = {}}}
    check(pcall(ns.gameTestNote, gtdb, "level", true), "gameTestNote survives missing yes/no")
    for _, k in ipairs({"whisper", "stranger", "bossevents"}) do
        ns.gameTestNote(gtdb, k, true, 1)
        check(pcall(ns.gameTestLine, gtdb, ns.GAME_TEST_BY[k]), "gameTestLine survives last on " .. k)
    end

    -- PANEL_FILES includes all Panel*.lua in TOC
    local listed = {}
    for _, f in ipairs(ns.PANEL_FILES) do listed[f] = true end
    local tf = assert(io.open("addon/UDLBlackLedger/UDLBlackLedger.toc", "rb"))
    local tocText = tf:read("*a"); tf:close()
    for line in tocText:gmatch("[^\r\n]+") do
        local pf = line:match("^(Panel[%w]*%.lua)$")
        if pf then check(listed[pf], "PANEL_FILES missing " .. pf) end
    end
end)

-- 19. Staged scrollText fail reset, missed test restores missedLast, PanelOrder/PanelCouncil damaged JSON, late seal retry hook.
case("ui_staging_council_and_late_seals", function()
    local c = newClient("Rumor")
    local ns, G, pe, db = c.ns, c.ns.panel, c.ns.panelEnv, c.ns.panelEnv.db

    -- Staged scrollText resets cache on error
    local linesA, linesB = {}, {}
    for i = 1, 55 do linesA[i] = "Alpha " .. i; linesB[i] = "Beta " .. i end
    local textA, textB = table.concat(linesA, "\n"), table.concat(linesB, "\n")
    local oldGetTime = c.env.GetTime
    c.env.GetTime = c.env.time
    G.startPacing()
    local draw = pe.scrollText(pe.frame, "TestStageReset", 0, 0)
    draw(textA)
    while G.fills and next(G.fills) do G.fillStep() end
    check(draw(nil, "rows")[1].text:GetText() == "Alpha 1", "initial staged draw")
    draw(textB)
    local fk = G.fills and next(G.fills)
    check(fk ~= nil, "staged fill queued")
    G.fills[fk].row = function() error("injected") end
    G.fillStep()
    draw(textB)
    while G.fills and next(G.fills) do G.fillStep() end
    c.env.GetTime = oldGetTime
    check(draw(nil, "rows")[1].text:GetText() == "Beta 1", "scrollText must recover after staged-fill error")

    -- /bl test missed restores missedLast
    local savedMissed = {"Bosses down: Baron Rivendare"}
    db.ui.missedLast = savedMissed
    ns.TEST_BY.missed.run()
    check(db.ui.missedLast == savedMissed and db.ui.missedLast[1] == "Bosses down: Baron Rivendare", "sample missed must not overwrite missedLast")

    -- PanelOrder / PanelCouncil damaged JSON
    db.petitions = {["vigil|Q1"] = {character = "Vigil", rank = "Squire", questId = "Q1", json = "null", examinations = {Morth = "{}", Bone = "123"}}}
    db.received = {d1 = {character = "Vigil", rank = "Squire", asCouncil = true, plan = "null"}}
    db.epics = {e1 = {character = "Vigil", mentor = "Morth", customization = "null", petition = "123"}}
    check(pcall(G.orderExamRows) and pcall(pe.describePetition, db.petitions["vigil|Q1"]) and pcall(G.lsCouncil, "council")
        and pcall(G.lsDeeds, "deeds") and pcall(G.lsTrials, "trials"), "council/order views survive damaged JSON")

    -- Held seal retry notifies ns.sealedLate for note-release
    local roster = {
        Grave = {rank = "Inner Council", seat = "Arch Lich"},
        Rumor = {rank = "Inner Council", seat = "Officer"},
        Hollow = {rank = "Inner Council", seat = "Officer"},
        Morth = {rank = "Knight"}, Vigil = {rank = "Squire"},
    }
    local sdb = {received = {}, seals = {}}
    local ts = c.env.time()
    local noteObj = {schema = "udl.ascension-mentor-note", version = 1,
        draft = {draftId = "D1", character = "Vigil", mentor = "Morth", rank = "Squire"},
        note = {mentor = "Morth", text = "Steady work.", recordedAt = ns.timestamp(ts - 100)}}
    local noteJson = ns.toJson(noteObj)
    local nid = ns.noteId(noteJson)
    local appr = ns.buildNoteApproval(noteJson, "Rumor", "REF-1", ts - 50)
    for _, s in ipairs({"Rumor", "Grave", "Hollow"}) do
        ns.receiveSeal(sdb, ns.decode(ns.buildSeal(appr, {Rumor = true, Grave = true, Hollow = true, Vigil = true}, ts - 50)), s, "Rumor", roster)
    end
    sdb.received.D1 = {character = "Vigil", rank = "Squire", asCouncil = true, note = noteJson, share = {id = nid, consent = true}}
    local late, oldLate = {}, ns.sealedLate
    ns.sealedLate = function(k, why) late[#late + 1] = {k, why} end
    local ruling = ns.buildRuling("Rumor", "Title", "Body", "Reason", false, ts - 10)
    for _, s in ipairs({"Rumor", "Grave", "Hollow"}) do
        ns.receiveSeal(sdb, ns.decode(ns.buildSeal(ruling, {Rumor = true, Grave = true, Hollow = true}, ts - 10)), s, "Rumor", roster)
    end
    ns.sealedLate = oldLate
    check(#late == 1 and late[1][1] == "note-release" and late[1][2] == noteJson, "held seal retry must trigger ns.sealedLate for note-release")
end)

-- 20. Guild bounty post-add split, SR+bonus attendance, Raid loot passed reserver, Phylactery chain-run, Epic carry-over, ferry combat guard.
case("bounty_raid_phyl_epic_ferry", function()
    local c = newClient("Rumor")
    local ns, G, env, db = c.ns, c.ns.panel, c.env, c.ns.panelEnv.db
    local T0 = 1800000000

    -- Guild bounty post-add gold excludes pre-add claim
    local crew = {Morth = {rank = "Knight"}, Rumor = {rank = "Inner Council"}, Vigil = {rank = "Squire"}, Bone = {rank = "Squire"}}
    local gbDb = {}
    local function gbTake(json, who) return ns.receiveGuildBounty(gbDb, json, ns.decode(json), who, "Vigil", crew, T0 + 1000) end
    gbTake(ns.buildGuildBounty({id = "GB-t", placer = "Morth", guild = "Silver Hand", gold = 10, shares = 2, at = T0}), "Morth")
    gbTake(ns.buildGbAdd("GB-t", "Rumor", 10, T0 + 250), "Rumor")
    gbTake(ns.buildGbClaim("GB-t", "Bone", "FoeOne", "Silver Hand", "Durotar", T0 + 300), "Bone")
    gbTake(ns.buildGbClaim("GB-t", "Vigil", "FoeTwo", "Silver Hand", "Durotar", T0 + 200), "Vigil")
    local parts, taken = ns.gbParts(gbDb.guildBounties["GB-t"])
    local pay = {}
    for i, cl in ipairs(taken) do pay[cl.by] = parts[i].gold end
    check(pay.Bone == 15 and pay.Vigil == 5, "post-add gold must not pay pre-add claim")

    -- SR+bonus honors Calendar attendance
    local srDb = {events = {["EV-1"] = {id = "EV-1", title = "Raid", startsAt = "2027-01-01 20:00", organizer = "Morth"}}}
    ns.pvePart(srDb, "rules")["EV-1"] = {rule = "srb", n = 1, bonus = 10, starts = "2027-01-01 20:00", org = "Morth", at = 1, log = {}}
    ns.pvePart(srDb, "reserves")["EV-1"] = {
        vigil = {who = "Vigil", items = {{item = "Blade", id = 5}}, when = "2027-01-01 12:00", at = 1},
        bone = {who = "Bone", items = {{item = "Blade", id = 5}}, when = "2027-01-01 12:00", at = 1},
    }
    check(ns.missedReserves(srDb, "Vigil", "Blade", 5, "2027-01-08 20:00") == 0, "no attendance still 0")
    local attJson = ns.buildAttendance({event = srDb.events["EV-1"], by = "Morth", present = {"Morth", "Vigil"}})
    ns.receiveHall(srDb, attJson, ns.decode(attJson), "Morth", "Vigil", crew)
    check(ns.missedReserves(srDb, "Vigil", "Blade", 5, "2027-01-08 20:00") == 1 and ns.missedReserves(srDb, "Bone", "Blade", 5, "2027-01-08 20:00") == 0,
        "srb bonus must honor Calendar attendance")

    -- Raid loot passed reserver sorts below active bidders and doesn't hide tie
    local rlDb = {}
    ns.pvePart(rlDb, "rules")["EV-sr"] = {rule = "sr", n = 1, bonus = 0, starts = "2027-01-15 20:00", org = "Morth", at = 1, log = {}}
    ns.pvePart(rlDb, "reserves")["EV-sr"] = {
        vigil = {who = "Vigil", items = {{item = "Blade", id = 5}}, when = "2027-01-15 10:00", at = 1},
        morth = {who = "Morth", items = {{item = "Blade", id = 5}}, when = "2027-01-15 10:00", at = 1},
        bone = {who = "Bone", items = {{item = "Blade", id = 5}}, when = "2027-01-15 10:00", at = 1},
    }
    local up = {token = 1, rule = "sr", event = "EV-sr", item = "Blade", id = 5, need = {vigil = false}, rolls = {vigil = 95, morth = 80, bone = 80}, votes = {}}
    local rows, tie = ns.raidRank(rlDb, up, {"Vigil", "Morth", "Bone"})
    check(rows[3].who == "Vigil" and rows[3].passes == true and tie == true and rows[1].again and rows[2].again and G.rlSure(rows[3], up) == false,
        "passed reserver must sort last and not suppress active tie")

    -- Phylactery chain-run within 10 min
    local pw = {}
    local r1 = ns.phylLog(pw, "Shadowfang Keep", "party", T0)
    ns.phylLogGroup(r1, {{name = "Vigil"}}, T0)
    r1.bosses["Rethilgore"], r1.bosses["Archmage Arugal"], r1.over, r1.to = T0 + 100, T0 + 300, T0 + 300, T0 + 310
    local r2 = ns.phylLog(pw, "Shadowfang Keep", "party", T0 + 360, true)
    ns.phylLogGroup(r2, {{name = "Vigil"}}, T0 + 360)
    ns.phylLogGroup(r2, {{name = "Vigil"}}, T0 + 550)
    r2.bosses["Baron Silverlaine"], r2.bosses["Archmage Arugal"] = T0 + 450, T0 + 550
    check(ns.phylWitness(pw, {kind = "party", place = "Shadowfang Keep", made = T0 + 340, first = T0 + 370, finish = T0 + 550, boss = "Archmage Arugal"}, "Vigil", "Vigil", T0 + 560) == "ok",
        "chain-run within 10 min must confirm")

    -- Epic out-of-order judgment & Path switch carry-over
    local epicId
    for id, q in pairs(ns.catalog) do if q.category == "Epic" then epicId = id; break end end
    local roE = {Rumor = {rank = "Inner Council", seat = "Officer"}, Morth = {rank = "Knight"}, Vigil = {rank = "Squire"}}
    local cust = {schema = "udl.epic-customization", version = 1, draftId = "P1", character = "Vigil", mentor = "Morth", questId = epicId}
    local rev = {schema = "udl.epic-review", version = 1, status = "Approved", favorAwarded = false,
        customization = cust, review = {role = "Inner Council", reviewer = "Rumor", reference = "R1", notes = "Ok.", recordedAt = ns.timestamp(T0)}}
    local pkt = {schema = "udl.epic-petition", version = 1, character = "Vigil", evidence = "Done", review = rev}
    local jJson = ns.toJson({schema = "udl.epic-judgment", version = 1, status = "Verified", favorAwarded = false,
        packet = pkt, review = {role = "Inner Council", reviewer = "Rumor", reference = "J1", notes = "Ok.", recordedAt = ns.timestamp(T0 + 100)}})
    local cdbE = {epics = {}}
    check(ns.receiveEpic(cdbE, jJson, ns.decode(jJson), "Rumor", "Rumor", roE) == "epic" and type(cdbE.epics.P1.customization) == "string",
        "out-of-order epic-judgment must populate customization")
    local sdbE = {path = {id = "P1", rank = "Squire", character = "Vigil", quests = {}}, epics = {}}
    check(ns.receiveEpic(sdbE, jJson, ns.decode(jJson), "Rumor", "Vigil", roE) == "epic" and sdbE.epicVerified, "epic verified")
    ns.storePath(sdbE, {id = "P2", rank = "Squire", character = "Vigil", quests = {}})
    local eCred = ns.buildEpicCredit(jJson, {reviewer = "Rumor", reference = "C1"})
    check(ns.receive(sdbE, eCred, "Rumor", "Vigil", roE, true) == "credit" and sdbE.epicCredit and sdbE.epicCredit.favor == 100,
        "100 Epic Favor credit must succeed after Path switch")

    -- Ferry combat guard & questInvite pcall
    local called = 0
    local oldLock, oldInv, oldParty, oldAuto = env.InCombatLockdown, env.InviteUnit, env.C_PartyInfo, db.ui.ferryAuto
    env.InCombatLockdown = function() return true end
    env.InviteUnit = function() called = called + 1 end
    env.C_PartyInfo = nil
    ns.ferryAsks.Bone = {zone = "Durotar", at = env.time()}
    db.ui.ferryAuto = true
    G.onFerryAsk("Bone")
    check(called == 0 and ns.ferryAsks.Bone ~= nil, "onFerryAsk must not invite in combat")
    local okF, errF = pcall(G.ferryInvite, "Bone")
    check(not okF and tostring(errF):find("out of combat", 1, true) and called == 0, "ferryInvite must refuse in combat")
    env.InCombatLockdown = function() return false end
    env.C_PartyInfo = {InviteUnit = function() error("invite rejected") end}
    local okQ, msgQ = pcall(G.questInvite, "Alder")
    env.InCombatLockdown, env.InviteUnit, env.C_PartyInfo, db.ui.ferryAuto = oldLock, oldInv, oldParty, oldAuto
    check(okQ and tostring(msgQ):find("Could not invite", 1, true), "questInvite must catch InviteUnit errors")
end)

-- 21. Practice heardLate preservation, Search phylactery pcall, damaged saved readers, recovery with departed signer, Warden's Watch chain, Season titles.
case("practice_search_recovery_and_seasons", function()
    local c = newClient("Rumor")
    local ns, G, pe, db = c.ns, c.ns.panel, c.ns.panelEnv, c.ns.panelEnv.db

    -- Practice end preserves unread heardLate
    local got, realEv = 0, pe.frame:GetScript("OnEvent")
    pe.frame:SetScript("OnEvent", function(self, ev, pfx, txt, ch, who)
        if ev == "CHAT_MSG_ADDON" and not G.practice and txt:find("^TEST:") then got = got + 1; return end
        return realEv(self, ev, pfx, txt, ch, who)
    end)
    check(G.startPractice("Initiate"), "start practice 1")
    for i = 1, ns.PRACTICE_HEARD_STEP + 5 do G.practiceHeard(ns.PREFIX, "TEST:1:" .. i, "GUILD", "Grave") end
    check(G.endPractice(), "end practice 1")
    G.practiceRead()
    check(G.startPractice("Initiate"), "start practice 2")
    for i = 1, 3 do G.practiceHeard(ns.PREFIX, "TEST:2:" .. i, "GUILD", "Grave") end
    check(G.endPractice(), "end practice 2")
    G.practiceRead(true)
    pe.frame:SetScript("OnEvent", realEv)
    check(got == ns.PRACTICE_HEARD_STEP + 8, "practice replay must keep buffered messages: got " .. got)

    -- Search phylactery does not crash when feature off
    ns.setFeature(db.ui, "phylactery", false)
    check(pcall(G.findGo, {kind = "Do", key = "phylactery"}), "Search phylactery must not crash when off")

    -- Damaged saved tables across readers
    local dmg = {
        banner = {by = "Vigil"},
        attendance = {e1 = {names = {vigil = "Vigil"}}},
        intel = {ganks = {{by = "Vigil"}}},
        proofs = {"bad"},
        pve = {mine = {["udl.raid-plan|1"] = {json = "{}"}}, plans = {e1 = {event = "e1"}}},
    }
    ns.mendSaved(dmg)
    check(pcall(ns.bannerNow, dmg, 1000) and pcall(ns.attendedBy, dmg, "Vigil", "2026-12-20")
        and pcall(ns.gankMarks, dmg, 1000, 86400) and pcall(ns.proofsFor, dmg, "UDL-I-0016")
        and pcall(ns.myPve, dmg, 1000) and pcall(ns.benchOwed, dmg, "Vigil", "2026-12-20 20:00"),
        "all saved readers must survive damaged records")

    -- Recovery replays historical approval even if original signer left guild or stepped down
    local now = c.env.time()
    local plan = makeInitPlan(ns, "Vigil", now - 5000)
    local approval = ns.buildDecision(plan, nil, {outcome = "Approved", reference = "R-1", notes = "ok", reviewer = "Former", now = now - 100})
    local bundle = '{"schema":"udl.recover-bundle","version":1,"character":"Vigil","records":[' .. ns.quote(approval) .. ']}'
    for _, ro in ipairs({
        {Vigil = {rank = "Initiate"}, Grave = {rank = "Inner Council", seat = "Arch Lich"}, Rumor = {rank = "Inner Council", seat = "Officer"}},
        {Vigil = {rank = "Initiate"}, Grave = {rank = "Inner Council", seat = "Arch Lich"}, Rumor = {rank = "Inner Council", seat = "Officer"}, Former = {rank = "Knight"}},
    }) do
        local rdb = {judgments = {}, recovery = {askedAt = now - 60}}
        ns.receive(rdb, bundle, "Rumor", "Vigil", ro)
        local k, n = ns.receive(rdb, bundle, "Grave", "Vigil", ro)
        check(k == "recover-bundle" and n == 1 and rdb.path ~= nil, "consensus-confirmed historical approval must restore")
    end

    -- Warden's Watch II-V prerequisite chain
    for _, pair in ipairs({{"UDL-SE-0380","UDL-SE-0379"},{"UDL-SE-0381","UDL-SE-0380"},{"UDL-SE-0382","UDL-SE-0381"},{"UDL-SE-0383","UDL-SE-0382"}}) do
        check(ns.catalog[pair[1]].after == pair[2] and not ns.treeChainOk(pair[1], {}), "missing after on " .. pair[1])
    end

    -- Spider of the Dead survives lure pruning
    local ldb = {}
    for i = 1, ns.LURE_MARK do
        local at = now + i * 2 * 86400
        local id = "vigil:" .. at
        ns.bonds(ldb).lures[id] = {id = id, leader = "Vigil", zone = "Hillsbrad", spot = "Road", at = at,
            bait = "Vigil", snares = {"Morth"}, bite = {at = at, biters = {Foe = true}, fell = {Foe = at + 10}}}
        ns.lureTick(ldb, at + ns.LURE_SNAP + 1)
    end
    local afterPrune = now + (ns.LURE_MARK + 2) * 2 * 86400
    ns.lureTick(ldb, afterPrune)
    check(ns.titleConfirmed(ldb, "Vigil", "Spider of the Dead", afterPrune), "Spider of the Dead must persist after lure pruning")

    -- Nemesis Breaker preserves tierAtEnd on Hunted catch-up snapshot
    local roH = {Rumor = {rank = "Inner Council", seat = "Officer"}, Morth = {rank = "Knight"}}
    local offDb = {hunted = {latest = now, foes = {}, skulls = {{name = "Foeone", peak = 4, kills = 5, falls = 1, final = "Vigil", tierAtEnd = 4, zone = "Durotar", at = now - 10}}}}
    local cuDb = {hunted = {latest = 0, asked = now - 5, foes = {}, skulls = {}}}
    local snap = ns.decode(ns.huntedSnapshot(offDb, "Rumor", "Morth", now))
    check(ns.receiveHunted(cuDb, snap, "Rumor", "Morth", roH, now) == "hunted-ladder" and ns.titleConfirmed(cuDb, "Vigil", "Nemesis Breaker", now),
        "Nemesis Breaker must confirm after Hunted catch-up")

    -- Week 4 Landholder credits Season 1, not Season 2
    local v = newClient("Vigil")
    local vG, vNs, vDb = v.ns.panel, v.ns, v.ns.panelEnv.db
    local w4 = vNs.SEASON_ONE + 3 * vNs.WEEK
    local rollover = vNs.SEASON_ONE + 4 * vNs.WEEK + 60
    vNs.seasonInfo(vDb, 1).name = "Season of the Iron Crown"
    vNs.seasonInfo(vDb, 2).name = "Season of the Ash"
    local g = vNs.grounds(vDb)
    g.picks[tostring(w4)] = {zones = {"Hillsbrad"}}
    local fighters = {Vigil = true}
    for i = 1, vNs.GROUND_HOLD.members do fighters["Mate" .. i] = true end
    g.weeks[tostring(w4)] = {zones = {Hillsbrad = {kills = vNs.GROUND_HOLD.kills, deaths = 0, fighters = fighters, presence = {Vigil = 10}}}}
    local oldSrv = v.env.GetServerTime
    v.env.GetServerTime = function() return rollover end
    v.env.time = function() return rollover end
    vG.groundsAt = nil
    vG.groundsTick()
    v.env.GetServerTime = oldSrv
    check((vDb.marks.seasons[1] and vDb.marks.seasons[1].landholder or 0) == 1 and (vDb.marks.seasons[2] and vDb.marks.seasons[2].landholder or 0) == 0,
        "Week 4 Landholder must credit Season 1")
    check(vNs.titleConfirmed(vDb, "Vigil", "Landholder of the Iron Crown", rollover), "Season 1 Landholder title must confirm")
end)

-- 22. Blood Moon midnight, benchOwed determinism, learn-join keep, Rise per-zone, Lean officers/alts, back-to-back Premade, Fillin/Gather server time, Blooding catch-up, Practice event isolation, Questie async/dungeon pins.
case("world_events_and_practice_isolation", function()
    local c = newClient("Rumor")
    local ns, G, env, pe, db = c.ns, c.ns.panel, c.env, c.ns.panelEnv, c.ns.panelEnv.db

    -- Blood Moon across UTC midnight
    local bmDb = {}
    local roB = {Alder = {rank = "Inner Council", seat = "Officer"}, Bramble = {rank = "Inner Council", seat = "Officer"}}
    local preMid, postMid = 86400 * 20000 - 900, 86400 * 20000 + 300
    local bm1 = ns.buildBloodMoon("Alder", preMid)
    check(ns.receiveBloodMoon(bmDb, bm1, ns.decode(bm1), "Alder", roB, preMid) == "bloodmoon", "pre-midnight Blood Moon")
    ns.bloodMoonKill(bmDb, "Cinder", preMid + 60, "cinder|foe|1")
    local bm2 = ns.buildBloodMoon("Bramble", postMid)
    check(not ns.receiveBloodMoon(bmDb, bm2, ns.decode(bm2), "Bramble", roB, postMid) and bmDb.bloodMoon.at == preMid and bmDb.bloodMoon.kills.Cinder == 1,
        "active pre-midnight Blood Moon must not be overwritten after 00:00 UTC")

    -- benchOwed deterministic tie-break
    local k1, k2
    for i = 1, 20 do
        local a, b = "EV-split-a-" .. i, "EV-split-b-" .. i
        local t1, t2 = {}, {}
        t1[a], t1[b] = 1, 2; t2[b], t2[a] = 2, 1
        if next(t1) ~= next(t2) then k1, k2 = a, b; break end
    end
    local p1 = {event = k1, starts = "2027-01-10 20:00", raid = {"Alder"}, groups = {}, bench = {}, will = {}}
    local p2 = {event = k2, starts = "2027-01-10 20:00", raid = {}, groups = {}, bench = {"Alder"}, will = {}}
    local bd1, bd2 = {pve = {plans = {}}}, {pve = {plans = {}}}
    bd1.pve.plans[k1], bd1.pve.plans[k2] = p1, p2
    bd2.pve.plans[k2], bd2.pve.plans[k1] = p2, p1
    check(ns.benchOwed(bd1, "Alder", "2027-01-11 20:00") == ns.benchOwed(bd2, "Alder", "2027-01-11 20:00"),
        "benchOwed must be deterministic on tied starts")

    -- learn-join survives >24h for scheduled learning runs
    local t0, day = 1800000000, 86400
    local tDb, lateDb = {}, {}
    local roL = {Alder = {rank = "Squire"}, Bramble = {rank = "Knight"}}
    local runRec = {schema = "udl.learn-run", version = 1, by = "Alder", role = "Tank", place = "Stratholme", event = "EV-learn", starts = "2027-01-14 20:00", ends = t0 + 3 * day + 14400, at = t0}
    local joinRec = {schema = "udl.learn-join", version = 1, by = "Bramble", to = "Alder", of = t0, how = "teach", runs = 3, at = t0 + 10}
    ns.receivePve(tDb, ns.toJson(runRec), runRec, "Alder", "Bramble", roL, t0)
    ns.receivePve(tDb, ns.toJson(joinRec), joinRec, "Bramble", "Bramble", roL, t0 + 10)
    ns.pveKeep(tDb, ns.toJson(joinRec), joinRec, t0 + 10)
    local tLate = t0 + 25 * 3600
    ns.receivePve(lateDb, ns.toJson(runRec), runRec, "Alder", "Cinder", roL, tLate)
    local sentL = ns.myPve(tDb, tLate)
    check(#sentL == 1, "learn-join must still resend after 24h")

    -- Rise per-zone countdowns
    local rDb = {}
    local z1 = {mapID = 1424, x = 0.5, y = 0.5, zone = "Hillsbrad Foothills"}
    local z2 = {mapID = 1434, x = 0.3, y = 0.3, zone = "Stranglethorn Vale"}
    local function sendR(who, kind, spot, more)
        local r = {mapID = spot.mapID, x = spot.x, y = spot.y, zone = spot.zone}
        for k, v in pairs(more or {}) do r[k] = v end
        return ns.receiveRise(rDb, ns.decode(ns.buildRise(who, kind, r, 1000)), who, roL, 1000)
    end
    check(sendR("Alder", "dead", z1) == "rise" and sendR("Bramble", "dead", z2) == "rise", "dead registered")
    check(sendR("Alder", "count", z1, {ends = 1010}) == "rise" and sendR("Bramble", "count", z2, {ends = 1012}) == "rise",
        "Rise countdowns in separate zones must not block each other")
    check(sendR("Alder", "stop", z1) == "rise", "first zone owner can stop countdown")

    -- Lean warns on <2 active seated Officers and counts active Knight alts
    local ldb = {alts = {breeze = "Alder", flint = "Cinder"}}
    local lro = {
        Alder = {rank = "Inner Council", rankName = "Officer", seat = "Officer", daysAway = 60},
        Breeze = {rank = "Inner Council", rankName = "Officer", seat = "Officer", online = true},
        Dusk = {rank = "Inner Council", rankName = "Officer", unlisted = "Officer", online = true},
        Cinder = {rank = "Knight", class = "Priest", daysAway = 60},
        Flint = {rank = "Knight", class = "Priest", online = true},
        Ember = {rank = "Squire", class = "Priest", online = true},
    }
    local list, none = ns.leanOn(ldb, lro, 2000, "Breeze")
    local by = {}
    for _, x in ipairs(list) do by[x.key] = x end
    check(by.seals ~= nil and by["class:Priest"] ~= nil and #none == 0, "leanOn warns on 1 seated Officer and counts active alts")

    -- Back-to-back BG Premade Check
    local tBG = 20000
    local oldT, oldW, oldPvp, oldFac = env.time, env.GetBattlefieldWinner, env.C_PvP, env.UnitFactionGroup
    env.time = function() return tBG end
    env.UnitFactionGroup = function() return "Horde" end
    env.GetBattlefieldWinner = function() return nil end
    env.C_PvP = {GetScoreInfo = function(i) return i <= 2 and {name = "FoeA" .. i, faction = 1} or nil end}
    env.game.inInstance, env.game.kind, env.game.zone = true, "pvp", "Warsong Gulch"
    ns.setFeature(db.ui, "likely", true)
    G.likelyAt, G.matchOver, G.recapDone, db.likely = nil, nil, nil, nil
    G.likelyTick()
    G.matchOver = true; tBG = tBG + 6; G.likelyTick()
    G.matchOver, G.recapDone = nil, nil
    env.C_PvP = {GetScoreInfo = function(i) return i <= 2 and {name = "FoeB" .. i, faction = 1} or nil end}
    tBG = tBG + 2; G.onZone()
    tBG = tBG + 4; G.likelyTick()
    env.time, env.GetBattlefieldWinner, env.C_PvP, env.UnitFactionGroup = oldT, oldW, oldPvp, oldFac
    check(#db.likely.matches == 1 and db.likely.now and not db.likely.now.over and db.likely.now.names.foeb1,
        "back-to-back BG must archive BG #1 and track BG #2")

    -- Fillin & Gather validate against GetServerTime
    local srv = 1800000000
    local oT2, oS2 = env.time, env.GetServerTime
    env.time = function() return srv - 360 end
    env.GetServerTime = function() return srv end
    local fgDb = {}
    local fk = ns.receive(fgDb, ns.buildFill("Alder", "ask", "Molten Core", "Healer", 0, srv), "Alder", "Bramble", roL)
    local gk = ns.receive(fgDb, ns.buildGather("Alder", "ask", 176, "Elite Task", srv), "Alder", "Bramble", roL)
    env.time, env.GetServerTime = oT2, oS2
    check(fk == "fillin" and gk == "gather", "fillin and gather must validate against GetServerTime")

    -- Blooding catch-up after one Recruit promotes & recruit dedup
    local bK, bT = {}, {}
    local roStart = {Flint = {rank = "Knight"}, Alder = {rank = "Recruit"}, Bramble = {rank = "Recruit"}}
    local bJson = ns.buildBlooding("Flint", {"Alder", "Bramble"}, "", t0)
    ns.receiveBlooding(bK, ns.decode(bJson), "Flint", roStart, t0)
    local roLater = {Flint = {rank = "Knight"}, Alder = {rank = "Initiate"}, Bramble = {rank = "Recruit"}}
    for _, j in ipairs(ns.myBloodingRecords(bK, "Flint", t0 + 2400)) do
        check(ns.receiveBlooding(bT, ns.decode(j), "Flint", roLater, t0 + 2400) ~= nil, "Blooding catch-up must survive promotion of one Recruit")
    end
    local dupB = '{"schema":"udl.blooding","version":1,"id":"BL-flint-dup","by":"Flint","recruits":["Bramble","Bramble"],"shepherd":"","at":' .. t0 .. "}"
    check(ns.receiveBlooding(bT, ns.decode(dupB), "Flint", roLater, t0) == "blooding" and #bT.bloodings["BL-flint-dup"].recruits == 1,
        "Blooding must deduplicate recruits")

    -- Practice event isolation & planCleared cleanup
    G.huntedAsked = nil
    check(G.startPractice("Bonewick"), "start practice")
    G.bookEvent(nil, "GUILD_ROSTER_UPDATE")
    check(not G.huntedAsked, "GUILD_ROSTER_UPDATE in Practice must not latch real G.huntedAsked")
    G.planCleared = {picks = {["UDL-test"] = true}, choices = {}}
    check(G.playAs("Mournel") and G.planCleared == nil, "switching Practice persona must clear G.planCleared")
    G.planCleared = {picks = {["UDL-practice"] = true}, choices = {}}
    check(G.endPractice() and G.planCleared == nil and not G.huntedAsked, "leaving Practice must not leak planCleared or huntedAsked")

    -- Questie async empty cache & {-1, -1} dungeon pins
    local oldQL, oldMap = env.QuestieLoader, env.C_Map
    local pointers = {}
    local qdb = {
        QuestPointers = pointers,
        QueryQuestSingle = function(_, f) return f == "zoneOrSort" and 2057 or nil end,
        QueryNPCSingle = function(_, f) return f == "name" and "Keeper Ash" or (f == "spawns" and {[2057] = {{-1, -1}}} or nil) end,
    }
    env.QuestieLoader = {ImportModule = function(_, m) return m == "QuestieDB" and qdb or {GetUiMapIdByAreaId = function() return 1423 end} end}
    env.C_Map = {GetAreaInfo = function() return "Scholomance" end}
    G.questieMods, G.questieIndex, G.questieCount = nil, nil, nil
    check(next(G.questiePlaces()) == nil, "empty before async load")
    pointers[5501] = 1
    local idx = G.questiePlaces()
    local npc = G.questieNpc({{9999}})
    env.QuestieLoader, env.C_Map = oldQL, oldMap
    G.questieMods, G.questieIndex, G.questieCount = nil, nil, nil
    check(idx.scholomance and idx.scholomance[1] == 5501, "questiePlaces must rebuild after empty async load")
    check(npc and npc.name == "Keeper Ash" and npc.zone == "Scholomance" and npc.pin == nil, "questieNpc must not emit {-1,-1} pins")
end)

-- 23. HBD single bad mapID, newsLocal/DST/battleStart/server-time skew, Save-to-Inbox.html, seatList/evidenceCodes, firstrun multi-day, tourney duplicates, typedAfter, UTF-8 IDs, mercy realm day.
case("map_time_inbox_integrity_duels_utf8", function()
    local c = newClient("Aldric")
    local ns, G, env, pe, db = c.ns, c.ns.panel, c.env, c.ns.panelEnv, c.ns.panelEnv.db

    -- HBD skips single unmappable mapID without wiping other pins
    local added, cleared = {}, 0
    local pins = {
        RemoveAllWorldMapIcons = function() added = {}; cleared = cleared + 1 end,
        RemoveAllMinimapIcons = function() end,
        AddWorldMapIconMap = function(_, _, _, mapID) if mapID == 99999 then return false end added[mapID] = true; return true end,
        AddMinimapIconMap = function(_, _, _, mapID) return mapID ~= 99999 end,
    }
    local oldLib = env.LibStub
    env.LibStub = function(k) return k == "HereBeDragons-Pins-2.0" and pins or {GetPlayerWorldPosition = function() return 1, 2 end} end
    G.gm.setMember("Bram", {mapID = 1413, x = 0.5, y = 0.5, class = "MAGE", level = 60, at = env.time()})
    G.gm.setMember("Corvus", {mapID = 99999, x = 0.5, y = 0.5, class = "WARRIOR", level = 60, at = env.time()})
    G.paintMap()
    check(G.mapVia == "HereBeDragons" and added[1413] == true, "mappable guildmate stays pinned")
    local beforeClr = cleared
    G.paintMap()
    env.LibStub = oldLib
    check(cleared == beforeClr, "no 2s redraw thrashing on unchanged positions")

    -- newsLocal DST accuracy & battleStart sub-minute truncation
    local realDate, realTime = env.date, env.time
    local July1Utc = ns.whenToMinutes("2026-07-01 05:30") * 60
    env.time = function(t)
        if type(t) ~= "table" then return July1Utc end
        local utc = ns.whenToMinutes(("%04d-%02d-%02d %02d:%02d"):format(t.year, t.month, t.day, t.hour, t.min)) * 60 + (t.sec or 0)
        return utc - ((t.isdst == false) and -6 * 3600 or -5 * 3600)
    end
    env.date = function(fmt, ts)
        ts = ts or July1Utc
        if fmt:sub(1, 1) == "!" then local u = realDate(fmt, ts); if type(u) == "table" then u.isdst = false end return u end
        return realDate("!" .. fmt, ts - 5 * 3600)
    end
    local nDay, nHm = G.newsLocal("2026-07-01T05:30:00.000Z")
    env.date, env.time = realDate, realTime
    check(nDay == "2026-07-01" and nHm == "00:30", "newsLocal DST accuracy: got " .. tostring(nDay) .. " " .. tostring(nHm))

    local realSrv, realRealm = G.serverNow, G.realmNow
    G.serverNow = function() return 1767225645 end
    G.realmNow = function() return "2026-01-01 00:00" end
    local bStart = G.battleStart("2026-01-01 01:00")
    G.serverNow, G.realmNow = realSrv, realRealm
    check(bStart == 1767229200, "battleStart must truncate sub-minute seconds")

    -- Server-time vs local-time skew in Grounds, WarEvent, SeasonSet, Wardens
    local reset = ns.SEASON_ONE
    local oT, oS = env.time, env.GetServerTime
    env.time = function() return reset - 120 end
    env.GetServerTime = function() return reset + 120 end
    local roS = {Aldric = {rank = "Inner Council", seat = "Officer"}, Bram = {rank = "Knight"}}
    local pkJ = ns.buildGroundsPick("Aldric", {"Hillsbrad Foothills", "Ashenvale", "Silithus"}, env.GetServerTime())
    check(ns.receive({}, pkJ, "Aldric", "Aldric", roS) == "grounds-pick", "grounds-pick uses server time")
    local srv = 1800000000
    env.GetServerTime = function() return srv end
    env.time = function() return srv - 7200 end
    local oDb = {}
    ns.games(oDb).oracle.o1 = {id = "o1", type = "bane", subject = "Dusk", at = srv - 600, closes = srv + 3600, stakes = {}}
    ns.receive(oDb, ns.buildWarEvent("Bram", "kill", "Dusk", "MAGE", "Ashenvale", srv, "FoeGuild"), "Bram", "Aldric", roS)
    check(ns.games(oDb).oracle.o1.fell == srv, "war-event oracle uses server time")
    local boundary = ns.SEASON_ONE + 4 * ns.WEEK
    env.GetServerTime = function() return boundary - 120 end
    env.time = function() return boundary + 120 end
    check(ns.receive({}, ns.buildSeasonSet("Aldric", ns.season(env.GetServerTime()).n, "Iron Tide", "kills", 50, env.GetServerTime()), "Aldric", "Aldric", roS) == "season-set",
        "season-set uses server time")
    local wDb = {}
    ns.bonds(wDb).wardens.aldric = {name = "Aldric", since = boundary - 1000, saves = 0, answers = 0}
    env.GetServerTime = function() return boundary end
    env.time = function() return boundary + ns.WARDEN_STAND + 60 end
    ns.receive(wDb, ns.buildBond("Aldric", "watch", {till = boundary + ns.WARDEN_STAND}, boundary), "Aldric", "Aldric", roS)
    env.time, env.GetServerTime = oT, oS
    check(wDb.bonds.wardens.aldric.till == boundary + ns.WARDEN_STAND, "warden watch uses server time")

    -- DST 23h day arithmetic
    local springUtc = ns.whenToMinutes("2026-03-08 08:00") * 60
    local function offAt(ts) return ts >= springUtc and -5 * 3600 or -6 * 3600 end
    env.date = function(fmt, ts)
        ts = ts or springUtc
        if fmt:sub(1, 1) == "!" then return realDate(fmt, ts) end
        return realDate("!" .. fmt, ts + offAt(ts))
    end
    G.offsetKept = nil
    local at0400 = ns.whenToMinutes("2026-03-08 09:00") * 60
    local midMar8 = ns.whenToMinutes("2026-03-08 06:00") * 60
    local midMar9 = ns.whenToMinutes("2026-03-09 05:00") * 60
    local at0100 = ns.whenToMinutes("2026-03-08 07:00") * 60
    local ds, tm = G.dayStart(at0400), G.toMidnight(at0100)
    local _, _, dEnd = ns.dailyDay({}, at0100)
    env.date = realDate; G.offsetKept = nil
    check(ds == midMar8 and tm == midMar9 - at0100 and dEnd == midMar9, "DST 23h dayStart/toMidnight/dailyDay accuracy")

    -- Save-to-Inbox.html CSS and schemas
    local hf = assert(io.open("addon/Save-to-Inbox.html", "rb"))
    local html = hf:read("*a"); hf:close()
    local css = assert(html:match("<style>(.-)</style>"))
    check(not css:find("%. [A-Z][a-z%-]+:") and html:find("udl%.ascension%-plan") and html:find("udl%.ascension%-mentor%-note"),
        "Save-to-Inbox.html CSS and supported schemas")

    -- Damaged seatList & decoy evidence code
    local slDb = {seatList = {officers = "bad"}}
    ns.mendSaved(slDb)
    check(slDb.seatList == nil, "mendSaved drops damaged seatList")
    local roI = {Aldric = {rank = "Inner Council", seat = "Arch Lich"}, Bram = {rank = "Inner Council", seat = "Officer"}, Corvus = {rank = "Inner Council", seat = "Officer"}}
    local sj = ns.buildSeatList({archLich = "Aldric", officers = {"Bram", "Corvus"}, reference = "BL-1", by = "Aldric", clock = 1800000000})
    check(pcall(ns.receiveSeatList, {seatList = {}}, sj, ns.decode(sj), "Aldric", roI, true), "receiveSeatList survives empty seatList")
    check(pcall(ns.applySeats, {seatList = {officers = "bad"}}, roI) and roI.Bram.seat == "Officer", "applySeats ignores damaged seatList")
    local p1 = {character = "Dusk", questId = "Q1", json = '{"evidence":"Evidence code: UDL-AAA11"}'}
    local p2 = {character = "Dusk", questId = "Q2", json = '{"evidence":"Evidence code: UDL-DECOY\\nEvidence code: UDL-AAA11"}'}
    local dupFound = false
    for _, l in ipairs(ns.integrityReport({}, p2, {p1, p2}, roI)) do if l:find("DUPLICATE: code UDL%-AAA11") then dupFound = true end end
    check(dupFound, "decoy first line must not hide reused evidence code")

    -- Multi-day partial firstrun settlement consumes FIRST_RUNS_DAY once
    local d2, d3 = 1800000000, 1800086400
    local curD = d2
    local oSrvF, oAddF = env.GetServerTime, G.addRunSouls
    env.GetServerTime = function() return curD end
    local sf = ns.souls(db)
    sf.owed, sf.times, sf.room = nil, nil, nil
    ns.soulsOwe(sf, "first|bram|dm|damage", 10, "First run bonus", "firstrun", 555)
    G.addRunSouls = function(n) return math.min(n, 4) end
    G.soulsSettle()
    curD = d3
    G.addRunSouls = function(n) return n end
    G.soulsSettle()
    local usedD3 = ns.soulTimesUsed(sf, "firstrun", d3)
    env.GetServerTime, G.addRunSouls = oSrvF, oAddF
    check(usedD3 == 0, "multi-day firstrun settlement must not consume day-3 slot")

    -- Tournament duplicate fighters & simultaneous matches
    local roT = {Aldric = {rank = "Knight"}, Bram = {rank = "Squire"}, Corvus = {rank = "Squire"}, Dusk = {rank = "Squire"}, Ember = {rank = "Squire"}}
    check(ns.receiveTourneyState({}, {schema = "udl.tourney-state", version = 1, id = "TR-aldric-1", by = "Aldric", name = "Cup", format = "single", bestOf = 1, rule = "", place = "Arena", at = 1000, started = true, fighters = {"Bram", "Bram", "Corvus", "Corvus"}, won = {"1-1=Bram", "1-2=Corvus"}}, "Aldric", roT, 1010, "Bram") == nil,
        "duplicate fighters in tourney-state must be rejected")
    local tObj = {id = "TR-aldric-2", organizer = "Aldric", name = "Cup", format = "single", bestOf = 1, state = "Running", at = env.time(),
        fighters = {"Bram", "Corvus", "Dusk", "Ember"}, losses = {}, rounds = {{{id = "1-1", a = "Bram", b = "Corvus"}, {id = "1-2", a = "Dusk", b = "Ember"}}}}
    ns.tourneys(db)[tObj.id] = tObj
    pe.roster = roT; G.cupWins, G.cupMatch = {}, nil
    G.onSystemLine("Dusk has defeated Ember in a duel")
    check(G.cupWins[tObj.id .. "1-2DuskEmber"] and G.cupWins[tObj.id .. "1-2DuskEmber"].Dusk == 1 and G.openMatch(tObj).id == "1-2",
        "second simultaneous round match must be recorded and focused")

    -- typedAfter clears review boxes when reviewKey=false
    local realDb, box = pe.db, pe.deedNotes
    local beforeT = G.typedNow()
    pe.db = {typed = {}}
    G.draftField(box, "deeds", nil)
    rawset(box, "text", "Practice draft")
    pe.db = realDb
    G.typedAfter(beforeT)
    check(box:GetText() == "" and rawget(box, "reviewKey") == nil and rawget(box, "reviewDb") == nil,
        "typedAfter must clear practice review box state")

    -- Non-ASCII UTF-8 IDs do not collide
    local uNow = 1800000000
    local b1 = ns.newBattle({by = "Aldric", guild = "Äöü", zone = "Ashenvale", radius = 0, when = "2099-01-02 20:00", start = uNow + 3600, minutes = 60, team = 10, rules = "", now = uNow})
    local b2 = ns.newBattle({by = "Aldric", guild = "Öäü", zone = "Ashenvale", radius = 0, when = "2099-01-02 20:00", start = uNow + 3600, minutes = 60, team = 10, rules = "", now = uNow})
    local w1 = ns.decode(ns.buildWarDeclare("Aldric", "Äöü", "Grievance", "open", 0, uNow + 86400, uNow))
    local w2 = ns.decode(ns.buildWarDeclare("Aldric", "Öäü", "Grievance", "open", 0, uNow + 86400, uNow))
    check(b1.id ~= b2.id and w1.id ~= w2.id, "non-ASCII battle and war IDs must not collide")

    -- Mercy validates open bounty against realm date
    local evUtc = ns.whenToMinutes("2026-12-21 02:00") * 60
    local oTm, oSm, oRm = env.time, env.GetServerTime, ns.realmWhen
    env.time, env.GetServerTime, ns.realmWhen = function() return evUtc end, function() return evUtc end, function() return "2026-12-20 20:00" end
    local mDb = {bounties = {["B-1"] = {id = "B-1", target = "Vane", status = "Open", placedAt = "2026-12-19", expiresOn = "2026-12-20", gold = 10}}}
    local mk, mwhy = ns.receive(mDb, ns.buildMercy("Bram", "Vane", "Fair fight", "ROGUE", evUtc), "Bram", "Aldric", roS)
    env.time, env.GetServerTime, ns.realmWhen = oTm, oSm, oRm
    check(mk == nil and tostring(mwhy):find("bounty"), "incoming mercy must honor realm-day open bounty")
end)

local failed = 0
for i, item in ipairs(cases) do
    local ok, err = pcall(item.fn)
    if showAll then
        print(string.format("%2d. %-36s %s%s", i, item.name, ok and "PASS" or "FAIL", ok and "" or (" -- " .. tostring(err))))
    end
    if not ok then
        failed = failed + 1
        if not showAll then error(item.name .. ": " .. tostring(err), 0) end
    end
end
if failed > 0 then
    error(failed .. " of " .. #cases .. " checks failed.", 0)
end
print("Area 1 audit passed: " .. #cases .. " checks.")
