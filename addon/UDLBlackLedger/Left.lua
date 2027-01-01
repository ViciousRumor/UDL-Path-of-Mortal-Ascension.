local _, ns = ...

-- Nobody left out (0.152.0, owner request of December 21, 2026). A new member who comes online but plays alone is brought to
-- their Mentor and the Knights once. Their own Black Ledger says how many days they were online and whether they played with
-- a guildmate. Without it there is not enough information, and nobody calls them left out. The new member never sees any of this.
ns.LEFT_RULE = {watch = 14, online = 3, after = 7}
ns.LEFT_STEPS = {watch = {7, 14, 21, 28}, online = {2, 3, 4, 5}, after = {3, 5, 7, 10, 14}}
ns.LEFT_MAX = 200

local short = ns.shortName
local function low(name) return short(tostring(name or "")):lower() end
local BOOK = {"members", "taken", "told"}
function ns.leftBook(db)
    db.left = type(db.left) == "table" and db.left or {}
    local b = db.left
    for _, k in ipairs(BOOK) do b[k] = type(b[k]) == "table" and b[k] or {} end
    return b                    -- mine: your own days while you are new. rule: Inner Council's days
end
function ns.leftRule(db) return ns.leftBook(db).rule or ns.LEFT_RULE end
function ns.daysBetween(a, b)
    if not (type(a) == "string" and type(b) == "string") then return nil end
    return math.floor((ns.whenToMinutes(b:sub(1, 10) .. " 00:00") - ns.whenToMinutes(a:sub(1, 10) .. " 00:00")) / 1440)
end
-- Inner Council changes the days for everyone. The newest change stands.
function ns.buildLeftRule(me, r, now)
    return ('{"schema":"udl.newcomer-rule","version":1,"by":%s,"watch":%d,"online":%d,"after":%d,"at":%d}'):format(ns.quote(me), r.watch, r.online, r.after, now)
end
function ns.receiveLeftRule(db, json, record, sender, roster)
    if not (roster[sender] and roster[sender].rank == "Inner Council") then return nil, "only Inner Council sets these days" end
    if not ns.sameName(record.by, sender) then return nil, "not the sender's own" end
    local r = {by = short(sender), at = tonumber(record.at) or 0, json = json}
    for k, steps in pairs(ns.LEFT_STEPS) do
        for _, v in ipairs(steps) do if v == record[k] then r[k] = v end end
        if not r[k] then return nil, "no such number of days" end
    end
    local b = ns.leftBook(db)
    if b.rule and r.at <= (b.rule.at or 0) then return nil, "older" end
    b.rule = r
    return "newcomer-rule", r
end

-- Your own days while you are a Recruit or an Initiate, from the first day your Black Ledger saw you in the guild.
function ns.leftNote(db, rank, day, grouped)
    if rank ~= "Recruit" and rank ~= "Initiate" then return nil end
    local b = ns.leftBook(db)
    local m = b.mine or {from = day, last = "", days = 0}
    b.mine = m
    if (ns.daysBetween(m.from, day) or 99) > ns.leftRule(db).watch then return nil end
    local fresh = false
    if m.last ~= day then m.last, m.days, fresh = day, m.days + 1, true end
    if grouped and not m.grouped then m.grouped, fresh = day, true end
    return m, fresh
end
function ns.buildNewcomer(me, m, mentor, now)
    return '{"schema":"udl.newcomer","version":1,"by":' .. ns.quote(me) .. ',"days":' .. math.floor(m.days) .. ',"grouped":' .. ns.quote(m.grouped or "")
        .. ',"mentor":' .. ns.quote(mentor or "") .. (m.score and ',"score":' .. math.floor(m.score) or "") .. ',"at":' .. math.floor(now) .. "}"
end
-- Kept only by those who may be reminded: Knights, Inner Council and the Mentor named.
local function trimLeft(list, at)
    if at > 60 * 86400 then
        local cutoff = at - 60 * 86400
        for k, v in pairs(list) do
            if type(v) ~= "table" or (tonumber(v.at) or 0) < cutoff then list[k] = nil end
        end
    end
    local rows = {}
    for k, v in pairs(list) do
        rows[#rows + 1] = {at = tonumber(v.at) or 0, key = tostring(k), drop = function() list[k] = nil end}
    end
    ns.newestStay(rows, ns.LEFT_MAX)
end
function ns.receiveNewcomer(db, record, sender, me, roster)
    if not roster[sender] or not ns.sameName(record.by, sender) then return nil, "a member speaks only for themselves" end
    if ns.sameName(sender, me) then return nil, "your own" end
    local mentor = tostring(record.mentor or "")
    local mine = roster[me] and roster[me].rank
    local brought = db.talk and db.talk.people and db.talk.people[low(sender)]
    if mine ~= "Knight" and mine ~= "Inner Council" and not (mentor ~= "" and ns.sameName(mentor, me)) and not (brought and ns.sameName(brought.recruiter, me)) then return nil, "not for you" end
    local list, k, at = ns.leftBook(db).members, low(sender), tonumber(record.at) or 0
    if list[k] and at < list[k].at then return nil, "older" end
    list[k] = {name = short(sender), days = tonumber(record.days) or 0, grouped = record.grouped ~= "" and record.grouped or nil, mentor = mentor ~= "" and mentor or nil, at = at,
        score = tonumber(record.score) and math.max(0, math.min(3, math.floor(tonumber(record.score)))) or nil}
    trimLeft(list, at)
    return "newcomer", short(sender)
end
-- One of those reminded takes it, and it clears for the others.
function ns.buildLeftTake(me, name, now)
    return '{"schema":"udl.newcomer-take","version":1,"by":' .. ns.quote(me) .. ',"name":' .. ns.quote(name) .. ',"at":' .. math.floor(now) .. "}"
end
function ns.receiveLeftTake(db, json, record, sender, me, roster, now)
    local senderMember = roster[sender]
    if not senderMember or not ns.sameName(record.by, sender) then return nil, "a member speaks only for themselves" end
    if ns.sameName(record.name, sender) then return nil, "nobody takes themselves" end
    if ns.sameName(record.name, me) then return nil, "not for you" end
    local b, k = ns.leftBook(db), low(record.name)
    local brought = db.talk and db.talk.people and db.talk.people[k]
    local senderRank = senderMember.rank
    local isRecruiter = (brought and ns.sameName(brought.recruiter, sender))
        or (ns.mayRecruit and ns.mayRecruit(db, sender, senderRank))
    if senderRank ~= "Knight" and senderRank ~= "Inner Council" and not isRecruiter then return nil, "only Knights, Inner Council or their recruiter take newcomers" end
    local rank = roster[me] and roster[me].rank
    if rank ~= "Knight" and rank ~= "Inner Council" and not b.members[k] then return nil, "not for you" end
    -- 0.253.0: only a member can be taken. Two who take at once: the first stands on every addon.
    local known = false
    for name in pairs(roster) do if low(name) == k then known = true end end
    if not known then return nil, "not a guild member" end
    local at = tonumber(record.at)
    now = now or (GetServerTime and GetServerTime() or time())
    if not at or at <= 0 or at > now + 600 then return nil, "invalid time" end
    local old = b.taken[k]
    if old and (old.at < at or old.at == at and low(old.by) <= low(sender) or (old.at - at) > 300) then return nil, "taken already" end
    b.taken[k] = {by = short(sender), name = short(record.name), at = at, json = json}
    trimLeft(b.taken, at)
    return "newcomer-take", b.taken[k]
end

-- How a new member stands today, or nil when they are not new. joined: the day this Black Ledger saw them join.
-- "grouped", "unknown" (no Black Ledger of theirs was heard), "early" or "alone".
function ns.leftState(db, name, joined, today)
    local age, rule = ns.daysBetween(joined, today), ns.leftRule(db)
    if not age or age < 0 or age > rule.watch then return nil end
    local m = ns.leftBook(db).members[low(name)]
    if not m then return "unknown", age end
    if m.grouped then return "grouped", age, m end
    if age >= rule.after and m.days >= rule.online then return "alone", age, m end
    return "early", age, m
end
-- Who hears it: the Mentor and the Knights, and the recruiter who brought them. With no Mentor, Inner Council.
function ns.leftFor(m, me, rank, recruiter)
    if recruiter then return true end
    if m.mentor then return ns.sameName(m.mentor, me) or rank == "Knight" end
    return rank == "Inner Council"
end
function ns.leftText(state, age, taken, score)
    local new = "New, day " .. (age + 1) .. ". "
    if state == "unknown" then return new .. "Not enough information" end
    if state == "grouped" and score then return new .. (score >= 3 and "First week done: played with 3 guildmates" or ("Played with %d of 3 guildmates"):format(score)) end
    if state == "grouped" then return new .. "Has played with a guildmate" end
    if taken then return new .. taken.by .. " is on it" end
    return new .. "Has not played with a guildmate yet"
end
ns.PRACTICE_LEFT = {"unknown", "early", "alone", "taken", "grouped"}
