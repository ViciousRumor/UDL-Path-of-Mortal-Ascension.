local _, ns = ...

-- The Roster Book (December 18, 2026). Written for the Black Ledger from scratch.
-- A guild history kept by the Inner Council's addons: join dates, rank changes, level-ups, note changes,
-- members gone quiet and members coming back, and a ban list. Each Council addon records what it sees of the
-- game's roster and shares new entries with the other Council members only. A member sees only their own record.
-- Birthdays are each member's own choice: month and day, never a year, shared with the guild only if they set one.

ns.ROSTER_LOG_KEEP = 600         -- entries kept in the guild log
ns.ROSTER_DEDUPE = 2 * 86400     -- seconds: two Council addons seeing the same change this close is one entry
ns.RETURN_AWAY = 14              -- days away that make a member's return news
ns.INACTIVE_STEPS = {14, 30, 60, 90}
ns.INACTIVE_DEFAULT = 30

ns.ROSTER_KINDS = {joined = "Joined", rejoined = "Rejoined", left = "Left", promoted = "Promoted", demoted = "Demoted",
    level = "Level", note = "Public note", onote = "Officer note", returned = "Returned", banned = "Banned player rejoined"}

local function key(name) return ns.shortName(tostring(name or "")):lower() end
local function day(at) return date("!%Y-%m-%d", math.floor(tonumber(at) or 0)) end
ns.rosterKey = key

function ns.rosterBook(db)
    db.rosterBook = type(db.rosterBook) == "table" and db.rosterBook or {}
    local b = db.rosterBook
    b.members = type(b.members) == "table" and b.members or {}
    b.log = type(b.log) == "table" and b.log or {}
    b.bans = type(b.bans) == "table" and b.bans or {}
    b.former = type(b.former) == "table" and b.former or {}
    return b
end

-- One log entry: {kind, name, at, from, to, by}. Returns the entry when it is new, nil when the book had it.
function ns.bookAdd(book, e)
    if type(e) ~= "table" or not ns.ROSTER_KINDS[e.kind] or type(e.name) ~= "string" or e.name == "" or not tonumber(e.at) then return nil end
    local entry = {kind = e.kind, name = e.name, at = math.floor(tonumber(e.at)), from = e.from ~= nil and tostring(e.from) or nil,
        to = e.to ~= nil and tostring(e.to) or nil, by = e.by and ns.shortName(e.by) or nil}
    local k = key(entry.name)
    for _, old in ipairs(book.log) do
        if old.kind == entry.kind and key(old.name) == k and math.abs(old.at - entry.at) <= ns.ROSTER_DEDUPE then
            if entry.kind == "level" or entry.kind == "returned" or ((old.from == entry.from) and (old.to == entry.to)) then
                -- The same change, seen by two addons: keep the earlier moment, the wider level span.
                if entry.kind == "level" then
                    if tonumber(entry.to) and tonumber(old.to) and tonumber(entry.to) > tonumber(old.to) then old.to = entry.to end
                    if tonumber(entry.from) and tonumber(old.from) and tonumber(entry.from) < tonumber(old.from) then old.from = entry.from end
                end
                if entry.at < old.at then old.at = entry.at end
                return nil
            end
        end
    end
    table.insert(book.log, entry)
    table.sort(book.log, function(a, b) if a.at ~= b.at then return a.at > b.at end return tostring(a.kind) < tostring(b.kind) end)
    while #book.log > ns.ROSTER_LOG_KEEP do table.remove(book.log) end
    -- Join dates follow the log: the earliest join anyone recorded.
    local m = book.members[k]
    if m and (entry.kind == "joined" or entry.kind == "rejoined") and (not m.joined or entry.at < m.joined) then m.joined = entry.at end
    if m and (entry.kind == "promoted" or entry.kind == "demoted") and (not m.rankAt or entry.at > m.rankAt) then m.rankAt = entry.at end
    return entry
end

-- Compare the roster with the book. ch: what ns.rosterChanges found (joined, left, promoted, demoted).
-- canOfficer: whether this character can read officer notes. Returns the new entries.
function ns.bookUpdate(book, roster, ch, now, by, canOfficer)
    local added = {}
    local function add(e)
        e.by = by
        local entry = ns.bookAdd(book, e)
        if entry then added[#added+1] = entry end
    end
    local first = not book.started
    book.started = book.started or now
    local joinedSet = {}
    for _, name in ipairs(ch and ch.joined or {}) do joinedSet[key(name)] = name end
    for name, m in pairs(roster) do
        local k = key(name)
        local b = book.members[k]
        if not b then b = {name = name, firstSeen = now}; book.members[k] = b end
        b.name = name
        if not first then
            local lvl, old = tonumber(m.level), tonumber(b.level)
            if lvl and old and lvl > old then add({kind = "level", name = name, at = now, from = old, to = lvl}) end
            if type(m.note) == "string" and type(b.note) == "string" and m.note ~= b.note then
                add({kind = "note", name = name, at = now, from = b.note, to = m.note})
            end
            if canOfficer and type(m.onote) == "string" and type(b.onote) == "string" and m.onote ~= b.onote then
                add({kind = "onote", name = name, at = now, from = b.onote, to = m.onote})
            end
            if m.online and tonumber(b.away) and b.away >= ns.RETURN_AWAY then
                add({kind = "returned", name = name, at = now, to = b.away})
            end
        end
        if m.online then b.away, b.lastOnline = 0, now
        elseif tonumber(m.daysAway) then b.away = m.daysAway end
        b.level, b.rankName = tonumber(m.level) or b.level, m.rankName or b.rankName
        if type(m.note) == "string" then b.note = m.note end
        if canOfficer and type(m.onote) == "string" then b.onote = m.onote end
    end
    for k, name in pairs(joinedSet) do
        local again = book.former[k] ~= nil
        add({kind = again and "rejoined" or "joined", name = name, at = now})
        if book.members[k] then book.members[k].joined = book.members[k].joined or now end
        book.former[k] = nil
        local ban = book.bans[k]
        if ban and not ban.removed then add({kind = "banned", name = name, at = now, to = ban.reason}) end
    end
    for _, c in ipairs(ch and ch.promoted or {}) do add({kind = "promoted", name = c.name, at = now, from = c.from, to = c.to}) end
    for _, c in ipairs(ch and ch.demoted or {}) do add({kind = "demoted", name = c.name, at = now, from = c.from, to = c.to}) end
    for _, c in ipairs(ch and ch.left or {}) do
        local k = key(c.name)
        local b = book.members[k]
        local shown = b and b.name or c.name
        add({kind = "left", name = shown, at = now})
        book.former[k] = {name = shown, at = now, joined = b and b.joined}
        book.members[k] = nil
    end
    return added
end

-- One plain line for a log entry.
function ns.bookLine(e)
    local when = ns.displayDate(e.at)
    local who = tostring(e.name)
    if e.kind == "joined" then return ("%s  %s joined the guild"):format(when, who) end
    if e.kind == "rejoined" then return ("%s  %s rejoined the guild"):format(when, who) end
    if e.kind == "left" then return ("%s  %s left the guild"):format(when, who) end
    if e.kind == "promoted" then return ("%s  %s promoted to %s%s"):format(when, who, e.to or "?", e.from and (" (was " .. e.from .. ")") or "") end
    if e.kind == "demoted" then return ("%s  %s's rank is now %s%s"):format(when, who, e.to or "?", e.from and (" (was " .. e.from .. ")") or "") end
    if e.kind == "level" then return ("%s  %s reached level %s%s"):format(when, who, e.to or "?", e.from and (" (was " .. e.from .. ")") or "") end
    if e.kind == "note" then return ("%s  %s's public note: \"%s\" (was \"%s\")"):format(when, who, e.to or "", e.from or "") end
    if e.kind == "onote" then return ("%s  %s's officer note: \"%s\" (was \"%s\")"):format(when, who, e.to or "", e.from or "") end
    if e.kind == "returned" then return ("%s  %s came back after %s days away"):format(when, who, e.to or "?") end
    if e.kind == "banned" then return ("%s  BANNED %s rejoined the guild. Reason: %s"):format(when, who, e.to or "none given") end
    return when .. "  " .. who
end

-- The log, newest first, for a name (part of one, or exact when exactMatch) and a kind, both optional.
function ns.bookFilter(book, text, kind, limit, exactMatch)
    local out, find = {}, text and text ~= "" and text:lower() or nil
    for _, e in ipairs(book.log) do
        local matched = not find or (exactMatch and ns.sameName(e.name, find) or not exactMatch and tostring(e.name):lower():find(find, 1, true))
        if (not kind or e.kind == kind) and matched then
            out[#out+1] = e
            if limit and #out >= limit then break end
        end
    end
    return out
end

-- Members offline this many days or more, longest first.
function ns.inactiveList(roster, days)
    local out = {}
    for name, m in pairs(roster) do
        if not m.online and tonumber(m.daysAway) and m.daysAway >= days then
            out[#out+1] = {name = name, days = m.daysAway, rankName = m.rankName, level = m.level}
        end
    end
    table.sort(out, function(a, b) if a.days ~= b.days then return a.days > b.days end return a.name < b.name end)
    return out
end

-- Bans -------------------------------------------------------------------------------------------------------

function ns.buildRosterBan(by, name, reason, removed, now)
    return '{"schema":"udl.roster-ban","version":1,"by":' .. ns.quote(by) .. ',"name":' .. ns.quote(name) .. ',"reason":' .. ns.quote(reason or "")
        .. ',"removed":' .. (removed and "true" or "false") .. ',"at":' .. math.floor(tonumber(now) or 0) .. "}"
end
function ns.noteBan(book, record)
    local name, at = tostring(record.name or ""), tonumber(record.at)
    if name == "" or not at then return nil, "invalid ban" end
    local k = key(name)
    local old = book.bans[k]
    if old and old.at > at then return "roster-ban", old end
    book.bans[k] = {name = ns.shortName(name), reason = tostring(record.reason or ""):sub(1, 200), by = ns.shortName(record.by or "?"), at = at,
        removed = record.removed == true or nil}
    return "roster-ban", book.bans[k]
end
function ns.banOf(book, name)
    local b = book.bans[key(name)]
    if b and not b.removed then return b end
    return nil
end
function ns.banList(book)
    local out = {}
    for _, b in pairs(book.bans) do if not b.removed then out[#out+1] = b end end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

-- Council messages: new log entries and bans travel only between Inner Council addons.
function ns.buildRosterLog(by, e)
    local parts = {'{"schema":"udl.roster-log","version":1,"by":' .. ns.quote(by), ',"kind":' .. ns.quote(e.kind), ',"name":' .. ns.quote(e.name),
        ',"at":' .. math.floor(e.at)}
    if e.from ~= nil then parts[#parts+1] = ',"from":' .. ns.quote(tostring(e.from)) end
    if e.to ~= nil then parts[#parts+1] = ',"to":' .. ns.quote(tostring(e.to)) end
    parts[#parts+1] = "}"
    return table.concat(parts)
end
local function council(roster, name)
    local m = roster[name] or roster[ns.shortName(name or "")]
    return m and m.rank == "Inner Council"
end
function ns.receiveRosterLog(db, record, sender, me, roster)
    if not council(roster, sender) then return nil, "only Inner Council shares the Roster Book" end
    if not council(roster, me) then return nil, "the Roster Book is for Inner Council" end
    if not ns.sameName(record.by or "", sender) then return nil, "a Council member shares only what they saw" end
    local cap = record.kind == "banned" and 200 or 40
    for _, key in ipairs({"from", "to"}) do
        if type(record[key]) == "table" or #tostring(record[key] or "") > cap then return nil, "not a Roster Book line" end
    end
    local entry = ns.bookAdd(ns.rosterBook(db), {kind = record.kind, name = record.name, at = record.at, from = record.from, to = record.to, by = sender})
    return "roster-log", entry
end
function ns.receiveRosterBan(db, record, sender, me, roster)
    if not council(roster, sender) then return nil, "only Inner Council keeps the ban list" end
    if not council(roster, me) then return nil, "the ban list is for Inner Council" end
    if not ns.sameName(record.by or "", sender) then return nil, "a Council member signs only their own ban" end
    return ns.noteBan(ns.rosterBook(db), record)
end

-- Birthdays --------------------------------------------------------------------------------------------------

local DAYS = {31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31}
ns.MONTHS = {"January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"}
-- "03-14", "3/14" or "3 14" to month and day. Returns nil when it is not a real day.
function ns.parseBirthday(text)
    local m, d = tostring(text or ""):match("^%s*(%d%d?)%s*[%-/%. ]%s*(%d%d?)%s*$")
    m, d = tonumber(m), tonumber(d)
    if not (m and d) or m % 1 ~= 0 or d % 1 ~= 0 or m < 1 or m > 12 or d < 1 or d > DAYS[m] then return nil end
    return m, d
end
function ns.buildBirthday(by, month, day, now)
    return '{"schema":"udl.birthday","version":1,"by":' .. ns.quote(by) .. ',"month":' .. (tonumber(month) or 0) .. ',"day":' .. (tonumber(day) or 0)
        .. ',"at":' .. math.floor(tonumber(now) or 0) .. "}"
end
function ns.noteBirthday(db, record, sender)
    db.birthdays = type(db.birthdays) == "table" and db.birthdays or {}
    local k, at = key(sender), tonumber(record.at) or 0
    local old = db.birthdays[k]
    if old and (old.at or 0) > at then return "birthday", old end
    local m, d = tonumber(record.month), tonumber(record.day)
    if m == 0 and d == 0 then db.birthdays[k] = {name = ns.shortName(sender), at = at, cleared = true}; return "birthday", db.birthdays[k] end
    if not (m and d) or m % 1 ~= 0 or d % 1 ~= 0 or m < 1 or m > 12 or d < 1 or d > DAYS[m] then return nil, "not a real day" end
    db.birthdays[k] = {name = ns.shortName(sender), month = m, day = d, at = at}
    return "birthday", db.birthdays[k]
end
function ns.receiveBirthday(db, record, sender, roster)
    local m, rk
    if ns.rosterEntry then m, rk = ns.rosterEntry(roster, sender) else m = roster[sender] end
    if not m then return nil, "not a guild member" end
    if not ns.sameName(record.by or "", sender) then return nil, "a member sets only their own birthday" end
    return ns.noteBirthday(db, record, rk or sender)
end
function ns.birthdayOf(db, name)
    local b = db.birthdays and db.birthdays[key(name)]
    if b and not b.cleared and b.month then return b end
    return nil
end
function ns.birthdayText(b) return ns.displayDate(b) end
-- Birthdays in a month, by day; today's are marked.
function ns.birthdaysIn(db, month, roster)
    local out = {}
    for _, b in pairs(db.birthdays or {}) do
        local on = not roster or roster[b.name] ~= nil
            or (ns.rosterEntry and (select(1, ns.rosterEntry(roster, b.name)) ~= nil or select(3, ns.rosterEntry(roster, b.name)) == true))
        if not b.cleared and b.month == month and on then out[#out+1] = b end
    end
    table.sort(out, function(a, b) if a.day ~= b.day then return a.day < b.day end return a.name < b.name end)
    return out
end

-- Your own record -----------------------------------------------------------------------------------------------

-- What your own addon has seen of you: the day it first saw you in the guild, and your rank changes.
function ns.myRecord(db, mine, now)
    db.myRecord = type(db.myRecord) == "table" and db.myRecord or {}
    local r = db.myRecord
    r.ranks = type(r.ranks) == "table" and r.ranks or {}
    if not mine then return r end
    r.firstSeen = r.firstSeen or now
    if mine.rankName and r.rankName and mine.rankName ~= r.rankName then
        table.insert(r.ranks, 1, {at = now, from = r.rankName, to = mine.rankName})
        while #r.ranks > 50 do table.remove(r.ranks) end
    end
    r.rankName = mine.rankName or r.rankName
    return r
end

-- Export -----------------------------------------------------------------------------------------------------

function ns.bookExport(book, roster, db)
    local rows = {"Name | Guild rank | Level | Joined | Last rank change | Days away | Main | Birthday"}
    local names = {}
    for name in pairs(roster) do names[#names+1] = name end
    table.sort(names)
    for _, name in ipairs(names) do
        local m, b = roster[name], book.members[key(name)] or {}
        local main = ns.mainOf(db, name)
        local bd = ns.birthdayOf(db, name)
        rows[#rows+1] = table.concat({name, tostring(m.rankName or ""), tostring(m.level or ""),
            b.joined and day(b.joined) or "", b.rankAt and day(b.rankAt) or "", tostring(m.online and 0 or (m.daysAway or "")),
            ns.sameName(main, name) and "" or main, bd and ns.birthdayText(bd) or ""}, " | ")
    end
    return table.concat(rows, "\n")
end
