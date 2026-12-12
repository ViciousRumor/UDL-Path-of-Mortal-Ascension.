-- Guild tools: the roster, Recruit activities and recruitment messages.
local _, ns = ...

local function trim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end

-- Roster ------------------------------------------------------------------------------------------
ns.ROSTER_FILTERS = {"All", "Recruit", "Initiate", "Squire", "Knight", "Inner Council", "Online"}
local ORDER = {["Inner Council"] = 1, Knight = 2, Squire = 3, Initiate = 4, Recruit = 5}

-- One line per guild member, with what this character's addon knows about them. Inner Council sees
-- time in rank, Mentor and Path progress from the records it holds; a Knight sees the Squires they mentor.
function ns.rosterRows(db, roster, viewerRank, filter, me)
    local mentees = {}
    for _, entry in pairs(db.received or {}) do
        if entry.asMentor and entry.character then mentees[tostring(entry.character):lower()] = entry.status or "Awaiting Inner Council" end
    end
    local rows = {}
    for name, m in pairs(roster) do
        local rank = m.rank or "Other"
        local keep = filter == nil or filter == "All" or (filter == "Online" and m.online) or filter == rank
        if keep then
            local row = {name = name, rank = rank, guildRank = m.rankName or rank, online = m.online, level = m.level,
                class = m.class, zone = m.zone, seat = m.seat}
            local member = db.members and db.members[name:lower()]
            if viewerRank == "Inner Council" then
                row.entry = member and member.entry
                row.recordRank = member and member.rank
                row.mentor = member and member.mentor
                if rank == "Initiate" or rank == "Squire" then
                    local r = ns.councilReadiness(db, name, rank)
                    local met = 0
                    for _, gate in ipairs(r.gates) do
                        if gate.ok then met = met + 1 end
                        if gate.name:find("^Oath Favor") then row.favor = gate.name:match("(%d+ / %d+)") end
                        if gate.name:find("^Minimum service") then row.service = gate.detail end
                    end
                    row.gates, row.gatesMet, row.ready = #r.gates, met, r.ready
                end
            end
            if mentees[name:lower()] then row.mentee = mentees[name:lower()] end
            rows[#rows+1] = row
        end
    end
    table.sort(rows, function(a, b)
        local oa, ob = ORDER[a.rank] or 9, ORDER[b.rank] or 9
        if oa ~= ob then return oa < ob end
        return a.name < b.name
    end)
    return rows
end

function ns.rosterLine(row)
    local parts = {row.name .. " · " .. row.rank}
    if row.seat then parts[#parts+1] = row.seat end
    if row.level then parts[#parts+1] = "level " .. row.level .. (row.class and (" " .. row.class) or "") end
    parts[#parts+1] = row.online and ("online" .. (row.zone and row.zone ~= "" and (" in " .. row.zone) or "")) or "offline"
    local line = table.concat(parts, " · ")
    local more = {}
    if row.entry then more[#more+1] = (row.recordRank or row.rank) .. " since " .. row.entry end
    if row.recordRank and row.recordRank ~= row.rank then
        more[#more+1] = "guild rank in game still " .. row.rank .. ": change it to " .. row.recordRank
    end
    if row.service then more[#more+1] = row.service end
    if row.mentor then more[#more+1] = "Mentor " .. row.mentor end
    if row.favor then more[#more+1] = "Oath Favor " .. row.favor end
    if row.gates then more[#more+1] = ("%d of %d requirements met%s"):format(row.gatesMet, row.gates, row.ready and " · ready for Inner Council" or "") end
    if row.mentee then more[#more+1] = "you mentor them · Path: " .. row.mentee end
    if #more > 0 then line = line .. "\n      " .. table.concat(more, " · ") end
    return line
end

-- Recruit activities -----------------------------------------------------------------------------
-- No Favor: Recruits earn none. A Knight or Inner Council member gives one; the Recruit reports back.
ns.RECRUIT_TEMPLATES = {
    {name = "Meet the Covenant", objectives = "Play alongside guild members and ask a Knight about UDL history, conduct and joining.",
        proof = "Knight or member testimony."},
    {name = "Stand with the Guild", objectives = "Join an agreed PvP, defense or dungeon outing appropriate to your level.",
        proof = "Participant testimony or event reference."},
    {name = "Aid a Guildmate", objectives = "Offer practical assistance to a guildmate with an agreed activity.",
        proof = "Recipient confirmation."},
}
local GIVERS = {Knight = true, ["Inner Council"] = true}

function ns.buildRecruitActivity(input)
    local recruit, knight = trim(input.recruit), trim(input.knight)
    local title, objectives, proof = trim(input.title), trim(input.objectives), trim(input.proof)
    assert(recruit ~= "", "Enter the Recruit's name")
    assert(title ~= "" and #title <= 200, "Choose or name the activity")
    assert(objectives ~= "" and #objectives <= 2000, "Describe the activity")
    assert(#proof <= 1000, "Keep the proof note shorter")
    local at = ns.timestamp(input.now)
    local id = ("RA-%s-%s"):format(recruit:lower(), at:gsub("[^%d]", ""))
    return "{" .. table.concat({
        '"schema":"udl.recruit-activity"', '"version":1', '"id":' .. ns.quote(id),
        '"recruit":' .. ns.quote(recruit), '"knight":' .. ns.quote(knight), '"title":' .. ns.quote(title),
        '"objectives":' .. ns.quote(objectives), '"proof":' .. ns.quote(proof), '"assignedAt":' .. ns.quote(at),
        '"favor":0', '"authority":"Voluntary activity, no Favor"',
    }, ",") .. "}"
end

function ns.buildRecruitReport(activityJson, recruit, report, now)
    local a = ns.decode(activityJson)
    assert(ns.sameName(a.recruit, recruit), "This activity is not yours")
    report = trim(report)
    assert(report ~= "" and #report <= 2000, "Describe what you did")
    return "{" .. table.concat({'"schema":"udl.recruit-report"', '"version":1', '"id":' .. ns.quote(a.id),
        '"recruit":' .. ns.quote(a.recruit), '"knight":' .. ns.quote(a.knight), '"report":' .. ns.quote(report),
        '"reportedAt":' .. ns.quote(ns.timestamp(now))}, ",") .. "}"
end

function ns.buildRecruitAck(activityJson, knight, note, now)
    local a = ns.decode(activityJson)
    return "{" .. table.concat({'"schema":"udl.recruit-ack"', '"version":1', '"id":' .. ns.quote(a.id),
        '"recruit":' .. ns.quote(a.recruit), '"knight":' .. ns.quote(trim(knight)), '"note":' .. ns.quote(trim(note)),
        '"acknowledgedAt":' .. ns.quote(ns.timestamp(now))}, ",") .. "}"
end

-- Who receives a Recruit activity record: the Recruit, the giver, and every Knight and Inner Council member.
function ns.recruitReaders(roster, me, recruit)
    local to = {}
    for name, m in pairs(roster) do
        if GIVERS[m.rank] and not ns.sameName(name, me) then to[name] = true end
    end
    if recruit and not ns.sameName(recruit, me) then to[ns.shortName(recruit)] = true end
    return to
end

function ns.receiveRecruit(db, json, record, sender, me, roster)
    local senderRank = roster[sender] and roster[sender].rank
    local myRank = roster[me] and roster[me].rank
    if record.version ~= 1 or type(record.id) ~= "string" or type(record.recruit) ~= "string" then return nil, "invalid record" end
    db.activities = db.activities or {}
    local mine = ns.sameName(record.recruit, me)
    if not (mine or GIVERS[myRank]) then return nil, "not for this character" end
    local entry = db.activities[record.id]
    if record.schema == "udl.recruit-activity" then
        if not (GIVERS[senderRank] and ns.sameName(record.knight, sender)) then return nil, "only Knights and Inner Council give activities" end
        if record.favor ~= 0 then return nil, "Recruit activities carry no Favor" end
        local recruitRank = roster[ns.shortName(record.recruit)] and roster[ns.shortName(record.recruit)].rank
        if recruitRank and recruitRank ~= "Recruit" then return nil, "only Recruits receive Recruit activities" end
        if entry then return "activity", record.id end
        db.activities[record.id] = {json = ns.minify(json), recruit = record.recruit, knight = record.knight,
            title = record.title, objectives = record.objectives, proof = record.proof, assignedAt = record.assignedAt}
        return "activity", record.id
    end
    if not entry then return nil, "no such activity here" end
    if record.schema == "udl.recruit-report" then
        if not ns.sameName(record.recruit, sender) then return nil, "not the Recruit's own report" end
        entry.report, entry.reportedAt = record.report, record.reportedAt
        return "activity-report", record.id
    elseif record.schema == "udl.recruit-ack" then
        if not (GIVERS[senderRank] and ns.sameName(record.knight, sender)) then return nil, "only Knights and Inner Council acknowledge" end
        entry.ack, entry.ackBy, entry.ackNote = record.acknowledgedAt, record.knight, record.note
        return "activity-ack", record.id
    end
    return nil, "unsupported record"
end

-- Recruitment messages ---------------------------------------------------------------------------
-- Starting lines in the guild's voice; Inner Council may replace them. Each fits one chat message.
ns.RECRUITMENT = {
    {channel = "Yell", topic = "General", text = "<Undead Lords> recruits! A guild since October 1994. PvP, raids, dungeons and roleplay in the service of Myrkul. Whisper me for an invitation."},
    {channel = "Yell", topic = "PvP", text = "The Undead Lords hunt in the battlegrounds and the open world. Fight beside us. Whisper me to join <Undead Lords>."},
    {channel = "General", topic = "General", text = "<Undead Lords>, a guild since October 1994, seeks the bold and the damned. Dungeons, raids, battlegrounds and world PvP, with roleplay in the shadow of Myrkul. Guildmates protected, agreements honored. Whisper me."},
    {channel = "General", topic = "Roleplay", text = "Roleplayers: <Undead Lords> keeps a living covenant of Myrkul, Lord of the Dead. Ranks from Recruit to Knight are earned by deeds, with story and ceremony along the way. Whisper me for an invitation."},
    {channel = "Trade", topic = "Raids and dungeons", text = "<Undead Lords> runs scheduled dungeons and raids with sign-ups in game, steady groups and fair loot. A guild since October 1994. Whisper me for an invitation."},
    {channel = "Trade", topic = "PvP", text = "<Undead Lords> PvP: organized battlegrounds and world raids, every deed recorded in the Black Ledger. Founded 1994. Whisper me to join the hunt."},
}
ns.RECRUITMENT_COOLDOWN = 60

-- The chat channel number for General or Trade, if this character has joined it.
function ns.findChannel(name, getChannelName)
    for i = 1, 20 do
        local id, channel = getChannelName(i)
        if id and id > 0 and type(channel) == "string" and channel:lower():find("^" .. name:lower()) then return id end
    end
end
