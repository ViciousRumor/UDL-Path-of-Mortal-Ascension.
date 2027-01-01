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
    if viewerRank == "Knight" or viewerRank == "Inner Council" then
        for _, entry in pairs(db.received or {}) do
            if entry.asMentor and entry.character then mentees[tostring(entry.character):lower()] = entry.status or "Awaiting Inner Council" end
        end
    end
    local mainCache, altsByMain, attendedCounts
    if ns.addonStatus then
        mainCache, altsByMain, attendedCounts = {}, {}, {}
        local function cachedMain(n)
            local k = tostring(n or ""):gsub("%-.*$", ""):lower()
            local m = mainCache[k]
            if m == nil then m = ns.mainOf(db, n); mainCache[k] = m end
            return m
        end
        for _, h in pairs(db.hellos or {}) do
            if type(h) == "table" and type(h.character) == "string" and h.main then
                local m = cachedMain(h.character)
                if not ns.sameName(m, h.character) then
                    local mk = m:gsub("%-.*$", ""):lower()
                    altsByMain[mk] = altsByMain[mk] or {}
                    altsByMain[mk][#altsByMain[mk] + 1] = h.character
                end
            end
        end
        for _, list in pairs(altsByMain) do table.sort(list) end
        local today = ns.timestamp and ns.timestamp():sub(1, 10) or nil
        local cutoff = today and ns.shiftDay and ns.HALL_KEEP_DAYS and ns.shiftDay(today, -ns.HALL_KEEP_DAYS) or ""
        for id, a in pairs(db.attendance or {}) do
            if type(a) ~= "table" or type(a.startsAt) ~= "string" or a.startsAt:sub(1, 10) < cutoff then
                db.attendance[id] = nil
            elseif type(a.names) == "table" then
                local counted = {}
                for _, n in pairs(a.names) do
                    local mk = cachedMain(n):gsub("%-.*$", ""):lower()
                    if not counted[mk] then counted[mk] = true; attendedCounts[mk] = (attendedCounts[mk] or 0) + 1 end
                    local nk = tostring(n):gsub("%-.*$", ""):lower()
                    if not counted[nk] then counted[nk] = true; attendedCounts[nk] = (attendedCounts[nk] or 0) + 1 end
                end
            end
        end
    end
    local rows = {}
    for name, m in pairs(roster) do
        local rank = m.rank or "Other"
        local keep = filter == nil or filter == "All" or (filter == "Online" and m.online) or filter == rank
        if keep then
            local row = {name = name, rank = rank, guildRank = m.rankName or rank, online = m.online, level = m.level,
                class = m.class, zone = m.zone, seat = m.seat, unlisted = m.unlisted, duplicate = m.duplicate,
                display = m.display, classFile = m.classFile, daysAway = m.daysAway}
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
            -- Their Black Ledger, their main or alts, and the guild events the game recorded them at.
            if ns.addonStatus then
                row.addon = ns.addonStatus(db, name, ns.ADDON_VERSION) or false
                local nk = name:gsub("%-.*$", ""):lower()
                local main = mainCache[nk]
                if main == nil then main = ns.mainOf(db, name); mainCache[nk] = main end
                if not ns.sameName(main, name) then row.main = main end
                local alts = altsByMain[nk]
                if alts and #alts > 0 then row.alts = alts end
                if not row.main then row.attended = attendedCounts[nk] or 0 end
            end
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

-- What the addon knows about a member beyond the roster columns, item by item.
function ns.rosterDetail(row)
    local more = {}
    -- 0.268.0 (Decide 285): one member's rank reads Officer or Arch Lich, never the name of the body.
    if row.entry then more[#more+1] = ns.rankShown(row.recordRank or row.rank, row.seat) .. " since " .. ns.displayDate(row.entry) end
    if row.recordRank and row.recordRank ~= row.rank then
        more[#more+1] = "guild rank in game still " .. ns.rankShown(row.rank, row.seat) .. ": change it to " .. ns.rankShown(row.recordRank, row.seat)
    end
    if row.service then more[#more+1] = row.service end
    if row.mentor then more[#more+1] = "Mentor " .. row.mentor end
    if row.favor then more[#more+1] = "Oath Favor " .. row.favor end
    if row.gates then more[#more+1] = ("%d of %d requirements met%s"):format(row.gatesMet, row.gates, row.ready and " - ready for Inner Council" or "") end
    if row.mentee then more[#more+1] = "you mentor them - Path: " .. row.mentee end
    if row.duplicate then more[#more+1] = "another guild member shares this name: no seat for either"
    elseif row.unlisted then more[#more+1] = "holds the " .. row.unlisted .. " rank but is not on the sealed seat list: no seat" end
    if row.main then more[#more+1] = "alt of " .. row.main end
    if row.alts then more[#more+1] = "alts: " .. table.concat(row.alts, ", ") end
    if row.attended and row.attended > 0 then more[#more+1] = "guild events attended: " .. row.attended end
    return more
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
    local parts = {
        '"schema":"udl.recruit-activity"', '"version":1', '"id":' .. ns.quote(id),
        '"recruit":' .. ns.quote(recruit), '"knight":' .. ns.quote(knight), '"title":' .. ns.quote(title),
        '"objectives":' .. ns.quote(objectives), '"proof":' .. ns.quote(proof), '"assignedAt":' .. ns.quote(at),
        '"favor":0', '"authority":"Voluntary activity, no Favor"',
    }
    -- 0.257.0: a day the Knight named, or none. Without one the record is what it always was.
    if input.due ~= nil and input.due ~= "" then
        assert(ns.dayOk(input.due), "Pick the day from the list, or leave it empty")
        assert(input.due >= (input.today or at:sub(1, 10)), "Pick today or a later day, or leave it empty")
        assert(ns.dueFits(input.due, at), "Pick a day within a year, or leave it empty")
        parts[#parts + 1] = '"due":' .. ns.quote(input.due)
    end
    return "{" .. table.concat(parts, ",") .. "}"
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

ns.ACTIVITIES_MOST = 200
function ns.receiveRecruit(db, json, record, sender, me, roster)
    local senderRank = roster[sender] and roster[sender].rank
    local myRank = roster[me] and roster[me].rank
    if record.version ~= 1 or type(record.id) ~= "string" or record.id == "" or #record.id > 80 or type(record.recruit) ~= "string" then return nil, "invalid record" end
    db.activities = db.activities or {}
    local mine = ns.sameName(record.recruit, me)
    if not (mine or GIVERS[myRank]) then return nil, "not for this character" end
    local entry = db.activities[record.id]
    if record.schema == "udl.recruit-activity" then
        if not (GIVERS[senderRank] and ns.sameName(record.knight, sender)) then return nil, "only Knights and Inner Council give activities" end
        if record.favor ~= 0 then return nil, "Recruit activities carry no Favor" end
        if type(record.title) ~= "string" or #record.title > 200
            or (record.objectives ~= nil and (type(record.objectives) ~= "string" or #record.objectives > 2000))
            or (record.proof ~= nil and (type(record.proof) ~= "string" or #record.proof > 1000)) then
            return nil, "invalid record"
        end
        local rm = ns.rosterEntry and ns.rosterEntry(roster, record.recruit) or roster[ns.shortName(record.recruit)]
        local recruitRank = rm and rm.rank
        if recruitRank and recruitRank ~= "Recruit" then return nil, "only Recruits receive Recruit activities" end
        -- 0.257.0: a day that is no day, or far from the day it was given, is refused with its activity.
        if record.due ~= nil and not ns.dueFits(record.due, record.assignedAt) then return nil, "the day named is not a day" end
        if entry then return "activity", record.id end
        db.activities[record.id] = {json = ns.minify(json), recruit = record.recruit, knight = record.knight,
            title = record.title, objectives = record.objectives, proof = record.proof, assignedAt = record.assignedAt, due = record.due}
        local rows = {}
        for id, a in pairs(db.activities) do
            if type(a) == "table" and ns.sameName(a.knight, sender) then
                rows[#rows + 1] = {at = tostring(a.assignedAt or ""), key = id, drop = function() db.activities[id] = nil end}
            end
        end
        ns.newestStay(rows, ns.ACTIVITIES_MOST)
        return "activity", record.id
    end
    if not entry then return nil, "no such activity here" end
    if record.schema == "udl.recruit-report" then
        if not (ns.sameName(record.recruit, sender) and ns.sameName(entry.recruit, sender)) then return nil, "not the Recruit's own report" end
        if type(record.report) ~= "string" or trim(record.report) == "" or #record.report > 2000
            or type(record.reportedAt) ~= "string" or #record.reportedAt > 40 then
            return nil, "invalid record"
        end
        entry.report, entry.reportedAt = record.report, record.reportedAt
        return "activity-report", record.id
    elseif record.schema == "udl.recruit-ack" then
        if not (GIVERS[senderRank] and ns.sameName(record.knight, sender)) then return nil, "only Knights and Inner Council acknowledge" end
        if type(record.acknowledgedAt) ~= "string" or #record.acknowledgedAt > 40
            or (record.note ~= nil and (type(record.note) ~= "string" or #record.note > 1000)) then
            return nil, "invalid record"
        end
        if entry.ack and entry.ack >= record.acknowledgedAt then return "activity-ack", record.id end
        entry.ack, entry.ackBy, entry.ackNote = record.acknowledgedAt, record.knight, record.note
        return "activity-ack", record.id
    end
    return nil, "unsupported record"
end

-- Recruitment messages ---------------------------------------------------------------------------
-- Starting lines in the guild's voice; Inner Council may replace them. Each fits one chat message.
-- Ten messages. The first seven are the wording the owner approved (December 15, 2026). The last stays
-- blank until a member writes their own or Inner Council seals the guild's wording.
ns.RECRUITMENT = {
    {channel = "General", topic = "The Call of Myrkul", text = "<Undead Lords> is recruiting. A guild of PvP and dark roleplay since 1994, now on WoW Forever. We serve Myrkul, keep a strict hierarchy and earn every rank. Whisper me to begin as a Recruit."},
    {channel = "Trade", topic = "Since 1994", text = "<Undead Lords> has served Myrkul since 1994, from Ultima Online to Shadowbane to WoW Forever. We want competitive PvPers who enjoy roleplay. Everyone starts at the bottom and climbs by deeds. Whisper me."},
    {channel = "General", topic = "Roleplay", text = "Neutral evil roleplay with real stakes. <Undead Lords> are servants of Myrkul, Lord of Bones, with ranks, rites and a long history. In-character rivals, out-of-character friends. Whisper me to learn more."},
    {channel = "Trade", topic = "The Path", text = "Want progression that means something? In <Undead Lords> you rise from Recruit to Initiate, Squire and Knight through quests, deeds and a Mentor. The Black Ledger tracks your Path. Whisper me."},
    {channel = "General", topic = "Dungeons and raids", text = "<Undead Lords> runs dungeons and raids as a guild, with roles, plans and leaders who teach. Bring your class, we bring the group. PvP and roleplay too. Whisper me to join."},
    {channel = "General", topic = "New players", text = "New to WoW Forever? <Undead Lords> welcomes players who want to learn. A Knight guides you from your first week, and guildmates help you level and gear. Whisper me to start as a Recruit."},
    {channel = "Trade", topic = "Bounty hunters", text = "<Undead Lords> keeps a Most Wanted list and hunts it. If you like tracking enemies across the world and collecting on bounties, we want you. PvP, roleplay and the dead behind you. Whisper me."},
    -- 0.156.0: the owner's wording of December 22, 2026. The guild nights go in by themselves, before Whisper me (Ads.lua).
    {channel = "General", topic = "Ride with us", text = "Horde RP PVP, US. <Undead Lords> fights as a guild: world PvP, battlegrounds, dungeons and raids. New to roleplay is fine. Whisper me and ride with us once before you join."},
    {channel = "General", topic = "Earn your rank", text = "<Undead Lords>, Horde RP PVP, US. PvP first, with dark roleplay, dungeons and raids. Serving Myrkul since 1994. Everyone starts as a Recruit and earns rank by deeds. Whisper me with any question."},
    {channel = "General", topic = "Message 10", text = ""},
}
-- Where a recruitment message can be posted: General, Trade, Looking for Group, a yell, your party or your raid.
ns.RECRUIT_CHANNELS = {{key = "General", label = "General", channel = "General"}, {key = "Trade", label = "Trade", channel = "Trade"},
    {key = "LFG", label = "LFG", channel = "LookingForGroup"}, {key = "Yell", label = "Yell", chat = "YELL"},
    {key = "Party", label = "Party", chat = "PARTY"}, {key = "Raid", label = "Raid", chat = "RAID"}}
ns.RECRUITMENT_COOLDOWN = 60

-- Inner Council may replace the lines for the whole guild. That is an approval: the Arch Lich and two
-- Officers seal it (Seal.lua). Each sealer's addon then announces the lines on the guild channel, and a
-- member's addon adopts them only when the Arch Lich and two Officers have each announced the same lines.
local CHANNELS = {Yell = true, General = true, Trade = true}
function ns.checkLines(lines)
    assert(type(lines) == "table" and #lines >= 1 and #lines <= 12, "Between 1 and 12 lines")
    for _, l in ipairs(lines) do
        assert(type(l) == "table" and CHANNELS[l.channel] and type(l.text) == "string" and (#l.text == 0 or #l.text >= 10) and #l.text <= 255
            and type(l.topic) == "string" and #l.topic <= 40, "A line must be blank or 10 to 255 characters, for Yell, General or Trade")
    end
    return lines
end
function ns.buildRecruitmentLines(lines, approver, reference, clock)
    ns.checkLines(lines)
    reference = trim(reference)
    assert(reference ~= "" and #reference <= 200, "Enter the Black Ledger reference")
    local parts = {}
    for _, l in ipairs(lines) do
        parts[#parts+1] = '{"channel":' .. ns.quote(l.channel) .. ',"topic":' .. ns.quote(l.topic) .. ',"text":' .. ns.quote(l.text) .. "}"
    end
    return "{" .. table.concat({'"schema":"udl.recruitment-lines"', '"version":1', '"lines":[' .. table.concat(parts, ",") .. "]",
        '"approver":' .. ns.quote(trim(approver)), '"reference":' .. ns.quote(reference),
        '"updatedAt":' .. ns.quote(ns.timestamp(clock))}, ",") .. "}"
end
local function pruneLinesVotes(db)
    if type(db.linesVotes) ~= "table" then return end
    local rows = {}
    for k, v in pairs(db.linesVotes) do
        if type(v) ~= "table" or (db.recruitLinesAt and type(v.at) == "string" and v.at <= db.recruitLinesAt) then
            db.linesVotes[k] = nil
        else
            rows[#rows + 1] = {at = tostring(v.at or ""), key = tostring(k), drop = function() db.linesVotes[k] = nil end}
        end
    end
    ns.newestStay(rows, 20)
end
local function adoptLines(db, json, record)
    if db.recruitLinesAt and db.recruitLinesAt >= record.updatedAt then return "recruitment-lines-old", record.updatedAt end
    local lines = {}
    for _, l in ipairs(record.lines) do lines[#lines+1] = {channel = l.channel, topic = l.topic, text = l.text} end
    db.recruitLines, db.recruitLinesAt, db.recruitLinesJson = lines, record.updatedAt, ns.minify(json)
    pruneLinesVotes(db)
    return "recruitment-lines", ns.minify(json)
end
function ns.receiveRecruitmentLines(db, json, record, sender, me, roster, sealed)
    if record.version ~= 1 or type(record.updatedAt) ~= "string" or not pcall(ns.checkLines, record.lines) then
        return nil, "invalid recruitment lines"
    end
    if sealed then return adoptLines(db, json, record) end
    -- An announcement: counts only from the Arch Lich or an Officer, and only once three seats agree.
    local seat = roster[sender] and roster[sender].rank == "Inner Council" and roster[sender].seat
    if seat ~= "Arch Lich" and seat ~= "Officer" then return nil, "sender is not the Arch Lich or an Officer" end
    if db.recruitLinesAt and record.updatedAt <= db.recruitLinesAt then return "recruitment-lines-old", record.updatedAt end
    db.linesVotes = db.linesVotes or {}
    local minJson = ns.minify(json)
    local key = ns.fingerprint(minJson)
    local vote = db.linesVotes[key] or {json = minJson, at = record.updatedAt, sealers = {}}
    if vote.json ~= minJson then return nil, "conflicting record" end
    vote.at = vote.at or record.updatedAt
    vote.sealers[tostring(sender)] = seat
    db.linesVotes[key] = vote
    if not ns.sealsComplete(vote, roster) then
        pruneLinesVotes(db)
        return "recruitment-lines-vote", key
    end
    db.linesVotes[key] = nil
    local kind, reason = adoptLines(db, json, record)
    return kind == "recruitment-lines" and "recruitment-lines-adopted" or kind, reason
end

-- The chat channel number for General or Trade, if this character has joined it.
function ns.findChannel(name, getChannelName)
    for i = 1, 20 do
        local id, channel = getChannelName(i)
        if id and id > 0 and type(channel) == "string" and channel:lower():find("^" .. name:lower()) then return id end
    end
end
