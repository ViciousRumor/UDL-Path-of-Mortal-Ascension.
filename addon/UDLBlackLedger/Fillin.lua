local _, ns = ...

-- Raid fill-ins (0.148.0, owner request of December 21, 2026). When someone leaves the raid, the leader sees which online
-- guildmates can take the place: their class can do the role, they are high enough, and they are not locked or share the
-- raid ID. The lockout record members already share (Keys.lua) now carries the raid ID in a field older versions ignore.
-- Asks and answers are confirmed whispers between addons (schema udl.fillin). The leader still sends the invite.

ns.FILL_KEEP = 900             -- seconds an ask or a search is kept
ns.FILL_GAP = 60               -- least seconds between two rounds of asking
ns.FILL_LEVELS = {50, 55, 58, 60}
ns.FILL_ROLES = {"Any", "Tank", "Healer", "Damage"}
ns.FILL_BREAK = 0.6            -- a raid under this share of its largest size is breaking up: nobody is looked for
local CAN = {Tank = {WARRIOR = true, PALADIN = true, DRUID = true}, Healer = {PRIEST = true, PALADIN = true, SHAMAN = true, DRUID = true}}

local short = ns.shortName
local function low(name) return short(tostring(name or "")):lower() end
local function plain(place) return (tostring(place or ""):lower():gsub("^the%s+", ""):gsub("[^%w]", "")) end
function ns.samePlace(a, b) local p = plain(a); return p ~= "" and p == plain(b) end

-- The class, because the game does not say what a guildmate is playing. A class the list does not know may do anything.
function ns.classCan(class, role)
    local list = CAN[role or ""]
    class = tostring(class or ""):upper()
    if not list or class == "" then return true end
    return list[class] == true
end

-- The lock for a place that still holds at a time, or nil.
function ns.lockFor(locks, place, at)
    for _, l in ipairs(locks or {}) do
        if ns.samePlace(l.place, place) and (tonumber(l.reset) or 0) > at then return l end
    end
    return nil
end
-- A member's lock against the leader's. "free": not locked. "same": the same raid ID. "other": another one.
-- "ask": locked, but a raid ID is missing.
function ns.lockWith(theirs, leaders)
    if not theirs then return "free" end
    if not theirs.id or (leaders and not leaders.id) then return "ask" end
    if leaders and leaders.id == theirs.id then return "same" end
    return "other"
end
local ORDER = {same = 1, free = 2, ask = 3, unknown = 4}
-- Who can fill in. opts: place, lock (the leader's own lock or nil), needs {role, ...}, level, group {[low name] = true},
-- me, now, can (true when a member's addon can be asked). Returns {name, class, level, role, state, age}, the surest first.
function ns.fillList(db, roster, opts)
    local out, members = {}, ns.keyBook(db).members
    for rname, m in pairs(roster) do
        local name = short(rname)
        if m.online and low(name) ~= low(opts.me) and not opts.group[low(name)] and (tonumber(m.level) or 0) >= opts.level then
            local role
            for _, r in ipairs(opts.needs) do if not role and ns.classCan(m.classFile or m.class, r) then role = r end end
            local rec = members[name]
            local state = rec and ns.lockWith(ns.lockFor(rec.locks, opts.place, opts.now), opts.lock) or "unknown"
            if role and state ~= "other" then
                out[#out+1] = {name = name, class = m.class or "", level = tonumber(m.level) or 0, role = role, state = state,
                    age = rec and math.max(0, opts.now - (rec.at or 0)) or nil, addon = opts.can == nil or opts.can(name) == true}
            end
        end
    end
    table.sort(out, function(a, b)
        if ORDER[a.state] ~= ORDER[b.state] then return ORDER[a.state] < ORDER[b.state] end
        return a.name < b.name
    end)
    return out
end
-- One click asks only those who surely can come and whose addon can answer.
function ns.fillAskable(r) return r.addon and (r.state == "free" or r.state == "same") end
ns.FILL_STATES = {free = "not locked", same = "same raid ID", ask = "Locked, ask which raid", other = "locked to another raid ID", unknown = "no lockout record"}
function ns.fillLine(r)
    local age = r.age and (r.age < 60 and ", record is new" or (", record %s old"):format(ns.spanDays(r.age))) or ""
    return ("%s, %s: %s%s"):format(r.name, r.class ~= "" and r.class or "?", ns.FILL_STATES[r.state], age)
end
function ns.fillWhisper(place, role, state)
    return ("Hi! %s needs %s. Can you fill in?%s"):format(place, role == "Any" and "one more" or "a " .. role, state == "ask" and " Which raid ID are you locked to?" or "")
end

-- Sign-ups. theirs: the member's own locks. organizer: the organizer's record, nil when there is none. at: the start.
function ns.signLock(place, theirs, organizer, at)
    local mine = ns.lockFor(theirs, place, at)
    if not mine then return "free" end
    if not organizer then return "ask" end
    return ns.lockWith(mine, ns.lockFor(organizer.locks, place, at))
end

-- Asks -----------------------------------------------------------------------------------------------------------
function ns.fillBook(db)
    db.fillin = type(db.fillin) == "table" and db.fillin or {}
    db.fillin.asks = type(db.fillin.asks) == "table" and db.fillin.asks or {}   -- [asker] = {by, place, role, id, at, joined}
    return db.fillin              -- .mine = {place, gone = {{name, role}}, at, asked, yes, invited, askedAt}
end
function ns.fillTrim(db, now)
    local g = ns.fillBook(db)
    for k, a in pairs(g.asks) do if now - a.at > ns.FILL_KEEP then g.asks[k] = nil end end
    if g.mine and now - g.mine.at > ns.FILL_KEEP then g.mine = nil end
end
-- kind: "ask", "yes" or "stop".
function ns.buildFill(me, kind, place, role, id, now)
    return '{"schema":"udl.fillin","version":1,"by":' .. ns.quote(me) .. ',"kind":' .. ns.quote(kind) .. ',"place":' .. ns.quote(tostring(place or ""):sub(1, 40))
        .. ',"role":' .. ns.quote(role or "Any") .. ',"id":' .. math.floor(tonumber(id) or 0) .. ',"at":' .. math.floor(tonumber(now) or 0) .. "}"
end
-- Returns "fillin" and {kind, by, place, role}.
function ns.receiveFill(db, record, sender, roster, now)
    if not roster[sender] then return nil, "not a guild member" end
    if not ns.sameName(record.by, sender) then return nil, "a member speaks only for themselves" end
    local at = tonumber(record.at) or 0
    if now - at > ns.FILL_KEEP or at - now > 300 then return nil, "too old" end
    local g, by = ns.fillBook(db), short(sender)
    local place, role = tostring(record.place or ""):gsub("[%c|]", ""):sub(1, 40), tostring(record.role or "Any")
    if place == "" then return nil, "no raid" end
    if role ~= "Tank" and role ~= "Healer" and role ~= "Damage" then role = "Any" end
    if record.kind == "ask" then
        local id = tonumber(record.id) or 0
        g.asks[low(by)] = {by = by, place = place, role = role, id = id > 0 and id or nil, at = at}
    elseif record.kind == "stop" then
        if not g.asks[low(by)] then return nil, "nothing to stop" end
        g.asks[low(by)] = nil
    elseif record.kind == "yes" then
        local m = g.mine
        if not (m and ns.samePlace(m.place, place) and m.asked[low(by)]) then return nil, "nobody asked" end
        if m.yes[low(by)] then return nil, "said already" end
        m.yes[low(by)] = by
    else return nil, "unknown kind" end
    return "fillin", {kind = record.kind, by = by, place = place, role = role}
end

-- Who left between two looks at the raid. before and now: {[low name] = {name, role}}.
function ns.fillGone(before, now)
    local out = {}
    for k, m in pairs(before or {}) do if not now[k] then out[#out+1] = m end end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end
-- When several people arrive together, match everyone who returned first.
-- Only then use roles, then open slots and finally the old first-slot fallback.
function ns.fillArrivals(m, before, now, roleOf)
    local arrivals = ns.fillGone(now, before)
    if #arrivals == 0 then return false end
    local left = m.gone
    local waiting = {}
    for _, x in ipairs(arrivals) do
        local k = low(x.name)
        m.yes[k], m.invited[k] = nil, nil
        local at
        for i, y in ipairs(left) do if y.name and low(y.name) == k then at = i; break end end
        if at then table.remove(left, at) else waiting[#waiting+1] = x end
    end
    local unmatched = 0
    for _, x in ipairs(waiting) do
        local role = x.role or (roleOf and roleOf(x, m.place))
        local at
        if role and role ~= "Any" then
            for i, y in ipairs(left) do if y.role == role then at = i; break end end
        end
        if at then table.remove(left, at) else unmatched = unmatched + 1 end
    end
    for _ = 1, math.min(unmatched, #left) do
        local at = 1
        for i, y in ipairs(left) do if y.role == "Any" then at = i; break end end
        table.remove(left, at)
    end
    return true
end
function ns.fillNeeds(m)
    local seen, out = {}, {}
    for _, g in ipairs(m and m.gone or {}) do if not seen[g.role] then seen[g.role] = true; out[#out+1] = g.role end end
    if #out == 0 then out[1] = "Any" end
    return out
end
-- What practice walks through, one step for each /bl practice fill.
ns.PRACTICE_FILL = {"left", "yes", "asked", "locked"}
