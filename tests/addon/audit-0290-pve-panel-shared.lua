-- Regression tests for PvE, shared panel, slash commands, Ease, and tracker integration.
-- Run from repository root: lua5.1 tests/addon/audit-0290-pve-panel-shared.lua
-- Synthetic guild data only.

local h = assert(io.open("tests/addon/panel.lua", "rb"), "run from repository root")
local source = h:read("*a"):gsub("\r\n", "\n")
h:close()
local cut = assert(source:find("local vigil, morth, rumor = newClient", 1, true), "panel client factory missing")
local preamble = source:sub(1, cut - 1)
preamble = preamble:gsub(
    "for _, k in ipairs%({\"soulsday\", \"killsday\", \"bonusday\", \"runsday\"}%) do ns%.PVE_SET_BY%[k%]%.real, ns%.PVE_SET_BY%[k%]%.default = ns%.PVE_SET_BY%[k%]%.default, 0 end",
    "-- PVE_SET_BY defaults preserved"
)
preamble = preamble:gsub(
    "env%.UDLBlackLedgerCharDB = {judgments = {}, ui = {startSet = \"old\", features = {pathtiles = false, sacbutton = false, pathreview = false, partmerge = false, flood = false}}}",
    "env.GetServerTime = function() return _G_SERVER_TIME or clock end\n    env.UDLBlackLedgerCharDB = _G_NEXT_DB or {judgments = {}, ui = {startSet = \"old\", features = {pathtiles = false, sacbutton = false, pathreview = false, partmerge = false, flood = false}}}"
)

local loader = assert(loadstring(preamble .. [[
return {
    newClient = newClient,
    setClock = function(pc, srv) clock = pc; _G_SERVER_TIME = srv or pc end,
    getClock = function() return clock, _G_SERVER_TIME or clock end,
    setNextDB = function(d) _G_NEXT_DB = d end,
    clearClients = function() for k in pairs(clients) do clients[k] = nil end end,
    clients = clients,
}
]]))()

local passed, failed = 0, {}
local function check(cond, msg)
    if not cond then error(msg or "check failed", 2) end
end
local function test(name, fn)
    loader.setClock(1765400000, 1765400000)
    loader.setNextDB(nil)
    loader.clearClients()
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

local function makePlayer(name, savedDb, keepOthers)
    if not keepOthers then loader.clearClients() end
    loader.setNextDB(savedDb)
    local c = loader.newClient(name)
    loader.setNextDB(nil)
    c.env.GetTime = c.env.time
    c.ns.panelEnv.GetTime = c.env.time
    return c
end

local function clickBtn(btn, mouse)
    check(btn ~= nil, "button missing")
    local fn = btn:GetScript("OnClick")
    check(type(fn) == "function", "OnClick missing")
    fn(btn, mouse or "LeftButton")
end

local function buildPlanFor(ns, character, rank, mentor, now, epicId)
    local r = ns.PICK_RULES[rank]
    local byBranch, legacyIds = {{}, {}, {}}, {}
    for id, q in pairs(ns.catalog) do
        if q.rank == rank and q.category == "Mandatory" and not q.retired and not q.finalStep then
            local b = ns.branchOf(q.activity)
            if q.activity == "Legacy" then
                legacyIds[#legacyIds + 1] = id
            elseif byBranch[b] then
                byBranch[b][#byBranch[b] + 1] = id
            end
        end
    end
    table.sort(legacyIds)
    local picks, used, bCount = {}, {}, {0, 0, 0}
    local function addPick(id)
        if used[id] then return end
        used[id] = true
        picks[#picks + 1] = id
        local b = ns.branchOf(ns.catalog[id].activity)
        if bCount[b] ~= nil then bCount[b] = bCount[b] + 1 end
    end
    for i = 1, math.min(r.legacy or 0, #legacyIds) do addPick(legacyIds[i]) end
    for b = 1, 3 do
        table.sort(byBranch[b])
        for _, id in ipairs(byBranch[b]) do
            if bCount[b] < r.perBranch then addPick(id) end
        end
    end
    for b = 1, 3 do
        for _, id in ipairs(byBranch[b]) do
            if #picks < r.picks then addPick(id) end
        end
    end
    for _, id in ipairs(legacyIds) do
        if #picks < r.picks then addPick(id) end
    end
    local byFavor = {}
    for id, q in pairs(ns.catalog) do
        if q.rank == rank and q.category == "Elective" and not q.retired then
            byFavor[#byFavor + 1] = {id = id, favor = q.favor}
        end
    end
    table.sort(byFavor, function(a, b)
        if a.favor ~= b.favor then return a.favor < b.favor end
        return a.id < b.id
    end)
    local chosen, electives, favor, floor = {}, {}, 0, ns.oathFloor(rank, true)
    for _, q in ipairs(byFavor) do
        if favor < floor then
            local trial = {}
            for k, v in pairs(chosen) do trial[k] = v end
            trial[q.id] = true
            if not ns.treeValid or ns.treeValid(rank, trial) then
                chosen[q.id] = true
                electives[#electives + 1] = q.id
                favor = favor + q.favor
            end
        end
    end
    return ns.buildPlan({rank = rank, character = character, mentor = mentor, picks = picks, electives = electives, epic = epicId, now = now}), picks[1]
end

-- 1. Raid loot sample must never overwrite a live roll, marks sample=true, and timer clears only the exact sample
test("raidloot_test_preserves_live_roll_and_scopes_timer", function()
    local c = makePlayer("Vigil")
    local env, G = c.env, c.ns.panel
    local scheduled = {}
    env.C_Timer = env.C_Timer or {}
    env.C_Timer.After = function(sec, fn) scheduled[#scheduled + 1] = {sec = sec, fn = fn} end
    c.ns.panelEnv.C_Timer = env.C_Timer
    -- Live roll active: test raidloot must refuse without replacing G.rl
    local live = G.rlNew(99, "sr", "Moon Cloak", 12345, "EV-live", "Morth")
    check(live ~= nil and not live.sample, "live roll created")
    G.runTest("raidloot")
    check(G.rl == live, "live roll must not be replaced by raidloot sample")
    check(G.rl.item == "Moon Cloak", "live roll item must remain Moon Cloak")
    check(#scheduled == 0, "no sample timer should be scheduled when blocked by live roll")

    -- No live roll: test raidloot must not leave an unmarked live G.rl active
    G.rl = nil
    local okSample = G.runTest("raidloot")
    check(okSample == true, "raidloot sample must succeed when no live roll is active")
    check(G.rl == nil or G.rl.sample == true, "sample roll must either leave G.rl nil or mark sample = true")
    check(#scheduled == 1 and scheduled[1].sec == 20, "20s cleanup timer expected")

    -- If a live roll starts before 20s, firing the sample timer must not clear the live roll
    local live2 = G.rlNew(100, "sr", "Sun Ring", 54321, "EV-live2", "Morth")
    scheduled[1].fn()
    check(G.rl == live2 and G.rl.item == "Sun Ring", "sample timer must not clear a later live roll")

    -- When no live roll is active, firing the timer leaves G.rl nil
    G.rl = nil
    scheduled = {}
    G.runTest("raidloot")
    check(#scheduled == 1, "second sample timer scheduled")
    scheduled[1].fn()
    check(G.rl == nil, "timer must leave G.rl nil when no live roll replaced it")
end)

-- 2. Reloading keeps Mentor's Epic Quest choice in G.epicFramework and keeps Epic drafts scoped per Squire
test("epic_framework_reload_and_scoped_drafts", function()
    local t0 = 1765400000
    local morth = makePlayer("Morth")
    local G, ns, db, pe = morth.ns.panel, morth.ns, morth.ns.panelEnv.db, morth.ns.panelEnv
    pe.roster["Ghoul"].rank = "Squire"
    local p1 = buildPlanFor(ns, "Ghoul", "Squire", "Morth", t0, "UDL-E-0001")
    ns.receive(db, p1, "Ghoul", "Morth", pe.roster)
    local dec1 = ns.buildDecision(p1, nil, {outcome = "Approved", reviewer = "Grave", reference = "ref-g", clock = t0 + 1})
    local p2 = buildPlanFor(ns, "Vigil", "Squire", "Morth", t0 + 2, "UDL-E-0001")
    ns.receive(db, p2, "Vigil", "Morth", pe.roster)
    local dec2 = ns.buildDecision(p2, nil, {outcome = "Approved", reviewer = "Grave", reference = "ref-v", clock = t0 + 3})
    for _, dec in ipairs({dec1, dec2}) do
        for _, who in ipairs({"Rumor", "Hollow", "Grave"}) do
            ns.receiveSeal(db, ns.decode(ns.buildSeal(dec, {"Rumor", "Hollow", "Grave"})), who, "Morth", pe.roster)
        end
        ns.receive(db, dec, "Grave", "Morth", pe.roster)
    end

    -- Check isReviewBox includes epicEditor and epicReference
    check(G.isReviewBox(pe.epicEditor) == true, "epicEditor must be a review box")
    check(G.isReviewBox(pe.epicReference) == true, "epicReference must be a review box")

    -- Mentor chooses UDL-E-0002 for Vigil (page 2), sends chapters, then gets Revision required
    G.openView("epic"); pe.refreshEpic()
    clickBtn(pe.views.epic.next); pe.refreshEpic()
    local rows = pe.epicRows()
    local vigilRow = rows[pe.epicIndexSel]
    check(vigilRow and vigilRow.character == "Vigil", "expected Vigil on page 2")
    G.epicChoices[vigilRow.draftId] = "UDL-E-0002"
    pe.epicEditor.udlSet(pe.epicEditor, "Revelation: r1\nPreparation: p1\nOrdeal: o1\nOffering: of1\nJudgment: j1\nAscension: a1\nBenefit: b1\nEvidence: e1")
    pe.epicReference:SetText("ref-v-epic")
    clickBtn(pe.views.epic.send)
    local epicEntry = db.epics and db.epics[vigilRow.draftId]
    check(epicEntry and epicEntry.questId == "UDL-E-0002", "sent epic should record UDL-E-0002")

    -- Simulate Revision required + draft typed on Vigil, then reload
    epicEntry.status = "Revision required"
    pe.epicEditor.udlSet(pe.epicEditor, "Revelation: Vigil pending Revelation")
    morth.event("PLAYER_LOGOUT")

    local morth2 = makePlayer("Morth", db)
    local G2, pe2, db2 = morth2.ns.panel, morth2.ns.panelEnv, morth2.ns.panelEnv.db
    pe2.roster["Ghoul"].rank = "Squire"
    G2.openView("epic"); pe2.refreshEpic()
    check(pe2.epicHeading:GetText():find("Ghoul", 1, true) ~= nil, "page 1 after reload should be Ghoul")
    check(not pe2.epicEditor:GetText():find("Vigil pending Revelation", 1, true), "Vigil's draft must not open under Ghoul")

    clickBtn(pe2.views.epic.next); pe2.refreshEpic()
    check(pe2.epicHeading:GetText():find("Vigil", 1, true) ~= nil, "page 2 after reload should be Vigil")
    check(pe2.epicEditor:GetText():find("Vigil pending Revelation", 1, true) ~= nil, "Vigil's draft must restore under Vigil")
    local rows2 = pe2.epicRows()
    local vigilRow2 = rows2[pe2.epicIndexSel]
    check(G2.epicFramework(vigilRow2) == "UDL-E-0002", "epicFramework must read saved questId UDL-E-0002 across reload")
end)

-- 3. Attach game log preserves authentic log lines on send with fulllog off while stripping typed fakes
test("attach_game_log_survives_send_and_strips_typed_fakes", function()
    local t0 = 1765400000
    local vigil = makePlayer("Vigil")
    local G, ns, db, pe = vigil.ns.panel, vigil.ns, vigil.ns.panelEnv.db, vigil.ns.panelEnv
    local bossQid
    for _, id in ipairs(ns.pickable("Squire")) do
        if ns.logKindsFor(id).boss then bossQid = id; break end
    end
    check(bossQid ~= nil, "pickable boss quest exists")
    local pJson = buildPlanFor(ns, "Vigil", "Squire", "Morth", t0)
    local dec = ns.decode(pJson)
    local decJson = ns.buildDecision(pJson, nil, {outcome = "Approved", reviewer = "Grave", reference = "ref-1", clock = t0 + 1})
    db.path = ns.approvedPath(ns.decode(decJson), "Vigil")
    db.path.quests[1] = bossQid
    db.path.storedAt = t0
    local qid = bossQid
    ns.setFeature(db.ui, "fulllog", false)
    db.log = db.log or {}
    db.log[#db.log + 1] = {id = "log-1", t = t0 + 10, kind = "boss", detail = "ExampleBoss", zone = "Stratholme", with = {"Morth"}}

    -- Typed fake [BL-LOG ...] without Attach game log is stripped
    local fakeOnly = G.sendEvidenceText("Met the party.\nGame log:\n[BL-LOG fake] FakeBoss", qid)
    check(not fakeOnly:find("FakeBoss", 1, true) and not fakeOnly:find("[BL-LOG", 1, true), "manually typed fake log lines must be stripped")

    -- Clicking Attach game log attaches real lines that survive send even with fulllog off
    G.openView("evidence")
    for i, id in ipairs(db.path.quests) do if id == qid then pe.selected = i; break end end
    pe.evidenceInput:SetText("Met the party.\n[BL-LOG fake] TypedFake")
    clickBtn(G.attachLogButton)
    local boxText = pe.evidenceInput:GetText()
    check(boxText:find("ExampleBoss", 1, true) ~= nil, "Attach game log must insert real boss entry")
    local sent = G.sendEvidenceText(boxText, qid)
    check(sent:find("ExampleBoss", 1, true) ~= nil, "authentic attached log line must survive send with fulllog off")
    check(not sent:find("TypedFake", 1, true), "typed fake [BL-LOG] line must still be stripped")
end)

-- 4. First run bonus persists across mid-run reload and continuing re-entry
test("first_run_persists_across_reload_and_reentry", function()
    local t0 = 1765400000
    loader.setClock(t0, t0)
    local c = makePlayer("Vigil")
    local G, ns, db, env = c.ns.panel, c.ns, c.ns.panelEnv.db, c.env
    ns.setFeature(db.ui, "firstrun", true)
    ns.setFeature(db.ui, "souls", true)
    env.UnitLevel = function() return 20 end
    env.game.party = {"Morth"}
    env.IsInGroup = function() return true end
    env.IsInInstance = function() return true, "party" end
    env.GetInstanceInfo = function() return "The Deadmines", "party", 1, "Normal", 5 end
    G.trackRun()
    check(ns.runs(db).active ~= nil, "active run started")

    local msg = G.firstTick("here")
    check(msg:find("Ticked", 1, true) ~= nil, "firstTick succeeded")
    G.firstHeard("Morth", {kind = "here", role = "Tank", place = "The Deadmines"})
    local b0 = G.groupBook()
    check(b0.myFirst ~= nil and b0.first["morth"] ~= nil, "first run state set")

    -- Re-entry (continuing run after stepping out > 120s within 2 hours)
    loader.setClock(t0 + 180, t0 + 180)
    ns.runBoss(db, "Rhahk'Zor", t0 + 60)
    ns.runs(db).active.ended = t0 + 150
    env.IsInInstance = function() return false, "none" end
    env.GetInstanceInfo = function() return "Westfall", "none" end
    G.finishRun()
    loader.setClock(t0 + 300, t0 + 300)
    env.IsInInstance = function() return true, "party" end
    env.GetInstanceInfo = function() return "The Deadmines", "party", 1, "Normal", 5 end
    G.trackRun()
    local b1 = G.groupBook()
    check(b1.myFirst ~= nil and b1.myFirst.kind == "here", "myFirst must survive continuing re-entry")
    check(b1.first["morth"] ~= nil, "guildmate first tick must survive continuing re-entry")

    -- Reload mid-run
    local c2 = makePlayer("Vigil", db)
    local G2, ns2, db2 = c2.ns.panel, c2.ns, c2.ns.panelEnv.db
    local b2 = G2.groupBook()
    check(b2.myFirst ~= nil and b2.myFirst.kind == "here", "myFirst must survive mid-run reload")
    check(b2.first["morth"] ~= nil, "guildmate first tick must survive mid-run reload")
end)

-- 5. Ready check and keys/attunements aliases check the exact same switches
test("ready_keys_attunements_feature_switch_parity", function()
    local c = makePlayer("Vigil")
    local G, ns, db = c.ns.panel, c.ns, c.ns.panelEnv.db
    ns.setFeature(db.ui, "partmerge", false)
    ns.setFeature(db.ui, "attunements", true)
    ns.setFeature(db.ui, "readycheck", false)
    ns.setFeature(db.ui, "repairwarn", false)
    ns.setFeature(db.ui, "briefings", false)

    check(G.slashOff("ready", "") ~= nil, "/bl ready blocked when readycheck off")
    check(G.slashOff("keys", "ready") ~= nil, "/bl keys ready blocked when readycheck off")
    check(G.slashOff("attunements", "ready") ~= nil, "/bl attunements ready blocked when readycheck off")
    check(G.slashOff("keys", "repair") ~= nil, "/bl keys repair blocked when repairwarn off")
    check(G.slashOff("attunements", "repair") ~= nil, "/bl attunements repair blocked when repairwarn off")
    check(G.slashOff("keys", "briefing deadmines") ~= nil, "/bl keys briefing blocked when briefings off")
    check(G.slashOff("attunements", "card deadmines") ~= nil, "/bl attunements card blocked when briefings off")

    ns.setFeature(db.ui, "readycheck", true)
    check(G.slashOff("ready", "") == nil and G.slashOff("keys", "ready") == nil and G.slashOff("attunements", "ready") == nil,
        "ready commands allowed when readycheck on")
end)

-- 6. /bl wipe rejects invalid multi-digit and negative numbers instead of extracting a digit
test("slash_wipe_rejects_invalid_numbers", function()
    local c = makePlayer("Vigil")
    local env, G, ns, db = c.env, c.ns.panel, c.ns, c.ns.panelEnv.db
    ns.setFeature(db.ui, "whatwrong", true)
    env.game.party = {"Morth"}
    env.IsInGroup = function() return true end
    local sentParty = {}
    local orig = env.C_ChatInfo.SendAddonMessage
    env.C_ChatInfo.SendAddonMessage = function(p, text, ch, target)
        if ch == "PARTY" then sentParty[#sentParty + 1] = text end
        return orig(p, text, ch, target)
    end
    local b = G.groupBook()
    b.token = 101126
    G.wipeNow()

    env.SlashCmdList.UDLBLACKLEDGER("wipe 12")
    check(b.wipes[1].mine == nil and #sentParty == 0, "wipe 12 must not cast vote 1")
    env.SlashCmdList.UDLBLACKLEDGER("wipe -5")
    check(b.wipes[1].mine == nil and #sentParty == 0, "wipe -5 must not cast vote 5")
    env.SlashCmdList.UDLBLACKLEDGER("wipe 3")
    check(b.wipes[1].mine == 3 and #sentParty == 1, "wipe 3 must cast vote 3")
end)

-- 7. Onyxia Oath displays her AtlasLoot drops on hover
test("onyxia_oath_shows_atlasloot_drops", function()
    local c = makePlayer("Vigil")
    local env, G, ns, db = c.env, c.ns.panel, c.ns, c.ns.panelEnv.db
    ns.setFeature(db.ui, "atlasloot", true)
    env.AtlasLoot = {
        ItemDB = {
            Storage = {
                Classic = {
                    OnyxiasLair = {
                        items = {{name = "Onyxia", [1] = {{1, 16921}}}},
                    },
                },
            },
        },
    }
    env.GetItemInfo = function(id) if id == 16921 then return "Halo of Transcendence" end end
    local boss = ns.oathBoss(ns.catalog["UDL-SE-0027"])
    check(boss == "Onyxia", "oathBoss must match Onyxia on UDL-SE-0027")
    local lines = G.treeTooltipLines({questId = "UDL-SE-0027", rank = "Squire", category = "Elective"})
    local found = false
    for _, l in ipairs(lines) do
        if type(l[1]) == "string" and l[1]:find("Loot from Onyxia: Halo of Transcendence", 1, true) then found = true end
    end
    check(found, "treeTooltipLines must include Onyxia AtlasLoot line")
end)

-- 8. Before you go refreshes when Questie loads more quests and handles unreadable quest log safely
test("quest_advice_refreshes_and_guards_unreadable_log", function()
    local t0 = 1765400000
    loader.setClock(t0, t0)
    local c = makePlayer("Vigil")
    local env, G, ns, db = c.env, c.ns.panel, c.ns, c.ns.panelEnv.db
    ns.setFeature(db.ui, "beforeyougo", true)
    ns.setFeature(db.ui, "turnin", true)
    ns.setFeature(db.ui, "questie", true)
    env.UnitLevel = function() return 25 end
    env.C_Map.GetAreaInfo = function(id) if id == 1581 then return "Deadmines" end end
    local quests = {[101] = {name = "Quest One", zoneOrSort = 1581, requiredLevel = 15, requiredRaces = 0}}
    local qdb = {
        QuestPointers = {[101] = true},
        QueryQuestSingle = function(id, field) return quests[id] and quests[id][field] end,
        QueryNPCSingle = function() return nil end,
    }
    env.QuestieLoader = {
        ImportModule = function(_, mod)
            if mod == "QuestieDB" then return qdb end
            if mod == "ZoneDB" then return {GetUiMapIdByAreaId = function() return 1415 end} end
        end,
    }
    env.C_QuestLog = {
        GetNumQuestLogEntries = function() return 0 end,
        GetInfo = function() return nil end,
        IsQuestFlaggedCompleted = function() return false end,
    }

    local first = G.beforeYouGo("Deadmines", true)
    check(first and #first == 1, "first lookup finds 1 quest")

    -- Questie loads a second quest 5s later
    quests[102] = {name = "Quest Two", zoneOrSort = 1581, requiredLevel = 15, requiredRaces = 0}
    qdb.QuestPointers[102] = true
    loader.setClock(t0 + 5, t0 + 5)
    local second = G.beforeYouGo("Deadmines", true)
    check(second and #second == 2, "beforeYouGo must pick up newly loaded Questie quests")

    -- Unreadable quest log must not claim missing quests or "nothing is ready"
    env.C_QuestLog.GetNumQuestLogEntries = function() error("quest log unreadable") end
    local lackRes, lackWhy = G.beforeYouGo("Deadmines", true)
    local lackAlert = env.alerts[#env.alerts] or ""
    check(lackRes == nil and lackWhy == "questlog", "beforeYouGo must return nil, 'questlog' when unreadable")
    check(not lackAlert:find("do not have", 1, true), "must not claim quests are missing when log is unreadable")

    local turnRes, turnWhy = G.turnInReminder(true)
    local turnAlert = env.alerts[#env.alerts] or ""
    check(turnRes == nil and turnWhy == "questlog", "turnInReminder must return nil, 'questlog' when unreadable")
    check(not turnAlert:find("nothing is ready", 1, true), "must not claim nothing is ready when log is unreadable")
end)

-- 9. Authorize Favor re-enables cleanly after an expired proposal is pruned from db.seals
test("authorize_favor_reenables_after_proposal_expires", function()
    local t0 = 1765400000
    loader.setClock(t0, t0)
    local rumor = makePlayer("Rumor")
    local G, ns, db, pe = rumor.ns.panel, rumor.ns, rumor.ns.panelEnv.db, rumor.ns.panelEnv
    local planJson, qid = buildPlanFor(ns, "Vigil", "Initiate", "Morth", t0)
    local decJson = ns.buildDecision(planJson, nil, {outcome = "Approved", reviewer = "Grave", reference = "ref-1", clock = t0})
    for _, who in ipairs({"Rumor", "Hollow", "Grave"}) do
        ns.receiveSeal(db, ns.decode(ns.buildSeal(decJson, {"Rumor", "Hollow", "Grave"})), who, "Rumor", pe.roster)
    end
    local path = ns.approvedPath(ns.decode(decJson), "Vigil")
    local petJson = ns.exportPetition(ns.petition(path, qid, "done"))
    ns.receive(db, petJson, "Vigil", "Rumor", pe.roster)
    local judgJson = ns.buildJudgment(petJson, {outcome = "Verified", reviewer = "Grave", reference = "ref-2", clock = t0 + 2})
    for _, who in ipairs({"Rumor", "Hollow", "Grave"}) do
        ns.receiveSeal(db, ns.decode(ns.buildSeal(judgJson, {"Rumor", "Hollow", "Grave"})), who, "Rumor", pe.roster)
    end
    local petKey
    for k, e in pairs(db.petitions or {}) do if e.status == "Verified" then petKey = k end end
    check(petKey ~= nil, "verified petition present")

    G.openView("deeds"); pe.refreshDeeds()
    check(pe.views.deeds.credit:IsShown() == true, "Authorize Favor initially shown")
    clickBtn(pe.views.deeds.credit)
    pe.refreshDeeds()
    check(pe.views.deeds.credit:IsShown() == false, "Authorize Favor hidden while awaiting seals")

    -- Advance 31 days and prune seals via another seal arrival
    loader.setClock(t0 + 31 * 86400, t0 + 31 * 86400)
    local gk = ns.buildGatekeeper("Grave", "Hollow", t0 + 31 * 86400)
    ns.receiveSeal(db, ns.decode(ns.buildSeal(gk, {"Rumor", "Hollow", "Grave"})), "Grave", "Rumor", pe.roster)

    G.openView("deeds"); pe.refreshDeeds()
    check(pe.views.deeds.credit:IsShown() == true, "Authorize Favor must re-enable after proposal expires")
    check(db.petitions[petKey].creditProposed == nil, "creditProposed must clear after proposal expires")
end)

-- 10. I'm ready stays on clears lfgStay and lfgUntil on PLAYER_LOGOUT and does not renew on return
test("lfg_stay_clears_on_logout", function()
    local t0 = 1765400000
    loader.setClock(t0, t0)
    local vigil = makePlayer("Vigil")
    local G, ns, db = vigil.ns.panel, vigil.ns, vigil.ns.panelEnv.db
    ns.setFeature(db.ui, "readystays", true)
    G.openView("lfg")
    clickBtn(G.lfgReady)
    check(db.lfgStay ~= nil and db.lfgUntil ~= nil, "lfgStay and lfgUntil set")

    loader.setClock(t0 + 5, t0 + 5)
    vigil.event("PLAYER_LOGOUT")
    check(db.lfgStay == nil and db.lfgUntil == nil, "logout must clear lfgStay and lfgUntil")

    local vigil2 = makePlayer("Vigil", db)
    local G2, db2 = vigil2.ns.panel, vigil2.ns.panelEnv.db
    loader.setClock(t0 + 1775, t0 + 1775)
    G2.lfgTickAt = nil
    G2.lfgTick()
    check(db2.lfgStay == nil and db2.lfgUntil == nil, "returning after logout must not renew lfg listing")
end)

-- 11. Guild runs column 5 header is REPORTED BY and Fastest clears is renamed to Best runs
test("runs_headers_and_best_runs_label", function()
    local c = makePlayer("Vigil")
    local G = c.ns.panel
    check(G.RUNS_HEADS.guild[5] == "REPORTED BY", "Guild runs column 5 must be REPORTED BY")
    check(G.RUNS_HEADS.fastest[5] == "REPORTED BY", "Best runs column 5 must be REPORTED BY")
    check(G.RUNS_PARTS[4][2] == "Best runs", "Fourth runs pill must be labeled Best runs")
end)

-- 12. Final boss followed by death and immediate logout preserves recorded death for Nobody fell
test("finish_run_preserves_death_for_nobody_fell", function()
    local t0 = 1765400000
    loader.setClock(t0, t0)
    local c = makePlayer("Vigil")
    local env, G, ns, db = c.env, c.ns.panel, c.ns, c.ns.panelEnv.db
    ns.setFeature(db.ui, "medals", true)
    env.game.party = {"Morth"}
    env.IsInGroup = function() return true end
    env.IsInInstance = function() return true, "party" end
    env.GetInstanceInfo = function() return "The Deadmines", "party", 1, "Normal", 5 end
    env.UnitExists = function(u) return u == "party1" end
    env.UnitIsDeadOrGhost = function() return false end
    G.trackRun()
    local run = ns.runs(db).active
    check(run ~= nil, "run started")
    G.mdScan(run) -- saw party alive before final boss
    ns.runBoss(db, "Edwin VanCleef", t0 + 120)
    G.mdBoss("Edwin VanCleef")
    -- Player dies after final boss and logs out before next mdTick
    ns.runDeath(db)
    run.ended = t0 + 125
    env.IsInInstance = function() return false, "none" end
    env.GetInstanceInfo = function() return "Westfall", "none" end
    G.finishRun()
    check((ns.medals(db).n.fell or 0) == 0, "Nobody fell medal must not be awarded when run.deaths > 0")
end)

-- 13. Oracle Post question rejects >120 chars without clearing G.bnField
test("oracle_post_preserves_input_on_length_error", function()
    local c = makePlayer("Rumor")
    local G, ns, db = c.ns.panel, c.ns, c.ns.panelEnv.db
    ns.setFeature(db.ui, "oracle", true)
    local longQ = string.rep("x", 130) .. " end?"
    G.openView("bonegames")
    G.bnField:SetText(longQ)
    clickBtn(G.bnPost)
    check(G.bnField:GetText() == longQ, "bnField must not be cleared when question exceeds 120 chars")
    check(next(ns.games(db).oracle) == nil, "oversized question must not be posted")
end)

-- 14. Season-end ceremony notice marks posted=true only when actually posted
test("ceremony_notice_marks_posted_only_on_post", function()
    local t0 = 1765400000
    loader.setClock(t0, t0)
    local rumor = makePlayer("Rumor")
    local G, ns, db, pe = rumor.ns.panel, rumor.ns, rumor.ns.panelEnv.db, rumor.ns.panelEnv
    ns.setFeature(db.ui, "season", true)
    local prevSeason = ns.season(t0).n - 1
    db.seasons = db.seasons or {}
    db.seasons[prevSeason] = {ceremony = "Season ended. Honor the victors."}

    G.openView("season")
    clickBtn(G.ceremonyButton)
    check(db.seasons[prevSeason].posted ~= true, "opening Post notice must not mark ceremony posted yet")
    check(G.postNoticeInput:GetText() == "Season ended. Honor the victors.", "ceremony text placed in Post notice box")

    -- Reload without posting: button must still be available
    local rumor2 = makePlayer("Rumor", db)
    local G2, db2 = rumor2.ns.panel, rumor2.ns.panelEnv.db
    check(db2.seasons[prevSeason].posted ~= true, "ceremony must remain unposted after reload without send")

    -- Now open and actually post it
    G2.openView("season")
    clickBtn(G2.ceremonyButton)
    clickBtn(rumor2.ns.panelEnv.views.postnotice.post)
    check(db2.seasons[prevSeason].posted == true, "ceremony must be marked posted after sending notice")
end)

-- 15. Promoted members' CaptureProof uses walkedPath / huntRank rather than old Squire Path
test("promoted_capture_proof_uses_current_rank", function()
    local t0 = 1765400000
    local vigil = makePlayer("Vigil")
    local G, ns, db, pe = vigil.ns.panel, vigil.ns, vigil.ns.panelEnv.db, vigil.ns.panelEnv
    local qid
    for id, q in pairs(ns.catalog) do if q.name == "The Subjugation of Monsters" then qid = id; break end end
    check(qid ~= nil, "Squire Oath exists")
    ns.storePath(db, {id = "P-sq", rank = "Squire", picks = true, quests = {qid}})
    local realGuildInfo = vigil.env.GetGuildRosterInfo
    vigil.env.GetGuildRosterInfo = function(i)
        local n, r, idx, lv, cl, zn, note, onote, on = realGuildInfo(i)
        if n == "Vigil-Forever" then r = "Knight" end
        return n, r, idx, lv, cl, zn, note, onote, on
    end
    vigil.event("GUILD_ROSTER_UPDATE")
    check(G.walkedPath() == nil, "promoted Knight has no walkedPath")

    local timers = {}
    vigil.env.C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
    vigil.env.Screenshot = function() end
    vigil.env.UDLBlackLedger_CaptureProof(true)
    for _, fn in ipairs(timers) do fn() end
    vigil.event("SCREENSHOT_SUCCEEDED")
    local newest = db.proofs and db.proofs[1]
    check(newest ~= nil, "proof recorded")
    check(newest.rank == "Knight", "promoted member proof must stamp Knight, got: " .. tostring(newest.rank))
    check(newest.questName == "General proof", "promoted member proof must not stamp old Squire Oath")
end)

-- 16. New run link from same leader does not reactivate an expired link for another dungeon
test("run_link_expiry_scoped_per_message", function()
    local t0 = 1765400000
    loader.setClock(t0, t0)
    local vigil = makePlayer("Vigil")
    local G, ns, db, env = vigil.ns.panel, vigil.ns, vigil.ns.panelEnv.db, vigil.ns.panelEnv
    ns.setFeature(db.ui, "chatlinks", true)
    local invited = 0
    env.C_PartyInfo = {RequestInviteFromUnit = function() invited = invited + 1; return true end}

    local _, filtered1 = G.chatFilter(nil, "CHAT_MSG_GUILD", "join [UDL Run Morth: Deadmines]", "Morth-Forever")
    local link1 = tostring(filtered1):match("|H([^|]+)|h")
    check(link1 ~= nil, "first run link created")

    -- Expire first link
    loader.setClock(t0 + ns.LINK_RUN_SECONDS + 50, t0 + ns.LINK_RUN_SECONDS + 50)
    G.linkClick(link1)
    check(invited == 0, "expired first link must not request invite")

    -- Leader posts a second run for another dungeon
    local _, filtered2 = G.chatFilter(nil, "CHAT_MSG_GUILD", "join [UDL Run Morth: Ragefire Chasm]", "Morth-Forever")
    local link2 = tostring(filtered2):match("|H([^|]+)|h")
    check(link2 ~= nil and link2 ~= link1, "second run link has distinct token")

    -- Clicking expired first link must still refuse; clicking second link succeeds
    G.linkClick(link1)
    check(invited == 0, "newer run link must not reactivate expired older link")
    G.linkClick(link2)
    check(invited == 1, "active second run link must request invite")
end)

-- 17. Setup in combat, unrecognized /bl check* command, and /bl setup typo when switched off
test("slash_setup_combat_and_check_exact_and_setup_off_typo", function()
    local c = makePlayer("Vigil")
    local env, G, ns, db = c.env, c.ns.panel, c.ns, c.ns.panelEnv.db
    local printed = {}
    c.ns.panelEnv.print = function(msg) printed[#printed + 1] = tostring(msg) end

    -- In combat: /bl setup must not report Setup is open
    ns.setFeature(db.ui, "setup", true)
    G.inCombat = true
    env.SlashCmdList.UDLBLACKLEDGER("setup")
    local combatMsg = printed[#printed] or ""
    check(not combatMsg:find("Setup is open", 1, true), "combat setup must not say Setup is open")
    check(G.setupDeferred == true and (not G.setupFrame or not G.setupFrame:IsShown()), "setup must defer in combat")
    G.inCombat = false
    G.setupDeferred = nil

    -- Unrecognized /bl checklist must not run G.check()
    local ranCheck = false
    G.check = function() ranCheck = true end
    env.SlashCmdList.UDLBLACKLEDGER("checklist")
    check(not ranCheck, "/bl checklist must not run G.check")
    env.SlashCmdList.UDLBLACKLEDGER("check")
    check(ranCheck, "/bl check must run G.check")

    -- Typo /bl setup typo when setup is switched off must not open setup
    ns.setFeature(db.ui, "setup", false)
    env.SlashCmdList.UDLBLACKLEDGER("setup typo")
    check(not (G.setupFrame and G.setupFrame:IsShown()), "setup typo with feature off must not open setup")
end)

-- 18. Sample test errors strip internal file:line and check readiness before alerts
test("test_command_clean_errors_and_feature_guards", function()
    local c = makePlayer("Vigil")
    local env, G, ns, db = c.env, c.ns.panel, c.ns, c.ns.panelEnv.db
    local printed = {}
    c.ns.panelEnv.print = function(msg) printed[#printed + 1] = tostring(msg) end
    ns.setFeature(db.ui, "phylactery", false)
    ns.setFeature(db.ui, "replay", false)
    env.alerts = {}

    local okPhyl = G.runTest("phylactery")
    local msgPhyl = printed[#printed] or ""
    check(not okPhyl and not msgPhyl:find(".lua:", 1, true), "phylactery error must strip file:line")
    check(#env.alerts == 0, "phylactery off must not fire sample alerts")

    local okGhost = G.runTest("ghost")
    local msgGhost = printed[#printed] or ""
    check(not okGhost and not msgGhost:find(".lua:", 1, true), "ghost error must strip file:line")
    check(#env.alerts == 0, "replay off must not fire sample alerts")
end)

-- 19. Overlord button stays open when Show/IsShown available, rejects declined Toggle, and Undo recognizes it
test("overlord_button_open_and_undo", function()
    local c = makePlayer("Vigil")
    local env, G, ns, pe = c.env, c.ns.panel, c.ns, c.ns.panelEnv
    local shown, refused = false, false
    env.Overlord = {
        IsInitialized = true,
        GuildKeepSites = {},
        UI = {
            Toggle = function()
                if refused then return false end
                shown = not shown
                return true
            end,
            IsShown = function() return shown end,
        },
    }
    clickBtn(G.wfOpen)
    check(shown == true, "first click opens Overlord")
    clickBtn(G.wfOpen)
    check(shown == true, "second click must keep Overlord open when already shown")

    shown = false
    env.Overlord.UI.IsShown = nil
    refused = true
    clickBtn(G.wfOpen)
    check(pe.status:GetText():find("minimap", 1, true) ~= nil, "refused Toggle returning false must report failure")
    check(ns.undoReadOnly(G.wfOpen:GetText()) == true, "Undo must recognize Overlord button label")
end)

-- 20. Long shopping item removal and unknown /bl shop subcommand rejection
test("shopping_long_item_remove_and_unknown_subcommand", function()
    local c = makePlayer("Vigil")
    local env, G, ns, db = c.env, c.ns.panel, c.ns, c.ns.panelEnv.db
    ns.setFeature(db.ui, "shopping", true)
    local long65 = string.rep("A", 65)
    local added = ns.shoppingAdd(db.ui, long65, false)
    check(added ~= nil and #added == 60, "added shopping item truncated to 60 bytes")
    local removed = ns.shoppingRemove(db.ui, long65)
    check(removed == added, "shoppingRemove must remove using the same >60-byte name")

    local created = 0
    env.Auctionator = {API = {v1 = {CreateShoppingList = function() created = created + 1 end}}}
    local ok = pcall(G.ezCmd, "shop", "unknownsub")
    check(not ok and created == 0, "unknown /bl shop subcommand must error without creating a shopping list")
end)

-- 21. Proposed Epic Quest on revised Path persists across reload
test("proposed_epic_persists_on_plan_reload", function()
    local t0 = 1765400000
    local sClient = makePlayer("Vigil")
    local sG, sNs, sDb, sPe = sClient.ns.panel, sClient.ns, sClient.ns.panelEnv.db, sClient.ns.panelEnv
    local pJson = buildPlanFor(sNs, "Vigil", "Squire", "Morth", t0)
    local dec = sNs.decode(pJson)
    sDb.planPicks, sDb.planChoices = {}, {}
    for _, id in ipairs(dec.mandatoryQuestIds or {}) do sDb.planPicks[id] = true end
    for _, id in ipairs(dec.electiveQuestIds or {}) do sDb.planChoices[id] = true end
    sDb.mentor = "Morth"
    sG.openView("plan")
    sPe.mentorInput:SetText("Morth")
    sG.epicTake(2) -- UDL-E-0002
    clickBtn(sG.planSend)
    check(sDb.myPlan ~= nil, "myPlan sent before reload")
    local beforeEpic = sNs.decode(sDb.myPlan.json).proposedEpicQuestId
    check(beforeEpic == "UDL-E-0002", "expected UDL-E-0002 before reload")

    local rClient = makePlayer("Vigil", sDb)
    local rG, rNs, rDb = rClient.ns.panel, rClient.ns, rClient.ns.panelEnv.db
    rG.openView("plan")
    clickBtn(rG.planSend)
    local afterEpic = rNs.decode(rDb.myPlan.json).proposedEpicQuestId
    check(afterEpic == "UDL-E-0002", "proposed Epic Quest must persist across reload")
end)

-- 22. UTF-8 safe guild question length and run link label truncation
test("utf8_safe_question_and_run_link_truncation", function()
    local eAccent = string.char(195, 169)
    local c = makePlayer("Vigil")
    local G, ns, db = c.ns.panel, c.ns, c.ns.panelEnv.db
    G.openView("ask")
    local q200 = string.rep("a", 199) .. eAccent
    G.askBox:SetText(q200)
    clickBtn(G.askIt)
    local saved = nil
    for _, q in pairs(db.questions or {}) do saved = q.text end
    check(saved == q200 and saved:byte(#saved) == 169, "200-letter question ending in accented char must remain intact")

    local longRun = string.rep("a", 59) .. eAccent .. " Extra"
    local link = ns.linkText("Run", "Morth", longRun)
    check(link ~= nil, "linkText produced link")
    local label = link:match(": ([^%]]+)%]$")
    check(label ~= nil and #label <= 60 and label:byte(#label) ~= 195, "run link label must not end in broken UTF-8 lead byte")
end)

io.write(string.format("\nSummary: %d passed, %d failed\n", passed, #failed))
if #failed > 0 then os.exit(1) end
