-- Area 4 audit: privacy boundaries, Streamer Mode masking, and secret-value safety.
-- Synthetic guild data only.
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
        print(string.format("%2d. %-48s PASS", passed + failed, name))
    else
        failed = failed + 1
        print(string.format("%2d. %-48s FAIL: %s", passed + failed, name, tostring(err)))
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

local function collectStrings(value, out)
    out = out or {}
    if type(value) == "string" then
        out[#out + 1] = value
    elseif type(value) == "table" then
        for _, v in pairs(value) do collectStrings(v, out) end
    end
    return out
end

local now = 1765400000

-- 1. Chronicle week bounds & author rank, shared-feedback timestamp & phantom entry
runCheck("chronicle_bounds_and_feedback_privacy", function()
    local c = newClient("Rumor")
    local ns = c.ns
    local ro = {
        Rumor = {rank = "Inner Council", full = "Rumor-Forever", online = true},
        Morth = {rank = "Knight", full = "Morth-Forever", online = true},
        Vigil = {rank = "Squire", full = "Vigil-Forever", online = true},
    }
    local cdb = {}
    local curWeek = ns.chronicleWeek(now)
    local rep = ns.buildChronicle({character = "Vigil", rank = "Squire", week = curWeek, text = "Good week", now = now})
    check(ns.receiveChronicle(cdb, rep, ns.decode(rep), "Vigil", "Rumor", ro) ~= nil, "valid chronicle accepted")
    for i = 1, 12 do
        local fut = ns.toJson({schema = "udl.chronicle", version = 1, character = "Vigil", rank = "Squire",
            week = ("9999-W%02d"):format(i), text = "future", publishedAt = ns.timestamp(now)})
        check(ns.receiveChronicle(cdb, fut, ns.decode(fut), "Vigil", "Rumor", ro) == nil, "future week rejected")
    end
    local key = "vigil|" .. curWeek
    check(cdb.chronicles and cdb.chronicles[key] ~= nil, "real chronicle not evicted by future weeks")

    local knightRep = ns.toJson({schema = "udl.chronicle", version = 1, character = "Morth", rank = "Squire",
        week = curWeek, text = "not a squire", publishedAt = ns.timestamp(now)})
    check(ns.receiveChronicle(cdb, knightRep, ns.decode(knightRep), "Morth", "Rumor", ro) == nil, "Knight cannot post Squire chronicle")

    -- Share timestamp ordering: newer shared=false must not be reverted by older shared=true
    local sNew = ns.buildChronicleShare({character = "Vigil", week = curWeek, shared = false, by = "Rumor", now = now + 20})
    local sOld = ns.buildChronicleShare({character = "Vigil", week = curWeek, shared = true, by = "Rumor", now = now})
    ns.receiveChronicle(cdb, sNew, ns.decode(sNew), "Rumor", "Rumor", ro)
    ns.receiveChronicle(cdb, sOld, ns.decode(sOld), "Rumor", "Rumor", ro)
    check(cdb.chronicles[key].shared == false, "older shared=true must not overwrite newer shared=false")

    -- Unshared comment must not create phantom entry on recipient
    local vdb = {}
    local com = ns.buildChronicleComment({character = "Vigil", week = "2025-W49", author = "Morth", text = "Private feedback", now = now})
    check(ns.receiveChronicle(vdb, com, ns.decode(com), "Morth", "Vigil", ro) == nil, "unshared comment refused")
    check(#ns.myChronicles(vdb, "Vigil") == 0, "refused unshared comment leaves no phantom chronicle entry")
end)

-- 2. Council seal recipient derivation, non-string `to`, and demoted outbox drop
runCheck("seal_recipients_and_demoted_outbox", function()
    local c = newClient("Rumor")
    local ns = c.ns
    local ro = {
        Rumor = {rank = "Inner Council", seat = "Arch Lich", full = "Rumor-Forever", online = true, leader = true},
        Hollow = {rank = "Inner Council", seat = "Officer", full = "Hollow-Forever", online = true},
        Grave = {rank = "Inner Council", seat = "Officer", full = "Grave-Forever", online = true},
        Bone = {rank = "Recruit", full = "Bone-Forever", online = true},
        Spy = {rank = "Recruit", full = "Spy-Forever", online = true},
    }
    local inner = ns.buildConductWarning({member = "Bone", by = "Rumor", reference = "BL-CW-1", reason = "Private warning", clock = now})
    local badTo = ns.buildSeal(inner, {Bone = true, Spy = true}, now)
    local db = {}
    check(ns.receiveSeal(db, ns.decode(badTo), "Hollow", "Rumor", ro) ~= nil, "first officer seal kept")
    ns.seal(db, inner, {Bone = true}, "Rumor", ro)
    local s2 = ns.buildSeal(inner, {Bone = true}, now)
    check(ns.receiveSeal(db, ns.decode(s2), "Grave", "Rumor", ro) ~= nil, "third seal completes record")
    local postedTo = {}
    ns.releaseSeals(db, {post = function(_, to) for k in pairs(to) do postedTo[k] = true end end}, "Rumor", ro)
    check(postedTo.Bone and not postedTo.Spy, "releaseSeals must not deliver private warning to unauthorized recipient in seal.to")

    -- Unaddressed member must refuse direct whisper of seal not addressed to them by inner record
    local spyDb = {}
    check(ns.receiveSeal(spyDb, ns.decode(badTo), "Hollow", "Spy", ro) == nil, "unauthorized member refuses seal with padded to")

    -- Non-string element in seal.to must be rejected
    local badType = ns.decode(badTo)
    badType.to = {1, "Bone"}
    check(ns.receiveSeal({}, badType, "Hollow", "Rumor", ro) == nil, "non-string element in seal.to rejected")

    -- Courier drops queued council-only whispers when recipient is demoted
    local sent = {}
    local ro2 = {
        Rumor = {rank = "Inner Council", full = "Rumor-Forever", online = true},
        Hollow = {rank = "Inner Council", full = "Hollow-Forever", online = false},
    }
    local cdb = {}
    local cour = ns.newCourier(cdb, {
        me = function() return "Rumor" end,
        roster = function() return ro2 end,
        now = function() return now end,
        random = math.random,
        send = function(_, text, ch, target) sent[#sent+1] = {text = text, ch = ch, target = target} end,
    }, function() return true end)
    local noteJson = ns.toJson({schema = "udl.council-note", version = 1, id = "CN1", member = "Bone", author = "Rumor", text = "Private", at = ns.timestamp(now)})
    local jobId = cour.post(noteJson, {Hollow = true}, "Council note")
    ro2.Hollow.rank = "Recruit"
    ro2.Hollow.online = true
    cour.pump()
    cour.flush(20)
    check(#sent == 0, "demoted member must not receive queued council-only whisper")
    check(cdb.outbox[jobId].to.Hollow.done == true, "demoted council-only delivery marked done")
end)

-- 3. People PID binding, rotation guard, vouch withdrawal after GUID upgrade, and UTF-8 namesIn
runCheck("people_pid_security_and_namesIn", function()
    local c = newClient("Rumor")
    local ns = c.ns
    local ro = {
        Rumor = {rank = "Inner Council", full = "Rumor-Forever", online = true},
        Vigil = {rank = "Squire", full = "Vigil-Forever", online = true},
        Morth = {rank = "Knight", full = "Morth-Forever", online = true},
        Bone = {rank = "Recruit", full = "Bone-Forever", online = true},
        ["Björn"] = {rank = "Recruit", full = "Björn-Forever", online = true},
        ["Vigil Ashgrave"] = {rank = "Recruit", full = "Vigil Ashgrave-Forever", online = true, display = "Vigil Ashgrave"},
    }
    -- Former Gatekeeper PID cannot be rebound by another member
    local pdb = {}
    ns.idBind(pdb, "Player-1-GATE", "Morth", ro)
    pdb.gatekeeper = {name = "Morth", pid = "Player-1-GATE", at = now}
    local roNoMorth = {Rumor = ro.Rumor, Bone = ro.Bone}
    local rebindMsg = ns.toJson({schema = "udl.skills", version = 1, by = "Bone", pid = "Player-1-GATE", at = now, teach = {}, learn = {}})
    check(ns.receivePve(pdb, rebindMsg, ns.decode(rebindMsg), "Bone", "Rumor", roNoMorth, now) == nil, "former Gatekeeper PID cannot be rebound by another member")
    check(ns.gatekeeperName(pdb, roNoMorth) == nil, "departed Gatekeeper resolves to nil")

    -- Concern cap holds when PID changes after binding a real GUID
    local cdb = {}
    for i = 1, 5 do
        local cj = ns.toJson({schema = "udl.concern", version = 1, by = "Vigil", pid = "Player-1-AAAA", id = "c" .. i, text = "Issue " .. i, at = now + i})
        check(ns.receivePve(cdb, cj, ns.decode(cj), "Vigil", "Rumor", ro, now + i) ~= nil, "concern " .. i .. " accepted")
    end
    local c6 = ns.toJson({schema = "udl.concern", version = 1, by = "Vigil", pid = "Player-1-BBBB", id = "c6", text = "Rotated PID concern", at = now + 10})
    check(ns.receivePve(cdb, c6, ns.decode(c6), "Vigil", "Rumor", ro, now + 10) == nil, "PID rotation after real GUID must be rejected")

    -- Vouch withdrawal after n:<name> -> Player-GUID upgrade
    local vdb = {}
    local vj = ns.toJson({schema = "udl.vouch", version = 1, by = "Morth", pid = "n:morth", forName = "Vigil", role = "tank", place = "Scholomance", on = true, at = now})
    check(ns.receivePve(vdb, vj, ns.decode(vj), "Morth", "Rumor", ro, now) ~= nil, "initial n: vouch kept")
    local sk = ns.toJson({schema = "udl.skills", version = 1, by = "Morth", pid = "Player-3-CCCC", at = now + 2, teach = {}, learn = {}})
    ns.receivePve(vdb, sk, ns.decode(sk), "Morth", "Rumor", ro, now + 2)
    check(ns.myVouch(vdb, "Morth", "Vigil", "tank", "Scholomance") == true, "vouch preserved across n: -> GUID upgrade")
    local vw = ns.toJson({schema = "udl.vouch", version = 1, by = "Morth", pid = "Player-3-CCCC", forName = "Vigil", role = "tank", place = "Scholomance", on = false, at = now + 5})
    check(ns.receivePve(vdb, vw, ns.decode(vw), "Morth", "Rumor", ro, now + 5) ~= nil, "withdrawal with upgraded GUID accepted")
    check(#ns.vouchesFor(vdb, "Vigil") == 0, "upgraded GUID withdraws earlier n: vouch")

    -- namesIn catches accented UTF-8 names and Forever first names
    check(ns.namesIn("Warning for Björn today", ro) == "Björn", "namesIn catches accented UTF-8 name")
    check(ns.namesIn("Warning for BJÖRN today", ro) == "Björn", "namesIn catches uppercase accented UTF-8 name")
    local ro2 = {["Duskhelm Ashgrave"] = {rank = "Recruit", display = "Duskhelm Ashgrave"}}
    check(ns.namesIn("Duskhelm broke the rule", ro2) ~= nil, "namesIn catches Forever first name alone")
end)

-- 4. Revoked Knight recruitment, demoted Mentor/Leader access, Tally private Favor, Soul warnings
runCheck("rank_gates_recruitment_mentor_and_soul_flags", function()
    -- Revoked Knight recruitment
    local km = newClient("Morth")
    local MG, mdb = km.ns.panelEnv.G, km.ns.panelEnv.db
    mdb.recruitRights = {knights = false, knightOff = {}, squireOn = {}}
    check(MG.RIGHT_SCREENS.recruitment() == false, "revoked Knight loses recruitment screen when recruitrights is on")
    check(MG.rankShut("recruitment") == true, "rankShut blocks recruitment for revoked Knight")

    -- Demoted Mentor/Leader loses mentor/witness screens and incoming mentor/leader records
    local c = newClient("Morth")
    local G, db, ns = c.ns.panelEnv.G, c.ns.panelEnv.db, c.ns
    db.received = {D1 = {asMentor = true, status = "Approved", rank = "Squire", character = "Vigil", plan = "{}"}}
    db.campaignDeeds = {["vigil|C1"] = {character = "Vigil", leader = "Morth", status = "Assigned"}}
    c.ns.panelEnv.roster.Morth.rank = "Initiate"
    check(G.rankShut("mentor") == true, "demoted Initiate shut out of mentor screen")
    check(G.rankShut("witness") == true, "demoted Initiate shut out of witness screen")
    check(#c.ns.panelEnv.epicRows() == 0, "demoted Initiate sees no asMentor rows in epicRows")
    check(G.tallySeesAll() == false, "demoted Initiate cannot see private Favor via stale asMentor")

    -- Left.lua rejects udl.newcomer for unrelated Squire and rejects unauthorized newcomer-take from Squire
    local ldb = {}
    local ro = {
        Rumor = {rank = "Inner Council", full = "Rumor-Forever", online = true},
        Vigil = {rank = "Squire", full = "Vigil-Forever", online = true},
        Bone = {rank = "Recruit", full = "Bone-Forever", online = true},
    }
    local nj = ns.toJson({schema = "udl.newcomer", version = 1, by = "Bone", name = "Bone", mentor = "", days = 1, at = now})
    check(ns.receiveNewcomer(ldb, ns.decode(nj), "Bone", "Vigil", ro, now) == nil, "unrelated Squire rejects udl.newcomer")
    local tj = ns.buildLeftTake("Vigil", "Bone", now)
    check(ns.receiveLeftTake(ldb, tj, ns.decode(tj), "Vigil", "Rumor", ro, now) == nil, "non-recruiter Squire cannot send newcomer-take")

    -- Unusual Souls jump flags and unproven Phylactery warnings hidden from non-Council
    local sv = newClient("Vigil")
    local VG, vdb, vns = sv.ns.panelEnv.G, sv.ns.panelEnv.db, sv.ns
    local tb = vns.tallyBook(vdb)
    tb.members.bone = {name = "Bone", held = 500, earned = 500, favor = 10, at = now, jump = {at = now, line = "jumped by 400"}}
    local rows = {}
    VG.soulStand(rows)
    local joined = table.concat(rows, "\n")
    check(not joined:find("jumped by 400", 1, true), "Squire must not see unusual Souls jump warning")
end)

-- 5. Targeted whispers for leftTake, Cap private scrub, Unfinished ordering, Queue private, Opt-out/Goal ordering
runCheck("privacy_protocols_cap_queue_unfinished_optout", function()
    local c = newClient("Rumor")
    local G, db, ns = c.ns.panelEnv.G, c.ns.panelEnv.db, c.ns
    local ro = c.ns.panelEnv.roster
    -- udl.newcomer-take must not broadcast on GUILD
    local bcast, posted = {}, {}
    local origB, origP = c.ns.panelEnv.courier.broadcast, c.ns.panelEnv.courier.post
    c.ns.panelEnv.courier.broadcast = function(json) bcast[#bcast+1] = json end
    c.ns.panelEnv.courier.post = function(json, to, label) posted[#posted+1] = {json = json, to = to, label = label}; return "j1" end
    ns.setFeature(db.ui, "leftout", true)
    local y, m, d = G.today():match("^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
    local joinedDay = os.date("!%Y-%m-%d", os.time({year = tonumber(y), month = tonumber(m), day = tonumber(d), hour = 12}) - 10 * 86400)
    db.joinedOn = {bone = {day = joinedDay}}
    ns.leftBook(db).members.bone = {name = "Bone", days = 4, at = c.env.time()}
    ns.leftBook(db).taken.bone = nil
    check(G.leftWaits("Bone") == true, "Bone fixture satisfies leftWaits")
    G.leftTake("Bone", "whisper")
    c.ns.panelEnv.courier.broadcast, c.ns.panelEnv.courier.post = origB, origP
    local leakedLeft = false
    for _, j in ipairs(bcast) do if tostring(j):find("udl.newcomer-take", 1, true) then leakedLeft = true end end
    check(not leakedLeft, "leftTake must not broadcast udl.newcomer-take on GUILD")
    check(#posted >= 1 and not posted[1].to.Bone, "leftTake uses targeted courier.post excluding the newcomer")

    -- Past the Cap private scrub
    local capJson = ns.buildCap("Morth", {off = true, capped = true, have = 500, cap = 500, ends = now + 3600}, now)
    local capDec = ns.decode(capJson)
    check(capDec.off == 1 and capDec.capped == 0 and capDec.have == 0 and capDec.ends == 0, "buildCap scrubs capped/have/ends when off=true")
    local cdb = {}
    check(ns.receiveCap(cdb, {off = 1, capped = 1, have = 500, cap = 500, ends = now + 3600, by = "Morth", at = now}, "Morth", "Rumor", ro, now) ~= nil, "receiveCap accepts off=1 record")
    check(cdb.cap.members.morth.capped == false and cdb.cap.members.morth.ends == 0, "receiveCap scrubs legacy off=1 payload")

    -- Queue ask ignored when private or not waiting
    local qdb = {}
    local ask = ns.decode(ns.buildQueue("Morth", "ask", {bg = "Warsong Gulch"}, now))
    check(ns.receiveQueue(qdb, ask, "Morth", "Rumor", ro, now) == nil, "queue ask rejected when not waiting")
    ns.queueBook(qdb).mine = {bg = "Warsong Gulch", since = now}
    ns.queueBook(qdb).private = true
    check(ns.receiveQueue(qdb, ask, "Morth", "Rumor", ro, now) == nil, "queue ask rejected when private")

    -- Unfinished timestamp ordering prevents stale list from reverting private clear
    local udb = {}
    local u1 = ns.buildUnfinished("Bone", {{place = "Deadmines", total = 6, no = {1, 2}}}, now)
    local u2 = ns.buildUnfinished("Bone", {}, now + 10)
    check(ns.receiveUnfinished(udb, ns.decode(u1), "Bone", ro, now) ~= nil, "initial unfinished list accepted")
    check(ns.receiveUnfinished(udb, ns.decode(u2), "Bone", ro, now + 10) ~= nil, "empty unfinished list accepted")
    check(ns.unfinBook(udb).members.Bone == nil, "empty unfinished clears member")
    check(ns.receiveUnfinished(udb, ns.decode(u1), "Bone", ro, now + 20) == nil, "stale unfinished rejected after newer clear")
    check(ns.unfinBook(udb).members.Bone == nil, "stale unfinished does not resurrect cleared list")

    -- Opt-out & guild-goal timestamp ordering
    local odb = {}
    ns.receiveOptOut(odb, {schema = "udl.chronicle-optout", by = "Bone", out = true, at = now}, "Bone", ro)
    ns.receiveOptOut(odb, {schema = "udl.chronicle-optout", by = "Bone", out = false, at = now - 60}, "Bone", ro)
    check(odb.chronicleOptOut and odb.chronicleOptOut.bone == true, "older out=false must not revert newer out=true")

    local gdb = {}
    local gNew = ns.toJson({schema = "udl.guild-goal", version = 1, by = "Rumor", kind = "kills", week = "2025-12-08", target = 50, at = now})
    local gOld = ns.toJson({schema = "udl.guild-goal", version = 1, by = "Rumor", kind = "kills", week = "2025-12-08", target = 10, at = now - 60})
    check(ns.receiveSocial(gdb, gNew, ns.decode(gNew), "Rumor", "Rumor", ro, now) ~= nil, "newer guild-goal accepted")
    ns.receiveSocial(gdb, gOld, ns.decode(gOld), "Rumor", "Rumor", ro, now)
    check(gdb.goals["2025-12-08"] and gdb.goals["2025-12-08"].target == 50, "older guild-goal must not overwrite newer target")
end)

-- 6. Privacy switches clear/respect toggles: Campfire, Questlog, Keys, pauseInPvP, autoreport
runCheck("privacy_toggles_and_clear_on_disable", function()
    local c = newClient("Vigil")
    local G, db, ns = c.ns.panelEnv.G, c.ns.panelEnv.db, c.ns
    local bcast = {}
    local origB = c.ns.panelEnv.courier.broadcast
    c.ns.panelEnv.courier.broadcast = function(json) bcast[#bcast+1] = json end

    -- Campfire sit suppressed at another member's campfire when shareLocation == false
    db.shareLocation = false
    ns.pvePart(db, "camps").morth = {key = "morth", name = "Morth", map = 1424, x = 0.5, y = 0.5, zone = "Duskwood", at = c.env.time()}
    G.myMapSpot = function() return 1424, 0.5, 0.5 end
    G.ldCampAt = nil
    bcast = {}
    G.ldCampTick()
    check(#bcast == 0, "camp-sit must not broadcast at another member's campfire when shareLocation is false")

    -- Solo questlog requires questmatches/elitequests; disabling all 3 sends empty clear
    ns.setFeature(db.ui, "groupquests", true)
    ns.setFeature(db.ui, "questmatches", false)
    ns.setFeature(db.ui, "elitequests", false)
    G.questGroup = function() return {"Vigil"} end
    G.questLog = function() return {{id = 100, title = "Test Quest"}} end
    G.questToldKey = nil
    G.questToldAt = 0
    bcast = {}
    G.questTell(true)
    check(#bcast == 0, "solo questlog must not broadcast when only groupquests is enabled")
    ns.setFeature(db.ui, "questmatches", true)
    G.questToldAt = 0
    G.questTell(true)
    check(#bcast == 1, "questlog broadcasts when questmatches is enabled")
    ns.setFeature(db.ui, "groupquests", false)
    ns.setFeature(db.ui, "questmatches", false)
    G.questTickAt = 0
    G.questToldAt = 0
    bcast = {}
    G.questTick()
    check(#bcast == 1 and ns.decode(bcast[1]).q == "", "disabling all quest switches broadcasts empty udl.questlog clear")

    -- kyTell filters attuneroster/keyholders and clears when all 3 off
    ns.setFeature(db.ui, "partmerge", false)
    ns.setFeature(db.ui, "attuneroster", false)
    ns.setFeature(db.ui, "keyholders", false)
    ns.setFeature(db.ui, "lockouts", true)
    G.kyStates = function() return {ony = {done = true, count = 1, total = 1}, ubrs = {done = true, count = 1, total = 1}} end
    G.kyLocks = function() return {{place = "Molten Core", reset = now + 86400, id = 123}} end
    G.kyToldAt = 0
    bcast = {}
    G.kyTell(true)
    check(#bcast == 1 and ns.decode(bcast[1]).done == "", "kyTell omits attunements/keys when both switches are off")
    ns.setFeature(db.ui, "lockouts", false)
    G.kyTickAt = 0
    G.kyToldAt = 0
    bcast = {}
    G.kyTick()
    check(#bcast == 1 and ns.decode(bcast[1]).locks == "", "disabling all key/lockout switches broadcasts empty udl.keys clear")

    -- pauseInPvP strips coords in markGank
    db.shareLocation = true
    db.ui.pauseInPvP = true
    c.env.UnitIsPVP = function() return true end
    G.myMapSpot = function() return 1424, 0.5, 0.5 end
    bcast = {}
    G.markGank("attacked", "Foe")
    local gd = #bcast > 0 and ns.decode(bcast[1])
    check(gd and gd.mapID == nil and gd.x == nil, "pauseInPvP strips coordinates from markGank")

    -- turning autoreport off does not publish cached db.chronicleLog; waitWhen handles nil startsAt
    db.chronicleLog = "Cached log"
    ns.setFeature(db.ui, "autoreport", false)
    G.chronicleLogManual = nil
    c.ns.panelEnv.refreshChronicle()
    check(db.chronicleLog == nil, "turning autoreport off clears auto-cached chronicleLog")
    check(G.waitWhen(nil) == "", "waitWhen handles nil startsAt safely")

    c.ns.panelEnv.courier.broadcast = origB
end)

-- 7. Streamer Mode core masking: Forever surnames, uppercase hero, safe-word exact names, departed members
runCheck("streamer_core_surnames_safewords_and_hidden_screens", function()
    local c = newClient("Rumor")
    local G, db, ns = c.ns.panelEnv.G, c.ns.panelEnv.db, c.ns
    -- Sensitive screens in STREAM_HIDDEN
    for _, k in ipairs({"readiness", "epic", "campaign", "activities", "myactivities", "service", "decree"}) do
        check(ns.STREAM_HIDDEN[k] == true, "STREAM_HIDDEN must include " .. k)
    end
    -- Forever surnames, uppercase, safe-word exact names
    local ro = {
        ["Duskhelm Ashgrave"] = {rank = "Squire", display = "Duskhelm Ashgrave"},
        Vigil = {rank = "Squire"},
        Bone = {rank = "Recruit"},
        Wraith = {rank = "Knight"},
        Morth = {rank = "Knight"},
    }
    ns.stream.on = true
    local alias = ns.streamNames(ro, "Vigil")
    check(alias.Bone == nil, "Bone stays out of prose alias table so Bone Deck stays intact")
    check(ns.streamMask("Morth avenged Bone Deck."):find("Bone Deck.", 1, true) ~= nil, "Bone Deck phrase preserved")
    check(not ns.streamMask("Hello Duskhelm Ashgrave joined"):find("Duskhelm", 1, true)
        and not ns.streamMask("Hello Duskhelm Ashgrave joined"):find("Ashgrave", 1, true), "Forever surname fully masked")
    check(not ns.streamMask("YOUR NEXT STEP, VIGIL"):find("VIGIL", 1, true), "uppercase member name masked")
    check(ns.streamName("Bone") ~= "Bone" and ns.streamMask("Wraith") ~= "Wraith", "safe-word member name masked in name slots and standalone")

    -- Departed members masked via stSync
    db.rosterBook = {former = {oldghost = {name = "Oldghost"}}}
    G.stSet(true)
    check(not ns.streamText("Oldghost left"):find("Oldghost", 1, true), "departed member in rosterBook masked in Streamer Mode")
end)

-- 8. Streamer Mode UI surfaces: tooltips, scrollText clickability, notices, Home/badges, startup & performance
runCheck("streamer_ui_surfaces_and_lifecycle", function()
    local c = newClient("Rumor")
    local G, db, ns = c.ns.panelEnv.G, c.ns.panelEnv.db, c.ns
    c.ns.panelEnv.frame:Show()
    G.stSet(true)
    check(G.stPulseFrame and G.stPulseFrame:GetScript("OnUpdate") ~= nil, "stPulse attaches OnUpdate when on")

    -- scrollText preserves clickable go & right alignment under Streamer Mode
    local clicked = false
    local setFn = c.ns.panelEnv.scrollText(c.ns.panelEnv.frame, "TestArea4Scroll", -40, 20)
    setFn("Morth: 2 enemies near", function(text, seg)
        if text == "Morth: 2 enemies near" then
            seg.right = "Warm"
            return function() clicked = true end, "Go"
        end
    end)
    local rows = setFn(nil, "rows")
    local r = rows and rows[1]
    check(r and r.text and not r.text:GetText():find("Morth", 1, true), "scrollText masks displayed guildmate name")
    check(type(r.go) == "function", "scrollText preserves clickable link under Streamer Mode")
    check(r.count and r.count:GetText() == "Warm", "scrollText preserves right-aligned label under Streamer Mode")

    -- Roster tooltip hides Council ban/notes in Streamer Mode
    db.rosterBook = {bans = {morth = {name = "Morth", reason = "SecretBan"}}}
    local ttLines = {}
    local tt = {AddLine = function(_, t) ttLines[#ttLines+1] = tostring(t or "") end}
    G.rosterTooltip(tt, "Morth")
    check(#ttLines == 0, "rosterTooltip emits no Council ban lines in Streamer Mode")

    -- wordHeard hides private message text in Streamer Mode
    local printed = {}
    c.env.print = function(s) printed[#printed+1] = tostring(s or "") end
    ns.pvePart(db, "words").w1 = {from = "Rumor", text = "Confidential note body"}
    G.wordHeard({own = false, what = "word", key = "w1"})
    for _, line in ipairs(printed) do
        check(not line:find("Confidential note body", 1, true), "wordHeard must not print private text in Streamer Mode")
    end

    -- banned rejoin alert suppressed in Streamer Mode
    printed = {}
    G.rosterNotice({kind = "banned", name = "Badguy", reason = "SecretReason"})
    check(#printed == 0, "banned rejoin notice suppressed in Streamer Mode")

    -- badgeCounts excludes STREAM_HIDDEN screens
    db.seals = {s1 = {status = "Open", record = "{}", seals = {}}}
    check(G.badgeCounts().seals == nil, "badgeCounts excludes hidden seals screen in Streamer Mode")

    -- turning Streamer Mode off detaches OnUpdate; hidden frame skips stWalk in vcTick
    local walks = 0
    local origWalk = G.stWalk
    G.stWalk = function(...) walks = walks + 1; return origWalk(...) end
    c.ns.panelEnv.frame:Hide()
    G.vcTick()
    G.stWalk = origWalk
    check(walks == 0, "vcTick skips stWalk while main frame is hidden")

    G.stSet(false)
    check(G.stPulseFrame:GetScript("OnUpdate") == nil, "stPulse detaches OnUpdate when Streamer Mode turns off")
end)

-- 9. Secret-value guards across combat, addon messages, battlegrounds, recap, tooltips, and calendar
runCheck("secret_value_and_nil_guards", function()
    local SECRET = makeSecret()
    local c = newClient("Rumor")
    local G, db, ns, env = c.ns.panelEnv.G, c.ns.panelEnv.db, c.ns, c.env
    env.issecretvalue = function(v) return v == SECRET end

    -- sightTick with secret UnitIsDeadOrGhost
    db.shareLocation = false
    env.UnitIsDeadOrGhost = function() return SECRET end
    G.sightTick()

    -- intelSee empty name and onIntelCast secret args
    env.UnitExists = function() return true end
    env.UnitIsPlayer = function() return true end
    env.UnitIsEnemy = function() return true end
    env.UnitIsUnit = function() return true end
    env.UnitName = function() return "" end
    check(G.intelSee("target", "target") == nil, "intelSee handles empty enemy name without nil dereference")
    G.onIntelCast(SECRET, 1, 2)
    G.onIntelCast("target", SECRET, SECRET)

    -- CHAT_MSG_ADDON secret args
    G.bookEvent("CHAT_MSG_ADDON", ns.PREFIX, SECRET, "GUILD", "Morth-Forever")
    G.bookEvent("CHAT_MSG_ADDON", SECRET, "B:1:1:1:{}", "GUILD", SECRET)

    -- GetBattlefieldWinner secret + Observer doesn't stick state.scored
    env.GetBattlefieldWinner = function() return SECRET end
    G.bookEvent("UPDATE_BATTLEFIELD_SCORE")
    check(not (db.logState and db.logState.scored), "secret battlefield winner must not mark observer scored")

    -- Recap skips secret hit & trespassTowns skips incomplete nodes
    local hits = {
        {timestamp = SECRET, sourceGUID = SECRET, sourceName = SECRET},
        {timestamp = now - 2, sourceGUID = "Player-1-0001", sourceName = "Dawnbrand", sourceFlags = 0x548, amount = 50, overkill = 10, currentHP = 100},
    }
    local sum = ns.summarizeRecap(hits, 200, "Rumor", now)
    check(sum and sum.killer and sum.killer.name == "Dawnbrand", "summarizeRecap skips secret hit instead of crashing")
    local towns = ns.trespassTowns({{name = nil, x = 0.1, y = 0.1, side = 2}, {name = "Bad", x = nil, y = 0.2, side = 2}, {name = "Good", x = 0.5, y = 0.5, side = 2}}, 2000, 2000)
    check(#towns == 1 and towns[1].name == "Good", "trespassTowns skips incomplete flight nodes")

    -- onGearLoot, ntCast, kyPull, rrPullEnd, bbPullEnd, blizzardOn
    G.onGearLoot(SECRET)
    G.ntCast(SECRET, SECRET, SECRET)
    G.ntCast("player", SECRET, SECRET)
    G.kyPull("DBM", SECRET)
    G.rrPullEnd(SECRET, SECRET)
    G.bbPullEnd(SECRET, SECRET)
    env.C_Calendar = {
        GetMonthInfo = function() return {year = 2026, month = 12} end,
        GetNumDayEvents = function() return SECRET end,
    }
    local evs = G.blizzardOn(2026, 12, 30)
    check(type(evs) == "table" and #evs == 0, "blizzardOn handles secret event count")

    -- Unit query secret guards
    env.UnitLevel = function() return SECRET end
    env.UnitIsPlayer = function() return SECRET end
    env.UnitIsDead = function() return SECRET end
    env.UnitIsEnemy = function() return SECRET end
    env.UnitFactionGroup = function() return SECRET end
    env.UnitIsPVP = function() return SECRET end
    env.IsInInstance = function() return SECRET, SECRET end
    G.onHuntKill()
    G.groundsTick()
    G.likelyTick()
    ns.rites(db).hand = {id = "R1", mine = true, live = true, place = "Deadmines", at = now, cards = {}}
    db.ui.riteBossByHand = true
    ns.runs(db).active = {place = "Deadmines", bosses = {}, started = now}
    env.UnitName = function() return "Rhahk'Zor" end
    local okRite, errRite = pcall(G.riteBoss)
    check(not okRite and tostring(errRite):find("still alive", 1, true) ~= nil, "riteBoss handles secret UnitIsDead without secret error")
    G.muRareUnit("target")
    check(G.phylSpot() == nil, "phylSpot returns nil on secret IsInInstance")
    env.IsInInstance = function() return true, "party" end
    local spot = G.phylSpot()
    check(spot and spot.level == 0, "phylSpot defaults secret level to 0")
end)

-- 10. Tooltip guild-unit isolation & hookTooltip pcall safety
runCheck("tooltip_guild_unit_isolation_and_hook_safety", function()
    local c = newClient("Rumor")
    local G, db, env = c.ns.panelEnv.G, c.ns.panelEnv.db, c.env
    db.rosterBook = {bans = {bone = {name = "Bone", reason = "Banned"}}}
    env.UnitExists = function() return true end
    env.UnitIsPlayer = function() return true end
    env.UnitName = function() return "Bone", nil end
    env.UnitIsFriend = function() return false end
    env.GetGuildInfo = function(u) return u == "player" and "Undead Lords" or nil end
    local lines = {}
    local tt = {AddLine = function(_, t) lines[#lines+1] = tostring(t or "") end}
    G.tooltipLines(tt, "target")
    for _, l in ipairs(lines) do
        check(not l:find("Undead Lords", 1, true) and not l:find("BANNED", 1, true), "enemy sharing guildmate name must not get guildmate/ban tooltip")
    end

    -- hookTooltip guards missing Enum.TooltipDataType.Unit and throwing GetUnit
    env.Enum = {TooltipDataType = {}}
    local added = false
    env.TooltipDataProcessor = {AddTooltipPostCall = function(t) if t == nil then error("nil type") end added = true end}
    G.hookTooltip()
    check(not added, "hookTooltip skips AddTooltipPostCall when Enum.TooltipDataType.Unit is missing")
end)

-- 11. Privacy handbook disclosures
runCheck("privacy_handbook_disclosures", function()
    local c = newClient("Rumor")
    local ns = c.ns
    local txt = ns.handbookPages and ns.handbookPages[1] and ns.handbookPages[1].text or ""
    check(txt:lower():find("boss notebook", 1, true) ~= nil, "privacy page discloses Boss Notebook")
    check(txt:lower():find("campfire", 1, true) ~= nil, "privacy page discloses Guild Campfire")
    check(txt:lower():find("helping hand", 1, true) ~= nil, "privacy page discloses Helping hand")
    check(txt:lower():find("risen court", 1, true) ~= nil, "privacy page discloses Risen Court")
    local guideText = table.concat(collectStrings(ns.pvpGuide), "\n")
    check(guideText:find("Settings, Myrkul speaks", 1, true) ~= nil, "PvP guide points to Settings, Myrkul speaks")
end)

if failed > 0 then
    print(string.format("Area 4 audit FAILED: %d passed, %d failed.", passed, failed))
    os.exit(1)
end
print(string.format("Area 4 audit passed: %d checks.", passed))
