local _, ns = ...

-- Raid loot rules (0.181.0). Inner Council picks one rule for a raid on the Calendar. The addon says who should get an
-- item and writes down who got what, when and why. It never hands anything out.
-- One book holds all four rules and the raid points. Its lines are only ever added: a correction is a new line.

ns.RAID_RULES = {
    {key = "sr", name = "Soft Reserve", line = "only those who reserved an item roll"},
    {key = "srb", name = "Soft Reserve with bonus", line = "reservers roll, with a bonus for each raid missed"},
    {key = "dkp", name = "DKP", line = "raid points for coming and for bosses, spent on items"},
    {key = "lc", name = "Loot Council", line = "the Officers in the raid vote in private"},
    {key = "souls", name = "Souls roll", line = "pay Souls to roll, and the highest roll wins. Only the winner pays"},
}
ns.RAID_RULE_BY = {}
for i, r in ipairs(ns.RAID_RULES) do r.i = i; ns.RAID_RULE_BY[r.key] = r end
ns.RAID_EARLY, ns.RAID_LATE = 60, 600   -- minutes before and after its start in which a raid is tonight's

ns.addPveSet({key = "sr-items", name = "Soft Reserve: items each", line = "How many items a member may reserve for one raid", choices = {1, 2, 3, 4, 5}, default = 1, feature = "raidloot"})
ns.addPveSet({key = "sr-bonus", name = "Soft Reserve: bonus", line = "Added to a roll for each past raid you reserved the item and did not get it", choices = {5, 10, 15, 20, 25, 50}, default = 10, feature = "raidloot"})
ns.addPveSet({key = "roll-souls", name = "Souls roll: an item", line = "Souls a member pays to roll on a raid item. Only the winner pays", choices = {0, 25, 50, 75, 100, 150, 200}, default = 100, feature = "raidloot"})
ns.addPveSet({key = "roll-top", name = "Souls roll: a top item", line = "Souls for an item the leader marks as a top item", choices = {0, 50, 100, 150, 200, 250, 300, 400, 500}, default = 250, feature = "raidloot"})
ns.ROLL_HOLD = 12 * 3600     -- Souls paid for a roll return after this long with no word of who won
ns.addPveSet({key = "dkp-come", name = "DKP: for attending", line = "Raid points for each member at the raid", choices = {5, 10, 15, 20, 25, 50, 100}, default = 10, feature = "raidloot"})
ns.addPveSet({key = "dkp-boss", name = "DKP: for a boss", line = "Raid points for each member when a boss is down", choices = {0, 1, 2, 5, 10, 20, 25, 50}, default = 5, feature = "raidloot"})
ns.addPveSet({key = "dkp-item", name = "DKP: price of an item", line = "Raid points an item costs. It can be changed for one item as it is given", choices = {5, 10, 20, 25, 30, 40, 50, 75, 100}, default = 20, feature = "raidloot"})

-- 0.252.0: the loot charter, left to Inner Council by the owner. Each starts at what the addon did before.
-- names with words: a number that has a word of its own for 0.
ns.PTS_NAMES = {"raid points", "Guild Points", "Bone Points", "Grave Points", "loot points"}
ns.addPveSet({key = "dkp-name", name = "DKP: name of the points", line = "What the raid points are called. They are never Favor", choices = {1, 2, 3, 4, 5}, default = 1, feature = "raidloot", names = {"Raid points", "Guild Points", "Bone Points", "Grave Points", "Loot points"}})
ns.addPveSet({key = "dkp-cap", name = "DKP: most a member can hold", line = "Counts from the next points given. Nobody loses points they hold", choices = {0, 20, 30, 40, 50, 75, 100, 150, 200, 300}, default = 0, feature = "raidloot", words = "%s", names = {[0] = "No cap"}})
ns.addPveSet({key = "dkp-fade", name = "DKP: points lost each week", line = "Part of the unused points, from the next points given", choices = {0, 5, 10, 15, 20, 25, 50}, default = 0, feature = "raidloot", words = "%s%%", names = {[0] = "None"}})
-- What the guild calls its raid points. start: at the start of a line.
function ns.ptsWord(db, start)
    local word = ns.PTS_NAMES[ns.pveNum(db, "dkp-name")] or ns.PTS_NAMES[1]
    return start and word:sub(1, 1):upper() .. word:sub(2) or word
end
ns.LOOT_EDGES = {[0] = "No edge", "Rank breaks a tie", "Members before guests"}
ns.addPveSet({key = "loot-edge", name = "Loot: guild rank", line = "What rank does for a raid item. Locked with the raid's loot rule", choices = {0, 1, 2}, default = 0, feature = "raidloot", names = ns.LOOT_EDGES})
ns.LOOT_MATS = {[0] = "Not chosen", "Rolled at the end", "Guild bank", "Loot master decides"}
ns.addPveSet({key = "loot-mats", name = "Loot: crafting materials", line = "Where materials from a raid go. Shown on the raid. Locked with its loot rule", choices = {0, 1, 2, 3}, default = 0, feature = "raidloot", names = ns.LOOT_MATS})

local low = ns.lowName
local function isRule(r) return r == "sr" or r == "srb" end
ns.reserveRule = isRule

function ns.raidRuleLine(r)
    local def = r and ns.RAID_RULE_BY[r.rule]
    if not def then return nil end
    return def.name .. (isRule(r.rule) and (", " .. ns.plural(r.n, "item") .. " each") or "") .. ": " .. def.line
end

-- The rule of a raid. Before the start it may change freely. After, a change is marked and told to all.
ns.addPveRecord("udl.raid-rule", {feature = "raidloot", council = true, keep = 60 * 86400, heard = "rlRuleHeard", id = function(r) return r.event end, take = function(db, r, ctx)
    local n, bonus = tonumber(r.n), tonumber(r.bonus)
    if not (type(r.event) == "string" and #r.event <= 90 and ns.RAID_RULE_BY[r.rule] and n and n >= 1 and n <= 10 and bonus and bonus >= 0 and bonus <= 100
        and ns.validWhen(r.when) and ns.validWhen(r.starts) and type(r.title) == "string" and type(r.org) == "string") then return nil, "invalid loot rule" end
    local rules = ns.pvePart(db, "rules")
    local old = rules[r.event]
    if old and old.at >= r.at then return r.event, "known" end
    local e = db.events and db.events[r.event]
    local starts = e and e.startsAt or r.starts
    local late = r.when >= starts
    local same = old and old.rule == r.rule and old.n == n and old.bonus == bonus
    local new = {rule = r.rule, n = n, bonus = bonus, by = ctx.who, at = r.at, when = r.when, late = late or nil, title = r.title:sub(1, 100),
        place = tostring(r.place or ""):sub(1, 80), starts = starts, org = r.org, log = old and old.log or {}}
    -- 0.231.0: a Souls roll keeps the two prices of the day it was picked.
    local function price(v) v = tonumber(v); return v and v >= 0 and v <= 10000 and math.floor(v) or nil end
    new.price, new.top = price(r.price), price(r.top)
    if old and not same then new.log[#new.log+1] = {rule = old.rule, n = old.n, by = old.by, when = old.when} end
    rules[r.event] = new
    return r.event, same and "known" or late and "late" or old and "changed" or "new"
end})
function ns.raidRule(db, event) return db and type(db.pve) == "table" and db.pve.rules and db.pve.rules[event or ""] or nil end
-- One line when the rule changed after the start.
function ns.raidLateLine(r)
    local last = r and r.log[#r.log]
    if not (r and r.late) then return nil end
    return ("Changed after the start by %s at %s"):format(r.by, r.when:sub(12)) .. (last and ". It was " .. ns.RAID_RULE_BY[last.rule].name or "")
end
-- The raid with a rule that is on now: from an hour before its start until ten hours after.
-- 0.252.0: with two in one evening, the one `who` leads or signed up for comes first, then the later one.
function ns.raidInTime(db, id, now)
    local r, e = ns.raidRule(db, id), db.events and db.events[id]
    local gap = r and ns.whenToMinutes(now) - ns.whenToMinutes(r.starts)
    return r ~= nil and gap >= -ns.RAID_EARLY and gap <= ns.RAID_LATE and not (e and e.cancelled)
end
function ns.raidTonight(db, now, who)
    local best, bestMine
    for id, r in pairs(ns.pvePart(db, "rules")) do
        if ns.raidInTime(db, id, now) then
            local mine = who ~= nil and (ns.sameName(r.org, who) or ns.huntSigned(db, id, who) == "Coming")
            local old = best and ns.raidRule(db, best).starts
            if not best or mine and not bestMine or mine == bestMine and (r.starts > old or r.starts == old and id < best) then best, bestMine = id, mine end
        end
    end
    return best, best and ns.raidRule(db, best), bestMine
end

-- Reserves: a member's own, made before the start. Everyone sees them.
ns.addPveRecord("udl.raid-reserve", {feature = "raidloot", keep = 45 * 86400, heard = "rlHeard", id = function(r) return r.event end, take = function(db, r, ctx)
    if not (type(r.event) == "string" and type(r.items) == "table" and #r.items <= 10 and ns.validWhen(r.when)) then return nil, "invalid reserve" end
    local rule = ns.raidRule(db, r.event)
    if rule and r.when >= rule.starts then return nil, "The raid has started, so reserves are closed" end
    local items = {}
    for i, x in ipairs(r.items) do
        if type(x) ~= "table" or type(x.i) ~= "string" or x.i == "" then return nil, "invalid reserve" end
        items[i] = {item = x.i:sub(1, 60), id = tonumber(x.id)}
    end
    local all = ns.pvePart(db, "reserves")
    all[r.event] = all[r.event] or {}
    local old = all[r.event][low(ctx.who)]
    if old and old.at >= r.at then return r.event, "known" end
    all[r.event][low(ctx.who)] = {who = ctx.who, items = items, when = r.when, at = r.at}
    return r.event, "new"
end})
-- What a member reserved for a raid, cut to what its rule allows and only when it was made in time.
function ns.reservesOf(db, event, who)
    local rule, all = ns.raidRule(db, event), ns.pvePart(db, "reserves")[event] or {}
    local r = all[low(who)]
    if not (rule and isRule(rule.rule) and r and r.when < rule.starts) then return {} end
    local out = {}
    for i = 1, math.min(rule.n, #r.items) do out[i] = r.items[i] end
    return out
end
-- item -> who reserved it, most wanted first: {item, id, who = {names}}.
function ns.reserveList(db, event)
    local out = {}
    for _, r in pairs(ns.pvePart(db, "reserves")[event] or {}) do
        for _, x in ipairs(ns.reservesOf(db, event, r.who)) do
            local found
            for _, o in ipairs(out) do if ns.sameItem(o.item, o.id, x.item, x.id) then found = o end end
            if not found then found = {item = x.item, id = x.id, who = {}}; out[#out+1] = found end
            local twice = false
            for _, n in ipairs(found.who) do twice = twice or n == r.who end
            if not twice then found.who[#found.who+1] = r.who end
        end
    end
    for _, o in ipairs(out) do table.sort(o.who) end
    table.sort(out, function(a, b) if #a.who ~= #b.who then return #a.who > #b.who end return a.item < b.item end)
    return out
end

-- The raid book ------------------------------------------------------------------------------------------------------
-- Each writer has one numbered list: book key -> {by, lines}. The number shows at once when a line is missing.
-- Lines: k = "come" {who, pts}, "boss" {boss, who, pts}, "item" {item, id, to, why, pts, rule}, "give" {who, pts, why},
-- "fix" {ob, of, why}: line `of` of book `ob` no longer counts.
local KINDS = {come = true, boss = true, item = true, give = true, fix = true}
local function bookKey(by, b) return low(by) .. "|" .. b end
function ns.raidBooks(db) return ns.pvePart(db, "books") end
function ns.myRaidBook(db, me, now)
    local p = ns.pve(db)
    p.myBook = p.myBook or now   -- a new file starts a new book, so its first line is never taken for an old one
    return bookKey(me, p.myBook), p.myBook
end
-- 0.252.0: a line that gives points carries the cap and the weekly loss of that moment, so a later change never
-- touches the past and every member counts the same.
local GIVES = {come = true, boss = true, give = true}
function ns.dkpStamp(db, f)
    if not GIVES[f.k] then return f end
    local cap, fade = ns.pveNum(db, "dkp-cap"), ns.pveNum(db, "dkp-fade")
    f.cap, f.fade = cap > 0 and cap or nil, fade > 0 and fade or nil
    return f
end
local function stamp(r, key, most)
    local v = GIVES[r.k] and tonumber(r[key])
    return v and v >= 1 and v <= most and v == math.floor(v) and v or nil
end
local function clean(x) return tostring(x or ""):gsub("[%c|]", " "):sub(1, 120) end
local function words(x) return (type(x) == "string" or type(x) == "number") and clean(x) or nil end
local function whole(v, least, most) v = tonumber(v); return v and v >= least and v <= most and v == math.floor(v) and v or nil end
-- 0.252.0: raids whose lines were refused here, by writer. Their rule or their loot job may still come, and then the lines
-- are asked for once more. Kept in memory: the ask at login covers the rest.
ns.raidMiss = {}
local function miss(who, event)
    local m = ns.raidMiss[low(who)] or {n = 0, events = {}}
    ns.raidMiss[low(who)] = m
    if m.n < 10 and not m.events[event] then m.n, m.events[event] = m.n + 1, true end
end
function ns.raidMissed(event)
    local hit = false
    for _, m in pairs(ns.raidMiss) do if m.events[event] then m.n, m.events[event], hit = m.n - 1, nil, true end end
    return hit
end
-- A line only Inner Council may write, whatever the raid's rule.
local function councilLine(r, key)
    return not (r.k == "item" or r.k == "fix") or (tonumber(r.pts or 0) or 1) ~= 0 or r.k == "item" and not isRule(r.rule) or r.k == "fix" and r.ob ~= key
end
-- A writer outside Inner Council: only what a Soft Reserve gave out, as its organizer or with its loot job. The rule kept
-- here decides, never what the line says of itself. Gives back why not, or "gap" for a correction ahead of its line.
local function memberMay(db, r, ctx, key, n)
    if councilLine(r, key) then return "only Inner Council writes this" end
    local rule = ns.raidRule(db, r.event)
    if not (rule and isRule(rule.rule) and (ns.sameName(rule.org, ctx.who) or ns.raidJob(db, r.event, ctx.who, "loot"))) then
        miss(ctx.who, r.event)
        return "only the raid's leader or Inner Council writes this"
    end
    local books = ns.raidBooks(db)
    if r.k == "fix" then
        local of, book = whole(r.of, 1, n - 1), books[key]
        if not of then return "only your own lines" end
        local l = book and (book.lines[of] or book.wait[of])
        if not l then return "gap" end
        if l.k ~= "item" or l.event ~= r.event then return "only your own items of that raid" end
    end
    if not books[key] then
        local many = 0
        for _, b in pairs(books) do if ns.sameName(b.by, ctx.who) then many = many + 1 end end
        if many >= 20 then return "too many loot books" end
    end
end
-- relay: the line came from another Officer, so it only fills a number that is still empty.
local function takeLine(db, r, ctx, relay)
    local n, b, at, pts = whole(r.n, 1, 1e6), whole(r.b, 0, 1e14), tonumber(r.at), tonumber(r.pts)
    if not (n and b and at and at >= 0 and at <= ctx.now + 600 and KINDS[r.k] and type(r.event) == "string" and #r.event <= 90 and type(r.day) == "string" and #r.day <= 10)
        or pts and not (pts > -1e9 and pts < 1e9) then return nil, "invalid loot line" end
    local key = bookKey(ctx.who, b)
    local books = ns.raidBooks(db)
    local book = books[key]
    if book and (n <= #book.lines or relay and book.wait[n]) then return key, "known" end
    local who = {}
    if r.who ~= nil then
        if type(r.who) ~= "table" or #r.who > 80 then return nil, "invalid loot line" end
        for i, x in ipairs(r.who) do
            if type(x) ~= "string" then return nil, "invalid loot line" end
            who[i] = clean(x):sub(1, 40)
        end
    end
    if ctx.rank ~= "Inner Council" then
        local why = memberMay(db, r, ctx, key, n)
        if why == "gap" then return key, "gap" end
        if why then return nil, why end
    end
    if not book then book = {by = ctx.who, b = b, lines = {}, wait = {}}; books[key] = book end
    book.wait[n] = {k = r.k, event = r.event, day = r.day, place = (words(r.place) or ""):sub(1, 80), at = math.floor(at), who = #who > 0 and who or nil, pts = pts, item = words(r.item),
        id = whole(r.id, 0, 1e12), to = words(r.to), why = words(r.why), boss = words(r.boss), rule = type(r.rule) == "string" and r.rule:sub(1, 10) or nil,
        ob = type(r.ob) == "string" and r.ob:sub(1, 60) or nil, of = whole(r.of, 1, 1e6), cap = stamp(r, "cap", 10000), fade = stamp(r, "fade", 100)}
    local added = 0
    while book.wait[#book.lines + 1] do
        local i = #book.lines + 1
        book.lines[i], book.wait[i], added = book.wait[i], nil, added + 1
    end
    ns.raidBookV = (ns.raidBookV or 0) + 1
    return key, added > 0 and "new" or "gap"
end
local function takeLines(db, list, ctx, relay)
    local new
    for _, l in ipairs(list) do
        if type(l) == "table" then
            local key, what = takeLine(db, l, ctx, relay)
            if key and what == "new" then new = true end
        end
    end
    return "lines", new and "new" or "known"
end
ns.addPveRecord("udl.raid-line", {feature = "raidloot", heard = "rlLineHeard", take = takeLine})
ns.addPveRecord("udl.raid-lines", {feature = "raidloot", heard = "rlHeard", take = function(db, r, ctx)
    if type(r.list) ~= "table" then return nil, "invalid loot lines" end
    return takeLines(db, r.list, ctx)
end})
-- 0.252.0, the owner's decision: Inner Council passes on the book of a writer who left the guild or is no Officer now.
-- name and b: whose book. The lines keep the writer's name. A writer who is an Officer now sends their own.
local function isCouncil(roster, name)
    for n, m in pairs(roster) do if low(n) == low(name) and m.rank == "Inner Council" then return true end end
    return false
end
ns.addPveRecord("udl.raid-relay", {feature = "raidloot", council = true, heard = "rlHeard", take = function(db, r, ctx)
    local name, b = r.name, whole(r.b, 0, 1e14)
    if not (type(name) == "string" and #name <= 40 and name:find("^[^%s%c|%-]+$") and b and type(r.list) == "table") then return nil, "invalid loot lines" end
    if isCouncil(ctx.roster, name) then return nil, "that Officer sends their own lines" end
    if ns.sameName(name, ctx.me) and ns.pve(db).myBook == b then return nil, "my own book" end
    local list = {}
    for i, l in ipairs(r.list) do if type(l) == "table" then l.b = b; list[#list+1] = l end end
    return takeLines(db, list, {who = name, rank = "Inner Council", now = ctx.now}, true)
end})
-- Who answers for those writers: one Officer online, by name. Each ask carries a turn, one higher than the last, so an
-- Officer without the addon, or with fewer lines, is followed by the next one at the next ask. Older versions send none.
function ns.raidRelayer(roster, asker, turn)
    turn = whole(turn, 0, 1e9)
    local names = {}
    for name, m in pairs(roster) do if m.rank == "Inner Council" and m.online and low(name) ~= low(asker) then names[#names+1] = low(name) end end
    table.sort(names)
    return turn and names[1] and names[turn % #names + 1] or nil
end
-- How many lines of a book an ask says are there. Any other kind of value counts as none.
function ns.raidHas(have, key) return type(have) == "table" and whole(have[key], 0, 1e6) or 0 end
local function linesFrom(book, from, max)
    local out = {}
    for i = from, book and #book.lines or 0 do
        if #out >= max then break end
        local r = {n = i, b = book.b}
        for k, v in pairs(book.lines[i]) do r[k] = v end
        out[#out+1] = r
    end
    return out
end
-- What to pass on for an ask: {name, b, list}, oldest book first, at most `max` lines in all.
function ns.raidRelay(db, roster, have, max)
    local keys, out, left, books = {}, {}, max, ns.raidBooks(db)
    for key, book in pairs(books) do if #book.lines > ns.raidHas(have, key) and not isCouncil(roster, book.by) then keys[#keys+1] = key end end
    table.sort(keys, function(x, y) if books[x].b ~= books[y].b then return books[x].b < books[y].b end return x < y end)
    for _, key in ipairs(keys) do
        if left < 1 then break end
        local list = linesFrom(books[key], ns.raidHas(have, key) + 1, left)
        left = left - #list
        out[#out+1] = {name = books[key].by, b = books[key].b, list = list}
    end
    return out
end
-- What a member's addon already has: book key -> number of lines. Those with more answer that member alone.
ns.addPveRecord("udl.raid-ask", {feature = "raidloot", heard = "rlAskHeard", take = function(db, r)
    if type(r.have) ~= "table" then return nil, "invalid ask" end
    return "ask", r.have
end})
function ns.raidHave(db)
    local out = {}
    for key, b in pairs(ns.raidBooks(db)) do out[key] = #b.lines end
    return out
end
-- The next line of my book, as fields for a record.
function ns.raidLineFields(db, me, now, f)
    local key, b = ns.myRaidBook(db, me, now)
    local book = ns.raidBooks(db)[key]
    f.n, f.b = (book and #book.lines or 0) + 1, b
    return f, key
end
-- My lines from number `from` on, as records, at most `max` of them. member: I am no Officer now, so the list stops at the
-- first line nobody would take from me. Inner Council passes those on.
function ns.myRaidLines(db, me, from, max, member)
    local p = ns.pve(db)
    if not p.myBook then return {} end
    local key = bookKey(me, p.myBook)
    local out = linesFrom(ns.raidBooks(db)[key], from, max)
    for i = 1, member and #out or 0 do
        if councilLine(out[i], key) then for k = #out, i, -1 do out[k] = nil end break end
    end
    return out
end

-- One name for a boss, however it was typed.
function ns.raidBoss(name) return (tostring(name or ""):gsub("^%s+", ""):gsub("%s+$", "")):lower() end
local function earlier(a, b)
    if a.l.at ~= b.l.at then return a.l.at < b.l.at end
    if a.key ~= b.key then return a.key < b.key end
    return a.n < b.n
end
-- Every line, newest first. A line that was corrected carries `void`, the line that did it. 0.252.0: two Officers may each
-- give the same points inside a raid. The earliest line that stands counts, the others carry `twice`, its writer's name.
function ns.raidLines(db)
    local out, void = {}, {}
    for key, b in pairs(ns.raidBooks(db)) do
        for i, l in ipairs(b.lines) do
            if l.k == "fix" and l.ob and l.of then void[l.ob .. "#" .. l.of] = {by = b.by, why = l.why, at = l.at} end
            out[#out+1] = {l = l, by = b.by, key = key, n = i}
        end
    end
    local first = {}
    for _, x in ipairs(out) do
        x.void = void[x.key .. "#" .. x.n]
        if not x.void and (x.l.k == "come" or x.l.k == "boss") then
            x.once = x.l.k .. "|" .. (x.l.k == "boss" and ns.raidBoss(x.l.boss) or "") .. "|" .. x.l.event
            if not first[x.once] or earlier(x, first[x.once]) then first[x.once] = x end
        end
    end
    for _, x in ipairs(out) do if x.once and first[x.once] ~= x then x.twice = first[x.once].by end end
    table.sort(out, function(a, b) if a.l.at ~= b.l.at then return a.l.at > b.l.at end if a.key ~= b.key then return a.key < b.key end return a.n > b.n end)
    return out
end
-- Raid points: name -> {who, pts}, and the newest line that gave points. The lines are counted oldest first.
-- A gain stops at the cap on its own line, and never takes points away. At each Monday, 00:00 UTC, a total above 0
-- loses the part written on the newest line that gave points before it. now: server seconds, else ns.raidClock().
local function weekOf(t) return math.floor((math.floor(t / 86400) + 3) / 7) end   -- as ns.weekKey: from Monday
function ns.dkpAll(db, now)
    local week = weekOf(now or ns.raidClock and ns.raidClock() or time())
    local c = ns.dkpCache
    if c and c.v == ns.raidBookV and c.db == db and c.week == week then return c.all, c.last end
    local all, last, at = {}, nil, nil
    local function add(who, pts, cap)
        local k = low(who)
        local x = all[k] or {pts = 0}
        all[k], x.who = x, ns.shortName(who)
        local sum = x.pts + pts
        x.pts = cap and pts > 0 and math.min(sum, math.max(x.pts, cap)) or sum
    end
    local function upTo(w)
        if at and w > at and last and last.fade then
            for _, x in pairs(all) do
                for _ = 1, w - at do
                    local lost = math.floor(x.pts * last.fade / 100)
                    if not (lost > 0) then break end
                    x.pts = x.pts - lost
                end
            end
        end
        at = at and math.max(at, w) or w
    end
    local lines = ns.raidLines(db)
    table.sort(lines, earlier)
    for _, x in ipairs(lines) do
        local l = x.l
        if not x.void and not x.twice and l.pts then
            upTo(weekOf(l.at))
            if l.k == "item" then if l.to then add(l.to, -l.pts) end
            elseif l.k ~= "fix" then
                for _, n in ipairs(l.who or {}) do add(n, l.pts, l.cap) end
                last = l
            end
        end
    end
    upTo(week)
    ns.dkpCache = {v = ns.raidBookV, db = db, week = week, all = all, last = last}
    return all, last
end
function ns.dkp(db, who, now) local x = ns.dkpAll(db, now)[low(who)]; return x and x.pts or 0 end
-- The cap and the weekly loss in words, or nil when there is none. Second: whether a change still waits for the next points.
function ns.dkpLimits(db, now)
    local cap, fade, _, last = ns.pveNum(db, "dkp-cap"), ns.pveNum(db, "dkp-fade"), ns.dkpAll(db, now)
    local wasCap, wasFade, out = last and last.cap or 0, last and last.fade or 0, {}
    if cap > 0 or wasCap > 0 then out[1] = "Most a member can hold: " .. ns.pveSay("dkp-cap", cap):lower() end
    if fade > 0 or wasFade > 0 then out[#out+1] = "Lost each week: " .. ns.pveSay("dkp-fade", fade):lower() end
    return out[1] and table.concat(out, ". ") or nil, last ~= nil and (cap ~= wasCap or fade ~= wasFade)
end
function ns.dkpList(db, now)
    local out = {}
    for _, x in pairs((ns.dkpAll(db, now))) do out[#out+1] = x end
    table.sort(out, function(a, b) if a.pts ~= b.pts then return a.pts > b.pts end return a.who < b.who end)
    return out
end
-- What a raid wrote down: items given, whether attendance is given, the bosses with points.
function ns.raidSum(db, event)
    local s = {items = 0, bosses = {}}
    for _, x in ipairs(ns.raidLines(db)) do
        if x.l.event == event and not x.void and not x.twice then
            if x.l.k == "item" and x.l.to then s.items = s.items + 1
            elseif x.l.k == "come" then s.come = x.l
            elseif x.l.k == "boss" then s.bosses[ns.raidBoss(x.l.boss)] = true end
        end
    end
    return s
end
-- One line of the book in words.
function ns.raidLineText(x)
    local l = x.l
    local names = l.who and (#l.who == 1 and l.who[1] or #l.who .. " members") or ""
    local pts = l.pts and (l.pts >= 0 and "+" or "") .. ns.plural(l.pts, "point") or ""
    local text
    if l.k == "item" then text = (l.item or "An item") .. (l.to and " to " .. l.to or " was not given") .. (l.why and l.why ~= "" and ". " .. l.why or "") .. (l.pts and l.pts > 0 and ". " .. ns.plural(l.pts, "point") or "")
    elseif l.k == "come" then text = ("Attending: %s, %s each"):format(names, pts)
    elseif l.k == "boss" then text = ("%s down: %s, %s each"):format(l.boss or "A boss", names, pts)
    elseif l.k == "give" then text = ("%s: %s. %s"):format(names, pts, l.why or "")
    else text = "Correction: " .. (l.why or "") end
    if x.void then text = text .. ". Corrected by " .. x.void.by .. ": " .. tostring(x.void.why or "")
    elseif x.twice then text = text .. ". Does not count: " .. x.twice .. " gave it first" end
    return l.day:sub(6) .. " " .. text .. " (" .. x.by .. ")"
end

-- Soft Reserve with bonus: past raids in which this member reserved the item, was there, and did not get it.
-- Winning the item starts the count again.
function ns.missedReserves(db, who, item, id, starts)
    local won, there = "", {}
    for _, x in ipairs(ns.raidLines(db)) do
        local l = x.l
        if not x.void then
            if l.k == "item" and l.to and ns.sameName(l.to, who) and ns.sameItem(l.item, l.id, item, id) then
                local r = ns.raidRule(db, l.event)
                local when = r and r.starts or l.day .. " 23:59"
                if when > won then won = when end
            elseif l.k == "come" then
                there[l.event] = there[l.event] or {}
                for _, n in ipairs(l.who or {}) do there[l.event][low(n)] = true end
            end
        end
    end
    local n = 0
    for event, r in pairs(ns.pvePart(db, "rules")) do
        if r.rule == "srb" and r.starts < starts and r.starts > won and not (there[event] and not there[event][low(who)]) and not (db.events and db.events[event] and db.events[event].cancelled) then
            for _, x in ipairs(ns.reservesOf(db, event, who)) do if ns.sameItem(x.item, x.id, item, id) then n = n + 1 break end end
        end
    end
    return n
end

-- One item ----------------------------------------------------------------------------------------------------------
-- up = {token, item, id, rule, event, need = {name -> true/false}, rolls = {name -> n}, votes = {officer -> name}}
-- there: names in the raid. Returns rows best first: {who, score, note}, whether the first two are even, and who may ask.
function ns.raidRank(db, up, there)
    local rows, here, names = {}, {}, {}
    for _, n in ipairs(there or {}) do here[low(n)] = ns.shortName(n) end
    local rule = ns.raidRule(db, up.event)
    local open
    if isRule(up.rule) then
        for _, r in ipairs(ns.reserveList(db, up.event)) do
            if ns.sameItem(r.item, r.id, up.item, up.id) then for _, n in ipairs(r.who) do if here[low(n)] then names[#names+1] = n end end end
        end
        open = #names == 0
    end
    if open or not isRule(up.rule) then
        for k, yes in pairs(up.need) do if yes and here[k] and (up.rule ~= "souls" or (up.paid or {})[k]) then names[#names+1] = here[k] end end
        if open then for k in pairs(up.rolls) do if up.need[k] == nil and here[k] then names[#names+1] = here[k] end end end
    end
    local votes = {}
    for _, v in pairs(up.votes) do votes[low(v)] = (votes[low(v)] or 0) + 1 end
    for _, n in ipairs(names) do
        local k, row = low(n), {who = n}
        if isRule(up.rule) then
            local roll = up.rolls[k]
            local missed = up.rule == "srb" and not open and ns.missedReserves(db, n, up.item, up.id, rule and rule.starts or "9999") or 0
            local bonus = missed * (rule and rule.bonus or 0)
            row.score = roll and roll + bonus or nil
            row.note = roll and (bonus > 0 and ("rolled %d and %d bonus"):format(roll, bonus) or ("rolled %d"):format(roll)) or bonus > 0 and ("no roll yet, %d bonus"):format(bonus) or "no roll yet"
            row.why = (open and "Nobody reserved it, " or "Reserved it, ") .. row.note
        elseif up.rule == "souls" then
            -- Only a roll made after paying counts.
            row.score = up.rolls[k]
            row.note = up.rolls[k] and ("paid, rolled %d"):format(up.rolls[k]) or "paid, no roll yet"
            row.why = ("Paid %d Souls, %s"):format(up.price or 0, up.rolls[k] and "rolled " .. up.rolls[k] or "no roll read")
        elseif up.rule == "dkp" then
            row.score = ns.dkp(db, n) + (up.rolls[k] or 0) / 1000
            row.note = ns.plural(ns.dkp(db, n), "point") .. (up.rolls[k] and (", rolled %d"):format(up.rolls[k]) or "")
            row.why = "The most points, " .. ns.dkp(db, n)
        else
            row.score = votes[k] or 0
            row.note = ns.plural(votes[k] or 0, "vote")
            row.why = ""
        end
        rows[#rows+1] = row
    end
    table.sort(rows, function(a, b) if (a.score or -1) ~= (b.score or -1) then return (a.score or -1) > (b.score or -1) end return a.who < b.who end)
    return rows, rows[2] ~= nil and rows[1].score ~= nil and rows[1].score == rows[2].score, open
end

-- What the group hears about an item: up, a member's answer, and that it is over. Group messages are short.
function ns.raidItemText(kind, token, a, b, c)
    if kind == "up" then return ("RI:%d:%s:%d:%s"):format(token, a, b or 0, c):sub(1, 250) end
    if kind == "need" then return ("RN:%d:%d"):format(token, a and 1 or 0) end
    -- 0.231.0, Souls roll. Older versions do not know these lines and ignore them.
    if kind == "upsouls" then return ("RS:%d:%d:%d:%s"):format(token, a and 1 or 0, b or 0, c):sub(1, 250) end
    if kind == "paid" then return ("RP:%d"):format(token) end
    if kind == "won" then return ("RW:%d:%s"):format(token, tostring(a)):sub(1, 250) end
    return ("RX:%d"):format(token)
end
function ns.raidItemRead(text)
    local token, rule, id, item = text:match("^RI:(%d+):(%a+):(%d+):(.+)$")
    if token then return ns.RAID_RULE_BY[rule] and {kind = "up", token = tonumber(token), rule = rule, id = tonumber(id) > 0 and tonumber(id) or nil, item = item} or nil end
    local st, top, sid, sitem = text:match("^RS:(%d+):([01]):(%d+):(.+)$")
    if st then return {kind = "up", token = tonumber(st), rule = "souls", top = top == "1", id = tonumber(sid) > 0 and tonumber(sid) or nil, item = sitem} end
    local pt = text:match("^RP:(%d+)$")
    if pt then return {kind = "paid", token = tonumber(pt)} end
    local wt, won = text:match("^RW:(%d+):(.+)$")
    if wt then return {kind = "won", token = tonumber(wt), who = won} end
    local t2, yes = text:match("^RN:(%d+):([01])$")
    if t2 then return {kind = "need", token = tonumber(t2), yes = yes == "1"} end
    local t3 = text:match("^RX:(%d+)$")
    return t3 and {kind = "over", token = tonumber(t3)} or nil
end
-- The game's own roll line, in any language: "Vigil rolls 57 (1-100)". Only a full 1 to 100 roll counts.
function ns.rollRead(text, pattern)
    pattern = type(pattern) == "string" and pattern or "%s rolls %d (%d-%d)"
    local p = pattern:gsub("[%(%)%.%+%-%*%?%[%]%^]", "%%%0"):gsub("%%%d?%$?s", "(.+)"):gsub("%%%d?%$?d", "(%%d+)")
    local who, n, from, to = tostring(text or ""):match("^" .. p .. "$")
    if not who or tonumber(from) ~= 1 or tonumber(to) ~= 100 then return nil end
    return ns.shortName(who), tonumber(n)
end
-- An Officer's vote goes to the one who opened it, and to nobody else.
ns.addPveRecord("udl.raid-vote", {feature = "raidloot", council = true, heard = "rlVoteHeard", take = function(_, r)
    if not (tonumber(r.token) and type(r.pick) == "string" and #r.pick <= 40) then return nil, "invalid vote" end
    return "vote"
end})
-- "Vigil +10 came late": a name, points and a reason.
function ns.dkpRead(text)
    local who, pts, why = tostring(text or ""):match("^%s*(%S+)%s+([+-]?%d+)%s+(.-)%s*$")
    if not who or why == "" then return nil end
    return who, tonumber(pts), why
end
ns.PRACTICE_RAIDLOOT = {"rule", "reserve", "start", "item", "give", "council", "vote", "souls", "points", "fix"}

ns.addFeature({key = "raidloot", name = "Raid loot rules", line = "One loot rule for each raid, reserves, raid points, private votes and a loot book", group = "PvE", head = "Raid night", guild = true})
ns.addAlert({key = "raidrule", name = "A raid's loot rule is set or changed", feature = "raidloot", group = "PvE", sound = "rush", cooldown = 0})
ns.addAlert({key = "raiditem", name = "An item is up at a raid, with its box", feature = "raidloot", group = "PvE", sound = "legendary", cooldown = 0})
ns.addAlert({key = "raidgiven", name = "Who should get a raid item", feature = "raidloot", group = "PvE", sound = "rush", cooldown = 0})
ns.addAlert({key = "raidpoints", name = "Your raid points change", feature = "raidloot", group = "PvE", sound = "rush", cooldown = 0})
ns.addAlert({key = "raidvote", name = "An Officer asks for your loot vote, with its box", feature = "raidloot", group = "PvE", sound = "rush", cooldown = 0})
ns.EVENT_PARTS = ns.EVENT_PARTS or {}
table.insert(ns.EVENT_PARTS, "rlEventRows")
