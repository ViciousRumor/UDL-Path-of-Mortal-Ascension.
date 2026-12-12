-- The guild's gathering nodes: herbs, ore, fishing pools and treasure, for every zone.
--
-- Each node has a source:
--   "pack"  from the GatherMate2_Data pack or the member's own GatherMate2 database. Wowhead's
--           data is a starting point and may be out of date for WoW: Forever.
--   "seen"  gathered, fished or opened by a guild member in game. A seen node is confirmed.
-- A pack node becomes seen when a member gathers within MERGE_YARDS of it.
--
-- Coordinates use GatherMate2's encoding, so nodes move between the two addons unchanged:
-- floor(x * 10000 + 0.5) * 1000000 + floor(y * 10000 + 0.5) * 100, with x and y from 0 to 1.
local _, ns = ...

ns.KINDS = {"herb", "ore", "fish", "treasure"}
ns.KIND_LABEL = {herb = "Herbs", ore = "Ore", fish = "Fish", treasure = "Treasure"}
ns.KIND_CODE = {herb = "h", ore = "o", fish = "f", treasure = "t"}
ns.CODE_KIND = {h = "herb", o = "ore", f = "fish", t = "treasure"}

-- Two finds of the same kind closer than this are the same node. GatherMate2 uses similar ranges.
ns.MERGE_YARDS = {herb = 15, ore = 15, fish = 25, treasure = 10}
-- Without a known zone size, a fraction of the map stands in for yards.
ns.FALLBACK_SIZE = 3000

-- A zone and kind counts as confirmed once the guild has seen this many nodes there.
ns.CONFIRMED_AT = 5
-- Once a zone and kind has this many seen nodes, pack nodes with no seen node nearby are
-- doubtful: the guild has worked the zone and never found them. They can be hidden.
ns.DOUBTFUL_AFTER = 25

function ns.encodeCoord(x, y)
    x = math.max(0, math.min(0.9999, x))
    y = math.max(0, math.min(0.9999, y))
    return math.floor(x * 10000 + 0.5) * 1000000 + math.floor(y * 10000 + 0.5) * 100
end

function ns.decodeCoord(coord)
    coord = tonumber(coord)
    if not coord then return nil end
    return math.floor(coord / 1000000) / 10000, math.floor(coord % 1000000 / 100) / 10000
end

-- Node names travel between members; keep them short and free of the separators messages use.
function ns.cleanName(name)
    if type(name) ~= "string" then return nil end
    name = name:gsub("[|;:~\r\n\t]", ""):gsub("^%s+", ""):gsub("%s+$", "")
    if name == "" then return nil end
    return name:sub(1, 48)
end

-- env: mapSize(mapID) -> width, height in yards (or nil), now()
function ns.newNodeStore(db, env)
    local store = {}
    db.nodes = db.nodes or {}
    db.empty = db.empty or {}       -- db.empty[kind][mapID] = {by = name, at = time}: "none found here"
    db.catches = db.catches or {}   -- db.catches[mapID][itemID] = item name: fish caught in the zone
    for _, kind in ipairs(ns.KINDS) do
        db.nodes[kind] = db.nodes[kind] or {}
        db.empty[kind] = db.empty[kind] or {}
    end

    local function size(mapID)
        local w, h
        if env.mapSize then w, h = env.mapSize(mapID) end
        if not w or not h or w <= 0 or h <= 0 then return ns.FALLBACK_SIZE, ns.FALLBACK_SIZE end
        return w, h
    end
    store.size = size

    -- Distance in yards between two points on one map.
    function store.yards(mapID, x1, y1, x2, y2)
        local w, h = size(mapID)
        local dx, dy = (x1 - x2) * w, (y1 - y2) * h
        return math.sqrt(dx * dx + dy * dy)
    end

    function store.zone(kind, mapID)
        local t = db.nodes[kind]
        if not t then return nil end
        t[mapID] = t[mapID] or {}
        return t[mapID]
    end

    -- The closest node of a kind within MERGE_YARDS, as coord, record.
    function store.near(kind, mapID, x, y, yards)
        local zone = db.nodes[kind] and db.nodes[kind][mapID]
        if not zone then return nil end
        local limit = yards or ns.MERGE_YARDS[kind]
        local best, bestRec, bestD
        for coord, rec in pairs(zone) do
            local nx, ny = ns.decodeCoord(coord)
            local d = store.yards(mapID, x, y, nx, ny)
            if d <= limit and (not bestD or d < bestD) then best, bestRec, bestD = coord, rec, d end
        end
        return best, bestRec, bestD
    end

    -- Add a node from the pack. Never overrides a seen node. Returns true if it was new.
    function store.addPack(kind, mapID, coord, name, packID)
        local zone = store.zone(kind, mapID)
        if not zone then return false end
        -- Two different nodes at one spot (Peacebloom and Silverleaf, say) take the spare digits,
        -- as GatherMate2 does; decoding ignores them.
        local key = coord
        for slot = 0, 99 do
            key = coord + slot
            local existing = zone[key]
            if not existing then break end
            if existing.src ~= "pack" or existing.id == packID or (packID == nil and existing.n == name) then
                if existing.src == "pack" then
                    existing.n = existing.n or name
                    existing.id = existing.id or packID
                end
                return false
            end
            if slot == 99 then return false end
        end
        zone[key] = {n = name, id = packID, src = "pack"}
        return true
    end

    -- A guild member gathered here. Confirms the nearest node of that kind, or adds a new one.
    -- Returns the node's coord and whether it was new to this member's database.
    function store.addSeen(kind, mapID, x, y, name, finder, objectID)
        local zone = store.zone(kind, mapID)
        if not zone or not x or not y or x < 0 or x > 1 or y < 0 or y > 1 then return nil end
        name = ns.cleanName(name)
        local coord, rec = store.near(kind, mapID, x, y)
        local now = env.now and env.now() or 0
        local new = false
        if not rec then
            coord = ns.encodeCoord(x, y)
            rec = zone[coord]
            if not rec then
                rec = {src = "seen", seen = 0}
                zone[coord] = rec
                new = true
            end
        end
        if rec.src ~= "seen" then rec.src, rec.seen, new = "seen", 0, true end
        rec.seen = (rec.seen or 0) + 1
        rec.n = name or rec.n
        rec.obj = tonumber(objectID) or rec.obj
        rec.by = finder or rec.by
        rec.at = now
        -- A member finding something clears an earlier "none found here".
        if db.empty[kind][mapID] then db.empty[kind][mapID] = nil end
        return coord, new
    end

    -- Remove a node (a member reports it gone, or it was wrongly recorded).
    function store.remove(kind, mapID, coord)
        local zone = db.nodes[kind] and db.nodes[kind][mapID]
        if zone and zone[coord] then zone[coord] = nil; return true end
        return false
    end

    function store.markEmpty(kind, mapID, by)
        if not db.empty[kind] then return false end
        local zone = db.nodes[kind][mapID]
        if zone then
            for _, rec in pairs(zone) do if rec.src == "seen" then return false end end
        end
        db.empty[kind][mapID] = {by = by, at = env.now and env.now() or 0}
        return true
    end

    function store.addCatch(mapID, itemID, name)
        itemID = tonumber(itemID)
        if not mapID or not itemID then return false end
        db.catches[mapID] = db.catches[mapID] or {}
        if db.catches[mapID][itemID] then return false end
        db.catches[mapID][itemID] = ns.cleanName(name) or ("Item " .. itemID)
        return true
    end

    -- Counts for a zone and kind: seen, pack, doubtful.
    function store.counts(kind, mapID)
        local zone = db.nodes[kind] and db.nodes[kind][mapID]
        local seen, pack = 0, 0
        if zone then
            for _, rec in pairs(zone) do
                if rec.src == "seen" then seen = seen + 1 else pack = pack + 1 end
            end
        end
        return seen, pack
    end

    -- Is a pack node doubtful? Only once the guild has worked the zone.
    function store.doubtful(kind, mapID, coord)
        local zone = db.nodes[kind] and db.nodes[kind][mapID]
        local rec = zone and zone[coord]
        if not rec or rec.src == "seen" then return false end
        local seen = store.counts(kind, mapID)
        if seen < ns.DOUBTFUL_AFTER then return false end
        local x, y = ns.decodeCoord(coord)
        local limit = ns.MERGE_YARDS[kind] * 3
        for c, r in pairs(zone) do
            if r.src == "seen" then
                local nx, ny = ns.decodeCoord(c)
                if store.yards(mapID, x, y, nx, ny) <= limit then return false end
            end
        end
        return true
    end

    -- Every node of the given kinds in a zone, as a list of {kind, coord, x, y, rec}.
    -- filter: {hideDoubtful = bool, seenOnly = bool, names = {name = true} or nil, skip = {coord = true}}
    function store.list(mapID, kinds, filter)
        filter = filter or {}
        local out = {}
        for _, kind in ipairs(ns.KINDS) do
            if kinds[kind] then
                local zone = db.nodes[kind][mapID]
                if zone then
                    for coord, rec in pairs(zone) do
                        local ok = not (filter.skip and filter.skip[coord])
                        if ok and filter.seenOnly and rec.src ~= "seen" then ok = false end
                        if ok and filter.names and not (rec.n and filter.names[rec.n]) then ok = false end
                        if ok and filter.hideDoubtful and store.doubtful(kind, mapID, coord) then ok = false end
                        if ok then
                            local x, y = ns.decodeCoord(coord)
                            out[#out + 1] = {kind = kind, coord = coord, x = x, y = y, rec = rec}
                        end
                    end
                end
            end
        end
        table.sort(out, function(a, b) return a.coord < b.coord end)
        return out
    end

    -- Every zone with nodes of a kind: {mapID = true}.
    function store.allZones(kind)
        local out = {}
        for mapID, zone in pairs(db.nodes[kind] or {}) do if next(zone) then out[mapID] = true end end
        return out
    end

    -- Names of nodes found in a zone, for the route builder's "only these" filter.
    function store.names(mapID, kinds)
        local seen, out = {}, {}
        for _, node in ipairs(store.list(mapID, kinds)) do
            if node.rec.n and not seen[node.rec.n] then seen[node.rec.n] = true; out[#out + 1] = node.rec.n end
        end
        table.sort(out)
        return out
    end

    -- A short fingerprint of the seen nodes in a zone, so members can tell whether they agree.
    function store.digest(kind, mapID)
        local zone = db.nodes[kind] and db.nodes[kind][mapID]
        local coords = {}
        if zone then
            for coord, rec in pairs(zone) do if rec.src == "seen" then coords[#coords + 1] = coord end end
        end
        table.sort(coords)
        local h = 5381
        for _, c in ipairs(coords) do
            local s = tostring(c)
            for i = 1, #s do h = (h * 33 + s:byte(i)) % 4294967296 end
        end
        return ("%08x"):format(h), #coords
    end

    -- Coverage of every zone the game lists (and any zone with nodes): for each kind,
    -- "confirmed", "pack" (Wowhead data only, or too few guild finds), "empty" (a member
    -- reported none there) or "survey" (nothing known yet).
    function store.coverage(zones)
        local rows, listed = {}, {}
        local function row(mapID, name)
            if listed[mapID] then return end
            listed[mapID] = true
            local r = {mapID = mapID, name = name or ("Map " .. mapID), kinds = {}}
            for _, kind in ipairs(ns.KINDS) do
                local seen, pack = store.counts(kind, mapID)
                local status
                if seen >= ns.CONFIRMED_AT then status = "confirmed"
                elseif db.empty[kind][mapID] and seen == 0 then status = "empty"
                elseif seen > 0 or pack > 0 then status = "pack"
                else status = "survey" end
                r.kinds[kind] = {status = status, seen = seen, pack = pack, empty = db.empty[kind][mapID]}
            end
            local fish = 0
            for _ in pairs(db.catches[mapID] or {}) do fish = fish + 1 end
            r.catches = fish
            rows[#rows + 1] = r
        end
        for _, z in ipairs(zones or {}) do row(z.mapID, z.name) end
        for _, kind in ipairs(ns.KINDS) do
            for mapID in pairs(db.nodes[kind]) do row(mapID, env.mapName and env.mapName(mapID)) end
        end
        table.sort(rows, function(a, b) return a.name < b.name end)
        local totals = {}
        for _, kind in ipairs(ns.KINDS) do
            local t = {confirmed = 0, pack = 0, empty = 0, survey = 0}
            for _, r in ipairs(rows) do t[r.kinds[kind].status] = t[r.kinds[kind].status] + 1 end
            totals[kind] = t
        end
        return rows, totals
    end

    return store
end
