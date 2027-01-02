local _, ns = ...

local function nonempty(value, limit)
    return type(value) == "string" and #value <= limit and value:find("%S") ~= nil
end

function ns.approvedPath(row, character)
    -- Pasted text may be a bare number or word, or a record with parts missing.
    assert(type(row) == "table" and type(row.review) == "table", "Approved Council Path required")
    local draft = row.draft
    assert(row.schema == "udl.ascension-council-review" and row.version == 1
        and row.status == "Approved" and row.review.outcome == "Approved", "Approved Council Path required")
    assert(type(draft) == "table" and draft.schema == "udl.ascension-plan" and draft.version == 1
        and (draft.rank == "Initiate" or draft.rank == "Squire")
        and nonempty(draft.draftId, 200), "Invalid Path draft")
    assert(nonempty(draft.character, 200) and (ns.sameName and ns.sameName(draft.character, character) or draft.character:lower() == character:lower()),
        "Path character must match your current character")
    assert(type(row.review.recordedAt) == "string"
        and row.review.recordedAt:match("^%d%d%d%d%-%d%d%-%d%dT%d%d:%d%d:%d%d%.%d%d%dZ$"),
        "Missing Council approval timestamp")
    local path = {character=draft.character, rank=draft.rank, id=draft.draftId,
        quests={}, recordedAt=row.review.recordedAt}
    local seen = {}
    local function add(ids, category)
        assert(type(ids) == "table", "Missing quest list")
        for index, id in pairs(ids) do
            local quest = ns.catalog[id]
            assert(type(index) == "number" and quest and quest.rank == draft.rank
                and quest.category == category and not seen[id], "Invalid or duplicate assigned quest")
            seen[id] = true
            path.quests[#path.quests+1] = id
        end
    end
    add(draft.mandatoryQuestIds, "Mandatory")
    add(draft.electiveQuestIds, "Elective")
    -- Planned with the Mandatory pool: the Path's own Marrow is its picks.
    if draft.mandatoryPicks == true then
        path.picks = true
        path.mandatory = {}
        for _, id in ipairs(draft.mandatoryQuestIds) do path.mandatory[#path.mandatory+1] = id end
    end
    assert(#path.quests > 0, "Path has no supported quests")
    table.sort(path.quests)
    return path
end

function ns.petition(path, id, evidence)
    local assigned
    for _, questId in ipairs(path.quests) do
        if questId == id then assigned = true; break end
    end
    assert(assigned, "Select an assigned quest")
    evidence = evidence:gsub("^%s+", ""):gsub("%s+$", "")
    assert(nonempty(evidence, 12000), "Describe your proof first: what you did, where and when")
    return {
        schema="udl.deed-petition", character=path.character, rank=path.rank,
        draftId=path.id, questId=id, evidence=evidence, status="Submitted",
        authority="Unverified manual record", version=1
    }
end

function ns.exportPetition(petition)
    local parts = {'"version":1'}
    for key, value in pairs(petition) do
        if key ~= "version" then parts[#parts+1] = ns.quote(key) .. ":" .. ns.quote(value) end
    end
    return "{" .. table.concat(parts,",") .. "}"
end

function ns.judgment(path, row)
    -- Pasted text may be a bare number or word, or a record with parts missing.
    assert(type(row) == "table", "Expected a manual deed judgment")
    local p, review = row.petition, row.review
    assert(row.schema == "udl.deed-review" and row.version == 1 and row.favorAwarded == false
        and row.authority == "Unverified manual record", "Expected a manual deed judgment")
    assert(row.status == "Verified" or row.status == "Revision required" or row.status == "Rejected",
        "Invalid judgment outcome")
    assert(type(review) == "table", "Missing Council judgment details")
    assert(type(p) == "table" and type(p.evidence) == "string", "That judgment is for another deed or Path")
    assert(review.role == "Inner Council" and nonempty(review.reference, 4000)
        and nonempty(review.reviewer, 4000) and nonempty(review.notes, 4000)
        and nonempty(review.recordedAt, 40), "Missing Council judgment details")
    for key, value in pairs(ns.petition(path, p.questId, p.evidence)) do
        assert(p[key] == value, "That judgment is for another deed or Path")
    end
    return p.questId, {status=row.status, reference=review.reference, notes=review.notes, recordedAt=review.recordedAt}
end

function ns.pathIsNext(db, path, me, guildRank)
    local held, order = db.path, ns.RANK_ORDER
    if held and held.rank == path.rank and held.id ~= path.id and (held.recordedAt or "") > path.recordedAt then return false end
    local eff = ns.rankAhead(db, me, guildRank) or guildRank
    local floor = order[eff or ""] or 0
    if db.udlRank and (order[db.udlRank] or 0) > floor then floor = order[db.udlRank] end
    local m = db.members and me and db.members[tostring(me):lower()]
    if m and m.rank and (order[m.rank] or 0) > floor then floor = order[m.rank] end
    return (order[path.rank] or 0) >= floor
end

local function epicAt(db, eid, e)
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
    local rec = db.received and db.received[eid]
    if type(rec) == "table" then
        if type(rec.decision) == "string" then
            local ok, d = pcall(ns.decode, rec.decision)
            local ts = ok and type(d) == "table" and type(d.review) == "table" and d.review.recordedAt
            if type(ts) == "string" and ts ~= "" then return ts end
        end
        if type(rec.plan) == "string" then
            local ok, p = pcall(ns.decode, rec.plan)
            local ts = ok and type(p) == "table" and p.createdAt
            if type(ts) == "string" and ts ~= "" then return ts end
        end
    end
    return nil
end

function ns.storePath(db, path)
    if not db.path or db.path.id ~= path.id or db.path.rank ~= path.rank then
        -- 0.254.0 (owner, Decide 203): a new Path of the same rank keeps the quests Inner Council verified, where it holds them too.
        local old, kept, on = db.path or db.pathUndone, {}, {}
        for _, id in ipairs(path.quests or {}) do on[id] = true end
        if old and old.rank ~= path.rank then
            db.carriedJudgments = nil
        elseif old and old.rank == path.rank and old.id ~= path.id then
            db.carriedJudgments = type(db.carriedJudgments) == "table" and db.carriedJudgments or {}
            local pool = type(db.carriedJudgments[path.rank]) == "table" and db.carriedJudgments[path.rank] or {}
            db.carriedJudgments[path.rank] = pool
            for id, j in pairs(db.judgments or {}) do
                if j.status == "Verified" then
                    j.from = j.from or old.id
                    pool[id] = j
                    if on[id] then kept[id] = j end
                end
            end
            for id, j in pairs(pool) do
                if on[id] and not kept[id] and type(j) == "table" and j.status == "Verified" then kept[id] = j end
            end
            for id, c in pairs(db.credits or {}) do
                if on[id] and ns.questFavor then c.favor = ns.questFavor(id, path.picks) end
            end
        elseif old and old.rank == path.rank then
            -- The same Path approved again after the Arch Lich took its approval back.
            for id, j in pairs(db.judgments or {}) do if on[id] and type(j) == "table" and j.status == "Verified" then kept[id] = j end end
            local pool = type(db.carriedJudgments) == "table" and type(db.carriedJudgments[path.rank]) == "table" and db.carriedJudgments[path.rank] or nil
            for id, j in pairs(pool or {}) do
                if on[id] and not kept[id] and type(j) == "table" and j.status == "Verified" then kept[id] = j end
            end
        end
        db.judgments, db.pathUndone = kept, nil
        -- 0.253.0: what was sent for the old Path is not sent for this one.
        db.sentPetitions, db.sentAt = nil, nil
        -- Honorable kills from here on count toward this Path.
        path.killsBaseline = db.logState and db.logState.kills or nil
        path.storedAt = time()
    else
        path.killsBaseline = db.path.killsBaseline
        path.storedAt = db.path.storedAt
    end
    db.path = path
    if path.rank == "Squire" and not db.epicVerified then
        local fullKey = tostring(path.character or ""):lower()
        local shortKey = ns.shortName and ns.shortName(tostring(path.character or "")):lower() or fullKey
        local member = db.members and (db.members[fullKey] or db.members[shortKey])
        local resetAt = member and type(member.resetAt) == "string" and member.resetAt ~= "" and member.resetAt or nil
        for eid, e in pairs(db.epics or {}) do
            if type(e) == "table" and e.status == "Verified" and ns.sameName(e.character, path.character) then
                local at = resetAt and eid ~= path.id and epicAt(db, eid, e) or nil
                if not resetAt or eid == path.id or (at ~= nil and at >= resetAt) then
                    db.epicVerified = true
                    break
                end
            end
        end
    end
end

function ns.storeJudgment(db, id, judgment)
    db.judgments = type(db.judgments) == "table" and db.judgments or {}
    local previous = db.judgments[id]
    if type(previous) == "table" and previous.recordedAt and tostring(previous.recordedAt) >= tostring(judgment.recordedAt or "") then
        return false
    end
    -- When it reached this character, so evidence sent again after it reads Sent (ns.deedState).
    judgment.storedAt = judgment.storedAt or time()
    db.judgments[id] = judgment
    return true
end

-- Records saved to the inbox from the websites. Approved Paths and judgments load here. Path
-- drafts and Mentor notes written by this character are returned to be sent in game.
function ns.importInbox(db, character, records)
    local paths, judgments, outgoing = {}, {}, {}
    local unreadable = 0
    for _, raw in ipairs(records) do
        local ok, row = pcall(ns.decode, raw)
        if ok and type(row) == "table" then
            if row.schema == "udl.ascension-council-review" then
                paths[#paths+1] = row
            elseif row.schema == "udl.deed-review" then
                judgments[#judgments+1] = row
            elseif row.schema == "udl.ascension-plan" and ns.checkPlan
                and pcall(ns.checkPlan, row) and ns.sameName(row.character, character) then
                outgoing[#outgoing+1] = ns.minify(raw)
            elseif row.schema == "udl.ascension-mentor-note" and type(row.note) == "table"
                and ns.sameName(row.note.mentor, character) then
                outgoing[#outgoing+1] = ns.minify(raw)
            end
        else
            unreadable = unreadable + 1
        end
    end

    local imported = 0
    local newest = db.path
    for _, row in ipairs(paths) do
        local draft = row.draft
        if type(draft) == "table" and type(draft.character) == "string"
            and draft.character:lower() == character:lower() then
            local ok, path = pcall(ns.approvedPath, row, character)
            if ok and (not ns.unsealedImportAllowed or not ns.unsealedImportAllowed(row, db)) then ok = false end
            if ok and not ns.pathIsNext(db, path, character, db.path and db.path.rank or nil) then ok = false end
            if ok then
                if not newest or (newest.recordedAt or "") < path.recordedAt then
                    newest = path
                end
            else
                unreadable = unreadable + 1
            end
        end
    end
    if newest ~= db.path then
        ns.storePath(db, newest)
        imported = imported + 1
    end
    if db.path then
        for _, row in ipairs(judgments) do
            local petition = row.petition
            if type(petition) == "table" and petition.character == db.path.character
                and petition.draftId == db.path.id then
                local ok, id, judgment = pcall(ns.judgment, db.path, row)
                if ok and ns.unsealedImportAllowed and not ns.unsealedImportAllowed(row, db) then ok = false end
                if ok then
                    if ns.storeJudgment(db, id, judgment) then imported = imported + 1 end
                else
                    unreadable = unreadable + 1
                end
            end
        end
    end
    return imported, unreadable, outgoing
end
