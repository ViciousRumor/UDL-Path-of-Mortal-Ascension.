-- Two-word names and roster lookup audit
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

_run_section("core", function()
-- Two-word surname and core roster-lookup verification suite.
-- Run from an addon repository root (either baseline copy or patched clone):
--   C:\Lua51\lua5.1.exe <path-to-this-file>
-- Exits 1 if any check fails, 0 if all checks pass.

local h = assert(io.open("tests/addon/panel.lua", "rb"), "run from an addon repo root containing tests/addon/panel.lua")
local source = h:read("*a"):gsub("\r\n", "\n")
h:close()
local cut = assert(source:find("local vigil, morth, rumor = newClient", 1, true), "cannot locate newClient cut point")
local newClient = assert(loadstring(source:sub(1, cut - 1) .. "return newClient"))()

-- Build a real WoW: Forever roster via ns.readRoster(meFirst):
--   - Own row is rekeyed to roster[meFirst] with self = true and display = "First Last".
--   - All other guildmates remain keyed under their full two-word name "Other Last".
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

local GUILD_ROWS = {
    {full = "Rumor Graveborn-Forever",    rankName = "Arch Lich", rankIndex = 0, level = 60, class = "Warlock", classFile = "WARLOCK", online = true},
    {full = "Duskhelm Blackwood-Forever", rankName = "Officer",   rankIndex = 1, level = 60, class = "Priest",  classFile = "PRIEST",  online = true},
    {full = "Morth Ironbone-Forever",     rankName = "Knight",    rankIndex = 2, level = 60, class = "Warrior", classFile = "WARRIOR", online = true},
    {full = "Thorne Duskblade-Forever",   rankName = "Knight",    rankIndex = 2, level = 60, class = "Rogue",   classFile = "ROGUE",   online = true},
    {full = "Vigil Ashgrave-Forever",     rankName = "Squire",    rankIndex = 4, level = 60, class = "Warrior", classFile = "WARRIOR", online = true},
    {full = "Alden Frost-Forever",        rankName = "Squire",    rankIndex = 4, level = 45, class = "Mage",    classFile = "MAGE",    online = false, daysAway = 2},
    {full = "Sable-Forever",              rankName = "Squire",    rankIndex = 4, level = 60, class = "Rogue",   classFile = "ROGUE",   online = true},
    {full = "Bram Hollow-Forever",        rankName = "Recruit",   rankIndex = 5, level = 20, class = "Warrior", classFile = "WARRIOR", online = true},
}

-- Roster with two members sharing the first name "Morth" for ambiguity refusal tests.
local AMBIG_ROWS = {
    {full = "Rumor Graveborn-Forever",    rankName = "Arch Lich", rankIndex = 0, level = 60, class = "Warlock", classFile = "WARLOCK", online = true},
    {full = "Duskhelm Blackwood-Forever", rankName = "Officer",   rankIndex = 1, level = 60, class = "Priest",  classFile = "PRIEST",  online = true},
    {full = "Morth Ironbone-Forever",     rankName = "Knight",    rankIndex = 2, level = 60, class = "Warrior", classFile = "WARRIOR", online = true},
    {full = "Morth Stone-Forever",        rankName = "Knight",    rankIndex = 2, level = 60, class = "Warrior", classFile = "WARRIOR", online = true},
    {full = "Vigil Ashgrave-Forever",     rankName = "Squire",    rankIndex = 4, level = 60, class = "Warrior", classFile = "WARRIOR", online = true},
}

local function buildSquirePlan(ns, character, mentor, now)
    local r = ns.PICK_RULES["Squire"]
    local byBranch, legacyIds = {{}, {}, {}}, {}
    for id, q in pairs(ns.catalog) do
        if q.rank == "Squire" and q.category == "Mandatory" and not q.retired and not q.finalStep then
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
        if q.rank == "Squire" and q.category == "Elective" and not q.retired then
            byFavor[#byFavor + 1] = {id = id, favor = q.favor}
        end
    end
    table.sort(byFavor, function(a, b)
        if a.favor ~= b.favor then return a.favor < b.favor end
        return a.id < b.id
    end)
    local chosen, electives, favor, floor = {}, {}, 0, ns.oathFloor("Squire", true)
    for _, q in ipairs(byFavor) do
        if favor < floor then
            local trial = {}
            for k, v in pairs(chosen) do trial[k] = v end
            trial[q.id] = true
            local ok = not ns.treeValid or ns.treeValid("Squire", trial)
            if ok then
                chosen[q.id] = true
                electives[#electives + 1] = q.id
                favor = favor + q.favor
            end
        end
    end
    return ns.buildPlan({
        rank = "Squire",
        character = character,
        mentor = mentor,
        picks = picks,
        electives = electives,
        now = now,
    })
end

local function reloadDb(ns, db)
    local packed = ns.packRecords(db)
    local copy = ns.unpackRecords(packed)
    ns.mendSaved(copy)
    return copy
end

local checks = {}
local function addCheck(name, fn)
    checks[#checks + 1] = {name = name, fn = fn}
end

-- 1. Mentor note consent for two-word surname Mentor
addCheck("mentor_note_consent_two_word", function()
    local c = newClient("Rumor")
    local ns, now = c.ns, c.env.time()
    local rumorRoster = makeForeverRoster(c, "Rumor", GUILD_ROWS)
    local icDb = {}
    local planJson = buildSquirePlan(ns, "Vigil", "Morth", now - 300)
    assert(ns.receive(icDb, planJson, "Vigil", "Rumor", rumorRoster))
    local noteJson = ns.buildMentorNote(planJson, "Morth", "Steady progress through every trial.")
    assert(ns.receive(icDb, noteJson, "Morth", "Rumor", rumorRoster))
    local consentJson = ns.buildNoteConsent(noteJson, "Morth", now)
    local ck, cerr = ns.receive(icDb, consentJson, "Morth", "Rumor", rumorRoster)
    assert(ck == "note-share", "expected mentor consent accepted, got: " .. tostring(cerr))
    -- Another Knight cannot consent for Morth's note
    local badConsent = ns.toJson({
        schema = "udl.mentor-note-consent", version = 1,
        noteId = ns.noteId(noteJson), character = "Vigil", mentor = "Thorne",
        consentedAt = ns.timestamp(now),
    })
    local bk = ns.receive(icDb, badConsent, "Thorne", "Rumor", rumorRoster)
    assert(not bk, "another Knight must not consent for Morth's note")
end)

-- 2. War Camp planned by two-word surname player
addCheck("warcamp_plan_two_word", function()
    local c = newClient("Rumor")
    local ns, now = c.ns, c.env.time()
    local rumorRoster = makeForeverRoster(c, "Rumor", GUILD_ROWS)
    local rumorDb = {}
    local campJson = ns.buildCamp("plan", "Morth", {
        id = "Morth-" .. now,
        at = now + 3600,
        pieces = {"Cooking", "Portal"},
        place = "Tirisfal Glades",
        map = 1420, x = 0.5, y = 0.5,
    }, now)
    local kind, info = ns.receive(rumorDb, campJson, "Morth", "Rumor", rumorRoster)
    assert(kind == "camp-plan", "expected War Camp plan accepted, got: " .. tostring(kind) .. " / " .. tostring(info))
    -- Reload preserves camp
    local reloaded = reloadDb(ns, rumorDb)
    assert(ns.campNow(reloaded, now) ~= nil, "expected camp to survive reload")
end)

-- 3. Warden self-approval and roll on two-word roster (plus ambiguity refusal)
addCheck("warden_self_approval_and_roll", function()
    local c = newClient("Vigil")
    local ns, now = c.ns, c.env.time()
    local vigilRoster = makeForeverRoster(c, "Vigil", GUILD_ROWS)
    local vigilDb = {}
    local sealJson = ns.buildBond("Rumor", "warden-seal", {member = "Vigil Ashgrave", ok = 1}, now)
    local sk, serr = ns.receive(vigilDb, sealJson, "Rumor", "Vigil", vigilRoster)
    assert(sk == "bond-warden-seal", "expected self warden-seal accepted, got: " .. tostring(serr))
    assert(ns.bonds(vigilDb).wardens["vigil"], "expected Vigil stored under canonical key")

    local vigilDb2 = {}
    local rollJson = ns.buildBond("Rumor", "warden-roll", {text = "Vigil Ashgrave,Morth Ironbone"}, now)
    local rk, rerr = ns.receive(vigilDb2, rollJson, "Rumor", "Vigil", vigilRoster)
    assert(rk == "bond-warden-roll", "expected warden-roll accepted, got: " .. tostring(rerr))
    assert(ns.bonds(vigilDb2).wardens["vigil"], "expected Vigil in wardens after roll")
    assert(ns.bonds(vigilDb2).wardens["morth ironbone"], "expected Morth Ironbone in wardens after roll")

    -- Ambiguous first name "Morth" on roster with two Morths must be rejected
    local ambigRoster = makeForeverRoster(c, "Vigil", AMBIG_ROWS)
    local ambigDb = {}
    local ambigSeal = ns.buildBond("Rumor", "warden-seal", {member = "Morth", ok = 1}, now)
    local ak = ns.receive(ambigDb, ambigSeal, "Rumor", "Vigil", ambigRoster)
    assert(not ak, "ambiguous warden-seal must be rejected")
end)

-- 4. Mutual Blood Pact between two-word surname players (plus reload + ambiguity)
addCheck("blood_pact_mutual_two_word", function()
    local c = newClient("Vigil")
    local ns, now = c.ns, c.env.time()
    local vigilRoster = makeForeverRoster(c, "Vigil", GUILD_ROWS)
    local vigilDb = {}
    local vigilOffer = ns.buildBond("Vigil", "pact", {to = "Morth Ironbone", since = now}, now)
    local k1, e1 = ns.receive(vigilDb, vigilOffer, "Vigil", "Vigil", vigilRoster)
    assert(k1 == "bond-offer", "expected own offer stored, got: " .. tostring(e1))
    local morthOffer = ns.buildBond("Morth", "pact", {to = "Vigil Ashgrave", since = now}, now)
    local k2, e2 = ns.receive(vigilDb, morthOffer, "Morth", "Vigil", vigilRoster)
    assert(k2 == "bond-pact", "expected mutual Blood Pact to complete, got: " .. tostring(k2) .. " / " .. tostring(e2))
    assert(ns.pactOf(vigilDb, "Vigil") ~= nil, "expected ns.pactOf to find Vigil's pact")
    local reloaded = reloadDb(ns, vigilDb)
    assert(ns.pactOf(reloaded, "Vigil") ~= nil, "expected pact to survive reload")

    -- Ambiguous first-name partner must be refused
    local ambigRoster = makeForeverRoster(c, "Vigil", AMBIG_ROWS)
    local ambigDb = {}
    local ambigOffer = ns.buildBond("Vigil", "pact", {to = "Morth", since = now}, now)
    local ak = ns.receive(ambigDb, ambigOffer, "Vigil", "Vigil", ambigRoster)
    assert(not ak, "ambiguous pact partner must be refused")
end)

-- 5. Layer invite ask and reply for two-word surname player (plus ambiguity)
addCheck("bringme_layer_ask_and_reply", function()
    local c = newClient("Vigil")
    local ns, now = c.ns, c.env.time()
    local vigilRoster = makeForeverRoster(c, "Vigil", GUILD_ROWS)
    local vigilDb = {}
    local askJson = ns.buildBring("Morth", "ask", "layer:Skarlok", now, "Vigil Ashgrave", 0)
    local kind, info = ns.receive(vigilDb, askJson, "Morth", "Vigil", vigilRoster)
    assert(kind == "bringme", "expected layer ask accepted, got: " .. tostring(info))
    assert(info.to == "Vigil", "expected canonical recipient Vigil, got: " .. tostring(info.to))

    local b = ns.bringBook(vigilDb)
    b.mine = {event = "layer:Skarlok", at = now, full = {}}
    local sentJson = ns.buildBring("Morth", "sent", "layer:Skarlok", now + 1, "Vigil Ashgrave", now)
    local sk, sinfo = ns.receive(vigilDb, sentJson, "Morth", "Vigil", vigilRoster)
    assert(sk == "bringme" and type(sinfo) == "table" and sinfo.mine == true,
        "expected sent reply for Vigil Ashgrave to match own ask")

    -- Ambiguous recipient must be rejected
    local ambigRoster = makeForeverRoster(c, "Vigil", AMBIG_ROWS)
    local ambigDb = {}
    local ambigAsk = ns.buildBring("Rumor", "ask", "layer:Skarlok", now, "Morth", 0)
    local ak = ns.receive(ambigDb, ambigAsk, "Rumor", "Vigil", ambigRoster)
    assert(not ak, "ambiguous bringme recipient must be rejected")
end)

-- 6. Guest and Avoid accept two-word player names and still reject bad names
addCheck("guest_and_avoid_two_word_names", function()
    local c = newClient("Vigil")
    local ns, now = c.ns, c.env.time()
    local vigilRoster = makeForeverRoster(c, "Vigil", GUILD_ROWS)
    local vigilDb = {}
    local guestJson = ns.buildGuest("Morth", "ev-1", "Grom Hellscream", "Damage", now, false)
    local gk, gerr = ns.receive(vigilDb, guestJson, "Morth", "Vigil", vigilRoster)
    assert(gk == "guest", "expected two-word guest accepted, got: " .. tostring(gerr))

    local avoidJson = ns.buildAvoid("Morth", "Grom Hellscream", "Left mid-run", now)
    local ak, aerr = ns.receive(vigilDb, avoidJson, "Morth", "Vigil", vigilRoster)
    assert(ak == "avoid", "expected two-word avoid accepted, got: " .. tostring(aerr))

    -- Three-word or bad-char name still rejected
    local badGuest = ns.buildGuest("Morth", "ev-1", "One Two Three", "Damage", now, false)
    assert(not ns.receive(vigilDb, badGuest, "Morth", "Vigil", vigilRoster), "three-word guest must be rejected")
    -- Guildmate two-word name still rejected as guest
    local mateGuest = ns.buildGuest("Morth", "ev-1", "Alden Frost", "Damage", now, false)
    assert(not ns.receive(vigilDb, mateGuest, "Morth", "Vigil", vigilRoster), "guildmate must not be added as guest")
end)

-- 7. Integrity witness rule matches two-word Knight witness (and refuses ambiguous first name)
addCheck("integrity_witness_two_word", function()
    local c = newClient("Rumor")
    local ns, now = c.ns, c.env.time()
    local rumorRoster = makeForeverRoster(c, "Rumor", GUILD_ROWS)
    local icDb = {}
    local planJson = buildSquirePlan(ns, "Vigil", "Morth", now - 300)
    local plan = ns.decode(planJson)
    local questId = plan.mandatoryQuestIds[1]
    local pathObj = {character = "Vigil", rank = "Squire", id = plan.draftId, quests = plan.mandatoryQuestIds}
    local evidence = "[BL-LOG a77] 2026-12-30 20:00 - Boss: VanCleef - with UDL: Morth"
    local petJson = ns.exportPetition(ns.petition(pathObj, questId, evidence))
    assert(ns.receive(icDb, petJson, "Vigil", "Rumor", rumorRoster) == "petition")
    local ansJson = ns.toJson({
        schema = "udl.witness-answer", version = 1, id = "a77",
        member = "Vigil", witness = "Morth", confirmed = true,
    })
    assert(ns.receive(icDb, ansJson, "Morth", "Rumor", rumorRoster) == "witness-answer")
    local _, entry = next(icDb.petitions)
    local _, needed, met = ns.integrityReport(icDb, entry, {entry}, rumorRoster)
    assert(needed == true and met == true, "expected Knight Morth Ironbone to satisfy witness rule")

    -- Ambiguous first name "Morth" on roster with two Morths must NOT satisfy witness rule
    local ambigRoster = makeForeverRoster(c, "Rumor", AMBIG_ROWS)
    local _, aneeded, amet = ns.integrityReport(icDb, entry, {entry}, ambigRoster)
    assert(aneeded == true and amet == false, "ambiguous witness first name must not satisfy witness rule")
end)

-- 8. Campaign leader with two-word surname (assignment, petition, judgment, plus non-matching same-first-name leader)
addCheck("campaign_leader_two_word", function()
    local c = newClient("Morth")
    local ns, now = c.ns, c.env.time()
    local morthRoster = makeForeverRoster(c, "Morth", GUILD_ROWS)
    local morthDb = {}
    local questId, campName
    for id, q in pairs(ns.catalog) do
        if q.category == "Campaign" and q.rank == "Squire" then questId, campName = id, q.campaign; break end
    end
    local opJson = ns.buildOperation({
        campaign = campName, leader = "Morth Ironbone",
        start = "2026-12-10", ["end"] = "2027-01-10",
        objectives = "Hold the frontier.", reviewer = "Rumor", reference = "BL-OP-1", now = now - 300,
    })
    opJson = ns.advanceOperation(opJson, {reviewer = "Rumor", reference = "BL-OP-2", now = now - 200})
    assert(ns.receive(morthDb, opJson, "Rumor", "Morth", morthRoster) == "campaign")
    local assignJson = ns.buildAssignment(opJson, {
        character = "Vigil Ashgrave", rank = "Squire", questId = questId,
        reviewer = "Rumor", reference = "BL-AS-1", now = now - 100,
    })
    local ak, aerr = ns.receive(morthDb, assignJson, "Rumor", "Morth", morthRoster)
    assert(ak == "campaign-assignment", "expected Morth to receive assignment, got: " .. tostring(aerr))

    -- Assignment for a DIFFERENT Morth ("Morth Stone") must be rejected on Morth Ironbone's client
    local ambigRoster = makeForeverRoster(c, "Morth", {
        {full = "Rumor Graveborn-Forever", rankName = "Arch Lich", rankIndex = 0, level = 60, class = "Warlock", online = true},
        {full = "Morth Ironbone-Forever",  rankName = "Knight",    rankIndex = 2, level = 60, class = "Warrior", online = true},
        {full = "Vigil Ashgrave-Forever",  rankName = "Squire",    rankIndex = 4, level = 60, class = "Warrior", online = true},
    })
    ambigRoster["Morth Stone"] = {full = "Morth Stone-Forever", display = "Morth Stone", rank = "Knight", online = true}
    local otherOp = ns.buildOperation({
        campaign = campName, leader = "Morth Stone",
        start = "2026-12-10", ["end"] = "2027-01-10",
        objectives = "Hold the east.", reviewer = "Rumor", reference = "BL-OP-3", now = now - 300,
    })
    otherOp = ns.advanceOperation(otherOp, {reviewer = "Rumor", reference = "BL-OP-4", now = now - 200})
    local otherAssign = ns.buildAssignment(otherOp, {
        character = "Vigil Ashgrave", rank = "Squire", questId = questId,
        reviewer = "Rumor", reference = "BL-AS-2", now = now - 100,
    })
    local otherDb = {}
    local okOther = ns.receive(otherDb, otherAssign, "Rumor", "Morth", ambigRoster)
    assert(not okOther, "assignment for Morth Stone must not be accepted by Morth Ironbone")
end)

-- 9. Lean one-person-deep on two-word roster
addCheck("lean_one_person_deep_two_word", function()
    local c = newClient("Rumor")
    local ns, now = c.ns, c.env.time()
    local rumorRoster = makeForeverRoster(c, "Rumor", GUILD_ROWS)
    local db = {}
    ns.leanRaid(db, "Morth", now - 3600)
    local items = ns.leanOn(db, rumorRoster, now, "Rumor")
    local foundRaid = false
    for _, it in ipairs(items) do if it.key == "raid" then foundRaid = true end end
    assert(foundRaid, "expected ns.leanOn to detect single raid leader Morth on two-word roster")
end)

-- 10. Bone Games draftCanPick and refuseStake on two-word roster (plus ambiguity refusal)
addCheck("bone_games_draft_and_refuse_stake", function()
    local c = newClient("Vigil")
    local ns, now = c.ns, c.env.time()
    local vigilRoster = makeForeverRoster(c, "Vigil", GUILD_ROWS)
    local db = {}
    local week = ns.mondayWeek(now)
    local mon = ns.mondayStart(week) + 3600
    local ok1, res1 = ns.draftCanPick(db, week, "Vigil", "Duskhelm", vigilRoster, mon)
    assert(ok1 and res1 == "Duskhelm Blackwood", "expected Duskhelm resolved, got: " .. tostring(res1))
    -- Cannot draft self by full two-word name
    local okSelf = ns.draftCanPick(db, week, "Vigil", "Vigil Ashgrave", vigilRoster, mon)
    assert(not okSelf, "must not allow drafting self by two-word display name")
    -- Ambiguous first name must be refused with clear message
    local ambigRoster = makeForeverRoster(c, "Vigil", AMBIG_ROWS)
    local okAmb, ambMsg = ns.draftCanPick(db, week, "Vigil", "Morth", ambigRoster, mon)
    assert(not okAmb and tostring(ambMsg):find("more than one", 1, true),
        "expected ambiguous draft pick refused clearly, got: " .. tostring(ambMsg))

    -- Oracle late-stake refusal routed via ns.receive with first-name subject
    local openAt = now - 86400 * 3
    local prop = {id = "prop-1", at = openAt, closes = openAt + 86400, by = "Rumor", subject = "Morth Ironbone", kind = "boss", stakes = {}}
    ns.games(db).oracle["prop-1"] = prop
    local close = ns.oracleStakeBy(prop)
    local refusalJson = ns.toJson({
        schema = "udl.bonegame", version = 1, kind = "refusal", by = "Rumor",
        id = "prop-1", subject = "Duskhelm", stakedAt = openAt + 60,
        side = "yes", souls = ns.ORACLE_MIN, at = math.min(now, close + ns.lateGrace() + 60),
    })
    local rk, rerr = ns.receive(db, refusalJson, "Rumor", "Vigil", vigilRoster)
    assert(rk == "game-refusal", "expected late stake refusal for Duskhelm accepted, got: " .. tostring(rerr))
end)

-- 11. Needs close helper and offline relay (case + first name + reload)
addCheck("needs_helper_and_relay", function()
    local c = newClient("Vigil")
    local ns, now = c.ns, c.env.time()
    local vigilRoster = makeForeverRoster(c, "Vigil", GUILD_ROWS)
    local db = {}
    local openJson = ns.toJson({
        schema = "udl.need", version = 1, by = "Morth", at = now - 60,
        id = "ask1", kind = ns.NEED_KINDS[1], text = "Need help with elite quest",
    })
    assert(ns.receive(db, openJson, "Morth", "Vigil", vigilRoster))
    local closeJson = ns.toJson({
        schema = "udl.need-close", version = 1, by = "Morth", at = now,
        id = "ask1", helper = "alden frost",
    })
    assert(ns.receive(db, closeJson, "Morth", "Vigil", vigilRoster))
    local stored = ns.pvePart(db, "needs")["morth ironbone#ask1"]
    assert(stored and stored.helper == "Alden Frost",
        "expected helper resolved to Alden Frost, got: " .. tostring(stored and stored.helper))

    local relayJson = ns.toJson({
        schema = "udl.need-heard", version = 1, by = "Morth", at = now,
        owner = "Alden", id = "ask2", kind = ns.NEED_KINDS[1], text = "Need a Runecloth Bag", madeAt = now - 300,
    })
    local rk, rerr = ns.receive(db, relayJson, "Morth", "Vigil", vigilRoster)
    assert(rk, "expected offline relay for Alden accepted, got: " .. tostring(rerr))
end)

-- 12. Kept catch-up ns.untold for first-name and realm-qualified peers (plus ambiguity refusal)
addCheck("kept_untold_first_and_realm_peer", function()
    local c = newClient("Rumor")
    local ns, now = c.ns, c.env.time()
    local rumorRoster = makeForeverRoster(c, "Rumor", GUILD_ROWS)
    local db = {}
    local campName
    for _, q in pairs(ns.catalog) do if q.category == "Campaign" then campName = q.campaign; break end end
    local opJson = ns.buildOperation({
        campaign = campName, leader = "Morth Ironbone",
        start = "2026-12-10", ["end"] = "2027-01-10",
        objectives = "March north.", reviewer = "Rumor", reference = "BL-OP-2", now = now - 100,
    })
    assert(ns.receive(db, opJson, "Rumor", "Rumor", rumorRoster) == "campaign")
    local outFirst = ns.untold(db, "Rumor", "Duskhelm", rumorRoster, now)
    assert(#outFirst > 0, "expected ns.untold to return campaign for first-name peer Duskhelm")
    local db2 = {}
    assert(ns.receive(db2, opJson, "Rumor", "Rumor", rumorRoster) == "campaign")
    local outRealm = ns.untold(db2, "Rumor", "Duskhelm Blackwood-Forever", rumorRoster, now)
    assert(#outRealm > 0, "expected ns.untold to return campaign for realm-qualified peer")

    local ambigRoster = makeForeverRoster(c, "Rumor", AMBIG_ROWS)
    local outAmb = ns.untold(db2, "Rumor", "Morth", ambigRoster, now)
    assert(#outAmb == 0, "ambiguous peer first name must return empty catch-up")
end)

-- 13. Wanted gear ns.whoCanUse case-insensitive (including old 0.285.0 lowercase save)
addCheck("wanted_gear_who_can_use_case", function()
    local c = newClient("Vigil")
    local ns, now = c.ns, c.env.time()
    local vigilRoster = makeForeverRoster(c, "Vigil", GUILD_ROWS)
    local db = {}
    ns.pvePart(db, "wanted")["morth ironbone"] = {
        at = now,
        list = {{id = 5191, name = "Cruel Barb", place = "The Deadmines", boss = "Edwin VanCleef", runs = 4}},
    }
    local list = ns.whoCanUse(db, vigilRoster, "Vigil", {
        id = 5191, name = "Cruel Barb", level = 19, slot = "INVTYPE_WEAPON", sub = "One-Handed Swords",
    })
    local foundWant = false
    for _, u in ipairs(list) do if u.name == "Morth Ironbone" and u.wants == true then foundWant = true end end
    assert(foundWant, "expected ns.whoCanUse to match wanted gear regardless of member name case")
end)

-- 14. Reviews matchupNote and matchupLines class case normalization (plus old save merge)
addCheck("reviews_matchup_class_case", function()
    local c = newClient("Vigil")
    local ns = c.ns
    local db = {matchups = {PALADIN = {WARRIOR = {k = 2, d = 1}}}}
    ns.matchupNote(db, {kind = "kill", class = "PALADIN"}, "warrior")
    local lines = ns.matchupLines(db, "Paladin")
    assert(lines[1] and lines[1]:find("killed 3, died 1", 1, true),
        "expected merged Paladin kills=3 deaths=1, got: " .. tostring(lines[1]))
end)

-- 15. Core raw-roster siblings: Chronicle, Hunted, Muster, People, RaidLoot, Strikes, Guild
addCheck("core_raw_roster_siblings", function()
    local c = newClient("Vigil")
    local ns, now = c.ns, c.env.time()
    local vigilRoster = makeForeverRoster(c, "Vigil", GUILD_ROWS)
    local ambigRoster = makeForeverRoster(c, "Vigil", AMBIG_ROWS)

    -- Hunted.lua: ns.huntedSeat with first name and self full name
    assert(ns.huntedSeat(vigilRoster, "Duskhelm") == true, "expected huntedSeat to match Duskhelm")
    assert(ns.huntedSeat(ambigRoster, "Morth") == false, "ambiguous name must not match huntedSeat")

    -- Chronicle.lua: forwarded Knight comment with first-name author "Morth"
    local cDb = {}
    local week = "2026-W50"
    cDb.chronicles = {
        ["vigil|" .. week] = {character = "Vigil", week = week, shared = true, comments = {}},
    }
    local cmJson = ns.toJson({
        schema = "udl.chronicle-comment", version = 1,
        character = "Vigil", week = week, id = "cm-1",
        author = "Morth", text = "Strong raid awareness.", commentedAt = ns.timestamp(now),
    })
    local ck, cerr = ns.receive(cDb, cmJson, "Rumor", "Vigil", vigilRoster)
    assert(ck and cDb.chronicles["vigil|" .. week].comments["cm-1"],
        "expected forwarded first-name Knight comment accepted, got: " .. tostring(ck) .. " / " .. tostring(cerr))

    -- People.lua: udl.vouch with first-name forName "Morth" and self full name "Vigil Ashgrave"
    local pDb = {}
    local vouchJson = ns.toJson({
        schema = "udl.vouch", version = 1, by = "Rumor", at = now,
        pid = "Player-1-00000001", forName = "Vigil Ashgrave", role = "tank", place = "Stratholme", on = true,
    })
    local vk, verr = ns.receive(pDb, vouchJson, "Rumor", "Vigil", vigilRoster)
    assert(vk, "expected vouch for self two-word name accepted, got: " .. tostring(verr))

    -- People.lua: udl.brought with first-name forName "Bram" on Officer client
    local ic = newClient("Rumor")
    local rumorRoster = makeForeverRoster(ic, "Rumor", GUILD_ROWS)
    local bDb = {}
    local broughtJson = ic.ns.toJson({
        schema = "udl.brought", version = 1, by = "Duskhelm", at = ic.env.time(),
        pid = "Player-1-00000002", forName = "Bram", source = "A guild event",
    })
    local bk, berr = ic.ns.receive(bDb, broughtJson, "Duskhelm", "Rumor", rumorRoster)
    assert(bk, "expected udl.brought for first-name Bram accepted, got: " .. tostring(berr))

    -- Muster.lua: catchup KOS authored by first-name Officer "Duskhelm"
    local mDb = {}
    local asked = {["Rumor Graveborn"] = true}
    local catchupRec = {
        schema = "udl.catchup", version = 1, by = "Rumor Graveborn", to = "Vigil",
        kos = "Grimjaw~Duskhelm~Camped lowbies~" .. now, marks = "",
    }
    local mk, merr = ns.receiveCatchup(mDb, catchupRec, "Rumor Graveborn", "Vigil", vigilRoster, now, asked)
    assert(mk and ns.kosFind(mDb, "Grimjaw"), "expected catchup KOS by first-name Officer Duskhelm kept, got: " .. tostring(merr))

    -- Guild.lua: recruit activity targeting non-Recruit two-word member by first name must be rejected
    local gDb = {}
    local actJson = ic.ns.toJson({
        schema = "udl.recruit-activity", version = 1, id = "act-1", favor = 0,
        recruit = "Morth", knight = "Duskhelm", title = "Run", objectives = "Help", assignedAt = ic.ns.timestamp(ic.env.time()),
    })
    local gk, gerr = ic.ns.receive(gDb, actJson, "Duskhelm", "Rumor", rumorRoster)
    assert(not gk and tostring(gerr):find("only Recruits", 1, true),
        "expected recruit activity for Knight Morth rejected as non-Recruit, got: " .. tostring(gerr))
end)

local ran, passed, failed = 0, 0, 0
for _, chk in ipairs(checks) do
    ran = ran + 1
    local ok, err = pcall(chk.fn)
    if ok then
        passed = passed + 1
        io.write(string.format("[PASS] %s\n", chk.name))
    else
        failed = failed + 1
        io.write(string.format("[FAIL] %s -> %s\n", chk.name, tostring(err)))
    end
end
io.write(string.format("\nSummary: %d ran, %d passed, %d failed\n", ran, passed, failed))
if failed > 0 then os.exit(1) end
end)

_run_section("panel1", function()
-- 2 verification checks: two-word guild names and roster lookups in Panel files.
-- Synthetic guild data only. Strictly ASCII.
-- Run with CWD set to either copy-4de54dc6 (must FAIL) or the patched clone repo (must PASS).

local h = assert(io.open("tests/addon/panel.lua", "rb"))
local source = h:read("*a"):gsub("\r\n", "\n")
h:close()
local cut = assert(source:find("local vigil, morth, rumor = newClient", 1, true))
local newClient = assert(loadstring(source:sub(1, cut - 1) .. "return newClient"))()

local passed, failed = 0, 0

local function check(cond, msg)
    if not cond then error(tostring(msg or "check failed"), 2) end
end

local function runCheck(name, fn)
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
        print(string.format("%2d. %-52s PASS", passed + failed, name))
    else
        failed = failed + 1
        print(string.format("%2d. %-52s FAIL: %s", passed + failed, name, tostring(err)))
    end
end

-- Build a real WoW: Forever roster shape via ns.readRoster(meFirst):
-- own row is keyed under first name alone (self=true, display=full), everyone else under full two-word name.
local function buildForeverRoster(c, meFirst, members)
    local e = c.env
    local origNum = e.GetNumGuildMembers
    local origInfo = e.GetGuildRosterInfo
    e.GetNumGuildMembers = function() return #members end
    e.GetGuildRosterInfo = function(i)
        local m = members[i]
        return m.full .. "-Forever", m.rankName, m.rankIndex, m.level or 60, m.class or "Warrior",
            m.zone or "Undercity", m.note or "", m.onote or "", m.online ~= false, 0, m.classFile or "WARRIOR"
    end
    local ro = c.ns.readRoster(meFirst)
    e.GetNumGuildMembers = origNum
    e.GetGuildRosterInfo = origInfo
    return ro
end

local FOREVER_GUILD = {
    {full = "Rumor Ashgrave", rankName = "Arch Lich", rankIndex = 0, level = 60, class = "Warlock", classFile = "WARLOCK", online = true},
    {full = "Duskhelm Blackwood", rankName = "Officer", rankIndex = 1, level = 60, class = "Priest", classFile = "PRIEST", online = true},
    {full = "Thorne Graveborn", rankName = "Knight", rankIndex = 2, level = 60, class = "Warrior", classFile = "WARRIOR", online = true},
    {full = "Morth Ironbone", rankName = "Knight", rankIndex = 2, level = 60, class = "Rogue", classFile = "ROGUE", online = true},
    {full = "Vigil Stone", rankName = "Squire", rankIndex = 3, level = 55, class = "Mage", classFile = "MAGE", online = true},
    {full = "Sable", rankName = "Squire", rankIndex = 3, level = 52, class = "Hunter", classFile = "HUNTER", online = true},
    {full = "Alden Frost", rankName = "Initiate", rankIndex = 4, level = 38, class = "Warlock", classFile = "WARLOCK", online = true},
    {full = "Alden Hollow", rankName = "Initiate", rankIndex = 4, level = 41, class = "Mage", classFile = "MAGE", online = true},
}

-- 1. Deed review witness display on two-word surname roster (PanelCouncil.lua)
runCheck("council_deed_witness_display_two_word_and_ambiguous", function()
    local c = newClient("Rumor")
    local ns, pe = c.ns, c.ns.panelEnv
    local db = pe.db
    local ro = buildForeverRoster(c, "Rumor", FOREVER_GUILD)
    pe.roster = ro
    local now = c.env.time()

    -- Route Knight Morth's witness answer through ns.receive (stores under canonical roster key "Morth Ironbone").
    local ansJson = ns.toJson({schema = "udl.witness-answer", version = 1, member = "Vigil Stone", id = "a77", witness = "Morth", confirmed = true, answeredAt = ns.timestamp(now)})
    local kind, why = ns.receive(db, ansJson, "Morth", "Rumor", ro)
    check(kind == "witness-answer", "witness answer accepted via ns.receive: " .. tostring(why))

    local petJson = ns.toJson({character = "Vigil Stone", questId = "UDL-S-0002", evidence = "[BL-LOG a77] 2026-12-01 20:00 - Dungeon: Shadowfang Keep - with UDL: Morth, Alden"})
    local text = pe.describePetition({character = "Vigil Stone", questId = "UDL-S-0002", rank = "Squire", json = petJson, pathApproved = true})
    check(text:find("Morth confirmed", 1, true), "describePetition must match Morth Ironbone witness answer: " .. text)
    -- Ambiguous first name "Alden" (two members: Alden Frost and Alden Hollow) must NOT match another member's answer.
    db.witness["vigil stone|a77"]["Alden Frost"] = true
    local text2 = pe.describePetition({character = "Vigil Stone", questId = "UDL-S-0002", rank = "Squire", json = petJson, pathApproved = true})
    check(text2:find("Morth confirmed", 1, true) and not text2:find("Alden confirmed", 1, true), "ambiguous first name Alden must not match Alden Frost: " .. text2)
end)

-- 2. One-person-deep raid leader scan on two-word roster (PanelCouncil.lua)
runCheck("council_lean_raids_two_word_and_ambiguous", function()
    local c = newClient("Rumor")
    local G, ns, pe, e = c.ns.panel, c.ns, c.ns.panelEnv, c.env
    local db = pe.db
    local ro = buildForeverRoster(c, "Rumor", FOREVER_GUILD)
    pe.roster = ro
    local now = G.serverNow()

    local oldKind, oldRaid, oldLead, oldName = G.instanceKind, e.IsInRaid, e.UnitIsGroupLeader, e.UnitName
    G.instanceKind = function() return "raid" end
    e.IsInRaid = function() return true end
    e.UnitIsGroupLeader = function(u) return u == "raid1" end
    e.UnitName = function(u) return u == "raid1" and "Morth" or nil end
    db.lean = nil
    G.lnRaids(now)
    local raids = ns.leanBook(db).raids
    check(raids["Morth Ironbone"] ~= nil, "lnRaids must record two-word raid leader from first name")

    -- Ambiguous raid leader "Alden" must NOT be recorded under either Alden Frost or Alden Hollow.
    db.lean = nil
    e.UnitName = function(u) return u == "raid1" and "Alden" or nil end
    G.lnRaids(now)
    local raids2 = ns.leanBook(db).raids
    check(not next(raids2), "lnRaids must ignore ambiguous first name Alden")

    G.instanceKind, e.IsInRaid, e.UnitIsGroupLeader, e.UnitName = oldKind, oldRaid, oldLead, oldName
end)

-- 3. PanelRaid: rlRows member rank, rlOfficers Loot Council, rlServe and rlOpen on two-word roster
runCheck("raid_loot_rows_officers_serve_open_two_word", function()
    local c = newClient("Rumor")
    local G, ns, pe, e = c.ns.panel, c.ns, c.ns.panelEnv, c.env
    local db = pe.db
    local ro = buildForeverRoster(c, "Rumor", FOREVER_GUILD)
    pe.roster = ro
    local now = G.serverNow()
    ns.setFeature(db.ui, "raidloot", true)

    -- 3a. G.rlRows: Knight Thorne (first name) rolls 95, Squire Sable rolls 40 with loot-edge = 2 (Members before guests).
    ns.pvePart(db, "set")["loot-edge"] = {v = 2, at = now}
    local oldThere = G.rlThere
    G.rlThere = function() return {"Rumor", "Thorne", "Sable", "Duskhelm", "Alden"} end
    G.rlNew(501, "sr", "Blade of Ash", nil, "EV-sr", "Rumor")
    G.rl.rolls.thorne = 95
    G.rl.rolls.sable = 40
    local rows = G.rlRows()
    check(rows[1] and rows[1].who == "Thorne", "Knight Thorne (95) must rank above Squire Sable (40) as a member, not guest")

    -- 3b. G.rlOfficers: must include Officer Duskhelm Blackwood from first name "Duskhelm", skip self and ambiguous.
    local offs = G.rlOfficers()
    check(offs["Duskhelm Blackwood"] or offs["Duskhelm"], "rlOfficers must find Officer Duskhelm on two-word roster")
    check(not offs["Rumor"] and not offs["Rumor Ashgrave"], "rlOfficers must not include self")
    check(not offs["Alden"] and not offs["Alden Frost"] and not offs["Alden Hollow"], "rlOfficers must not include ambiguous non-officer")

    -- 3c. G.rlServe: queued Loot book sync request for first name "Duskhelm" must not be dropped.
    local answered = false
    local oldAns = G.rlAnswer
    G.rlAnswer = function() answered = true; return true end
    G.rlServed = {}
    G.rlWaiting = {{who = "Duskhelm", have = {}, turn = false, at = now}}
    G.rlServe()
    check(answered == true, "rlServe must serve online two-word member Duskhelm")

    -- 3d. G.rlOpen: outbox entry addressed to first name "Duskhelm" counts online member.
    db.outbox = {o1 = {label = "Loot book", to = {Duskhelm = {done = false}}}}
    local open, _ = G.rlOpen()
    check(open.duskhelm == true, "rlOpen tracks pending Loot book entry")
    db.outbox = nil

    G.rlThere, G.rlAnswer, G.rl = oldThere, oldAns, nil
end)

-- 4. PanelLands: G.ldInvite (two-word first name + ambiguous refusal) and G.ldLevelOf
runCheck("lands_bound_five_invite_and_level_two_word_and_ambiguous", function()
    local c = newClient("Rumor")
    local G, ns, pe = c.ns.panel, c.ns, c.ns.panelEnv
    local db = pe.db
    local ro = buildForeverRoster(c, "Rumor", FOREVER_GUILD)
    pe.roster = ro
    ns.setFeature(db.ui, "boundfive", true)

    -- Unique first name resolves to two-word guildmate.
    local okM, msgM = pcall(G.ldInvite, "Morth")
    check(okM and tostring(msgM):find("Morth Ironbone", 1, true), "ldInvite('Morth') must resolve to Morth Ironbone: " .. tostring(msgM))

    -- Ambiguous first name "Alden" must refuse cleanly and NOT invite either member.
    local okA, errA = pcall(G.ldInvite, "Alden")
    check(not okA and tostring(errA):lower():find("more than one", 1, true), "ldInvite('Alden') must refuse ambiguous first name: " .. tostring(errA))

    -- Full two-word name "Alden Frost" succeeds cleanly.
    local okF, msgF = pcall(G.ldInvite, "Alden Frost")
    check(okF and tostring(msgF):find("Alden Frost", 1, true), "ldInvite('Alden Frost') must succeed: " .. tostring(msgF))

    -- G.ldLevelOf resolves first name and returns nil for ambiguous.
    check(G.ldLevelOf("Vigil") == 55, "ldLevelOf('Vigil') must return 55")
    check(G.ldLevelOf("Alden") == nil, "ldLevelOf('Alden') must return nil for ambiguous first name")
    check(G.ldLevelOf("Alden Hollow") == 41, "ldLevelOf('Alden Hollow') must return 41")
end)

-- 5. PanelGuild: G.tallyFollow (two-word first name, full name, ambiguous refusal) + siblings
runCheck("guild_tally_follow_and_siblings_two_word_and_ambiguous", function()
    local c = newClient("Rumor")
    local G, ns, pe = c.ns.panel, c.ns, c.ns.panelEnv
    local db = pe.db
    local ro = buildForeverRoster(c, "Rumor", FOREVER_GUILD)
    pe.roster = ro
    ns.setFeature(db.ui, "tally", true)

    -- Unique first name and full two-word name both work.
    local ok1, msg1 = pcall(G.tallyFollow, "Duskhelm")
    check(ok1 and tostring(msg1):find("Duskhelm Blackwood", 1, true), "tallyFollow('Duskhelm') must work: " .. tostring(msg1))
    local ok2, msg2 = pcall(G.tallyFollow, "Alden Frost")
    check(ok2 and tostring(msg2):find("Alden Frost", 1, true), "tallyFollow('Alden Frost') must work: " .. tostring(msg2))

    -- Ambiguous first name refused cleanly without mutating tracked list.
    local countBefore = #ns.tallyBook(db).track
    local ok3, err3 = pcall(G.tallyFollow, "Alden")
    check(not ok3 and tostring(err3):lower():find("more than one", 1, true), "tallyFollow('Alden') must refuse ambiguous first name: " .. tostring(err3))
    check(#ns.tallyBook(db).track == countBefore, "ambiguous tallyFollow must not modify track list")

    -- Self full display name refused as self.
    local okSelf, errSelf = pcall(G.tallyFollow, "Rumor Ashgrave")
    check(not okSelf and tostring(errSelf):find("always first", 1, true), "tallyFollow self full name refused: " .. tostring(errSelf))

    -- Sibling: G.memberCells resolves first name on two-word roster.
    local cells = G.memberCells("Thorne", "Test", 1)
    check(cells.name[1] == "Thorne Graveborn", "memberCells('Thorne') must display full name Thorne Graveborn: " .. tostring(cells.name[1]))

    -- Sibling: G.setupBusy resolves first name in outbox.
    db.outbox = {s1 = {label = "Guild setup", to = {Duskhelm = {done = false}}}}
    check(G.setupBusy() == true, "setupBusy must see online two-word member Duskhelm")
    db.outbox = nil
end)

-- 6. Panel.lua: /bl avoid preserves two-word surname casing + sibling checks + reload / 0.285 save / 0.286 peer
runCheck("slash_avoid_keeps_surname_case_and_compat_roundtrip", function()
    local c = newClient("Rumor")
    local G, ns, pe, e = c.ns.panel, c.ns, c.ns.panelEnv, c.env
    local db = pe.db
    local ro = buildForeverRoster(c, "Rumor", FOREVER_GUILD)
    pe.roster = ro
    ns.setFeature(db.ui, "goodstrangers", true)

    check(G.SLASH_KEEPS and G.SLASH_KEEPS.avoid == true, "avoid must be in G.SLASH_KEEPS")
    e.SlashCmdList.UDLBLACKLEDGER("avoid Shadowfoe Frost")
    check(G.companyNow and G.companyNow.avoid and G.companyNow.avoid.name == "Shadowfoe Frost",
        "avoid command must keep two-word surname case (got " .. tostring(G.companyNow and G.companyNow.avoid and G.companyNow.avoid.name) .. ")")

    -- Sibling: Member notes Add note refuses ambiguous first name cleanly.
    G.openView("membernotes")
    G.noteMember:SetText("Alden")
    G.noteText:SetText("Sample note")
    local addBtn
    for _, x in ipairs({pe.views.membernotes:GetChildren()}) do
        if x.GetText and x:GetText() == "Add note" then addBtn = x; break end
    end
    check(addBtn ~= nil, "Add note button found")
    addBtn.scripts.OnClick(addBtn)
    check(tostring(pe.status:GetText() or ""):lower():find("more than one", 1, true),
        "Add note must refuse ambiguous first name Alden: " .. tostring(pe.status:GetText()))

    -- Reload + old 0.285.0 save compatibility: pack/unpack/mendSaved preserves tally track and joinedOn.
    ns.setFeature(db.ui, "tally", true)
    G.tallyFollow("Morth")
    local packed = ns.packRecords(db)
    local restored, dropped = ns.mendSaved(ns.unpackRecords(packed))
    check(dropped == 0 and restored.tally and #restored.tally.track >= 1, "reload preserves tally track with 0 dropped")

    -- 0.286/0.287 peer message routed through ns.receive (witness answer from two-word peer).
    local peerJson = ns.toJson({schema = "udl.witness-answer", version = 1, member = "Sable", id = "b22", witness = "Thorne", confirmed = true, answeredAt = ns.timestamp(e.time())})
    local pk = ns.receive(restored, peerJson, "Thorne", "Rumor", ro)
    check(pk == "witness-answer", "0.286/0.287 peer witness message accepted via ns.receive")
end)

print(string.format("\n2 check summary: %d passed, %d failed", passed, failed))
if failed > 0 then os.exit(1) end
end)

_run_section("panel2", function()
-- 3 verification suite for two-word roster lookups in Panel files.
-- Runs from the target repository root (copy-4de54dc6 or isolated clone) with Lua 5.1.

local h = assert(io.open("tests/addon/panel.lua", "rb"), "cannot open tests/addon/panel.lua")
local src = h:read("*a"):gsub("\r\n", "\n")
h:close()
local cut = assert(src:find("local vigil, morth, rumor = newClient", 1, true), "cannot locate newClient cut")
local newClient = assert(loadstring(src:sub(1, cut - 1) .. "return newClient"))()

local passed, failed = 0, {}
local function check(ok, msg)
    if not ok then error(msg or "assertion failed", 2) end
end
local function test(name, fn)
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
        io.write("[PASS] " .. name .. "\n")
    else
        failed[#failed + 1] = {name = name, err = tostring(err)}
        io.write("[FAIL] " .. name .. " -> " .. tostring(err) .. "\n")
    end
end

-- Build a realistic two-word guild roster using ns.readRoster(meFirst):
-- self is keyed under first name alone with full display name; peers are keyed under two-word full names.
-- Includes two members sharing first name "Alden" to verify ambiguous-name refusal.
local function setupForeverRoster(c, meFirst, meFull, meRank)
    local ns, pe, env = c.ns, c.ns.panelEnv, c.env
    local entries = {
        {meFull .. "-Forever", meRank or "Squire", 1, 60, "Warlock", "Undercity", "", "", true, nil, "WARLOCK"},
        {"Morth Ironbone-Forever", "Knight", 2, 60, "Warrior", "Hillsbrad Foothills", "", "", true, nil, "WARRIOR"},
        {"Rumor Shadowbane-Forever", "Inner Council", 0, 60, "Priest", "Undercity", "", "", true, nil, "PRIEST"},
        {"Alden Blackwood-Forever", "Squire", 3, 60, "Mage", "Duskwood", "", "", true, nil, "MAGE"},
        {"Alden Frost-Forever", "Initiate", 4, 58, "Rogue", "Silverpine Forest", "", "", true, nil, "ROGUE"},
    }
    local savedNum, savedInfo = env.GetNumGuildMembers, env.GetGuildRosterInfo
    env.GetNumGuildMembers = function() return #entries end
    env.GetGuildRosterInfo = function(i)
        local e = entries[i]
        return e[1], e[2], e[3], e[4], e[5], e[6], e[7], e[8], e[9], e[10], e[11]
    end
    local read = ns.readRoster(meFirst)
    env.GetNumGuildMembers, env.GetGuildRosterInfo = savedNum, savedInfo
    for k in pairs(pe.roster) do pe.roster[k] = nil end
    for k, v in pairs(read) do pe.roster[k] = v end
    if pe.roster["Morth Ironbone"] then pe.roster["Morth Ironbone"].daysAway = 4; pe.roster["Morth Ironbone"].online = false end
    return pe.roster
end

-- 1. Bringme / Go to that layer: G.glHeard and G.bmReply match self two-word name and peer first name.
test("bringme_glHeard_and_bmReply_two_word_roster", function()
    local c = newClient("Vigil")
    local ns, pe, G, env = c.ns, c.ns.panelEnv, c.ns.panel, c.env
    local db, now = pe.db, env.time()
    setupForeverRoster(c, "Vigil", "Vigil Ashgrave", "Squire")
    ns.setFeature(db.ui, "sightings", true)
    ns.setFeature(db.ui, "golayer", true)
    db.ui.layerAskOff = nil
    G.bmRoom = function() return "room" end
    local b = ns.bringBook(db)
    b.asks["morth"] = {by = "Morth", event = "layer:Skarlok", layer = "Skarlok", at = now}
    local heard = G.glHeard({kind = "ask", by = "Morth", to = "Vigil Ashgrave", event = "layer:Skarlok"}, b)
    check(heard == true, "glHeard must recognize layer ask")
    check(b.asks["morth"] ~= nil, "glHeard must not drop layer ask addressed to self two-word name")
    check(G.askNow and G.askNow.key == "bringme", "glHeard must open layer ask prompt")

    -- Reply back to peer first name must resolve to two-word roster key
    local postedTo
    local savedPost = pe.courier.post
    pe.courier.post = function(_, to) postedTo = to end
    G.bmReply("full", b.asks["morth"])
    pe.courier.post = savedPost
    check(postedTo and postedTo["Morth Ironbone"] == true, "bmReply must route to two-word roster key")

    -- Ambiguous first name must NOT route to either member
    postedTo = nil
    pe.courier.post = function(_, to) postedTo = to end
    G.bmReply("full", {by = "Alden", event = "layer:Skarlok", layer = "Skarlok", at = now})
    pe.courier.post = savedPost
    check(postedTo == nil, "bmReply must refuse ambiguous first name")
end)

-- 2. G.quickTarget recognizes two-word guildmates when UnitName returns first name.
test("quickTarget_recognizes_two_word_guildmate", function()
    local c = newClient("Vigil")
    local ns, pe, G, env = c.ns, c.ns.panelEnv, c.ns.panel, c.env
    setupForeverRoster(c, "Vigil", "Vigil Ashgrave", "Squire")
    local savedExists, savedName, savedPlayer, savedEnemy = env.UnitExists, env.UnitName, env.UnitIsPlayer, env.UnitIsEnemy
    env.UnitExists = function() return true end
    env.UnitIsPlayer = function() return true end
    env.UnitIsEnemy = function() return false end
    env.UnitName = function() return "Morth" end
    local t = G.quickTarget()
    check(t.guildmate == true, "quickTarget must recognize two-word guildmate by first name")
    -- Non-guildmate stays false
    env.UnitName = function() return "Stranger" end
    local t2 = G.quickTarget()
    check(t2.guildmate == false, "quickTarget must not mark stranger as guildmate")
    env.UnitExists, env.UnitName, env.UnitIsPlayer, env.UnitIsEnemy = savedExists, savedName, savedPlayer, savedEnemy
end)

-- 3. PanelOwnTime: G.reapHeard accepts group Reaping from two-word member, refuses ambiguous; G.reapStand lists them.
test("reapHeard_and_reapStand_two_word_and_ambiguous", function()
    local c = newClient("Vigil")
    local ns, pe, G, env = c.ns, c.ns.panelEnv, c.ns.panel, c.env
    local db, now = pe.db, G.serverNow()
    setupForeverRoster(c, "Vigil", "Vigil Ashgrave", "Squire")
    ns.setFeature(db.ui, "reaping", true)
    G.reapAsk = nil
    local text = ns.reapText(now)
    G.reapHeard(text, "Morth-Forever")
    check(G.reapAsk and G.reapAsk.by == "Morth Ironbone", "reapHeard must accept two-word member by first name")

    -- Ambiguous first name must be ignored
    G.reapAsk = nil
    G.reapHeard(text, "Alden-Forever")
    check(G.reapAsk == nil, "reapHeard must ignore ambiguous first name")

    -- G.reapStand includes two-word member stored by first name (e.g. 0.285.0/0.286.0 peer or own display)
    local b = ns.reaping(db)
    b.list = {morth = {by = "Morth", week = ns.weekKey(now), score = 45, at = now}}
    local rows = {"Run of the week:"}
    G.reapStand(rows)
    local joined = table.concat(rows, "\n")
    check(joined:find("Morth Ironbone", 1, true) and joined:find("45", 1, true), "reapStand must show two-word guildmate score: " .. joined)
end)

-- 4. PanelShared: G.memberNear with bondZoneOnly resolves two-word partner and refuses ambiguous first name.
test("memberNear_bondZoneOnly_two_word_and_ambiguous", function()
    local c = newClient("Vigil")
    local ns, pe, G = c.ns, c.ns.panelEnv, c.ns.panel
    local db = pe.db
    setupForeverRoster(c, "Vigil", "Vigil Ashgrave", "Squire")
    db.ui.bondZoneOnly = true
    local savedZone = G.zoneName
    G.zoneName = function() return "Hillsbrad Foothills" end
    check(G.memberNear("Morth", 40) == true, "memberNear must match two-word partner zone by first name")
    G.zoneName = function() return "Duskwood" end
    check(G.memberNear("Alden", 40) == false, "memberNear must not guess on ambiguous first name")
    check(G.memberNear("Alden Blackwood", 40) == true, "memberNear must match full two-word name")
    G.zoneName = savedZone
end)

-- 5. PanelShared: G.memberName, G.bindMemberDraft, G.refreshNotes resolve unique first name and refuse ambiguous.
test("memberNotes_resolves_unique_and_refuses_ambiguous", function()
    local c = newClient("Rumor")
    local ns, pe, G, env = c.ns, c.ns.panelEnv, c.ns.panel, c.env
    setupForeverRoster(c, "Rumor", "Rumor Shadowbane", "Inner Council")
    env.SlashCmdList.UDLBLACKLEDGER()
    G.openView("membernotes")

    -- Unique first name resolves to two-word roster key
    G.noteMember:SetText("Morth")
    G.refreshNotes()
    local head = G.notesHeading:GetText() or ""
    check(head:find("Morth Ironbone", 1, true), "refreshNotes must resolve unique first name, got: " .. head)

    -- Ambiguous first name does nothing and warns clearly
    G.noteMember:SetText("Alden")
    G.refreshNotes()
    local ambHead = G.notesHeading:GetText() or ""
    check(ambHead == "Member Notes", "refreshNotes must not pick an ambiguous member, got: " .. ambHead)
    local rows = G.notesDetails(nil, "rows")
    local body = ""
    for _, r in ipairs(rows or {}) do if r.shown and r.text then body = body .. " " .. tostring(r.text:GetText() or "") end end
    check(body:find("More than one", 1, true), "refreshNotes must warn clearly on ambiguous first name: " .. body)

    -- Full two-word name works cleanly
    G.noteMember:SetText("Alden Blackwood")
    G.refreshNotes()
    check((G.notesHeading:GetText() or ""):find("Alden Blackwood", 1, true), "refreshNotes must open full two-word name")
end)

-- 6. PanelPath: memberRank resolves two-word guildmate by first name and self by full name; nil on ambiguous.
test("memberRank_two_word_and_ambiguous", function()
    local c = newClient("Vigil")
    local pe = c.ns.panelEnv
    setupForeverRoster(c, "Vigil", "Vigil Ashgrave", "Squire")
    pe.db.members = nil
    check(pe.memberRank("Morth") == "Knight", "memberRank must resolve unique first name to Knight")
    check(pe.memberRank("Vigil Ashgrave") == "Squire", "memberRank must resolve self full two-word name to Squire")
    check(pe.memberRank("Alden") == nil, "memberRank must return nil for ambiguous first name")
    check(pe.memberRank("Alden Frost") == "Initiate", "memberRank must resolve full two-word name")
end)

-- 7. PanelCrew: G.needDraw displays two-word owner display name when stored by first name (0.285/0.286 peer).
test("needDraw_two_word_owner_display_and_self", function()
    local c = newClient("Vigil")
    local ns, pe, G, env = c.ns, c.ns.panelEnv, c.ns.panel, c.env
    local db, now = pe.db, G.serverNow()
    setupForeverRoster(c, "Vigil", "Vigil Ashgrave", "Squire")
    ns.setFeature(db.ui, "needs", true)
    -- Deliver peer ask via ns.receive (0.286/0.287 peer message) and also test a legacy 0.285 first-name entry
    local askKind = ns.NEED_KINDS[1]
    local askJson = ns.toJson({schema = "udl.need", version = 1, id = "ND1", by = "Morth", kind = askKind, text = "Need tank for UBRS", at = now - 60})
    local kind = ns.receive(db, askJson, "Morth-Forever", "Vigil", pe.roster)
    check(kind == "pve", "udl.need must arrive via ns.receive")
    -- Also seed a 0.285.0 saved ask with first-name owner and self full-name owner
    local book = ns.pvePart(db, "needs")
    book["ND-285"] = {id = "ND-285", owner = "Morth", kind = askKind, text = "Legacy first-name ask", at = now - 30}
    book["ND-SELF"] = {id = "ND-SELF", owner = "Vigil Ashgrave", kind = askKind, text = "Self full-name ask", at = now - 20}
    env.SlashCmdList.UDLBLACKLEDGER()
    G.openView("lfg")
    G.subTab = G.subTab or {}
    G.subTab.lfg = "asks"
    G.needDraw()
    local P = G.needPane
    local foundDisplay = false
    for _, r in ipairs(P.page(nil, "rows") or {}) do
        if r.shown and r.text and tostring(r.text:GetText() or ""):find("Legacy first-name ask", 1, true) then
            local right = r.count and tostring(r.count:GetText() or "") or ""
            if right:find("Morth Ironbone", 1, true) then foundDisplay = true end
        end
    end
    check(foundDisplay, "needDraw must resolve first-name owner to two-word display name")
    P.picked = "ND-SELF"
    G.needDraw()
    check(P.close:IsShown(), "needDraw must show Close for self full-name ask")
end)

-- 8. PanelOrder: refreshChronicles, G.rosterTooltip, and G.lsTone resolve two-word members by first name.
test("panelOrder_chronicles_tooltip_and_lsTone_two_word", function()
    local c = newClient("Rumor")
    local ns, pe, G, env = c.ns, c.ns.panelEnv, c.ns.panel, c.env
    local db, now = pe.db, env.time()
    setupForeverRoster(c, "Rumor", "Rumor Shadowbane", "Inner Council")

    -- G.lsTone: Warrior class color vs default fallback
    local warriorColor = G.classColor(pe.roster["Morth Ironbone"])
    local toneMorth = G.lsTone("Morth")
    check(toneMorth[1] == warriorColor[1] and toneMorth[2] == warriorColor[2] and toneMorth[3] == warriorColor[3],
        "lsTone must resolve two-word member class color by first name")
    local fallback = G.classColor({})
    local toneAmb = G.lsTone("Alden")
    check(toneAmb[1] == fallback[1] and toneAmb[2] == fallback[2] and toneAmb[3] == fallback[3],
        "lsTone must fall back on ambiguous first name")

    -- G.rosterTooltip: shows daysAway when UnitName first name is passed
    local book = ns.rosterBook(db)
    book.members[ns.rosterKey("Morth")] = {joined = now - 86400 * 30}
    local tipLines = {}
    local tt = {AddLine = function(_, line) tipLines[#tipLines + 1] = tostring(line) end}
    G.rosterTooltip(tt, "Morth")
    local tipText = table.concat(tipLines, "\n")
    check(tipText:find("4 days away", 1, true), "rosterTooltip must resolve daysAway by first name: " .. tipText)

    -- refreshChronicles: uses resolved class color for first-name chronicle entry
    db.chronicles = {["morth|2026-W52"] = {character = "Morth", rank = "Knight", week = "2026-W52", summary = "Patrol", publishedAt = "2026-12-30T10:00:00Z"}}
    local seenColor
    local origClassColor = G.classColor
    G.classColor = function(m)
        local cc = origClassColor(m)
        if m and m.classFile == "WARRIOR" then seenColor = cc end
        return cc
    end
    env.SlashCmdList.UDLBLACKLEDGER()
    G.openView("chronicles")
    pe.refresh()
    G.classColor = origClassColor
    check(seenColor and seenColor[1] == warriorColor[1] and seenColor[2] == warriorColor[2],
        "refreshChronicles must apply two-word class color for first-name character")

    -- Reload check on saved data
    local packed = ns.packRecords(db)
    local mended, dropped = ns.mendSaved(ns.unpackRecords(packed))
    check(dropped == 0 and mended.chronicles["morth|2026-W52"] ~= nil, "reload must preserve records cleanly")
end)

-- 9. PanelPvP: G.onBondHeard matches self two-word name for Blood Pact offer and Warden approval.
test("onBondHeard_self_two_word_name", function()
    local c = newClient("Vigil")
    local ns, pe, G = c.ns, c.ns.panelEnv, c.ns.panel
    setupForeverRoster(c, "Vigil", "Vigil Ashgrave", "Squire")
    ns.setFeature(pe.db.ui, "pacts", true)
    ns.setFeature(pe.db.ui, "wardens", true)
    G.askNow = nil
    G.onBondHeard("bond-offer", {by = "Morth Ironbone", to = "Vigil Ashgrave"}, false)
    check(G.askNow and G.askNow.key == "pact", "onBondHeard must prompt Blood Pact offer addressed to self full name")
end)

io.write(string.format("\n=== 3 check: %d passed, %d failed ===\n", passed, #failed))
if #failed > 0 then os.exit(1) end
end)

if _total_failures > 0 then
    error("Two-word names and roster lookup audit: " .. _total_failures .. " section(s) failed")
end
print("Two-word names and roster lookup audit: all sections passed.")
