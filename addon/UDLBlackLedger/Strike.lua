local _, ns = ...

-- Strike together (0.164.0, New ideas 43). A Knight or Inner Council marks a spot and a time. Each group sees how far it is and
-- when to leave, so groups from different places arrive together. An estimate: the distance is a straight line.
-- One strike at a time. Open world only, because guild messages wait inside instances.
ns.STRIKE_MIN, ns.STRIKE_MAX, ns.STRIKE_USUAL = 2, 60, 10     -- minutes until the strike
ns.STRIKE_KEEP = 300           -- it stays this long after its time
ns.STRIKE_SPARE = 1.15         -- roads are longer than a straight line
ns.STRIKE_ON_FOOT = 7          -- yards a second
ns.STRIKE_PACES = {{key = "level", name = "By level"}, {key = "foot", name = "On foot", speed = 7}, {key = "mount", name = "Mount, 60%", speed = 11.2},
    {key = "epic", name = "Mount, 100%", speed = 14}}

local short = ns.shortName
local function low(name) return short(tostring(name or "")):lower() end
local function clean(text, n) return (tostring(text or ""):gsub("[~;|\n\r]", " "):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", ""):sub(1, n or 40)) end

function ns.strikeNow(db, now)
    local s = type(db.strike) == "table" and db.strike or nil
    if s and not s.off and now < s.land + ns.STRIKE_KEEP then return s end
end
-- kinds: mark {id, mapID, x, y, place, land}, move {id, land}, join {id, secs, n}, leave {id}, off {id}.
function ns.buildStrike(kind, me, s, now)
    local t = '{"schema":"udl.strike","version":1,"kind":' .. ns.quote(kind) .. ',"by":' .. ns.quote(me) .. ',"id":' .. ns.quote(s.id)
    if kind == "mark" then
        t = t .. ',"map":' .. math.floor(tonumber(s.mapID) or 0) .. ',"x":' .. math.floor((tonumber(s.x) or 0) * 10000 + .5)
            .. ',"y":' .. math.floor((tonumber(s.y) or 0) * 10000 + .5) .. ',"place":' .. ns.quote(clean(s.place, 60))
    end
    if kind == "mark" or kind == "move" then t = t .. ',"land":' .. math.floor(tonumber(s.land) or 0) end
    if kind == "join" then
        t = t .. ',"secs":' .. math.floor(tonumber(s.secs) or -1) .. ',"n":' .. math.max(1, math.floor(tonumber(s.n) or 1))
        if type(s.mates) == "table" and #s.mates > 0 then
            local q, seen = {}, {}
            for _, name in ipairs(s.mates) do
                local sn = short(tostring(name or ""))
                if sn ~= "" and not seen[sn:lower()] and #q < 40 then
                    seen[sn:lower()] = true
                    q[#q + 1] = ns.quote(sn)
                end
            end
            if #q > 0 then t = t .. ',"mates":[' .. table.concat(q, ",") .. "]" end
        end
    end
    return t .. ',"at":' .. math.floor(tonumber(now) or 0) .. "}"
end
function ns.receiveStrike(db, json, record, sender, roster, now)
    local m = roster[short(sender)]
    if not m then return nil, "not a guild member" end
    if not ns.sameName(record.by, sender) then return nil, "a member speaks only for themselves" end
    local by, at, cur, kind = short(sender), tonumber(record.at) or 0, ns.strikeNow(db, now), record.kind
    if at > now + 300 or at < now - ns.STRIKE_MAX * 60 - ns.STRIKE_KEEP then return nil, "too old" end
    if kind == "mark" then
        if not ns.bannerRank(roster, sender) then return nil, "only Knights and Inner Council call a strike" end
        local land, map, x, y = tonumber(record.land) or 0, tonumber(record.map) or 0, tonumber(record.x), tonumber(record.y)
        if not (x and y and x >= 0 and x <= 10000 and y >= 0 and y <= 10000 and map > 0) then return nil, "invalid place" end
        if land > at + ns.STRIKE_MAX * 60 + 5 then return nil, "too far ahead" end
        if type(db.strike) == "table" and db.strike.id == record.id then return "strike-known" end
        if cur and not ns.sameName(cur.by, by) then return nil, cur.by .. " has called a strike. One at a time" end
        if land + ns.STRIKE_KEEP <= now then return "strike-known" end
        db.strike = {id = tostring(record.id or ""), by = by, mapID = map, x = x / 10000, y = y / 10000, place = clean(record.place, 60), land = land, at = at, joins = {}, json = json}
        return "strike", {kind = kind, by = by}
    end
    if not cur or cur.id ~= record.id then return nil, "no such strike" end
    local mine = ns.sameName(cur.by, by) or m.rank == "Inner Council"
    if kind == "move" then
        if not mine then return nil, "only its leader or Inner Council moves a strike" end
        if at < (cur.moved or 0) then return nil, "older" end
        cur.land, cur.moved = math.min(tonumber(record.land) or cur.land, at + ns.STRIKE_MAX * 60), at
    elseif kind == "off" then
        if not mine then return nil, "only its leader or Inner Council calls off a strike" end
        cur.off = true
    elseif kind == "join" then
        local secs = tonumber(record.secs) or -1
        local fresh = not cur.joins[low(by)]
        local mates
        if type(record.mates) == "table" then
            local list, seen = {}, {}
            for _, name in ipairs(record.mates) do
                if type(name) == "string" then
                    local sn = short(name)
                    if sn ~= "" and #sn <= 40 and not seen[sn:lower()] and #list < 40 then
                        seen[sn:lower()] = true
                        list[#list + 1] = sn
                    end
                end
            end
            if #list > 0 then mates = list end
        end
        cur.joins[low(by)] = {name = by, secs = secs >= 0 and secs or nil, n = math.max(1, math.min(40, tonumber(record.n) or 1)), mates = mates, at = at}
        return "strike", {kind = kind, by = by, fresh = fresh}
    elseif kind == "leave" then
        if not cur.joins[low(by)] then return nil, "not in the strike" end
        cur.joins[low(by)] = nil
    else return nil, "unknown kind" end
    return "strike", {kind = kind, by = by}
end

-- Yards a second: what you chose, or by level. Forever's mounts come at 40 and 60, as in the old world.
function ns.strikeSpeed(pace, level)
    for _, p in ipairs(ns.STRIKE_PACES) do if p.key == pace and p.speed then return p.speed end end
    level = tonumber(level) or 0
    return level >= 60 and 14 or level >= 40 and 11.2 or ns.STRIKE_ON_FOOT
end
function ns.strikeSecs(yards, speed) return yards and math.ceil(yards * ns.STRIKE_SPARE / math.max(1, speed)) or nil end
local function mins(secs)
    if secs < 60 then return math.max(0, math.floor(secs)) .. " s" end
    return math.floor(secs / 60 + .5) .. " min"
end
ns.strikeMins = mins
-- When to leave, in one line. The second answer: "gold" when it is time, "red" when you will be late.
function ns.strikeWhen(s, secs, now)
    local left = s.land - now
    if left <= 0 then return "Strike now", "red" end
    if not secs then return "Your way there is not known. Strike in " .. mins(left), nil end
    if secs <= 15 then return "You are there. Strike in " .. mins(left), "gold" end
    local go = left - secs
    if go > 0 then return ("Leave in %s. %s on the way"):format(mins(go), mins(secs)), nil end
    if go > -20 then return "Leave now. " .. mins(secs) .. " on the way", "gold" end
    return ("Late by %s. %s on the way"):format(mins(-go), mins(secs)), "red"
end
-- For its leader: the slowest first, and how many minutes the strike is short of.
function ns.strikeJoins(s, now)
    local out, short_ = {}, 0
    for _, j in pairs(s.joins or {}) do
        local way = j.secs and math.max(0, j.secs - (now - j.at)) or nil
        local late = way and way - (s.land - now) or 0
        if late > 20 then short_ = math.max(short_, late) end
        out[#out+1] = {name = j.name, n = j.n, secs = way, late = late > 20 and late or nil}
    end
    table.sort(out, function(a, b) if (a.secs or -1) ~= (b.secs or -1) then return (a.secs or -1) > (b.secs or -1) end return a.name < b.name end)
    return out, math.ceil(short_ / 60)
end
function ns.strikeMemberCount(s)
    local joins = type(s) == "table" and s.joins or nil
    if type(joins) ~= "table" then return 0 end
    local seen, total, extra = {}, 0, 0
    for _, j in pairs(joins) do
        if type(j.mates) == "table" and #j.mates > 0 then
            local key = low(j.name)
            if key ~= "" and not seen[key] then seen[key] = true; total = total + 1 end
            for _, m in ipairs(j.mates) do
                local mk = low(m)
                if mk ~= "" and not seen[mk] then seen[mk] = true; total = total + 1 end
            end
        end
    end
    for _, j in pairs(joins) do
        if not (type(j.mates) == "table" and #j.mates > 0) then
            local key = low(j.name)
            if key ~= "" and not seen[key] then
                seen[key] = true
                total = total + 1
                extra = extra + math.max(0, (tonumber(j.n) or 1) - 1)
            end
        end
    end
    return total + extra
end
function ns.strikeJoinLine(j)
    local who = j.name .. (j.n > 1 and (" and %d more"):format(j.n - 1) or "")
    if not j.secs then return who .. ", way not known" end
    if j.secs <= 15 then return who .. ", there" end
    return ("%s, %s away%s"):format(who, mins(j.secs), j.late and (", late by " .. mins(j.late)) or "")
end
ns.PRACTICE_STRIKE = {"mark", "join", "late", "go", "asked"}
