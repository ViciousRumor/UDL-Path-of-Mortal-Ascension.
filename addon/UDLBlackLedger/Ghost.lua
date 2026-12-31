local _, ns = ...

-- 0.99.0: Ghost run and Battle replay.
-- Ghost run: the guild's best time to each boss in each dungeon, counted from the start of the run. The Current
-- run tracker shows ahead or behind at each boss. Times are shared after you leave the dungeon. No reward.
-- Battle replay: an open world fight is two or more guild kills or deaths in one zone, close together. The addon
-- keeps where each sharing member was and each kill and death, in order, for the last 20 fights, and plays one
-- back on the world map. Each addon records what it heard itself. Nothing new is sent to the guild.

local function short(name) return ns.shortName and ns.shortName(name) or tostring(name or "") end
function ns.clock(s)
    s = math.max(0, math.floor((tonumber(s) or 0) + 0.5))
    return ("%d:%02d"):format(math.floor(s / 60), s % 60)
end

-- Ghost run --------------------------------------------------------------------------------------------
ns.GHOST_MIN = 20               -- seconds: a boss down sooner than this after the start is not a time
ns.GHOST_MAX = 6 * 3600
ns.GHOST_BOSSES = 30
ns.GHOST_PLACES = 60
ns.GHOST_ODD = 30               -- names one member may hold in a place that are not on its boss list

function ns.ghosts(db)
    db.ghost = type(db.ghost) == "table" and db.ghost or {}
    db.ghostMine = type(db.ghostMine) == "table" and db.ghostMine or {}
    return db.ghost
end
-- The times of a run in progress: {{name, s}}, s in seconds from the start.
function ns.runSplits(a)
    local out = {}
    for _, b in ipairs(a and a.bosses or {}) do
        local s = math.floor((tonumber(b.at) or 0) - (tonumber(a.start) or 0))
        if s >= ns.GHOST_MIN and s <= ns.GHOST_MAX and #out < ns.GHOST_BOSSES then out[#out+1] = {tostring(b.name):sub(1, 60), s} end
    end
    return out
end
function ns.buildGhost(me, place, splits, now)
    local names, secs = {}, {}
    for _, sp in ipairs(splits) do names[#names+1] = ns.quote(sp[1]); secs[#secs+1] = tostring(math.floor(sp[2])) end
    return '{"schema":"udl.ghost","version":1,"by":' .. ns.quote(me) .. ',"place":' .. ns.quote(place) .. ',"bosses":[' .. table.concat(names, ",")
        .. '],"secs":[' .. table.concat(secs, ",") .. '],"at":' .. math.floor(tonumber(now) or 0) .. "}"
end
-- Decide 361. One split per member and boss waits for another member's matching clock.
function ns.waitingGhosts(db, place)
    local out = {}
    for _, list in pairs(db.waitingGhosts or {}) do
        for _, row in pairs(list) do if not place or row.place == place then out[#out+1] = row end end
    end
    table.sort(out, function(a, b) if a.at ~= b.at then return a.at > b.at end return a.key < b.key end)
    return out
end

-- Keeps the best time to each boss. Returns "ghost" and {place, by, new = bests set by this record}.
function ns.receiveGhost(db, record, sender, roster, now)
    if not roster[sender] then return nil, "not a guild member" end
    if not ns.sameName(record.by, sender) then return nil, "a member reports only their own runs" end
    if type(record.place) ~= "string" or record.place == "" or #record.place > 60 or type(record.bosses) ~= "table" or type(record.secs) ~= "table"
        or #record.bosses ~= #record.secs or #record.bosses == 0 or #record.bosses > ns.GHOST_BOSSES then return nil, "invalid times" end
    for i, name in ipairs(record.bosses) do   -- 0.228.0: checked before any place is dropped or made
        local s = tonumber(record.secs[i])
        if type(name) ~= "string" or name == "" or #name > 60 or not s or s ~= math.floor(s) or s < ns.GHOST_MIN or s > ns.GHOST_MAX then return nil, "invalid times" end
    end
    local g = ns.ghosts(db)
    local who, at = short(sender), math.min(now + 600, tonumber(record.at) or now)
    local waiting = type(db.waitingGhosts) == "table" and db.waitingGhosts or {}
    db.waitingGhosts = waiting
    local mine, agreed, count = waiting[who:lower()] or {}, {}, 0
    waiting[who:lower()] = mine
    for i, name in ipairs(record.bosses) do
        local key = record.place .. "\n" .. name
        local s = tonumber(record.secs[i])
        local best = g[record.place] and g[record.place][name]
        local cleared = ns.ghostCleared(db)[key .. "\n" .. who:lower()]
        if (not best or s < best.s) and not (cleared and s <= cleared.s) then
            -- Entry clocks differ. Keep the fastest supported pair, using its slower clock.
            local incoming = {key = key, name = name, place = record.place, by = who, at = at, s = s}
            local winner
            for member, list in pairs(waiting) do
                local r = list[key]
                if member ~= who:lower() and r and math.abs(r.s - s) <= 120 and math.abs(r.at - at) <= 1800 then
                    local slower = r.s >= s and r or incoming
                    if (not best or slower.s < best.s) and (not winner or slower.s < winner.s
                        or slower.s == winner.s and slower.by < winner.by) then winner = slower end
                end
            end
            if not mine[key] or at >= mine[key].at then mine[key] = incoming end
            if winner then
                agreed[i], count = winner, count + 1
                -- A faster split can still pair with a third report arriving later.
                for _, list in pairs(waiting) do if list[key] and list[key].s >= winner.s then list[key] = nil end end
            end
        end
    end
    local pending = {}
    for key, row in pairs(mine) do
        pending[#pending+1] = {key = key, at = row.at, drop = function() mine[key] = nil end}
    end
    ns.newestStay(pending, ns.GHOST_BOSSES * 8)
    if count == 0 then return "ghost", {place = record.place, by = who, new = 0} end
    local n = 0
    for p, t in pairs(g) do if type(t) ~= "table" or next(t) == nil then g[p] = nil else n = n + 1 end end
    -- 0.228.0: a full list makes room for a dungeon the addon knows by dropping a place it does not know.
    if not g[record.place] and n >= ns.GHOST_PLACES then
        local known = ns.DUNGEON_BOSSES and ns.DUNGEON_BOSSES[ns.placeKey and ns.placeKey(record.place) or record.place]
        local drop
        if known then for p in pairs(g) do if not (ns.DUNGEON_BOSSES[ns.placeKey and ns.placeKey(p) or p]) and (not drop or p < drop) then drop = p end end end
        if not drop then return nil, "too many places" end
        g[drop] = nil
    end
    local place = g[record.place] or {}
    g[record.place] = place
    local new, credited = 0, nil
    for i, name in ipairs(record.bosses) do
        local winner, old = agreed[i], place[name]
        if winner and (not old or winner.s < old.s) then
            new, credited = new + 1, winner.by
            place[name] = {s = winner.s, by = winner.by, at = winner.at}
        end
    end
    -- 0.253.0: made-up boss names fill a place only so far.
    local listed = {}
    local def = ns.DUNGEON_BOSSES and ns.DUNGEON_BOSSES[ns.placeKey and ns.placeKey(record.place) or record.place]
    for _, b in ipairs(def and def.bosses or {}) do listed[b] = true end
    local owners = {}
    for _, t in pairs(place) do if t.by then owners[t.by] = true end end
    for owner in pairs(owners) do
        local rows = {}
        for name, t in pairs(place) do
            if t.by == owner and not listed[name] then rows[#rows+1] = {at = tonumber(t.at) or 0, key = name, drop = function() place[name] = nil end} end
        end
        ns.newestStay(rows, ns.GHOST_ODD)
    end
    return "ghost", {place = record.place, by = credited or who, new = new}
end
-- Inner Council clears a bad time (0.102.0). The addon cannot check a reported time, so a wrong one stays the
-- guild's best until an officer clears it. The cleared time is remembered so its reporter cannot send it again.
ns.GHOST_CLEARED = 100
function ns.ghostCleared(db)
    db.ghostCleared = type(db.ghostCleared) == "table" and db.ghostCleared or {}
    -- 0.251.0: one for each member's time, so clearing a second one never brings the first back.
    if not db.ghostClearedBy then
        local old = {}
        for key, c in pairs(db.ghostCleared) do if type(c) == "table" and c.who then old[key .. "\n" .. tostring(c.who):lower()] = c end end
        db.ghostCleared, db.ghostClearedBy = old, true
    end
    return db.ghostCleared
end
-- best: the time to clear, as the board shows it: {s, by}.
function ns.buildGhostClear(me, place, boss, best, now)
    return '{"schema":"udl.ghostclear","version":1,"by":' .. ns.quote(me) .. ',"place":' .. ns.quote(place) .. ',"boss":' .. ns.quote(boss)
        .. ',"who":' .. ns.quote(best.by) .. ',"s":' .. math.floor(best.s) .. ',"at":' .. math.floor(tonumber(now) or 0) .. "}"
end
function ns.receiveGhostClear(db, record, sender, roster, now)
    local m = roster[sender]
    if not m then return nil, "not a guild member" end
    if m.rank ~= "Inner Council" then return nil, "only Inner Council clears a time" end
    if not ns.sameName(record.by, sender) then return nil, "a member speaks only for themselves" end
    local s, at = tonumber(record.s), tonumber(record.at)
    if type(record.place) ~= "string" or record.place == "" or #record.place > 60 or type(record.boss) ~= "string" or record.boss == "" or #record.boss > 60
        or type(record.who) ~= "string" or record.who == "" or #record.who > 40 or not s or s ~= math.floor(s) or not at then return nil, "invalid clear" end
    local cleared = ns.ghostCleared(db)
    local key = record.place .. "\n" .. record.boss .. "\n" .. short(record.who):lower()
    local c = cleared[key]
    if c and c.at >= at then return "ghost-old", c end
    local n, oldest = 0, nil
    for k, v in pairs(cleared) do n = n + 1; if not oldest or v.at < cleared[oldest].at then oldest = k end end
    if not c and n >= ns.GHOST_CLEARED and oldest then cleared[oldest] = nil end
    cleared[key] = {who = short(record.who), s = s, at = at, by = short(sender)}
    local mine = (db.waitingGhosts or {})[short(record.who):lower()]
    local id = record.place .. "\n" .. record.boss
    if mine and mine[id] and mine[id].s <= s then mine[id] = nil end
    local place = ns.ghosts(db)[record.place]
    local best = place and place[record.boss]
    local gone = false
    if best and best.by == short(record.who) and best.s <= s then place[record.boss] = nil; gone = true end
    return "ghost-clear", {place = record.place, boss = record.boss, who = short(record.who), by = short(sender), gone = gone}
end
-- One boss against the guild's best: "Baron Rivendare 24:10. 1:52 ahead of Morth."
function ns.ghostText(db, place, boss, s, me)
    local best = (ns.ghosts(db)[place] or {})[boss]
    local head = ("%s %s."):format(boss, ns.clock(s))
    if not best then return head .. " First guild time.", nil end
    local who = ns.sameName(best.by, me) and "your best" or best.by
    local diff = s - best.s
    if diff == 0 then return head .. " Level with " .. who .. ".", 0 end
    return ("%s %s %s %s."):format(head, ns.clock(math.abs(diff)), diff < 0 and "ahead of" or "behind", who), diff
end
-- The ghost's next boss: the best time not yet beaten in this run, soonest first.
function ns.ghostNext(db, a)
    local down, pick = {}, nil
    for _, b in ipairs(a and a.bosses or {}) do down[b.name] = true end
    for name, best in pairs(a and ns.ghosts(db)[a.place] or {}) do
        if not down[name] and (not pick or best.s < pick.s or (best.s == pick.s and name < pick.name)) then pick = {name = name, s = best.s, by = best.by} end
    end
    return pick
end
-- Lines for the Current run tracker.
function ns.ghostLines(db, a, now, me)
    local out = {}
    if not a then return out end
    local last = a.bosses[#a.bosses]
    if last then
        local s = math.floor(last.at - a.start)
        local text, diff = ns.ghostText(db, a.place, last.name, s, me)
        out[#out+1] = {"Ghost: " .. text, diff and (diff <= 0 and "gold" or "red") or nil}
    end
    local nxt = ns.ghostNext(db, a)
    if nxt then
        out[#out+1] = {("Ghost next: %s at %s. Clock %s."):format(nxt.name, ns.clock(nxt.s), ns.clock(now - a.start))}
    elseif not last then
        out[#out+1] = {"Ghost: no guild time here yet. Yours will be the first."}
    end
    return out
end
-- Your own latest times at each place, sent again when someone comes online.
function ns.keepMyGhost(db, me, place, splits, now)
    ns.ghosts(db)
    db.ghostMine[place] = {at = now, json = ns.buildGhost(me, place, splits, now)}
    local n, oldest = 0, nil
    for p, v in pairs(db.ghostMine) do n = n + 1; if not oldest or v.at < db.ghostMine[oldest].at then oldest = p end end
    if n > 8 and oldest then db.ghostMine[oldest] = nil end
    return db.ghostMine[place].json
end
function ns.myGhostRecords(db)
    ns.ghosts(db)
    local out = {}
    for _, v in pairs(db.ghostMine) do if type(v) == "table" and type(v.json) == "string" then out[#out+1] = v.json end end
    table.sort(out)
    return out
end
-- The guild's best times at one place, soonest first, for the Runs screen and /bl ghost.
function ns.ghostBoard(db, place)
    local out = {}
    for name, best in pairs(ns.ghosts(db)[place] or {}) do out[#out+1] = {name = name, s = best.s, by = best.by} end
    table.sort(out, function(x, y) if x.s ~= y.s then return x.s < y.s end return x.name < y.name end)
    return out
end

-- Battle replay ----------------------------------------------------------------------------------------
ns.REPLAY_KEEP = 20             -- fights kept
ns.REPLAY_GAP = 120             -- seconds without a kill or death end a fight
ns.REPLAY_MAX = 900             -- a fight is cut at this length
ns.REPLAY_STEP = 5              -- seconds between position samples
ns.REPLAY_LEAD = 60             -- seconds of movement kept from before the first blow
ns.REPLAY_SPEED = 10            -- fight seconds played each second
ns.REPLAY_TRACK = 200           -- samples kept for one member
ns.REPLAY_FLASH = 15            -- seconds a kill or death stays on the map

function ns.replays(db)
    db.replays = type(db.replays) == "table" and db.replays or {}
    return db.replays
end
function ns.replayState() return {live = {}, buffer = {}, done = {}} end
local function r4(v) return math.floor(v * 10000 + 0.5) / 10000 end
local function track(f, name, t, p)
    local tr = f.tracks[name]
    if not tr then tr = {}; f.tracks[name] = tr end
    if #tr < ns.REPLAY_TRACK and (not tr[#tr] or tr[#tr][1] < t) then tr[#tr+1] = {t, r4(p.x), r4(p.y)} end
end
-- A closed fight, with times counted from its first sample. nil when it had fewer than two kills or deaths.
function ns.replayClose(f)
    if #f.events < 2 then return nil end
    local t0, tEnd = f.start, f.last + 10
    for _, tr in pairs(f.tracks) do if tr[1] and tr[1][1] < t0 then t0 = tr[1][1] end end
    local rec = {id = f.zone .. "-" .. f.start, zone = f.zone, mapID = f.mapID, at = f.start, length = tEnd - t0, events = {}, tracks = {}, kills = 0, deaths = 0}
    table.sort(f.events, function(a, b) if a.t ~= b.t then return a.t < b.t end return a.key < b.key end)
    for _, e in ipairs(f.events) do
        rec.events[#rec.events+1] = {t = e.t - t0, kind = e.kind, by = e.by, enemy = e.enemy}
        if e.kind == "kill" then rec.kills = rec.kills + 1 else rec.deaths = rec.deaths + 1 end
    end
    for name, tr in pairs(f.tracks) do
        local out = {}
        for _, s in ipairs(tr) do if s[1] <= tEnd then out[#out+1] = {s[1] - t0, s[2], s[3]} end end
        if #out > 0 then rec.tracks[name] = out end
    end
    return rec
end
local function closeStale(st, now)
    for zone, f in pairs(st.live) do
        if now - f.last > ns.REPLAY_GAP or now - f.start > ns.REPLAY_MAX then
            st.live[zone] = nil
            local rec = ns.replayClose(f)
            if rec then st.done[#st.done+1] = rec end
        end
    end
end
-- A guild kill or death in the open world. ev: {kind, by, enemy, zone, at}.
function ns.replayNote(st, ev, now)
    if ev.kind ~= "kill" and ev.kind ~= "death" then return nil end
    local zone, at = tostring(ev.zone or ""), tonumber(ev.at) or now
    if zone == "" or at > now + 60 or at < now - ns.REPLAY_GAP then return nil end
    closeStale(st, now)
    local f = st.live[zone]
    if not f then f = {zone = zone, start = at, last = at, events = {}, tracks = {}, keys = {}}; st.live[zone] = f end
    local by, enemy = short(ev.by), short(ev.enemy)
    local key = by:lower() .. "|" .. ev.kind .. "|" .. enemy:lower() .. "|" .. tostring(ev.stamp or at)
    if f.keys[key] or #f.events >= 200 then return f end
    f.keys[key] = true
    f.events[#f.events+1] = {t = at, kind = ev.kind, by = by, enemy = enemy, key = key}
    f.start, f.last = math.min(f.start, at), math.max(f.last, at)
    return f
end
-- Every few seconds: where each sharing member is. positions: [name] = {mapID, x, y}.
function ns.replaySample(st, positions, now)
    local snap = {}
    for name, p in pairs(positions or {}) do if p.mapID and p.x and p.y then snap[short(name)] = {mapID = p.mapID, x = p.x, y = p.y} end end
    st.buffer[#st.buffer+1] = {t = now, pos = snap}
    while st.buffer[1] and st.buffer[1].t < now - ns.REPLAY_LEAD do table.remove(st.buffer, 1) end
    for _, f in pairs(st.live) do
        if not f.mapID then
            -- The fight's map is the map of the first member in it whose place is known.
            for _, e in ipairs(f.events) do if not f.mapID and snap[e.by] then f.mapID = snap[e.by].mapID end end
            if f.mapID then
                for _, b in ipairs(st.buffer) do
                    if b.t < now then for name, p in pairs(b.pos) do if p.mapID == f.mapID then track(f, name, b.t, p) end end end
                end
            end
        end
        if f.mapID then for name, p in pairs(snap) do if p.mapID == f.mapID then track(f, name, now, p) end end end
    end
    closeStale(st, now)
end
function ns.replayKeep(db, rec)
    local list = ns.replays(db)
    for _, r in ipairs(list) do if r.id == rec.id then return false end end
    table.insert(list, 1, rec)
    while #list > ns.REPLAY_KEEP do table.remove(list) end
    return true
end
function ns.replayEventText(e)
    return e.kind == "kill" and ("%s killed %s"):format(e.by, e.enemy) or ("%s died to %s"):format(e.by, e.enemy)
end
function ns.replayTitle(rec, i, n)
    return ("Battle replay %d of %d: %s, %d kill%s, %d death%s, %s"):format(i, n, rec.zone, rec.kills, rec.kills == 1 and "" or "s",
        rec.deaths, rec.deaths == 1 and "" or "s", ns.clock(rec.length))
end
-- Where a member was at time t: between two samples, part of the way along.
function ns.replaySpot(tr, t)
    local before, after
    for _, s in ipairs(tr or {}) do
        if s[1] <= t then before = s elseif not after then after = s end
    end
    if not before then return nil end
    if not after or after[1] - before[1] > ns.REPLAY_STEP * 4 then return before[2], before[3] end
    local k = (t - before[1]) / (after[1] - before[1])
    return before[2] + (after[2] - before[2]) * k, before[3] + (after[3] - before[3]) * k
end
-- The map at time t: a dot for each member, a flash for each kill and death just past. Also the latest event.
function ns.replayAt(rec, t)
    local marks, latest = {}, nil
    local names = {}
    for name in pairs(rec.tracks or {}) do names[#names+1] = name end
    table.sort(names)
    for _, name in ipairs(names) do
        local x, y = ns.replaySpot(rec.tracks[name], t)
        if x then marks[#marks+1] = {mapID = rec.mapID, x = x, y = y, color = {0.75, 0.9, 1}, label = name} end
    end
    for _, e in ipairs(rec.events or {}) do
        if e.t <= t then
            latest = e
            if t - e.t <= ns.REPLAY_FLASH then
                local x, y = ns.replaySpot(rec.tracks and rec.tracks[e.by], e.t)
                if x then
                    marks[#marks+1] = {mapID = rec.mapID, x = x, y = y, color = e.kind == "kill" and ns.hueRgb("good", {0.2, 1, 0.3}) or ns.hueRgb("bad", {0.9, 0.1, 0.1}),
                        tag = e.kind == "kill" and "Kill" or "Death", tagAlways = true, label = ns.replayEventText(e)}
                end
            end
        end
    end
    return marks, latest
end
-- The fight as lines, in order: the fallback when no map can show it, and the list on the Guild Map screen.
function ns.replayLines(rec, t)
    local out = {}
    for _, e in ipairs(rec.events or {}) do
        out[#out+1] = ("%s%s  %s"):format(t and e.t <= t and "> " or "  ", ns.clock(e.t), ns.replayEventText(e))
    end
    local names = {}
    for name in pairs(rec.tracks or {}) do names[#names+1] = name end
    table.sort(names)
    out[#out+1] = #names > 0 and ("On the map: " .. table.concat(names, ", ") .. ".") or "No member's place was shared in this fight, so only the kills and deaths are kept."
    return out
end
