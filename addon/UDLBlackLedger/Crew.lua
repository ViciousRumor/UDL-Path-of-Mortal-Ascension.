local _, ns = ...

-- Better groups (0.187.0): who would tank or heal tonight, a slow run to learn a role, a tank and a healer who run well
-- together, who stays to the last boss, a fill-in for a dungeon, three dungeons to vote on, and a word of thanks after a
-- run. Nothing here invites anyone, posts in chat or awards Favor by itself. Built on Pve.lua, Group.lua and Fillin.lua.
local low = ns.lowName
local HOUR, DAY = 3600, 86400

local function clean(x, n) return (tostring(x or ""):gsub("[%c|]", " "):gsub("^%s+", ""):gsub("%s+$", ""):sub(1, n or 60)) end
local function newer(old, r) return not old or r.at > old.at end
-- A member's line that ends by itself: until when, or nil when the record says something impossible.
local function until_(r, now, most) local e = tonumber(r.ends); return e and e > now and e <= now + most and e or nil end
local function fresh(list, now) for k, x in pairs(list) do if (x.ends or 0) <= now then list[k] = nil end end return list end
ns.CREW_WORD = {Tank = "tank", Healer = "healer", Damage = "damage"}

-- Role call ----------------------------------------------------------------------------------------------------------------
ns.RANGE_ONLINE = 3              -- fewer online in a level range: no group is missed there
ns.addPveRecord("udl.role-call", {feature = "rolecall", keep = DAY, heard = "cwHeard", id = function() return "tonight" end, take = function(db, r, ctx)
    local list = fresh(ns.pvePart(db, "rolecall"), ctx.now)
    local ends = until_(r, ctx.now, DAY + HOUR)
    if not ends then return nil, "over" end
    if not newer(list[low(ctx.who)], r) then return low(ctx.who), "known" end
    list[low(ctx.who)] = {who = ctx.who, tank = r.tank == true, heal = r.heal == true, ends = ends, at = r.at}
    return low(ctx.who), "new"
end})
function ns.roleCalls(db, now)
    local out = {}
    for _, x in pairs(fresh(ns.pvePart(db, "rolecall"), now)) do if x.tank or x.heal then out[#out+1] = x end end
    table.sort(out, function(a, b) return a.who < b.who end)
    return out
end
function ns.roleOf(x) return x.tank and x.heal and "tank or heal" or x.tank and "tank" or "heal" end
-- Ten levels at a time. The highest level stands alone.
function ns.levelRange(level)
    level = math.floor(tonumber(level) or 0)
    if level >= 60 then return 60, 60 end
    local from = math.floor(level / 10) * 10
    return from, from + 9
end
local function member(roster, name)
    if roster[name] then return roster[name] end
    for k, m in pairs(roster) do if ns.sameName(k, name) then return m end end
end
ns.rosterMember = member
-- Each range with enough members online: how many tanks and healers said yes, and how many more its groups need.
function ns.roleRanges(db, roster, now)
    local by, out = {}, {}
    for _, m in pairs(roster) do
        local level = tonumber(m.level) or 0
        if m.online and level >= 10 then
            local from, to = ns.levelRange(level)
            by[from] = by[from] or {from = from, to = to, online = 0, tanks = 0, heals = 0}
            by[from].online = by[from].online + 1
        end
    end
    for _, x in ipairs(ns.roleCalls(db, now)) do
        local m = member(roster, x.who)
        local r = m and m.online and by[ns.levelRange(m.level)]
        if r then
            if x.tank then r.tanks = r.tanks + 1 end
            if x.heal then r.heals = r.heals + 1 end
            if x.tank and x.heal then r.both = (r.both or 0) + 1 end
        end
    end
    for _, r in pairs(by) do
        if r.online >= ns.RANGE_ONLINE then
            local groups = math.max(1, math.floor(r.online / 5))
            -- One member can only do one of the two.
            local both = r.both or 0
            local remT = math.max(0, groups - (r.tanks - both))
            local remH = math.max(0, groups - (r.heals - both))
            local useT = math.min(both, remT)
            local useH = math.min(both - useT, remH)
            r.tank, r.heal = remT - useT, remH - useH
            r.short = r.tank + r.heal
            out[#out+1] = r
        end
    end
    table.sort(out, function(a, b) if a.short ~= b.short then return a.short > b.short end return a.from > b.from end)
    return out
end
function ns.rangeName(r) return r.from == r.to and "Level " .. r.to or ("Level %d to %d"):format(r.from, r.to) end
function ns.rangeNeeds(r)
    local function some(n, one, many) return n == 1 and "a " .. one or n .. " " .. many end
    if r.short == 0 then return "tank and healer are there" end
    return "short of " .. (r.tank > 0 and some(r.tank, "tank", "tanks") or "") .. (r.tank > 0 and r.heal > 0 and " and " or "") .. (r.heal > 0 and some(r.heal, "healer", "healers") or "")
end
-- The same on a tracker, where the first words count.
function ns.rangeShort(r)
    local at = r.from == r.to and "level " .. r.to or ("level %d to %d"):format(r.from, r.to)
    if r.short == 0 then return "Tank and healer: " .. at end
    local want = {}
    if r.tank > 0 then want[1] = r.tank == 1 and "tank" or r.tank .. " tanks" end
    if r.heal > 0 then want[#want+1] = r.heal == 1 and "healer" or r.heal .. " healers" end
    return "Need " .. table.concat(want, ", ") .. ": " .. at
end
function ns.rangeLine(r) return ("%s, %d online: %s"):format(ns.rangeName(r), r.online, ns.rangeNeeds(r)) end

-- Good pair ----------------------------------------------------------------------------------------------------------------
ns.PAIR_RUNS = 3
ns.PAIR_KEEP = 90 * DAY
-- Finished runs with one tank and one healer: counted from the runs members report, so the count outlives that list.
function ns.pairScan(db, me)
    local book, live, n = ns.pvePart(db, "pairruns"), {}, 0
    for _, g in ipairs(db.guildRuns or {}) do
        local mine = (g.roles or {})[low(me)]
        local want = mine == "Tank" and "Healer" or mine == "Healer" and "Tank" or nil
        local over
        for _, b in ipairs(want and g.bosses or {}) do over = over or ns.isFinalBoss(g.place, b) end
        if over then
            for who, role in pairs(g.roles) do
                if role == want then
                    local x = book[who] or {n = 0, keys = {}}
                    book[who] = x
                    local began = g.first or g.start
                    local key = ns.placeKey(g.place, g.bosses) .. math.floor((began or 0) / 600)
                    live[who] = live[who] or {}
                    live[who][key] = true
                    if not (x.keys[key] or x.last and x.last == began) then
                        x.keys[key], x.last, x.n, x.role, n = began or true, began, x.n + 1, mine, n + 1
                        if ns.sameName(g.by, who) then x.name = g.by end
                        for w in pairs(g.reporters or {}) do if low(w) == who then x.name = w end end
                    end
                end
            end
        end
    end
    for who, x in pairs(book) do
        if type(x) == "table" and type(x.keys) == "table" then
            local keep = live[who]
            for k in pairs(x.keys) do
                if not (keep and keep[k]) then x.keys[k] = nil end
            end
        end
    end
    return n
end
ns.PAIR_MOST = 100   -- healers and tanks one member names
ns.addPveRecord("udl.good-pair", {feature = "rolecall", keep = 90 * DAY, heard = "cwPairHeard", id = function(r) return low(r.with) end, take = function(db, r, ctx)
    if type(r.with) ~= "string" or r.with == "" or #r.with > 40 or ns.sameName(r.with, ctx.who) or r.role ~= "Tank" and r.role ~= "Healer" then return nil, "invalid record" end
    local said = ns.pvePart(db, "pairs")
    for k, x in pairs(said) do if ctx.now - x.at > ns.PAIR_KEEP then said[k] = nil end end
    local key = low(ctx.who) .. "|" .. low(r.with)
    if not newer(said[key], r) then return key, "known" end
    local stop = r.yes ~= true and r.at or said[key] and said[key].stop or nil
    said[key] = {stop = stop, who = ctx.who, with = ns.shortName(clean(r.with, 40)), role = r.role, yes = r.yes == true, runs = math.max(0, math.min(9999, math.floor(tonumber(r.runs) or 0))), at = r.at}
    local rows = {}
    for k, x in pairs(said) do if low(x.who) == low(ctx.who) then rows[#rows+1] = {at = x.at, key = k, drop = function() said[k] = nil end} end end
    ns.newestStay(rows, ns.PAIR_MOST)
    return key, "new"
end})
function ns.pairSaid(db, a, b) return ns.pvePart(db, "pairs")[low(a) .. "|" .. low(b)] end
-- A yes stands until either of the two stops it. Then both must say yes again.
function ns.pairYes(db, a, b)
    local x, y = ns.pairSaid(db, a, b), ns.pairSaid(db, b, a)
    return x ~= nil and x.yes and x.at > (y and y.stop or 0) or false
end
function ns.isPair(db, a, b) return ns.pairYes(db, a, b) and ns.pairYes(db, b, a) and ns.pairSaid(db, a, b).role ~= ns.pairSaid(db, b, a).role end
function ns.goodPairs(db)
    local out = {}
    for _, x in pairs(ns.pvePart(db, "pairs")) do
        if x.role == "Tank" and ns.isPair(db, x.who, x.with) then out[#out+1] = {tank = x.who, healer = x.with, runs = math.max(ns.saneCount(x.runs), ns.saneCount(ns.pairSaid(db, x.with, x.who).runs))} end
    end
    table.sort(out, function(a, b) if a.runs ~= b.runs then return a.runs > b.runs end return a.tank < b.tank end)
    return out
end
-- Whom you ran well with, and where that stands: "offer", "asked" (you agreed), "asks" (they agreed), "pair" or "no".
function ns.pairMine(db, me)
    local out, no, seen = {}, ns.pvePart(db, "pairno"), {}
    local function add(who, name, role, runs)
        if seen[who] or ns.sameName(who, me) then return end
        seen[who] = true
        local a, b = ns.pairSaid(db, me, who), ns.pairSaid(db, who, me)
        local mine, theirs = ns.pairYes(db, me, who), ns.pairYes(db, who, me)
        local state = mine and theirs and "pair" or mine and "asked" or theirs and not (no[who] and no[who] >= b.at) and "asks"
            or (no[who] or a and a.stop or b and b.stop) and "no" or "offer"
        out[#out+1] = {name = name, role = a and a.role or role, runs = ns.saneCount(runs), state = state}
    end
    for who, x in pairs(ns.pvePart(db, "pairruns")) do if x.n >= ns.PAIR_RUNS then add(who, x.name or who:gsub("^%l", string.upper), x.role, x.n) end end
    for _, x in pairs(ns.pvePart(db, "pairs")) do
        if x.yes and ns.sameName(x.with, me) then add(low(x.who), x.who, x.role == "Tank" and "Healer" or "Tank", x.runs) end
        if x.yes and ns.sameName(x.who, me) then add(low(x.with), x.with, x.role, x.runs) end
    end
    table.sort(out, function(a, b) if a.runs ~= b.runs then return a.runs > b.runs end return a.name < b.name end)
    return out
end

-- Learning run -------------------------------------------------------------------------------------------------------------
ns.LEARN_HOURS = 3                -- how long a learning run that is not on the Calendar stands
ns.addPveSet({key = "learnSouls", name = "Learning run", line = "Souls for each member when a learning run is finished, once a day", choices = {0, 2, 3, 5, 10, 15, 25}, default = 10, feature = "learnrun"})
ns.addPveRecord("udl.learn-run", {feature = "learnrun", keep = 14 * DAY, heard = "cwLearnHeard", id = function() return "run" end, take = function(db, r, ctx)
    local list = fresh(ns.pvePart(db, "learn"), ctx.now)
    local key, off = low(ctx.who), r.off == true
    if off then
        if list[key] and newer(list[key], r) then list[key] = nil; return key, "off" end
        return nil, "nothing to stop"
    end
    local ends = until_(r, ctx.now, 30 * DAY)
    if not ends then return nil, "over" end
    if not ns.CREW_WORD[r.role or ""] or type(r.place) ~= "string" or r.place == "" then return nil, "invalid record" end
    if r.event ~= nil and (type(r.event) ~= "string" or #r.event > 90 or not ns.validWhen(r.starts)) then return nil, "invalid record" end
    if not newer(list[key], r) then return key, "known" end
    list[key] = {who = ctx.who, role = r.role, place = clean(r.place), event = r.event, starts = r.starts, ends = ends, at = r.at, helpers = {}}
    return key, "new"
end})
ns.addPveRecord("udl.learn-join", {feature = "learnrun", keep = 14 * DAY, heard = "cwLearnHeard", id = function(r) return low(r.to) end, take = function(db, r, ctx)
    local x = type(r.to) == "string" and fresh(ns.pvePart(db, "learn"), ctx.now)[low(r.to)]
    if not x or x.at ~= r.of then return nil, "no such run" end
    if ns.sameName(ctx.who, x.who) or r.how ~= "teach" and r.how ~= "join" and r.how ~= "out" then return nil, "invalid record" end
    local old = x.helpers[low(ctx.who)]
    if not newer(old, r) then return low(r.to), "known" end
    x.helpers[low(ctx.who)] = {who = ctx.who, how = r.how, runs = math.max(0, math.min(999, math.floor(tonumber(r.runs) or 0))), at = r.at}
    return low(r.to), r.how
end})
function ns.learnRuns(db, now)
    local out = {}
    for _, x in pairs(fresh(ns.pvePart(db, "learn"), now)) do out[#out+1] = x end
    table.sort(out, function(a, b) if (a.starts or "") ~= (b.starts or "") then return (a.starts or "") < (b.starts or "") end return a.who < b.who end)
    return out
end
function ns.learnOf(db, name, now) return fresh(ns.pvePart(db, "learn"), now)[low(name)] end
function ns.learnAt(db, event, now)
    for _, x in ipairs(ns.learnRuns(db, now)) do if x.event == event then return x end end
end
-- Who helps: those who teach first, then those who only join.
function ns.learnHelpers(x)
    local out = {}
    for _, h in pairs(x and x.helpers or {}) do if h.how ~= "out" then out[#out+1] = h end end
    table.sort(out, function(a, b) if a.how ~= b.how then return a.how == "teach" end return a.who < b.who end)
    return out
end
function ns.learnTeacher(x) local h = ns.learnHelpers(x)[1]; return h and h.how == "teach" and h or nil end
function ns.learnLine(x) return ("%s learns %s in %s"):format(x.who, ns.CREW_WORD[x.role], x.place) end
-- How often this member finished a place in a role, by the runs this addon knows of.
function ns.roleRuns(db, me, place, role)
    local n = 0
    for _, rc in ipairs(ns.runs(db).list) do
        local over = false
        if ns.placeKey(rc.place, rc.bosses) == ns.placeKey(place) and rc.role == role then for _, b in ipairs(rc.bosses) do over = over or ns.isFinalBoss(place, b) end end
        if over then n = n + 1 end
    end
    return n
end
-- The learning run a group is on: the learner and one who teaches are both in it, and the place fits once inside.
function ns.learnIn(db, names, place, now, bosses)
    local here = {}
    for _, n in ipairs(names) do here[low(n)] = true end
    for _, x in ipairs(ns.learnRuns(db, now)) do
        if here[low(x.who)] and (not place or ns.placeKey(place, bosses) == ns.placeKey(x.place)
            or (not (bosses and #bosses > 0) and ns.dungeonCouldBe and ns.dungeonCouldBe(place, ns.placeKey(x.place)))) then
            for _, h in ipairs(ns.learnHelpers(x)) do if h.how == "teach" and here[low(h.who)] then return x, h end end
        end
    end
end

-- Stay or go, and agreeing to go slow: said inside the group, and gone with it. ----------------------------------------------
--   SG:number:1 to stay, 0 to go:dungeon~boss     SL:number:1
function ns.goText(token, stay, place, boss)
    local function plain(x) return (clean(x):gsub("~", "")) end
    return ("SG:%d:%d:%s~%s"):format(token, stay and 1 or 0, plain(place), plain(boss))
end
function ns.goRead(text)
    local token, stay, place, boss = tostring(text):match("^SG:(%d+):([01]):([^~]*)~([^~]*)$")
    if not token then return nil end
    return {token = tonumber(token), stay = stay == "1", place = clean(place), boss = clean(boss)}
end
function ns.slowText(token) return ("SL:%d:1"):format(token) end
function ns.slowRead(text) return tonumber(tostring(text):match("^SL:(%d+):1$")) end
function ns.goWords(x)
    if x.stay then return x.boss ~= "" and ("came for %s, stays to the end"):format(x.boss) or "stays to the end" end
    return x.boss ~= "" and ("leaves after %s"):format(x.boss) or "may leave early"
end
-- list: {{name, stay, boss}}. One line for the tracker.
function ns.goLine(list)
    local stay, leave = 0, {}
    for _, x in ipairs(list) do if x.stay then stay = stay + 1 else leave[#leave+1] = x end end
    if #list == 0 then return "Nobody marked it yet" end
    if #leave == 0 then return stay == 1 and "1 stays to the end" or ("%d stay to the end"):format(stay) end
    if #leave == 1 then return ("%s %s"):format(leave[1].name, ns.goWords(leave[1])) end
    return ("%d stay, %d leave early"):format(stay, #leave)
end

-- Dungeon fill-in: Raid fill-ins, for a dungeon. No raid ID there, but a level range, and the boss that is next. --------------
function ns.fillDungeon(place) local p = ns.placeKey(place); return ns.DUNGEON_BOSSES[p] and p or nil end
function ns.fillRange(place)
    local r = ns.DUNGEON_LEVELS[ns.fillDungeon(place) or ""]
    if r then return r[1], r[2] end
end
-- Who asked tells the group, so nobody asks twice.   SF:number:1
function ns.fillSaid(token, text)
    if text then return tonumber(tostring(text):match("^SF:(%d+):1$")) end
    return ("SF:%d:1"):format(token)
end
-- ns.fillExtra: set by the panel. Returns what an ask from this group says besides: the next boss and the group's leader.
local buildFill, receiveFill, fillLine, fillWhisper = ns.buildFill, ns.receiveFill, ns.fillLine, ns.fillWhisper
function ns.buildFill(me, kind, place, role, id, now)
    local json = buildFill(me, kind, place, role, id, now)
    if kind ~= "ask" or not (ns.fillExtra and ns.fillDungeon(place)) then return json end
    local boss, lead = ns.fillExtra(place)
    local from, to = ns.fillRange(place)
    return json:sub(1, -2) .. ',"next":' .. ns.quote(boss or "") .. ',"from":' .. (from or 0) .. ',"to":' .. (to or 0) .. ',"lead":' .. ns.quote(lead or "") .. "}"
end
function ns.receiveFill(db, record, sender, roster, now)
    -- The one who steps outside asks. The yes goes to them and to the group's leader, who invites.
    local m = ns.fillBook(db).mine
    if record.kind == "yes" and record.lead == true and m and ns.fillDungeon(m.place) and ns.samePlace(m.place, record.place) and roster[sender] then
        local from, to = ns.fillRange(m.place)
        local lvl = tonumber(roster[sender].level) or 0
        local roleWanted = false
        for _, g in ipairs(m.gone or {}) do if type(g) == "table" and g.role == record.role then roleWanted = true; break end end
        for _, r in ipairs(m.needs or {}) do if r == record.role then roleWanted = true; break end end
        if roleWanted and (not from or lvl <= 0 or (lvl >= from and (not to or lvl <= to + 5))) then
            m.asked[low(sender)] = m.asked[low(sender)] or ns.shortName(sender)
        end
    end
    local kind, what = receiveFill(db, record, sender, roster, now)
    if kind and type(what) == "table" and what.kind == "ask" and ns.fillDungeon(what.place) then
        local a = ns.fillBook(db).asks[low(what.by)]
        local boss, lead = clean(record.next), clean(record.lead, 40)
        local from, to = tonumber(record.from) or 0, tonumber(record.to) or 0
        a.next, a.lead = boss ~= "" and boss or nil, lead ~= "" and lead or nil
        if from > 0 and to >= from and to <= 100 then a.from, a.to = math.floor(from), math.floor(to) end
        what.next, what.from, what.to = a.next, a.from, a.to
    end
    return kind, what
end
function ns.fillLine(r)
    if not r.dungeon then return fillLine(r) end
    return ("%s, level %d %s%s"):format(r.name, r.level, r.class ~= "" and r.class or "member", r.addon and "" or ", no Black Ledger")
end
function ns.fillWhisper(place, role, state)
    local text = fillWhisper(place, role, state)
    local boss = ns.fillExtra and ns.fillDungeon(place) and ns.fillExtra(place)
    return boss and text .. (" Next boss: %s."):format(boss) or text
end
function ns.fillAbout(boss, from, to)
    local out = {}
    if boss then out[1] = "Next boss: " .. boss end
    if from then out[#out+1] = ("Level %d to %d"):format(from, to) end
    return #out > 0 and table.concat(out, ". ") or nil
end
-- Who can come to a dungeon: online, in its level range, of a class that can do the role. Same rows as ns.fillList.
function ns.fillDungeonList(db, roster, o)
    local from, to = ns.fillRange(o.place)
    local out = {}
    for rname, m in pairs(roster) do
        local name, level = ns.shortName(rname), tonumber(m.level) or 0
        if m.online and low(name) ~= low(o.me) and not o.group[low(name)] and level >= (from or 1) and level <= (to or 100) then
            local role
            for _, r in ipairs(o.needs) do if not role and ns.classCan(m.classFile or m.class, r) then role = r end end
            if role then out[#out+1] = {name = name, class = m.class or "", level = level, role = role, state = "free", dungeon = true, addon = o.can == nil or o.can(name) == true} end
        end
    end
    table.sort(out, function(a, b) if a.addon ~= b.addon then return a.addon end return a.name < b.name end)
    return out
end

-- Tonight's pick -----------------------------------------------------------------------------------------------------------
ns.PICK_SHOW = 3
ns.PICK_VOTES = 2                 -- votes a dungeon needs before a group starts from it
ns.addPveRecord("udl.tonight-vote", {feature = "tonightpick", keep = DAY, heard = "cwHeard", id = function() return "vote" end, take = function(db, r, ctx)
    local list = fresh(ns.pvePart(db, "picks"), ctx.now)
    local ends = until_(r, ctx.now, DAY + HOUR)
    if not ends then return nil, "over" end
    if type(r.place) ~= "string" or r.place ~= "" and not ns.DUNGEON_BOSSES[r.place] then return nil, "no such dungeon" end
    if not newer(list[low(ctx.who)], r) then return low(ctx.who), "known" end
    list[low(ctx.who)] = {who = ctx.who, place = r.place, ends = ends, at = r.at}
    return low(ctx.who), "new"
end})
ns.addPveRecord("udl.tonight-start", {feature = "tonightpick", keep = 2 * HOUR, heard = "cwPickHeard", id = function(r) return r.place end, take = function(db, r, ctx)
    local list = fresh(ns.pvePart(db, "pickstarts"), ctx.now)
    local ends = until_(r, ctx.now, DAY + HOUR)
    if not ends or not ns.DUNGEON_BOSSES[r.place or ""] then return nil, "over" end
    if not newer(list[r.place], r) then return r.place, "known" end
    list[r.place] = {who = ctx.who, ends = ends, at = r.at}
    return r.place, "new"
end})
function ns.pickVotes(db, now)
    local out = {}
    for _, x in pairs(fresh(ns.pvePart(db, "picks"), now)) do
        if x.place ~= "" then out[x.place] = out[x.place] or {}; table.insert(out[x.place], x.who) end
    end
    for _, l in pairs(out) do table.sort(l) end
    return out
end
-- Dungeons that suit your level: those with votes first, then those that fit the most members online.
function ns.tonight(db, roster, level, now)
    local votes, starts, out = ns.pickVotes(db, now), fresh(ns.pvePart(db, "pickstarts"), now), {}
    for place, range in pairs(ns.DUNGEON_LEVELS) do
        if level >= range[1] and level <= range[2] then
            local x = {place = place, from = range[1], to = range[2], fit = 0, who = votes[place] or {}, start = starts[place]}
            x.votes = #x.who
            for _, m in pairs(roster) do local l = tonumber(m.level) or 0; if m.online and l >= range[1] and l <= range[2] then x.fit = x.fit + 1 end end
            out[#out+1] = x
        end
    end
    -- Equal ones take turns: another order each day, the same for everyone.
    local day = tonumber((ns.dayKey(now):gsub("%D", ""))) or 0
    local function turn(place) local n = day; for i = 1, #place do n = (n * 31 + place:byte(i)) % 65521 end return n end
    table.sort(out, function(a, b)
        if a.votes ~= b.votes then return a.votes > b.votes end
        if a.fit ~= b.fit then return a.fit > b.fit end
        local x, y = turn(a.place), turn(b.place)
        if x ~= y then return x < y end
        return a.place < b.place
    end)
    while #out > ns.PICK_SHOW do table.remove(out) end
    return out
end
function ns.pickBy(db, name, now) local x = fresh(ns.pvePart(db, "picks"), now)[low(name)]; return x and x.place ~= "" and x.place or nil end

-- Word of thanks -----------------------------------------------------------------------------------------------------------
-- The thanks itself is Social.lua's: it goes to one member alone. Their addon then tells the guild the counts, never who.
ns.THANKS = {{key = "alive", name = "Kept us alive", short = "kept us alive"}, {key = "taught", name = "Taught well", short = "taught well"}, {key = "fun", name = "Kept it fun", short = "kept it fun"}}
ns.THANKS_WAIT = 1800             -- how long after a run you are asked
ns.addPveRecord("udl.thanks-count", {feature = "wordthanks", keep = 365 * DAY, heard = "cwHeard", id = function() return "count" end, take = function(db, r, ctx)
    local all = ns.pvePart(db, "thankcount")
    if not newer(all[low(ctx.who)], r) then return low(ctx.who), "known" end
    local x = {at = r.at}
    for _, t in ipairs(ns.THANKS) do
        local n = tonumber(r[t.key])
        if not n or n < 0 or n > 99999 or n ~= math.floor(n) then return nil, "invalid record" end
        x[t.key] = n
    end
    all[low(ctx.who)] = x
    return low(ctx.who), "new"
end})
-- One came in. The same two count once a day. Returns the kind when it counts.
function ns.thanksGot(db, from, reason, now)
    local kind
    for _, t in ipairs(ns.THANKS) do if t.name == reason then kind = t end end
    if not kind then return nil end
    local got = ns.pvePart(db, "thankgot")
    got.days = type(got.days) == "table" and got.days or {}
    if got.days[low(from)] == ns.dayKey(now) then return nil, kind end
    got.days[low(from)] = ns.dayKey(now)
    got[kind.key] = (tonumber(got[kind.key]) or 0) + 1
    return kind
end
function ns.thanksLine(db, name)
    local x = ns.pvePart(db, "thankcount")[low(name)]
    local out = {}
    for _, t in ipairs(ns.THANKS) do if x and (x[t.key] or 0) > 0 then out[#out+1] = t.short .. " " .. x[t.key] end end
    return #out > 0 and "Thanked: " .. table.concat(out, ", ") or nil
end

-- Switches, alerts and what practice walks through ----------------------------------------------------------------------------
ns.PRACTICE_ROLECALL = {"short", "said"}
ns.PRACTICE_GOODPAIR = {"offer", "agreed", "stopped"}
ns.PRACTICE_LEARNRUN = {"post", "teach", "slow", "boss", "asked"}
ns.PRACTICE_STAYGO = {"form", "marks", "leave"}
ns.PRACTICE_DUNGEONFILL = {"left", "yes", "inside", "asked"}
ns.PRACTICE_TONIGHT = {"three", "votes", "started"}
ns.PRACTICE_THANKS = {"after", "thanked", "again"}

ns.FEATURE_BY.learnrun.line = "A slow run with a practiced member, and one to ask on your first raid"
ns.FEATURE_BY.grouppace.line = "How fast the group goes, by its slowest pick, and who stays for which boss"
ns.FEATURE_BY.fillins.line = "Who can take an empty place, by role and level, with one Ask all"
ns.addFeature({key = "rolecall", name = "Role call", line = "Say you would tank or heal tonight, and see a tank and healer who play well", group = "PvE", head = "Dungeons and groups"})
ns.addFeature({key = "wordthanks", name = "Word of thanks", line = "After a run, thank one person. The Guild Roster shows the counts, never who sent it", group = "PvE", head = "Dungeons and groups"})
-- 0.186.0 may have made this switch for Time to play. Then the two share it.
ns.PICK_KEY = "tonightpick"
for _, f in ipairs(ns.FEATURES) do if f.name == "Tonight's pick" then ns.PICK_KEY = f.key end end
ns.addFeature({key = ns.PICK_KEY, name = "Tonight's pick", line = "Three dungeons that suit who is online. One tap votes for a group start", group = "PvE", head = "Dungeons and groups"})
ns.PVE_RECORDS["udl.tonight-vote"].feature, ns.PVE_RECORDS["udl.tonight-start"].feature = ns.PICK_KEY, ns.PICK_KEY
ns.addAlert({key = "goodpair", name = "A tank or healer you run well with: be a pair, or they agreed", feature = "rolecall", group = "PvE", sound = "rush", cooldown = 0})
ns.addAlert({key = "learnrun", name = "A learning run needs you, a member helps with yours, or it paid", feature = "learnrun", group = "PvE", sound = "rush", cooldown = 0})
ns.addAlert({key = "tonightpick", name = "A group starts for the dungeon you voted for", feature = ns.PICK_KEY, group = "PvE", sound = "horn", cooldown = 0})
ns.addAlert({key = "wordthanks", name = "Word of thanks, with its box after a run", feature = "wordthanks", group = "PvE", sound = "rush", cooldown = 0})
ns.EVENT_PARTS = ns.EVENT_PARTS or {}
table.insert(ns.EVENT_PARTS, "cwEventRows")
