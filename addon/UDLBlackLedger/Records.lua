local _, ns = ...

-- Path records made and checked in game. They use the exact formats of the websites
-- (docs/data-exchange-standard.md), so a record made here is accepted there and the reverse.
-- Records that contain another record (a Mentor note or Council decision containing the Path)
-- embed the original JSON text unchanged, so every copy of a Path compares equal.

local MIN_ELECTIVE = {Initiate=30, Squire=80}
local OUTCOMES = {Approved=true, ["Revision required"]=true, Rejected=true}

local function trim(value)
    return (tostring(value or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function nonempty(value, limit)
    return type(value) == "string" and #value <= limit and value:find("%S") ~= nil
end

function ns.sameName(a, b)
    return type(a) == "string" and type(b) == "string" and trim(a):lower() == trim(b):lower()
end

-- Remove whitespace outside strings. Keeps field order, so the record is unchanged.
function ns.minify(json)
    local out, inString, escaped = {}, false, false
    for i = 1, #json do
        local ch = json:sub(i, i)
        if inString then
            out[#out+1] = ch
            if escaped then escaped = false
            elseif ch == "\\" then escaped = true
            elseif ch == '"' then inString = false end
        elseif ch == '"' then
            inString = true
            out[#out+1] = ch
        elseif not ch:match("%s") then
            out[#out+1] = ch
        end
    end
    return table.concat(out)
end

function ns.timestamp(seconds)
    return date("!%Y-%m-%dT%H:%M:%S", seconds or time()) .. ".000Z"
end

local function list(ids)
    local parts = {}
    for _, id in ipairs(ids) do parts[#parts+1] = ns.quote(id) end
    return "[" .. table.concat(parts, ",") .. "]"
end

-- The quests a rank must complete, and those it may choose from.
function ns.questsFor(rank, category)
    local ids = {}
    for id, quest in pairs(ns.catalog) do
        if quest.rank == rank and quest.category == category then ids[#ids+1] = id end
    end
    table.sort(ids)
    return ids
end

-- Checks a Path draft the way the sites do. Returns the decoded draft.
function ns.checkPlan(draft)
    assert(type(draft) == "table" and draft.schema == "udl.ascension-plan" and draft.version == 1
        and (draft.rank == "Initiate" or draft.rank == "Squire") and draft.status == "Draft", "Not a Path draft")
    for _, key in ipairs({"draftId", "character", "createdAt"}) do
        assert(nonempty(draft[key], 200), "Path draft is missing " .. key)
    end
    if draft.rank == "Squire" then assert(nonempty(draft.mentor, 100), "A Squire Path names the assigned Mentor") end
    local seen = {}
    local function ids(value, category)
        assert(type(value) == "table", "Path draft is missing its quests")
        local count = 0
        for index, id in pairs(value) do
            local quest = ns.catalog[id]
            assert(type(index) == "number" and quest and quest.rank == draft.rank and quest.category == category
                and not seen[id], "Invalid or duplicate quest in the Path")
            seen[id] = true
            count = count + 1
        end
        return count
    end
    assert(ids(draft.mandatoryQuestIds, "Mandatory") == #ns.questsFor(draft.rank, "Mandatory"),
        "Every mandatory quest must be on the Path")
    ids(draft.electiveQuestIds, "Elective")
    local favor = 0
    for _, id in ipairs(draft.electiveQuestIds) do favor = favor + ns.catalog[id].favor end
    assert(favor == draft.plannedElectiveFavor and favor >= MIN_ELECTIVE[draft.rank],
        "Chosen-quest Favor does not match or is too low")
    if type(draft.proposedEpicQuestId) == "string" then
        local epic = ns.catalog[draft.proposedEpicQuestId]
        assert(draft.rank == "Squire" and epic and epic.category == "Epic", "Invalid Epic Quest")
    end
    local approvals = draft.requiredApprovals
    assert(type(approvals) == "table" and approvals[#approvals] == "Inner Council", "Inner Council must approve the Path")
    return draft
end

-- A new Path draft from choices made in game.
function ns.buildPlan(input)
    local rank = input.rank
    assert(MIN_ELECTIVE[rank], "Only Initiates and Squires plan a Path")
    local electives = {}
    for _, id in ipairs(input.electives or {}) do electives[#electives+1] = id end
    table.sort(electives)
    local favor = 0
    for _, id in ipairs(electives) do
        local quest = ns.catalog[id]
        assert(quest and quest.rank == rank and quest.category == "Elective", "Choose quests from your rank")
        favor = favor + quest.favor
    end
    assert(favor >= MIN_ELECTIVE[rank], ("Choose quests worth at least %d Favor (now %d)"):format(MIN_ELECTIVE[rank], favor))
    local mentor = trim(input.mentor)
    if rank == "Squire" then
        assert(mentor ~= "", "Enter your assigned Knight Mentor")
        assert(input.epic and ns.catalog[input.epic] and ns.catalog[input.epic].category == "Epic",
            "Choose your Epic Quest")
    end
    local now = input.now or time()
    local id = ("bl-%d-%s"):format(now, input.character:gsub("[^%w]", ""))
    local json = "{" .. table.concat({
        '"schema":"udl.ascension-plan"', '"version":1',
        '"draftId":' .. ns.quote(id),
        '"createdAt":' .. ns.quote(ns.timestamp(now)),
        '"previousDraftId":' .. (input.previousDraftId and ns.quote(input.previousDraftId) or "null"),
        '"proposedOrder":null',
        '"proposedEpicQuestId":' .. (rank == "Squire" and ns.quote(input.epic) or "null"),
        '"character":' .. ns.quote(input.character),
        '"rank":' .. ns.quote(rank),
        '"mentor":' .. (rank == "Squire" and ns.quote(mentor) or "null"),
        '"mandatoryQuestIds":' .. list(ns.questsFor(rank, "Mandatory")),
        '"electiveQuestIds":' .. list(electives),
        '"plannedElectiveFavor":' .. favor,
        '"status":"Draft"',
        '"requiredApprovals":["Inner Council"]',
    }, ",") .. "}"
    ns.checkPlan(ns.decode(json))
    return json
end

-- The assigned Mentor's note for Inner Council. It approves nothing.
function ns.buildMentorNote(planJson, mentor, text)
    local draft = ns.checkPlan(ns.decode(planJson))
    assert(draft.rank == "Squire", "Mentor notes are for Squire Paths")
    assert(ns.sameName(draft.mentor, mentor), "Only the assigned Mentor can add a note")
    text = trim(text)
    assert(text ~= "" and #text <= 4000, "Write a note for Inner Council (up to 4,000 characters)")
    return "{" .. table.concat({
        '"schema":"udl.ascension-mentor-note"', '"version":1',
        '"draft":' .. ns.minify(planJson),
        '"note":{"mentor":' .. ns.quote(trim(mentor)) .. ',"text":' .. ns.quote(text)
            .. ',"recordedAt":' .. ns.quote(ns.timestamp()) .. "}",
        '"authority":"Non-binding Mentor note"',
    }, ",") .. "}"
end

-- Inner Council's decision on a Path, with any Mentor note attached.
function ns.buildDecision(planJson, noteJson, input)
    local draft = ns.checkPlan(ns.decode(planJson))
    assert(OUTCOMES[input.outcome], "Choose a decision")
    local reference, notes, reviewer = trim(input.reference), trim(input.notes), trim(input.reviewer)
    assert(reference ~= "" and #reference <= 4000, "Enter the Black Ledger reference")
    assert(notes ~= "" and #notes <= 4000, "Write the decision notes for the member")
    assert(reviewer ~= "", "Reviewer name missing")
    if noteJson then
        assert(draft.rank == "Squire", "Only Squire Paths carry a Mentor note")
        local note = ns.decode(noteJson)
        assert(note.schema == "udl.ascension-mentor-note" and ns.minify(noteJson):find(ns.minify(planJson), 1, true),
            "The Mentor note belongs to a different Path")
    end
    return "{" .. table.concat({
        '"schema":"udl.ascension-council-review"', '"version":1',
        '"draft":' .. ns.minify(planJson),
        '"mentorReview":' .. (noteJson and ns.minify(noteJson) or "null"),
        '"review":{"reviewer":' .. ns.quote(reviewer) .. ',"reference":' .. ns.quote(reference)
            .. ',"notes":' .. ns.quote(notes) .. ',"outcome":' .. ns.quote(input.outcome)
            .. ',"recordedAt":' .. ns.quote(ns.timestamp(input.now)) .. "}",
        '"status":' .. ns.quote(input.outcome),
        '"authority":"Unverified manual record"',
    }, ",") .. "}"
end

-- Who a record goes to: Inner Council, plus the assigned Mentor for a Squire Path.
function ns.recipientsFor(record, roster)
    local names = {}
    for name, member in pairs(roster) do
        if member.rank == "Inner Council" then names[name] = true end
    end
    if record.schema == "udl.ascension-plan" and record.rank == "Squire" and record.mentor then
        for name in pairs(roster) do
            if ns.sameName(name, record.mentor) then names[name] = true end
        end
    end
    return names
end

-- Decide whether to keep a record another character sent. The game confirms the sender's name;
-- the guild roster gives the sender's rank. A record is kept only when its author is the sender
-- and it is meant for this character. Returns kind, key on success, or nil and the reason.
function ns.receive(db, json, sender, me, roster)
    local ok, record = pcall(ns.decode, json)
    if not ok or type(record) ~= "table" then return nil, "unreadable" end
    local myRank = roster[me] and roster[me].rank
    local senderRank = roster[sender] and roster[sender].rank
    db.received = db.received or {}
    if record.schema == "udl.ascension-plan" then
        if not pcall(ns.checkPlan, record) then return nil, "invalid Path" end
        if not ns.sameName(record.character, sender) then return nil, "not the sender's own Path" end
        local asCouncil = myRank == "Inner Council"
        local asMentor = record.rank == "Squire" and ns.sameName(record.mentor, me)
        if not asCouncil and not asMentor then return nil, "not for this character" end
        local key = record.draftId
        local entry = db.received[key] or {}
        entry.plan, entry.character, entry.rank, entry.from = ns.minify(json), record.character, record.rank, sender
        entry.receivedAt = entry.receivedAt or time()
        entry.asCouncil, entry.asMentor = asCouncil or entry.asCouncil, asMentor or entry.asMentor
        db.received[key] = entry
        return "plan", key
    elseif record.schema == "udl.ascension-mentor-note" then
        local draft = record.draft
        if type(draft) ~= "table" or not pcall(ns.checkPlan, draft) then return nil, "invalid Path" end
        if not (record.note and ns.sameName(record.note.mentor, sender) and ns.sameName(draft.mentor, sender)) then
            return nil, "not written by the assigned Mentor"
        end
        if myRank ~= "Inner Council" then return nil, "not for this character" end
        local key = draft.draftId
        local entry = db.received[key] or {character=draft.character, rank=draft.rank, receivedAt=time()}
        local planText = ns.minify(json):match('"draft":(%b{})')
        entry.plan = entry.plan or planText
        entry.note, entry.asCouncil = ns.minify(json), true
        db.received[key] = entry
        return "note", key
    elseif record.schema == "udl.ascension-council-review" then
        if senderRank ~= "Inner Council" then return nil, "sender is not Inner Council" end
        local draft = record.draft
        if type(draft) ~= "table" or not pcall(ns.checkPlan, draft) then return nil, "invalid Path" end
        if not (OUTCOMES[record.status] and record.review and record.review.outcome == record.status
            and ns.sameName(record.review.reviewer, sender)) then
            return nil, "invalid decision"
        end
        local key = draft.draftId
        if ns.sameName(draft.character, me) then
            db.decisions = db.decisions or {}
            db.decisions[key] = {json=ns.minify(json), status=record.status, notes=record.review.notes,
                reference=record.review.reference, from=sender, receivedAt=time()}
            if record.status == "Approved" then
                local okPath, path = pcall(ns.approvedPath, record, me)
                if okPath then ns.storePath(db, path) end
            end
            return "decision", key
        end
        local entry = db.received[key]
        if entry and (entry.asMentor or myRank == "Inner Council") then
            entry.decision, entry.status = ns.minify(json), record.status
            return "decision", key
        end
        return nil, "not for this character"
    end
    return nil, "unsupported record"
end
