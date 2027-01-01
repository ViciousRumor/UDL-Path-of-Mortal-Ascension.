local _, ns = ...

-- World and leveling (0.189.0): the guild uncovers the world together, camps with company, one zone a week for each level
-- range, up to five characters that level together, and three things to do on a quiet night. Built on Pve.lua.
local low = ns.lowName
local function clean(x, n) return tostring(x or ""):gsub("[|%c]", " "):gsub("^%s+", ""):gsub("%s+$", ""):sub(1, n or 50) end

-- Chart the world -----------------------------------------------------------------------------------------------------
-- The game says which pieces of a zone's map a member has uncovered. Each piece becomes two letters made of its place and
-- size, the same for everyone, so a whole zone is a short text and two texts can be laid over each other.
local LETTERS = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"
function ns.chartPiece(t)
    local x, y, w, h = tonumber(t.offsetX), tonumber(t.offsetY), tonumber(t.textureWidth), tonumber(t.textureHeight)
    if not (x and y and w and h) then return nil end
    local n = math.floor(x * 1009 + y * 31 + w * 7 + h) % (#LETTERS * #LETTERS)
    local a, b = math.floor(n / #LETTERS) + 1, n % #LETTERS + 1
    return LETTERS:sub(a, a) .. LETTERS:sub(b, b)
end
function ns.chartText(list)   -- the game's list of uncovered pieces as text, or nil when there are none
    local out, have = {}, {}
    for _, t in ipairs(list or {}) do
        local p = type(t) == "table" and not t.isShownByMouseOver and ns.chartPiece(t)
        if p and not have[p] then have[p] = true; out[#out+1] = p end
    end
    table.sort(out)
    return #out > 0 and table.concat(out) or nil
end
local function pieces(text) return #(text or "") / 2 end
local rev = 0
-- One record for each member: every zone they have charted, and the ones they called finished.
ns.addPveRecord("udl.chart", {feature = "chartworld", heard = "ldChartHeard", take = function(db, r, ctx)
    if type(r.z) ~= "table" then return nil, "invalid record" end
    local z, done, n = {}, {}, 0
    for map, text in pairs(r.z) do
        n = n + 1
        if n > 150 or not (tostring(map):match("^%d+$") and type(text) == "string" and #text <= 240 and #text % 2 == 0 and not text:find("[^%w]")) then return nil, "invalid record" end
        z[tostring(map)] = text
    end
    local all, key = ns.pvePart(db, "charts"), low(ctx.who)
    local old = all[key]
    if old and old.at >= r.at then return key, "known" end
    for map, at in pairs(type(r.done) == "table" and r.done or {}) do
        local m = tostring(map)
        if z[m] and tonumber(at) and tonumber(at) <= ctx.now + 600 then
            done[m] = old and old.done and old.done[m] or ctx.now
        end
    end
    local fresh = {}
    for map in pairs(done) do if not (old and old.done[map]) then fresh[#fresh+1] = map end end
    all[key] = {name = ctx.who, at = r.at, z = z, done = done}
    rev = rev + 1
    return key, old and #fresh > 0 and table.concat(fresh, ",") or "new"
end})
-- Every zone the guild knows: {n = pieces, by = members, first = name, at}. Worked out once after each change.
local seen = {}
function ns.chartAll(db)
    local charts = ns.pvePart(db, "charts")
    if seen.charts == charts and seen.rev == rev then return seen.out end
    local out = {}
    for _, c in pairs(charts) do
        for map, text in pairs(c.z) do
            local z = out[map]
            if not z then z = {n = 0, by = 0, has = {}}; out[map] = z end
            z.by = z.by + 1
            for p in text:gmatch("..") do if not z.has[p] then z.has[p] = true; z.n = z.n + 1 end end
        end
    end
    -- First to finish: the earliest claim by someone who still holds every piece the guild knows there.
    for _, c in pairs(charts) do
        for map, at in pairs(c.done) do
            local z = out[map]
            if z and pieces(c.z[map]) >= z.n and (not z.at or at < z.at or at == z.at and c.name < z.first) then z.first, z.at = c.name, at end
        end
    end
    seen = {charts = charts, rev = rev, out = out}
    return out
end
function ns.chartTouch() rev = rev + 1 end
function ns.chartOf(db, name) return ns.pvePart(db, "charts")[low(name)] end
-- One zone as this member sees it: mine and all in pieces, who finished first, and whether they may call it finished.
function ns.chartZone(db, map, name)
    map = tostring(map)
    local z, c = ns.chartAll(db)[map] or {n = 0, by = 0}, ns.chartOf(db, name)
    local mine = pieces(c and c.z[map])
    return {mine = mine, all = z.n, by = z.by, first = z.first, at = z.at, done = c ~= nil and c.done[map] ~= nil,
        can = mine > 0 and mine >= z.n and not (c.done[map])}
end

-- Zone of the week --------------------------------------------------------------------------------------------------------
ns.LEVEL_RANGES = {{1, 9}, {10, 19}, {20, 29}, {30, 39}, {40, 49}, {50, 60}}
function ns.rangeOf(level)
    for i, r in ipairs(ns.LEVEL_RANGES) do if level <= r[2] then return i end end
    return #ns.LEVEL_RANGES
end
function ns.rangeText(i) return ("%d to %d"):format(ns.LEVEL_RANGES[i][1], ns.LEVEL_RANGES[i][2]) end
-- The home lands of the other side. The addon's own pick leaves them out; Inner Council may still pick one.
ns.OTHER_HOMES = {Horde = {"Elwynn Forest", "Westfall", "Redridge Mountains", "Dun Morogh", "Loch Modan", "Teldrassil", "Darkshore"},
    Alliance = {"Durotar", "Mulgore", "Tirisfal Glades", "Silverpine Forest", "The Barrens"}}
-- The zones whose levels, as the game gives them, have their middle in this range. zones: {{map, name, lo, hi}}.
function ns.zonesFor(zones, range, side)
    local out, not_here, r = {}, {}, ns.LEVEL_RANGES[range]
    for _, n in ipairs(ns.OTHER_HOMES[side or ""] or {}) do not_here[n] = true end
    for _, z in ipairs(zones or {}) do
        if z.lo and z.hi and z.lo > 0 and z.hi >= z.lo and not not_here[z.name] then
            local middle = math.floor((z.lo + z.hi) / 2)
            if middle >= r[1] and middle <= r[2] then out[#out+1] = z end
        end
    end
    table.sort(out, function(a, b) return a.map < b.map end)
    return out
end
ns.addPveRecord("udl.zone-week", {feature = "zoneweek", council = true, keep = 8 * 86400, heard = "ldZoneHeard", id = function(r) return tostring(r.range) end, take = function(db, r, ctx)
    local range, week = tonumber(r.range), tonumber(r.week)
    if not (range and ns.LEVEL_RANGES[range] and week == ns.resetWeekStart(ctx.now) and type(r.zone) == "string" and #r.zone <= 60 and tonumber(r.map)) then return nil, "invalid record" end
    local all, key = ns.pvePart(db, "zoneweek"), tostring(range)
    local old = all[key]
    if old and old.week == week and (old.at > r.at or old.at == r.at and old.by:lower() <= ctx.who:lower()) then return key, "known" end
    all[key] = {week = week, zone = clean(r.zone), map = tonumber(r.map), by = ctx.who, at = r.at}
    return key, "new"
end})
-- {name, map, by} for a range this week. by: the Inner Council member who picked it, nil when the addon did.
function ns.zoneOfWeek(db, zones, range, now, side)
    local week, x = ns.resetWeekStart(now), ns.pvePart(db, "zoneweek")[tostring(range)]
    if x and x.week == week and x.zone ~= "" then return {name = x.zone, map = x.map > 0 and x.map or nil, by = x.by} end
    local list = ns.zonesFor(zones, range, side)
    if #list == 0 then return nil end
    local z = list[(math.floor(week / 604800) + range) % #list + 1]
    return {name = z.name, map = z.map}
end
ns.ZONE_PAY = {key = "zoneweek", souls = "zoneSouls", limit = "zoneQuests", per = "day"}

-- Guild camp --------------------------------------------------------------------------------------------------------------
ns.CAMP_LAST, ns.CAMP_NEAR, ns.CAMP_BUFF_NEAR = 3600, 20, 60   -- seconds a mark stands; yards; yards while the game shows the buff
ns.CAMP_SIT, ns.CAMP_TELL, ns.CAMP_FRESH = 60, 120, 150        -- seconds together before it pays, between two words, and until one is old
ns.CAMP_BUFFS = {"Campfire Nearby"}                            -- the game's own buff beside a campfire
ns.CAMP_PAY = {key = "guildcamp", souls = "campSouls", per = "day"}
ns.addPveRecord("udl.camp", {feature = "guildcamp", keep = ns.CAMP_LAST, heard = "ldCampHeard", id = function(r) return r.out and r.of and low(r.of) ~= low(r.by) and low(r.of) or "" end, take = function(db, r, ctx)
    local all = ns.pvePart(db, "camps")
    if r.out == true then
        local key = low(r.of or ctx.who)
        if key ~= low(ctx.who) and ctx.rank ~= "Inner Council" then return nil, "only its maker or Inner Council puts a campfire out" end
        if all[key] and all[key].at <= r.at then all[key] = {out = true, at = r.at, by = ctx.who}; return key, "out" end
        return key, "known"
    end
    local x, y, map = tonumber(r.x), tonumber(r.y), tonumber(r.map)
    if not (map and x and y and x >= 0 and x <= 1 and y >= 0 and y <= 1 and type(r.zone) == "string") then return nil, "invalid record" end
    for k, c in pairs(all) do if ctx.now - c.at > ns.CAMP_LAST then all[k] = nil end end
    local key = low(ctx.who)
    if all[key] and all[key].at >= r.at then return key, "known" end
    all[key] = {name = ctx.who, map = map, x = x, y = y, zone = clean(r.zone), at = r.at}
    return key, "new"
end})
ns.addPveRecord("udl.camp-sit", {feature = "guildcamp", heard = "ldCampDraw", take = function(db, r, ctx)
    if type(r.of) ~= "string" then return nil, "invalid record" end
    ns.pvePart(db, "campsit")[low(ctx.who)] = {name = ctx.who, of = low(r.of), at = r.at}
    return low(ctx.who), "new"
end})
function ns.campsNow(db, now)   -- the marks that still stand, the newest first
    local out = {}
    for key, c in pairs(ns.pvePart(db, "camps")) do if not c.out and now - c.at < ns.CAMP_LAST then c.key = key; out[#out+1] = c end end
    table.sort(out, function(a, b) if a.at ~= b.at then return a.at > b.at end return a.name < b.name end)
    return out
end
function ns.campSitters(db, camp, now)
    local out = {}
    for _, s in pairs(ns.pvePart(db, "campsit")) do if s.of == camp.key and now - s.at < ns.CAMP_FRESH then out[#out+1] = s.name end end
    table.sort(out)
    return out
end

-- Bound five ----------------------------------------------------------------------------------------------------------------
ns.BOUND_MOST, ns.BOUND_GAP = 5, 2
ns.addPveRecord("udl.bound-ask", {feature = "boundfive", heard = "ldAskHeard", take = function(db, r, ctx)
    if not (type(r.group) == "string" and r.group ~= "" and #r.group <= 60) or ctx.own then return nil, "invalid record" end
    ns.pve(db).boundask = {name = ctx.who, group = r.group, at = r.at}
    return r.group, "new"
end})
-- Each member says for themselves whether they are in, so nobody is put in or kept in.
ns.addPveRecord("udl.bound", {feature = "boundfive", keep = 365 * 86400, heard = "ldBoundHeard", id = function() return "" end, take = function(db, r, ctx)
    if not (type(r.group) == "string" and r.group ~= "" and #r.group <= 60) then return nil, "invalid record" end
    local all, key = ns.pvePart(db, "bound"), low(ctx.who)
    if all[key] and all[key].at >= r.at then return key, "known" end
    local was = all[key]
    local since = tonumber(r.since) or r.at
    if was and was.on and was.group == r.group and r.on == true then
        since = was.since
    else
        local floor = ctx.now - 300
        if since < floor then since = math.max(floor, math.min(r.at, ctx.now)) end
        if since > ctx.now + 600 then since = ctx.now end
    end
    all[key] = {name = ctx.who, group = r.group, on = r.on == true, since = since, at = r.at}
    return key, (was and was.on or false) ~= (r.on == true) and "new" or "same"
end})
function ns.boundIn(db, group)   -- who is in, the longest first, five at most, and whoever came too late
    local out, late = {}, {}
    for _, b in pairs(ns.pvePart(db, "bound")) do if b.on and b.group == group then out[#out+1] = b end end
    table.sort(out, function(a, b) if a.since ~= b.since then return a.since < b.since end return a.name < b.name end)
    while #out > ns.BOUND_MOST do table.insert(late, 1, table.remove(out)) end
    return out, late
end
function ns.boundOf(db, name)
    local b = ns.pvePart(db, "bound")[low(name)]
    if not (b and b.on) then return nil end
    return ns.boundIn(db, b.group)
end
-- The one furthest ahead and the one furthest behind, when they are two levels apart or more. list: {{name, level}}.
function ns.boundGap(list)
    local hi, lo
    for _, b in ipairs(list) do
        if b.level then
            if not hi or b.level > hi.level then hi = b end
            if not lo or b.level < lo.level then lo = b end
        end
    end
    if hi and hi.level - lo.level >= ns.BOUND_GAP then return hi, lo, hi.level - lo.level end
end
-- Match my level: which of these characters is closest. Of two as close, the higher one can help more.
function ns.closestLevel(list, level)
    local best
    for _, c in ipairs(list) do
        if c.level then
            local far = math.abs(c.level - level)
            if not best or far < best.far or far == best.far and c.level > best.level then best = {name = c.name, level = c.level, far = far} end
        end
    end
    return best
end

-- Quiet night ---------------------------------------------------------------------------------------------------------------
ns.QUIET_UNDER = {3, 5, 8, 10, 15}
ns.QUIET_SHOWN = 3
-- Three of what can be done alone, another set each day. Each kind once; the plain ones only fill up.
function ns.quietThree(list, day)
    local main, rest, out = {}, {}, {}
    for _, x in ipairs(list) do if x.plain then rest[#rest+1] = x else main[#main+1] = x end end
    for i = 1, math.min(#main, ns.QUIET_SHOWN) do out[i] = main[(day + i - 1) % #main + 1] end
    for _, x in ipairs(rest) do if #out < ns.QUIET_SHOWN then out[#out+1] = x end end
    return out
end

-- Practice: six zones and their levels, for practice alone. In the game both come from the game itself.
ns.LAND_SAMPLE = {{map = 1411, name = "Durotar", lo = 1, hi = 10}, {map = 1421, name = "Silverpine Forest", lo = 10, hi = 20}, {map = 1424, name = "Hillsbrad Foothills", lo = 20, hi = 30},
    {map = 1417, name = "Arathi Highlands", lo = 30, hi = 40}, {map = 1446, name = "Tanaris", lo = 40, hi = 50}, {map = 1452, name = "Winterspring", lo = 55, hi = 60}}
ns.PRACTICE_CHART = {"start", "first", "finish"}
ns.PRACTICE_CAMPFIRE = {"heard", "sit", "mark"}
ns.PRACTICE_ZONE = {"week", "quest"}
ns.PRACTICE_BOUND = {"ask", "joined", "ahead"}
ns.PRACTICE_QUIET = {"few", "many"}

local HEAD = "World and leveling"
ns.addFeature({key = "chartworld", name = "Chart the world", line = "The guild uncovers every zone together. Zone trophies too: kill every rare of a zone", group = "PvE", head = HEAD})
ns.addFeature({key = "guildcamp", name = "Guild camp", line = "Mark a campfire. Sitting there with a guildmate pays a few Souls, once a day", group = "PvE", head = HEAD, trackers = {"guildcamp"}})
ns.addFeature({key = "zoneweek", name = "Zone of the week", line = "One zone for each level range each week, with a few Souls for quests done there", group = "PvE", head = HEAD, guild = true})
ns.addFeature({key = "boundfive", name = "Bound five", line = "Up to five who level together, and Match my level in the Guild Roster", group = "PvE", head = HEAD, trackers = {"boundfive"}})
ns.addFeature({key = "quietnight", name = "Quiet night", line = "When few members are online, three useful things to do alone", group = "PvE", head = HEAD})
ns.addAlert({key = "chartfirst", name = "Someone is first to finish a zone", feature = "chartworld", group = "PvE", sound = "legendary", cooldown = 0})
ns.addAlert({key = "guildcamp", name = "A guildmate marks a campfire", feature = "guildcamp", group = "PvE", sound = "rush"})
ns.addAlert({key = "zonequest", name = "Souls for a quest in the Zone of the week", feature = "zoneweek", group = "PvE", sound = "rush", cooldown = 0})
ns.addAlert({key = "boundask", name = "A guildmate asks you into their Bound five", feature = "boundfive", group = "PvE", sound = "horn", cooldown = 0})
ns.addAlert({key = "boundahead", name = "Someone in your Bound five is two levels ahead", feature = "boundfive", group = "PvE", sound = "rush", cooldown = 0})
ns.addPveSet({key = "campSouls", name = "Guild camp", line = "Souls for sitting at a campfire with a guildmate, once a day", choices = {0, 1, 2, 3, 5, 10}, default = 3, feature = "guildcamp", words = "Souls: %s"})
ns.addPveSet({key = "zoneSouls", name = "Zone of the week", line = "Souls for each quest done there", choices = {0, 1, 2, 3, 5}, default = 1, feature = "zoneweek", words = "Souls: %s"})
ns.addPveSet({key = "zoneQuests", name = "Zone of the week, each day", line = "How many quests pay on one day", choices = {1, 3, 5, 10}, default = 5, feature = "zoneweek", words = "Quests: %s"})
