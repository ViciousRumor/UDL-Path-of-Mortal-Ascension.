local _, ns = ...

-- Reasons to go back (0.186.0): what you want from a dungeon, why to run it again, who you help by coming along,
-- how long it takes, who can use what you found, and the guild's rank in each dungeon. Nothing here earns Favor,
-- hands out an item or whispers by itself.
--   udl.wanted    a member's whole list, newest wins. "item number~name~place~boss~runs without it"
--   udl.helped    a member helped at a dungeon they had no reason to run
--   udl.mastery   the guild's clears as one addon knows them. "place~clears~start.start.start"

ns.WANTS_MAX = 12
ns.WANTS_KEEP = 60 * 86400
ns.TIME_PICKS = {30, 60, 90}
ns.WAIT_RULE = 5
ns.LOOT_RULES[ns.WAIT_RULE] = {key = "wait", name = "Longest wait goes first", line = "Longest wait goes first"}

local low, short = ns.lowName, ns.shortName
local function plain(text) return (tostring(text or ""):lower():gsub("^the%s+", ""):gsub("[^%w]", "")) end
-- A field between two "~": no marks of our own, no line breaks, no more than it should be.
local function field(text, max) return (tostring(text or ""):gsub("[~;|\n]", " "):sub(1, max)) end
local function split(text) local out = {}; for part in (tostring(text) .. "~"):gmatch("(.-)~") do out[#out+1] = part end return out end
local function on(db, key) return not (db.ui and ns.FEATURE_BY[key]) or ns.featureOn(db.ui, key) end

-- Places ---------------------------------------------------------------------------------------------------------------
-- The dungeons that suit a level, the easiest first.
function ns.dungeonsFor(level)
    local out = {}
    level = tonumber(level) or 1
    for place, range in pairs(ns.DUNGEON_LEVELS) do if level >= range[1] and level <= range[2] then out[#out+1] = place end end
    table.sort(out, function(a, b)
        local x, y = ns.DUNGEON_LEVELS[a][1], ns.DUNGEON_LEVELS[b][1]
        if x ~= y then return x < y end
        return a < b
    end)
    return out
end
-- Every place gear can come from: those that suit you, the raids, then the rest by name.
function ns.wantPlaces(level)
    local out, have = ns.dungeonsFor(level), {}
    for _, p in ipairs(out) do have[p] = true end
    for _, r in ipairs(ns.EVENT_PLACES.Raid) do if not have[r.name] then have[r.name] = true; out[#out+1] = r.name end end
    local rest = {}
    for place in pairs(ns.DUNGEON_BOSSES) do if not have[place] then have[place] = true; rest[#rest+1] = place end end
    for _, d in ipairs(ns.EVENT_PLACES.Dungeon) do
        local key = d.name and ns.placeKey(d.name:gsub(":.*$", ""))
        if key and not have[key] then have[key] = true; rest[#rest+1] = key end
    end
    table.sort(rest)
    for _, p in ipairs(rest) do out[#out+1] = p end
    return out
end
-- The dungeon a boss stands in, or nil.
function ns.placeOfBoss(boss)
    local want = plain(boss)
    if want == "" then return nil end
    for place, def in pairs(ns.DUNGEON_BOSSES) do
        for _, b in ipairs(def.bosses) do if plain(b) == want then return place, b end end
    end
end
-- The boss AtlasLoot lists an item under. Looked up by a click, never on its own. nil when its data cannot be read.
function ns.atlasFind(al, id)
    local store = type(al) == "table" and type(al.ItemDB) == "table" and al.ItemDB.Storage
    if type(store) ~= "table" or not id then return nil end
    for _, module in pairs(store) do
        for _, inst in pairs(type(module) == "table" and module or {}) do
            for _, b in ipairs(type(inst) == "table" and type(inst.items) == "table" and inst.items or {}) do
                for k, list in pairs(type(b) == "table" and b or {}) do
                    if type(k) == "number" and type(list) == "table" then
                        for _, e in ipairs(list) do if type(e) == "table" and e[2] == id and type(b.name) == "string" then return b.name end end
                    end
                end
            end
        end
    end
end

-- Wanted gear ----------------------------------------------------------------------------------------------------------
-- Your own list: {{name, id, place, boss, runs, at, have}}. runs: how often that boss fell without it since you marked it.
function ns.wants(db) return ns.pvePart(db, "wants") end
function ns.wantFind(db, name, id)
    for i, w in ipairs(ns.wants(db)) do if ns.sameItem(w.name, w.id, name, id) then return w, i end end
end
function ns.wantAdd(db, item, now)
    local list = ns.wants(db)
    local place = ns.placeKey(item.place, item.boss)
    assert(item.name and item.name ~= "", "Name the item first")
    assert(place ~= "", "Pick where it drops")
    assert(not ns.wantFind(db, item.name, item.id), field(item.name, 60) .. " is on your list")
    assert(#list < ns.WANTS_MAX, ("Your list is full. It holds %d items"):format(ns.WANTS_MAX))
    local w = {name = field(item.name, 60), id = item.id, place = field(place, 40), boss = item.boss and field(item.boss, 50) or nil, runs = 0, at = now, have = item.have}
    list[#list+1] = w
    return w
end
function ns.wantRemove(db, name, id)
    local w, i = ns.wantFind(db, name, id)
    if i then table.remove(ns.wants(db), i) end
    return w
end
-- A run is over: one more run without each item whose boss fell. Returns how many counts went up.
function ns.wantRun(db, place, bosses)
    local n = 0
    place = ns.placeKey(place, bosses)
    for _, w in ipairs(ns.wants(db)) do
        if w.place == place then
            local fell = not w.boss and #(bosses or {}) > 0
            for _, b in ipairs(bosses or {}) do if w.boss and plain(type(b) == "table" and b.name or b) == plain(w.boss) then fell = true end end
            if fell then w.runs = (w.runs or 0) + 1; n = n + 1 end
        end
    end
    return n
end
function ns.wantsText(list)
    local out = {}
    for _, w in ipairs(list) do out[#out+1] = ("%d~%s~%s~%s~%d"):format(w.id or 0, field(w.name, 60), field(w.place, 40), field(w.boss, 50), w.runs or 0) end
    return out
end
ns.addPveRecord("udl.wanted", {feature = "wantedgear", keep = ns.WANTS_KEEP, heard = "rsWantHeard", id = function() return "list" end, take = function(db, r, ctx)
    if type(r.items) ~= "table" then return nil, "no list" end
    local book = ns.pvePart(db, "wanted")
    local old = book[ctx.who]
    if old and old.at >= r.at then return ctx.who, "known" end
    local list = {}
    for i, text in ipairs(r.items) do
        local id, name, place, boss, runs = unpack(split(text))
        if i <= ns.WANTS_MAX and name and name ~= "" and place and place ~= "" then
            list[#list+1] = {id = ns.saneCount(id) ~= 0 and ns.saneCount(id) or nil, name = field(name, 60), place = field(ns.placeKey(place, boss ~= "" and boss or nil), 40), boss = boss ~= "" and field(boss, 50) or nil,
                runs = math.max(0, math.min(999, math.floor(tonumber(runs) or 0)))}
        end
    end
    book[ctx.who] = #list > 0 and {at = r.at, list = list} or {at = r.at, list = {}}
    return ctx.who, "new"
end})
-- Everyone's lists: {{name, list}}. Yours comes from your own book, so it is right even when you keep it private.
function ns.wantedAll(db, now, force)
    local out, me = {}, ns.me and low(ns.me)
    if not force and not on(db, "wantedgear") then return out end
    if me and #ns.wants(db) > 0 then out[1] = {name = short(ns.me), list = ns.wants(db), own = true} end
    for name, m in pairs(ns.pvePart(db, "wanted")) do
        if low(name) ~= me and #(m.list or {}) > 0 and (not now or m.at > now - ns.WANTS_KEEP) then out[#out+1] = {name = name, list = m.list} end
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end
-- Who wants something from this place: {{name, item, id, boss, runs}}, the longest wait first.
function ns.wantedBy(db, place, now, force)
    local out = {}
    place = ns.placeKey(place)
    for _, m in ipairs(ns.wantedAll(db, now, force)) do
        for _, w in ipairs(m.list) do if w.place == place then out[#out+1] = {name = m.name, item = w.name, id = w.id, boss = w.boss, runs = w.runs or 0, own = m.own} end end
    end
    table.sort(out, function(a, b)
        if a.runs ~= b.runs then return a.runs > b.runs end
        if a.item ~= b.item then return a.item < b.item end
        return a.name < b.name
    end)
    return out
end
-- The place where most online members want something: place, names. levelOf(name) leaves out who is too low for it.
function ns.wantedBest(db, online, levelOf, now)
    local by = {}
    for _, m in ipairs(ns.wantedAll(db, now)) do
        if m.own or online(m.name) then
            local seen = {}
            for _, w in ipairs(m.list) do
                local range, level = ns.DUNGEON_LEVELS[w.place], levelOf and levelOf(m.name)
                if not seen[w.place] and not (range and level and level < range[1]) then
                    seen[w.place] = true
                    by[w.place] = by[w.place] or {}
                    table.insert(by[w.place], m.name)
                end
            end
        end
    end
    local best
    for place, names in pairs(by) do
        if not best or #names > #by[best] or #names == #by[best] and place < best then best = place end
    end
    return best, best and by[best] or {}
end

-- Bad luck list --------------------------------------------------------------------------------------------------------
-- What a group waits for here: {{item, boss, who = {{name, runs}}}}, the longest wait first. boss narrows it to one boss.
function ns.waitList(db, place, names, boss)
    local out, by, there = {}, {}, {}
    for _, n in ipairs(names or {}) do there[low(n)] = true end
    for _, w in ipairs(ns.wantedBy(db, ns.placeKey(place, boss))) do
        if there[low(w.name)] and (not boss or not w.boss or plain(w.boss) == plain(boss)) then
            local key = low(w.item)
            if not by[key] then by[key] = {item = w.item, boss = w.boss, who = {}}; out[#out+1] = by[key] end
            table.insert(by[key].who, {name = w.name, runs = w.runs})
        end
    end
    return out
end
-- brief: the counts alone, for a narrow window.
function ns.waitLine(w, brief)
    local parts = {}
    for i, p in ipairs(w.who) do if i <= 4 then parts[#parts+1] = p.name .. " " .. (brief and p.runs or ns.plural(p.runs, "run")) end end
    return w.item .. ": " .. table.concat(parts, ", ")
end

-- Worth going back -----------------------------------------------------------------------------------------------------
-- Why a member would run a dungeon again: {{text, n, key}}. For a guildmate only what they share counts. For you,
-- ns.ownReasons (set by the panel) adds your quests, keys and the Weekly Rite. all: hidden dungeons and a switch that is
-- off do not count as no reason, so Helping hand stays honest.
local function reason(out, key, text, n) out[#out+1] = {text, n, text = text, n = n, key = key} end
function ns.dungeonReasons(db, name, place, all)
    local out, own = {}, ns.me and ns.sameName(name, ns.me) or false
    place = ns.placeKey(place)
    if not (all or on(db, "wantedgear")) then return out end
    if own and ns.ownReasons then for _, r in ipairs(ns.ownReasons(place) or {}) do reason(out, r.key, r.text, r.n) end end
    local n, first = 0, nil
    for _, w in ipairs(ns.wantedBy(db, place, nil, all)) do if ns.sameName(w.name, name) then n = n + 1; first = first or w end end
    if n == 1 then reason(out, "wanted", first.item .. (first.runs > 0 and " (" .. ns.plural(first.runs, "run") .. " without it)" or ""), 1)
    elseif n > 1 then reason(out, "wanted", n .. (own and " items you want" or " wanted items"), n) end
    local left
    if own then
        local s = (all or not ns.unfinBook(db).hidden[place]) and ns.unfinState(db, place)
        left = s and #s.left
    else
        for member, m in pairs(ns.unfinBook(db).members) do
            if ns.sameName(member, name) and m.list and m.list[place] then left = 0; for _ in pairs(m.list[place].no) do left = left + 1 end end
        end
    end
    if left and left > 0 then reason(out, "bosses", ns.plural(left, "boss", "bosses") .. " left", left) end
    return out
end
-- Online guildmates with a reason of their own at a place.
function ns.reasonMates(db, me, place, online)
    local seen, out = {}, {}
    place = ns.placeKey(place)
    if not on(db, "wantedgear") then return out end
    local function add(name)
        if seen[low(name)] or ns.sameName(name, me) or not online(name) then return end
        seen[low(name)] = true
        out[#out+1] = short(name)
    end
    for name, m in pairs(ns.pvePart(db, "wanted")) do for _, w in ipairs(m.list or {}) do if w.place == place then add(name) break end end end
    for name, m in pairs(ns.unfinBook(db).members) do if m.list and m.list[place] and next(m.list[place].no) then add(name) end end
    table.sort(out)
    return out
end

-- Time to play ---------------------------------------------------------------------------------------------------------
-- fits: {{place, minutes, runs}} the longest first. few: places with too few finished runs to know.
function ns.timeFits(db, places, minutes)
    local fits, few = {}, {}
    for _, place in ipairs(places) do
        local usual, n = ns.usualTime(db, place)
        if not usual then few[#few+1] = place
        elseif usual <= minutes then fits[#fits+1] = {place = place, minutes = usual, runs = n} end
    end
    table.sort(fits, function(a, b) if a.minutes ~= b.minutes then return a.minutes > b.minutes end return a.place < b.place end)
    return fits, few
end

-- Helping hand ---------------------------------------------------------------------------------------------------------
ns.addPveSet({key = "helpsouls", name = "Helping hand: Souls", line = "For the last boss of a dungeon you did not need, with a guildmate who did", choices = {0, 1, 2, 3, 5, 8, 10}, default = 5, feature = "helpinghand"})
ns.addPveSet({key = "helpday", name = "Helping hand: times a day", line = "How often a member earns it in one day", choices = {1, 2, 3}, default = 3, feature = "helpinghand"})
ns.HELP_PAY = {key = "helping", souls = "helpsouls", limit = "helpday", per = "day"}
function ns.helpWeek(db, week)
    local b = ns.pvePart(db, "helped")
    for w in pairs(b) do if tonumber(w) and tonumber(w) < week - 2 * ns.WEEK then b[w] = nil end end
    b[week] = b[week] or {}
    return b[week]
end
ns.addPveRecord("udl.helped", {feature = "helpinghand", keep = 8 * 86400, heard = "rsHelpHeard", id = function(r) return tostring(r.start) end, take = function(db, r, ctx)
    local start = tonumber(r.start)
    if type(r.who) ~= "table" or #r.who == 0 or #r.who > 4 or type(r.place) ~= "string" or not start then return nil, "not a run" end
    if ns.DUNGEON_BOSSES and ns.dungeonName and not ns.dungeonName(r.place) then return nil, "not a listed dungeon" end
    if start <= 0 or start > r.at + 3600 or r.at - start > 12 * 3600 then return nil, "invalid run time" end
    local validMate = false
    for _, w in ipairs(r.who) do
        if type(w) ~= "string" or ns.sameName(w, ctx.who) or not (ctx.roster and (ns.rosterEntry and ns.rosterEntry(ctx.roster, w) or ctx.roster[w])) then
            return nil, "invalid guildmate"
        end
        validMate = true
    end
    if not validMate then return nil, "invalid guildmate" end
    local week = ns.resetWeekStart(r.at)
    if week < ns.resetWeekStart(ctx.now) - ns.WEEK then return nil, "too old" end
    local b = ns.helpWeek(db, week)
    local m = b[low(ctx.who)] or {n = 0, days = {}, runs = {}}
    m.name, m.show = ctx.who, r.show == 1
    b[low(ctx.who)] = m
    local day, id = ns.dayKey(r.at), tostring(math.floor(start))
    if m.runs[id] then return ctx.who, "known" end
    -- No more in one day than the configured daily limit allows.
    local cap = math.max(1, math.min(3, ns.pveNum and tonumber(ns.pveNum(db, "helpday")) or 3))
    if (m.days[day] or 0) >= cap then return nil, "enough" end
    m.runs[id], m.days[day], m.n = true, (m.days[day] or 0) + 1, m.n + 1
    return ctx.who, "new"
end})
-- The best helpers of a week who chose to appear on the Leaderboard: {{name, n}}, and how many helped in all.
function ns.bestHelpers(db, week, max)
    local out, all = {}, 0
    for _, m in pairs(type(ns.pvePart(db, "helped")[week]) == "table" and ns.pvePart(db, "helped")[week] or {}) do
        if m.n > 0 then all = all + 1; if m.show then out[#out+1] = {name = m.name, n = m.n} end end
    end
    table.sort(out, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.name < b.name end)
    while #out > (max or 3) do table.remove(out) end
    return out, all
end
function ns.helperWords(list)
    local out = {}
    for _, h in ipairs(list) do out[#out+1] = h.name .. " " .. h.n end
    return table.concat(out, ", ")
end

-- Dungeon mastery ------------------------------------------------------------------------------------------------------
-- A clear: a guild run with at least two members whose last boss fell. One run counts once, however many report it.
ns.MASTERY_STEP = 10
ns.MASTERY_STARTS = 300
ns.MASTERY = {{name = "Bone", at = 1}, {name = "Skull", at = 5}, {name = "Grave", at = 15}, {name = "Wraith", at = 30}, {name = "Soul", at = 60}}
function ns.masteryRank(n)
    local rank, nextOne = nil, ns.MASTERY[1]
    for i, r in ipairs(ns.MASTERY) do if n >= r.at then rank, nextOne = r, ns.MASTERY[i + 1] end end
    return rank, nextOne
end
local function cleared(place, bosses)
    if not ns.DUNGEON_BOSSES[place] then return false end
    for _, b in ipairs(bosses or {}) do if ns.isFinalBoss(place, b) then return true end end
    return false
end
local function partySet(party)
    if type(party) ~= "table" then return nil end
    local set = {}
    for k, v in pairs(party) do
        if type(k) == "number" and type(v) == "string" and v ~= "" then
            set[low(v)] = true
        elseif type(k) == "string" and k ~= "" and v then
            set[low(k)] = true
        end
    end
    return next(set) and set or nil
end
local function runParty(by, with, reporters)
    local set = {}
    if type(by) == "string" and by ~= "" then set[low(by)] = true end
    if type(with) == "table" then
        for _, n in ipairs(with) do
            if type(n) == "string" and n ~= "" then set[low(n)] = true end
        end
    end
    if type(reporters) == "table" then
        for n, v in pairs(reporters) do
            if v and type(n) == "string" and n ~= "" then set[low(n)] = true end
        end
    end
    return next(set) and set or nil
end
local function partiesOverlap(a, b)
    for k in pairs(a) do if b[k] then return true end end
    return false
end
local function starts(m, start, party)
    m.starts = type(m.starts) == "table" and m.starts or {}
    m.parties = type(m.parties) == "table" and m.parties or {}
    for i, s in ipairs(m.starts) do
        if math.abs(s - start) < 600 then
            local p = type(m.parties[i]) == "table" and m.parties[i] or nil
            if not party or not p or partiesOverlap(party, p) then return true end
        end
    end
    return false
end
function ns.masteryBook(db)
    local b = ns.pvePart(db, "mastery")
    if not b.seeded then
        b.seeded = true
        for i = #(db.guildRuns or {}), 1, -1 do
            local g = db.guildRuns[i]
            ns.masteryAdd(db, g.place, g.bosses, #(g.with or {}), g.start, runParty(g.by, g.with, g.reporters))
        end
    end
    b.list = b.list or {}
    return b.list
end
-- Returns the place, and the new rank when this clear reached one.
function ns.masteryAdd(db, place, bosses, with, start, party)
    place = ns.placeKey(place, bosses)
    start = math.floor(tonumber(start) or 0)
    if (with or 0) < 1 or not cleared(place, bosses) or start <= 0 then return nil end
    local list = ns.masteryBook(db)
    local m = list[place] or {n = 0, starts = {}, parties = {}}
    local pset = partySet(party)
    if starts(m, start, pset) then return nil end
    list[place] = m
    local was = ns.masteryRank(m.n)
    m.n = m.n + 1
    local at = 1
    while m.starts[at] and m.starts[at] > start do at = at + 1 end
    table.insert(m.starts, at, start)
    table.insert(m.parties, at, pset or false)
    while #m.starts > ns.MASTERY_STARTS do
        table.remove(m.starts)
        table.remove(m.parties)
    end
    local rank = ns.masteryRank(m.n)
    return place, rank ~= was and rank or nil
end
-- Mastery grows only from confirmed guildmate runs. Older peers' udl.mastery reports are ignored cleanly.
ns.addPveRecord("udl.mastery", {feature = "mastery", heard = "rsMasteryHeard", take = function(db, r, ctx)
    if type(r.list) ~= "table" then return nil, "no list" end
    ns.masteryBook(db)
    return "mastery", "known"
end})
function ns.masteryText(db)
    local out = {}
    for place, m in pairs(ns.masteryBook(db)) do out[#out+1] = ("%s~%d~%s"):format(place, m.n, table.concat(m.starts, ".", 1, math.min(4, #m.starts))) end
    table.sort(out)
    return out
end
-- {{place, n, rank, next}}, the most clears first.
function ns.masteryList(db)
    local out = {}
    for place, m in pairs(ns.masteryBook(db)) do local rank, nextOne = ns.masteryRank(m.n); out[#out+1] = {place = place, n = m.n, rank = rank, next = nextOne} end
    table.sort(out, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.place < b.place end)
    return out
end
-- Decide 361: only a newly confirmed run counts.
local receiveRun = ns.receiveRun
function ns.receiveRun(db, record, sender, roster, now)
    ns.masteryBook(db)   -- counts the runs known before this one, once
    local kind, what, known, confirmed = receiveRun(db, record, sender, roster, now)
    record = confirmed or record
    if kind == "run" and not known and type(record.with) == "table" then
        local place, rank = ns.masteryAdd(db, record.place, record.bosses, #record.with, record.start, runParty(record.by, record.with, record.reporters))
        if rank and ns.masteryRose then pcall(ns.masteryRose, db, place, rank) end
    end
    return kind, what
end

-- Who can use this -----------------------------------------------------------------------------------------------------
-- What each class wears and wields, by the game's own item numbers: armor 1 cloth, 2 leather, 3 mail, 4 plate, 6 shield.
-- As in Classic. Mail and plate come at level 40.
local WEAR = {WARRIOR = {3, 4}, PALADIN = {3, 4}, HUNTER = {2, 3}, SHAMAN = {2, 3}, ROGUE = {2, 2}, DRUID = {2, 2}, PRIEST = {1, 1}, MAGE = {1, 1}, WARLOCK = {1, 1}}
local SHIELD = {WARRIOR = true, PALADIN = true, SHAMAN = true}
local function set(...) local out = {}; for _, n in ipairs({...}) do out[n] = true end return out end
local WIELD = {WARRIOR = set(0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 13, 15, 16, 18), PALADIN = set(0, 1, 4, 5, 6, 7, 8), HUNTER = set(0, 1, 2, 3, 6, 7, 8, 10, 13, 15, 16, 18),
    ROGUE = set(2, 3, 4, 7, 13, 15, 16, 18), PRIEST = set(4, 10, 15, 19), SHAMAN = set(0, 1, 4, 5, 10, 13, 15), MAGE = set(7, 10, 15, 19), WARLOCK = set(7, 10, 15, 19), DRUID = set(4, 5, 10, 13, 15)}
ns.USE_LEVELS = 10     -- how far above an item's level a member still finds it useful
-- item: {class, sub, slot, level}: the game's item class and kind, its slot, and the level it asks for.
-- true or false, and nil when every class can wear it or nobody can tell.
function ns.classUses(class, level, item)
    class = tostring(class or ""):upper()
    if not WEAR[class] or not item then return nil end
    if item.class == 2 then
        for _, w in pairs(WIELD) do if w[item.sub] then return WIELD[class][item.sub] == true end end
        return nil
    end
    if item.class ~= 4 or item.slot == "INVTYPE_CLOAK" or item.slot == "INVTYPE_TABARD" or item.slot == "INVTYPE_BODY" then return nil end
    if item.sub == 6 then return SHIELD[class] == true end
    if type(item.sub) ~= "number" or item.sub < 1 or item.sub > 4 then return nil end
    return WEAR[class][(level or 60) >= 40 and 2 or 1] == item.sub
end
-- Whether your class would ever put it on, at this level or later.
function ns.classEver(class, item)
    local now, later = ns.classUses(class, 1, item), ns.classUses(class, 60, item)
    if now == nil then return nil end
    return now or later
end
-- Guildmates online who could use it: {{name, class, level, wants}}, those who marked it first.
function ns.whoCanUse(db, roster, me, item)
    local out, wByLow = {}, {}
    for wn, wv in pairs(ns.pvePart(db, "wanted")) do wByLow[low(short(wn))] = wv end
    for name, m in pairs(roster) do
        local level = tonumber(m.level) or 0
        local wants = false
        local entry = wByLow[low(short(name))] or (m.display and wByLow[low(short(m.display))])
        for _, w in ipairs((entry or {}).list or {}) do if ns.sameItem(w.name, w.id, item.name, item.id) then wants = true end end
        if m.online and not ns.sameName(name, me) and level >= (item.level or 0)
            and (wants or level <= (item.level or 0) + ns.USE_LEVELS and ns.classUses(m.classFile or m.class, level, item)) then
            out[#out+1] = {name = short(name), full = m.full or name, class = m.class, level = level, wants = wants}
        end
    end
    table.sort(out, function(a, b)
        if a.wants ~= b.wants then return a.wants end
        if a.level ~= b.level then return a.level < b.level end
        return a.name < b.name
    end)
    return out
end

ns.PRACTICE_WANTED = {"mark", "guild", "run", "agree", "roll", "got"}
ns.PRACTICE_HELPING = {"join", "boss", "week"}
ns.PRACTICE_MASTERY = {"clears", "rank"}
ns.PRACTICE_PLAYTIME = {"few", "fits"}

ns.addFeature({key = "wantedgear", name = "Wanted gear", line = "Gear you mark, Worth going back, Bad luck list and Who can use this", group = "PvE", head = "Dungeons and groups"})
ns.addFeature({key = "helpinghand", name = "Helping hand", line = "Souls for joining a dungeon you have no reason to run, when a guildmate there does", group = "PvE", head = "Dungeons and groups"})
ns.addFeature({key = "mastery", name = "Dungeon mastery", line = "A guild rank for each dungeon that rises with clears. It earns no Favor", group = "PvE", head = "Dungeons and groups"})
-- Time to play stands under Tonight's pick. The version that builds the rest of it may have added the switch already.
for _, f in ipairs(ns.FEATURES) do if f.name == "Tonight's pick" then ns.TONIGHT = f.key end end
ns.TONIGHT = ns.TONIGHT or ns.addFeature({key = "tonightpick", name = "Tonight's pick", line = "Time to play: dungeons that fit 30, 60 or 90 minutes, from our own run times", group = "PvE", head = "Dungeons and groups"}).key
ns.addAlert({key = "wantgot", name = "You got an item you marked", feature = "wantedgear", group = "PvE", sound = "legendary", cooldown = 0})
ns.addAlert({key = "helping", name = "You helped a guildmate, or a guildmate helped you", feature = "helpinghand", group = "PvE", sound = "rush", cooldown = 0})
ns.addAlert({key = "helpers", name = "Thanks to last week's best helpers", feature = "helpinghand", group = "PvE", sound = "horn", cooldown = 0})
ns.addAlert({key = "mastery", name = "The guild reached a new rank in a dungeon", feature = "mastery", group = "PvE", sound = "horn", cooldown = 0})
