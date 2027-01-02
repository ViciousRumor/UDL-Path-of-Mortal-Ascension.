local _, ns = ...

-- Guild hunt (0.179.0, owner request of December 23, 2026). A Calendar event with a zone or anywhere, a start and an end.
-- Every open world kill by a member who signed up counts between the two. The kill travels in the war record each addon sends
-- anyway, with one number more, so a hunt has no message of its own while it runs. After the end each hunter sends their list
-- once. The same enemy killed by several members at about the same time is one death and counts once, for the first of them.
ns.HUNT_KIND = "Guild hunt"
ns.HUNT_ANY = "Anywhere"
ns.HUNT_LONG = {30, 60, 120, 180, 240, 480, 1440, 2880}     -- minutes to choose from
ns.HUNT_SAME = 30             -- the same enemy within this many seconds is one death
ns.HUNT_SETTLE = 120          -- seconds after the end before the result is told
ns.HUNT_KEEP = 35 * 86400
ns.HUNT_UNKNOWN = 30         -- hunts one member may tell of that are not on the Calendar here
ns.HUNT_MOST = 150            -- most kills one member sends
ns.HUNT_ZONES = {"Alterac Mountains", "Arathi Highlands", "Ashenvale", "Azshara", "Badlands", "Blasted Lands", "Burning Steppes", "Darkshore",
    "Deadwind Pass", "Desolace", "Dun Morogh", "Durotar", "Duskwood", "Dustwallow Marsh", "Eastern Plaguelands", "Elwynn Forest", "Felwood",
    "Feralas", "Hillsbrad Foothills", "Loch Modan", "Moonglade", "Mulgore", "Redridge Mountains", "Searing Gorge", "Silithus",
    "Silverpine Forest", "Stonetalon Mountains", "Stranglethorn Vale", "Swamp of Sorrows", "Tanaris", "Teldrassil", "The Barrens",
    "The Hinterlands", "Thousand Needles", "Tirisfal Glades", "Un'Goro Crater", "Western Plaguelands", "Westfall", "Wetlands", "Winterspring"}

local function low(name) return ns.shortName(tostring(name or "")):lower() end
function ns.hunts(db)
    db.guildHunts = type(db.guildHunts) == "table" and db.guildHunts or {}
    return db.guildHunts
end
-- A start and an end that make sense: a quarter hour to two days, in server seconds.
function ns.huntSpan(from, to)
    from, to = tonumber(from), tonumber(to)
    return from and to and to - from >= 900 and to - from <= 2 * 86400 + 600 or false
end
local function entry(db, r)
    local h = {id = r.id, place = tostring(r.place):sub(1, 60), title = tostring(r.title or ""):sub(1, 100), from = math.floor(tonumber(r.from)), to = math.floor(tonumber(r.to)), lists = {}}
    ns.hunts(db)[r.id] = h
    return h
end
-- The hunts of the Calendar, made ready to count. A cancelled one goes, with what it counted.
function ns.huntSync(db, now)
    for id, e in pairs(db.events or {}) do
        if e.kind == ns.HUNT_KIND then
            local h = ns.hunts(db)[id]
            if e.cancelled then ns.hunts(db)[id] = nil
            elseif not h then entry(db, e).by = e.organizer
            else h.from, h.to, h.place, h.by = e.from, e.to, e.place, e.organizer end
        end
    end
    for id, h in pairs(ns.hunts(db)) do if now > h.to + ns.HUNT_KEEP then ns.hunts(db)[id] = nil end end
end
-- "Coming", "Tentative", "Declined", or nil when nothing was heard.
function ns.huntSigned(db, id, who, roster)
    local list = db and db.signups and db.signups[id]
    if type(list) ~= "table" or type(who) ~= "string" then return nil end
    local key = low(who)
    local s = list[key]
    if s then return s.status end
    if type(roster) == "table" then
        if ns.rosterEntry then
            local m, k, ambig = ns.rosterEntry(roster, who)
            if ambig then return nil end
            if m and k then
                local dk = type(m.display) == "string" and m.display ~= "" and low(m.display) or nil
                if dk and list[dk] then return list[dk].status end
                local kk = low(k)
                local _, _, kAmbig = ns.rosterEntry(roster, kk)
                if not kAmbig and list[kk] then return list[kk].status end
                local fk = kk:match("^([^%s]+)")
                if fk and fk ~= kk then
                    local _, _, fAmbig = ns.rosterEntry(roster, fk)
                    if not fAmbig and list[fk] then return list[fk].status end
                end
            end
        end
        return nil
    end
    if not key:find("%s") then
        local match, count = nil, 0
        for k, entry in pairs(list) do
            if type(k) == "string" and type(entry) == "table" and k:match("^([^%s]+)") == key then
                if entry.mine then return entry.status end
                match, count = entry, count + 1
            end
        end
        if count == 1 and match then return match.status end
    else
        local first = key:match("^([^%s]+)")
        if first and list[first] then
            local extra = false
            for k in pairs(list) do
                if type(k) == "string" and k ~= first and k:match("^([^%s]+)") == first then extra = true; break end
            end
            if not extra then return list[first].status end
        end
    end
    return nil
end
function ns.huntIn(h, zone) return h.place == ns.HUNT_ANY or ns.placeMatches(h.place, zone) end
-- Does a kill of mine at this moment and place count for a hunt I signed up for?
function ns.huntKillCounts(db, me, zone, at)
    for id, h in pairs(ns.hunts(db)) do
        if at >= h.from and at <= h.to and ns.huntIn(h, zone) and ns.huntSigned(db, id, me) == "Coming" then return true end
    end
    return false
end
local function mine(h, who)
    h.lists = type(h.lists) == "table" and h.lists or {}
    local l = h.lists[low(who)]
    if not l then l = {by = ns.shortName(who), at = 0, kills = {}}; h.lists[low(who)] = l end
    return l
end
-- A war record with the hunt's number on it: record.hunt is the server time of the kill. Yours comes this way too.
function ns.huntHear(db, record, sender, roster)
    local at, enemy, hit = tonumber(record.hunt), low(record.enemy), false
    if not at or enemy == "" or tonumber(record.bg) or tonumber(record.inst) then return false end
    local who = sender
    if type(roster) == "table" and ns.rosterEntry then
        local m, k, ambig = ns.rosterEntry(roster, sender)
        if not ambig and m then
            who = (type(m.display) == "string" and m.display ~= "") and m.display or k or sender
        end
    end
    for id, h in pairs(ns.hunts(db)) do
        local status = ns.huntSigned(db, id, sender, roster)
        if at >= h.from and at <= h.to and ns.huntIn(h, record.zone) and (status == nil or status == "Coming") then
            local l, known = mine(h, who), false
            for _, k in ipairs(l.kills) do if k.t == at and k.e == enemy then known = true end end
            if not known and not l.done and #l.kills < ns.HUNT_MOST then l.kills[#l.kills+1] = {e = enemy, t = at}; hit = true end
        end
    end
    if hit and ns.huntHook then ns.huntHook() end
    return hit
end
local oldNote = ns.noteWarEvent
function ns.noteWarEvent(db, record, sender, now)
    local a, b = oldNote(db, record, sender, now)
    if a and type(record) == "table" and record.kind == "kill" and record.hunt then ns.huntHear(db, record, sender) end
    return a, b
end

-- After the end: one hunter's own list, and for those who were away the result of one who was there.
local function head(schema, h, me, now)
    return '{"schema":"' .. schema .. '","version":1,"id":' .. ns.quote(h.id) .. ',"by":' .. ns.quote(ns.shortName(me)) .. ',"place":' .. ns.quote(h.place)
        .. ',"title":' .. ns.quote(h.title) .. ',"from":' .. ("%d"):format(h.from) .. ',"to":' .. ("%d"):format(h.to) .. ',"at":' .. ("%d"):format(now)
end
function ns.buildHuntList(h, me, now)
    local out = {}
    for _, k in ipairs(mine(h, me).kills) do
        local en = k.e:gsub("[^%w'%- \128-\255]", ""):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", ""):sub(1, 30)
        out[#out+1] = en .. ":" .. (k.t - h.from)
    end
    return head("udl.hunt-list", h, me, now) .. ',"list":' .. ns.quote(table.concat(out, ";")) .. "}"
end
function ns.buildHuntResult(h, me, now)
    local kills, board, hunters = ns.huntScore(h)
    local top = {}
    for i = 1, math.min(5, #board) do top[i] = board[i].name .. ":" .. board[i].kills end
    return head("udl.hunt-result", h, me, now) .. ',"kills":' .. kills .. ',"hunters":' .. hunters .. ',"top":' .. ns.quote(table.concat(top, ";")) .. "}"
end
ns.HUNT_SCHEMAS = {["udl.hunt-list"] = true, ["udl.hunt-result"] = true}
local HUNT_WAIT_DAYS, HUNT_WAIT_MOST, HUNT_WAIT_PER_SENDER, HUNT_WAIT_MAX_BYTES = 14, 40, 5, 16000
local function sameMember(roster, a, b)
    if type(a) ~= "string" or type(b) ~= "string" then return false end
    if ns.sameName(a, b) then return true end
    if type(roster) == "table" and ns.rosterEntry then
        local _, ka, ambA = ns.rosterEntry(roster, a)
        local _, kb, ambB = ns.rosterEntry(roster, b)
        if ambA or ambB then return false end
        if ka and kb then return ns.sameName(ka, kb) end
    end
    return false
end

local function isHuntAuthority(e, h, sender, roster)
    local maker = (e and e.organizer) or (h and h.by)
    if maker and sameMember(roster, maker, sender) then return true end
    local m = roster and (ns.rosterEntry and ns.rosterEntry(roster, sender) or roster[sender])
    return m ~= nil and m.rank == "Inner Council"
end
local function pruneWaitingHuntResults(db, now)
    local waiting = db.waitingHuntResults
    if type(waiting) ~= "table" then return end
    local cutoff = (tonumber(now) or time()) - HUNT_WAIT_DAYS * 86400
    for k, w in pairs(waiting) do
        if type(w) ~= "table" or type(w.r) ~= "table" or type(w.sender) ~= "string" or (tonumber(w.at) or 0) < cutoff then
            waiting[k] = nil
        end
    end
end
local function keepWaitingHuntResult(db, r, sender, now)
    if #(tostring(r.top or "")) + #(tostring(r.title or "")) + #(tostring(r.place or "")) > HUNT_WAIT_MAX_BYTES then return false end
    db.waitingHuntResults = type(db.waitingHuntResults) == "table" and db.waitingHuntResults or {}
    pruneWaitingHuntResults(db, now)
    local wkey = tostring(r.id) .. "|" .. low(sender)
    local existing = db.waitingHuntResults[wkey]
    if existing and (tonumber(existing.r and existing.r.hunters) or 0) >= (tonumber(r.hunters) or 0) then return true end
    if not existing then
        local total, perSender, whoLow = 0, 0, low(sender)
        for _, w in pairs(db.waitingHuntResults) do
            total = total + 1
            if low(w.sender) == whoLow then perSender = perSender + 1 end
        end
        if total >= HUNT_WAIT_MOST or perSender >= HUNT_WAIT_PER_SENDER then return false end
    end
    db.waitingHuntResults[wkey] = {id = r.id, sender = sender, at = now, r = {
        schema = "udl.hunt-result", version = 1, id = r.id, by = r.by, place = r.place, title = r.title,
        from = r.from, to = r.to, at = r.at, kills = r.kills, hunters = r.hunters, top = r.top,
    }}
    return true
end
function ns.drainWaitingHuntResults(db, id, roster, now)
    local waiting = db.waitingHuntResults
    if type(waiting) ~= "table" then return end
    local todo = {}
    for k, w in pairs(waiting) do
        if type(w) == "table" and w.id == id then todo[#todo + 1] = {k = k, w = w} end
    end
    table.sort(todo, function(a, b) return (tonumber(a.w.at) or 0) < (tonumber(b.w.at) or 0) end)
    local cutoff = (tonumber(now) or time()) - HUNT_WAIT_DAYS * 86400
    for _, item in ipairs(todo) do
        waiting[item.k] = nil
        local w = item.w
        if type(w.r) == "table" and type(w.sender) == "string" and (tonumber(w.at) or 0) >= cutoff then
            local effNow = math.max(tonumber(now) or 0, tonumber(w.at) or 0)
            ns.receiveHunt(db, w.r, w.sender, roster or {}, effNow)
        end
    end
end
-- Returns "hunt" and its id.
function ns.receiveHunt(db, r, sender, roster, now)
    local senderMember, senderKey, senderAmbig
    if type(roster) == "table" then
        if ns.rosterEntry then
            senderMember, senderKey, senderAmbig = ns.rosterEntry(roster, sender)
        else
            senderMember = roster[sender]
            senderKey = senderMember and sender or nil
        end
    end
    if senderAmbig or not senderMember then return nil, "not a guild member" end
    if not sameMember(roster, r.by, sender) then return nil, "a member speaks only for themselves" end
    local canonSender = (type(senderMember.display) == "string" and senderMember.display ~= "") and senderMember.display or senderKey or sender
    if type(r.id) ~= "string" or #r.id > 80 or type(r.place) ~= "string" or r.place == "" or not ns.huntSpan(r.from, r.to) then return nil, "invalid hunt" end
    if r.from > now + 300 or r.to < now - ns.HUNT_KEEP then return nil, "invalid time" end
    local e = db.events and db.events[r.id]
    if e and (e.cancelled or e.from ~= r.from or e.to ~= r.to) then return nil, "not the hunt on the Calendar" end
    local h = ns.hunts(db)[r.id]
    if h and (h.from ~= r.from or h.to ~= r.to) then return nil, "not the hunt that is known" end
    if r.schema == "udl.hunt-result" then
        local kills, hunters, top = tonumber(r.kills), tonumber(r.hunters), {}
        if now < r.to or not kills or not hunters or kills < 0 or hunters < 0 or kills > 9999 or hunters > 500 then return nil, "invalid result" end
        local onFile = (e ~= nil and e.kind == ns.HUNT_KIND and not e.cancelled) or (h ~= nil and h.by ~= nil)
        local council = isHuntAuthority(nil, nil, sender, roster)
        if not onFile and not council then
            if keepWaitingHuntResult(db, r, sender, now) then return "hunt-waiting", r.id end
            return nil, "invalid result"
        end
        if not isHuntAuthority(e, h, sender, roster) then return nil, "only the hunt maker or an Officer reports a hunt result" end
        if not h then
            h = entry(db, e or r)
            h.by = e and e.organizer or nil
            if not e then
                h.from1 = low(canonSender)
                local rows = {}
                for id, x in pairs(ns.hunts(db)) do
                    if x.from1 == h.from1 and not (db.events and db.events[id]) then rows[#rows+1] = {at = x.from, key = id, drop = function() ns.hunts(db)[id] = nil end} end
                end
                ns.newestStay(rows, ns.HUNT_UNKNOWN)
                if not ns.hunts(db)[r.id] then return nil, "too many hunts" end
            end
        end
        if h.res and h.res.hunters >= hunters then return "hunt-known", h.id end
        for name, n in tostring(r.top or ""):gmatch("([^:;]+):(%d+)") do if #top < 5 then top[#top+1] = {name = name:sub(1, 48), kills = tonumber(n)} end end
        h.res = {kills = kills, hunters = hunters, top = top}
        return "hunt", h.id
    end
    -- Only members signed up as Coming count when sign-ups for this hunt are known.
    local signups = db.signups and db.signups[r.id]
    if type(signups) == "table" and next(signups) ~= nil and ns.huntSigned(db, r.id, sender, roster) ~= "Coming" then
        return nil, "not signed up"
    end
    if not h then
        h = entry(db, r)
        if not e then
            h.from1 = low(canonSender)
            local rows = {}
            for id, x in pairs(ns.hunts(db)) do
                if x.from1 == h.from1 and not (db.events and db.events[id]) then rows[#rows+1] = {at = x.from, key = id, drop = function() ns.hunts(db)[id] = nil end} end
            end
            ns.newestStay(rows, ns.HUNT_UNKNOWN)
            if not ns.hunts(db)[r.id] then return nil, "too many hunts" end
        end
    end
    local l, at, list = mine(h, canonSender), tonumber(r.at) or 0, {}
    local canonKey = low(canonSender)
    for _, alias in ipairs({sender, senderKey, r.by}) do
        if type(alias) == "string" and alias ~= "" then
            local ak = low(alias)
            if ak ~= canonKey then h.lists[ak] = nil end
        end
    end
    if l.done and l.at >= at then return "hunt-known", h.id end
    for enemy, t in tostring(r.list or ""):gmatch("([^:;]+):(%d+)") do
        t = h.from + tonumber(t)
        if #list < ns.HUNT_MOST and t <= h.to then list[#list+1] = {e = enemy:lower():sub(1, 30), t = t} end
    end
    l.kills, l.at, l.done = list, at, true
    return "hunt", h.id
end

-- The score: kills, then {{name, kills}} with the most first, then how many hunters have a kill.
function ns.huntScore(h)
    local all, by, board, last, kills, hunters = {}, {}, {}, {}, 0, 0
    for _, l in pairs(h.lists or {}) do
        if #l.kills > 0 then hunters = hunters + 1 end
        for _, k in ipairs(l.kills) do all[#all+1] = {e = k.e, t = k.t, by = l.by} end
    end
    table.sort(all, function(a, b) if a.t ~= b.t then return a.t < b.t end if a.by ~= b.by then return a.by < b.by end return a.e < b.e end)
    for _, k in ipairs(all) do
        if not last[k.e] or k.t - last[k.e] > ns.HUNT_SAME then
            kills, last[k.e] = kills + 1, k.t
            if not by[k.by] then by[k.by] = {name = k.by, kills = 0}; board[#board+1] = by[k.by] end
            by[k.by].kills = by[k.by].kills + 1
        end
    end
    -- An official result from the hunt maker or an Officer stands over individual lists.
    if h.res then kills, hunters, board = h.res.kills, h.res.hunters, {unpack(h.res.top)} end
    table.sort(board, function(a, b) if a.kills ~= b.kills then return a.kills > b.kills end return a.name < b.name end)
    return kills, board, hunters
end
function ns.huntTop(board, n, hidden)
    local out = {}
    for i = 1, math.min(n, #board) do out[i] = (hidden and hidden[low(board[i].name)] and "a member" or board[i].name) .. " " .. board[i].kills end
    return table.concat(out, ", ")
end
function ns.huntPlace(h) return h.place == ns.HUNT_ANY and "anywhere" or "in " .. h.place end
function ns.huntLeft(to, now)
    local m = math.max(1, math.ceil((to - now) / 60))
    if m < 60 then return m .. " min left" end
    return ("%d h %d min left"):format(math.floor(m / 60), m % 60)
end
-- "Guild hunt in Ashenvale: 23 kills. Morth 9, Vigil 7, Bone 3"
function ns.huntResult(h, hidden)
    local kills, board = ns.huntScore(h)
    if kills == 0 then return "Guild hunt " .. ns.huntPlace(h) .. ": no kills" end
    return ("Guild hunt %s: %d kill%s. %s"):format(ns.huntPlace(h), kills, kills == 1 and "" or "s", ns.huntTop(board, 3, hidden))
end
-- What the War Chronicle says of the hunts that ended in the week.
function ns.huntChronicle(db, from, to, now, hidden)
    local list, out = {}, {}
    for _, h in pairs(ns.hunts(db)) do
        local known = (db.events and db.events[h.id] ~= nil) or h.res ~= nil
        if known and h.to >= from and h.to < to and now >= h.to + ns.HUNT_SETTLE and (ns.huntScore(h)) > 0 then list[#list+1] = h end
    end
    table.sort(list, function(a, b) if a.to ~= b.to then return a.to < b.to end return a.id < b.id end)
    for i, h in ipairs(list) do out[i] = ns.huntResult(h, hidden) .. "." end
    return out
end
-- Who tells a member that comes online of a hunt they missed: the hunt's maker when online, or the first online Officer.
function ns.huntSpeaker(h, me, online, roster)
    if h.by and online(h.by) then return ns.sameName(h.by, me) end
    if type(roster) ~= "table" then return false end
    local first
    for name, m in pairs(roster) do
        if type(m) == "table" and m.rank == "Inner Council" and online(name) then
            local key = low(name)
            if not first or key < first then first = key end
        end
    end
    return first == low(me)
end
-- How long it lasts, in words: "30 min", "2 hours", "2 days".
function ns.huntLasts(minutes)
    if minutes < 60 then return minutes .. " min" end
    if minutes < 1440 then return minutes == 60 and "1 hour" or minutes / 60 .. " hours" end
    return minutes == 1440 and "1 day" or minutes / 1440 .. " days"
end
ns.PRACTICE_HUNT = {"post", "kill", "same", "other", "over"}
