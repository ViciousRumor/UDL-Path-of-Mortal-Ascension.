local _, ns = ...

-- Raid loot rules (0.181.0). Inner Council picks one rule for a raid on the Calendar. The addon says who should get an
-- item and writes down who got what, when and why. It never hands anything out.
-- One book holds all four rules and the raid points. Its lines are only ever added: a correction is a new line.

ns.RAID_RULES = {
    {key = "sr", name = "Soft Reserve", line = "only those who reserved an item roll"},
    {key = "srb", name = "Soft Reserve with bonus", line = "reservers roll, past tries add a bonus"},
    {key = "dkp", name = "DKP", line = "raid points for coming and for bosses, spent on items"},
    {key = "lc", name = "Loot Council", line = "the Officers in the raid vote in private"},
    {key = "souls", name = "Souls roll", line = "the highest roll wins, and only the winner pays Souls"},
}
ns.RAID_RULE_BY = {}
for i, r in ipairs(ns.RAID_RULES) do r.i = i; ns.RAID_RULE_BY[r.key] = r end
ns.RAID_EARLY, ns.RAID_LATE = 60, 600   -- minutes before and after its start in which a raid is tonight's

ns.addPveSet({key = "sr-items", name = "Soft Reserve: items each", line = "How many items a member may reserve for one raid", choices = {1, 2, 3, 4, 5}, default = 1, feature = "raidloot"})
ns.addPveSet({key = "sr-bonus", name = "Soft Reserve: bonus", line = "Added to a roll for each past raid you attended, reserved the item and did not get it", choices = {5, 10, 15, 20, 25, 50}, default = 10, feature = "raidloot"})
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
ns.addPveSet({key = "loot-edge", name = "Loot: guild rank", line = "What rank does for a raid's items. Locked with its loot rule", choices = {0, 1, 2}, default = 0, feature = "raidloot", names = ns.LOOT_EDGES})
ns.LOOT_MATS = {[0] = "Not chosen", "Rolled at the end", "Guild bank", "Loot master decides"}
ns.addPveSet({key = "loot-mats", name = "Loot: crafting materials", line = "Where a raid's materials go. Locked with its loot rule", choices = {0, 1, 2, 3}, default = 0, feature = "raidloot", names = ns.LOOT_MATS})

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
-- Second and third: its name, and what it does, for a screen that shows them in two rows.
function ns.raidRuleLine(r)
    local def = r and ns.RAID_RULE_BY[r.rule]
    if not def then return nil end
    local name = def.name .. (isRule(r.rule) and (", " .. ns.plural(r.n, "item") .. " each") or "")
    return name .. ": " .. def.line, name, def.line:sub(1, 1):upper() .. def.line:sub(2)
end

-- The rule of a raid. Before the start it may change freely. After, a change is marked and told to all.
ns.addPveRecord("udl.raid-rule", {feature = "raidloot", council = true, keep = 60 * 86400, heard = "rlRuleHeard", id = function(r) return r.event end, take = function(db, r, ctx)
    local n, bonus = tonumber(r.n), tonumber(r.bonus)
    if not (type(r.event) == "string" and #r.event <= 90 and ns.RAID_RULE_BY[r.rule] and n and n >= 1 and n <= 10 and bonus and bonus >= 0 and bonus <= 100
        and ns.validWhen(r.when) and ns.validWhen(r.starts) and type(r.title) == "string" and type(r.org) == "string") then return nil, "invalid loot rule" end
    local rules = ns.pvePart(db, "rules")
    local old = rules[r.event]
    -- 0.231.0: a Souls roll keeps the two prices of the day it was picked.
    local function price(v) v = tonumber(v); return v and v >= 0 and v <= 10000 and math.floor(v) or nil end
    local function word(v, words) v = tonumber(v); return v and words[v] and v or 0 end
    if old and old.at == r.at and old.rule == r.rule and ns.sameName(old.by, ctx.who) then
        -- 0.252.0: an older version kept this rule without these. The same record fills what is empty.
        old.price, old.top = old.price or price(r.price), old.top or price(r.top)
        old.edge, old.mats = old.edge or word(r.edge, ns.LOOT_EDGES), old.mats or word(r.mats, ns.LOOT_MATS)
    end
    if old and old.at >= r.at then return r.event, "known" end
    local e = db.events and db.events[r.event]
    local starts = e and e.startsAt or r.starts
    local late = r.when >= starts
    local edge, mats = word(r.edge, ns.LOOT_EDGES), word(r.mats, ns.LOOT_MATS)
    local same = old and old.rule == r.rule and old.n == n and old.bonus == bonus and (old.edge or 0) == edge and (old.mats or 0) == mats
        and old.price == price(r.price) and old.top == price(r.top) or false
    -- Picking the same rule again after the start changes nothing, so it does not read as a change.
    if same then late = old.late or false end
    local new = {rule = r.rule, n = n, bonus = bonus, by = same and old.by or ctx.who, at = r.at, when = same and old.when or r.when, late = late or nil, title = r.title:sub(1, 100),
        place = tostring(r.place or ""):sub(1, 80), starts = starts, org = r.org, log = old and old.log or {}}
    new.price, new.top = price(r.price), price(r.top)
    new.edge, new.mats = edge, mats
    if same then new.via = old.via else new.via = ctx.via end   -- the Officer who passed it on
    if old and not same then new.log[#new.log+1] = {rule = old.rule, n = old.n, by = old.by, when = old.when} end
    rules[r.event] = new
    return r.event, same and "known" or late and "late" or old and "changed" or "new"
end})
ns.PVE_PASSED["udl.raid-rule"] = function(db)
    local out = {}
    for event, r in pairs(ns.pvePart(db, "rules")) do
        if type(r) == "table" then
            out[#out+1] = {event = event, rule = r.rule, n = r.n, bonus = r.bonus, price = r.price, top = r.top, edge = r.edge, mats = r.mats, when = r.when, starts = r.starts,
                title = r.title, place = r.place, org = r.org, by = r.by, at = r.at}
        end
    end
    return out
end
function ns.raidRule(db, event) return db and type(db.pve) == "table" and db.pve.rules and db.pve.rules[event or ""] or nil end
-- One line when the rule changed after the start.
function ns.raidLateLine(r)
    local last = r and r.log[#r.log]
    if not (r and r.late) then return nil end
    return ("Changed after the start by %s at %s"):format(r.by, r.when:sub(12)) .. (r.via and ", passed on by " .. r.via or "") .. (last and last.rule ~= r.rule and ". It was " .. ns.RAID_RULE_BY[last.rule].name or "")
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

-- 0.254.0 (owner, Decide 216): how a reserve stands that names a time before the raid. seen: the realm time it arrived here,
-- at: the server time. nil: in time. "late": after the raid began. "refused": long after it, by an addon that was there.
function ns.reserveCame(db, rule, seen, at)
    if not (rule and seen and seen >= rule.starts) then return nil end
    local since = (ns.whenToMinutes(seen) - ns.whenToMinutes(rule.starts)) * 60
    return at and ns.tooLate(db, at - since, at) and "refused" or "late"
end
-- A refusal names a specific revision. Reserve changes already carry a strictly increasing at.
-- Keep the report independently of the reserve: either one may arrive before the raid rule.
ns.LATE_RESERVE = "This reserve arrived too long after the raid began"
local REFUSAL = "udl.reserve-refusal"
ns.PVE_MOST[REFUSAL] = {part = "reserveRefusals", under = "", most = 400}
local function refused(db, event, rule, who, at)
    local row = (ns.pvePart(db, "reserveRefusals")[event] or {})[low(who)]
    if not (row and rule and row.starts == rule.starts) then return false end
    local matched = row.at == at or (type(row.ats) == "table" and row.ats[at] ~= nil)
    if not matched then return false end
    local original = (ns.pvePart(db, "reserves")[event] or {})[low(who)]
    if original and original.at == at and original.seenAt and original.seen then
        return (ns.whenToMinutes(original.seen) - ns.whenToMinutes(rule.starts)) * 60 > ns.lateGrace()
    end
    return true
end
-- Waiting evidence belongs to its sender. Agreed refusals belong to the reserving member.
local REFUSAL_KEEP = 45 * 86400
local function removeWitness(all, event, row, key)
    local waiting = row._witnesses
    if waiting then
        waiting[key] = nil
        if not next(waiting) then row._witnesses = nil end
    end
    if not next(row) then all[event] = nil end
end
function ns.trimReserveReports(db, now)
    local all = ns.pvePart(db, "reserveRefusals")
    local oldest, by = now - REFUSAL_KEEP, {}
    for event, row in pairs(all) do
        for k, rec in pairs(row) do
            if k ~= "_witnesses" and (rec.reported or rec.at or 0) < oldest then row[k] = nil end
        end
        local waiting = row._witnesses
        if waiting then
            for key, w in pairs(waiting) do
                if (w.at or 0) < oldest or not w.by then
                    waiting[key] = nil
                else
                    local sender = low(w.by)
                    local list = by[sender] or {}
                    by[sender] = list
                    list[#list+1] = {at = w.at, key = event .. "|" .. key,
                        drop = function() removeWitness(all, event, row, key) end}
                end
            end
            if not next(waiting) then row._witnesses = nil end
        end
        if not next(row) then all[event] = nil end
    end
    for _, list in pairs(by) do ns.newestStay(list, ns.PVE_MOST[REFUSAL].most) end
end
local function rememberRefusal(db, r, ctx)
    local clock = ns.realmWhen and ns.realmWhen()
    local sm, skey
    if type(r.subject) == "string" then
        if ns.rosterEntry then sm, skey = ns.rosterEntry(ctx.roster, r.subject) else sm = ctx.roster[r.subject] end
    end
    local subject = skey or r.subject
    if type(r.event) ~= "string" or #r.event > 90 or not sm or ns.sameName(subject, ctx.who)
        or not ns.validWhen(clock) or not ns.validWhen(r.seen) or r.seen > clock or type(r.at) ~= "number"
        or type(r.reservedAt) ~= "number" or r.reservedAt > r.at or r.at > ctx.now or r.at < ctx.now - REFUSAL_KEEP
        or not ns.validWhen(r.starts) or not ns.validWhen(r.when)
        or r.when >= r.starts or (ns.whenToMinutes(r.seen) - ns.whenToMinutes(r.starts)) * 60 <= ns.lateGrace() then
        return nil, "invalid late reserve report"
    end
    local rule = ns.raidRule(db, r.event)
    if rule and rule.starts ~= r.starts then return nil, "different raid start" end
    local all, key = ns.pvePart(db, "reserveRefusals"), low(subject)
    local wKey = key .. ":" .. tostring(r.reservedAt)
    local row = all[r.event]
    local prior = row and row._witnesses and row._witnesses[wKey]
    if prior and (prior.at or 0) < ctx.now - REFUSAL_KEEP then removeWitness(all, r.event, row, wKey) end
    all[r.event] = all[r.event] or {}
    local old = all[r.event][key]
    if old and old.starts == r.starts and (old.at == r.reservedAt or (type(old.ats) == "table" and old.ats[r.reservedAt] ~= nil)) then
        return r.event, "known"
    end
    if not ns.refusalAgreed(all[r.event], wKey, r.starts .. ":" .. r.reservedAt, ctx.who, ctx.roster, ctx.direct, db) then
        all[r.event]._witnesses[wKey].at = r.at
        ns.trimReserveReports(db, ctx.now)
        return r.event, "pending"
    end
    local ats = old and old.starts == r.starts and type(old.ats) == "table" and old.ats or {}
    if old and old.starts == r.starts and old.at then ats[old.at] = ats[old.at] or old.reported or old.at end
    ats[r.reservedAt] = r.at
    local topAt = old and old.starts == r.starts and old.at and old.at > r.reservedAt and old.at or r.reservedAt
    all[r.event][key] = {at = topAt, ats = ats, starts = r.starts, reported = r.at}
    removeWitness(all, r.event, all[r.event], wKey)
    ns.trimReserveReports(db, ctx.now)
    ns.pveTrim(db, REFUSAL, r.subject)
    return r.event, "new"
end
ns.addPveRecord(REFUSAL, {feature = "raidloot", keep = REFUSAL_KEEP, heard = "rlHeard",
    id = function(r) return r.event .. "|" .. low(r.subject) end, take = rememberRefusal})
local function reportReserve(db, event, rule, who, at, when, seen, me, roster, now)
    local myM = me and (ns.rosterEntry and ns.rosterEntry(roster, me) or roster[me])
    local whoM, whoKey
    if type(who) == "string" then
        if ns.rosterEntry then whoM, whoKey = ns.rosterEntry(roster, who) else whoM = roster[who] end
    end
    who = whoKey or who
    if not (myM and whoM) or ns.sameName(ns.shortName(me), who) then return end
    local r = {schema = REFUSAL, version = 1, by = me, at = now, subject = who, event = event,
        starts = rule.starts, reservedAt = at, when = when, seen = seen}
    local _, what = rememberRefusal(db, r, {direct = true, who = ns.shortName(me), roster = roster, now = now})
    if what ~= "new" then return end
    local json = ns.toJson(r)
    ns.pveKeep(db, json, r, now)
    return json
end
function ns.lateReserveReports(db, event, me, roster, now)
    local out, rule = {}, ns.raidRule(db, event)
    for _, r in pairs(ns.pvePart(db, "reserves")[event] or {}) do
        if rule and r.when < rule.starts and ns.reserveCame(db, rule, r.seen, r.seenAt) == "refused" then
            local reply = reportReserve(db, event, rule, r.who, r.at, r.when, r.seen, me, roster, now)
            if reply then out[#out+1] = reply end
        end
    end
    return out
end
-- Reserves: a member's own, made before the start. Everyone sees them.
ns.addPveRecord("udl.raid-reserve", {feature = "raidloot", keep = 45 * 86400, heard = "rlHeard", id = function(r) return r.event end, take = function(db, r, ctx)
    if not (type(r.event) == "string" and type(r.items) == "table" and #r.items <= 10 and ns.validWhen(r.when)) then return nil, "invalid reserve" end
    local rule = ns.raidRule(db, r.event)
    if rule and r.when >= rule.starts then return nil, "The raid has started, so reserves are closed" end
    -- 0.254.0 (owner, Decide 216): the time a reserve names is not enough. seen: when it arrived, by this addon's own clock.
    local realm = ns.realmWhen and ns.realmWhen() or nil
    if realm and not ns.validWhen(realm) then realm = nil end
    local seen = (not ctx.own or (realm and (not rule or realm < rule.starts))) and realm or nil
    local kept = (ns.pvePart(db, "reserves")[r.event] or {})[low(ctx.who)]
    if kept and kept.at >= r.at then return r.event, "known" end
    if refused(db, r.event, rule, ctx.who, r.at) then return nil, ns.LATE_RESERVE end
    local items = {}
    for i, x in ipairs(r.items) do
        if type(x) ~= "table" or type(x.i) ~= "string" or x.i == "" then return nil, "invalid reserve" end
        items[i] = {item = x.i:sub(1, 60), id = tonumber(x.id)}
    end
    local came = ns.reserveCame(db, rule, seen, ctx.now)
    if came == "refused" then
        return nil, ns.LATE_RESERVE, reportReserve(db, r.event, rule, ctx.who, r.at, r.when, seen, ctx.me, ctx.roster, ctx.now)
    end
    -- One that was here in time is not replaced once the raid has begun.
    if came and kept and not ns.reserveCame(db, rule, kept.seen, kept.seenAt) then return r.event, "known" end
    local all = ns.pvePart(db, "reserves")
    all[r.event] = all[r.event] or {}
    all[r.event][low(ctx.who)] = {who = ctx.who, items = items, when = r.when, at = r.at, seen = seen, seenAt = seen and ctx.now or nil}
    return r.event, "new"
end})
-- What a member reserved for a raid, cut to what its rule allows and only when it was made in time.
function ns.reservesOf(db, event, who)
    local rule, all = ns.raidRule(db, event), ns.pvePart(db, "reserves")[event] or {}
    local r = all[low(who)]
    if not (rule and isRule(rule.rule) and r and r.when < rule.starts) then return {} end
    -- 0.254.0: one that arrived before the raid's rule did is checked here against its start.
    if refused(db, event, rule, who, r.at) or ns.reserveCame(db, rule, r.seen, r.seenAt) == "refused" then return {} end
    local out = {}
    for i = 1, math.min(rule.n, #r.items) do out[i] = r.items[i] end
    return out
end
-- True for a reserve that names a time before the raid but arrived after it began. The loot master is told.
function ns.reserveLate(db, event, who)
    local r = (ns.pvePart(db, "reserves")[event] or {})[low(who)]
    local rule = ns.raidRule(db, event)
    return r ~= nil and not refused(db, event, rule, who, r.at) and ns.reserveCame(db, rule, r.seen, r.seenAt) ~= nil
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
-- 0.252.0: a saved file that was lost or is old holds fewer of my lines than the others have, and a number written twice
-- would split the guild for good. So a book goes on after a login only when its file is known to be the last one: it was
-- in use moments ago, as after a reload, or another member holds just as many lines. Else the next line starts a new book.
ns.raidMine = setmetatable({}, {__mode = "k"})   -- the ledger's part -> {sure, lost}, for this session alone
ns.BOOK_FRESH = 150
function ns.raidSession(db, now)
    local p = ns.pve(db)
    local s = ns.raidMine[p]
    if not s then
        local gone = type(p.seenAt) == "number" and now - p.seenAt or -1
        s = {sure = gone >= 0 and gone < ns.BOOK_FRESH and "file" or nil}
        ns.raidMine[p] = s
    end
    return s
end
function ns.raidSeen(db, now) ns.raidSession(db, now); ns.pve(db).seenAt = now end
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
local function words(x) return (type(x) == "string" or type(x) == "number") and clean(x) or nil end
local function whole(v, least, most) v = tonumber(v); return v and v >= least and v <= most and v == math.floor(v) and v or nil end
-- Numbers must be numbers, not text, and never without end: one such line would stop the whole book. A saved book may still
-- hold one from an older version, so it is checked when it is read as well.
local function num(v, least, most) return type(v) == "number" and v >= least and v <= most and v == math.floor(v) end
local function sane(l)
    return type(l) == "table" and KINDS[l.k] and type(l.event) == "string" and #l.event <= 90 and type(l.day) == "string" and #l.day <= 10
        and type(l.at) == "number" and l.at >= 0 and l.at < 1e11 and (l.pts == nil or num(l.pts, -10000, 10000))
        and (l.id == nil or num(l.id, 0, 1e9)) and (l.of == nil or num(l.of, 1, 100000)) and (l.who == nil or type(l.who) == "table") or false
end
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
local function sameWriter(a, b) return type(a) == "string" and a:match("^[^|]*|") == b:match("^[^|]*|") end
-- A line only Inner Council may write, whatever the raid's rule.
local function councilLine(r, key)
    return not (r.k == "item" or r.k == "fix") or (r.pts or 0) ~= 0 or r.k == "item" and not isRule(r.rule) or r.k == "fix" and not sameWriter(r.ob, key)
end
-- A writer outside Inner Council: only what a Soft Reserve gave out, as its organizer or with its loot job. The rule kept
-- here decides, never what the line says of itself. Gives back why not, or "gap" for a correction ahead of its line.
ns.MEMBER_BOOK_MAX = 500
local function memberMay(db, r, ctx, key, n)
    if councilLine(r, key) then return "only Inner Council writes this" end
    if n > ns.MEMBER_BOOK_MAX then return "too many loot lines" end
    local rule = ns.raidRule(db, r.event)
    if not (rule and isRule(rule.rule) and (ns.sameName(rule.org, ctx.who) or ns.raidJob(db, r.event, ctx.who, "loot"))) then
        miss(ctx.who, r.event)
        return "only the raid's leader or Inner Council writes this"
    end
    local books = ns.raidBooks(db)
    if r.k == "fix" then
        local of, book = whole(r.of, 1, r.ob == key and n - 1 or 100000), books[r.ob]
        if not of then return "only your own lines" end
        local l = book and (book.lines[of] or book.wait[of])
        if not l then return "gap" end
        if l.k ~= "item" or l.event ~= r.event then return "only your own items of that raid" end
    end
    if not books[key] then
        -- Twenty books of one raid, as a member may start a new one each night.
        local many = 0
        for _, b in pairs(books) do
            local _, l = next(b.lines[1] and b.lines or b.wait)
            if l and l.event == r.event and ns.sameName(b.by, ctx.who) then many = many + 1 end
        end
        if many >= 20 then return "too many loot books" end
    end
end
-- 0.252.0: an older version kept lines without their cap and weekly loss. The same line, heard again, fills what is empty
-- and never changes what is there.
local function fill(l, r)
    if not (l and GIVES[l.k]) or l.cap and l.fade or l.k ~= r.k or l.at ~= math.floor(r.at) or l.pts ~= r.pts then return end
    local cap, fade = l.cap, l.fade
    l.cap, l.fade = cap or stamp(r, "cap", 10000), fade or stamp(r, "fade", 100)
    if l.cap ~= cap or l.fade ~= fade then ns.raidBookV = (ns.raidBookV or 0) + 1 end
end
-- Books with such lines are asked for again: key -> {done = checked up to here, last = the last of them}. Lines from
-- before the version cannot lack anything. The list is made once each session, as someone may go back to an older version
-- for a while. ok: heard from its writer by this version, or from an Officer sure of it, so it lacks nothing.
ns.LOOT_STAMPED = 1798243200   -- December 26, 2026, 00:00 UTC
local function lacks(l) return sane(l) and GIVES[l.k] and l.at >= ns.LOOT_STAMPED and not l.ok and not (l.cap and l.fade) end
local listed = setmetatable({}, {__mode = "k"})   -- the ledger's part -> its list was made in this session
function ns.raidRefill(db, me)
    local p = ns.pve(db)
    if type(p.refill) ~= "table" or not listed[p] then
        listed[p], p.refill = true, {}
        p.refillOff = type(p.refillOff) == "table" and p.refillOff or {}   -- key -> asked in vain up to here
        for key, b in pairs(ns.raidBooks(db)) do
            local from, last
            for i, l in ipairs(b.lines) do
                if i > (tonumber(p.refillOff[key]) or 0) and lacks(l) then from, last = from or i, i end
            end
            if from and not ns.sameName(b.by, me) then p.refill[key] = {done = from - 1, last = last} end
        end
    end
    return p.refill
end
-- Line n was sent again by its writer, or by an Officer sure of it: one step further, and the book leaves the list at its last such line.
local function refilled(db, key, n)
    local x = type(ns.pve(db).refill) == "table" and db.pve.refill[key]
    if not x or n ~= x.done + 1 then return false end
    x.done = n
    if n >= x.last then db.pve.refill[key] = nil end
    return true
end
-- After ten asks with no answer for a writer who is no Officer now, nobody has more to tell.
function ns.raidRefillTried(db, roster)
    local refill = type(ns.pve(db).refill) == "table" and db.pve.refill or {}
    for key, x in pairs(refill) do
        local b = ns.raidBooks(db)[key]
        if not b then refill[key] = nil
        elseif not ns.onCouncil(roster, b.by) then
            x.tries = (x.tries or 0) + 1
            if x.tries > 10 then refill[key], db.pve.refillOff[key] = nil, x.last end
        end
    end
end
-- A record's line as it is kept, or nil when something in it is wrong.
local function readLine(r)
    if not sane(r) then return nil end
    local who = {}
    if r.who ~= nil then
        if #r.who > 80 then return nil end
        for i, x in ipairs(r.who) do
            if type(x) ~= "string" then return nil end
            who[i] = clean(x):sub(1, 40)
        end
    end
    return {k = r.k, event = r.event, day = r.day, place = (words(r.place) or ""):sub(1, 80), at = math.floor(r.at), who = #who > 0 and who or nil, pts = r.pts, item = words(r.item),
        id = r.id, to = words(r.to), why = words(r.why), boss = words(r.boss), rule = type(r.rule) == "string" and r.rule:sub(1, 10) or nil,
        ob = type(r.ob) == "string" and r.ob:sub(1, 60) or nil, of = r.of, cap = stamp(r, "cap", 10000), fade = stamp(r, "fade", 100),
        roll = r.k == "item" and ns.rollNumber(r.roll) or nil}
end
-- A number whose line nobody can take stays as an empty line, so the lines after it are not lost. It counts for nothing.
local EMPTY = "none"
-- relay: the Officer who passed the line on. Such a line only fills a number that is still empty. It keeps the Officer's
-- name in `via`, and the writer's own line takes its place. A writer who got their own lines back says so with `via` too.
-- `seen`: the writer was asked about a line with `via` and has no other.
local function takeLine(db, r, ctx, relay)
    if not (num(r.n, 1, 100000) and num(r.b, 0, 1e14)) or sane(r) and r.at > ctx.now + 600 then return nil, "invalid loot line" end
    local n, council = r.n, ctx.rank == "Inner Council"
    local key = bookKey(ctx.who, r.b)
    local books = ns.raidBooks(db)
    local book = books[key]
    local line = readLine(r)
    if not line and not council then return nil, "invalid loot line" end
    local via = relay or r.via ~= nil and ctx.who or nil
    local old = book and (book.lines[n] or book.wait[n])
    if old and (via or not old.via and (old.k ~= EMPTY or not line)) then
        if council and line then fill(old, line) end
        if not relay then old.seen = old.via and true or nil end
        if council and line and GIVES[old.k] and (not relay or ctx.sure) then old.ok = true end
        return key, council and (not relay or ctx.sure) and refilled(db, key, n) and "again" or "known"
    end
    if line and not council then
        local why = memberMay(db, r, ctx, key, n)
        if why == "gap" then return key, "gap" end
        if why then return nil, why end
    end
    if not book then book = {by = ctx.who, b = r.b, lines = {}, wait = {}}; books[key] = book end
    local empty = not line
    line = line or {k = EMPTY, event = "", day = "", at = 0}
    line.via, line.ok = via, council and GIVES[line.k] and (not relay or ctx.sure) or nil
    ns.raidBookV = (ns.raidBookV or 0) + 1
    if old and book.lines[n] then
        -- The writer's own word in place of a passed on line. The same line again is no news.
        old.via, old.seen, old.ok = nil, nil, line.ok
        local same = ns.toJson(old) == ns.toJson(line)
        book.lines[n] = line
        return key, refilled(db, key, n) and "again" or same and "known" or empty and "empty" or "new"
    end
    book.wait[n] = line
    local added = 0
    while book.wait[#book.lines + 1] do
        local i = #book.lines + 1
        book.lines[i], book.wait[i], added = book.wait[i], nil, added + 1
    end
    return key, added == 0 and "gap" or empty and "empty" or "new"
end
-- more: the sender has further lines for me. what: "more" and "again" ask once more, slowly.
local function takeLines(db, r, ctx, relay)
    local new, again
    for _, l in ipairs(r.list) do
        if type(l) == "table" then
            local key, what = takeLine(db, l, ctx, relay)
            if key and (what == "new" or what == "empty") then new = true end
            if key and what == "again" then again = key end
        end
    end
    return "lines", r.more == true and (new or again) and "more" or again and db.pve.refill[again] and "again" or new and "new" or "known"
end
ns.addPveRecord("udl.raid-line", {feature = "raidloot", heard = "rlLineHeard", take = takeLine})
ns.addPveRecord("udl.raid-lines", {feature = "raidloot", label = "Loot book", heard = "rlHeard", take = function(db, r, ctx)
    if type(r.list) ~= "table" then return nil, "invalid loot lines" end
    return takeLines(db, r, ctx)
end})
-- 0.252.0, the owner's decision: Inner Council passes on the book of a writer who left the guild or is no Officer now.
-- name and b: whose book. The lines keep the writer's name. A writer who is an Officer now sends their own, but for an
-- older book, whose file may be gone, and for the writer who lost it.
local function newerBook(db, name, b)
    for _, x in pairs(ns.raidBooks(db)) do if ns.sameName(x.by, name) and x.b > b then return true end end
    return false
end
ns.addPveRecord("udl.raid-relay", {feature = "raidloot", label = "Loot book", council = true, heard = "rlHeard", take = function(db, r, ctx)
    local name, b = r.name, whole(r.b, 0, 1e14)
    if not (ns.oneName(name) and b and type(r.list) == "table") then return nil, "invalid loot lines" end
    local mine, s = ns.sameName(name, ctx.me), ns.raidSession(db, ctx.now)
    if mine and ns.pve(db).myBook == b then
        if s.sure then return nil, "my own book" end
    elseif not mine and ns.onCouncil(ctx.roster, name) and not newerBook(db, name, b) then return nil, "that Officer sends their own lines" end
    for _, l in ipairs(r.list) do if type(l) == "table" then l.b = b end end
    local key, what = takeLines(db, r, {who = name, rank = "Inner Council", now = ctx.now, sure = r.sure == true}, ctx.who)
    if mine and what ~= "known" then s.lost = true end   -- they had more of my lines than I do
    return key, what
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
-- Seconds between two asks, seconds between two answers to one member, and members answered at once.
ns.LOOT_ASK, ns.LOOT_SERVE, ns.LOOT_AT_ONCE = 330, 300, 3
-- The books of which the one who asks has more lines than I do, and which they can send: their own, or as an Officer that of
-- a former one. book key -> my number of lines, five at most, or nil.
function ns.raidLacks(db, roster, who, have, me)
    local keys, out, books = {}, {}, ns.raidBooks(db)
    for key in pairs(type(have) == "table" and have or {}) do
        local by = type(key) == "string" and #key <= 60 and key:match("^([^|]+)|%d+$")
        if by and by ~= low(me) and ns.raidHas(have, key) > (books[key] and #books[key].lines or 0)
            and (by == low(who) or ns.onCouncil(roster, who) and not ns.onCouncil(roster, by)) then keys[#keys+1] = key end
    end
    table.sort(keys)
    for i = 1, math.min(5, #keys) do out[keys[i]] = books[keys[i]] and #books[keys[i]].lines or 0 end
    return next(out) and out or nil
end
-- How many lines of a book an ask says are there. Any other kind of value counts as none.
function ns.raidHas(have, key) return type(have) == "table" and whole(have[key], 0, 1e6) or 0 end
-- Second: whether more lines are left.
local function linesFrom(book, from, max)
    local out, last = {}, #book.lines
    for i = from, math.min(last, from + max - 1) do
        local l, r = book.lines[i], {n = i, b = book.b}
        if sane(l) then for k, v in pairs(l) do r[k] = v end
        else r.k, r.event, r.day, r.at = EMPTY, "", "", 0 end
        r.via, r.seen, r.ok = type(l) == "table" and l.via and true or nil, nil, nil
        out[#out+1] = r
    end
    return out, from + #out <= last
end
local function byAge(books, keys) table.sort(keys, function(x, y) if books[x].b ~= books[y].b then return books[x].b < books[y].b end return x < y end) return keys end
-- What to pass on for an ask: {name, b, list, more, sure}, oldest book first, at most `max` lines in all. sure: these lines
-- lack nothing an older version left out. only: no books but those that `have` names.
function ns.raidRelay(db, roster, have, max, asker, only)
    local keys, out, left, books = {}, {}, max, ns.raidBooks(db)
    for key, book in pairs(books) do
        if #book.lines > ns.raidHas(have, key) and whole(book.b, 0, 1e14) and (not only or have[key] ~= nil) then
            local may = not ns.onCouncil(roster, book.by) or ns.sameName(book.by, asker)
            if not may and newerBook(db, book.by, book.b) then   -- an Officer who is online sends it
                may = true
                for n, m in pairs(roster) do if ns.sameName(n, book.by) and m.online then may = false end end
            end
            if may then keys[#keys+1] = key end
        end
    end
    for _, key in ipairs(byAge(books, keys)) do
        local x = out[#out]
        if left < 1 then x.more = true break end
        local list, more = linesFrom(books[key], ns.raidHas(have, key) + 1, left)
        left = left - #list
        local sure = true
        for _, r in ipairs(list) do r.via = nil; if lacks(books[key].lines[r.n]) then sure = nil end end
        out[#out+1] = {name = books[key].by, b = books[key].b, list = list, more = more or nil, sure = sure}
    end
    return out
end
-- What a member's addon already has: book key -> number of lines. Those with more answer that member alone.
ns.addPveRecord("udl.raid-ask", {feature = "raidloot", heard = "rlAskHeard", take = function(db, r)
    if type(r.have) ~= "table" then return nil, "invalid ask" end
    return "ask", r.have
end})
-- With a roster: a book to be checked for what an older version left out counts as shorter. Second: books with a line that
-- was passed on, and up to where the writer, who is here and may have written it, has been asked about them.
function ns.raidHave(db, roster, me)
    local out, check = {}, {}
    local refill = roster and ns.raidRefill(db, me) or {}
    for key, b in pairs(ns.raidBooks(db)) do
        local x = refill[key]
        out[key] = x and math.min(#b.lines, x.done) or #b.lines
        if roster and not ns.sameName(b.by, me) then
            local here
            for n, m in pairs(roster) do if ns.sameName(n, b.by) then here = m end end
            for i, l in ipairs(here and b.lines or {}) do
                if l.via and not l.seen and (here.rank == "Inner Council" or not councilLine(l, key)) then check[key] = i - 1 break end
            end
        end
    end
    return out, next(check) and check or nil
end
-- The next line of my book, as fields for a record. member: I am no Officer now. A book with lines only Inner Council may
-- write then ends, as those that nobody heard would keep back every line after them.
function ns.raidLineFields(db, me, now, f, member)
    local p, s = ns.pve(db), ns.raidSession(db, now)
    local key, b = ns.myRaidBook(db, me, now)
    local books = ns.raidBooks(db)
    local ends = not s.sure
    for _, l in ipairs(member and books[key] and books[key].lines or {}) do ends = ends or councilLine(l, key) end
    if ends then
        p.myBook = math.max(now, b + 1)
        while books[bookKey(me, p.myBook)] do p.myBook = p.myBook + 1 end
        s.sure, s.lost = "file", nil
        key, b = ns.myRaidBook(db, me, now)
    end
    f.n, f.b = (books[key] and #books[key].lines or 0) + 1, b
    return f, key
end
-- Another member's ask shows how many lines of my book they hold. Gives true when they hold more, the first time.
function ns.raidShown(db, me, now, have)
    local p, s = ns.pve(db), ns.raidSession(db, now)
    if not p.myBook or s.sure == "file" then return false end
    local key = bookKey(me, p.myBook)
    local mine, theirs = ns.raidBooks(db)[key], ns.raidHas(have, key)
    mine = mine and #mine.lines or 0
    if theirs > mine then
        local first = not s.lost
        s.lost, s.sure = true, nil
        return first
    end
    if theirs == mine and mine > 0 and not s.lost then s.sure = "heard" end
    return false
end
-- My lines from number `from` on, as records, at most `max` of them. member: the list stops at the first line nobody would
-- take from me. Inner Council passes those on.
local function myLines(book, key, from, max, member)
    local out, more = linesFrom(book, from, max)
    for i = 1, member and #out or 0 do
        if councilLine(out[i], key) then for k = #out, i, -1 do out[k] = nil end return out, false end
    end
    return out, more
end
function ns.myRaidLines(db, me, from, max, member)
    local p = ns.pve(db)
    local key = p.myBook and bookKey(me, p.myBook)
    local book = key and ns.raidBooks(db)[key]
    if not book then return {} end
    return (myLines(book, key, from, max, member))
end
-- What I answer to an ask, from all my books, oldest first: {b, list, more}, at most `max` lines in all.
function ns.myRaidAnswer(db, me, have, check, max, member, only)
    local books, keys, out, left = ns.raidBooks(db), {}, {}, max
    for key, b in pairs(books) do if ns.sameName(b.by, me) and whole(b.b, 0, 1e14) and (not only or have[key] ~= nil) then keys[#keys+1] = key end end
    for _, key in ipairs(byAge(books, keys)) do
        local from = ns.raidHas(have, key)
        if type(check) == "table" and check[key] ~= nil then from = math.min(from, ns.raidHas(check, key)) end
        local list, more = myLines(books[key], key, from + 1, math.max(left, 1), member)
        if #list > 0 then
            if left < 1 then out[#out].more = true break end
            left = left - #list
            out[#out+1] = {b = books[key].b, list = list, more = more or nil}
        end
    end
    return out
end

-- One name for a boss, however it was typed.
function ns.raidBoss(name) return (clean(name):gsub("^%s+", ""):gsub("%s+$", "")):lower() end
local function earlier(a, b)
    if a.l.at ~= b.l.at then return a.l.at < b.l.at end
    if a.key ~= b.key then return a.key < b.key end
    return a.n < b.n
end
-- Every line, newest first. A line that was corrected carries `void`, the line that did it. 0.252.0: two Officers may each
-- give the same points inside a raid. The earliest line that stands counts, the others carry `twice`, its writer's name.
function ns.raidLines(db)
    local out, void, own = {}, {}, {}   -- own: lines corrected by their own writer
    for key, b in pairs(ns.raidBooks(db)) do
        for i, l in ipairs(b.lines) do
            if sane(l) then   -- a bad line is passed over, and the lines after it keep their numbers
                if l.k == "fix" and l.ob and l.of then -- Of two corrections the earliest is the one named.
                    local id, f = l.ob .. "#" .. l.of, {by = b.by, why = l.why, at = l.at, l = l, key = key, n = i}
                    if not void[id] or earlier(f, void[id]) then void[id] = f end
                    own[id] = own[id] or sameWriter(l.ob, key)
                end
                out[#out+1] = {l = l, by = b.by, key = key, n = i}
            end
        end
    end
    for _, x in ipairs(out) do
        x.void = void[x.key .. "#" .. x.n]
        if x.l.k == "come" or x.l.k == "boss" then x.once = x.l.k .. "|" .. (x.l.k == "boss" and ns.raidBoss(x.l.boss) or "") .. "|" .. x.l.event end
    end
    -- A writer who corrects such a line and gives it again keeps the place of the first one, so the right list counts, not
    -- another Officer's older double.
    local place = {}
    for _, x in ipairs(out) do
        if x.once and own[x.key .. "#" .. x.n] then
            local id = x.once .. "|" .. x.key:match("^[^|]*")
            if not place[id] or earlier(x, place[id]) then place[id] = x end
        end
    end
    -- Two Officers may list different members, so each member counts once for each raid and boss, from the first standing
    -- line that names them. only: whom a line counts for. first: the first such line. twice: who gave it before, when a
    -- line adds nobody.
    local stand, had = {}, {}
    for _, x in ipairs(out) do
        if x.once and not x.void then
            local was = place[x.once .. "|" .. x.key:match("^[^|]*")]
            x.place = was and earlier(was, x) and was or x
            stand[#stand+1] = x
        end
    end
    table.sort(stand, function(a, b) if a.place ~= b.place then return earlier(a.place, b.place) end return earlier(a, b) end)
    for _, x in ipairs(stand) do
        local h, by = had[x.once], nil
        if not h then h = {}; had[x.once], x.first = h, true end
        x.only = {}
        for _, n in ipairs(x.l.who or {}) do
            local k = low(ns.shortName(n))
            if not h[k] then h[k] = x; x.only[#x.only+1] = n
            elseif h[k] ~= x then by = (by == nil or by == h[k].by) and h[k].by or "others" end
        end
        if #x.only == 0 and not x.first then x.twice = by or "others" end
    end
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
                for _, n in ipairs(x.only or l.who or {}) do add(n, l.pts, l.cap) end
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
    local s = {items = 0, bosses = {}, there = 0}   -- there: members with points for attending
    for _, x in ipairs(ns.raidLines(db)) do
        if x.l.event == event and not x.void and not x.twice then
            if x.l.k == "item" and x.l.to then s.items = s.items + 1
            elseif x.l.k == "come" then s.come, s.there = x.first and x.l or s.come, s.there + #x.only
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
    elseif x.twice then text = text .. ". Does not count: " .. x.twice .. " gave it first"
    elseif x.only and #x.only < #(l.who or {}) then text = text .. ". Counts for " .. (#x.only == 1 and x.only[1] or #x.only .. " of them") .. ", the others had it already" end
    return ns.displayDate(l.day) .. " " .. text .. " (" .. x.by .. (l.via and ", passed on by " .. l.via or "") .. ")"
end

-- Soft Reserve with bonus: past raids in which this member reserved the item, was there, and did not get it.
-- Winning the item starts the count again.
-- 0.254.0 (owner, Decide 214): only a raid with the member on its attendance list counts. One with no list counted before.
local function missedContext(db, item, id)
    local won, there = {}, {}
    for _, x in ipairs(ns.raidLines(db)) do
        local l = x.l
        if not x.void then
            if l.k == "item" and l.to and ns.sameItem(l.item, l.id, item, id) then
                local r = ns.raidRule(db, l.event)
                local when = r and r.starts or l.day .. " 23:59"
                local k = low(l.to)
                if not won[k] or when > won[k] then won[k] = when end
            elseif l.k == "come" then
                there[l.event] = there[l.event] or {}
                for _, n in ipairs(l.who or {}) do there[l.event][low(n)] = true end
            end
        end
    end
    return {won = won, there = there}
end
function ns.missedReserves(db, who, item, id, starts, ctx)
    ctx = ctx or missedContext(db, item, id)
    local whoLow = low(who)
    local won, there, n = ctx.won[whoLow] or "", ctx.there, 0
    for event, r in pairs(ns.pvePart(db, "rules")) do
        local att = db.attendance and db.attendance[event]
        local present = (there[event] and there[event][whoLow]) or (att and type(att.present) == "table" and att.present[whoLow])
        if r.rule == "srb" and r.starts < starts and r.starts > won and present and not ns.raidWasOff(db, event) then
            for _, x in ipairs(ns.reservesOf(db, event, who)) do if ns.sameItem(x.item, x.id, item, id) then n = n + 1 break end end
        end
    end
    return n
end

-- One item ----------------------------------------------------------------------------------------------------------
-- up = {token, item, id, rule, event, need = {name -> true/false}, rolls = {name -> n}, votes = {officer -> name}}
-- more = {name -> {later rolls}}
-- there: names in the raid. Returns rows best first: {who, score, note}, whether the top is still even, and who may ask.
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
    local missCtx = up.rule == "srb" and not open and missedContext(db, up.item, up.id) or nil
    for _, n in ipairs(names) do
        local k, row = low(n), {who = n}
        if isRule(up.rule) then
            local roll = up.rolls[k]
            local missed = up.rule == "srb" and not open and ns.missedReserves(db, n, up.item, up.id, rule and rule.starts or "9999", missCtx) or 0
            local bonus = missed * (rule and rule.bonus or 0)
            row.score = roll and roll + bonus or nil
            row.note = roll and (bonus > 0 and ("rolled %d and %d bonus"):format(roll, bonus) or ("rolled %d"):format(roll)) or bonus > 0 and ("no roll yet, %d bonus"):format(bonus) or "no roll yet"
            row.passes = up.need[k] == false or nil   -- shown behind the note (G.rlNote)
            row.why = (open and "Nobody reserved it, " or "Reserved it, ") .. row.note
            if not open and ns.reserveLate(db, up.event, n) then
                row.note, row.why = row.note .. ", reserve came late", row.why .. ". The reserve arrived after the raid began"
            end
        elseif up.rule == "souls" then
            -- Only a roll made after paying counts.
            row.score = up.rolls[k]
            row.note = up.rolls[k] and ("paid, rolled %d"):format(up.rolls[k]) or "paid, no roll yet"
            row.why = ("Paid %d Souls, %s"):format(up.price or 0, up.rolls[k] and "rolled " .. up.rolls[k] or "no roll read")
        elseif up.rule == "dkp" then
            row.score = ns.dkp(db, n)
            row.note = ns.plural(row.score, "point")   -- a roll counts only between even points: ns.raidTie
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
        if (a.passes or false) ~= (b.passes or false) then return not a.passes end
        if (a.score ~= nil) ~= (b.score ~= nil) then return a.score ~= nil end
        if (a.guest or false) ~= (b.guest or false) and a.score then return not a.guest end
        if a.score ~= b.score then return a.score > b.score end
        if a.rank ~= b.rank then return (a.rank or 0) > (b.rank or 0) end
        return a.who < b.who
    end)
    if up.rule == "dkp" and #rows > 0 then
        local top = nil
        for _, row in ipairs(rows) do
            if not row.passes and row.score and (not top or row.score > top) then top = row.score end
        end
        for _, row in ipairs(rows) do
            if (row.passes or not top or row.score ~= top) and not row.why:find("^Has ") then
                row.why = "Has " .. row.note .. ", chosen by leader"
            end
        end
    end
    return rows, ns.raidTie(rows, up), open
end
-- Edge 1: rank among equal scores, and the highest says why. Edge 2: guests after members, except under Loot Council.
function ns.raidEdge(rows, edge, key, rankOf)
    local function at(row) local r = rankOf(row.who); return r and (RANK_AT[r] or .5) or 0 end
    for _, a in ipairs(rows) do
        if not a.passes then
            if edge == 2 and key ~= "lc" then a.guest = at(a) == 0 or nil
            elseif edge == 1 and a.score and not (key == "lc" and a.score == 0) then a.rank = at(a) end
        end
    end
    for _, a in ipairs(rows) do
        if not a.passes then
            local beats, top, over = false, true, false
            for _, b in ipairs(rows) do
                if not b.passes then
                    if a.rank and b ~= a and b.score == a.score then beats, top = beats or a.rank > b.rank, top and a.rank > b.rank end
                    over = over or b.guest and not a.guest and a.score and b.score and b.score >= a.score
                end
            end
            if beats and top then a.tag = "higher rank at a tie" elseif over then a.tag = "members before guests" elseif a.guest then a.note = a.note .. ", guest" end
            if over and key == "dkp" then a.why = "Has " .. a.note end   -- a guest here holds as many points or more
        end
    end
    for _, a in ipairs(rows) do if a.tag then a.note = a.note .. ", " .. a.tag; if a.why ~= "" then a.why = a.why .. ", " .. a.tag end end end
end

-- 0.252.0: rolls that break a tie at the top. A member's own rolls count in the order they were made: the first is the roll for
-- the item, and each later one belongs to the next tie that member stands in (under DKP the first one too). Nothing here asks
-- when a line arrived, so a late "need", "paid" or roll of another member gives the same answer on every addon. A roll nobody
-- needs changes nothing, and is not shown.
-- rows: best first. Sets ties (the tie rolls made) and again (must roll now) on a row. Returns whether it is still even.
function ns.raidTie(rows, up)
    local a, group, off = rows[1], {}, up.rule == "dkp" and 0 or 1
    if not (a and a.score) or a.passes then return false end
    for _, b in ipairs(rows) do if not b.passes and b.score == a.score and b.rank == a.rank and b.guest == a.guest then group[#group+1] = b end end
    if up.rule == "lc" or #group < 2 then return #group > 1 end
    -- Who passes gives way, while another is left.
    local stay = {}
    for i, b in ipairs(group) do b.at = i; if up.need[low(b.who)] ~= false then stay[#stay+1] = b end end
    for _, b in ipairs(group) do b.ties = {}; b.gone = #stay > 0 and up.need[low(b.who)] == false or nil end
    local left, even = #stay > 0 and stay or group, false
    for round = 1, 21 do
        if #left < 2 then break end
        local best, open = 0, false
        for _, b in ipairs(left) do
            local k = low(b.who)
            local n = off + round
            local roll = n == 1 and up.rolls[k] or n > 1 and ((up.more or {})[k] or {})[n - 1] or nil
            b.ties[round] = roll
            if roll then best = math.max(best, roll) else b.again, open = true, true end
        end
        if open then even = true break end
        local top = {}
        for _, b in ipairs(left) do if b.ties[round] == best then top[#top+1] = b end end
        left = top
    end
    table.sort(group, function(x, y)
        if x.gone ~= y.gone then return not x.gone end
        for i = 1, 21 do
            local m, n = x.ties[i] or 0, y.ties[i] or 0
            if m ~= n then return m > n end
        end
        return x.at < y.at
    end)
    for i, b in ipairs(group) do
        rows[i] = b
        if #b.ties > 0 then
            local text = (#b.ties > 1 and ", tie rolls " or ", tie roll ") .. table.concat(b.ties, " and ")
            b.note, b.why = b.note .. text, b.why .. text
        end
        if b.again then b.note = b.note .. (off + #b.ties == 0 and ", rolls now" or ", rolls again") end
    end
    return even or #left > 1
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
    -- 0.252.0: the numbers of an item with a random ending, so everyone sees the same item. Older versions ignore it.
    if kind == "link" then return ("RK:%d:%s"):format(token, a) end
    if kind == "won" then return ("RW:%d:%s"):format(token, tostring(a)):sub(1, 250) end
    return ("RX:%d"):format(token)
end
-- A name from another member: no escape codes, no line breaks, and no longer than a name sent by this addon.
local function sentItem(token, rule, id, item, top)
    item = item:gsub("[|%c]", ""):sub(1, 60)
    if item == "" then return nil end
    return {kind = "up", token = tonumber(token), rule = rule, id = ns.itemId(id), item = item, top = top}
end
function ns.raidItemRead(text)
    local token, rule, id, item = text:match("^RI:(%d+):(%a+):(%d+):(.+)$")
    if token then return ns.RAID_RULE_BY[rule] and sentItem(token, rule, id, item) or nil end
    local st, top, sid, sitem = text:match("^RS:(%d+):([01]):(%d+):(.+)$")
    if st then return sentItem(st, "souls", sid, sitem, top == "1") end
    local pt = text:match("^RP:(%d+)$")
    if pt then return {kind = "paid", token = tonumber(pt)} end
    local lt, tail = text:match("^RK:(%d+):([%d:%-]+)$")
    if lt then return ns.itemTailOk(tail) and {kind = "link", token = tonumber(lt), tail = tail} or nil end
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
    local who, pts, why = tostring(text or ""):match("^%s*(%S.-)%s+([+-]?%d+)%s+(%S.-)%s*$")
    if not (who and ns.oneName(who)) then return nil end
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
