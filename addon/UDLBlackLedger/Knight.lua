-- Knight records. Knights examine deed evidence and recommend; Inner Council alone judges and
-- authorizes Favor. A Knight's examination is advice that Inner Council reads beside the evidence.
-- The Service Record gathers what this Knight has examined, witnessed, mentored and led.
local _, ns = ...

ns.RECOMMENDATIONS = {"Recommend approval", "Additional work required", "Rejected"}
local RECOMMENDED = {}
for _, r in ipairs(ns.RECOMMENDATIONS) do RECOMMENDED[r] = true end

local function trim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end

-- A Knight's examination of a member's deed evidence. Approval needs all three checks.
function ns.buildExamination(petitionJson, input)
    local p = ns.checkPetition(ns.decode(petitionJson))
    assert(RECOMMENDED[input.recommendation], "Choose a recommendation")
    local knight, reference, observations = trim(input.knight), trim(input.reference), trim(input.observations)
    assert(knight ~= "", "Knight name missing")
    assert(not ns.sameName(knight, p.character), "A Knight does not examine their own deed")
    assert(reference ~= "" and #reference <= 4000, "Enter your examination reference")
    assert(observations ~= "" and #observations <= 4000, "Write what you examined and found")
    local checks = input.checks or {}
    local approve = input.recommendation == "Recommend approval"
    assert(not approve or (checks.original and checks.objectives and checks.duplicate),
        "Confirm the Path, the objectives and the duplicate check before recommending approval")
    local function flag(v) return v and "true" or "false" end
    return "{" .. table.concat({
        '"schema":"udl.knight-examination"', '"version":1',
        '"petition":' .. ns.minify(petitionJson),
        '"examiner":{"role":"Knight","knight":' .. ns.quote(knight) .. ',"reference":' .. ns.quote(reference)
            .. ',"recordedAt":' .. ns.quote(ns.timestamp(input.now)) .. "}",
        '"checks":{"pathConfirmed":' .. flag(checks.original) .. ',"objectivesVerified":' .. flag(checks.objectives)
            .. ',"duplicateCheckClear":' .. flag(checks.duplicate) .. "}",
        '"recommendation":' .. ns.quote(input.recommendation),
        '"observations":' .. ns.quote(observations),
        '"favorRecommended":' .. (approve and ns.catalog[p.questId].favor or 0),
        '"authority":"Recommendation only"',
        '"favorAwarded":false',
    }, ",") .. "}"
end

local function validExamination(record)
    local e, c = record.examiner, record.checks
    if not (record.version == 1 and type(e) == "table" and e.role == "Knight" and type(e.knight) == "string"
        and type(c) == "table" and RECOMMENDED[record.recommendation] and type(record.observations) == "string"
        and record.authority == "Recommendation only" and record.favorAwarded == false
        and pcall(ns.checkPetition, record.petition)) then
        return false
    end
    if record.recommendation == "Recommend approval" then
        return c.pathConfirmed == true and c.objectivesVerified == true and c.duplicateCheckClear == true
            and record.favorRecommended == ns.catalog[record.petition.questId].favor
    end
    return record.favorRecommended == 0
end

-- A Knight keeps the deed evidence members send, for examination.
function ns.keepForExamination(db, json, record)
    db.examinations = db.examinations or {}
    local key = ns.petitionKey(record)
    local entry = db.examinations[key] or {}
    local fresh = ns.minify(json)
    if entry.json ~= fresh then entry.sent, entry.recommendation = nil, nil end
    entry.json, entry.receivedAt = fresh, time()
    entry.character, entry.rank, entry.questId = record.character, record.rank, record.questId
    db.examinations[key] = entry
    -- 0.253.0: what one member leaves waiting here ends. The ones examined stay.
    ns.keepOpen(db.examinations, record.character, "receivedAt", ns.PETITIONS_MOST)
    return "examination-request", key
end

-- Inner Council keeps each Knight's latest examination beside the deed.
function ns.receiveExamination(db, json, record, sender, myRank, senderRank)
    if senderRank ~= "Knight" then return nil, "sender is not a Knight" end
    if not validExamination(record) then return nil, "invalid examination" end
    if not ns.sameName(record.examiner.knight, sender) then return nil, "not the sender's own examination" end
    if ns.sameName(record.petition.character, sender)
        or (ns.mainOf and ns.sameName(ns.mainOf(db, record.petition.character), ns.mainOf(db, sender))) then
        return nil, "a Knight does not examine their own deed"
    end
    if myRank ~= "Inner Council" then return nil, "not for this character" end
    db.petitions = db.petitions or {}
    local p = record.petition
    local key = ns.petitionKey(p)
    local entry = db.petitions[key]
    if not entry then return nil, "no such deed evidence here" end
    if entry.status == "Verified" then return nil, "deed already judged" end
    if entry.json ~= ns.jsonPart(ns.minify(json), "petition") then return nil, "examines older evidence" end
    entry.examinations = entry.examinations or {}
    entry.examinations[tostring(sender):lower()] = ns.minify(json)
    return "examination", key
end

-- What this Knight has done, gathered from the records the addon already holds.
function ns.serviceRecord(db, me)
    local r = {examinations = {}, squires = {}, testimony = {}, campaigns = {}, comments = 0, commentList = {}}
    for _, e in pairs(db.examinations or {}) do
        if e.sent then r.examinations[#r.examinations+1] = e end
    end
    table.sort(r.examinations, function(a, b) return (a.sentAt or 0) > (b.sentAt or 0) end)
    local seen = {}
    for _, entry in pairs(db.received or {}) do
        local who = tostring(entry.character or "")
        if entry.asMentor and not seen[who:lower()] then
            seen[who:lower()] = true
            r.squires[#r.squires+1] = {character = who, status = entry.status or "Awaiting Inner Council"}
        end
    end
    for _, deed in pairs(db.campaignDeeds or {}) do
        if ns.sameName(deed.leader, me) and deed.testimony then r.testimony[#r.testimony+1] = deed end
    end
    for _, op in pairs(db.campaigns or {}) do
        if ns.sameName(op.leader, me) then r.campaigns[#r.campaigns+1] = op end
    end
    for _, c in pairs(db.chronicles or {}) do
        for _, comment in pairs(c.comments or {}) do
            if ns.sameName(comment.author, me) then
                r.comments = r.comments + 1
                r.commentList[#r.commentList+1] = {character = c.character, week = c.week, at = comment.at}
            end
        end
    end
    table.sort(r.squires, function(a, b) return a.character < b.character end)
    table.sort(r.commentList, function(a, b) return tostring(a.at) > tostring(b.at) end)
    return r
end

-- Sharing a Mentor note with the Squire. The note reaches the Squire only when the Mentor who wrote
-- it allows it and Inner Council approves with the seals of the Arch Lich and two Officers (Seal.lua).
-- Until then the Squire's addon never holds the note's words: consent and approval name the note but
-- do not carry it.
function ns.noteId(noteJson)
    local record = type(noteJson) == "table" and noteJson or ns.decode(noteJson)
    return tostring(record.draft.draftId) .. "|" .. tostring(record.note.mentor):lower() .. "|" .. tostring(record.note.recordedAt)
end

local function shareFields(record)
    return '"noteId":' .. ns.quote(ns.noteId(record)) .. ',"character":' .. ns.quote(record.draft.character)
        .. ',"draftId":' .. ns.quote(record.draft.draftId) .. ',"mentor":' .. ns.quote(record.note.mentor)
end

-- The Mentor allows the Squire to read the note, once Inner Council approves.
function ns.buildNoteConsent(noteJson, mentor, now)
    local record = ns.decode(noteJson)
    assert(record.schema == "udl.ascension-mentor-note", "Send your note to Inner Council first")
    assert(ns.sameName(record.note.mentor, mentor), "Only the Mentor who wrote the note can allow it")
    return '{"schema":"udl.mentor-note-consent","version":1,' .. shareFields(record)
        .. ',"consentedAt":' .. ns.quote(ns.timestamp(now)) .. "}"
end

-- Inner Council's approval to share the note with the Squire. It takes effect once sealed.
function ns.buildNoteApproval(noteJson, approver, reference, now)
    local record = ns.decode(noteJson)
    reference = trim(reference)
    assert(reference ~= "" and #reference <= 4000, "Enter the Black Ledger reference")
    return '{"schema":"udl.mentor-note-approval","version":1,' .. shareFields(record)
        .. ',"approver":' .. ns.quote(trim(approver)) .. ',"reference":' .. ns.quote(reference)
        .. ',"approvedAt":' .. ns.quote(ns.timestamp(now)) .. "}"
end

function ns.noteShareReady(share)
    return share ~= nil and share.consent and share.approved and true or false
end

-- Inner Council's share state for a Path entry, reset whenever the Mentor writes a new note.
function ns.noteShare(entry)
    if not entry or not entry.note then return nil end
    local id = ns.noteId(entry.note)
    if not entry.share or entry.share.id ~= id then entry.share = {id = id} end
    return entry.share
end

-- The Mentor's consent, and Inner Council's sealed approval.
function ns.receiveNoteShare(db, record, sender, me, myRank, senderRank, sealed)
    if record.version ~= 1 or type(record.noteId) ~= "string" or type(record.character) ~= "string" then return nil, "invalid record" end
    local isConsent = record.schema == "udl.mentor-note-consent"
    if isConsent then
        -- 0.253.0: the note's own id names its Mentor too, so nobody else's consent takes the place of theirs.
        local noteMentor = record.noteId:match("^[^|]+|([^|]+)|")
        if not ns.sameName(record.mentor, sender) or not (noteMentor and ns.sameName(noteMentor, sender)) then return nil, "not the Mentor who wrote the note" end
    else
        if not sealed then return nil, "needs the seals of the Arch Lich and two Officers" end
        if senderRank ~= "Inner Council" or not ns.sameName(record.approver, sender) then return nil, "not the sender's own approval" end
    end
    if ns.sameName(record.character, me) then
        db.noteShares = db.noteShares or {}
        local share = db.noteShares[record.noteId] or {}
        if isConsent then share.consent = sender:lower() else share.approved = true end
        db.noteShares[record.noteId] = share
        return "note-share", record.noteId
    end
    if myRank ~= "Inner Council" then return nil, "not for this character" end
    local entry = db.received and db.received[record.draftId]
    local share = ns.noteShare(entry)
    if not share or share.id ~= record.noteId then return nil, "no such Mentor note here" end
    if isConsent then share.consent = true else share.approved = true end
    if ns.noteShareReady(share) and not share.released then
        share.released = true
        return "note-release", entry.note
    end
    return "note-share", record.noteId
end

-- The Squire accepts the note's words only from Inner Council, after the Mentor's consent and the sealed approval.
function ns.receiveSharedNote(db, json, record, sender, me, senderRank)
    if senderRank ~= "Inner Council" then return nil, "sender is not Inner Council" end
    local id = ns.noteId(record)
    local share = db.noteShares and db.noteShares[id]
    if not (share and share.consent and share.approved and ns.sameName(share.consent, record.note.mentor)
        and ns.sameName(record.draft.mentor, record.note.mentor)) then
        return nil, "note not released to this Squire"
    end
    db.mentorNotes = db.mentorNotes or {}
    if db.mentorNotes[id] then return "note-shared", id end
    db.mentorNotes[id] = {mentor = record.note.mentor, text = record.note.text, recordedAt = record.note.recordedAt, from = sender}
    return "note-shared", id
end

-- Inner Council's review of a Knight's work under Order: an examination, or a Mentor's work with a Squire.
-- Inner Council has the final say: it approves the work or sends a suggestion. Either needs three seals
-- (the Arch Lich and two Officers). The review goes to that Knight and to Inner Council; it changes nothing
-- the Knight wrote, and awards no Favor.
ns.ORDER_REVIEW_KINDS = {examination = "Examination", mentor = "Mentor"}
ns.ORDER_VERDICTS = {"Approved", "Suggestion"}
local VERDICT = {Approved = true, Suggestion = true}
function ns.buildOrderReview(input)
    local kind, key, member, knight = input.kind, trim(input.key), trim(input.member), trim(input.knight)
    assert(ns.ORDER_REVIEW_KINDS[kind], "Unknown kind of review")
    assert(key ~= "" and member ~= "" and knight ~= "", "Choose what to review")
    assert(VERDICT[input.verdict], "Choose Approve or Suggestion")
    local text = trim(input.text)
    assert(input.verdict == "Approved" or text ~= "", "Write the suggestion")
    assert(#text <= 2000, "Keep the suggestion shorter")
    return "{" .. table.concat({'"schema":"udl.order-review"', '"version":1', '"kind":' .. ns.quote(kind),
        '"key":' .. ns.quote(key), '"member":' .. ns.quote(member), '"knight":' .. ns.quote(knight),
        '"verdict":' .. ns.quote(input.verdict), '"text":' .. ns.quote(text),
        '"review":{"role":"Inner Council","reviewer":' .. ns.quote(trim(input.reviewer)) .. ',"recordedAt":' .. ns.quote(ns.timestamp(input.now)) .. "}"},
        ",") .. "}"
end
local function reviewId(kind, key, knight) return kind .. ":" .. tostring(key) .. ":" .. ns.shortName(tostring(knight)):lower() end
function ns.receiveOrderReview(db, record, sender, me, myRank, senderRank, sealed)
    if not sealed then return nil, "needs the seals of the Arch Lich and two Officers" end
    if senderRank ~= "Inner Council" then return nil, "sender is not Inner Council" end
    local r = record.review
    if not (record.version == 1 and ns.ORDER_REVIEW_KINDS[record.kind] and VERDICT[record.verdict] and type(record.key) == "string"
        and type(record.member) == "string" and type(record.knight) == "string" and type(record.text) == "string"
        and type(r) == "table" and r.role == "Inner Council" and ns.sameName(r.reviewer, sender) and type(r.recordedAt) == "string") then
        return nil, "invalid review"
    end
    if myRank ~= "Inner Council" and not ns.sameName(record.knight, me) then return nil, "not for this character" end
    db.orderReviews = db.orderReviews or {}
    local id = reviewId(record.kind, record.key, record.knight)
    local old = db.orderReviews[id]
    if old and old.at >= r.recordedAt then return "order-review", id end
    db.orderReviews[id] = {kind = record.kind, key = record.key, member = record.member, knight = record.knight,
        verdict = record.verdict, text = record.text, by = r.reviewer, at = r.recordedAt}
    return "order-review", id
end
function ns.orderReview(db, kind, key, knight)
    return db.orderReviews and db.orderReviews[reviewId(kind, key, knight)]
end
function ns.orderReviewText(rv)
    if not rv then return nil end
    return "Inner Council " .. (rv.verdict == "Approved" and "approved this" or "suggests: " .. rv.text)
        .. " (proposed by " .. tostring(rv.by) .. ", sealed by the Arch Lich and two Officers)"
end
