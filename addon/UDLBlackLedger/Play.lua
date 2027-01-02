local _, ns = ...

-- Recruiting, step 3: Play (0.158.0, owner request of December 22, 2026). Guests on Calendar events, and after a run or a
-- battleground: Good company or Avoid for those outside the guild. Nobody outside is ever told, and guests get no guild message.
ns.GUEST_WARN = 10                               -- minutes before the start the recruiter is reminded
ns.GUEST_AFTER = 120                             -- minutes after the start the recruiter is asked, when no run said it is over
ns.GUEST_KEEP = 14 * 86400
ns.GUEST_JOIN = "You rode well with us. Would you like to join <Undead Lords>?"
ns.GUEST_AGAIN = "Good to have you with us. Ride with us again?"
ns.AVOID_REASONS = {"Took loot unfairly", "Left the group", "Harassment"}
ns.AVOID_KEEP = 90 * 86400                       -- shared names expire
ns.AVOID_NAMES = 200                             -- names one member may share
ns.GUESTS_MOST = 200                             -- guests one recruiter may have asked, over all events (0.255.0, Decide 225)
ns.AVOID_MAX = 60                                -- letters in a typed reason
ns.COMPANY_NEED = 2                              -- members who mark the same guildless player before recruiters see them on Interested
ns.PRACTICE_PLAY = {"guest", "soon", "after", "company", "second", "avoid", "share", "warn"}

local short, trim = ns.shortName, ns.adTrim
local function low(name) return short(trim(tostring(name or ""))):lower() end
local function guildmate(roster, name)
    if ns.rosterEntry then
        local m, _, amb = ns.rosterEntry(roster, name)
        return m ~= nil or amb == true
    end
    for n in pairs(roster) do if low(n) == low(name) then return true end end
    return false
end
local function oneName(name)
    if ns.validPlayerName then return ns.validPlayerName(name, 48) end
    name = short(trim(name)):sub(1, 24)
    return name ~= "" and not name:find("%s") and name or nil
end

-- Guests ------------------------------------------------------------------------------------------------------------------------
function ns.buildGuest(me, eventId, name, role, now, off)
    return '{"schema":"udl.guest","version":1,"by":' .. ns.quote(me) .. ',"event":' .. ns.quote(eventId) .. ',"name":' .. ns.quote(name) .. ',"role":' .. ns.quote(role)
        .. ',"off":' .. (off and 1 or 0) .. ',"at":' .. math.floor(now) .. "}"
end
function ns.receiveGuest(db, json, record, sender, roster, now)
    local m, name, at = roster[sender], oneName(record.name), tonumber(record.at) or 0
    if not m or not ns.sameName(record.by, sender) then return nil, "a member speaks only for themselves" end
    if not ns.isRecruiter(db, sender, m) then return nil, "recruiters add guests" end
    if not name or guildmate(roster, name) or type(record.event) ~= "string" or record.event == "" or #record.event > 80 then return nil, "not a guest" end
    if at > now + 600 or now - at > ns.GUEST_KEEP then return nil, "too old" end
    local role = (record.role == "Tank" or record.role == "Healer") and record.role or "Damage"
    db.guests = type(db.guests) == "table" and db.guests or {}
    local list = db.guests[record.event] or {}
    local old = list[low(name)]
    if old and (at < old.at or at == old.at and tostring(record.by) <= old.by) then return nil, "already newer" end
    db.guests[record.event] = list
    list[low(name)] = {name = name, role = role, by = short(sender), at = at, off = tonumber(record.off) == 1 or nil, json = json, asked = old and old.asked, warned = old and old.warned}
    -- 0.255.0 (Decide 225): one recruiter's guests, over all events. The newest stay.
    local rows = {}
    for id, l in pairs(db.guests) do
        for k, g in pairs(l) do
            if g.by == short(sender) then rows[#rows+1] = {at = g.at, key = id .. "|" .. k, drop = function() l[k] = nil; if not next(l) then db.guests[id] = nil end end} end
        end
    end
    ns.newestStay(rows, ns.GUESTS_MOST)
    return "guest", record.event
end
function ns.guestsOf(db, id)
    local out = {}
    for _, g in pairs(db.guests and db.guests[id] or {}) do if not g.off then out[#out+1] = g end end
    table.sort(out, function(a, b) if a.at ~= b.at then return a.at < b.at end return a.name < b.name end)
    return out
end
function ns.guestTrim(db, now)
    for id, list in pairs(db.guests or {}) do
        for k, g in pairs(list) do if now - g.at > ns.GUEST_KEEP then list[k] = nil end end
        if not next(list) then db.guests[id] = nil end
    end
end
-- Guests take a seat and fill a role. They are never in the lists of members who signed up.
ns.oldPlayRoster = ns.eventRoster
function ns.eventRoster(db, event)
    local guests = ns.guestsOf(db, event.id)
    if #guests == 0 then local r = ns.oldPlayRoster(db, event); r.guests = guests; return r end
    local guestSeats = math.min(#guests, event.size)
    local view = setmetatable({size = math.max(0, event.size - guestSeats)}, {__index = event})
    local r = ns.oldPlayRoster(db, view)
    for i, g in ipairs(guests) do
        g.waiting = i > guestSeats or nil
        if g.waiting then r.waiting = r.waiting + 1
        else r.roles[g.role] = r.roles[g.role] + 1 end
    end
    r.guests, r.members, r.confirmed = guests, r.confirmed, r.confirmed + guestSeats
    return r
end
-- What your own guests need now: a reminder before the start, one question after it.
function ns.guestDue(db, me, now, over)
    for id, list in pairs(db.guests or {}) do
        local e = db.events and db.events[id]
        if e and not e.cancelled then
            local left = ns.whenToMinutes(e.startsAt) - now
            for _, g in pairs(list) do
                if not g.off and ns.sameName(g.by, me) then
                    if not g.warned and left <= ns.GUEST_WARN and left > 0 then return "soon", g, e, left end
                    if not g.asked and (left <= -ns.GUEST_AFTER or left <= 0 and over) then return "after", g, e end
                end
            end
        end
    end
end

-- Good company. Members' marks go to recruiters in the good stranger record of 0.146.0, so both ways lead to one list -----------
ns.oldPlayStranger = ns.receiveGoodStranger
function ns.receiveGoodStranger(db, record, sender, roster, now, may)
    local kind, e = ns.oldPlayStranger(db, record, sender, roster, now, may)
    if not kind then return kind, e end
    if record.guild == "none" or record.guild == "has" then e.guild = record.guild end
    local people = ns.talkBook(db).people
    local on = ns.featureOn(db.ui, "recruitplay") and ns.featureOn(db.ui, "recruittalk")
    if on and #e.by >= ns.COMPANY_NEED and e.guild ~= "has" and not people[low(e.name)] then
        table.sort(e.by)
        -- Every recruiter's addon makes the same entry by itself: the names of the members, and no recruiter yet.
        people[low(e.name)] = {name = e.name, class = e.class, level = e.level, status = "New", recruiter = "", added = now, changed = now, claimed = 0, by = e.by[1], via = short(sender),
            enjoy = "", nights = "", bottom = "", friends = "", event = "", from = ("%s and %s"):format(e.by[1], e.by[2])}
        if ns.talkMost then ns.talkMost(db, short(sender)) end
        for i = #db.goodStrangers, 1, -1 do if db.goodStrangers[i] == e then table.remove(db.goodStrangers, i) end end
        return "company", people[low(e.name)]
    end
    return kind, e
end

-- Avoid. Private unless the member shares it with a reason ------------------------------------------------------------------------
local BOOK = {"mine", "shared", "removed", "told"}
function ns.avoidBook(db)
    db.avoid = type(db.avoid) == "table" and db.avoid or {}
    local b = db.avoid
    -- mine: {name, reason, at}, never sent. shared: [name][by] = {name, by, reason, at, off}. removed: [name] = {by, at}.
    for _, k in ipairs(BOOK) do b[k] = type(b[k]) == "table" and b[k] or {} end
    return b
end
function ns.avoidReason(text)
    text = trim(text)
    assert(text ~= "", "Sharing needs a reason")
    assert(#text <= ns.AVOID_MAX, "Keep the reason to " .. ns.AVOID_MAX .. " letters")
    return text
end
function ns.buildAvoid(me, name, reason, now, off)
    return '{"schema":"udl.avoid","version":1,"by":' .. ns.quote(me) .. ',"name":' .. ns.quote(name) .. ',"reason":' .. ns.quote(trim(reason)) .. ',"off":' .. (off and 1 or 0)
        .. ',"at":' .. math.floor(now) .. "}"
end
function ns.buildAvoidRemove(me, name, now)
    return '{"schema":"udl.avoid-remove","version":1,"by":' .. ns.quote(me) .. ',"name":' .. ns.quote(name) .. ',"at":' .. math.floor(now) .. "}"
end
function ns.receiveAvoid(db, json, record, sender, roster, now)
    local m, name, at = roster[sender], oneName(record.name), tonumber(record.at) or 0
    if not m then return nil, "not a guild member" end
    if not name or at > now + 600 or now - at > ns.AVOID_KEEP then return nil, "too old" end
    local b, k = ns.avoidBook(db), low(name)
    if record.schema == "udl.avoid-remove" then
        if not (ns.sameName(record.by, sender) or m.rank == "Inner Council") or not (m.rank == "Knight" or m.rank == "Inner Council") then return nil, "Knights and Inner Council remove a name" end
        local old = b.removed[k]
        if old and at <= old.at then return nil, "already newer" end
        b.removed[k] = {by = short(tostring(record.by)), at = at, name = name, json = json}
        local remover, rows = low(record.by), {}
        for n, r in pairs(b.removed) do
            if type(r) ~= "table" or now - (tonumber(r.at) or 0) > ns.AVOID_KEEP then
                b.removed[n] = nil
            elseif low(r.by) == remover then
                rows[#rows + 1] = {at = tonumber(r.at) or 0, key = n, drop = function() b.removed[n] = nil end}
            end
        end
        ns.newestStay(rows, ns.AVOID_NAMES)
        return "avoid", name
    end
    if not ns.sameName(record.by, sender) then return nil, "a member speaks only for themselves" end
    -- Never a guildmate, and never an enemy player: those have Kill on Sight.
    if guildmate(roster, name) then return nil, "not for guildmates" end
    if ns.kosFind(db, name) then return nil, "that is an enemy player" end
    local reason, off = trim(record.reason):sub(1, ns.AVOID_MAX), tonumber(record.off) == 1
    if reason == "" and not off then return nil, "a report needs a reason" end
    b.shared[k] = b.shared[k] or {}
    local by = short(sender):lower()
    local old = b.shared[k][by]
    if old and at <= old.at then return nil, "already newer" end
    b.shared[k][by] = {name = name, by = short(sender), reason = reason, at = at, off = off or nil, json = json}
    local rows = {}
    for n, list in pairs(b.shared) do
        if list[by] then rows[#rows+1] = {at = list[by].at, key = n, drop = function() list[by] = nil; if not next(list) then b.shared[n] = nil end end} end
    end
    ns.newestStay(rows, ns.AVOID_NAMES)
    return "avoid", name
end
-- The reports that stand: in date, not taken back, and newer than a removal.
function ns.avoidReports(db, name, now)
    local b, k, out = ns.avoidBook(db), low(name), {}
    local gone = b.removed[k] and b.removed[k].at or 0
    for _, r in pairs(b.shared[k] or {}) do if not r.off and r.at > gone and now - r.at <= ns.AVOID_KEEP then out[#out+1] = r end end
    table.sort(out, function(x, y) return x.at < y.at end)
    return out
end
-- One line for you alone, or nil: your own mark, 1 report, or a guild warning.
function ns.avoidLine(db, name, now)
    local reports, mine = ns.avoidReports(db, name, now), ns.avoidBook(db).mine[low(name)]
    if #reports == 0 then return mine and ("You avoid them" .. (mine.reason ~= "" and ": " .. mine.reason or "")) or nil end
    local seen, reasons = {}, {}
    for _, r in ipairs(reports) do if not seen[r.reason:lower()] then seen[r.reason:lower()] = true; if #reasons < 2 then reasons[#reasons+1] = r.reason end end end
    return (#reports == 1 and "1 report: " or "Guild warning, " .. #reports .. " reports: ") .. table.concat(reasons, ". ")
end
function ns.avoidList(db, now)
    local b, seen, out = ns.avoidBook(db), {}, {}
    local function add(name) if not seen[low(name)] then seen[low(name)] = true; out[#out+1] = {name = name, line = ns.avoidLine(db, name, now)} end end
    for _, e in pairs(b.mine) do add(e.name) end
    for _, list in pairs(b.shared) do for _, r in pairs(list) do if #ns.avoidReports(db, r.name, now) > 0 then add(r.name) end end end
    table.sort(out, function(x, y) return x.name < y.name end)
    return out
end
function ns.avoidTrim(db, now)
    local b = ns.avoidBook(db)
    for k, list in pairs(b.shared) do
        for by, r in pairs(list) do if now - r.at > ns.AVOID_KEEP then list[by] = nil end end
        if not next(list) then b.shared[k] = nil end
    end
    for k, r in pairs(b.removed) do if now - r.at > ns.AVOID_KEEP then b.removed[k] = nil end end
end
-- Told again to those who come on line: your own reports and removals. Inner Council passes on every removal.
function ns.myAvoidRecords(db, me, council)
    local b, out = ns.avoidBook(db), {}
    for _, list in pairs(b.shared) do for _, r in pairs(list) do if ns.sameName(r.by, me) and r.json then out[#out+1] = r.json end end end
    for _, r in pairs(b.removed) do if r.json and (council or ns.sameName(r.by, me)) then out[#out+1] = r.json end end
    return out
end
-- "YYYY-MM-DD HH:MM", some minutes later or earlier.
function ns.shiftWhen(when, minutes)
    local h, m = when:match("(%d+):(%d+)$")
    local total = tonumber(h) * 60 + tonumber(m) + minutes
    return ("%s %02d:%02d"):format(ns.shiftDay(when:sub(1, 10), math.floor(total / 1440)):sub(1, 10), math.floor(total % 1440 / 60), total % 60)
end
