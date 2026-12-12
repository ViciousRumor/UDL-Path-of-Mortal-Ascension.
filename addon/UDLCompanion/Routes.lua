-- Gathering routes, after the Routes addon: a loop through a zone's nodes, drawn on the world map
-- and the minimap in the route's own color, thickness and opacity.
--
-- Building a route: choose the zone and the kinds (herbs, ore, fish, treasure), optionally only
-- some node names (only Peacebloom, say). Nearby nodes can be clustered into one stop. The order
-- is then optimized: nearest-neighbour tours, then 2-opt and or-opt moves among each stop's ten
-- nearest stops until no move shortens the loop. Optimizing runs in the foreground (all at once) or in the background
-- (a little each frame). No-go circles add a heavy cost to any leg that crosses them, so the
-- loop goes around elite camps and enemy towns. Skipped nodes are left out everywhere.
-- A node found later is added where it lengthens the loop least.
local _, ns = ...

ns.ROUTE_DEFAULTS = {
    color = {r = 0.75, g = 0.1, b = 0.1, a = 0.9},   -- the guild's blood red
    width = 4, miniWidth = 3, cluster = 0, loop = true,
}
local TABOO_COST = 100000     -- yards added to a leg that crosses a no-go circle
local STEP_OPS = 4000         -- work done per background step
local NEIGHBOURS = 10         -- nearest stops each stop considers when improving the loop

local function copyColor(c) return {r = c.r, g = c.g, b = c.b, a = c.a} end

function ns.newRoute(name, mapID, kinds, author, now)
    local k = {}
    for kind, on in pairs(kinds or {}) do if on then k[kind] = true end end
    return {
        name = ns.cleanName(name) or "Route", map = mapID, kinds = k, names = nil,
        hideDoubtful = true, seenOnly = false, cluster = ns.ROUTE_DEFAULTS.cluster,
        points = {}, color = copyColor(ns.ROUTE_DEFAULTS.color),
        width = ns.ROUTE_DEFAULTS.width, miniWidth = ns.ROUTE_DEFAULTS.miniWidth,
        show = {world = true, mini = true}, loop = true, taboo = {}, skip = {},
        author = author, created = now or 0, updated = now or 0,
    }
end

-- The nodes a route is built from.
function ns.routeNodes(store, route)
    return store.list(route.map, route.kinds, {
        hideDoubtful = route.hideDoubtful, seenOnly = route.seenOnly, names = route.names, skip = route.skip,
    })
end

-- Merge nodes closer than radius yards into one stop at their middle.
function ns.clusterPoints(store, mapID, nodes, radius)
    local points = {}
    if not radius or radius <= 0 then
        for _, n in ipairs(nodes) do points[#points + 1] = {x = n.x, y = n.y, n = 1} end
        return points
    end
    for _, node in ipairs(nodes) do
        local best, bestD
        for _, p in ipairs(points) do
            local d = store.yards(mapID, node.x, node.y, p.x, p.y)
            if d <= radius and (not bestD or d < bestD) then best, bestD = p, d end
        end
        if best then
            best.x = (best.x * best.n + node.x) / (best.n + 1)
            best.y = (best.y * best.n + node.y) / (best.n + 1)
            best.n = best.n + 1
        else
            points[#points + 1] = {x = node.x, y = node.y, n = 1}
        end
    end
    return points
end

-- Does the leg from a to b pass through a circle (center c, radius r), all in yards?
function ns.segmentHitsCircle(ax, ay, bx, by, cx, cy, r)
    local dx, dy = bx - ax, by - ay
    local len2 = dx * dx + dy * dy
    local t = 0
    if len2 > 0 then t = math.max(0, math.min(1, ((cx - ax) * dx + (cy - ay) * dy) / len2)) end
    local px, py = ax + t * dx - cx, ay + t * dy - cy
    return px * px + py * py < r * r
end

-- Length of a route's loop in yards (no-go crossings not counted).
function ns.routeLength(store, route, points)
    points = points or route.points
    local total, n = 0, #points
    if n < 2 then return 0 end
    for i = 1, n - 1 do total = total + store.yards(route.map, points[i].x, points[i].y, points[i + 1].x, points[i + 1].y) end
    if route.loop ~= false then total = total + store.yards(route.map, points[n].x, points[n].y, points[1].x, points[1].y) end
    return total
end

-- How many legs cross a no-go circle.
function ns.tabooCrossings(store, route)
    local w, h = store.size(route.map)
    local n, hits = #route.points, 0
    for i = 1, n do
        local j = i % n + 1
        if i < n or route.loop ~= false then
            local a, b = route.points[i], route.points[j]
            for _, c in ipairs(route.taboo or {}) do
                if ns.segmentHitsCircle(a.x * w, a.y * h, b.x * w, b.y * h, c.x * w, c.y * h, c.r) then hits = hits + 1; break end
            end
        end
    end
    return hits
end

-- An optimizer for a route's points. step(budget) does some work and returns true when done;
-- run() does it all. On finishing, route.points is replaced by the best order found.
function ns.newOptimizer(store, route)
    local opt = {done = false}
    local pts = route.points
    local n = #pts
    local w, h = store.size(route.map)
    local xs, ys = {}, {}
    for i = 1, n do xs[i], ys[i] = pts[i].x * w, pts[i].y * h end
    -- An open route is a loop through a stand-in stop that costs nothing to reach; cutting the
    -- loop there afterwards gives the best open path.
    local open = route.loop == false and n >= 3
    local N = open and n + 1 or n
    local DUMMY = open and N or nil
    local taboo = {}
    for _, c in ipairs(route.taboo or {}) do taboo[#taboo + 1] = {c.x * w, c.y * h, c.r} end
    local penalty = {}

    local ops = 0
    local function tick()
        ops = ops + 1
        if ops >= STEP_OPS then ops = 0; coroutine.yield() end
    end

    local function cost(a, b)
        if a == DUMMY or b == DUMMY then return 0 end
        local dx, dy = xs[a] - xs[b], ys[a] - ys[b]
        local d = math.sqrt(dx * dx + dy * dy)
        if #taboo > 0 then
            local key = a < b and (a * 65536 + b) or (b * 65536 + a)
            local p = penalty[key]
            if p == nil then
                p = 0
                for _, c in ipairs(taboo) do
                    if ns.segmentHitsCircle(xs[a], ys[a], xs[b], ys[b], c[1], c[2], c[3]) then p = TABOO_COST; break end
                end
                penalty[key] = p
            end
            d = d + p
        end
        return d
    end
    opt.cost = cost

    -- Each stop's nearest stops, found through a grid so large zones stay quick.
    local K = math.min(NEIGHBOURS, n - 1)
    local neighbours = {}
    local function buildNeighbours()
        local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
        for i = 1, n do
            minX, maxX = math.min(minX, xs[i]), math.max(maxX, xs[i])
            minY, maxY = math.min(minY, ys[i]), math.max(maxY, ys[i])
        end
        -- About one stop per cell when stops are spread out; never tiny when they lie on a line.
        local span = math.max(maxX - minX, maxY - minY, 1)
        local cell = math.max(1, span / math.sqrt(n), math.sqrt((maxX - minX) * (maxY - minY) / n))
        local grid = {}
        local function key(cx, cy) return cx * 100003 + cy end
        for i = 1, n do
            local k = key(math.floor((xs[i] - minX) / cell), math.floor((ys[i] - minY) / cell))
            grid[k] = grid[k] or {}
            table.insert(grid[k], i)
        end
        local maxRing = math.ceil(math.max(maxX - minX, maxY - minY) / cell) + 1
        for i = 1, n do
            local cx, cy = math.floor((xs[i] - minX) / cell), math.floor((ys[i] - minY) / cell)
            local found = {}
            local ring = 0
            while ring <= maxRing do
                -- Only the cells on this ring's edge.
                local function visit(gx, gy)
                    for _, j in ipairs(grid[key(gx, gy)] or {}) do
                        if j ~= i then found[#found + 1] = {j, cost(i, j)} end
                    end
                end
                if ring == 0 then visit(cx, cy) else
                    for gx = cx - ring, cx + ring do visit(gx, cy - ring); visit(gx, cy + ring) end
                    for gy = cy - ring + 1, cy + ring - 1 do visit(cx - ring, gy); visit(cx + ring, gy) end
                end
                tick()
                -- Stop once K are found and the next ring cannot hold anything closer.
                if #found >= K then
                    table.sort(found, function(a, b) return a[2] < b[2] end)
                    if found[K][2] <= ring * cell then break end
                end
                ring = ring + 1
            end
            table.sort(found, function(a, b) return a[2] < b[2] end)
            local list = {}
            for k = 1, math.min(K, #found) do list[k] = found[k][1] end
            neighbours[i] = list
        end
        if DUMMY then neighbours[DUMMY] = {} end
    end

    local t, pos = {}, {}
    local function succ(c) return t[pos[c] % N + 1] end
    local function pred(c) return t[(pos[c] - 2) % N + 1] end

    -- Reverse the stops from position i to position j, going forward around the loop. On a loop
    -- the shorter side can be reversed instead: the result is the same loop.
    local function reverse(i, j)
        local len = (j - i) % N + 1
        if len * 2 > N then i, j, len = j % N + 1, (i - 2) % N + 1, N - len end
        for _ = 1, math.floor(len / 2) do
            local a, b = t[i], t[j]
            t[i], t[j] = b, a
            pos[b], pos[a] = i, j
            i, j = i % N + 1, (j - 2) % N + 1
        end
    end

    local function tourCost()
        local total = 0
        for i = 1, N do total = total + cost(t[i], t[i % N + 1]) end
        return total
    end

    local function nearestTour(start)
        local used, tour = {[start] = true}, {start}
        for _ = 2, n do
            local last, best, bestD = tour[#tour], nil, nil
            for j = 1, n do
                if not used[j] then
                    local d = cost(last, j)
                    if not bestD or d < bestD then best, bestD = j, d end
                end
            end
            tick()
            used[best] = true
            tour[#tour + 1] = best
        end
        if DUMMY then tour[#tour + 1] = DUMMY end
        return tour
    end

    local function setTour(tour)
        t = tour
        for i, c in ipairs(t) do pos[c] = i end
    end

    -- 2-opt over neighbour lists, with a queue of stops still worth looking at.
    local function twoOpt()
        local queue, queued = {}, {}
        for i = 1, N do queue[i] = t[i]; queued[t[i]] = true end
        local head, improved = 1, false
        local function push(c) if not queued[c] then queued[c] = true; queue[#queue + 1] = c end end
        while head <= #queue do
            local a = queue[head]
            queue[head] = nil
            head = head + 1
            queued[a] = nil
            local moved = false
            for _, c in ipairs(neighbours[a] or {}) do
                tick()
                -- New leg a-c, with a's next and c's next joined.
                local b, d = succ(a), succ(c)
                if c ~= b and d ~= a then
                    local g = cost(a, b) + cost(c, d) - cost(a, c) - cost(b, d)
                    if g > 1e-7 then
                        reverse(pos[b], pos[c])
                        push(a); push(b); push(c); push(d)
                        moved = true
                        break
                    end
                end
                -- New leg a-c, with a's previous and c's previous joined.
                b, d = pred(a), pred(c)
                if c ~= b and d ~= a then
                    local g = cost(b, a) + cost(d, c) - cost(c, a) - cost(d, b)
                    if g > 1e-7 then
                        reverse(pos[a], pos[d])
                        push(a); push(b); push(c); push(d)
                        moved = true
                        break
                    end
                end
            end
            if moved then improved = true; push(a) end
        end
        return improved
    end

    -- Move runs of one to three stops next to a neighbour, either way round.
    local function orOpt()
        local improved = false
        local i = 1
        while i <= N do
            local s1 = t[i]
            local movedHere = false
            for len = 1, math.min(3, N - 3) do
                local seg, inSeg = {}, {}
                for k = 0, len - 1 do
                    local c = t[(i - 1 + k) % N + 1]
                    seg[#seg + 1] = c
                    inSeg[c] = true
                end
                local s2 = seg[len]
                local p, nx = pred(s1), succ(s2)
                local removeGain = cost(p, s1) + cost(s2, nx) - cost(p, nx)
                local bestGain, bestC, bestRev = 1e-7, nil, false
                for _, from in ipairs({s1, s2}) do
                    for _, c in ipairs(neighbours[from] or {}) do
                        tick()
                        if not inSeg[c] then
                            local d = succ(c)
                            if not inSeg[d] then
                                local base = cost(c, d)
                                local g1 = removeGain - (cost(c, s1) + cost(s2, d) - base)
                                local g2 = removeGain - (cost(c, s2) + cost(s1, d) - base)
                                if g1 > bestGain then bestGain, bestC, bestRev = g1, c, false end
                                if g2 > bestGain then bestGain, bestC, bestRev = g2, c, true end
                            end
                        end
                    end
                end
                if bestC then
                    local newT = {}
                    local k = pos[nx]
                    for _ = 1, N - len do
                        local c = t[k]
                        newT[#newT + 1] = c
                        if c == bestC then
                            if bestRev then for q = len, 1, -1 do newT[#newT + 1] = seg[q] end
                            else for q = 1, len do newT[#newT + 1] = seg[q] end end
                        end
                        k = k % N + 1
                    end
                    setTour(newT)
                    improved, movedHere = true, true
                    break
                end
            end
            if not movedHere then i = i + 1 end
        end
        return improved
    end

    local co = coroutine.create(function()
        if n < 3 then return end
        buildNeighbours()
        local tries = n <= 60 and n or (n <= 250 and 6 or 1)
        local best, bestCost
        for s = 1, tries do
            setTour(nearestTour(math.floor((s - 1) * n / tries) + 1))
            local c = tourCost()
            if not bestCost or c < bestCost then best, bestCost = t, c end
        end
        setTour(best)
        for _ = 1, 4 do
            twoOpt()
            if not orOpt() then break end
        end
        -- Start the order at the stand-in's successor, and leave the stand-in out.
        local order = {}
        local start = DUMMY and (pos[DUMMY] % N + 1) or 1
        for k = 0, N - 1 do
            local c = t[(start - 1 + k) % N + 1]
            if c ~= DUMMY then order[#order + 1] = c end
        end
        opt.tour = order
    end)

    function opt.step()
        if opt.done then return true end
        local ok, err = coroutine.resume(co)
        if not ok then error(err) end
        if coroutine.status(co) == "dead" then
            opt.done = true
            if opt.tour then
                local ordered = {}
                for i, idx in ipairs(opt.tour) do ordered[i] = pts[idx] end
                route.points = ordered
            end
        end
        return opt.done
    end

    function opt.run()
        while not opt.step() do end
        return route
    end

    return opt
end

-- Collect the route's nodes, cluster them and return an optimizer for the order.
function ns.rebuildRoute(store, route, now)
    local nodes = ns.routeNodes(store, route)
    route.points = ns.clusterPoints(store, route.map, nodes, route.cluster)
    route.updated = now or route.updated
    return ns.newOptimizer(store, route), #nodes
end

-- Add a newly found node where it lengthens the loop least. Returns the position used.
function ns.insertPoint(store, route, x, y)
    local pts = route.points
    if route.cluster and route.cluster > 0 then
        for _, p in ipairs(pts) do
            if store.yards(route.map, x, y, p.x, p.y) <= route.cluster then return nil end
        end
    end
    local n = #pts
    local point = {x = x, y = y, n = 1}
    if n < 2 then pts[n + 1] = point; return n + 1 end
    local best, bestAdd
    local last = route.loop ~= false and n or n - 1
    for i = 1, last do
        local a, b = pts[i], pts[i % n + 1]
        local add = store.yards(route.map, a.x, a.y, x, y) + store.yards(route.map, x, y, b.x, b.y)
            - store.yards(route.map, a.x, a.y, b.x, b.y)
        if not bestAdd or add < bestAdd then best, bestAdd = i, add end
    end
    table.insert(pts, best + 1, point)
    return best + 1
end

-- Does a found node belong on this route?
function ns.routeWants(route, kind, mapID, rec)
    if route.map ~= mapID or not route.kinds[kind] then return false end
    if route.names and not (rec.n and route.names[rec.n]) then return false end
    return true
end

-- The stop to head for: the nearest stop, then the one after it on the loop.
function ns.nextPoint(store, route, px, py)
    local pts = route.points
    if #pts == 0 then return nil end
    local best, bestD
    for i, p in ipairs(pts) do
        local d = store.yards(route.map, px, py, p.x, p.y)
        if not bestD or d < bestD then best, bestD = i, d end
    end
    -- Within 20 yards of a stop, aim for the next one.
    if bestD < 20 and #pts > 1 then
        local nxt = best % #pts + 1
        return nxt, store.yards(route.map, px, py, pts[nxt].x, pts[nxt].y)
    end
    return best, bestD
end

-- Export and import, for sharing a route as text. Format:
-- UDLR1:name^map^kinds^names^r,g,b,a^width,miniWidth^cluster^loop^taboo^points:checksum
local function checksum(s)
    local h = 0
    for i = 1, #s do h = (h * 31 + s:byte(i)) % 65521 end
    return ("%04x"):format(h)
end

local function sanitize(s) return (tostring(s or ""):gsub("[%^,;:|]", "")) end

function ns.exportRoute(route)
    local kinds, names, taboo, points = {}, {}, {}, {}
    for _, kind in ipairs(ns.KINDS) do if route.kinds[kind] then kinds[#kinds + 1] = ns.KIND_CODE[kind] end end
    if route.names then
        for name in pairs(route.names) do names[#names + 1] = sanitize(name) end
        table.sort(names)
    end
    for _, c in ipairs(route.taboo or {}) do
        taboo[#taboo + 1] = ("%d,%d,%d"):format(math.floor(c.x * 10000 + 0.5), math.floor(c.y * 10000 + 0.5), math.floor(c.r + 0.5))
    end
    for _, p in ipairs(route.points) do
        points[#points + 1] = ("%d,%d"):format(math.floor(p.x * 10000 + 0.5), math.floor(p.y * 10000 + 0.5))
    end
    local c = route.color
    local body = table.concat({
        sanitize(route.name), tostring(route.map), table.concat(kinds), table.concat(names, ";"),
        ("%.2f,%.2f,%.2f,%.2f"):format(c.r, c.g, c.b, c.a),
        ("%g,%g"):format(route.width, route.miniWidth or route.width),
        tostring(route.cluster or 0), route.loop == false and "0" or "1",
        table.concat(taboo, ";"), table.concat(points, ";"),
    }, "^")
    return "UDLR1:" .. body .. ":" .. checksum(body)
end

function ns.importRoute(text, author, now)
    -- Trim around the pasted text and drop line breaks a chat window may add; names keep their spaces.
    text = tostring(text or ""):gsub("[\r\n]", ""):gsub("^%s+", ""):gsub("%s+$", "")
    local body, sum = text:match("^UDLR1:(.+):(%x%x%x%x)$")
    if not body then return nil, "This is not a route from the Undead Lords Companion." end
    if checksum(body) ~= sum then return nil, "The route text is damaged; copy it again in full." end
    local f = {}
    for field in (body .. "^"):gmatch("([^%^]*)%^") do f[#f + 1] = field end
    if #f ~= 10 then return nil, "The route text is incomplete." end
    local mapID = tonumber(f[2])
    if not mapID then return nil, "The route has no zone." end
    local kinds = {}
    for code in f[3]:gmatch("%a") do if ns.CODE_KIND[code] then kinds[ns.CODE_KIND[code]] = true end end
    local route = ns.newRoute(f[1], mapID, kinds, author, now)
    if f[4] ~= "" then
        route.names = {}
        for name in f[4]:gmatch("[^;]+") do route.names[name] = true end
    end
    local r, g, b, a = f[5]:match("^([%d.]+),([%d.]+),([%d.]+),([%d.]+)$")
    if r then route.color = {r = tonumber(r), g = tonumber(g), b = tonumber(b), a = tonumber(a)} end
    local wd, mw = f[6]:match("^([%d.]+),([%d.]+)$")
    route.width, route.miniWidth = tonumber(wd) or route.width, tonumber(mw) or route.miniWidth
    route.cluster = tonumber(f[7]) or 0
    route.loop = f[8] ~= "0"
    for x, y, rad in f[9]:gmatch("(%d+),(%d+),(%d+)") do
        route.taboo[#route.taboo + 1] = {x = tonumber(x) / 10000, y = tonumber(y) / 10000, r = tonumber(rad)}
    end
    for x, y in f[10]:gmatch("(%d+),(%d+)") do
        x, y = tonumber(x) / 10000, tonumber(y) / 10000
        if x <= 1 and y <= 1 then route.points[#route.points + 1] = {x = x, y = y, n = 1} end
    end
    return route
end

-- Node names in a zone for the chosen kinds, with how many of each: list of {name, count, kind},
-- most common first. Doubtful Wowhead nodes are left out when asked.
function ns.nodeNameCounts(store, mapID, kinds, hideDoubtful)
    local counts, kindOf = {}, {}
    for _, node in ipairs(store.list(mapID, kinds, {hideDoubtful = hideDoubtful})) do
        if node.rec.n then
            counts[node.rec.n] = (counts[node.rec.n] or 0) + 1
            kindOf[node.rec.n] = node.kind
        end
    end
    local out = {}
    for name, n in pairs(counts) do out[#out + 1] = {name = name, count = n, kind = kindOf[name]} end
    table.sort(out, function(a, b) if a.count ~= b.count then return a.count > b.count end return a.name < b.name end)
    return out
end

-- The kinds a character gathers, from its professions: skill line IDs (modern client) or names.
ns.GATHER_SKILL_LINES = {[182] = "herb", [186] = "ore", [356] = "fish"}
ns.GATHER_SKILL_NAMES = {Herbalism = "herb", Mining = "ore", Fishing = "fish"}
function ns.gatherKinds(skillLines, skillNames)
    local kinds = {}
    for _, id in ipairs(skillLines or {}) do if ns.GATHER_SKILL_LINES[id] then kinds[ns.GATHER_SKILL_LINES[id]] = true end end
    for _, name in ipairs(skillNames or {}) do if ns.GATHER_SKILL_NAMES[name] then kinds[ns.GATHER_SKILL_NAMES[name]] = true end end
    return kinds
end

-- Zones with at least minNodes nodes of the kinds and no route of this character's there yet.
-- mapIDs: the zones to consider (nil: every zone with nodes). Returns a sorted list of map IDs.
function ns.zonesNeedingRoutes(store, routes, kinds, minNodes, mapIDs)
    local have = {}
    for _, r in ipairs(routes) do have[r.map] = true end
    local candidates = {}
    if mapIDs then
        for _, m in ipairs(mapIDs) do candidates[m] = true end
    else
        for kind in pairs(kinds) do
            for m in pairs(store.allZones and store.allZones(kind) or {}) do candidates[m] = true end
        end
    end
    local out = {}
    for m in pairs(candidates) do
        if not have[m] and #ns.routeNodes(store, {map = m, kinds = kinds, hideDoubtful = true, skip = {}}) >= (minNodes or 5) then
            out[#out + 1] = m
        end
    end
    table.sort(out)
    return out
end
