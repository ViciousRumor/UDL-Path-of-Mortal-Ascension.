-- The Black Ledger: Duel Grounds, guild tournaments and battle drills (0.86.0).
-- Duels are read from the game's own result line in chat. Only duels between guildmates count.
-- Tournaments: Knights and Inner Council run them. A fighter is out after one loss (single) or two (double).
local _, ns = ...

ns.DUEL_ASK_MINUTES = 30
ns.TOURNEY_SIZES = {min = 4, max = 32}

local function short(name) return ns.shortName(tostring(name or "")) end
local function trim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end

-- The game's duel lines, as patterns: "%1$s has defeated %2$s in a duel" and "%2$s has fled from %1$s in a duel".
local function pattern(fmt)
    if type(fmt) ~= "string" or fmt == "" then return nil end
    local order = {}
    -- Placeholders become a marker first, then the rest is escaped, then the markers become captures.
    local t = fmt:gsub("%%(%d)%$s", function(n) order[#order+1] = tonumber(n); return "\1" end)
    t = t:gsub("%%s", function() order[#order+1] = #order + 1; return "\1" end)
    t = t:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")
    t = t:gsub("\1", "(.+)")
    return "^" .. t .. "$", order
end
function ns.duelResult(text, knockout, retreat)
    text = tostring(text or "")
    for _, f in ipairs({{knockout or "%1$s has defeated %2$s in a duel", "defeated"}, {retreat or "%2$s has fled from %1$s in a duel", "fled"}}) do
        local p, order = pattern(f[1])
        if p then
            local a, b = text:match(p)
            if a and b then
                local got = {a, b}
                local winner, loser = got[(order[1] == 1) and 1 or 2], got[(order[1] == 1) and 2 or 1]
                return short(winner), short(loser), f[2]
            end
        end
    end
    return nil
end

function ns.duels(db)
    db.duels = type(db.duels) == "table" and db.duels or {}
    local d = db.duels
    d.list = type(d.list) == "table" and d.list or {}
    d.asks = type(d.asks) == "table" and d.asks or {}
    d.streak, d.best = tonumber(d.streak) or 0, tonumber(d.best) or 0
    return d
end
-- A practice duel with a guildmate, kept on your own record. Returns the line to show.
function ns.noteDuel(db, me, winner, loser, otherClass, now)
    local d = ns.duels(db)
    local won = ns.sameName(winner, me)
    local other = won and loser or winner
    table.insert(d.list, 1, {at = now, other = short(other), class = otherClass, won = won})
    while #d.list > 200 do table.remove(d.list) end
    d.streak = won and d.streak + 1 or 0
    d.best = math.max(d.best, d.streak)
    return won and ("Duel won against %s. Streak %d"):format(other, d.streak) or ("Duel lost to %s"):format(other)
end
function ns.duelStats(db)
    local d = ns.duels(db)
    local by, fought, won = {}, 0, 0
    for _, x in ipairs(d.list) do
        fought = fought + 1
        if x.won then won = won + 1 end
        local c = x.class or "Unknown"
        by[c] = by[c] or {name = c, k = 0, d = 0}
        if x.won then by[c].k = by[c].k + 1 else by[c].d = by[c].d + 1 end
    end
    local list = {}
    for _, v in pairs(by) do list[#list+1] = v end
    table.sort(list, function(a, b) return a.k + a.d > b.k + b.d end)
    return {fought = fought, won = won, streak = d.streak, best = d.best, classes = list}
end
-- Looking for a duel partner, for 30 minutes.
function ns.buildDuelAsk(me, class, minutes, now)
    return '{"schema":"udl.duel-ask","version":1,"by":' .. ns.quote(me) .. ',"class":' .. ns.quote(trim(class) ~= "" and trim(class) or "Anyone")
        .. ',"until":' .. math.floor(now + (minutes or ns.DUEL_ASK_MINUTES) * 60) .. "}"
end
function ns.duelNoticeDue(name, now)
    ns.duelNotices = ns.duelNotices or {}
    if (ns.duelNotices[name] or 0) > now then return false end
    ns.duelNotices[name] = now + 180
    return true
end
function ns.receiveDuelAsk(db, record, sender, roster, now)
    if not roster[sender] or not ns.sameName(record.by, sender) then return nil, "a member speaks only for themselves" end
    if record.class ~= nil and type(record.class) ~= "string" then return nil, "invalid class" end
    local cls = trim(record.class or "")
    if cls == "" then cls = "Anyone" end
    if #cls > 20 or (cls ~= "Anyone" and ns.matchupClass and not ns.matchupClass(cls)) then return nil, "invalid class" end
    local d = ns.duels(db)
    local u = math.min(tonumber(record["until"]) or 0, now + 3600)
    d.asks[short(sender)] = u > now and {class = cls, ["until"] = u} or nil
    return "duel-ask", short(sender)
end
function ns.duelAsks(db, now)
    local out = {}
    for name, a in pairs(ns.duels(db).asks) do if a["until"] > now then out[#out+1] = {name = name, class = a.class, left = math.ceil((a["until"] - now) / 60)} end end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

-- Tournaments ------------------------------------------------------------------------------------------------------
function ns.tourneys(db)
    db.tourneys = type(db.tourneys) == "table" and db.tourneys or {}
    return db.tourneys
end
function ns.buildTourney(me, name, format, bestOf, rule, place, now)
    name, rule, place = trim(name), trim(rule), trim(place)
    assert(name ~= "" and #name <= 40, "Name the tournament, up to 40 letters")
    assert(format == "single" or format == "double", "Single or double elimination")
    assert(#rule <= 120, "Keep the rules to 120 letters")
    assert(#place <= 60, "Keep the meeting place to 60 letters")
    bestOf = tonumber(bestOf) == 3 and 3 or 1
    return '{"schema":"udl.tourney","version":1,"id":' .. ns.quote(("TR-%s-%d"):format(short(me):lower(), now)) .. ',"by":' .. ns.quote(me)
        .. ',"name":' .. ns.quote(name) .. ',"format":' .. ns.quote(format) .. ',"bestOf":' .. bestOf .. ',"rule":' .. ns.quote(rule)
        .. ',"place":' .. ns.quote(place) .. ',"at":' .. math.floor(now) .. "}"
end
-- kind: join, leave, start (with a seed), result (match id and winner), cancel (0.255.0).
function ns.buildTourneyMove(me, id, kind, fields)
    local parts = {'{"schema":"udl.tourney-move","version":1,"id":' .. ns.quote(id) .. ',"by":' .. ns.quote(me) .. ',"kind":' .. ns.quote(kind)}
    for _, k in ipairs({"seed", "match", "winner"}) do if fields and fields[k] then parts[#parts+1] = ',"' .. k .. '":' .. ns.quote(tostring(fields[k])) end end
    return table.concat(parts) .. "}"
end
local function organizer(rank) return rank == "Knight" or rank == "Inner Council" end
-- The next round: fighters still in, paired with others of the same losses, in seed order. A bye for an odd one out.
function ns.tourneyPair(t)
    local alive = {}
    for _, f in ipairs(t.fighters) do if (t.losses[f] or 0) < (t.format == "double" and 2 or 1) then alive[#alive+1] = f end end
    if #alive <= 1 then return {}, alive[1] end
    local byLoss = {}
    for _, f in ipairs(alive) do local l = t.losses[f] or 0; byLoss[l] = byLoss[l] or {}; table.insert(byLoss[l], f) end
    local pool = {}
    for l = 0, 1 do for _, f in ipairs(byLoss[l] or {}) do pool[#pool+1] = f end end
    local matches, round = {}, #t.rounds + 1
    for i = 1, #pool - 1, 2 do matches[#matches+1] = {id = round .. "-" .. ((i + 1) / 2), a = pool[i], b = pool[i + 1]} end
    if #pool % 2 == 1 then matches[#matches+1] = {id = round .. "-bye", a = pool[#pool], bye = true, winner = pool[#pool]} end
    return matches
end
-- A seed shuffles the fighters the same way on every member's addon.
function ns.seedOrder(list, seed)
    local out = {}
    for i, v in ipairs(list) do out[i] = v end
    local x = math.floor(tonumber(seed) or 1) % 2147483647
    for i = #out, 2, -1 do
        x = (x * 16807) % 2147483647
        local j = x % i + 1
        out[i], out[j] = out[j], out[i]
    end
    return out
end
-- One match is won. When the round is done, the next is paired, or the last fighter standing wins.
local function tourneyWon(t, m, winner)
    m.winner = ns.sameName(winner, m.a) and m.a or m.b
    local loser = m.winner == m.a and m.b or m.a
    t.losses[loser] = (t.losses[loser] or 0) + 1
    local done = true
    for _, x in ipairs(t.rounds[#t.rounds]) do if not x.winner then done = false end end
    if done then
        local nextRound, champion = ns.tourneyPair(t)
        if #nextRound == 0 then t.state, t.champion = "Done", champion
        else t.rounds[#t.rounds + 1] = nextRound end
    end
end
local function matchOf(t, id)
    for _, x in ipairs(t.rounds[#t.rounds] or {}) do if x.id == id and not x.winner then return x end end
end
-- 0.251.0: the whole tournament in one record, from its organizer, for who missed a sign-up, the start or a result.
ns.TOURNEY_KEEP = 14 * 86400
function ns.buildTourneyState(t)
    local fighters, won = {}, {}
    for _, f in ipairs(t.fighters) do fighters[#fighters+1] = ns.quote(f) end
    for _, round in ipairs(t.rounds) do for _, m in ipairs(round) do
        if m.winner and not m.bye then won[#won+1] = ns.quote(m.id .. "=" .. m.winner) end
    end end
    return '{"schema":"udl.tourney-state","version":1,"id":' .. ns.quote(t.id) .. ',"by":' .. ns.quote(t.organizer) .. ',"name":' .. ns.quote(t.name)
        .. ',"format":' .. ns.quote(t.format) .. ',"bestOf":' .. (t.bestOf == 3 and 3 or 1) .. ',"rule":' .. ns.quote(t.rule) .. ',"place":' .. ns.quote(t.place)
        .. ',"at":' .. math.floor(t.at) .. ',"started":' .. (#t.rounds > 0 and "true" or "false")   -- 0.255.0: one cancelled before its start never started
        .. ',"fighters":[' .. table.concat(fighters, ",") .. '],"won":[' .. table.concat(won, ",") .. "]"
        .. (t.state == "Cancelled" and (',"cancelled":true,"cancelledBy":' .. ns.quote(t.cancelledBy or "")) or "") .. "}"
end
-- 0.253.0: one that never got its fighters or its last match is over after this long, so its organizer can post the next.
function ns.tourneyOld(t, now) return now - (tonumber(t.at) or 0) >= ns.TOURNEY_KEEP end
function ns.myTourneys(db, me, now)
    local out = {}
    for _, t in pairs(ns.tourneys(db)) do
        if ns.sameName(t.organizer, me) and now - (tonumber(t.at) or 0) < ns.TOURNEY_KEEP then out[#out+1] = ns.buildTourneyState(t) end
    end
    table.sort(out)
    return out
end
-- A lost bracket comes back to its organizer only. Two independent copies
-- must agree and neither can replace a tournament already on this character.
function ns.tourneyCopy(t)
    return (ns.buildTourneyState(t):gsub("udl%.tourney%-state", "udl.tourney-copy", 1))
end
function ns.takeTourneyCopy(db, record, sender, roster, now, me)
    if not roster[sender] or not roster[me] or not organizer(roster[me].rank)
        or ns.sameName(sender, me) or not ns.sameName(record.by, me)
        or type(record.at) ~= "number" or record.at > now or ns.tourneyOld(record, now)
        or record.id ~= ("TR-%s-%d"):format(short(me):lower(), record.at) then return nil, "not your tournament" end
    if ns.tourneys(db)[record.id] then return "tourney-known", record.id end
    local scratch = {}
    local kind = ns.receiveTourneyState(scratch, record, me, roster, now, me)
    if not kind then return nil, "invalid tournament" end
    local t = scratch.tourneys[record.id]
    if t.state ~= "Sign-ups" and t.state ~= "Running" then return "tourney-known", record.id end
    local function trusted(name)
        local m = roster[name]
        return m and (m.rank == "Inner Council" or m.rank == "Knight")
    end
    local function inBracket(name)
        for _, f in ipairs(t.fighters or {}) do if ns.sameName(f, name) then return true end end
        return false
    end
    if not trusted(sender) and not inBracket(sender) then return nil, "only participants, Knights or Inner Council restore a bracket" end
    local copy = ns.buildTourneyState(t)
    ns.cupCopies = ns.cupCopies or setmetatable({}, {__mode = "k"})
    local waiting = ns.cupCopies[db] or {}
    ns.cupCopies[db] = waiting
    for member, other in pairs(waiting) do
        if other.at < now - 600 or not roster[member] then waiting[member] = nil
        elseif not ns.sameName(member, sender) and other.copy == copy and (trusted(sender) or trusted(member)) then
            ns.tourneys(db)[t.id] = t
            ns.cupCopies[db] = nil
            return "tourney", t.id
        end
    end
    waiting[sender] = {at = now, copy = copy}
    return "tourney-known", record.id
end
ns.TOURNEYS_MEMBER = 20
local function trimTourneys(all, org, now)
    local cutoff = now - (ns.TOURNEY_KEEP or 14 * 86400) * 2
    local rows = {}
    for id, t in pairs(all) do
        if type(t) ~= "table" or (t.state ~= "Running" and (tonumber(t.at) or 0) < cutoff) then
            all[id] = nil
        elseif ns.sameName(t.organizer, org) then
            rows[#rows + 1] = {at = tonumber(t.at) or 0, key = id, drop = function() all[id] = nil end}
        end
    end
    ns.newestStay(rows, ns.TOURNEYS_MEMBER)
end
function ns.receiveTourneyState(db, record, sender, roster, now, me)
    local member, all = roster[sender], ns.tourneys(db)
    if not member or not ns.sameName(record.by, sender) then return nil, "a member speaks only for themselves" end
    if not organizer(member.rank) then return nil, "Knights and Inner Council run tournaments" end
    if type(record.id) ~= "string" or record.id == "" or #record.id > 80 then return nil, "invalid tournament" end
    local old = all[record.id]
    if old == false or old and not ns.sameName(old.organizer, sender) then return nil, "only the organizer runs the bracket" end
    -- Your own, heard back: yours is newer.
    if old and me and ns.sameName(sender, me) then return "tourney-known", old.id end
    -- A started bracket never goes back to sign-ups or to fewer results.
    if old and old.state ~= "Sign-ups" and type(record.won) == "table"
        and (record.started ~= true or #record.won < #ns.decode(ns.buildTourneyState(old)).won) then return "tourney-known", old.id end
    if type(record.fighters) ~= "table" or type(record.won) ~= "table" or #record.fighters > ns.TOURNEY_SIZES.max then return nil, "invalid tournament" end
    local t = {id = record.id, organizer = short(sender), name = tostring(record.name):sub(1, 40), format = record.format == "double" and "double" or "single",
        bestOf = tonumber(record.bestOf) == 3 and 3 or 1, rule = tostring(record.rule or ""):sub(1, 120), place = tostring(record.place or ""):sub(1, 60),
        at = tonumber(record.at) or now, fighters = {}, losses = {}, rounds = {}, state = "Sign-ups"}
    local seen = {}
    for _, f in ipairs(record.fighters) do
        if type(f) ~= "string" or f == "" or #f > 40 then return nil, "invalid tournament" end
        local name = short(f)
        if seen[name:lower()] then return nil, "invalid tournament" end
        seen[name:lower()] = true
        t.fighters[#t.fighters+1] = name
    end
    if record.started == true then
        if #t.fighters < ns.TOURNEY_SIZES.min then return nil, "at least 4 fighters" end
        t.state, t.rounds[1] = "Running", ns.tourneyPair(t)
        for _, w in ipairs(record.won) do
            local id, name = tostring(w):match("^(.-)=(.+)$")
            local m = id and matchOf(t, id)
            if not m or not (ns.sameName(name, m.a) or ns.sameName(name, m.b)) then return nil, "invalid tournament" end
            tourneyWon(t, m, name)
        end
    end
    -- 0.255.0 (owner, Decide 221): a cancelled tournament stays cancelled, whatever its organizer's addon still holds. One
    -- its organizer finished before the word came stays finished: nothing is cancelled once it has its champion.
    if t.state ~= "Done" and (record.cancelled == true or old and old.state == "Cancelled") then
        t.state, t.champion = "Cancelled", nil
        t.cancelledBy = old and old.cancelledBy or type(record.cancelledBy) == "string" and record.cancelledBy ~= "" and short(record.cancelledBy):sub(1, 40) or nil
    end
    if old and ns.buildTourneyState(old) == ns.buildTourneyState(t) then return "tourney-known", t.id end
    all[t.id] = t
    trimTourneys(all, short(sender), now)
    return (old or t.state ~= "Sign-ups") and "tourney-move" or "tourney", t.id
end
function ns.receiveTourney(db, record, sender, roster, now)
    local member = roster[sender]
    if not member or not ns.sameName(record.by, sender) then return nil, "a member speaks only for themselves" end
    local all = ns.tourneys(db)
    if record.schema == "udl.tourney" then
        if not organizer(member.rank) then return nil, "Knights and Inner Council run tournaments" end
        if type(record.id) ~= "string" or record.id == "" or #record.id > 80 then return nil, "invalid tournament" end
        if type(record.name) ~= "string" then return nil, "invalid tournament" end
        local tname = trim(record.name)
        if tname == "" or #tname > 40 then return nil, "invalid tournament" end
        all[record.id] = all[record.id] or {id = record.id, organizer = short(sender), name = tname, format = record.format == "double" and "double" or "single",
            bestOf = tonumber(record.bestOf) == 3 and 3 or 1, rule = tostring(record.rule or ""):sub(1, 120), place = tostring(record.place or ""):sub(1, 60), at = tonumber(record.at) or now,
            fighters = {}, losses = {}, rounds = {}, state = "Sign-ups"}
        trimTourneys(all, short(sender), now)
        return "tourney", record.id
    end
    local t = all[record.id]
    if not t then return nil, "no such tournament" end
    local name, isOrg = short(sender), ns.sameName(t.organizer, sender)
    -- 0.255.0 (owner, Decide 221): its organizer or Inner Council calls a tournament off. It has no winner, nothing is
    -- paid for it and nothing more happens in it. One that has its champion stays as it ended.
    if record.kind == "cancel" then
        if not (isOrg or member.rank == "Inner Council") then return nil, "only the organizer or Inner Council cancels a tournament" end
        if t.state == "Cancelled" then return "tourney-known", record.id end
        if t.state == "Done" then return nil, "the tournament is over" end
        t.state, t.champion, t.cancelledBy = "Cancelled", nil, name
        return "tourney-move", record.id
    end
    if t.state == "Cancelled" then return nil, "the tournament was cancelled" end
    if record.kind == "join" or record.kind == "leave" then
        if t.state ~= "Sign-ups" then return nil, "sign-ups are closed" end
        -- A sign-up told again keeps its place.
        if record.kind == "join" then for _, f in ipairs(t.fighters) do if ns.sameName(f, name) then return "tourney-move", record.id end end end
        for i = #t.fighters, 1, -1 do if ns.sameName(t.fighters[i], name) then table.remove(t.fighters, i) end end
        if record.kind == "join" then
            if #t.fighters >= ns.TOURNEY_SIZES.max then return nil, "the bracket is full" end
            t.fighters[#t.fighters+1] = name
        end
        return "tourney-move", record.id
    end
    if not isOrg then return nil, "only the organizer runs the bracket" end
    if record.kind == "start" then
        if t.state ~= "Sign-ups" then return nil, "already started" end
        if #t.fighters < ns.TOURNEY_SIZES.min then return nil, "at least 4 fighters" end
        t.fighters = ns.seedOrder(t.fighters, record.seed)
        t.state = "Running"
        t.rounds[1] = ns.tourneyPair(t)
        return "tourney-move", record.id
    elseif record.kind == "result" then
        local round = t.rounds[#t.rounds]
        local m
        for _, x in ipairs(round or {}) do if x.id == record.match then m = x end end
        if not m or m.winner then return nil, "no such open match" end
        if not (ns.sameName(record.winner, m.a) or ns.sameName(record.winner, m.b)) then return nil, "the winner fought this match" end
        tourneyWon(t, m, record.winner)
        return "tourney-move", record.id
    end
    return nil, "invalid move"
end
function ns.nextMatch(db, me, only)
    for _, t in pairs(ns.tourneys(db)) do
        if t.state == "Running" and (not only or t == only) and not ns.tourneyOld(t, time()) then
            for _, m in ipairs(t.rounds[#t.rounds] or {}) do
                if not m.winner and (ns.sameName(m.a, me) or ns.sameName(m.b, me)) then return t, m end
            end
        end
    end
    return nil
end
function ns.tourneyLines(t)
    local out = {("%s, %s elimination, best of %d%s. %s"):format(t.name, t.format, t.bestOf, t.rule ~= "" and (", " .. t.rule) or "",
        t.state == "Done" and ("Champion: " .. tostring(t.champion))
            or t.state == "Cancelled" and ("Cancelled" .. ((t.cancelledBy or "") ~= "" and (" by " .. t.cancelledBy) or "") .. ". No winner") or t.state)}
    if t.state == "Sign-ups" then out[#out+1] = ("  %d signed up: %s"):format(#t.fighters, table.concat(t.fighters, ", ")) end
    for r, round in ipairs(t.rounds) do
        local parts = {}
        for _, m in ipairs(round) do
            parts[#parts+1] = m.bye and (m.a .. " (bye)") or (m.a .. " vs " .. m.b .. (m.winner and (", " .. m.winner) or ""))
        end
        out[#out+1] = ("  Round %d: %s"):format(r, table.concat(parts, "; "))
    end
    return out
end
