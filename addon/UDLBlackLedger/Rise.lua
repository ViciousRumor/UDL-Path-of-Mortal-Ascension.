local _, ns = ...

-- Rise together (0.164.0, New ideas 42). Members who lie dead near each other in the open world see who is back at their
-- body and who is still running. One countdown, and each member clicks the game's own Resurrect at zero. The addon never
-- resurrects anyone. Nothing is saved, and it pays nothing.
ns.RISE_YARDS = 150        -- bodies this close belong together
ns.RISE_REACH = 40         -- a ghost this close to the body counts as back, when the game does not say so itself
ns.RISE_KEEP = 100         -- seconds without a word before a member leaves the list
ns.RISE_TELL = 30          -- seconds between two words that say the same
ns.RISE_SECS = {5, 10, 15}
ns.RISE_STATES = {dead = "not released", run = "still running", back = "back"}

local short = ns.shortName
local function low(name) return short(tostring(name or "")):lower() end
-- Kept in memory only, one book for each character's records.
local books = setmetatable({}, {__mode = "k"})
local function riseKey(spot)
    return spot.mapID and spot.mapID > 0 and ("m:" .. spot.mapID) or ("z:" .. tostring(spot.zone or ""))
end
function ns.riseBook(db)
    books[db] = books[db] or {members = {}, counts = {}}
    books[db].counts = books[db].counts or {}
    return books[db]            -- count = {by, ends, zone, map, x, y}
end

-- kind: "dead", "run" or "back" for where you are, "up" when you live again, "count" and "stop" for the countdown.
function ns.buildRise(me, kind, r, now, zoneOnly)
    return '{"schema":"udl.rise","version":1,"by":' .. ns.quote(me) .. ',"kind":' .. ns.quote(kind) .. (zoneOnly and "" or ',"map":' .. math.floor(tonumber(r.mapID) or 0)
        .. ',"x":' .. math.floor((tonumber(r.x) or 0) * 10000 + .5) .. ',"y":' .. math.floor((tonumber(r.y) or 0) * 10000 + .5))
        .. ',"zone":' .. ns.quote(r.zone or "") .. ',"wait":' .. math.max(0, math.floor(tonumber(r.wait) or 0))
        .. ',"ends":' .. math.floor(tonumber(r.ends) or 0) .. ',"at":' .. math.floor(tonumber(now) or 0) .. "}"
end
function ns.receiveRise(db, record, sender, roster, now)
    if not roster[sender] then return nil, "not a guild member" end
    if not ns.sameName(record.by, sender) then return nil, "a member speaks only for themselves" end
    local at = tonumber(record.at) or 0
    if math.abs(now - at) > ns.RISE_KEEP then return nil, "too old" end
    local b, k, kind = ns.riseBook(db), low(sender), record.kind
    local spot = {name = short(sender), mapID = tonumber(record.map) or 0, x = (tonumber(record.x) or 0) / 10000, y = (tonumber(record.y) or 0) / 10000,
        zone = tostring(record.zone or ""), at = at}
    if record.map == nil and record.x == nil and record.y == nil then spot.mapID, spot.x, spot.y = nil, nil, nil end
    if ns.RISE_STATES[kind] then
        if b.members[k] and b.members[k].at > at then return nil, "older" end
        spot.state, spot.ready = kind, at + math.max(0, math.min(180, tonumber(record.wait) or 0))
        b.members[k] = spot
    elseif kind == "up" then
        if not b.members[k] then return nil, "not dead" end
        b.members[k] = nil
    elseif kind == "count" then
        local ends = tonumber(record.ends) or 0
        if not b.members[k] then return nil, "only the dead count down" end
        if ends < now or ends > now + 200 then return nil, "wrong time" end
        local zk = riseKey(spot)
        local cur = b.counts[zk]
        if cur and cur.ends > now and cur.ends <= ends and not ns.sameName(cur.by, sender) then return nil, "a countdown runs already" end
        spot.by, spot.ends = short(sender), ends
        b.counts[zk] = spot
        b.count = spot
    elseif kind == "stop" then
        local hit
        for zk, c in pairs(b.counts) do if ns.sameName(c.by, sender) then hit = zk; break end end
        if not hit and b.count and ns.sameName(b.count.by, sender) then b.count = nil
        elseif hit then
            local old = b.counts[hit]
            b.counts[hit] = nil
            if b.count == old then b.count = select(2, next(b.counts)) end
        else return nil, "nothing to stop" end
    else return nil, "unknown kind" end
    return "rise", {kind = kind, by = short(sender), spot = spot}
end

-- Everyone who lies near this body, the ones who are back first. yards(a, b) measures, nil when the game cannot.
function ns.riseNear(db, mine, now, yards)
    local b, out = ns.riseBook(db), {}
    for k, m in pairs(b.members) do
        if now - m.at > ns.RISE_KEEP then b.members[k] = nil
        else
            local exact = mine.mapID and m.mapID
            local d = exact and yards(mine, m)
            if d and d <= ns.RISE_YARDS or not d and m.zone == mine.zone and (not exact or m.mapID == mine.mapID) then out[#out+1] = m end
        end
    end
    local order = {back = 1, run = 2, dead = 3}
    table.sort(out, function(x, y) if x.state ~= y.state then return order[x.state] < order[y.state] end return x.name < y.name end)
    return out
end
function ns.riseBack(list)
    local n = 0
    for _, m in ipairs(list) do if m.state == "back" then n = n + 1 end end
    return n, #list
end
-- When the countdown may end: the seconds you chose, or later when the game holds somebody longer.
function ns.riseEnds(list, now, secs)
    local ends = now + secs
    for _, m in ipairs(list) do if m.state == "back" and m.ready + 2 > ends then ends = m.ready + 2 end end
    return ends
end
function ns.riseLine(m, now)
    local left = m.state == "back" and m.ready - now or 0
    return m.name .. ", " .. (left > 0 and ("back, can rise in %d s"):format(left) or ns.RISE_STATES[m.state])
end
function ns.riseTold(names, secs, zone)
    local n = #names
    local who = n == 0 and "Guildmates" or n == 1 and names[1] or n == 2 and (names[1] .. " and " .. names[2]) or ("%s and %d others"):format(names[1], n - 1)
    return ("%s rise in %d s%s"):format(n == 1 and who .. " will" or who, secs, zone ~= "" and (" in " .. zone) or "")
end
ns.PRACTICE_RISE = {"dead", "run", "back", "count"}
