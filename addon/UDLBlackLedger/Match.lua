local _, ns = ...

-- 0.98.0: Proof that confirms itself, Oaths that find you and The last word.
-- Proof that confirms itself: a game log line is marked when guildmates' addons shared a record of the same kill
-- or boss. Matching never verifies. Inner Council still judges.
-- Oaths that find you: one suggestion a day, at most, of an approved Oath at your rank that fits what you did
-- this week. The member still swears it in Plan my Path.
-- The last word: a member stakes 5 to 25 of their own Souls on the enemy who killed them. A guildmate who
-- kills that enemy in the open world takes the stake. It ends in 24 hours or when the member logs in, and
-- unclaimed Souls return. Souls only, never Favor or gold.

local function short(name) return ns.shortName and ns.shortName(name) or tostring(name or "") end

-- Proof that confirms itself ---------------------------------------------------------------------------
ns.MATCH_KILL_WINDOW = 90       -- seconds between your kill and a guildmate's, in one zone
ns.MATCH_BOSS_SLACK = 600       -- seconds a run report may trail its last boss
ns.MATCH_KEEP = 300             -- guildmates' kills kept

function ns.matchKills(db)
    db.matchKills = type(db.matchKills) == "table" and db.matchKills or {}
    return db.matchKills
end
-- Every guildmate's kill the addon hears is kept briefly: who, where and when. No enemy name is needed.
local oldNote = ns.noteWarEvent
function ns.noteWarEvent(db, record, sender, now)
    local a, b = oldNote(db, record, sender, now)
    if a and type(record) == "table" and record.kind == "kill" then
        local at = tonumber(record.at) or (ns.isoToTime and ns.isoToTime(record.at)) or tonumber(now) or 0
        local list, who = ns.matchKills(db), short(sender)
        local known = false
        for _, k in ipairs(list) do if k.by == who and k.at == at then known = true; break end end
        if not known then
            table.insert(list, 1, {by = who, zone = tostring(record.zone or ""), at = at})
            while #list > ns.MATCH_KEEP do table.remove(list) end
        end
    end
    return a, b
end
local function runHasMember(g, name)
    if not name or name == "" then return false end
    if ns.sameName(g.by, name) then return true end
    for _, n in ipairs(g.with or {}) do
        if ns.sameName(n, name) then return true end
    end
    for n in pairs(g.reporters or {}) do
        if ns.sameName(n, name) then return true end
    end
    return false
end
local function sameRunPlace(place, zone, bosses, bossName)
    if not zone or zone == "" or not place or place == "" then return true end
    if place == zone then return true end
    if ns.placeKey then
        local kp = ns.placeKey(place, bosses)
        local kz = ns.placeKey(zone, bossName)
        if kp == kz then return true end
        return kp:lower():gsub("^the ", "") == kz:lower():gsub("^the ", "")
    end
    return place:lower():gsub("^the ", "") == zone:lower():gsub("^the ", "")
end
-- The guildmates whose shared records match one game log entry. Sorted names.
function ns.matchFor(db, entry, me)
    local set = {}
    if type(entry) ~= "table" or not tonumber(entry.t) then return {} end
    if entry.kind == "kills" then
        for _, k in ipairs(ns.matchKills(db)) do
            if not ns.sameName(k.by, me) and math.abs(k.at - entry.t) <= ns.MATCH_KILL_WINDOW
                and (k.zone == "" or not entry.zone or entry.zone == "" or k.zone == entry.zone) then
                set[k.by] = true
            end
        end
    elseif entry.kind == "boss" and type(entry.data) == "table" and entry.data.name then
        local want = tostring(entry.data.name):lower()
        for _, g in ipairs(type(db.guildRuns) == "table" and db.guildRuns or {}) do
            local start = tonumber(g.start) or 0
            local stop = start + (tonumber(g.minutes) or 0) * 60 + ns.MATCH_BOSS_SLACK
            local has = false
            for _, b in ipairs(g.bosses or {}) do
                if tostring(b):lower() == want then has = true; break end
            end
            if has and entry.t >= start - 60 and entry.t <= stop
                and sameRunPlace(g.place, entry.zone, g.bosses, entry.data.name)
                and runHasMember(g, me) then
                local reps
                if type(g.bossReporters) == "table" then
                    reps = g.bossReporters[want] or g.bossReporters[entry.data.name] or {}
                else
                    reps = g.reporters or {[tostring(g.by)] = true}
                end
                for name in pairs(reps) do
                    if not ns.sameName(name, me) then set[short(name)] = true end
                end
            end
        end
    end
    local names = {}
    for name in pairs(set) do names[#names+1] = name end
    table.sort(names)
    return names
end
function ns.matchLine(id, names)
    return ("[BL-MATCH %s] Matched by %d guildmate%s: %s"):format(tostring(id), #names, #names == 1 and "" or "s", table.concat(names, ", "))
end
-- The game log lines, with a match line under each entry guildmates' records bear out.
local oldLogLines = ns.logLines
function ns.logLines(db, questId, since)
    local lines = oldLogLines(db, questId, since)
    if not (ns.featureOn and ns.featureOn(db.ui, "proofmatch")) then return lines end
    local byId = {}
    for _, entry in ipairs(db.log or {}) do byId[tostring(entry.id)] = entry end
    local out = {}
    for _, line in ipairs(lines) do
        out[#out+1] = line
        local id = line:match("^%[BL%-LOG (%x+)%]")
        local names = id and byId[id] and ns.matchFor(db, byId[id], ns.me) or {}
        if #names > 0 then out[#out+1] = ns.matchLine(id, names) end
    end
    return out
end
-- From evidence text: the match names for each log id, and how many log lines there are.
function ns.parseMatches(evidence)
    local text = "\n" .. tostring(evidence or "")
    local found, matched, total = {}, 0, 0
    for _ in text:gmatch("\n%[BL%-LOG %x+%]") do total = total + 1 end
    for id, n, names in text:gmatch("\n%[BL%-MATCH (%x+)%] Matched by (%d+) guildmates?: ([^\n]*)") do
        local list = {}
        for name in names:gmatch("[^,]+") do
            name = name:gsub("^%s+", ""):gsub("%s+$", "")
            if name ~= "" and #list < 10 then list[#list+1] = name end
        end
        if not found[id] and #list > 0 then matched = matched + 1 end
        found[id] = list
    end
    return found, matched, total
end
function ns.matchSummary(evidence)
    local _, matched, total = ns.parseMatches(evidence)
    if matched == 0 then return nil end
    return ("Matched by guildmates' records: %d of %d log line%s. Matching is not verification. Inner Council still judges.")
        :format(matched, total, total == 1 and "" or "s")
end

-- Oaths that find you ----------------------------------------------------------------------------------
ns.OATH_FIND_DAYS = 7           -- what you did in this many days counts
ns.OATH_FIND_MIN = 3            -- fewer than this of anything suggests nothing
ns.OATH_FIND_REST = 7           -- days before the same Oath is suggested again

local function classWord(token)
    local t = tostring(token or ""):lower()
    if t == "" then return nil end
    if t == "deathknight" then return "Death Knight" end
    if t == "demonhunter" then return "Demon Hunter" end
    return t:sub(1, 1):upper() .. t:sub(2)
end
-- What the member did this week, as {n, activity, text, words}. words are looked for in an Oath's own text.
function ns.oathSignals(db, now)
    local since = (tonumber(now) or 0) - ns.OATH_FIND_DAYS * 86400
    local n = {kills = 0, battleground = 0, boss = 0, zone = 0, skill = 0, group = 0}
    for _, e in ipairs(db.log or {}) do
        if (tonumber(e.t) or 0) >= since and n[e.kind] then
            n[e.kind] = n[e.kind] + (e.kind == "kills" and (type(e.data) == "table" and tonumber(e.data.gain) or 1) or 1)
        end
    end
    local classes, top, topN = {}, nil, 0
    for _, k in ipairs(db.war and db.war.kills or {}) do
        if (tonumber(k.at) or 0) >= since and k.class and k.class ~= "" then
            local c = tostring(k.class):upper()
            classes[c] = (classes[c] or 0) + 1
            if classes[c] > topN or (classes[c] == topN and c < top) then top, topN = c, classes[c] end
        end
    end
    local out = {}
    local function add(count, activity, text, words)
        if count >= ns.OATH_FIND_MIN then out[#out+1] = {n = count, activity = activity, text = text:format(count), words = words or {}} end
    end
    if top then add(topN, "PvP", "You killed %d " .. classWord(top) .. "s this week", {classWord(top):lower()}) end
    add(n.kills, "PvP", "You made %d honorable kills this week", {"honorable kill"})
    add(n.battleground, "PvP", "You fought in %d battlegrounds this week", {"battleground"})
    add(n.boss, "PvE", "You defeated %d bosses this week", {"boss", "dungeon"})
    add(n.zone, "Reconnaissance", "You entered %d new zones this week", {"zone", "scout"})
    add(n.skill, "Logistics", "You raised a profession %d times this week", {"profession", "craft"})
    add(n.group, "Guild service", "You grouped with %d guildmates this week", {"guildmate", "group"})
    return out
end
-- The Oath that fits best. skip: [id] = true for Oaths chosen, on the Path, verified or lately suggested.
-- done: [id] = true for verified quests, so a later step of a chain is offered only after the one before it.
function ns.oathFind(db, rank, now, skip, done)
    if rank ~= "Initiate" and rank ~= "Squire" then return nil end
    local signals = ns.oathSignals(db, now)
    if #signals == 0 then return nil end
    local best
    for _, id in ipairs(ns.questsFor(rank, "Elective")) do
        local q = ns.catalog[id]
        if not (skip and skip[id]) and (not q.after or (done and done[q.after])) then
            local text = (q.name .. " " .. table.concat(q.objectives, " ")):lower()
            for _, s in ipairs(signals) do
                if s.activity == q.activity then
                    local score = s.n
                    for _, w in ipairs(s.words) do if text:find(w, 1, true) then score = score + 100 end end
                    if not best or score > best.score or (score == best.score and (q.favor < best.favor or (q.favor == best.favor and id < best.id))) then
                        best = {id = id, name = q.name, favor = q.favor, activity = q.activity, reason = s.text, score = score}
                    end
                end
            end
        end
    end
    return best
end
function ns.oathFindLine(f)
    return ("%s. Swear %s? %d Favor."):format(f.reason, f.name, f.favor)
end
-- One suggestion a day, at most. state: {day, id, reason, hidden, past = {[id] = day number}}.
function ns.oathFindToday(db, rank, now, day, skip, done)
    db.oathFind = type(db.oathFind) == "table" and db.oathFind or {}
    local st = db.oathFind
    st.past = type(st.past) == "table" and st.past or {}
    if st.day == day then
        local q = st.id and ns.catalog[st.id]
        if not q or st.hidden or (skip and skip[st.id]) then return nil end
        return {id = st.id, name = q.name, favor = q.favor, activity = q.activity, reason = st.reason}, false
    end
    local dayN = math.floor((tonumber(now) or 0) / 86400)
    local skipAll = {}
    for id in pairs(skip or {}) do skipAll[id] = true end
    for id, d in pairs(st.past) do
        if dayN - d < ns.OATH_FIND_REST then skipAll[id] = true else st.past[id] = nil end
    end
    local f = ns.oathFind(db, rank, now, skipAll, done)
    st.day, st.id, st.reason, st.hidden = day, f and f.id or nil, f and f.reason or nil, nil
    if f then st.past[f.id] = dayN end
    return f, f ~= nil
end

-- The last word ----------------------------------------------------------------------------------------
ns.LASTWORD_MIN, ns.LASTWORD_MAX = 5, 25
ns.LASTWORD_PAID = 2        -- last words a day that pay the one who avenged them
ns.LASTWORD_SECONDS = 86400
ns.LASTWORD_KEEP = 40
ns.LASTWORD_WAIT = 10   -- 0.228.0: seconds before a last word pays, so a kill reported twice pays once

function ns.lastWords(db)
    db.lastWords = type(db.lastWords) == "table" and db.lastWords or {}
    db.lastWords.all = type(db.lastWords.all) == "table" and db.lastWords.all or {}
    return db.lastWords
end
-- kind: stake {enemy, stake}, claim {id}, end {id}, ask {id}. A member speaks only for themselves: a record that
-- names another member, or is marked as passed on, is refused by every addon (0.102.0).
function ns.buildLastWord(kind, me, t, now)
    t = t or {}
    local at = math.floor(tonumber(t.at) or tonumber(now) or 0)
    local by = t.by or me
    local parts = {'{"schema":"udl.lastword","version":1,"kind":' .. ns.quote(kind) .. ',"by":' .. ns.quote(by)}
    parts[#parts+1] = ',"id":' .. ns.quote(t.id or (short(by) .. "-" .. at))
    if kind == "stake" then
        parts[#parts+1] = ',"enemy":' .. ns.quote(short(t.enemy)) .. ',"stake":' .. math.floor(tonumber(t.stake) or 0)
    end
    if t.by and not ns.sameName(t.by, me) then parts[#parts+1] = ',"relay":true' end
    parts[#parts+1] = ',"at":' .. at .. "}"
    return table.concat(parts)
end
function ns.lastWordOpen(rec, now)
    return rec and not rec.ended and not rec.claim and (now or 0) < rec.at + ns.LASTWORD_SECONDS
end
function ns.receiveLastWord(db, record, sender, roster, now, me)
    if not roster[sender] then return nil, "not a guild member" end
    local by = short(record.by)
    if not ns.sameName(by, sender) or record.relay == true then return nil, "a member speaks only for themselves" end
    local id, at = tostring(record.id or ""), tonumber(record.at)
    if id == "" or #id > 60 or not at then return nil, "invalid last word" end
    local lw = ns.lastWords(db)
    local rec = lw.all[id]
    if record.kind == "stake" then
        local stake, enemy = tonumber(record.stake), short(record.enemy)
        if not stake or stake ~= math.floor(stake) or stake < ns.LASTWORD_MIN or stake > ns.LASTWORD_MAX then return nil, "the stake is 5 to 25 Souls" end
        if enemy == "" or #enemy > 40 then return nil, "no enemy" end
        if id ~= by .. "-" .. at then return nil, "invalid last word" end
        if at > now + 300 or at < now - ns.LASTWORD_SECONDS then return "lastword-old", rec end
        if rec then return "lastword-old", rec end
        -- One last word a member: a new one ends any older one of theirs.
        for _, r in pairs(lw.all) do if r.by == by and r.at < at then r.ended = true end end
        rec = {id = id, by = by, enemy = enemy, stake = stake, at = at}
        lw.all[id] = rec
        -- 0.228.0: over the limit, this member's own oldest word goes first, so one member cannot push out another's.
        -- 0.229.0: with none of their own, the oldest word of the member who holds the most goes.
        local n, own, count, most = 0, nil, {}, nil
        for _, r in pairs(lw.all) do
            n = n + 1
            count[r.by] = (count[r.by] or 0) + 1
            if r ~= rec and r.by == by and (not own or r.at < own.at) then own = r end
        end
        if n > ns.LASTWORD_KEEP and not own then
            for who, c in pairs(count) do if not most or c > count[most] or (c == count[most] and who < most) then most = who end end
            for _, r in pairs(lw.all) do if r ~= rec and r.by == most and (not own or r.at < own.at) then own = r end end
        end
        if n > ns.LASTWORD_KEEP and own then lw.all[own.id] = nil end
        return "lastword-stake", rec
    end
    if not rec then return nil, "unknown last word" end
    if record.kind == "claim" then
        if ns.sameName(by, rec.by) then return nil, "nobody avenges themselves" end
        if at > now + 300 then return nil, "dated in the future" end
        -- An ended word takes no claim, but for one: the owner's addon paid the stake back and then hears of a
        -- kill from before that. The owner's addon alone holds back and endedAt.
        local lateBack = rec.back and rec.endedAt and at < rec.endedAt
        if rec.ended and not rec.claim and not lateBack then return "lastword-old", rec end
        if (rec.settled and not lateBack) or rec.paid then return "lastword-old", rec end
        if at < rec.at or at > rec.at + ns.LASTWORD_SECONDS then return nil, "outside its day" end
        if rec.claim then
            if rec.claim.at < at or (rec.claim.at == at and rec.claim.by <= by) then return "lastword-old", rec end
            if at < rec.claim.at - 30 then return "lastword-old", rec end
        end
        rec.claim = {by = by, at = at}
        return "lastword-claim", rec
    elseif record.kind == "end" then
        if not ns.sameName(by, rec.by) then return nil, "only its owner ends it" end
        if rec.ended then return "lastword-old", rec end
        rec.ended = true
        return "lastword-end", rec
    elseif record.kind == "ask" then
        if not ns.sameName(by, rec.by) then return nil, "only its owner asks" end
        return "lastword-ask", rec
    end
    return nil, "invalid last word"
end
-- Open charges, soonest to end first. The member's own is left out when skipMe is set.
function ns.lastWordList(db, now, me, skipMe)
    local out = {}
    for _, r in pairs(ns.lastWords(db).all) do
        if ns.lastWordOpen(r, now) and not (skipMe and ns.sameName(r.by, me)) then out[#out+1] = r end
    end
    table.sort(out, function(a, b) if a.at ~= b.at then return a.at < b.at end return a.id < b.id end)
    return out
end
function ns.lastWordOn(db, enemy, now, me)
    for _, r in ipairs(ns.lastWordList(db, now, me, true)) do
        if r.enemy:lower() == short(enemy):lower() then return r end
    end
end
-- Your own standing last word: only one this addon staked itself (mine; session marks those from before 0.102.0),
-- so a record that merely carries your name is never settled or paid back.
function ns.lastWordMine(db, me)
    local mine
    for _, r in pairs(ns.lastWords(db).all) do
        if ns.sameName(r.by, me) and (r.mine or r.session) and not r.settled and (not mine or r.at > mine.at) then mine = r end
    end
    return mine
end
function ns.lastWordLeft(rec, now)
    local left = math.max(0, rec.at + ns.LASTWORD_SECONDS - (now or 0))
    if left >= 3600 then return ("%d h left"):format(math.floor(left / 3600)) end
    return ("%d min left"):format(math.max(1, math.ceil(left / 60)))
end
function ns.lastWordLine(rec, now, me)
    if ns.sameName(rec.by, me) then
        return ("Your last word: %d Souls on %s. %s."):format(rec.stake, rec.enemy, ns.lastWordLeft(rec, now))
    end
    return ("Kill %s for %s. %d Souls. %s."):format(rec.enemy, rec.by, rec.stake, ns.lastWordLeft(rec, now))
end
-- Parse "20 Gankor", "Gankor 20", "20" or "Gankor".
function ns.lastWordArgs(text, defaultStake)
    local stake, enemy
    for word in tostring(text or ""):gmatch("%S+") do
        if tonumber(word) then
            assert(not stake, "Type one stake and the enemy's first name only")
            stake = tonumber(word)
        else
            assert(not enemy, "Type one stake and the enemy's first name only")
            enemy = word
        end
    end
    return math.floor(stake or defaultStake or 10), enemy
end
