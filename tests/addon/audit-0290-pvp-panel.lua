-- Regression tests for PvP panel behaviors: bounty claims, scoreboards, outside bounties,
-- Last Word parsing, Most Wanted, war displays/tagging, guild battles, strikes, blind spots,
-- enemy unit realms, and season ceremony marks.
-- Run with Lua 5.1 from the repository root. Synthetic data only.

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

local function setupClient(player, rank, savedDb)
    local c = newClient(player)
    if savedDb then
        c.env.UDLBlackLedgerCharDB = savedDb
        c.event("ADDON_LOADED", "UDLBlackLedger")
        c.event("PLAYER_LOGIN")
        c.event("GUILD_ROSTER_UPDATE")
    end
    local ns, env = c.ns, c.env
    local pe = ns.panelEnv
    local G = ns.panel
    local db = pe.db
    local clock = 1798500000
    env.time = function() return clock end
    env.GetTime = function() return clock - 1798000000 end
    env.GetServerTime = function() return clock end
    G.serverNow = function() return clock end
    ns.kosClock = function() return clock end
    G.realmNow = function() return ns.timestamp(clock):sub(1, 16) end
    G.today = function() return ns.timestamp(clock):sub(1, 10) end
    G.zoneName = function() return env.game.zone or "Orgrimmar" end
    pe.roster = {
        Rumor = {rank = "Inner Council", seat = "Officer", class = "WARLOCK", online = true},
        Morth = {rank = "Knight", class = "WARRIOR", online = true},
        Vigil = {rank = "Squire", class = "PRIEST", online = true},
        Hollow = {rank = "Knight", class = "ROGUE", online = true},
        Cora = {rank = "Inner Council", seat = "Officer", class = "PRIEST", online = true},
        Grave = {rank = "Inner Council", seat = "Arch Lich", class = "WARLOCK", online = true},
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
    local function now() return clock end
    return c, ns, env, pe, G, db, advance, now
end

local function sealWar(ns, db, innerJson, roster, now)
    local sJson = ns.buildSeal(innerJson, {Grave = true, Rumor = true, Cora = true}, now)
    for _, officer in ipairs({"Grave", "Rumor", "Cora"}) do
        ns.receive(db, sJson, officer, "Rumor", roster)
    end
end

-- 1. Second HK on an already-counted corpse does not claim a newly placed bounty.
runCheck("honor_claim_skips_repeat_corpse_within_30s", function()
    local _, ns, env, pe, G, db, advance, now = setupClient("Morth", "Knight")
    G.can.combatLog = false
    local hk = 10
    G.lastHK = hk
    env.GetPVPLifetimeStats = function() return hk end
    env.IsInInstance = function() return false, "none" end
    local target = {exists = true, name = "Krag", player = true, enemy = true, dead = true}
    env.UnitExists = function(u) return u == "target" and target.exists or false end
    env.UnitName = function(u) return u == "target" and target.name or nil end
    env.UnitIsPlayer = function(u) return u == "target" and target.player or false end
    env.UnitIsEnemy = function(a, b) return a == "player" and b == "target" and target.enemy or false end
    env.UnitIsDeadOrGhost = function(u) return u == "target" and target.dead or false end
    env.UnitClass = function() return "Warrior", "WARRIOR" end

    hk = hk + 1
    G.onBountyEvent("PLAYER_PVP_KILLS_CHANGED")
    check(#ns.hunt(db).pending == 0, "no bounty existed on first kill")

    advance(5)
    local bj = ns.buildBounty({placer = "Rumor", target = "Krag", gold = 20, reason = "Raid", days = 7, today = G.today(), clock = now()})
    check(ns.receive(db, bj, "Rumor", "Morth", pe.roster) == "bounty", "bounty received")

    advance(4)
    hk = hk + 1
    G.onBountyEvent("PLAYER_PVP_KILLS_CHANGED")
    check(#ns.hunt(db).pending == 0, "already-counted corpse must not queue newly placed bounty")
end)

-- 2. Dead friendly guildmate target never triggers a bounty claim.
runCheck("honor_claim_rejects_friendly_guildmate_target", function()
    local _, ns, env, pe, G, db, advance, now = setupClient("Morth", "Knight")
    G.can.combatLog = false
    local hk = 20
    G.lastHK = hk
    env.GetPVPLifetimeStats = function() return hk end
    env.IsInInstance = function() return false, "none" end
    local bj = ns.buildBounty({placer = "Rumor", target = "Sable", gold = 14, reason = "Hostile", days = 7, today = G.today(), clock = now()})
    check(ns.receive(db, bj, "Rumor", "Morth", pe.roster) == "bounty", "bounty placed before joining")

    advance(10)
    pe.roster.Sable = {rank = "Squire"}
    env.UnitExists = function(u) return u == "target" end
    env.UnitName = function(u) return u == "target" and "Sable" or nil end
    env.UnitIsPlayer = function(u) return u == "target" end
    env.UnitIsEnemy = function() return false end
    env.UnitIsDeadOrGhost = function(u) return u == "target" end
    env.UnitClass = function() return "Rogue", "ROGUE" end

    hk = hk + 1
    G.onBountyEvent("PLAYER_PVP_KILLS_CHANGED")
    check(#ns.hunt(db).pending == 0, "friendly guildmate target must not queue bounty")

    G.bountyDead("Sable", now())
    check(#ns.hunt(db).pending == 0, "bountyDead must guard against guildmates on roster")
end)

-- 3. Stale post-exit scoreboard in a city is ignored, and reload at settled board does not double-count.
runCheck("on_score_requires_pvp_and_dedups_reload", function()
    local c1, ns1, env1, pe1, G1, db1, advance, now = setupClient("Morth", "Knight")
    local wj = ns1.buildWarband("Morth", "Evening Raid", "Warsong Gulch", 10, now(), now())
    check(ns1.receive(db1, wj, "Morth", "Morth", pe1.roster) == "warband", "warband created")
    local band1 = ns1.warbandOf(db1, "Morth", now())

    env1.GetRealmName = function() return "Forever" end
    env1.UnitFactionGroup = function() return "Horde" end
    env1.GetBattlefieldWinner = function() return 0 end
    local board = {
        {name = "Morth-Forever", killingBlows = 3, honorableKills = 8, deaths = 1, honorGained = 120, faction = 0},
        {name = "Vigil-Forever", killingBlows = 2, honorableKills = 6, deaths = 2, honorGained = 100, faction = 0},
    }
    env1.C_PvP = {GetScoreInfo = function(i) return board[i] end}
    env1.GetNumBattlefieldScores = function() return #board end
    pe1.roster.Morth.full = "Morth-Forever"
    pe1.roster.Vigil.full = "Vigil-Forever"

    env1.game.inInstance, env1.game.kind, env1.game.zone = true, "pvp", "Warsong Gulch"
    G1.onZone()
    c1.event("UPDATE_BATTLEFIELD_SCORE")
    check(#ns1.warRecord(db1).recaps == 1, "one recap recorded in BG")
    check(band1.record.won == 1, "one warband win recorded in BG")

    -- Leave BG to Orgrimmar and receive stale scoreboard update.
    advance(15)
    env1.game.inInstance, env1.game.kind, env1.game.zone = false, "none", "Orgrimmar"
    G1.onZone()
    c1.event("UPDATE_BATTLEFIELD_SCORE")
    check(#ns1.warRecord(db1).recaps == 1, "stale city scoreboard must not add a second recap")
    check(band1.record.won == 1, "stale city scoreboard must not award a second win")
    check(ns1.warRecord(db1).recaps[1].place == "Warsong Gulch", "recap place stays Warsong Gulch")

    -- Reload while still inside BG at the final scoreboard.
    local c1b, ns1b, env1b, pe1b, G1b, db1b, advance1b, now1b = setupClient("Morth", "Knight")
    local wj2 = ns1b.buildWarband("Morth", "Night Band", "Warsong Gulch", 10, now1b(), now1b())
    ns1b.receive(db1b, wj2, "Morth", "Morth", pe1b.roster)
    env1b.GetRealmName = function() return "Forever" end
    env1b.UnitFactionGroup = function() return "Horde" end
    env1b.GetBattlefieldWinner = function() return 0 end
    env1b.C_PvP = {GetScoreInfo = function(i) return board[i] end}
    env1b.GetNumBattlefieldScores = function() return #board end
    pe1b.roster.Morth.full = "Morth-Forever"
    pe1b.roster.Vigil.full = "Vigil-Forever"
    env1b.game.inInstance, env1b.game.kind, env1b.game.zone = true, "pvp", "Warsong Gulch"
    G1b.onZone()
    c1b.event("UPDATE_BATTLEFIELD_SCORE")
    check(#ns1b.warRecord(db1b).recaps == 1 and ns1b.warbandOf(db1b, "Morth", now1b()).record.won == 1, "initial BG end counted")

    advance1b(8)
    local c2, ns2, env2, pe2, G2, db2 = setupClient("Morth", "Knight", db1b)
    env2.GetRealmName = function() return "Forever" end
    env2.UnitFactionGroup = function() return "Horde" end
    env2.GetBattlefieldWinner = function() return 0 end
    env2.C_PvP = {GetScoreInfo = function(i) return board[i] end}
    env2.GetNumBattlefieldScores = function() return #board end
    pe2.roster.Morth.full = "Morth-Forever"
    pe2.roster.Vigil.full = "Vigil-Forever"
    env2.game.inInstance, env2.game.kind, env2.game.zone = true, "pvp", "Warsong Gulch"
    c2.event("UPDATE_BATTLEFIELD_SCORE")
    check(#ns2.warRecord(db2).recaps == 1, "reload on final scoreboard must not duplicate recap")
    check(ns2.warbandOf(db2, "Morth", now1b()).record.won == 1, "reload on final scoreboard must not duplicate warband win")
end)

-- 4. Recap updates missing/corrected fields when player count stays the same.
runCheck("on_score_updates_fields_at_same_player_count", function()
    local c, ns, env, _, G, db = setupClient("Morth", "Knight")
    env.game.inInstance, env.game.kind, env.game.zone = true, "pvp", "Warsong Gulch"
    env.GetBattlefieldWinner = function() return 0 end
    env.UnitFactionGroup = function() return "Horde" end
    local rows = {
        {name = "Morth", killingBlows = 2, honorableKills = 4, deaths = 1, honorGained = nil, faction = 0},
        {name = "EnemyZ", killingBlows = 5, honorableKills = 6, deaths = 2, honorGained = nil, faction = 1},
    }
    env.C_PvP = {GetScoreInfo = function(i) return rows[i] end}
    env.GetNumBattlefieldScores = function() return #rows end
    G.recapDone = nil
    G.onScore()
    local r = ns.warRecord(db).recaps[1]
    check(r and r.honor == nil, "initial recap missing honor")

    rows[1].honorGained = 28
    G.onScore()
    check(r.honor == 28, "honor must update at same player count, got " .. tostring(r.honor))
end)

-- 5. Expired higher outside bounty does not hide active smaller outside bounty on same enemy.
runCheck("outside_bounty_expired_does_not_hide_active", function()
    local _, ns, env, _, G, db, advance, now = setupClient("Vigil", "Squire")
    ns.setFeature(db.ui, "outside", true)
    local t0 = now()
    env.BountyHunter = {
        GoldList = function()
            return {
                {target = "FoeAlert", by = "PlacerA", amt = 80000, exp = t0 + 5},
                {target = "FoeAlert", by = "PlacerB", amt = 60000, exp = t0 + 120},
            }
        end,
        GlobalList = function() return {} end,
    }
    G.outsideRead(true)
    advance(10)
    local shown = G.outsideNear({name = "FoeAlert"})
    check(shown, "active 6g outside bounty must alert after 8g bounty expires")
    local last = env.printed[#env.printed] or ""
    check(last:find("6g", 1, true) ~= nil, "alert must cite the active 6g bounty, got " .. tostring(last))
end)

-- 6. Last Word refuses multi-word enemy names and asks for first name only.
runCheck("last_word_refuses_multi_word_enemy_name", function()
    local _, ns, env, _, G, db = setupClient("Vigil", "Squire")
    ns.setFeature(db.ui, "lastword", true)
    ns.souls(db).held = 50
    env.IsInInstance = function() return false, "none" end
    local ok, err = pcall(G.lwLeave, "10 Dawn Blade")
    check(not ok, "multi-word enemy name must be rejected")
    check(ns.souls(db).held == 50, "rejected Last Word must spend 0 Souls")
    check(tostring(err):lower():find("first name", 1, true) ~= nil, "error must ask for first name only, got: " .. tostring(err))
end)

-- 7. Most Wanted excludes paid and expired bounties from open count and gold quotes.
runCheck("most_wanted_excludes_paid_and_expired_bounties", function()
    local _, ns, _, pe, G, db, _, now = setupClient("Rumor", "Inner Council")
    ns.setFeature(db.ui, "wars", true)
    ns.setFeature(db.ui, "bounties", true)
    local today = G.today()
    local baseOpen = G.figCells("worldpvp")[2][1]

    local b1Json = ns.buildBounty({placer = "Rumor", target = "Dune", reason = "Raid", gold = 19, days = 7, today = today, clock = now()})
    ns.receiveBounty(db, b1Json, ns.decode(b1Json), "Rumor", "Rumor", pe.roster, today)
    local b1 = db.bounties[ns.decode(b1Json).id]
    local c1Json = ns.buildBountyClaim(b1, "Vigil", {target = "Dune", zone = "Tanaris", at = now() + 1, source = "combat log"}, now() + 1)
    ns.receiveBounty(db, c1Json, ns.decode(c1Json), "Vigil", "Rumor", pe.roster, today)
    local p1Json = ns.buildBountyPaid(b1, ns.decode(c1Json).id, "Rumor", now() + 2)
    ns.receiveBounty(db, p1Json, ns.decode(p1Json), "Rumor", "Rumor", pe.roster, today)

    local pastDay = ns.shiftDay(today, -3)
    local b2Json = ns.buildBounty({id = "BH-rumor-exp", placer = "Rumor", target = "Fox", reason = "Old", gold = 9, days = 1, today = pastDay, clock = now() - 3 * 86400})
    ns.receiveBounty(db, b2Json, ns.decode(b2Json), "Rumor", "Rumor", pe.roster, today)

    check(G.figCells("worldpvp")[2][1] == baseOpen, "paid and expired bounties must not count as open")
    check(G.worldpvpReward("Dune") == nil, "paid bounty must not quote reward")
    check(G.worldpvpReward("Fox") == nil, "expired bounty must not quote reward")
end)

-- 8. Show this week labels whole-war personal, killer, and zone rows.
runCheck("war_score_lines_labels_whole_war_in_week_mode", function()
    local _, ns, _, pe, G, db, _, now = setupClient("Rumor", "Inner Council")
    local oldNow = now() - 8 * 86400
    local wj = ns.buildWarDeclare("Grave", "Ash Hall", "Camped", "open", nil, nil, oldNow)
    sealWar(ns, db, wj, pe.roster, oldNow)
    local w = ns.activeWars(db)[1]
    local kj = ns.buildWarEvent("Rumor", "kill", "Foe", "Mage", "Vale", oldNow + 60, "Ash Hall")
    ns.noteWarEvent(db, ns.decode(kj), "Rumor", oldNow + 60)

    G.warView.week = true
    G.warView.mine = true
    local rowsMine = {}
    G.warScoreLines(rowsMine, w)
    local txtMine = table.concat(rowsMine, "\n")
    check(txtMine:find("Your kills (whole war): 1", 1, true) ~= nil, "mine row must be labeled (whole war)")
    check(txtMine:find("Where (whole war): Vale 1", 1, true) ~= nil, "zone row must be labeled (whole war)")

    G.warView.mine = false
    local rowsAll = {}
    G.warScoreLines(rowsAll, w)
    local txtAll = table.concat(rowsAll, "\n")
    check(txtAll:find("Our killers (whole war):", 1, true) ~= nil, "killers row must be labeled (whole war)")
    G.warView.week = false
end)

-- 9. BG kills when warbg is off are not offered for tagging, and tagged kills keep their saved kill zone.
runCheck("war_tag_skips_bg_when_off_and_uses_saved_zone", function()
    local _, ns, env, pe, G, db, advance, now = setupClient("Rumor", "Inner Council")
    local wj = ns.buildWarDeclare("Grave", "Red Hall", "Rivalry", "kills", 10, nil, now())
    sealWar(ns, db, wj, pe.roster, now())
    local w = ns.activeWars(db)[1]

    -- Inside BG with warbg off: shareWar must not offer untagged kill.
    G.untagged = nil
    env.game.inInstance, env.game.kind, env.game.zone = true, "pvp", "Warsong Gulch"
    G.shareWar("kill", "Cedar", "Warrior", "Warsong Gulch", "", {})
    check(not G.untagged or #G.untagged == 0, "excluded BG kill must not enter G.untagged")

    -- Open-world kill in Valley, tagged after moving to Marsh: Valley gets the credit.
    env.game.inInstance, env.game.kind, env.game.zone = false, "none", "Valley"
    G.shareWar("kill", "FoeCherry", "Warrior", "Valley", "", {})
    advance(5)
    env.game.zone = "Marsh"
    local msg = G.tagKill("FoeCherry", "Red Hall")
    check(msg:find("counted", 1, true) ~= nil, "open-world tag succeeded")
    check((w.us.zones["Valley"] or 0) == 1 and (w.us.zones["Marsh"] or 0) == 0,
        "tagged kill must credit saved kill zone Valley, not Marsh")
end)

-- 10. Editing battle zone after My spot clears stale map ID and radius.
runCheck("battle_zone_edit_clears_stale_spot", function()
    local _, ns, env, _, G, db, _, now = setupClient("Rumor", "Inner Council")
    env.game.zone = "The Barrens"
    env.C_Map = {
        GetBestMapForUnit = function() return 1413 end,
        GetPlayerMapPosition = function() return {GetXY = function() return 0.5, 0.5 end} end,
        GetMapWorldSize = function() return 3000, 2000 end,
    }
    G.openView("wars")
    G.battleMode = true
    G.battleGuildBox:SetText("Silver Shield")
    G.battleWhenBox:SetText(ns.shiftDay(G.realmNow(), 1):sub(1, 10) .. " 20:00")
    G.battleSpot()
    check(G.battleForm.spot and G.battleForm.spot[1] == 1413 and G.battleForm.radius > 0, "spot recorded in The Barrens")

    G.battlePlaceBox:SetText("Ashenvale")
    G.battleWrite()
    local b = G.battleSelected()
    check(b and b.zone == "Ashenvale" and b.radius == 0, "editing zone must reset radius to 0")
    G.battleAccept(b)
    local _, inside = ns.battleAt(db, "Ashenvale", {1440, 0.5, 0.5}, b.start + 60, G.battleSize)
    check(inside == true, "battle in Ashenvale must not reject Ashenvale map 1440")
end)

-- 11. Strike deduplicates party members across joins and rejects invalid delay.
runCheck("strike_dedups_party_joins_and_rejects_bad_delay", function()
    local _, ns, env, pe, G, db, advance, now = setupClient("Vigil", "Squire")
    ns.setFeature(db.ui, "strike", true)
    local t0 = now()
    env.game.party = {"Morth"}
    local mJson = ns.buildStrike("mark", "Morth", {id = "Morth-" .. t0, mapID = 1413, x = 0.5, y = 0.5, place = "Crossroads", land = t0 + 600}, t0)
    ns.receiveStrike(db, mJson, ns.decode(mJson), "Morth", pe.roster, t0)
    local jMorth = ns.buildStrike("join", "Morth", {id = "Morth-" .. t0, secs = 60, n = 2}, t0)
    ns.receiveStrike(db, jMorth, ns.decode(jMorth), "Morth", pe.roster, t0)
    G.skIn("in")

    local rows = G.skRows(9)
    local summary = rows[#rows] and rows[#rows][1] or ""
    check(summary == "2 members in", "grouped party joins must deduplicate to 2 members in, got: " .. tostring(summary))

    -- After party splits and 65s elapses, skTick updates join count to 1.
    env.game.party = {}
    advance(65)
    local sent = {}
    pe.courier.broadcast = function(j) sent[#sent + 1] = j end
    G.skTick()
    check(#sent >= 1 and ns.decode(sent[#sent]).n == 1, "skTick must update join when party size shrinks")

    -- Invalid strike delay is rejected without shifting land time.
    local _, _, _, _, G2, db2, _, now2 = setupClient("Morth", "Knight")
    ns.setFeature(db2.ui, "strike", true)
    local t1 = now2()
    db2.strike = {id = "Morth-" .. t1, by = "Morth", mapID = 1413, x = 0.5, y = 0.5, place = "Crossroads", land = t1 + 600, joins = {}}
    local before = db2.strike.land
    local okBad = pcall(G2.skCmd, "add apples")
    check(not okBad and db2.strike.land == before, "invalid strike delay must error and keep land unchanged")
end)

-- 12. Strike checks waypointTo return when setting a map pin.
runCheck("strike_waypoint_failure_not_claimed_set", function()
    local _, ns, env, _, G, db, _, now = setupClient("Vigil", "Squire")
    env.TomTom = nil
    env.C_Map = env.C_Map or {}
    env.C_Map.SetUserWaypoint = function() return false end
    env.UiMapPoint = {CreateFromCoordinates = function(m, x, y) return {mapID = m, x = x, y = y} end}
    local t0 = now()
    ns.setFeature(db.ui, "strike", true)
    db.strike = {id = "Morth-" .. t0, by = "Morth", mapID = 1424, x = 0.5, y = 0.5, place = "Crossroads", land = t0 + 600, joins = {}}
    local skMsg = G.skLine("skgo")
    check(not skMsg:find("on your map", 1, true), "failed waypoint must not claim strike is on map: " .. tostring(skMsg))
end)

-- 13. Blind spots checks waypointTo return and watched status when pinning roads.
runCheck("roads_pin_failure_and_watched_message", function()
    local _, ns, env, _, G, db, _, now = setupClient("Vigil", "Squire")
    env.TomTom = nil
    env.C_Map = env.C_Map or {}
    env.C_Map.SetUserWaypoint = function() return false end
    env.UiMapPoint = {CreateFromCoordinates = function(m, x, y) return {mapID = m, x = x, y = y} end}

    local rdMsg = G.rdPin({name = "North Road", mapID = 1424, x = 0.4, y = 0.5})
    check(type(rdMsg) == "string" and not rdMsg:find("is on your map", 1, true),
        "failed waypoint must return non-nil failure string: " .. tostring(rdMsg))

    env.C_Map.SetUserWaypoint = function() return true end
    local t0 = now()
    local zones = ns.groundsFor(db, t0)
    local zone = zones[1]
    local road = ns.roadsOf(db, zone)[1]
    env.game.zone = zone
    G.myMapSpot = function() return road.mapID, road.x, road.y end
    db.shareLocation = true
    G.pvpPaused = false
    local cmdMsg = G.rdCmd(road.name)
    check(cmdMsg:find("is on your map", 1, true) and not cmdMsg:find("Nobody watches it", 1, true),
        "watched road pin must not say Nobody watches it: " .. tostring(cmdMsg))
end)

-- 14. Blind spots rdSpots matches G.mapSharing() and not G.pvpPaused.
runCheck("roads_spots_matches_guild_sharing_rule", function()
    local _, _, _, _, G, db, _, now = setupClient("Vigil", "Squire")
    local t0 = now()
    G.myMapSpot = function() return 1424, 0.5, 0.5 end
    db.shareLocation = true
    G.pvpPaused = true
    check(#G.rdSpots() == 0, "pvpPaused must exclude player from rdSpots")
    G.pvpPaused = false
    db.shareLocation = false
    db.banner = {by = "Vigil", at = t0}
    check(#G.rdSpots() == 1, "active Banner must include player in rdSpots")
end)

-- 15. Paid revenge bonus is no longer marked as owed.
runCheck("bounty_revenge_paid_not_marked_owed", function()
    local _, ns, _, pe, G, db, _, now = setupClient("Morth", "Knight")
    local t0 = now()
    local bj = ns.buildBounty({placer = "Morth", target = "Vexen", reason = "Ambush", gold = 24, revenge = 8, victim = "Vigil", today = G.today(), days = 7, clock = t0 - 100})
    local brec = ns.decode(bj)
    ns.receiveBounty(db, bj, brec, "Morth", "Morth", pe.roster, G.today())
    local b = db.bounties[brec.id]
    local cj = ns.buildBountyClaim(b, "Vigil", {target = "Vexen", zone = "Tanaris", at = t0 - 50, source = "honorable kill"}, t0 - 40)
    local crec = ns.decode(cj)
    ns.receiveBounty(db, cj, crec, "Vigil", "Morth", pe.roster, G.today())
    local pj = ns.buildBountyPaid(b, crec.id, "Morth", t0 - 10)
    ns.receiveBounty(db, pj, ns.decode(pj), "Morth", "Morth", pe.roster, G.today())
    G.refreshBounties()
    local lines = table.concat(G.bountyModernLines(b, G.today()), "\n")
    check(lines:find("Owed: the victim took their revenge", 1, true) == nil, "paid revenge bonus must not say Owed")
end)

-- 14. enemyIn preserves realm from UnitName when supplied.
runCheck("enemy_in_includes_realm_when_present", function()
    local _, _, env, _, G = setupClient("Vigil", "Squire")
    env.UnitExists = function(u) return u == "target" end
    env.UnitIsPlayer = function(u) return u == "target" end
    env.UnitIsEnemy = function(a, b) return a == "player" and b == "target" end
    env.UnitName = function(u) if u == "target" then return "Ael", "Sky" end end
    env.UnitClass = function() return "Mage", "MAGE" end
    local name = G.enemyIn("target")
    check(name == "Ael-Sky", "expected Ael-Sky from enemyIn, got " .. tostring(name))
end)

-- 15. Season-end ceremony draft does not repeat earlier seasons' personal marks.
runCheck("season_ceremony_draft_scoped_to_ending_season", function()
    local _, ns, env, _, G, db = setupClient("Morth", "Knight")
    local s1Info = ns.season(1700000000)
    local s1 = s1Info.n
    local m = ns.marks(db)
    m.counts.devoted = 1
    m.seasons[s1] = {devoted = 1}
    ns.seasonInfo(db, s1).closed = true
    local s2 = s1 + 1
    ns.seasonInfo(db, s2)
    local s3Start = s1Info.ends + 4 * 7 * 86400 + 100
    env.time = function() return s3Start end
    G.serverNow = function() return s3Start end
    G.groundsAt = nil
    G.groundsTick()
    local ceremony = ns.seasonInfo(db, s2).ceremony or ""
    check(ceremony:find("Marks earned: Myrkul's Devoted", 1, true) == nil,
        "season 2 ceremony must not repeat season 1 mark: " .. ceremony)
end)

io.write(string.format("\nSummary: %d passed, %d failed\n", passed, #failures))
if #failures > 0 then
    for _, f in ipairs(failures) do io.stderr:write("FAIL: " .. f .. "\n") end
    os.exit(1)
end
