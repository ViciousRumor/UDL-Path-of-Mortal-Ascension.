-- Regression tests for list-action binding and double-click guards across PvP and related screens.
-- Synthetic guild data only.

local h = assert(io.open("tests/addon/panel.lua", "rb"))
local source = h:read("*a"):gsub("\r\n", "\n")
h:close()
local cut = assert(source:find("local vigil, morth, rumor = newClient", 1, true))
local newClient = assert(loadstring(source:sub(1, cut - 1) .. "return newClient"))()

local failures = {}
local passed = 0

local function check(ok, msg)
    if not ok then error(tostring(msg or "check failed"), 2) end
end

local function runCheck(name, fn)
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
        io.write(string.format("%-58s PASS\n", name))
    else
        failures[#failures + 1] = name .. ": " .. tostring(err)
        io.write(string.format("%-58s FAIL: %s\n", name, tostring(err)))
    end
end

local function pressBtn(btn)
    btn:GetScript("OnClick")(btn)
end

local function setupClient(player, rank)
    local c = newClient(player)
    local ns, env = c.ns, c.env
    local pe = ns.panelEnv
    local G = ns.panel
    local db = pe.db
    local clock = os.time()
    env.time = function() return clock end
    env.GetTime = function() return clock end
    env.GetServerTime = function() return clock end
    G.serverNow = function() return clock end
    G.realmNow = function() return ns.timestamp(clock):sub(1, 16) end
    G.today = function() return ns.timestamp(clock):sub(1, 10) end
    G.zoneName = function() return "Orgrimmar" end
    pe.roster = {
        Rumor = {rank = "Inner Council", seat = "Officer", class = "WARLOCK", online = true},
        Morth = {rank = "Knight", class = "WARRIOR", online = true},
        Vigil = {rank = "Squire", class = "PRIEST", online = true},
        Hollow = {rank = "Knight", class = "ROGUE", online = true},
        Bone = {rank = "Knight", class = "MAGE", online = true},
    }
    if rank and pe.roster[player] then
        pe.roster[player].rank = rank
    end
    pe.courier = {
        broadcast = function() end,
        post = function() end,
        release = function() end,
        leave = function() end,
    }
    G.guildOK = function() return true end
    db.ui.undo = false
    local function advance(dt) clock = clock + dt end
    local function getClock() return clock end
    return c, ns, env, pe, G, db, advance, getClock
end

local function makeAutoBounty(ns, db, roster, me, who, target, at)
    ns.kosTake(db, {{k = "death", e = target, v = who, g = "Silver Oath", at = at}}, who, me, roster)
    ns.kosSettle(db, at)
    return ns.kosOpenBounty(db, target)
end

local function makePlacedBounty(ns, who, target, gold, at, today)
    local json = ns.buildBounty({placer = who, target = target, gold = gold, reason = "Wanted", days = 7, today = today, clock = at})
    return json, ns.decode(json)
end

-- 1. Bounties: pledge target stays bound by ID and pledgeBox clears on switch/disappear.
runCheck("bounties_pledge_redirect_and_draft_clear", function()
    local c, ns, _, pe, G, db, advance, now = setupClient("Rumor")
    local b1 = makeAutoBounty(ns, db, pe.roster, "Rumor", "Morth", "OakEnemy", now())
    check(b1 ~= nil, "automatic bounty opened")
    G.openView("bounties")
    check(G.boardRows()[G.bounty].target == "OakEnemy", "OakEnemy selected initially")
    G.pledgeBox:SetText("55")

    -- A newer automatic bounty arrives before refresh runs.
    advance(5)
    local b2 = makeAutoBounty(ns, db, pe.roster, "Rumor", "Hollow", "AshEnemy", now())

    pressBtn(G.pledgeButton)
    local oak = db.bounties[b1.id]
    local ash = db.bounties[b2.id]
    check((ns.myPledge(oak, "Rumor") and ns.myPledge(oak, "Rumor").gold or 0) == 55, "OakEnemy receives the typed pledge")
    check(ns.myPledge(ash, "Rumor") == nil, "AshEnemy must not receive the redirected pledge")
    check(G.pledgeBox:GetText() == "", "pledgeBox clears after pledging")

    -- Switching bounties clears unfinished draft gold.
    G.pledgeBox:SetText("40")
    pressBtn(pe.views.bounties.prev)
    check(G.pledgeBox:GetText() == "", "switching bounty clears typed pledge gold")
end)

-- 2. Bounties: guildwide Add gold does not double-add on double-click.
runCheck("bounties_gb_add_gold_no_double_click", function()
    local c, ns, _, pe, G, db, _, now = setupClient("Rumor")
    local j = ns.buildGuildBounty({placer = "Rumor", guild = "Iron Crest", gold = 30, shares = 5, reason = "Test", days = 7, zone = "", at = now()})
    local d = ns.decode(j)
    ns.receiveGuildBounty(db, j, d, "Rumor", "Rumor", pe.roster, now())
    G.openView("bounties")
    G.pledgeBox:SetText("30")
    pressBtn(G.pledgeButton)
    pressBtn(G.pledgeButton)
    local b = ns.gbBook(db)[d.id]
    check(#b.adds == 1 and b.adds[1].gold == 30, "double-clicking Add gold must only add gold once, got adds=" .. #b.adds)
end)

-- 3. Bounties: Withdraw, Remove, and Close it guard stale shifts and double-clicks.
runCheck("bounties_withdraw_remove_close_guards", function()
    local c, ns, _, pe, G, db, advance, now = setupClient("Rumor")
    local today = G.today()
    local j1, d1 = makePlacedBounty(ns, "Rumor", "Reed", 20, now(), today)
    advance(2)
    local j2, d2 = makePlacedBounty(ns, "Rumor", "Bramble", 25, now(), today)
    ns.receiveBounty(db, j1, d1, "Rumor", "Rumor", pe.roster, today)
    ns.receiveBounty(db, j2, d2, "Rumor", "Rumor", pe.roster, today)
    G.openView("bounties")
    check(G.boardRows()[G.bounty].id == d2.id, "Bramble is selected")

    -- Newer bounty arrives before refresh runs.
    advance(2)
    local j3, d3 = makePlacedBounty(ns, "Morth", "Corvus", 30, now(), today)
    ns.receiveBounty(db, j3, d3, "Morth", "Rumor", pe.roster, today)
    pressBtn(pe.views.bounties.withdraw)
    check(db.bounties[d2.id].status == "Withdrawn", "displayed Bramble was withdrawn")
    check(db.bounties[d3.id].status == "Open", "newly arrived Corvus stayed Open")

    -- Double-click Withdraw on remaining open bounties must not withdraw a second bounty.
    advance(5)
    local j4, d4 = makePlacedBounty(ns, "Rumor", "Willow", 15, now(), today)
    ns.receiveBounty(db, j4, d4, "Rumor", "Rumor", pe.roster, today)
    G.bounty = 1
    G.openView("bounties")
    pressBtn(pe.views.bounties.withdraw)
    pressBtn(pe.views.bounties.withdraw)
    local openMine = 0
    for _, b in pairs(db.bounties) do
        if b.status == "Open" and ns.sameName(b.placer, "Rumor") then openMine = openMine + 1 end
    end
    check(openMine == 1, "double-clicking Withdraw must leave the second open bounty open, openMine=" .. openMine)

    -- Double-click Remove on 2 placed bounties by others must only remove one.
    local j5, d5 = makePlacedBounty(ns, "Morth", "Thorn", 15, now(), today)
    advance(1)
    local j6, d6 = makePlacedBounty(ns, "Morth", "Briar", 15, now(), today)
    ns.receiveBounty(db, j5, d5, "Morth", "Rumor", pe.roster, today)
    ns.receiveBounty(db, j6, d6, "Morth", "Rumor", pe.roster, today)
    G.bounty = 1
    G.openView("bounties")
    pressBtn(pe.views.bounties.remove)
    pressBtn(pe.views.bounties.remove)
    local morthOpen = 0
    for _, id in ipairs({d3.id, d5.id, d6.id}) do
        if db.bounties[id].status == "Open" then morthOpen = morthOpen + 1 end
    end
    check(morthOpen == 2, "double-clicking Remove must only remove one bounty, morthOpen=" .. morthOpen)

    -- Guildwide Close it: double-click closes only one guild bounty.
    db.bounties = {}
    db.guildBounties = {}
    local g1 = ns.buildGuildBounty({placer = "Rumor", guild = "Iron Crest", gold = 30, shares = 5, reason = "A", days = 7, zone = "", at = now()})
    advance(2)
    local g2 = ns.buildGuildBounty({placer = "Rumor", guild = "Dusk Watch", gold = 30, shares = 5, reason = "B", days = 7, zone = "", at = now()})
    ns.receiveGuildBounty(db, g1, ns.decode(g1), "Rumor", "Rumor", pe.roster, now())
    ns.receiveGuildBounty(db, g2, ns.decode(g2), "Rumor", "Rumor", pe.roster, now())
    G.bounty = 1
    G.openView("bounties")
    pressBtn(pe.views.bounties.gbClose)
    pressBtn(pe.views.bounties.gbClose)
    local openGb = 0
    for _, b in pairs(ns.gbBook(db)) do if b.status == "Open" then openGb = openGb + 1 end end
    check(openGb == 1, "double-clicking Close it must only close one guild bounty, openGb=" .. openGb)
end)

-- 4. Bounties: Mark paid and This zone only guard stale shifts and double-clicks.
runCheck("bounties_mark_paid_and_gb_zone_guards", function()
    local c, ns, _, pe, G, db, advance, now = setupClient("Rumor")
    local g1 = ns.buildGuildBounty({placer = "Rumor", guild = "Iron Crest", gold = 30, shares = 5, reason = "A", days = 7, zone = "", at = now()})
    local d1 = ns.decode(g1)
    ns.receiveGuildBounty(db, g1, d1, "Rumor", "Rumor", pe.roster, now())
    advance(10)
    local c1 = ns.buildGbClaim(d1.id, "Morth", "FoeOne", "Iron Crest", "Orgrimmar", now())
    local c2 = ns.buildGbClaim(d1.id, "Hollow", "FoeTwo", "Iron Crest", "Orgrimmar", now() + 1)
    ns.receiveGuildBounty(db, c1, ns.decode(c1), "Morth", "Rumor", pe.roster, now() + 1)
    ns.receiveGuildBounty(db, c2, ns.decode(c2), "Hollow", "Rumor", pe.roster, now() + 1)

    G.openView("bounties")
    check(#ns.gbDebts(db, "Rumor") == 2, "two shares owed before clicking Mark paid")
    pressBtn(pe.views.bounties.paid)
    pressBtn(pe.views.bounties.paid)
    check(#ns.gbDebts(db, "Rumor") == 1, "double-clicking Mark paid must only pay one share")

    -- This zone only: double-clicking must not toggle back to Any zone, and stale guild bounty must not restrict shifted one.
    pressBtn(pe.views.bounties.gbZone)
    pressBtn(pe.views.bounties.gbZone)
    local b1 = ns.gbBook(db)[d1.id]
    check(ns.gbZone(b1, now() + 2) == "Orgrimmar", "double-clicking This zone only must stay restricted to Orgrimmar")

    advance(20)
    local g2 = ns.buildGuildBounty({placer = "Morth", guild = "Dusk Watch", gold = 30, shares = 5, reason = "B", days = 7, zone = "", at = now()})
    local d2 = ns.decode(g2)
    ns.receiveGuildBounty(db, g2, d2, "Morth", "Rumor", pe.roster, now())
    pressBtn(pe.views.bounties.gbZone)
    check(ns.gbZone(ns.gbBook(db)[d2.id], now() + 1) == "", "newly arrived Dusk Watch must not get zone-restricted when Iron Crest was displayed")
end)

-- 5. Duels: Won buttons stay bound to displayed match and do not settle two matches on double-click.
runCheck("duels_won_stale_match_and_double_click", function()
    local c, ns, _, pe, G, db, _, now = setupClient("Rumor")
    local id = "TR-rumor-cup"
    db.tourneys = {
        [id] = {
            id = id, organizer = "Rumor", name = "Cup", format = "single", bestOf = 1,
            rule = "", place = "", at = now(), state = "Running",
            fighters = {"Morth", "Vigil", "Hollow", "Bone"}, losses = {},
            rounds = {{{id = "1-1", a = "Morth", b = "Vigil"}, {id = "1-2", a = "Hollow", b = "Bone"}}},
        },
    }
    G.cupMatch = nil
    G.openView("duels")
    check(G.dgWinA:GetText() == "Won: Morth", "displays match 1 first")

    -- Second match finishes via system message before the UI redraws.
    pe.frame:Hide()
    G.onSystemLine("Hollow has defeated Bone in a duel")
    pe.frame:Show()
    check(G.dgWinA:GetText() == "Won: Morth", "button still displays Won: Morth before redraw")
    pressBtn(G.dgWinA)
    local r = db.tourneys[id].rounds[1]
    check(r[2].winner == nil, "stale click on Won: Morth must not award match 2 to Hollow")

    -- Now on match 1 cleanly, double-click Won: first -> only match 1 is settled.
    G.cupMatch = nil
    G.openView("duels")
    pressBtn(G.dgWinA)
    pressBtn(G.dgWinA)
    check(r[1].winner == "Morth" and r[2].winner == nil, "double-clicking Won: first must not settle match 2")
end)

-- 6. Duels: Sign up and Sign out guard stale cup shifts and double-clicks.
runCheck("duels_signup_signout_guards", function()
    local c, ns, _, pe, G, db, advance, now = setupClient("Vigil", "Squire")
    db.tourneys = {
        ["TR-rumor-Old"] = {id = "TR-rumor-Old", organizer = "Rumor", name = "Old", format = "single", bestOf = 1, rule = "", place = "", at = now(), state = "Sign-ups", fighters = {}, losses = {}, rounds = {}},
    }
    G.openView("duels")

    -- A newer cup arrives before refresh runs.
    advance(10)
    db.tourneys["TR-rumor-New"] = {id = "TR-rumor-New", organizer = "Rumor", name = "New", format = "single", bestOf = 1, rule = "", place = "", at = now(), state = "Sign-ups", fighters = {}, losses = {}, rounds = {}}
    pressBtn(G.dgJoin)
    check(#db.tourneys["TR-rumor-New"].fighters == 0, "stale Sign up must not join newly arrived New cup")

    -- Refresh onto New cup, double-click Sign up -> joins New cup only, not Old cup.
    G.openView("duels")
    pressBtn(G.dgJoin)
    pressBtn(G.dgJoin)
    check(#db.tourneys["TR-rumor-New"].fighters == 1 and #db.tourneys["TR-rumor-Old"].fighters == 0, "double-clicking Sign up must join only one cup")

    -- Sign out while in both cups: double-click must only leave one cup.
    db.tourneys["TR-rumor-Old"].fighters = {"Vigil"}
    G.openView("duels")
    pressBtn(G.dgQuit)
    pressBtn(G.dgQuit)
    check(#db.tourneys["TR-rumor-New"].fighters == 0 and #db.tourneys["TR-rumor-Old"].fighters == 1, "double-clicking Sign out must leave only one cup")
end)

-- 7. Wars: Next battle clamps to visible battles (max 6) and action buttons guard shifts/double-clicks.
runCheck("wars_next_clamped_and_actions_guarded", function()
    local c, ns, _, pe, G, db, advance, now = setupClient("Rumor")
    local battles = ns.battles(db)
    for i = 1, 7 do
        local b = ns.newBattle({by = "Rumor", guild = "Foe" .. i, zone = "Durotar", radius = 0, when = "2027-02-01 20:00", start = now() + 3600 + i, minutes = 30, team = 10, rules = "", now = now() + i})
        battles[b.id] = b
    end
    G.battleMode = true
    G.battleSel = 1
    G.openView("wars")
    for _ = 1, 8 do
        pressBtn(G.battleNextButton)
        check(G.battleSel >= 1 and G.battleSel <= 6, "Next battle must stay within 6 visible battles, got " .. tostring(G.battleSel))
    end

    -- Stale shift before refresh: newer challenge arrives, Accepted acts on displayed challenge (not shifted one).
    db.guildBattles = {}
    local bA = ns.newBattle({by = "Rumor", guild = "FoeA", zone = "Durotar", radius = 0, when = "2027-02-02 20:00", start = now() + 7200, minutes = 30, team = 10, rules = "", now = now()})
    ns.battles(db)[bA.id] = bA
    G.battleSel = 1
    G.openView("wars")
    advance(5)
    local bB = ns.newBattle({by = "Rumor", guild = "FoeB", zone = "Durotar", radius = 0, when = "2027-02-03 20:00", start = now() + 10800, minutes = 30, team = 10, rules = "", now = now()})
    ns.battles(db)[bB.id] = bB
    pressBtn(G.battleAcceptButton)
    check(bB.status == "Challenge" and bA.status == "Accepted", "Accepted must act on displayed FoeA, not newly arrived FoeB")

    -- Double-click Call off must not call off a second battle.
    G.battleSel = 1
    G.openView("wars")
    pressBtn(G.battleOffButton)
    pressBtn(G.battleOffButton)
    check(bB.status == "Off" and bA.status == "Accepted", "double-clicking Call off must only call off FoeB")
end)

-- 8. Battlegrounds: Join guards closed/shifted warband and double-click.
runCheck("battlegrounds_warband_join_guards", function()
    local c, ns, _, pe, G, db, advance, now = setupClient("Morth", "Knight")
    local w1 = ns.decode(ns.buildWarband("Rumor", "Iron Squad", "Any", 10, 0, now()))
    advance(2)
    local w2 = ns.decode(ns.buildWarband("Hollow", "Dusk Pack", "Any", 10, 0, now()))
    ns.receiveWarband(db, w1, "Rumor", pe.roster, now())
    ns.receiveWarband(db, w2, "Hollow", pe.roster, now())
    G.wbSel = 1
    G.openView("battlegrounds")
    check(G.wbSelected() and G.wbSelected().name == "Iron Squad", "Iron Squad selected")

    -- Displayed band closes before refresh runs.
    db.warbands[w1.id] = nil
    pressBtn(G.wbWidgets[9])
    check(ns.warbandOf(db, "Morth") == nil, "Join must not join shifted Dusk Pack when Iron Squad closed")

    -- Double-click Join must not send two joins.
    local sent = 0
    local origBroadcast = pe.courier.broadcast
    pe.courier.broadcast = function() sent = sent + 1 end
    G.openView("battlegrounds")
    pressBtn(G.wbWidgets[9])
    pressBtn(G.wbWidgets[9])
    pe.courier.broadcast = origBroadcast
    check(sent == 1, "double-clicking Join must only broadcast once, sent=" .. sent)
end)

-- 9. World PvP: Take off list, Kill on Sight, and Private note targeting & double-click rules.
runCheck("worldpvp_kos_and_note_guards", function()
    local c, ns, env, pe, G, db, _, now = setupClient("Rumor")
    local currentTarget = "Reed"
    env.UnitExists = function(u) return u == "target" and currentTarget ~= nil end
    env.UnitIsPlayer = function(u) return u == "target" and currentTarget ~= nil end
    env.UnitIsEnemy = function(_, u) return u == "target" and currentTarget ~= nil end
    env.UnitName = function(u) if u == "target" then return currentTarget end end
    env.UnitClass = function() return "Warrior", "WARRIOR" end
    env.UnitFactionGroup = function(u) return u == "player" and "Horde" or "Alliance" end

    for _, who in ipairs({"Reed", "Dune"}) do
        local j = ns.buildKos("Rumor", who, true, "Camped", now())
        ns.receiveWar(db, j, ns.decode(j), "Rumor", "Rumor", pe.roster, now())
    end
    G.openView("worldpvp")

    -- Removing typed Dune while targeting Reed must remove Dune, not Reed.
    G.kosName:SetText("Dune")
    pressBtn(G.kosRemove)
    check(ns.kosFind(db, "Dune") == nil and ns.kosFind(db, "Reed") ~= nil, "Take off list removes typed Dune and keeps targeted Reed")

    -- Double-click Take off list after Dune: cleared box must NOT remove targeted Reed.
    local jD = ns.buildKos("Rumor", "Dune", true, "Again", now() + 1)
    ns.receiveWar(db, jD, ns.decode(jD), "Rumor", "Rumor", pe.roster, now() + 1)
    G.kosName:SetText("Dune: ")
    pressBtn(G.kosRemove)
    pressBtn(G.kosRemove)
    check(ns.kosFind(db, "Dune") == nil and ns.kosFind(db, "Reed") ~= nil, "double-clicking Take off list must not fall back to target Reed")

    -- Adding to KOS with target Corvus and ONLY a reason (no colon) MUST still work!
    currentTarget = "Corvus"
    G.kosName:SetText("Camped Crossroads")
    pressBtn(G.kosAdd)
    local corvus = ns.kosFind(db, "Corvus")
    check(corvus ~= nil and corvus.note == "Camped Crossroads", "targeting Corvus with reason-only text must add Corvus")

    -- Clicking/typing a known enemy name without reason while targeting another enemy must NOT add the target with that name as reason.
    currentTarget = "Reed"
    G.kosName:SetText("Corvus")
    pressBtn(G.kosAdd)
    check(ns.kosFind(db, "Reed").note == "Camped", "typing known enemy name Corvus must not overwrite/use Reed as target")

    -- Private note: typing a name without colon while targeting Bramble must NOT write that name as Bramble's note.
    currentTarget = "Bramble"
    ns.setEnemyNote(db, "Bramble", "Old note")
    G.kosName:SetText("Dune")
    pressBtn(G.noteButton)
    check(ns.enemyNote(db, "Bramble") == "Old note", "typing Dune on Private note must not overwrite Bramble's note")

    -- Double-click Private note with empty box must not remove Bramble's note on second click.
    G.kosName:SetText("Bramble: New note")
    pressBtn(G.noteButton)
    pressBtn(G.noteButton)
    check(ns.enemyNote(db, "Bramble") == "New note", "double-clicking Private note must not clear Bramble's note")
end)

-- 10. Enemy intelligence: Track binds displayed enemy and ignores double-click stop.
runCheck("intel_track_press_guards", function()
    local c, ns, _, pe, G, db, advance, now = setupClient("Rumor")
    ns.receiveSights(db, ns.decode(ns.buildSights("Morth", {{name = "Alder", level = 60, class = "MAGE", zone = "Orgrimmar", mapID = 1, x = 0.4, y = 0.4, at = now()}}, now())), "Morth", pe.roster, now())
    G.openView("intel")

    advance(5)
    ns.receiveSights(db, ns.decode(ns.buildSights("Morth", {{name = "Brine", level = 60, class = "ROGUE", zone = "Orgrimmar", mapID = 1, x = 0.6, y = 0.6, at = now()}}, now())), "Morth", pe.roster, now())
    pressBtn(G.trackButton)
    pressBtn(G.trackButton)
    check(db.ui.tracked == "Alder", "Track must track displayed Alder and double-click must not immediately stop, got " .. tostring(db.ui.tracked))
end)

-- 11. Banner / Strike: /bl strike in/out are idempotent and Strike / I'm in guard double-click.
runCheck("strike_cmd_and_double_click", function()
    local c, ns, _, pe, G, db, _, now = setupClient("Rumor")
    -- Leader creates strike via skToggle double-click -> must stay active!
    G.openView("guildmap")
    pressBtn(G.skButton)
    pressBtn(G.skButton)
    check(G.skNow() ~= nil, "double-clicking Strike must not immediately call it off")

    -- Non-leader /bl strike in and /bl strike out are idempotent.
    local c2, ns2, _, pe2, G2, db2 = setupClient("Vigil", "Squire")
    db2.strike = ns.copyTable(db.strike)
    db2.strike.joins = {}
    G2.skCmd("out")
    check(not db2.strike.joins.vigil, "/bl strike out while outside must stay out")
    G2.skCmd("in")
    G2.skCmd("in")
    check(db2.strike.joins.vigil ~= nil, "/bl strike in twice must stay in")
    G2.skCmd("out")
    G2.skCmd("out")
    check(not db2.strike.joins.vigil, "/bl strike out twice must stay out")

    -- Double-clicking tracker line I'm in must not join then immediately leave.
    G2.skLine("skin")
    G2.skLine("skin")
    check(db2.strike.joins.vigil ~= nil, "double-clicking tracker I'm in must stay in")
end)

-- 12. Saga Book: Pin line binds by stable entry ID and guards double-click.
runCheck("saga_pin_stale_and_double_click", function()
    local c, ns, _, pe, G, db, advance, now = setupClient("Rumor")
    ns.sagaAdd(db, "S-1", now(), "Alder defeated foe one", {"Alder"})
    ns.sagaAdd(db, "S-2", now() + 1, "Alder defeated foe two", {"Alder"})
    G.sg.mode, G.sg.query, G.sg.sel = 3, "Alder", 1
    G.openView("saga")

    -- Newer matching line prepends into Search results before refresh runs.
    advance(5)
    ns.sagaAdd(db, "S-3", now(), "Alder defeated foe three", {"Alder"})
    pressBtn(G.sgPin)
    pressBtn(G.sgPin)
    local pins = ns.saga(db).pins
    check(#pins == 1 and pins[1].id == "S-2", "Pin line must pin displayed S-2 (not S-3) and double-click must not unpin")
end)

-- 13. Runs Boss Safeguard: markBoss binds displayed place/boss and guards double-click.
runCheck("runs_boss_safeguard_guards", function()
    local c, ns, _, pe, G, db, _, now = setupClient("Rumor")
    db.runs = {active = nil, list = {}}
    G.bossPick = {place = 1, boss = 1}
    G.openView("runs")
    local shownPlace = G.bossPlaceButton:GetText():gsub("^Dungeon: ", "")
    local shownBoss = G.bossNameButton:GetText():gsub("^Boss: ", "")

    -- Enter another dungeon before refresh runs.
    local otherPlace = shownPlace == "Dire Maul" and "Shadowfang Keep" or "Dire Maul"
    db.runs.active = {place = otherPlace, start = now()}
    pressBtn(G.bossMarkButton)
    local otherNeeded = true
    for _, m in ipairs(ns.markedBosses(db)) do
        if m.place == otherPlace then otherNeeded = false end
    end
    check(otherNeeded, "markBoss must not mark newly entered " .. otherPlace .. " when " .. shownPlace .. " was shown")

    -- Clean double-click on displayed boss must mark it once and not untoggle back to Needed.
    db.runs.active = nil
    G.openView("runs")
    pressBtn(G.bossMarkButton)
    pressBtn(G.bossMarkButton)
    check(not ns.bossNeeded(db, shownPlace, shownBoss), "double-clicking Do not count this boss must keep " .. shownBoss .. " not needed")
end)

io.write(string.format("\nSummary: %d passed, %d failed\n", passed, #failures))
if #failures > 0 then
    for _, f in ipairs(failures) do io.stderr:write("FAIL: " .. f .. "\n") end
    os.exit(1)
end
