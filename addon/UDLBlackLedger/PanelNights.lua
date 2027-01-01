local addonName, ns = ...
setfenv(1, ns.panelEnv)

-- The Black Ledger panel: events and lore (0.190.0, Nights.lua). Function definitions only. See PanelStart.lua.

function G.ntOn(key) return db and db.ui and me and G.featureOn(key) or false end
-- 0.252.0: does this event work for you? Its switch is on, or it stays on the Calendar until it is over.
function G.evStays(key, e)
    if not (db and db.ui and me) then return false end
    return G.featureOn(key) or ns.evKept(db, db.ui, key, e, me) and not ns.evOver(db, key, e, G.realmNow())
end
-- The same, over or not: a result still goes out to those who were away.
function G.evKept(key, e) return db and db.ui and me and (G.featureOn(key) or ns.EV_STAY[key] and ns.evKept(db, db.ui, key, e, me)) or false end
-- Is there anything to do for this switch? With it off, the Calendar is read only when something changed, or after five seconds.
function G.evAny(key)
    if G.ntOn(key) then return true end
    if not (db and db.ui and me) then return false end
    G.evSeen = G.evSeen or {}
    local c, now = G.evSeen[key], time()
    if not c then c = {}; G.evSeen[key] = c end
    if c.db == db and c.me == me and c.turn == ns.evTurn and now >= c.at and now - c.at < 5 then return c.any end
    c.db, c.me, c.turn, c.at, c.any = db, me, ns.evTurn, now, false
    for _, e in pairs(db.events or {}) do if ns.evKey(e) == key and G.evStays(key, e) then c.any = true break end end
    if not c.any and key ~= "headturn" then
        for id, b in pairs(ns.pvePart(db, ns.EV_STAY[key])) do if b.stays and not b.told and not (db.events and db.events[id]) then c.any = true break end end
    end
    return c.any
end
-- The book of a race or a contest that still waits for its result: is it told to you? An event may leave the Calendar before that.
function G.evBook(key, id, b)
    local e = db.events and db.events[id]
    if e and e.cancelled then ns.nightOff(db, e) end
    if b.off then return false end   -- 0.252.0: cancelled, so nobody wins
    if G.ntOn(key) then return true end
    if e then b.stays = G.evStays(key, e) or nil end
    return b.stays == true
end
function G.ntHeld() return G.instanceKind() ~= nil or not (courier and (G.practice or G.guildOK())) end
-- A record that waits until guild messages pass: outside, a few seconds apart for each member. It survives a reload.
function G.ntPost(key, schema, fields)
    ns.pvePart(db, "nightout")[key] = {schema = schema, fields = fields, at = G.serverNow(), due = time() + (G.practice and 0 or 3 + (#ns.shortName(me) * 7) % 15)}
end
function G.ntRisenCovered(a, b)
    if type(a) ~= "table" or type(b) ~= "table" or a.place ~= b.place then return false end
    if math.abs((tonumber(a.start) or 0) - (tonumber(b.start) or 0)) >= 900 then return false end
    local set = {}
    for _, n in ipairs(b.who or {}) do set[ns.lowName(n)] = true end
    local mine = a.who or {}
    local shared = false
    for _, n in ipairs(mine) do if set[ns.lowName(n)] then shared = true; break end end
    if not shared and #mine > 0 then return false end
    local bk = {}
    for _, k in ipairs(b.kills or {}) do bk[ns.plainName(k.n or k.boss)] = true end
    for _, k in ipairs(a.kills or {}) do if not bk[ns.plainName(k.n or k.boss)] then return false end end
    return true
end
function G.ntFlush()
    if G.ntHeld() then return end
    local out = ns.pvePart(db, "nightout")
    for key, x in pairs(out) do
        if time() >= x.due or x.due > time() + 60 then
            out[key] = nil
            local def = ns.PVE_RECORDS[x.schema]
            if def and (G.ntOn(def.feature) or G.evKept(def.feature, (db.events or {})[x.fields.event])) and G.serverNow() - x.at < 7 * 86400 then
                local covered = false
                if x.schema == "udl.risen" and G.ntGot and G.ntGot[x.fields.place] then
                    for _, g in ipairs(G.ntGot[x.fields.place]) do if G.ntRisenCovered(x.fields, g) then covered = true; break end end
                end
                if covered then
                    -- Another member of the group told it already: keep it for those who come online later.
                    x.fields.schema, x.fields.version, x.fields.by, x.fields.at = x.schema, 1, me, G.serverNow()
                    ns.pveKeep(db, ns.toJson(x.fields), x.fields, x.fields.at)
                else pcall(G.pvePost, x.schema, x.fields) end
            end
        end
    end
end
function G.ntEventSort(a, b)
    if a.from ~= b.from then return a.from < b.from end
    return a.id < b.id
end
-- The events of a kind that work for you. kept: also those that are over.
function G.ntEvents(kind, kept)
    local out, key = {}, kind == ns.RACE_KIND and "racenight" or "contest"
    local on, works = G.ntOn(key), kept and G.evKept or G.evStays
    for _, e in pairs(db.events or {}) do if e.kind == kind and not e.cancelled and e.from and e.to and (on or works(key, e)) then out[#out+1] = e end end
    if #out > 1 then table.sort(out, G.ntEventSort) end
    return out
end
function G.ntComing(e) return ns.huntSigned(db, e.id, me) == "Coming" end
-- 0.252.0: may the winner be told here? In practice at once, else when nothing is missing. Second: is it sure.
function G.ntReady(b, now)
    if G.practice then return now >= b.to + ns.NIGHT_SETTLE, true end
    local old = ns.nightOld(b, now, ns.pvePart(db, "nightfirst").at)
    if not G.ntOutAt then return false end
    return ns.nightReady(b, me, now, G.ntOutAt, old, db)
end
function G.ntOffRows(e) return G.serverNow() >= e.from and {{text = "Cancelled. No winner", color = {.847, .773, .655}}} or {} end
function G.ntToldAt(e) return ns.shiftWhen(e.ends, ns.NIGHT_SETTLE / 60):sub(12, 16) end
-- After the end, until the winner is told: when that is.
function G.ntToldRow(e, b, out)
    local now = G.serverNow()
    if now <= e.to or b and b.told then return end
    out[#out+1] = {text = now < e.to + ns.NIGHT_SETTLE and ("The winner is told at %s"):format(G.ntToldAt(e)) or "Waiting for every result. The winner is told then", color = {.847, .773, .655}}
end
-- Just before that, one who signed up says whose results it holds, so who was away knows what is missing. One who came out of an
-- instance or online later says it once it has listened long enough, for the time that everyone was away.
function G.ntSayNow(b, now)
    if G.practice or not G.ntOutAt or G.ntHeld() or now > b.to + ns.NIGHT_WAIT then return false end
    return now >= math.max(b.to + ns.NIGHT_SETTLE - ns.NIGHT_LAST + 15, G.ntOutAt > b.to and G.ntOutAt + ns.NIGHT_HEAR or 0) + (#ns.shortName(me) * 7) % 20
end
-- One who knows that it was cancelled says that instead, for those who have not heard it.
function G.ntSayOff(b, schema, now)
    if not b.off or b.saidOff or b.told or not (b.coming or {})[ns.lowName(me)] or not G.ntSayNow(b, now) then return end
    b.saidOff = true
    pcall(G.pvePost, schema, {event = b.id, off = 1, since = G.ntOutAt})
end
function G.ntSayHeld(e, b, schema, now)
    if b.saidHeld or not G.ntComing(e) or not G.ntSayNow(b, now) then return end
    b = (schema == "udl.race-held" and ns.raceBook or ns.contestBook)(db, e)
    b.saidHeld = true
    local who, v = ns.nightHeld(b)
    if #who > 0 then pcall(G.pvePost, schema, {event = e.id, who = who, v = v, since = G.ntOutAt}) end
end
function G.ntMinutes(secs) local m = math.max(1, math.ceil(secs / 60)); return m < 60 and m .. " min" or ("%d h %02d min"):format(math.floor(m / 60), m % 60) end
function G.ntClock(e, to) return (to and e.ends or e.startsAt):sub(12, 16) end
-- Souls for one thing, within its weekly limit. What to say of them.
function G.ntPay(def, id)
    local want = ns.pvePay(db, def, G.serverNow(), id)
    if want <= 0 then return "" end
    local label = def.key == "race" and "Race night" or def.key == "contest" and "Guild contest" or "Guild night"
    local got, wait = G.soulsPay("night|" .. tostring(def.key) .. "|" .. tostring(id or ""), want, label, "all")
    local said = G.soulsSaid(got)
    return (said ~= "" and said .. " for you" or "") .. wait
end

-- The form: Race night and Guild contest beside the Guild hunt. ----------------------------------------------------------------
function G.ntKind() return ns.EVENT_KINDS[G.kind] end
function G.ntKindOff(kind) return kind == ns.RACE_KIND and not G.ntOn("racenight") or kind == ns.CONTEST_KIND and not G.ntOn("contest") end
function G.ntDungeon(place)
    for _, p in ipairs(ns.EVENT_PLACES.Dungeon) do if p.name == place then return true end end
    return false
end
function G.ntFormKind()
    local box, kind = UDLBlackLedgerEventPlace, G.ntKind()
    if kind == ns.CONTEST_KIND then box:SetText(ns.HUNT_ANY)
    elseif kind == ns.RACE_KIND and not G.ntDungeon(box:GetText()) then box:SetText("")
    else return end
    G.placePick:SetText(box:GetText() ~= "" and box:GetText() or G.PLACE_PROMPT)
    refresh()
end
function G.ntLasts() return G.ntKind() == ns.CONTEST_KIND and ns.CONTEST_MINUTES or ns.RACE_LONG[G.ntLong or 3] end
function G.ntCountNow() return G.ntCount or "fish" end
function G.ntCounts()
    return {{"fish", "Fish"}, {"ore", "Ore"}, {"item", "One item"}}
end
function G.ntCountBox()
    return G.pveBox({key = "contestwhat", title = "What counts?", line = "Only what is looted in the hour counts, by members who signed up", rows = function()
        local pick, now, _, name = {}, ns.contestWhat(G.ntCountNow()), nil, nil
        for _, c in ipairs(G.ntCounts()) do
            if c[1] ~= "item" then pick[#pick+1] = {"Most " .. c[2]:lower(), function() G.ntCount = c[1]; return "Counts: most " .. c[2]:lower() end, true, now == c[1]} end
        end
        _, name = ns.contestWhat(G.ntCountNow())
        return {{buttons = pick}, {input = "ContestItem", hint = "One item:", value = name or "", ok = "Use item", closes = true, tip = "Type its name, or shift-click the item.", fn = function()
            local count = assert(ns.contestItem(G.boxText("ContestItem")), "Type the item's name, or shift-click it")
            G.ntCount = count
            return "Counts: " .. ns.contestName(count)
        end}}
    end})
end
function G.ntFormDraw()
    local kind = G.ntKind()
    if kind == ns.RACE_KIND then
        local ends = G.huntFormWhen()
        ends = ns.validWhen(ends) and ns.shiftWhen(ends, G.ntLasts())
        views.postevent.size:SetText(ends and ("Ends %s, %s"):format(G.timeLabel(ends:sub(12, 16)), ns.huntLasts(G.ntLasts())) or "Lasts " .. ns.huntLasts(G.ntLasts()))
        G.postHelp:SetText("Every group enters the same dungeon at the start. Each result comes after its group leaves.\nDay and time are realm time. Title is optional.")
    elseif kind == ns.CONTEST_KIND then
        views.postevent.size:SetText("Counts: " .. safeText(ns.contestName(G.ntCountNow())):sub(1, 16))
        G.postHelp:SetText("One hour. Only what is looted in that hour counts, by members who sign up.\nDay and time are realm time. Title is optional.")
    end
end
function G.ntFields(when)
    local kind = G.ntKind()
    if kind ~= ns.RACE_KIND and kind ~= ns.CONTEST_KIND then return nil end
    assert(not G.ntKindOff(kind), G.pveOffLine(kind == ns.RACE_KIND and "racenight" or "contest"))
    assert(ns.validWhen(when), "Choose the day and the time")
    if kind == ns.RACE_KIND then assert(G.ntDungeon(UDLBlackLedgerEventPlace:GetText()), "Choose the race's dungeon from the Where list") end
    local from = G.battleStart(when)
    return {ends = ns.shiftWhen(when, G.ntLasts()), from = from, to = from + G.ntLasts() * 60, count = kind == ns.CONTEST_KIND and G.ntCountNow() or nil}
end
function G.ntWhen(e) return (e.kind == ns.RACE_KIND or e.kind == ns.CONTEST_KIND) and e.ends and " to " .. e.ends:sub(12, 16) or nil end

-- Race night. ------------------------------------------------------------------------------------------------------------------------
function G.ntRace(e) return ns.pvePart(db, "races")[e.id] end
function G.ntRaceRows(e)
    if not (e.kind == ns.RACE_KIND and e.from and G.evStays("racenight", e)) then return {} end
    if e.cancelled and not (G.ntRace(e) or {}).won then return G.ntOffRows(e) end
    local out, now, teams = {}, G.serverNow(), ns.raceTeams(G.ntRace(e))
    if now < e.from then return {{text = ("Every group enters at %s, and the clock starts then"):format(G.ntClock(e)), color = {.847, .773, .655}}} end
    if #teams == 0 then out[1] = {text = now <= e.to and "The race is on. Results come as groups leave" or "No group sent a result" .. ((G.ntRace(e) or {}).told and "" or " yet")} end
    local first, even = ns.raceFirst(teams)   -- groups that are even stand in one row
    if first then out[#out+1] = {text = "1. " .. safeText(ns.raceLine(first)), color = {.847, .773, .655}} end
    for i = even + 1, math.min(#teams, 8) do out[#out+1] = {text = ("%d. %s"):format(i, safeText(ns.raceLine(teams[i])))} end
    if #teams == 1 and (G.ntRace(e) or {}).told then out[#out+1] = {text = "One group came back. A win needs two groups"} end
    G.ntToldRow(e, G.ntRace(e), out)
    return out
end
-- Your own run, once you have left. a: the run as it stood at the door, with a time for each boss.
function G.ntRaceRun(a, who, off)
    if not (db and db.ui and me) then return end
    off = a.clock == "server" and 0 or (off or 0)
    for _, e in ipairs(G.ntEvents(ns.RACE_KIND, true)) do
        if G.ntComing(e) and a.start + off < e.to and G.serverNow() > e.from then
            local r, why = ns.raceResult(e, a.place, a.bosses, off)
            if r and ns.nightLate(e, G.serverNow()) then
                if G.evStays("racenight", e) then G.alert("racenight", ("Your race: %s in %s. The results are closed, so it does not count"):format(r.clear and "cleared" or ns.plural(r.n, "boss", "bosses"), ns.raceTime(r.secs)), {subject = e.id .. a.start, stays = true}) end
            elseif r then
                local old = (G.ntRace(e) or {list = {}}).list[ns.lowName(me)]
                if not old or r.clear and not old.clear or r.clear and old.clear and r.secs < old.secs or not r.clear and not old.clear and (r.n > old.n or r.n == old.n and r.secs < old.secs) then
                    G.ntPost("race" .. e.id, "udl.race-run", {event = e.id, secs = r.secs, n = r.n, clear = r.clear and 1 or 0, who = who})
                    if G.evStays("racenight", e) then G.alert("racenight", ("Your race: %s in %s. The winner is told at %s"):format(r.clear and "cleared" or ns.plural(r.n, "boss", "bosses"), ns.raceTime(r.secs), G.ntToldAt(e)), {subject = e.id .. a.start, stays = true}) end
                end
            elseif why:find("before the start", 1, true) and G.evStays("racenight", e) then G.alert("racenight", why, {subject = e.id .. a.start, stays = true}) end
        end
    end
end
function G.ntRaceHeard() G.groupDraw() end
function G.ntRaceTick(now)
    for _, e in ipairs(G.ntEvents(ns.RACE_KIND)) do
        local left = e.from - now
        if G.ntComing(e) then
            if left <= 60 and left > 5 then G.ntOnce("racenight", e.id .. "soon", ("Race in 1 minute: %s. Stand at the door"):format(safeText(e.place)))
            elseif left <= 0 and left > -60 then G.ntOnce("racenight", e.id .. "go", ("Go! The race in %s has begun"):format(safeText(e.place))) end
        end
        if left <= 0 then
            local b = G.ntRace(e)
            if not b or b.from ~= e.from or b.to ~= e.to then b = ns.raceBook(db, e) end
            G.ntSayHeld(e, b, "udl.race-held", now)
        end
    end
    for id, b in pairs(ns.pvePart(db, "races")) do
        G.ntSayOff(b, "udl.race-held", now)
        local ready, sure = false, false
        if ns.nightOpen(b) and G.evBook("racenight", id, b) then ready, sure = G.ntReady(b, now) end
        if ready then
            local teams = ns.raceTeams(b)
            local first = ns.raceFirst(teams)
            ns.nightTold(b, sure and #teams >= 2)
            ns.evTurn = ns.evTurn + 1
            if b.won then
                local paid = ns.nightAmong(first.who, me) and G.ntPay(ns.RACE_PAY, id) or ""
                if now < b.to + ns.NIGHT_WAIT + 86400 then G.alert("racenight", ("%s goes to %s%s"):format(safeText(b.title), safeText(ns.raceLine(first)), paid), {subject = id .. "won", stays = true}) end
            end
        end
    end
end
-- An alert that comes once, also after a reload.
function G.ntOnce(key, id, text)
    local told = ns.pvePart(db, "nighttold")
    if told[id] then return end
    for k, at in pairs(told) do if time() - at > 7 * 86400 then told[k] = nil end end
    told[id] = time()
    G.alert(key, text, {subject = id, stays = true})
end

-- Guild contest. ------------------------------------------------------------------------------------------------------------------------
function G.ntFished()
    if G.practice then return true end
    if G.ntFishLoot == false then return false end
    return G.ntFishAt ~= nil and time() - G.ntFishAt <= 35
end
function G.ntLootOpen()
    if IsFishingLoot then
        local ok, fish = pcall(IsFishingLoot)
        G.ntFishLoot = ok and fish == true or false
        if not G.ntFishLoot then G.ntFishAt = nil end
    end
end
-- Your own cast: a fishing line stays out for half a minute at most. Any other cast ends it.
function G.ntCast(unit, a, b)
    if not G.readable(unit) or unit ~= "player" then return end
    local rb, ra = G.readableOr(b), G.readableOr(a)
    local id = (rb ~= nil and tonumber(rb)) or (ra ~= nil and tonumber(ra)) or nil
    if not id then G.ntFishAt = nil; return end
    local ok, name = pcall(C_Spell and C_Spell.GetSpellName or GetSpellInfo or error, id)
    G.ntFishAt = ok and G.readable(name) and name == "Fishing" and time() or nil
    if G.ntFishAt then G.ntFishLoot = nil end
end
function G.ntLoot(text)
    if not (G.evAny("contest") and type(text) == "string" and G.readable(text)) then return end
    if G.selfLoot(text) ~= "looted" then return end
    local now = G.serverNow()
    for _, e in ipairs(G.ntEvents(ns.CONTEST_KIND)) do
        if now >= e.from and now <= e.to and G.ntComing(e) then
            local n = ns.contestHit(e.count, text, G.ntFished())
            if n > 0 then ns.contestAdd(db, e, me, n, now); G.groupDraw() end
        end
    end
end
function G.ntContest(e) return ns.pvePart(db, "contests")[e.id] end
function G.ntContestRows(e)
    if not (e.kind == ns.CONTEST_KIND and e.from and G.evStays("contest", e)) then return {} end
    if e.cancelled and not (G.ntContest(e) or {}).won then return G.ntOffRows(e) end
    local out, now, board = {{text = ("Counts: %s, looted from %s to %s"):format(safeText(ns.contestName(e.count)), G.ntClock(e), G.ntClock(e, true)), color = {.847, .773, .655}}}, G.serverNow(), ns.contestBoard(G.ntContest(e))
    if now < e.from then return out end
    if #board == 0 then out[2] = {text = "Nothing counted yet"} end
    for i, x in ipairs(board) do if i <= 8 then out[#out+1] = {text = ("%d. %s, %d"):format(i, safeText(x.by), x.n)} end end
    if #board == 1 and (G.ntContest(e) or {}).told then out[#out+1] = {text = "One member took part. A win needs two"} end
    G.ntToldRow(e, G.ntContest(e), out)
    return out
end
function G.ntContestHeard() G.groupDraw() end
function G.ntContestTick(now)
    for _, e in ipairs(G.ntEvents(ns.CONTEST_KIND)) do
        if now >= e.from then
            local b = G.ntContest(e)
            if not b or b.from ~= e.from or b.to ~= e.to then b = ns.contestBook(db, e) end
            if now < e.from + 60 and G.ntComing(e) then G.ntOnce("contest", e.id .. "go", ("The contest has begun: %s until %s"):format(safeText(ns.contestName(e.count)), G.ntClock(e, true))) end
            -- Your count goes out once a minute while it grows, and once more at the end.
            local over = now > e.to + (#ns.shortName(me) * 5) % 30
            if ns.nightLate(e, now) then ns.contestClose(b, me)
            elseif (b.mine or 0) > (b.sent or 0) and now - (b.sentAt or 0) >= (over and 5 or 60) and not G.ntHeld() then
                b.sentAt = now
                if pcall(G.pvePost, "udl.contest", {event = e.id, n = b.mine}) then b.sent = b.mine end
            end
            G.ntSayHeld(e, b, "udl.contest-held", now)
        end
    end
    for id, b in pairs(ns.pvePart(db, "contests")) do
        G.ntSayOff(b, "udl.contest-held", now)
        local ready, sure = false, false
        if ns.nightOpen(b) and G.evBook("contest", id, b) then ready, sure = G.ntReady(b, now) end
        if ready then
            ns.contestClose(b, me)
            local board, first = ns.contestBoard(b), ns.contestFirst(b)
            ns.nightTold(b, sure and #board >= 2)
            ns.evTurn = ns.evTurn + 1
            if b.won then
                local paid = ns.nightAmong(first, me) and G.ntPay(ns.CONTEST_PAY, id) or ""
                if now < b.to + ns.NIGHT_WAIT + 86400 then G.alert("contest", ("%s: %s with %d%s"):format(safeText(b.title), safeText(table.concat(first, " and ")), board[1].n, paid), {subject = id .. "won", stays = true}) end
            end
        end
    end
end

-- The Current run tracker: a race and a contest. ------------------------------------------------------------------------
function G.ntTrackRows(add)
    if not (db and db.ui and me) then return end
    local now, a = G.serverNow(), ns.runs(db).active
    if G.evAny("racenight") then
        for _, e in ipairs(G.ntEvents(ns.RACE_KIND)) do
            if G.ntComing(e) and now >= e.from - 900 and now <= e.to then
                local b = G.ntRace(e)
                local mine = b and b.list[ns.lowName(me)]
                if now < e.from then add({("Race in %s: %s"):format(e.from - now < 60 and ns.plural(e.from - now, "second") or G.ntMinutes(e.from - now), safeText(e.place)), "gold"})
                elseif a and ns.raceIn(e, a.place) then add({("Race: %s, %s down"):format(ns.raceTime(now - e.from), ns.plural(#a.bosses, "boss", "bosses")), "gold"})
                elseif mine then add({"Race: " .. (mine.clear and "cleared in " or ns.plural(mine.n, "boss", "bosses") .. " in ") .. ns.raceTime(mine.secs), "gold"})
                else add({"Race is on: " .. safeText(e.place), "gold"}) end
            end
        end
    end
    if G.evAny("contest") then
        for _, e in ipairs(G.ntEvents(ns.CONTEST_KIND)) do
            if G.ntComing(e) and now >= e.from - 900 and now <= e.to + ns.NIGHT_TRACK then
                local b = G.ntContest(e)
                local first = ns.contestBoard(b)[1]
                if now < e.from then add({("Contest in %s: %s"):format(G.ntMinutes(e.from - now), safeText(ns.contestName(e.count))), "gold"})
                else
                    add({now <= e.to and ("Contest, %s: %s left"):format(safeText(ns.contestName(e.count)), G.ntMinutes(e.to - now)) or ("Contest over. Winner told at %s"):format(G.ntToldAt(e)), "gold"})
                    add({("You: %d%s"):format(b and b.mine or 0, first and not ns.sameName(first.by, me) and (". First: %s, %d"):format(safeText(first.by), first.n) or first and ". You are first" or "")})
                end
            end
        end
    end
end

-- Guild bingo. ---------------------------------------------------------------------------------------------------------------------------
-- Something this member did. The card keeps it once a week, and the guild hears it when messages pass.
function G.ntDeed(key)
    if not (key and G.ntOn("bingo")) or G.practice and G.practice.acting then return end
    if ns.bingoMark(db, ns.bingoWeek(G.serverNow()), key, me) then G.ntBingoAt = time(); G.ntBingoCheck() end
end
function G.ntBingoHeard(info) if info.what == "new" and not info.own then G.ntBingoCheck() end end
function G.ntBingoCheck()
    local now = G.serverNow()
    local this = ns.bingoWeek(now)
    for week = this - 1, this do
        local b, mine = ns.bingoBook(db, week), {}
        b.told = b.told or {}
        for _, i in ipairs(ns.bingoMine(db, week, me)) do mine[i] = true end
        if not b.paid then
            b.paid = {}
            for i in pairs(b.told) do b.paid[i] = mine[i] end   -- told before 0.197.0: paid then
        end
        local n = 0
        for _ in pairs(b.paid) do n = n + 1 end
        for _, i in ipairs((select(3, ns.bingoState(db, week)))) do
            local paid, want = "", ns.pveNum(db, "bingo-souls")
            if mine[i] and not b.paid[i] and want > 0 and n < ns.pveNum(db, "bingo-lines") then
                b.paid[i], n = true, n + 1
                local got, wait = G.soulsPay("bingo|" .. tostring(week) .. "|" .. tostring(i), want, "Guild bingo", "all")
                local said = G.soulsSaid(got)
                paid = (said ~= "" and said .. " for you" or "") .. wait
            end
            if not b.told[i] or paid ~= "" then
                b.told[i] = true
                if week == this or paid ~= "" then G.alert("bingo", "Guild bingo: a line is finished" .. (mine[i] and ", and you helped" or "") .. paid, {subject = "bingo" .. week .. ":" .. i}) end
            end
        end
    end
end
function G.ntBingoTick()
    if not G.ntBingoAt and G.ntBingoSeen or G.ntHeld() then return end
    if G.ntBingoAt and time() - G.ntBingoAt < 10 and not G.practice then return end
    local this = ns.bingoWeek(G.serverNow())
    local all = ns.pvePart(db, "bingo")
    local failed = false
    for week = this - 1, this do
        local b = week == this and ns.bingoBook(db, week) or all[week]
        if b and b.who then
            local list = {}
            for key, who in pairs(b.who) do if who[ns.lowName(me)] then list[#list+1] = key end end
            if #list ~= (b.sent or 0) then
                table.sort(list)
                if pcall(G.pvePost, "udl.bingo", {week = week, list = list}) then b.sent = #list
                else failed = true end
            end
        end
    end
    if failed then G.ntBingoAt = time()
    else G.ntBingoAt, G.ntBingoSeen = nil, true end
end
function G.ntBingoLine()
    local week = ns.bingoWeek(G.serverNow())
    local _, n, lines = ns.bingoState(db, week)
    return ("%d of 25 squares, %s"):format(n, ns.plural(#lines, "line"))
end
function G.ntBingoBox()
    assert(G.ntOn("bingo"), G.pveOffLine("bingo"))
    local picked
    return G.pveBox({key = "bingo", width = 480, title = "Guild bingo", line = function()
        local week = ns.bingoWeek(G.serverNow())
        if not picked then return G.ntBingoLine() .. ". Select a square. " .. ns.weekReset("bingo", G.serverNow()) end   -- 0.268.0 (Decide 274)
        local who = ns.bingoWho(db, week, picked.key)
        return ("%s. %d of %d%s"):format(picked.how, math.min(#who, picked.need), picked.need, #who > 0 and ": " .. safeText(table.concat(who, ", ")) or "")
    end, rows = function()
        local week = ns.bingoWeek(G.serverNow())
        local card, done = ns.bingoCard(week), ns.bingoState(db, week)
        -- Reuse the scoring lines, including both diagonals. A crossing needs only one mark.
        local out, last = {}, {}
        for _, line in ipairs(ns.BINGO_LINES) do
            local missing
            for _, i in ipairs(line) do
                if not done[i] then
                    if missing then missing = nil; break end
                    missing = i
                end
            end
            if missing then last[missing] = true end
        end
        for row = 0, 4 do
            local btns = {}
            for col = 1, 5 do
                local i = row * 5 + col
                local sq = card[i]
                local label = done[i] and ns.hueText("good", "8fe09a") .. sq.name .. "|r" or last[i] and ("*" .. sq.name) or sq.name
                btns[col] = {label, function() picked = sq end, false, last[i], sq.how .. (done[i] and ". Done" or last[i] and ". Last square in a line" or "")}
            end
            out[#out+1] = {buttons = btns}
        end
        if next(last) then out[#out+1] = {text = "* Select the last square in a line to see its task."} end
        local souls = ns.pveNum(db, "bingo-souls")
        out[#out+1] = {text = "Green is done. Five in a line" .. (souls > 0 and G.soulsOn() and (" pay %d Souls to each who helped"):format(souls) or " finish it"), color = {.66, .61, .54}}
        return out
    end})
end
-- On the Leaderboard, under the guild goal.
function G.ntStand(rows)
    if not G.ntOn("bingo") then return end
    local at
    for i, r in ipairs(rows) do if r == "Run of the week:" then at = i end end
    if not at then return end
    for i, r in ipairs({"Guild bingo this week:", "  " .. G.ntBingoLine(), "\226\128\162 Open the bingo card", ""}) do table.insert(rows, at + i - 1, r) end
end
function G.ntStandLink(line) return tostring(line):find("Open the bingo card", 1, true) and G.ntBingoBox or nil end

-- The Risen Court, fed from your own runs and those your guildmates tell of. ----------------------------------------------------------------
function G.ntCourtRun(a, who, off)
    if not G.ntOn("risencourt") then return end
    off = a.clock == "server" and 0 or (off or 0)
    local raid, kills = a.kind == "raid", {}
    for i, b in ipairs(a.bosses) do
        local pulls = 0
        if raid then for _, p in ipairs(ns.pullBook(db, a.place)) do if ns.plainName(p.boss) == ns.plainName(b.name) and p.from <= b.at then pulls = pulls + 1 end end end
        if i <= 30 then kills[#kills+1] = {n = b.name, t = math.floor(b.at + off), p = pulls > 0 and pulls or nil} end
    end
    local new, full, changed, p = ns.courtRaise(db, a.place, raid, kills, who)
    if not changed then return end
    G.ntPost("risen" .. a.start, "udl.risen", {place = p.name, raid = raid and 1 or 0, start = math.floor(a.start + off), kills = kills, who = who})
    G.ntRaised(p, new, full, who, true)
end
-- What a raised boss says, and the mark of a full dungeon.
function G.ntRaised(p, new, full, who, fresh)
    if fresh and #new > 0 then
        local group = safeText(table.concat(who, ", ", 1, math.min(5, #who))) .. (#who > 5 and (" and %d more"):format(#who - 5) or "")
        if p.raid then
            for _, b in ipairs(new) do G.alert("risencourt", ("First kill of %s. It rises to serve Myrkul. Write your line in the Saga Book"):format(safeText(b)), {subject = p.name .. b}) end
        elseif full then G.alert("risencourt", ("%s is full: every boss there serves Myrkul"):format(p.name), {subject = p.name .. "full"})
        else G.alert("risencourt", ("%s in %s. Raised by %s"):format(#new == 1 and safeText(new[1]) .. " rises" or #new .. " bosses rise", p.name, group), {subject = p.name .. new[1]}) end
    end
    if ns.courtMine(db, p, me) then G.markEarned(ns.earnMark(db, "courtraiser", time(), p.name)) end
end
function G.ntRisenHeard(info)
    local x, r = ns.nightRisen, info.record
    if info.own or not x then return end
    G.ntGot = G.ntGot or {}
    local list = G.ntGot[x.place] or {}
    G.ntGot[x.place] = list
    list[#list + 1] = {place = x.place, start = tonumber(r.start) or 0, who = r.who, kills = r.kills}
    if #list > 20 then table.remove(list, 1) end
    local last = 0
    for _, k in ipairs(r.kills) do last = math.max(last, tonumber(k.t) or 0) end
    local p = ns.courtPlace(x.place, x.raid)
    if p then G.ntRaised(p, x.new, x.full, r.who, G.serverNow() - last < 6 * 3600) end
end
function G.ntFirstHeard() end

-- The Saga Book: two more things it shows. ----------------------------------------------------------------------------------------------------
function G.ntSagaModes()
    local list, on = G.SAGA_MODES, G.ntOn("risencourt")
    for i = #list, 1, -1 do if list[i] == G.NT_COURT or list[i] == G.NT_FIRST then table.remove(list, i) end end
    if on then list[#list+1] = G.NT_COURT; list[#list+1] = G.NT_FIRST end
    if G.sg.mode > #list then G.sg.mode = 1 end
    return list[G.sg.mode]
end
function G.ntOpenSaga(mode)
    assert(G.ntOn("risencourt"), G.pveOffLine("risencourt"))
    G.ntSagaModes()
    for i, m in ipairs(G.SAGA_MODES) do if m == mode then G.sg.mode = i end end
    G.sagaSampleDb = nil
    G.openView("saga")
    return mode .. " is open in the Saga Book"
end
function G.ntDay(at) return ns.displayDate(at) end
-- Its lines: {text, what a click does}.
function G.ntCourtLines()
    local have, all, full = ns.courtCount(db)
    local out = {{("The Risen Court: %d of %d bosses raised, %s full:"):format(have, all, ns.plural(full, "place"))},
        {("  A kill counts with %d members in a dungeon, %d in a raid."):format(ns.COURT_DUNGEON, ns.COURT_RAID)}}
    local none = {}
    G.ntCourtOpen = G.ntCourtOpen or {}
    local function row(key, text) out[#out+1] = {"\226\128\162 " .. text, function() G.ntCourtOpen[key] = not G.ntCourtOpen[key]; refresh() end}; return G.ntCourtOpen[key] end
    for _, p in ipairs(ns.courtPlaces()) do
        local up, n, missing, list = ns.court(db)[p.name] or {}, 0, {}, {}
        local listed = {}
        for _, b in ipairs(p.bosses) do listed[b] = true end
        for b in pairs(up) do if not listed[b] then list[#list+1] = b end end
        table.sort(list)
        for i, b in ipairs(p.bosses) do table.insert(list, i, b) end
        for _, b in ipairs(list) do if up[b] then n = n + 1 else missing[#missing+1] = b end end
        local last = not p.raid and #missing == 1 and not G.ntCourtOpen[p.name]
        if n == 0 and (p.raid or #missing ~= 1) then none[#none+1] = p
        elseif row(p.name, p.name .. (#p.bosses == 0 and (", %d raised"):format(n) or n == #list and (", full, all %d raised"):format(n) or (", %d of %d raised"):format(n, #list))
            .. (last and (", last boss left: " .. safeText(missing[1])) or "")) then
            for _, b in ipairs(list) do if up[b] then out[#out+1] = {("      %s, %s: %s"):format(safeText(b), G.ntDay(up[b].at), safeText(table.concat(up[b].who, ", ")))} end end
            if #missing > 0 then out[#out+1] = {"      Missing: " .. table.concat(missing, ", ")} end
        end
    end
    if #none > 0 and row("none", ns.plural(#none, "place", "places") .. " with no one raised yet") then
        for _, p in ipairs(none) do out[#out+1] = {"      " .. p.name .. (#p.bosses > 0 and ": " .. ns.plural(#p.bosses, "boss", "bosses") or "")} end
    end
    return out
end
function G.ntFirstLines(copying)
    local list = ns.firstKills(db)
    local out = {{("First kills: %s"):format(ns.plural(#list, "raid boss", "raid bosses")) .. ":"}}
    if #list == 0 then out[2] = {("  No raid boss has fallen yet. It takes %d guild members in the raid."):format(ns.COURT_RAID)} end
    -- Use the same local calendar as the date on the kill. Feature the oldest match.
    if not copying then
        local today = date("*t", G.serverNow())
        for i, f in ipairs(list) do
            local day = date("*t", f.kill.at)
            if today and day and day.year < today.year and day.month == today.month and day.day == today.day then
                local key = f.place .. f.boss
                out[#out+1] = {("\226\128\162 Anniversary: %s, %s"):format(safeText(f.boss), G.ntDay(f.kill.at)),
                    function() G.ntFirstOpen = key; refresh() end}
                -- Put the story right under its link while open. The stored and copied order stays the same.
                if G.ntFirstOpen == key and i > 1 then table.insert(list, 1, table.remove(list, i)) end
                break
            end
        end
    end
    for _, f in ipairs(list) do
        local x, key = f.kill, f.place .. f.boss
        out[#out+1] = {("\226\128\162 %s, %s%s, %d there"):format(safeText(f.boss), G.ntDay(x.at), (x.pulls or 0) > 0 and ", after " .. ns.plural(x.pulls, "pull") or "", #x.who),
            function() G.ntFirstOpen = G.ntFirstOpen ~= key and key or nil; refresh() end}
        if G.ntFirstOpen == key then
            out[#out+1] = {"      " .. safeText(f.place) .. ": " .. safeText(table.concat(x.who, ", "))}
            local lines, mine = ns.firstLines(x), (x.lines or {})[ns.lowName(me)]
            for _, l in ipairs(lines) do out[#out+1] = {("      %s: %s"):format(safeText(l.by), safeText(l.text))} end
            if ns.nightAmong(x.who, me) then out[#out+1] = {"> " .. (mine and "Change your line" or "Write your line"), function() return G.ntLineBox(f) end} end
            if G.pveIC() and #lines > 0 then out[#out+1] = {"> Remove a line", function() return G.ntCutBox(f) end} end
        end
    end
    return out
end
function G.ntSagaDraw(mode)
    G.sgHeading:SetText("Saga Book")
    local rows, go = {}, {}
    for i, l in ipairs(mode == G.NT_COURT and G.ntCourtLines() or G.ntFirstLines()) do
        rows[i] = l[1]
        if l[2] then go[l[1]:gsub("^\226\128\162 ", ""):gsub("^> ", "")] = l[2] end
    end
    G.sgDetails(table.concat(rows, "\n"), function(text) return go[text] end)
    G.sgMode:SetText("Show: " .. mode)
    G.sgEarlier:Hide(); G.sgLater:Hide(); G.sgPin:Hide()
    G.sgCopy:Show()
end
-- What Copy lines copies.
function G.ntSagaChapter(mode)
    local out, title = {}, nil
    for i, l in ipairs(mode == G.NT_COURT and G.ntCourtLines() or G.ntFirstLines(true)) do
        local text = l[1]:gsub("^\226\128\162 ", ""):gsub("^%s+", ""):gsub("^> .*$", "")
        if i == 1 then title = text:gsub(":$", "") elseif text ~= "" then out[#out+1] = {id = mode .. i, text = text} end
    end
    return title, out
end
function G.ntLineBox(f)
    local mine = (f.kill.lines or {})[ns.lowName(me)]
    return G.pveBox({key = "firstline", title = "First kill: " .. f.boss, line = ("One line for the Saga Book, up to %d letters. Everyone can read it"):format(ns.FIRST_CHARS), rows = function()
        return {{input = "FirstLine", hint = "Your line:", value = mine and mine.text or "", ok = "Save line", closes = true, tip = "An empty line takes yours away.", fn = function()
            assert(not G.ntHeld(), "The game holds guild messages in here. Save it after you leave")
            local text = G.boxText("FirstLine"):gsub("^%s+", ""):gsub("%s+$", "")
            assert(#text <= ns.FIRST_CHARS, ("Keep it to %d letters"):format(ns.FIRST_CHARS))
            local old = (f.kill.lines or {})[ns.lowName(me)]
            G.pvePost("udl.first-line", {place = f.place, boss = f.boss, text = text, at = math.max(G.serverNow(), old and old.at + 1 or 0, ((f.kill.cut or {})[ns.lowName(me)] or 0) + 1)})
            return text == "" and "Your line is taken away" or "Your line stands in the Saga Book"
        end}}
    end})
end
function G.ntCutBox(f)
    assert(G.pveIC(), "Only Inner Council removes a line")
    return G.pveBox({key = "firstcut", title = "First kill: " .. f.boss, line = "Inner Council may remove a line. Its member can write another", rows = function()
        local out = {}
        for _, l in ipairs(ns.firstLines(f.kill)) do
            out[#out+1] = {text = safeText(l.by .. ": " .. l.text), buttons = {{"Remove", function()
                assert(not G.ntHeld(), "The game holds guild messages in here. Remove it after you leave")
                G.pvePost("udl.first-cut", {place = f.place, boss = f.boss, name = l.by, at = math.max(G.serverNow(), l.at)})
                return "The line of " .. safeText(l.by) .. " is removed"
            end}}}
        end
        if #out == 0 then out[1] = {text = "No line is left"} end
        return out
    end})
end

-- The Bone Deck's new cards need the classes and the leader's level.
function G.ntCtx(ctx)
    if G.practice and G.ntPretend then return G.ntPretend end
    ctx.classes, ctx.lead = {}, ctx.levels[1]
    local raid = IsInRaid and IsInRaid()
    for i = 0, raid and 40 or 4 do
        local unit = i == 0 and "player" or (raid and "raid" or "party") .. i
        if i == 0 or UnitExists and UnitExists(unit) and not (UnitIsUnit and G.readableOr(UnitIsUnit(unit, "player"))) then
            local class = UnitClass and select(2, UnitClass(unit))
            if G.readable(class) and class then ctx.classes[#ctx.classes+1] = class end
            if UnitIsGroupLeader and G.readableOr(UnitIsGroupLeader(unit)) then
                local lvl = UnitLevel and tonumber(G.readableOr(UnitLevel(unit)))
                if lvl and lvl > 0 then ctx.lead = lvl end
            end
        end
    end
    return ctx
end
function G.ntRedraw() refresh() end

-- Leaving a dungeon or raid, and the clock. -----------------------------------------------------------------------------------------------------
function G.ntRunNow() return db and ns.runs(db).active or nil end
function G.ntRunOver(a)
    if G.runSync then G.runSync(a) end
    local rc = ns.runs(db).list[1]
    if not (rc and rc.start == a.start) then return end
    local who, off = {ns.shortName(me)}, a.clock == "server" and 0 or (G.serverNow() - time())
    for _, n in ipairs(a.with or {}) do if not ns.nightAmong(who, n) then who[#who+1] = ns.shortName(n) end end
    pcall(G.ntRaceRun, a, who, off)
    pcall(G.ntCourtRun, a, who, off)
    for _, key in ipairs(ns.bingoRun(rc)) do pcall(G.ntDeed, key) end
end
function G.ntTick()
    if not (db and db.ui and me) then return end
    local now = G.serverNow()
    local first = ns.pvePart(db, "nightfirst")
    if not (first.at or G.practice) then first.at = now end   -- the first login with 0.252.0 or later
    G.ntOutAt = not G.ntHeld() and (G.ntOutAt or now) or nil   -- since when the guild is heard without a break
    if G.evAny("racenight") then pcall(G.ntRaceTick, now) end
    if G.evAny("contest") then pcall(G.ntContestTick, now) end
    if G.ntOn("bingo") then pcall(G.ntBingoTick) end
    if next(ns.pvePart(db, "nightout")) then pcall(G.ntFlush) end
    if (G.ntSlowAt or 0) <= time() - 15 or G.ntSlowAt > time() then
        G.ntSlowAt = time()
        if G.evAny("racenight") then for _, e in ipairs(G.ntEvents(ns.RACE_KIND)) do if now >= e.from then ns.raceBook(db, e) end end end
        if G.evAny("contest") then for _, e in ipairs(G.ntEvents(ns.CONTEST_KIND)) do if now >= e.from then ns.contestBook(db, e) end end end
        ns.nightTrim(db, now)
        if G.ntOn("risencourt") and not ns.pvePart(db, "courtseed").done and #(db.guildRuns or {}) > 0 then
            ns.courtSeed(db)
            for _, p in ipairs(ns.courtPlaces()) do G.ntRaised(p, {}, false, {}, false) end
        end
    end
    -- The tracker counts by itself while a race or a contest is near.
    local rows = {}
    if G.evAny("racenight") or G.evAny("contest") then pcall(G.ntTrackRows, function(r) rows[#rows+1] = r[1] end) end
    local text = table.concat(rows, "\n")
    if text ~= G.ntShown then G.ntShown = text; G.groupDraw() end
end

-- Practice: each feature alone, a step at a time. -------------------------------------------------------------------------------------------------
-- A practice event that starts so many seconds from now (below 0: it is on) and lasts so many minutes.
function G.ntPracticeEvent(id, kind, place, starts, minutes, count)
    local when = ns.shiftWhen(G.realmNow(), math.floor(starts / 60))
    local from = G.serverNow() + starts
    local mate = ns.practiceMate(G.practice.as.name)
    local json = ns.buildEvent({id = id, organizer = mate, kind = kind, place = place, title = "", startsAt = when, size = 40,
        ends = ns.shiftWhen(when, minutes), from = from, to = from + minutes * 60, count = count})
    db.events, db.signups = db.events or {}, db.signups or {}
    db.events[id] = nil
    ns.receiveCalendar(db, json, ns.decode(json), mate, me, roster)
    return db.events[id]
end
-- Three practice guildmates who are neither you nor your practice guildmate.
function G.ntOthers()
    local out = {}
    for _, name in ipairs({"Bonewick", "Ashgrave", "Lichvane", "Mournel"}) do if not ns.sameName(name, me) then out[#out+1] = name end end
    return out[1], out[2], out[3]
end
function G.ntPracticeGone(word, what) G.practice.steps[word].n = 0; return false, "The practice " .. what .. " is gone. Type /bl practice " .. word .. " to start again." end
function G.practiceRace()
    local P, step, n = G.practiceStep("race", ns.PRACTICE_RACE, G.ntOn("racenight"), "Race night")
    if not P then return false, step end
    local id, mate, line = "EV-practice-race", ns.practiceMate(P.as.name), nil
    local third, fourth, fifth = G.ntOthers()
    if step ~= "posted" and not (db.events or {})[id] then return G.ntPracticeGone("race", "race") end
    local now = G.serverNow()
    if step == "posted" then
        ns.pvePart(db, "races")[id], ns.runs(db).active, ns.pvePart(db, "paid")[ns.RACE_PAY.key] = nil, nil, nil
        local told = ns.pvePart(db, "nighttold")
        told[id .. "soon"], told[id .. "go"] = nil, nil
        local e = G.ntPracticeEvent(id, ns.RACE_KIND, "The Deadmines", 600, 120)
        db.signups[id] = {}
        for i, name in ipairs({me, mate, third, fourth, fifth}) do G.practiceSign(e, name, i == 1 and "Tank" or "Damage", i) end
        G.practiceShow(id)
        line = mate .. " posted a race in the Deadmines. You are signed up, and the Current run tracker counts down"
    elseif step == "go" then
        G.ntPracticeEvent(id, ns.RACE_KIND, "The Deadmines", 0, 120)
        G.ntTick()
        line = "the race starts, for every group at the same moment"
    elseif step == "inside" then
        local e = G.ntPracticeEvent(id, ns.RACE_KIND, "The Deadmines", -1500, 120)
        P.party = {mate, third}
        local a = ns.runStart(db, now - 1500, "Deadmines", "party", P.party)
        for i, b in ipairs({"Rhahk'Zor", "Sneed", "Gilnid"}) do a.bosses[i] = {name = b, at = now - 1500 + i * 400} end
        line = "25 minutes in, 3 bosses are down. Nobody hears of the others until they leave"
    elseif step == "results" then
        local e, a = db.events[id], ns.runs(db).active
        if not a then return G.ntPracticeGone("race", "run") end
        a.bosses[#a.bosses+1] = {name = "Edwin VanCleef", at = now - 60}
        G.finishRun()
        G.ntFlush()   -- your own time goes on the event at once
        local mine = (ns.pvePart(db, "races")[id] or {list = {}}).list[ns.lowName(me)]
        G.practiceHear(mate, "udl.race-run", {event = id, secs = mine and mine.secs or 1440, n = mine and mine.n or 4, clear = 1, who = {mate, me, third}})
        G.practiceHear(fourth, "udl.race-run", {event = id, secs = 1540, n = 5, clear = 1, who = {fourth, fifth}})
        G.practiceHear(fifth, "udl.race-run", {event = id, secs = 1540, n = 5, clear = 1, who = {fifth, fourth}})
        G.practiceShow(id)
        line = "you left with a time, and the other group's time has come. Both stand on the event"
    else
        local e, b = db.events[id], ns.raceBook(db, db.events[id])
        e.from, e.to = now - 7200, now - ns.NIGHT_SETTLE - 1
        b.told, b.won, b.toldN = nil, nil, nil
        G.ntTick()
        G.practiceShow(id)
        line = "the race is over. The faster group wins, and its members earn Souls"
    end
    G.groupDraw()
    return G.practiceTold("race", n, #ns.PRACTICE_RACE, line)
end
function G.practiceContest()
    local P, step, n = G.practiceStep("contest", ns.PRACTICE_CONTEST, G.ntOn("contest"), "Guild contest")
    if not P then return false, step end
    local id, mate, line = "EV-practice-contest", ns.practiceMate(P.as.name), nil
    if step ~= "posted" and not (db.events or {})[id] then return G.ntPracticeGone("contest", "contest") end
    local now = G.serverNow()
    if step == "posted" then
        ns.pvePart(db, "contests")[id], ns.pvePart(db, "nighttold")[id .. "go"], ns.pvePart(db, "paid")[ns.CONTEST_PAY.key] = nil, nil, nil
        local e = G.ntPracticeEvent(id, ns.CONTEST_KIND, ns.HUNT_ANY, 600, ns.CONTEST_MINUTES, "ore")
        db.signups[id] = {}
        for i, name in ipairs({me, mate, (G.ntOthers())}) do G.practiceSign(e, name, "Damage", i) end
        G.practiceShow(id)
        line = mate .. " posted a contest for the most ore. You are signed up"
    elseif step == "start" then
        G.ntPracticeEvent(id, ns.CONTEST_KIND, ns.HUNT_ANY, 0, ns.CONTEST_MINUTES, "ore")
        G.ntTick()
        line = "the hour begins. Only what you loot from now on counts"
    elseif step == "loot" then
        G.ntLoot("You receive loot: |cffffffff|Hitem:2770::::::::20:::::|h[Copper Ore]|h|rx3.")
        G.ntLoot("You receive loot: |cffffffff|Hitem:2589::::::::20:::::|h[Linen Cloth]|h|rx2.")
        line = "you looted 3 Copper Ore and 2 Linen Cloth. Only the ore counts"
    elseif step == "rivals" then
        G.ntTick()
        G.practiceHear(mate, "udl.contest", {event = id, n = 2})
        G.practiceHear((G.ntOthers()), "udl.contest", {event = id, n = 1})
        G.practiceShow(id)
        line = "counts from two guildmates came in. The event lists everyone"
    else
        local e = db.events[id]
        local b = ns.contestBook(db, e)
        e.from, e.to, b.told, b.won, b.toldN = now - 3600 - ns.NIGHT_SETTLE, now - ns.NIGHT_SETTLE - 1, nil, nil, nil
        G.ntTick()
        G.practiceShow(id)
        line = "the hour is over. The most wins, and earns Souls"
    end
    G.groupDraw()
    return G.practiceTold("contest", n, #ns.PRACTICE_CONTEST, line)
end
function G.practiceBingo()
    local P, step, n = G.practiceStep("bingo", ns.PRACTICE_BINGO, G.ntOn("bingo"), "Guild bingo")
    if not P then return false, step end
    local mate, week, line = ns.practiceMate(P.as.name), ns.bingoWeek(G.serverNow()), nil
    local card = ns.bingoCard(week)
    if step == "card" then
        ns.pvePart(db, "bingo")[week], ns.pvePart(db, "paid").bingo = nil, nil
        for i = 2, 4 do G.practiceHear(mate, "udl.bingo", {week = week, list = {card[i].key, card[i + 10].key}}) end
        for _, who in ipairs({"Bonewick", "Ashgrave", "Mournel", "Lichvane"}) do G.practiceHear(who, "udl.bingo", {week = week, list = {card[2].key, card[3].key, card[4].key}}) end
        line = "this week's card, with squares your practice guildmates did"
    elseif step == "deed" then
        for _, who in ipairs({"Bonewick", "Ashgrave", "Mournel", "Lichvane"}) do G.practiceHear(who, "udl.bingo", {week = week, list = {card[1].key}}) end
        G.ntDeed(card[1].key)
        line = "you did a square yourself: " .. card[1].how
    else
        G.ntDeed(card[1].key)
        for _, who in ipairs({mate, "Bonewick", "Ashgrave", "Mournel", "Lichvane"}) do G.practiceHear(who, "udl.bingo", {week = week, list = {card[5].key}}) end
        line = "the last square of the top line is done. You helped, so it pays you"
    end
    G.ntBingoBox()
    return G.practiceTold("bingo", n, #ns.PRACTICE_BINGO, line)
end
function G.practiceNewCards()
    local P, step, n = G.practiceStep("newcards", ns.PRACTICE_CARDS, G.ntOn("bonedeck"), "Bone Deck")
    if not P then return false, step end
    local mate, line = ns.practiceMate(P.as.name), nil
    local r = ns.rites(db)
    if step ~= "hand" and not r.draft then return G.ntPracticeGone("newcards", "hand") end
    if step == "hand" then
        r.hand, r.draft = nil, {cards = {"oneclass", "newrole", "least"}}
        G.ntPretend = {place = "Deadmines", size = 3, races = {}, levels = {18, 20, 22}, lead = 18, classes = {"WARRIOR", "WARRIOR", "WARRIOR"}}
        line = "three warriors, and you are the lowest level. One class, New roles and Lowest leads are in your hand"
    elseif step == "same" then
        ns.runs(db).active = nil
        local now = G.serverNow()
        ns.runStart(db, now, "Deadmines", "party", {mate})
        r.hand = ns.riteNewHand("practice-" .. now, ns.shortName(me), {"oneclass", "newrole", "least"}, "Deadmines", {me}, now)
        r.hand.mine = true
        line = "the hand is locked. The addon watches the first and the last, the party watches New roles"
    else
        if not r.hand then return G.ntPracticeGone("newcards", "hand") end
        G.ntPretend = {place = "Deadmines", size = 4, races = {}, levels = {18, 20, 22, 17}, lead = 18, classes = {"WARRIOR", "WARRIOR", "WARRIOR", "PRIEST"}}
        G.riteTickAt = nil
        G.riteTick()
        line = "a level 17 priest joined. One class and Lowest leads are broken, New roles still stands"
    end
    G.openView("bonedeck")
    refresh()
    return G.practiceTold("newcards", n, #ns.PRACTICE_CARDS, line)
end
function G.practiceCourt()
    local P, step, n = G.practiceStep("court", ns.PRACTICE_COURT, G.ntOn("risencourt"), "The Risen Court")
    if not P then return false, step end
    local mate, now, line = ns.practiceMate(P.as.name), G.serverNow(), nil
    local group = {ns.shortName(me), mate, "Bonewick"}
    local place = "Ragefire Chasm"
    local def = ns.DUNGEON_BOSSES[place]
    local function kills(from, to) local out = {}; for i = from, to do out[#out+1] = {n = def.bosses[i], t = now - 3000 + i * 300} end return out end
    if step == "raised" then
        ns.pve(db).court, ns.marks(db).names["courtraiser|" .. place:lower()] = {}, nil
        G.ntCourtOpen = {[place] = true}
        G.practiceHear(mate, "udl.risen", {place = place, raid = 0, start = now - 3000, kills = kills(1, #def.bosses - 1), who = group})
        G.ntOpenSaga(G.NT_COURT)
        line = "your group killed all but the last boss of Ragefire Chasm. They rise to serve Myrkul"
    elseif step == "full" then
        G.practiceHear(mate, "udl.risen", {place = place, raid = 0, start = now - 1000, kills = kills(#def.bosses, #def.bosses), who = group})
        G.ntOpenSaga(G.NT_COURT)
        line = "the last one fell. The dungeon is full, and you earn its prestige mark"
    else
        local raid, boss = "Onyxia's Lair", "Onyxia"
        if step == "raid" then
            local crew, seen = {}, {}
            local function addWho(name)
                if name and not seen[name:lower()] and #crew < 6 then seen[name:lower()] = true; crew[#crew + 1] = name end
            end
            addWho(ns.shortName(me)); addWho(mate)
            for _, c in ipairs(ns.PRACTICE_CAST or {}) do addWho(c.name) end
            G.practiceHear(mate, "udl.risen", {place = raid, raid = 1, start = now - 2000, kills = {{n = boss, t = now - 600, p = 14}}, who = crew})
            line = "the guild's first kill of a raid boss has its own page. Open it and write your line"
        else
            local p = ns.courtPlace(raid, true)
            if not (p and ns.court(db)[p.name]) then return G.ntPracticeGone("court", "kill") end
            G.practiceHear(mate, "udl.first-line", {place = p.name, boss = boss, text = "We fell thirteen times. She fell once."})
            line = mate .. " wrote a line. Inner Council may remove it"
        end
        local list = ns.firstKills(db)
        G.ntFirstOpen = list[1] and list[1].place .. list[1].boss or nil
        G.ntOpenSaga(G.NT_FIRST)
    end
    return G.practiceTold("court", n, #ns.PRACTICE_COURT, line)
end
