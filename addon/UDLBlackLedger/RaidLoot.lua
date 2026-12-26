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

-- 0.252.0: what guild rank does and where materials go, in one short line, or nil. Votes decide under Loot Council.
function ns.lootExtraLine(edge, mats, rule)
    local out = {}
    if (edge or 0) > 0 and not (edge == 2 and rule == "lc") then out[1] = ns.LOOT_EDGES[edge] end
    if (mats or 0) > 0 then out[#out+1] = "Crafting materials: " .. ns.LOOT_MATS[mats]:lower() end
    return #out > 0 and table.concat(out, ". ") or nil
end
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
    -- 0.231.0: a Souls roll keeps the two prices of the day it was picked.
    local function price(v) v = tonumber(v); return v and v >= 0 and v <= 10000 and math.floor(v) or nil end
    local function word(v, words) v = tonumber(v); return v and words[v] and v or 0 end
    local edge, mats = word(r.edge, ns.LOOT_EDGES), word(r.mats, ns.LOOT_MATS)
    local same = old and old.rule == r.rule and old.n == n and old.bonus == bonus and (old.edge or 0) == edge and (old.mats or 0) == mats
        and old.price == price(r.price) and old.top == price(r.top) or false
    -- Picking the same rule again after the start changes nothing, so it does not read as a change.
    if same then late = old.late or false end
    local new = {rule = r.rule, n = n, bonus = bonus, by = same and old.by or ctx.who, at = r.at, when = same and old.when or r.when, late = late or nil, title = r.title:sub(1, 100),
        place = tostring(r.place or ""):sub(1, 80), starts = starts, org = r.org, log = old and old.log or {}}
    new.price, new.top = price(r.price), price(r.top)
    new.edge, new.mats = edge, mats
    if old and not same then new.log[#new.log+1] = {rule = old.rule, n = old.n, by = old.by, when = old.when} end
    rules[r.event] = new
    return r.event, same and "known" or late and "late" or old and "changed" or "new"
end})
function ns.raidRule(db, event) return db and type(db.pve) == "table" and db.pve.rules and db.pve.rules[event or ""] or nil end
-- One line when the rule changed after the start.
function ns.raidLateLine(r)
    local last = r and r.log[#r.log]
    if not (r and r.late) then return nil end
    return ("Changed after the start by %s at %s"):format(r.by, r.when:sub(12)) .. (last and last.rule ~= r.rule and ". It was " .. ns.RAID_RULE_BY[last.rule].name or "")
end
-- Which loot addon a raid uses (0.252.0). No default. Each member's last pick is kept, and only the picks of Inner Council,
-- the raid's organizer and the one with the Loot job count. That is read when it is shown, so an event or a job that
-- comes later gives the same answer everywhere.
ns.LOOT_ADDONS = {"Gargul", "None, the Black Ledger"}
function ns.lootAddonName(x)
    if type(x) ~= "string" then return nil end
    x = x:sub(1, 200):gsub("[^%w %-_%.,'&%+!]", ""):gsub("%s+", " "):gsub("^ ", ""):sub(1, 24):gsub(" $", "")
    return x:find("%w") and x or nil
end
function ns.raidAddonMay(db, event, who, council)
    local e = db.events and db.events[event]
    return council or e ~= nil and ns.sameName(e.organizer, who) or ns.raidJob(db, event, who, "loot") or false
end
function ns.raidAddon(db, event)
    local best
    for _, x in pairs(ns.pvePart(db, "addons")[event] or {}) do
        if ns.raidAddonMay(db, event, x.by, x.council) and (not best or x.at > best.at or x.at == best.at and low(x.by) < low(best.by)) then best = x end
    end
    return best
end
ns.addPveRecord("udl.raid-addon", {feature = "raidloot", keep = 60 * 86400, heard = "rlHeard", id = function(r) return r.event end, take = function(db, r, ctx)
    local name, at = ns.lootAddonName(r.addon), tonumber(r.at)
    if not (type(r.event) == "string" and r.event ~= "" and #r.event <= 90 and name) then return nil, "invalid loot addon" end
    local all = ns.pvePart(db, "addons")
    for k, list in pairs(all) do
        for w, x in pairs(list) do if ctx.now - x.at > 60 * 86400 then list[w] = nil end end
        if not next(list) then all[k] = nil end
    end
    -- Picks for raids nobody knows yet are kept for a hundred events at most.
    if not all[r.event] and not ns.raidAddonMay(db, r.event, ctx.who, ctx.rank == "Inner Council") then
        local n = 0
        for _ in pairs(all) do n = n + 1 end
        if n >= 100 then return nil, "no such raid" end
    end
    all[r.event] = all[r.event] or {}
    local list, k = all[r.event], low(ctx.who)
    local old, council = list[k], ctx.rank == "Inner Council"
    if old and (old.at > at or old.at == at and old.addon <= name) then return r.event, "known" end
    list[k] = {addon = name, by = ctx.who, at = at, council = council or nil}
    -- Kept, but it counts only once its event or its job says this member may pick.
    if not ns.raidAddonMay(db, r.event, ctx.who, council) then return nil, "only Inner Council, the raid's organizer or the one with the Loot job picks the loot addon" end
    return r.event, ns.raidAddon(db, r.event) == list[k] and "new" or "known"
end})
-- The raid with a rule that is on now: from an hour before its start until ten hours after.
-- 0.252.0: with two in one evening, the one `who` leads or signed up for comes first, then one that has started, then
-- the later one. mark: only a raid with this mark (ns.raidMark).
function ns.raidInTime(db, id, now)
    local r, e = ns.raidRule(db, id), db.events and db.events[id]
    local gap = r and ns.whenToMinutes(now) - ns.whenToMinutes(r.starts)
    return r ~= nil and gap >= -ns.RAID_EARLY and gap <= ns.RAID_LATE and not (e and e.cancelled)
end
function ns.raidTonight(db, now, who, mark)
    local best, bestMine, bestOn
    for id, r in pairs(ns.pvePart(db, "rules")) do
        if ns.raidInTime(db, id, now) and (mark == nil or ns.raidMark(id) == mark) then
            local on = now >= r.starts
            local mine = who ~= nil and (ns.sameName(r.org, who) or ns.huntSigned(db, id, who) == "Coming")
            local old = best and ns.raidRule(db, best).starts
            local first = not best
            if best and mine ~= bestMine then first = mine
            elseif best and on ~= bestOn then first = on
            elseif best then first = r.starts > old or r.starts == old and id < best end
            if first then best, bestMine, bestOn = id, mine, on end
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
-- "item" under a Souls roll also {roll}: the number of the roll.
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
-- 0.252.0: an item given under a Souls roll carries the number of that roll, so its line ends that payment and no other.
function ns.rollNumber(v) return type(v) == "number" and v >= 1 and v <= 999999999 and v == math.floor(v) and v or nil end
local function takeLine(db, r, ctx)
    local n, b = tonumber(r.n), tonumber(r.b)
    if not (n and n >= 1 and b and KINDS[r.k] and type(r.event) == "string" and type(r.day) == "string" and #r.day <= 10) then return nil, "invalid loot line" end
    local rule = ns.raidRule(db, r.event)
    if ctx.rank ~= "Inner Council" then
        -- The raid's own leader may write what a Soft Reserve gave out. Points and votes are Inner Council's.
        if not (r.k == "item" or r.k == "fix") or not tonumber(r.pts or 0) or (tonumber(r.pts) or 0) ~= 0 or r.k == "item" and not isRule(r.rule) then return nil, "only Inner Council writes this" end
        if rule and not ns.sameName(rule.org, ctx.who) and not ns.raidJob(db, r.event, ctx.who, "loot") then return nil, "only the raid's leader or Inner Council writes this" end
        if r.k == "fix" and r.ob ~= bookKey(ctx.who, b) then return nil, "only your own lines" end
    end
    local who = {}
    if r.who ~= nil then
        if type(r.who) ~= "table" or #r.who > 80 then return nil, "invalid loot line" end
        for i, x in ipairs(r.who) do who[i] = clean(x):sub(1, 40) end
    end
    local key = bookKey(ctx.who, b)
    local books = ns.raidBooks(db)
    local book = books[key]
    if not book then book = {by = ctx.who, b = b, lines = {}, wait = {}}; books[key] = book end
    if n <= #book.lines then return key, "known" end
    book.wait[n] = {k = r.k, event = r.event, day = r.day, place = clean(r.place):sub(1, 80), at = r.at, who = #who > 0 and who or nil, pts = tonumber(r.pts), item = r.item and clean(r.item) or nil,
        id = tonumber(r.id), to = r.to and clean(r.to) or nil, why = r.why and clean(r.why) or nil, boss = r.boss and clean(r.boss) or nil, rule = r.rule,
        ob = r.ob and tostring(r.ob) or nil, of = tonumber(r.of), cap = stamp(r, "cap", 10000), fade = stamp(r, "fade", 100)}
    book.wait[n].roll = r.k == "item" and ns.rollNumber(r.roll) or nil
    local added = 0
    while book.wait[#book.lines + 1] do
        local i = #book.lines + 1
        book.lines[i], book.wait[i], added = book.wait[i], nil, added + 1
    end
    ns.raidBookV = (ns.raidBookV or 0) + 1
    return key, added > 0 and "new" or "gap"
end
ns.addPveRecord("udl.raid-line", {feature = "raidloot", heard = "rlLineHeard", take = takeLine})
ns.addPveRecord("udl.raid-lines", {feature = "raidloot", heard = "rlHeard", take = function(db, r, ctx)
    if type(r.list) ~= "table" then return nil, "invalid loot lines" end
    local new
    for _, l in ipairs(r.list) do
        if type(l) == "table" and tonumber(l.at) and l.at <= ctx.now + 600 then
            local key, what = takeLine(db, l, ctx)
            if key and what == "new" then new = true end
        end
    end
    return "lines", new and "new" or "known"
end})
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
-- My lines from number `from` on, as records, at most `max` of them.
function ns.myRaidLines(db, me, from, max)
    local out = {}
    local p = ns.pve(db)
    if not p.myBook then return out end
    local book = ns.raidBooks(db)[bookKey(me, p.myBook)]
    for i = from, book and #book.lines or 0 do
        if #out >= max then break end
        local l, r = book.lines[i], {n = i, b = p.myBook}
        for k, v in pairs(l) do r[k] = v end
        out[#out+1] = r
    end
    return out
end

-- Every line, newest first. A line that was corrected carries `void`, the line that did it.
function ns.raidLines(db)
    local out, void = {}, {}
    for key, b in pairs(ns.raidBooks(db)) do
        for i, l in ipairs(b.lines) do
            if l.k == "fix" and l.ob and l.of then void[l.ob .. "#" .. l.of] = {by = b.by, why = l.why, at = l.at} end
            out[#out+1] = {l = l, by = b.by, key = key, n = i}
        end
    end
    for _, x in ipairs(out) do x.void = void[x.key .. "#" .. x.n] end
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
    table.sort(lines, function(a, b) if a.l.at ~= b.l.at then return a.l.at < b.l.at end if a.key ~= b.key then return a.key < b.key end return a.n < b.n end)
    for _, x in ipairs(lines) do
        local l = x.l
        if not x.void and l.pts then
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
        if x.l.event == event and not x.void then
            if x.l.k == "item" and x.l.to then s.items = s.items + 1
            elseif x.l.k == "come" then s.come = x.l
            elseif x.l.k == "boss" then s.bosses[(x.l.boss or ""):lower()] = true end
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
    if x.void then text = text .. ". Corrected by " .. x.void.by .. ": " .. tostring(x.void.why or "") end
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
-- rankOf(name): a member's guild rank, nil for a guest (0.252.0). Without it guild rank does nothing.
local RANK_AT = {Recruit = 1, Initiate = 2, Squire = 3, Knight = 4, ["Inner Council"] = 5}
function ns.raidRank(db, up, there, rankOf)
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
    local edge = rankOf and rule and rule.edge or 0
    if edge > 0 then ns.raidEdge(rows, edge, up.rule, rankOf) end
    table.sort(rows, function(a, b)
        if (a.score ~= nil) ~= (b.score ~= nil) then return a.score ~= nil end
        if (a.guest or false) ~= (b.guest or false) and a.score then return not a.guest end
        if a.score ~= b.score then return a.score > b.score end
        if a.rank ~= b.rank then return (a.rank or 0) > (b.rank or 0) end
        return a.who < b.who
    end)
    return rows, rows[2] ~= nil and rows[1].score ~= nil and rows[1].score == rows[2].score and rows[1].rank == rows[2].rank and rows[1].guest == rows[2].guest, open
end
-- Edge 1: rank among equal scores, and the highest says why. Edge 2: guests after members, except under Loot Council.
function ns.raidEdge(rows, edge, key, rankOf)
    local function at(row) local r = rankOf(row.who); return r and (RANK_AT[r] or .5) or 0 end
    for _, a in ipairs(rows) do
        if edge == 2 and key ~= "lc" then a.guest = at(a) == 0 or nil
        elseif edge == 1 and a.score and not (key == "lc" and a.score == 0) then a.rank = at(a) end
    end
    for _, a in ipairs(rows) do
        local beats, top, over = false, true, false
        for _, b in ipairs(rows) do
            if a.rank and b ~= a and b.score == a.score then beats, top = beats or a.rank > b.rank, top and a.rank > b.rank end
            over = over or b.guest and not a.guest and a.score and b.score and b.score >= a.score
        end
        if beats and top then a.tag = "higher rank at a tie" elseif over then a.tag = "members before guests" elseif a.guest then a.note = a.note .. ", guest" end
        if over and key == "dkp" then a.why = "Has " .. a.note end   -- a guest here holds as many points or more
    end
    for _, a in ipairs(rows) do if a.tag then a.note = a.note .. ", " .. a.tag; if a.why ~= "" then a.why = a.why .. ", " .. a.tag end end end
end

-- What the group hears about an item: up, a member's answer, and that it is over. Group messages are short.
-- 0.252.0: the number of an item also says which raid it is for: six digits by chance, then the raid's mark of three.
-- Older versions read it as any number. Theirs has six digits and says nothing about the raid.
ns.ROLL_MARKED = 1000000
function ns.raidMark(event)
    local n = 0
    for i = 1, #event do n = (n * 31 + event:byte(i)) % 1000 end
    return n
end
function ns.raidToken(event) return math.random(100000, 999999) * 1000 + ns.raidMark(event) end
function ns.raidTokenMark(token) return token >= ns.ROLL_MARKED and token % 1000 or nil end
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
ns.PRACTICE_RAIDLOOT = {"rule", "reserve", "addon", "start", "item", "give", "council", "vote", "souls", "points", "fix"}

ns.addFeature({key = "raidloot", name = "Raid loot rules", line = "One loot rule for each raid, reserves, raid points, private votes and a loot book", group = "PvE", head = "Raid night", guild = true})
ns.addAlert({key = "raidrule", name = "A raid's loot rule is set or changed", feature = "raidloot", group = "PvE", sound = "rush", cooldown = 0})
ns.addAlert({key = "raiditem", name = "An item is up at a raid, with its box", feature = "raidloot", group = "PvE", sound = "legendary", cooldown = 0})
ns.addAlert({key = "raidgiven", name = "Who should get a raid item", feature = "raidloot", group = "PvE", sound = "rush", cooldown = 0})
ns.addAlert({key = "raidpoints", name = "Your raid points change", feature = "raidloot", group = "PvE", sound = "rush", cooldown = 0})
ns.addAlert({key = "raidvote", name = "An Officer asks for your loot vote, with its box", feature = "raidloot", group = "PvE", sound = "rush", cooldown = 0})
ns.EVENT_PARTS = ns.EVENT_PARTS or {}
table.insert(ns.EVENT_PARTS, "rlEventRows")
