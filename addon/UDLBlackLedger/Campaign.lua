local _, ns = ...

-- Grand Campaigns, in the websites' formats. Inner Council prepares an operation with an appointed
-- Knight leader and moves it through its stages (Prepared, Scheduled, Active, Under Review,
-- Concluded); assigns campaign quests to Initiates and Squires; the member petitions; the appointed
-- Knight testifies; Inner Council judges and authorizes the Campaign Favor, which is separate from
-- Path Favor. Field order follows the websites exactly, because they compare some records whole.

ns.CAMPAIGNS = {"The Month of the Crimson Harvest", "The Forging of the Black Arsenal", "The Desecration of the Deep",
    "The Long Shadow", "The Vigil of the Bone Lord", "The Great Inheritance"}
ns.CAMPAIGN_STATES = {"Prepared", "Scheduled", "Active", "Under Review", "Concluded"}
ns.TESTIMONY = {"Supports completion", "Partial observation", "Unable to corroborate"}
local STATE_INDEX = {}
for i, name in ipairs(ns.CAMPAIGN_STATES) do STATE_INDEX[name] = i end
local VALID_CAMPAIGN = {}
for _, name in ipairs(ns.CAMPAIGNS) do VALID_CAMPAIGN[name] = true end

local function trim(value)
    return (tostring(value or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function text(value, limit, message)
    value = trim(value)
    assert(value ~= "" and #value <= limit, message)
    return value
end

local MONTH_DAYS = {31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31}
local function validDay(value)
    if type(value) ~= "string" then return false end
    local y, m, d = value:match("^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
    y, m, d = tonumber(y), tonumber(m), tonumber(d)
    if not (y and m and d and m >= 1 and m <= 12 and d >= 1) then return false end
    local maxd = MONTH_DAYS[m]
    if m == 2 and (y % 4 == 0 and (y % 100 ~= 0 or y % 400 == 0)) then maxd = 29 end
    return d <= maxd
end

local function day(value, message)
    value = trim(value)
    assert(validDay(value), message)
    return value
end

local function auth(role, reviewer, reference)
    return '{"role":' .. ns.quote(role) .. ',"reviewer":' .. ns.quote(reviewer) .. ',"reference":' .. ns.quote(reference) .. "}"
end

-- The quests a rank may be assigned in a campaign.
function ns.campaignQuests(campaign, rank)
    local ids = {}
    for id, quest in pairs(ns.catalog) do
        if quest.category == "Campaign" and quest.campaign == campaign and quest.rank == rank then ids[#ids+1] = id end
    end
    table.sort(ids)
    return ids
end

function ns.buildOperation(input)
    local campaign = trim(input.campaign)
    assert(VALID_CAMPAIGN[campaign], "Choose one of the six Grand Campaigns")
    local start, finish = day(input.start, "Enter the start date as YYYY-MM-DD"), day(input["end"], "Enter the end date as YYYY-MM-DD")
    assert(finish >= start, "The end date is before the start date")
    return "{" .. table.concat({
        '"schema":"udl.campaign-operation"', '"version":1', '"campaign":' .. ns.quote(campaign),
        '"start":' .. ns.quote(start), '"end":' .. ns.quote(finish),
        '"leader":' .. ns.quote(text(input.leader, 200, "Name the appointed Knight leader")),
        '"objectives":' .. ns.quote(text(input.objectives, 4000, "Describe the campaign's objectives")),
        '"authorization":' .. auth("Inner Council", text(input.reviewer, 200, "Reviewer name missing"),
            text(input.reference, 4000, "Enter the Black Ledger reference")),
        '"status":"Prepared"', '"authority":"Unverified manual record"',
        '"createdAt":' .. ns.quote(ns.timestamp(input.now)), '"favorAwarded":false',
    }, ",") .. "}"
end

-- Move an operation to its next stage, with the decision added to its history.
function ns.advanceOperation(operationJson, input)
    local op = ns.decode(operationJson)
    local next = ns.CAMPAIGN_STATES[(STATE_INDEX[op.status] or 99) + 1]
    assert(next, "This campaign is already concluded")
    local entry = '{"from":' .. ns.quote(op.status) .. ',"to":' .. ns.quote(next) .. ',"role":"Inner Council","reviewer":'
        .. ns.quote(text(input.reviewer, 200, "Reviewer name missing")) .. ',"reference":'
        .. ns.quote(text(input.reference, 4000, "Enter the Black Ledger reference")) .. ',"recordedAt":'
        .. ns.quote(ns.timestamp(input.now)) .. "}"
    local min = ns.minify(operationJson)
    min = min:gsub('"status":"[^"]*"', '"status":' .. ns.quote(next), 1)
    -- 0.253.0: words in quotes do not count, so a reference may hold a bracket.
    local _, from = min:find('"history":[', 1, true)
    if from then
        local pos, depth = from + 1, 1
        while depth > 0 do
            local at = assert(min:find('["%[%]]', pos), "This campaign's record is damaged")
            local ch = min:sub(at, at)
            pos = at + 1
            if ch == "[" then depth = depth + 1 elseif ch == "]" then depth = depth - 1
            else
                while true do
                    local stop = assert(min:find('["\\]', pos), "This campaign's record is damaged")
                    pos = stop + 1
                    if min:sub(stop, stop) == '"' then break end
                    pos = pos + 1
                end
            end
        end
        local inner = min:sub(from + 1, pos - 2)
        min = min:sub(1, from) .. inner .. (inner ~= "" and "," or "") .. entry .. min:sub(pos - 1)
    else
        min = min:sub(1, -2) .. ',"history":[' .. entry .. "]}"
    end
    return min, next
end

function ns.buildAssignment(operationJson, input)
    local op = ns.decode(operationJson)
    assert(op.status == "Scheduled" or op.status == "Active", "Assign quests once the campaign is scheduled or active")
    assert(input.rank == "Initiate" or input.rank == "Squire", "Only Initiates and Squires take campaign quests")
    local quest = ns.catalog[input.questId]
    assert(quest and quest.category == "Campaign" and quest.campaign == op.campaign and quest.rank == input.rank,
        "Choose a quest from this campaign for the member's rank")
    return "{" .. table.concat({
        '"schema":"udl.campaign-assignment"', '"version":1', '"campaign":' .. ns.quote(op.campaign),
        '"operationCreatedAt":' .. ns.quote(op.createdAt),
        '"character":' .. ns.quote(text(input.character, 200, "Name the member")), '"rank":' .. ns.quote(input.rank),
        '"questId":' .. ns.quote(input.questId), '"leader":' .. ns.quote(op.leader), '"potentialFavor":' .. quest.favor,
        '"authorization":' .. auth("Inner Council", text(input.reviewer, 200, "Reviewer name missing"),
            text(input.reference, 4000, "Enter the Black Ledger reference")),
        '"status":"Authorized"', '"authority":"Unverified manual record"',
        '"createdAt":' .. ns.quote(ns.timestamp(input.now)), '"favorAwarded":false',
    }, ",") .. "}"
end

function ns.buildCampaignPetition(assignmentJson, input)
    local a = ns.decode(assignmentJson)
    local quest = ns.catalog[a.questId]
    local objectives = {}
    for _, o in ipairs(quest.objectives) do objectives[#objectives+1] = ns.quote(o) end
    return "{" .. table.concat({
        '"schema":"udl.campaign-petition"', '"version":1', '"assignment":' .. ns.minify(assignmentJson),
        '"objectives":[' .. table.concat(objectives, ",") .. "]",
        '"evidence":' .. ns.quote(text(input.evidence, 4000, "Describe your evidence (up to 4,000 characters)")),
        '"createdAt":' .. ns.quote(ns.timestamp(input.now)), '"status":"Prepared"',
        '"authority":"Unverified manual record"', '"favorAwarded":false',
    }, ",") .. "}"
end

function ns.buildCampaignWitness(petitionJson, input)
    local outcome = trim(input.outcome)
    local valid = false
    for _, o in ipairs(ns.TESTIMONY) do if o == outcome then valid = true end end
    assert(valid, "Choose a testimony outcome")
    return "{" .. table.concat({
        '"schema":"udl.campaign-witness"', '"version":1', '"petition":' .. ns.minify(petitionJson),
        '"reviewer":' .. ns.quote(text(input.reviewer, 200, "Reviewer name missing")), '"role":"Knight"',
        '"outcome":' .. ns.quote(outcome),
        '"observations":' .. ns.quote(text(input.observations, 4000, "Describe what you observed")),
        '"reference":' .. ns.quote(text(input.reference, 4000, "Enter the testimony reference")),
        '"createdAt":' .. ns.quote(ns.timestamp(input.now)), '"authority":"Unverified manual record"', '"favorAwarded":false',
    }, ",") .. "}"
end

function ns.buildCampaignJudgment(petitionJson, testimonyJson, input)
    local p = ns.decode(petitionJson)
    local outcome = input.outcome
    assert(outcome == "Verified" or outcome == "Revision required" or outcome == "Rejected", "Choose a judgment")
    local q = p.assignment and ns.catalog[p.assignment.questId]
    local favor = tonumber(p.assignment and p.assignment.potentialFavor) or (q and q.favor) or 0
    return "{" .. table.concat({
        '"schema":"udl.campaign-judgment"', '"version":1', '"petition":' .. ns.minify(petitionJson),
        '"testimony":' .. (testimonyJson and ns.minify(testimonyJson) or "null"), '"status":' .. ns.quote(outcome),
        '"review":{"role":"Inner Council","reviewer":' .. ns.quote(text(input.reviewer, 200, "Reviewer name missing"))
            .. ',"reference":' .. ns.quote(text(input.reference, 4000, "Enter the Black Ledger reference"))
            .. ',"notes":' .. ns.quote(text(ns.notesFor(input.notes, input.outcome), 4000, "Write what must change, so the member knows"))
            .. ',"recordedAt":' .. ns.quote(ns.timestamp(input.now)) .. "}",
        '"favorProposed":' .. (outcome == "Verified" and favor or 0),
        '"favorAwarded":false', '"authority":"Unverified manual record"',
    }, ",") .. "}"
end

function ns.buildCampaignCredit(judgmentJson, input)
    local j = ns.decode(judgmentJson)
    assert(j.schema == "udl.campaign-judgment" and j.status == "Verified", "Only a verified campaign deed can be credited")
    local a = j.petition.assignment
    local q = ns.catalog[a.questId]
    local favor = tonumber(a.potentialFavor) or (q and q.favor) or 0
    return "{" .. table.concat({
        '"schema":"udl.favor-credit"', '"version":1', '"character":' .. ns.quote(a.character), '"rank":' .. ns.quote(a.rank),
        '"questId":' .. ns.quote(a.questId), '"category":"Campaign"', '"campaign":' .. ns.quote(a.campaign),
        '"operationCreatedAt":' .. ns.quote(a.operationCreatedAt), '"favor":' .. favor,
        '"deedReference":' .. ns.quote(j.review.reference),
        '"authorization":{"role":"Inner Council","reviewer":' .. ns.quote(text(input.reviewer, 200, "Reviewer name missing"))
            .. ',"reference":' .. ns.quote(text(input.reference, 4000, "Enter the Black Ledger reference for the Favor"))
            .. ',"recordedAt":' .. ns.quote(ns.timestamp(input.now)) .. "}",
        '"authority":"Unverified manual record"',
    }, ",") .. "}"
end

local function assignmentKey(a)
    return tostring(a.operationCreatedAt) .. "|" .. tostring(a.character):lower() .. "|" .. tostring(a.questId)
end
ns.assignmentKey = assignmentKey

ns.WAITING_CAMPAIGN_DAYS = 14
ns.WAITING_CAMPAIGN_MOST = 40
ns.WAITING_CAMPAIGN_PER_SENDER = 5
ns.WAITING_CAMPAIGN_MAX_BYTES = 16000

local function sameMember(roster, a, b)
    if type(a) ~= "string" or type(b) ~= "string" then return false end
    if ns.sameName(a, b) then return true end
    if roster and ns.rosterEntry then
        local _, ka, ambA = ns.rosterEntry(roster, a)
        local _, kb, ambB = ns.rosterEntry(roster, b)
        if ambA or ambB then return false end
        if ka and kb then return ns.sameName(ka, kb) end
    end
    return false
end

local function isMeName(roster, name, me)
    if ns.sameName(name, me) then return true end
    if roster and ns.rosterEntry then
        local _, k, ambig = ns.rosterEntry(roster, name)
        if ambig then return false end
        if k then
            if ns.sameName(k, me) then return true end
            local _, mk = (ns.selfEntry or ns.rosterEntry)(roster, me)
            if mk and ns.sameName(k, mk) then return true end
        end
    end
    return false
end

local function rosterLookup(roster, name, me)
    if type(roster) ~= "table" or type(name) ~= "string" then return nil end
    if me and name == me then
        if ns.selfEntry then return ns.selfEntry(roster, me) end
        if type(roster[me]) == "table" then return roster[me] end
    end
    if ns.rosterEntry then return ns.rosterEntry(roster, name) end
    return roster[name]
end

local function pruneWaiting(db, field, now)
    local wait = type(db[field]) == "table" and db[field] or nil
    if not wait then return nil end
    local cutoff = now - ns.WAITING_CAMPAIGN_DAYS * 86400
    for k, w in pairs(wait) do
        if type(w) ~= "table" or type(w.key) ~= "string" or type(w.json) ~= "string" or type(w.sender) ~= "string"
            or type(w.at) ~= "number" or w.at < cutoff or w.at > now + 600 or #w.json > ns.WAITING_CAMPAIGN_MAX_BYTES then
            wait[k] = nil
        end
    end
    return wait
end

local function queueWaiting(db, field, key, sender, minified, now, waitKind, what)
    if #minified > ns.WAITING_CAMPAIGN_MAX_BYTES then return nil, what .. " is too large" end
    db[field] = type(db[field]) == "table" and db[field] or {}
    local wait = pruneWaiting(db, field, now)
    local lowSender = tostring(sender):lower()
    local wkey = tostring(key) .. "|" .. lowSender
    local mine, total = {}, 0
    for k, w in pairs(wait) do
        total = total + 1
        if k ~= wkey and tostring(w.sender):lower() == lowSender then
            mine[#mine + 1] = {k = k, at = w.at}
        end
    end
    if not wait[wkey] then
        if #mine >= ns.WAITING_CAMPAIGN_PER_SENDER then
            table.sort(mine, function(a, b) if a.at ~= b.at then return a.at < b.at end return a.k < b.k end)
            for i = 1, #mine - ns.WAITING_CAMPAIGN_PER_SENDER + 1 do
                wait[mine[i].k] = nil
                total = total - 1
            end
        end
        if total >= ns.WAITING_CAMPAIGN_MOST then return nil, "too many waiting " .. what .. "s" end
    end
    wait[wkey] = {key = key, sender = sender, json = minified, at = now}
    return waitKind, key
end

local function applyWaitingWitnesses(db, deeds, key, deed, me, myRank, roster, now)
    if myRank ~= "Inner Council" or not (deed and deed.petition) or deed.status == "Verified" then return end
    local wait = pruneWaiting(db, "waitingCampaignWitnesses", now)
    if not (wait and next(wait)) then return end
    local list = {}
    for wkey, w in pairs(wait) do
        if w.key == key then
            list[#list + 1] = {wkey = wkey, w = w}
            wait[wkey] = nil
        end
    end
    if #list == 0 then return end
    table.sort(list, function(a, b) if a.w.at ~= b.w.at then return a.w.at < b.w.at end return a.wkey < b.wkey end)
    for _, item in ipairs(list) do
        local w = item.w
        local m = rosterLookup(roster, w.sender, me)
        if m and (m.rank == "Knight" or m.rank == "Inner Council") then
            local okRec, wRec = pcall(ns.decode, w.json)
            if okRec and type(wRec) == "table" and wRec.schema == "udl.campaign-witness"
                and (not ns.recordTyped or ns.recordTyped(wRec))
                and (not ns.recordParts or ns.recordParts(wRec))
                and (not ns.recordDated or ns.recordDated(wRec, now)) then
                local a = wRec.petition and wRec.petition.assignment
                if type(a) == "table" and wRec.role == "Knight"
                    and sameMember(roster, wRec.reviewer, w.sender)
                    and sameMember(roster, a.leader, w.sender)
                    and sameMember(roster, deed.leader, w.sender)
                    and assignmentKey(a) == key
                    and a.questId == deed.questId and a.campaign == deed.campaign
                    and sameMember(roster, a.character, deed.character) then
                    deed.testimony = w.json
                end
            end
        end
    end
end

local function acceptCampaignPetition(db, deeds, key, deed, record, minified, sender, me, myRank, roster)
    local a = record.assignment
    if not (type(a) == "table" and sameMember(roster, a.character, sender)) then return nil, "not the member's own campaign deed" end
    if not (((myRank == "Knight" or myRank == "Inner Council") and isMeName(roster, a.leader, me)) or myRank == "Inner Council") then return nil, "not for this character" end
    if myRank == "Inner Council" and ns.unadmittedRecruit and ns.unadmittedRecruit(db, sender, roster) then return nil, "sender is a Recruit, not yet admitted" end
    local asked = type(a.questId) == "string" and ns.catalog[a.questId]
    if not (asked and asked.category == "Campaign" and type(a.campaign) == "string"
        and asked.campaign == a.campaign and asked.rank == a.rank
        and a.potentialFavor == asked.favor
        and type(a.operationCreatedAt) == "string" and a.operationCreatedAt ~= ""
        and type(record.evidence) == "string") then return nil, "invalid assignment" end
    if not (sameMember(roster, deed.character, a.character) and sameMember(roster, deed.leader, a.leader)
        and deed.questId == a.questId and deed.campaign == a.campaign) then
        return nil, "invalid assignment"
    end
    local asgJson = ns.jsonPart(minified, "assignment")
    if deed.assignment and asgJson and asgJson ~= deed.assignment then
        return nil, "invalid assignment"
    end
    if deed.status == "Verified" then return "campaign-petition", key end
    if deed.judgment and ns.jsonPart(deed.judgment, "petition") == minified then
        deed.petition = minified
        applyWaitingWitnesses(db, deeds, key, deed, me, myRank, roster, time())
        return "campaign-petition", key
    end
    deed.petition, deed.testimony, deed.status, deed.judgment = minified, nil, "Petitioned", nil
    local pkey = "campaign|" .. key
    if not deed.credit and db.pendingCredits and db.pendingCredits[pkey] and not ns.takenBack(deed.status) then
        deed.credit = db.pendingCredits[pkey].credit
        db.pendingCredits[pkey] = nil
    end
    deeds[key] = deed
    applyWaitingWitnesses(db, deeds, key, deed, me, myRank, roster, time())
    return "campaign-petition", key
end

local function applyWaitingCampaign(db, deeds, key, deed, me, myRank, roster, now)
    local wait = pruneWaiting(db, "waitingCampaignDeeds", now)
    if not (wait and next(wait) and deed) then return end
    local list = {}
    for wkey, w in pairs(wait) do
        if w.key == key then
            list[#list + 1] = {wkey = wkey, w = w}
            wait[wkey] = nil
        end
    end
    if #list == 0 then return end
    table.sort(list, function(a, b) if a.w.at ~= b.w.at then return a.w.at < b.w.at end return a.wkey < b.wkey end)
    for _, item in ipairs(list) do
        local w = item.w
        local m = rosterLookup(roster, w.sender, me)
        if m then
            local okRec, wRec = pcall(ns.decode, w.json)
            if okRec and type(wRec) == "table" and wRec.schema == "udl.campaign-petition"
                and (not ns.recordTyped or ns.recordTyped(wRec))
                and (not ns.recordParts or ns.recordParts(wRec))
                and (not ns.recordDated or ns.recordDated(wRec, now)) then
                acceptCampaignPetition(db, deeds, key, deed, wRec, w.json, w.sender, me, myRank, roster)
            end
        end
    end
end

local function store(db)
    db.campaigns = db.campaigns or {}
    db.campaignDeeds = db.campaignDeeds or {}
    return db.campaigns, db.campaignDeeds
end

-- Keep a campaign record another character sent. Returns kind, key, or nil and the reason.
function ns.receiveCampaign(db, json, record, sender, me, roster)
    local senderMember = rosterLookup(roster, sender, me)
    local myMember = rosterLookup(roster, me, me)
    local senderRank = senderMember and senderMember.rank
    local myRank = myMember and myMember.rank
    local function isMe(name) return isMeName(roster, name, me) end
    local campaigns, deeds = store(db)
    local minified = ns.minify(json)
    if record.schema == "udl.campaign-operation" then
        local history = type(record.history) == "table" and record.history or {}
        -- A step of the history is a record of its own. Anything else in its place is refused.
        for _, step in ipairs(history) do if type(step) ~= "table" then return nil, "invalid campaign" end end
        local decider = #history > 0 and history[#history].reviewer or (record.authorization and record.authorization.reviewer)
        if senderRank ~= "Inner Council" or not ns.sameName(decider, sender) then return nil, "only Inner Council runs campaigns" end
        for _, key in ipairs({"createdAt", "leader", "start", "end"}) do
            if type(record[key]) ~= "string" then return nil, "invalid campaign" end
        end
        if not (validDay(record.start) and validDay(record["end"]) and record["end"] >= record.start) then
            return nil, "invalid campaign"
        end
        if not (VALID_CAMPAIGN[record.campaign] and STATE_INDEX[record.status] and #history == STATE_INDEX[record.status] - 1) then
            return nil, "invalid campaign"
        end
        local known = campaigns[record.createdAt]
        if known and STATE_INDEX[known.status] >= STATE_INDEX[record.status] then return "campaign", record.createdAt end
        campaigns[record.createdAt] = {json = minified, status = record.status, campaign = record.campaign,
            leader = record.leader, start = record.start, ["end"] = record["end"], objectives = record.objectives}
        return "campaign", record.createdAt
    elseif record.schema == "udl.campaign-assignment" then
        if senderRank ~= "Inner Council" or not (record.authorization and ns.sameName(record.authorization.reviewer, sender)) then
            return nil, "only Inner Council assigns campaign quests"
        end
        local quest = ns.catalog[record.questId]
        if not (quest and quest.category == "Campaign" and quest.campaign == record.campaign and quest.rank == record.rank) then
            return nil, "invalid assignment"
        end
        if not (isMe(record.character) or ((myRank == "Knight" or myRank == "Inner Council") and isMe(record.leader)) or myRank == "Inner Council") then
            return nil, "not for this character"
        end
        local key = assignmentKey(record)
        local deed = deeds[key] or {}
        deed.assignment, deed.character, deed.questId, deed.campaign, deed.leader = minified, record.character, record.questId, record.campaign, record.leader
        deed.operationCreatedAt = record.operationCreatedAt
        deeds[key] = deed
        applyWaitingCampaign(db, deeds, key, deed, me, myRank, roster, time())
        return "campaign-assignment", key
    elseif record.schema == "udl.campaign-petition" then
        local a = record.assignment
        if not (type(a) == "table" and ns.sameName(a.character, sender)) then return nil, "not the member's own campaign deed" end
        if not (((myRank == "Knight" or myRank == "Inner Council") and isMe(a.leader)) or myRank == "Inner Council") then return nil, "not for this character" end
        -- 0.267.0 (Decide 271): as with deed evidence, Inner Council keeps no campaign deed of a Recruit it has not admitted. The Knight who leads holds no admissions.
        if myRank == "Inner Council" and ns.unadmittedRecruit and ns.unadmittedRecruit(db, sender, roster) then return nil, "sender is a Recruit, not yet admitted" end
        -- The quest of the deed is a campaign quest of the catalog. A list or a number in its place is refused.
        local asked = type(a.questId) == "string" and ns.catalog[a.questId]
        if not (asked and asked.category == "Campaign" and type(a.campaign) == "string"
            and asked.campaign == a.campaign and asked.rank == a.rank
            and a.potentialFavor == asked.favor
            and type(a.operationCreatedAt) == "string" and a.operationCreatedAt ~= ""
            and type(record.evidence) == "string") then return nil, "invalid assignment" end
        if #minified > ns.WAITING_CAMPAIGN_MAX_BYTES then return nil, "campaign deed is too large" end
        local key = assignmentKey(a)
        local deed = deeds[key]
        if not deed then
            return queueWaiting(db, "waitingCampaignDeeds", key, sender, minified, time(), "campaign-petition-waiting", "campaign deed")
        end
        local kind, why = acceptCampaignPetition(db, deeds, key, deed, record, minified, sender, me, myRank, roster)
        if kind and type(db.waitingCampaignDeeds) == "table" then
            db.waitingCampaignDeeds[tostring(key) .. "|" .. tostring(sender):lower()] = nil
        end
        return kind, why
    elseif record.schema == "udl.campaign-witness" then
        local a = record.petition and record.petition.assignment
        if not (type(a) == "table" and record.role == "Knight" and sameMember(roster, record.reviewer, sender) and sameMember(roster, a.leader, sender)) then
            return nil, "only the appointed Knight testifies"
        end
        if myRank ~= "Inner Council" then return nil, "not for this character" end
        if senderRank ~= "Knight" and senderRank ~= "Inner Council" then return nil, "only the appointed Knight testifies" end
        if not (type(a.operationCreatedAt) == "string" and a.operationCreatedAt ~= ""
            and type(a.character) == "string" and a.character ~= ""
            and type(a.questId) == "string") then
            return nil, "invalid assignment"
        end
        local key = assignmentKey(a)
        local deed = deeds[key]
        if deed and deed.status == "Verified" then return nil, "campaign deed is already verified" end
        -- 0.228.0: the Knight this addon holds as the deed's leader testifies, and nobody else.
        if deed and not sameMember(roster, deed.leader, sender) then return nil, "only the appointed Knight testifies" end
        if not deed or not deed.petition then
            return queueWaiting(db, "waitingCampaignWitnesses", key, sender, minified, time(), "campaign-witness-waiting", "campaign witness")
        end
        deed.testimony = minified
        if type(db.waitingCampaignWitnesses) == "table" then
            db.waitingCampaignWitnesses[tostring(key) .. "|" .. tostring(sender):lower()] = nil
        end
        return "campaign-witness", key
    elseif record.schema == "udl.campaign-judgment" then
        local a = record.petition and record.petition.assignment
        local r = record.review
        if senderRank ~= "Inner Council" or not (type(r) == "table" and r.role == "Inner Council" and ns.sameName(r.reviewer, sender)) then
            return nil, "sender is not Inner Council"
        end
        if type(a) ~= "table" or not (record.status == "Verified" or record.status == "Revision required" or record.status == "Rejected") or record.favorAwarded ~= false then return nil, "invalid judgment" end
        if not (isMe(a.character) or ((myRank == "Knight" or myRank == "Inner Council") and isMe(a.leader)) or myRank == "Inner Council") then
            return nil, "not for this character"
        end
        local key = assignmentKey(a)
        -- 0.253.0: a judgment that comes late never undoes a newer one.
        if deeds[key] and ns.keptIsNewer(deeds[key].judgment, record, roster) then return "campaign-judgment", key end
        local deed = deeds[key] or {character = a.character, questId = a.questId, campaign = a.campaign, leader = a.leader,
            operationCreatedAt = a.operationCreatedAt}
        if ns.keptIsNewer(deed.judgment, record, roster) then return "campaign-judgment", key end
        local why = ns.undoRefused(deed.status, record, sender, roster, deed.credit or db.creditsIssued and db.creditsIssued["campaign|" .. key])
        if why then return nil, why end
        local petJson = ns.jsonPart(minified, "petition")
        local asgJson = petJson and ns.jsonPart(petJson, "assignment")
        local witJson = ns.jsonPart(minified, "testimony")
        if not deed.petition and petJson then deed.petition = petJson end
        if not deed.assignment and asgJson then deed.assignment = asgJson end
        if not deed.testimony and witJson then deed.testimony = witJson end
        deed.judgment, deed.status = minified, record.status
        local pkey = "campaign|" .. key
        if not deed.credit and db.pendingCredits and db.pendingCredits[pkey] and not ns.takenBack(deed.status) then
            deed.credit = db.pendingCredits[pkey].credit
            db.pendingCredits[pkey] = nil
        end
        deeds[key] = deed
        return "campaign-judgment", key
    elseif record.schema == "udl.favor-credit" and record.category == "Campaign" then
        local a = record.authorization
        local quest = ns.catalog[record.questId]
        if senderRank ~= "Inner Council" or not (type(a) == "table" and a.role == "Inner Council" and ns.sameName(a.reviewer, sender)) then
            return nil, "sender is not Inner Council"
        end
        if not (quest and quest.category == "Campaign" and quest.campaign == record.campaign and quest.rank == record.rank and record.favor == quest.favor) then return nil, "invalid Campaign Favor credit" end
        local key = assignmentKey(record)
        local deed = deeds[key]
        if isMe(record.character) then
            if not (deed and deed.status == "Verified") then return nil, "campaign deed not yet verified here" end
            if deed.credit then return "campaign-credit", key end
            deed.credit, deed.favor, deed.favorFor = minified, record.favor, me
            return "campaign-credit", key
        end
        if myRank == "Inner Council" then
            if deed and ns.takenBack(deed.status) then return nil, "the campaign deed is not verified now" end
            if deed then
                deed.credit = minified
            else
                db.pendingCredits = db.pendingCredits or {}
                db.pendingCredits["campaign|" .. key] = {character = record.character, rank = record.rank, questId = record.questId,
                    campaign = true, credit = minified, receivedAt = time()}
            end
            db.creditsIssued = db.creditsIssued or {}
            db.creditsIssued["campaign|" .. key] = true
            return "campaign-credit", key
        end
        return nil, "not for this character"
    end
    return nil, "unsupported record"
end

-- The member's Campaign Favor, kept apart from Path Favor.
function ns.campaignFavor(db, me, roster)
    local total = 0
    for _, deed in pairs(db.campaignDeeds or {}) do
        if deed.favor and (isMeName(roster, deed.character, me) or (not roster and deed.favorFor and ns.sameName(deed.favorFor, me))) then
            total = total + deed.favor
        end
    end
    return total
end
