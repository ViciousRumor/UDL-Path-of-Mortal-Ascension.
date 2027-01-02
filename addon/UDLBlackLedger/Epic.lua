local _, ns = ...

-- The Squire's Epic Quest, in the websites' formats: the assigned Mentor customizes six chapters,
-- Inner Council approves the trial, the Squire submits the final offering, Inner Council judges it
-- and authorizes its 100 Favor once. Each record embeds the previous one's original text, so the
-- websites' field-by-field checks accept it.

ns.EPIC_CHAPTERS = {"Revelation", "Preparation", "Ordeal", "Offering", "Judgment", "Ascension"}
local OUTCOMES = {Approved = true, ["Revision required"] = true, Rejected = true}
local JUDGMENTS = {Verified = true, ["Revision required"] = true, Rejected = true}

local function trim(value)
    return (tostring(value or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function letters(value)
    local _, count = tostring(value or ""):gsub("[^\128-\191]", "")
    return count
end

local function text(value, limit, message)
    value = trim(value)
    assert(value ~= "" and letters(value) <= limit and #value <= limit * 4, message)
    return value
end

local function approvedSquirePath(decisionJson)
    local path = ns.decode(decisionJson)
    assert(path.schema == "udl.ascension-council-review" and path.status == "Approved"
        and path.review and path.review.outcome == "Approved" and path.draft and path.draft.rank == "Squire",
        "An approved Squire Path is needed")
    return path
end

local function review(role, reviewer, reference, notes, now)
    return '{"role":' .. ns.quote(role) .. ',"reviewer":' .. ns.quote(reviewer) .. ',"reference":' .. ns.quote(reference)
        .. ',"notes":' .. ns.quote(notes) .. ',"recordedAt":' .. ns.quote(ns.timestamp(now)) .. "}"
end

local function list(values)
    local parts = {}
    for _, value in ipairs(values) do parts[#parts+1] = ns.quote(value) end
    return "[" .. table.concat(parts, ",") .. "]"
end

-- 1. The assigned Mentor's six chapters.
function ns.buildEpicCustomization(decisionJson, input)
    local path = approvedSquirePath(decisionJson)
    local draft = path.draft
    -- The Mentor chooses the Epic Quest with the Squire. The Squire's proposal, if any, is the starting point.
    local questId = input.questId or draft.proposedEpicQuestId
    local quest = ns.catalog[questId]
    assert(quest and quest.category == "Epic" and quest.rank == "Squire", "Choose the Epic Quest")
    assert(ns.sameName(input.mentor, draft.mentor), "Only the Squire's assigned Mentor customizes the Epic Quest")
    local chapters = {}
    for i, name in ipairs(ns.EPIC_CHAPTERS) do
        local objective = text(input.chapters and input.chapters[i], 1000, "Write the objective for " .. name)
        chapters[#chapters+1] = '{"name":' .. ns.quote(name) .. ',"objective":' .. ns.quote(objective) .. "}"
    end
    return "{" .. table.concat({
        '"schema":"udl.epic-customization"', '"version":1',
        '"draftId":' .. ns.quote(draft.draftId), '"character":' .. ns.quote(draft.character),
        '"mentor":' .. ns.quote(draft.mentor), '"questId":' .. ns.quote(questId),
        '"frameworkObjectives":' .. list(quest.objectives),
        '"chapters":[' .. table.concat(chapters, ",") .. "]",
        '"benefit":' .. ns.quote(text(input.benefit, 1000, "Describe the lasting guild benefit")),
        '"evidence":' .. ns.quote(text(input.evidence, 1000, "Describe the evidence Inner Council will need")),
        '"reference":' .. ns.quote(text(input.reference, 200, "Enter the customization reference")),
        '"plannedFavor":100', '"status":"Awaiting Inner Council"', '"authority":"Unverified manual record"',
        '"createdAt":' .. ns.quote(ns.timestamp(input.now)),
    }, ",") .. "}"
end

-- 2. Inner Council's decision on the customized trial.
function ns.buildEpicReview(customizationJson, input)
    assert(OUTCOMES[input.outcome], "Choose a decision")
    return "{" .. table.concat({
        '"schema":"udl.epic-review"', '"version":1',
        '"customization":' .. ns.minify(customizationJson),
        '"status":' .. ns.quote(input.outcome),
        '"review":' .. review("Inner Council", text(input.reviewer, 200, "Reviewer name missing"),
            text(input.reference, 4000, "Enter the Black Ledger reference"), text(ns.notesFor(input.notes, input.outcome), 4000, "Write what must change, so the member knows"), input.now),
        '"authority":"Unverified manual record"', '"favorAwarded":false',
    }, ",") .. "}"
end

-- 3. The Squire's final offering, once all six chapters are complete.
function ns.buildEpicPetition(reviewJson, input)
    local record = ns.decode(reviewJson)
    assert(record.schema == "udl.epic-review" and record.status == "Approved", "Inner Council has not approved this trial")
    for i = 1, #ns.EPIC_CHAPTERS do assert(input.done and input.done[i], "Complete all six chapters first") end
    return "{" .. table.concat({
        '"schema":"udl.epic-petition"', '"version":1',
        '"review":' .. ns.minify(reviewJson),
        '"chapters":' .. list(ns.EPIC_CHAPTERS),
        '"evidence":' .. ns.quote(text(input.evidence, 4000, "Describe your evidence (up to 4,000 characters)")),
        '"createdAt":' .. ns.quote(ns.timestamp(input.now)),
        '"authority":"Unverified manual record"', '"status":"Prepared"',
    }, ",") .. "}"
end

-- 4. Inner Council's final judgment.
function ns.buildEpicJudgment(petitionJson, input)
    assert(JUDGMENTS[input.outcome], "Choose a judgment")
    return "{" .. table.concat({
        '"schema":"udl.epic-judgment"', '"version":1',
        '"packet":' .. ns.minify(petitionJson),
        '"status":' .. ns.quote(input.outcome),
        '"review":' .. review("Inner Council", text(input.reviewer, 200, "Reviewer name missing"),
            text(input.reference, 4000, "Enter the Black Ledger reference"), text(ns.notesFor(input.notes, input.outcome), 4000, "Write what must change, so the member knows"), input.now),
        '"favorProposed":' .. (input.outcome == "Verified" and 100 or 0), '"favorAwarded":false',
        '"authority":"Unverified manual record"',
    }, ",") .. "}"
end

-- 5. The Epic Quest's 100 Favor, once.
function ns.buildEpicCredit(judgmentJson, input)
    local judgment = ns.decode(judgmentJson)
    assert(judgment.schema == "udl.epic-judgment" and judgment.status == "Verified", "Only a verified Epic Quest can be credited")
    local c = judgment.packet.review.customization
    return "{" .. table.concat({
        '"schema":"udl.favor-credit"', '"version":1',
        '"character":' .. ns.quote(c.character), '"rank":"Squire"', '"draftId":' .. ns.quote(c.draftId),
        '"questId":' .. ns.quote(c.questId), '"category":"Epic"', '"favor":100',
        '"deedReference":' .. ns.quote(judgment.review.reference),
        '"authorization":{"role":"Inner Council","reviewer":' .. ns.quote(text(input.reviewer, 200, "Reviewer name missing"))
            .. ',"reference":' .. ns.quote(text(input.reference, 4000, "Enter the Black Ledger reference for the Favor"))
            .. ',"recordedAt":' .. ns.quote(ns.timestamp(input.now)) .. "}",
        '"authority":"Unverified manual record"',
    }, ",") .. "}"
end

-- Where a Squire's Epic Quest stands, kept per Path in db.epics[draftId].
local function epicEntry(db, draftId, c)
    db.epics = db.epics or {}
    local entry = db.epics[draftId] or {}
    if c then entry.character, entry.mentor, entry.questId = c.character, c.mentor, c.questId end
    db.epics[draftId] = entry
    return entry
end
ns.epicEntry = epicEntry
ns.EPIC_PRIOR_MAX = 10

function ns.archiveEpicJudgment(entry, json)
    if type(entry) ~= "table" or type(json) ~= "string" or json == "" then return end
    local minified = ns.minify(json)
    local list = {}
    if type(entry.priorJudgments) == "table" then
        for _, pj in ipairs(entry.priorJudgments) do
            if type(pj) == "string" and pj ~= "" then
                local m = ns.minify(pj)
                local dup = false
                for _, kept in ipairs(list) do if kept == m then dup = true; break end end
                if not dup then list[#list + 1] = m end
            end
        end
    end
    local seen = false
    for _, kept in ipairs(list) do if kept == minified then seen = true; break end end
    if not seen then list[#list + 1] = minified end
    while #list > ns.EPIC_PRIOR_MAX do table.remove(list, 1) end
    entry.priorJudgments = list
end

local function isPriorJudgment(entry, minified)
    if type(entry) ~= "table" or type(entry.priorJudgments) ~= "table" then return false end
    for _, pj in ipairs(entry.priorJudgments) do
        if type(pj) == "string" and ns.minify(pj) == minified then return true end
    end
    return false
end

local function isPriorPacket(entry, offering)
    if type(entry) ~= "table" or type(entry.priorJudgments) ~= "table" then return false end
    for _, pj in ipairs(entry.priorJudgments) do
        if type(pj) == "string" and ns.jsonPart(ns.minify(pj), "packet") == offering then return true end
    end
    return false
end

local function packetCreatedAt(pktJson)
    if type(pktJson) ~= "string" or pktJson == "" then return nil end
    local ok, d = pcall(ns.decode, pktJson)
    return ok and type(d) == "table" and type(d.createdAt) == "string" and d.createdAt or nil
end

-- 0.254.0 (owner, Decide 205): approved chapters stand. The Mentor sends new ones only after Inner Council sent them back.
function ns.chaptersStand(entry)
    if not entry then return false end
    if entry.status == "Verified" or entry.status == "Offered" then return true end
    local ok, review = pcall(ns.decode, entry.review or "")
    return ok and type(review) == "table" and review.status == "Approved" or false
end

local function epicTimestamp(db, eid, e)
    if type(e) == "table" then
        for _, pair in ipairs({{e.credit, "authorization", "recordedAt"}, {e.judgment, "review", "recordedAt"},
            {e.review, "review", "recordedAt"}, {e.customization, nil, "createdAt"}}) do
            if type(pair[1]) == "string" then
                local ok, obj = pcall(ns.decode, pair[1])
                if ok and type(obj) == "table" then
                    local holder = pair[2] and obj[pair[2]] or obj
                    local ts = type(holder) == "table" and holder[pair[3]]
                    if type(ts) == "string" and ts ~= "" then return ts end
                end
            end
        end
        if type(e.receivedAt) == "number" then return ns.timestamp(e.receivedAt) end
    end
    local dec = db.decisions and db.decisions[eid]
    if type(dec) == "table" then
        if type(dec.json) == "string" then
            local ok, d = pcall(ns.decode, dec.json)
            local ts = ok and type(d) == "table" and ((type(d.review) == "table" and d.review.recordedAt) or (type(d.draft) == "table" and d.draft.createdAt))
            if type(ts) == "string" and ts ~= "" then return ts end
        end
        if type(dec.receivedAt) == "number" then return ns.timestamp(dec.receivedAt) end
    end
    return nil
end

-- Keep an Epic Quest record another character sent. Returns kind, key, or nil and the reason.
function ns.receiveEpic(db, json, record, sender, me, roster)
    local senderRank = roster[sender] and roster[sender].rank
    local myRank = roster[me] and roster[me].rank
    local minified = ns.minify(json)
    if record.schema == "udl.epic-customization" then
        if not (type(record.chapters) == "table" and #record.chapters == 6 and ns.sameName(record.mentor, sender)) then
            return nil, "not from the assigned Mentor"
        end
        if senderRank ~= "Knight" and senderRank ~= "Inner Council" then return nil, "only a Knight or Inner Council customizes an Epic Quest" end
        local eq = record.questId and ns.catalog and ns.catalog[record.questId]
        if not (eq and eq.category == "Epic") then return nil, "invalid Epic Quest" end
        for i = 1, 6 do
            local ch = record.chapters[i]
            if type(ch) ~= "table" or type(ch.objective) ~= "string" or ch.objective:match("^%s*$") then return nil, "incomplete chapters" end
        end
        if type(record.benefit) ~= "string" or record.benefit:match("^%s*$")
            or type(record.evidence) ~= "string" or record.evidence:match("^%s*$") then
            return nil, "incomplete customization"
        end
        local plan = db.received and db.received[record.draftId]
        if myRank ~= "Inner Council" then return nil, "not for this character" end
        if not (plan and plan.status == "Approved" and plan.rank == "Squire") then return nil, "no approved Squire Path on file" end
        if not ns.sameName(plan.character, record.character) then return nil, "does not match the Squire on that Path" end
        -- 0.228.0: only the Mentor named in the approved Path, and never over a verified Epic Quest.
        local okPlan, held = pcall(ns.decode, plan.plan or "")
        if okPlan and type(held) == "table" and held.mentor and not ns.sameName(held.mentor, sender) then return nil, "not from the assigned Mentor" end
        local on = db.epics and db.epics[record.draftId]
        if on and on.status == "Verified" then return "epic", record.draftId end
        -- 0.253.0: chapters that arrive after the decision on them, or after newer ones, change nothing.
        if on and on.customization == minified then return "epic", record.draftId end
        local okOn, kept = pcall(ns.decode, on and on.customization or "")
        if okOn and type(kept.createdAt) == "string" and type(record.createdAt) == "string" and kept.createdAt > record.createdAt then return "epic", record.draftId end
        if ns.chaptersStand(on) then return nil, "these chapters are approved. New ones come only after Inner Council sends them back" end
        local entry = epicEntry(db, record.draftId, record)
        entry.customization, entry.status, entry.review, entry.petition, entry.judgment = minified, "Customized", nil, nil, nil
        return "epic", record.draftId
    end
    if senderRank ~= "Inner Council" then return nil, "sender is not Inner Council" end
    local r = record.review
    if not (type(r) == "table" and r.role == "Inner Council" and ns.sameName(r.reviewer, sender)) then
        return nil, "invalid Inner Council record"
    end
    if record.schema == "udl.epic-review" then
        local c = record.customization
        if not (type(c) == "table" and type(c.draftId) == "string" and type(c.character) == "string" and OUTCOMES[record.status]) then return nil, "invalid decision" end
        if not (ns.sameName(c.character, me) or ((myRank == "Knight" or myRank == "Inner Council") and ns.sameName(c.mentor, me)) or myRank == "Inner Council") then
            return nil, "not for this character"
        end
        -- 0.253.0: a decision heard again, or after a newer one or its own judgment, changes nothing.
        local on = db.epics and db.epics[c.draftId]
        -- The judgment may come first. The Squire needs the approval beside it to offer again.
        if on and not on.review and on.judgment and ns.jsonPart(ns.jsonPart(on.judgment, "packet") or "", "review") == minified then
            on.review = minified
            if not on.customization then on.customization = ns.jsonPart(minified, "customization") end
        end
        if on and (on.status == "Verified" or on.review == minified or ns.keptIsNewer(on.review, record, roster)
            or on.judgment and ns.jsonPart(ns.jsonPart(on.judgment, "packet") or "", "review") == minified) then return "epic", c.draftId end
        local okKept, keptReview = pcall(ns.decode, on and on.review or "")
        local why = ns.undoRefused(okKept and type(keptReview) == "table" and keptReview.status or nil, record, sender, roster)
        if why then return nil, why end
        local chapters = ns.jsonPart(minified, "customization")
        -- The same chapters approved twice keep the final offering made on them.
        if on and on.customization == chapters and record.status == "Approved" and (on.petition or on.judgment) then return "epic", c.draftId end
        local entry = epicEntry(db, c.draftId, c)
        -- New chapters are not done yet.
        if ns.sameName(c.character, me) and entry.customization ~= chapters then db.epicDone = nil end
        entry.customization = chapters
        entry.review, entry.status, entry.petition, entry.judgment = minified, record.status, nil, nil
        return "epic", c.draftId
    elseif record.schema == "udl.epic-judgment" then
        local c = record.packet and record.packet.review and record.packet.review.customization
        if not (type(c) == "table" and type(c.draftId) == "string" and type(c.character) == "string" and JUDGMENTS[record.status] and record.favorAwarded == false) then return nil, "invalid judgment" end
        if not (ns.sameName(c.character, me) or ((myRank == "Knight" or myRank == "Inner Council") and ns.sameName(c.mentor, me)) or myRank == "Inner Council") then
            return nil, "not for this character"
        end
        local entry = epicEntry(db, c.draftId, c)
        if entry.judgment == minified or isPriorJudgment(entry, minified) then return "epic", c.draftId end
        local pkt = ns.jsonPart(minified, "packet")
        local rev = pkt and ns.jsonPart(pkt, "review")
        local onPet = type(entry.petition) == "string" and ns.minify(entry.petition)
            or (type(entry.judgment) == "string" and ns.jsonPart(ns.minify(entry.judgment), "packet") or nil)
        if record.status ~= "Verified" and onPet and pkt and pkt ~= onPet then
            local pktAt = type(record.packet) == "table" and type(record.packet.createdAt) == "string" and record.packet.createdAt or nil
            local onAt = packetCreatedAt(onPet)
            if (pktAt and onAt and pktAt < onAt) or (entry.status == "Offered" and not (pktAt and onAt and pktAt > onAt)) then
                ns.archiveEpicJudgment(entry, minified)
                return "epic", c.draftId
            end
        end
        if ns.keptIsNewer(entry.judgment, record, roster) then return "epic", c.draftId end
        local credited = entry.credit or db.creditsIssued and db.creditsIssued["epic|" .. c.draftId] or ns.sameName(c.character, me) and db.epicCredit
        local judgStatus = entry.status == "Verified" and "Verified" or nil
        local why = ns.undoRefused(judgStatus, record, sender, roster, credited)
        if why then return nil, why end
        local undone = ns.isUndo(judgStatus, record.status)
        if entry.judgment and entry.judgment ~= minified then
            ns.archiveEpicJudgment(entry, entry.judgment)
        end
        entry.judgment, entry.status = minified, record.status
        if pkt then entry.petition = pkt end
        if not entry.review and rev then entry.review = rev end
        if not entry.customization and rev then entry.customization = ns.jsonPart(rev, "customization") end
        local key = c.character:lower()
        local shortKey = ns.shortName and ns.shortName(c.character):lower() or key
        local m = db.members and (db.members[key] or db.members[shortKey])
        local resetAt = m and type(m.resetAt) == "string" and m.resetAt ~= "" and m.resetAt or nil
        if undone then
            -- 0.254.0: the Arch Lich took the verification back.
            local any = false
            for eid, e in pairs(db.epics or {}) do
                if type(e) == "table" and e.status == "Verified" and ns.sameName(e.character, c.character) then
                    local eAt = resetAt and eid ~= c.draftId and epicTimestamp(db, eid, e) or nil
                    if not resetAt or eid == c.draftId or (eAt ~= nil and eAt >= resetAt) then any = true; break end
                end
            end
            if ns.sameName(c.character, me) and db.path and db.path.rank == "Squire" and not any then db.epicVerified = nil end
            if m and not any then m.epicVerified = nil end
        end
        if record.status == "Verified" then
            local judgAt = type(r.recordedAt) == "string" and r.recordedAt or ""
            if not resetAt or (judgAt ~= "" and judgAt >= resetAt) then
                if ns.sameName(c.character, me) and db.path and db.path.rank == "Squire" then db.epicVerified = true end
                db.members = db.members or {}
                db.members[key] = db.members[key] or {}
                db.members[key].epicVerified = true
            end
        end
        return "epic", c.draftId
    end
    return nil, "unsupported record"
end

-- The Squire's own Epic Quest petition reaching Inner Council.
function ns.receiveEpicPetition(db, json, record, sender, me, roster)
    local myRank = roster[me] and roster[me].rank
    local r = record.review
    local c = r and r.customization
    if not (type(c) == "table" and r.status == "Approved" and ns.sameName(c.character, sender)) then
        return nil, "not the Squire's own Epic Quest"
    end
    if myRank ~= "Inner Council" then return nil, "not for this character" end
    -- 0.228.0: only an Epic Quest whose sealed approval this addon holds can be offered.
    local on = db.epics and db.epics[c.draftId]
    if not (on and on.review) then return nil, "no approved Epic Quest on file here" end
    -- It is the Squire's own, and chapters that were sent back or rejected are not offered. An offering that was sent back or rejected may come again.
    if not ns.sameName(on.character, sender) or (on.status == "Revision required" or on.status == "Rejected") and not on.judgment then return nil, "no approved Epic Quest on file here" end
    local okRev, keptRev = pcall(ns.decode, on.review)
    if not (okRev and type(keptRev) == "table" and ns.sameRecord and ns.sameRecord(r, keptRev)) then
        return nil, "offering does not match the approved Epic Quest"
    end
    local entry, offering = on, ns.minify(json)
    if entry.status == "Verified"
        or (type(entry.petition) == "string" and ns.minify(entry.petition) == offering)
        or (entry.judgment and ns.jsonPart(entry.judgment, "packet") == offering)
        or isPriorPacket(entry, offering) then
        return "epic", c.draftId
    end
    if type(record.createdAt) == "string" then
        local onPetAt = packetCreatedAt(entry.petition)
        local onJudgAt = packetCreatedAt(entry.judgment and ns.jsonPart(entry.judgment, "packet"))
        if (onPetAt and onPetAt > record.createdAt) or (onJudgAt and onJudgAt > record.createdAt) then
            return "epic", c.draftId
        end
    end
    if entry.judgment then
        ns.archiveEpicJudgment(entry, entry.judgment)
    end
    entry.petition, entry.status, entry.judgment = offering, "Offered", nil
    return "epic", c.draftId
end
