local addonName, ns = ...
setfenv(1, ns.panelEnv)

-- The Black Ledger panel: your own time (0.194.0, OwnTime.lua). Function definitions only. See PanelStart.lua.
-- The Reaping: a box, one tracker and lines on the Leaderboard. Rested Souls: a line of the splash and of the Souls tracker.

function G.reapOn() return db ~= nil and db.ui ~= nil and me ~= nil and G.featureOn("reaping") or false end
function G.reapNow() return G.reapOn() and ns.reapLive(db, G.serverNow()) or nil end
function G.reapActing() return G.practice ~= nil and G.practice.acting ~= nil end
function G.reapClock(r)
    local left = math.max(0, r.ends - G.serverNow())
    return left < 60 and ("%d s left"):format(left) or ("%d min left"):format(math.ceil(left / 60))
end
function G.reapDraw()
    if G.drawTracker then pcall(G.drawTracker, "reaping") end
    if G.boxIs("reaping") then pcall(G.boxFill) end
    if G.nav and G.nav.view == "standings" and frame:IsShown() then pcall(refresh) end
end

-- Start, join, stop -----------------------------------------------------------------------------------------------------------
-- yield: one that started by itself makes way for the group's.
function G.reapReady(yield)
    assert(G.reapOn(), "The Reaping is off in Settings, Feature switches")
    G.reapCheck()
    if yield and G.reapAlone() then G.reapOver(true) end
    local r = G.reapNow()
    assert(not r, r and "Your Reaping is running: " .. G.reapClock(r) or "")
end
function G.reapAlone() local r = G.reapNow(); return r ~= nil and r.auto == true end
function G.reapGo(group)
    if group then
        assert(G.groupSize() > 1, "You are in no group")
        assert(not G.instanceKind(), "Messages are held in here. Start it with the group outside")
    end
    G.reapReady(group)
    local r = ns.reapStart(db, G.serverNow())
    if group and not G.practice then G.groupSay("reap", ns.reapText(r.start)) end
    G.reapDraw()
    return "The Reaping has begun. You have 30 minutes" .. (group and ", and your group is asked" or "")
end
function G.reapJoin()
    local a, now = G.reapAsk, G.serverNow()
    assert(a and now - a.start <= ns.REAP_JOIN, "No group start to join. Start your own")
    G.reapReady(true)
    ns.reapStart(db, now, math.min(a.start, now))
    G.reapAsk = nil
    G.askDone("reaping")
    G.reapDraw()
    return "You reap with " .. a.by .. ". Your score is your own"
end
function G.reapStop()
    assert(G.reapNow(), "No Reaping is running")
    return ns.reapWords(G.reapOver(true))
end
-- quiet: the member stopped it, so the answer is in chat already.
function G.reapOver(quiet)
    local auto = (ns.reaping(db).now or {}).auto
    local o = ns.reapEnd(db, G.serverNow(), G.soulsOn())
    if not o then return nil end
    if auto and not (o.first or o.beat) then quiet = true end   -- one you did not start only speaks up for a new best
    if o.souls > 0 then G.addSouls(o.souls) end
    if not quiet or o.souls > 0 then G.alert("reaping", ns.reapWords(o), {subject = "reap" .. o.start}) end
    G.reapDraw()
    return o
end
function G.reapCheck()
    local r = ns.reaping(db).now
    if r and G.serverNow() >= r.ends then return G.reapOver() end
end
-- A member of the group started one.
function G.reapHeard(text, sender)
    local start = ns.reapRead(text)
    if not (start and db and me) then return nil end
    local by = ns.shortName(sender)
    if ns.sameName(by, ns.shortName(me)) then G.groupBook().out.reap = nil return "reap" end
    if not (G.reapOn() and roster[by]) or math.abs(G.serverNow() - start) > ns.REAP_JOIN or G.reapNow() and not G.reapAlone() then return "reap" end
    if G.reapAsk and G.reapAsk.by == by and G.reapAsk.start == start then return "reap" end
    G.reapAsk = {by = by, start = start}
    if G.handsOn() and pcall(G.reapJoin) then
        ns.reaping(db).now.auto = "group"
        return "reap"
    end
    local line = by .. " starts The Reaping with the group"
    G.alert("reapask", line .. ". /bl reap join", {subject = by .. start})
    if ns.alertConf(db.ui, "reapask").on and not G.inCombat then
        G.askOne({key = "reaping", title = "The Reaping", line = line, buttons = {{"Join", function() return G.reapJoin() end}, {"Not now", function() G.reapAsk = nil; return "You sit this one out" end}}})
    end
    return "reap"
end

-- What counts ------------------------------------------------------------------------------------------------------------------
function G.reapDeed(kind, id)
    if not G.reapOn() or G.reapActing() then return 0 end
    if not G.practice then G.handsReap(kind) end
    local n = ns.reapDeed(db, kind, id, G.serverNow())
    if n > 0 then G.reapDraw() end
    return n
end
-- An enemy who already paid you five times today counts for nothing here either.
function G.reapKill(victim) return victim and not ns.soulsShut and G.reapDeed("kill", victim) or 0 end
function G.reapQuest(id) return not G.practice and G.readable(id) and id and G.reapDeed("quest", id) or 0 end
function G.reapRare(name) return G.readable(name) and type(name) == "string" and G.reapDeed("rare", name) or 0 end
-- Only what the game itself said died, in a dungeon. A boss marked by hand counts for nothing.
function G.reapBoss(name)
    local a = db and ns.runs(db).active
    return G.reapGame and a and a.kind == "party" and G.reapDeed("boss", name) or 0
end

-- The box ------------------------------------------------------------------------------------------------------------------------
function G.reapRules()
    local function n(k) return ns.pveNum(db, "reap-" .. k) end
    return ("30 minutes. Quest %d, honorable kill %d, rare %d, dungeon boss %d"):format(n("quest"), n("kill"), n("rare"), n("boss"))
end
function G.reapBest()
    local best = ns.reaping(db).best
    if not best then return "Your first score sets your best" end
    local goal, souls = ns.reapGoal(db, G.serverNow())
    if goal and G.soulsOn() then return ("Your best is %d. Reach %d for %s"):format(best, goal, ns.plural(souls, "Soul")) end
    return ("Your best is %d"):format(best) .. (souls > 0 and G.soulsOn() and ". Today's Souls are paid" or "")
end
function G.reapParts(r) return ("Quests %d, kills %d, rares %d, bosses %d"):format(r.n.quest, r.n.kill, r.n.rare, r.n.boss) end
function G.reapBox()
    assert(G.reapOn(), "The Reaping is off in Settings, Feature switches")
    return G.pveBox({key = "reaping", title = "The Reaping", line = function() return G.reapRules() end, rows = function()
        local r, same = G.reapNow(), ns.pveNum(db, "reap-same")
        local gold, dim = {.94, .84, .56}, {.66, .61, .54}
        if r then
            return {{text = ("Score %d, %s"):format(r.score, G.reapClock(r)), color = gold}, {text = G.reapParts(r)}, {text = G.reapBest()},
                {buttons = {{"Stop early", function() return G.reapStop() end, false, false, "Your score so far counts."}}}}
        end
        local btns = {{"Start alone", function() return G.reapGo() end, false, false, "Your 30 minutes begin now."}}
        if G.groupSize() > 1 then btns[2] = {"Start with group", function() return G.reapGo(true) end, false, false, "Your group is asked to start with you."} end
        return {{text = G.reapBest(), color = gold}, {text = "A boss, a rare or a quest counts once. Target the enemies you kill", color = dim},
            {text = ("The same enemy counts %s"):format(same == 1 and "once" or same .. " times"), color = dim}, {buttons = btns}}
    end})
end
function G.reapTrackRows()
    local r = G.reapNow()
    if not r then return {} end
    return {{("Score %d, %s"):format(r.score, G.reapClock(r)), "gold", "reaping", "Open"}, {G.reapParts(r)}, {G.reapBest()}}
end

-- The Leaderboard ----------------------------------------------------------------------------------------------------------------
function G.reapStand(rows)
    if not G.reapOn() then return end
    local at
    for i, r in ipairs(rows) do if r == "Run of the week:" then at = i end end
    if not at then return end
    local now, add = G.serverNow(), {"The Reaping, this week's best scores:"}
    for _, x in ipairs(ns.reapBoard(db, now)) do
        if #add <= 5 and roster[x.by] then add[#add+1] = ("  %d. %s - %d"):format(#add, safeText(x.by), x.score) end
    end
    if #add == 1 then add[2] = "  nobody yet" end
    local week = ns.reapWeek(db, now)
    add[#add+1] = "  " .. (week > 0 and ("You this week: %d%s. "):format(week, db.ui.standings and "" or ", not shared") or "") .. G.reapBest()
    add[#add+1] = "\226\128\162 Open The Reaping"
    add[#add+1] = ""
    for i, r in ipairs(add) do table.insert(rows, at + i - 1, r) end
end
function G.reapStandLink(line) return tostring(line):find("Open The Reaping", 1, true) and G.reapBox or nil end
-- The guild hears this week's best of a member who appears on the Leaderboard, outside instances only. Turning that off,
-- at any time, takes the score back.
function G.reapShare(now)
    if G.ntHeld() or G.reapSentAt and math.abs(time() - G.reapSentAt) < 10 and not G.practice then return end
    local b, week = ns.reaping(db), ns.weekKey(now)
    local want = db.ui.standings and math.min(ns.REAP_TOP, ns.reapWeek(db, now)) or 0
    local have = b.sent and b.sent.week == week and b.sent.score or 0
    if want == have then return end
    G.reapSentAt = time()
    if pcall(G.pvePost, "udl.reap", {week = week, score = want}) then b.sent = {week = week, score = want} end
end
function G.reapNews() end

-- Rested Souls -------------------------------------------------------------------------------------------------------------------
function G.restOn() return db ~= nil and db.ui ~= nil and me ~= nil and G.featureOn("restedsouls") and G.soulsOn() or false end
function ns.restBook() if G.restOn() and not G.reapActing() then return db, G.serverNow() end end
function G.restLive()
    if not G.restOn() then return nil end
    if not G.practice then G.restRead() end
    local left, secs = ns.restLeft(db, G.serverNow())
    if left > 0 then return left, secs end
end
-- Once for each login: how long was this character away? The splash's stamp serves until there is one in server time.
function G.restRead()
    if G.restDone == db then return end
    G.restDone = db
    local seen = G.spAwaySince
    if seen == nil then seen = ns.splashConf(db.ui).seenAt end
    ns.restLogin(db, G.serverNow(), seen or nil)
end
function G.restLine()
    local left, secs = G.restLive()
    if not left then return nil end
    return {("Rested: %d more each time, %d left, %d min"):format(math.min(left, ns.pveNum(db, "rest-souls")), left, math.ceil(secs / 60)), "gold"}
end
function G.restSplash() return G.restLive() and {hours = ns.pveNum(db, "rest-hours")} or nil end

-- Every second -------------------------------------------------------------------------------------------------------------------
function G.ownTick()
    if not (db and db.ui and me) then return end
    if not G.practice then G.restRead(); ns.restSeen(db, G.serverNow()) end
    if not G.reapOn() then return end
    G.reapCheck()
    local out = G.gp and G.gp.out.reap
    if out then
        -- Said again until the game hands it back, and dropped once it is too late to join.
        if G.serverNow() - (ns.reapRead(out.text) or 0) > ns.REAP_JOIN then G.gp.out.reap = nil else G.groupPump() end
    end
    if G.reapNow() and G.boxIs("reaping") then pcall(G.boxFill) end
    G.reapShare(G.serverNow())
end

function G.reapCmd(rest)
    local word = tostring(rest or ""):lower():match("^%s*(.-)%s*$")
    if word == "start" then return G.reapGo() elseif word == "group" then return G.reapGo(true)
    elseif word == "join" then return G.reapJoin() elseif word == "stop" then return G.reapStop() end
    G.reapBox()
    return ""
end

-- Practice ------------------------------------------------------------------------------------------------------------------------
function G.practiceReaping()
    local P, step, n = G.practiceStep("reaping", ns.PRACTICE_REAPING, G.reapOn(), "The Reaping")
    if not P then return false, step end
    local mate, b, now, line = ns.practiceMate(P.as.name), ns.reaping(db), G.serverNow(), nil
    local function deeds(from)
        if not G.reapNow() then b.now = nil; ns.reapStart(db, now) end
        for i = 1, from do ns.reapDeed(db, "quest", "practice" .. from .. i, now) end
        for _ = 1, 3 do ns.reapDeed(db, "kill", "Dawnbrand", now) end
        ns.reapDeed(db, "rare", "Practice rare", now); ns.reapDeed(db, "boss", "Practice boss", now)
    end
    local function over() if b.now then b.now.start, b.now.ends = now - ns.REAP_LENGTH, now end return G.reapOver() end
    if step == "ask" then
        b.now, b.best, b.week, b.quests, G.reapAsk = nil, nil, nil, {}, nil
        ns.pvePart(db, "paid").reaping = nil
        G.reapHeard(ns.reapText(now), mate)
        line = mate .. " starts one with the group. Join, or wait for the next step"
    elseif step == "score" then
        G.askDone("reaping")
        deeds(1)
        G.reapBox()
        line = ("your score is %d. The third kill of the same enemy did not count"):format(b.now.score)
    elseif step == "first" then
        if not b.now then b.best = nil; deeds(1) end
        line = ("the time is up. %d points are your best now, and the first pays nothing"):format(over().score)
    elseif step == "beat" then
        if not b.best then b.best = 11 end
        ns.pvePart(db, "paid").reaping = nil
        b.now, b.quests = nil, {}
        deeds(math.max(4, b.best))
        local o = over()
        line = ("%d points beat your best of %d and pay %d Souls. Once a day"):format(o.score, o.old, o.souls)
    else
        db.ui.standings = true
        G.practiceHear(mate, "udl.reap", {week = ns.weekKey(now), score = 17})
        G.practiceHear(ns.sameName(P.as.name, "Ashgrave") and "Mournel" or "Ashgrave", "udl.reap", {week = ns.weekKey(now), score = 9})
        G.reapShare(now)
        G.boxHide("reaping")
        G.openView("standings")
        line = "the Leaderboard shows this week's best scores of members who chose to appear"
    end
    G.reapDraw()
    if frame and frame:IsShown() then refresh() end
    return G.practiceTold("reaping", n, #ns.PRACTICE_REAPING, line)
end
function G.practiceRested()
    local P, step, n = G.practiceStep("rested", ns.PRACTICE_RESTED, G.restOn(), "Rested Souls")
    if not P then return false, step end
    local r, now, line = ns.rested(db), G.serverNow(), nil
    if step ~= "over" and not (step == "paid" and G.restLive()) then
        r.seen = now - ns.pveNum(db, "rest-days") * 86400
        ns.restLogin(db, now)
    end
    if step == "back" then
        pcall(G.spShow)
        line = "you come back after days away. The splash and the Souls tracker say so"
    elseif step == "paid" then
        r.last = nil
        local s = ns.souls(db)
        local had = s.held
        G.addSouls(2)
        line = ("2 Souls were paid and you got %d"):format(s.held - had)
    else
        r.till = now
        pcall(G.spHide)
        line = "the first hour is over, and Souls pay as always"
    end
    if G.drawTracker then pcall(G.drawTracker, "souls") end
    return G.practiceTold("rested", n, #ns.PRACTICE_RESTED, line)
end
