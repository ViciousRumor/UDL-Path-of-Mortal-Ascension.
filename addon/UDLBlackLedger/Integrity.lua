-- Integrity: what Inner Council should know before judging a deed. It flags evidence that is not
-- independent, witnesses who are not independent, evidence cited twice, and whether the witness rule is
-- met. It only warns; Inner Council judges. Also the sealed list of Inner Council seats.
local _, ns = ...

local function key(name) return tostring(name or ""):gsub("%-.*$", ""):lower() end
local CANDIDATE = {Recruit = true, Initiate = true, Squire = true}
local SENIOR = {Knight = true, ["Inner Council"] = true}

-- Evidence codes ------------------------------------------------------------------------------------
-- A short code for one petition. The member shows it in their screenshots (typed in /say, for
-- example), which proves the screenshot was taken for this petition by this character.
local LETTERS = "ACDEFGHJKLMNPQRTUVWXY3479"
function ns.newEvidenceCode(random)
    local out = {}
    for i = 1, 5 do
        local n = random(#LETTERS)
        out[i] = LETTERS:sub(n, n)
    end
    return "UDL-" .. table.concat(out)
end
function ns.evidenceCodesIn(evidence)
    local out, seen = {}, {}
    for code in tostring(evidence or ""):gmatch("Evidence code: (UDL%-%w+)") do
        if not seen[code] then seen[code] = true; out[#out+1] = code end
    end
    return out
end
function ns.evidenceCodeIn(evidence) return ns.evidenceCodesIn(evidence)[1] end

-- Attendance citations in evidence: the event references, in order.
function ns.citedAttendance(evidence)
    local ids = {}
    for id in tostring(evidence or ""):gmatch("Attendance: [^\n]-%((EV%-[^%)]+)%)%.") do ids[#ids+1] = id end
    return ids
end

-- How independent a piece of attendance is, for a petition by `member`.
function ns.attendanceStanding(db, id, member, roster)
    local a = db.attendance and db.attendance[id]
    if not a then return "not found in this addon. Ask the member or the organizer", false end
    if type(a) ~= "table" or type(a.present) ~= "table" or type(a.by) ~= "string" or a.by == "" then
        return "attendance record is damaged", false
    end
    local inIt = false
    for k in pairs(a.present) do if ns.sameName(ns.mainOf(db, k), ns.mainOf(db, member)) then inIt = true end end
    if not inIt then return "the member is NOT in that attendance", false end
    if ns.sameName(ns.mainOf(db, a.by), ns.mainOf(db, member)) then
        return "taken by the member themselves. Not independent", false
    end
    local m = ns.rosterEntry(roster, a.by)
    local rank = m and m.rank
    if SENIOR[rank] then return "taken by " .. (rank == "Knight" and "Knight " or "Inner Council member ") .. a.by .. ". Independent", true end
    if CANDIDATE[rank] then return "taken by " .. a.by .. ", a fellow candidate (" .. rank .. "). Not independent", false end
    return "taken by " .. a.by .. ". Their rank is not known", false
end

-- Cache decoded petition evidence and parsed citations per entry while its JSON is unchanged.
local parsedCache = setmetatable({}, {__mode = "k"})
local function parsedPetition(entry)
    local raw = type(entry) == "table" and entry.json or ""
    local cached = type(entry) == "table" and parsedCache[entry]
    if cached and cached.json == raw then return cached end
    local ok, p = pcall(ns.decode, raw or "")
    local evidence = ok and type(p) == "table" and p.evidence or ""
    local logs = ns.parseLogLines(evidence)
    local attIds = ns.citedAttendance(evidence)
    local codes = ns.evidenceCodesIn(evidence)
    local cited, citedSet = {}, {}
    for _, item in ipairs(logs) do
        local c = "log:" .. item.id
        cited[#cited+1] = c; citedSet[c] = true
    end
    for _, id in ipairs(attIds) do
        local c = "attendance:" .. id
        cited[#cited+1] = c; citedSet[c] = true
    end
    for _, code in ipairs(codes) do
        local c = "code:" .. code
        cited[#cited+1] = c; citedSet[c] = true
    end
    cached = {json = raw, evidence = evidence, logs = logs, attIds = attIds, codes = codes, cited = cited, citedSet = citedSet}
    if type(entry) == "table" then parsedCache[entry] = cached end
    return cached
end

-- Who confirmed whom, across the petitions this addon holds: counts[witness][member] = n.
local function witnessCounts(db, petitions)
    local counts = {}
    for _, entry in ipairs(petitions) do
        local parsed = parsedPetition(entry)
        for _, item in ipairs(parsed.logs) do
            local answers = db.witness and db.witness[key(entry.character) .. "|" .. item.id] or {}
            for name, yes in pairs(answers) do
                if yes == true then
                    local w, m = key(name), key(entry.character)
                    counts[w] = counts[w] or {}
                    counts[w][m] = (counts[w][m] or 0) + 1
                end
            end
        end
    end
    return counts
end

-- The integrity report for one petition. petitions: every petition entry this addon holds.
-- Returns lines to show, whether the witness rule applies, and whether it is met.
function ns.integrityReport(db, entry, petitions, roster)
    local lines = {}
    local member = entry.character
    local parsed = parsedPetition(entry)
    local cited, evidence = parsed.cited, parsed.evidence
    -- Duplicates: the same log entry, attendance or evidence code cited in another petition.
    for _, other in ipairs(petitions) do
        if other ~= entry and not (ns.sameName(other.character, member) and other.questId == entry.questId) then
            local set = parsedPetition(other).citedSet
            for _, c in ipairs(cited) do
                if set[c] then
                    lines[#lines+1] = ("DUPLICATE: %s is also cited for %s by %s"):format(c:gsub("^(%a+):", "%1 "),
                        tostring(other.questId), tostring(other.character))
                end
            end
        end
    end
    -- The evidence code.
    local codes = parsed.codes
    lines[#lines+1] = #codes > 0 and ("Evidence code %s: check that it appears in the member's screenshots."):format(table.concat(codes, ", "))
        or "No evidence code in this petition: screenshots cannot be tied to it."
    -- Witnesses.
    local needed, met = false, false
    local counts = witnessCounts(db, petitions)
    local seen = {}
    for _, item in ipairs(parsed.logs) do
        local answers = db.witness and db.witness[key(member) .. "|" .. item.id] or {}
        for _, name in ipairs(item.with) do
            if not ns.sameName(name, member) then
                needed = true
                local m, rkey = ns.rosterEntry(roster, name)
                local rank = m and m.rank
                local samePerson = ns.sameName(ns.mainOf(db, name), ns.mainOf(db, member))
                local confirmed = answers[name] == true or (rkey ~= nil and answers[rkey] == true)
                if confirmed and SENIOR[rank] and not samePerson then met = true end
                if not seen[key(name)] then
                    seen[key(name)] = true
                    local notes = {}
                    if samePerson then notes[#notes+1] = "the member's own alt" end
                    if CANDIDATE[rank] then notes[#notes+1] = "a fellow candidate (" .. rank .. ")" end
                    if not rank then notes[#notes+1] = "not a ranked guild member" end
                    local forMember = counts[key(name)] and counts[key(name)][key(member)] or 0
                    local back = counts[key(member)] and counts[key(member)][key(name)] or 0
                    if forMember >= 2 and back >= 2 then
                        notes[#notes+1] = ("they often witness for each other (%d and %d times)"):format(forMember, back)
                    end
                    local others = 0
                    for m, n in pairs(counts[key(name)] or {}) do if m ~= key(member) then others = others + n end end
                    if forMember >= 2 and others == 0 then notes[#notes+1] = "has only ever witnessed for this member" end
                    if #notes > 0 then lines[#lines+1] = "Witness " .. name .. ": " .. table.concat(notes, "; ") .. "." end
                end
            end
        end
    end
    -- Attendance.
    for _, id in ipairs(parsed.attIds) do
        local standing, independent = ns.attendanceStanding(db, id, member, roster)
        needed = true
        if independent then met = true end
        lines[#lines+1] = "Attendance " .. id .. ": " .. standing .. "."
    end
    if needed then
        lines[#lines+1] = met and "Witness rule met: a Knight or Inner Council member confirms it."
            or "Witness rule NOT met: this evidence names guildmates, so a Knight or Inner Council member must confirm it (a witness answer, or attendance they took) before it can be verified."
    end
    -- Bone Tree check: warn if an Elective Oath or final step was submitted while locked.
    local q = entry.questId and ns.catalog and ns.catalog[entry.questId]
    if q and (q.category == "Elective" or q.finalStep) and ns.treeEvidenceOpen and entry.draftId then
        local planEntry = db.received and db.received[entry.draftId]
        local okPl, draft = pcall(ns.decode, planEntry and planEntry.plan or "")
        if okPl and type(draft) == "table" then
            local ver, quests = {}, {}
            for _, list in ipairs({draft.mandatoryQuestIds, draft.electiveQuestIds}) do
                for _, qid in ipairs(type(list) == "table" and list or {}) do quests[#quests + 1] = qid end
            end
            for _, other in ipairs(petitions or {}) do
                if (other.status == "Verified" or other.credit) and ns.deedCounts and ns.deedCounts(other, member, entry.rank, entry.draftId, draft) then
                    ver[other.questId] = true
                end
            end
            local mandatory = draft.mandatoryPicks == true and draft.mandatoryQuestIds or nil
            local open, why = ns.treeEvidenceOpen(entry.questId, ver, mandatory, quests)
            if not open then lines[#lines+1] = "Bone Tree: " .. tostring(why or "this Oath's row is not open yet.") end
        end
    end
    return lines, needed, met
end

-- The sealed seat list ----------------------------------------------------------------------------------
-- Once Inner Council seals a list of who holds the seats, a guild rank named Officer or Arch Lich no longer
-- makes a seat by itself: the holder must also be on the list. The Guild Master always holds the Arch
-- Lich's seat, since no rank name can make someone Guild Master. Until a list is sealed, rank names decide.
function ns.buildSeatList(input)
    local officers = {}
    for _, n in ipairs(input.officers or {}) do officers[#officers+1] = ns.quote(n) end
    assert(input.archLich and input.archLich ~= "", "The seat list needs the Arch Lich")
    assert(#officers >= 2, "The seat list needs at least two Officers")
    assert((input.reference or "") ~= "", "Enter a Black Ledger reference")
    return "{" .. table.concat({'"schema":"udl.council-seats"', '"version":1', '"archLich":' .. ns.quote(input.archLich),
        '"officers":[' .. table.concat(officers, ",") .. "]", '"reference":' .. ns.quote(input.reference),
        '"by":' .. ns.quote(input.by), '"recordedAt":' .. ns.quote(ns.timestamp(input.clock))}, ",") .. "}"
end
-- Sealed among Inner Council, it applies at once. Each sealer's addon then announces it to the guild, and
-- members adopt it once the Arch Lich and two Officers have each announced the very same list.
ns.SEAT_VOTES_MAX = 40
function ns.receiveSeatList(db, json, record, sender, roster, sealed)
    if record.version ~= 1 or type(record.archLich) ~= "string" or type(record.officers) ~= "table"
        or type(record.recordedAt) ~= "string" then return nil, "invalid seat list" end
    if not sealed then
        local m, mKey = ns.rosterEntry(roster, sender)
        local seat = m and m.seat
        if seat ~= "Arch Lich" and seat ~= "Officer" then return nil, "sender is not the Arch Lich or an Officer" end
        if db.seatList and db.seatList.json == ns.minify(json) then return "council-seats", "older" end
        db.seatVotes = db.seatVotes or {}
        local now = time and time() or 0
        local rows = {}
        for vk, v in pairs(db.seatVotes) do
            if type(v) ~= "table" or (v.receivedAt and now - v.receivedAt > 30 * 86400) then
                db.seatVotes[vk] = nil
            else
                rows[#rows + 1] = {at = v.receivedAt or 0, key = vk, drop = function() db.seatVotes[vk] = nil end}
            end
        end
        ns.newestStay(rows, ns.SEAT_VOTES_MAX)
        local k = ns.fingerprint(ns.minify(json))
        local vote = db.seatVotes[k] or {json = ns.minify(json), sealers = {}, receivedAt = now}
        if vote.json ~= ns.minify(json) then return nil, "conflicting record" end
        vote.receivedAt = vote.receivedAt or now
        vote.sealers[mKey or tostring(sender)] = seat
        db.seatVotes[k] = vote
        if not ns.sealsComplete(vote, roster) then return "council-seats-vote", k end
        db.seatVotes[k] = nil
    end
    local old = db.seatList
    if type(old) == "table" and type(old.recordedAt) == "string" and old.recordedAt >= record.recordedAt then return "council-seats", "older" end
    local officers = {}
    for _, n in ipairs(record.officers) do if type(n) == "string" then officers[key(n)] = n end end
    db.seatList = {json = ns.minify(json), archLich = record.archLich, officers = officers, reference = record.reference,
        recordedAt = record.recordedAt}
    return "council-seats", record.recordedAt
end
-- The seats as the game shows them now, ready to propose as the list.
function ns.seatsFromRoster(roster)
    local arch, officers = nil, {}
    for name, m in pairs(roster) do
        local seat = m.seat or m.unlisted
        local shown = type(m.display) == "string" and m.display ~= "" and m.display or name
        if seat == "Arch Lich" and (not arch or m.gm) then arch = shown end
        if seat == "Officer" then officers[#officers+1] = shown end
    end
    table.sort(officers)
    return arch, officers
end
-- Apply the list to a roster read from the game. Also: two members sharing a name lose any seat and
-- Inner Council standing, since the game's sender name could be either of them.
function ns.applySeats(db, roster, duplicates)
    for name, m in pairs(roster) do
        if duplicates and (duplicates[key(name)] or (type(m.display) == "string" and duplicates[key(m.display)])) then
            m.duplicate = true
            if m.seat then m.unlisted, m.seat = m.seat, nil end
            if m.rank == "Inner Council" then m.rank = nil end
        end
    end
    if type(db.seatList) == "table" and type(db.seatList.archLich) == "string" and type(db.seatList.officers) == "table" then
        local _, archKey = ns.rosterEntry(roster, db.seatList.archLich)
        local listedOfficers = {}
        for k, officer in pairs(db.seatList.officers or {}) do
            local _, okKey = ns.rosterEntry(roster, type(officer) == "string" and officer or k)
            if okKey then listedOfficers[okKey] = true end
        end
        for name, m in pairs(roster) do
            if not m.duplicate and m.seat and not m.gm then
                local listed = (m.seat == "Arch Lich" and archKey == name)
                    or (m.seat == "Officer" and listedOfficers[name] == true)
                if not listed then
                    m.unlisted, m.seat = m.seat, nil
                    if m.rank == "Inner Council" then m.rank = nil end
                end
            end
        end
    end
    return roster
end
