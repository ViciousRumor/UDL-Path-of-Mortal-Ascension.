local _, ns = ...

-- Unfinished business (0.149.0, owner request of December 21, 2026). The dungeons and bosses in your level range that you
-- never finished, from your own runs. Older ones are ticked by hand. Guildmates share which ones they still need, so one
-- click can ask those who need the same one. Any entry can be hidden, and the whole list can be kept private.

-- Level ranges as published for WoW: Forever (December 2026). Ruins of Lordaeron and later new ones come from guides.
ns.DUNGEON_LEVELS = {
    ["Hall of Thanes"] = {13, 18}, ["The Stockade"] = {24, 30}, ["Upper Blackrock Spire"] = {58, 60},
    ["Ragefire Chasm"] = {13, 18}, ["Ruins of Lordaeron"] = {15, 20}, ["Wailing Caverns"] = {17, 24}, ["Deadmines"] = {17, 26},
    ["Shadowfang Keep"] = {22, 30}, ["Blackfathom Deeps"] = {24, 32}, ["Excavation Site: Wetlands"] = {24, 32}, ["City of Dalaran"] = {28, 33},
    ["Scarlet Monastery"] = {28, 45}, ["Gnomeregan"] = {29, 38}, ["Razorfen Kraul"] = {29, 38}, ["The Drowned City"] = {35, 40},
    ["Razorfen Downs"] = {37, 46}, ["Krol'dok Stronghold"] = {40, 45}, ["Uldaman"] = {41, 51}, ["Zul'Farrak"] = {44, 54}, ["Maraudon"] = {46, 55},
    ["Alcaz Prison"] = {48, 53}, ["Sunken Temple"] = {50, 56}, ["Blackrock Depths"] = {52, 60}, ["Lower Blackrock Spire"] = {55, 60},
    ["Blackmaw Hold"] = {55, 60}, ["Dire Maul"] = {55, 60}, ["Stratholme"] = {58, 60}, ["Scholomance"] = {58, 60}, ["The Shaper's Terrace"] = {58, 60},
}
ns.UNFIN_KEEP = 30 * 86400     -- a member's list is dropped after 30 days without news
ns.UNFIN_ASK_KEEP = 900
ns.UNFIN_GAP = 60
ns.UNFIN_MAX = 12

local short = ns.shortName
local function low(name) return short(tostring(name or "")):lower() end

local BOOK = {"done", "hidden", "members", "asks", "seen"}
function ns.unfinBook(db)
    db.unfinished = type(db.unfinished) == "table" and db.unfinished or {}
    local b = db.unfinished
    for _, k in ipairs(BOOK) do b[k] = type(b[k]) == "table" and b[k] or {} end
    return b                   -- b.private, b.mine = {place, asked, yes, invited, at}
end
-- One sorted level per book. Keep hidden entries in the cache so that
-- changing visibility affects both sharing and display immediately.
local levels = setmetatable({}, {__mode = "k"})
function ns.unfinChanged(db)
    levels[db] = nil
end

function ns.unfinDone(db, place, boss)
    place = ns.placeKey(place, boss)
    if not ns.DUNGEON_BOSSES[place] or not boss then return false end
    local done = ns.unfinBook(db).done
    done[place] = type(done[place]) == "table" and done[place] or {}
    if done[place][boss] then return false end
    ns.unfinChanged(db)
    done[place][boss] = true
    return true
end
-- Everything your own runs already know. Safe to call again and again.
function ns.unfinSeed(db, me)
    local n = 0
    local function add(place, bosses) for _, b in ipairs(bosses or {}) do if ns.unfinDone(db, place, type(b) == "table" and b.name or b) then n = n + 1 end end end
    for _, rc in ipairs(ns.runs(db).list) do add(rc.place, rc.bosses) end
    -- 0.253.0: your own record of a run says what you saw fall. The group's report also has the bosses after you left.
    local function own(g)
        for _, rc in ipairs(ns.runs(db).list) do
            if ns.placeKey(rc.place, rc.bosses) == ns.placeKey(g.place, g.bosses) and ns.runOverlap(rc, g) then return true end
        end
    end
    for _, g in ipairs(db.guildRuns or {}) do
        local there = ns.sameName(g.by, me) and not own(g)
        for _, w in ipairs(g.with or {}) do if ns.sameName(w, me) then there = not own(g) end end
        if there then add(g.place, g.bosses) end
    end
    local a = ns.runs(db).active
    if a then add(a.place, a.bosses) end
    return n
end
-- By hand: one boss, or the whole dungeon with no boss given.
function ns.unfinTick(db, place, boss)
    local def, done = assert(ns.DUNGEON_BOSSES[place], "No such dungeon"), ns.unfinBook(db).done
    done[place] = type(done[place]) == "table" and done[place] or {}
    ns.unfinChanged(db)
    if boss then done[place][boss] = not done[place][boss] or nil; return done[place][boss] == true end
    for _, b in ipairs(def.bosses) do done[place][b] = true end
    return true
end

local function finals(def)
    local out = {}
    if def.final then out[1] = def.final end
    for _, w in ipairs(def.wings or {}) do out[#out+1] = w.final end
    return out
end
-- One dungeon: which bosses are left and whether its last boss ever fell to you. nil when nothing is left.
function ns.unfinState(db, place)
    local def, done = ns.DUNGEON_BOSSES[place], ns.unfinBook(db).done[place] or {}
    if not def then return nil end
    local s = {place = place, left = {}, no = {}, total = #def.bosses, finished = true}
    for _, f in ipairs(finals(def)) do if not done[f] then s.finished = false end end
    for i, b in ipairs(def.bosses) do
        if not done[b] and (not ns.bossNeeded or ns.bossNeeded(db, place, b)) then s.left[#s.left+1] = b; s.no[#s.no+1] = i end
    end
    return #s.left > 0 and s or nil
end
-- Your list at a level: never finished first, then those with a boss left. all: hidden ones too, marked.
local function levelList(db, level)
    local out = {}
    for place, range in pairs(ns.DUNGEON_LEVELS) do
        if level >= range[1] and level <= range[2] then
            local s = ns.unfinState(db, place)
            if s then s.min = range[1]; out[#out+1] = s end
        end
    end
    table.sort(out, function(x, y)
        if x.finished ~= y.finished then return not x.finished end
        if x.min ~= y.min then return x.min < y.min end
        return x.place < y.place
    end)
    return out
end
function ns.unfinList(db, level, all)
    local b, cache = ns.unfinBook(db), levels[db]
    if not cache or cache.level ~= level or cache.done ~= b.done or cache.rules ~= db.bossRules
        or cache.ranges ~= ns.DUNGEON_LEVELS or cache.bosses ~= ns.DUNGEON_BOSSES then
        cache = {level = level, done = b.done, rules = db.bossRules, ranges = ns.DUNGEON_LEVELS,
            bosses = ns.DUNGEON_BOSSES, list = levelList(db, level)}
        levels[db] = cache
    end
    local out = {}
    for _, s in ipairs(cache.list) do
        if all or not b.hidden[s.place] then
            out[#out+1] = {place = s.place, left = {unpack(s.left)}, no = {unpack(s.no)}, total = s.total,
                finished = s.finished, min = s.min, hidden = b.hidden[s.place] == true}
        end
    end
    return out
end
function ns.unfinLine(s)
    if not s.finished and #s.left == s.total then return ("%s: not run yet, %d bosses"):format(s.place, s.total) end
    if not s.finished then return ("%s: never finished, %d of %d bosses left"):format(s.place, #s.left, s.total) end
    return #s.left == 1 and ("%s: %s is left"):format(s.place, s.left[1]) or ("%s: %d bosses left"):format(s.place, #s.left)
end

-- Records --------------------------------------------------------------------------------------------------------
-- What you share: each dungeon with the numbers of the bosses left. An empty list takes yours off every other addon.
function ns.buildUnfinished(me, list, now)
    local parts = {}
    for i, s in ipairs(list or {}) do
        if i > ns.UNFIN_MAX then break end
        parts[#parts+1] = ("%s~%d~%s"):format(s.place, s.total, table.concat(s.no, "."))
    end
    return '{"schema":"udl.unfinished","version":1,"by":' .. ns.quote(me) .. ',"list":' .. ns.quote(table.concat(parts, ";")) .. ',"at":' .. math.floor(tonumber(now) or 0) .. "}"
end
function ns.receiveUnfinished(db, record, sender, roster, now)
    if not roster[sender] then return nil, "not a guild member" end
    if not ns.sameName(record.by, sender) then return nil, "a member sends only their own list" end
    local b, who = ns.unfinBook(db), short(sender)
    local recAt = tonumber(record.at)
    local prev = b.seen[who]
    local m, n = {at = now, list = {}}, 0
    for part in tostring(record.list or ""):gmatch("[^;]+") do
        local place, total, nos = part:match("^(.-)~(%d+)~([%d%.]*)$")
        if place and ns.DUNGEON_BOSSES[place] and n < ns.UNFIN_MAX then
            local e = {total = tonumber(total), no = {}}
            for i in nos:gmatch("%d+") do e.no[tonumber(i)] = true end
            m.list[place] = e; n = n + 1
        end
    end
    if recAt then
        if prev and (recAt < prev or (recAt == prev and n > 0 and b.members[who] == nil)) then
            return nil, "older"
        end
        b.seen[who] = recAt
    elseif prev then
        return nil, "older"
    end
    b.members[who] = n > 0 and m or nil
    return "unfinished", who
end
-- Members who still need the same dungeon, and one of the same bosses when both addons know the same boss list.
function ns.unfinMates(db, s, me, online)
    local out = {}
    for name, m in pairs(ns.unfinBook(db).members) do
        local e = m.list[s.place]
        if e and low(name) ~= low(me) and (not online or online(name)) then
            local same = e.total ~= s.total
            for _, i in ipairs(s.no) do if e.no[i] then same = true end end
            if same then out[#out+1] = name end
        end
    end
    table.sort(out)
    return out
end
-- The one for Home: the entry most guildmates online need too, else the first on your list.
function ns.unfinPick(db, list, me, online)
    local best, mates
    for _, s in ipairs(list) do
        local with = ns.unfinMates(db, s, me, online)
        -- 0.208.0: a dungeon nobody began is not unfinished, unless a guildmate online needs it too.
        local begun = s.finished or #s.left < s.total
        if (begun or #with > 0) and (not best or #with > #mates) then best, mates = s, with end
    end
    return best, mates
end
function ns.unfinHome(s, mates)
    local line = "Unfinished business: " .. ns.unfinLine(s)
    if #mates == 0 then return line end
    return line .. (#mates == 1 and (". %s needs it too"):format(mates[1]) or (". %s and %d more need it too"):format(mates[1], #mates - 1))
end

-- Asks. kind: "ask", "yes" or "stop".
function ns.buildUnfinAsk(me, kind, place, now)
    return '{"schema":"udl.unfinished-ask","version":1,"by":' .. ns.quote(me) .. ',"kind":' .. ns.quote(kind) .. ',"place":' .. ns.quote(place) .. ',"at":' .. math.floor(tonumber(now) or 0) .. "}"
end
-- Returns "unfinished-ask" and {kind, by, place}.
function ns.receiveUnfinAsk(db, record, sender, roster, now)
    if not roster[sender] then return nil, "not a guild member" end
    if not ns.sameName(record.by, sender) then return nil, "a member speaks only for themselves" end
    local at, place = tonumber(record.at) or 0, tostring(record.place or "")
    if now - at > ns.UNFIN_ASK_KEEP or at - now > 300 then return nil, "too old" end
    if not ns.DUNGEON_BOSSES[place] then return nil, "no such dungeon" end
    local b, by = ns.unfinBook(db), short(sender)
    if record.kind == "ask" then b.asks[low(by)] = {by = by, place = place, at = at}
    elseif record.kind == "stop" then
        if not b.asks[low(by)] then return nil, "nothing to stop" end
        b.asks[low(by)] = nil
    elseif record.kind == "yes" then
        local m = b.mine
        if not (m and m.place == place and m.asked[low(by)]) then return nil, "nobody asked" end
        if m.yes[low(by)] then return nil, "said already" end
        m.yes[low(by)] = by
    else return nil, "unknown kind" end
    return "unfinished-ask", {kind = record.kind, by = by, place = place}
end
function ns.unfinTrim(db, now, serverNow)
    local b = ns.unfinBook(db)
    for k, a in pairs(b.asks) do if now - a.at > ns.UNFIN_ASK_KEEP then b.asks[k] = nil end end
    if b.mine and now - b.mine.at > ns.UNFIN_ASK_KEEP then b.mine = nil end
    for k, m in pairs(b.members) do if serverNow - (m.at or 0) > ns.UNFIN_KEEP then b.members[k] = nil end end
    for k, at in pairs(b.seen) do if not b.members[k] and serverNow - (tonumber(at) or 0) > ns.UNFIN_KEEP then b.seen[k] = nil end end
end
-- What practice walks through, one step for each /bl practice unfinished.
ns.PRACTICE_UNFIN = {"list", "answer", "asked", "tick"}
