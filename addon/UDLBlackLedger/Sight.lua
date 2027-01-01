local _, ns = ...

-- Guild sightings (0.175.0): every enemy player a member saw in the open world, for 30 minutes. A record of its own, db.sights.
-- Nothing here touches Myrkul's Omens, The Hunted, Souls, gank marks or War Oaths.
ns.SIGHT_KEEP = 1800                    -- an entry leaves after 30 minutes
ns.SIGHT_SKIP = 60                      -- an enemy reported in the last minute is not reported again
ns.SIGHT_FRESH = 150                    -- and one seen longer ago than this is not news any more
ns.SIGHT_STILL = 240                    -- one who has not moved is reported again after this long
ns.SIGHT_MOVED = 0.04                   -- how far across the map counts as moved
ns.SIGHT_CROWD = 5                      -- more members than this reporting in 5 minutes is a crowd
ns.SIGHT_BATCH = 10                     -- names in one message
ns.SIGHT_EVERY = 45                     -- the shortest wait between two messages of one member
ns.SIGHT_MAX = 200                      -- entries kept
ns.SIGHT_ROWS = 40                      -- entries the screen shows
ns.SIGHT_CLASSES = {"WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID", "DEATHKNIGHT", "MONK", "DEMONHUNTER", "EVOKER"}
local CLASS_AT = {}
for i, c in ipairs(ns.SIGHT_CLASSES) do CLASS_AT[c] = i end
local function low(s) return ns.shortName(tostring(s or "")):lower() end

function ns.sights(db)
    db.sights = type(db.sights) == "table" and db.sights or {}
    return db.sights
end
function ns.sightsPrune(db, now)
    local s, n = ns.sights(db), 0
    for k, e in pairs(s) do
        if type(e) ~= "table" or not tonumber(e.at) or now - e.at >= ns.SIGHT_KEEP or e.at > now + 300 then s[k] = nil else n = n + 1 end
    end
    if n > ns.SIGHT_MAX then
        local order = {}
        for k, e in pairs(s) do order[#order+1] = {k, e.at} end
        table.sort(order, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] < b[1] end)
        for i = ns.SIGHT_MAX + 1, #order do s[order[i][1]] = nil end
    end
    return s
end

-- An enemy in my sight. spot: {zone, mapID, x, y}, where I stand. The entry is mine and newest.
function ns.sightMine(db, me, enemy, spot, now)
    local key = low(enemy.name)
    if key == "" or not (spot and spot.mapID) then return nil end
    local s = ns.sights(db)
    local e = s[key] or {}
    s[key] = e
    e.name, e.by, e.at = ns.shortName(enemy.name), me, now
    e.level, e.class, e.guild = tonumber(enemy.level) or e.level, enemy.classFile or enemy.class or e.class, enemy.guild and enemy.guild ~= "" and enemy.guild or e.guild
    e.zone, e.mapID, e.x, e.y, e.mine = spot.zone, spot.mapID, spot.x, spot.y, true
    local n = 0
    for _ in pairs(s) do n = n + 1 end
    if n > ns.SIGHT_MAX then ns.sightsPrune(db, now) end
    return e
end
-- Whether the guild still has to hear of it: not reported in the last minute, and moved or a while ago since.
-- In a crowd (many members reporting at one time) moving about is not news: only a new zone or the longer wait is.
function ns.sightOwed(e, now, crowd)
    if not (e and e.mine) or e.localOnly then return false end
    if now - e.at > ns.SIGHT_FRESH then return false end
    local r = e.told
    if not r then return true end
    if now - r.at < ns.SIGHT_SKIP then return false end
    if r.zone ~= e.zone or r.mapID ~= e.mapID then return true end
    if (crowd or 0) <= ns.SIGHT_CROWD and math.abs(r.x - e.x) + math.abs(r.y - e.y) >= ns.SIGHT_MOVED then return true end
    return now - r.at >= ns.SIGHT_STILL
end

-- What to send now, or nil. st keeps this member's clock: {next, quiet, voices}. A few random seconds let one member speak for a crowd.
function ns.sightBatch(st, db, wanted, now, random)
    st.voices = st.voices or {}
    local owed, voices, crowd = {}, st.voices, 0
    for _, e in pairs(ns.sights(db)) do if e.told and e.told.by then voices[e.told.by] = math.max(voices[e.told.by] or 0, e.told.at) end end
    for by, at in pairs(voices) do if now - at > 300 then voices[by] = nil else crowd = crowd + 1 end end
    for key, e in pairs(ns.sights(db)) do if ns.sightOwed(e, now, crowd) then owed[#owed+1] = {key, e} end end
    if #owed == 0 then st.next = nil return nil end
    if not st.next then st.next = now + random(20 + 6 * crowd) end
    if now < st.next then return nil end
    table.sort(owed, function(a, b)
        local x, y = wanted[a[1]] and 1 or 0, wanted[b[1]] and 1 or 0
        if x ~= y then return x > y end
        return a[1] < b[1]
    end)
    local out = {}
    for i = 1, math.min(#owed, ns.SIGHT_BATCH) do out[i] = owed[i][2] end
    st.next = nil
    st.quiet = now + ns.SIGHT_EVERY
    return out
end
function ns.sightReady(st, now) return not st.quiet or now >= st.quiet end
function ns.sightTold(list, now, me)
    for _, e in ipairs(list) do e.told = {by = me, at = now, zone = e.zone, mapID = e.mapID, x = e.x, y = e.y} end
end

-- One message for several enemies. e: "name|level|class|guild|zone|map|x|y|seconds ago". g and z: the guilds and zones, once each.
function ns.buildSights(me, list, now)
    local guilds, zones, gi, zi, rows = {}, {}, {}, {}, {}
    local function at(name, set, index)
        if not name or name == "" then return 0 end
        if not index[name] then set[#set+1] = name; index[name] = #set end
        return index[name]
    end
    for i, e in ipairs(list) do
        rows[i] = ns.quote(("%s|%d|%d|%d|%d|%d|%d|%d|%d"):format((e.name:gsub("|", "")), tonumber(e.level) or 0, CLASS_AT[e.class or ""] or 0, at(e.guild, guilds, gi), at(e.zone, zones, zi),
            e.mapID, math.floor(e.x * 1000 + .5), math.floor(e.y * 1000 + .5), math.max(0, now - e.at)))
    end
    local function names(set) local o = {}; for i, n in ipairs(set) do o[i] = ns.quote(n) end return "[" .. table.concat(o, ",") .. "]" end
    return '{"schema":"udl.sights","version":1,"by":' .. ns.quote(me) .. ',"at":' .. math.floor(now) .. ',"g":' .. names(guilds) .. ',"z":' .. names(zones) .. ',"e":[' .. table.concat(rows, ",") .. "]}"
end
local function text(v, max) return type(v) == "string" and v ~= "" and #v <= max and not v:find("[%c|]") and v or nil end
-- Returns "sights" and the entries that are news here.
function ns.receiveSights(db, record, sender, roster, now)
    if not roster[sender] then return nil, "not a guild member" end
    if not ns.sameName(record.by, sender) then return nil, "a member reports only what they saw" end
    local at = tonumber(record.at)
    if not at or at > now + 300 or now - at >= ns.SIGHT_KEEP then return nil, "too old" end
    if type(record.e) ~= "table" or #record.e == 0 or #record.e > ns.SIGHT_BATCH then return nil, "invalid list" end
    local s, news = ns.sightsPrune(db, now), {}
    for _, row in ipairs(record.e) do
        local name, level, class, guild, zone, map, x, y, ago = tostring(row):match("^([^|]+)|(%-?%d+)|(%d+)|(%d+)|(%d+)|(%d+)|(%d+)|(%d+)|(%d+)$")
        name, level, map, x, y, ago = text(name, 48), tonumber(level), tonumber(map), tonumber(x), tonumber(y), tonumber(ago)
        zone = type(record.z) == "table" and text(record.z[tonumber(zone)], 60)
        if name and zone and map > 0 and x <= 1000 and y <= 1000 and level >= -1 and level <= 100 then
            local key, seen = low(name), math.min(at - ago, now)
            local e = s[key]
            -- What the guild heard, so nobody tells it twice.
            local told = {by = ns.shortName(sender), at = math.min(at, now), zone = zone, mapID = map, x = x / 1000, y = y / 1000}
            if now - seen < ns.SIGHT_KEEP then
                if not e or seen > e.at then
                    local was = e or {}
                    e = {name = ns.shortName(name), level = level ~= 0 and level or was.level, class = ns.SIGHT_CLASSES[tonumber(class)] or was.class,
                        guild = type(record.g) == "table" and text(record.g[tonumber(guild)], 60) or was.guild, zone = zone, by = ns.shortName(sender),
                        at = seen, mapID = map, x = x / 1000, y = y / 1000}
                    s[key] = e
                    news[#news+1] = e
                end
                if not e.told or told.at >= e.told.at then e.told = told end
            end
        end
    end
    return "sights", news
end

-- Names on top: Kill on Sight, and everyone with an open bounty.
function ns.sightWanted(db, today)
    local out = {}
    for name in pairs(ns.guildWar(db).kos) do out[low(name)] = "Kill on Sight" end
    for _, b in pairs(db.bounties or {}) do
        if b.status == "Open" and not b.claim and b.target and (not b.expiresOn or b.expiresOn >= today) then out[low(b.target)] = out[low(b.target)] or "bounty" end
    end
    return out
end
-- The list by zone: {{zone, here, rows = {entry, ...}}}. My zone first, then the zone seen last. Wanted enemies on top, then the newest.
function ns.sightZones(db, now, myZone, wanted)
    local by, out = {}, {}
    for key, e in pairs(ns.sightsPrune(db, now)) do
        local z = by[e.zone]
        if not z then z = {zone = e.zone, here = e.zone == myZone, at = 0, rows = {}}; by[e.zone] = z; out[#out+1] = z end
        z.rows[#z.rows+1] = {e = e, want = wanted[key]}
        z.at = math.max(z.at, e.at)
    end
    table.sort(out, function(a, b)
        if a.here ~= b.here then return a.here end
        if a.at ~= b.at then return a.at > b.at end
        return a.zone < b.zone
    end)
    for _, z in ipairs(out) do
        table.sort(z.rows, function(a, b)
            if (a.want ~= nil) ~= (b.want ~= nil) then return a.want ~= nil end
            if a.e.at ~= b.e.at then return a.e.at > b.e.at end
            return a.e.name < b.e.name
        end)
    end
    return out
end
function ns.sightLine(e, want, now)
    local cls = e.class and ((LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[e.class])
        or (e.class:sub(1, 1) .. e.class:sub(2):lower())) or ""
    local lvl = tonumber(e.level) and (tonumber(e.level) < 0 and "??" or tostring(e.level)) or "?"
    return ("%s, %s%s%s%s, by %s, %s"):format(e.name, lvl, cls ~= "" and " " .. cls or "", e.guild and " <" .. e.guild .. ">" or "", want and ", " .. want or "", e.by, ns.perilAgo(e.at, now))
end
ns.PRACTICE_SIGHTS = {"list", "track", "move", "stop"}

-- Last seen (0.177.0): where each Kill on Sight name was last seen, for 7 days. Filled from the sightings above, no message of its own.
ns.SEEN_KEEP = 7 * 86400
function ns.seenSweep(db, now)
    local out = type(db.lastSeen) == "table" and db.lastSeen or {}
    db.lastSeen = out
    local listed = {}
    for name in pairs(ns.guildWar(db).kos) do
        local key = low(name)
        local e, old = ns.sights(db)[key], out[key]
        listed[key] = true
        if e and e.at <= now and (not old or e.at > old.at) then out[key] = {zone = e.zone, by = e.by, at = e.at} end
    end
    for key, s in pairs(out) do if not listed[key] or type(s) ~= "table" or now - (tonumber(s.at) or 0) >= ns.SEEN_KEEP then out[key] = nil end end
    return out
end
function ns.longAgo(at, now)
    local m = math.max(0, math.floor((now - at) / 60))
    if m < 60 then return m < 1 and "just now" or m .. " min ago" end
    local h = math.floor(m / 60)
    if h < 48 then return h == 1 and "1 hour ago" or h .. " hours ago" end
    return math.floor(h / 24) .. " days ago"
end
function ns.seenLine(db, name, now)
    local s = db.lastSeen and db.lastSeen[low(name)]
    return s and now - s.at < ns.SEEN_KEEP and ("Seen in %s %s by %s"):format(s.zone, ns.longAgo(s.at, now), s.by) or nil
end
ns.PRACTICE_SEEN = {"death", "seen"}

-- Go to that layer (0.179.0): a fresh sighting has a button that asks the member who saw the enemy for a group invite.
ns.LAYER_AGES = {5, 10, 15, 20, 30}
function ns.layerMinutes(ui)
    local n = ui and tonumber(ui.layerAge)
    for _, v in ipairs(ns.LAYER_AGES) do if v == n then return v end end
    return 15
end
-- The guildmate to ask about this entry, as the roster names them. Or nil, and why there is no button.
function ns.sightAsk(e, me, roster, now, most)
    if not e then return nil, "That sighting is gone" end
    if ns.sameName(e.by, me) then return nil, "You saw this enemy yourself" end
    if now - e.at >= most then return nil, "That sighting is too old" end
    for name, m in pairs(roster or {}) do
        if ns.sameName(name, e.by) then
            if m.online then return name end
            return nil, ns.shortName(e.by) .. " is offline"
        end
    end
    return nil, ns.shortName(e.by) .. " is not on the roster"
end
ns.PRACTICE_LAYER = {"seen", "ask", "sent", "asked"}
