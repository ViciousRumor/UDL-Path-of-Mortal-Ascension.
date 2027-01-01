local _, ns = ...
-- 0.251.0: nobody misses it. A guild message reaches only who is online, and the game keeps nothing for the others.
-- What you made and what still counts is kept here and sent again when a guildmate comes online. An addon that has it
-- already takes no notice, and an older record never undoes a newer one.
local DAY = 86400
ns.KEPT_MAX = 60
ns.KEPT_KNOWN_MAX = 500
local function low(name) return ns.shortName(tostring(name or "")):lower() end
local function on(kind) return function(r) return kind .. ":" .. low(r.by) .. ":" .. tostring(r.id or r.week or "") end end

-- days: how long it counts. key: what it is about, nil when it is not kept. The newest about one thing wins.
-- council: only while you are Inner Council. still: is it still worth sending. votes: every seat sends the same record, so the seals do the counting.
-- A warband counts until a few hours after it starts.
local function bandOn(db, r, now) local w = ns.warbands(db)[r.id]; return w and ns.warbandLive(w, now) end   -- 0.255.0: the one number (Warbands.lua)
-- Leaving is told on after the warband closed too, or who was away would see it open.
local function bandMoved(db, r, now)
    if r.kind == "join" then return bandOn(db, r, now) end
    return ns.warbands(db)[r.id] ~= nil
end
local function warOn(db, r) local w = ns.wars(db)[r.id]; return w and w.status == "Active" end
ns.KEPT = {
    ["udl.war-declare"] = {council = true, days = 28, votes = true, key = function(r) return "war:" .. tostring(r.id) end, still = warOn},
    ["udl.war-truce"] = {council = true, days = 28, votes = true, key = function(r) return "war:" .. tostring(r.id) end},
    ["udl.blacklist"] = {council = true, days = 28, votes = true, key = function(r) return "black:" .. tostring(r.season) .. ":" .. low(r.name) end,
        still = function(_, r, now) return tonumber(r.season) == ns.season(now).n end},
    ["udl.chronicle-optout"] = {days = 400, stay = true, key = on("optout")},
    ["udl.grounds-pick"] = {council = true, days = 7, key = function(r) return (r.auto and "groundsauto:" or "grounds:") .. tostring(r.week) end,
        still = function(db, r, now)
            local p = ns.grounds(db).picks[tostring(r.week)]
            return tonumber(r.week) == ns.resetWeekStart(now) and not (r.auto and p and not p.auto)
        end},
    ["udl.guild-goal"] = {council = true, days = 8, key = function(r) return "goal:" .. tostring(r.week) end},
    ["udl.season-set"] = {council = true, days = 28, key = function(r) return "season:" .. tostring(r.season) end,
        still = function(_, r, now) return (tonumber(r.season) or 0) >= ns.season(now).n end},
    ["udl.war-chronicle"] = {council = true, days = 8, key = function(r) return "chronicle:" .. tostring(r.week) end},
    ["udl.question"] = {days = 7, key = function(r) return "question:" .. low(r.from) .. ":" .. tostring(r.id) end},
    ["udl.answer"] = {days = 7, key = function(r) return "answer:" .. low(r.from) .. ":" .. tostring(r.id) .. ":" .. tostring(r.at) end},
    ["udl.tip"] = {days = 90, key = on("tip")},
    ["udl.tip-mark"] = {days = 90, key = function(r)
        if r.kind == "helpful" then return on("helpful")(r) end
        return "pin:" .. tostring(r.id)
    end},
    ["udl.birthday"] = {days = 400, stay = true, key = function(r) return "birthday:" .. low(r.by) end},
    ["udl.road"] = {council = true, days = 200, key = function(r) return "road:" .. tostring(r.zone) .. ":" .. tostring(r.n) end},
    ["udl.ghostclear"] = {council = true, days = 90, key = function(r) return "ghost:" .. tostring(r.place) .. ":" .. tostring(r.boss) .. ":" .. low(r.who) end},
    ["udl.crown"] = {council = true, days = 30, key = function(r) return r.kind == "rally" and "rally" or nil end},
    ["udl.run"] = {days = 60, key = function(r) return "run:" .. low(r.by) .. ":" .. tostring(r.start) end, still = function(db, r)
        for _, g in ipairs(ns.guildRecords(db)) do if g.place == r.place then return g.minutes == r.minutes and #g.bosses == #r.bosses end end
    end},
    ["udl.bonegame"] = {days = 9, key = function(r)
        if r.kind == "pick-refusal" then
            return table.concat({"pick-refusal", low(r.by), tostring(r.week), low(r.subject), low(r.pick), tostring(r.pickedAt)}, ":")
        end
        if r.kind == "refusal" then return "refusal:" .. low(r.by) .. ":" .. tostring(r.id) .. ":" .. low(r.subject) end
        return "game:" .. tostring(r.kind) .. ":" .. low(r.by) .. ":" .. tostring(r.id or r.week) .. ":" .. tostring(r.pick or "")
    end, still = function(db, r, now)
        -- A prophecy heard after its stakes closed could be answered wrongly by an addon that missed the kill, and a
        -- week's picks heard after it could crown the wrong champion. A stake without its seal comes back by itself.
        local p = ns.games(db).oracle[tostring(r.id)]
        if r.kind == "prophecy" then return p and not p.result and now <= ns.oracleStakeBy(p) end
        if r.kind == "refusal" then return p and not p.result end
        if r.kind == "stake" then return p and not p.result and p.stakes[ns.shortName(r.by)] ~= nil end
        if r.kind == "seal" then return p and p.type == "ask" end
        if r.kind == "pick-refusal" then return now < ns.mondayStart((tonumber(r.week) or 0) + 2) end
        if r.kind == "pick" then
            local week = tonumber(r.week) or 0
            return now < ns.mondayStart(week + 1) and not ns.pickRefused(ns.draftOf(db, week), r.by, r.pick, r.at)
        end
        return r.kind == "final"
    end},
    ["udl.bond"] = {days = 60, key = function(r)
        if r.kind == "pact" or r.kind == "unpact" then return r.kind .. ":" .. low(r.by) end
        if r.kind == "warden-ask" then return "wardenask:" .. low(r.by) end
        if r.kind == "warden-seal" then return "warden:" .. low(r.member) end
        if r.kind == "warden-leave" then return "warden:" .. low(r.by) end
    end, still = function(db, r)
        if r.kind == "pact" then return false end   -- a pact tells itself every half hour
        if r.kind == "warden-ask" then return ns.bonds(db).asks[low(r.by)] ~= nil end
        return true
    end},
    ["udl.tourney-move"] = {days = 14, key = function(r)
        if r.kind == "cancel" then return "cupoff:" .. low(r.by) .. ":" .. tostring(r.id) end   -- 0.255.0: told to who was away
        return (r.kind == "join" or r.kind == "leave") and "cup:" .. low(r.by) .. ":" .. tostring(r.id) or nil
    end, still = function(db, r)
        local t = ns.tourneys(db)[r.id]
        if r.kind == "cancel" then return t and t.state == "Cancelled" end
        return t and t.state == "Sign-ups"
    end},
    ["udl.warband"] = {days = 7, key = on("warband"), still = bandOn},
    -- 0.255.0 (Decide 228): Unfinished business switched off. The empty list is told again to who was away, so it is
    -- off there too. A list with dungeons on it tells itself and is not kept.
    ["udl.unfinished"] = {days = 30, key = function(r) return tostring(r.list or "") == "" and "unfinished:" .. low(r.by) or nil end,
        still = function(db) return not ns.featureOn(db.ui, "unfinished") end},
    ["udl.warband-move"] = {days = 7, key = on("warbandmove"), still = bandMoved},
}

local function rule(json)
    local def = ns.KEPT[tostring(json):match('"schema"%s*:%s*"([^"]+)"') or ""]
    if not def then return nil end
    local ok, r = pcall(ns.decode, json)
    if not ok or type(r) ~= "table" then return nil end
    local key = def.key(r)
    if key then return def, key, r end
end
local function book(db, name)
    db[name] = type(db[name]) == "table" and db[name] or {}
    return db[name]
end
local function print1(json) return ns.fingerprint(ns.minify(json)) end
-- The newest record known about each thing: its fingerprint, its own time, and when this may be forgotten.
local function note(db, def, key, r, json, now)
    if def.votes then return end
    local known = book(db, "keptKnown")
    local rawAt = tonumber(r.at)
    local stamp = rawAt and math.min(rawAt, now) or nil
    known[key] = {f = print1(json), at = stamp, till = now + (def.days + 10) * DAY}
    local n = 0
    for k, v in pairs(known) do
        if type(v) ~= "table" or now > (tonumber(v.till) or 0) then known[k] = nil
        else n = n + 1 end
    end
    if n > ns.KEPT_KNOWN_MAX then
        local rows = {}
        for k, v in pairs(known) do rows[#rows + 1] = {k = k, till = tonumber(v.till) or 0} end
        table.sort(rows, function(a, b) if a.till ~= b.till then return a.till > b.till end return a.k < b.k end)
        for i = ns.KEPT_KNOWN_MAX + 1, #rows do known[rows[i].k] = nil end
    end
end

-- You sent a guild message: keep it when it counts for longer than today.
function ns.keep(db, json, now)
    local def, key, r = rule(json)
    if not def then return false end
    local kept, f = book(db, "kept"), print1(json)
    if kept[key] and kept[key].f == f then return false end
    db.keptSeq = (tonumber(db.keptSeq) or 0) + 1
    kept[key] = {json = json, f = f, at = now, n = db.keptSeq, till = now + def.days * DAY, stay = def.stay}
    note(db, def, key, r, json, now)
    local list, all, runs = {}, {}, 0
    for k, v in pairs(kept) do if not v.stay then all[#all+1] = {k = k, n = v.n or 0} end end
    table.sort(all, function(a, b) return a.n > b.n end)
    -- Dungeon runs keep 10 places at most, so they never push out what matters more.
    for _, e in ipairs(all) do
        if e.k:sub(1, 4) == "run:" then runs = runs + 1 end
        if e.k:sub(1, 4) == "run:" and runs > 10 then kept[e.k] = nil else list[#list+1] = e end
    end
    for i = ns.KEPT_MAX + 1, #list do kept[list[i].k] = nil end
    return true
end
-- What to send again now, oldest first: a record can depend on the one before it.
function ns.keptRecords(db, now, rank)
    local kept, list, out = book(db, "kept"), {}, {}
    for key, v in pairs(kept) do
        if type(v) ~= "table" or now > (tonumber(v.till) or 0) then kept[key] = nil
        else list[#list+1] = v end
    end
    table.sort(list, function(a, b) return (a.n or 0) < (b.n or 0) end)
    for _, v in ipairs(list) do
        local def, _, r = rule(v.json)
        local ok, still = true, def ~= nil
        if def and def.council and rank ~= nil and rank ~= "Inner Council" then still = false
        elseif def and def.still then ok, still = pcall(def.still, db, r, now) end
        if ok and still then out[#out+1] = v.json end
    end
    local known = book(db, "keptKnown")
    for key, v in pairs(known) do if type(v) ~= "table" or now > (tonumber(v.till) or 0) then known[key] = nil end end
    return out
end
-- What was made before this version: an opt-out, a birthday, your tips and what Inner Council sealed.
function ns.keepOld(db, me, now)
    if db.keptOld then return end
    db.keptOld = true
    if db.ui and db.ui.chronicleOut then ns.keep(db, ns.buildOptOut(me, true, now), now) end
    local b = type(db.birthdays) == "table" and db.birthdays[low(me)]
    if type(b) == "table" then ns.keep(db, ns.buildBirthday(me, b.month or 0, b.day or 0, b.at), now) end
    for class, list in pairs(ns.tips(db)) do
        if type(class) == "string" and type(list) == "table" then
            for id, t in pairs(list) do
                if type(id) == "string" and type(t) == "table" and type(t.text) == "string" and ns.sameName(t.by, me) and now - (tonumber(t.at) or 0) < 90 * DAY then
                    ns.keep(db, '{"schema":"udl.tip","version":1,"id":' .. ns.quote(id) .. ',"by":' .. ns.quote(me) .. ',"class":' .. ns.quote(class)
                        .. ',"text":' .. ns.quote(t.text) .. ',"at":' .. math.floor(tonumber(t.at) or now) .. "}", now)
                end
            end
        end
    end
    local votes = {}
    for _, v in pairs(type(db.councilVotes) == "table" and db.councilVotes or {}) do
        if type(v) == "table" and v.done and type(v.json) == "string" then votes[#votes+1] = v end
    end
    table.sort(votes, function(a, b) return (tonumber(a.at) or 0) < (tonumber(b.at) or 0) end)
    for _, v in ipairs(votes) do ns.keep(db, v.json, tonumber(v.at) or now) end
end

-- A record heard again changes nothing, and one older than what you know is left alone.
ns.keptReceive = ns.receive
function ns.receive(db, json, sender, me, roster, sealed)
    local def, key, r
    if not sealed then def, key, r = rule(json) end
    if not def or def.votes then return ns.keptReceive(db, json, sender, me, roster, sealed) end
    local have = book(db, "keptKnown")[key]
    if have then
        -- An empty Unfinished business list heard again still takes off a list shared in between.
        if have.f == print1(json) and r.schema ~= "udl.tourney-move" and r.schema ~= "udl.unfinished" then return "kept-known", key end
        if have.at and (not tonumber(r.at) or tonumber(r.at) < have.at) and r.auto ~= true then return "kept-known", key end
    end
    local kind, reason, reply = ns.keptReceive(db, json, sender, me, roster, sealed)
    if kind and kind ~= "game-none" then
        note(db, def, key, r, json, GetServerTime and GetServerTime() or time())
        -- Another member changed what you once set: yours is not told again.
        local mine = book(db, "kept")[key]
        if mine and mine.f ~= print1(json) and not ns.sameName(sender, me) then db.kept[key] = nil end
    end
    return kind, reason, reply
end

-- Your sign-up or sign-out, when the bracket heard says otherwise: an older one overtook it.
function ns.cupMove(db, me, t)
    local mine = t.state == "Sign-ups" and book(db, "kept")["cup:" .. low(me) .. ":" .. tostring(t.id)]
    if not mine then return nil end
    local listed = false
    for _, f in ipairs(t.fighters) do if ns.sameName(f, me) then listed = true end end
    local _, _, r = rule(mine.json)
    if r and (r.kind == "join") ~= listed then return mine.json end
end

-- For one member who comes online, once each: a campaign that goes on, and for Inner Council your bans and notes.
function ns.untold(db, me, who, roster, now)
    local out, m, wk = {}, nil, nil
    if roster then
        if ns.rosterEntry then m, wk = ns.rosterEntry(roster, who) else m = roster[who] end
    end
    if not m then return out end
    who = wk or who
    if ns.sameName(who, me) then return out end
    local told = book(db, "keptTold")
    if type(roster) == "table" and next(roster) ~= nil then
        local live = {}
        for name in pairs(roster) do live[low(name)] = true end
        for k in pairs(told) do if not live[k] then told[k] = nil end end
    end
    local mine = type(told[low(who)]) == "table" and told[low(who)] or {}
    told[low(who)] = mine
    local fresh = {}
    local function add(id, json, label)
        if #out < 40 and not mine[id] then mine[id] = true; fresh[id] = true; out[#out+1] = {json = json, label = label} end
    end
    for id, c in pairs(db.campaigns or {}) do
        local ok, r = pcall(ns.decode, c.json or "")
        if ok and type(r) == "table" and c.status ~= "Concluded" then
            local h = type(r.history) == "table" and r.history or {}
            local by = #h > 0 and h[#h].reviewer or r.authorization and r.authorization.reviewer
            if ns.sameName(by, me) then add("campaign " .. id .. " " .. c.status, c.json, "Campaign") end
        end
    end
    local my = roster and (ns.rosterEntry and ns.rosterEntry(roster, me) or roster[me])
    if m.rank == "Inner Council" and my and my.rank == "Inner Council" then
        for _, b in pairs(ns.rosterBook(db).bans or {}) do
            if ns.sameName(b.by, me) then add("ban " .. low(b.name) .. " " .. tostring(b.at), ns.buildRosterBan(me, b.name, b.reason, b.removed, b.at), "Ban list") end
        end
        for _, list in pairs(db.councilNotes or {}) do
            for id, n in pairs(list) do
                if ns.sameName(n.author, me) and n.json then add("note " .. id .. " " .. tostring(n.at), n.json, "Member note") end
            end
        end
    end
    local n = 0
    for _ in pairs(mine) do n = n + 1 end
    if n > 200 then
        local drop = {}
        for k in pairs(mine) do if not fresh[k] then drop[#drop + 1] = k end end
        table.sort(drop)
        for i = 1, math.min(#drop, n - 200) do mine[drop[i]] = nil; n = n - 1 end
        if n > 200 then
            local rest = {}
            for k in pairs(mine) do rest[#rest + 1] = k end
            table.sort(rest)
            for i = 1, n - 200 do mine[rest[i]] = nil end
        end
    end
    return out
end
