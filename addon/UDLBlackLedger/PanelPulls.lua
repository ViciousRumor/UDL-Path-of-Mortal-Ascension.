local addonName, ns = ...
setfenv(1, ns.panelEnv)
-- Between pulls (Pulls.lua, 0.185.0) -----------------------------------------------------------------------------------------
function G.bpOn(key) return db and db.ui and me and G.featureOn(key) or false end
function G.bpBook() G.bp = G.bp or {holds = {}}; return G.bp end
function G.bpInside() local kind = G.instanceKind(); return G.practice and G.practice.holdInside or not G.practice and (kind == "party" or kind == "raid") or false end
-- The game's word on your role, then Your usual role in Settings, then what your class can do.
function G.bpAm(role)
    if G.practice then return G.practice.holdRole == role end
    local said = UnitGroupRolesAssigned and G.readableOr(UnitGroupRolesAssigned("player"))
    said = ({TANK = "Tank", HEALER = "Healer", DAMAGER = "Damage"})[said or ""] or db.ui.groupRole
    if said then return said == role end
    return ns.classCan(UnitClass and select(2, UnitClass("player")), role)
end

-- The game test for the three: what runs by itself, and /bl gametest pulls. ----------------------------------------------------
function G.bpTestKey() return (G.bpPull or G.rrPulling) and "bosstalk" or G.inCombat and "fight" or "group" end
-- quiet: the answer is only told when it is no.
function G.bpTestSend(key, quiet)
    local said = G.groupTestSend(key)
    local t = G.groupTry
    if said:find("blocked", 1, true) then t.done = true; if quiet then G.bpQuiet(t) end
    else t.quiet = quiet end
    return said
end
function G.bpTestCmd()
    assert(G.featureOn("gametests"), "Game tests are off in Settings, Feature switches")
    for _, a in ipairs(ns.pullsAnswers(db)) do print("|cffbb9a6eBlack Ledger:|r " .. a.name .. ": " .. a.line .. ".") end
    assert(not G.practice, "This needs the real game. Type /bl practice end first")
    if not (G.bpInside() and G.groupChannel()) then return "Type it again in a dungeon or raid, in a group" end
    G.bpArmed = {at = G.serverNow()}
    G.bpArmed[G.bpTestKey()] = true
    local said = G.bpTestSend(G.bpTestKey())
    return said .. ". Your next fight and your next boss are tried by themselves"
end
-- Once in each run, with nothing known yet, one test message goes out by itself. Then nobody has to type anything.
function G.bpAuto(now)
    local run, armed = ns.runs(db).active, G.bpArmed
    if G.practice or not G.featureOn("gametests") or not (G.bpInside() and G.groupChannel()) then return end
    if G.groupTry and not G.groupTry.done then return end
    if armed then
        local key = G.bpTestKey()
        if now - armed.at > 3600 or armed.group and armed.fight and armed.bosstalk then G.bpArmed = nil return end
        if armed[key] or key == "bosstalk" and now - (G.bpPull or G.rrPulling).at < 3 then return end
        armed[key] = true
        return G.bpTestSend(key)
    end
    if not run or G.inCombat or G.bpTried == run.start or now - run.start < 10 or not (G.bpOn("holdpull") or G.bpOn("breather")) then return end
    G.bpTried = run.start
    if ns.gameTestAnswer(db, "group") ~= nil then return end
    return G.bpTestSend("group", true)
end
function G.bpQuiet(t)
    if not t.ms then print("|cffbb9a6eBlack Ledger:|r Group messages do not arrive in here. Say hold by voice. /bl gametest pulls tries again.") end
    G.bpDraw()
end
function G.bpCheckLine()
    local function word(a) return a.ok and "work" or a.ok == false and "blocked" or "not tried" end
    local list = ns.pullsAnswers(db)
    return ("  Between pulls: hold and votes %s, boss pulls %s. Type /bl gametest pulls."):format(word(list[1]), list[2].ok and "count" or ns.gameTestAnswer(db, "bossevents") == false and "count by your target" or "not tried")
end

-- Hold the pull ----------------------------------------------------------------------------------------------------------------
-- Why a hold cannot reach the tank now, in plain words. nil: it can.
function G.bpHoldWhy()
    if G.practice then return G.practice.holdInside and "Group messages do not arrive in here. Say hold by voice" or nil end
    if not G.groupChannel() then return "Join a group first" end
    if not G.bpInside() then return nil end
    if G.chatLocked() then return "The game holds group messages now. Say hold by voice" end
    if ns.gameTestAnswer(db, "group") == false then return "Group messages do not arrive in here. Say hold by voice" end
    local key = G.bpTestKey()
    if key ~= "group" and ns.gameTestAnswer(db, key) == false then return "Group messages wait until the fight is over. Say hold by voice" end
end
function G.bpHold()
    assert(G.bpOn("holdpull"), G.pveOffLine("holdpull"))
    assert(G.bpAm("Healer"), "This key is for healers. Your usual role is in Settings, Your dungeon group")
    local b, now = G.bpBook(), G.serverNow()
    ns.holdNow(b.holds, now)
    local on = b.holds[ns.lowName(me)] == nil
    local why = G.bpHoldWhy()
    if on and why then error(why, 0) end
    if not G.practice and not why then
        local text = ns.holdText(on, now)
        local sent, no = G.groupSend(text)
        if on and not sent then error("Not sent, " .. tostring(no) .. ". Say hold by voice", 0) end
        b.sent = {text = text, at = now, key = G.bpInside() and G.bpTestKey() or nil, on = on}
    end
    ns.holdTake(b.holds, me, {at = now, on = on}, now)
    G.bpDraw()
    return on and "HOLD shows to the tank. Press again when you are ready" or "The hold is gone. The tank may pull"
end
-- The large HOLD is the tank's, or everyone's who asks for it in Settings. With its alert off, only the tracker says it.
function G.bpSees() return ns.alertConf(db.ui, "hold").on and (db.ui.holdWho == "always" or G.bpAm("Tank")) end
function G.bpHeld(name, rec)
    local b = G.bpBook()
    local what = ns.holdTake(b.holds, name, rec, G.serverNow())
    if what and G.bpSees() then
        if what == "hold" then G.alert("hold", "Hold the pull: " .. safeText(ns.shortName(name)) .. " is not ready")
        elseif #ns.holdNow(b.holds, G.serverNow()) == 0 then G.alert("hold", safeText(ns.shortName(name)) .. " is ready. Pull when you like") end
    end
    G.bpDraw()
    return what
end
-- In the look of Leader calls, one line lower, and over every window.
function G.bpHoldShow(who)
    if not G.holdFrame then
        G.holdFrame = G.leadMake("UDLBlackLedgerHold")
        G.holdFrame:SetFrameStrata("DIALOG")
        G.holdFrame:SetClampedToScreen(true)
    end
    G.leadPaint(G.holdFrame, "7", "HOLD: " .. who, 1, "crimson")
    G.holdFrame:SetAlpha(1)
    G.holdFrame:Show()
end
-- Drawn again each second while a hold stands, so it leaves by itself.
function G.bpHoldDraw()
    local names, left = {}, 0
    if G.bpOn("holdpull") then names, left = ns.holdNow(G.bpBook().holds, G.serverNow()) end
    if #names > 0 and G.bpSees() then
        G.bpHoldShow(table.concat(names, ", "))
    elseif #names == 0 and G.bpSampleUntil and time() < G.bpSampleUntil then
        G.bpHoldShow("Ashgrave")
    elseif G.holdFrame then
        G.bpSampleUntil = nil
        G.holdFrame:Hide()
    end
    return names, left
end
function G.bpDraw() pcall(G.bpHoldDraw); G.leadDraw(); G.groupDraw() end
-- The healer's button: on Leader calls outside, on the Current run tracker inside, where Leader calls does not show.
function G.bpHoldRow(what)
    if not (G.bpOn("holdpull") and G.bpAm("Healer") and (G.practice or G.groupChannel())) then return nil end
    local h, why = G.bpBook().holds[ns.lowName(me)], G.bpHoldWhy()
    if h then return {"You hold the pull", "red", what, "Go"} end
    if why then return {(why:match("(Say hold by voice)") or why), "red"} end
    return {"Hold the pull", nil, what, "Hold"}
end

-- Getting closer ---------------------------------------------------------------------------------------------------------------
-- The boss in front of you that is fighting, by the names on the guild's boss cards or the raid's own list.
function G.bpBossBy()
    local run = ns.runs(db).active
    local dungeon, e = run and ns.briefingDungeon(run.place), G.rpTonight and G.rpTonight()
    local names = e and ns.samePlace(e.place, run and run.place) and ns.eventBosses(db, e) or {}
    for _, unit in ipairs({"boss1", "target", "focus"}) do
        if UnitExists and UnitExists(unit) and not (UnitIsPlayer and G.readableOr(UnitIsPlayer(unit))) and UnitAffectingCombat and G.readableOr(UnitAffectingCombat(unit)) then
            local ok, name = pcall(UnitName, unit)
            if ok and G.readable(name) and type(name) == "string" then
                local boss = dungeon and ns.briefingMatch(db, dungeon, name)
                for _, n in ipairs(boss and {} or names) do if ns.plainName(n) == ns.plainName(name) then boss = n end end
                for _, d in ipairs(run and run.bosses or {}) do if boss and ns.plainName(d.name) == ns.plainName(boss) then boss = nil end end
                if boss then return boss end
            end
        end
    end
end
function G.bpGroupFights()
    if not UnitAffectingCombat then return false end
    local raid = IsInRaid and IsInRaid()
    for i = 1, raid and G.groupSize() or 4 do
        local unit = (raid and "raid" or "party") .. i
        if UnitExists(unit) and G.readableOr(UnitAffectingCombat(unit)) == true then return true end
    end
    return false
end
function G.bpPullStart(boss)
    if G.practice or not (db and ns.runs(db).active) or not G.bpCounts() or db.ui.pullWay == "target" then return end
    G.bpPull = {boss = G.readable(boss) and tostring(boss or "Boss") or "Boss", at = G.serverNow(), game = true}
    G.bpSeen = nil
    return G.bpPull
end
function G.bpPullEnd(won, now)
    local p, run = G.bpPull, db and ns.runs(db).active
    G.bpPull, G.bpSeen = nil, nil
    now = now or G.serverNow()
    if p and p.game and G.rrPulling then
        if G.bbPullEnd then pcall(G.bbPullEnd, p.boss, won) end
        if run and run.kind == "raid" then ns.pullAdd(db, run.place, p.boss, p.at, now, won == true) end
        G.rrPulling = nil
    end
    if won and G.gp and G.gp.breath then
        local b = G.gp.breath
        if not p or b.boss == "this boss" or ns.plainName(b.boss) == ns.plainName(p.boss) then
            G.gp.breath = nil
            if G.groupFrame and G.groupFrame:IsShown() and G.groupFrame.kind == "wipe" then G.groupFrame:Hide() end
        end
    end
    if not (p and run and G.bpCounts()) then return end
    local x = ns.pullDone(db, run, p.boss, now - p.at, won, now)
    -- Right after a boss fight the game may still hide the names of your group, so a round that cannot start is tried again.
    G.bpDue = nil
    if G.bpOn("breather") and ns.breathDue(db, x) and not G.bpRound(x.boss, x.wipes) then G.bpDue = {boss = x.boss, wipes = x.wipes, at = now} end
    G.groupDraw()
    return x
end
-- The game may not say when a boss fight starts. Then a pull is a fight with the boss in front of you.
function G.bpWatch(now)
    local run, p = ns.runs(db).active, G.bpPull
    if not run then G.bpPull, G.bpSeen = nil, nil; if not G.inCombat then G.rrPulling = nil end return end
    if G.practice or not G.bpCounts() then return end
    if p then
        if G.inCombat or G.bpGroupFights() then p.idle = nil return end
        p.idle = p.idle or now
        -- The game said when it began and forgot to say when it ended.
        if p.game then return now - p.idle >= 20 and G.bpPullEnd(false, p.idle) or nil end
        local won = false
        for _, d in ipairs(run.bosses) do won = won or ns.plainName(d.name) == ns.plainName(p.boss) end
        if db.ui.pullWay ~= "target" then G.gameNote("bossevents", false) end
        if run.kind == "raid" then ns.pullAdd(db, run.place, p.boss, p.at, now, won) end
        return G.bpPullEnd(won, now)
    end
    local boss = G.inCombat and G.bpBossBy()
    local s = G.bpSeen
    if not boss then if not G.inCombat then G.bpSeen = nil end return end
    if not s or s.boss ~= boss then G.bpSeen = {boss = boss, at = now}
    elseif now - s.at >= 5 then G.bpPull, G.bpSeen = {boss = boss, at = s.at}, nil end
end

-- The Wipe breather ------------------------------------------------------------------------------------------------------------
function G.bpRoundNow()
    local r, run = G.gp and G.gp.breath, db and ns.runs(db).active
    if not (r and G.bpOn("breather") and time() - r.at <= ns.WIPE_WINDOW and run and r.run == run.start) then return nil end
    for _, b in ipairs(run.bosses or {}) do
        if ns.plainName(type(b) == "table" and b.name or b) == ns.plainName(r.boss) then return nil end
    end
    return r
end
-- One vote for each round of wipes. The wipe it follows is the one What went wrong asks about, in the same box.
function G.bpRound(boss, wipes)
    if #G.groupMates() < ns.WIPE_VOTES - 1 then return nil end
    if not G.practice and G.bpInside() and ns.gameTestAnswer(db, "group") == false then
        G.alert("breather", ("%s on %s. Votes do not arrive in here, so talk it over"):format(ns.plural(wipes or 1, "wipe"), safeText(boss)), {subject = boss .. (wipes or 0)})
        return true
    end
    local g = G.groupBook()
    g.breath = {boss = boss, wipes = wipes, at = time(), run = (ns.runs(db).active or {}).start, votes = {}, ask = true}
    if G.featureOn("whatwrong") then
        local w = g.wipes[#g.wipes]
        if not w or time() - w.at > 60 then w = {at = time(), votes = {}}; g.wipes[#g.wipes+1] = w end
        w.joined = time()
    end
    G.bpAsk()
    return g.breath
end
function G.bpAsk()
    local r = G.bpRoundNow()
    if not (r and r.ask) or G.inCombat then return end
    r.ask = nil
    if G.handsOn() and not db.ui.groupAskOff and ns.alertConf(db.ui, "breather").on then return G.handsAdd("wipe", "What now? " .. safeText(r.boss), G.bpOpen, ns.WIPE_WINDOW) end
    if G.alert("breather", (r.wipes and ("%s on %s"):format(ns.plural(r.wipes, "wipe"), safeText(r.boss)) or "Many wipes") .. ". What now?", {subject = tostring(r.boss) .. r.at}) then return G.groupAsk("wipe") end
    -- With its alert off the vote waits on the tracker, and the box asks what went wrong alone.
    r.off = true
    if G.featureOn("whatwrong") then return G.groupAsk("wipe") end
end
function G.bpOpen()
    local r = G.bpRoundNow()
    if r then r.off = nil end
    return G.groupAsk("wipe", true)
end
-- The joined box waits for the end of the pull, so a wipe never opens one box and then another.
function G.bpWaits()
    local p, run = G.bpPull, ns.runs(db).active
    if not (p and run and G.bpOn("breather")) or not G.practice and ns.gameTestAnswer(db, "group") == false then return false end
    local x, n = ns.pullsHere(db, run)[ns.plainName(p.boss)], ns.pveNum(db, "breatherwipes")
    return ((x and x.wipes or 0) + 1) % n == 0 and G.serverNow() - p.at >= ns.PULL_LEAST
end
function G.bpVote(i)
    assert(G.bpOn("breather"), G.pveOffLine("breather"))
    local r, g = assert(G.bpRoundNow(), "There is nothing to vote on now"), G.gp
    assert(ns.BREATHS[i], "Pick 1 to 4")
    ns.groupAnswer(r.votes, g.token, i, math.max(G.groupSize(), 2))
    r.mine = i
    G.groupSay("breath", ns.breathText(g.token, i))
    G.bpTally()
    G.groupDraw()
    return "Your vote is in. Nobody sees who voted"
end
-- The answer is said once: when everyone has voted, or 20 seconds after it first stood.
function G.bpTally()
    local r = G.bpRoundNow()
    if not r or r.told then return end
    local top, _, n = ns.breathTop(r.votes)
    if not top then return end
    r.topAt = r.topAt or time()
    if n <= #G.groupMates() and time() - r.topAt < 20 then return end
    r.told = top
    G.alert("breather", "What now: " .. top, {subject = tostring(r.boss) .. r.at .. "answer"})
    return top
end
function G.bpAnswered()
    local r, w = G.bpRoundNow(), G.gp and G.gp.wipes[#G.gp.wipes]
    return (not r or r.off or r.mine ~= nil) and (not G.featureOn("whatwrong") or w ~= nil and w.mine ~= nil)
end
-- The box of What went wrong. After many wipes it asks both questions, in two even columns.
function G.bpFill(f, b, put, w)
    local r = G.bpRoundNow()
    if not r or r.off then
        for i, c in ipairs(ns.WIPE_CAUSES) do put(math.ceil(i / 2), (i - 1) % 2 + 1, 2, c, function() return G.wipeVote(i) end, true, w and w.mine == i) end
        return math.ceil(#ns.WIPE_CAUSES / 2)
    end
    f.heads = f.heads or {}
    local row, n = 0, 0
    local function head(text)
        local titleMore = math.max(0, math.ceil((tonumber((f.title:GetStringHeight())) or 0) - 18))
        local lineMore = math.max(0, math.ceil((tonumber((f.line:GetStringHeight())) or 0) - 16))
        n = n + 1
        f.heads[n] = f.heads[n] or f:CreateFontString(nil, "OVERLAY", "UDLFontNormalSmall")
        f.heads[n]:ClearAllPoints()
        f.heads[n]:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -46 - titleMore - lineMore - row * 24)
        f.heads[n]:SetText(text)
        f.heads[n]:Show()
        row = row + .75
    end
    f.title:SetText(r.wipes and ("%s on %s"):format(ns.plural(r.wipes, "wipe"), safeText(r.boss)) or "What now?")
    f.line:SetText(("Nobody sees who voted. The top answer shows with %d votes"):format(ns.WIPE_VOTES))
    if G.featureOn("whatwrong") and w then
        head("What went wrong?")
        for i, c in ipairs(ns.WIPE_CAUSES) do put(row + math.ceil(i / 2), (i - 1) % 2 + 1, 2, c, function() return G.wipeVote(i) end, G.bpAnswered, w.mine == i) end
        put(row + 3, 2, 2, "No vote", function() return "Not voted. The Current run tracker still has the vote" end, true)
        row = row + 3
        head("What now?")
    end
    for i, x in ipairs(ns.BREATHS) do put(row + math.ceil(i / 2), (i - 1) % 2 + 1, 2, x.name, function() return G.bpVote(i) end, G.bpAnswered, r.mine == i) end
    return row + 2
end

-- What the group says, and the Current run tracker's rows. ----------------------------------------------------------------------
function G.bpGroupHeard(text, sender)
    if not (db and me) then return nil end
    local mine = ns.sameName(ns.shortName(sender), ns.shortName(me))
    local h = ns.holdRead(text)
    if h then
        local b = G.bpBook()
        if mine then
            if b.sent and b.sent.text == text then if b.sent.key then G.gameNote(b.sent.key, true) end b.sent = nil end
        elseif G.bpOn("holdpull") and G.inGuild(ns.shortName(sender)) then G.bpHeld(sender, h) end
        return "hold"
    end
    local v = ns.breathRead(text)
    if not v then return nil end
    local g = G.groupBook()
    if mine then
        for k, m in pairs(g.out) do if m.text == text then g.out[k] = nil end end
    elseif G.bpOn("breather") and G.inGuild(ns.shortName(sender)) and ns.runs(db).active then
        -- Someone counted the last wipe before you did: the vote is yours too.
        local boss = not G.bpRoundNow() and (G.rrNext()) or nil
        local r = G.bpRoundNow()
        if not r then G.bpRound(boss or "this boss", nil); r = G.bpRoundNow() end
        if r then ns.groupAnswer(r.votes, v.token, v.value, math.max(G.groupSize(), 2)); G.bpTally() end
        G.groupDraw()
    end
    return "breath"
end
function G.bpTrackRows(add)
    if G.bpOn("holdpull") then
        local names, left = ns.holdNow(G.bpBook().holds, G.serverNow())
        if #names > 0 and not (#names == 1 and ns.sameName(names[1], ns.shortName(me))) then add({("Hold: %s, %s left"):format(safeText(table.concat(names, ", ")), ns.pullClock(left)), "red"}) end
        local row = (G.bpInside() or not G.featureOn("leadcalls")) and G.bpHoldRow("bphold")
        if row then add(row) end
    end
    if not G.bpOn("breather") then return end
    local run = ns.runs(db).active
    local text, color
    if run then text, color = ns.closerLine(db, run, G.bpPull, G.serverNow()) end
    if text then add({safeText(text), color}) end
    local r = G.bpRoundNow()
    if r then add({ns.breathLine(r.votes), (ns.breathTop(r.votes)) and "gold" or "red", "bpnow", r.mine and "Change" or "Vote"}) end
end
function G.bpTick()
    if not (db and db.ui and me) then return end
    local now, b = G.serverNow(), G.bpBook()
    pcall(G.bpAuto, now)
    if next(b.holds) and not (G.bpOn("holdpull") and (G.practice or G.groupChannel())) then b.holds, b.sent = {}, nil; G.bpDraw() end
    if b.sent and now - b.sent.at >= ns.HOLD_ECHO then
        local s = b.sent
        b.sent = nil
        if s.key then G.gameNote(s.key, false) end
        if s.on and b.holds[ns.lowName(me)] then
            b.holds[ns.lowName(me)] = nil
            G.alert("hold", "Your hold did not arrive. Say it by voice")
            G.bpDraw()
        end
    end
    -- The tracker drops a hold that is over by itself, so the words on the screen are looked at too.
    if next(b.holds) or G.holdFrame and G.holdFrame:IsShown() then G.bpDraw() end
    if not G.bpCounts() then return end
    pcall(G.bpWatch, now)
    local due = G.bpDue
    if due and (now - due.at > 30 or G.bpPull) then G.bpDue = nil
    elseif due and not G.inCombat and G.bpRound(due.boss, due.wipes) then G.bpDue = nil end
    if G.gp and G.gp.breath then pcall(G.bpAsk); pcall(G.bpTally) end
    if G.bpPull and (G.practice or G.instanceKind()) then G.groupDraw() end
end
function G.bpSettings()
    G.settingChoice("Show HOLD to me", "When I tank", function() db.ui.holdWho = ns.nextPick(ns.HOLD_WHO, db.ui.holdWho or "tank") end,
        function() return "A healer's Hold the pull, in the look of Leader calls", ns.pickOf(ns.HOLD_WHO, db.ui.holdWho or "tank").name end)
    G.settingChoice("Count pulls", "Automatic", function() db.ui.pullWay = ns.nextPick(ns.PULL_WAYS, db.ui.pullWay or "auto") end,
        function() return "Automatic asks the game. By my target counts fights with the boss you target", ns.pickOf(ns.PULL_WAYS, db.ui.pullWay or "auto").name end)
end

-- Practice ----------------------------------------------------------------------------------------------------------------------
function G.practiceHold()
    local P, step, n = G.practiceStep("hold", ns.PRACTICE_HOLD, G.bpOn("holdpull"), "Hold the pull")
    if not P then return false, step end
    local mate, b, now, line = ns.practiceMate(P.as.name), G.bpBook(), G.serverNow(), nil
    b.holds, b.sent, P.holdInside, P.holdRole = {}, nil, nil, "Healer"
    if step == "heal" then
        line = "you heal. Press Hold beside Hold the pull on the Leader calls tracker, type /bl hold, or set its key in the game's Keybindings"
    elseif step == "go" then
        G.bpHold()
        line = "the tank sees HOLD. Press Go, or /bl hold again, when you are ready"
    elseif step == "tank" then
        P.holdRole = "Tank"
        G.bpGroupHeard(ns.holdText(true, now), mate)
        line = "you tank and " .. mate .. " heals. HOLD stands on your screen until they press again"
    elseif step == "clear" then
        P.holdRole = "Tank"
        ns.holdTake(b.holds, mate, {at = now, on = true}, now)
        b.holds[ns.lowName(mate)].at = now - ns.HOLD_SECONDS
        line = "2 minutes went by, so the hold cleared by itself"
    else
        P.holdInside = true
        line = "you heal in a dungeon where group messages do not arrive. The button is gone and the tracker says so"
    end
    G.bpDraw()
    if frame and frame:IsShown() then refresh() end
    return G.practiceTold("hold", n, #ns.PRACTICE_HOLD, line)
end
function G.practiceBreather()
    local P, step, n = G.practiceStep("breather", ns.PRACTICE_BREATHER, G.bpOn("breather"), "Wipe breather")
    if not P then return false, step end
    local mate, line = ns.practiceMate(P.as.name), nil
    local other = P.as.name == "Mournel" and "Ashgrave" or "Mournel"
    local wipes, now = ns.pveNum(db, "breatherwipes"), G.serverNow()
    if step ~= "pull" and not (P.party and P.breatherRun) then P.steps.breather.n = 0; return false, "The practice raid is gone. Type /bl practice breather to start again." end
    local run = ns.runs(db).active
    local function pull(secs, won, at)
        G.bpPull = {boss = "Practice boss", at = (at or now) - secs}
        return G.bpPullEnd(won, at or now)
    end
    if step == "pull" then
        P.party, P.breatherRun = {mate, other}, true
        G.groupReset()
        run = ns.runStart(db, now - 1800, "Practice raid", "raid", P.party)
        ns.pvePart(db, "pulltotal")[ns.plainName("Practice raid") .. "|" .. ns.plainName("Practice boss")] = nil
        G.bpPull = {boss = "Practice boss", at = now - 95}
        line = "your first pull on the Practice boss. The Current run tracker counts it and its length"
    elseif step == "wipe" then
        pull(130, false, now - 600)
        line = "a wipe after 2:10. Between pulls you read the count, the last pull and the longest"
    elseif step == "further" then
        pull(205, false, now - 300)
        line = "the second pull took 3:25, the longest yet. The boss's health is never shown"
    elseif step == "vote" then
        for i = 3, wipes do pull(100 + i, false, now - (wipes - i) * 20) end
        G.groupHeard(ns.voteText(1, 3), mate); G.groupHeard(ns.voteText(2, 3), other)
        G.groupHeard(ns.breathText(1, 2), mate); G.groupHeard(ns.breathText(2, 2), other)
        line = ("%d wipes. One box asks what went wrong and what now. Two have voted, and your vote shows the answer"):format(wipes)
    else
        if G.groupFrame and G.groupFrame.kind == "wipe" then G.groupFrame:Hide() end
        pull(240, true)
        line = "the boss is dead, so its count leaves the tracker"
        ns.runs(db).active, P.party, P.breatherRun = nil, nil, nil
        G.groupReset()
    end
    G.groupDraw()
    if frame and frame:IsShown() then refresh() end
    return G.practiceTold("breather", n, #ns.PRACTICE_BREATHER, line)
end
