local _, ns = ...

-- Guild battles (0.147.0, owner request of December 21, 2026). Inner Council writes a challenge to an Alliance guild: place,
-- area, start, length, team size and rules. Any one of them marks it accepted, and it goes on the Calendar. Each member's
-- addon keeps its own kills and deaths against that guild, inside the area and the time only, and sends them as one tally.
-- The newest tally of a member stands for all of theirs, so late reports catch up and nothing counts twice.
-- The other guild needs no addon, so the score is our count and every line says so.

ns.BATTLE_AREAS = {0, 100, 200, 300, 500}       -- yards from the chosen spot; 0 is the whole zone
ns.BATTLE_LENGTHS = {30, 45, 60, 90, 120}       -- minutes
ns.BATTLE_TEAMS = {5, 10, 15, 20, 40}
ns.BATTLE_SAME = 30          -- the same enemy killed by several members within this many seconds is one kill
ns.BATTLE_SETTLE = 120       -- least seconds after the end before a final score
ns.BATTLE_LATE = 900         -- and the longest wait for members who were there and have not reported
ns.BATTLE_FACTS = 150        -- most kills and deaths one member sends
ns.BATTLE_KEEP = 60 * 86400
ns.BATTLE_SCOUT = 900        -- the scout reminder comes this many seconds before the start
ns.BATTLE_RULES = 200
ns.BATTLE_WORDS = {Challenge = "Challenge sent", Accepted = "Accepted", Off = "Called off"}

local function low(name) return ns.shortName(tostring(name or "")):lower() end
local function trim(s) return (tostring(s or ""):gsub("%c", " "):gsub("^%s+", ""):gsub("%s+$", "")) end
local function whole(n, least, most) return math.max(least, math.min(most, math.floor(tonumber(n) or least))) end
local function oneOf(list, v) for _, x in ipairs(list) do if x == v then return true end end return false end

function ns.battles(db)
    db.guildBattles = type(db.guildBattles) == "table" and db.guildBattles or {}
    return db.guildBattles
end

-- input: {by, guild, zone, map, x, y, radius, when, start (server seconds), minutes, team, rules, now}
function ns.newBattle(input)
    local guild, zone, rules = trim(input.guild), trim(input.zone), trim(input.rules)
    assert(guild ~= "" and #guild <= 40, "Name the Alliance guild")
    assert(zone ~= "" and #zone <= 60, "Name the zone, or press My spot")
    assert(ns.validWhen(input.when), "Write the start like 2027-01-31 20:00, realm time")
    assert(tonumber(input.start) and input.start > input.now, "That time has passed")
    assert(oneOf(ns.BATTLE_LENGTHS, input.minutes) and oneOf(ns.BATTLE_TEAMS, input.team) and oneOf(ns.BATTLE_AREAS, input.radius), "Choose the area, length and team size")
    assert(#rules <= ns.BATTLE_RULES, "Keep the rules to 200 letters")
    assert(input.radius == 0 or (tonumber(input.map) and tonumber(input.x) and tonumber(input.y)), "Stand on the spot and press My spot, or choose Whole zone")
    if input.radius > 0 and type(input.spotZone) == "string" and trim(input.spotZone) ~= "" then
        assert(trim(input.spotZone):lower() == zone:lower(), "Your spot is in another zone. Press My spot here or choose Whole zone")
    end
    return {id = ("gb-%d-%s"):format(input.now, ns.idSlug(guild, true)), by = input.by, guild = guild, zone = zone, map = input.radius > 0 and input.map or 0,
        x = input.radius > 0 and input.x or 0, y = input.radius > 0 and input.y or 0, radius = input.radius, when = input.when, start = math.floor(input.start),
        minutes = input.minutes, team = input.team, rules = rules, status = "Challenge", at = input.now}
end
-- sender is who speaks for it now: any one Inner Council member may accept it, call it off or pass it on.
-- res: our count as the sender has it, "us:them:reports", once the battle is over.
function ns.buildBattle(b, sender)
    return "{" .. table.concat({'"schema":"udl.battle"', '"version":1', '"id":' .. ns.quote(b.id), '"by":' .. ns.quote(b.by), '"sender":' .. ns.quote(sender),
        '"guild":' .. ns.quote(b.guild), '"zone":' .. ns.quote(b.zone), '"map":' .. math.floor(b.map), '"x":' .. math.floor(b.x * 10000 + .5), '"y":' .. math.floor(b.y * 10000 + .5),
        '"radius":' .. b.radius, '"when":' .. ns.quote(b.when), '"start":' .. ("%d"):format(b.start), '"minutes":' .. b.minutes, '"team":' .. b.team,
        '"rules":' .. ns.quote(b.rules), '"status":' .. ns.quote(b.status), '"accepter":' .. ns.quote(b.accepter or ""), '"at":' .. ("%d"):format(b.at),
        '"res":' .. ns.quote(b.res or "")}, ",") .. "}"
end
function ns.receiveBattle(db, r, sender, roster, now)
    if not (roster[sender] and roster[sender].rank == "Inner Council") then return nil, "Inner Council only" end
    if not ns.sameName(r.sender, sender) then return nil, "a member speaks only for themselves" end
    if type(r.id) ~= "string" or not r.id:find("^gb%-%d+%-") or #r.id > 80 or not ns.BATTLE_WORDS[r.status] or not ns.validWhen(r.when) then return nil, "invalid battle" end
    local start, at = tonumber(r.start), tonumber(r.at)
    if not start or not at or at > now + 600 or start < now - ns.BATTLE_KEEP then return nil, "invalid time" end
    if not (oneOf(ns.BATTLE_LENGTHS, r.minutes) and oneOf(ns.BATTLE_TEAMS, r.team) and oneOf(ns.BATTLE_AREAS, r.radius)) or trim(r.guild) == "" or trim(r.zone) == "" then return nil, "invalid battle" end
    local list = ns.battles(db)
    local old = list[r.id]
    local res = tostring(r.res or ""):match("^%d+:%d+:%d+$")
    if old then
        if res then
            local n, have = tonumber(res:match("(%d+)$")), old.res and tonumber(old.res:match("(%d+)$")) or -1
            if n > have then old.res = res end
        end
        -- 0.253.0: called off is the last word, whichever of two messages comes first.
        local off = r.status == "Off" and old.status ~= "Off"
        if at <= old.at and not off then return "battle-known", r.id end
        -- An accepted battle keeps its terms: only its state may change.
        if old.status == "Off" then return nil, "called off" end
        old.status, old.at, old.accepter = r.status, math.max(at, old.at), trim(r.accepter) ~= "" and trim(r.accepter) or nil
        return "battle", r.id
    end
    list[r.id] = {id = r.id, by = trim(r.by), guild = trim(r.guild):sub(1, 40), zone = trim(r.zone):sub(1, 60), map = whole(r.map, 0, 99999), x = whole(r.x, 0, 10000) / 10000,
        y = whole(r.y, 0, 10000) / 10000, radius = r.radius, when = r.when, start = start, minutes = r.minutes, team = r.team, rules = trim(r.rules):sub(1, ns.BATTLE_RULES),
        status = r.status, accepter = trim(r.accepter) ~= "" and trim(r.accepter) or nil, at = at, res = res, tally = {}}
    return "battle", r.id
end
function ns.battleEnds(b) return b.start + b.minutes * 60 end
function ns.battleTrim(db, now)
    for id, b in pairs(ns.battles(db)) do
        if now > ns.battleEnds(b) + ns.BATTLE_KEEP or (b.status ~= "Accepted" and now > ns.battleEnds(b) + 7 * 86400) then db.guildBattles[id] = nil end
    end
end
-- Newest start first.
function ns.battleList(db)
    local out = {}
    for _, b in pairs(ns.battles(db)) do out[#out+1] = b end
    table.sort(out, function(a, b) if a.start ~= b.start then return a.start > b.start end return a.id < b.id end)
    return out
end

-- Where and when ----------------------------------------------------------------------------------------------------
-- The accepted battle being fought at this moment in this zone, and whether the spot is inside its area.
-- spot: {map, x, y}. size(map) gives the map's yards. inside is nil when the game does not say where you stand.
function ns.battleAt(db, zone, spot, at, size)
    for _, b in ipairs(ns.battleList(db)) do
        if b.status == "Accepted" and at >= b.start and at <= ns.battleEnds(b) and tostring(zone):lower() == b.zone:lower() then
            if b.radius == 0 then return b, true end
            if not (spot and spot[1] and spot[2]) then return b, nil end
            if spot[1] ~= b.map then return b, nil end
            local w, h = size(b.map)
            local d = w and ns.yardsApart(w, h, spot[2], spot[3], b.x, b.y)
            if not d then return b, nil end
            return b, d <= b.radius
        end
    end
    return nil
end
-- One kill or death of your own. sure is false for a guess, an enemy with no guild shown, or a spot that cannot be read.
function ns.battleFact(b, me, kind, enemy, guild, at, sure)
    if not sure or (kind ~= "kill" and kind ~= "death") or not ns.sameGuild(guild or "", b.guild) then return false end
    if at < b.start or at > ns.battleEnds(b) then return false end
    local t = ns.battleMine(b, me, at)
    if #t.list >= ns.BATTLE_FACTS then return false end
    t.list[#t.list+1] = {k = kind == "kill" and "k" or "d", e = ns.shortName(enemy):gsub("[%s%c:;]", ""):sub(1, 36), t = math.floor(at - b.start)}
    t.at = math.max(t.at + 1, math.floor(at))
    return true
end
-- Your own tally. It begins when you are first there, so the others know to wait for your report.
function ns.battleMine(b, me, at)
    b.tally = type(b.tally) == "table" and b.tally or {}
    local t = b.tally[low(me)]
    if not t then t = {by = ns.shortName(me), at = math.floor(at), list = {}}; b.tally[low(me)] = t end
    return t
end
function ns.battleDone(b, me, now)
    local t = b.tally and b.tally[low(me)]
    if not t or t.done then return false end
    t.done, t.at = true, math.max(t.at + 1, math.floor(now))
    return true
end
function ns.buildTally(b, me)
    local t = assert(b.tally and b.tally[low(me)], "You were not there")
    local parts = {}
    for _, f in ipairs(t.list) do parts[#parts+1] = f.k .. ":" .. f.e .. ":" .. f.t end
    return '{"schema":"udl.battle-tally","version":1,"id":' .. ns.quote(b.id) .. ',"by":' .. ns.quote(ns.shortName(me)) .. ',"done":' .. (t.done and 1 or 0)
        .. ',"at":' .. ("%d"):format(t.at) .. ',"list":' .. ns.quote(table.concat(parts, ";")) .. "}"
end
function ns.receiveTally(db, r, sender, roster, now)
    if not roster[sender] then return nil, "not a guild member" end
    if not ns.sameName(r.by, sender) then return nil, "a member reports only their own kills and deaths" end
    local b = ns.battles(db)[tostring(r.id)]
    if not b or b.status ~= "Accepted" then return nil, "no such battle" end
    local at = tonumber(r.at)
    if not at or at > now + 600 or now < b.start - 60 or now > ns.battleEnds(b) + 14 * 86400 then return nil, "invalid time" end
    b.tally = type(b.tally) == "table" and b.tally or {}
    local old = b.tally[low(sender)]
    if old and (old.done or old.at >= at) then return "tally-known", b.id end
    local list = {}
    for k, e, t in tostring(r.list or ""):gmatch("([kd]):([^:;]*):(%d+)") do
        t = tonumber(t)
        if #list < ns.BATTLE_FACTS and e ~= "" and t <= b.minutes * 60 then list[#list+1] = {k = k, e = e:sub(1, 36), t = t} end
    end
    b.tally[low(sender)] = {by = ns.shortName(sender), at = at, done = tonumber(r.done) == 1 or nil, list = list}
    return "battle-tally", b.id
end

-- The score ---------------------------------------------------------------------------------------------------------
-- us, them and how many members reported. The game gives a kill to everyone who helped, so one enemy killed by several
-- members at about the same time is one kill.
function ns.battleScore(b)
    local kills, them, reports = {}, 0, 0
    for _, t in pairs(b.tally or {}) do
        reports = reports + 1
        for _, f in ipairs(t.list) do
            if f.k == "d" then them = them + 1 else kills[#kills+1] = f end
        end
    end
    table.sort(kills, function(x, y) return x.t < y.t end)
    local us, last = 0, {}
    for _, f in ipairs(kills) do
        local e = f.e:lower()
        if not last[e] or f.t - last[e] > ns.BATTLE_SAME then us = us + 1; last[e] = f.t end
    end
    -- What an Inner Council member passed on stands while it rests on more reports than ours.
    local u, th, n = tostring(b.res or ""):match("^(%d+):(%d+):(%d+)$")
    if u and tonumber(n) > reports then return tonumber(u), tonumber(th), tonumber(n) end
    return us, them, reports
end
-- "Challenge", "Off", "Accepted" (to come), "Now", "Late" (waiting for reports) or "Final".
function ns.battleState(b, now)
    if b.status ~= "Accepted" then return b.status end
    if now < b.start then return "Accepted" end
    local ends = ns.battleEnds(b)
    if now <= ends then return "Now" end
    if now < ends + ns.BATTLE_SETTLE then return "Late" end
    if now >= ends + ns.BATTLE_LATE then return "Final" end
    for _, t in pairs(b.tally or {}) do if not t.done then return "Late" end end
    return "Final"
end
function ns.battleWaiting(b)
    local n = 0
    for _, t in pairs(b.tally or {}) do if not t.done then n = n + 1 end end
    return n
end

-- Text --------------------------------------------------------------------------------------------------------------
function ns.battleArea(radius) return (tonumber(radius) or 0) > 0 and ("%d yards"):format(radius) or "Whole zone" end
function ns.battlePlace(b)
    if b.radius == 0 then return b.zone .. ", the whole zone" end
    return ("%s, %.1f, %.1f, within %d yards"):format(b.zone, b.x * 100, b.y * 100, b.radius)
end
-- own: the start in your own time, where it differs (0.177.0).
-- 0.246.0: "2026-12-28 20:00" as it is read: 28 Dec 20:00.
function ns.battleWhen(b)
    return ns.displayDate(b.when, true)
end
function ns.battleTerms(b, own) return ("%s%s, %d minutes, %d a side"):format(ns.battleWhen(b), own or "", b.minutes, b.team) end
function ns.battleResult(b)
    local us, them = ns.battleScore(b)
    return ("%s <%s> at %s: us %d, them %d. This is our count"):format(us > them and "Victory over" or us < them and "Defeat by" or "A draw with", b.guild, b.zone, us, them)
end
function ns.battleLines(b, now, own)
    local s = ns.battleState(b, now)
    local out = {("<%s>, %s"):format(b.guild, s == "Final" and ns.battleWhen(b) or ns.battlePlace(b))}
    if s == "Now" then
        local us, them = ns.battleScore(b)
        out[2] = ("Being fought. Our count: us %d, them %d"):format(us, them)
    elseif s == "Late" then
        local us, them = ns.battleScore(b)
        out[2] = ("Counting late reports, %d to come. So far us %d, them %d"):format(ns.battleWaiting(b), us, them)
    elseif s == "Final" then out[2] = ns.battleResult(b)
    else out[2] = ns.battleTerms(b, own) .. ". " .. ns.BATTLE_WORDS[s] .. (s == "Accepted" and ", sign up on the Calendar" or "") end
    if b.rules ~= "" and (s == "Challenge" or s == "Accepted" or s == "Now") then out[#out+1] = "Rules: " .. b.rules end
    return out
end
-- The challenge to paste into Discord. The other guild needs no addon.
function ns.battleChallenge(b)
    local out = {("<Undead Lords> challenges <%s> to a guild battle."):format(b.guild), "",
        "Place: " .. ns.battlePlace(b), "Start: " .. b.when .. " realm time", ("Length: %d minutes"):format(b.minutes), ("Team size: %d a side"):format(b.team)}
    if b.rules ~= "" then out[#out+1] = "Rules: " .. b.rules end
    out[#out+1] = ""
    out[#out+1] = "Both sides: send one scout 15 minutes early to check that we stand on the same layer."
    out[#out+1] = "Each side keeps its own count. No addon is needed."
    out[#out+1] = "Answer here to accept."
    return table.concat(out, "\n")
end
-- What the War Chronicle says of the battles that ended in the week.
function ns.battleChronicle(db, from, to, now)
    local out = {}
    for _, b in ipairs(ns.battleList(db)) do
        local ends = ns.battleEnds(b)
        if ends >= from and ends < to and ns.battleState(b, now) == "Final" then
            local _, _, reports = ns.battleScore(b)
            if reports > 0 then out[#out+1] = ns.battleResult(b) .. "." end
        end
    end
    return out
end
-- What practice walks through, one step for each /bl practice battle.
ns.PRACTICE_BATTLE = {"challenge", "accept", "fight", "late", "result"}
