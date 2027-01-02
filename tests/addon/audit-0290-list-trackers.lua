-- Regression tests for shared list actions, review boxes, and tracker button safety.
-- Run from repository root: lua5.1 tests/addon/audit-0290-list-trackers.lua
-- Synthetic guild data only.

local h = assert(io.open("tests/addon/panel.lua", "rb"), "run from repository root")
local src = h:read("*a"):gsub("\r\n", "\n")
h:close()
local cut = assert(src:find("local vigil, morth, rumor = newClient", 1, true), "panel client factory missing")
local newClient = assert(loadstring(src:sub(1, cut - 1) .. "return newClient"))()

local passed, failed = 0, {}
local function check(cond, msg)
    if not cond then error(msg or "check failed", 2) end
end
local function test(name, fn)
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
        io.write(string.format("[PASS] %s\n", name))
    else
        failed[#failed + 1] = {name = name, err = tostring(err)}
        io.write(string.format("[FAIL] %s -> %s\n", name, tostring(err)))
    end
    io.flush()
end

local function clickBtn(btn, mouse)
    check(btn ~= nil, "button missing")
    local fn = btn:GetScript("OnClick")
    check(type(fn) == "function", "OnClick missing")
    fn(btn, mouse or "LeftButton")
end

local function findTrackerLineBtn(f, pattern)
    for i, fs in ipairs(f.lines or {}) do
        local lb = f.lineButtons and f.lineButtons[i]
        if fs:IsShown() and lb and lb:IsShown() and tostring(fs:GetText() or ""):find(pattern, 1, true) then
            return lb, fs:GetText()
        end
    end
    return nil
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
        {name = "Carol", rank = "Initiate", level = 60, class = "Mage", classFile = "MAGE", online = true, zone = "Orgrimmar"},
        {name = "Zara", rank = "Officer", level = 60, class = "Warlock", classFile = "WARLOCK", online = true, zone = "Orgrimmar"},
    }) do
        pe.roster[r.name] = r
    end
    return c, env, ns, pe, G, db
end

-- 1. Review boxes and clearPicks on login / practice switch
test("review_boxes_and_clear_picks", function()
    local c, env, ns, pe, G, db = setupClient("Rumor", "Inner Council")
    check(G.isReviewBox(pe.mentorNote) == true, "mentorNote must be recognized as a review box")
    check(G.isReviewBox(pe.rankReference) == true, "rankReference must be recognized as a review box")
    check(G.isReviewBox(pe.rankMentor) == true, "rankMentor must be recognized as a review box")
    pe.mentorNote:SetText("Draft mentor note")
    check(G.typedKey(pe.mentorNote) == nil, "mentorNote without record key must not persist globally")

    -- Optional global names used by record-scoped drafts
    local fakeAskReply = {GetName = function() return "UDLBlackLedgerAskReply" end, GetText = function() return "x" end}
    local fakeRankRef = {GetName = function() return "UDLBlackLedgerRankRef" end, GetText = function() return "y" end}
    G.askReply = fakeAskReply
    G.rankRef = fakeRankRef
    check(G.isReviewBox(fakeAskReply) == true, "G.askReply must be recognized as a review box")
    check(G.isReviewBox(fakeRankRef) == true, "G.rankRef must be recognized as a review box")
    check(G.typedKey(fakeAskReply) == nil, "G.askReply without record key must not persist globally")
    G.askReply, G.rankRef = nil, nil

    -- clearPicks must reset selection and double-click state on login and practice switch
    G.picks = {ranks = {id = "R-1"}}
    G.actedBtn = {dummy = {key = "k"}}
    G.typedBack()
    check((not G.picks.ranks or G.picks.ranks.id ~= "R-1") and G.actedBtn.dummy == nil, "typedBack must clear picks on load")

    G.picks = {ranks = {id = "R-2"}}
    G.actedBtn = {dummy = {key = "k2"}}
    local okStart = G.startPractice("Initiate")
    check(okStart, "startPractice failed")
    check((not G.picks.ranks or G.picks.ranks.id ~= "R-2") and G.actedBtn.dummy == nil, "practice start must clear picks")

    G.picks = {ranks = {id = "R-3"}}
    G.actedBtn = {dummy = {key = "k3"}}
    G.playAs("Squire")
    check((not G.picks.ranks or G.picks.ranks.id ~= "R-3") and G.actedBtn.dummy == nil, "playAs must clear picks")

    G.picks = {ranks = {id = "R-4"}}
    G.actedBtn = {dummy = {key = "k4"}}
    G.endPractice()
    check((not G.picks.ranks or G.picks.ranks.id ~= "R-4") and G.actedBtn.dummy == nil, "endPractice must clear picks")
end)

-- 2. onSystemLine refreshes Duel Grounds when a duel result updates G.cupMatch
test("system_line_duel_refreshes_open_view", function()
    local c, env, ns, pe, G, db = setupClient("Morth", "Knight")
    ns.setFeature(db.ui, "duels", true)
    local now = env.time()
    local t = {
        id = "T-1", name = "Arena Cup", organizer = "Morth", state = "Running", format = "single", bestOf = 1,
        rule = "", place = "Arena", at = now, fighters = {"Alice", "Bob", "Carol", "Zara"}, losses = {},
        rounds = {{{id = "M-1", a = "Alice", b = "Bob"}, {id = "M-2", a = "Carol", b = "Zara"}}},
    }
    ns.tourneys(db)["T-1"] = t
    G.cupMatch = "M-1"
    G.openView("duels")
    pe.refresh()
    check(G.dgWinA:GetText() == "Won: Alice", "expected initial button Won: Alice, got " .. tostring(G.dgWinA:GetText()))

    -- Simulate another match duel line arriving within the 1s refresh throttle window
    G.refreshedAt = env.GetTime()
    G.onSystemLine("Carol has defeated Zara in a duel")
    check(G.cupMatch == "M-2", "expected G.cupMatch updated to M-2")
    check(G.dgWinA:GetText() == "Won: Carol", "expected visible button updated to Won: Carol, got " .. tostring(G.dgWinA:GetText()))
    check(G.dgWinB:GetText() == "Won: Zara", "expected visible button updated to Won: Zara, got " .. tostring(G.dgWinB:GetText()))
end)

-- 3. Your activity binds stable ID + scrollText stageRows / rowSecond guards stale clicks and double-clicks
test("your_activity_and_staged_scroll_rows", function()
    local c, env, ns, pe, G, db = setupClient("Morth", "Recruit")
    pe.roster["Morth"].rank = "Recruit"
    pe.roster["Morth"].rankName = "Recruit"
    db.activities = {
        ["ACT-1"] = {id = "ACT-1", recruit = "Morth", knight = "Alice", title = "First Task", objectives = "Obj 1", assignedAt = "2026-12-20T10:00:00Z"},
        ["ACT-2"] = {id = "ACT-2", recruit = "Morth", knight = "Alice", title = "Second Task", objectives = "Obj 2", assignedAt = "2026-12-21T10:00:00Z"},
    }
    pe.showView("myactivities")
    G.refresh()
    local rows = G.myDetails(nil, "rows")
    local btnSecond
    for _, r in ipairs(rows) do
        if r:IsShown() and tostring(r.raw or ""):find("Second Task", 1, true) then btnSecond = r break end
    end
    check(btnSecond ~= nil, "row for Second Task missing")

    -- Insert a newer activity at index 1 before redraw; clicking Second Task must still open ACT-2
    db.activities["ACT-0"] = {id = "ACT-0", recruit = "Morth", knight = "Alice", title = "Urgent Zero", objectives = "Obj 0", assignedAt = "2026-12-22T10:00:00Z"}
    clickBtn(btnSecond)
    local selected = G.activityRows(function(a) return ns.sameName(a.recruit, pe.me) end)[G.myActivity]
    check(selected and selected.id == "ACT-2" and selected.a.title == "Second Task",
        "clicking Second Task must select ACT-2, got " .. tostring(selected and selected.a.title))

    -- Staged scrollText (>= 48 rows): frontRows buttons must not fire stale closures while backRows is filling
    local rowCalls, secCalls = 0, 0
    local lines = {}
    for i = 1, 55 do lines[i] = "Row " .. i end
    local body = table.concat(lines, "\n")
    local scroll = pe.scrollText(pe.views.myactivities, "UDLTestStageScroll", -26, 40)
    local gen = 1
    scroll(body, function(text)
        local g = gen
        local n = text:match("^Row (%d+)$")
        if n then
            return function() rowCalls = rowCalls + 1; return g .. ":" .. n end, nil, nil, {text = "Act", run = function() secCalls = secCalls + 1 end}
        end
    end)
    while G.fills and next(G.fills) do G.fillStep() end
    local oldRow1
    for _, r in ipairs(scroll(nil, "rows")) do
        if r:IsShown() and tostring(r.raw or ""):find("Row 1", 1, true) then oldRow1 = r break end
    end
    check(oldRow1 ~= nil and oldRow1.second ~= nil and oldRow1.second:IsShown(), "staged row 1 + second button missing")

    -- Start generation 2 staged render
    gen = 2
    scroll(body .. "\nRow 56", function(text)
        local g = gen
        local n = text:match("^Row (%d+)$")
        if n then
            return function() rowCalls = rowCalls + 1; return g .. ":" .. n end, nil, nil, {text = "Act", run = function() secCalls = secCalls + 1 end}
        end
    end)
    check(G.fills and next(G.fills), "expected stageRows to be mid-fill")
    clickBtn(oldRow1)
    clickBtn(oldRow1.second)
    clickBtn(oldRow1.second)
    G.fills = nil
    check(rowCalls == 0, "stale staged row click must not fire, got rowCalls=" .. rowCalls)
    check(secCalls == 0, "stale staged rowSecond click must not fire, got secCalls=" .. secCalls)

    -- Normal (< 48 rows) double-click on rowSecond without redraw fires only once
    local smallCalls = 0
    local smallScroll = pe.scrollText(pe.views.myactivities, "UDLTestSmallScroll", -26, 40)
    smallScroll("Item 1", function(text)
        if text == "Item 1" then
            return function() end, nil, nil, {text = "Do", run = function() smallCalls = smallCalls + 1 end}
        end
    end)
    local smallRow1 = smallScroll(nil, "rows")[1]
    clickBtn(smallRow1.second)
    clickBtn(smallRow1.second)
    check(smallCalls == 1, "double-clicking rowSecond without redraw must fire only once, got " .. smallCalls)
end)

-- 4. Same layer? actionButton binds target + action kind and guards double-click
test("samelayer_action_binding_and_doubleclick", function()
    local c, env, ns, pe, G, db = setupClient("Morth", "Officer")
    ns.setFeature(db.ui, "samelayer", true)
    G.setTracker("samelayer", true)

    local invited, sentMsgs = {}, {}
    env.InviteUnit = function(who) invited[#invited + 1] = who end
    env.C_PartyInfo = { InviteUnit = function(who) invited[#invited + 1] = who end }
    local origPost = pe.courier.post
    pe.courier.post = function(msg, to, tag)
        sentMsgs[#sentMsgs + 1] = {msg = msg, to = to, tag = tag}
        return origPost(msg, to, tag)
    end

    -- Zara asks first -> button says "Invite Zara"
    G.onLayerAsk("Zara")
    G.drawTracker("samelayer")
    local tf = G.trackerFrames.samelayer
    check(tf and tf:IsShown() and tf.actionButton:IsShown(), "samelayer actionButton not shown")
    check(tf.actionButton:GetText() == "Invite Zara", "expected Invite Zara")

    -- Alice asks while drawTracker is deferred -> clicking "Invite Zara" must never invite Alice
    G.running = "scans"
    G.onLayerAsk("Alice")
    clickBtn(tf.actionButton)
    G.running = nil
    check(invited[1] ~= "Alice", "clicking Invite Zara must never invite Alice")

    -- Zara's ask expires while suspect Bob is near -> clicking "Invite Zara" must never whisper Bob
    G.lyAsks = {}
    invited, sentMsgs = {}, {}
    G.onLayerAsk("Zara")
    G.drawTracker("samelayer")
    G.lyAsks["Zara"] = env.time() - 999
    G.lyNear = { Bob = {name = "Bob", yards = 15, since = env.time() - 60} }
    G.lySeen = {}
    env.GetCVar = function(k) if k == "nameplateShowFriendlyPlayers" then return "1" end return "0" end
    clickBtn(tf.actionButton)
    check(#invited == 0 and #sentMsgs == 0, "expired Invite Zara must not whisper Bob or invite anyone")

    -- Double-click with Alice & Bob waiting while deferred must only invite Alice once
    local origTime, origGetTime = env.time, env.GetTime
    local tNow = origTime() + 2
    env.time = function() return tNow end
    env.GetTime = env.time
    pe.time = env.time
    pe.GetTime = env.time
    G.lyAsks, G.lyNear, invited = {}, {}, {}
    G.onLayerAsk("Alice")
    G.onLayerAsk("Bob")
    G.drawTracker("samelayer")
    check(tf.actionButton:GetText() == "Invite Alice", "expected Invite Alice")
    G.running = "scans"
    clickBtn(tf.actionButton)
    clickBtn(tf.actionButton)
    G.running = nil
    env.time, env.GetTime = origTime, origGetTime
    pe.time, pe.GetTime = origTime, origGetTime
    check(#invited == 1 and invited[1] == "Alice", "double-click must invite only Alice once, got " .. #invited)
end)

-- 5. Premade sign-up cancelled/expired check and double-click invite guard
test("premade_stale_and_doubleclick", function()
    local c, env, ns, pe, G, db = setupClient("Morth", "Officer")
    ns.setFeature(db.ui, "premades", true)
    local invited = {}
    env.InviteUnit = function(who) invited[#invited + 1] = who end
    env.C_PartyInfo = { InviteUnit = function(who) invited[#invited + 1] = who end }
    G.wowTarget = function(rk) return rk end

    local now = G.serverNow()
    local j = ns.buildPremade("post", "Morth", {id = "Morth-1", bg = "Warsong Gulch", start = now + 300}, now)
    ns.receivePremade(db, j, ns.decode(j), "Morth", pe.roster, now)
    local j2 = ns.buildPremade("join", "Alice", {id = "Morth-1"}, now + 1)
    ns.receivePremade(db, j2, ns.decode(j2), "Alice", pe.roster, now + 1)

    pe.showView("lfg")
    G.refresh()
    local b1 = pe.G.lfgRows[1]
    check(b1 and b1:IsShown(), "premade row missing")

    -- Double-click active premade invites Alice only once
    clickBtn(b1)
    clickBtn(b1)
    check(#invited == 1 and invited[1] == "Alice", "double-click premade invite must invite once, got " .. #invited)

    -- Cancelled premade refuses invite/toggle
    local jc = ns.buildPremade("cancel", "Morth", {id = "Morth-1"}, now + 2)
    ns.receivePremade(db, jc, ns.decode(jc), "Morth", pe.roster, now + 2)
    G.clearPicks()
    invited = {}
    clickBtn(b1)
    check(#invited == 0, "cancelled premade must not invite anyone")
end)

-- 6. Sermon Skip binds expected line index and guards double-click
test("sermon_skip_stale_and_doubleclick", function()
    local c, env, ns, pe, G, db = setupClient("Morth", "Officer")
    ns.setFeature(db.ui, "recruitmeet", true)
    G.setTracker("sermon", true)

    db.sermon = {
        id = "SM-1", title = "First Creed", by = "Morth", total = 3, done = 0,
        cast = {"Alice", "Bob", "Carol"}, mine = {},
        lead = {{n = 1, who = "Alice", text = "Line one"}, {n = 2, who = "Bob", text = "Line two"}, {n = 3, who = "Carol", text = "Line three"}},
    }
    G.drawTracker("sermon")
    local tf = G.trackerFrames.sermon
    local skipBtn = findTrackerLineBtn(tf, "Next: Alice")
    check(skipBtn ~= nil, "Skip button missing")

    -- Alice delivers line 1 while redraw is deferred
    G.running = "scans"
    local cue = ns.buildSermonCue("Alice", "SM-1", 1, false)
    ns.receiveSermon(db, ns.decode(cue), "Alice", pe.me, pe.roster, env.time())
    G.onSermon("sermon-cue", db.sermon)
    check(db.sermon.done == 1, "expected done == 1")
    clickBtn(skipBtn)
    G.running = nil
    check(db.sermon.done == 1, "stale Skip must not skip Bob's line, got done=" .. tostring(db.sermon.done))

    -- Double-click Skip while deferred skips only 1 line
    db.sermon.done = 0
    G.drawTracker("sermon")
    skipBtn = findTrackerLineBtn(tf, "Next: Alice")
    G.running = "scans"
    clickBtn(skipBtn)
    clickBtn(skipBtn)
    G.running = nil
    check(db.sermon.done == 1, "double-click Skip must skip only 1 line, got done=" .. tostring(db.sermon.done))
end)

-- 7. Merged trackers (runMerged & mergedDef) bind displayed action/actor at draw time
test("merged_trackers_action_binding", function()
    local c, env, ns, pe, G, db = setupClient("Morth", "Initiate")
    ns.setFeature(db.ui, "partmerge", true)
    ns.setFeature(db.ui, "sacbutton", true)
    G.setTracker("run", true)

    local now = G.serverNow()
    ns.runStart(db, now - 300, "Deadmines", "party", {"Alice", "Bob"})
    env.IsInInstance = function() return true, "party" end
    env.GetInstanceInfo = function() return "Deadmines", "party" end

    local summonCalled, sacCalled = 0, 0
    local origSummonAction, origSummonAsk = G.summonAction, G.summonAsk
    local origSacBtn, origSacAct = G.sacrificeButton, G.sacrificeAct
    G.summonAction = function() return "Ask a warlock" end
    G.summonAsk = function() summonCalled = summonCalled + 1; return "Asked" end
    local bossDown = false
    G.sacrificeButton = function()
        if bossDown then return {label = "Sacrifice Boss", enabled = true, state = "ready"} end
        return {label = "Kill Boss", enabled = false}
    end
    G.sacrificeAct = function() sacCalled = sacCalled + 1; return "Sacrificed" end

    G.drawTracker("run")
    local tf = G.trackerFrames.run
    check(tf and tf:IsShown() and tf.actionButton:GetText() == "Ask a warlock", "expected Ask a warlock")

    G.running = "scans"
    bossDown = true
    clickBtn(tf.actionButton)
    G.running = nil
    G.summonAction, G.summonAsk = origSummonAction, origSummonAsk
    G.sacrificeButton, G.sacrificeAct = origSacBtn, origSacAct
    check(sacCalled == 0, "clicking Ask a warlock after boss died must not run sacrificeAct")

    -- mergedDef: expired leaders kill must not leave stale d.actor on hunt
    local c2 = newClient("Vigil")
    local env2, ns2, pe2, G2, db2 = c2.env, c2.ns, c2.ns.panelEnv, c2.ns.panel, c2.ns.panelEnv.db
    env2.GetTime = env2.time
    pe2.GetTime = env2.time
    ns2.setFeature(db2.ui, "starter", false)
    ns2.setFeature(db2.ui, "partmerge", true)
    G2.openWindow()
    G2.startPacing()
    local origMarking, origHuntLive, origLeaderLive, origInBg, origHuntPending, origSac =
        G2.markingDuty, ns2.huntLive, ns2.leaderLive, G2.inBattleground, ns2.huntPending, G2.sacrifice
    local sacCalls = 0
    G2.sacrifice = function() sacCalls = sacCalls + 1 end
    G2.inBattleground = function() return false end
    ns2.huntLive = function() return false end
    ns2.leaderLive = function() return true end
    G2.markingDuty = function() return nil end
    ns2.huntPending = function() return {name = "TargetLeader", leader = "TargetLeader", at = env2.time()} end
    G2.setTracker("hunt", true)
    G2.drawTracker("hunt")
    local huntTf = G2.trackerFrames.hunt
    check(huntTf and huntTf.actionButton and huntTf.actionButton:GetText() == "Sacrifice to Myrkul", "expected Sacrifice to Myrkul")

    G2.running = "scans"
    ns2.huntPending = function() return nil end
    G2.markingDuty = function() return {hunt = true, members = {"Bob"}} end
    clickBtn(huntTf.actionButton)
    G2.running = nil
    G2.markingDuty, ns2.huntLive, ns2.leaderLive, G2.inBattleground, ns2.huntPending, G2.sacrifice =
        origMarking, origHuntLive, origLeaderLive, origInBg, origHuntPending, origSac
    check(sacCalls == 0, "expired leaders kill must not invoke G.sacrifice on merged hunt")
end)

-- 8. War Camp Bring binds camp id + item key and guards double-click
test("warcamp_bring_stale_and_doubleclick", function()
    local c, env, ns, pe, G, db = setupClient("Morth", "Officer")
    ns.setFeature(db.ui, "warcamp", true)
    G.setTracker("warcamp", true)

    local now = G.serverNow()
    local j1 = ns.buildCamp("plan", "Alice", {
        id = "Alice-100", at = now + 1800, pieces = {"Cooking fire", "Alchemy still"},
        place = "Crossroads", map = 1413, x = 0.5, y = 0.5
    }, now)
    ns.receiveCamp(db, j1, ns.decode(j1), "Alice", pe.roster, now)
    G.drawTracker("warcamp")
    local tf = G.trackerFrames.warcamp
    local bringBtn = findTrackerLineBtn(tf, "Cooking fire")
    check(bringBtn ~= nil, "Bring button missing")

    -- Replacement camp arrives while redraw is deferred -> must not pledge on replacement camp
    G.running = "scans"
    local j2 = ns.buildCamp("plan", "Alice", {
        id = "Alice-101", at = now + 2400, pieces = {"War Banner", "Bandages"},
        place = "Tarren Mill", map = 1424, x = 0.5, y = 0.5
    }, now + 5)
    ns.receiveCamp(db, j2, ns.decode(j2), "Alice", pe.roster, now + 5)
    clickBtn(bringBtn)
    G.running = nil
    local cur = ns.campNow(db, G.serverNow())
    check(cur and cur.id == "Alice-101" and not (cur.bring[1] and cur.bring[1]["Morth"]),
        "stale Cooking fire click must not pledge War Banner on replacement camp")

    -- Double-click Bring while deferred must bring once without dropping
    G.drawTracker("warcamp")
    bringBtn = findTrackerLineBtn(tf, "Bandages")
    check(bringBtn ~= nil, "Bandages Bring button missing")
    G.running = "scans"
    clickBtn(bringBtn)
    clickBtn(bringBtn)
    G.running = nil
    check(cur.bring[2] and cur.bring[2]["Morth"] == true,
        "double-click Bring must leave Morth bringing Bandages, not toggle bring->drop")
end)

-- 9. Waiting for you Offer binds specific sacrifice target key
test("waiting_offer_sacrifice_target_bound", function()
    local c, env, ns, pe, G, db = setupClient("Morth", "Initiate")
    ns.setFeature(db.ui, "quietacts", true)
    for _, k in ipairs({"hunt", "leaders", "bountykill", "dungeon", "run"}) do G.setTracker(k, false) end
    G.setTracker("waiting", true)

    local killPending = {name = "EnemyOne", race = "Human", class = "Mage", at = env.time()}
    local origHuntPending, origCanSac, origSac = ns.huntPending, ns.canSacrifice, G.sacrifice
    local sacCalls = 0
    ns.huntPending = function() return killPending end
    ns.canSacrifice = function() return true, {final = "FinalBoss", place = "Deadmines"} end
    G.sacrifice = function() sacCalls = sacCalls + 1 end

    G.drawTracker("waiting")
    local offerBtn = findTrackerLineBtn(G.trackerFrames.waiting, "Sacrifice EnemyOne")
    check(offerBtn ~= nil, "Offer button missing")

    -- PvP kill expires while dungeon boss is eligible
    killPending = nil
    clickBtn(offerBtn)
    ns.huntPending, ns.canSacrifice, G.sacrifice = origHuntPending, origCanSac, origSac
    check(sacCalls == 0, "expired PvP kill Offer must not trigger dungeon boss sacrifice")
end)

-- 10. Tracker line buttons (ferry, fights, groupquests, tally, banner, lfg, grounds)
test("tracker_line_buttons_doubleclick_and_zone_guard", function()
    local c, env, ns, pe, G, db = setupClient("Morth", "Officer")
    local invited, sentMsgs = {}, {}
    env.InviteUnit = function(who) invited[#invited + 1] = who end
    env.C_PartyInfo = { InviteUnit = function(who) invited[#invited + 1] = who end }
    local origPost = pe.courier.post
    pe.courier.post = function(msg, to, tag)
        sentMsgs[#sentMsgs + 1] = {msg = msg, to = to, tag = tag}
        return origPost(msg, to, tag)
    end

    -- ferry Invite double-click
    local jf = ns.buildFerry("Alice", "Morth", "Ashenvale", env.time())
    ns.receiveFerry(ns.decode(jf), "Alice", pe.me, pe.roster, env.time())
    G.setTracker("ferry", true)
    G.drawTracker("ferry")
    local fBtn = findTrackerLineBtn(G.trackerFrames.ferry, "Alice")
    G.running = "scans"
    clickBtn(fBtn); clickBtn(fBtn)
    G.running = nil
    check(#invited == 1, "ferry double-click must invite Alice once, got " .. #invited)

    -- fights Join double-click
    local origFightList = G.fightList
    G.fightList = function() return {{name = "Bob", enemies = 3}} end
    G.setTracker("fights", true)
    G.drawTracker("fights")
    local jBtn = findTrackerLineBtn(G.trackerFrames.fights, "Bob")
    sentMsgs = {}
    clickBtn(jBtn); clickBtn(jBtn)
    G.fightList = origFightList
    check(#sentMsgs == 1, "fights Join double-click must send 1 ask, got " .. #sentMsgs)

    -- groupquests Invite double-click
    ns.setFeature(db.ui, "elitequests", true)
    ns.gatherBook(db).mine = {id = 123, title = "Elite Quest", size = 5, at = env.time(), asked = {carol = "Carol"}, yes = {carol = "Carol"}, strangers = {}}
    G.setTracker("groupquests", true)
    G.drawTracker("groupquests")
    local gBtn = findTrackerLineBtn(G.trackerFrames.groupquests, "Carol will join")
    invited = {}
    G.running = "scans"
    clickBtn(gBtn); clickBtn(gBtn)
    G.running = nil
    check(#invited == 1, "groupquests double-click must invite Carol once, got " .. #invited)

    -- tally Drop double-click
    ns.setFeature(db.ui, "totals", true)
    ns.tallyBook(db).track = {"Alice"}
    ns.tallyBook(db).everyone = nil
    G.setTracker("tally", true)
    G.drawTracker("tally")
    local tBtn = findTrackerLineBtn(G.trackerFrames.tally, "Alice:")
    G.running = "scans"
    clickBtn(tBtn); clickBtn(tBtn)
    G.running = nil
    check(ns.tallyFollows(db, "Alice") == false, "tally double-click Drop must leave Alice unfollowed")

    -- banner Strike I'm in & +5 min double-click
    ns.setFeature(db.ui, "striketogether", true)
    local now = G.serverNow()
    local js = ns.buildStrike("mark", "Morth", {id = "S1", mapID = 1424, x = 0.5, y = 0.5, place = "Tarren Mill", land = now + 480}, now)
    ns.receiveStrike(db, js, ns.decode(js), "Morth", pe.roster, now)
    G.setTracker("banner", true)
    G.drawTracker("banner")
    local inBtn = findTrackerLineBtn(G.trackerFrames.banner, "in 8 min")
    local addBtn = findTrackerLineBtn(G.trackerFrames.banner, "said they are in")
    G.running = "scans"
    clickBtn(inBtn); clickBtn(inBtn)
    local landBefore = db.strike.land
    clickBtn(addBtn); clickBtn(addBtn)
    G.running = nil
    check(db.strike.joins["morth"] ~= nil, "banner double-click I'm in must stay joined")
    check(db.strike.land == landBefore + 300, "banner double-click +5 min must add 300s once, got " .. (db.strike.land - landBefore))

    -- lfg Queue partner Invite double-click
    ns.setFeature(db.ui, "queuepartner", true)
    ns.queueBook(db).asked = { alice = {name = "Alice", yes = true, at = now} }
    G.setTracker("lfg", true)
    G.drawTracker("lfg")
    local qpBtn = findTrackerLineBtn(G.trackerFrames.lfg, "Alice will queue as two")
    invited = {}
    G.running = "scans"
    clickBtn(qpBtn); clickBtn(qpBtn)
    G.running = nil
    check(#invited == 1, "Queue partner Invite double-click must invite Alice once, got " .. #invited)

    -- grounds road:n zone-change guard
    ns.setFeature(db.ui, "grounds", true)
    ns.setFeature(db.ui, "blindspots", true)
    local grounds = ns.groundsFor(db, now)
    check(#grounds >= 2, "expected at least 2 grounds")
    do
        local z1, z2 = grounds[1], grounds[2]
        local pinnedName
        local origWp, origZone, origYards = G.waypointTo, G.zoneName, G.spotYards
        G.waypointTo = function(pin) pinnedName = pin.name; return true end
        G.zoneName = function() return z1 end
        G.spotYards = function() return 9999 end
        G.setTracker("grounds", true)
        G.drawTracker("grounds")
        local r1 = ns.roadsOf(db, z1)[1]
        local rdBtn = r1 and findTrackerLineBtn(G.trackerFrames.grounds, r1.name)
        check(rdBtn ~= nil, "grounds Pin button missing")
        G.zoneName = function() return z2 end
        clickBtn(rdBtn)
        G.waypointTo, G.zoneName, G.spotYards = origWp, origZone, origYards
        check(pinnedName == nil, "stale grounds Pin after zone change must not pin road in new zone, pinned " .. tostring(pinnedName))
    end
end)

io.write(string.format("\nSUMMARY: %d passed, %d failed\n", passed, #failed))
if #failed > 0 then os.exit(1) end
