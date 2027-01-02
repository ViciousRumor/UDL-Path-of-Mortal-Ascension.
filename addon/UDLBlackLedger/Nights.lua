local _, ns = ...

-- Events and lore (0.190.0): Race night, Guild contest and Guild bingo, three new Bone Cards, and the Risen Court with the
-- page of first kills. Souls and prestige marks only. Built on Pve.lua, Calendar.lua, Rites.lua and Runs.lua.
local low, plain = ns.lowName, ns.plainName
local function clean(x, n) return (tostring(x or ""):gsub("[%c|]", " "):gsub("^%s+", ""):gsub("%s+$", ""):sub(1, n or 60)) end
-- A list of names from a record: each a short text, at most so many. nil when it is not one.
local function names(list, most, chars)
    if type(list) ~= "table" or #list > most then return nil end
    local out = {}
    for i, x in ipairs(list) do if type(x) ~= "string" or x == "" or #x > (chars or 40) then return nil end out[i] = clean(x, chars or 40) end
    return out
end
local function among(list, name) for _, n in ipairs(list or {}) do if ns.sameName(n, name) then return true end end return false end
ns.nightAmong = among
local function join(a, b, most) for _, n in ipairs(b) do if not among(a, n) and #a < most then a[#a+1] = ns.shortName(n) end end return a end

local function selfMember(roster, me)
    if type(roster) ~= "table" or type(me) ~= "string" then return nil, nil, false end
    if ns.selfEntry then return ns.selfEntry(roster, me) end
    local m = roster[me]
    return type(m) == "table" and m or nil, type(m) == "table" and me or nil, false
end

local function canonMember(roster, name, me, isOwn)
    if type(roster) == "table" then
        if isOwn and me and name == me then
            local sm, sk, sAmb = selfMember(roster, me)
            if not sAmb and sm then
                local d = type(sm.display) == "string" and sm.display ~= "" and sm.display or sk
                if d then return ns.shortName(d) end
            end
        end
        if ns.rosterEntry then
            local m, k, ambig = ns.rosterEntry(roster, name)
            if not ambig and m and k then
                local d = type(m.display) == "string" and m.display ~= "" and m.display or k
                return ns.shortName(d)
            end
        end
    end
    return ns.shortName(name)
end

local function sameRosterMember(roster, a, b, me, isOwn)
    if type(a) ~= "string" or type(b) ~= "string" then return false end
    if ns.sameName(a, b) then return true end
    if type(roster) == "table" and ns.rosterEntry then
        local ca = canonMember(roster, a, me, isOwn)
        local cb = canonMember(roster, b, me, isOwn)
        if ns.sameName(ca, cb) then return true end
        local _, ka, ambA = ns.rosterEntry(roster, a)
        local _, kb, ambB = ns.rosterEntry(roster, b)
        if isOwn and me and a == me then
            local sm, sk, sAmb = selfMember(roster, me)
            if sm and sk and not sAmb then ka, ambA = sk, false end
        end
        if isOwn and me and b == me then
            local sm, sk, sAmb = selfMember(roster, me)
            if sm and sk and not sAmb then kb, ambB = sk, false end
        end
        if ambA or ambB then return false end
        if ka and kb then return ns.sameName(ka, kb) end
    end
    return false
end

ns.RACE_KIND, ns.CONTEST_KIND = "Race night", "Guild contest"
ns.NIGHT_SETTLE = 1800         -- seconds after the end before a result is told: a group inside sends its result when it leaves
ns.NIGHT_LAST = 60             -- results close this long before that, so the last one is with everyone in time
ns.NIGHT_HEAR = 300            -- how long an addon that was away listens before it tells
ns.NIGHT_WAIT = 3 * 86400      -- it waits no longer than this for what it missed, and results are sent again as long
ns.NIGHT_LATER = 86400         -- after this, lists of those who came after the end are enough, when nobody who was there is heard
ns.NIGHT_TRACK = 120           -- how long the tracker says that a contest is over
ns.NIGHT_KEEP = 35 * 86400     -- how long a finished race or contest is kept
ns.RACE_LONG = {60, 90, 120, 180}   -- minutes a race stays open
ns.CONTEST_MINUTES = 60

ns.addPveSet({key = "race-souls", name = "Race night: Souls", line = "For each member of the winning group", choices = {0, 5, 10, 15, 20, 25}, default = 10, feature = "racenight"})
ns.addPveSet({key = "race-week", name = "Race night: paid each week", line = "How many races pay one member in a week", choices = {1, 2, 3, 5}, default = 2, feature = "racenight"})
ns.addPveSet({key = "contest-souls", name = "Guild contest: Souls", line = "For the member with the most", choices = {0, 5, 10, 15, 20, 25}, default = 10, feature = "contest"})
ns.addPveSet({key = "contest-week", name = "Guild contest: paid each week", line = "How many contests pay one member in a week", choices = {1, 2, 3, 5}, default = 2, feature = "contest"})
ns.addPveSet({key = "bingo-souls", name = "Guild bingo: Souls", line = "For a finished line, to each member who helped with it", choices = {0, 1, 2, 3, 5, 10}, default = 5, feature = "bingo"})
ns.addPveSet({key = "bingo-lines", name = "Guild bingo: paid each week", line = "How many lines pay one member in a week", choices = {1, 2, 3, 5, 12}, default = 3, feature = "bingo"})
ns.RACE_PAY = {key = "race", souls = "race-souls", limit = "race-week", per = "week"}
ns.CONTEST_PAY = {key = "contest", souls = "contest-souls", limit = "contest-week", per = "week"}

-- Event kinds with a start and an end in server seconds, so every clock counts the same. ------------------------------------
function ns.timedKind(kind) return kind == ns.HUNT_KIND or kind == ns.RACE_KIND or kind == ns.CONTEST_KIND end
function ns.nightTitle(e)
    if e.kind == ns.RACE_KIND then return "Race: " .. e.place end
    if e.kind == ns.CONTEST_KIND and e.count then return "Contest: " .. ns.contestName(e.count) end
end
-- The book of one race or contest, kept after the event has left the Calendar.
local function book(db, part, e)
    local all = ns.pvePart(db, part)
    local b = all[e.id]
    if not b then b = {id = e.id, list = {}, made = true}; all[e.id] = b end
    b.title, b.place, b.count, b.from, b.to, b.org = e.title, e.place, e.count, e.from, e.to, e.organizer
    -- 0.252.0: who is coming, kept here too: a result may still come after the event has left the Calendar.
    if db.signups and db.signups[e.id] then
        b.coming = {}
        for k, x in pairs(db.signups[e.id]) do if x.status == "Coming" then b.coming[k] = true end end
    end
    return b
end
local TRIMMED = {"races", "contests"}
-- A cancelled race or contest has no winner (0.252.0). Its book keeps that after the event has left the Calendar. One already told stays.
function ns.nightOff(db, e)
    local part = e.kind == ns.RACE_KIND and "races" or e.kind == ns.CONTEST_KIND and "contests"
    if not (part and e.from and e.to) then return end
    local b = ns.pvePart(db, part)[e.id] or book(db, part, e)
    if not b.won and ns.sameName(b.org, e.organizer) then b.off, b.stays = true, nil end
end
function ns.nightTrim(db, now)
    for _, part in ipairs(TRIMMED) do
        local all = ns.pvePart(db, part)
        for id, b in pairs(all) do if now > (b.to or 0) + ns.NIGHT_KEEP then all[id] = nil end end
    end
end
local function event(db, id, kind)
    local e = type(id) == "string" and db.events and db.events[id]
    if e then return e.kind == kind and not e.cancelled and e.from and e.to and e or nil end
    local b = type(id) == "string" and ns.pvePart(db, kind == ns.RACE_KIND and "races" or "contests")[id]
    return b and b.from and b.to and {id = id, kind = kind, title = b.title, place = b.place, count = b.count, from = b.from, to = b.to, organizer = b.org} or nil
end
local function coming(db, e, who, roster, isOwn, me)
    local checkWho = who
    if isOwn and me and who == me and type(roster) == "table" then
        local sm, sk, sAmb = selfMember(roster, me)
        if not sAmb and sm then
            checkWho = (type(sm.display) == "string" and sm.display ~= "" and sm.display) or sk or who
        end
    end
    if db.signups and db.signups[e.id] then return ns.huntSigned(db, e.id, checkWho, roster) == "Coming" end
    local b = ns.pvePart(db, e.kind == ns.RACE_KIND and "races" or "contests")[e.id]
    if not (b and b.coming) then return false end
    if b.coming[low(checkWho)] == true then return true end
    if type(roster) == "table" and ns.rosterEntry then
        local m, k, ambig = ns.rosterEntry(roster, checkWho)
        if ambig or not (m and k) then return false end
        local dk = type(m.display) == "string" and m.display ~= "" and low(m.display) or nil
        if dk and b.coming[dk] == true then return true end
        local kk = low(k)
        local _, _, kAmbig = ns.rosterEntry(roster, kk)
        if not kAmbig and b.coming[kk] == true then return true end
        local fk = kk:match("^([^%s]+)")
        if fk and fk ~= kk then
            local _, _, fAmbig = ns.rosterEntry(roster, fk)
            if not fAmbig and b.coming[fk] == true then return true end
        end
    end
    return false
end

-- When a result counts and when it is told (0.252.0) --------------------------------------------------------------------------
-- A result counts by the time its maker sent it, so every addon keeps the same ones, whenever they arrive.
function ns.nightLate(e, at) return at > e.to + ns.NIGHT_SETTLE - ns.NIGHT_LAST end
-- What an addon holds of a race or a contest: names, and for each the count, or when the result was made.
function ns.nightHeld(b)
    local who, v = {}, {}
    for _, x in pairs(b.list) do who[#who+1] = x.by end
    table.sort(who)
    for i, n in ipairs(who) do local x = b.list[low(n)]; v[i] = b.count and x.n or x.at end
    return who, v
end
-- Shortly before the winner is told, those who signed up say whose results they hold. That is never a result itself. It only
-- makes an addon that was away wait for what it missed, three days at most. since: from when on they heard the guild without a break.
-- off = 1: they know that it was cancelled. It weighs like a missing result, so one who has not heard of it names nobody.
for key, x in pairs({racenight = {"udl.race-held", ns.RACE_KIND, "races"}, contest = {"udl.contest-held", ns.CONTEST_KIND, "contests"}}) do
ns.addPveRecord(x[1], {feature = key, keep = ns.NIGHT_WAIT, id = function(r) return r.event end, take = function(db, r, ctx)
    local e, off = event(db, r.event, x[2]), r.off == 1
    if not e then
        local gone = off and db.events and db.events[r.event]
        if gone and gone.kind == x[2] and gone.cancelled then return gone.id, "new" end   -- known here too
        return nil, "no such event"
    end
    local who, vals = off and {} or names(r.who, 80), off and {} or r.v
    if not (who and type(vals) == "table" and #vals == #who and r.at >= e.to and type(r.since) == "number" and r.since >= 0 and r.since <= r.at) then return nil, "invalid list" end
    if not coming(db, e, ctx.who, ctx.roster, ctx.own, ctx.me) then return nil, "not signed up" end
    local b = book(db, x[3], e)
    local senderEntry = ctx.roster and (ns.rosterEntry and ns.rosterEntry(ctx.roster, ctx.who) or ctx.roster[ctx.who])
    local isCouncil = senderEntry and senderEntry.rank == "Inner Council"
    local isAuth = sameRosterMember(ctx.roster, e.organizer, ctx.who, ctx.me, ctx.own) or isCouncil
    if off then
        if not (b.off or isAuth) then return nil, "cannot withdraw once the race or contest has started" end
    end
    b.held = b.held or {}
    local heldBy = canonMember(ctx.roster, ctx.who, ctx.me, ctx.own)
    local heldKey = low(heldBy)
    local rawKey = low(ctx.who)
    local old = b.held[heldKey] or (heldKey ~= rawKey and b.held[rawKey])
    if old and old.at >= r.at then return e.id, "known" end
    local list = {}
    for i, n in ipairs(who) do
        local v = tonumber(vals[i])
        -- Only what can be true: a count, or a time at which a result can have been sent.
        if not v or v ~= v then return nil, "invalid list" end
        if key == "contest" and (v < 1 or v > 20000) or key == "racenight" and (v < e.from - 60 or ns.nightLate(e, v)) then return nil, "invalid list" end
        list[low(canonMember(ctx.roster, n, ctx.me, ctx.own and n == ctx.me))] = v
    end
    local person = low(ns.mainOf and ns.mainOf(db, heldBy) or heldBy)
    if heldKey ~= rawKey then b.held[rawKey] = nil end
    b.held[heldKey] = {at = r.at, since = r.since, list = list, off = off or nil, auth = isAuth or nil, person = person}
    return e.id, "new"
end})
end
-- May this addon tell the winner now, and is it sure of it? since: from when on it heard the guild without a break. me: what others
-- hold of you is never waited for. An addon that is not sure after three days names nobody, so it never names another winner.
-- old: it ended before this version came (ns.nightOld), so nobody may ever say what is missing. What came in is enough then.
function ns.nightReady(b, me, now, since, old, db, roster)
    local tell = b.to + ns.NIGHT_SETTLE
    if now < tell then return false end
    local mine, away = low(me), since > b.to
    local mineSet = {}
    if type(roster) == "table" then
        local m, k, ambig = selfMember(roster, me)
        if not ambig and m and k then
            mineSet[low(k)] = true
            if type(m.display) == "string" and m.display ~= "" then mineSet[low(m.display)] = true end
            local _, _, rawAmbig = ns.rosterEntry and ns.rosterEntry(roster, me)
            if not rawAmbig then mineSet[mine] = true end
        else
            mineSet[mine] = true
        end
    else
        mineSet[mine] = true
        local sList = db and db.signups and b.id and db.signups[b.id]
        if type(sList) == "table" then
            local found, n = nil, 0
            for sk, s in pairs(sList) do
                if type(sk) == "string" and type(s) == "table" then
                    if s.mine and (sk == mine or sk:match("^([^%s]+)") == mine) then mineSet[sk] = true end
                    if sk:match("^([^%s]+)") == mine then found, n = sk, n + 1 end
                end
            end
            if n == 1 and found then mineSet[found] = true end
        end
        if not mine:find("%s") then
            local uniq, multi = nil, false
            for _, tbl in ipairs({b.coming, b.held, b.list}) do
                if type(tbl) == "table" then
                    for k in pairs(tbl) do
                        if type(k) == "string" and k:match("^([^%s]+)") == mine and k:find("%s") then
                            if uniq and uniq ~= k then multi = true else uniq = k end
                        end
                    end
                end
            end
            if uniq and not multi then mineSet[uniq] = true end
        end
    end
    local function entryFor(tbl, name)
        if type(tbl) ~= "table" then return nil end
        if tbl[name] ~= nil then return tbl[name] end
        if type(roster) == "table" and ns.rosterEntry then
            local m, k, ambig = ns.rosterEntry(roster, name)
            if ambig or not (m and k) then return nil end
            local dk = type(m.display) == "string" and m.display ~= "" and low(m.display) or nil
            if dk and tbl[dk] ~= nil then return tbl[dk] end
            local kk = low(k)
            local _, _, kAmbig = ns.rosterEntry(roster, kk)
            if not kAmbig and tbl[kk] ~= nil then return tbl[kk] end
            local fk = kk:match("^([^%s]+)")
            if fk and fk ~= kk then
                local _, _, fAmbig = ns.rosterEntry(roster, fk)
                if not fAmbig and tbl[fk] ~= nil then return tbl[fk] end
            end
            return nil
        end
        if name:find("%s") then
            local first = name:match("^([^%s]+)")
            if first and tbl[first] ~= nil then
                for k in pairs(tbl) do
                    if type(k) == "string" and k ~= first and k ~= name and k:match("^([^%s]+)") == first then return nil end
                end
                return tbl[first]
            end
        else
            local found, count = nil, 0
            for k, v in pairs(tbl) do
                if type(k) == "string" and k:match("^([^%s]+)") == name then found, count = v, count + 1 end
            end
            if count == 1 then return found end
        end
        return nil
    end
    local heard, there, says, saysAuth, has, lacks = false, 0, {}, {}, false, false
    local function markSay(slot, who, h)
        local person = h.person or low(db and ns.mainOf and ns.mainOf(db, who) or who)
        says[slot] = says[slot] or {}
        says[slot][person] = true
        if h.auth then saysAuth[slot] = true end
    end
    for who, h in pairs(b.held or {}) do
        if not mineSet[who] and h.off then markSay(1, who, h)
        elseif not mineSet[who] then
            local was, n, hasMine = (h.since or now) <= b.to, 0, false   -- was there from the end on
            heard = true
            if was then there = there + 1 end
            for name, v in pairs(h.list) do
                n = n + 1
                if mineSet[name] then
                    has = has or was
                    hasMine = true
                elseif entryFor(b.coming, name) then
                    local x = entryFor(b.list, name)
                    if not x or (b.count and x.n or x.at) < v then markSay(name, who, h) end
                end
            end
            -- With two results and none of yours, a winner was told there without you.
            if was and n >= 2 and not hasMine then lacks = true end
        end
    end
    -- A winner is held up only by the organizer, an Officer, or two distinct people who agree (a main and its alts count as one).
    local missed = false
    for slot, people in pairs(says) do
        local n = 0
        for _ in pairs(people) do n = n + 1 end
        if saysAuth[slot] or n >= 2 then missed = true end
    end
    if away and now - since < ns.NIGHT_HEAR then return false end   -- listen first
    if away and there == 0 and not old then
        -- Nobody who was there is heard. Those who came later are enough once all who signed up have said it, or after a day.
        local all = heard
        for name in pairs(b.coming or {}) do all = all and (mineSet[name] or entryFor(b.held, name) ~= nil) end
        if not all and not (heard and now >= b.to + ns.NIGHT_LATER) then missed = true end
    end
    if missed then return now >= b.to + ns.NIGHT_WAIT, false end
    if away and lacks and not has then
        for k in pairs(mineSet) do b.list[k] = nil end   -- yours never reached them
    end
    return true, true
end
-- Did it end before this member's first login with 0.252.0, or while they had an older version? The others told it on the older one
-- then, and send no lists. first: when 0.252.0 was here first. An older version made the book when it has no mark.
function ns.nightOld(b, now, first)
    if now < b.to then b.made = true end
    return not b.made or b.to <= (first or 0)
end
-- Is there something to tell now? Told without a winner, it is looked at again when one more result has come.
function ns.nightOpen(b)
    if not b.told then return true end
    if b.won or not b.toldN then return false end
    local n = 0
    for _ in pairs(b.list) do n = n + 1 end
    return n > b.toldN
end
-- It is told now, for good. won: there is a winner. Results that come later change nothing.
function ns.nightTold(b, won)
    local n = 0
    for _ in pairs(b.list) do n = n + 1 end
    b.told, b.won, b.toldN = true, won or nil, n
end

-- An event on the Calendar stays until it is over when its switch goes off (0.252.0) ---------------------------------------------
-- The switches it holds for, and where the event's results are kept.
ns.EV_STAY = {racenight = "races", contest = "contests", headturn = "headsaid"}
ns.evTurn = 0   -- counts what may change the answer: a Calendar record, a switch
function ns.evKey(e)
    return e.kind == ns.RACE_KIND and "racenight" or e.kind == ns.CONTEST_KIND and "contest"
        or type(e.title) == "string" and e.title:find(ns.HEAD_TITLE, 1, true) == 1 and "headturn" or nil
end
-- When the member's own switch went off, by this computer's clock. on: it is on again. went: it goes off now.
function ns.evOwn(ui, key, on, went)
    ui.evOff = type(ui.evOff) == "table" and ui.evOff or {}
    if on then ui.evOff[key] = nil elseif went then ui.evOff[key] = ns.timestamp() end
    ns.evTurn = ns.evTurn + 1
end
-- Was it posted by then? An event is never edited, so updatedAt is when it was posted, by its organizer's own clock.
local cuts = {}
local function postedBy(e, key, at)
    local c = cuts[key]
    if not c or c.at ~= at then c = {at = at, text = ns.timestamp(at)}; cuts[key] = c end
    return type(e.updatedAt) == "string" and e.updatedAt:find("^%d%d%d%d%-%d%d%-%d%dT%d%d:%d%d:%d%d") ~= nil and e.updatedAt <= c.text
end
-- With the switch off: does this event belong to those that stay? For the guild's switch: posted before it went off, for everyone.
-- For the member's own: they posted it or are coming, and it stood on the Calendar before. With no time known, the first is enough.
function ns.evKept(db, ui, key, e, me, roster)
    if type(e) ~= "table" or e.cancelled or ns.evKey(e) ~= key then return false end
    local off = ns.guildOff(key)
    if off then
        if not postedBy(e, key, off.at) then return false end
        if ns.ownOn(ui, key) then return true end
    end
    local list = db.signups and db.signups[e.id]
    local s
    if type(list) == "table" then
        if type(roster) == "table" then
            local sm, sk, sAmb = selfMember(roster, me)
            if not sAmb and sm then
                local dk = type(sm.display) == "string" and sm.display ~= "" and low(sm.display) or (sk and low(sk))
                if dk then s = list[dk] end
                if not s and sk then s = list[low(sk)] end
                if not s then
                    local _, _, rawAmbig = ns.rosterEntry and ns.rosterEntry(roster, me)
                    if not rawAmbig then s = list[low(me)] end
                end
            elseif not sAmb then
                s = list[low(me)]
            end
        else
            s = list[low(me)]
            if not s then
                local raw, found, n = low(me), nil, 0
                for sk, row in pairs(list) do
                    if type(sk) == "string" and type(row) == "table" then
                        if row.mine and (sk == raw or sk:match("^([^%s]+)") == raw) then s = row; break end
                        if sk:match("^([^%s]+)") == raw then found, n = row, n + 1 end
                    end
                end
                if not s and n == 1 then s = found end
            end
        end
    end
    local coming = s and s.status == "Coming"
    if not (coming or sameRosterMember(roster, e.organizer, me, me, true)) then return false end
    local since = type(ui.evOff) == "table" and ui.evOff[key]
    if type(since) ~= "string" then return true end
    return type(e.updatedAt) == "string" and e.updatedAt <= since or coming and tostring(s.since or s.signedAt) <= since or false
end
-- A race or a contest is over once its result is told, a head once its time has come.
function ns.evOver(db, key, e, realmNow)
    if key == "headturn" then return e.startsAt < realmNow end
    local b = ns.pvePart(db, ns.EV_STAY[key])[e.id]
    return b ~= nil and b.told == true
end

-- Race night ----------------------------------------------------------------------------------------------------------------
-- The dungeon of a race, and its wing: "Scarlet Monastery: Library" is a wing of the Scarlet Monastery.
function ns.racePlace(place)
    local name = ns.dungeonName(place)
    if name then return name, nil, ns.DUNGEON_BOSSES[name] end
    local base, wing = tostring(place or ""):match("^(.-):%s*(.+)$")
    name = base and ns.dungeonName(base)
    local def = name and ns.DUNGEON_BOSSES[name]
    for _, w in ipairs(def and def.wings or {}) do if plain(w.name) == plain(wing) then return name, w, w end end
    if name then return name, nil, def end
    for d, x in pairs(ns.DUNGEON_BOSSES) do if ns.placeMatches(place, d) then return d, nil, x end end
end
function ns.raceIn(e, zone, bosses)
    local name = ns.racePlace(e.place)
    if name ~= nil and bosses and #bosses > 0 then
        local z = ns.dungeonName(zone, bosses)
        if z then return z == name end
    end
    return name ~= nil and ns.dungeonName(zone, bosses) == name or ns.placeMatches(e.place, zone)
end
-- What a run made of a race. bosses: {{name, at}} by this computer's clock, off: how far the server's clock is ahead.
-- Returns {secs, n, clear}, or nil and why.
function ns.raceResult(e, zone, bosses, off)
    if not ns.raceIn(e, zone, bosses) then return nil, "another place" end
    local _, wing, def = ns.racePlace(e.place)
    local n, last, clear = 0, nil, nil
    for _, b in ipairs(bosses) do
        local at = b.at + (off or 0)
        if at < e.from then return nil, "A boss fell before the start, so this run is not in the race" end
        local ours = not wing
        for _, x in ipairs(wing and wing.bosses or {}) do ours = ours or x == b.name end
        if at <= e.to and ours then
            n, last = n + 1, math.max(last or 0, at)
            if def and not clear and (def.final == b.name or not def.final and ns.isFinalBoss(zone, b.name)) then clear = at end
        end
    end
    if n == 0 then return nil, "no boss down" end
    return {secs = math.max(1, math.floor((clear or last) - e.from)), n = n, clear = clear ~= nil}
end
ns.addPveRecord("udl.race-run", {feature = "racenight", keep = ns.NIGHT_WAIT, heard = "ntRaceHeard", id = function(r) return r.event end, take = function(db, r, ctx)
    local e = event(db, r.event, ns.RACE_KIND)
    if not e then return nil, "no such race" end
    local secs, n, who = tonumber(r.secs), tonumber(r.n), names(r.who, 40)
    local hasSender = false
    for _, name in ipairs(who or {}) do
        if sameRosterMember(ctx.roster, name, ctx.who, ctx.me, ctx.own) then hasSender = true; break end
    end
    if not (secs and secs >= 1 and secs <= e.to - e.from and n and n >= 1 and n <= 30 and who and hasSender) then return nil, "invalid result" end
    -- 0.252.0: from one who signed up, and not before the run can have ended.
    if not coming(db, e, ctx.who, ctx.roster, ctx.own, ctx.me) then return nil, "not signed up" end
    if r.at < e.from + secs - 60 then return nil, "too early" end
    if ns.nightLate(e, r.at) then return nil, "too late" end
    local b = book(db, "races", e)
    local runBy = canonMember(ctx.roster, ctx.who, ctx.me, ctx.own)
    local runKey = low(runBy)
    local rawKey = low(ctx.who)
    local old = b.list[runKey] or (runKey ~= rawKey and b.list[rawKey])
    if b.won or old and old.at >= r.at then return e.id, "known" end
    local resolvedWho = {}
    for i, name in ipairs(who) do
        resolvedWho[i] = canonMember(ctx.roster, name, ctx.me, ctx.own and name == ctx.me)
    end
    if runKey ~= rawKey then b.list[rawKey] = nil end
    b.list[runKey] = {by = runBy, secs = math.floor(secs), n = math.floor(n), clear = r.clear == 1, who = resolvedWho, at = r.at}
    return e.id, "new"
end})
-- What a group's reports say together (0.252.0). One report is taken as it is. With more, the result is the best one that two members
-- reached, so one alone cannot make the group better. Its time is the slowest among the reports with that result. A time does not count
-- when two others with that result had left before it was over: the run cannot have taken that long.
local function together(list, from)
    local best = {}
    for i, r in ipairs(list) do best[i] = r end
    table.sort(best, function(x, y)
        if x.clear ~= y.clear then return x.clear end
        if x.n ~= y.n then return x.n > y.n end
        return x.by < y.by
    end)
    local p, same, secs = best[math.min(2, #best)], {}, 0
    for _, r in ipairs(best) do if r.clear or (not p.clear and r.n >= p.n) then same[#same+1] = r end end
    for _, r in ipairs(same) do
        local left = 0
        for _, o in ipairs(same) do if o ~= r and from and o.at < from + r.secs - 60 then left = left + 1 end end
        if left < 2 then secs = math.max(secs, r.secs) end
    end
    return p.n, p.clear, secs
end
local function teamKey(roster, name)
    if type(roster) == "table" and ns.rosterEntry then
        local m, k, ambig = ns.rosterEntry(roster, name)
        if ambig then return nil, nil end
        if m and k then
            local d = type(m.display) == "string" and m.display ~= "" and m.display or k
            return low(d), ns.shortName(d)
        end
    end
    return low(name), ns.shortName(name)
end
local function amongTeam(list, target, roster)
    local tk = teamKey(roster, target)
    if not tk then return false end
    for _, n in ipairs(list or {}) do
        local nk = teamKey(roster, n)
        if nk and nk == tk then return true end
        if type(roster) ~= "table" and ns.sameName(n, target) then return true end
    end
    return false
end
local function joinTeam(a, b, most, roster)
    for _, n in ipairs(b) do
        local k, disp = teamKey(roster, n)
        if k and not amongTeam(a, disp, roster) and #a < most then a[#a+1] = disp end
    end
    return a
end
-- The groups of a race, best first. Reports by members of one group are one group.
function ns.raceTeams(b, roster)
    local runs, teams = {}, {}
    for _, r in pairs(b and b.list or {}) do runs[#runs+1] = r end
    table.sort(runs, function(x, y) if x.at ~= y.at then return x.at < y.at end return x.by < y.by end)
    for _, r in ipairs(runs) do
        local t
        -- One group: each names the other. A member who ran twice does not join two groups into one.
        for _, x in ipairs(teams) do for _, o in ipairs(x.from) do if not t and amongTeam(o.who, r.by, roster) and amongTeam(r.who, o.by, roster) then t = x end end end
        if t then
            joinTeam(t.who, r.who, 40, roster)
            t.from[#t.from+1] = r
        else teams[#teams+1] = {who = joinTeam({}, r.who, 40, roster), from = {r}} end
    end
    local valid = {}
    for _, t in ipairs(teams) do
        if #t.from >= 2 then
            local counts, agreed = {}, {}
            for _, r in ipairs(t.from) do
                local seen = {}
                for _, n in ipairs(r.who or {}) do
                    local k = teamKey(roster, n)
                    if k and not seen[k] then seen[k] = true; counts[k] = (counts[k] or 0) + 1 end
                end
            end
            for _, n in ipairs(t.who) do
                local k = teamKey(roster, n)
                if k and (counts[k] or 0) >= 2 then agreed[#agreed + 1] = n end
            end
            t.who = agreed
            t.n, t.clear, t.secs = together(t.from, b.from)
            table.sort(t.who)
            valid[#valid + 1] = t
        end
    end
    teams = valid
    table.sort(teams, function(x, y)
        if x.clear ~= y.clear then return x.clear end
        if not x.clear and x.n ~= y.n then return x.n > y.n end
        if x.secs ~= y.secs then return x.secs < y.secs end
        return x.who[1] < y.who[1]
    end)
    return teams
end
-- The first place, or every group that shares it, and how many groups that is.
function ns.raceFirst(teams)
    local a, names, who, n = teams[1], {}, {}, 0
    for _, t in ipairs(teams) do
        if t.clear == a.clear and (a.clear or t.n == a.n) and t.secs == a.secs then
            n = n + 1
            names[n] = table.concat(t.who, ", ")
            join(who, t.who, 400)
        end
    end
    return a and {who = who, names = table.concat(names, ", and "), n = a.n, clear = a.clear, secs = a.secs}, n
end
function ns.raceTime(secs) secs = math.floor(secs); return secs >= 3600 and ("%d:%02d:%02d"):format(secs / 3600, secs % 3600 / 60, secs % 60) or ("%d:%02d"):format(secs / 60, secs % 60) end
function ns.raceLine(t) return ("%s: %s"):format(t.names or table.concat(t.who, ", "), t.clear and "cleared in " .. ns.raceTime(t.secs) or ns.plural(t.n, "boss", "bosses") .. " in " .. ns.raceTime(t.secs)) end

-- Guild contest ---------------------------------------------------------------------------------------------------------------
-- What counts, as one text on the event: fish, ore, or item:number:name.
function ns.contestItem(text)
    local name, id = ns.itemFrom(text)
    return name and ("item:%s:%s"):format(id or "", name) or nil
end
function ns.contestWhat(count)
    if count == "fish" or count == "ore" then return count end
    local id, name = tostring(count or ""):match("^item:(%d*):(.+)$")
    if name then return "item", name, tonumber(id) end
end
function ns.contestName(count)
    local what, name = ns.contestWhat(count)
    return what == "fish" and "most fish" or what == "ore" and "most ore" or name and "most " .. name or "nothing"
end
-- One line of your own loot: the item's name, number and how many, and whether it is gray.
function ns.lootAmount(text)
    text = tostring(text or "")
    local id, name = text:match("|Hitem:(%d+)[^|]*|h%[(.-)%]|h")
    if not name then return nil end
    return name, tonumber(id), tonumber(text:match("%]|h|r%s*[xX](%d+)")) or 1, text:find("|cff9d9d9d", 1, true) ~= nil or text:find("|cnIQ0:", 1, true) ~= nil
end
local NON_FISH_TYPES = {
    Container = true, Recipe = true, Armor = true, Weapon = true, Quest = true,
    Key = true, Money = true, Projectile = true, Quiver = true, Gem = true,
    Glyph = true, Reagent = true, Permanent = true, ["Battle Pets"] = true,
}
local NON_FISH_SUBTYPES = {
    Bag = true, Herb = true, Elemental = true, Cloth = true, Leather = true,
    ["Metal & Stone"] = true, Parts = true, Devices = true, Explosives = true,
    Enchanting = true, Junk = true, Holiday = true, Potion = true, Elixir = true,
    Flask = true, Scroll = true, Bandage = true,
}
local NON_FISH_WORDS = {
    "crate", "trunk", "chest", "lockbox", "strongbox", "junkbox", "footlocker",
    "coffer", "bottle", "bag", "sack", "pouch", "clam", "bloated", "wreckage", "debris",
}
local NON_FISH_PREFIXES = {
    "recipe:", "pattern:", "plans:", "schematic:", "formula:", "manual:", "design:", "technique:",
}
local function isFishLoot(name, id)
    local info = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if info then
        local ok, _, _, _, _, _, itemType, itemSubType = pcall(info, id or name)
        if ok and type(itemType) == "string" and itemType ~= "" then
            if NON_FISH_TYPES[itemType] then return false end
            if type(itemSubType) == "string" and NON_FISH_SUBTYPES[itemSubType] then return false end
        end
    end
    local low = tostring(name or ""):lower()
    for _, prefix in ipairs(NON_FISH_PREFIXES) do
        if low:sub(1, #prefix) == prefix then return false end
    end
    local padded = " " .. low .. " "
    if padded:find("[^%a]box[^%a]") then return false end
    for _, w in ipairs(NON_FISH_WORDS) do
        if low:find(w, 1, true) then return false end
    end
    return true
end
-- fishing: the loot came up on your line.
function ns.contestHit(count, text, fishing)
    local name, id, n, gray = ns.lootAmount(text)
    if not name then return 0 end
    local what, want, wantId = ns.contestWhat(count)
    if what == "fish" then return fishing and not gray and isFishLoot(name, id) and n or 0 end
    if what == "ore" then return name:find(" Ore$") and n or 0 end
    return what == "item" and ns.sameItem(want, wantId, name, id) and n or 0
end
ns.addPveRecord("udl.contest", {feature = "contest", keep = ns.NIGHT_WAIT, heard = "ntContestHeard", id = function(r) return r.event end, take = function(db, r, ctx)
    local e = event(db, r.event, ns.CONTEST_KIND)
    if not e then return nil, "no such contest" end
    local n = tonumber(r.n)
    if not (n and n >= 1 and n <= 20000 and r.at >= e.from) then return nil, "invalid count" end
    if ns.nightLate(e, r.at) then return nil, "too late" end
    if not coming(db, e, ctx.who, ctx.roster, ctx.own, ctx.me) then return nil, "not signed up" end
    local b = book(db, "contests", e)
    local contestBy = canonMember(ctx.roster, ctx.who, ctx.me, ctx.own)
    local contestKey = low(contestBy)
    local rawKey = low(ctx.who)
    local old = b.list[contestKey] or (contestKey ~= rawKey and b.list[rawKey])
    if ctx.own then b.mineKey = contestKey end
    if b.won or old and old.n >= n then
        if contestKey ~= rawKey and b.list[rawKey] and not b.won then
            if not b.list[contestKey] then
                b.list[contestKey] = {by = contestBy, n = old.n, at = old.at}
            end
            b.list[rawKey] = nil
        end
        return e.id, "known"
    end
    if contestKey ~= rawKey then b.list[rawKey] = nil end
    b.list[contestKey] = {by = contestBy, n = math.floor(n), at = r.at}
    return e.id, "new"
end})
function ns.contestAdd(db, e, me, n, now, roster)
    local b = book(db, "contests", e)
    b.mine = (b.mine or 0) + n
    local rawKey = low(me)
    local by, key
    if type(roster) == "table" then
        by = canonMember(roster, me, me, true)
        key = low(by)
        b.mineKey = key
    elseif b.mineKey and b.list[b.mineKey] then
        key = b.mineKey
        by = b.list[key].by or ns.shortName(me)
    else
        by = ns.shortName(me)
        key = rawKey
    end
    if key ~= rawKey then b.list[rawKey] = nil end
    b.list[key] = {by = by, n = b.mine, at = now}
    return b.mine
end
-- Your own board counts what the others heard of you: a count that never left in time is no count for them.
function ns.contestClose(b, me, roster)
    if not b.mine then return end
    local rawKey = low(me)
    local canonKey = type(roster) == "table" and low(canonMember(roster, me, me, true)) or b.mineKey
    local keepKey = (canonKey and b.list[canonKey]) and canonKey or rawKey
    if (b.sent or 0) <= 0 then
        b.list[rawKey] = nil
        if canonKey then b.list[canonKey] = nil end
    else
        local x = b.list[keepKey]
        if x then x.n = b.sent end
        if keepKey ~= rawKey then b.list[rawKey] = nil end
    end
end
function ns.contestBoard(b)
    local out = {}
    for _, x in pairs(b and b.list or {}) do out[#out+1] = x end
    table.sort(out, function(x, y) if x.n ~= y.n then return x.n > y.n end return x.by < y.by end)
    return out
end
function ns.raceBook(db, e) return book(db, "races", e) end
function ns.contestBook(db, e) return book(db, "contests", e) end
-- The first place, or every member who shares it.
function ns.contestFirst(b)
    local out = {}
    for _, x in ipairs(ns.contestBoard(b)) do if x.n == ns.contestBoard(b)[1].n then out[#out+1] = x.by end end
    return out
end

-- Guild bingo -------------------------------------------------------------------------------------------------------------------
-- 25 squares a week, drawn from the week's number, so every addon has the same card. need: how many members must do it.
ns.BINGO_SHORT = {["Blackfathom Deeps"] = "Fathom", ["Blackrock Depths"] = "BR Depths", ["City of Dalaran"] = "Dalaran", ["Excavation Site: Wetlands"] = "Excavation", ["Gnomeregan"] = "Gnomer",
    ["Lower Blackrock Spire"] = "Low Spire", ["Razorfen Downs"] = "RF Downs", ["Razorfen Kraul"] = "RF Kraul", ["Ruins of Lordaeron"] = "Lordaeron", ["Scarlet Monastery"] = "Monastery", ["Scholomance"] = "Scholo",
    ["Shadowfang Keep"] = "SF Keep", ["Stratholme"] = "Strat", ["The Drowned City"] = "Drowned", ["The Shaper's Terrace"] = "Terrace", ["Dire Maul"] = "Dire Maul"}
ns.BINGO_DEEDS = {
    {key = "level", name = "Level up", how = "3 members gain a level", need = 3},
    {key = "skill", name = "Skill up", how = "5 members raise a skill", need = 5},
    {key = "quest", name = "Quests", how = "5 members turn in a quest", need = 5},
    {key = "battle", name = "Battle", how = "3 members finish a battleground", need = 3},
    {key = "greet", name = "Greetings", how = "5 members speak in guild chat", need = 5},
    {key = "thanks", name = "Thanks", how = "3 members thank a guildmate in the addon", need = 3},
    {key = "openwar", name = "Open war", how = "3 members slay an enemy in the open world", need = 3},
    {key = "call", name = "Call heard", how = "A member answers a Call to Arms", need = 1},
    {key = "rite", name = "Bone Card", how = "A group keeps a Bone Card to the end", need = 1},
    {key = "whisper", name = "Whispers", how = "3 members keep one of Myrkul's whispers", need = 3},
    {key = "nodeath", name = "No deaths", how = "3 members clear a dungeon without dying", need = 3},
    {key = "full", name = "Full group", how = "5 guild members clear a dungeon together", need = 1},
    {key = "epic", name = "Epic", how = "A member gets an epic item in a dungeon or raid", need = 1},
    {key = "rare", name = "Rare", how = "3 members get a rare item in a dungeon or raid", need = 3},
    {key = "best", name = "Own best", how = "2 members beat their own best time in a dungeon", need = 2},
    {key = "duel", name = "Duel", how = "2 members fight a practice duel with a guildmate", need = 2},
    {key = "avenge", name = "Avenged", how = "A member avenges a guildmate within 2 minutes", need = 1},
    {key = "giant", name = "Giant", how = "A member slays an enemy 5 or more levels above", need = 1},
    {key = "escort", name = "Escort", how = "A member brings a guildmate to safety", need = 1},
}
ns.BINGO_DUNGEONS, ns.BINGO_SIZE = 12, 5
local function roller(seed)
    local x = (math.abs(math.floor(seed)) % 2147483646) + 1
    return function(n) x = (x * 48271) % 2147483647; return x % n + 1 end
end
function ns.bingoWeek(now) return ns.riteWeek(now) end
function ns.bingoCard(week)
    if ns.bingoKept and ns.bingoKept.week == week then return ns.bingoKept end
    local roll, places, pool, card = roller(week * 6451 + 91283), {}, {}, {week = week, at = {}}
    for name in pairs(ns.DUNGEON_BOSSES) do places[#places+1] = name end
    table.sort(places)
    for i = 1, math.min(ns.BINGO_DUNGEONS, #places) do
        local place = table.remove(places, roll(#places))
        pool[i] = {key = "clear:" .. place, place = place, name = ns.BINGO_SHORT[place] or place:match("^(%S+)"), how = "The guild clears " .. place, need = 1}
    end
    local deeds = {}
    for i, d in ipairs(ns.BINGO_DEEDS) do deeds[i] = d end
    while #pool < ns.BINGO_SIZE ^ 2 and #deeds > 0 do pool[#pool+1] = table.remove(deeds, roll(#deeds)) end
    while #pool > 0 do card[#card+1] = table.remove(pool, roll(#pool)); card.at[card[#card].key] = #card end
    ns.bingoKept = card
    return card
end
-- The 12 lines: five across, five down, two corner to corner.
ns.BINGO_LINES = {}
for i = 1, 5 do
    local across, down = {}, {}
    for k = 1, 5 do across[k], down[k] = (i - 1) * 5 + k, (k - 1) * 5 + i end
    ns.BINGO_LINES[i], ns.BINGO_LINES[i + 5] = across, down
end
ns.BINGO_LINES[11], ns.BINGO_LINES[12] = {1, 7, 13, 19, 25}, {5, 9, 13, 17, 21}
function ns.bingoBook(db, week)
    local all = ns.pvePart(db, "bingo")
    for w in pairs(all) do if w < week - 3 then all[w] = nil end end
    all[week] = all[week] or {who = {}}
    return all[week]
end
-- A member did a square. true the first time.
function ns.bingoMark(db, week, key, name)
    if not ns.bingoCard(week).at[key] then return false end
    local who = ns.bingoBook(db, week).who
    who[key] = who[key] or {}
    if who[key][low(name)] then return false end
    who[key][low(name)] = ns.shortName(name)
    return true
end
function ns.bingoWho(db, week, key)
    local out = {}
    for _, n in pairs(ns.bingoBook(db, week).who[key] or {}) do out[#out+1] = n end
    table.sort(out)
    return out
end
-- The card as it stands: each square with who did it, and the numbers of the finished lines.
function ns.bingoState(db, week)
    local card, done, n, lines = ns.bingoCard(week), {}, 0, {}
    for i, sq in ipairs(card) do
        done[i] = #ns.bingoWho(db, week, sq.key) >= sq.need
        if done[i] then n = n + 1 end
    end
    for i, l in ipairs(ns.BINGO_LINES) do
        local all = true
        for _, k in ipairs(l) do all = all and done[k] or false end
        if all then lines[#lines+1] = i end
    end
    return done, n, lines
end
-- The finished lines this member did a square of.
function ns.bingoMine(db, week, me)
    local card, out = ns.bingoCard(week), {}
    local who = ns.bingoBook(db, week).who
    for _, i in ipairs(select(3, ns.bingoState(db, week))) do
        for _, k in ipairs(ns.BINGO_LINES[i]) do
            if (who[card[k].key] or {})[low(me)] then out[#out+1] = i break end
        end
    end
    return out
end
ns.addPveRecord("udl.bingo", {feature = "bingo", keep = 7 * 86400, heard = "ntBingoHeard", id = function(r) return r.week end, take = function(db, r, ctx)
    local week, now = tonumber(r.week), ns.bingoWeek(ctx.now)
    local list = names(r.list, 30, 60)
    if not (week and list and (week == now or week == now - 1)) then return nil, "not this week's card" end
    local new = false
    for _, key in ipairs(list) do new = ns.bingoMark(db, week, key, ctx.who) or new end
    return week, new and "new" or "known"
end})
-- What the member's own log says, as a square.
function ns.bingoLog(kind, detail, data)
    if kind == "level" or kind == "skill" or kind == "quest" or kind == "greet" or kind == "thanks" then return kind end
    if kind == "battleground" and tostring(detail):find("finished", 1, true) then return "battle" end
end
ns.BINGO_MARKS = {duelist = "duel", shield = "avenge", giant = "giant", passage = "escort"}
-- What a finished run says, as squares.
function ns.bingoRun(rc)
    local out, clear = {}, false
    for _, b in ipairs(rc.bosses) do clear = clear or ns.isFinalBoss(rc.place, b) end
    if clear then
        out[1] = "clear:" .. ns.placeKey(rc.place, rc.bosses)
        if (rc.deaths or 0) == 0 and not rc.fell then out[#out+1] = "nodeath" end
        if #(rc.with or {}) >= 4 then out[#out+1] = "full" end
    end
    if rc.personalBest then out[#out+1] = "best" end
    local rare, epic
    for _, l in ipairs(rc.loot or {}) do rare, epic = rare or l.quality == 3, epic or l.quality >= 4 end
    if rare then out[#out+1] = "rare" end
    if epic then out[#out+1] = "epic" end
    return out
end
-- The observer's log and the prestige marks tell the card what this member did.
local oldObserver, oldMark = ns.newObserver, ns.earnMark
function ns.newObserver(...)
    local o = oldObserver(...)
    local add = o.add
    function o.add(kind, detail, data, ...)
        if ns.nightDeed then pcall(ns.nightDeed, ns.bingoLog(kind, detail, data)) end
        return add(kind, detail, data, ...)
    end
    return o
end
function ns.earnMark(db, key, ...)
    if ns.nightDeed and ns.BINGO_MARKS[key] then pcall(ns.nightDeed, ns.BINGO_MARKS[key]) end
    return oldMark(db, key, ...)
end

-- New Bone Cards -------------------------------------------------------------------------------------------------------------------
-- They stand before Myrkul's Coin in the deck. The Weekly Rite does not draw them, so its cards stay the same for everyone.
for i, c in ipairs({
    {key = "oneclass", name = "One Calling", plain = "One class", rule = "The party is all one class", bonus = 50, check = "Party check at the door"},
    {key = "newrole", name = "Borrowed Hands", plain = "New roles", rule = "Everyone plays a role they never play", bonus = 50, check = "Witnessed by the party, sealed by the leader", witnessed = true},
    {key = "least", name = "The Least Shall Lead", plain = "Lowest leads", rule = "The lowest level member leads", bonus = 25, check = "Party levels at the door"},
}) do
    table.insert(ns.RITE_CARDS, #ns.RITE_CARDS, c)
    ns.RITE_CARD_BY[c.key] = c
end
ns.RITE_PARTY_CHECKS = {"bloodline", "bare", "oneclass", "least"}   -- cards looked at again while the run lasts
local oldCanPick = ns.riteCanPick
-- ctx also has classes (list) and lead (the leader's level).
function ns.riteCanPick(key, cards, ctx)
    if key == "oneclass" then
        for _, c in ipairs(ctx and ctx.classes or {}) do if c ~= ctx.classes[1] then return false, "The party is not all one class" end end
    elseif key == "least" and ctx and ctx.lead and #(ctx.levels or {}) > 1 then
        local higher = false
        for _, l in ipairs(ctx.levels) do
            if l < ctx.lead then return false, "The leader is not the lowest level" end
            higher = higher or l > ctx.lead
        end
        if not higher then return false, "Everyone is the same level" end
    end
    return oldCanPick(key, cards, ctx)
end

-- The Risen Court --------------------------------------------------------------------------------------------------------------------
ns.COURT_DUNGEON, ns.COURT_RAID = 3, 6   -- guild members in the group before a kill counts
ns.COURT_EXTRA_PLACES, ns.COURT_RAID_BOSSES = 16, 30
ns.FIRST_CHARS = 100
-- Every place of the court: dungeons, then the raids whose bosses the boss cards know. Read each time, as the cards may grow.
function ns.courtPlaces()
    local out, have = {}, {}
    for name, d in pairs(ns.DUNGEON_BOSSES) do out[#out+1] = {name = name, bosses = d.bosses}; have[name] = true end
    for name, d in pairs(ns.BRIEFINGS or {}) do if d.raid and not have[name] and #(d.order or {}) > 0 then out[#out+1] = {name = name, bosses = d.order, raid = true}; have[name] = true end end
    for _, p in ipairs(ns.EVENT_PLACES.Raid) do
        local known = have[p.name]
        for name in pairs(have) do known = known or ns.placeMatches(name, p.name) end
        if not known then out[#out+1] = {name = p.name, bosses = {}, raid = true} end
    end
    table.sort(out, function(a, b) if (a.raid == true) ~= (b.raid == true) then return not a.raid end return a.name < b.name end)
    return out
end
function ns.courtPlace(place, raid, kills)
    local name = ns.dungeonName(place, kills)
    for _, p in ipairs(ns.courtPlaces()) do
        if p.name == name or p.raid and (plain(p.name) == plain(place) or ns.placeMatches(p.name, place)) then return p end
    end
    -- A raid no list knows still gets its page.
    return raid and clean(place) ~= "" and {name = clean(place), bosses = {}, raid = true, extra = true} or nil
end
function ns.court(db) return ns.pvePart(db, "court") end
local function bossIn(p, boss)
    for _, b in ipairs(p.bosses) do if plain(b) == plain(boss) then return b end end
    -- In a raid the game may name a boss differently from the list. Its kill still counts, under the game's name.
    return (p.raid or #p.bosses == 0) and clean(boss) or nil
end
function ns.courtFull(db, p)
    if #p.bosses == 0 then return false end
    local have = ns.court(db)[p.name] or {}
    for _, b in ipairs(p.bosses) do if not have[b] then return false end end
    return true
end
-- Raise the bosses a group killed: kills = {{n = boss, t = server seconds, p = pulls}}. The first kill is kept.
-- Returns the newly raised, whether that made the place full, and whether anything here changed.
function ns.courtRaise(db, place, raid, kills, who)
    local p = ns.courtPlace(place, raid, kills)
    if not p or #who < (p.raid and ns.COURT_RAID or ns.COURT_DUNGEON) then return {}, false, false end
    local was, all = ns.courtFull(db, p), ns.court(db)
    if p.extra and not all[p.name] then
        local known, extras = {}, 0
        for _, cp in ipairs(ns.courtPlaces()) do known[cp.name] = true end
        for name in pairs(all) do if not known[name] then extras = extras + 1 end end
        if extras >= ns.COURT_EXTRA_PLACES then return {}, false, false end
    end
    local have, new, changed = all[p.name] or {}, {}, false
    local bossCount = 0
    if p.extra or #p.bosses == 0 then
        for _ in pairs(have) do bossCount = bossCount + 1 end
    end
    for _, k in ipairs(kills) do
        local boss, old = bossIn(p, k.n), nil
        if boss then
            old = have[boss]
            local same = old and math.abs(old.at - k.t) <= 900
            if same then
                local n = #old.who
                join(old.who, who, 40)
                if #old.who > n or (k.p or 0) > (old.pulls or 0) then changed = true end
                old.pulls = math.max(old.pulls or 0, k.p or 0)
            elseif (not old or k.t < old.at) and not ((p.extra or #p.bosses == 0) and not old and bossCount >= ns.COURT_RAID_BOSSES) then
                -- An earlier kill takes the page. Only the lines of those who stood there too stay.
                local lines = {}
                for key, l in pairs(old and old.lines or {}) do if among(who, l.by) then lines[key] = l end end
                have[boss] = {at = k.t, who = join({}, who, 40), pulls = k.p, lines = next(lines) and lines or nil, cut = old and old.cut or nil}
                changed = true
                if not old then new[#new+1] = boss; bossCount = bossCount + 1 end
            end
        end
    end
    if next(have) then all[p.name] = have end
    return new, not was and ns.courtFull(db, p), changed, p
end
ns.addPveRecord("udl.risen", {feature = "risencourt", keep = 365 * 86400, heard = "ntRisenHeard", id = function(r) return r.place .. "|" .. tostring(r.start) end, take = function(db, r, ctx)
    local rawWho = names(r.who, 40)
    if not (type(r.place) == "string" and #r.place <= 60 and rawWho and type(r.kills) == "table" and #r.kills <= 30) then return nil, "invalid record" end
    local who, seen = {}, {}
    for _, n in ipairs(rawWho) do
        local m, key = ns.rosterEntry(ctx.roster, n)
        if m and key and not seen[key] then
            seen[key] = true
            who[#who + 1] = ns.shortName(key)
        end
    end
    if not among(who, ctx.who) then return nil, "invalid record" end
    local oldest, kills = math.max(1, ctx.now - 365 * 86400), {}
    for i, k in ipairs(r.kills) do
        local t = type(k) == "table" and tonumber(k.t)
        if not (t and type(k.n) == "string" and k.n ~= "" and #k.n <= 60 and t >= oldest and t <= ctx.now + 600) then return nil, "invalid kill" end
        kills[i] = {n = k.n, t = math.floor(t), p = tonumber(k.p) and math.min(999, math.max(0, math.floor(k.p))) or nil}
    end
    local new, full, changed, p = ns.courtRaise(db, r.place, r.raid == 1, kills, who)
    if not p then return nil, "too few of the guild, or a place the court does not know" end
    ns.nightRisen = {place = p.name, raid = p.raid, new = new, full = full}
    return p.name, changed and "new" or "known"
end})
-- Runs from before this version raise their bosses too, once, on this addon alone.
function ns.courtSeed(db)
    local s = ns.pvePart(db, "courtseed")
    if s.done then return end
    s.done = true
    for i = #(db.guildRuns or {}), 1, -1 do
        local g, kills, who = db.guildRuns[i], {}, {}
        for _, b in ipairs(g.bosses or {}) do kills[#kills+1] = {n = b, t = g.start or 0} end
        join(who, g.with or {}, 40); join(who, {g.by}, 40)
        for n in pairs(g.reporters or {}) do join(who, {n}, 40) end
        if #kills > 0 and (g.start or 0) > 0 then ns.courtRaise(db, g.place, g.kind == "raid", kills, who) end
    end
end
-- How many are raised, how many there are, and how many places are full.
function ns.courtCount(db)
    local have, all, full, places = 0, 0, 0, 0
    for _, p in ipairs(ns.courtPlaces()) do
        local up = ns.court(db)[p.name] or {}
        for _, b in ipairs(p.bosses) do all = all + 1; if up[b] then have = have + 1 end end
        if #p.bosses > 0 then places = places + 1; if ns.courtFull(db, p) then full = full + 1 end end
    end
    return have, all, full, places
end
-- A member's own mark: they stood in a group that raised a boss of a full dungeon.
function ns.courtMine(db, p, me)
    if not ns.courtFull(db, p) then return false end
    for _, x in pairs(ns.court(db)[p.name]) do if among(x.who, me) then return true end end
    return false
end

-- First kills: the raid bosses of the court, oldest first.
function ns.firstKills(db)
    local out = {}
    for _, p in ipairs(ns.courtPlaces()) do
        if p.raid then for boss, x in pairs(ns.court(db)[p.name] or {}) do out[#out+1] = {place = p.name, boss = boss, kill = x} end end
    end
    table.sort(out, function(a, b) if a.kill.at ~= b.kill.at then return a.kill.at < b.kill.at end return a.boss < b.boss end)
    return out
end
local function firstKill(db, r)
    local p = type(r.place) == "string" and type(r.boss) == "string" and ns.court(db)[r.place]
    return p and p[r.boss] or nil
end
ns.addPveRecord("udl.first-line", {feature = "risencourt", keep = 365 * 86400, heard = "ntFirstHeard", id = function(r) return r.place .. "|" .. r.boss end, take = function(db, r, ctx)
    local x = firstKill(db, r)
    if not x then return nil, "no such first kill" end
    if not among(x.who, ctx.who) then return nil, "only those who were there write a line" end
    if type(r.text) ~= "string" or #r.text > ns.FIRST_CHARS then return nil, "invalid line" end
    x.lines, x.cut = x.lines or {}, x.cut or {}
    local old = x.lines[low(ctx.who)]
    if old and old.at >= r.at or (x.cut[low(ctx.who)] or 0) >= r.at then return r.boss, "known" end
    x.lines[low(ctx.who)] = {by = ctx.who, text = clean(r.text, ns.FIRST_CHARS), at = r.at}
    return r.boss, "new"
end})
ns.addPveRecord("udl.first-cut", {feature = "risencourt", council = true, keep = 365 * 86400, heard = "ntFirstHeard", id = function(r) return r.place .. "|" .. r.boss .. "|" .. low(r.name) end, take = function(db, r)
    local x = firstKill(db, r)
    if not (x and type(r.name) == "string") then return nil, "no such first kill" end
    x.lines, x.cut = x.lines or {}, x.cut or {}
    if (x.cut[low(r.name)] or 0) >= r.at then return r.boss, "known" end
    x.cut[low(r.name)] = r.at
    local l = x.lines[low(r.name)]
    if l and l.at <= r.at then x.lines[low(r.name)] = nil end
    return r.boss, "new"
end})
function ns.firstLines(x)
    local out = {}
    for _, l in pairs(x.lines or {}) do if l.text ~= "" then out[#out+1] = l end end
    table.sort(out, function(a, b) if a.at ~= b.at then return a.at < b.at end return a.by < b.by end)
    return out
end

ns.PRACTICE_RACE = {"posted", "go", "inside", "results", "over"}
ns.PRACTICE_CONTEST = {"posted", "start", "loot", "rivals", "over"}
ns.PRACTICE_BINGO = {"card", "deed", "line"}
ns.PRACTICE_CARDS = {"hand", "same", "break"}
ns.PRACTICE_COURT = {"raised", "full", "raid", "lines"}

ns.addFeature({key = "racenight", name = "Race night", line = "Groups start one dungeon at the same moment. Results come after they leave", group = "PvE", head = "Events and lore"})
ns.addFeature({key = "bingo", name = "Guild bingo", line = "One card for the guild each week, on the Leaderboard. A line pays Souls", group = "PvE", head = "Events and lore", guild = true})
ns.addFeature({key = "contest", name = "Guild contest", line = "One hour from the Calendar: most fish, most ore, or most of one item", group = "PvE", head = "Events and lore", guild = true})
ns.addFeature({key = "risencourt", name = "The Risen Court", line = "Bosses raised for Myrkul and the First kill page, in the Saga Book", group = "PvE", head = "Events and lore"})
ns.addAlert({key = "racenight", name = "Race night: the start, and the result", feature = "racenight", group = "PvE", sound = "horn", cooldown = 0})
ns.addAlert({key = "bingo", name = "Guild bingo: a line is finished", feature = "bingo", group = "PvE", sound = "legendary", cooldown = 0})
ns.addAlert({key = "contest", name = "Guild contest: the start, and the result", feature = "contest", group = "PvE", sound = "horn", cooldown = 0})
ns.addAlert({key = "risencourt", name = "A boss is raised, a dungeon is full, or a raid boss falls for the first time", feature = "risencourt", group = "PvE", sound = "legendary", cooldown = 0})
