-- The guild's common life: Guild News, polls, calls to arms, standings, a Recruit's first steps, who needs
-- looking after, and Inner Council's private notes and sealed conduct warnings. Records are kept only
-- from the character the game confirms sent them.
local _, ns = ...

local function trim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end
local function key(name) return tostring(name or ""):gsub("%-.*$", ""):lower() end
ns.NEWS_KEEP = 100

-- Guild News -----------------------------------------------------------------------------------------
-- An item: {key, kind, text, at, subject}. Items made by this addon from records it holds, or announced
-- by Inner Council for records only Inner Council holds (admissions, promotions, verified deeds).
ns.NEWS_KINDS = {joined = "Joined", promotion = "Promotion", admission = "Admission", deed = "Deed", knighting = "Knighting",
    bounty = "Bounty", event = "Event", notice = "Notice", poll = "Poll", promoted = "Promoted", demoted = "Demoted",
    level60 = "Level 60", left = "Left", anniversary = "Anniversary", birthday = "Birthday"}
function ns.addNews(db, item)
    db.news = db.news or {}
    for _, n in ipairs(db.news) do if n.key == item.key then return false end end
    table.insert(db.news, 1, {key = item.key, kind = item.kind, text = item.text, at = item.at or ns.timestamp(), subject = item.subject,
        class = item.class})
    table.sort(db.news, function(a, b) return tostring(a.at or "") > tostring(b.at or "") end)
    while #db.news > ns.NEWS_KEEP do table.remove(db.news) end
    return true
end
function ns.buildNews(item, by, clock)
    return "{" .. table.concat({'"schema":"udl.news"', '"version":1', '"key":' .. ns.quote(item.key), '"kind":' .. ns.quote(item.kind),
        '"text":' .. ns.quote(item.text), '"subject":' .. ns.quote(item.subject or ""), '"by":' .. ns.quote(by),
        '"at":' .. ns.quote(item.at or ns.timestamp(clock))}, ",") .. "}"
end
-- The line an Officer may post in guild chat for a news item.
function ns.newsAnnouncement(n)
    if n.kind == "joined" then return "Welcome to <Undead Lords>, " .. tostring(n.subject) .. "! Type /blackledger to begin your Path." end
    return "<Undead Lords> " .. tostring(n.text)
end
-- What changed on the guild roster since this addon last looked: who joined, who left, whose guild rank
-- went up or down, and who reached level 60. The first roster only remembers who is there. A member
-- counts as gone only after two reads at least a minute apart, and never while the roster looks partly
-- loaded, so a slow roster never reports the guild leaving.
function ns.rosterChanges(db, roster, nowSeconds)
    local out = {joined = {}, left = {}, promoted = {}, demoted = {}, leveled = {}}
    local present, count = {}, 0
    for name, m in pairs(roster) do
        present[key(name)] = name
        if m.display then present[key(m.display)] = name end
        count = count + 1
    end
    if count == 0 then return out end
    db.memberState = db.memberState or {}
    -- Once: undo 0.29.0's first-name roster, which made existing members look new.
    if not db.rosterFix29 and db.knownMembers then
        db.rosterFix29 = true
        local function hasFull(first)
            for k in pairs(present) do if k:sub(1, #first + 1) == first .. " " then return true end end
        end
        for k in pairs(db.knownMembers) do if not k:find(" ", 1, true) and hasFull(k) then db.knownMembers[k] = nil end end
        for i = #(db.news or {}), 1, -1 do
            local n = db.news[i]
            local subj = key(n.subject)
            if n.kind == "joined" and subj ~= "" and not subj:find(" ", 1, true) and hasFull(subj) then table.remove(db.news, i) end
        end
    end
    local first = not db.knownMembers
    db.knownMembers = db.knownMembers or {}
    for name, m in pairs(roster) do
        local k = key(name)
        local known = db.knownMembers[k] or (m.display and db.knownMembers[key(m.display)])
        if not known and not first then out.joined[#out.joined+1] = name end
        db.knownMembers[k] = true
        if m.display then db.knownMembers[key(m.display)] = nil; db.knownMembers[k] = true end
        local st = db.memberState[k]
        if st then
            if type(st.index) == "number" and type(m.index) == "number" and st.index ~= m.index then
                local list = m.index < st.index and out.promoted or out.demoted
                list[#list+1] = {name = name, from = st.rankName, to = m.rankName}
            end
            if tonumber(st.level) and tonumber(m.level) and st.level < 60 and m.level >= 60 then out.leveled[#out.leveled+1] = name end
        end
        db.memberState[k] = {index = m.index, rankName = m.rankName, level = m.level, class = m.classFile or m.class}
    end
    -- Leaving: only with a roster at least four-fifths the size of the guild this addon knew.
    local knownCount = 0
    for _ in pairs(db.knownMembers) do knownCount = knownCount + 1 end
    db.missing = db.missing or {}
    for k in pairs(db.missing) do if present[k] then db.missing[k] = nil end end
    if count >= knownCount * 0.8 then
        for k in pairs(db.knownMembers) do
            if not present[k] then
                local miss = db.missing[k] or {since = nowSeconds or 0, reads = 0}
                miss.reads = miss.reads + 1
                db.missing[k] = miss
                if miss.reads >= 2 and (nowSeconds or 0) - miss.since >= 60 then
                    local st = db.memberState[k] or {}
                    out.left[#out.left+1] = {name = k, class = st.class}
                    db.knownMembers[k], db.memberState[k], db.missing[k] = nil, nil, nil
                end
            end
        end
    end
    -- 0.228.0: most of the guild "joining" at once is a roster that only now came in whole, not news.
    if #out.joined > 20 and #out.joined * 2 > count then out.joined = {} end
    table.sort(out.joined)
    return out
end
-- New guild members, from the roster compared with the last one this addon saw. The first roster only
-- remembers who is there.

-- Polls ----------------------------------------------------------------------------------------------
-- Advisory votes: an Officer or the Arch Lich asks; each person votes once (their alts count as them).
local function letters(text)
    local _, count = text:gsub("[^\128-\191]", "")
    return count
end
function ns.buildPoll(input)
    local q = trim(input.question)
    assert(q ~= "" and letters(q) <= 200, "Write the question (up to 200 letters)")
    local options = {}
    for o in tostring(input.options or ""):gmatch("[^,;\n]+") do
        local t = trim(o)
        assert(letters(t) <= 40, "Write each choice in up to 40 letters")
        if t ~= "" then options[#options+1] = ns.quote(t) end
    end
    assert(#options >= 2 and #options <= 6, "Give two to six choices, separated by commas")
    local at = type(input.postedAt) == "string" and input.postedAt or ns.timestamp(input.clock)
    local closedAt = input.closed and ns.timestamp(input.clock) or nil
    local id = input.id or ("PL-%s-%s"):format(key(input.by), at:gsub("[^%d]", ""))
    return "{" .. table.concat({'"schema":"udl.poll"', '"version":1', '"id":' .. ns.quote(id), '"question":' .. ns.quote(q),
        '"options":[' .. table.concat(options, ",") .. "]", '"by":' .. ns.quote(input.by), '"postedAt":' .. ns.quote(at),
        '"closed":' .. (input.closed and "true" or "false") .. (closedAt and (',"closedAt":' .. ns.quote(closedAt)) or "")}, ",") .. "}"
end
function ns.closePoll(p, clock)
    local opts = {}
    for _, o in ipairs(p.options) do opts[#opts+1] = o end
    return ns.buildPoll({id = p.id, question = p.question, options = table.concat(opts, ","), by = p.by, postedAt = p.postedAt, closed = true, clock = clock})
end
function ns.buildVote(pollId, voter, choice, clock, previous)
    local stamp = ns.timestamp(clock)
    -- A second click in the same second sorts after the first, even on an older client.
    if previous and previous:sub(1, 19) == stamp:sub(1, 19) then
        local ms = tonumber(previous:match("%.(%d%d%d)Z$")) or 0
        assert(ms < 999, "Try again in a moment")
        stamp = stamp:sub(1, 19) .. (".%03dZ"):format(ms + 1)
    end
    return "{" .. table.concat({'"schema":"udl.vote"', '"version":1', '"pollId":' .. ns.quote(pollId), '"voter":' .. ns.quote(voter),
        '"choice":' .. tonumber(choice), '"votedAt":' .. ns.quote(stamp)}, ",") .. "}"
end
-- Results by choice, counting each person once (their latest vote on any of their characters).
function ns.pollResults(db, poll)
    local counts, byPerson = {}, {}
    for i = 1, #poll.options do counts[i] = 0 end
    local cutoff = poll.closed and type(poll.closedAt) == "string" and poll.closedAt or nil
    for voter, v in pairs(db.votes and db.votes[poll.id] or {}) do
        if not cutoff or tostring(v.votedAt or "") <= cutoff then
            local person = key(ns.mainOf(db, voter))
            if not byPerson[person] or byPerson[person].votedAt < v.votedAt then byPerson[person] = v end
        end
    end
    local total = 0
    for _, v in pairs(byPerson) do
        if counts[v.choice] then counts[v.choice] = counts[v.choice] + 1; total = total + 1 end
    end
    return counts, total
end
function ns.polls(db)
    local rows = {}
    for _, p in pairs(db.polls or {}) do rows[#rows+1] = p end
    table.sort(rows, function(a, b)
        if a.closed ~= b.closed then return not a.closed end
        return tostring(a.postedAt or "") > tostring(b.postedAt or "")
    end)
    return rows
end

-- Call to arms ---------------------------------------------------------------------------------------
-- A member under attack asks the guild for help: where they are, kept for five minutes.
ns.CALL_LASTS = 300
function ns.buildCall(by, zone, pos, clock, enemyLevel)
    return "{" .. table.concat({'"schema":"udl.call"', '"version":1', '"by":' .. ns.quote(by), '"zone":' .. ns.quote(zone or ""),
        '"mapID":' .. (pos and pos.mapID or 0), '"x":' .. (pos and pos.x or 0), '"y":' .. (pos and pos.y or 0),
        '"enemyLevel":' .. math.max(0, math.floor(tonumber(enemyLevel) or 0)), '"at":' .. ns.quote(ns.timestamp(clock))}, ",") .. "}"
end

-- Standings ------------------------------------------------------------------------------------------
-- Only members who choose to appear. Each board is built from records every addon holds: bounties
-- claimed, guild events attended, and the Path progress each member's own hello shares.
function ns.standings(db, today)
    local opted = {}
    for k, h in pairs(db.hellos or {}) do if h.standings then opted[k] = h end end
    local function board(score)
        local rows = {}
        for k, h in pairs(opted) do
            local main = key(ns.mainOf(db, h.character))
            if main == k then
                local v, text = score(h)
                if v and v > 0 then rows[#rows+1] = {name = h.character, value = v, text = text} end
            end
        end
        table.sort(rows, function(a, b) if a.value ~= b.value then return a.value > b.value end return a.name < b.name end)
        return rows
    end
    local claims = {}
    for _, b in pairs(db.bounties or {}) do
        local c = b.claim and b.claims and b.claims[b.claim]
        if c then local m = key(ns.mainOf(db, c.hunter)); claims[m] = (claims[m] or 0) + 1 end
    end
    return {
        bounties = board(function(h) local n = claims[key(h.character)] or 0; return n, n .. (n == 1 and " bounty" or " bounties") end),
        attendance = board(function(h) local n = #ns.attendedBy(db, h.character, today); return n, n .. (n == 1 and " event" or " events") end),
        path = board(function(h)
            local p = h.progress
            if type(p) ~= "string" then return nil end
            local have, need = p:match("(%d+)/(%d+)")
            if not have then return nil end
            return math.floor(tonumber(have) * 100 / math.max(1, tonumber(need))), p
        end),
    }
end

ns.ARMS_GAP = 30   -- seconds between two calls to arms of one member
-- A Recruit's first steps ----------------------------------------------------------------------------
-- Each is found from what the addon already sees; none awards Favor.
ns.FIRST_STEPS = {
    {key = "handbook", text = "Read the first three sections of the Handbook"},
    {key = "event", text = "Sign up for a guild event on the Calendar"},
    {key = "map", text = "Find your guildmates on the Guild Map"},
    {key = "activity", text = "Meet a Knight: report a Recruit activity, if one was given to you"},
    {key = "report", text = "Publish your first weekly Progress Report"},
    {key = "notices", text = "Read the Guild Notices"},
}
function ns.firstSteps(db, me)
    local done = db.firstSteps or {}
    local mine = tostring(me):lower()
    local read = 0
    for i = 1, 3 do if db.handbookRead and db.handbookRead[i] then read = read + 1 end end
    local auto = {handbook = read >= 3, map = done.map, notices = done.notices}
    for _, list in pairs(db.signups or {}) do if list[mine] then auto.event = true end end
    for _, a in pairs(db.activities or {}) do if ns.sameName(a.recruit, me) and a.report then auto.activity = true end end
    for _, c in pairs(db.chronicles or {}) do if ns.sameName(c.character, me) and c.json then auto.report = true end end
    local rows, count = {}, 0
    for _, step in ipairs(ns.FIRST_STEPS) do
        local ok = auto[step.key] and true or false
        if ok then count = count + 1 end
        rows[#rows+1] = {text = step.text, done = ok}
    end
    return rows, count, #ns.FIRST_STEPS
end

-- Who needs looking after (Inner Council) -----------------------------------------------------------
-- Members away for two weeks, Paths with nothing new for three, and weekly reports overdue.
function ns.watchList(db, roster, nowSeconds, today)
    nowSeconds = tonumber(nowSeconds) or time()
    local away, stalled, overdue = {}, {}, {}
    for name, m in pairs(roster) do
        if m.daysAway and m.daysAway >= 14 then away[#away+1] = {name = name, days = m.daysAway, rank = m.rank} end
    end
    local lastWeek = ns.chronicleWeek(ns.weekStart(nowSeconds) - 43200)
    local todayMin = today and ns.whenToMinutes(today .. " 00:00") or 0
    local todayDays = todayMin > 0 and math.floor(todayMin / 1440) or nil
    for name, m in pairs(roster) do
        if m.rank == "Initiate" or m.rank == "Squire" or m.rank == "Recruit" then
            local latest
            for _, c in pairs(db.chronicles or {}) do
                if ns.sameName(c.character, name) and (not latest or c.week > latest) then latest = c.week end
            end
            if not latest or latest < lastWeek then overdue[#overdue+1] = {name = name, last = latest} end
        end
        if m.rank == "Initiate" or m.rank == "Squire" then
            -- Days since their latest deed evidence reached Inner Council, or since they entered the rank.
            local days
            for _, p in pairs(db.petitions or {}) do
                if ns.sameName(p.character, name) and tonumber(p.receivedAt) then
                    local d = math.floor((nowSeconds - tonumber(p.receivedAt)) / 86400)
                    if not days or d < days then days = d end
                end
            end
            local member = db.members and db.members[name:lower()]
            if not days and type(member) == "table" and type(member.entry) == "string" and todayDays then
                local entryMin = ns.whenToMinutes(member.entry:sub(1, 10) .. " 00:00")
                if entryMin > 0 then days = todayDays - math.floor(entryMin / 1440) end
            end
            if days and days >= 21 then stalled[#stalled+1] = {name = name, days = days, rank = m.rank} end
        end
    end
    table.sort(away, function(a, b) return a.days > b.days end)
    table.sort(stalled, function(a, b) return a.days > b.days end)
    table.sort(overdue, function(a, b) return a.name < b.name end)
    return away, stalled, overdue
end

-- Inner Council's private notes, and sealed conduct warnings --------------------------------------
function ns.buildCouncilNote(input)
    local text = trim(input.text)
    assert(trim(input.member) ~= "", "Name the member")
    assert(text ~= "" and #text <= 1000, "Write the note (up to 1,000 letters)")
    local at = ns.timestamp(input.clock)
    local id = input.id or ("CN-%s-%s"):format(key(input.author), at:gsub("[^%d]", ""))
    return "{" .. table.concat({'"schema":"udl.council-note"', '"version":1', '"id":' .. ns.quote(id),
        '"member":' .. ns.quote(trim(input.member)), '"author":' .. ns.quote(input.author), '"text":' .. ns.quote(text),
        '"at":' .. ns.quote(at), '"withdrawn":' .. (input.withdrawn and "true" or "false")}, ",") .. "}"
end
function ns.buildConductWarning(input)
    local reason, reference = trim(input.reason), trim(input.reference)
    assert(trim(input.member) ~= "", "Name the member")
    assert(reason ~= "" and #reason <= 1000, "Write what the warning is for")
    assert(reference ~= "", "Enter a Black Ledger reference")
    local at = ns.timestamp(input.clock)
    return "{" .. table.concat({'"schema":"udl.conduct-warning"', '"version":1',
        '"id":' .. ns.quote(input.id or ("CW-%s-%s"):format(key(input.member), at:gsub("[^%d]", ""))),
        '"member":' .. ns.quote(trim(input.member)), '"reason":' .. ns.quote(reason), '"reference":' .. ns.quote(reference),
        '"by":' .. ns.quote(input.by), '"recordedAt":' .. ns.quote(at)}, ",") .. "}"
end

-- Receiving ------------------------------------------------------------------------------------------
ns.VOTES_MOST = 500   -- 0.252.0: votes of one member, the newest stay
function ns.receiveCommunity(db, json, record, sender, me, roster)
    if record.version ~= 1 then return nil, "invalid record" end
    local council = roster[sender] and roster[sender].rank == "Inner Council"
    if record.schema == "udl.news" then
        if not (type(record.key) == "string" and ns.NEWS_KINDS[record.kind] and type(record.text) == "string" and #record.text <= 200) then
            return nil, "invalid news"
        end
        if not (ns.sameName(record.by, sender) and council) then return nil, "only Inner Council announces news" end
        local added = ns.addNews(db, {key = record.key, kind = record.kind, text = record.text,
            at = type(record.at) == "string" and #record.at <= 30 and record.at or nil, subject = type(record.subject) == "string" and record.subject or nil})
        db.newsJson = db.newsJson or {}
        db.newsJson[record.key] = ns.minify(json)
        return "news", added and record.key or nil
    elseif record.schema == "udl.poll" then
        if not (type(record.id) == "string" and #record.id <= 80 and type(record.question) == "string"
            and trim(record.question) ~= "" and letters(record.question) <= 200 and #record.question <= 800
            and type(record.options) == "table" and #record.options >= 2 and #record.options <= 6 and type(record.postedAt) == "string") then return nil, "invalid poll" end
        for _, o in ipairs(record.options) do
            if type(o) ~= "string" or trim(o) == "" or letters(o) > 40 or #o > 160 then return nil, "invalid poll" end
        end
        if not (ns.sameName(record.by, sender) and council) then return nil, "only Inner Council asks the guild" end
        db.polls = db.polls or {}
        local old = db.polls[record.id]
        if old and not ns.sameName(old.by, record.by) then return nil, "poll belongs to someone else" end
        if old and (old.closed or not record.closed) then return "poll", record.id end
        db.polls[record.id] = {json = ns.minify(json), id = record.id, question = record.question, options = record.options,
            by = record.by, postedAt = old and old.postedAt or record.postedAt,
            closedAt = record.closed == true and (type(record.closedAt) == "string" and record.closedAt or record.postedAt) or nil,
            closed = record.closed == true}
        local closedRows = {}
        for id, p in pairs(db.polls) do
            if p.closed then
                closedRows[#closedRows + 1] = {at = tostring(p.closedAt or p.postedAt or ""), key = id, drop = function() db.polls[id] = nil end}
            end
        end
        ns.newestStay(closedRows, ns.POLLS_MOST or 100)
        return "poll", record.id
    elseif record.schema == "udl.vote" then
        if not (type(record.pollId) == "string" and type(record.choice) == "number"
            and record.choice == math.floor(record.choice) and record.choice >= 1 and record.choice <= 6
            and type(record.votedAt) == "string") then
            return nil, "invalid vote"
        end
        if not ns.sameName(record.voter, sender) then return nil, "not the sender's own vote" end
        local poll = db.polls and db.polls[record.pollId]
        if poll then
            if record.choice > #poll.options then return nil, "poll closed or no such choice" end
            if poll.closed then
                local closedAt = type(poll.closedAt) == "string" and poll.closedAt or nil
                local closeSec = closedAt and ns.isoToTime and ns.isoToTime(closedAt) or nil
                local nowSec = GetServerTime and GetServerTime() or (time and time() or 0)
                if not closedAt or record.votedAt > closedAt or (closeSec and nowSec > closeSec + 86400) then
                    return nil, "poll closed or no such choice"
                end
            end
        end
        db.votes = db.votes or {}
        db.votes[record.pollId] = db.votes[record.pollId] or {}
        local old = db.votes[record.pollId][key(sender)]
        if old and old.votedAt >= record.votedAt then return "vote", record.pollId end
        db.votes[record.pollId][key(sender)] = {choice = record.choice, votedAt = record.votedAt, json = ns.minify(json)}
        local rows, mine = {}, key(sender)
        for id, l in pairs(db.votes) do
            if l[mine] then rows[#rows+1] = {at = tostring(l[mine].votedAt), key = id, drop = function() l[mine] = nil; if not next(l) then db.votes[id] = nil end end} end
        end
        ns.newestStay(rows, ns.VOTES_MOST)
        return "vote", record.pollId
    elseif record.schema == "udl.call" then
        if not (ns.sameName(record.by, sender) and type(record.at) == "string") then return nil, "not the sender's own call" end
        db.calls = db.calls or {}
        -- The game hands guild messages back to their sender: the same call again changes nothing.
        local old = db.calls[key(sender)]
        if type(old) == "table" and old.at == record.at then return "call", nil end
        -- 0.228.0: one call a member in half a minute, so nobody floods the guild with them.
        local heard = time and time() or 0
        if type(old) == "table" and old.heardAt and heard - old.heardAt >= 0 and heard - old.heardAt < ns.ARMS_GAP then return "call", nil end
        db.calls[key(sender)] = {heardAt = heard, by = record.by, zone = record.zone, mapID = tonumber(record.mapID), x = tonumber(record.x), y = tonumber(record.y), at = record.at,
            enemy = (tonumber(record.enemyLevel) or 0) > 0 and tonumber(record.enemyLevel) or nil}
        return "call", sender
    elseif record.schema == "udl.call-answer" then
        return ns.receiveCallAnswer(db, record, sender, roster)
    elseif record.schema == "udl.council-note" then
        if not (ns.sameName(record.author, sender) and council) then return nil, "only Inner Council writes member notes" end
        if not (roster[me] and roster[me].rank == "Inner Council") then return nil, "not for this character" end
        if not (type(record.id) == "string" and #record.id <= 80 and type(record.member) == "string" and #record.member <= 48
            and type(record.text) == "string" and #record.text <= 1000) then return nil, "invalid note" end
        db.councilNotes = db.councilNotes or {}
        local mk = key(record.member)
        local list = db.councilNotes[mk] or {}
        local old = list[record.id]
        if old and not ns.sameName(old.author, record.author) then return nil, "note belongs to someone else" end
        list[record.id] = {json = ns.minify(json), id = record.id, member = record.member, author = record.author, text = record.text,
            at = record.at, withdrawn = record.withdrawn == true}
        db.councilNotes[mk] = list
        local rows = {}
        for mkey, notes in pairs(db.councilNotes) do
            if type(notes) == "table" then
                for nid, note in pairs(notes) do
                    if type(note) == "table" and ns.sameName(note.author, sender) then
                        rows[#rows + 1] = {at = tostring(note.at or ""), key = mkey .. "|" .. nid, drop = function()
                            notes[nid] = nil
                            if not next(notes) then db.councilNotes[mkey] = nil end
                        end}
                    end
                end
            end
        end
        ns.newestStay(rows, ns.COUNCIL_NOTES_MOST or 200)
        return "council-note", record.member
    elseif record.schema == "udl.conduct-warning" then
        -- Arrives only sealed (the Arch Lich and two Officers); kept by Inner Council and by the member it concerns.
        local isCouncil = roster[me] and roster[me].rank == "Inner Council"
        if not (isCouncil or ns.sameName(record.member, me)) then return nil, "not for this character" end
        if not (type(record.id) == "string" and type(record.reason) == "string") then return nil, "invalid warning" end
        db.conduct = db.conduct or {}
        local list = db.conduct[key(record.member)] or {}
        if list[record.id] then return "conduct-warning", record.member end
        list[record.id] = {json = ns.minify(json), id = record.id, member = record.member, reason = record.reason,
            reference = record.reference, by = record.by, recordedAt = record.recordedAt}
        db.conduct[key(record.member)] = list
        return "conduct-warning", record.member
    end
    return nil, "unsupported record"
end

-- What this character re-sends when someone comes online: news it announced, polls it asked, its votes.
function ns.myCommunityRecords(db, me)
    local out = {}
    -- 0.228.0: only what is still worth hearing goes out again: open polls and those of the last 30 days,
    -- votes on open polls, and news of the last 7 days that is still on the list. Older news is dropped here.
    local monthAgo, weekAgo = ns.timestamp(time() - 30 * 86400), ns.timestamp(time() - 7 * 86400)
    for _, p in pairs(db.polls or {}) do
        if ns.sameName(p.by, me) and (not p.closed or tostring(p.closedAt or p.postedAt or "") >= monthAgo) then out[#out+1] = p.json end
    end
    for id, votes in pairs(db.votes or {}) do
        local v = votes[key(me)]
        local poll = db.polls and db.polls[id]
        if v and poll and not poll.closed then out[#out+1] = v.json end
    end
    local kept = {}
    for _, n in ipairs(db.news or {}) do kept[n.key] = n end
    for k, j in pairs(db.newsJson or {}) do
        local n = kept[k]
        if not n then
            db.newsJson[k] = nil
        elseif tostring(n.at or "") >= weekAgo then
            local ok, r = pcall(ns.decode, j)
            if ok and ns.sameName(r.by, me) then out[#out+1] = j end
        end
    end
    return out
end
