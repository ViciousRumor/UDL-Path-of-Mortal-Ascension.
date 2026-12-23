local _, ns = ...

-- Zone warnings (0.174.0): where the guild was ganked in the last hour, from the gank marks already kept.
ns.PERIL_WINDOW = 3600                  -- a gank counts for an hour
ns.PERIL_REPEAT = 600                   -- the zone line comes at most this often for one zone
ns.PERIL_MERGE = 120                    -- attacked, then killed, by the same enemy: one gank, not two
ns.PERIL_ROWS = 6                       -- zones the list beside the flight map shows

local function low(s) return (tostring(s or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")) end

-- Zones with a mark in the last hour: {[zone, lowercase] = {zone, count, enemy, at, seen}}.
-- count: ganks. seen: true when only a Wraith Walk sighting puts the zone here, and nobody was ganked.
function ns.perilZones(db, now)
    local out, last = {}, {}
    local marks = ns.gankMarks(db, now, ns.PERIL_WINDOW)
    table.sort(marks, function(a, b) if a.at ~= b.at then return a.at < b.at end return low(a.by) .. a.kind < low(b.by) .. b.kind end)
    for _, g in ipairs(marks) do
        local key = low(g.zone)
        if key ~= "" and g.at <= now + 300 then
            local z = out[key] or {zone = g.zone, count = 0}
            out[key] = z
            if g.kind ~= "wraith" then
                local who = key .. "|" .. low(g.by) .. "|" .. low(g.enemy)
                if not (last[who] and g.at - last[who] <= ns.PERIL_MERGE) then z.count = z.count + 1 end
                last[who] = g.at
            end
            if g.enemy then z.enemy = g.enemy end
            z.at = g.at
        end
    end
    for _, z in pairs(out) do z.seen = z.count == 0 end
    return out
end
-- The worst zone first: {zone, count, enemy, at}. Sightings alone are left out.
function ns.perilList(zones)
    local out = {}
    for _, z in pairs(zones) do if z.count > 0 then out[#out+1] = z end end
    table.sort(out, function(a, b) if a.count ~= b.count then return a.count > b.count end return a.zone < b.zone end)
    return out
end
function ns.perilAgo(at, now)
    local m = math.max(0, math.floor((now - at) / 60))
    return m < 1 and "just now" or m .. " min ago"
end
function ns.perilCount(z) return ("%d gank%s in the last hour"):format(z.count, z.count == 1 and "" or "s") end
function ns.perilLine(z, now)
    local last = z.enemy and ("%s, %s"):format(z.enemy, ns.perilAgo(z.at, now))
    if z.count == 0 then return last and ("%s: an enemy was seen here. %s"):format(z.zone, last) or nil end
    return ("%s: %s.%s"):format(z.zone, ns.perilCount(z), last and " Last enemy: " .. last or "")
end
-- The zone a flight point stands in: "Splintertree Post, Ashenvale" is in Ashenvale.
function ns.flightZone(name)
    local zone = tostring(name or ""):match("^.*,%s*(.-)%s*$") or tostring(name or "")
    return low(zone)
end
ns.PRACTICE_DANGER = {"zone", "flight"}
