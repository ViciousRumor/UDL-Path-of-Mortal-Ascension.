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
    return "examination-request", key
end

-- Inner Council keeps each Knight's latest examination beside the deed.
function ns.receiveExamination(db, json, record, sender, myRank, senderRank)
    if senderRank ~= "Knight" then return nil, "sender is not a Knight" end
    if not validExamination(record) then return nil, "invalid examination" end
    if not ns.sameName(record.examiner.knight, sender) then return nil, "not the sender's own examination" end
    if ns.sameName(record.petition.character, sender) then return nil, "a Knight does not examine their own deed" end
    if myRank ~= "Inner Council" then return nil, "not for this character" end
    db.petitions = db.petitions or {}
    local p = record.petition
    local key = ns.petitionKey(p)
    local entry = db.petitions[key]
    if not entry then return nil, "no such deed evidence here" end
    if entry.status == "Verified" then return nil, "deed already judged" end
    if entry.json ~= ns.minify(json):match('"petition":(%b{})') then return nil, "examines older evidence" end
    entry.examinations = entry.examinations or {}
    entry.examinations[tostring(sender):lower()] = ns.minify(json)
    return "examination", key
end

-- What this Knight has done, gathered from the records the addon already holds.
function ns.serviceRecord(db, me)
    local r = {examinations = {}, squires = {}, testimony = {}, campaigns = {}, comments = 0}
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
            if ns.sameName(comment.author, me) then r.comments = r.comments + 1 end
        end
    end
    table.sort(r.squires, function(a, b) return a.character < b.character end)
    return r
end
