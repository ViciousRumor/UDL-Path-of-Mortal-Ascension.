-- The calendar: Blizzard's events from the game's own calendar, and guild events for dungeons, raids and
-- battlegrounds that any member may post and sign up for. Events and sign-ups go to the whole guild on the
-- guild's hidden addon channel. Each is kept only from the character who made it, as the game reports;
-- a member coming online asks the guild, and each online member re-sends only what they made.
local _, ns = ...

ns.EVENT_KINDS = {"Dungeon", "Raid", "Battleground", "Duel night", "Drill", "Guild hunt", "Sermon", "Race night", "Guild contest", "Other"}
ns.EVENT_SIZES = {5, 10, 15, 20, 40}
ns.SIGNUP_ROLES = {"Tank", "Healer", "Damage"}
ns.SIGNUP_STATUS = {"Coming", "Tentative", "Declined"}
local KINDS, ROLES, STATUS = {}, {}, {}
for _, v in ipairs(ns.EVENT_KINDS) do KINDS[v] = true end
for _, v in ipairs(ns.SIGNUP_ROLES) do ROLES[v] = true end
for _, v in ipairs(ns.SIGNUP_STATUS) do STATUS[v] = true end

local function trim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end

local function rosterLookup(roster, name, me)
    if type(roster) ~= "table" or type(name) ~= "string" then return nil, nil, false end
    if me and name == me then
        if ns.selfEntry then return ns.selfEntry(roster, me) end
        if type(roster[me]) == "table" then return roster[me], me, false end
    end
    if ns.rosterEntry then return ns.rosterEntry(roster, name) end
    local m = roster[name]
    return m, m and name or nil, false
end

local function canonicalName(member, key, fallback)
    if type(member) == "table" and type(member.display) == "string" and member.display ~= "" then
        return trim(member.display)
    end
    if type(key) == "string" and key ~= "" then return trim(key) end
    return trim(fallback)
end

local function sameSignupSender(roster, charName, sender, me)
    if type(charName) ~= "string" or type(sender) ~= "string" then return false end
    if ns.sameName(charName, sender) then return true end
    if type(roster) ~= "table" then return false end
    local sm, sk, sAmb = rosterLookup(roster, sender, me)
    if sAmb or not sk then return false end
    if type(sm) == "table" and type(sm.display) == "string" and sm.display ~= "" and ns.sameName(charName, sm.display) then
        return true
    end
    if ns.rosterEntry then
        local _, ck, cAmb = ns.rosterEntry(roster, charName)
        if not cAmb and ck and ns.sameName(sk, ck) then return true end
    end
    return false
end

-- Realm date and time as "YYYY-MM-DD HH:MM".
function ns.validWhen(when)
    local y, mo, d, h, mi = tostring(when or ""):match("^(%d%d%d%d)%-(%d%d)%-(%d%d) (%d%d):(%d%d)$")
    y, mo, d, h, mi = tonumber(y), tonumber(mo), tonumber(d), tonumber(h), tonumber(mi)
    if not (y and mo >= 1 and mo <= 12 and d >= 1 and d <= 31 and h <= 23 and mi <= 59) then return false end
    -- A day that exists: February 30 or April 31 would be read as a day of the next month.
    local y2, m2, d2 = ns.addDays(y, mo, d, 0)
    return y2 == y and m2 == mo and d2 == d
end

function ns.buildEvent(input)
    local organizer, title, place, notes = trim(input.organizer), trim(input.title), trim(input.place), trim(input.notes)
    assert(KINDS[input.kind], "Choose the kind of event")
    assert(place ~= "" and #place <= 80, "Name the dungeon, raid or battleground")
    if title == "" then title = ns.nightTitle(input) or "" end
    if title == "" then title = input.kind == ns.HUNT_KIND and "Guild hunt: " .. place or place == ns.HUNT_ANY and input.kind or place end
    local hunt = ns.timedKind(input.kind)
    assert(not hunt or ns.validWhen(input.ends) and ns.huntSpan(input.from, input.to), "A hunt needs an end, 15 minutes to 2 days after its start")
    assert(#title <= 100, "Keep the title shorter")
    assert(ns.validWhen(input.startsAt), "Choose the day and the time")
    assert(not input.now or input.startsAt >= input.now, "That time has passed")
    local size = tonumber(input.size)
    assert(size and size >= 2 and size <= 40, "Choose the group size")
    assert(#notes <= 500, "Keep the notes shorter")
    local at = ns.timestamp(input.clock)
    local id = input.id or ("EV-%s-%s"):format(organizer:lower(), at:gsub("[^%d]", ""))
    return "{" .. table.concat({
        '"schema":"udl.event"', '"version":1', '"id":' .. ns.quote(id), '"organizer":' .. ns.quote(organizer),
        '"kind":' .. ns.quote(input.kind), '"title":' .. ns.quote(title), '"place":' .. ns.quote(place),
        '"startsAt":' .. ns.quote(input.startsAt), '"size":' .. size, '"notes":' .. ns.quote(notes),
        '"cancelled":' .. (input.cancelled and "true" or "false"),
        '"cancelledBy":' .. (input.cancelledBy and ns.quote(input.cancelledBy) or "null"),
        '"updatedAt":' .. ns.quote(at),
        -- 0.179.0: a Guild hunt has an end, and both times as server seconds.
        hunt and ('"ends":' .. ns.quote(input.ends) .. ',"from":' .. ("%d"):format(input.from) .. ',"to":' .. ("%d"):format(input.to) .. (input.count and ',"count":' .. ns.quote(input.count) or "")) or nil,
    }, ",") .. "}"
end

-- Cancel an event: its organizer, or an Inner Council member.
function ns.cancelEvent(eventJson, by, clock)
    local e = ns.decode(eventJson)
    return ns.buildEvent({id = e.id, organizer = e.organizer, kind = e.kind, title = e.title, place = e.place,
        startsAt = e.startsAt, size = e.size, notes = e.notes, cancelled = true, cancelledBy = by, clock = clock,
        ends = e.ends, from = e.from, to = e.to, count = e.count})
end

-- 0.228.0: since is when this member first said Coming. It keeps their place when they only change role.
function ns.buildSignup(event, character, role, status, note, clock, since, previous)
    assert(ROLES[role], "Choose a role")
    assert(STATUS[status], "Choose Coming, Tentative or Declined")
    note = trim(note)
    assert(#note <= 120, "Keep the note short")
    -- The clock has whole seconds. Use the existing millisecond positions
    -- to order rapid edits to this signup, including after a reload.
    local stamp = ns.timestamp(clock)
    if previous and previous >= stamp then
        local ms = tonumber(previous:match("%.(%d%d%d)Z$"))
        if ms and ms < 999 then
            stamp = previous:sub(1, 20) .. ("%03dZ"):format(ms + 1)
        elseif ms == 999 then
            -- Find the next UTC second, including day and year rollovers.
            local lo = clock or time()
            local hi = lo + 1
            while hi < 2147483647 and ns.timestamp(hi) <= previous do
                hi = math.min(2147483647, hi + (hi - lo))
            end
            while hi - lo > 1 do
                local mid = math.floor((lo + hi) / 2)
                if ns.timestamp(mid) <= previous then lo = mid else hi = mid end
            end
            if ns.timestamp(hi - 1):sub(1, 20) == previous:sub(1, 20) then stamp = ns.timestamp(hi) end
        end
    end
    assert(not previous or stamp > previous, "Your last sign-up is newer. Check the clock and try again")
    return "{" .. table.concat({'"schema":"udl.event-signup"', '"version":1', '"eventId":' .. ns.quote(event.id),
        '"character":' .. ns.quote(character), '"role":' .. ns.quote(role), '"status":' .. ns.quote(status),
        '"note":' .. ns.quote(note), '"signedAt":' .. ns.quote(stamp)}, ",")
        .. (status == "Coming" and type(since) == "string" and ',"comingSince":' .. ns.quote(since) or "") .. "}"
end

-- Only announce an answer that the local Calendar accepted and kept.
function ns.saveSignup(db, event, me, role, status, roster)
    local selfMember, selfKey = rosterLookup(roster, me, me)
    local charName = canonicalName(selfMember, selfKey, me)
    local key = charName:lower()
    local legacyKey = trim(me):lower()
    local list = db.signups and db.signups[event.id]
    local old = list and (list[key] or (legacyKey ~= key and list[legacyKey]))
    local since = old and old.status == "Coming" and (old.since or old.signedAt) or nil
    local clock = GetServerTime and GetServerTime() or time()
    local json = ns.buildSignup(event, charName, role, status, "", clock, since, old and old.signedAt)
    local record = ns.decode(json)
    local kind, why = ns.receiveCalendar(db, json, record, me, me, roster)
    local saved = db.signups[event.id] and db.signups[event.id][key]
    assert(kind == "signup" and saved and saved.signedAt == record.signedAt and saved.status == status and saved.role == role,
        (not kind and why) or "Your sign-up could not be saved")
    return json
end

-- marks, turn (0.252.0): what is here of former Officers' settings and loot rules, and whose turn it is to answer.
function ns.buildCalendarSync(by, clock, marks, turn)
    return '{"schema":"udl.calendar-sync","version":1,"by":' .. ns.quote(by) .. ',"askedAt":' .. ns.quote(ns.timestamp(clock))
        .. (marks and turn and ',"pve":' .. ns.quote(marks) .. ',"turn":' .. ("%d"):format(turn) or "") .. "}"
end

-- 0.252.0: what one member may fill. The newest stay.
ns.EVENTS_MOST, ns.SIGNUPS_MOST = 300, 500
function ns.receiveCalendar(db, json, record, sender, me, roster)
    if record.version ~= 1 then return nil, "invalid record" end
    db.events, db.signups = db.events or {}, db.signups or {}
    ns.evTurn = ns.evTurn + 1
    if record.schema == "udl.calendar-sync" then
        if not ns.sameName(record.by, sender) then return nil, "not the sender's own request" end
        ns.syncAsk = {who = sender, marks = record.pve, turn = record.turn}
        return "calendar-sync", sender
    elseif record.schema == "udl.event" then
        if not (type(record.id) == "string" and record.id ~= "" and #record.id <= 80 and KINDS[record.kind] and ns.validWhen(record.startsAt)
            and type(record.size) == "number" and record.size >= 2 and record.size <= 40
            and type(record.title) == "string" and #record.title <= 100
            and type(record.place) == "string" and record.place ~= "" and #record.place <= 80
            and type(record.updatedAt) == "string" and #record.updatedAt <= 40
            and (type(record.notes) ~= "string" or #record.notes <= 500)) then
            return nil, "invalid event"
        end
        local hunt = ns.timedKind(record.kind)
        if hunt and not (ns.validWhen(record.ends) and ns.huntSpan(record.from, record.to)) then return nil, "invalid hunt" end
        local senderMember = rosterLookup(roster, sender, me)
        local byOrganizer = sameSignupSender(roster, record.organizer, sender, me)
        local byCouncil = record.cancelled == true and type(record.cancelledBy) == "string" and sameSignupSender(roster, record.cancelledBy, sender, me)
            and senderMember and senderMember.rank == "Inner Council"
        if not (byOrganizer or byCouncil) then return nil, "only the organizer posts or changes an event" end
        local old = db.events[record.id]
        if old and not ns.sameName(old.organizer, record.organizer) then return nil, "event belongs to someone else" end
        if old and old.cancelled and not record.cancelled then return nil, "event was cancelled" end
        if old and old.updatedAt >= record.updatedAt and not (record.cancelled and not old.cancelled) then return "event", record.id end
        db.events[record.id] = {json = ns.minify(json), id = record.id, organizer = record.organizer, kind = record.kind,
            title = record.title, place = record.place, startsAt = record.startsAt, size = record.size, notes = type(record.notes) == "string" and record.notes or nil,
            cancelled = record.cancelled == true, cancelledBy = type(record.cancelledBy) == "string" and record.cancelledBy or nil,
            updatedAt = record.updatedAt, ends = hunt and record.ends or nil, from = hunt and record.from or nil, to = hunt and record.to or nil, count = hunt and type(record.count) == "string" and #record.count <= 90 and record.count or nil}
        if record.cancelled and ns.raidCalledOff then ns.raidCalledOff(db, db.events[record.id]) end
        if record.cancelled and ns.nightOff then ns.nightOff(db, db.events[record.id]) end
        if record.kind == ns.HUNT_KIND and ns.drainWaitingHuntResults then
            ns.drainWaitingHuntResults(db, record.id, roster, GetServerTime and GetServerTime() or time())
        end
        local rows = {}
        for id, e in pairs(db.events) do
            if ns.sameName(e.organizer, record.organizer) then rows[#rows+1] = {at = tostring(e.updatedAt), key = id, drop = function() db.events[id] = nil end} end
        end
        ns.newestStay(rows, ns.EVENTS_MOST)
        return "event", record.id
    elseif record.schema == "udl.event-signup" then
        if not (type(record.eventId) == "string" and ROLES[record.role] and STATUS[record.status]
            and type(record.signedAt) == "string") then
            return nil, "invalid sign-up"
        end
        if not sameSignupSender(roster, record.character, sender, me) then return nil, "not the sender's own sign-up" end
        local list = db.signups[record.eventId] or {}
        local senderMember, senderKey, senderAmbig = rosterLookup(roster, sender, me)
        local canon = (not senderAmbig and senderMember) and canonicalName(senderMember, senderKey, record.character) or trim(record.character)
        local key = canon:lower()
        local rawKey = trim(record.character):lower()
        if key == "" then return nil, "invalid sign-up" end
        local old, migrateKey = list[key], nil
        if not old then
            local selfKey = me and trim(me):lower() or nil
            if sender == me and selfKey and selfKey ~= key and list[selfKey] then
                old, migrateKey = list[selfKey], selfKey
            elseif rawKey ~= key and rawKey ~= "" and list[rawKey] then
                local rawAmbig = type(roster) == "table" and ns.rosterEntry and select(3, ns.rosterEntry(roster, rawKey))
                if not rawAmbig then old, migrateKey = list[rawKey], rawKey end
            end
        end
        if old and old.signedAt >= record.signedAt then return "signup", record.eventId end
        local ev = db.events and db.events[record.eventId]
        local now = GetServerTime and GetServerTime() or time()
        if ev and (ev.kind == ns.RACE_KIND or ev.kind == ns.CONTEST_KIND) and ev.from then
            local started = ns.timestamp(ev.from)
            if old and old.status == "Coming" and record.status ~= "Coming"
                and (now >= ev.from or record.signedAt >= started) then
                return nil, "cannot withdraw once the race or contest has started"
            end
            if (not old or old.status ~= "Coming") and record.status == "Coming"
                and record.signedAt >= started then
                return nil, "sign-ups close once the race or contest has started"
            end
        end
        local since
        if record.status == "Coming" then
            -- 0.228.0: a place already held in the line is kept, whatever the new record says.
            if old and old.status == "Coming" then since = old.since or old.signedAt
            elseif type(record.comingSince) == "string" and #record.comingSince <= 30
                and record.comingSince:find("^%d%d%d%d%-%d%d%-%d%dT%d%d:%d%d:%d%d") and record.comingSince <= record.signedAt then
                since = record.comingSince
            end
        end
        if migrateKey then list[migrateKey] = nil end
        local isMine = (me and sender == me) or (old and old.mine) or nil
        list[key] = {json = ns.minify(json), character = canon, role = record.role, status = record.status,
            note = type(record.note) == "string" and record.note or nil, signedAt = record.signedAt, since = since, mine = isMine}
        db.signups[record.eventId] = list
        local rows = {}
        for id, l in pairs(db.signups) do
            local s = l[key]
            if s then rows[#rows+1] = {at = tostring(s.signedAt), key = id, drop = function() l[key] = nil; if not next(l) then db.signups[id] = nil end end} end
        end
        ns.newestStay(rows, ns.SIGNUPS_MOST)
        return "signup", record.eventId
    end
    return nil, "unsupported record"
end

-- Events from now on, soonest first. Events more than a day past are cleared.
local dayOf, dayBefore
local function soonest(a, b) if a.startsAt ~= b.startsAt then return a.startsAt < b.startsAt end return a.id < b.id end
function ns.upcomingEvents(db, now)
    if dayOf ~= now then dayOf, dayBefore = now, ns.shiftDay(now, -1) end   -- asked every second, and new once a minute
    local yesterday = dayBefore
    local rows = {}
    for id, e in pairs(db.events or {}) do
        if (e.ends or e.startsAt) < yesterday then
            db.events[id] = nil
            if db.signups then db.signups[id] = nil end
        else
            rows[#rows+1] = e
        end
    end
    if #rows > 1 then table.sort(rows, soonest) end
    return rows
end

-- Calendar arithmetic without the clock: days since 1970-01-01 and back (proleptic Gregorian).
local function toDays(y, m, d)
    y = m <= 2 and y - 1 or y
    local era = math.floor(y / 400)
    local yoe = y - era * 400
    local doy = math.floor((153 * (m + (m > 2 and -3 or 9)) + 2) / 5) + d - 1
    local doe = yoe * 365 + math.floor(yoe / 4) - math.floor(yoe / 100) + doy
    return era * 146097 + doe - 719468
end
local function fromDays(z)
    z = z + 719468
    local era = math.floor(z / 146097)
    local doe = z - era * 146097
    local yoe = math.floor((doe - math.floor(doe / 1460) + math.floor(doe / 36524) - math.floor(doe / 146096)) / 365)
    local doy = doe - (365 * yoe + math.floor(yoe / 4) - math.floor(yoe / 100))
    local mp = math.floor((5 * doy + 2) / 153)
    local d = doy - math.floor((153 * mp + 2) / 5) + 1
    local m = mp < 10 and mp + 3 or mp - 9
    return yoe + era * 400 + (m <= 2 and 1 or 0), m, d
end
function ns.addDays(y, m, d, n) return fromDays(toDays(y, m, d) + n) end

-- "YYYY-MM-DD HH:MM" as minutes since 1970, for counting down to events.
function ns.whenToMinutes(when)
    local y, mo, d, h, mi = tostring(when):match("^(%d+)%-(%d+)%-(%d+) (%d+):(%d+)")
    if not y then return 0 end
    return toDays(tonumber(y), tonumber(mo), tonumber(d)) * 1440 + tonumber(h) * 60 + tonumber(mi)
end

-- ISO UTC timestamp ("YYYY-MM-DDTHH:MM:SS...") as seconds since 1970.
function ns.isoToTime(when)
    local y, mo, d, h, mi, s = tostring(when or ""):match("^(%d%d%d%d)%-(%d%d)%-(%d%d)T(%d%d):(%d%d):(%d%d)")
    if not y then return nil end
    return toDays(tonumber(y), tonumber(mo), tonumber(d)) * 86400 + tonumber(h) * 3600 + tonumber(mi) * 60 + tonumber(s)
end

-- "YYYY-MM-DD HH:MM" moved by whole days.
function ns.shiftDay(when, days)
    local y, mo, d, rest = tostring(when):match("^(%d+)%-(%d+)%-(%d+)(.*)$")
    if not y then return when end
    local ny, nm, nd = ns.addDays(tonumber(y), tonumber(mo), tonumber(d), days)
    return ("%04d-%02d-%02d"):format(ny, nm, nd) .. rest
end

-- Who is coming, in sign-up order; past the group size they wait. Also tentative and declined.
function ns.eventRoster(db, event)
    local coming, tentative, declined = {}, {}, {}
    for _, s in pairs(db.signups and db.signups[event.id] or {}) do
        local list = s.status == "Coming" and coming or s.status == "Tentative" and tentative or declined
        list[#list+1] = s
    end
    local order = function(a, b)
        local x, y = a.since or a.signedAt, b.since or b.signedAt
        if x ~= y then return x < y end
        return tostring(a.character) < tostring(b.character)
    end
    table.sort(coming, order); table.sort(tentative, order); table.sort(declined, order)
    local roles = {Tank = 0, Healer = 0, Damage = 0}
    for i, s in ipairs(coming) do
        s.waiting = i > event.size
        if not s.waiting then roles[s.role] = roles[s.role] + 1 end
    end
    return {coming = coming, tentative = tentative, declined = declined, roles = roles,
        confirmed = math.min(#coming, event.size), waiting = math.max(0, #coming - event.size)}
end

-- What this character re-sends when someone asks: only the events and sign-ups they made, still to come.
function ns.myCalendarRecords(db, me, now, roster)
    local out = {}
    local selfMember, selfKey = rosterLookup(roster, me, me)
    local canonKey = canonicalName(selfMember, selfKey, me):lower()
    local rawKey = trim(me):lower()
    for _, e in ipairs(ns.upcomingEvents(db, now)) do
        if sameSignupSender(roster, e.organizer, me, me) or (e.cancelledBy and sameSignupSender(roster, e.cancelledBy, me, me)) then
            out[#out+1] = e.json
        end
        local list = db.signups and db.signups[e.id]
        local s = list and (list[canonKey] or list[rawKey])
        if not s and type(list) == "table" and type(roster) ~= "table" then
            local found, n = nil, 0
            for k, row in pairs(list) do
                if type(row) == "table" then
                    if row.mine then s = row; break end
                    if type(k) == "string" and k:match("^([^%s]+)") == rawKey then found, n = row, n + 1 end
                end
            end
            if not s and n == 1 then s = found end
        end
        if s then out[#out+1] = s.json end
    end
    return out
end

-- Blizzard's events for the next days from the game's calendar, if this client has one.

-- A month as the game's calendar shows it: six weeks of seven days, Sunday first, with the days of the
-- months before and after filling the first and last weeks.
function ns.weekday(y, m, d) return (toDays(y, m, d) + 4) % 7 end  -- 0 Sunday ... 6 Saturday
function ns.daysInMonth(y, m)
    local ny, nm = (m == 12) and y + 1 or y, (m == 12) and 1 or m + 1
    return toDays(ny, nm, 1) - toDays(y, m, 1)
end
function ns.monthGrid(y, m)
    local cells = {}
    local start = toDays(y, m, 1) - ns.weekday(y, m, 1)
    for i = 0, 41 do
        local cy, cm, cd = fromDays(start + i)
        cells[#cells+1] = {y = cy, m = cm, d = cd, inMonth = (cm == m), date = ("%04d-%02d-%02d"):format(cy, cm, cd)}
    end
    return cells
end
ns.MONTH_NAMES = {"January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"}
ns.DAY_NAMES = {"Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"}

-- WoW: Forever's dungeons, raids and battlegrounds for Post Event's Where list (December 2026). A raid
-- or battleground also sets the group size. Anything else can still be typed in.
ns.EVENT_PLACES = {
    Dungeon = {
        {group = "New in Forever"}, {name = "Hall of Thanes"}, {name = "Ruins of Lordaeron"}, {name = "Excavation Site"},
        {name = "City of Dalaran"}, {name = "The Drowned City"}, {name = "Krol'dok Stronghold"}, {name = "Alcaz Prison"},
        {name = "Blackmaw Hold"}, {name = "Shaper's Terrace"},
        {group = "Classic"}, {name = "Ragefire Chasm"}, {name = "Wailing Caverns"}, {name = "The Deadmines"},
        {name = "Shadowfang Keep"}, {name = "Blackfathom Deeps"}, {name = "The Stockade"}, {name = "Gnomeregan"},
        {name = "Razorfen Kraul"}, {name = "Scarlet Monastery: Graveyard"}, {name = "Scarlet Monastery: Library"},
        {name = "Scarlet Monastery: Armory"}, {name = "Scarlet Monastery: Cathedral"}, {name = "Razorfen Downs"},
        {name = "Uldaman"}, {name = "Zul'Farrak"}, {name = "Maraudon"}, {name = "Sunken Temple"},
        {name = "Blackrock Depths"}, {name = "Lower Blackrock Spire"}, {name = "Upper Blackrock Spire"},
        {name = "Dire Maul: East"}, {name = "Dire Maul: West"}, {name = "Dire Maul: North"},
        {name = "Stratholme: Main Gate"}, {name = "Stratholme: Service Gate"}, {name = "Scholomance"},
    },
    Raid = {{name = "Barrow Deeps", size = 10}, {name = "Hyjal Summit", size = 20}, {name = "Onyxia's Lair", size = 40}},
    Battleground = {{name = "Warsong Gulch", size = 10}, {name = "Arathi Basin", size = 15}, {name = "Alterac Valley", size = 40},
        {name = "Darkspear Islands"}},
    Sermon = {{name = "Undercity", size = 40}, {name = "Orgrimmar", size = 40}, {name = "Thunder Bluff", size = 40}, {name = "Brill", size = 40}, {name = "The Sepulcher", size = 40},
        {name = "Tarren Mill", size = 40}, {name = "The Crossroads", size = 40}, {name = "Booty Bay", size = 40}, {name = "The Bulwark", size = 40}},
}

-- Your own time (0.177.0). Events are kept in realm time. shift: how many minutes your clock is ahead of the realm's, to the
-- nearest quarter hour, or nil when both say the same.
function ns.ownShift(realmNow, localNow)
    if not (ns.validWhen(realmNow) and ns.validWhen(localNow)) then return nil end
    local d = math.floor((ns.whenToMinutes(localNow) - ns.whenToMinutes(realmNow)) / 15 + .5) * 15
    return d ~= 0 and d or nil
end
-- "02:15 your time", with the day when it is another one there: "Sat 02:15 your time". nil when there is nothing to add.
function ns.ownTime(when, shift)
    if not (shift and ns.validWhen(when)) then return nil end
    local own = ns.shiftWhen(when, shift)
    local y, m, d = own:match("^(%d+)%-(%d+)%-(%d+)")
    local day = own:sub(1, 10) ~= when:sub(1, 10) and ns.DAY_NAMES[ns.weekday(tonumber(y), tonumber(m), tonumber(d)) + 1]:sub(1, 3) .. " " or ""
    return day .. own:sub(12, 16) .. " your time"
end
