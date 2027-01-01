local _, ns = ...

-- Member Records and Mentor Evaluations: the handbook's fill-in forms (XIII, The Black Ledger, and XV, the
-- Evaluation worksheet) kept as saved entries. Each save adds a dated entry, written by the person who saved
-- it, to that member's history on this character; earlier entries are never changed. Nothing here awards
-- Favor, changes a rank or decides a promotion: Inner Council does that.

ns.SACRED_ORDERS = {"The Reapers", "The Black Sentinels", "The Cryptwalkers", "The Eyes of Myrkul", "The Boneforged",
    "The Heralds of the Grave", "The Reliquarians"}

-- XV: the eight criteria and their weights, in percent.
ns.EVAL_CRITERIA = {
    {key = "loyalty", name = "Loyalty and reliability", weight = 25},
    {key = "judgment", name = "Judgment and conduct", weight = 20},
    {key = "leadership", name = "Leadership and initiative", weight = 15},
    {key = "pvp", name = "PvP proficiency", weight = 10},
    {key = "pve", name = "PvE proficiency", weight = 10},
    {key = "challenges", name = "Legacy Challenge progress", weight = 10},
    {key = "contributions", name = "Guild contributions", weight = 5},
    {key = "roleplay", name = "Roleplay and traditions", weight = 5},
}
ns.EVAL_THRESHOLD = 80
ns.EVAL_REVIEWS = {"Initial review", "Periodic review", "Pre-Epic review", "Final review"}

-- XIII: the Ledger of Inheritance counts Legacy Challenges completed in each area.
ns.CHALLENGE_AREAS = {
    {key = "classes", name = "Classes"}, {key = "professions", name = "Professions"}, {key = "pvp", name = "PvP"},
    {key = "adventure", name = "Adventure"}, {key = "dungeons", name = "Dungeons"}, {key = "raids", name = "Raids"},
}

local function num(v)
    v = tonumber(v)
    if not v or v ~= v or v == math.huge or v == -math.huge then return nil end
    return math.floor(v)
end

-- Weighted score: the sum of weight times score, divided by 10, as a percent. Nil until every score is in.
function ns.weightedScore(scores)
    local total = 0
    for _, c in ipairs(ns.EVAL_CRITERIA) do
        local s = num(scores and scores[c.key])
        if not s or s < 0 or s > 10 then return nil end
        total = total + c.weight * s
    end
    return total / 10
end

function ns.challengeTotal(fields)
    local total = 0
    for _, a in ipairs(ns.CHALLENGE_AREAS) do total = total + (num(fields[a.key]) or 0) end
    return total
end

-- Totals the form works out itself: Favor against the rank's target, and challenges across all areas.
-- More Mandatory Favor than the picks give means a Path from the older fixed list, which keeps its own total.
function ns.recordTarget(target, fields)
    if not target then return nil end
    if fields.fixedPath or (num(fields.mandatoryFavor) or 0) > target.mandatory then return ns.PATH_TARGETS[fields.rank].total end
    return target.oathFavor + ((num(fields.epicFavor) or 0) > 0 and target.epic or 0)
end
function ns.recordTotals(fields)
    local target = ns.PICK_TARGETS[fields.rank or ""]
    local favor = (num(fields.mandatoryFavor) or 0) + (num(fields.electiveFavor) or 0) + (num(fields.epicFavor) or 0)
    return {favor = favor, target = ns.recordTarget(target, fields), challenges = ns.challengeTotal(fields)}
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

-- What this character's Black Ledger already knows about a member, to start a Member Record.
function ns.prefillRecord(db, character, roster)
    local key = tostring(character or ""):lower()
    local member = db.members and db.members[key] or {}
    local liveRank
    for name, row in pairs(roster or {}) do
        if ns.sameName(name, character) and type(row) == "table" and row.rank then liveRank = row.rank; break end
    end
    local rank = liveRank or member.rank
    local out = {character = character, rank = rank, entry = member.entry, mentor = member.mentor}
    if rank ~= "Initiate" and rank ~= "Squire" then return out end
    local draftId, quests = ns.approvedPlan(db, character, rank)
    local done, mandatory, elective = {}, 0, 0
    -- 0.254.0: a quest counts once, also when an earlier Path of this rank and the newest both hold a deed for it.
    local told, paid = {}, {}
    for _, entry in pairs(db.petitions or {}) do
        if ns.deedCounts(entry, character, rank, draftId, quests, member.resetAt) then
            local quest = ns.catalog[entry.questId]
            if quest and entry.status == "Verified" and quest.category == "Mandatory" and not told[entry.questId] then
                told[entry.questId] = true
                done[#done+1] = entry.questId:match("(%d+)$") or entry.questId
            end
            if quest and entry.credit and not paid[entry.questId] then
                paid[entry.questId] = true
                -- 0.253.0: a picked Mandatory quest gives the Favor of a pick.
                if quest.category == "Mandatory" then mandatory = mandatory + ns.questFavor(entry.questId, quests and quests.mandatoryPicks == true) else elective = elective + quest.favor end
            end
        end
    end
    for _, p in pairs(db.pendingCredits or {}) do
        if type(p) == "table" and not p.campaign and ns.deedCounts(p, character, rank, draftId, quests, member.resetAt) then
            local quest = ns.catalog[p.questId]
            if quest and not paid[p.questId] then
                paid[p.questId] = true
                if quest.category == "Mandatory" then mandatory = mandatory + ns.questFavor(p.questId, quests and quests.mandatoryPicks == true) else elective = elective + quest.favor end
            end
        end
    end
    table.sort(done)
    if quests then
        out.mandatoryDone = table.concat(done, ", ")
        out.mandatoryFavor, out.electiveFavor = tostring(mandatory), tostring(elective)
        if quests.mandatoryPicks ~= true then out.fixedPath = true end
    end
    if rank == "Squire" then
        local resetAt = type(member.resetAt) == "string" and member.resetAt ~= "" and member.resetAt or nil
        local epicCredited = (draftId and db.epics and db.epics[draftId] and db.epics[draftId].credit ~= nil)
            or (draftId and db.creditsIssued and db.creditsIssued["epic|" .. draftId] == true)
        if not epicCredited and db.epics then
            for eid, e in pairs(db.epics) do
                if type(e) == "table" and ns.sameName(e.character, character)
                    and (e.credit ~= nil or (db.creditsIssued and db.creditsIssued["epic|" .. eid] == true)) then
                    local at = resetAt and epicAt(db, eid, e) or nil
                    if not resetAt or (at ~= nil and at >= resetAt) then
                        epicCredited = true; break
                    end
                end
            end
        end
        out.epicFavor = epicCredited and "100" or "0"
    end
    local met = ns.serviceMet(rank, member.entry)
    if met then out.timeVerified = met <= ns.today() and "Yes" or ("Not before " .. met) end
    return out
end

-- Save an entry. kind is "record" or "evaluation". Returns the entry, or nil and the reason.
ns.ENTRY_NAME_MAX = 40
local function longName(value)
    -- Count letters, including accented names, just as SetMaxLetters does.
    local _, n = tostring(value or ""):gsub("[^\128-\191]", "")
    return n > ns.ENTRY_NAME_MAX
end
function ns.saveMemberEntry(db, kind, fields, by, now)
    if kind ~= "record" and kind ~= "evaluation" then return nil, "unknown kind of entry" end
    local character = (tostring(fields.character or "")):gsub("^%s+", ""):gsub("%s+$", "")
    if character == "" then return nil, "Name the member first." end
    if longName(character) or (kind == "record" and longName(fields.mentor)) then
        return nil, "Use up to 40 letters for a name."
    end
    if kind == "evaluation" and not ns.weightedScore(fields) then return nil, "Score every criterion from 0 to 10 first." end
    local copy = {}
    for k, v in pairs(fields) do if type(v) == "string" or type(v) == "number" then copy[k] = tostring(v) end end
    if fields.fixedPath == true then copy.fixedPath = true end
    copy.character = character
    if kind == "evaluation" then copy.weighted = tostring(ns.weightedScore(fields)) end
    if kind == "record" then
        local t = ns.recordTotals(copy)
        copy.totalFavor, copy.challengesTotal = tostring(t.favor), tostring(t.challenges)
        if t.target then copy.target = tostring(t.target) end
    end
    db.memberEntries = db.memberEntries or {}
    local key = character:lower()
    db.memberEntries[key] = db.memberEntries[key] or {}
    local entry = {kind = kind, at = ns.timestamp(now), by = by, fields = copy}
    table.insert(db.memberEntries[key], entry)
    return entry
end

-- A member's saved entries, newest first; kind may narrow them.
function ns.memberEntries(db, character, kind)
    local out = {}
    for _, e in ipairs(db.memberEntries and db.memberEntries[tostring(character or ""):lower()] or {}) do
        if not kind or e.kind == kind then out[#out+1] = e end
    end
    table.sort(out, function(a, b) return a.at > b.at end)
    return out
end

-- Every member with a saved entry, by name.

-- An entry as text, to copy and paste.
function ns.entryText(entry)
    local f, lines = entry.fields, {}
    local function add(label, value) if value and value ~= "" then lines[#lines+1] = label .. ": " .. value end end
    if entry.kind == "record" then
        lines[1] = "Black Ledger record: " .. f.character
        add("Rank", f.rank); add("Entry date", f.entry); add("Mentor", f.mentor); add("Sacred Order", f.order)
        add("Mandatory quests completed", f.mandatoryDone)
        add("Favor", ("mandatory %s, Sworn Oaths %s, Epic %s = %s%s"):format(f.mandatoryFavor or "0", f.electiveFavor or "0",
            f.epicFavor or "0", f.totalFavor or "0", f.target and (" / " .. f.target) or ""))
        add("Time in rank verified", f.timeVerified); add("Knight review", f.knightReview)
        local areas = {}
        for _, a in ipairs(ns.CHALLENGE_AREAS) do areas[#areas+1] = a.name .. " " .. (f[a.key] or "0") end
        add("Legacy Challenges completed", table.concat(areas, ", ") .. " (" .. (f.challengesTotal or "0") .. " in all)")
        add("Members assisted", f.assisted); add("Knight witness recommendation", f.witness)
    else
        lines[1] = "Mentor evaluation: " .. f.character .. (f.review and f.review ~= "" and (" (" .. f.review .. ")") or "")
        for _, c in ipairs(ns.EVAL_CRITERIA) do
            lines[#lines+1] = ("%s (%d%%): %s / 10"):format(c.name, c.weight, f[c.key] or "")
        end
        add("Weighted score", f.weighted and (f.weighted .. "%") or nil)
        add("Unresolved concerns", f.concerns); add("Notes", f.notes)
    end
    lines[#lines+1] = "Saved by " .. tostring(entry.by) .. " on " .. tostring(entry.at)
    return table.concat(lines, "\n")
end
