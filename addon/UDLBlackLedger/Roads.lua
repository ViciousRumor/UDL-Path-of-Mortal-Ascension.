local _, ns = ...

-- Blind spots (0.166.0, New ideas 47). The roads into each Claimed Ground, and which of them nobody stands near. Only
-- members who share their place count, and it never says who was there or who left. The marks are drawn by hand: where one
-- stands wrong, Inner Council stands on the road and types /bl blind here and its name.
ns.ROAD_NEAR = 250          -- yards
ns.ROADS = {
    ["Hillsbrad Foothills"] = {{"Silverpine road", .14, .46}, {"Tarren Mill road", .60, .24}, {"Thoradin's Wall road", .84, .54}, {"Southshore docks", .49, .64}},
    ["Alterac Mountains"] = {{"Tarren Mill climb", .60, .69}, {"Chillwind Point", .81, .34}, {"Ruins of Alterac", .40, .60}},
    ["Arathi Highlands"] = {{"Thoradin's Wall", .21, .31}, {"Thandol Span", .44, .88}, {"Refuge Pointe", .46, .47}, {"Hammerfall", .74, .33}},
    ["Stranglethorn Vale"] = {{"Duskwood road", .38, .05}, {"Nesingwary's camp", .36, .11}, {"Grom'gol", .32, .28}, {"Booty Bay tunnel", .30, .73}},
    ["Ashenvale"] = {{"Barrens road", .69, .86}, {"Darkshore road", .27, .36}, {"Talondeep Path", .42, .71}, {"Azshara road", .94, .47}, {"Splintertree Post", .73, .61}},
    ["Searing Gorge"] = {{"Blackrock Mountain", .35, .84}, {"Thorium Point", .37, .31}, {"Badlands road", .87, .60}},
    ["Burning Steppes"] = {{"Blackrock Mountain", .30, .36}, {"Redridge road", .80, .67}, {"Flame Crest", .65, .24}},
    ["Felwood"] = {{"Ashenvale road", .55, .90}, {"Timbermaw Hold", .65, .08}, {"Bloodvenom Post", .35, .53}, {"Talonbranch Glade", .62, .24}},
    ["Winterspring"] = {{"Timbermaw tunnel", .28, .35}, {"Everlook", .61, .38}, {"Starfall Village", .50, .29}},
    ["Eastern Plaguelands"] = {{"Thondroril bridge", .10, .66}, {"Crown Guard Tower", .35, .74}, {"Corin's Crossing", .56, .66}, {"Light's Hope Chapel", .81, .59}},
    ["Silithus"] = {{"Un'Goro road", .81, .19}, {"Cenarion Hold", .51, .38}, {"Scarab Wall", .29, .90}},
}
-- The roads of a ground, with Inner Council's corrections.
function ns.roadsOf(db, zone)
    local def, map = ns.ROADS[zone], ns.GROUND_MAPS[zone]
    local out = {}
    if not (def and map) then return out end
    local moved = type(db.roads) == "table" and db.roads[zone] or {}
    for i, r in ipairs(def) do
        local m = moved[tostring(i)]
        out[i] = {n = i, zone = zone, name = r[1], mapID = map[1], x = m and m.x or r[2], y = m and m.y or r[3]}
    end
    return out
end
-- spots: places of members, yours too. yards(a, b) as the crow flies, or nil. Marks each road watched or not.
function ns.roadsWatched(db, zone, spots, yards)
    local list, blind = ns.roadsOf(db, zone), {}
    for _, r in ipairs(list) do
        for _, s in ipairs(spots) do
            local far = yards(r, s)
            if far and far <= ns.ROAD_NEAR then r.watched = true; break end
        end
        if not r.watched then blind[#blind+1] = r end
    end
    return list, blind
end
function ns.roadsLine(list, blind)
    if #list == 0 then return nil end
    if #blind == 0 then return "Every road is watched" end
    local names = {}
    for _, r in ipairs(blind) do names[#names+1] = r.name end
    return ("%d of %d roads watched. Nobody at %s"):format(#list - #blind, #list, table.concat(names, ", "))
end
function ns.roadNamed(db, zone, text)
    text = tostring(text or ""):lower()
    if text == "" then return nil end
    for _, r in ipairs(ns.roadsOf(db, zone)) do if r.name:lower():find(text, 1, true) then return r end end
    return nil
end
function ns.buildRoad(me, zone, n, x, y, now)
    return '{"schema":"udl.road","version":1,"by":' .. ns.quote(me) .. ',"zone":' .. ns.quote(zone) .. ',"n":' .. math.floor(n)
        .. (',"x":%.4f,"y":%.4f,"at":%d}'):format(x, y, math.floor(now))
end
function ns.receiveRoad(db, record, sender, roster, now)
    if not (roster[sender] and roster[sender].rank == "Inner Council") then return nil, "only Inner Council moves a road" end
    if not ns.sameName(record.by, sender) then return nil, "a member speaks only for themselves" end
    local def, n, x, y, at = ns.ROADS[tostring(record.zone)], tonumber(record.n) or 0, tonumber(record.x), tonumber(record.y), tonumber(record.at) or 0
    if not (def and def[n]) or not (x and y and x > 0 and x < 1 and y > 0 and y < 1) or at > now + 300 then return nil, "no such road" end
    db.roads = type(db.roads) == "table" and db.roads or {}
    db.roads[record.zone] = type(db.roads[record.zone]) == "table" and db.roads[record.zone] or {}
    local old = db.roads[record.zone][tostring(n)]
    if old and (old.at or 0) >= at then return nil, "older" end
    db.roads[record.zone][tostring(n)] = {x = x, y = y, at = at}
    return "road", {zone = record.zone, name = def[n][1]}
end
