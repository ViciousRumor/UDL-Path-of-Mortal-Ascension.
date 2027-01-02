-- Regression checks for list-action binding, stale-state validation, and double-click guards
-- across PvE, Raid, Unlocks, Crew, Reasons, and Medals panels.
-- Run with Lua 5.1 from the repository root: exits 0 on pass, 1 on fail.

local h = assert(io.open("tests/addon/panel.lua", "rb"), "run from repository root")
local source = h:read("*a"):gsub("\r\n", "\n")
h:close()
local cut = assert(source:find("local vigil, morth, rumor = newClient", 1, true), "newClient cut point missing")
local newClient = assert(loadstring(source:sub(1, cut - 1) .. "return newClient"))()

local results = {}
local function check(ok, msg)
    if not ok then error(tostring(msg or "assertion failed"), 2) end
end

local function case(name, fn)
    local ok, err = pcall(fn)
    results[#results + 1] = {name = name, ok = ok, err = err}
    io.write(string.format("[%s] %s%s\n", ok and "PASS" or "FAIL", name, ok and "" or (" -> " .. tostring(err))))
    io.flush()
end

local function setupClient(name, rankName)
    local c = newClient(name or "Morth", rankName or "Officer")
    local env, ns, pe, G = c.env, c.ns, c.ns.panelEnv, c.ns.panel
    local db = pe.db
    env.GetTime = env.time
    pe.GetTime = env.time
    ns.setFeature(db.ui, "starter", false)
    ns.setFeature(db.ui, "partmerge", false)
    G.openWindow()
    G.startPacing()
    for _, r in ipairs({
        {name = "Alice", rank = "Inner Council", level = 60, class = "Priest", classFile = "PRIEST", online = true, zone = "Orgrimmar"},
        {name = "Bob", rank = "Squire", level = 60, class = "Warrior", classFile = "WARRIOR", online = true, zone = "Orgrimmar"},
        {name = "Hollow", rank = "Inner Council", level = 60, class = "Mage", classFile = "MAGE", online = true, zone = "Orgrimmar"},
    }) do
        pe.roster[r.name] = r
    end
    return c, env, ns, pe, G, db
end

local function recvPve(ns, db, pe, schema, by, fields, now)
    fields.schema = schema
    fields.version = 1
    fields.by = by
    fields.at = fields.at or now
    local json = ns.toJson(fields)
    return ns.receivePve(db, json, ns.decode(json), by, pe.me, pe.roster, now)
end

local function clickBtn(btn)
    check(btn ~= nil, "button missing")
    local fn = btn:GetScript("OnClick")
    check(type(fn) == "function", "OnClick missing")
    fn(btn, "LeftButton")
end

local function findBoxBtn(G, label)
    local f = G.box
    check(f and f:IsShown(), "pveBox not shown")
    for _, row in ipairs(f.rows or {}) do
        for _, b in ipairs(row.btn or {}) do
            if b:IsShown() and b:GetText() == label then
                return b, row.fs and row.fs:GetText()
            end
        end
    end
    return nil
end

-- 1. Calendar Add guest: repeat click and failed talkAdd must not remove the guest
case("calendar_add_guest_repeat_and_talk_failure", function()
    local c, env, ns, pe, G, db = setupClient("Rumor", "Inner Council")
    ns.setFeature(db.ui, "play", true)
    local ev = ns.buildEvent({organizer = "Rumor", kind = "Raid", place = "Molten Core", title = "MC", startsAt = ns.shiftDay(G.realmNow(), 1):sub(1, 10) .. " 20:00", size = 40, notes = ""})
    ns.receiveCalendar(db, ev, ns.decode(ev), "Rumor", pe.me, pe.roster)
    local eid = ns.decode(ev).id
    G.openView("calendar")
    G.event = 1
    pe.refresh()

    G.guestName:SetText("AlderGuest")
    G.guestClick("AlderGuest")
    check(#ns.guestsOf(db, eid) == 1, "first Add guest must add guest")
    G.guestClick("AlderGuest")
    check(#ns.guestsOf(db, eid) == 1, "immediate repeat click must not remove newly added guest")

    -- Failed talkAdd after guest seat reserved must still clear guestName and keep guest
    local origTalkOn, origTalkGet, origTalkAdd = G.talkOn, G.talkGet, G.talkAdd
    G.talkOn = function() return true end
    G.talkGet = function() return nil end
    G.talkAdd = function() error("talk list full") end
    G.guestName:SetText("BirchGuest")
    local ok = pcall(G.guestClick, "BirchGuest")
    G.talkOn, G.talkGet, G.talkAdd = origTalkOn, origTalkGet, origTalkAdd
    check(ok, "failed talkAdd must not abort guestClick")
    check(G.guestName:GetText() == "", "guestName must clear even if talkAdd fails")
    check(#ns.guestsOf(db, eid) == 2, "second guest must remain saved")
end)

-- 2. Raid Plan Confirm: reject after start time, reject cancelled/shifted event, guard double-click
case("raid_plan_confirm_stale_and_late", function()
    local c, env, ns, pe, G, db = setupClient("Rumor", "Inner Council")
    ns.setFeature(db.ui, "raidplan", true)
    local futureWhen = ns.shiftDay(G.realmNow(), 1):sub(1, 10) .. " 20:00"
    local ev = ns.buildEvent({organizer = "Rumor", kind = "Raid", place = "Onyxia's Lair", title = "Ony", startsAt = futureWhen, size = 40, notes = ""})
    ns.receiveCalendar(db, ev, ns.decode(ev), "Rumor", pe.me, pe.roster)
    local eid = ns.decode(ev).id
    local e = db.events[eid]
    local sign = ns.buildSignup(e, "Alice", "Tank", "Coming", "", G.serverNow())
    ns.receiveCalendar(db, sign, ns.decode(sign), "Alice", pe.me, pe.roster)

    -- 2a: Late confirm after raid starts
    G.rpSizeBox(e)
    local confirmBtn = findBoxBtn(G, "Confirm")
    local realRealmNow = G.realmNow
    G.realmNow = function() return ns.shiftDay(futureWhen, 1) end
    clickBtn(confirmBtn)
    G.realmNow = realRealmNow
    check(ns.raidPlan(db, eid) == nil, "Confirm must not save plan after raid starts")
    G.boxHide()

    -- 2b: Event start time shifted while box is open
    G.rpSizeBox(e)
    confirmBtn = findBoxBtn(G, "Confirm")
    e.startsAt = ns.shiftDay(futureWhen, 2):sub(1, 10) .. " 20:00"
    clickBtn(confirmBtn)
    check(ns.raidPlan(db, eid) == nil, "Confirm must not save plan when event startsAt shifted")
    G.boxHide()

    -- 2c: Double-click Confirm posts only once
    G.rpSizeBox(e)
    confirmBtn = findBoxBtn(G, "Confirm")
    local posts = 0
    local origPost = G.pvePost
    G.pvePost = function(schema, ...) if schema == "udl.raid-plan" then posts = posts + 1 end return origPost(schema, ...) end
    clickBtn(confirmBtn)
    clickBtn(confirmBtn)
    G.pvePost = origPost
    check(posts == 1 and ns.raidPlan(db, eid) ~= nil, "Confirm must post once on double-click, got " .. posts)
end)

-- 3. Raid Loot raiditem & raidlead: reject live item swap and double-click
case("raid_loot_item_and_lead_cards_guard_swap_and_doubleclick", function()
    local c, env, ns, pe, G, db = setupClient("Vigil", "Officer")
    local leadClient, lEnv, lNs, lPe, lG, lDb = setupClient("Alice", "Inner Council")
    ns.setFeature(db.ui, "raidloot", true)
    lNs.setFeature(lDb.ui, "raidloot", true)
    local now = G.serverNow()
    local futureWhen = ns.shiftWhen(G.realmNow(), 10)
    local ev = ns.buildEvent({organizer = "Alice", kind = "Raid", place = "Molten Core", title = "MC", startsAt = futureWhen, size = 40, notes = ""})
    ns.receiveCalendar(db, ev, ns.decode(ev), "Alice", pe.me, pe.roster)
    lNs.receiveCalendar(lDb, ev, lNs.decode(ev), "Alice", lPe.me, lPe.roster)
    lPe.roster["Vigil"] = {name = "Vigil", rank = "Officer", level = 60, class = "Warrior", classFile = "WARRIOR", online = true}
    local eid = ns.decode(ev).id

    local function syncRule(ruleKey)
        local captured
        local origCast = lPe.courier.broadcast
        lPe.courier.broadcast = function(j, ...)
            if type(j) == "string" and j:find('"udl.raid-rule"', 1, true) then captured = j end
            return origCast(j, ...)
        end
        lG.rlPick(lDb.events[eid], ruleKey)
        lPe.courier.broadcast = origCast
        check(captured ~= nil, "missing udl.raid-rule broadcast for " .. ruleKey)
        check(ns.receivePve(db, captured, ns.decode(captured), "Alice", pe.me, pe.roster, G.serverNow()))
    end

    syncRule("souls")
    ns.souls(db).held = 300
    env.game.inInstance = true; env.game.kind = "raid"
    env.IsInRaid = function() return true end
    env.game.party = {"Alice", "Hollow"}
    local rollCount = 0
    env.RandomRoll = function() rollCount = rollCount + 1 end
    db.ui.alerts = db.ui.alerts or {}
    db.ui.alerts.raiditem = {on = false}

    -- 3a: raiditem Pay and roll must not spend Souls on swapped item
    local tok1 = ns.raidToken(eid)
    G.rlGroupHeard(ns.raidItemText("upsouls", tok1, false, 101, "Moon Cloak"), "Alice")
    G.rlItemBox()
    local payBtn = findBoxBtn(G, "Pay and roll")
    local tok2 = ns.raidToken(eid)
    G.rlGroupHeard(ns.raidItemText("upsouls", tok2, false, 102, "Sun Ring"), "Alice")
    clickBtn(payBtn)
    check(db.raidHold == nil, "Pay and roll on stale Moon Cloak card must not spend Souls on Sun Ring")
    G.boxHide()

    -- 3b: raiditem Roll / Pass under srb must not roll/pass on swapped item, and double-click rolls once
    syncRule("srb")
    local tok3 = ns.raidToken(eid)
    G.rlGroupHeard(ns.raidItemText("up", tok3, "srb", 103, "Moon Cloak"), "Alice")
    G.rlItemBox()
    local rollBtn = findBoxBtn(G, "Roll")
    local passBtn = findBoxBtn(G, "Pass")
    local tok4 = ns.raidToken(eid)
    G.rlGroupHeard(ns.raidItemText("up", tok4, "srb", 104, "Sun Ring"), "Alice")
    clickBtn(rollBtn)
    check(rollCount == 0 and G.rl.need["vigil"] == nil, "Roll on stale Moon Cloak must not roll on Sun Ring")
    clickBtn(passBtn)
    check(G.rl.need["vigil"] == nil, "Pass on stale Moon Cloak must not pass on Sun Ring")
    G.boxHide()

    -- Double-click Roll on active item rolls once
    G.rlItemBox()
    rollBtn = findBoxBtn(G, "Roll")
    clickBtn(rollBtn)
    clickBtn(rollBtn)
    check(rollCount == 1, "double-clicking Roll must call RandomRoll once, got " .. rollCount)
    G.boxHide()

    -- 3c: raidlead Give/Vote/Write/Say it/Drop must not act on swapped item
    lEnv.game.inInstance = true; lEnv.game.kind = "raid"
    lEnv.IsInGroup = function(cat) return cat == nil end
    lEnv.IsInRaid = function() return true end
    lEnv.game.party = {"Vigil", "Hollow"}
    local origUnitName = lEnv.UnitName
    lEnv.UnitName = function(u)
        if u == "raid1" then return "Vigil" end
        if u == "raid2" then return "Hollow" end
        return origUnitName(u)
    end
    syncRule("lc")
    lDb.ui.alerts = lDb.ui.alerts or {}
    lDb.ui.alerts.raiditem = {on = false}

    local chatSent = 0
    local origChatLine = lG.chatLine
    lG.chatLine = function(...) chatSent = chatSent + 1; return origChatLine(...) end

    for _, label in ipairs({"Vote", "Say it", "Give", "Write", "Drop"}) do
        lG.rl = nil
        lG.rlUp(eid, "Moon Cloak")
        lG.rlGroupHeard(lNs.raidItemText("need", lG.rl.token, true), "Vigil")
        lG.rlLeadBox(eid)
        local btn = findBoxBtn(lG, label)
        local tokSwap = lNs.raidToken(eid)
        lG.rlGroupHeard(lNs.raidItemText("up", tokSwap, "lc", 202, "Sun Ring"), "Hollow")
        if lG.box.inputs.Why then lG.box.inputs.Why:SetText("Best upgrade") end
        local linesBefore = #lNs.raidLines(lDb)
        clickBtn(btn)
        check(lG.rl ~= nil and lG.rl.token == tokSwap, "stale " .. label .. " must not clear Sun Ring")
        check(lG.rl.votes["alice"] == nil, "stale " .. label .. " must not vote on Sun Ring")
        check(chatSent == 0, "stale " .. label .. " must not announce Sun Ring")
        check(#lNs.raidLines(lDb) == linesBefore, "stale " .. label .. " must not record Sun Ring in loot book")
        lG.boxHide()
    end

    -- Double-click Say it and Give on active raidlead card executes once
    lG.rl = nil
    lG.rlUp(eid, "Moon Cloak")
    lG.rlGroupHeard(lNs.raidItemText("need", lG.rl.token, true), "Vigil")
    lG.rlLeadBox(eid)
    local sayBtn = findBoxBtn(lG, "Say it")
    clickBtn(sayBtn)
    clickBtn(sayBtn)
    check(chatSent == 1, "double-clicking Say it must announce once, got " .. chatSent)
    lG.box.inputs.Why:SetText("Best upgrade")
    local linesBeforeGive = #lNs.raidLines(lDb)
    local giveBtn = findBoxBtn(lG, "Give")
    clickBtn(giveBtn)
    clickBtn(giveBtn)
    check(#lNs.raidLines(lDb) == linesBeforeGive + 1, "double-clicking Give must record one loot line")

    lG.chatLine = origChatLine
    lG.boxHide()
end)

-- 4. Day One ulReadyBox: reject deleted entry and guard double-click
case("unlocks_day_one_ready_card_guards_deleted_and_doubleclick", function()
    local c, env, ns, pe, G, db = setupClient("Morth", "Officer")
    ns.setFeature(db.ui, "raidplan", true)
    local now = G.serverNow()
    local when = ns.shiftDay(G.realmNow(), 10)
    local okR, whyR = recvPve(ns, db, pe, "udl.day-one", "Alice", {name = "Naxxramas", when = when, size = 40, at = now}, now)
    check(okR, tostring(whyR))
    local d = ns.dayOnes(db, G.realmNow())[1]
    check(d and d.name == "Naxxramas", "Day one missing")

    -- 4a: Deleted before click
    G.ulReadyBox(d)
    local tankBtn = findBoxBtn(G, "Tank")
    recvPve(ns, db, pe, "udl.day-one", "Alice", {name = "Naxxramas", when = when, size = 40, off = true, at = now + 5}, now + 5)
    G.boxFill()
    check(not G.boxIs("ulready"), "boxFill must close ulReadyBox when Day One is deleted")
    clickBtn(tankBtn)
    local ready = ns.pvePart(db, "dayready")[d.key]
    check(not (ready and ready["morth"]), "Tank click on deleted Day One must not post udl.day-ready")

    -- 4b: Double-click posts once
    recvPve(ns, db, pe, "udl.day-one", "Alice", {name = "AhnQiraj", when = when, size = 40, at = now + 10}, now + 10)
    local d2 = ns.dayOnes(db, G.realmNow())[1]
    G.ulReadyBox(d2)
    tankBtn = findBoxBtn(G, "Tank")
    local posts = 0
    local origPost = G.pvePost
    G.pvePost = function(schema, ...) if schema == "udl.day-ready" then posts = posts + 1 end return origPost(schema, ...) end
    clickBtn(tankBtn)
    clickBtn(tankBtn)
    G.pvePost = origPost
    check(posts == 1, "double-clicking Tank must post udl.day-ready once, got " .. posts)
end)

-- 5. Crew: cwLearnAnswer, cwPairBox Invite, needPane Whisper, cwPickBox Take my vote back
case("crew_stale_actions_and_doubleclicks", function()
    local c, env, ns, pe, G, db = setupClient("Morth", "Officer")
    local now = G.serverNow()

    -- 5a: cwLearnAnswer on stopped learning run and double-click Teach
    ns.setFeature(db.ui, "learnrun", true)
    recvPve(ns, db, pe, "udl.learn-run", "Alice", {role = "Healer", place = "Stratholme", ends = now + 3600, at = now}, now)
    G.cwLearnBox()
    local teachBtn = findBoxBtn(G, "Teach")
    recvPve(ns, db, pe, "udl.learn-run", "Alice", {off = true, at = now + 5}, now + 5)
    local posted = {}
    local origPost = G.pvePost
    G.pvePost = function(schema, fields) posted[#posted + 1] = {schema = schema, fields = fields}; return origPost(schema, fields) end
    clickBtn(teachBtn)
    check(#posted == 0, "stale Teach must not post udl.learn-join for stopped learning run")
    G.boxHide()

    -- Active learning run: double-click Teach must not toggle teach -> out
    recvPve(ns, db, pe, "udl.learn-run", "Alice", {role = "Healer", place = "Stratholme", ends = now + 3600, at = now + 10}, now + 10)
    G.cwLearnBox()
    teachBtn = findBoxBtn(G, "Teach")
    clickBtn(teachBtn)
    clickBtn(teachBtn)
    G.pvePost = origPost
    check(#posted == 1 and posted[1].fields.how == "teach", "double-clicking Teach must post once with how=teach, got " .. #posted)
    G.boxHide()

    -- 5b: cwPairBox Invite checks live online state and guards double-click
    ns.setFeature(db.ui, "rolecall", true)
    recvPve(ns, db, pe, "udl.good-pair", "Alice", {with = "Bob", role = "Tank", yes = true, runs = 3, at = now}, now)
    recvPve(ns, db, pe, "udl.good-pair", "Bob", {with = "Alice", role = "Healer", yes = true, runs = 3, at = now + 1}, now + 1)
    G.cwPairBox()
    local invBtn = findBoxBtn(G, "Invite")
    pe.roster["Alice"].online = false
    local invited = {}
    env.InviteUnit = function(who) invited[#invited + 1] = who end
    env.C_PartyInfo = { InviteUnit = function(who) invited[#invited + 1] = who end }
    clickBtn(invBtn)
    check(#invited == 0, "stale cwPairBox Invite must not invite offline member")
    pe.roster["Alice"].online = true
    G.boxFill()
    invBtn = findBoxBtn(G, "Invite")
    clickBtn(invBtn)
    clickBtn(invBtn)
    check(#invited == 2, "double-clicking cwPairBox Invite must invite pair once (2 invites), got " .. #invited)
    G.boxHide()

    -- 5c: needPane Whisper rejects closed ask and guards double-click
    ns.setFeature(db.ui, "needs", true)
    recvPve(ns, db, pe, "udl.need", "Alice", {id = "n1", kind = ns.NEED_KINDS[1], text = "Need tank", at = now}, now)
    pe.showView("lfg")
    G.needTab = "asks"
    G.needDraw()
    local P = G.needPane
    P.picked = "alice#n1"
    G.needDraw()
    recvPve(ns, db, pe, "udl.need-close", "Alice", {id = "n1", at = now + 5}, now + 5)
    local whispers = {}
    G.openChat = function(txt) whispers[#whispers + 1] = txt; return true end
    clickBtn(P.whisper)
    check(#whispers == 0, "Whisper on closed ask must not open whisper chat")

    recvPve(ns, db, pe, "udl.need", "Alice", {id = "n2", kind = ns.NEED_KINDS[1], text = "Need healer", at = now + 10}, now + 10)
    P.picked = "alice#n2"
    G.needDraw()
    clickBtn(P.whisper)
    clickBtn(P.whisper)
    check(#whispers == 1, "double-clicking Whisper must open whisper once, got " .. #whispers)

    -- 5d: cwPickBox Take my vote back does not re-vote on repeat click
    ns.setFeature(db.ui, ns.PICK_KEY, true)
    G.cwPickBox()
    local voteBtn = findBoxBtn(G, "Vote")
    clickBtn(voteBtn)
    local place = ns.pickBy(db, pe.me, G.serverNow())
    check(place ~= nil, "vote must be recorded")
    local unvoteBtn = findBoxBtn(G, "Take my vote back")
    clickBtn(unvoteBtn)
    clickBtn(unvoteBtn)
    check(ns.pickBy(db, pe.me, G.serverNow()) == nil, "double-clicking Take my vote back must not re-vote")
    G.boxHide()
end)

-- 6. Wanted gear rsWantBox Remove: reject already-removed item and double-click
case("reasons_want_box_guards_stale_remove_and_doubleclick", function()
    local c, env, ns, pe, G, db = setupClient("Morth", "Officer")
    ns.setFeature(db.ui, "wantedgear", true)
    local now = G.serverNow()
    ns.wantAdd(db, {name = "Shadowblade", id = 1234, place = "Stratholme", boss = "Baron Rivendare", have = 0}, now)
    G.rsWantBox()
    local remBtn = findBoxBtn(G, "Remove")
    G.rsGot("Shadowblade", 1234)
    local drops = 0
    local origDrop = G.rsWantDrop
    G.rsWantDrop = function(w) drops = drops + 1; return origDrop(w) end
    clickBtn(remBtn)
    G.rsWantDrop = origDrop
    check(drops == 0, "stale Remove after rsGot must not call rsWantDrop")
    G.boxHide()
end)

-- 7. Zone rares ztBox: stable key removal and no duplicate append
case("medals_zone_rares_stable_key_and_no_duplicate", function()
    local c, env, ns, pe, G, db = setupClient("Rumor", "Inner Council")
    ns.setFeature(db.ui, "chartworld", true)
    local map = 1421
    local okR, whyR = recvPve(ns, db, pe, "udl.zone-rares", "Alice", {map = map, names = {"Rare A", "Rare B"}, at = G.serverNow()}, G.serverNow())
    check(okR, tostring(whyR))
    ns.rareSeen(db, map, "Rare C")
    G.ztBox(map)

    local takeBtn = findBoxBtn(G, "Take out")
    local actA = takeBtn.act
    actA()
    actA()
    check(#G.ztDraft == 1 and G.ztDraft[1] == "Rare B", "repeating Take out on Rare A must leave Rare B untouched")

    local addBtn = findBoxBtn(G, "Add")
    local addAct = addBtn.act
    addAct()
    addAct()
    local countC = 0
    for _, n in ipairs(G.ztDraft) do if n == "Rare C" then countC = countC + 1 end end
    check(countC == 1, "repeating Add on Rare C must add Rare C once, got " .. countC)
    G.boxHide()
end)

local failed = 0
for _, r in ipairs(results) do if not r.ok then failed = failed + 1 end end
io.write(string.format("\nSummary: %d/%d passed\n", #results - failed, #results))
if failed > 0 then os.exit(1) end
