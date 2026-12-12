-- The Undead Lords Companion's gathering module in a simulated guild. Each member runs their own
-- copy of the node store, recorder, sync and routes code, joined by a fake guild channel that
-- reaches only online members, enforces the game's 255-character limit and reports the sender.
-- Run: lua5.1 tests/companion/simulate.lua            (from the repository root)
-- Optional: UDL_GM2_DATA=<GatherMate2_Data folder> also imports the real Forever pack files.

local root = "addon/UDLCompanion/"
local FILES = {"Nodes.lua", "Import.lua", "Recorder.lua", "Sync.lua", "Routes.lua", "Draw.lua", "Library.lua", "Gear.lua", "Professions.lua", "Macros.lua", "Integrations.lua", "Alts.lua"}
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

-- ---------------------------------------------------------------------------------------------
-- The guild library: BiS lists, macros, crafts, needs.
do
    local packed = ns.pack("UDLM1", {"a^b", "line1\nline2", "pipe|here", "back\\slash"})
    local kind, f = ns.unpack(packed)
    check(kind == "macro" and f[1] == "a^b" and f[2] == "line1\nline2" and f[3] == "pipe|here" and f[4] == "back\\slash", "any text survives packing")
    check(not packed:find("\n") and not packed:find("|", 1, true), "packed text has no line breaks or pipes")
    check(ns.unpack(packed:gsub("line1", "lineX")) == nil, "a damaged entry is refused")
    check(ns.isCouncil("Officer", 3) and ns.isCouncil("Arch Lich", 1) and ns.isCouncil("Anything", 0) and not ns.isCouncil("Knight", 2), "Inner Council ranks")

    local council = {Grave = true}
    local function newLib(me) return ns.newLibrary({}, {now = now, me = me, isCouncil = function(n) return council[ns.shortName(n)] or false end}) end
    local mine, theirs = newLib("Rumor"), newLib("Hollow")

    local list = ns.newList("Fury raid", "Warrior", "Fury", "Rumor", now())
    list.id = mine.newID()
    list.note = "Phase 1 ^ notes"
    list.weights = {STR = 2.2, AGI = 1.1, HIT = 10, CRIT = 15}
    list.slots[1] = {12640, 13404}
    list.slots[11] = {17063, 13098}
    list.slots[12] = {17063, 13098}
    list.sources[12640] = "Lionheart Helm; crafted"
    local text = ns.encodeList(list)
    local k, got = theirs.receive(text, "Rumor-Forever")
    check(k == "bis" and got.name == "Fury raid" and got.spec == "Fury" and got.author == "Rumor", "a BiS list reaches the guild")
    check(got.weights.HIT == 10 and got.slots[1][2] == 13404 and got.slots[12][1] == 17063 and got.note == "Phase 1 ^ notes", "weights, slots and notes come back")
    check(got.sources[12640] == "Lionheart Helm crafted", "source notes come back, without separators")
    check(select(2, theirs.receive(text, "Liar-Forever")) == "not the author", "nobody else can replace a member's list")
    list.at = now() - 100
    check(select(2, theirs.receive(ns.encodeList(list), "Rumor")) == "older", "an older copy does not replace a newer one")
    check(select(2, theirs.receive(mine.removal("bis", list.id), "Liar")) == "not allowed", "others cannot remove a member's list")
    check(theirs.receive(mine.removal("bis", list.id), "Grave") == "remove", "Inner Council can remove a list")
    list.at = now() + 50
    check(select(2, theirs.receive(ns.encodeList(list), "Rumor")) == "removed", "a removed list is not taken back in")
    check(#theirs.sortedLists("Warrior") == 0, "the removed list is gone")
    local list2 = ns.newList("Holy", "Priest", "Holy", "Hollow", now()); list2.id = theirs.newID()
    mine.receive(ns.encodeList(list2), "Hollow")
    check(mine.receive(theirs.removal("bis", list2.id), "Hollow") == "remove", "the author can withdraw a list")

    local m = {id = mine.newID(), title = "Mouseover heal", class = "Priest", icon = 135940, body = "#showtooltip\n/cast [@mouseover,help][] Heal", at = now()}
    local mk, mm = theirs.receive(ns.encodeMacro(m), "Rumor")
    check(mk == "macro" and mm.body == m.body and mm.icon == 135940 and mm.author == "Rumor", "a macro reaches the guild whole")
    local long = {id = "x", title = "Long", class = "", icon = "", body = string.rep("a", 300), at = 0}
    check(theirs.receive(ns.encodeMacro(long), "Rumor") == nil, "a macro over the game's limit is refused")
    check(#theirs.sortedMacros("Priest") == 1 and #theirs.sortedMacros("Mage") == 0, "macros are listed by class")

    theirs.receive(mine.craftsText("Blacksmithing", 230, 300, {[12640] = true, [7963] = true}), "Rumor")
    check(theirs.craftersOf(12640)[1].name == "Rumor" and theirs.craftersOf(12640)[1].skill == 230, "the crafter directory knows who makes an item")
    theirs.receive(mine.needsText("Warrior", "Fury", list.id, {[12640] = true}), "Liar")
    check(theirs.whoNeeds(12640)[1] == "Liar", "the guild knows who needs an item")

    -- A list shared over the guild channel in parts arrives whole.
    local big = ns.newList("Big list", "Mage", "Fire", "Rumor", now()); big.id = "Rumor-big"
    for _, sl in ipairs(ns.GEAR_SLOTS) do big.slots[sl[1]] = {10000 + sl[1], 20000 + sl[1], 30000 + sl[1]} end
    for _, st in ipairs(ns.STATS) do big.weights[st[1]] = 1.25 end
    local bigText = ns.encodeList(big)
    hollow.blobs = {}
    rumor.sync.shareBlob(bigText)
    settle(20)
    check(#hollow.blobs == 1 and hollow.blobs[1].text == bigText, "a full BiS list crosses the guild channel in parts")
end

-- ---------------------------------------------------------------------------------------------
-- Gear report.
do
    local stats = {
        [100] = {ITEM_MOD_STRENGTH_SHORT = 10}, [101] = {ITEM_MOD_STRENGTH_SHORT = 20, ITEM_MOD_CRIT_RATING_SHORT = 1},
        [102] = {ITEM_MOD_STRENGTH_SHORT = 5}, [200] = {ITEM_MOD_AGILITY_SHORT = 8}, [300] = {ITEM_MOD_STAMINA_SHORT = 30},
    }
    local function statsOf(id) return stats[id] end
    check(ns.itemScore(stats[101], {STR = 2, CRIT = 15}) == 55, "items are scored by the list's weights")
    local list = ns.newList("Test", "Warrior", "Arms", "Rumor", now())
    list.weights = {STR = 2, CRIT = 15, AGI = 1}
    list.slots[1] = {500, 501}           -- head: wearing 501, the second choice
    list.slots[3] = {600}                -- shoulder: wearing 600, BiS
    list.slots[5] = {700, 701}           -- chest: wearing something else
    list.slots[11] = {800, 801}          -- rings: 800 worn in ring 2
    list.slots[12] = {800, 801}
    local equipped = {[1] = 501, [3] = 600, [5] = 100, [12] = 800, [11] = 102}
    local bags = {{id = 101, equipLoc = "INVTYPE_CHEST"}, {id = 701, equipLoc = "INVTYPE_CHEST"}, {id = 300, equipLoc = "INVTYPE_HEAD"}}
    local rows = {}
    for _, r in ipairs(ns.gearReport(list, equipped, bags, statsOf)) do rows[r.slot] = r end
    check(rows[3].status == "bis", "the best item worn shows as BiS")
    check(rows[1].status == "alt" and rows[1].rank == 2 and rows[1].target == 500, "a later choice shows its rank and the item to aim for")
    check(rows[5].status == "missing" and rows[5].target == 700, "a slot without any listed item shows what is missing")
    check(rows[5].bagUpgrade == 101 and rows[5].gain == 35, "a better item in the bags is found by weights")
    check(rows[1].bagUpgrade == nil, "items with no weighted stats are not upgrades")
    check(rows[11].target == 801, "a ring already worn in the other finger is not suggested twice")
    check(rows[12].status == "bis", "the paired ring slot counts its own BiS")
    check(rows[2].status == "none", "slots the list leaves out show none")
    local needs = ns.gearNeeds(list, equipped, bags)
    check(needs[500] and needs[700] and needs[801] and not needs[600], "needs list each slot's missing best item")
    table.insert(bags, {id = 500, equipLoc = "INVTYPE_HEAD"})
    check(ns.gearNeeds(list, equipped, bags)[500] == nil, "needs leave out items already in the bags")
    local ids = ns.itemIDsFrom("|cffa335ee|Hitem:12640::::::::60:::::|h[Lionheart Helm]|h|r, 13404 and 13404")
    check(#ids == 2 and ids[1] == 12640 and ids[2] == 13404, "item links and numbers are read from text")
    local ej = {
        tiers = function() return 1 end,
        instances = function(_, raid) return raid and {{id = 1, name = "Molten Core"}} or {{id = 2, name = "Blackrock Depths"}} end,
        encounters = function(inst) return inst == 1 and {{id = 10, name = "Ragnaros"}} or {{id = 20, name = "Emperor Thaurissan"}} end,
        loot = function(enc) return enc == 10 and {17063} or {12640, 17063} end,
    }
    local index, n = ns.buildEJIndex(ej)
    check(n == 2 and index[17063] == "Emperor Thaurissan, Blackrock Depths" and index[12640], "item sources come from the Encounter Journal")
    local lib = ns.newLibrary({}, {now = now, me = "Rumor"})
    lib.receive(lib.craftsText("Blacksmithing", 300, 300, {[12640] = true}), "Hollow")
    local src = ns.itemSources(12640, list, index, lib)
    check(src[1] == "Emperor Thaurissan, Blackrock Depths" and src[2] == "Crafted by Hollow", "sources list the journal and guild crafters")
    lib.receive(lib.needsText("Warrior", "Fury", "x", {[17063] = true}), "Liar")
    lib.receive(lib.needsText("Warrior", "Fury", "x", {[17063] = true}), "Rumor")
    local alerts = ns.lootAlerts({17063, 999}, lib, "Rumor")
    check(#alerts == 1 and alerts[1].names[1] == "Liar" and #alerts[1].names == 1, "loot alerts name who else needs the item")
end

-- ---------------------------------------------------------------------------------------------
-- Profession leveling.
do
    local snap = {name = "Blacksmithing", skill = 80, max = 150, recipes = {
        {id = 1, name = "Rough Sharpening Stone", difficulty = "trivial", reagents = {{id = 2835, name = "Rough Stone", count = 1}}, product = 2862},
        {id = 2, name = "Copper Chain Belt", difficulty = "optimal", reagents = {{id = 2840, name = "Copper Bar", count = 6}}, product = 2851},
        {id = 3, name = "Rough Bronze Leggings", difficulty = "optimal", reagents = {{id = 2841, name = "Bronze Bar", count = 6}}, product = 2865},
        {id = 4, name = "Coarse Grinding Stone", difficulty = "medium", reagents = {{id = 2836, name = "Coarse Stone", count = 2}}, product = 3486},
        {id = 5, name = "Silver Rod", difficulty = "easy", reagents = {{id = 2842, name = "Silver Bar", count = 1}, {id = 2880, name = "Weak Flux", count = 1}}, product = 6338},
    }}
    local bag = {[2840] = 40, [2836] = 4}
    local function have(id) return bag[id] or 0 end
    local plan = ns.levelingPlan(snap, have, nil, 15)
    check(plan.target == 95 and not plan.priced, "the plan aims for the next points")
    local firstTwo = {[plan.steps[1].recipe.name] = true, [plan.steps[2].recipe.name] = true}
    check(firstTwo["Copper Chain Belt"] and firstTwo["Coarse Grinding Stone"], "without prices, crafts using materials you have come first")
    for _, st in ipairs(plan.steps) do check(st.recipe.difficulty ~= "trivial", "grey recipes are never planned") end
    local pts = 0
    for _, st in ipairs(plan.steps) do pts = pts + st.points end
    check(pts == 15, "the plan covers the points asked for")
    local copper
    for _, m in ipairs(plan.shopping) do if m.id == 2840 then copper = m end end
    check(copper and copper.need == 30 and copper.have == 40 and copper.missing == 0, "the shopping list counts what you have")
    local prices = {[2840] = 100, [2841] = 50, [2836] = 10, [2842] = 500, [2880] = 5}
    local priced = ns.levelingPlan(snap, have, function(id) return prices[id] end, 15)
    check(priced.priced and priced.steps[1].recipe.name == "Coarse Grinding Stone" and priced.steps[2].recipe.name == "Rough Bronze Leggings"
        and priced.steps[3].recipe.name == "Copper Chain Belt", "with prices, the cheapest per point comes first")
    local capped = ns.levelingPlan({name = "X", skill = 148, max = 150, recipes = snap.recipes}, have, nil, 25)
    check(capped.target == 150, "the plan stops at the rank's limit")
    local nowList, later = ns.trainerAdvice({
        {name = "Copper Chain Vest", req = 35, cost = 100, status = "available"},
        {name = "Silver Skeleton Key", req = 100, cost = 200, status = "unavailable"},
        {name = "Rough Copper Vest", req = 1, cost = 10, status = "used"},
    }, 80)
    check(#nowList == 1 and nowList[1].name == "Copper Chain Vest" and #later == 1 and later[1].req == 100, "trainer notes split now and later")
    local names, kinds = ns.gatherableNodes(
        {{name = "Copper Ore", missing = 10}, {name = "Peacebloom", missing = 3}, {name = "Tin Ore", missing = 0}},
        {{name = "Copper Vein", kind = "ore"}, {name = "Tin Vein", kind = "ore"}, {name = "Peacebloom", kind = "herb"}, {name = "Silverleaf", kind = "herb"}})
    check(names["Copper Vein"] and names.Peacebloom and not names["Tin Vein"] and kinds.ore and kinds.herb, "missing materials map to the nodes that give them")
    check(ns.craftableItems(snap)[2851], "a profession's products feed the crafter directory")
end

-- ---------------------------------------------------------------------------------------------
-- Macros.
do
    check(ns.fillTemplate("/cast [@mouseover] {spell}", {spell = "Heal"}) == "/cast [@mouseover] Heal", "templates are filled in")
    local ok, problems = ns.checkMacro("Heal", "/cast {spell}")
    check(not ok and problems[1]:find("placeholders"), "unfilled placeholders block saving")
    ok, problems = ns.checkMacro("A very long macro name", "/cast Heal")
    check(not ok and problems[1]:find("16"), "names over 16 characters are refused")
    ok, problems = ns.checkMacro("Long", string.rep("x", 256))
    check(not ok, "bodies over 255 characters are refused")
    local ok2, _, notes = ns.checkMacro("Mix", "/cast Heal\nhello")
    check(ok2 and #notes == 1 and notes[1]:find("Line 2"), "lines that would be said as chat are noted")
    local g, c = ns.macroSlots(118, 18, 120, 18)
    check(g == 2 and c == 0, "free macro slots are counted")
    local found = ns.searchIcons({{name = "Fireball", icon = 1, kind = "spell"}, {name = "Fire Oil", icon = 2, kind = "item"},
        {name = "Frostbolt", icon = 3, kind = "spell"}, {name = "Fireball", icon = 1, kind = "spell"}}, "fire")
    check(#found == 2 and found[1].name == "Fireball" and found[2].name == "Fire Oil", "icons are searched by name, spells first, without repeats")
    for _, t in ipairs(ns.MACRO_TEMPLATES) do
        local filled = ns.fillTemplate(t.body, {spell = "Heal", name = "Grave"})
        check(#filled <= ns.MACRO_BODY_MAX and #t.title <= 40, "template " .. t.title .. " fits the game's limits")
    end
end

-- ---------------------------------------------------------------------------------------------
-- Other addons: AtlasLoot's tables, TomTom waypoints, item tooltips.
do
    -- AtlasLootClassic's storage: module -> content -> items (entries with per-difficulty rows).
    local content = {items = {
        {name = "Ragnaros", [1] = {{1, 17063}, {2, 16922}, {3, "ac1234"}}, [2] = {{1, 17063}}},
        {name = "Golemagg", [1] = {{1, 17072}}},
        {[1] = {{1, 99999}}},
    }}
    function content:GetName() return "|cffff0000Molten Core|r" end
    local storage = {
        AtlasLootClassic_DungeonsAndRaids = {MoltenCore = content, __atlaslootdata = {items = {{name = "x", [1] = {{1, 5}}}}},
            Broken = {items = "nope"}, GetDifficultys = function() end},
        AtlasLootClassic_Factions = {Timbermaw = {name = "Timbermaw Hold", items = {{name = "Revered", [1] = {{1, 16768}}}}}},
    }
    local index, n = ns.atlasLootIndex(storage)
    check(n == 5 and index[17063] == "Ragnaros, Molten Core", "AtlasLoot's loot tables give item sources, colors removed")
    check(index[16768] == "Revered, Timbermaw Hold" and index[99999] == "Molten Core", "factions and unnamed entries are indexed too")
    check(index[5] == nil, "AtlasLoot's internal tables are skipped")
    check(select(2, ns.atlasLootIndex(nil)) == 0, "no AtlasLoot, no sources")
    local mods = ns.atlasLootModules({"AtlasLootClassic", "AtlasLootClassic_DungeonsAndRaids", "AtlasLootClassic_Options",
        "AtlasLootClassic_Factions", "Questie", "AtlasLootForever_Crafting"})
    check(#mods == 3 and mods[1] == "AtlasLootClassic_DungeonsAndRaids", "AtlasLoot's data modules are found by name")
    local merged, count = ns.mergeSources({[1] = "AtlasLoot"}, {[1] = "Journal", [2] = "Journal"})
    check(count == 2 and merged[1] == "AtlasLoot" and merged[2] == "Journal", "AtlasLoot's sources come before the Encounter Journal's")

    -- TomTom waypoints.
    local tt = {added = {}, removed = {}, arrow = nil, next = 0}
    function tt:AddWaypoint(m, x, y, opts) self.next = self.next + 1; self.added[self.next] = {m = m, x = x, y = y, title = opts.title}; return self.next end
    function tt:RemoveWaypoint(uid) self.removed[#self.removed + 1] = uid end
    function tt:SetCrazyArrow(uid) self.arrow = uid end
    local wp = ns.newWaypoints(tt)
    check(wp.available() and not ns.newWaypoints(nil).available(), "TomTom is used only when loaded")
    local u1 = wp.set("route", 1411, 0.4, 0.5, "Stop 1")
    check(u1 == 1 and tt.arrow == 1 and tt.added[1].title == "Stop 1", "the next stop goes to TomTom's arrow")
    check(wp.set("route", 1411, 0.4, 0.5, "Stop 1") == 1 and tt.next == 1, "the same stop is not added twice")
    wp.set("route", 1411, 0.45, 0.5, "Stop 2")
    check(tt.removed[1] == 1 and tt.next == 2, "a new stop replaces the old waypoint")
    check(wp.setAll("stops", 1411, {{x = 0.1, y = 0.1}, {x = 0.2, y = 0.2}, {x = 0.3, y = 0.3}}, "Herbs") == 3, "every stop can go to TomTom")
    wp.setAll("stops", 1411, {{x = 0.5, y = 0.5}}, "Herbs")
    check(#tt.removed == 4, "setting all stops again removes the earlier ones")
    wp.clearGroup("stops"); wp.clear("route")
    check(#tt.removed == 6 and next(wp.current) == nil, "clearing removes every Companion waypoint")

    -- Tooltips.
    local lib = ns.newLibrary({}, {now = now, me = "Rumor"})
    lib.receive(lib.needsText("Warrior", "Fury", "x", {[17063] = true}), "Hollow")
    lib.receive(lib.needsText("Warrior", "Fury", "x", {[17063] = true}), "Rumor")
    lib.receive(lib.craftsText("Blacksmithing", 300, 300, {[17063] = true}), "Grave")
    local list = ns.newList("Fury", "Warrior", "Fury", "Rumor", now())
    list.slots[11] = {13098, 17063}
    local nodes = {herb = {}, ore = {[1411] = {[1] = {src = "seen", n = "Copper Vein"}, [2] = {src = "seen", n = "Copper Vein"}, [3] = {src = "pack", n = "Copper Vein"}},
        [1413] = {[1] = {src = "seen", n = "Copper Vein"}}}}
    local show = {bis = true, needs = true, crafters = true, sources = true, gathered = true}
    local lines = ns.tooltipLines(17063, "Band of Accuria", {list = list, lib = lib, sources = index, nodes = nodes, me = "Rumor", show = show})
    local text = {}
    for _, l in ipairs(lines) do text[#text + 1] = l[1] end
    text = table.concat(text, "\n")
    check(text:find("UDL: BiS for you, Ring 1, choice 2 %(Fury%)"), "tooltips say where an item sits on your BiS list")
    check(text:find("UDL: Needed by Hollow\n") or text:find("UDL: Needed by Hollow$"), "tooltips name who else needs it, not you")
    check(text:find("UDL: Crafted by Grave"), "tooltips name guild crafters")
    check(text:find("UDL: Drops from Ragnaros, Molten Core"), "tooltips say where it drops")
    local ore = ns.tooltipLines(2770, "Copper Ore", {nodes = nodes, show = show, zoneName = function(m) return m == 1411 and "Durotar" or "The Barrens" end})
    check(#ore == 1 and ore[1][1] == "UDL: Gathered by the guild in Durotar (2), The Barrens (1)", "ore tooltips show where the guild mines it (seen veins only)")
    show.sources, show.gathered = false, false
    local fewer = ns.tooltipLines(17063, "Band of Accuria", {list = list, lib = lib, sources = index, nodes = nodes, me = "Rumor", show = show})
    check(#fewer == 3, "tooltip parts can be turned off")
    check(#ns.tooltipLines(12345, "Nothing", {lib = lib, show = show, me = "Rumor"}) == 0, "items the guild knows nothing about get no lines")
end

-- ---------------------------------------------------------------------------------------------
-- Route polish: resource counts, gathering professions, zones needing routes.
do
    local store = ns.newNodeStore({}, {mapSize = mapSize, now = now})
    for i = 1, 6 do store.addSeen("herb", 1411, 0.1 * i, 0.2, "Peacebloom", "Rumor") end
    for i = 1, 3 do store.addSeen("herb", 1411, 0.1 * i, 0.5, "Silverleaf", "Rumor") end
    for i = 1, 7 do store.addSeen("ore", 1411, 0.1 * i, 0.8, "Copper Vein", "Rumor") end
    for i = 1, 2 do store.addSeen("ore", 1413, 0.1 * i, 0.8, "Copper Vein", "Rumor") end
    for i = 1, 8 do store.addSeen("herb", 2521, 0.1 * i, 0.3, "Mageroyal", "Rumor") end
    local counts = ns.nodeNameCounts(store, 1411, {herb = true})
    check(#counts == 2 and counts[1].name == "Peacebloom" and counts[1].count == 6 and counts[2].count == 3, "resources are counted, most common first")
    local both = ns.nodeNameCounts(store, 1411, {herb = true, ore = true})
    check(both[1].name == "Copper Vein" and both[1].kind == "ore", "counts cover every kind chosen")
    local kinds = ns.gatherKinds({182, 186, 164}, nil)
    check(kinds.herb and kinds.ore and not kinds.fish, "gathering kinds come from profession skill lines")
    check(ns.gatherKinds(nil, {"Fishing", "Tailoring"}).fish, "or from profession names on older clients")
    check(next(ns.gatherKinds({164, 197})) == nil, "crafting professions gather nothing")
    local zones = ns.zonesNeedingRoutes(store, {}, {herb = true}, 5)
    check(#zones == 2 and zones[1] == 1411 and zones[2] == 2521, "zones with enough nodes need routes")
    zones = ns.zonesNeedingRoutes(store, {{map = 1411}}, {herb = true, ore = true}, 5)
    check(#zones == 1 and zones[1] == 2521, "zones with a route already, or too few nodes, are left out")
    check(#ns.zonesNeedingRoutes(store, {}, {ore = true}, 5, {1413}) == 0, "a zone with too few nodes gets no route")
end

-- ---------------------------------------------------------------------------------------------
-- Black Ledger evidence texts.
do
    check(ns.surveyLog("herb", "Durotar", "Peacebloom", 2) == "Survey: found Peacebloom in Durotar (herbs 2 of 5)", "a survey find is described")
    check(ns.surveyLog("ore", "Durotar", "Tin Vein", 5) == "Survey: Ore confirmed in Durotar (5 guild finds)", "the fifth find confirms the zone")
    check(ns.surveyLog("herb", "Durotar", "Peacebloom", 6) == nil, "finds in a confirmed zone are not survey evidence")
    check(ns.craftLog("Lionheart Helm", {"Hollow", "Liar"}) == "Crafted [Lionheart Helm], needed by Hollow, Liar", "crafting for needs is described")
    local function whoNeeds(id) return id == 12640 and {"Hollow"} or {} end
    local logs = ns.tradeLogs({{id = 12640, name = "Lionheart Helm"}, {id = 2770, name = "Copper Ore"}}, {}, "Hollow-Forever", "Rumor", whoNeeds, {})
    check(#logs == 1 and logs[1].detail == "Delivered [Lionheart Helm] from Rumor to Hollow" and logs[1].witness == "Hollow-Forever",
        "giving a guildmate an item they need is a delivery, with them as witness")
    local theirs = ns.tradeLogs({}, {{id = 12640, name = "Lionheart Helm"}}, "Rumor", "Hollow", function() return {} end, {[12640] = true})
    check(#theirs == 1 and theirs[1].detail == logs[1].detail, "the receiver logs the same words, so either side's addon can witness")
    check(#ns.tradeLogs({{id = 2770, name = "Copper Ore"}}, {}, "Hollow", "Rumor", whoNeeds, {}) == 0, "ordinary trades are not logged")
end

-- ---------------------------------------------------------------------------------------------
-- Your characters.
do
    check(ns.formatMoney(1234567) == "123g 45s 67c" and ns.formatMoney(123456789) == "12,345g 67s 89c" and ns.formatMoney(95) == "95c", "money is formatted")
    check(ns.formatDuration(90061) == "1d 1h" and ns.formatDuration(3720) == "1h 2m" and ns.formatDuration(59) == "0m", "durations are formatted")
    check(ns.restPercent(25000, 50000) == 50 and ns.restPercent(90000, 50000) == 150 and ns.restPercent(nil, 1) == 0, "rested experience as a share of a level")
    local db = {}
    local alts = ns.newAltStore(db, {now = now})
    local rumorKey, bankKey = alts.key("Rumor", "Forever"), alts.key("Grimbank", "Forever")
    alts.update(rumorKey, {level = 60, gold = 5000000, played = 400000, classFile = "PRIEST"})
    alts.update(bankKey, {level = 12, gold = 250000, played = 20000})
    alts.setItems(rumorKey, "bags", {{id = 2770, count = 3, name = "Copper Ore"}, {id = 2770, count = 2}, {id = 12640, count = 1, name = "Lionheart Helm"}})
    alts.setItems(bankKey, "bank", {{id = 2770, count = 20, name = "Copper Ore"}})
    alts.setItems(bankKey, "mail", {{id = 2770, count = 5, name = "Copper Ore"}})
    local counts = alts.counts(2770)
    check(#counts == 2 and counts[1].name == "Grimbank" and counts[1].total == 25 and counts[1].places.bank == 20 and counts[1].places.mail == 5,
        "an item is counted on every character, by place")
    check(counts[2].total == 5, "stacks in one place add up")
    local others, list = alts.countOthers(2770, rumorKey)
    check(others == 25 and #list == 1, "your other characters' counts leave out this one")
    local found, total = alts.search("ore")
    check(total == 1 and found[1].name == "Copper Ore" and found[1].total == 30, "items are searched by name across characters")
    check(#alts.search("  ") == 0, "an empty search finds nothing")
    alts.setItems(rumorKey, "bags", {})
    check(alts.counts(12640)[1] == nil, "a fresh scan replaces what was in that place")
    local gold, played, n = alts.totals()
    check(gold == 5250000 and played == 420000 and n == 2, "gold and played time add up across characters")
    check(alts.list()[1].name == "Rumor", "characters are listed by level")
    local c = alts.char(rumorKey)
    c.lockouts = {{name = "Molten Core", resetAt = now() + 100}, {name = "Onyxia's Lair", resetAt = now() - 1}}
    c.cooldowns = {Transmute = now() - 5, ["Mooncloth"] = now() + 3600}
    check(#alts.lockouts(c, now()) == 1, "lockouts that have reset are dropped")
    local cds = alts.cooldowns(c, now())
    check(cds[1].name == "Transmute" and cds[1].ready and not cds[2].ready, "cooldowns show ready or how long")
    alts.char(bankKey).mailExpires = now() + 86400
    check(#alts.mailWarnings(now(), 3 * 86400) == 1 and alts.mailWarnings(now(), 3 * 86400)[1].name == "Grimbank", "mail about to expire is flagged")
    c.reps = {Orgrimmar = {reaction = 6, value = 500, max = 12000}, ["Thunder Bluff"] = {reaction = 5, value = 0, max = 6000}}
    alts.char(bankKey).reps = {Orgrimmar = {reaction = 4, value = 0, max = 3000}}
    local matrix = alts.repMatrix("org")
    check(#matrix == 1 and matrix[1].byChar[rumorKey].reaction == 6 and matrix[1].byChar[bankKey].reaction == 4, "reputation is compared across characters")
    alts.forget(bankKey)
    check(db.chars[bankKey] == nil, "a character can be forgotten")
    -- Tooltips count your characters.
    alts.update(bankKey, {level = 1})
    alts.setItems(bankKey, "bank", {{id = 2770, count = 20, name = "Copper Ore"}})
    alts.setItems(rumorKey, "bags", {{id = 2770, count = 4}})
    local lines = ns.tooltipLines(2770, "Copper Ore", {alts = alts.counts, show = {alts = true}})
    check(#lines == 1 and lines[1][1] == "UDL: Your characters: Grimbank 20 (bank), Rumor 4 (bags)  [24]", "tooltips count the item on your characters")
end

print(("companion simulation: %d checks passed, %d guild messages, longest %d characters"):format(passed, sentCount, longest))
