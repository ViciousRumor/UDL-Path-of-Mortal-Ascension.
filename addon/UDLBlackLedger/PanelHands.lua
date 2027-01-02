local addonName, ns = ...
setfenv(1, ns.panelEnv)

-- The Black Ledger panel: Hands-free (0.196.0, HandsFree.lua). Function definitions only. See PanelStart.lua.
function G.handsOn() return db ~= nil and db.ui ~= nil and me ~= nil and G.featureOn("handsfree") or false end

-- The list on the Waiting for you tracker. {key, title, open, till}, oldest first. It lasts until you log out.
function G.handsDraw() if G.drawTracker then pcall(G.drawTracker, "waiting") end end
function G.handsNow()
    local now, out = time(), {}
    for _, x in ipairs(G.hands or {}) do if x.till > now then out[#out+1] = x end end
    G.hands = out
    return out
end
-- title: only the question with that title, as two strangers may each have one.
function G.handsDrop(key, title)
    local list = G.handsNow()
    for i = #list, 1, -1 do if list[i].key == key and (not title or list[i].title == title) then table.remove(list, i); G.handsDraw() end end
end
-- open: a function that shows the box, and gives back nothing when it could not.
function G.handsAdd(key, title, open, keep)
    if G.practice and G.practice.catch then G.practiceCatch("A question waits: " .. tostring(title)); return nil end   -- 0.261.0: read for a practice guildmate, not asked
    if key == "wipe" or key == "pace" or key == "firsttime" then G.handsDrop(key) else G.handsDrop(key, title) end
    local list = G.handsNow()
    if #list == 0 and (G.handsTold or 0) < time() - 600 then G.handsTold = nil end
    G.handsCount = (G.handsCount or 0) + 1
    if #list >= ns.HANDS_MOST then table.remove(list, 1) end
    list[#list+1] = {key = key, id = key .. "#" .. G.handsCount, title = title, open = open, till = time() + (keep or ns.HANDS_KEEP)}
    local t = db.ui.trackers and db.ui.trackers.waiting
    if not (t and t.shown) and not G.handsTold then
        G.handsTold = time()
        print("|cffbb9a6eBlack Ledger:|r a question waits for you, no hurry. /bl waiting opens it.")
    end
    G.handsDraw()
    return list[#list]
end
function G.handsOpen(key)
    local list, x = G.handsNow(), nil
    for _, y in ipairs(list) do if not x and (not key or y.key == key or y.id == key) then x = y end end
    assert(x, "Nothing waits for you")
    assert(not G.inCombat, "Wait until the fight is over")
    local ok, box = pcall(x.open)
    assert(not ok or box, "Another box is open. Answer or close it first")
    for i = #G.handsNow(), 1, -1 do if G.hands[i] == x then table.remove(G.hands, i) end end
    G.handsDraw()
    if not ok then error(box, 0) end
    return ""
end
function G.handsRows(out)
    for _, x in ipairs(G.handsNow()) do out[#out+1] = {safeText(x.title), "gold", x.id, "Open"} end
    return out
end

-- The Reaping starts with the first quest or kill of the day.
function G.handsReap(kind)
    local now = G.serverNow()
    if not G.handsOn() or not G.reapOn() or (kind ~= "quest" and kind ~= "kill") or ns.pveNum(db, "reap-" .. kind) <= 0 then return end
    G.reapCheck()
    local b = ns.reaping(db)
    if b.now or b.day == ns.dayKey(now) then return end
    ns.reapStart(db, now).auto = true
    G.reapDraw()
end
-- First time here? Asked when your records hold no run and the dungeon suits your level. Records can be missing, so only you
-- say yes (0.197.0). Your no is kept for that dungeon.
function G.handsFirst()
    if not (G.handsOn() and G.featureOn("firstrun")) then return end
    local a, b = ns.runs(db).active, G.groupBook()
    if not a or b.done or b.myFirst or b.handsFirst == a.start or #(a.bosses or {}) > 0 or not ns.DUNGEON_BOSSES[ns.placeKey(a.place)] then return end
    if not ns.medalWorth(a.place, G.mdLevel()) or #G.groupGuildmates() == 0 and not (G.practice and G.practice.party) then return end
    local place, no = ns.placeKey(a.place), ns.pvePart(db, "firstno")
    if no[place] or not ns.firstOK(db, me, {kind = "here", place = place}, ns.runBegan(db, a.place, a.start, a.bosses) - 60, true) then return end
    b.handsFirst = a.start
    local runStart = a.start
    G.askOne({key = "firsttime", title = "First time in " .. place .. "?", line = "Yes earns your group Souls at the last boss", buttons = {
        {"Yes", function()
            local cur = ns.runs(db).active
            if not (cur and cur.start == runStart and ns.placeKey(cur.place) == place) then G.askDone("firsttime"); return "That run has ended" end
            local said = b.myFirst and "Ticked already" or G.firstTick("here"); G.askDone("firsttime"); return said
        end},
        {"No", function() no[place] = true; G.askDone("firsttime"); return "Not asked here again" end}}})
end

function G.practiceHands()
    local P, step, n = G.practiceStep("handsfree", ns.PRACTICE_HANDS, G.handsOn(), "Hands-free")
    if not P then return false, step end
    local now, before, line = G.serverNow(), ns.souls(db).held, nil
    local function got() return ns.plural(ns.souls(db).held - before, "Soul") end
    if step == "mission" then
        P.miZone = G.zoneName() ~= "" and G.zoneName() or "Arathi Highlands"
        ns.pvePart(db, "paid").mission = nil
        ns.missionClear(db)
        G.miAdd("hold", P.miZone)
        for i = 1, ns.missionNeed(db, "strike") do G.miAdd("strike", P.miZone, "Practice" .. ("abcdefgh"):sub(i, i)) end
        line = "you picked no mission. A minute of Hold and every kill of Strike counted, and Strike paid " .. got()
        G.openView("warroom")
    elseif step == "goal" then
        ns.pvePart(db, "paid").matchgoal = nil
        local g = ns.matchGoal(db)
        g.pick, g.run = nil, nil
        ns.matchSecond(db, "Warsong Gulch", now).fight = 300
        G.mgTell(ns.matchOver(db, {kb = 0, hk = 30, deaths = 9}, now, true))
        g.run = nil
        line = "you picked no goal, and the match met one: " .. ns.matchText(db, "honor") .. ". It paid " .. got()
    elseif step == "reaping" then
        local b = ns.reaping(db)
        b.now, b.day = nil, nil
        G.handsReap("quest")
        ns.reapDeed(db, "quest", "practicehands" .. now, now)
        G.reapDraw()
        line = "your first quest of the day started The Reaping. The score is on its tracker"
    elseif step == "list" then
        G.askOne({key = "handsample", title = "Word of thanks", line = "Practice: thank one person", buttons = {
            {"Thank them", function() G.askDone("handsample"); return "Nobody hears it, this is practice" end}, {"Not now", function() G.askDone("handsample"); return "Nothing was sent" end}}})
        line = "a question waits on Waiting for you. No box opened"
    else
        G.handsOpen(G.hands and G.hands[1] and G.hands[1].key == "handsample" and "handsample" or nil)
        line = "you opened it when it suited you"
    end
    if frame and frame:IsShown() then refresh() end
    return G.practiceTold("handsfree", n, #ns.PRACTICE_HANDS, line)
end

-- Fewer clicks (0.199.0) ------------------------------------------------------------------------------------------------------
-- Waiting for you: questions first, then proof to send, events to answer and the count of each screen. Each has Open.
function G.waitRows()
    local out = {}
    pcall(G.waitActs, out)
    G.handsRows(out)
    pcall(G.waitProofs, out)
    pcall(G.waitReport, out)
    local ok, all = pcall(G.waitEvents, out)
    local ok2, polls = pcall(G.waitPolls, out)
    for _, r in ipairs(G.waitCounts(ok and all, ok2 and polls)) do out[#out+1] = r end
    return out
end
-- all: every open event has its own line, so the Calendar needs no count.
function G.waitCounts(all, polls)
    local out = {}
    local hide = ns.stream and ns.stream.on and ns.STREAM_HIDDEN or nil
    for key, n in pairs(G.counts or {}) do
        local c = cards[key]
        if c and c:IsShown() and not (hide and hide[key]) and not (all and key == "calendar" or polls and key == "polls") then
            local title = c.titleText and c.titleText:GetText() or key
            out[#out+1] = {("%s: %d"):format(title, n), nil, "view:" .. key, "Open", tip = "Opens the screen", card = {name = title, chip = tostring(n)}}
        end
    end
    table.sort(out, function(a, b) return a[1] < b[1] end)
    return out
end
-- Oaths on your Path with proof saved this week and not sent, or with more proof asked for.
function G.waitProofs(out)
    if ns.stream and ns.stream.on and ns.STREAM_HIDDEN and ns.STREAM_HIDDEN.evidence then return end
    if not (db.path and G.featureOn("prooflines")) then return end
    local rank = G.pathRank()
    if rank == "Recruit" then return end
    local fresh, n = {}, 0
    for _, r in ipairs(ns.proofs(db)) do if r.questId and r.state == "Captured" and time() - (r.at or 0) < ns.WAIT_PROOF then fresh[r.questId] = true end end
    for _, id in ipairs(db.path.quests or {}) do
        local j, q = db.judgments and db.judgments[id], ns.catalog[id]
        if n < ns.WAIT_LINES and q and (fresh[id] or j and j.status == "Revision required") then
            local st = G.deedStateOf(id)
            -- An Oath the addon counts waits until its count is full.
            local have, need = (ns.oathProgress(db, id, db.path.storedAt or 0) or ""):match(": (%d+) of (%d+)$")
            if st == "Revision asked" or st == "Proof taken" and not (have and tonumber(have) < tonumber(need)) then
                n = n + 1
                out[#out+1] = {(st == "Proof taken" and "Send proof: " or "More proof: ") .. safeText(q.name), st ~= "Proof taken" and "red" or "gold", "deed:" .. id, "Open",
                    tip = st == "Proof taken" and "Opens its evidence page. Send it once the whole Oath is done" or "Inner Council asks for more. Opens its evidence page"}
            end
        end
    end
end
function G.waitWhen(at)
    if type(at) ~= "string" then return "" end
    return at:sub(1, 10) == G.today() and ("Today " .. at:sub(12, 16)) or ns.displayDate(at, true)
end
-- Gives back true when every event you have not answered is listed.
function G.waitEvents(out)
    if not G.featureOn("eventlines") then return false end
    local now, mine, n, more = G.realmNow(), tostring(me):lower(), 0, false
    local again = {}
    for _, x in ipairs(G.handsNow()) do if x.event then again[x.event] = true end end
    for _, e in ipairs(ns.upcomingEvents(db, now)) do
        if not e.cancelled and type(e.startsAt) == "string" and e.startsAt >= now and not again[e.id] and not ns.sameName(e.organizer, me) and not (db.signups and db.signups[e.id] and db.signups[e.id][mine]) then
            n = n + 1
            if n <= ns.WAIT_LINES then out[#out+1] = {G.waitWhen(e.startsAt) .. ": " .. safeText(e.title), "gold", "event:" .. e.id, "Open", tip = "Asks Coming, Tentative or Decline"}
            else more = true end
        end
    end
    return not more
end
-- The button of a line. key: view:screen, deed:Oath, event:id, or a waiting question. None: the first line.
function G.waitOpen(key)
    if not key then for _, r in ipairs(G.waitRows()) do key = key or r[3] end end
    assert(key, "Nothing waits for you")
    local kind, id = tostring(key):match("^(%a+):(.+)$")
    if kind == "view" then G.openView(id) return "" end
    if kind == "deed" then return G.waitDeed(id) end
    if kind == "event" then return G.waitEvent(id) end
    if kind == "poll" then return G.waitPoll(id) end
    if kind == "call" then return G.imComing(id) end
    if kind == "act" then G.sacrifice(); G.handsDraw() return "" end
    return G.handsOpen(key)
end
function G.waitDeed(id)
    for i, q in ipairs(db.path and db.path.quests or {}) do
        if q == id then selected = i; G.openView("evidence"); return "Add what is missing, then select Send evidence" end
    end
    error("This Oath is not on your Path", 0)
end
function G.waitEvent(id)
    assert(not G.inCombat, "Wait until the fight is over")
    local function live()
        local e = db.events and db.events[id]
        return e and not e.cancelled and e or nil
    end
    assert(live(), "This event is gone")
    local e = live()
    local function say(word) return function() local x = live(); assert(x, "This event is gone"); return G.signUp(word, x) end end
    return G.pveBox({key = "eventanswer", title = safeText(e.title), line = safeText(("%s%s, %s"):format(G.waitWhen(e.startsAt), G.ownText(e.startsAt), tostring(e.place))), rows = function()
        local x = live()
        if not x then return nil end
        return {{text = ns.eventRoster(db, x).confirmed .. " signed up", buttons = {{"Role: " .. ns.SIGNUP_ROLES[G.signRole()], G.signRoleNext}}},
            {buttons = {{"Coming", say("Coming"), true}, {"Tentative", say("Tentative"), true}, {"Decline", say("Declined"), true}}}}
    end})
end
-- The role you sign up as, remembered.
function G.signRole()
    if not G.role then
        G.role = 3
        for i, r in ipairs(ns.SIGNUP_ROLES) do if r == db.ui.defaultRole then G.role = i end end
    end
    return G.role
end
function G.signRoleNext()
    G.setRole(ns.SIGNUP_ROLES[G.signRole() % #ns.SIGNUP_ROLES + 1])
end
-- Your last pace, sent to a new group. How long you can stay is never sent by itself: it may not be true tonight.
function G.paceSame()
    local i = tonumber(db.ui.lastPace)
    if not (i and ns.PACES[i] and G.featureOn("samepace") and G.featureOn("grouppace")) or G.groupBook().mine then return false end
    G.pacePick(i)
    G.groupBook().same = true
    return true
end
-- With the pace sent, is anything left for the box to ask?
function G.paceDone()
    return G.groupBook().same and G.groupAnswered() and (G.handsOn() or not G.featureOn("firstrun")) or false
end
-- Closing the setup with the X asks once more at the next login. Closed again, the recommended setup turns on.
function G.setupBest()
    local r = G.featureOn("guildsetup") and db.guildSetup and ns.readSetupText(db.guildSetup.setup)
    if r then G.setupGuild(r)
    else
        ns.applySetup(db.ui, "all", "quiet", G.allTrackerKeys())
        if G.drawTrackers then G.drawTrackers() end
        if frame and frame:IsShown() then refresh() end
    end
    return r and "The guild setup is on. Run setup on Home changes it" or "The recommended setup is on: every kind of play, one tracker. Run setup on Home changes it"
end

function G.practiceClicks()
    local P, step, n = G.practiceStep("clicks", ns.PRACTICE_CLICKS, G.featureOn("eventlines") or G.featureOn("prooflines") or G.featureOn("samepace"), "Fewer clicks")
    if not P then return false, step end
    local mate, id, line = ns.practiceMate(P.as.name), "EV-practice-clicks", nil
    local other = P.as.name == "Mournel" and "Ashgrave" or "Mournel"
    if step == "event" or step == "answer" and not (db.events and db.events[id]) then
        P.party = nil
        G.groupReset()
        db.events, db.signups = db.events or {}, db.signups or {}
        db.events[id], db.signups[id] = nil, nil
        local json = ns.buildEvent({id = id, organizer = mate, kind = "Raid", place = "Molten Core", title = "Practice raid", startsAt = ns.shiftWhen(G.realmNow(), 90), size = 40, now = ns.shiftDay(G.realmNow(), -2)})
        ns.receiveCalendar(db, json, ns.decode(json), mate, me, roster)
        line = mate .. " posted a raid. Waiting for you names it, with Open"
    end
    if step == "answer" then
        G.waitEvent(id)
        line = "Open asks Coming, Tentative or Decline. The line leaves once you answer"
    elseif step == "proof" then
        local pick
        for _, q in ipairs(db.path and db.path.quests or {}) do if not pick and ns.catalog[q] and G.deedStateOf(q) == "Open" then pick = q end end
        if pick then
            local rec = ns.newProof(db, {questId = pick, questName = ns.catalog[pick].name, character = me, rank = P.as.rank}, time(), "jpg")
            ns.finishProof(db, rec.id, true)
            line = "proof is saved for " .. ns.catalog[pick].name .. ". Open on Waiting for you shows its evidence page"
        elseif P.as.rank == "Initiate" or P.as.rank == "Squire" then line = "this needs an approved Path, and yours is not approved yet"
        else line = "this needs an approved Path. Play a practice Initiate or Squire to see it" end
    elseif step == "ground" then
        P.party = nil
        G.groupReset()
        local b = ns.queueBook(db)
        b.mine, b.last = nil, "Arathi Basin"
        line = "you waited for Arathi Basin last time. One click: " .. G.qpClick()
        b.mine = nil
    elseif step == "pace" then
        P.party = {mate, other}
        G.groupReset()
        db.ui.lastPace = 2
        G.paceSame()
        G.groupBook().asked = "form"
        line = "a group formed, and your last pace went out. Current run: " .. G.paceRow(G.groupBook())
    end
    if step == "poll" then
        local json = ns.buildPoll({id = "PL-practice-clicks", question = "Which night for Onyxia?", options = "Friday, Saturday, Sunday", by = "Lichvane"})
        db.votes = db.votes or {}
        db.votes["PL-practice-clicks"] = nil
        ns.receiveCommunity(db, json, ns.decode(json), "Lichvane", me, roster)
        G.waitPoll("PL-practice-clicks")
        line = "Lichvane asks the guild. One click on an answer votes"
    elseif step == "report" then
        if G.boxHide then G.boxHide() end
        G.reportNow = true
        local got = {}
        G.waitReport(got)
        line = got[1] and "it is late in the week, and your Progress Report is not sent. Open shows it, filled in" or "this one is for Squires. Play a practice Squire to see it"
    elseif step == "loot" then
        P.party = {mate, other}
        G.groupReset()
        db.ui.lastLoot = 1
        G.lootSame()
        G.groupBook().asked = "form"
        line = "you lead a new group, and your last loot rule went out. The others still agree themselves"
    end
    G.drawTracker("waiting")
    G.groupDraw()
    G.reportNow = nil
    if frame and frame:IsShown() then refresh() end
    return G.practiceTold("clicks", n, #ns.PRACTICE_CLICKS, line)
end
function G.paceRow(b)
    local low, n = ns.paceSlowest(b.picks)
    return b.same and n < ns.PACE_SHOW and ("Yours: %s, as last time"):format(ns.PACES[b.mine]) or ns.paceLine(b.picks), low
end

-- More that works by itself (0.200.0) -----------------------------------------------------------------------------------------
-- One role for the Calendar, groups and Warbands. Flag carrier is a Warband job, kept beside it.
function G.setRole(role)
    db.ui.defaultRole, db.ui.groupRole = role, role
    G.role, G.wbRole = nil, nil
    G.saveShared()
    return role
end
function G.wbRoleNow()
    if not G.wbRole then
        local want = db.ui.wbFlag and "Flag carrier" or db.ui.defaultRole
        G.wbRole = 2
        for i, r in ipairs(ns.WARBAND_ROLES) do if r == want then G.wbRole = i end end
    end
    return ns.WARBAND_ROLES[G.wbRole]
end
function G.wbRoleNext()
    G.wbRoleNow()
    local role = ns.WARBAND_ROLES[G.wbRole % #ns.WARBAND_ROLES + 1]
    db.ui.wbFlag = role == "Flag carrier" or nil
    G.wbRole = nil
    if not db.ui.wbFlag then G.setRole(role) end
end

-- I'm ready. stay: what you said, sent again before it runs out. Only a member who is alone stays on by itself.
function G.lfgSet(on)
    local raw = tostring((G.lfgNote and G.lfgNote.GetText and G.lfgNote:GetText()) or "")
    local note = G.utf8Cut and G.utf8Cut(raw, 80, 80) or raw
    if note ~= raw and G.lfgNote and G.lfgNote.SetText then G.lfgNote:SetText(note) end
    local kind = db.ui.lfgKind or "Anything"
    courier.broadcast(ns.buildLfg(me, kind, note, on and ns.LFG_MINUTES or 0))
    db.lfgUntil = on and (time() + ns.LFG_MINUTES * 60) or nil
    db.lfgStay = on and G.featureOn("readystays") and G.groupSize() < 2 and {kind = kind, note = note} or nil
    db.lfgTold = on and {kind = kind, note = note} or nil   -- 0.255.0: what the guild holds of you
end
-- 0.255.0 (Decide 227): For changed while you are on the list. The guild is told again once For has stood still for
-- five seconds, only when it differs from what the guild holds, and with the time you have left, not a new half hour.
-- Inside an instance it waits, as the renewal does.
function G.lfgForTick()
    local at, now = G.lfgForAt, time()
    -- 0.261.0: as a practice character it goes to the practice guild, and only there.
    if not at or now - at < 5 or G.practice and not G.practiceSends() or not (db and courier and me) then return end
    local told, kind = db.lfgTold, db.ui.lfgKind or "Anything"
    if not (db.lfgUntil and db.lfgUntil > now) or told and told.kind == kind then G.lfgForAt = nil return end
    if G.instanceKind() then return end
    G.lfgForAt = nil
    local note = told and told.note or db.lfgStay and db.lfgStay.note or G.lfgNote:GetText()
    courier.broadcast(ns.buildLfg(me, kind, note, math.ceil((db.lfgUntil - now) / 60)))
    db.lfgTold = {kind = kind, note = note}
    if db.lfgStay then db.lfgStay.kind = kind end
end
function G.lfgTick()
    pcall(G.lfgForTick)
    local s, now = db and db.lfgStay, time()
    if not s or G.practice or not (courier and me) or (G.lfgTickAt or 0) > now - 5 then return end
    G.lfgTickAt = now
    if not db.lfgUntil or db.lfgUntil <= now or not G.featureOn("readystays") then db.lfgStay = nil return end
    if G.instanceKind() then return end
    if G.groupSize() > 1 then
        courier.broadcast(ns.buildLfg(me, s.kind, s.note, 0))
        db.lfgUntil, db.lfgStay, db.lfgTold = nil, nil, nil
        print("|cffbb9a6eBlack Ledger:|r you joined a group, so you are off the Looking for group list.")
    elseif db.lfgUntil - now <= ns.READY_RENEW and not (UnitIsAFK and G.readableOr(UnitIsAFK("player"))) then
        courier.broadcast(ns.buildLfg(me, s.kind, s.note, ns.LFG_MINUTES))
        db.lfgUntil = now + ns.LFG_MINUTES * 60
    else return end
    if frame:IsShown() and G.nav and G.nav.view == "lfg" then G.refreshSoon() end
end

-- What cannot wait, when its own tracker is not on screen: a sacrifice, and guildmates who call for help.
function G.waitActs(out)
    if not G.featureOn("quietacts") then return end
    local function off(key) local t = db.ui.trackers and db.ui.trackers[key]; return not (t and t.shown) end
    local kill = ns.huntPending(db, time())
    if kill then
        if off("hunt") and off("leaders") and off("bountykill") then out[#out+1] = {"Sacrifice " .. safeText(kill.name), "gold", "act:sacrifice", "Offer", tip = "Offers this kill to Myrkul"} end
    elseif off(ns.trackerHost(db.ui, "dungeon") or "dungeon") then
        local ok, p = ns.canSacrifice(db)
        local b = ok and G.sacrificeButton()
        if b then out[#out+1] = {"Sacrifice " .. safeText(p.final), "gold", "act:sacrifice", "Offer", tip = b.hint} end
    end
    if off("rescue") and G.featureOn("rescuer") then
        local n = 0
        for _, l in ipairs(G.rescueLines()) do
            if l[3] and n < 2 then n = n + 1; out[#out+1] = {"Help " .. l[1], l[2], "call:" .. l[3], "Coming", tip = "Tells them you are on your way. A waypoint points you there"} end
        end
    end
end
function G.waitReport(out)
    if ns.stream and ns.stream.on and ns.STREAM_HIDDEN and ns.STREAM_HIDDEN.chronicle then return end
    if not (G.featureOn("reportline") and G.pathRank() == "Squire") or not (G.reportNow or ns.reportDue(time())) then return end
    local c = db.chronicles and db.chronicles[ns.chronicleKey(me, ns.chronicleWeek())]
    if not (c and c.delivery) then out[#out+1] = {"Progress Report: not sent", "gold", "view:chronicle", "Open", tip = "Add one line and publish"} end
end
-- Gives back true when every poll you have not answered is listed.
function G.waitPolls(out)
    if not G.featureOn("polllines") then return false end
    local n = 0
    for _, p in ipairs(ns.polls(db)) do
        if not p.closed and not G.pollMine(p) then
            n = n + 1
            if n <= ns.WAIT_LINES then out[#out+1] = {"Poll: " .. safeText(p.question), "gold", "poll:" .. p.id, "Open", tip = "Shows the answers. One click votes"} end
        end
    end
    return n <= ns.WAIT_LINES
end
function G.pollMine(p)
    local v = db.votes and db.votes[p.id] and db.votes[p.id][tostring(me):lower()]
    return v and v.choice
end
function G.pollVote(id, i)
    assert(courier, "Not ready yet. Try again in a moment.")
    local p = db.polls and db.polls[id]
    assert(p and not p.closed, "This poll is closed")
    assert(p.options[i], "Pick one of its answers")
    local prior = db.votes and db.votes[id] and db.votes[id][tostring(me):lower()]
    local json = ns.buildVote(id, me, i, nil, prior and prior.votedAt)
    local kind, why = ns.receiveCommunity(db, json, ns.decode(json), me, me, roster)
    assert(kind, why)
    assert(G.pollMine(p) == i, "Vote did not change. Try again")
    courier.broadcast(json)
    G.handsDraw()
    return "Your vote: " .. safeText(p.options[i])
end
function G.waitPoll(id)
    assert(not G.inCombat, "Wait until the fight is over")
    local p = db.polls and db.polls[id]
    assert(p and not p.closed, "This poll is closed")
    return G.pveBox({key = "pollanswer", title = "Poll by " .. safeText(p.by), line = safeText(p.question), rows = function()
        local x, rows = db.polls and db.polls[id], {}
        if not x or x.closed then return nil end
        for i, o in ipairs(x.options) do rows[i] = {buttons = {{safeText(o), function() return G.pollVote(id, i) end, true}}} end
        return rows
    end})
end
-- The leader's last rule, for a new group. Members still agree themselves.
function G.lootSame()
    local i = tonumber(db.ui.lastLoot)
    if not (i and i < ns.WAIT_RULE and ns.LOOT_RULES[i] and G.featureOn("sameloot")) or not (G.ltOn() and G.ltLeads()) or G.rlRaidRule() or G.groupBook().loot then return false end
    G.ltRule(i)
    print("|cffbb9a6eBlack Ledger:|r loot rule, as last time: " .. ns.LOOT_RULES[i].line .. ". Current run changes it.")
    return true
end
-- The Oath that needs you: more proof asked for first, then proof to send, then one still to do.
function G.nextOath()
    local best, at
    for _, id in ipairs((G.walkedPath() or {}).quests or {}) do
        local n = ns.catalog[id] and ({["Revision asked"] = 1, ["Proof taken"] = 2, ["Open"] = 3, ["Rejected"] = 4})[G.deedStateOf(id)]
        if n and (not at or n < at) then best, at = ns.catalog[id].name, n end
    end
    return best
end
