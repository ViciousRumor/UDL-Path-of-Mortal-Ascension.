-- Regression suite for two-word names across Campaign, Calendar, GuildHunt, Nights, and Blooding,
-- plus out-of-order campaign witness queuing.
-- Run from an addon repository root: C:\Lua51\lua5.1.exe tests/addon/audit-0290-names-modules.lua

local h = assert(io.open("tests/addon/panel.lua", "rb"), "run from an addon repo root containing tests/addon/panel.lua")
local source = h:read("*a"):gsub("\r\n", "\n")
h:close()
local cut = assert(source:find("local vigil, morth, rumor = newClient", 1, true), "cannot locate newClient cut point")
local newClient = assert(loadstring(source:sub(1, cut - 1) .. "return newClient"))()

local passed, failed = 0, {}
local function check(ok, msg)
    if not ok then error(msg or "check failed", 2) end
end
local function test(name, fn)
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
    else
        failed[#failed + 1] = {name = name, err = tostring(err)}
        io.write("FAIL [" .. name .. "]: " .. tostring(err) .. "\n")
    end
end

local function makeForeverRoster(client, meFirst, rows)
    local env = client.env
    local savedNum = env.GetNumGuildMembers
    local savedInfo = env.GetGuildRosterInfo
    local savedLast = env.GetGuildRosterLastOnline
    env.GetNumGuildMembers = function() return #rows, #rows end
    env.GetGuildRosterInfo = function(i)
        local r = rows[i]
        if not r then return nil end
        return r.full, r.rankName, r.rankIndex, r.level or 60, r.class or "Warrior",
            r.zone or "Undercity", r.note or "", r.officerNote or "",
            r.online ~= false, 0, (r.classFile or r.class or "WARRIOR"):upper()
    end
    env.GetGuildRosterLastOnline = function(i)
        local r = rows[i]
        if not r or r.online ~= false then return 0, 0, 0, 0 end
        return 0, 0, r.daysAway or 1, 0
    end
    local roster = client.ns.readRoster(meFirst)
    env.GetNumGuildMembers = savedNum
    env.GetGuildRosterInfo = savedInfo
    env.GetGuildRosterLastOnline = savedLast
    assert(roster[meFirst] and roster[meFirst].self == true,
        "expected ns.readRoster to rekey self under first name: " .. tostring(meFirst))
    return roster
end

local function reloadDb(ns, db)
    local packed = ns.packRecords(db)
    local unpacked = ns.unpackRecords(packed)
    local mended, dropped = ns.mendSaved(unpacked)
    return mended, dropped
end

local BASE_ROWS = {
    {full = "Rumor Graveborn-Forever",    rankName = "Arch Lich", rankIndex = 0, level = 60, class = "Warlock", classFile = "WARLOCK", online = true},
    {full = "Duskhelm Blackwood-Forever", rankName = "Officer",   rankIndex = 1, level = 60, class = "Priest",  classFile = "PRIEST",  online = true},
    {full = "Bram Ironhide-Forever",      rankName = "Officer",   rankIndex = 1, level = 60, class = "Warrior", classFile = "WARRIOR", online = true},
    {full = "Morth Ironbone-Forever",     rankName = "Knight",    rankIndex = 2, level = 60, class = "Warrior", classFile = "WARRIOR", online = true},
    {full = "Rowan Frost-Forever",        rankName = "Squire",    rankIndex = 4, level = 60, class = "Rogue",   classFile = "ROGUE",   online = true},
    {full = "Caelum Dusk-Forever",        rankName = "Knight",    rankIndex = 2, level = 60, class = "Mage",    classFile = "MAGE",    online = true},
    {full = "Vigil Ashgrave-Forever",     rankName = "Squire",    rankIndex = 4, level = 40, class = "Warrior", classFile = "WARRIOR", online = true},
}

local function deliverThreeSeals(ns, db, innerJson, to, me, roster)
    local wrapper = ns.buildSeal(innerJson, to)
    local k, err
    for _, sealer in ipairs({"Rumor Graveborn", "Duskhelm Blackwood", "Bram Ironhide"}) do
        k, err = ns.receive(db, wrapper, sealer, me, roster)
    end
    return k, err
end

local function withRowanNamesake(rows)
    local out = {}
    for i, r in ipairs(rows) do out[i] = r end
    out[#out + 1] = {full = "Rowan Stone-Forever", rankName = "Squire", rankIndex = 4, level = 60, class = "Rogue", classFile = "ROGUE", online = true}
    return out
end

local function withMorthNamesake(rows)
    local out = {}
    for i, r in ipairs(rows) do out[i] = r end
    out[#out + 1] = {full = "Morth Stone-Forever", rankName = "Knight", rankIndex = 2, level = 60, class = "Warrior", classFile = "WARRIOR", online = true}
    return out
end

local function withCaelumNamesake(rows)
    local out = {}
    for i, r in ipairs(rows) do out[i] = r end
    out[#out + 1] = {full = "Caelum Stone-Forever", rankName = "Knight", rankIndex = 2, level = 60, class = "Mage", classFile = "MAGE", online = true}
    return out
end

local function pickCampaignQuest(ns, rank)
    for id, q in pairs(ns.catalog) do
        if q.category == "Campaign" and q.rank == rank then return id, q.campaign, q.favor end
    end
    error("no campaign quest for " .. tostring(rank))
end

-- 1. Campaign: two-word Knight petition acceptance (direct and queued) + two-word Squire Favor credit + namesake isolation
test("campaign_twoword_petition_and_credit_and_namesakes", function()
    local cKnight = newClient("Morth")
    local ns, now = cKnight.ns, cKnight.env.time()
    local knightRoster = makeForeverRoster(cKnight, "Morth", BASE_ROWS)
    local questId, campName, questFavor = pickCampaignQuest(ns, "Squire")

    local opJson = ns.buildOperation({
        campaign = campName, leader = "Morth Ironbone",
        start = "2026-12-10", ["end"] = "2027-01-10",
        objectives = "Hold the pass.", reviewer = "Rumor Graveborn", reference = "BL-OP-1", now = now - 300,
    })
    opJson = ns.advanceOperation(opJson, {reviewer = "Rumor Graveborn", reference = "BL-OP-2", now = now - 200})
    local assignJson = ns.buildAssignment(opJson, {
        character = "Rowan Frost", rank = "Squire", questId = questId,
        reviewer = "Rumor Graveborn", reference = "BL-AS-1", now = now - 150,
    })
    local petJson = ns.buildCampaignPetition(assignJson, {evidence = "Patrolled the gate.", now = now - 100})

    -- Immediate petition after assignment on two-word Knight leader
    local dbK1 = {}
    check(ns.receive(dbK1, assignJson, "Rumor Graveborn", "Morth", knightRoster) == "campaign-assignment",
        "two-word Knight should receive assignment")
    local pk, perr = ns.receive(dbK1, petJson, "Rowan Frost", "Morth", knightRoster)
    check(pk == "campaign-petition", "two-word Knight should accept petition, got: " .. tostring(perr))

    -- Queued petition arriving before assignment on two-word Knight leader
    local dbK2 = {}
    local wk, werr = ns.receive(dbK2, petJson, "Rowan Frost", "Morth", knightRoster)
    check(wk == "campaign-petition-waiting", "petition before assignment should queue, got: " .. tostring(werr))
    local ak, aerr = ns.receive(dbK2, assignJson, "Rumor Graveborn", "Morth", knightRoster)
    check(ak == "campaign-assignment", "assignment should accept and replay petition, got: " .. tostring(aerr))
    local key = ns.assignmentKey(ns.decode(assignJson))
    check(dbK2.campaignDeeds[key] and dbK2.campaignDeeds[key].status == "Petitioned",
        "queued petition must replay for two-word Knight leader")

    -- Namesake Knight (Morth Stone) must NOT be accepted by Morth Ironbone (me = "Morth")
    local ambigKnightRoster = makeForeverRoster(cKnight, "Morth", {
        {full = "Rumor Graveborn-Forever", rankName = "Arch Lich", rankIndex = 0, level = 60, class = "Warlock", online = true},
        {full = "Morth Ironbone-Forever",  rankName = "Knight",    rankIndex = 2, level = 60, class = "Warrior", online = true},
        {full = "Rowan Frost-Forever",     rankName = "Squire",    rankIndex = 4, level = 60, class = "Rogue",   online = true},
    })
    ambigKnightRoster["Morth Stone"] = {full = "Morth Stone-Forever", display = "Morth Stone", rank = "Knight", online = true}
    local otherOp = ns.buildOperation({
        campaign = campName, leader = "Morth Stone",
        start = "2026-12-10", ["end"] = "2027-01-10",
        objectives = "East wall.", reviewer = "Rumor Graveborn", reference = "BL-OP-3", now = now - 300,
    })
    otherOp = ns.advanceOperation(otherOp, {reviewer = "Rumor Graveborn", reference = "BL-OP-4", now = now - 200})
    local otherAssign = ns.buildAssignment(otherOp, {
        character = "Rowan Frost", rank = "Squire", questId = questId,
        reviewer = "Rumor Graveborn", reference = "BL-AS-2", now = now - 150,
    })
    local otherPet = ns.buildCampaignPetition(otherAssign, {evidence = "Other.", now = now - 100})
    local otherDb = {}
    local okOther, whyOther = ns.receive(otherDb, otherPet, "Rowan Frost", "Morth", ambigKnightRoster)
    check(not okOther and whyOther == "not for this character",
        "petition for namesake Knight must be rejected, got: " .. tostring(okOther) .. " / " .. tostring(whyOther))

    -- Two-word Squire (Rowan Frost, me = "Rowan") receiving 3-sealed Campaign udl.favor-credit
    local cSquire = newClient("Rowan")
    local sns = cSquire.ns
    local squireRoster = makeForeverRoster(cSquire, "Rowan", BASE_ROWS)
    local squireDb = {}
    check(sns.receive(squireDb, assignJson, "Rumor Graveborn", "Rowan", squireRoster) == "campaign-assignment")
    local witJson = sns.buildCampaignWitness(petJson, {
        reviewer = "Morth Ironbone", outcome = "Supports completion",
        observations = "Seen at the gate.", reference = "BL-WIT-1", now = now - 80,
    })
    local judgJson = sns.buildCampaignJudgment(petJson, witJson, {
        outcome = "Verified", reviewer = "Rumor Graveborn",
        reference = "BL-JDG-1", notes = "Verified.", now = now - 60,
    })
    local ck, cerr = deliverThreeSeals(sns, squireDb, judgJson, {["Rowan Frost"] = true}, "Rowan", squireRoster)
    check(ck == "campaign-judgment", "two-word Squire should receive judgment, got: " .. tostring(cerr))

    local creditJson = sns.buildCampaignCredit(judgJson, {
        reviewer = "Rumor Graveborn", reference = "BL-CR-1", now = now - 40,
    })
    local fk, ferr = deliverThreeSeals(sns, squireDb, creditJson, {["Rowan Frost"] = true}, "Rowan", squireRoster)
    check(fk == "campaign-credit", "two-word Squire must receive Campaign credit, got: " .. tostring(ferr))
    check(sns.campaignFavor(squireDb, "Rowan") == questFavor,
        "campaignFavor must count credited Campaign Favor for two-word Squire, got: " .. tostring(sns.campaignFavor(squireDb, "Rowan")))

    -- Namesake Squire (Rowan Stone) Campaign credit must NOT be accepted by Rowan Frost (me = "Rowan")
    local squireAmbigRoster = makeForeverRoster(cSquire, "Rowan", BASE_ROWS)
    squireAmbigRoster["Rowan Stone"] = {full = "Rowan Stone-Forever", display = "Rowan Stone", rank = "Squire", online = true}
    local stoneAssign = sns.buildAssignment(opJson, {
        character = "Rowan Stone", rank = "Squire", questId = questId,
        reviewer = "Rumor Graveborn", reference = "BL-AS-3", now = now - 150,
    })
    local stonePet = sns.buildCampaignPetition(stoneAssign, {evidence = "Stone.", now = now - 100})
    local stoneJudg = sns.buildCampaignJudgment(stonePet, nil, {
        outcome = "Verified", reviewer = "Rumor Graveborn",
        reference = "BL-JDG-2", notes = "Verified.", now = now - 60,
    })
    local stoneCredit = sns.buildCampaignCredit(stoneJudg, {
        reviewer = "Rumor Graveborn", reference = "BL-CR-2", now = now - 40,
    })
    local sk, serr = deliverThreeSeals(sns, squireDb, stoneCredit, {["Rowan Stone"] = true}, "Rowan", squireAmbigRoster)
    check(not sk and serr == "not for this character",
        "Campaign credit for namesake Squire must be rejected, got: " .. tostring(sk) .. " / " .. tostring(serr))
    local skDirect, serrDirect = sns.receiveCampaign(squireDb, stoneCredit, sns.decode(stoneCredit), "Rumor Graveborn", "Rowan", squireAmbigRoster)
    check(not skDirect and serrDirect == "not for this character",
        "receiveCampaign Campaign credit for namesake Squire must be rejected, got: " .. tostring(skDirect) .. " / " .. tostring(serrDirect))
    check(sns.campaignFavor(squireDb, "Rowan") == questFavor, "namesake credit must not add to my campaignFavor")
end)

-- 2. Campaign out-of-order udl.campaign-witness waiting queue, reload survival, and replay validation
test("campaign_witness_ooo_waiting_queue", function()
    local cOff = newClient("Duskhelm")
    local ns, now = cOff.ns, cOff.env.time()
    local offRoster = makeForeverRoster(cOff, "Duskhelm", BASE_ROWS)
    local questId, campName = pickCampaignQuest(ns, "Squire")

    local opJson = ns.buildOperation({
        campaign = campName, leader = "Morth Ironbone",
        start = "2026-12-10", ["end"] = "2027-01-10",
        objectives = "Scout the ruins.", reviewer = "Rumor Graveborn", reference = "BL-OP-10", now = now - 300,
    })
    opJson = ns.advanceOperation(opJson, {reviewer = "Rumor Graveborn", reference = "BL-OP-11", now = now - 200})
    local assignJson = ns.buildAssignment(opJson, {
        character = "Rowan Frost", rank = "Squire", questId = questId,
        reviewer = "Rumor Graveborn", reference = "BL-AS-10", now = now - 150,
    })
    local petJson = ns.buildCampaignPetition(assignJson, {evidence = "Cleared the watchtower.", now = now - 100})
    local witJson = ns.buildCampaignWitness(petJson, {
        reviewer = "Morth Ironbone", outcome = "Supports completion",
        observations = "Confirmed with my own eyes.", reference = "BL-WIT-10", now = now - 80,
    })
    local key = ns.assignmentKey(ns.decode(assignJson))

    -- Case A: witness arrives before assignment and before petition, survives reload, then petition + assignment arrive
    local dbA = {}
    local wk, werr = ns.receive(dbA, witJson, "Morth Ironbone", "Duskhelm", offRoster)
    check(wk == "campaign-witness-waiting", "out-of-order witness must be queued, got: " .. tostring(werr))
    local dropped
    dbA, dropped = reloadDb(ns, dbA)
    check(dropped == 0 and dbA.waitingCampaignWitnesses and next(dbA.waitingCampaignWitnesses) ~= nil,
        "waiting campaign witness must survive reload with zero dropped parts")

    check(ns.receive(dbA, assignJson, "Rumor Graveborn", "Duskhelm", offRoster) == "campaign-assignment")
    check(ns.receive(dbA, petJson, "Rowan Frost", "Duskhelm", offRoster) == "campaign-petition")
    check(dbA.campaignDeeds[key] and type(dbA.campaignDeeds[key].testimony) == "string",
        "waiting witness must replay when matching petition arrives")
    check(ns.decode(dbA.campaignDeeds[key].testimony).observations == "Confirmed with my own eyes.",
        "replayed testimony must match original witness")

    -- Case B: witness arrives before petition, petition arrives before assignment -> both replay when assignment arrives
    local dbB = {}
    check(ns.receive(dbB, witJson, "Morth Ironbone", "Duskhelm", offRoster) == "campaign-witness-waiting")
    check(ns.receive(dbB, petJson, "Rowan Frost", "Duskhelm", offRoster) == "campaign-petition-waiting")
    check(ns.receive(dbB, assignJson, "Rumor Graveborn", "Duskhelm", offRoster) == "campaign-assignment")
    check(dbB.campaignDeeds[key] and type(dbB.campaignDeeds[key].testimony) == "string",
        "waiting witness must also replay when queued petition replays on assignment")

    -- Case C: non-Knight/non-Council sender is refused immediately and never queued
    local dbC = {}
    local fakeWit = ns.buildCampaignWitness(petJson, {
        reviewer = "Rowan Frost", outcome = "Supports completion",
        observations = "Fake.", reference = "BL-WIT-11", now = now - 70,
    })
    local fk, ferr = ns.receive(dbC, fakeWit, "Rowan Frost", "Duskhelm", offRoster)
    check(not fk, "non-appointed non-Knight must be rejected, got: " .. tostring(fk) .. " / " .. tostring(ferr))
    check(not dbC.waitingCampaignWitnesses or not next(dbC.waitingCampaignWitnesses),
        "rejected witness must not be queued")

    -- Case D: queued witness is re-validated on replay if sender loses Knight rank before petition arrives
    local dbD = {}
    check(ns.receive(dbD, witJson, "Morth Ironbone", "Duskhelm", offRoster) == "campaign-witness-waiting")
    local demotedRoster = makeForeverRoster(cOff, "Duskhelm", BASE_ROWS)
    demotedRoster["Morth Ironbone"].rank = "Squire"
    check(ns.receive(dbD, assignJson, "Rumor Graveborn", "Duskhelm", demotedRoster) == "campaign-assignment")
    check(ns.receive(dbD, petJson, "Rowan Frost", "Duskhelm", demotedRoster) == "campaign-petition")
    check(not dbD.campaignDeeds[key].testimony,
        "replayed witness must be refused if sender lost Knight/Council rank before petition arrived")

    -- Case E: 14-day TTL expiry on waiting witness
    local dbE = {}
    check(ns.receive(dbE, witJson, "Morth Ironbone", "Duskhelm", offRoster) == "campaign-witness-waiting")
    for _, w in pairs(dbE.waitingCampaignWitnesses) do
        w.at = now - (ns.WAITING_CAMPAIGN_DAYS * 86400 + 10)
    end
    check(ns.receive(dbE, assignJson, "Rumor Graveborn", "Duskhelm", offRoster) == "campaign-assignment")
    check(ns.receive(dbE, petJson, "Rowan Frost", "Duskhelm", offRoster) == "campaign-petition")
    check(not dbE.campaignDeeds[key].testimony, "expired waiting witness (>14d) must not replay")
end)

-- 3. Calendar two-word signups, GuildHunt, Nights, and ns.raceTeams (including old 1-word signups and namesake safety)
test("calendar_signup_hunt_nights_and_raceteams_twoword", function()
    local cRowan = newClient("Rowan")
    local ns, now = cRowan.ns, cRowan.env.time()
    local rowanRoster = makeForeverRoster(cRowan, "Rowan", BASE_ROWS)
    local rowanAmbig = makeForeverRoster(cRowan, "Rowan", BASE_ROWS)
    rowanAmbig["Rowan Stone"] = {full = "Rowan Stone-Forever", display = "Rowan Stone", rank = "Squire", level = 60, online = true}

    local startTime = now + 3600
    local endTime = startTime + 3600
    local startStr = cRowan.env.date("!%Y-%m-%d %H:%M", startTime)
    local endStr = cRowan.env.date("!%Y-%m-%d %H:%M", endTime)
    local huntJson = ns.buildEvent({
        organizer = "Rumor Graveborn", kind = ns.HUNT_KIND, place = "Ashenvale",
        startsAt = startStr, ends = endStr, from = startTime, to = endTime, size = 10, notes = "Hunt", clock = now,
    })
    local huntEv = ns.decode(huntJson)

    -- Local saveSignup on two-word character stores under canonical two-word key and works with huntSigned / myCalendarRecords
    local dbSelf = {events = {}, signups = {}}
    check(ns.receive(dbSelf, huntJson, "Rumor Graveborn", "Rowan", rowanRoster) == "event")
    local signupJson = ns.saveSignup(dbSelf, huntEv, "Rowan", "Damage", "Coming", rowanRoster)
    check(dbSelf.signups[huntEv.id]["rowan frost"] and dbSelf.signups[huntEv.id]["rowan frost"].status == "Coming",
        "saveSignup must store under two-word canonical key")
    check(ns.huntSigned(dbSelf, huntEv.id, "Rowan", rowanRoster) == "Coming",
        "huntSigned with roster must match self first name")
    check(ns.huntSigned(dbSelf, huntEv.id, "Rowan") == "Coming",
        "huntSigned without roster must match self first name")
    local nowStr = cRowan.env.date("!%Y-%m-%d %H:%M", now)
    local mine = ns.myCalendarRecords(dbSelf, "Rowan", nowStr)
    check(#mine == 1, "myCalendarRecords must find two-word self signup")

    -- When namesake Rowan Stone ALSO signs up on same event, huntSigned without roster still resolves self via mine mark
    local stoneSignup = ns.buildSignup(huntEv, "Rowan Stone", "Damage", "Coming", "", now + 5)
    check(ns.receive(dbSelf, stoneSignup, "Rowan Stone", "Rowan", rowanAmbig) == "signup")
    check(ns.huntSigned(dbSelf, huntEv.id, "Rowan") == "Coming",
        "huntSigned without roster must still identify own signup when namesake also signed up")

    -- Peer receiving two-word signup (and legacy 0.289.0 1-word signup without namesake) accepts udl.hunt-list
    local cPeer = newClient("Duskhelm")
    local pns = cPeer.ns
    local peerRoster = makeForeverRoster(cPeer, "Duskhelm", BASE_ROWS)
    local peerAmbig = makeForeverRoster(cPeer, "Duskhelm", BASE_ROWS)
    peerAmbig["Rowan Stone"] = {full = "Rowan Stone-Forever", display = "Rowan Stone", rank = "Squire", level = 60, online = true}
    local dbPeer = {events = {}, signups = {}}
    check(pns.receive(dbPeer, huntJson, "Rumor Graveborn", "Duskhelm", peerRoster) == "event")
    local legacySignup = pns.buildSignup(huntEv, "Rowan", "Damage", "Coming", "", now)
    check(pns.receive(dbPeer, legacySignup, "Rowan", "Duskhelm", peerRoster) == "signup")
    local hObj = {id = huntEv.id, place = "Ashenvale", title = huntEv.title, from = startTime, to = endTime, lists = {}}
    local listJson = pns.buildHuntList(hObj, "Rowan", endTime - 10)
    cPeer.env.time = function() return endTime + 10 end
    local hk, herr = pns.receive(dbPeer, listJson, "Rowan Frost", "Duskhelm", peerRoster)
    check(hk == "hunt", "hunt-list for two-word member with canonicalized signup must succeed, got: " .. tostring(herr))

    -- Old saved 1-word signup in db.signups works when no namesake, refused when namesake exists
    local dbOld = {events = {}, signups = {}}
    check(pns.receive(dbOld, huntJson, "Rumor Graveborn", "Duskhelm", peerRoster) == "event")
    dbOld.signups[huntEv.id] = {rowan = {character = "Rowan", role = "Damage", status = "Coming", signedAt = pns.timestamp(now - 100)}}
    local hkOld, herrOld = pns.receive(dbOld, listJson, "Rowan Frost", "Duskhelm", peerRoster)
    check(hkOld == "hunt", "old saved 1-word signup must match two-word sender when no namesake exists, got: " .. tostring(herrOld))

    local dbOldAmbig = {events = {}, signups = {}}
    check(pns.receive(dbOldAmbig, huntJson, "Rumor Graveborn", "Duskhelm", peerAmbig) == "event")
    dbOldAmbig.signups[huntEv.id] = {rowan = {character = "Rowan", role = "Damage", status = "Coming", signedAt = pns.timestamp(now - 100)}}
    local listJsonFrost = pns.buildHuntList(hObj, "Rowan Frost", endTime - 10)
    local hkAmbig, herrAmbig = pns.receive(dbOldAmbig, listJsonFrost, "Rowan Frost", "Duskhelm", peerAmbig)
    check(not hkAmbig and herrAmbig == "not signed up",
        "ambiguous 1-word saved signup must not match when namesake exists, got: " .. tostring(hkAmbig) .. " / " .. tostring(herrAmbig))

    -- Race Night: two-word signup + 1-word party list in udl.race-run + ns.raceTeams + nightReady
    local rStart = now - 3600
    local rEnd = rStart + 3600
    local raceJson = pns.buildEvent({
        organizer = "Rumor Graveborn", kind = pns.RACE_KIND, place = "Scholomance",
        startsAt = cPeer.env.date("!%Y-%m-%d %H:%M", rStart), ends = cPeer.env.date("!%Y-%m-%d %H:%M", rEnd),
        from = rStart, to = rEnd, size = 5, notes = "Race", clock = now - 4000,
    })
    local raceEv = pns.decode(raceJson)
    local dbRace = {events = {}, signups = {}}
    cPeer.env.time = function() return rStart + 1200 end
    check(pns.receive(dbRace, raceJson, "Rumor Graveborn", "Duskhelm", peerRoster) == "event")
    local sRowan = pns.buildSignup(raceEv, "Rowan Frost", "Damage", "Coming", "", rStart - 600)
    local sCaelum = pns.buildSignup(raceEv, "Caelum Dusk", "Damage", "Coming", "", rStart - 500)
    check(pns.receive(dbRace, sRowan, "Rowan Frost", "Duskhelm", peerRoster) == "signup")
    check(pns.receive(dbRace, sCaelum, "Caelum Dusk", "Duskhelm", peerRoster) == "signup")

    local run1 = pns.toJson({schema = "udl.race-run", version = 1, event = raceEv.id, by = "Rowan", secs = 900, n = 6, clear = 1, who = {"Rowan", "Caelum"}, at = rStart + 950})
    local run2 = pns.toJson({schema = "udl.race-run", version = 1, event = raceEv.id, by = "Caelum", secs = 905, n = 6, clear = 1, who = {"Rowan", "Caelum"}, at = rStart + 960})
    local rk1, rerr1 = pns.receive(dbRace, run1, "Rowan Frost", "Duskhelm", peerRoster)
    local rk2, rerr2 = pns.receive(dbRace, run2, "Caelum Dusk", "Duskhelm", peerRoster)
    check(rk1 == "pve" and rk2 == "pve", "two-word race-run must pass signup check: " .. tostring(rerr1) .. " / " .. tostring(rerr2))

    local teams = pns.raceTeams(pns.raceBook(dbRace, raceEv), peerRoster)
    check(#teams == 1 and #teams[1].who == 2, "raceTeams must pair 1-word party list with 2-word reporters")

    -- Also works when ns.raceTeams is called without roster after take resolved names
    local teamsNoRoster = pns.raceTeams(pns.raceBook(dbRace, raceEv))
    check(#teamsNoRoster == 1 and #teamsNoRoster[1].who == 2, "raceTeams without roster must pair resolved runs")

    -- Ambiguous namesake in ns.raceTeams(b, roster) must be refused
    local manualBook = {
        from = rStart,
        list = {
            ["rowan frost"] = {by = "Rowan Frost", secs = 900, n = 6, clear = true, who = {"Rowan", "Caelum"}, at = rStart + 950},
            ["caelum dusk"] = {by = "Caelum Dusk", secs = 905, n = 6, clear = true, who = {"Rowan", "Caelum"}, at = rStart + 960},
        },
    }
    local ambigTeams = pns.raceTeams(manualBook, peerAmbig)
    check(#ambigTeams == 0, "raceTeams must refuse ambiguous 1-word party name when namesake exists")

    -- nightReady for two-word self (me = "Rowan", display = "Rowan Frost") with roster and without roster
    local readyBook = {
        id = raceEv.id,
        from = rStart,
        to = rEnd,
        coming = {["rowan frost"] = true, ["caelum dusk"] = true},
        list = {["rowan frost"] = {by = "Rowan Frost", at = rStart + 950}, ["caelum dusk"] = {by = "Caelum Dusk", at = rStart + 960}},
        held = {
            ["caelum dusk"] = {at = rEnd + 1740, since = rStart, list = {["rowan frost"] = rStart + 950, ["caelum dusk"] = rStart + 960}},
        },
    }
    local r1Ok, r1Sure = ns.nightReady(readyBook, "Rowan", rEnd + ns.NIGHT_SETTLE + 10, rEnd + 100, false, dbSelf, rowanRoster)
    check(r1Ok == true and r1Sure == true, "nightReady with roster must recognize two-word self without waiting")
    local r2Ok, r2Sure = ns.nightReady(readyBook, "Rowan", rEnd + ns.NIGHT_SETTLE + 10, rEnd + 100, false, dbSelf)
    check(r2Ok == true and r2Sure == true, "nightReady without roster must recognize two-word self via signup/book")
end)

-- 4. GuildHunt drainWaitingHuntResults: out-of-order hunt-result without activeAlias + re-validation + namesake safety
test("guildhunt_drain_waiting_results_twoword_and_namesake", function()
    local c = newClient("Vigil")
    local ns, now = c.ns, c.env.time()
    local roster = makeForeverRoster(c, "Vigil", BASE_ROWS)
    local ambigRoster = makeForeverRoster(c, "Vigil", BASE_ROWS)
    ambigRoster["Caelum Stone"] = {full = "Caelum Stone-Forever", display = "Caelum Stone", rank = "Knight", level = 60, online = true}

    local startTime = now - 3600
    local endTime = now - 600
    local huntJson = ns.buildEvent({
        organizer = "Caelum Dusk", kind = ns.HUNT_KIND, place = "Ashenvale",
        startsAt = c.env.date("!%Y-%m-%d %H:%M", startTime), ends = c.env.date("!%Y-%m-%d %H:%M", endTime),
        from = startTime, to = endTime, size = 10, notes = "Hunt", clock = now - 4000,
    })
    local huntEv = ns.decode(huntJson)
    local resJson = ns.toJson({
        schema = "udl.hunt-result", version = 1, id = huntEv.id, by = "Caelum",
        place = "Ashenvale", title = huntEv.title, from = startTime, to = endTime,
        at = endTime + 10, kills = 14, hunters = 3, top = "Rowan Frost:7;Caelum Dusk:5;Vigil Ashgrave:2",
    })

    -- Out-of-order hunt-result arrives before udl.event, then drained without activeAlias for Caelum Dusk
    local db = {events = {}, signups = {}}
    local wk, werr = ns.receive(db, resJson, "Caelum Dusk", "Vigil", roster)
    check(wk == "hunt-waiting", "hunt-result before event must wait, got: " .. tostring(werr))
    local ek, eerr = ns.receiveCalendar(db, huntJson, huntEv, "Caelum Dusk", "Vigil", roster)
    check(ek == "event", "event must be accepted, got: " .. tostring(eerr))
    local h = ns.hunts(db)[huntEv.id]
    check(h and h.res and h.res.kills == 14 and h.res.hunters == 3,
        "drainWaitingHuntResults must replay two-word sender's result even when activeAlias is not set")

    -- Re-validation on replay: if sender is neither organizer nor Inner Council when event arrives, refuse
    local dbDemoted = {events = {}, signups = {}}
    local otherHuntJson = ns.buildEvent({
        organizer = "Morth Ironbone", kind = ns.HUNT_KIND, place = "Ashenvale",
        startsAt = c.env.date("!%Y-%m-%d %H:%M", startTime), ends = c.env.date("!%Y-%m-%d %H:%M", endTime),
        from = startTime, to = endTime, size = 10, notes = "Hunt", clock = now - 4000,
    })
    local otherEv = ns.decode(otherHuntJson)
    local caelumRes = ns.toJson({
        schema = "udl.hunt-result", version = 1, id = otherEv.id, by = "Caelum Dusk",
        place = "Ashenvale", title = otherEv.title, from = startTime, to = endTime,
        at = endTime + 10, kills = 9, hunters = 2, top = "Caelum Dusk:9",
    })
    check(ns.receive(dbDemoted, caelumRes, "Caelum Dusk", "Vigil", roster) == "hunt-waiting")
    check(ns.receive(dbDemoted, otherHuntJson, "Morth Ironbone", "Vigil", roster) == "event")
    local hDemoted = ns.hunts(dbDemoted)[otherEv.id]
    check(not (hDemoted and hDemoted.res),
        "drainWaitingHuntResults must refuse queued result from member who is neither organizer nor Inner Council")

    -- Namesake safety on replay: ambiguous 1-word r.by ("Caelum") when Caelum Stone exists must be refused
    local dbAmbig = {events = {}, signups = {}}
    local directWaiting = {
        id = huntEv.id, sender = "Caelum Dusk", at = now,
        r = ns.decode(resJson),
    }
    dbAmbig.waitingHuntResults = {[huntEv.id .. "|caelum dusk"] = directWaiting}
    check(ns.receive(dbAmbig, huntJson, "Caelum Dusk", "Vigil", ambigRoster) == "event")
    local hAmbig = ns.hunts(dbAmbig)[huntEv.id]
    check(not (hAmbig and hAmbig.res),
        "drainWaitingHuntResults must refuse ambiguous 1-word r.by when namesake exists")
end)

-- 5. Blooding Escort: two-word escort credited on udl.escort-move arrived, plus namesake safety
test("blooding_escort_arrived_twoword_and_namesake", function()
    local c = newClient("Rowan")
    local ns, env = c.ns, c.env
    local t0 = env.time()
    local curTime = t0
    env.time = function() return curTime end
    env.GetServerTime = function() return curTime end

    local roster = makeForeverRoster(c, "Rowan", BASE_ROWS)
    local ambigRoster = makeForeverRoster(c, "Rowan", BASE_ROWS)
    ambigRoster["Rowan Stone"] = {full = "Rowan Stone-Forever", display = "Rowan Stone", rank = "Squire", level = 60, online = true}

    local zone = "Elwynn Forest"
    env.GetRealZoneText = function() return zone end
    env.GetZoneText = function() return zone end
    local origGroupedWith = ns.panel.groupedWith
    ns.panel.groupedWith = function(who) return ns.sameName(who, "Vigil Ashgrave") or ns.sameName(who, "Vigil") end

    local db = {}
    local askJson = ns.buildEscort("Vigil Ashgrave", "Goldshire", "Westfall", 20, t0)
    check(ns.receive(db, askJson, "Vigil Ashgrave", "Rowan", roster) == "escort")
    local askRec = ns.decode(askJson)

    -- Two-word escort (me = "Rowan", display = "Rowan Frost") takes locally
    local takeJson = ns.buildEscortMove("Rowan", askRec.id, "take")
    local tk, terr = ns.receiveEscort(db, ns.decode(takeJson), "Rowan", roster, "Rowan", t0)
    check(tk == "escort-move", "local take must succeed, got: " .. tostring(terr))

    -- Escort travels to another zone and time advances past ESCORT_MIN_SECONDS
    zone = "Westfall"
    ns.escortNoteZone(db, "Rowan")
    curTime = t0 + ns.ESCORT_MIN_SECONDS + 20

    -- Traveller broadcasts arrived naming "Rowan Frost"
    local arrJson = ns.buildEscortMove("Vigil Ashgrave", askRec.id, "arrived", {"Rowan Frost"}, 0)
    local ak, aerr = ns.receive(db, arrJson, "Vigil Ashgrave", "Rowan", roster)
    check(ak == "escort-done", "escort arrived must succeed, got: " .. tostring(aerr))
    local e = ns.escorts(db)[askRec.id]
    check(not e.outOfGroup and not e.noTravel, "escort must not fail travel/group check")
    check(e.credited and #e.credited == 1 and ns.sameName(e.credited[1], "Rowan"),
        "two-word escort must be credited under local me name for Souls and Safe Passage mark")

    -- 0.289.0 1-word escort name without namesake still credits
    local dbLegacy = {}
    curTime = t0
    zone = "Elwynn Forest"
    local ask2 = ns.buildEscort("Vigil Ashgrave", "Goldshire", "Westfall", 20, t0 + 1)
    local ask2Rec = ns.decode(ask2)
    check(ns.receive(dbLegacy, ask2, "Vigil Ashgrave", "Rowan", roster) == "escort")
    check(ns.receiveEscort(dbLegacy, ns.decode(ns.buildEscortMove("Rowan", ask2Rec.id, "take")), "Rowan", roster, "Rowan", t0) == "escort-move")
    zone = "Westfall"
    ns.escortNoteZone(dbLegacy, "Rowan")
    curTime = t0 + ns.ESCORT_MIN_SECONDS + 20
    local arrLegacy = ns.toJson({schema = "udl.escort-move", version = 1, id = ask2Rec.id, by = "Vigil Ashgrave", kind = "arrived", escorts = {"Rowan"}, deaths = 0})
    check(ns.receive(dbLegacy, arrLegacy, "Vigil Ashgrave", "Rowan", roster) == "escort-done")
    local eLeg = ns.escorts(dbLegacy)[ask2Rec.id]
    check(eLeg.credited and #eLeg.credited == 1 and ns.sameName(eLeg.credited[1], "Rowan"),
        "legacy 1-word escort must credit when no namesake exists")

    -- Namesake safety: Rowan Stone arriving must NOT credit Rowan Frost (even if Rowan Frost took locally)
    local dbStone = {}
    curTime = t0
    zone = "Elwynn Forest"
    local ask3 = ns.buildEscort("Vigil Ashgrave", "Goldshire", "Westfall", 20, t0 + 2)
    local ask3Rec = ns.decode(ask3)
    check(ns.receive(dbStone, ask3, "Vigil Ashgrave", "Rowan", ambigRoster) == "escort")
    check(ns.receiveEscort(dbStone, ns.decode(ns.buildEscortMove("Rowan", ask3Rec.id, "take")), "Rowan", ambigRoster, "Rowan", t0) == "escort-move")
    zone = "Westfall"
    ns.escortNoteZone(dbStone, "Rowan")
    curTime = t0 + ns.ESCORT_MIN_SECONDS + 20
    local arrStone = ns.toJson({schema = "udl.escort-move", version = 1, id = ask3Rec.id, by = "Vigil Ashgrave", kind = "arrived", escorts = {"Rowan Stone"}, deaths = 0})
    check(ns.receive(dbStone, arrStone, "Vigil Ashgrave", "Rowan", ambigRoster) == "escort-done")
    local eStone = ns.escorts(dbStone)[ask3Rec.id]
    check(#(eStone.credited or {}) == 0,
        "namesake escort Rowan Stone must NOT credit Rowan Frost")

    -- Explicit two-word Rowan Frost arriving WITH namesake Rowan Stone on roster MUST credit Rowan Frost
    local dbSelfAmbig = {}
    curTime = t0
    zone = "Elwynn Forest"
    local ask4 = ns.buildEscort("Vigil Ashgrave", "Goldshire", "Westfall", 20, t0 + 3)
    local ask4Rec = ns.decode(ask4)
    check(ns.receive(dbSelfAmbig, ask4, "Vigil Ashgrave", "Rowan", ambigRoster) == "escort")
    check(ns.receiveEscort(dbSelfAmbig, ns.decode(ns.buildEscortMove("Rowan", ask4Rec.id, "take")), "Rowan", ambigRoster, "Rowan", t0) == "escort-move")
    zone = "Westfall"
    ns.escortNoteZone(dbSelfAmbig, "Rowan")
    curTime = t0 + ns.ESCORT_MIN_SECONDS + 20
    local arrSelfAmbig = ns.toJson({schema = "udl.escort-move", version = 1, id = ask4Rec.id, by = "Vigil Ashgrave", kind = "arrived", escorts = {"Rowan Frost"}, deaths = 0})
    check(ns.receive(dbSelfAmbig, arrSelfAmbig, "Vigil Ashgrave", "Rowan", ambigRoster) == "escort-done")
    local eSelfAmbig = ns.escorts(dbSelfAmbig)[ask4Rec.id]
    ns.panel.groupedWith = origGroupedWith
    check(eSelfAmbig.credited and #eSelfAmbig.credited == 1 and ns.sameName(eSelfAmbig.credited[1], "Rowan"),
        "explicit two-word Rowan Frost must credit even when namesake Rowan Stone is on roster")
end)

io.write(string.format("\n=== audit-0290-names-modules: %d passed, %d failed ===\n", passed, #failed))
if #failed > 0 then os.exit(1) end
