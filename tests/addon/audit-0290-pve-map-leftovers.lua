-- Regression tests for map pin retry, Blackrock boss picker, Kill on Sight total count,
-- weekly Most Wanted victim counts, and enemy tracking pin status lines.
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
        io.write(string.format("%-60s PASS\n", name))
    else
        failures[#failures + 1] = name .. ": " .. tostring(err)
        io.write(string.format("%-60s FAIL: %s\n", name, tostring(err)))
    end
end

local function setupClient(player, rank)
    local c = newClient(player)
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

-- 1. Rejected world map pin leaves native dots visible and retries on the next stationary tick.
runCheck("hbd_world_pin_rejection_keeps_native_and_retries", function()
    local _, _, env, _, G, _, _, now = setupClient("Rumor")
    env.WorldMapFrame:Show()
    env.Minimap:Show()
    G.gm.members.Vigil = {mapID = 1413, x = 0.52, y = 0.48, class = "WARRIOR", level = 60, at = now()}
    G.gm.revision = (G.gm.revision or 0) + 1

    local function nativeVisible(key)
        local set = G.painter.sets[key]
        return set and set.dots[1] and set.dots[1]:IsShown() or false
    end

    G.mapTick()
    check(nativeVisible("world") and nativeVisible("minimap"), "native baseline must draw both maps")

    local worldAttempts, miniAttempts, allowWorld = 0, 0, false
    local pins = {
        RemoveAllWorldMapIcons = function() end,
        RemoveAllMinimapIcons = function() end,
        AddWorldMapIconMap = function(_, _, frame)
            worldAttempts = worldAttempts + 1
            if not allowWorld then return false end
            frame:Show()
            return true
        end,
        AddMinimapIconMap = function(_, _, frame)
            miniAttempts = miniAttempts + 1
            frame:Show()
            return true
        end,
    }
    env.LibStub = function(key)
        if key == "HereBeDragons-Pins-2.0" then return pins end
    end

    G.mapTick()
    check(G.mapVia == nil, "rejected world pin must not claim HereBeDragons")
    check(nativeVisible("world") and nativeVisible("minimap"), "native dots must stay visible when world pin is rejected")
    check(worldAttempts == 1 and miniAttempts == 0, "minimap add skipped after world pin rejection")

    allowWorld = true
    G.mapTick()
    check(worldAttempts == 2 and miniAttempts == 1,
        string.format("stationary next tick must retry HBD pins (w=%d m=%d via=%s)", worldAttempts, miniAttempts, tostring(G.mapVia)))
    check(G.mapVia == "HereBeDragons", "recovered tick must use HereBeDragons")
    check(not nativeVisible("world") and not nativeVisible("minimap"), "native dots hidden after HBD succeeds")

    -- Partial rejection (one valid guildmate, one invalid mapID) keeps the valid guildmate pinned via HBD.
    G.gm.members.Morth = {mapID = 99999, x = 0.44, y = 0.46, class = "MAGE", level = 60, at = now()}
    G.gm.revision = (G.gm.revision or 0) + 1
    pins.AddWorldMapIconMap = function(_, _, frame, mapID)
        worldAttempts = worldAttempts + 1
        if mapID == 99999 then return false end
        frame:Show()
        return true
    end
    G.mapTick()
    check(G.mapVia == "HereBeDragons", "valid guildmate stays pinned when another member has an unmappable zone")
end)

-- 2. Boss picker uses active.bosses so Upper Blackrock Spire is selected when an Upper boss is dead.
runCheck("boss_picker_updates_to_upper_blackrock_spire", function()
    local _, ns, env, _, G, db, _, now = setupClient("Morth", "Knight")
    local run = ns.runs(db)
    run.active = {
        place = "Blackrock Spire",
        kind = "party",
        start = now(),
        bosses = {{name = "Pyroguard Emberseer", at = now() + 60}},
        with = {"Vigil"},
        deaths = 0,
    }
    local prog = ns.dungeonProgress(db)
    check(prog and prog.place == "Upper Blackrock Spire", "progress shows Upper Blackrock Spire")

    G.bossPick = {place = 1, boss = 1}
    local pickPlace = G.bossTarget(run.active)
    check(pickPlace == "Upper Blackrock Spire", "bossTarget must pick Upper Blackrock Spire, got " .. tostring(pickPlace))

    env.game.zone = "Blackrock Spire"
    env.game.inInstance, env.game.kind = true, "party"
    local markMsg = G.markBoss()
    check(markMsg:find("Upper Blackrock Spire", 1, true) ~= nil, "markBoss must apply to Upper Blackrock Spire, got: " .. tostring(markMsg))

    -- Starting empty defaults to Lower Blackrock Spire, then upgrades to Upper when Emberseer dies.
    local start2 = now() + 3600
    run.active = {
        place = "Blackrock Spire",
        kind = "party",
        start = start2,
        bosses = {},
        with = {"Vigil"},
        deaths = 0,
    }
    local placeBefore = G.bossTarget(run.active)
    check(placeBefore == "Lower Blackrock Spire", "empty Blackrock Spire defaults to Lower, got " .. tostring(placeBefore))

    run.active.bosses[1] = {name = "Pyroguard Emberseer", at = start2 + 120}
    local placeComputed = G.bossCompute(run.active, false)
    check(placeComputed == "Upper Blackrock Spire", "bossCompute must switch to Upper after Upper boss kill, got " .. tostring(placeComputed))
    local placeAfter = G.bossTarget(run.active)
    check(placeAfter == "Upper Blackrock Spire", "bossTarget must switch to Upper after Upper boss kill, got " .. tostring(placeAfter))

    -- Manual cycling via bossPlaceButton must not be overridden during the same run.
    local start3 = now() + 7200
    run.active = {
        place = "Blackrock Spire",
        kind = "party",
        start = start3,
        bosses = {},
        with = {"Vigil"},
        deaths = 0,
    }
    G.bossTarget(run.active)
    G.openView("sacrifice")
    if G.bossPlaceButton then
        G.bossPlaceButton:GetScript("OnClick")(G.bossPlaceButton)
        local manualPlace = G.bossCompute(run.active, false)
        run.active.bosses[1] = {name = "Pyroguard Emberseer", at = start3 + 90}
        local afterManual = G.bossTarget(run.active)
        check(afterManual == manualPlace, "manual place selection must not be overwritten mid-run")
    end
end)

-- 3. World PvP Kill on Sight header figure counts all names rather than capping at 30.
runCheck("worldpvp_kos_header_counts_all_names_past_30", function()
    local _, ns, _, _, G, db, _, now = setupClient("Rumor")
    local gw = ns.guildWar(db)
    gw.kos = {}
    for i = 1, 33 do
        local n = string.format("Foe%02d", i)
        gw.kos[n] = {name = n, by = "Rumor", at = now() + i}
    end
    local cells = G.figCells("worldpvp")
    check(cells[3][1] == 33, "expected 33 Kill on Sight names in summary card, got " .. tostring(cells[3][1]))
    check(cells[3][2] == "on Kill on Sight", "unexpected Kill on Sight card label")

    local shown, more = G.kosNames()
    check(#shown == ns.KOS_SHOWN, "displayed KoS list still caps at KOS_SHOWN")
    check(more ~= nil and more:find("3 older", 1, true) ~= nil, "overflow text still mentions remaining 3 names")
end)

-- 4. Weekly Most Wanted counts only victims from the current week and updates tooltip text.
runCheck("weekly_most_wanted_counts_only_this_weeks_victims", function()
    local _, ns, _, pe, G, db, _, now = setupClient("Rumor")
    local gw = ns.guildWar(db)
    gw.enemies = {}
    gw.kos = {}

    local lastWeek = now() - 7 * 86400
    ns.noteWarEvent(db, {kind = "death", enemy = "Tide", class = "MAGE", guild = "Sea", zone = "Marsh", at = lastWeek, week = ns.weekKey(lastWeek)}, "Vigil", lastWeek)
    ns.noteWarEvent(db, {kind = "death", enemy = "Tide", class = "MAGE", guild = "Sea", zone = "Marsh", at = now(), week = ns.weekKey(now())}, "Morth", now())
    ns.noteWarEvent(db, {kind = "death", enemy = "Tide", class = "MAGE", guild = "Sea", zone = "Marsh", at = now() + 5, week = ns.weekKey(now())}, "Morth", now() + 5)

    local weekRows = ns.mostWanted(db, now(), false, 10)
    check(#weekRows == 1 and weekRows[1].name == "Tide", "Tide listed this week")
    check(weekRows[1].killedUs == 2, "weekly kills = 2, got " .. tostring(weekRows[1].killedUs))
    check(weekRows[1].victims == 1, "weekly victims must be 1, got " .. tostring(weekRows[1].victims))

    local allRows = ns.mostWanted(db, now(), true, 10)
    check(allRows[1].killedUs == 3 and allRows[1].victims == 2, "all-time must still count both victims")

    db.ui.wantedAllTime = false
    G.openView("worldpvp")
    local row = pe.views.worldpvp and pe.views.worldpvp.mWanted and pe.views.worldpvp.mWanted.rows and pe.views.worldpvp.mWanted.rows[1]
    check(row and row.tipLines, "worldpvp row tooltip present")
    local tipText = table.concat(row.tipLines, "\n")
    check(tipText:find("Killed 2 of us (1 member), we killed 0, this week", 1, true) ~= nil,
        "weekly tooltip must show 1 member, got: " .. tipText)

    -- Legacy pre-fix weekly entry without per-week victims omits member count instead of showing all-time count.
    gw.enemies.LegacyFoe = {
        killedUs = 5,
        weKilled = 0,
        victims = {Vigil = 3, Morth = 2},
        week = {[ns.weekKey(now())] = {killedUs = 2, weKilled = 0}},
        lastSeen = now(),
    }
    ns.wantedChanged(db)
    local legacyRows = ns.mostWanted(db, now(), false, 10)
    local legacy
    for _, r in ipairs(legacyRows) do if r.name == "LegacyFoe" then legacy = r end end
    check(legacy and legacy.victims == nil, "legacy weekly row without weekly victims must not inherit all-time victim count")
    G.openView("worldpvp")
    local foundLegacyTip = false
    for _, r in ipairs(pe.views.worldpvp.mWanted.rows) do
        if r:IsShown() and r.whoParts and r.whoParts.name == "LegacyFoe" then
            local t = table.concat(r.tipLines or {}, "\n")
            check(t:find("Killed 2 of us, we killed 0, this week", 1, true) ~= nil,
                "legacy weekly tooltip must omit member count, got: " .. t)
            foundLegacyTip = true
        end
    end
    check(foundLegacyTip, "legacy row rendered in worldpvp")
end)

-- 5. Enemy intelligence does not claim a pin exists when neither TomTom nor C_Map can set one.
runCheck("enemy_intel_track_line_checks_pin_creation", function()
    local _, ns, env, _, G, db, _, now = setupClient("Rumor")
    env.TomTom = nil
    env.C_Map = nil
    ns.setFeature(db.ui, "sights", true)
    ns.sights(db).briar = {name = "Briar", zone = "Vale", mapID = 1417, x = 0.2, y = 0.3, at = now(), by = "Hollow"}

    local startMsg = G.trackStart("Briar")
    check(startMsg:find("A pin marks the spot", 1, true) == nil, "start message must not claim a pin without map API")

    local rows = {}
    G.sightRows(rows, {})
    check(rows[1] and rows[1]:find("The pin is where", 1, true) == nil,
        "sightRows must not claim a pin exists when none could be set, got: " .. tostring(rows[1]))
    check(rows[1]:find("no map pin", 1, true) ~= nil,
        "sightRows must report no map pin when none could be set, got: " .. tostring(rows[1]))

    -- When C_Map waypoint creation works, the pin message is shown.
    G.trackStop()
    local pin
    env.UiMapPoint = {CreateFromCoordinates = function(m, x, y) return {uiMapID = m, position = {x = x, y = y}} end}
    env.C_Map = {
        CanSetUserWaypointOnMap = function() return true end,
        SetUserWaypoint = function(p) pin = p end,
        GetUserWaypoint = function() return pin end,
        ClearUserWaypoint = function() pin = nil end,
    }
    local startWithPin = G.trackStart("Briar")
    check(startWithPin:find("A pin marks the spot", 1, true) ~= nil, "start message confirms pin when C_Map works")
    local rows2 = {}
    G.sightRows(rows2, {})
    check(rows2[1] and rows2[1]:find("The pin is where a guildmate stood: seen near here.", 1, true) ~= nil,
        "sightRows confirms pin when C_Map works, got: " .. tostring(rows2[1]))
end)

io.write(string.format("\nSummary: %d passed, %d failed\n", passed, #failures))
if #failures > 0 then
    for _, f in ipairs(failures) do io.stderr:write("FAIL: " .. f .. "\n") end
    os.exit(1)
end
