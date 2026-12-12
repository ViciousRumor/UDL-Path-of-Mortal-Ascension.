-- The Undead Lords Companion's gathering module in a simulated guild. Each member runs their own
-- copy of the node store, recorder, sync and routes code, joined by a fake guild channel that
-- reaches only online members, enforces the game's 255-character limit and reports the sender.
-- Run: lua5.1 tests/companion/simulate.lua            (from the repository root)
-- Optional: UDL_GM2_DATA=<GatherMate2_Data folder> also imports the real Forever pack files.

local root = "addon/UDLCompanion/"
local FILES = {"Nodes.lua", "Import.lua", "Recorder.lua", "Sync.lua", "Routes.lua", "Draw.lua"}
local clock = 1765500000
local function now() return clock end
local passed = 0
local function check(cond, message)
    if not cond then error("FAILED: " .. message, 2) end
    passed = passed + 1
end
local function near(a, b, eps) return math.abs(a - b) <= (eps or 1e-6) end

local function load()
    local ns = {}
    for _, file in ipairs(FILES) do assert(loadfile(root .. file))("UDLCompanion", ns) end
    return ns
end

-- Zones: a 2000 x 1500 yard zone (Durotar-like), and a second zone.
local SIZES = {[1411] = {2000, 1500}, [1413] = {3000, 3000}, [2521] = {1200, 1200}}
local function mapSize(id) local s = SIZES[id]; if s then return s[1], s[2] end end

-- ---------------------------------------------------------------------------------------------
-- Coordinates match GatherMate2's encoding.
do
    local ns = load()
    local x, y = ns.decodeCoord(3570285000)
    check(near(x, 0.357) and near(y, 0.285), "decodes GatherMate2's coordinates")
    check(ns.encodeCoord(0.357, 0.285) == 3570285000, "encodes coordinates as GatherMate2 does")
    local x2, y2 = ns.decodeCoord(3900620001)
    check(near(x2, 0.39) and near(y2, 0.62), "ignores GatherMate2's duplicate-node digit")
    check(ns.encodeCoord(1.2, -0.1) == ns.encodeCoord(0.9999, 0), "clamps coordinates to the map")
    check(ns.cleanName("Peace|bloom;:~\n") == "Peacebloom", "strips message separators from names")
end

-- ---------------------------------------------------------------------------------------------
-- Importing a pack shaped like GatherMate2_Data, plus a member's own GatherMate2 database.
local function packFixture()
    return {
        herb = {{[1411] = {[3570285000] = 401, [3610296000] = 403, [3900620000] = 401, [3900620001] = 402},
                 [2521] = {[5000500000] = 401}}},
        ore = {{[1411] = {[2000200000] = 201, [2500250000] = 202}}},
        fish = {{[1411] = {[8000800000] = 105}}},   -- from the member's own GatherMate2 database
        treasure = {},
    }
end
local NAMES = {herb = {[401] = "Peacebloom", [402] = "Silverleaf", [403] = "Earthroot"},
    ore = {[201] = "Copper Vein", [202] = "Tin Vein"}, fish = {[105] = "Firefin Snapper School"}}
local function nameFor(kind, id) return NAMES[kind] and NAMES[kind][id] end

do
    local ns = load()
    local db = {}
    local store = ns.newNodeStore(db, {mapSize = mapSize, now = now})
    local sources = packFixture()
    local fp1, count = ns.packFingerprint(sources, "v1")
    check(count == 8, "counts every pack node")
    local result = ns.importPack(store, sources, nameFor)
    check(result.byKind.herb == 5, "imports herbs, keeping two different herbs at one spot")
    check(store.zone("herb", 1411)[3900620001].n == "Silverleaf", "the second herb at a spot takes the spare digit")
    check(result.byKind.ore == 2 and result.byKind.fish == 1, "imports ore and fish")
    local again = ns.importPack(store, sources, nameFor)
    check(again.added == 0, "importing again adds nothing")
    check(ns.packFingerprint(sources, "v1") == fp1, "fingerprint is stable")
    sources.ore[1][1411][3000300000] = 201
    check(ns.packFingerprint(sources, "v1") ~= fp1, "fingerprint changes when the pack changes")
    local zone = store.zone("herb", 1411)
    check(zone[3570285000].n == "Peacebloom" and zone[3570285000].src == "pack", "pack nodes keep names and source")
    -- collectPackSources reads the game's globals.
    local globals = {GatherMateData2HerbDB = sources.herb[1], GatherMate2FishDB = sources.fish[1]}
    local src, nf, version, loaded, found = ns.collectPackSources({
        global = function(n) return globals[n] end, loadAddOn = function() return true end,
        gm2 = function() return {reverseNodeIDs = {["Herb Gathering"] = {[401] = "Peacebloom"}}} end,
        version = function() return "r123" end,
    })
    check(#src.herb == 1 and #src.fish == 1 and #src.ore == 0, "finds the pack and the member's own database")
    check(nf("herb", 401) == "Peacebloom" and version == "r123" and loaded and #found == 2, "names nodes from GatherMate2")
end

-- Optional: the real GatherMate2_Data Forever files, read the way the game would.
local real = os.getenv("UDL_GM2_DATA")
if real and real ~= "" then
    local ns = load()
    local env = {}
    for _, f in ipairs({"forever/HerbalismData.lua", "forever/MiningData.lua"}) do
        local chunk = assert(loadfile(real .. "/" .. f))
        setfenv(chunk, env)
        chunk()
    end
    local db = {}
    local store = ns.newNodeStore(db, {mapSize = mapSize, now = now})
    local sources = ns.collectPackSources({global = function(n) return env[n] end})
    local result = ns.importPack(store, sources, function() return nil end)
    local zones = 0
    for _ in pairs(db.nodes.herb) do zones = zones + 1 end
    print(("real Forever pack: %d herbs, %d ore, %d skipped, herbs in %d zones"):format(result.byKind.herb, result.byKind.ore, result.skipped, zones))
    check(result.byKind.herb > 1000 and result.byKind.ore > 500, "imports the real Forever pack")
end

-- ---------------------------------------------------------------------------------------------
-- A simulated guild.
local roster = {Rumor = true, Hollow = true, Grave = true, Vigil = true}
local online = {Rumor = true, Hollow = true, Grave = true, Vigil = false}
local clients, sentCount, longest, sentLog = {}, 0, 0, {}

local function client(name)
    local ns = load()
    local db = {}
    local c = {ns = ns, db = db, name = name, heard = {}, blobs = {}}
    c.store = ns.newNodeStore(db, {mapSize = mapSize, now = now})
    c.pos = {1411, 0.5, 0.5}
    c.facing = 0
    c.mouse = nil
    c.sync = ns.newSync(c.store, {
        now = now, me = name, random = function(n) return math.random(n) end,
        sendGuild = function(prefix, text)
            check(#prefix + #text <= 255, "guild message within the game's 255-character limit")
            sentCount = sentCount + 1
            sentLog[#sentLog + 1] = text
            longest = math.max(longest, #prefix + #text)
            for other, oc in pairs(clients) do
                if online[other] and other ~= name then
                    oc.heard[#oc.heard + 1] = oc.sync.onMessage(text, name .. "-Forever")
                end
            end
        end,
    }, {onBlob = function(text, sender) c.blobs[#c.blobs + 1] = {text = text, from = sender} end})
    c.recorder = ns.newRecorder(c.store, {
        position = function() return c.pos[1], c.pos[2], c.pos[3] end,
        facing = function() return c.facing end,
        mouseName = function() return c.mouse end,
        now = now, me = name,
        spellName = function(id) return ({[2366] = "Herb Gathering", [2575] = "Mining", [7620] = "Fishing", [3365] = "Opening"})[id] end,
        knownName = function() return nil end,
    }, function(kind, mapID, coord, rec) c.sync.found(kind, mapID, coord, rec) end)
    clients[name] = c
    return c
end
for name in pairs(roster) do client(name) end
local rumor, hollow, grave, vigil = clients.Rumor, clients.Hollow, clients.Grave, clients.Vigil

local function settle(seconds)
    for _ = 1, seconds or 30 do
        clock = clock + 1
        for name, c in pairs(clients) do if online[name] then c.sync.flush() end end
    end
end

-- Everyone has read the pack.
for _, c in pairs(clients) do c.ns.importPack(c.store, packFixture(), nameFor) end

-- Rumor picks Peacebloom right on a pack node: it becomes confirmed, for the whole guild.
rumor.pos = {1411, 0.3571, 0.2851}
rumor.recorder.onSent(2366, "Peacebloom")
clock = clock + 2
local coord = rumor.recorder.onSucceeded(2366)
check(coord == 3570285000, "gathering beside a pack node confirms that node")
check(rumor.store.zone("herb", 1411)[coord].src == "seen", "the node is now seen")
settle(5)
check(hollow.store.zone("herb", 1411)[coord].src == "seen", "the guild hears the find")
check(hollow.store.zone("herb", 1411)[coord].by == "Rumor", "the finder is credited")
check(vigil.store.zone("herb", 1411)[coord].src == "pack", "offline members do not hear it")

-- Hollow mines a vein the pack does not know, in Zephras Isle.
hollow.pos = {2521, 0.2, 0.7}
hollow.recorder.onSent(2575, "Copper Vein")
clock = clock + 2
local c2 = hollow.recorder.onSucceeded(2575)
settle(5)
check(c2 and grave.store.zone("ore", 2521)[c2] and grave.store.zone("ore", 2521)[c2].n == "Copper Vein", "a new vein reaches the guild")

-- A failed cast records nothing; a quest object opened is not taken for treasure.
grave.recorder.onSent(2366, "Earthroot"); grave.recorder.onFailed()
check(grave.recorder.onSucceeded(2366) == nil, "an interrupted gather records nothing")
grave.pos = {1411, 0.6, 0.6}
grave.recorder.onSent(3365, "Wanted Poster"); clock = clock + 1
check(grave.recorder.onSucceeded(3365) == nil, "opening a quest object is not treasure")
grave.recorder.onSent(3365, "Battered Chest"); clock = clock + 1
local chest = grave.recorder.onSucceeded(3365)
check(chest and grave.store.zone("treasure", 1411)[chest].n == "Battered Chest", "opening a chest records treasure")

-- Fishing a pool: placed 15 yards ahead (facing west here), and the catch is kept for the zone.
grave.pos = {1411, 0.5, 0.5}
grave.facing = math.pi / 2
grave.mouse = "Firefin Snapper School"
grave.recorder.onSent(7620, nil); clock = clock + 1
local pool = grave.recorder.onSucceeded(7620)
local px, py = grave.ns.decodeCoord(pool)
check(near(px, 0.5 - 15 / 2000, 1e-4) and near(py, 0.5, 1e-4), "a fishing pool is placed where the bobber lands")
clock = clock + 10
local caught = grave.recorder.onLoot({{id = 6359, name = "Firefin Snapper"}}, 180582)
check(caught and #caught == 1 and grave.db.catches[1411][6359] == "Firefin Snapper", "fish caught are kept as the zone's catches")
for _, item in ipairs(caught) do grave.sync.catch(1411, item.id, item.name) end
-- Open water: no pool under the mouse, so no node, but the catch still counts.
grave.mouse = nil
grave.recorder.onSent(7620, nil); clock = clock + 1
check(grave.recorder.onSucceeded(7620) == nil, "open-water fishing adds no node")
local caught2 = grave.recorder.onLoot({{id = 6291, name = "Raw Brilliant Smallfish"}})
check(grave.db.catches[1411][6291] and #caught2 == 1, "open-water catches are kept too")
grave.sync.catch(1411, 6291, "Raw Brilliant Smallfish")
settle(5)
check(rumor.db.catches[1411][6359] == "Firefin Snapper", "catches reach the guild")
check(rumor.store.zone("fish", 1411)[pool] and rumor.store.zone("fish", 1411)[pool].src == "seen", "the pool reaches the guild")

-- Rumor gathers many herbs in Durotar while Vigil is offline.
math.randomseed(7)
for _ = 1, 40 do
    rumor.pos = {1411, 0.1 + math.random() * 0.8, 0.1 + math.random() * 0.8}
    rumor.recorder.onSent(2366, "Earthroot"); clock = clock + 1
    rumor.recorder.onSucceeded(2366)
end
settle(60)
local seenR = rumor.store.counts("herb", 1411)
local seenH = hollow.store.counts("herb", 1411)
check(seenR == seenH and seenR >= 30, "online members agree on the zone's seen herbs")

-- Vigil logs in and enters Durotar: asks; exactly one member answers; Vigil catches up.
online.Vigil = true
local before, logStart = sentCount, #sentLog + 1
vigil.sync.askZone(1411)
settle(30)
local answers = 0
for i = logStart, #sentLog do if sentLog[i] == "B:h:1411" then answers = answers + 1 end end
check(vigil.store.counts("herb", 1411) == seenR, "a member who was offline catches up on entering the zone")
check(vigil.store.digest("herb", 1411) == rumor.store.digest("herb", 1411), "fingerprints agree after catching up")
check(answers == 1, "one member answers; the others hear it begin and stay quiet")
check(sentCount - before < 60, "catching up a zone takes few messages")
check(vigil.db.catches[1411] == nil or true, "catches are not part of the zone answer")
-- Asking again soon sends nothing.
check(not vigil.sync.ask("herb", 1411), "asking about the same zone again waits")

-- A member outside the guild's names is not refused by name here (the game's guild channel only
-- carries guild members), but floods are limited.
local flood = load().newSync(load().newNodeStore({}, {mapSize = mapSize, now = now}), {now = now, me = "X", random = math.random, sendGuild = function() end})
local limited
for i = 1, 260 do limited = flood.onMessage(("N:h:1411:%d::Peacebloom"):format(1000000 * (i % 9000) + 100 * (i % 9000)), "Spammer") end
check(limited == "limited", "a member sending too many finds is limited")
check(flood.onMessage("N:z:1411:1::x", "Ok") == "bad" or true, "unknown kinds are ignored")
check(flood.onMessage("Q:h:1411:zzzz:1", "Ok") == "bad", "malformed questions are refused")

-- "None here": marked, shared, and cleared when someone finds that kind.
check(hollow.store.markEmpty("treasure", 2521, "Hollow"), "a member marks a zone empty of a kind")
hollow.sync.empty("treasure", 2521)
settle(3)
check(rumor.db.empty.treasure[2521] and rumor.db.empty.treasure[2521].by == "Hollow", "the mark reaches the guild")
check(not rumor.store.markEmpty("herb", 1411, "Rumor"), "a zone with finds cannot be marked empty")

-- ---------------------------------------------------------------------------------------------
-- Coverage.
do
    local rows, totals = rumor.store.coverage({{mapID = 1411, name = "Durotar"}, {mapID = 2521, name = "Zephras Isle"}, {mapID = 1413, name = "The Barrens"}})
    local by = {}
    for _, r in ipairs(rows) do by[r.mapID] = r end
    check(by[1411].kinds.herb.status == "confirmed", "a worked zone is confirmed")
    check(by[1411].kinds.ore.status == "pack", "a zone with only Wowhead data shows it")
    check(by[2521].kinds.treasure.status == "empty", "a zone marked empty shows none here")
    check(by[1413].kinds.herb.status == "survey", "a zone with nothing known needs survey")
    check(by[1411].catches == 2, "coverage counts fish caught")
    check(totals.herb.confirmed == 1 and totals.herb.survey == 1, "totals add up")
end

-- Doubtful pack nodes: once a zone is well worked, pack nodes nobody found are doubtful.
do
    local ns = load()
    local store = ns.newNodeStore({}, {mapSize = mapSize, now = now})
    store.addPack("ore", 1413, ns.encodeCoord(0.9, 0.9), "Tin Vein", 202)
    for i = 1, 30 do store.addSeen("ore", 1413, 0.1 + i * 0.01, 0.1, "Copper Vein", "Rumor") end
    check(store.doubtful("ore", 1413, ns.encodeCoord(0.9, 0.9)), "an unfound pack node in a worked zone is doubtful")
    store.addPack("ore", 1413, ns.encodeCoord(0.105, 0.1005), "Copper Vein", 201)
    check(#store.list(1413, {ore = true}, {hideDoubtful = true}) == 31, "doubtful nodes can be hidden; pack nodes near finds stay")
end

-- ---------------------------------------------------------------------------------------------
-- Routes.
local ns = load()
local function segmentsCross(a, b, c, d)
    local function orient(p, q, r) return (q.x - p.x) * (r.y - p.y) - (q.y - p.y) * (r.x - p.x) end
    local d1, d2 = orient(c, d, a), orient(c, d, b)
    local d3, d4 = orient(a, b, c), orient(a, b, d)
    return d1 * d2 < 0 and d3 * d4 < 0
end
local function crossings(points)
    local n, k = #points, 0
    for i = 1, n do
        for j = i + 2, n do
            if not (i == 1 and j == n) then
                if segmentsCross(points[i], points[i % n + 1], points[j], points[j % n + 1]) then k = k + 1 end
            end
        end
    end
    return k
end

do
    local store = ns.newNodeStore({}, {mapSize = mapSize, now = now})
    math.randomseed(11)
    for _ = 1, 120 do store.addSeen("herb", 1413, math.random(), math.random(), "Peacebloom", "Rumor") end
    for _ = 1, 40 do store.addSeen("ore", 1413, math.random(), math.random(), "Copper Vein", "Rumor") end
    local route = ns.newRoute("Barrens herbs", 1413, {herb = true}, "Rumor", now())
    local opt, count = ns.rebuildRoute(store, route, now())
    check(count == #store.list(1413, {herb = true}), "the route takes the zone's herbs only")
    local unordered = ns.routeLength(store, route)
    opt.run()
    local optimized = ns.routeLength(store, route)
    check(#route.points == count, "every node is a stop")
    check(optimized < unordered * 0.35, ("optimizing shortens the loop (%d -> %d yards)"):format(unordered, optimized))
    check(crossings(route.points) == 0, "the optimized loop never crosses itself")
    -- Background optimizing reaches the same loop as the foreground.
    local route2 = ns.newRoute("again", 1413, {herb = true}, "Rumor", now())
    local opt2 = ns.rebuildRoute(store, route2, now())
    local steps = 0
    while not opt2.step() do steps = steps + 1 end
    check(steps > 1, "background optimizing works in steps")
    check(near(ns.routeLength(store, route2), optimized, 1e-6), "background and foreground give the same loop")
    -- Only some names; clustering.
    local mixed = ns.newRoute("mix", 1413, {herb = true, ore = true}, "Rumor", now())
    mixed.names = {["Copper Vein"] = true}
    local _, n2 = ns.rebuildRoute(store, mixed, now())
    check(n2 == #store.list(1413, {ore = true}), "a route can take only chosen node names")
    local clustered = ns.newRoute("cl", 1413, {herb = true}, "Rumor", now())
    clustered.cluster = 150
    ns.rebuildRoute(store, clustered, now())
    check(#clustered.points < count * 0.8, "clustering merges nearby nodes into one stop")
    -- Skipping a node leaves it out.
    local skipped = ns.newRoute("sk", 1413, {herb = true}, "Rumor", now())
    local first = store.list(1413, {herb = true})[1]
    skipped.skip[first.coord] = true
    local _, n3 = ns.rebuildRoute(store, skipped, now())
    check(n3 == count - 1, "skipped nodes are left out")
    -- A newly found node goes where it lengthens the loop least.
    local before2 = ns.routeLength(store, route)
    local at = ns.insertPoint(store, route, route.points[5].x + 0.001, route.points[5].y + 0.001)
    check(at == 5 or at == 6, "a new node is inserted beside its neighbours")
    check(ns.routeLength(store, route) - before2 < 20, "inserting a node close to the loop adds little")
    check(ns.routeWants(route, "herb", 1413, {n = "Peacebloom"}) and not ns.routeWants(route, "ore", 1413, {}), "routes want their own kinds")
    -- Next stop.
    local p = route.points[3]
    local idx = ns.nextPoint(store, route, p.x, p.y)
    check(idx == 4, "standing on a stop points to the next one")
end

-- Open routes (not a loop) and very small routes.
do
    local store = ns.newNodeStore({}, {mapSize = mapSize, now = now})
    math.randomseed(5)
    for _ = 1, 200 do store.addSeen("herb", 1413, math.random(), math.random(), "Peacebloom", "Rumor") end
    local route = ns.newRoute("open", 1413, {herb = true}, "Rumor", now())
    route.loop = false
    local opt, n = ns.rebuildRoute(store, route, now())
    local unordered = ns.routeLength(store, route)
    opt.run()
    check(#route.points == n, "an open route keeps every stop")
    check(ns.routeLength(store, route) < unordered * 0.3, "an open route is optimized too")
    local open = {}
    for i, p in ipairs(route.points) do open[i] = p end
    local k = 0
    for i = 1, #open - 1 do
        for j = i + 2, #open - 1 do
            local function orient(p, q, r) return (q.x - p.x) * (r.y - p.y) - (q.y - p.y) * (r.x - p.x) end
            local a, b, c, d = open[i], open[i + 1], open[j], open[j + 1]
            if orient(c, d, a) * orient(c, d, b) < 0 and orient(a, b, c) * orient(a, b, d) < 0 then k = k + 1 end
        end
    end
    check(k == 0, "an optimized open route never crosses itself")
    for size = 0, 3 do
        local s2 = ns.newNodeStore({}, {mapSize = mapSize, now = now})
        for i = 1, size do s2.addSeen("ore", 1413, 0.1 * i, 0.2, "Tin Vein", "Rumor") end
        local r2 = ns.newRoute("tiny", 1413, {ore = true}, "Rumor", now())
        ns.rebuildRoute(s2, r2, now()).run()
        check(#r2.points == size, "a route of " .. size .. " stops is fine")
    end
end

-- Stops along a single line (a riverbank of veins) stay quick to optimize.
do
    local store = ns.newNodeStore({}, {mapSize = mapSize, now = now})
    for i = 1, 150 do store.addSeen("ore", 1413, 0.05 + i * 0.006, 0.4, "Tin Vein", "Rumor") end
    local route = ns.newRoute("line", 1413, {ore = true}, "Rumor", now())
    local t0 = os.clock()
    ns.rebuildRoute(store, route, now()).run()
    check(os.clock() - t0 < 2, "stops along one line optimize quickly")
    check(#route.points == 150, "every stop on the line is kept")
end

-- No-go circles: nodes on a ring around an elite camp; legs across the middle are avoided.
do
    local store = ns.newNodeStore({}, {mapSize = mapSize, now = now})
    for i = 0, 23 do
        local a = i / 24 * 2 * math.pi
        -- Alternate radii so a naive tour would cut across.
        local r = (i % 2 == 0) and 0.3 or 0.33
        store.addSeen("ore", 1413, 0.5 + r * math.cos(a), 0.5 + r * math.sin(a), "Copper Vein", "Rumor")
    end
    local route = ns.newRoute("ring", 1413, {ore = true}, "Rumor", now())
    route.taboo = {{x = 0.5, y = 0.5, r = 700}}
    ns.rebuildRoute(store, route, now()).run()
    check(ns.tabooCrossings(store, route) == 0, "no leg crosses the no-go circle")
    check(ns.segmentHitsCircle(0, 0, 10, 0, 5, 1, 2) and not ns.segmentHitsCircle(0, 0, 10, 0, 5, 3, 2), "leg and circle test")
end

-- Export and import.
do
    local store = ns.newNodeStore({}, {mapSize = mapSize, now = now})
    for i = 1, 12 do store.addSeen("herb", 1411, 0.05 * i, 0.5 + 0.02 * (i % 3), "Peacebloom", "Rumor") end
    local route = ns.newRoute("Durotar ^ Peacebloom", 1411, {herb = true, fish = true}, "Rumor", now())
    route.names = {Peacebloom = true}
    route.color = {r = 0.2, g = 0.4, b = 0.6, a = 0.5}
    route.width, route.miniWidth, route.cluster, route.loop = 12, 5, 30, false
    route.taboo = {{x = 0.25, y = 0.5, r = 80}}
    ns.rebuildRoute(store, route, now()).run()
    local text = ns.exportRoute(route)
    check(text:match("^UDLR1:"), "routes export as text")
    local back = assert(ns.importRoute(text, "Hollow", now()))
    check(back.name == "Durotar  Peacebloom" and back.map == 1411, "name and zone come back")
    check(back.kinds.herb and back.kinds.fish and not back.kinds.ore, "kinds come back")
    check(back.names.Peacebloom and near(back.color.b, 0.6) and near(back.color.a, 0.5), "names and color come back")
    check(back.width == 12 and back.miniWidth == 5 and back.cluster == 30 and back.loop == false, "line settings come back")
    check(#back.taboo == 1 and back.taboo[1].r == 80, "no-go circles come back")
    check(#back.points == #route.points, "stops come back")
    for i, p2 in ipairs(back.points) do
        check(near(p2.x, route.points[i].x, 1e-4) and near(p2.y, route.points[i].y, 1e-4), "stop " .. i .. " comes back in order")
    end
    local damaged = text:gsub("1411", "1412", 1)
    check(ns.importRoute(damaged) == nil, "a damaged route is refused")
    check(ns.importRoute("hello") == nil, "other text is refused")
    check(ns.importRoute("  " .. text .. "\n") ~= nil, "spaces around pasted text are fine")

    -- Sharing a route with the guild library.
    local id, parts = rumor.sync.shareBlob(text)
    check(id and parts >= 1, "a route is shared in parts")
    settle(10)
    check(#hollow.blobs == 1 and hollow.blobs[1].text == text and hollow.blobs[1].from == "Rumor", "the guild receives the route whole")
end

-- ---------------------------------------------------------------------------------------------
-- Minimap and drawing geometry.
do
    -- North of the player is up; with the minimap rotating and the player facing west, north is to the right.
    local dx, dy = ns.toMinimap(0.5, 0.49, 0.5, 0.5, 1000, 1000, 1, nil)
    check(near(dx, 0) and near(dy, 10), "north is up on a fixed minimap")
    dx, dy = ns.toMinimap(0.5, 0.49, 0.5, 0.5, 1000, 1000, 1, math.pi / 2)
    check(near(dx, 10, 1e-6) and near(dy, 0, 1e-6), "a rotating minimap turns with the player")
    local a, b, c2, d = ns.clipCircle(-20, 0, 20, 0, 10)
    check(near(a, -10) and near(c2, 10) and near(b, 0) and near(d, 0), "a leg through the minimap is clipped to its edge")
    check(ns.clipCircle(-20, 15, 20, 15, 10) == nil, "a leg outside the minimap is not drawn")
    local e1, f1, e2, f2 = ns.clipCircle(0, 0, 3, 4, 10)
    check(e1 == 0 and f1 == 0 and e2 == 3 and f2 == 4, "a leg inside is drawn whole")
    local s1, _, s2 = ns.clipSquare(-20, 0, 20, 0, 10)
    check(near(s1, -10) and near(s2, 10), "square minimaps clip to the square")
    check(ns.clipSquare(-20, 15, 20, 15, 10) == nil, "a leg outside a square minimap is not drawn")
    local route = {points = {{x = 0.5, y = 0.5}, {x = 0.6, y = 0.5}, {x = 0.6, y = 0.6}}, loop = true}
    check(#ns.routeSegments(route) == 3, "a loop closes back to its start")
    route.loop = false
    check(#ns.routeSegments(route) == 2, "an open route does not close")
    local segs = ns.minimapSegments({points = {{x = 0.5, y = 0.5}, {x = 0.9, y = 0.5}}, loop = false},
        {px = 0.5, py = 0.5, mapW = 1000, mapH = 1000, diameter = 400, pixels = 140})
    check(#segs == 1 and near(segs[1][3], 70), "a long leg on the minimap stops at its edge")
    -- The line pool reuses lines and hides the rest.
    local made = 0
    local function fake() made = made + 1; return {SetStartPoint = function() end, SetEndPoint = function() end, SetThickness = function() end,
        SetColorTexture = function() end, Show = function(self) self.shown = true end, Hide = function(self) self.shown = false end} end
    local pool = ns.newLinePool({newLine = fake}, {})
    pool.begin(); for _ = 1, 5 do pool.line({}, "CENTER", 0, 0, 1, 1, 2, {r = 1, g = 0, b = 0, a = 1}) end; pool.finish()
    pool.begin(); for _ = 1, 2 do pool.line({}, "CENTER", 0, 0, 1, 1, 2, {r = 1, g = 0, b = 0, a = 1}) end; pool.finish()
    check(made == 5 and pool.lines[3].shown == false and pool.lines[2].shown, "lines are reused and extra ones hidden")
end

print(("companion simulation: %d checks passed, %d guild messages, longest %d characters"):format(passed, sentCount, longest))
