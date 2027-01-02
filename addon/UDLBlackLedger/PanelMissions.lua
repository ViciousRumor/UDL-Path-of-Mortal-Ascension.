local addonName, ns = ...
-- PvP goals for one member (0.193.0): what the game shows for War missions, Trespass and the Match goal, and their screens.
setfenv(1, ns.panelEnv)

function G.miOn(key) return db and db.ui and me and G.soulsOn() and G.featureOn(key) or false end
function G.miOff(key)
    if not G.soulsOn() then return "Souls are off in Settings, Souls of the Slain" end
    return ns.FEATURE_BY[key].name .. " is off in Settings, Feature switches"
end
function G.miNeed(key) assert(G.miOn(key), G.miOff(key)) end
function G.miPlayer(fn) return fn and G.readableOr(fn("player")) == true or false end
-- Awake: alive, not marked Away, not on a flight, and a step or a fight in the last 2 minutes.
function G.miAwake()
    return not G.phylDead("player") and not G.miPlayer(UnitIsAFK) and not G.onTaxi() and (G.lastActive or 0) >= time() - ns.MISSION_IDLE
end
function G.miReal() return not (G.practice or G.instanceKind()) end

-- War missions. -----------------------------------------------------------------------------------------------------------
function G.miZone()
    if G.practice then return G.practice.miZone end
    return ns.missionZone(db, G.serverNow(), G.ldZones(), UnitLevel and G.readableOr(UnitLevel("player")))
end
-- Why a mission cannot be done now, or nil.
function G.miShut(key, zone)
    if key == "hold" and not G.featureOn("grounds") then return "Hold: needs Claimed Grounds in Feature switches" end
    if key == "scout" and not G.sightsOn() then return "Scout: needs Guild sightings in Feature switches" end
    if key == "strike" and not zone then return ns.missionText(db, "strike") end
    return nil
end
function G.miPick(key)
    G.miNeed("warmissions")
    assert(G.practice or not G.handsOn(), "Hands-free is on: all three count. The first one finished pays")
    local zone = key == "strike" and G.miZone() or nil
    local shut = ns.MISSION_BY[key] and G.miShut(key, zone)
    assert(not shut, shut)
    local ok, why = ns.missionPick(db, key, zone, G.serverNow())
    assert(ok, why)
    return "Your mission. " .. ns.missionText(db, key, zone)
end
function G.miChange()
    G.miNeed("warmissions")
    assert(ns.missionFree(db, G.serverNow()), "Your mission has begun. Finish it, or change it at " .. ns.dayTurn(G.serverNow()))
    ns.missionClear(db)
    return "Pick a mission"
end
-- One more minute, kill or sighting. Returns how far the mission is, and the Souls when that was the last.
function G.miAdd(key, zone, name)
    if not G.miOn("warmissions") then return nil end
    local all = G.handsOn() and not ns.mission(db).key
    if all and (ns.missionDone(db, G.serverNow()) or key == "strike" and ns.missionStrike(db, G.miZone(), G.serverNow()) ~= zone) then return nil end
    local n, need = ns.missionAdd(db, key, zone, name, all)
    if not n then return nil end
    if n < need then return n, need end
    local now = G.serverNow()
    local want = ns.pvePay(db, ns.MISSION_PAY, now)
    ns.missionClear(db)
    local souls, waits = G.soulsPay("mission|" .. ns.dayKey(now) .. "|" .. tostring(ns.pvePaid(db, ns.MISSION_PAY, now)), want, "War mission", "all")
    G.alert("warmission", ("Mission done: %s in %s%s%s"):format(ns.MISSION_BY[key].name, zone, G.soulsSaid(souls), waits), {subject = key .. zone})
    if frame:IsShown() then refresh() end
    return need, need, souls
end
-- A minute on a Claimed Ground that the addon just counted. It must be flagged for certain, and awake.
function G.miMinute(zone)
    if G.miReal() and G.miPlayer(UnitIsPVP) and G.miAwake() then G.miAdd("hold", zone) end
end
-- An enemy the addon just noted for Guild sightings.
function G.miSpot(name, zone)
    local key = ns.pvePart(db, "mission").key
    if key ~= "scout" and (key or not G.handsOn()) or not G.miReal() or not G.miAwake() or G.miPlayer(IsResting) then return end
    G.miAdd("scout", zone, name)
end
-- A kill whose enemy the game showed. Returns a line for the kill message.
function G.miKill(name)
    if G.instanceKind() or not G.miOn("warmissions") then return nil end
    local n, need, souls = G.miAdd("strike", G.zoneName(), name)
    return n and not souls and ("Mission: %d of %d"):format(n, need) or nil
end
-- The War Room's panel. Rows: {words, right = , chip = , act = , tip = }.
function G.miRows()
    if not G.soulsOn() then return {G.miOff("warmissions")} end
    local now, m, out = G.serverNow(), ns.mission(db), {}
    if ns.missionDone(db, now) then return {{"Done. New missions at " .. ns.dayTurn(now), right = ns.plural(ns.pveNum(db, "missionsouls"), "Soul"), gold = true}} end
    if m.key then
        local n, zone = ns.missionAt(db)
        out[1] = {ns.missionText(db, m.key, m.zone), right = ("%d of %d"):format(n, ns.missionNeed(db, m.key)), gold = true}
        if zone and m.key ~= "strike" then out[2] = {"Best so far: " .. zone} end
        if ns.missionFree(db, now) then out[#out+1] = {"Another mission?", chip = "Change", tip = "You can change until it has progress", act = function() G.pveDo(G.miChange) end} end
        return out
    end
    local zone = G.miZone()
    if G.handsOn() then
        zone = ns.missionStrike(db, zone, now)
        out[1] = {"All three count. The first one finished pays", right = ns.plural(ns.pveNum(db, "missionsouls"), "Soul"), gold = true}
        for _, d in ipairs(ns.MISSIONS) do
            local shut, by = G.miShut(d.key, zone), ns.missionPart(db, d.key).by
            local n = d.key == "strike" and (by[zone or ""] or 0) or ns.missionAt(db, by)
            out[#out+1] = shut and {shut} or {ns.missionText(db, d.key, zone), right = ("%d of %d"):format(n, ns.missionNeed(db, d.key))}
        end
        return out
    end
    for _, d in ipairs(ns.MISSIONS) do
        local shut = G.miShut(d.key, zone)
        out[#out+1] = shut and {shut} or {ns.missionText(db, d.key, zone), chip = "Pick", tip = ("%s. Pays %s"):format(({hold = "Flagged, and moving or fighting", strike = "Different enemies, each in your target as they die", scout = "Different enemies, not from an inn"})[d.key], ns.plural(ns.pveNum(db, "missionsouls"), "Soul")),
            act = function() G.pveDo(G.miPick, d.key) end}
    end
    return out
end
-- The same rows as text, for the plain list. A row to click becomes a line to click.
function G.miLines(rows)
    local out = {}
    for _, r in ipairs(rows) do
        if type(r) ~= "table" then r = {r} end
        local line = r[1] .. (r.right and ", " .. r.right or "")
        if r.act then line = r.chip .. ": " .. line; G.warActs[line] = r.act end
        out[#out+1] = line
    end
    return out
end
function G.miCmd(rest)
    G.miNeed("warmissions")
    local key = tostring(rest or ""):match("%a+")
    if key then return G.miPick(key) end
    G.openView("warroom")
    -- 0.268.0: one line for each mission. Before, all stood in one line as "Pick: Hold: ... Pick: Scout: ...".
    local lines, pick = {}, false
    for _, r in ipairs(G.miRows()) do
        if type(r) ~= "table" then r = {r} end
        lines[#lines+1] = r[1] .. (r.right and ", " .. r.right or "")
        pick = pick or r.chip == "Pick"
    end
    if pick then lines[#lines+1] = "Pick one on the War Room, or type /bl mission hold, strike or scout" end
    for i = 1, #lines - 1 do print("|cffbb9a6eBlack Ledger:|r " .. lines[i]) end
    return lines[#lines] or ""
end

-- Trespass. ---------------------------------------------------------------------------------------------------------------
-- The enemy towns of a map, from the game's own flight points. Kept once read. An answer with nothing in it is asked for again after a minute.
function G.tpTowns(map)
    G.tpMaps = G.tpMaps or {}
    local kept = G.tpMaps[map]
    if kept and (#kept.list > 0 or kept.at > time() - 60) then return kept end
    kept = {list = {}, at = time()}
    G.tpMaps[map] = kept
    local get = C_TaxiMap and C_TaxiMap.GetTaxiNodesForMap
    local nodes = ns.gameObject(get, map)
    if type(nodes) ~= "table" then return kept end
    local list = {}
    for _, n in ipairs(nodes) do
        local name, side, at = G.readableOr(n.name), G.readableOr(n.faction), n.position
        local x, y = at and G.readableOr(at.x), at and G.readableOr(at.y)
        if type(name) == "string" and tonumber(side) and tonumber(x) and tonumber(y) then
            list[#list+1] = {name = name:match("^([^,]+)") or name, side = side, x = x, y = y}
        end
    end
    local size, w, h = pcall(G.battleSize, map)
    kept.w, kept.h = size and w or nil, size and h or nil
    kept.list = kept.w and kept.h and ns.trespassTowns(list, kept.w, kept.h) or {}
    return kept
end
-- The town you stand in: a capital by its zone, any other by its flight point.
function G.tpHere()
    local zone = G.zoneName()
    if ns.leaderCity(zone) then return zone end
    local map, x, y = G.myMapSpot()
    if not map then return nil end
    local k, reach = G.tpTowns(map), ns.pveNum(db, "trespassyards")
    for _, n in ipairs(k.list) do
        local d = ns.yardsApart(k.w, k.h, x, y, n.x, n.y)
        if d and d <= reach then return n.name end
    end
    return nil
end
-- What holds the clock, as words, or nil. A step is about 3 yards or more on the map.
function G.tpWhy(now)
    local map, x, y = G.myMapSpot()
    local p = G.tpStep
    local moved = not p or p.map ~= map
    if map and not moved then
        local ok, w, h = pcall(G.battleSize, map)
        local d = ok and w and h and ns.yardsApart(w, h, p.x, p.y, x, y)
        if d then
            moved = d >= 3
        elseif GetUnitSpeed then
            local okS, sp = pcall(GetUnitSpeed, "player")
            moved = okS and (tonumber(G.readableOr(sp)) or 0) > 0
        end
    end
    if moved or G.inCombat then G.tpStep = {map = map, x = x, y = y, at = now} end
    if not G.miPlayer(UnitIsPVP) then return "You are not flagged for PvP" end
    if (GetNumGroupMembers and tonumber((GetNumGroupMembers())) or 0) > ns.pveNum(db, "trespassgroup") and not (G.cityOn() and G.cityNow() and G.cityMates() >= ns.CITY_MATES) then
        return ("Your group is over %d"):format(ns.pveNum(db, "trespassgroup"))
    end
    if G.miPlayer(UnitIsAFK) or now - G.tpStep.at > ns.TRESPASS_IDLE then return "Keep moving" end
    return nil
end
function G.tpHear(what, town, souls)
    local now = G.serverNow()
    local t = ns.trespass(db, now)
    if what == "done" then
        local got, waits = G.soulsPay("trespass|" .. ns.dayKey(now) .. "|" .. tostring(town), souls, "Trespass", "all")
        G.alert("trespass", ("Trespass: you lived in %s. %d of %d towns%s%s"):format(town, #t.done, ns.TRESPASS_TOWNS, got > 0 and ", " .. ns.plural(got, "Soul") or "", waits), {subject = town})
    elseif what == "fell" then
        G.alert("trespass", ("Trespass: %s is closed to you today. Other towns are open"):format(town), {subject = town .. "fell"})
    end
    if what then
        G.tpAt = time()
        if G.drawTracker then pcall(G.drawTracker, "war") end
    end
end
-- Every 2 seconds in the open world.
function G.tpTick()
    if (G.tpNext or 0) > time() then return end
    G.tpNext = time() + 2
    if G.practice or not G.miOn("trespass") or G.instanceKind() then return end
    local now = G.serverNow()
    local t = ns.trespass(db, now)
    if #t.done >= ns.TRESPASS_TOWNS then return end
    local dead = G.phylDead("player")
    if dead and not t.clock then return end
    G.tpLook = G.tpLook or {}
    local s = G.tpLook
    s.dead, s.town, s.why = dead, nil, nil
    if not dead and not G.onTaxi() then
        s.town = G.tpHere()
        if s.town then s.why = G.tpWhy(now) else G.tpStep = nil end
    end
    local hadClock = t.clock ~= nil
    local what, town, souls = ns.trespassLook(db, now, s)
    G.tpHear(what, town, souls)
    if not what and hadClock and not t.clock and G.drawTracker then pcall(G.drawTracker, "war") end
end
function G.tpShows()
    if not G.miOn("trespass") then return false end
    return G.tpSample ~= nil or ns.trespass(db, G.serverNow()).clock ~= nil or (G.tpAt or 0) > time() - 300
end
-- On the War tracker: the clock while you are in a town, and the count for 5 minutes after.
function G.tpTrack(out)
    if not G.tpShows() then return end
    local d = G.tpSample or db
    local t = ns.trespass(d, G.serverNow())
    if t.clock then
        out[#out+1] = {("%s: %s"):format(t.clock.town, ns.trespassClock(d, t.clock)), "gold"}
        if t.clock.why then out[#out+1] = {t.clock.why, "red"} end
    end
    out[#out+1] = {("Trespass: %d of %d towns today"):format(#t.done, ns.TRESPASS_TOWNS)}
end
function G.tpRows()
    if not G.soulsOn() then return {G.miOff("trespass")} end
    local t, out = ns.trespass(db, G.serverNow()), {}
    local function pays(i) return ns.plural(ns.pveNum(db, "trespass" .. i), "Soul") end
    if #t.done >= ns.TRESPASS_TOWNS then out[1] = {"All towns done today", right = ("%d of %d"):format(#t.done, ns.TRESPASS_TOWNS), gold = true}
    elseif t.clock then out[1] = {"In " .. t.clock.town .. (t.clock.why and ". " .. t.clock.why or ""), right = ns.trespassClock(db, t.clock), gold = true}
    else out[1] = {("%s town: live %d min, flagged"):format(({"First", "Second", "Third"})[#t.done + 1], ns.pveNum(db, "trespassminutes")), right = pays(#t.done + 1)} end
    for i, town in ipairs(t.done) do out[#out+1] = {town .. ", done", right = pays(i)} end
    local fell = {}
    for town in pairs(t.fell) do fell[#fell+1] = town end
    table.sort(fell)
    if #fell > 0 then out[#out+1] = "Closed today: " .. table.concat(fell, ", ") end
    return out
end
-- /bl trespass: where you stand, and the enemy towns the game names on this map.
function G.tpCmd()
    G.miNeed("trespass")
    G.openView("warroom")
    local map, names = G.myMapSpot(), {}
    if map then for _, n in ipairs(G.tpTowns(map).list) do names[#names+1] = n.name end end
    local here = G.zoneName()
    if ns.leaderCity(here) then names = {here} end
    return table.concat(G.miLines(G.tpRows()), ". ") .. ". " .. (#names > 0 and "Enemy towns on this map: " .. table.concat(names, ", ") or "The game names no enemy town on this map")
end

-- Match goal. -------------------------------------------------------------------------------------------------------------
function G.mgInside() return G.instanceKind() == "pvp" end
function G.mgPick(goal)
    G.miNeed("matchgoal")
    assert(not G.mgInside(), "Pick before the match. This one keeps the goal you came in with")
    local g, known = ns.matchGoal(db), false
    for _, k in ipairs(ns.MATCH_GOALS) do if k == goal then known = true end end
    assert(known, "Pick kills, deaths or honor")
    g.pick = g.pick ~= goal and goal or nil
    return g.pick and "Your goal for the next match: " .. ns.matchText(db, goal) or "No goal for the next match"
end
-- Your own row of the scoreboard: from the recap just made, or from the game when no recap came.
function G.mgRow(goal)
    local r = ns.warRecord(db).recaps[1]
    if G.recapDone and r and time() - r.at < 60 then return r end
    local mine = ns.scorePlayer(G.readScoreboard(), me)
    if not mine then return nil end
    if goal == "kills" then
        if mine.kb ~= nil then return mine end
    elseif goal == "honor" then
        if mine.hk ~= nil then return mine end
    elseif goal == "deaths" then
        if mine.deaths ~= nil and mine.hk ~= nil then return mine end
    elseif G.handsOn() then
        if (mine.kb ~= nil and mine.hk ~= nil and mine.deaths ~= nil)
            or ns.matchMet(db, "kills", mine) or ns.matchMet(db, "honor", mine)
            or ns.matchMet(db, "deaths", mine) then
            return mine
        end
    else
        if mine.kb ~= nil and mine.hk ~= nil and mine.deaths ~= nil then return mine end
    end
end
function G.mgIsOver()
    local winner = G.bgWinner()
    return winner ~= nil or G.matchOver == true
end
function G.mgTell(souls, line)
    if souls > 0 then
        local now, g = G.serverNow(), ns.matchGoal(db)
        local key = "matchgoal|" .. ns.dayKey(now) .. "|" .. tostring(g.run and g.run.at or ns.pvePaid(db, ns.MATCH_PAY, now))
        local got, waits = G.soulsPay(key, souls, "Match goal", "all")
        if got < souls then   -- the day's top cut it: say what was paid
            local cut = (got > 0 and ns.plural(got, "Soul") or "") .. waits
            cut = cut:gsub("^%. ", "")
            line = line:gsub("%d+ Souls?$", cut)
            g.last = g.last and g.last:gsub("%d+ Souls?$", cut)
        end
        G.alert("matchgoal", "Match goal " .. line)
    elseif line then G.notice("records", "Black Ledger: match goal " .. line .. ".") end
    if frame:IsShown() then refresh() end
end
-- Every second inside a battleground.
function G.mgTick()
    if G.practice or not db or not G.mgInside() then
        if G.mgIn then
            G.mgIn = nil
            if not G.practice and db then ns.matchGoal(db).run = nil end   -- you left: before the end, it pays nothing
        end
        return
    end
    if not G.miOn("matchgoal") then return end
    G.mgIn = true
    local g = ns.matchGoal(db)
    local over = G.mgIsOver()
    if g.run and g.run.over then
        if over then return end
        g.run = nil   -- straight into another match
    end
    local r = ns.matchSecond(db, G.zoneName(), G.serverNow(), G.inCombat, G.miPlayer(UnitIsAFK))
    if not over then return end
    local row = G.mgRow(r.goal)
    if not row then return end
    pcall(G.capMatch)   -- the cap bonus is settled first. It pays once a match, whoever asks
    if r.goal or G.handsOn() then G.mgTell(ns.matchOver(db, row, G.serverNow(), G.handsOn())) else r.over = true end
end
-- On Battlegrounds, above the jobs.
function G.mgScreen(rows, go)
    if not G.miOn("matchgoal") then return end
    local g, now = ns.matchGoal(db), G.serverNow()
    rows[#rows+1] = ("Match goal, %s, %d of %d today:"):format(ns.plural(ns.pveNum(db, "goalsouls"), "Soul"), ns.pvePaid(db, ns.MATCH_PAY, now), ns.pveNum(db, "goalday"))
    if G.handsOn() then
        for _, k in ipairs(ns.MATCH_GOALS) do rows[#rows+1] = "  " .. ns.matchText(db, k) end
        rows[#rows+1] = "  All three count, and one pays. Stay to the end"
    elseif G.mgInside() then
        local goal = g.run and g.run.goal
        rows[#rows+1] = goal and ("  %s. Stay to the end"):format(ns.matchText(db, goal)) or "  No goal in this match. Pick one before the next"
    else
        for _, k in ipairs(ns.MATCH_GOALS) do
            local line = (g.pick == k and "[x] " or "[  ] ") .. ns.matchText(db, k)
            rows[#rows+1] = "\226\128\162 " .. line
            go[line] = function() G.pveDo(G.mgPick, k) end
        end
    end
    if g.last then rows[#rows+1] = "  Last match: " .. g.last end
    rows[#rows+1] = ""
end
function G.mgCmd(rest)
    G.miNeed("matchgoal")
    local goal = tostring(rest or ""):match("%a+")
    if goal and not G.handsOn() then return G.mgPick(goal) end
    G.openView("battlegrounds")
    if G.handsOn() then return "Hands-free is on: all three goals count, and one pays" end
    local g = ns.matchGoal(db)
    return g.pick and "Your goal: " .. ns.matchText(db, g.pick) or "Pick a goal for your next match"
end

-- Practice. Everything is a practice record: nothing pays, nothing leaves the addon. --------------------------------------
function G.practiceMission()
    local P, step, n = G.practiceStep("mission", ns.PRACTICE_MISSION, G.miOn("warmissions"), "War missions")
    if not P then return false, step end
    if step ~= "pick" and not P.miZone then P.steps.mission.n = 0; return false, "Type /bl practice mission again to start from the pick." end
    local now, line, before = G.serverNow(), nil, ns.souls(db).held
    local function fresh() ns.pvePart(db, "paid").mission = nil; ns.missionClear(db) end   -- as if it were the next day
    local function kill(name) local ok, why = G.practiceEnemy(name); if ok then ok, why = G.practiceKill() end; assert(ok, why) end
    if step == "pick" then
        P.miZone = G.zoneName() ~= "" and G.zoneName() or "Arathi Highlands"
        fresh()
        G.miPick("strike")
        line = ("the War Room had three missions. You picked Strike: %d kills in %s"):format(ns.missionNeed(db, "strike"), P.miZone)
    elseif step == "kill" then
        kill("dawnbrand")
        line = ("you killed Dawnbrand. %d of %d"):format(ns.missionAt(db), ns.missionNeed(db, "strike"))
    elseif step == "same" then
        kill("dawnbrand")
        line = ("Dawnbrand again. The same enemy counts once, so it stays at %d. A begun mission cannot be changed today"):format(ns.missionAt(db))
    elseif step == "done" then
        for _, name in ipairs({"Stillwater", "Emberlock", "Ashmane", "Goldmere", "Whitlock", "Fairwind", "Longmarch"}) do G.miAdd("strike", ns.mission(db).zone, name) end
        line = ("the last kill. The mission paid %s. New missions at %s"):format(ns.plural(ns.souls(db).held - before, "Soul"), ns.dayTurn(G.serverNow()))
    elseif step == "hold" then
        fresh(); G.miPick("hold")
        for _ = 1, ns.missionNeed(db, "hold") do G.miAdd("hold", P.miZone) end
        line = ("the next day: Hold. You stood your minutes on a ground. It paid %s"):format(ns.plural(ns.souls(db).held - before, "Soul"))
    else
        fresh(); G.miPick("scout")
        for i = 1, ns.missionNeed(db, "scout") do G.miAdd("scout", P.miZone, "Practice" .. ("abcdefghijklmnopqrst"):sub(i, i)) end
        line = ("another day: Scout. You spotted enough different enemies. It paid %s"):format(ns.plural(ns.souls(db).held - before, "Soul"))
    end
    G.openView("warroom")
    refresh()
    return G.practiceTold("mission", n, #ns.PRACTICE_MISSION, line)
end
function G.practiceTrespass()
    local P, step, n = G.practiceStep("trespass", ns.PRACTICE_TRESPASS, G.miOn("trespass"), "Trespass")
    if not P then return false, step end
    local now, line, before = G.serverNow(), nil, ns.souls(db).held
    local function look(s) G.tpHear(ns.trespassLook(db, now, s)) end
    local function live(town)
        look({town = town})
        local c = ns.trespass(db, now).clock
        if c then c.secs = ns.pveNum(db, "trespassminutes") * 60; look({town = town}) end
    end
    if step == "walk" then
        local paid = ns.pvePart(db, "paid")
        paid.trespass1, paid.trespass2, paid.trespass3 = nil, nil, nil
        ns.pvePart(db, "trespass").day = nil
        look({town = "Stormwind City"})
        local c = ns.trespass(db, now).clock
        c.secs, c.at = 40, now
        line = "you walked into Stormwind City, flagged. The War tracker counts your 2 minutes"
    elseif step == "live" then
        live("Stormwind City")
        line = ("you lived. The first town paid %s"):format(ns.plural(ns.souls(db).held - before, "Soul"))
    elseif step == "die" then
        look({town = "Darnassus"}); look({dead = true})
        line = "you died in Darnassus. That town is closed today, and Stormwind City stays done"
    elseif step == "second" then
        live("Ironforge")
        line = ("Ironforge is done. The second town paid %s"):format(ns.plural(ns.souls(db).held - before, "Soul"))
    else
        live("Practice Town")
        line = ("the third town paid %s. That is all for today"):format(ns.plural(ns.souls(db).held - before, "Soul"))
    end
    G.openView("warroom")
    refresh()
    return G.practiceTold("trespass", n, #ns.PRACTICE_TRESPASS, line)
end
function G.practiceGoal()
    local P, step, n = G.practiceStep("goal", ns.PRACTICE_GOAL, G.miOn("matchgoal"), "Match goal")
    if not P then return false, step end
    local g, now, line, before = ns.matchGoal(db), G.serverNow(), nil, ns.souls(db).held
    P.mgRuns = P.mgRuns or 0
    local function match(goal, row, cap)
        P.mgRuns = P.mgRuns + 1
        g.pick, g.run = goal, nil
        local r = ns.matchSecond(db, "Warsong Gulch", now)
        r.at, r.fight, r.cap = now + P.mgRuns, 300, cap
        G.mgTell(ns.matchOver(db, row, now))
        g.run = nil
        return ns.plural(ns.souls(db).held - before, "Soul")
    end
    if step == "pick" then
        ns.pvePart(db, "paid").matchgoal = nil
        g.pick, g.run, g.last = nil, nil, nil
        if G.mgInside() then g.pick = "kills" else G.mgPick("kills") end
        line = "you picked " .. ns.matchText(db, "kills") .. " on Battlegrounds"
    elseif step == "met" then
        line = "the match is lost, but your goal is met. It paid " .. match("kills", {kb = 20, hk = 30, deaths = 9})
    elseif step == "few" then
        match("deaths", {kb = 0, hk = 0, deaths = 0})
        line = "no deaths, but no honorable kills either. Standing still pays nothing"
    elseif step == "cap" then
        match("honor", {kb = 0, hk = 40, deaths = 2}, true)
        line = "met, but the weekly cap bonus already paid this match"
    else
        for _ = 1, ns.pveNum(db, "goalday") do match("honor", {kb = 0, hk = 40, deaths = 2}) end
        line = ("more matches: %d of %d paid today. The rest pay nothing until %s"):format(ns.pvePaid(db, ns.MATCH_PAY, now), ns.pveNum(db, "goalday"), ns.dayTurn(now))
    end
    G.openView("battlegrounds")
    refresh()
    return G.practiceTold("goal", n, #ns.PRACTICE_GOAL, line)
end
