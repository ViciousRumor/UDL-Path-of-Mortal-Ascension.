-- Regression audit for two-word names, GUID self-disambiguation, out-of-order
-- withdrawals, waiting note replay, and carried judgments recovery validation.
-- Run from an addon repository root: exits 0 on pass, 1 on any failure.

local h = assert(io.open("tests/addon/panel.lua", "rb"), "run from an addon repo root containing tests/addon/panel.lua")
local source = h:read("*a"):gsub("\r\n", "\n")
h:close()
local cut = assert(source:find("local vigil, morth, rumor = newClient", 1, true), "cannot locate newClient cut point")
local newClient = assert(loadstring(source:sub(1, cut - 1) .. "return newClient"))()

local function makeGuildRoster(client, meFirst, rows, myGuid)
    local env = client.env
    local savedNum = env.GetNumGuildMembers
    local savedInfo = env.GetGuildRosterInfo
    local savedLast = env.GetGuildRosterLastOnline
    local savedGuid = env.UnitGUID
    env.GetNumGuildMembers = function() return #rows, #rows end
    env.GetGuildRosterInfo = function(i)
        local r = rows[i]
        if not r then return nil end
        return r.full, r.rankName, r.rankIndex, r.level or 60, r.class or "Warrior",
            r.zone or "Undercity", r.note or "", r.officerNote or "",
            r.online ~= false, 0, (r.classFile or r.class or "WARRIOR"):upper(),
            0, 0, false, false, 0, r.guid
    end
    env.GetGuildRosterLastOnline = function(i)
        local r = rows[i]
        if not r or r.online ~= false then return 0, 0, 0, 0 end
        return 0, 0, r.daysAway or 1, 0
    end
    env.UnitGUID = function(unit)
        if unit == "player" then return myGuid end
        return nil
    end
    local roster = client.ns.readRoster(meFirst)
    env.GetNumGuildMembers = savedNum
    env.GetGuildRosterInfo = savedInfo
    env.GetGuildRosterLastOnline = savedLast
    env.UnitGUID = savedGuid
    return roster
end

local function buildPlanFor(ns, rank, character, mentor, now)
    local r = ns.PICK_RULES[rank]
    local byBranch, legacyIds = {{}, {}, {}}, {}
    for id, q in pairs(ns.catalog) do
        if q.rank == rank and q.category == "Mandatory" and not q.retired and not q.finalStep then
            local b = ns.branchOf(q.activity)
            if q.activity == "Legacy" then
                legacyIds[#legacyIds + 1] = id
            elseif byBranch[b] then
                byBranch[b][#byBranch[b] + 1] = id
            end
        end
    end
    table.sort(legacyIds)
    local picks, used, bCount = {}, {}, {0, 0, 0}
    local function addPick(id)
        if used[id] then return end
        used[id] = true
        picks[#picks + 1] = id
        local b = ns.branchOf(ns.catalog[id].activity)
        if bCount[b] ~= nil then bCount[b] = bCount[b] + 1 end
    end
    for i = 1, math.min(r.legacy or 0, #legacyIds) do addPick(legacyIds[i]) end
    for b = 1, 3 do
        table.sort(byBranch[b])
        for _, id in ipairs(byBranch[b]) do
            if bCount[b] < r.perBranch then addPick(id) end
        end
    end
    for b = 1, 3 do
        for _, id in ipairs(byBranch[b]) do
            if #picks < r.picks then addPick(id) end
        end
    end
    for _, id in ipairs(legacyIds) do
        if #picks < r.picks then addPick(id) end
    end
    local byFavor = {}
    for id, q in pairs(ns.catalog) do
        if q.rank == rank and q.category == "Elective" and not q.retired then
            byFavor[#byFavor + 1] = {id = id, favor = q.favor}
        end
    end
    table.sort(byFavor, function(a, b)
        if a.favor ~= b.favor then return a.favor < b.favor end
        return a.id < b.id
    end)
    local chosen, electives, favor, floor = {}, {}, 0, ns.oathFloor(rank, true)
    for _, q in ipairs(byFavor) do
        if favor < floor then
            local trial = {}
            for k, v in pairs(chosen) do trial[k] = v end
            trial[q.id] = true
            local ok = not ns.treeValid or ns.treeValid(rank, trial)
            if ok then
                chosen[q.id] = true
                electives[#electives + 1] = q.id
                favor = favor + q.favor
            end
        end
    end
    local epicId
    if rank == "Squire" then
        for id, q in pairs(ns.catalog) do
            if q.category == "Epic" then epicId = id; break end
        end
    end
    return ns.buildPlan({
        rank = rank,
        character = character,
        mentor = mentor,
        epic = epicId,
        picks = picks,
        electives = electives,
        now = now,
    })
end

local checks = {}
local function addCheck(name, fn)
    checks[#checks + 1] = {name = name, fn = fn}
end

-- 1. Shared first name with GUID verification vs missing GUID ambiguity
addCheck("shared_first_name_guid_disambiguation", function()
    local rows = {
        {full = "Aldric Stone-Forever",  rankName = "Officer",   rankIndex = 1, class = "Warrior", guid = "Player-1001"},
        {full = "Aldric Vance-Forever",  rankName = "Initiate",  rankIndex = 4, class = "Mage",    guid = "Player-1002"},
        {full = "Theron Graves-Forever", rankName = "Arch Lich", rankIndex = 0, class = "Warlock", guid = "Player-1003"},
        {full = "Bryn Vale-Forever",     rankName = "Officer",   rankIndex = 1, class = "Priest",  guid = "Player-1004"},
    }

    -- 1a: With matching player GUID, Officer Aldric Stone works despite namesake Aldric Vance.
    local c = newClient("Aldric", "Inner Council", {})
    local ns, db, G, env = c.ns, c.ns.panelEnv.db, c.ns.panelEnv.G, c.env
    local now = env.time()
    local roster = makeGuildRoster(c, "Aldric", rows, "Player-1001")
    assert(roster["Aldric"] and roster["Aldric"].self == true, "GUID-verified row must be marked self")
    assert(roster["Aldric"].guid == "Player-1001", "GUID must be recorded on self row")
    assert(ns.selfEntry(roster, "Aldric") == roster["Aldric"], "selfEntry must resolve GUID-verified self")
    local rm, _, rAmbig = ns.rosterEntry(roster, "Aldric")
    assert(rm == nil and rAmbig == true, "remote bare first name must stay ambiguous in rosterEntry")

    local rulingJson = ns.buildRuling("Aldric", "Watch Order", "Hold the gates", "Order", false, now, roster)
    local okSeal, w1, recips = pcall(ns.seal, db, rulingJson, {}, "Aldric", roster)
    assert(okSeal, "GUID-verified Officer must be able to seal: " .. tostring(w1))
    assert(recips["Theron Graves"] and recips["Bryn Vale"] and not recips["Aldric"],
        "seal recipients must include other Council and exclude self")

    local theronSeal = ns.buildSeal(rulingJson, {}, now + 1)
    local kTheron, whyTheron = ns.receive(db, theronSeal, "Theron Graves", "Aldric", roster)
    assert(kTheron == "seal", "GUID-verified Officer must receive Council seals: " .. tostring(whyTheron))
    local brynSeal = ns.buildSeal(rulingJson, {}, now + 2)
    local kBryn, whyBryn = ns.receive(db, brynSeal, "Bryn Vale", "Aldric", roster)
    assert(kBryn == "people-sealed", "third seal must execute ruling for GUID-verified Officer: " .. tostring(whyBryn))

    -- Self-receive works when GUID-verified, including completing a 3-sealed Path for Initiate with namesake.
    local selfPlan = buildPlanFor(ns, "Initiate", "Aldric", nil, now - 10)
    local initRows = {
        {full = "Aldric Stone-Forever",  rankName = "Initiate",  rankIndex = 4, class = "Warrior", guid = "Player-1001"},
        {full = "Aldric Vance-Forever",  rankName = "Initiate",  rankIndex = 4, class = "Mage",    guid = "Player-1002"},
        {full = "Theron Graves-Forever", rankName = "Arch Lich", rankIndex = 0, class = "Warlock", guid = "Player-1003"},
        {full = "Bryn Vale-Forever",     rankName = "Officer",   rankIndex = 1, class = "Priest",  guid = "Player-1004"},
        {full = "Vespera Coldmist-Forever", rankName = "Officer", rankIndex = 1, class = "Mage",   guid = "Player-1005"},
    }
    local initClient = newClient("Aldric", "Initiate", {})
    local initNs, initDb = initClient.ns, initClient.ns.panelEnv.db
    local initRoster = makeGuildRoster(initClient, "Aldric", initRows, "Player-1001")
    local decApprove = ns.buildDecision(selfPlan, nil, {
        outcome = "Approved", reference = "REF-SELF-1", notes = "Approved.", reviewer = "Theron Graves", now = now,
    })
    local sA = ns.buildSeal(decApprove, {"Aldric Stone"}, now)
    local sB = ns.buildSeal(decApprove, {"Aldric Stone"}, now + 1)
    local sC = ns.buildSeal(decApprove, {"Aldric Stone"}, now + 2)
    assert(initNs.receive(initDb, sA, "Theron Graves", "Aldric", initRoster) == "seal",
        "Initiate with GUID self must receive seal for their Path")
    assert(initNs.receive(initDb, sB, "Bryn Vale", "Aldric", initRoster) == "seal",
        "Initiate with GUID self must receive second seal")
    local kSelfPath, wSelfPath = initNs.receive(initDb, sC, "Vespera Coldmist", "Aldric", initRoster)
    assert(kSelfPath == "decision" and initDb.path and initDb.path.id == initNs.decode(selfPlan).draftId,
        "third seal must execute Path approval for GUID-verified member: " .. tostring(wSelfPath))
    -- Seal for namesake Aldric Vance must NOT be accepted by Aldric Stone.
    local vancePlan = buildPlanFor(ns, "Initiate", "Aldric Vance", nil, now - 20)
    local vanceDec = ns.buildDecision(vancePlan, nil, {
        outcome = "Approved", reference = "REF-VANCE-1", notes = "Approved.", reviewer = "Theron Graves", now = now,
    })
    local sVance = ns.buildSeal(vanceDec, {"Aldric Vance"}, now)
    local kVance, wVance = initNs.receive(initDb, sVance, "Theron Graves", "Aldric", initRoster)
    assert(kVance == nil and wVance == "not for this character",
        "seal addressed to namesake must be refused, got: " .. tostring(kVance) .. " / " .. tostring(wVance))

    -- Ambiguous bare first-name broadcast must be refused (prevents namesake impersonation).
    local ambigNews = ns.buildNews({key = "k-self-ambig", kind = "level60", text = "Aldric Stone reached level 60.", subject = "Aldric Stone"}, "Aldric", now)
    local kAmbigNews, wAmbigNews = ns.receive(db, ambigNews, "Aldric", "Aldric", roster)
    assert(kAmbigNews == nil and wAmbigNews and wAmbigNews:find("share that first name", 1, true),
        "ambiguous bare sender must be refused, got: " .. tostring(kAmbigNews) .. " / " .. tostring(wAmbigNews))

    -- Self-receive of own record on Officer client when canonical full sender name is provided.
    local selfNews = ns.buildNews({key = "k-self-1", kind = "level60", text = "Aldric Stone reached level 60.", subject = "Aldric Stone"}, "Aldric Stone", now)
    local kSelfNews, wSelfNews = ns.receive(db, selfNews, "Aldric Stone", "Aldric", roster)
    assert(kSelfNews == "news", "canonical self-receive must work with namesake, got: " .. tostring(wSelfNews))

    -- Recover request on GUID-verified Officer works with namesake.
    local reqJson = ns.buildRecoverRequest("Aldric Vance", now)
    local kReq, whyReq = ns.receive(db, reqJson, "Aldric Vance", "Aldric", roster)
    assert(kReq == "recover-request", "GUID-verified Officer must handle recover-request: " .. tostring(whyReq))

    -- 1b: Without GUID, namesake clash must refuse cleanly and never guess.
    local noGuidClient = newClient("Aldric", "Inner Council", {})
    local ngNs, ngDb, ngG, ngEnv = noGuidClient.ns, noGuidClient.ns.panelEnv.db, noGuidClient.ns.panelEnv.G, noGuidClient.env
    ngEnv.GetGuildInfo = function() return "Undead Lords", "Officer", 1 end
    ngEnv.IsGuildLeader = function() return false end
    ngEnv.UnitLevel = function() return 60 end
    local ngRoster = makeGuildRoster(noGuidClient, "Aldric", rows, nil)
    ngG.addSelf(ngRoster)
    assert(ngRoster["Aldric"] and ngRoster["Aldric"].fromSelf and not ngRoster["Aldric"].self,
        "addSelf must not mark unverified row as self")
    local ngSelf, _, ngAmbig = ngNs.selfEntry(ngRoster, "Aldric")
    assert(ngSelf == nil and ngAmbig == true, "selfEntry without GUID must refuse ambiguous namesake")

    local ngRuling = ngNs.buildRuling("Aldric", "Unverified", "Should fail", "Order", false, now, ngRoster)
    local okNgSeal, errNgSeal = pcall(ngNs.seal, ngDb, ngRuling, {}, "Aldric", ngRoster)
    assert(not okNgSeal, "unverified ambiguous Officer must NOT be allowed to seal")

    local kNgRecv, whyNgRecv = ngNs.receive(ngDb, theronSeal, "Theron Graves", "Aldric", ngRoster)
    assert(kNgRecv == nil, "unverified ambiguous Officer must NOT receive Council seals: " .. tostring(whyNgRecv))

    local kNgSelf, whyNgSelf = ngNs.receive(ngDb, selfNews, "Aldric", "Aldric", ngRoster)
    assert(kNgSelf == nil, "unverified ambiguous self-receive must be refused: " .. tostring(whyNgSelf))

    local kNgReq, whyNgReq = ngNs.receive(ngDb, reqJson, "Aldric Vance", "Aldric", ngRoster)
    assert(kNgReq == nil, "unverified ambiguous Officer must NOT handle recover-request: " .. tostring(whyNgReq))
end)

-- 2. Two-word me aliasing in ns.receive (and Ledger.approvedPath), both directions,
--    0.289.0 sender compatibility, and namesake isolation.
addCheck("receive_me_alias_and_namesake_isolation", function()
    local rows = {
        {full = "Bram Ironhide-Forever",    rankName = "Officer",   rankIndex = 1, class = "Warrior", guid = "Player-2001"},
        {full = "Vespera Coldmist-Forever", rankName = "Officer",   rankIndex = 1, class = "Mage",    guid = "Player-2002"},
        {full = "Theron Graves-Forever",    rankName = "Arch Lich", rankIndex = 0, class = "Warlock", guid = "Player-2003"},
        {full = "Caelum Dusk-Forever",      rankName = "Knight",    rankIndex = 2, class = "Paladin", guid = "Player-2004"},
        {full = "Rowan Frost-Forever",      rankName = "Squire",    rankIndex = 4, class = "Warrior", guid = "Player-2005"},
        {full = "Selene Hollow-Forever",    rankName = "Initiate",  rankIndex = 4, class = "Priest",  guid = "Player-2006"},
        {full = "Dorian Vale-Forever",      rankName = "Recruit",   rankIndex = 5, class = "Rogue",   guid = "Player-2007"},
    }
    local function mk(first, rank, guid)
        local c = newClient(first, rank, {})
        local r = makeGuildRoster(c, first, rows, guid)
        return {c = c, ns = c.ns, db = c.ns.panelEnv.db, me = first, roster = r, now = c.env.time()}
    end
    local off1 = mk("Bram", "Inner Council", "Player-2001")
    local off2 = mk("Vespera", "Inner Council", "Player-2002")
    local arch = mk("Theron", "Inner Council", "Player-2003")
    local knight = mk("Caelum", "Knight", "Player-2004")
    local squire = mk("Rowan", "Squire", "Player-2005")
    local init = mk("Selene", "Initiate", "Player-2006")
    local recruit = mk("Dorian", "Recruit", "Player-2007")
    local now = off1.now

    -- 2a: Death review ask to two-word Knight and answer back to two-word Squire.
    local askJson = squire.ns.buildReviewAsk(squire.me, "Caelum Dusk", {
        at = now - 30, killer = "Gorgon", class = "Rogue", zone = "Ashenvale", level = 55,
    }, "How to handle stun?", now)
    local askObj = squire.ns.decode(askJson)
    squire.ns.reviews(squire.db).mine[askObj.id] = askObj
    local kAsk, wAsk = knight.ns.receive(knight.db, askJson, "Rowan Frost", knight.me, knight.roster)
    assert(kAsk == "review-ask", "two-word Knight must accept review-ask: " .. tostring(wAsk))

    local askRow = knight.ns.reviews(knight.db).inbox[askObj.id]
    local ansJson = knight.ns.buildReviewAnswer(knight.me, askRow, "Keep trinket ready.", "Watch cooldowns.", now + 5)
    local kAns, wAns = squire.ns.receive(squire.db, ansJson, "Caelum Dusk", squire.me, squire.roster)
    assert(kAns == "review-answer", "two-word Squire must accept review-answer: " .. tostring(wAns))

    -- 2b: Recruit activity to two-word Recruit.
    local actJson = knight.ns.buildRecruitActivity({
        recruit = "Dorian Vale", knight = knight.me, title = "Scout Westfall",
        objectives = "Report sightings", proof = "", today = "2027-01-02",
    })
    local kAct, wAct = recruit.ns.receive(recruit.db, actJson, "Caelum Dusk", recruit.me, recruit.roster)
    assert(kAct == "activity", "two-word Recruit must accept recruit-activity: " .. tostring(wAct))

    -- 2c: Hunted catch-up snapshot to two-word Squire.
    squire.ns.hunted(squire.db).asked = now
    off1.ns.hunted(off1.db).latest = 500
    local hAskJson = squire.ns.buildHuntedAsk(squire.me, 0, now)
    local kHAsk, snapJson = off1.ns.receive(off1.db, hAskJson, "Rowan Frost", off1.me, off1.roster)
    assert(kHAsk == "hunted-ask", "Officer must accept hunted-ask: " .. tostring(snapJson))
    local kLad, wLad = squire.ns.receive(squire.db, snapJson, "Bram Ironhide", squire.me, squire.roster)
    assert(kLad == "hunted-ladder", "two-word Squire must accept hunted-ladder: " .. tostring(wLad))

    -- 2d: Squire Path naming two-word Mentor; also Approved Path stores db.path on two-word Squire.
    local planJson = buildPlanFor(squire.ns, "Squire", "Rowan Frost", "Caelum Dusk", now - 60)
    local kPlan, wPlan = knight.ns.receive(knight.db, planJson, "Rowan Frost", knight.me, knight.roster)
    assert(kPlan == "plan", "two-word Mentor must accept Squire Path: " .. tostring(wPlan))

    local decPlan = off1.ns.buildDecision(planJson, nil, {
        outcome = "Approved", reference = "REF-SQ-1", notes = "Approved.", reviewer = off1.me, now = now,
    })
    local pS1 = off1.ns.seal(off1.db, decPlan, {["Rowan Frost"] = true}, off1.me, off1.roster)
    local pS2 = off2.ns.seal(off2.db, decPlan, {["Rowan Frost"] = true}, off2.me, off2.roster)
    local pS3 = arch.ns.seal(arch.db, decPlan, {["Rowan Frost"] = true}, arch.me, arch.roster)
    assert(squire.ns.receive(squire.db, pS1, "Bram Ironhide", squire.me, squire.roster) == "seal")
    assert(squire.ns.receive(squire.db, pS2, "Vespera Coldmist", squire.me, squire.roster) == "seal")
    local kPathDec, wPathDec = squire.ns.receive(squire.db, pS3, "Theron Graves", squire.me, squire.roster)
    assert(kPathDec == "decision", "two-word Squire must accept sealed Path approval: " .. tostring(wPathDec))
    assert(squire.db.path and squire.db.path.id == squire.ns.decode(planJson).draftId,
        "approvedPath and storePath must store db.path for two-word Squire")

    -- 2e: 3-sealed promotion for two-word Initiate updates udlRank and mentor.
    init.db.udlRank = "Initiate"
    init.db.rankEntry = "2026-11-01"
    local promoJson = off1.ns.buildPromotion({
        character = "Selene Hollow", from = "Initiate", mentor = "Caelum Dusk",
        reviewer = off1.me, reference = "REF-PRO-1", now = now,
    })
    local s1 = off1.ns.seal(off1.db, promoJson, {["Selene Hollow"] = true, ["Caelum Dusk"] = true}, off1.me, off1.roster)
    local s2 = off2.ns.seal(off2.db, promoJson, {["Selene Hollow"] = true, ["Caelum Dusk"] = true}, off2.me, off2.roster)
    local s3 = arch.ns.seal(arch.db, promoJson, {["Selene Hollow"] = true, ["Caelum Dusk"] = true}, arch.me, arch.roster)
    assert(init.ns.receive(init.db, s1, "Bram Ironhide", init.me, init.roster) == "seal")
    assert(init.ns.receive(init.db, s2, "Vespera Coldmist", init.me, init.roster) == "seal")
    local kPro, wPro = init.ns.receive(init.db, s3, "Theron Graves", init.me, init.roster)
    assert(kPro == "promotion", "two-word Initiate must accept sealed promotion: " .. tostring(wPro))
    assert(init.db.udlRank == "Squire" and init.db.mentor == "Caelum Dusk",
        "two-word Initiate udlRank and mentor must update on promotion")

    -- 2f: Legacy/0.289.0 sender compatibility (bare first name sender and bare recipient).
    local legacyAsk = squire.ns.buildReviewAsk("Rowan", "Caelum", {
        at = now - 20, killer = "Wolf", class = "Warrior", zone = "Silverpine", level = 40,
    }, "Legacy check?", now + 10)
    local kLeg, wLeg = knight.ns.receive(knight.db, legacyAsk, "Rowan", knight.me, knight.roster)
    assert(kLeg == "review-ask", "0.289.0 bare-name sender/recipient must continue to work: " .. tostring(wLeg))

    -- 2g: Namesake isolation: message addressed to Rowan Vale must NEVER count for Rowan Frost.
    local twinRows = {}
    for _, r in ipairs(rows) do twinRows[#twinRows + 1] = r end
    twinRows[#twinRows + 1] = {full = "Rowan Vale-Forever", rankName = "Squire", rankIndex = 4, class = "Rogue", guid = "Player-2099"}
    local rowanTwinClient = newClient("Rowan", "Squire", {})
    local rtNs, rtDb = rowanTwinClient.ns, rowanTwinClient.ns.panelEnv.db
    local rtRoster = makeGuildRoster(rowanTwinClient, "Rowan", twinRows, "Player-2005")
    local valeAsk = rtNs.decode(rtNs.buildReviewAsk("Rowan Vale", "Caelum Dusk", {
        at = now - 15, killer = "Bear", class = "Rogue", zone = "Hillsbrad", level = 45,
    }, "Other twin", now + 20))
    local frostAsk = rtNs.decode(rtNs.buildReviewAsk("Rowan Frost", "Caelum Dusk", {
        at = now - 14, killer = "Bear", class = "Warrior", zone = "Hillsbrad", level = 45,
    }, "For me", now + 21))
    rtNs.reviews(rtDb).mine[valeAsk.id] = valeAsk
    rtNs.reviews(rtDb).mine[frostAsk.id] = frostAsk
    local ansForVale = knight.ns.buildReviewAnswer("Caelum Dusk", valeAsk, "Tip for Vale.", "", now + 22)
    local kTwinAns, wTwinAns = rtNs.receive(rtDb, ansForVale, "Caelum Dusk", "Rowan", rtRoster)
    assert(kTwinAns == nil and wTwinAns == "not for this character",
        "message addressed to namesake must be rejected, got: " .. tostring(kTwinAns) .. " / " .. tostring(wTwinAns))

    local ansForFrost = knight.ns.buildReviewAnswer("Caelum Dusk", frostAsk, "Tip for Frost.", "", now + 23)
    local kMeAns, wMeAns = rtNs.receive(rtDb, ansForFrost, "Caelum Dusk", "Rowan", rtRoster)
    assert(kMeAns == "review-answer", "message addressed to GUID-verified own display must succeed: " .. tostring(wMeAns))
end)

-- 3. Out-of-order udl.seal-withdraw with two-word Officer + rights re-check on replay
addCheck("seal_withdraw_out_of_order_two_word", function()
    local rows = {
        {full = "Bram Ironhide-Forever",    rankName = "Officer",   rankIndex = 1, class = "Warrior", guid = "Player-3001"},
        {full = "Vespera Coldmist-Forever", rankName = "Officer",   rankIndex = 1, class = "Mage",    guid = "Player-3002"},
        {full = "Theron Graves-Forever",    rankName = "Arch Lich", rankIndex = 0, class = "Warlock", guid = "Player-3003"},
        {full = "Selene Hollow-Forever",    rankName = "Initiate",  rankIndex = 4, class = "Priest",  guid = "Player-3004"},
        {full = "Caelum Dusk-Forever",      rankName = "Knight",    rankIndex = 2, class = "Paladin", guid = "Player-3005"},
    }
    local function mk(first, rank, guid)
        local c = newClient(first, rank, {})
        local r = makeGuildRoster(c, first, rows, guid)
        return {ns = c.ns, db = c.ns.panelEnv.db, me = first, roster = r, now = c.env.time()}
    end
    local off1 = mk("Bram", "Inner Council", "Player-3001")
    local off2 = mk("Vespera", "Inner Council", "Player-3002")
    local arch = mk("Theron", "Inner Council", "Player-3003")
    local now = off1.now

    local promoJson = off1.ns.buildPromotion({
        character = "Selene Hollow", from = "Initiate", mentor = "Caelum Dusk",
        reviewer = off1.me, reference = "REF-WD-1", now = now,
    })
    local w1 = off1.ns.seal(off1.db, promoJson, {["Selene Hollow"] = true}, off1.me, off1.roster)
    local key = off1.ns.fingerprint(off1.ns.minify(promoJson))
    local wdJson = off1.ns.buildWithdraw(key, off1.me, now + 1)

    assert(arch.ns.receive(arch.db, w1, "Bram Ironhide", arch.me, arch.roster) == "seal")
    local wArch = arch.ns.seal(arch.db, promoJson, {["Selene Hollow"] = true}, arch.me, arch.roster)

    -- Out-of-order withdrawal arrives before proposal on off2, then third sealer arrives first.
    local kw = off2.ns.receive(off2.db, wdJson, "Bram Ironhide", off2.me, off2.roster)
    assert(kw == "seal-withdrawn", "early withdrawal must be accepted")
    local ks, ws = off2.ns.receive(off2.db, wArch, "Theron Graves", off2.me, off2.roster)
    local entry = off2.db.seals[key]
    assert(entry and entry.withdrawn ~= nil and ks == nil and ws == "this proposal was withdrawn",
        "two-word Officer early withdrawal must survive another sealer's seal, got: " .. tostring(ks) .. " / " .. tostring(ws))

    -- Re-check sender rights on replay: if withdrawer lost Inner Council seat, pending withdrawal does not block.
    local promo2 = off1.ns.buildPromotion({
        character = "Selene Hollow", from = "Initiate", mentor = "Caelum Dusk",
        reviewer = off1.me, reference = "REF-WD-2", now = now + 10,
    })
    local key2 = off1.ns.fingerprint(off1.ns.minify(promo2))
    local wdJson2 = off1.ns.buildWithdraw(key2, off1.me, now + 11)
    assert(off2.ns.receive(off2.db, wdJson2, "Bram Ironhide", off2.me, off2.roster) == "seal-withdrawn")
    off2.roster["Bram Ironhide"].rank = "Knight"
    off2.roster["Bram Ironhide"].seat = nil
    local wArch2 = arch.ns.seal(arch.db, promo2, {["Selene Hollow"] = true}, arch.me, arch.roster)
    local ks2 = off2.ns.receive(off2.db, wArch2, "Theron Graves", off2.me, off2.roster)
    assert(ks2 == "seal", "demoted withdrawer's stale pending withdrawal must clear on replay")
end)

-- 4. Waiting Mentor notes replay with two-word sender and rights re-check
addCheck("waiting_notes_replay_two_word", function()
    local rows = {
        {full = "Bram Ironhide-Forever", rankName = "Officer", rankIndex = 1, class = "Warrior", guid = "Player-4001"},
        {full = "Caelum Dusk-Forever",   rankName = "Knight",  rankIndex = 2, class = "Paladin", guid = "Player-4002"},
        {full = "Rowan Frost-Forever",   rankName = "Squire",  rankIndex = 4, class = "Warrior", guid = "Player-4003"},
    }
    local off = newClient("Bram", "Inner Council", {})
    local knight = newClient("Caelum", "Knight", {})
    local squire = newClient("Rowan", "Squire", {})
    local now = off.env.time()
    local offRoster = makeGuildRoster(off, "Bram", rows, "Player-4001")
    local offDb = off.ns.panelEnv.db

    -- 4a: Squire names bare "Caelum", note arrives first from "Caelum Dusk", then Path from "Rowan Frost".
    local planJson = buildPlanFor(squire.ns, "Squire", "Rowan", "Caelum", now)
    local noteJson = knight.ns.buildMentorNote(planJson, "Caelum", "Ready for Squire trials.")
    local kn = off.ns.receive(offDb, noteJson, "Caelum Dusk", "Bram", offRoster)
    assert(kn == "note-waiting", "Mentor note arriving early must queue as note-waiting")
    local kp, wp = off.ns.receive(offDb, planJson, "Rowan Frost", "Bram", offRoster)
    assert(kp == "plan", "Path arrival must succeed: " .. tostring(wp))
    local draftId = off.ns.decode(planJson).draftId
    assert(offDb.received[draftId] and offDb.received[draftId].note,
        "waiting Mentor note from two-word Knight must apply when Path arrives")

    -- 4b: Re-check Mentor rights when Path arrives: demoted Mentor's waiting note is NOT applied.
    local planDemoted = buildPlanFor(squire.ns, "Squire", "Rowan", "Caelum", now + 20)
    local noteDemoted = knight.ns.buildMentorNote(planDemoted, "Caelum", "Before demotion.")
    local kn2 = off.ns.receive(offDb, noteDemoted, "Caelum Dusk", "Bram", offRoster)
    assert(kn2 == "note-waiting", "note queued before demotion")
    offRoster["Caelum Dusk"].rank = "Squire"
    local kp2 = off.ns.receive(offDb, planDemoted, "Rowan Frost", "Bram", offRoster)
    assert(kp2 == "plan", "Path still accepted")
    local draftId2 = off.ns.decode(planDemoted).draftId
    assert(offDb.received[draftId2] and not offDb.received[draftId2].note,
        "waiting Mentor note must NOT apply if sender lost Knight/Council rights before replay")

    -- 4c: With namesake Caelum Vale, bare "Caelum" in Path must NOT match Caelum Dusk's waiting note.
    offRoster["Caelum Dusk"].rank = "Knight"
    offRoster["Caelum Vale"] = {full = "Caelum Vale-Forever", display = "Caelum Vale", rank = "Knight", online = true}
    local planTwin = buildPlanFor(squire.ns, "Squire", "Rowan", "Caelum", now + 40)
    local planTwinObj = squire.ns.decode(planTwin)
    planTwinObj.mentor = "Caelum Dusk"
    local noteTwin = knight.ns.buildMentorNote(knight.ns.toJson(planTwinObj), "Caelum Dusk", "Full name note.")
    local kn3 = off.ns.receive(offDb, noteTwin, "Caelum Dusk", "Bram", offRoster)
    assert(kn3 == "note-waiting")
    assert(off.ns.receive(offDb, planTwin, "Rowan Frost", "Bram", offRoster) == "plan")
    local draftId3 = planTwinObj.draftId
    assert(offDb.received[draftId3] and not offDb.received[draftId3].note,
        "waiting note must NOT match ambiguous bare first name in Path")
end)

-- 5. Damaged db.carriedJudgments[rank] non-table validation and re-approval guard
addCheck("carried_judgments_non_table_safe", function()
    local c = newClient("Kaelen")
    local ns, db, now = c.ns, c.ns.panelEnv.db, c.env.time()
    local planJson = buildPlanFor(ns, "Initiate", "Kaelen", nil, now - 7200)
    local draft = ns.decode(planJson)
    local roster = {
        Kaelen = {rank = "Recruit"},
        Veyra  = {rank = "Inner Council", seat = "Arch Lich"},
        Dorn   = {rank = "Inner Council", seat = "Officer"},
        Sable  = {rank = "Inner Council", seat = "Officer"},
    }
    db.seatList = nil

    local dec1 = ns.buildDecision(planJson, nil, {
        outcome = "Approved", reference = "Ref-1", notes = "Approved", reviewer = "Veyra", now = now - 3600,
    })
    assert(ns.receive(db, ns.buildSeal(dec1, {"Kaelen"}, now - 3600), "Veyra", "Kaelen", roster))
    assert(ns.receive(db, ns.buildSeal(dec1, {"Kaelen"}, now - 3599), "Dorn", "Kaelen", roster))
    assert(ns.receive(db, ns.buildSeal(dec1, {"Kaelen"}, now - 3598), "Sable", "Kaelen", roster))
    assert(db.path and db.path.id == draft.draftId, "first approval stores db.path")

    local dec2 = ns.buildDecision(planJson, nil, {
        outcome = "Revision required", reference = "Ref-2", notes = "Hold", reviewer = "Veyra", now = now - 1800,
    })
    assert(ns.receive(db, dec2, "Veyra", "Kaelen", roster))
    assert(db.path == nil and db.pathUndone and db.pathUndone.id == draft.draftId, "withdrawn Path moves to pathUndone")

    -- 5a: ns.mendSaved drops non-table carriedJudgments[rank] entries.
    db.carriedJudgments = {Initiate = "corrupted"}
    local reloaded = ns.unpackRecords(ns.packRecords(db))
    local mended, dropped = ns.mendSaved(reloaded)
    assert(dropped >= 1 and mended.carriedJudgments and mended.carriedJudgments.Initiate == nil,
        "mendSaved must drop non-table carriedJudgments[rank], dropped=" .. tostring(dropped))

    -- 5b: Direct re-approval even if carriedJudgments[rank] is corrupted in memory must not crash.
    mended.carriedJudgments = {Initiate = "corrupted"}
    local dec3 = ns.buildDecision(planJson, nil, {
        outcome = "Approved", reference = "Ref-3", notes = "Re-approved", reviewer = "Veyra", now = now - 60,
    })
    assert(ns.receive(mended, ns.buildSeal(dec3, {"Kaelen"}, now - 60), "Veyra", "Kaelen", roster))
    assert(ns.receive(mended, ns.buildSeal(dec3, {"Kaelen"}, now - 59), "Dorn", "Kaelen", roster))
    local ok, res, why = pcall(ns.receive, mended, ns.buildSeal(dec3, {"Kaelen"}, now - 58), "Sable", "Kaelen", roster)
    assert(ok and res == "decision", "re-approval with damaged carriedJudgments[rank] must not crash: " .. tostring(res) .. " / " .. tostring(why))
    assert(mended.path and mended.path.id == draft.draftId, "re-approved Path must be stored")
end)

local failed = 0
for _, item in ipairs(checks) do
    local ok, err = pcall(item.fn)
    if ok then
        io.write("PASS: " .. item.name .. "\n")
    else
        failed = failed + 1
        io.write("FAIL: " .. item.name .. ": " .. tostring(err) .. "\n")
    end
end
if failed > 0 then
    io.write(string.format("%d check(s) failed.\n", failed))
    os.exit(1)
end
io.write(string.format("All %d checks passed.\n", #checks))
