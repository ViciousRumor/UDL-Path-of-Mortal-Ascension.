-- The guild hall: who has the Black Ledger and which version, mains and their alts, guild notices with
-- read receipts, and attendance taken from the group by the game. All of it travels on the guild's hidden
-- addon channel, and each record is kept only from the character it speaks for, as the game reports.
local _, ns = ...

local function trim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end
local function key(name) return tostring(name or ""):gsub("%-.*$", ""):lower() end
ns.HALL_KEEP_DAYS = 60

-- Versions -----------------------------------------------------------------------------------------
-- "0.22.0" against "0.21.3": 1 if a is newer, -1 if older, 0 if the same.
function ns.compareVersions(a, b)
    local pa, pb = {}, {}
    for n in tostring(a or ""):gmatch("%d+") do pa[#pa+1] = tonumber(n) end
    for n in tostring(b or ""):gmatch("%d+") do pb[#pb+1] = tonumber(n) end
    for i = 1, math.max(#pa, #pb) do
        local x, y = pa[i] or 0, pb[i] or 0
        if x ~= y then return x > y and 1 or -1 end
    end
    return 0
end

-- Hello: this character has the addon, at this version. It also names this character's main, if it is
-- an alt, and the alts this character confirms as its own. A link holds only when both sides say so.
-- extra (optional): standings = true to appear on the standings, progress = "220/500" (shared only then),
-- steps = "3/6" (a Recruit's first steps).
function ns.buildHello(character, addon, main, alts, clock, extra)
    local list = {}
    for _, a in ipairs(alts or {}) do list[#list+1] = ns.quote(a) end
    extra = extra or {}
    local parts = {'"schema":"udl.hello"', '"version":1', '"character":' .. ns.quote(character),
        '"addon":' .. ns.quote(addon or "unknown"), '"main":' .. (main and main ~= "" and ns.quote(main) or "null"),
        '"alts":[' .. table.concat(list, ",") .. "]", '"sentAt":' .. ns.quote(ns.timestamp(clock))}
    if extra.standings then parts[#parts+1] = '"standings":true' end
    if extra.standings and extra.progress then parts[#parts+1] = '"progress":' .. ns.quote(extra.progress) end
    if extra.steps then parts[#parts+1] = '"steps":' .. ns.quote(extra.steps) end
    return "{" .. table.concat(parts, ",") .. "}"
end

-- O(1) indexed lookup on db.hellos supporting exact keys and unique first-name matches.
local helloIndex = setmetatable({}, {__mode = "k"})
local HELLO_MT = {
    __newindex = function(t, k, v)
        helloIndex[t] = nil
        rawset(t, k, v)
    end,
}
local function helloEntry(db, name)
    local hellos = db and db.hellos
    if type(hellos) ~= "table" or not name then return nil, nil end
    local k = key(name)
    if k == "" then return nil, nil end
    if hellos[k] then return hellos[k], k end
    local idx = helloIndex[hellos]
    if not idx or (not idx.watched and next(hellos) ~= idx.firstKey) then
        local first, ambig, byChar = {}, {}, {}
        for hk, h in pairs(hellos) do
            if type(hk) == "string" then
                local w = hk:match("^(%S+)") or hk
                if first[w] and first[w] ~= hk then ambig[w] = true else first[w] = hk end
                if type(h) == "table" and type(h.character) == "string" then
                    local ck = key(h.character)
                    if ck ~= "" then byChar[ck] = hk end
                    local cw = ck:match("^(%S+)") or ck
                    if first[cw] and first[cw] ~= hk then ambig[cw] = true else first[cw] = hk end
                end
            end
        end
        local watched = getmetatable(hellos) == HELLO_MT
        if not watched and getmetatable(hellos) == nil then
            setmetatable(hellos, HELLO_MT)
            watched = true
        end
        idx = {first = first, ambig = ambig, byChar = byChar, watched = watched, firstKey = next(hellos)}
        helloIndex[hellos] = idx
    end
    local hk = idx.byChar[k]
    if hk and hellos[hk] then return hellos[hk], hk end
    local w = k:match("^(%S+)") or k
    if not idx.ambig[w] then
        hk = idx.first[w]
        if hk and hellos[hk] then return hellos[hk], hk end
    end
    return nil, nil
end
local function altConfirmed(alts, name, altKey)
    if type(alts) ~= "table" then return false end
    local k = key(name)
    if alts[k] or (altKey and alts[altKey]) then return true end
    local w = (altKey or k):match("^(%S+)")
    if w and alts[w] then return true end
    return false
end

-- A character's main: the main it names, if that main confirms it; otherwise itself.
function ns.mainOf(db, name)
    local h, hk = helloEntry(db, name)
    if not (h and h.main) then return name end
    local m = helloEntry(db, h.main)
    if m and altConfirmed(m.alts, name, hk) then return m.character or h.main end
    return name
end
-- The confirmed alts of a main, by name.
function ns.altsOf(db, main)
    local out = {}
    local mEntry, mk = helloEntry(db, main)
    local mainKey = mk or key(main)
    for k, h in pairs(db.hellos or {}) do
        if k ~= mainKey and h.main then
            local _, hmk = helloEntry(db, h.main)
            if (hmk and hmk == mainKey or key(h.main) == key(main))
                and mEntry and altConfirmed(mEntry.alts, h.character, k) then
                out[#out+1] = h.character
            end
        end
    end
    table.sort(out)
    return out
end
-- Characters who name this one as their main and wait for it to confirm them.
function ns.altClaims(db, main)
    local out = {}
    local mine, mk = helloEntry(db, main)
    local mainKey = mk or key(main)
    for k, h in pairs(db.hellos or {}) do
        if k ~= mainKey and h.main then
            local _, hmk = helloEntry(db, h.main)
            if (hmk and hmk == mainKey or key(h.main) == key(main))
                and not (mine and altConfirmed(mine.alts, h.character, k))
                and not (db.myAlts and altConfirmed(db.myAlts, h.character, k)) then
                out[#out+1] = h.character
            end
        end
    end
    table.sort(out)
    return out
end

-- What the addon knows of a member's copy: "0.22.0", "0.21.0 (older)", or nil if never heard from.
function ns.addonStatus(db, name, mine)
    local k = key(name)
    -- A roster name may carry a surname that the sender's name does not.
    local h = db.hellos and (db.hellos[k] or (k:find(" ", 1, true) and db.hellos[k:match("^(%S+)")]))
    if not h then return nil end
    local cmp = ns.compareVersions(h.addon, mine)
    return h.addon .. (cmp < 0 and " (older)" or cmp > 0 and " (newer)" or ""), cmp
end
-- The newest version anyone in the guild runs, if newer than this one.
-- 0.228.0: with the roster given, a version counts when Inner Council runs it or two members run it or a newer one.
function ns.newestVersion(db, mine, roster)
    local newer = {}
    for _, h in pairs(db.hellos or {}) do
        if type(h.addon) == "string" and h.addon:find("^%d+%.%d+%.%d+$") and ns.compareVersions(h.addon, mine) > 0 then
            local council = roster == nil
            for name, m in pairs(roster or {}) do if m.rank == "Inner Council" and ns.sameName(name, h.character) then council = true end end
            newer[#newer+1] = {v = h.addon, council = council}
        end
    end
    table.sort(newer, function(a, b) return ns.compareVersions(a.v, b.v) > 0 end)
    for i, x in ipairs(newer) do
        if x.council or i >= 2 then return x.v end
    end
    return nil
end

-- Guild notices ------------------------------------------------------------------------------------
-- An Officer or the Arch Lich posts a notice to the guild; members' addons say when they have read it.
-- 0.257.0: a notice may carry a title and the last day it shows. Both are optional, so a notice without them is the
-- record it always was, and an older version reads the rest and leaves these two alone.
-- The last day is a realm day. It is never later than the day a notice is dropped anyway (ns.HALL_KEEP_DAYS after it
-- was posted), so it can shorten a notice's time and never lengthen it. One day of room: the stamp is the poster's own
-- clock in UTC, and the realm's day may be the next one already.
ns.NOTICE_TITLE_MOST = 60
local function letters(value)
    local _, count = tostring(value or ""):gsub("[^\128-\191]", "")
    return count
end
local function realDay(day) return type(day) == "string" and day:match("^%d%d%d%d%-%d%d%-%d%d$") ~= nil and ns.shiftDay(day, 0) == day end
function ns.noticeLastDay(postedAt) return ns.shiftDay(tostring(postedAt):sub(1, 10), ns.HALL_KEEP_DAYS + 1) end
-- Why a notice's title or last day cannot stand, or nothing when they can. One rule for the writer and for every reader.
function ns.noticeFault(record)
    local title, last = record.title, record.showUntil
    if title ~= nil and not (type(title) == "string" and letters(title) <= ns.NOTICE_TITLE_MOST and #title <= ns.NOTICE_TITLE_MOST * 4 and not title:find("%c")) then return "invalid notice title" end
    if last ~= nil then
        if not realDay(last) then return "invalid notice end day" end
        if not (type(record.postedAt) == "string" and realDay(record.postedAt:sub(1, 10))) then return "invalid notice" end
        if last > ns.noticeLastDay(record.postedAt) then return "a notice shows for " .. ns.HALL_KEEP_DAYS .. " days at most" end
    end
    return nil
end
-- Does this notice show on `today`, a realm day? Without a day to ask about it shows.
function ns.noticeShown(n, today)
    if not n or n.withdrawn then return false end
    return not (n.showUntil and type(today) == "string" and today:sub(1, 10) > n.showUntil)
end
function ns.buildGuildNotice(input)
    local text = trim(input.text)
    assert(text ~= "", "Write the notice first")
    assert(letters(text) <= 600 and #text <= 2400, "Keep the notice under 600 letters")
    local at = ns.timestamp(input.clock)
    local id = input.id or ("GN-%s-%s"):format(key(input.author), at:gsub("[^%d]", ""))
    local parts = {'"schema":"udl.guild-notice"', '"version":1', '"id":' .. ns.quote(id),
        '"author":' .. ns.quote(input.author), '"text":' .. ns.quote(text), '"postedAt":' .. ns.quote(at),
        '"withdrawn":' .. (input.withdrawn and "true" or "false")}
    -- A withdrawal says only which notice leaves.
    local title = not input.withdrawn and trim(input.title):gsub("%s+", " ") or ""
    local last = not input.withdrawn and input.showUntil ~= "" and input.showUntil or nil
    assert(letters(title) <= ns.NOTICE_TITLE_MOST and #title <= ns.NOTICE_TITLE_MOST * 4, "Keep the title to " .. ns.NOTICE_TITLE_MOST .. " letters")
    if title ~= "" then parts[#parts+1] = '"title":' .. ns.quote(title) end
    if last ~= nil then
        assert(realDay(last), "Pick the last day from the calendar")
        assert(last <= ns.noticeLastDay(at), "A notice shows for " .. ns.HALL_KEEP_DAYS .. " days at most. Pick an earlier day")
        parts[#parts+1] = '"showUntil":' .. ns.quote(last)
    end
    return "{" .. table.concat(parts, ",") .. "}"
end
function ns.withdrawGuildNotice(n, clock)
    return ns.buildGuildNotice({id = n.id, author = n.author, text = n.text, withdrawn = true, clock = clock})
end
function ns.buildNoticeRead(noticeId, reader, clock)
    return "{" .. table.concat({'"schema":"udl.notice-read"', '"version":1', '"noticeId":' .. ns.quote(noticeId),
        '"reader":' .. ns.quote(reader), '"readAt":' .. ns.quote(ns.timestamp(clock))}, ",") .. "}"
end
-- Notices newest first, dropping those older than the keeping time.
-- Notices are dated by the clock that stamps them, so they are kept by that same clock.
local function noticeCutoff() return ns.shiftDay(ns.timestamp():sub(1, 10), -ns.HALL_KEEP_DAYS) end
-- 0.257.0: today is the realm's day. A notice past its own last day is kept, so a late copy changes nothing, and is not shown.
function ns.guildNotices(db, today)
    local cutoff = noticeCutoff()
    local rows = {}
    for id, n in pairs(db.guildNotices or {}) do
        if type(n) ~= "table" or type(n.postedAt) ~= "string" or n.postedAt:sub(1, 10) < cutoff then
            db.guildNotices[id] = nil
            if db.noticeReads then db.noticeReads[id] = nil end
        elseif ns.noticeShown(n, today) then
            rows[#rows+1] = n
        end
    end
    table.sort(rows, function(a, b) if a.postedAt ~= b.postedAt then return a.postedAt > b.postedAt end return tostring(a.id or "") > tostring(b.id or "") end)
    return rows
end
function ns.unreadNotices(db, me, today)
    local out = {}
    for _, n in ipairs(ns.guildNotices(db, today)) do
        local reads = db.noticeReads and db.noticeReads[n.id]
        if not (reads and reads[key(me)]) and not ns.sameName(n.author, me) then out[#out+1] = n end
    end
    return out
end
-- Who has read a notice, and which guild members have not, by their mains.
function ns.noticeReaders(db, notice, roster)
    local read, notYet, seenMain, readMain = {}, {}, {}, {}
    local reads = db.noticeReads and db.noticeReads[notice.id] or {}
    for r in pairs(reads) do readMain[key(ns.mainOf(db, r))] = true end
    readMain[key(ns.mainOf(db, notice.author))] = true
    readMain[key(notice.author)] = true
    for name in pairs(roster or {}) do
        local main = ns.mainOf(db, name)
        local mk = key(main)
        if not seenMain[mk] then
            seenMain[mk] = true
            if readMain[mk] or ns.sameName(main, notice.author) then read[#read+1] = main else notYet[#notYet+1] = main end
        end
    end
    table.sort(read); table.sort(notYet)
    return read, notYet
end

-- Attendance ---------------------------------------------------------------------------------------
-- Taken from the game's own group list by the event's organizer, or by an Officer or the Arch Lich.
function ns.buildAttendance(input)
    assert(input.event and input.event.id, "Choose an event")
    local names, seen = {}, {}
    for _, n in ipairs(input.present or {}) do
        local s = trim(n):gsub("%-.*$", "")
        if s ~= "" and not seen[s:lower()] then seen[s:lower()] = true; names[#names+1] = ns.quote(s) end
    end
    assert(#names > 0, "Nobody is in your group. Take attendance once the group is formed.")
    return "{" .. table.concat({'"schema":"udl.attendance"', '"version":1', '"eventId":' .. ns.quote(input.event.id),
        '"title":' .. ns.quote(input.event.title), '"startsAt":' .. ns.quote(input.event.startsAt),
        '"organizer":' .. ns.quote(input.event.organizer), '"by":' .. ns.quote(input.by),
        '"present":[' .. table.concat(names, ",") .. "]", '"takenAt":' .. ns.quote(ns.timestamp(input.clock))}, ",") .. "}"
end
-- Who had a place but was not there, and who came without signing up.
function ns.attendanceCompare(db, event)
    local a = db.attendance and db.attendance[event.id]
    if not a then return nil end
    local absent, unsigned, signed = {}, {}, {}
    ns.eventRoster(db, event)   -- 0.253.0: marks who waits, as one without a place is not absent
    for k, s in pairs(db.signups and db.signups[event.id] or {}) do
        if s.status == "Coming" then signed[k] = true; if not a.present[k] and not s.waiting then absent[#absent+1] = s.character end end
    end
    for k, name in pairs(a.names) do if not signed[k] then unsigned[#unsigned+1] = name end end
    table.sort(absent); table.sort(unsigned)
    return a, absent, unsigned
end
-- Events a person attended (on any of their characters) within the keeping time, newest first.
function ns.attendedBy(db, person, today)
    local out = {}
    local cutoff = today and ns.shiftDay(today, -ns.HALL_KEEP_DAYS) or ""
    for id, a in pairs(db.attendance or {}) do
        if type(a) ~= "table" or type(a.startsAt) ~= "string" or a.startsAt:sub(1, 10) < cutoff then
            db.attendance[id] = nil
        elseif type(a.names) == "table" then
            for k, name in pairs(a.names) do
                if ns.sameName(ns.mainOf(db, name), person) or ns.sameName(name, person) then out[#out+1] = a; break end
            end
        end
    end
    table.sort(out, function(x, y) return x.startsAt > y.startsAt end)
    return out
end
-- The line a member may cite as evidence: the game took this attendance.
function ns.attendanceCitation(a)
    return ("Attendance: %s on %s, taken from the group by %s (%s)."):format(a.title, a.startsAt, a.by, a.eventId)
end

-- Who may recruit (0.121.0, New ideas row 29) ----------------------------------------------------------
-- Not a guild rank. Officers and the Arch Lich always recruit. Knights recruit unless Inner Council turns it
-- off, for all Knights or for one. A Squire recruits only when Inner Council turns it on for that Squire.
-- The addon never invites anyone by itself, and recruiting earns no Favor and no Souls.
-- 0.131.0: Inner Council's guild setup, the start new members are offered. setup: one line of ns.setupText.
function ns.buildGuildSetup(input)
    assert(ns.readSetupText(input.setup), "That is not a Black Ledger setup")
    return "{" .. table.concat({'"schema":"udl.guild-setup"', '"version":1', '"author":' .. ns.quote(input.author),
        '"setup":' .. ns.quote(input.setup), '"setAt":' .. ns.quote(ns.timestamp(input.clock))}, ",") .. "}"
end

function ns.buildRecruitRights(input)
    local off, on = {}, {}
    for name in pairs(input.knightOff or {}) do off[#off+1] = ns.quote(name) end
    for name in pairs(input.squireOn or {}) do on[#on+1] = ns.quote(name) end
    table.sort(off); table.sort(on)
    return "{" .. table.concat({'"schema":"udl.recruit-rights"', '"version":1', '"author":' .. ns.quote(input.author),
        '"knights":' .. (input.knights == false and "false" or "true"), '"knightOff":[' .. table.concat(off, ",") .. "]",
        '"squireOn":[' .. table.concat(on, ",") .. "]", '"seq":' .. math.floor(tonumber(input.seq) or 1),
        '"setAt":' .. ns.quote(ns.timestamp(input.clock))}, ",") .. "}"
end

-- The guild's choice now. Before Inner Council sets anything: every Knight recruits, no Squire does.
function ns.recruitRights(db)
    local r = db and db.recruitRights
    if type(r) ~= "table" then return {knights = true, knightOff = {}, squireOn = {}} end
    return r
end

-- May this member recruit? rank is the member's guild rank as the roster gives it. Returns yes, and why.
function ns.mayRecruit(db, name, rank)
    local r, k = ns.recruitRights(db), key(name)
    if rank == "Inner Council" then return true, "Officers and the Arch Lich always recruit" end
    if rank == "Knight" then
        if r.knights == false then return false, "Inner Council has turned recruiting off for Knights" end
        if r.knightOff[k] then return false, "Inner Council has turned recruiting off for you" end
        return true, "Knights recruit unless Inner Council turns it off"
    end
    if rank == "Squire" then
        if r.squireOn[k] then return true, "Inner Council has let you recruit" end
        return false, "A Squire recruits only when Inner Council turns it on"
    end
    return false, "Knights, Officers and the Arch Lich recruit. A Squire may when Inner Council allows it"
end

-- One line for Inner Council: the rule as it stands.
function ns.recruitRightsLine(db)
    local r = ns.recruitRights(db)
    local off, on = {}, {}
    for name in pairs(r.knightOff) do off[#off+1] = (name:gsub("^%l", string.upper)) end
    for name in pairs(r.squireOn) do on[#on+1] = (name:gsub("^%l", string.upper)) end
    table.sort(off); table.sort(on)
    local parts = {r.knights == false and "Knights: none recruit" or "Knights: all recruit"}
    if r.knights ~= false and #off > 0 then parts[#parts+1] = "except " .. table.concat(off, ", ") end
    parts[#parts+1] = #on > 0 and ("Squires allowed: " .. table.concat(on, ", ")) or "Squires allowed: none"
    return table.concat(parts, ". ")
end

-- Receiving ----------------------------------------------------------------------------------------
ns.HELLO_ALTS_MAX = 30
ns.ATTENDANCE_MOST = 100
function ns.receiveHall(db, json, record, sender, me, roster)
    if record.version ~= 1 then return nil, "invalid record" end
    if record.schema == "udl.hello" then
        if not (type(record.character) == "string" and type(record.addon) == "string"
            and type(record.sentAt) == "string" and #record.sentAt <= 40) then
            return nil, "invalid hello"
        end
        if type(record.main) == "string" and #record.main > 48 then return nil, "invalid hello" end
        if record.main ~= nil and type(record.main) ~= "string" and not (type(record.main) == "table" and next(record.main) == nil) then
            return nil, "invalid hello"
        end
        if not ns.sameName(record.character, sender) then return nil, "not the sender's own hello" end
        db.hellos = db.hellos or {}
        local old = db.hellos[key(sender)]
        if old and old.sentAt > record.sentAt then return "hello", sender end
        local alts, an = {}, 0
        for _, a in ipairs(type(record.alts) == "table" and record.alts or {}) do
            if type(a) == "string" and #a <= 48 and key(a) ~= key(sender) and not alts[key(a)] then
                an = an + 1
                if an > ns.HELLO_ALTS_MAX then break end
                alts[key(a)] = true
            end
        end
        db.hellos[key(sender)] = {json = ns.minify(json), character = record.character, addon = record.addon:sub(1, 20),
            main = type(record.main) == "string" and key(record.main) ~= key(sender) and record.main or nil,
            alts = alts, sentAt = record.sentAt, standings = record.standings == true,
            progress = type(record.progress) == "string" and record.progress:sub(1, 20) or nil,
            steps = type(record.steps) == "string" and record.steps:sub(1, 10) or nil}
        return "hello", sender
    elseif record.schema == "udl.guild-notice" then
        if not (type(record.id) == "string" and type(record.text) == "string" and type(record.postedAt) == "string"
            and letters(record.text) <= 600 and #record.text <= 2400) then
            return nil, "invalid notice"
        end
        -- 0.257.0: a title too long or not words, and a last day that is no day or past the keeping time, are refused whole.
        local fault = ns.noticeFault(record)
        if fault then return nil, fault end
        if not ns.sameName(record.author, sender) then return nil, "only the author posts or withdraws a notice" end
        if not (roster[sender] and roster[sender].rank == "Inner Council") then return nil, "only Inner Council posts guild notices" end
        db.guildNotices = db.guildNotices or {}
        local old = db.guildNotices[record.id]
        if old and not ns.sameName(old.author, record.author) then return nil, "notice belongs to someone else" end
        if old and (old.withdrawn or not record.withdrawn) then return "guild-notice", record.id end
        db.guildNotices[record.id] = {json = ns.minify(json), id = record.id, author = record.author, text = record.text,
            postedAt = record.postedAt, withdrawn = record.withdrawn == true,
            title = record.withdrawn ~= true and type(record.title) == "string" and record.title:find("%S") and record.title or nil,
            showUntil = record.withdrawn ~= true and record.showUntil or nil}
        return "guild-notice", record.id
    elseif record.schema == "udl.guild-setup" then
        if not (type(record.setup) == "string" and #record.setup <= 4000 and type(record.setAt) == "string" and ns.readSetupText(record.setup)) then
            return nil, "invalid guild setup"
        end
        if not ns.sameName(record.author, sender) then return nil, "not the sender's own guild setup" end
        if not (roster[sender] and roster[sender].rank == "Inner Council") then return nil, "only Inner Council publishes the guild setup" end
        local old = db.guildSetup
        if old and old.setAt and old.setAt >= record.setAt then return "guild-setup", sender end
        db.guildSetup = {setup = record.setup, author = record.author, setAt = record.setAt, json = ns.minify(json)}
        return "guild-setup", sender
    elseif record.schema == "udl.recruit-rights" then
        if not (type(record.setAt) == "string" and type(record.knightOff) == "table" and type(record.squireOn) == "table") then
            return nil, "invalid recruit rights"
        end
        if not ns.sameName(record.author, sender) then return nil, "not the sender's own choice" end
        if not (roster[sender] and roster[sender].rank == "Inner Council") then return nil, "only Inner Council sets who may recruit" end
        -- The newest choice wins: by time, then by its count, so two changes in one second keep their order.
        local old, seq = db.recruitRights, tonumber(record.seq) or 0
        if old and old.setAt and (old.setAt > record.setAt or (old.setAt == record.setAt and (old.seq or 0) >= seq)) then
            return "recruit-rights", sender
        end
        local off, on = {}, {}
        for _, n in ipairs(record.knightOff) do if type(n) == "string" then off[key(n)] = true end end
        for _, n in ipairs(record.squireOn) do if type(n) == "string" then on[key(n)] = true end end
        db.recruitRights = {json = ns.minify(json), author = record.author, setAt = record.setAt, seq = seq, knights = record.knights ~= false,
            knightOff = off, squireOn = on}
        return "recruit-rights", sender
    elseif record.schema == "udl.notice-read" then
        if not (type(record.noticeId) == "string" and type(record.readAt) == "string") then return nil, "invalid receipt" end
        if not ns.sameName(record.reader, sender) then return nil, "not the sender's own receipt" end
        db.noticeReads = db.noticeReads or {}
        db.noticeReads[record.noticeId] = db.noticeReads[record.noticeId] or {}
        local reads = db.noticeReads[record.noticeId]
        if not reads[key(sender)] then reads[key(sender)] = {at = record.readAt, json = ns.minify(json)} end
        -- 0.253.0: a receipt for a notice not here yet waits, but one member fills only so many.
        local rows = {}
        for id, list in pairs(db.noticeReads) do
            local mine = not (db.guildNotices and db.guildNotices[id]) and list[key(sender)]
            if mine then rows[#rows+1] = {at = mine.at, key = id, drop = function()
                list[key(sender)] = nil
                if not next(list) then db.noticeReads[id] = nil end
            end} end
        end
        ns.newestStay(rows, ns.READS_MOST)
        return "notice-read", record.noticeId
    elseif record.schema == "udl.attendance" then
        if not (type(record.eventId) == "string" and record.eventId ~= "" and #record.eventId <= 80
            and type(record.present) == "table" and type(record.takenAt) == "string"
            and type(record.startsAt) == "string" and ns.validWhen(record.startsAt)
            and type(record.title) == "string" and #record.title <= 100) then
            return nil, "invalid attendance"
        end
        if not ns.sameName(record.by, sender) then return nil, "not the sender's own attendance" end
        local byOrganizer = ns.sameName(record.organizer, sender)
        local event = db.events and db.events[record.eventId]
        if event and event.cancelled then return nil, "event was cancelled" end
        if event and not ns.sameName(event.organizer, record.organizer) then return nil, "wrong organizer" end
        local byCouncil = roster[sender] and roster[sender].rank == "Inner Council"
        if not (byOrganizer or byCouncil) then return nil, "only the organizer or Inner Council takes attendance" end
        local nowSec = GetServerTime and GetServerTime() or time()
        local maxDay = ns.timestamp(nowSec + 400 * 86400):sub(1, 10)
        if record.startsAt:sub(1, 10) > maxDay and not (event and event.startsAt == record.startsAt) then
            return nil, "invalid attendance"
        end
        db.attendance = db.attendance or {}
        local old = db.attendance[record.eventId]
        -- 0.253.0: once the event left the Calendar, the list on file says whose event it was.
        if old and not event and not ns.sameName(old.organizer, record.organizer) then return nil, "wrong organizer" end
        if old and old.takenAt >= record.takenAt then return "attendance", record.eventId end
        local present, names, pn = {}, {}, 0
        for _, n in ipairs(record.present) do
            if type(n) == "string" and #n <= 40 then
                local nk = key(n)
                if not present[nk] then
                    pn = pn + 1
                    if pn > 40 then break end
                    present[nk] = true; names[nk] = n
                end
            end
        end
        db.attendance[record.eventId] = {json = ns.minify(json), eventId = record.eventId, title = record.title,
            startsAt = record.startsAt, organizer = record.organizer, by = record.by, present = present, names = names,
            takenAt = record.takenAt}
        local rows = {}
        for id, a in pairs(db.attendance) do
            if type(a) == "table" and ns.sameName(a.organizer, record.organizer) then
                rows[#rows + 1] = {at = tostring(a.takenAt or ""), key = id, drop = function() db.attendance[id] = nil end}
            end
        end
        ns.newestStay(rows, ns.ATTENDANCE_MOST)
        return "attendance", record.eventId
    end
    return nil, "unsupported record"
end

-- The guild setup, for a member its author has not sent it to yet: they were away then, or joined later. Once each.
function ns.setupFor(db, me, name)
    local g = db.guildSetup
    if not (g and g.json and ns.sameName(g.author, me)) then return nil end
    g.told = type(g.told) == "table" and g.told or {}
    if g.told[key(name)] then return nil end
    g.told[key(name)] = true
    return g.json
end

ns.READS_MOST = 100
-- What this character re-sends when someone comes online: its hello, its notices, its receipts and the
-- attendance it took, all within the keeping time.
function ns.myHallRecords(db, me, today)
    local out = {}
    local h = db.hellos and db.hellos[key(me)]
    if h then out[#out+1] = h.json end
    for _, n in pairs(db.guildNotices or {}) do
        -- 0.257.0: a notice past its own last day shows nowhere, so it is not said again. A withdrawal still is.
        if ns.sameName(n.author, me) and n.postedAt:sub(1, 10) >= noticeCutoff() and (n.withdrawn or ns.noticeShown(n, today)) then out[#out+1] = n.json end
    end
    if db.recruitRights and db.recruitRights.json and ns.sameName(db.recruitRights.author, me) then out[#out+1] = db.recruitRights.json end
    for id, reads in pairs(db.noticeReads or {}) do
        local r = reads[key(me)]
        if r and db.guildNotices and db.guildNotices[id] then out[#out+1] = r.json end
    end
    for _, a in pairs(db.attendance or {}) do
        if ns.sameName(a.by, me) and (not today or a.startsAt:sub(1, 10) >= ns.shiftDay(today, -ns.HALL_KEEP_DAYS)) then out[#out+1] = a.json end
    end
    return out
end
