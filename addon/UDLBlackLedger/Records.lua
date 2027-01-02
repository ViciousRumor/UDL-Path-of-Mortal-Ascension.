local _, ns = ...

-- Path records made and checked in game. They use the exact formats of the websites
-- (docs/data-exchange-standard.md), so a record made here is accepted there and the reverse.
-- Records that contain another record (a Mentor note or Council decision containing the Path)
-- embed the original JSON text unchanged, so every copy of a Path compares equal.

local MIN_ELECTIVE = {Initiate=30, Squire=80}
-- Every pick-15 Path needs the full Oath Favor (200 Initiate, 275 Squire), as the sites ask, whenever it was
-- drafted (owner, Decide row 154). Paths with the fixed Mandatory list keep 30 and 80.
function ns.oathFloor(rank, picks)
    if picks and ns.PICK_TARGETS and ns.PICK_TARGETS[rank] then return ns.PICK_TARGETS[rank].oath end
    return MIN_ELECTIVE[rank]
end
local OUTCOMES = {Approved=true, ["Revision required"]=true, Rejected=true}

local function trim(value)
    return (tostring(value or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function letters(value)
    local _, n = tostring(value or ""):gsub("[^\128-\191]", "")
    return n
end

local function nonempty(value, limit)
    return type(value) == "string" and #value <= limit and value:find("%S") ~= nil
end

local function nonemptyText(value, limit)
    return type(value) == "string" and letters(value) <= limit and #value <= limit * 4 and value:find("%S") ~= nil
end

-- The same roster names recur throughout a redraw. Bound this dictionary
-- even when many different names arrive from other members.
local folded, count = {}, 0
function ns.recordNameKey(name)
    local key = folded[name]
    if key then return key end
    if count >= 1024 then folded, count = {}, 0 end
    key = trim(name):lower()
    folded[name], count = key, count + 1
    return key
end

local activeAliasA, activeAliasB
local activeMeA, activeMeB
function ns.sameName(a, b)
    if type(a) ~= "string" or type(b) ~= "string" then return false end
    if a == b then return true end
    local ka, kb = ns.recordNameKey(a), ns.recordNameKey(b)
    if ka == kb then return true end
    if activeAliasA and ((ka == activeAliasA and kb == activeAliasB) or (ka == activeAliasB and kb == activeAliasA)) then
        return true
    end
    if activeMeA and ((ka == activeMeA and kb == activeMeB) or (ka == activeMeB and kb == activeMeA)) then
        return true
    end
    return false
end

local function senderAliasPair(roster, senderKey, senderMember, rawSender, me)
    if not senderKey then return nil, nil end
    local first = ns.characterName and ns.characterName(ns.shortName(senderKey))
    if first and first ~= senderKey and ns.rosterEntry and select(2, ns.rosterEntry(roster, first)) == senderKey then
        return ns.recordNameKey(senderKey), ns.recordNameKey(first)
    end
    if senderMember and type(senderMember.display) == "string" and senderMember.display ~= "" then
        local disp = ns.shortName and ns.shortName(senderMember.display) or senderMember.display
        if ns.recordNameKey(disp) ~= ns.recordNameKey(senderKey) then
            local dKey = ns.rosterEntry and select(2, ns.rosterEntry(roster, disp))
            if (dKey == senderKey and ns.rosterEntry and select(2, ns.rosterEntry(roster, senderKey)) == senderKey)
                or (senderMember.self == true and rawSender == me) then
                return ns.recordNameKey(senderKey), ns.recordNameKey(disp)
            end
        end
    end
    return nil, nil
end

local function meAliasPair(roster, me)
    if type(me) ~= "string" or me == "" then return nil, nil end
    local myMember, myKey
    if ns.selfEntry then
        myMember, myKey = ns.selfEntry(roster, me)
    elseif ns.rosterEntry then
        myMember, myKey = ns.rosterEntry(roster, me)
    elseif roster and roster[me] then
        myMember, myKey = roster[me], me
    end
    if not myMember then return nil, nil end
    local myDisp = type(myMember.display) == "string" and myMember.display ~= ""
        and (ns.shortName and ns.shortName(myMember.display) or myMember.display) or myKey
    local mk = ns.recordNameKey(me)
    local other = (myDisp and myDisp ~= "" and ns.recordNameKey(myDisp) ~= mk) and myDisp
        or (myKey and myKey ~= "" and ns.recordNameKey(myKey) ~= mk) and myKey or nil
    if other then return mk, ns.recordNameKey(other) end
    return nil, nil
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

-- 0.203.0: a yes explains itself. Anything else tells the member what to change.
function ns.notesFor(notes, outcome)
    if tostring(notes or ""):find("%S") then return notes end
    return (outcome == "Approved" or outcome == "Verified") and outcome .. "." or ""
end

-- A display date only. Keep the source text or time for comparisons, editing and delivery.
local SHORT_MONTHS = {"Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"}
function ns.displayDate(value, withTime, utc, clock)
    clock = clock or date
    local zone, y, m, d, hm = utc and "!" or ""
    if type(value) == "number" then
        if value ~= value or value < 86400 then return "" end
        local ok, t = pcall(clock, zone .. "*t", value)
        if not ok or type(t) ~= "table" then return "" end
        y, m, d = t.year, t.month, t.day
        if withTime then hm = ("%02d:%02d"):format(t.hour, t.min) end
    elseif type(value) == "table" then
        m, d = value.month, value.day   -- birthdays carry no year
    else
        local raw = tostring(value or "")
        y, m, d = raw:match("^(%d%d%d%d)%-(%d%d)%-(%d%d)")
        y, m, d = tonumber(y), tonumber(m), tonumber(d)
        if withTime then hm = raw:match("^%d%d%d%d%-%d%d%-%d%d[ T](%d%d:%d%d)") end
    end
    if not SHORT_MONTHS[m] or not d or d < 1 or d > 31 then return tostring(value or "") end
    local text = d .. " " .. SHORT_MONTHS[m]
    if y and y ~= tonumber(clock(zone .. "%Y", time())) then text = text .. " " .. y end
    return hm and (text .. " " .. hm) or text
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
-- Mandatory: the handbook's fixed Mandatory quests, which Paths drafted before the Mandatory pool hold.
-- The pool's quests and the last step come from ns.pickable and ns.finalStep (Tree.lua).
-- Other kinds: what is offered. Quests the owner retired are not.
-- 0.135.0 (speed budget): each list is made once and kept. The lists are shared, so callers only read them.
ns.questLists = {}
function ns.questsChanged() ns.questLists = {} end   -- after the catalog itself changes (the tests do)

function ns.questsFor(rank, category)
    local key = tostring(rank) .. ":" .. tostring(category)
    local ids = ns.questLists[key]
    if ids then return ids end
    ids = {}
    ns.questLists[key] = ids
    for id, quest in pairs(ns.catalog) do
        if quest.rank == rank and quest.category == category then
            if category == "Mandatory" then
                if not quest.pool and not quest.finalStep then ids[#ids+1] = id end
            elseif not quest.retired then
                ids[#ids+1] = id
            end
        end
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
    if draft.rank == "Squire" then
        assert(nonempty(draft.mentor, 100), "Choose your Knight Mentor first. A Squire's Path names one")
        assert(not ns.sameName(draft.mentor, draft.character), "You cannot be your own Knight Mentor")
    end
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
    local mandatoryCount = ids(draft.mandatoryQuestIds, "Mandatory")
    if draft.mandatoryPicks == true then
        -- The Mandatory pool: 15 picks that keep the rules, and the last step.
        local last, picked = ns.finalStep(draft.rank), {}
        for _, id in ipairs(draft.mandatoryQuestIds) do if id ~= last then picked[id] = true end end
        if last then assert(seen[last], ns.catalog[last].name .. " must be on every " .. draft.rank .. " Path") end
        local ok, why = ns.picksValid(draft.rank, picked)
        assert(ok, why)
    else
        assert(draft.mandatoryPicks == nil, "Invalid Mandatory picks")
        assert(mandatoryCount == #ns.questsFor(draft.rank, "Mandatory"), "Every mandatory quest must be on the Path")
        for _, id in ipairs(draft.mandatoryQuestIds) do
            assert(not ns.catalog[id].pool and not ns.catalog[id].finalStep, "Every mandatory quest must be on the Path")
        end
    end
    ids(draft.electiveQuestIds, "Elective")
    if draft.mandatoryPicks == true then
        local chosen = {}
        for _, id in ipairs(draft.electiveQuestIds) do
            assert(not ns.catalog[id].retired, "A Sworn Oath on this Path is no longer offered")
            chosen[id] = true
        end
        if ns.treeValid then assert(ns.treeValid(draft.rank, chosen), "Sworn Oaths must follow the Bone Tree") end
    end
    local favor = 0
    for _, id in ipairs(draft.electiveQuestIds) do favor = favor + ns.catalog[id].favor end
    assert(favor == draft.plannedElectiveFavor and favor >= ns.oathFloor(draft.rank, draft.mandatoryPicks == true),
        "Oath Favor does not match or is too low")
    if type(draft.proposedEpicQuestId) == "string" then
        local epic = ns.catalog[draft.proposedEpicQuestId]
        assert(draft.rank == "Squire" and epic and epic.category == "Epic", "Invalid Epic Quest")
    end
    local approvals = draft.requiredApprovals
    assert(type(approvals) == "table" and approvals[#approvals] == "Inner Council", "Inner Council must approve the Path")
    return draft
end

-- A new Path draft from choices made in game.
function ns.idSlug(text, lower)
    local s = tostring(text or "")
    local slug = (lower and s:lower() or s):gsub("[^%w]", "")
    if slug ~= "" and not s:find("[\128-\255]") then return slug end
    local h = 5381
    for i = 1, #s do h = (h * 33 + s:byte(i)) % 4294967296 end
    return slug .. ("u%08x"):format(h)
end

function ns.buildPlan(input)
    local rank = input.rank
    assert(MIN_ELECTIVE[rank], "Only Initiates and Squires plan a Path")
    local electives = {}
    for _, id in ipairs(input.electives or {}) do electives[#electives+1] = id end
    table.sort(electives)
    local favor = 0
    for _, id in ipairs(electives) do
        local quest = ns.catalog[id]
        assert(quest and quest.rank == rank and quest.category == "Elective", "Add Sworn Oaths from your rank")
        favor = favor + quest.favor
    end
    -- The Bone Tree: a Path may not skip a row of Oaths.
    if ns.treeValid then
        local set = {}
        for _, id in ipairs(electives) do set[id] = true end
        local ok, bad = ns.treeValid(rank, set)
        if not ok then
            local q = ns.catalog[bad]
            if ns.treeChainOk then
                local linked, prev = ns.treeChainOk(bad, set)
                if not linked then
                    error(("Add %s first. %s follows it."):format(tostring(prev and prev.name or q.after), q.name), 0)
                end
            end
            error(("%s sits in the %d Favor row of %s, which is not open yet. Add Oaths below it first."):format(
                q.name, q.favor, ns.TREE_BRANCHES[ns.branchOf(q.activity)].name), 0)
        end
    end
    if favor < ns.oathFloor(rank, true) then
        error(("Your Path needs %d Oath Favor (now %d). Add more Sworn Oaths."):format(
            ns.pathTarget(rank, true).oathFavor, ns.plannedOathFavor(rank, favor, true)), 0)
    end
    -- The Mandatory pool: the member's 15 picks, then the last step.
    local picked, mandatory = {}, {}
    for _, id in ipairs(input.picks or {}) do picked[id] = true end
    local ok, why = ns.picksValid(rank, picked)
    if not ok then error(why, 0) end
    for id in pairs(picked) do mandatory[#mandatory+1] = id end
    table.sort(mandatory)
    local last = ns.finalStep(rank)
    if last then mandatory[#mandatory+1] = last end
    local mentor = trim(input.mentor)
    if rank == "Squire" then
        assert(mentor ~= "", "Enter your assigned Knight Mentor")
        -- The Epic Quest is optional here: a proposal the Mentor confirms or changes later.
        assert(input.epic == nil or (ns.catalog[input.epic] and ns.catalog[input.epic].category == "Epic"),
            "Choose a valid Epic Quest, or none")
    end
    local now = input.now or time()
    local id = ("bl-%d-%s"):format(now, ns.idSlug(input.character))
    local json = "{" .. table.concat({
        '"schema":"udl.ascension-plan"', '"version":1',
        '"draftId":' .. ns.quote(id),
        '"createdAt":' .. ns.quote(ns.timestamp(now)),
        '"previousDraftId":' .. (input.previousDraftId and ns.quote(input.previousDraftId) or "null"),
        '"proposedOrder":null',
        '"proposedEpicQuestId":' .. (rank == "Squire" and input.epic and ns.quote(input.epic) or "null"),
        '"character":' .. ns.quote(input.character),
        '"rank":' .. ns.quote(rank),
        '"mentor":' .. (rank == "Squire" and ns.quote(mentor) or "null"),
        '"mandatoryPicks":true',
        '"mandatoryQuestIds":' .. list(mandatory),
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
    assert(text ~= "" and letters(text) <= 4000 and #text <= 16000, "Write a note for Inner Council (up to 4,000 characters)")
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
    local reference, notes, reviewer = trim(input.reference), trim(ns.notesFor(input.notes, input.outcome)), trim(input.reviewer)
    assert(reference ~= "" and letters(reference) <= 4000 and #reference <= 16000, "Enter the Black Ledger reference")
    assert(notes ~= "" and letters(notes) <= 4000 and #notes <= 16000, "Write what must change, so the member knows")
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

-- Deeds -----------------------------------------------------------------------------------------
local JUDGMENTS = {Verified=true, ["Revision required"]=true, Rejected=true}
-- Oath Favor is all Favor from the Path's quests, mandatory quests and Sworn Oaths alike.
-- The Squire's Epic Quest adds its own 100.
ns.PATH_TARGETS = {Initiate = {mandatory = 150, oath = 30, oathFavor = 180, epic = 0, total = 180},
    Squire = {mandatory = 320, oath = 80, oathFavor = 400, epic = 100, total = 500}}

-- With the Mandatory pool, 15 picks at 10 (Initiate) or 15 (Squire) Favor each: a Squire Path totals 600.
-- Owner decision, December 16, 2026: more Favor from Sworn Oaths so members reach deeper rows of the tree.
-- Owner decision, December 17, 2026: Initiate 150 from picks + 200 from Oaths = 350.
-- Squire 225 from picks + 275 from Oaths = 500, and 600 with the Epic Quest.
ns.PICK_TARGETS = {Initiate = {mandatory = 150, oath = 200, oathFavor = 350, epic = 0, total = 350},
    Squire = {mandatory = 225, oath = 275, oathFavor = 500, epic = 100, total = 600}}
-- The targets of a Path planned with picks, or of an older Path with the fixed Mandatory quests.
function ns.pathTarget(rank, picks)
    return (picks and ns.PICK_TARGETS or ns.PATH_TARGETS)[rank]
end

-- Oath Favor a Path plans: its mandatory quests plus the Sworn Oaths chosen.
-- picks: planned with the Mandatory pool, where every pick is worth the same.
function ns.plannedOathFavor(rank, electiveFavor, picks)
    local favor = electiveFavor or 0
    if picks then return favor + ns.PICK_TARGETS[rank].mandatory end
    for _, id in ipairs(ns.questsFor(rank, "Mandatory")) do favor = favor + ns.catalog[id].favor end
    return favor
end

-- 0.228.0: true when the decision kept here is newer than this one, so one that arrives late never replaces it.
local function keptIsNewer(keptJson, record, roster)
    if type(keptJson) ~= "string" then return false end
    local ok, kept = pcall(ns.decode, keptJson)
    local a = ok and type(kept) == "table" and type(kept.review) == "table" and kept.review.recordedAt
    local b = type(record.review) == "table" and record.review.recordedAt
    if not (type(a) == "string" and type(b) == "string" and a > b) then return false end
    if ns.needsSeals and ns.needsSeals(record) and not ns.needsSeals(kept)
        and not (roster and ns.archLich and ns.archLich(roster, kept.review.reviewer)) then
        return false
    end
    return true
end

ns.keptIsNewer = keptIsNewer

-- 0.254.0 (owner, Decide 194): what three seals approved, the Arch Lich alone undoes. An Officer's later
-- Revision required or Rejected is refused. Favor that is authorized stands. kept: the status held here.
ns.UNDO_ARCH = "three seals approved this. Only the Arch Lich can undo it"
ns.UNDO_FAVOR = "its Favor is authorized, and that stands"
function ns.isUndo(kept, status)
    return (kept == "Approved" or kept == "Verified") and status ~= "Approved" and status ~= "Verified"
end
function ns.archLich(roster, name)
    local m = ns.rosterEntry and ns.rosterEntry(roster, name) or (roster and roster[name])
    return m and m.rank == "Inner Council" and m.seat == "Arch Lich" or false
end
-- A Favor credit does not land on a deed that was sent back or rejected, such as one the Arch Lich took back meanwhile.
function ns.takenBack(status) return status == "Rejected" or status == "Revision required" end
function ns.undoRefused(kept, record, sender, roster, credited)
    if not ns.isUndo(kept, record.status) then return nil end
    if credited then return ns.UNDO_FAVOR end
    if not ns.archLich(roster, sender) then return ns.UNDO_ARCH end
end

local function petitionKey(p)
    local who = trim(ns.shortName and ns.shortName(p.character) or tostring(p.character or ""):gsub("%-.*$", "")):lower()
    return who .. "|" .. tostring(p.rank) .. "|" .. tostring(p.draftId) .. "|" .. tostring(p.questId)
end
ns.petitionKey = petitionKey

-- 0.254.0 (owner, Decide 203): Inner Council counts a member's deed for the newest approved Path of a rank, and one
-- from an earlier Path of that rank where the newest holds the quest too. plan: the newest Path's decoded draft.
function ns.deedCounts(entry, character, rank, draftId, plan, since)
    if not (draftId and ns.sameName(entry.character, character)) then return false end
    if entry.draftId == draftId then return true end
    if entry.rank ~= rank or type(plan) ~= "table" then return false end
    if type(since) == "string" and since ~= "" then
        local at
        if type(entry.judgment) == "string" then
            local okJ, j = pcall(ns.decode, entry.judgment)
            if okJ and type(j) == "table" and type(j.review) == "table" and type(j.review.recordedAt) == "string" then at = j.review.recordedAt end
        end
        if not at and type(entry.receivedAt) == "number" then at = ns.timestamp(entry.receivedAt) end
        if at and at < since then return false end
    end
    for _, list in ipairs({plan.mandatoryQuestIds, plan.electiveQuestIds}) do
        for _, id in ipairs(type(list) == "table" and list or {}) do if id == entry.questId then return true end end
    end
    return false
end

-- Checks the shape of a deed petition. Returns it decoded.
function ns.checkPetition(p)
    assert(type(p) == "table" and p.schema == "udl.deed-petition" and p.version == 1 and p.status == "Submitted"
        and p.authority == "Unverified manual record", "Not a deed petition")
    assert(nonempty(p.character, 200) and (p.rank == "Initiate" or p.rank == "Squire") and nonempty(p.draftId, 200),
        "Petition is missing its character, rank or Path")
    local quest = ns.catalog[p.questId]
    assert(quest and quest.rank == p.rank and (quest.category == "Mandatory" or quest.category == "Elective"),
        "Petition names an unknown quest")
    assert(nonempty(p.evidence, 12000), "Petition has no evidence")
    return p
end

-- Inner Council's judgment of a deed, in the websites' format (field order of "review" matters to them).
function ns.buildJudgment(petitionJson, input)
    local p = ns.checkPetition(ns.decode(petitionJson))
    assert(JUDGMENTS[input.outcome], "Choose a judgment")
    local reference, notes, reviewer = trim(input.reference), trim(ns.notesFor(input.notes, input.outcome)), trim(input.reviewer)
    assert(reference ~= "" and letters(reference) <= 4000 and #reference <= 16000, "Enter the Black Ledger reference")
    assert(notes ~= "" and letters(notes) <= 4000 and #notes <= 16000, "Write what must change, so the member knows")
    assert(reviewer ~= "", "Reviewer name missing")
    local favor = input.outcome == "Verified" and ns.questFavor(p.questId, input.picks) or 0
    return "{" .. table.concat({
        '"schema":"udl.deed-review"', '"version":1',
        '"petition":' .. ns.minify(petitionJson),
        '"status":' .. ns.quote(input.outcome),
        '"review":{"role":"Inner Council","reviewer":' .. ns.quote(reviewer) .. ',"reference":' .. ns.quote(reference)
            .. ',"notes":' .. ns.quote(notes) .. ',"recordedAt":' .. ns.quote(ns.timestamp(input.now)) .. "}",
        '"favorProposed":' .. favor,
        '"authority":"Unverified manual record"',
        '"favorAwarded":false',
    }, ",") .. "}"
end

-- Inner Council's authorization of the Favor for a verified deed.
function ns.buildCredit(judgmentJson, input)
    local deed = ns.decode(judgmentJson)
    assert(deed.schema == "udl.deed-review" and deed.status == "Verified" and deed.favorAwarded == false,
        "Only a verified deed can be credited")
    local p = ns.checkPetition(deed.petition)
    local quest = ns.catalog[p.questId]
    local reference, reviewer = trim(input.reference), trim(input.reviewer)
    assert(reference ~= "" and letters(reference) <= 4000 and #reference <= 16000, "Enter the Black Ledger reference for the Favor")
    assert(reviewer ~= "", "Reviewer name missing")
    return "{" .. table.concat({
        '"schema":"udl.favor-credit"', '"version":1',
        '"character":' .. ns.quote(p.character), '"rank":' .. ns.quote(p.rank),
        '"draftId":' .. ns.quote(p.draftId), '"questId":' .. ns.quote(p.questId),
        '"category":' .. ns.quote(quest.category), '"favor":' .. ns.questFavor(p.questId, input.picks),
        '"deedReference":' .. ns.quote(deed.review.reference),
        '"authorization":{"role":"Inner Council","reviewer":' .. ns.quote(reviewer) .. ',"reference":' .. ns.quote(reference)
            .. ',"recordedAt":' .. ns.quote(ns.timestamp(input.now)) .. "}",
        '"authority":"Unverified manual record"',
    }, ",") .. "}"
end

-- The member's Favor against the Path targets: only Favor Inner Council authorized counts.
function ns.favorSummary(db)
    local path = db.path
    if not path then return nil end
    local target = ns.pathTarget(path.rank, path.picks)
    if not target then return nil end
    local s = {rank = path.rank, target = target, mandatory = 0, oath = 0, mandatoryCount = 0, oathCount = 0,
        mandatoryVerified = 0, oathVerified = 0}
    for _, id in ipairs(type(path.quests) == "table" and path.quests or {}) do
        local quest = ns.catalog[id]
        if quest then
            local mandatory = quest.category == "Mandatory"
            if mandatory then s.mandatoryCount = s.mandatoryCount + 1 else s.oathCount = s.oathCount + 1 end
            local judgment = db.judgments and db.judgments[id]
            local credit = db.credits and db.credits[id]
            if (judgment and judgment.status == "Verified") or credit then
                if mandatory then s.mandatoryVerified = s.mandatoryVerified + 1 else s.oathVerified = s.oathVerified + 1 end
            end
            if credit then
                local favor = ns.questFavor(id, path.picks)
                if mandatory then s.mandatory = s.mandatory + favor else s.oath = s.oath + favor end
            end
        end
    end
    s.oathFavor = s.mandatory + s.oath
    -- Path progress caps each part separately. Keep the full Oath Favor for the ledger and readiness.
    s.epic = db.epicCredit and target.epic or 0
    s.total = math.min(s.mandatory, target.mandatory) + math.min(s.oath, target.oath) + s.epic
    return s
end

-- Keep this Inner Council member's own Path decision, so later deed petitions check against it.
function ns.recordDecision(db, json)
    local record = ns.decode(json)
    local key = record.draft.draftId
    db.received = db.received or {}
    local entry = db.received[key] or {plan = ns.jsonPart(ns.minify(json), "draft"), character = record.draft.character,
        rank = record.draft.rank, receivedAt = time(), asCouncil = true}
    if ns.isUndo(entry.status, record.status) then
        entry.undone = true
    elseif record.status == "Approved" then
        entry.undone = nil
    end
    entry.decision, entry.status = ns.minify(json), record.status
    db.received[key] = entry
    return entry
end

-- Who a record goes to: Inner Council, plus the assigned Mentor for a Squire Path.
function ns.recipientsFor(record, roster)
    local names = {}
    for name, member in pairs(roster) do
        if member.rank == "Inner Council" then names[name] = true end
    end
    if record.schema == "udl.deed-petition" then
        -- Knights examine deed evidence and recommend; Inner Council judges.
        for name, member in pairs(roster) do
            if member.rank == "Knight" then names[name] = true end
        end
    end
    if record.schema == "udl.ascension-plan" and record.rank == "Squire" and record.mentor then
        for name in pairs(roster) do
            if ns.sameName(name, record.mentor) then names[name] = true end
        end
    end
    return names
end

-- 0.228.0: words in a record are words. One wrong kind of value in a kept record could stop a screen from opening for
-- everyone who heard it, so it is refused at the door.
ns.TEXT_KEYS = {"enemy", "zone", "role", "by", "place", "boss", "name", "kind", "title", "text", "why", "class", "character", "schema"}
ns.NAME_KEYS = {"member", "leader", "mentor", "killer", "author", "reviewer", "hunter", "placer", "knight", "approver"}
ns.WORD_KEYS = {"member", "reference", "leader", "mentor", "proof", "report", "killer", "question", "nearby", "tags", "fighting", "placedOn", "log"}
function ns.recordTyped(record)
    for _, key in ipairs(ns.TEXT_KEYS) do
        local v = record[key]
        if v ~= nil and type(v) ~= "string" then return false end
        -- 0.252.0: a name or a place is short.
        if v and #v > ns.WORD_MOST and not ns.LONG_KEYS[key] then return false end
    end
    -- 0.252.0: these are words or nothing. Nothing sent counts as left out.
    for _, key in ipairs(ns.WORD_KEYS) do
        local v = record[key]
        if type(v) == "table" and next(v) == nil then record[key] = nil elseif v ~= nil and type(v) ~= "string" then return false end
    end
    -- A member's name is short wherever a record holds one.
    for _, key in ipairs(ns.NAME_KEYS) do
        local v = record[key]
        if type(v) == "string" and #v > ns.WORD_MOST then return false end
    end
    -- 0.252.0: an id is text or a number, never a list. Nothing sent decodes to an empty list and stays allowed.
    for key, v in pairs(record) do
        if type(key) == "string" and (key == "id" or key:find("%lId$")) and (type(v) == "table" and next(v) ~= nil or type(v) == "string" and #v > ns.WORD_MOST) then return false end
    end
    return true
end
-- 0.252.0: "nan", "inf" and "1e999" sent as text turn into numbers that cannot be compared, shown or saved. No record holds
-- one at any depth. Written words and a member's own name may read so, and an id such as 5e999 is only an id.
ns.WORD_MOST = 200
-- 0.252.0: the parts of an official record are records too.
ns.PART_KEYS = {"review", "authorization", "petition", "packet", "customization", "assignment", "draft"}
function ns.recordParts(record)
    for _, key in ipairs(ns.PART_KEYS) do
        local v = record[key]
        if v ~= nil and (type(v) ~= "table" or not ns.recordTyped(v) or not ns.recordParts(v)) then return false end
    end
    if record.schema == "udl.ascension-mentor-note" or type(record.note) == "table" then
        local v = record.note
        if v ~= nil and (type(v) ~= "table" or not ns.recordTyped(v) or not ns.recordParts(v)) then return false end
    end
    return true
end
ns.LONG_KEYS = {text = true, why = true, title = true}
ns.FREE_KEYS = {note = true, notes = true, reason = true, question = true, report = true, proof = true, target = true, guild = true, tip = true, detail = true}
for _, key in ipairs(ns.TEXT_KEYS) do ns.FREE_KEYS[key] = true end
-- A list of who was there, and a raid's records, also name guests, who are on no roster: one called Nan would stop the
-- loot book for everyone.
ns.GUEST_KEYS = {to = true, pick = true}
function ns.recordFinite(record, roster, raid, list)
    raid = raid or type(record.schema) == "string" and record.schema:find("^udl%.raid%-") ~= nil
    for key, v in pairs(record) do
        if type(v) == "table" then
            if not ns.recordFinite(v, roster, raid, key == "who") then return false end
        elseif type(v) == "string" and not ns.FREE_KEYS[key] and not (list or raid and ns.GUEST_KEYS[key]) then
            local n = tonumber(v)
            -- Some clients do not parse these words as numbers.
            local word = not n and v:match("^%s*[+-]?(%a+)%s*$")
            word = word and word:lower()
            if (n and n - n ~= 0 or word == "nan" or word == "inf" or word == "infinity") and not (roster and roster[v])
                and not (v:find("%d") and type(key) == "string" and (key == "id" or key == "pid" or key:find("%lId$"))) then return false end
        end
    end
    return true
end
-- Decide whether to keep a record another character sent. The game confirms the sender's name;
-- the guild roster gives the sender's rank. A record is kept only when its author is the sender
-- and it is meant for this character. Returns kind, key on success, or nil and the reason.
-- 0.202.0: when a record was made cannot be a day ahead of the clock. For most guild settings the newest record wins, so
-- one member's wrong PC clock would otherwise lock that setting for everyone until the date came.
ns.DATE_AHEAD = 86400
ns.CLOCK_OFF = 3600   -- seconds a PC's clock may differ from the game's before its member is told
ns.MADE_KEYS = {at = true, t = true, sent = true, since = true, changed = true, claimed = true, added = true, stamp = true}
function ns.recordDated(record, now)
    local limit = now + ns.DATE_AHEAD
    local iso = ns.timestamp(limit)
    -- A decision's own date decides which one is kept, so it cannot lie ahead either.
    local part = record.review
    if type(part) == "table" and part.recordedAt ~= nil then
        if type(part.recordedAt) ~= "string" or not part.recordedAt:find("^%d%d%d%d%-%d%d%-%d%dT%d%d:%d%d:%d%d") or part.recordedAt > iso then return false end
    end
    part = record.authorization
    if type(part) == "table" and part.recordedAt ~= nil then
        if type(part.recordedAt) ~= "string" or not part.recordedAt:find("^%d%d%d%d%-%d%d%-%d%dT%d%d:%d%d:%d%d") or part.recordedAt > iso then return false end
    end
    for key, v in pairs(record) do
        if type(key) == "string" and (ns.MADE_KEYS[key] or key:find("%l+At$") or key == "bossTimes") then
            -- 0.228.0: a number written as text is checked as a number, and a date key ending in At holds a date or nothing.
            -- 0.252.0: and kept as a number. Two dates of one kind can then always be compared.
            local cap = key == "at" and record.schema == "udl.warcamp" and record.kind == "plan"
                and now + (ns.CAMP_AHEAD or 7 * 86400) or limit
            if (key == "bossAt" or key == "bossTimes") and type(v) == "table" then
                for _, bt in pairs(v) do
                    local bn = tonumber(bt)
                    if not (bn and bn == bn and bn >= 0 and bn <= limit) then return false end
                end
            elseif key ~= "bossTimes" then
                if type(v) == "string" and tonumber(v) then v = tonumber(v); record[key] = v end
                if type(v) == "number" and (v ~= v or v < 0 or v > cap) then return false end
                if type(v) == "string" then
                    if v:find("^%d%d%d%d%-%d%d%-%d%dT") then
                        if v > iso then return false end
                    elseif key:find("%l+At$") and key ~= "startsAt" and key ~= "endsAt" and v ~= "" then return false end
                elseif type(v) ~= "number" and (key == "at" or key:find("%l+At$")) then return false end
            end
        end
    end
    return true
end

-- What one member may leave waiting for Inner Council, far above what a member does. Nothing with a decision ever goes.
ns.PATHS_MOST, ns.PETITIONS_MOST = 40, 300
ns.WITNESS_MOST = 300
function ns.keepOpen(book, who, when, most)
    local rows = {}
    for key, e in pairs(book) do
        if type(e) == "table" and not e.status and not e.decision and not e.judgment and not e.sent and ns.sameName(e.character or "", who) then
            rows[#rows+1] = {at = tostring(e[when] or ""), key = tostring(key), drop = function() book[key] = nil end}
        end
    end
    ns.newestStay(rows, most)
end

ns.WAITING_NOTE_DAYS = 14
ns.WAITING_NOTE_MOST = 40
ns.WAITING_NOTE_PER_SENDER = 5
ns.WAITING_NOTE_MAX_BYTES = 16000

local function pruneWaitingNotes(db, now)
    local wait = type(db.waitingNotes) == "table" and db.waitingNotes or nil
    if not wait then return nil end
    local cutoff = now - ns.WAITING_NOTE_DAYS * 86400
    for k, w in pairs(wait) do
        if type(w) ~= "table" or type(w.draftId) ~= "string" or type(w.json) ~= "string" or type(w.sender) ~= "string"
            or type(w.at) ~= "number" or w.at < cutoff or w.at > now + 600 or #w.json > ns.WAITING_NOTE_MAX_BYTES then
            wait[k] = nil
        end
    end
    return wait
end

local function queueWaitingNote(db, draftId, sender, minified, now)
    if #minified > ns.WAITING_NOTE_MAX_BYTES then return nil, "note is too large" end
    db.waitingNotes = type(db.waitingNotes) == "table" and db.waitingNotes or {}
    local wait = pruneWaitingNotes(db, now)
    local lowSender = tostring(sender):lower()
    local wkey = tostring(draftId) .. "|" .. lowSender
    local mine, total = {}, 0
    for k, w in pairs(wait) do
        total = total + 1
        if k ~= wkey and tostring(w.sender):lower() == lowSender then
            mine[#mine + 1] = {k = k, at = w.at}
        end
    end
    if not wait[wkey] then
        if #mine >= ns.WAITING_NOTE_PER_SENDER then
            table.sort(mine, function(a, b) if a.at ~= b.at then return a.at < b.at end return a.k < b.k end)
            for i = 1, #mine - ns.WAITING_NOTE_PER_SENDER + 1 do
                wait[mine[i].k] = nil
                total = total - 1
            end
        end
        if total >= ns.WAITING_NOTE_MOST then return nil, "too many waiting notes" end
    end
    wait[wkey] = {draftId = draftId, sender = sender, json = minified, at = now}
    return "note-waiting", draftId
end

local function samePlanMember(roster, a, b)
    if ns.sameName(a, b) then return true end
    if roster and ns.rosterEntry then
        local _, ka = ns.rosterEntry(roster, a)
        local _, kb = ns.rosterEntry(roster, b)
        if ka and kb and ka == kb then return true end
    end
    return false
end

local function applyWaitingNotes(db, key, held, roster, now, me)
    local wait = pruneWaitingNotes(db, now)
    if not (wait and next(wait) and held and held.plan) then return end
    local list = {}
    for wkey, w in pairs(wait) do
        if w.draftId == key then
            list[#list + 1] = {wkey = wkey, w = w}
            wait[wkey] = nil
        end
    end
    if #list == 0 then return end
    table.sort(list, function(a, b) if a.w.at ~= b.w.at then return a.w.at < b.w.at end return a.wkey < b.wkey end)
    local okPlan, plan = pcall(ns.decode, held.plan)
    if not (okPlan and type(plan) == "table" and plan.rank == "Squire" and plan.mentor) then return end
    local prevMeA, prevMeB = activeMeA, activeMeB
    if not activeMeA and me then
        activeMeA, activeMeB = meAliasPair(roster, me)
    end
    for _, item in ipairs(list) do
        local w = item.w
        local m, wKey, wAmbig
        if ns.rosterEntry then
            m, wKey, wAmbig = ns.rosterEntry(roster, w.sender)
            if not m and not wAmbig and me and w.sender == me and ns.selfEntry then
                m, wKey, wAmbig = ns.selfEntry(roster, me)
            end
        elseif roster and roster[w.sender] then
            m, wKey = roster[w.sender], w.sender
        end
        local sRank = m and m.rank
        if sRank == "Knight" or sRank == "Inner Council" then
            local okRec, wRec = pcall(ns.decode, w.json)
            if okRec and type(wRec) == "table" and wRec.schema == "udl.ascension-mentor-note"
                and ns.recordTyped(wRec) and ns.recordParts(wRec) and ns.recordDated(wRec, now) then
                local wDraft = wRec.draft
                if type(wDraft) == "table" and pcall(ns.checkPlan, wDraft)
                    and wDraft.draftId == key and wDraft.rank == "Squire"
                    and type(wRec.note) == "table" and type(wRec.note.text) == "string" then
                    local nt = trim(wRec.note.text)
                    if nt ~= "" and letters(nt) <= 4000 and #nt <= 16000 then
                        local wSender = wKey or w.sender
                        local prevA, prevB = activeAliasA, activeAliasB
                        activeAliasA, activeAliasB = senderAliasPair(roster, wSender, m, w.sender, me)
                        local okMatch = ns.sameName(wRec.note.mentor, wSender) and ns.sameName(wDraft.mentor, wSender)
                            and samePlanMember(roster, plan.character, wDraft.character) and ns.sameName(plan.mentor, wSender)
                        activeAliasA, activeAliasB = prevA, prevB
                        if okMatch then
                            held.note, held.asCouncil = w.json, true
                        end
                    end
                end
            end
        end
    end
    activeMeA, activeMeB = prevMeA, prevMeB
end

local function receiveBody(db, json, record, sender, me, roster, sealed, senderMember)
    if record.schema == "udl.council-seal" then return ns.receiveSeal(db, record, sender, me, roster) end
    if record.schema == "udl.seal-withdraw" then return ns.receiveWithdraw(db, record, sender, me, roster) end
    if record.schema == "udl.recruitment-lines" then return ns.receiveRecruitmentLines(db, json, record, sender, me, roster, sealed) end
    if record.schema == "udl.council-seats" then return ns.receiveSeatList(db, json, record, sender, roster, sealed) end
    if ns.PEOPLE_SEALED and ns.PEOPLE_SEALED[record.schema] then return ns.receivePeopleRecord(db, json, record, sender, me, roster, sealed) end
    if ns.WAR_SCHEMAS and ns.WAR_SCHEMAS[record.schema] then return ns.receiveWarRecord(db, json, record, sender, me, roster, sealed) end
    if record.schema == "udl.war-tag" then return ns.receiveWarTag(db, record, sender, roster, time()) end
    if record.schema == "udl.bl-seen" then return ns.receiveBlacklistSeen(db, record, sender, roster, time()) end
    if record.schema == "udl.grounds-pick" then return ns.receiveGroundsPick(db, record, sender, roster, GetServerTime and GetServerTime() or time()) end
    if record.schema == "udl.presence" then return ns.receivePresence(db, record, sender, roster, GetServerTime and GetServerTime() or time()) end
    if record.schema == "udl.title" then return ns.receiveTitle(db, record, sender, roster) end
    if record.schema == "udl.season-set" then return ns.receiveSeasonSet(db, record, sender, roster, GetServerTime and GetServerTime() or time()) end
    if record.schema == "udl.avenged" then return ns.receiveAvenged(db, record, sender, me, roster, GetServerTime and GetServerTime() or time()) end
    if record.schema == "udl.review-ask" or record.schema == "udl.review-answer" then return ns.receiveReview(db, record, sender, me, roster) end
    if record.schema == "udl.tip" or record.schema == "udl.tip-mark" then return ns.receiveTip(db, record, sender, roster, time()) end
    if record.schema == "udl.warband" or record.schema == "udl.warband-move" then return ns.receiveWarband(db, record, sender, roster, time()) end
    if record.schema == "udl.duel-ask" then return ns.receiveDuelAsk(db, record, sender, roster, time()) end
    if record.schema == "udl.tourney-copy" then return ns.takeTourneyCopy(db, record, sender, roster, time(), me) end
    if record.schema == "udl.tourney-state" then return ns.receiveTourneyState(db, record, sender, roster, time(), me) end
    if record.schema == "udl.tourney" or record.schema == "udl.tourney-move" then return ns.receiveTourney(db, record, sender, roster, time()) end
    if record.schema == "udl.hunted-ask" or record.schema == "udl.hunted-ladder" then return ns.receiveHunted(db, record, sender, me, roster, time()) end
    if record.schema == "udl.crown" then return ns.receiveCrown(db, record, sender, roster, time()) end
    if record.schema == "udl.bond" then return ns.receiveBond(db, record, sender, roster, GetServerTime and GetServerTime() or time(), me) end
    if record.schema == "udl.bonerite" then return ns.receiveRite(db, record, sender, roster, GetServerTime and GetServerTime() or time(), me) end
    if record.schema == "udl.questlog" then return ns.receiveQuestLog(db, record, sender, roster, time()) end
    if record.schema == "udl.battle" then return ns.receiveBattle(db, record, sender, roster, GetServerTime and GetServerTime() or time()) end
    if record.schema == "udl.battle-tally" then return ns.receiveTally(db, record, sender, roster, GetServerTime and GetServerTime() or time()) end
    if record.schema == "udl.pvp-cards" then return ns.receiveVows(db, record, sender, roster, GetServerTime and GetServerTime() or time()) end
    if record.schema == "udl.queue-wait" then return ns.receiveQueue(db, record, sender, me, roster, GetServerTime and GetServerTime() or time()) end
    if ns.PVE_RECORDS[record.schema] then return ns.receivePve(db, json, record, sender, me, roster, GetServerTime and GetServerTime() or time()) end
    if ns.HUNT_SCHEMAS[record.schema] then return ns.receiveHunt(db, record, sender, roster, GetServerTime and GetServerTime() or time()) end
    if ns.GB_SCHEMAS[record.schema] then return ns.receiveGuildBounty(db, json, record, sender, me, roster, GetServerTime and GetServerTime() or time()) end
    if record.schema == "udl.sights" then return ns.receiveSights(db, record, sender, roster, GetServerTime and GetServerTime() or time()) end
    if record.schema == "udl.road" then return ns.receiveRoad(db, record, sender, roster, GetServerTime and GetServerTime() or time()) end
    if record.schema == "udl.rise" then return ns.receiveRise(db, record, sender, roster, GetServerTime and GetServerTime() or time()) end
    if record.schema == "udl.strike" then return ns.receiveStrike(db, json, record, sender, roster, GetServerTime and GetServerTime() or time()) end
    if record.schema == "udl.bringme" then return ns.receiveBring(db, record, sender, me, roster, GetServerTime and GetServerTime() or time()) end
    if record.schema == "udl.warband-jobs" or record.schema == "udl.warband-did" then return ns.receiveJobs(db, record, sender, me, roster) end
    if record.schema == "udl.unfinished" then return ns.receiveUnfinished(db, record, sender, roster, GetServerTime and GetServerTime() or time()) end
    if record.schema == "udl.unfinished-ask" then return ns.receiveUnfinAsk(db, record, sender, roster, time()) end
    if record.schema == "udl.rank-progress" then return ns.receiveCap(db, record, sender, me, roster, GetServerTime and GetServerTime() or time()) end
    if record.schema == "udl.queue-ask" then return ns.receiveCapAsk(db, record, sender, roster, GetServerTime and GetServerTime() or time()) end
    if record.schema == "udl.newcomer" then return ns.receiveNewcomer(db, record, sender, me, roster) end
    if record.schema == "udl.newcomer-take" then return ns.receiveLeftTake(db, json, record, sender, me, roster, GetServerTime and GetServerTime() or time()) end
    if record.schema == "udl.newcomer-rule" then return ns.receiveLeftRule(db, json, record, sender, roster) end
    if ns.MERCY_SCHEMAS[record.schema] then
        local now = GetServerTime and GetServerTime() or time()
        local today = (ns.realmWhen and ns.realmWhen() or ns.timestamp(now)):sub(1, 10)
        return ns.receiveMercy(db, json, record, sender, roster, now, today)
    end
    if record.schema == "udl.ad-post" or record.schema == "udl.ad-setup" then
        return ns.receiveAds(db, json, record, sender, me, roster, GetServerTime and GetServerTime() or time())
    end
    if record.schema == "udl.sermon" or record.schema == "udl.sermon-cue" then return ns.receiveSermon(db, record, sender, me, roster, time()) end
    if record.schema == "udl.interested" then return ns.receiveInterested(db, record, sender, me, roster, GetServerTime and GetServerTime() or time()) end
    if record.schema == "udl.past-member" then return ns.receivePast(db, record, sender, me, roster, GetServerTime and GetServerTime() or time()) end
    if record.schema == "udl.recruit-reply" then return ns.receiveReply(db, json, record, sender, roster, GetServerTime and GetServerTime() or time()) end
    if record.schema == "udl.guest" then return ns.receiveGuest(db, json, record, sender, roster, GetServerTime and GetServerTime() or time()) end
    if record.schema == "udl.avoid" or record.schema == "udl.avoid-remove" then return ns.receiveAvoid(db, json, record, sender, roster, GetServerTime and GetServerTime() or time()) end
    if record.schema == "udl.recruited" then return ns.receiveRecruited(db, record, sender, me, roster) end
    if record.schema == "udl.helper" then return ns.receiveHelper(db, record, sender, roster) end
    if record.schema == "udl.totals" then
        return ns.receiveTotals(db, record, sender, me, roster, GetServerTime and GetServerTime() or time(), ns.tallyHook == nil or ns.tallyHook(db) == true)
    end
    if record.schema == "udl.fillin" then return ns.receiveFill(db, record, sender, roster, GetServerTime and GetServerTime() or time()) end
    if record.schema == "udl.gather" then return ns.receiveGather(db, record, sender, roster, GetServerTime and GetServerTime() or time()) end
    if record.schema == "udl.good-stranger" then local selfFn = ns.selfEntry or ns.rosterEntry; local mm = selfFn and selfFn(roster, me) or (roster and roster[me]); return ns.receiveGoodStranger(db, record, sender, roster, time(), ns.mayRecruit(db, me, mm and mm.rank)) end
    if record.schema == "udl.keys" then return ns.receiveKeys(db, record, sender, roster, GetServerTime and GetServerTime() or time()) end
    if record.schema == "udl.banner" then return ns.receiveBanner(db, json, record, sender, roster, GetServerTime and GetServerTime() or time()) end
    if record.schema == "udl.layer-ask" then return ns.receiveLayerAsk(record, sender, me, roster, GetServerTime and GetServerTime() or time()) end
    if record.schema == "udl.ghostclear" then return ns.receiveGhostClear(db, record, sender, roster, GetServerTime and GetServerTime() or time()) end
    if record.schema == "udl.ghost" then return ns.receiveGhost(db, record, sender, roster, GetServerTime and GetServerTime() or time()) end
    if record.schema == "udl.lastword" then return ns.receiveLastWord(db, record, sender, roster, GetServerTime and GetServerTime() or time(), me) end
    if record.schema == "udl.warcamp" then return ns.receiveCamp(db, json, record, sender, roster, GetServerTime and GetServerTime() or time()) end
    if record.schema == "udl.rare" then return ns.receiveRare(db, record, sender, roster, GetServerTime and GetServerTime() or time()) end
    if record.schema == "udl.premade" then return ns.receivePremade(db, json, record, sender, roster, GetServerTime and GetServerTime() or time()) end
    if record.schema == "udl.catchup-ask" then
        if not senderMember or not ns.sameName(record.by, sender) then return nil, "not a guild member" end
        return "catchup-ask", {since = tonumber(record.since) or 0}
    end
    if record.schema == "udl.catchup" then return ns.receiveCatchup(db, record, sender, me, roster, GetServerTime and GetServerTime() or time(), ns.catchAsked) end
    if record.schema == "udl.bloodmoon" then return ns.receiveBloodMoon(db, json, record, sender, roster, GetServerTime and GetServerTime() or time()) end
    if record.schema == "udl.briefing" then return ns.receiveBriefing(db, json, record, sender, roster) end
    if record.schema == "udl.bonegame" then return ns.receiveGame(db, record, sender, roster, GetServerTime and GetServerTime() or time(), me) end
    if record.schema == "udl.blooding" or record.schema == "udl.rite" then return ns.receiveBlooding(db, record, sender, roster, time()) end
    if record.schema == "udl.escort" or record.schema == "udl.escort-move" then return ns.receiveEscort(db, record, sender, roster, me, GetServerTime and GetServerTime() or time(), ns.panel and ns.panel.groupedWith) end
    if record.schema == "udl.war-chronicle" then return ns.receiveWarChronicle(db, record, sender, roster) end
    if record.schema == "udl.chronicle-optout" then return ns.receiveOptOut(db, record, sender, roster) end
    if record.schema == "udl.fight-note" then return ns.receiveFightNote(record, sender, roster) end
    if record.schema == "udl.recover-request" then
        local bundle, why = ns.receiveRecoverRequest(db, record, sender, me, roster)
        if not bundle then return nil, why end
        return "recover-request", bundle
    end
    if record.schema == "udl.week-stats" or record.schema == "udl.guild-goal" or record.schema == "udl.thanks"
        or record.schema == "udl.lfg" or record.schema == "udl.question" or record.schema == "udl.answer" then
        return ns.receiveSocial(db, json, record, sender, me, roster)
    end
    if record.schema == "udl.boss-rule" then return ns.receiveBossRule(db, json, record, sender, roster) end
    if record.schema == "udl.run" then return ns.receiveRun(db, record, sender, roster, GetServerTime and GetServerTime() or time()) end
    if record.schema == "udl.gank" then return ns.receiveGank(db, record, sender, roster, time()) end
    if record.schema == "udl.fight" then return ns.receiveFight(record, sender, roster, time()) end
    if record.schema == "udl.roster-log" then return ns.receiveRosterLog(db, record, sender, me, roster) end
    if record.schema == "udl.roster-ban" then return ns.receiveRosterBan(db, record, sender, me, roster) end
    if record.schema == "udl.birthday" then return ns.receiveBirthday(db, record, sender, roster) end
    if record.schema == "udl.warfront" then return ns.receiveWarfront(record, sender, roster, time()) end
    if record.schema == "udl.ferry" then return ns.receiveFerry(record, sender, me, roster, time()) end
    if record.schema == "udl.soul" then return ns.receiveSoul(db, record, sender, roster, GetServerTime and GetServerTime() or time()) end
    if record.schema == "udl.war-event" or record.schema == "udl.kos" then return ns.receiveWar(db, json, record, sender, me, roster, GetServerTime and GetServerTime() or time()) end
    if ns.KOS_SCHEMAS[record.schema] then return ns.receiveKos(db, json, record, sender, me, roster) end
    if record.schema == "udl.recover-bundle" then return ns.receiveRecoverBundle(db, record, sender, me, roster) end
    if not sealed and ns.needsSeals(record) then return nil, "needs the seals of the Arch Lich and two Officers" end
    local selfFn = ns.selfEntry or ns.rosterEntry
    local myMember = selfFn and selfFn(roster, me) or (roster and roster[me])
    local myRank = myMember and myMember.rank
    local senderRank = senderMember and senderMember.rank
    db.received = db.received or {}
    if record.schema == "udl.ascension-plan" then
        if not pcall(ns.checkPlan, record) then return nil, "invalid Path" end
        if not senderMember then return nil, "not a guild member" end
        if not ns.sameName(record.character, sender) then return nil, "not the sender's own Path" end
        -- 0.267.0 (Decide 272): a Path is for the rank its sender holds on the roster.
        -- A Recruit whom Inner Council admitted walks the Initiate's Path, and a member promoted by Inner Council
        -- walks the new rank's Path before the game rank changes.
        local mem = db.members and db.members[tostring(sender):lower()]
        local holds = senderRank == "Recruit" and not ns.unadmittedRecruit(db, sender, roster) and "Initiate" or senderRank
        if mem and mem.rank and (ns.RANK_ORDER[mem.rank] or 0) > (ns.RANK_ORDER[holds or ""] or 0) then holds = mem.rank end
        if not holds or record.rank ~= holds then return nil, "the Path is not for the sender's rank" end
        local asCouncil = myRank == "Inner Council"
        local asMentor = (myRank == "Knight" or myRank == "Inner Council") and record.rank == "Squire" and ns.sameName(record.mentor, me)
        if not asCouncil and not asMentor then return nil, "not for this character" end
        local key = record.draftId
        local entry = db.received[key] or {}
        -- 0.228.0: a Path sent again cannot take another member's entry, nor change once Inner Council approved it.
        if entry.character and not ns.sameName(entry.character, record.character) then return nil, "that Path belongs to another member" end
        if entry.status == "Approved" and entry.plan and entry.plan ~= ns.minify(json) then return nil, "an approved Path cannot be changed" end
        entry.plan, entry.character, entry.rank, entry.from = ns.minify(json), record.character, record.rank, sender
        entry.receivedAt = entry.receivedAt or time()
        entry.asCouncil, entry.asMentor = asCouncil or entry.asCouncil, asMentor or entry.asMentor
        db.received[key] = entry
        -- 0.253.0: one member's Paths without a decision end. The newest stay.
        entry.madeAt = record.createdAt
        ns.keepOpen(db.received, sender, "madeAt", ns.PATHS_MOST)
        if db.received[key] and asCouncil then applyWaitingNotes(db, key, db.received[key], roster, time(), me) end
        return "plan", key
    elseif record.schema == "udl.ascension-mentor-note" then
        local draft = record.draft
        if type(draft) ~= "table" or not pcall(ns.checkPlan, draft) then return nil, "invalid Path" end
        if type(record.note) == "table" and ns.sameName(draft.character, me) then
            return ns.receiveSharedNote(db, json, record, sender, me, senderRank)
        end
        if not (type(record.note) == "table" and ns.sameName(record.note.mentor, sender) and ns.sameName(draft.mentor, sender)) then
            return nil, "not written by the assigned Mentor"
        end
        if myRank ~= "Inner Council" then return nil, "not for this character" end
        if draft.rank ~= "Squire" then return nil, "only Squire Paths take a Mentor note" end
        local noteText = type(record.note.text) == "string" and trim(record.note.text) or ""
        if noteText == "" or letters(noteText) > 4000 or #noteText > 16000 then return nil, "invalid Mentor note" end
        local key = draft.draftId
        -- 0.228.0: a Knight or Inner Council writes it, and the Mentor named in the Path this addon already holds.
        if senderRank ~= "Knight" and senderRank ~= "Inner Council" then return nil, "not written by a Knight" end
        local minified = ns.minify(json)
        if #minified > ns.WAITING_NOTE_MAX_BYTES then return nil, "note is too large" end
        local held = db.received[key]
        if not (held and held.plan) then
            return queueWaitingNote(db, key, sender, minified, time())
        end
        local okPlan, plan = pcall(ns.decode, held.plan)
        if not (okPlan and type(plan) == "table" and plan.rank == "Squire"
            and ns.sameName(plan.character, draft.character) and plan.mentor and ns.sameName(plan.mentor, sender)) then
            return nil, "not written by the assigned Mentor"
        end
        held.note, held.asCouncil = minified, true
        if type(db.waitingNotes) == "table" then db.waitingNotes[tostring(key) .. "|" .. tostring(sender):lower()] = nil end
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
            if db.decisions[key] and keptIsNewer(db.decisions[key].json, record, roster) then return "decision", key end
            local mine = db.path and db.path.id == key
            local why = ns.undoRefused(mine and "Approved" or db.decisions[key] and db.decisions[key].status, record, sender, roster)
            if why then return nil, why end
            db.decisions[key] = {json=ns.minify(json), status=record.status, notes=record.review.notes,
                reference=record.review.reference, from=sender, receivedAt=time()}
            if record.status == "Approved" then
                local okPath, path = pcall(ns.approvedPath, record, me)
                -- 0.253.0: an approval heard late never takes the place of a newer Path, or of the Path of a higher rank.
                if okPath and ns.pathIsNext(db, path, me, myRank) then ns.storePath(db, path) end
            elseif mine then
                -- 0.254.0: the Arch Lich took the approval back. The Path is put aside, and its verified quests wait for the next one.
                db.pathUndone, db.path = db.path, nil
            end
            return "decision", key
        end
        local entry = db.received[key]
        if not entry and myRank == "Inner Council" then
            entry = {plan = ns.jsonPart(ns.minify(json), "draft"), character = draft.character, rank = draft.rank,
                receivedAt = time(), asCouncil = true}
            db.received[key] = entry
            applyWaitingNotes(db, key, entry, roster, time(), me)
        end
        if entry and ((entry.asMentor and (myRank == "Knight" or myRank == "Inner Council")) or myRank == "Inner Council") then
            if keptIsNewer(entry.decision, record, roster) then return "decision", key end
            local why = ns.undoRefused(entry.status, record, sender, roster)
            if why then return nil, why end
            if ns.isUndo(entry.status, record.status) then
                entry.undone = true
            elseif record.status == "Approved" then
                entry.undone = nil
            end
            entry.decision, entry.status = ns.minify(json), record.status
            return "decision", key
        end
        return nil, "not for this character"
    elseif record.schema == "udl.deed-petition" then
        if not pcall(ns.checkPetition, record) then return nil, "invalid petition" end
        if not senderMember then return nil, "not a guild member" end
        if not ns.sameName(record.character, sender) then return nil, "not the sender's own deed" end
        if myRank == "Knight" then return ns.keepForExamination(db, json, record) end
        if myRank ~= "Inner Council" then return nil, "not for this character" end
        -- Recruits earn no Favor: deed evidence waits until Inner Council admits the member as an Initiate.
        if ns.unadmittedRecruit(db, sender, roster) then return nil, "sender is a Recruit, not yet admitted" end
        local path = db.received and db.received[record.draftId]
        if path and not ns.sameName(path.character, sender) then return nil, "that Path belongs to another member" end
        local pathApproved = path and path.status == "Approved" or false
        if pathApproved then
            local okPlan, draft = pcall(ns.decode, path.plan)
            local onPath = false
            if okPlan and type(draft) == "table" then
                for _, list in ipairs({draft.mandatoryQuestIds or {}, draft.electiveQuestIds or {}}) do
                    for _, id in ipairs(type(list) == "table" and list or {}) do if id == record.questId then onPath = true end end
                end
            end
            if not onPath then return nil, "quest is not on the approved Path" end
        end
        db.petitions = db.petitions or {}
        local key = petitionKey(record)
        local entry = db.petitions[key] or {}
        if entry.status == "Verified" then return "petition", key end
        local fresh = ns.minify(json)
        if entry.json == fresh then
            entry.pathApproved = pathApproved
            return "petition", key
        end
        local first = entry.from == nil
        if entry.json and entry.json ~= fresh then entry.examinations = nil end
        entry.json, entry.from, entry.receivedAt = fresh, sender, time()
        entry.character, entry.rank, entry.questId, entry.draftId = trim(record.character), record.rank, record.questId, record.draftId
        -- 0.228.0: evidence that arrives after its own judgment keeps that judgment. New evidence clears it.
        local judged = entry.judgment and select(2, pcall(ns.decode, entry.judgment))
        if not (first and type(judged) == "table" and type(judged.petition) == "table" and judged.petition.evidence == record.evidence) then
            entry.status, entry.judgment = nil, nil
        end
        entry.pathApproved = pathApproved
        if not entry.credit and db.pendingCredits and db.pendingCredits[key] and not ns.takenBack(entry.status) then
            entry.credit = db.pendingCredits[key].credit
            db.pendingCredits[key] = nil
        end
        db.petitions[key] = entry
        ns.keepOpen(db.petitions, sender, "receivedAt", ns.PETITIONS_MOST)
        return "petition", key
    elseif record.schema == "udl.mentor-note-consent" or record.schema == "udl.mentor-note-approval" then
        return ns.receiveNoteShare(db, record, sender, me, myRank, senderRank, sealed)
    elseif record.schema == "udl.bounty-sighting" then
        return ns.receiveSighting(db, record, sender)
    elseif record.schema == "udl.bounty" or record.schema == "udl.bounty-claim" or record.schema == "udl.bounty-witness"
        or record.schema == "udl.bounty-paid" or record.schema == "udl.bounty-rule" then
        return ns.receiveBounty(db, json, record, sender, me, roster)
    elseif record.schema == "udl.event" or record.schema == "udl.event-signup" or record.schema == "udl.calendar-sync" then
        return ns.receiveCalendar(db, json, record, sender, me, roster)
    elseif record.schema == "udl.news" or record.schema == "udl.poll" or record.schema == "udl.vote" or record.schema == "udl.call" or record.schema == "udl.call-answer"
        or record.schema == "udl.council-note" or record.schema == "udl.conduct-warning" then
        return ns.receiveCommunity(db, json, record, sender, me, roster)
    elseif record.schema == "udl.hello" or record.schema == "udl.guild-notice" or record.schema == "udl.notice-read" or record.schema == "udl.recruit-rights"
        or record.schema == "udl.attendance" or record.schema == "udl.guild-setup" then
        return ns.receiveHall(db, json, record, sender, me, roster)
    elseif record.schema == "udl.recruit-activity" or record.schema == "udl.recruit-report" or record.schema == "udl.recruit-ack" then
        return ns.receiveRecruit(db, json, record, sender, me, roster)
    elseif record.schema == "udl.order-review" then
        return ns.receiveOrderReview(db, record, sender, me, myRank, senderRank, sealed)
    elseif record.schema == "udl.knight-examination" then
        return ns.receiveExamination(db, json, record, sender, myRank, senderRank)
    elseif record.schema == "udl.deed-review" then
        if senderRank ~= "Inner Council" then return nil, "sender is not Inner Council" end
        local p = record.petition
        if not (pcall(ns.checkPetition, p) and JUDGMENTS[record.status] and record.review
            and record.review.role == "Inner Council" and ns.sameName(record.review.reviewer, sender)
            and record.favorAwarded == false) then
            return nil, "invalid judgment"
        end
        if ns.sameName(p.character, me) then
            local targetPath = db.path and db.path.id == p.draftId and db.path or nil
            local carried = false
            if not targetPath and db.path and db.path.rank == p.rank and db.decisions and db.decisions[p.draftId]
                and db.decisions[p.draftId].status == "Approved" and type(db.decisions[p.draftId].json) == "string" then
                local onCurrent = false
                for _, qid in ipairs(db.path.quests or {}) do if qid == p.questId then onCurrent = true; break end end
                local heldHere = db.judgments and db.judgments[p.questId]
                if onCurrent and (record.status == "Verified" or (heldHere and heldHere.from == p.draftId)) then
                    local okDec, decObj = pcall(ns.decode, db.decisions[p.draftId].json)
                    local okOld, oldPath = false, nil
                    if okDec then okOld, oldPath = pcall(ns.approvedPath, decObj, me) end
                    if okOld then targetPath, carried = oldPath, true end
                end
            end
            if not targetPath then return nil, "no matching approved Path" end
            local ok, id, judgment = pcall(ns.judgment, targetPath, record)
            if not ok then return nil, "judgment does not match the Path" end
            if carried then judgment.from = p.draftId end
            local held = db.judgments and db.judgments[id]
            local why = held and held.recordedAt < judgment.recordedAt and ns.undoRefused(held.status, record, sender, roster, db.credits and db.credits[id])
            if why then return nil, why end
            if ns.storeJudgment(db, id, judgment) then
                db.judgmentRecords = db.judgmentRecords or {}
                db.judgmentRecords[id] = ns.minify(json)
                if carried and judgment.status ~= "Verified" and type(db.carriedJudgments) == "table" and type(db.carriedJudgments[p.rank]) == "table" then
                    db.carriedJudgments[p.rank][id] = nil
                end
            end
            return "judgment", id
        end
        if myRank == "Inner Council" then
            db.petitions = db.petitions or {}
            local key = petitionKey(p)
            local entry = db.petitions[key] or {json = ns.jsonPart(ns.minify(json), "petition"), character = trim(p.character),
                rank = p.rank, questId = p.questId, draftId = p.draftId, receivedAt = time()}
            if keptIsNewer(entry.judgment, record, roster) then return "judgment", key end
            local why = ns.undoRefused(entry.status, record, sender, roster, entry.credit or db.creditsIssued and db.creditsIssued[key])
            if why then return nil, why end
            -- 0.253.0: a decision on older evidence, heard after the member sent new evidence, leaves the new evidence waiting.
            if record.status ~= "Verified" and entry.json and not entry.judgment and (entry.receivedAt or 0) > (ns.stampTime(record.review.recordedAt) or math.huge) then
                local okHere, here = pcall(ns.decode, entry.json)
                if okHere and here.evidence ~= p.evidence then return "judgment", key end
            end
            entry.judgment, entry.status = ns.minify(json), record.status
            if not entry.credit and db.pendingCredits and db.pendingCredits[key] and not ns.takenBack(entry.status) then
                entry.credit = db.pendingCredits[key].credit
                db.pendingCredits[key] = nil
            end
            db.petitions[key] = entry
            return "judgment", key
        end
        return nil, "not for this character"
    elseif record.schema == "udl.favor-credit" and record.category == "Campaign" then
        return ns.receiveCampaign(db, json, record, sender, me, roster)
    elseif record.schema == "udl.favor-credit" and record.category == "Epic" then
        if senderRank ~= "Inner Council" then return nil, "sender is not Inner Council" end
        local auth = record.authorization
        if not (record.favor == 100 and record.rank == "Squire" and ns.catalog[record.questId]
            and ns.catalog[record.questId].category == "Epic" and nonempty(record.draftId, 200) and nonempty(record.character, 200)
            and type(auth) == "table" and auth.role == "Inner Council"
            and ns.sameName(auth.reviewer, sender)) then
            return nil, "invalid Epic Favor credit"
        end
        if ns.sameName(record.character, me) then
            local epic = db.epics and db.epics[record.draftId]
            if not (db.epicVerified and db.path and db.path.rank == "Squire"
                and (db.path.id == record.draftId or (epic and epic.status == "Verified" and ns.sameName(epic.character, me)))) then
                return nil, "Epic Quest not yet verified here"
            end
            db.epicCredit = db.epicCredit or {favor = 100, reference = auth.reference, json = ns.minify(json)}
            return "credit", record.questId
        end
        if myRank == "Inner Council" then
            local entry = ns.epicEntry(db, record.draftId)
            if ns.takenBack(entry.status) then return nil, "the Epic Quest is not verified now" end
            entry.credit = ns.minify(json)
            db.creditsIssued = db.creditsIssued or {}
            db.creditsIssued["epic|" .. record.draftId] = true
            return "credit", record.draftId
        end
        return nil, "not for this character"
    elseif record.schema == "udl.favor-credit" then
        if senderRank ~= "Inner Council" then return nil, "sender is not Inner Council" end
        local quest = ns.catalog[record.questId]
        local auth = record.authorization
        -- On a Path planned with picks, a Mandatory quest is worth the pick Favor.
        local fits = quest and (record.favor == quest.favor
            or (quest.category == "Mandatory" and record.favor == ns.questFavor(record.questId, true)))
        if not (fits and record.category == quest.category
            and (quest.category == "Mandatory" or quest.category == "Elective")
            and nonempty(record.draftId, 200) and nonempty(record.character, 200)
            and type(auth) == "table" and auth.role == "Inner Council" and ns.sameName(auth.reviewer, sender)
            and nonemptyText(record.deedReference, 4000)) then
            return nil, "invalid Favor credit"
        end
        if ns.sameName(record.character, me) then
            local judgment = db.judgments and db.judgments[record.questId]
            -- 0.254.0: a quest verified on the Path before this one, of the same rank, takes its Favor here too.
            local carried = judgment and judgment.from == record.draftId
            if not (db.path and (db.path.id == record.draftId or carried) and db.path.rank == record.rank) then
                return nil, "no matching approved Path"
            end
            if not carried and quest.category ~= "Mandatory" and record.favor ~= ns.questFavor(record.questId, db.path.picks) then return nil, "invalid Favor credit" end
            if not (judgment and judgment.status == "Verified") then return nil, "deed not yet verified here" end
            db.credits = db.credits or {}
            if db.credits[record.questId] then return "credit", record.questId end
            db.credits[record.questId] = {favor = ns.questFavor(record.questId, db.path.picks), category = record.category,
                reference = auth.reference, json = ns.minify(json)}
            return "credit", record.questId
        end
        if myRank == "Inner Council" then
            db.petitions = db.petitions or {}
            local key = petitionKey(record)
            local entry = db.petitions[key]
            if entry and ns.takenBack(entry.status) then return nil, "the deed is not verified now" end
            local minJson = ns.minify(json)
            if entry then
                entry.credit = minJson
                if db.pendingCredits then db.pendingCredits[key] = nil end
            else
                db.pendingCredits = db.pendingCredits or {}
                db.pendingCredits[key] = {character = trim(record.character), rank = record.rank, draftId = record.draftId,
                    questId = record.questId, favor = record.favor, credit = minJson, receivedAt = time()}
            end
            db.creditsIssued = db.creditsIssued or {}
            db.creditsIssued[key] = true
            return "credit", key
        end
        return nil, "not for this character"
    elseif record.schema == "udl.witness-query" then
        if senderRank ~= "Inner Council" or not ns.sameName(record.asker, sender) then return nil, "sender is not Inner Council" end
        if not (nonempty(record.id, 40) and nonempty(record.member, 100) and nonempty(record.detail, 300)
            and nonempty(record.stamp, 40)) then
            return nil, "invalid question"
        end
        return "witness-query", ns.answerWitnessQuery(db, record, me, roster)
    elseif record.schema == "udl.witness-answer" then
        if myRank ~= "Inner Council" then return nil, "not for this character" end
        if not (ns.sameName(record.witness, sender) and nonempty(record.id, 40) and type(record.confirmed) == "boolean") then
            return nil, "not the witness's own answer"
        end
        if ns.sameName(record.member, sender)
            or (ns.mainOf and ns.sameName(ns.mainOf(db, record.member), ns.mainOf(db, sender))) then
            return nil, "nobody is their own witness"
        end
        db.witness = db.witness or {}
        local key = tostring(record.member):lower() .. "|" .. record.id
        db.witness[key] = db.witness[key] or {}
        db.witness[key][sender] = record.confirmed
        -- 0.253.0: past this many answers of one member, those about nobody's evidence here go.
        local n, about = 0, {}
        for _, a in pairs(db.witness) do if a[sender] ~= nil then n = n + 1 end end
        if n > ns.WITNESS_MOST then
            for _, p in pairs(db.petitions or {}) do about[tostring(p.character):lower()] = true end
            for id, a in pairs(db.witness) do
                if id ~= key and a[sender] ~= nil and not about[id:match("^(.-)|")] then
                    a[sender] = nil; n = n - 1
                    if not next(a) then db.witness[id] = nil end
                end
            end
            if n > ns.WITNESS_MOST then
                local drop = {}
                for id, a in pairs(db.witness) do
                    if id ~= key and a[sender] ~= nil then drop[#drop + 1] = id end
                end
                table.sort(drop)
                for i = 1, math.min(#drop, n - ns.WITNESS_MOST) do
                    local id = drop[i]
                    db.witness[id][sender] = nil
                    if not next(db.witness[id]) then db.witness[id] = nil end
                end
            end
        end
        return "witness-answer", key
    elseif record.schema == "udl.epic-customization" or record.schema == "udl.epic-review" or record.schema == "udl.epic-judgment" then
        return ns.receiveEpic(db, json, record, sender, me, roster)
    elseif record.schema == "udl.epic-petition" then
        return ns.receiveEpicPetition(db, json, record, sender, me, roster)
    elseif record.schema == "udl.campaign-operation" or record.schema == "udl.campaign-assignment"
        or record.schema == "udl.campaign-petition" or record.schema == "udl.campaign-witness"
        or record.schema == "udl.campaign-judgment" then
        return ns.receiveCampaign(db, json, record, sender, me, roster)
    elseif record.schema == "udl.chronicle" or record.schema == "udl.chronicle-comment" or record.schema == "udl.chronicle-share" then
        return ns.receiveChronicle(db, json, record, sender, me, roster)
    elseif record.schema == "udl.admission" or record.schema == "udl.promotion" then
        return ns.receiveRank(db, record, sender, me, roster, ns.minify(json))
    end
    return nil, "unsupported record"
end

function ns.receive(db, json, sender, me, roster, sealed)
    local ok, record = pcall(ns.decode, json)
    if not ok or type(record) ~= "table" then return nil, "unreadable" end
    if not ns.recordTyped(record) or not ns.recordParts(record) or not ns.recordFinite(record, roster) then return nil, "unreadable" end
    if not ns.recordDated(record, math.max(time(), GetServerTime and GetServerTime() or 0)) then return nil, "dated in the future" end
    local rawSender = sender
    local senderMember, senderKey, senderAmbig
    if ns.rosterEntry then
        senderMember, senderKey, senderAmbig = ns.rosterEntry(roster, sender)
        if not senderMember and not senderAmbig and sender == me and ns.selfEntry then
            senderMember, senderKey, senderAmbig = ns.selfEntry(roster, me)
        end
    else
        senderMember, senderKey = roster and roster[sender], roster and roster[sender] and sender or nil
    end
    if not senderMember and senderAmbig then return nil, "two guild members share that first name" end
    if senderKey then sender = senderKey end
    local prevA, prevB, prevMeA, prevMeB = activeAliasA, activeAliasB, activeMeA, activeMeB
    local aliasA, aliasB = senderAliasPair(roster, senderKey, senderMember, rawSender, me)
    local meA, meB = meAliasPair(roster, me)
    if aliasA or meA or prevA or prevMeA then
        activeAliasA, activeAliasB = aliasA, aliasB
        activeMeA, activeMeB = meA, meB
        local okRun, kind, reason, reply = pcall(receiveBody, db, json, record, sender, me, roster, sealed, senderMember)
        activeAliasA, activeAliasB, activeMeA, activeMeB = prevA, prevB, prevMeA, prevMeB
        if not okRun then error(kind, 0) end
        return kind, reason, reply
    end
    return receiveBody(db, json, record, sender, me, roster, sealed, senderMember)
end

-- Was this Path (by its draft id) planned with picks? Inner Council's addon keeps the Paths it received.
function ns.pathPicked(db, draftId)
    local entry = db and db.received and db.received[draftId]
    if not entry or not entry.plan then return false end
    local ok, draft = pcall(ns.decode, entry.plan)
    return ok and type(draft) == "table" and draft.mandatoryPicks == true or false
end

-- 0.204.0: an error as a member reads it: without the file it came from, and with words for text that is no record.
local NO_RECORD = {"^Expected ", "^Unterminated ", "^Invalid string", "^Invalid control", "^Invalid Unicode", "^Invalid number", "^Invalid or duplicate", "^Incomplete Unicode",
    "^Unexpected data", "^Record nesting", "^Record exceeds"}
function ns.plainError(message)
    message = tostring(message):match(":%d+: (.*)$") or tostring(message)
    for _, p in ipairs(NO_RECORD) do if message:find(p) then return "That text is not a whole Black Ledger record. Copy all of it, then paste it again" end end
    return message
end
