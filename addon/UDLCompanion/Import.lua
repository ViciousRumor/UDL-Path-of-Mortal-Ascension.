-- Reads gathering nodes from GatherMate2 at runtime. Nothing from its data is copied into this
-- addon's files: each member's own copy of GatherMate2_Data (and their own GatherMate2 database)
-- is read in game, when present, and the nodes go into this addon's database as "pack" nodes.
--
-- GatherMate2_Data keeps its nodes in global tables (GatherMateData2HerbDB and so on), keyed by
-- the game's map ID, then by encoded coordinate, with GatherMate2's node ID as the value. For
-- WoW: Forever the pack has herbs and ore. Wowhead has no fishing pool locations, so fish come
-- from members' own GatherMate2 databases and from the guild's own finds.
local _, ns = ...

-- GatherMate2 database names, the pack's global table names and this addon's kinds.
ns.GM2_TYPES = {herb = "Herb Gathering", ore = "Mining", fish = "Fishing", treasure = "Treasure"}
ns.PACK_GLOBALS = {herb = "GatherMateData2HerbDB", ore = "GatherMateData2MineDB",
    fish = "GatherMateData2FishDB", treasure = "GatherMateData2TreasureDB"}
ns.GM2_SAVED = {herb = "GatherMate2HerbDB", ore = "GatherMate2MineDB",
    fish = "GatherMate2FishDB", treasure = "GatherMate2TreasureDB"}

-- A fingerprint of the tables to import, so the import runs again only when the pack changes.
function ns.packFingerprint(sources, version)
    local count, sum = 0, 0
    for _, kind in ipairs(ns.KINDS) do
        for _, t in ipairs(sources[kind] or {}) do
            for mapID, zone in pairs(t) do
                if type(zone) == "table" then
                    for coord, id in pairs(zone) do
                        count = count + 1
                        sum = (sum + (tonumber(mapID) or 0) * 7 + (tonumber(coord) or 0) % 1000003 + (tonumber(id) or 0)) % 4294967291
                    end
                end
            end
        end
    end
    return ("%s:%d:%d"):format(tostring(version or "?"), count, sum), count
end

-- sources[kind] = list of tables shaped like GatherMate2's: [mapID][coord] = nodeID.
-- nameFor(kind, nodeID) gives the node's name, or nil.
-- Returns {added = n, skipped = n, byKind = {kind = n}}.
function ns.importPack(store, sources, nameFor)
    local result = {added = 0, skipped = 0, byKind = {}}
    for _, kind in ipairs(ns.KINDS) do
        local n = 0
        for _, t in ipairs(sources[kind] or {}) do
            for mapID, zone in pairs(t) do
                mapID = tonumber(mapID)
                if mapID and type(zone) == "table" then
                    for coord, id in pairs(zone) do
                        coord = tonumber(coord)
                        local x, y = ns.decodeCoord(coord)
                        if coord and x and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
                            -- Re-encode: drops GatherMate2's duplicate-node digits so one spot is one key.
                            local key = ns.encodeCoord(x, y)
                            local name = nameFor and nameFor(kind, id)
                            if store.addPack(kind, mapID, key, ns.cleanName(name), tonumber(id)) then
                                n = n + 1
                            else
                                result.skipped = result.skipped + 1
                            end
                        else
                            result.skipped = result.skipped + 1
                        end
                    end
                end
            end
        end
        result.byKind[kind] = n
        result.added = result.added + n
    end
    return result
end

-- Gather the tables from the game. api: global(name), loadAddOn(name) -> loaded, gm2() -> the
-- GatherMate2 addon object or nil, version(addon) -> string.
function ns.collectPackSources(api)
    local loaded = api.loadAddOn and api.loadAddOn("GatherMate2_Data")
    local sources, found = {}, {}
    for _, kind in ipairs(ns.KINDS) do
        sources[kind] = {}
        local pack = api.global(ns.PACK_GLOBALS[kind])
        if type(pack) == "table" then
            table.insert(sources[kind], pack)
            found[#found + 1] = "pack " .. ns.KIND_LABEL[kind]
        end
        local own = api.global(ns.GM2_SAVED[kind])
        if type(own) == "table" then
            table.insert(sources[kind], own)
            found[#found + 1] = "GatherMate2 " .. ns.KIND_LABEL[kind]
        end
    end
    local gm2 = api.gm2 and api.gm2()
    local function nameFor(kind, id)
        local reverse = gm2 and gm2.reverseNodeIDs and gm2.reverseNodeIDs[ns.GM2_TYPES[kind]]
        return reverse and reverse[id]
    end
    local version = api.version and api.version("GatherMate2_Data")
    return sources, nameFor, version, loaded, found
end
