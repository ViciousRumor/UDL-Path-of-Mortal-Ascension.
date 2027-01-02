local _, ns = ...

-- Admission, Promotion Readiness and promotions. Inner Council admits Recruits and records every
-- promotion; the addon only checks the recorded requirements and carries the records. Changing a
-- member's rank in the guild roster stays a step an Officer or Arch Lich takes in the game.

local NEXT = {Recruit = "Initiate", Initiate = "Squire", Squire = "Knight"}
ns.NEXT_RANK = NEXT
ns.RANK_ORDER = {Recruit = 1, Initiate = 2, Squire = 3, Knight = 4, ["Inner Council"] = 5}

local function trim(value)
    return (tostring(value or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function parseDay(day)
    local y, m, d = tostring(day or ""):match("^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
    if not y then return nil end
    return tonumber(y), tonumber(m), tonumber(d)
end

function ns.today(seconds)
    return date("!%Y-%m-%d", seconds or time())
end

-- The day a rank's minimum service is met: 30 days for an Initiate, three calendar months for a
-- Squire (clamped to the end of a shorter month), the same rule as the websites.
function ns.serviceMet(rank, entry)
    local y, m, d = parseDay(entry)
    if not y or y < 1970 then return nil end
    if rank == "Initiate" then
        local noon = time({year = y, month = m, day = d, hour = 12})
        if not noon then return nil end
        return date("%Y-%m-%d", noon + 30 * 86400)
    elseif rank == "Squire" then
        m = m + 3
        while m > 12 do m = m - 12; y = y + 1 end
        local nextMonth = time({year = m == 12 and y + 1 or y, month = m == 12 and 1 or m + 1, day = 1, hour = 12})
        if not nextMonth then return nil end
        local last = tonumber(date("%d", nextMonth - 86400))
        if not last then return nil end
        return ("%04d-%02d-%02d"):format(y, m, math.min(d, last))
    end
end

-- Whether a member is still a Recruit not yet admitted: a Recruit's guild rank with no admission on record.
-- An admission counts at once, before an officer changes the guild rank.
function ns.unadmittedRecruit(db, name, roster)
    local r = ns.rosterEntry and ns.rosterEntry(roster, name) or (roster and roster[ns.shortName(tostring(name or ""))])
    if not (r and r.rank == "Recruit") then return false end
    local m = db.members and db.members[tostring(name):lower()]
    if not (m and m.entry) then return true end
    -- 0.253.0: one who held the recorded rank in the guild and is a Recruit again waits for a new admission.
    return m.met ~= nil and m.met == m.rank
end

-- 0.253.0: the guild rank has met the record. From then on a lower guild rank is a demotion or a new start, not a delay.
function ns.rankMeets(db, roster)
    for name, m in pairs(roster) do
        local kept = db.members and db.members[tostring(name):lower()]
        if kept and kept.rank and kept.rank == m.rank then kept.met = kept.rank end
    end
end

-- The rank and day of a sealed admission or promotion the guild rank has not caught up with yet.
function ns.rankAhead(db, name, guildRank)
    local m = db.members and db.members[tostring(name):lower()]
    local has, was = ns.RANK_ORDER[guildRank or ""], m and ns.RANK_ORDER[m.rank or ""]
    if has and was and was > has and m.met ~= m.rank then return m.rank, m.entry end
end

-- Inner Council's admission of a Recruit as an Initiate, in the websites' format.
function ns.buildAdmission(input)
    local character, reviewer, reference = trim(input.character), trim(input.reviewer), trim(input.reference)
    assert(character ~= "", "Choose the Recruit to admit")
    assert(reference ~= "" and #reference <= 4000, "Enter the Black Ledger reference")
    assert(reviewer ~= "", "Reviewer name missing")
    local admittedOn = input.admittedOn or ns.today(input.now)
    local met = ns.serviceMet("Initiate", admittedOn)
    assert(met, "Invalid admission date")
    return "{" .. table.concat({
        '"schema":"udl.admission"', '"version":1',
        '"character":' .. ns.quote(character), '"previousRank":"Recruit"', '"rank":"Initiate"',
        '"admittedOn":' .. ns.quote(admittedOn), '"minimumServiceMet":' .. ns.quote(met),
        '"review":{"role":"Inner Council","reviewer":' .. ns.quote(reviewer) .. ',"reference":' .. ns.quote(reference)
            .. ',"notes":' .. ns.quote(trim(input.notes)) .. ',"recordedAt":' .. ns.quote(ns.timestamp(input.now)) .. "}",
        '"status":"Admitted"', '"authority":"Unverified manual record"',
    }, ",") .. "}"
end

-- Inner Council's record of a promotion. A new Squire is assigned a Knight Mentor.
function ns.buildPromotion(input)
    local character, reviewer, reference = trim(input.character), trim(input.reviewer), trim(input.reference)
    local from, to = input.from, NEXT[input.from]
    assert(character ~= "", "Choose the member to promote")
    assert(from == "Initiate" or from == "Squire", "Only Initiates and Squires are promoted here")
    assert(reference ~= "" and #reference <= 4000, "Enter the Black Ledger reference")
    assert(reviewer ~= "", "Reviewer name missing")
    local mentor = trim(input.mentor)
    if to == "Squire" then assert(mentor ~= "", "Assign the new Squire's Knight Mentor") end
    return "{" .. table.concat({
        '"schema":"udl.promotion"', '"version":1',
        '"character":' .. ns.quote(character), '"previousRank":' .. ns.quote(from), '"rank":' .. ns.quote(to),
        '"effectiveOn":' .. ns.quote(input.effectiveOn or ns.today(input.now)),
        '"mentor":' .. (to == "Squire" and ns.quote(mentor) or "null"),
        '"review":{"role":"Inner Council","reviewer":' .. ns.quote(reviewer) .. ',"reference":' .. ns.quote(reference)
            .. ',"recordedAt":' .. ns.quote(ns.timestamp(input.now)) .. "}",
        '"authority":"Unverified manual record"',
    }, ",") .. "}"
end

local CONFIRM = {
    Initiate = {"Conduct in good standing"},
    Squire = {"Sacred Order duties", "Mentor evaluation completed",
        "Conduct in good standing", "Knighting ceremony arranged"},
}

-- Promotion Readiness. The minimum service is the earliest a member could be promoted, never a promotion
-- date: promotion waits until every requirement is met and Inner Council decides, however long that takes.
-- input: rank, entry (rank entry day), quests (the approved Path's quest ids),
-- verified {questId = true}, credited {questId = favor}, epicVerified, today.
-- It never promotes anyone; Inner Council confirms the listed items and decides.
function ns.readiness(input)
    local rank = input.rank
    local target = ns.pathTarget(rank, input.picks or not input.quests)   -- no Path yet: what a new one needs
    assert(target, "Readiness is for Initiates and Squires")
    local gates = {}
    local function add(name, ok, detail) gates[#gates+1] = {name = name, ok = ok and true or false, detail = detail} end
    local today = input.today or ns.today()
    add("Path approved by Inner Council", input.quests ~= nil, input.quests and "Approved Path on file" or "No approved Path")
    local met = ns.serviceMet(rank, input.entry)
    add("Minimum service: " .. (rank == "Initiate" and "30 days" or "3 months"), met and met <= today,
        met and (met <= today and ("met on " .. met) or ("earliest possible on " .. met)) or "The day this rank was reached is unknown")
    local mandatory, oaths, mv, ov, mf, of, favor = 0, 0, 0, 0, 0, 0, 0
    for _, id in ipairs(input.quests or {}) do
        local quest = ns.catalog[id]
        if quest then
            local cr = (input.credited and input.credited[id]) or 0
            local ok = (input.verified and input.verified[id]) or cr > 0
            if quest.category == "Mandatory" then
                mandatory = mandatory + 1; if ok then mv = mv + 1 end
                mf = mf + cr
            else
                oaths = oaths + 1; if ok then ov = ov + 1 end
                of = of + cr
            end
            favor = favor + cr
        end
    end
    add(input.quests and ("Mandatory quests verified: %d / %d"):format(mv, mandatory) or "Mandatory quests verified: needs an approved Path", input.quests and mv == mandatory)
    add(input.quests and ("Sworn Oaths verified: %d / %d"):format(ov, oaths) or "Sworn Oaths verified: needs an approved Path", input.quests and ov == oaths)
    local favorOk = mf >= target.mandatory and of >= target.oath and favor >= target.oathFavor
    add(("Oath Favor authorized: %d / %d"):format(favor, target.oathFavor), favorOk)
    if rank == "Squire" then
        add("Epic Quest verified by Inner Council", input.epicVerified, input.epicVerified and "Verified" or "Not yet verified")
    end
    local ready = true
    for _, gate in ipairs(gates) do ready = ready and gate.ok end
    return {rank = rank, next = NEXT[rank], gates = gates, ready = ready, confirm = CONFIRM[rank], creditedFavor = favor}
end

-- What this character's own addon knows, for its own readiness.
function ns.myReadiness(db, rank)
    local path = db.path
    local verified, credited = {}, {}
    for id, judgment in pairs(db.judgments or {}) do if judgment.status == "Verified" then verified[id] = true end end
    for id, credit in pairs(db.credits or {}) do credited[id] = path and ns.questFavor(id, path.picks) or credit.favor end
    return ns.readiness({rank = path and path.rank or rank, entry = db.rankEntry, quests = path and path.quests,
        verified = verified, credited = credited, epicVerified = db.epicVerified, picks = path and path.picks})
end

-- 0.253.0: a member's approved Path of a rank, the newest when Inner Council approved more than one. Returns its key and draft.
function ns.approvedPlan(db, character, rank)
    local key, draft, at, status
    local member = db.members and db.members[tostring(character or ""):lower()]
    local resetAt = member and type(member.resetAt) == "string" and member.resetAt or nil
    for k, entry in pairs(db.received or {}) do
        if (entry.status == "Approved" or entry.undone) and ns.sameName(entry.character, character) and entry.rank == rank then
            local ok, d = pcall(ns.decode, entry.plan)
            local okD, decided = pcall(ns.decode, entry.decision or "")
            local recAt = okD and type(decided) == "table" and type(decided.review) == "table" and tostring(decided.review.recordedAt) or ""
            local when = recAt .. "|" .. tostring(k)
            if ok and type(d) == "table" and (not resetAt or (recAt ~= "" and recAt >= resetAt) or (type(d.createdAt) == "string" and d.createdAt >= resetAt))
                and (not at or when > at) then
                key, draft, at, status = k, d, when, entry.status
            end
        end
    end
    if status ~= "Approved" then return nil end
    return key, draft
end

-- What an Inner Council member's addon knows about another member.
function ns.councilReadiness(db, character, rank)
    local member = db.members and db.members[character:lower()] or {}
    local quests, picks
    local draftId, draft = ns.approvedPlan(db, character, rank)
    if draft then
        quests, picks = {}, draft.mandatoryPicks == true
        for _, list in ipairs({draft.mandatoryQuestIds, draft.electiveQuestIds}) do
            for _, id in ipairs(list) do quests[#quests+1] = id end
        end
    end
    local verified, credited = {}, {}
    for _, entry in pairs(db.petitions or {}) do
        if ns.deedCounts(entry, character, rank, draftId, draft, member.resetAt) then
            if entry.status == "Verified" then verified[entry.questId] = true end
            if entry.credit then credited[entry.questId] = ns.questFavor(entry.questId, picks) end
        end
    end
    for _, p in pairs(db.pendingCredits or {}) do
        if type(p) == "table" and not p.campaign and ns.deedCounts(p, character, rank, draftId, draft, member.resetAt) then
            credited[p.questId] = ns.questFavor(p.questId, picks)
        end
    end
    return ns.readiness({rank = rank, entry = member.entry, quests = quests, verified = verified, credited = credited,
        epicVerified = member.epicVerified, picks = picks})
end

-- 0.256.0: the moment the record behind a member's entry was written. Entries kept by an older version carry none: theirs
-- is read from the sealed record itself, which is kept 30 days. With neither, a record of the same day changes nothing.
function ns.rankKeptAt(db, member, key)
    if type(member.at) == "string" then return member.at end
    local found
    for _, e in pairs(member.entry and db.seals or {}) do
        if e.done and (e.schema == "udl.admission" or e.schema == "udl.promotion") and type(e.json) == "string" then
            local ok, r = pcall(ns.decode, e.json)
            if ok and type(r) == "table" and type(r.character) == "string" and r.character:lower() == key and r.rank == member.rank
                and (r.admittedOn or r.effectiveOn) == member.entry and type(r.review) == "table" and type(r.review.recordedAt) == "string"
                and (not found or r.review.recordedAt > found) then
                found = r.review.recordedAt
            end
        end
    end
    return found
end

-- Keep an admission or promotion. Returns kind, key, or nil and the reason.
function ns.receiveRank(db, record, sender, me, roster, rawJson)
    local m = ns.rosterEntry and ns.rosterEntry(roster, sender) or (roster and roster[sender])
    local senderRank = m and m.rank
    if senderRank ~= "Inner Council" then return nil, "sender is not Inner Council" end
    local review = record.review
    if not (type(review) == "table" and review.role == "Inner Council" and ns.sameName(review.reviewer, sender)
        and trim(review.reference) ~= "" and type(record.character) == "string") then
        return nil, "invalid rank record"
    end
    local entryDay, rank
    if record.schema == "udl.admission" then
        local met = ns.serviceMet("Initiate", record.admittedOn)
        if not (record.previousRank == "Recruit" and record.rank == "Initiate" and parseDay(record.admittedOn)
            and met ~= nil and record.minimumServiceMet == met) then
            return nil, "invalid admission"
        end
        entryDay, rank = record.admittedOn, "Initiate"
    else
        if not (NEXT[record.previousRank] == record.rank and record.previousRank ~= "Recruit" and parseDay(record.effectiveOn)) then
            return nil, "invalid promotion"
        end
        if record.rank == "Squire" and not (type(record.mentor) == "string" and trim(record.mentor) ~= "") then
            return nil, "a new Squire needs a Mentor"
        end
        entryDay, rank = record.effectiveOn, record.rank
    end
    db.members = db.members or {}
    local key = record.character:lower()
    local member = db.members[key] or {}
    -- 0.256.0 (owner, Decide 251): two records of one day are told apart by the moment each was written, as ns.keptIsNewer
    -- does, so one who is admitted again on the day of their entry is admitted, and the older record never replaces the newer.
    local at = type(review.recordedAt) == "string" and review.recordedAt or ""
    local keptAt = ns.rankKeptAt(db, member, key)
    local sameDay = member.entry ~= nil and tostring(entryDay) == tostring(member.entry)
    local newer = sameDay and keptAt ~= nil and at > keptAt
    local older = sameDay and keptAt ~= nil and at < keptAt
    -- 0.228.0: a rank record for a rank the member already holds or has passed changes nothing,
    -- so a second record of the same promotion can never clear the Path of the new rank.
    local ORDER = ns.RANK_ORDER
    local held = ORDER[member.rank] or 0
    if ns.sameName(record.character, me) then held = math.max(held, ORDER[db.udlRank] or 0) end
    local want = ORDER[rank] or 0
    -- The same rank with a later day is a member who came back: the day is kept, the Path is not touched.
    local haveEntry = member.entry or (ns.sameName(record.character, me) and db.rankEntry or nil)
    if held == want and (not haveEntry or tostring(entryDay) > tostring(haveEntry) or newer) then
        member.rank, member.entry, member.met, member.at = member.rank or rank, entryDay, nil, at
        db.members[key] = member
        if ns.sameName(record.character, me) then db.rankEntry, db.rankMet = entryDay, nil end
    end
    -- 0.253.0: a promotion from before the day the member started again is of their old time, however late it comes.
    if held > 0 and held < want and (tostring(entryDay) < tostring(member.entry or "") or older) then return "promotion", key end
    if held == want or (held > want and tostring(entryDay) <= tostring(member.entry or db.rankEntry or "") and not newer) then return record.schema == "udl.admission" and "admission" or "promotion", key end
    local readmit = held > want
    member.rank, member.entry, member.met, member.at = rank, entryDay, nil, at
    if readmit then
        member.mentor, member.epicVerified, member.resetAt = nil, nil, at ~= "" and at or (tostring(entryDay) .. "T00:00:00.000Z")
    else
        member.mentor = type(record.mentor) == "string" and record.mentor or member.mentor
    end
    if type(rawJson) == "string" then
        member.records = type(member.records) == "table" and member.records or {}
        member.records[rank .. "|" .. tostring(entryDay)] = rawJson
    end
    db.members[key] = member
    if ns.sameName(record.character, me) then
        -- 0.253.0: also for one who left as a Squire and starts again as an Initiate. The old Path is not the new rank's.
        if record.schema == "udl.promotion" or readmit or db.path and db.path.rank ~= rank then
            -- The finished rank's Path and Favor are kept in history; Favor starts again at the new rank.
            db.history = db.history or {}
            db.history[#db.history+1] = {rank = db.path and db.path.rank or record.previousRank, path = db.path, judgments = db.judgments,
                credits = db.credits, promotedOn = record.effectiveOn or record.admittedOn}
            db.path, db.judgments, db.credits, db.myPlan, db.planChoices, db.sentPetitions = nil, {}, {}, nil, nil, nil
            db.planPicks, db.epicDone, db.pathUndone, db.carriedJudgments = nil, nil, nil, nil
            db.epicVerified, db.epicCredit = nil, nil
            db.mentor = member.mentor
        end
        db.rankEntry, db.udlRank, db.rankMet = entryDay, rank, nil
        return record.schema == "udl.admission" and "admission" or "promotion", key
    end
    return record.schema == "udl.admission" and "admission" or "promotion", key
end
