local _, ns = ...

-- Recruiting, step 4: Stay (0.159.0, owner request of December 22, 2026). One goal for a new member's first week: play with three
-- different guildmates. It is part of Nobody left out (Left.lua): the new member's own Black Ledger counts and tells only their
-- Mentor, their recruiter, Knights and Inner Council. Without it there is not enough information.
ns.WEEK_GOAL = 3
ns.WEEK_DAYS = 7
ns.WEEK_SECONDS = 300                            -- together this long is playing together
ns.WEEK_LEVELS = 10                              -- how far apart a helper's level may be
ns.PRACTICE_STAY = {"goal", "friend", "done"}
ns.PRACTICE_STAY_SEEN = {"none", "one", "done"}
ns.PRACTICE_JOURNEY = {"ad", "whisper", "talk", "guest", "after", "joined", "week", "stay"}

local short = ns.shortName
local function low(name) return short(tostring(name or "")):lower() end
local function names(text) local out = {}; for n in tostring(text or ""):gmatch("[^,]+") do n = short(ns.adTrim(n)):sub(1, 24); if n ~= "" and #out < 10 then out[#out+1] = n end end return out end
ns.weekNames = names

-- Friends who joined with you count, but one of the three must be someone new to you.
function ns.weekScore(with, friends)
    local known, old, new = {}, 0, 0
    for _, n in ipairs(friends or {}) do known[low(n)] = true end
    for _, n in ipairs(with or {}) do if known[low(n)] then old = old + 1 else new = new + 1 end end
    return math.min(ns.WEEK_GOAL, new + math.min(ns.WEEK_GOAL - 1, old)), new == 0 and old >= ns.WEEK_GOAL - 1
end
-- One more guildmate you played with. True when they are new on the list.
function ns.weekMet(m, name)
    m.with = m.with or {}
    for _, n in ipairs(m.with) do if low(n) == low(name) then return false end end
    if #m.with >= 10 then return false end
    m.with[#m.with+1] = short(name)
    return true
end
-- Your own week: {score, with, friends, recruiter, needNew, day} while it is on, or nil.
function ns.weekMine(db, today)
    local b = ns.leftBook(db)
    local m = b.mine
    local age = m and ns.daysBetween(m.from, today)
    if not age or age < 0 or age > ns.leftRule(db).watch then return nil end
    local r = b.recruited or {}
    local score, needNew = ns.weekScore(m.with, r.friends)
    if score >= ns.WEEK_GOAL and age >= ns.WEEK_DAYS then return nil end
    return {score = score, needNew = needNew, with = m.with or {}, friends = r.friends or {}, recruiter = r.by, day = age + 1, done = score >= ns.WEEK_GOAL}
end
-- The recruiter's addon tells the new member who their recruiter is and which friends came with them.
function ns.buildRecruited(me, name, friends, now)
    return '{"schema":"udl.recruited","version":1,"by":' .. ns.quote(me) .. ',"name":' .. ns.quote(name) .. ',"friends":' .. ns.quote(table.concat(friends, ",")) .. ',"at":' .. math.floor(now) .. "}"
end
function ns.receiveRecruited(db, record, sender, me, roster)
    if not ns.sameName(record.by, sender) or not ns.isRecruiter(db, sender, roster[sender]) then return nil, "recruiters only" end
    local rank = roster[me] and roster[me].rank
    if not ns.sameName(record.name, me) or rank ~= "Recruit" and rank ~= "Initiate" then return nil, "not for you" end
    local b, at = ns.leftBook(db), tonumber(record.at) or 0
    if type(b.recruited) == "table" and at < (tonumber(b.recruited.at) or 0) then return nil, "older" end
    b.recruited = {by = short(sender), friends = names(record.friends), at = at}
    return "recruited", b.recruited
end
-- Happy to help new members: off until a member turns it on. The newest choice stands.
function ns.buildHelper(me, on, now)
    return '{"schema":"udl.helper","version":1,"by":' .. ns.quote(me) .. ',"on":' .. (on and 1 or 0) .. ',"at":' .. math.floor(now) .. "}"
end
function ns.receiveHelper(db, record, sender, roster)
    if not roster[sender] or not ns.sameName(record.by, sender) then return nil, "a member speaks only for themselves" end
    local b, at = ns.leftBook(db), tonumber(record.at) or 0
    b.helpers = b.helpers or {}
    local old = b.helpers[low(sender)]
    if type(old) == "table" and at < (tonumber(old.at) or 0) then return nil, "older" end
    b.helpers[low(sender)] = {name = short(sender), on = tonumber(record.on) == 1, at = at}
    return "helper"
end
-- Up to three helpers on line and near your level whom you have not played with, the nearest level first.
function ns.weekHelpers(db, week, me, roster)
    local mine, met, out = nil, {}, {}
    for n, m in pairs(roster) do if ns.sameName(n, me) then mine = m.level end end
    for _, n in ipairs(week.with) do met[low(n)] = true end
    for n, m in pairs(roster) do
        local h = (ns.leftBook(db).helpers or {})[low(n)]
        local apart = math.abs((tonumber(m.level) or 0) - (tonumber(mine) or tonumber(m.level) or 0))
        if h and h.on and m.online and not ns.sameName(n, me) and not met[low(n)] and apart <= ns.WEEK_LEVELS then out[#out+1] = {name = short(n), level = tonumber(m.level) or 0, apart = apart} end
    end
    table.sort(out, function(a, b) if a.apart ~= b.apart then return a.apart < b.apart end return a.name < b.name end)
    while #out > 3 do table.remove(out) end
    return out
end
