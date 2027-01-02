-- Regression tests for PvP settings, alerts, voice cooldowns, and background ticks.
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
    local function setClock(t) clock = t end
    local function now() return clock end
    return c, ns, env, pe, G, db, advance, now, setClock
end

-- 1. Quick bounty edit box rejects invalid numbers and keeps the previous saved amount.
runCheck("quick_bounty_rejects_invalid_and_keeps_saved", function()
    local _, ns, env, pe, G, db = setupClient("Morth", "Knight")
    G.openView("settings")
    G.stGo(G.stFind("Fights"))
    G.refreshSettings()

    local box = env.UDLBlackLedgerQuickGold
    check(box ~= nil, "quick gold edit box exists")
    local status = pe.status

    box:SetText("12")
    box:GetScript("OnEnterPressed")(box)
    check(db.ui.quickGold == 12 and ns.quickGold(db.ui) == 12, "valid quick bounty saved as 12")
    check(box:GetText() == "12", "box displays 12")

    for _, bad in ipairs({"0", "-5", "abc", "100001", "5.5", ""}) do
        status:SetText("")
        box:SetText(bad)
        box:GetScript("OnEnterPressed")(box)
        check(db.ui.quickGold == 12 and ns.quickGold(db.ui) == 12, "invalid input '" .. bad .. "' must keep 12, got " .. tostring(db.ui.quickGold))
        check((status:GetText() or "") ~= "", "invalid input '" .. bad .. "' must show status message")
        check(box:GetText() == "12", "box restores 12 after invalid '" .. bad .. "'")
    end

    status:SetText("")
    box:SetText("0")
    box:GetScript("OnEditFocusLost")(box)
    check(db.ui.quickGold == 12 and (status:GetText() or "") ~= "" and box:GetText() == "12", "focus loss also rejects 0 cleanly")

    box:SetText("25")
    box:GetScript("OnEnterPressed")(box)
    check(db.ui.quickGold == 25 and (status:GetText() or "") == "" and box:GetText() == "25", "valid input 25 updates and clears status")
end)

-- 2. Custom leader call edit box surfaces validation errors and keeps previous call.
runCheck("leader_call_surfaces_validation_error", function()
    local _, ns, env, pe, G, db = setupClient("Morth", "Knight")
    G.openView("settings")
    G.stGo(G.stFind("Leader calls"))
    G.refreshSettings()

    local box = env.UDLBlackLedgerOwnCall1
    check(box ~= nil, "custom leader call box 1 exists")
    local status = pe.status

    box:SetText("Hold gate")
    box:GetScript("OnEnterPressed")(box)
    check(ns.callConf(db.ui).own["1"] and ns.callConf(db.ui).own["1"].text == "Hold gate", "valid custom call saved")

    status:SetText("")
    box:SetText("This call is way too long")
    box:GetScript("OnEnterPressed")(box)
    check((status:GetText() or "") ~= "", "too-long call must surface error in status")
    check(ns.callConf(db.ui).own["1"].text == "Hold gate", "previous valid call stays saved")
    check(box:GetText() == "Hold gate", "box restores previous valid call")

    status:SetText("")
    box:SetText("Another overly long call!!")
    box:GetScript("OnEditFocusLost")(box)
    check((status:GetText() or "") ~= "" and ns.callConf(db.ui).own["1"].text == "Hold gate" and box:GetText() == "Hold gate",
        "focus loss also surfaces error and restores box")
end)

-- 3. Ended war, broken pact, and warden removal/approval alerts do not play offer/horn voice lines.
runCheck("ended_alerts_suppress_offer_voice_lines", function()
    local _, ns, env, _, G, db, advance, now = setupClient("Morth", "Knight")
    ns.setFeature(db.ui, "myrkulvoice", true)
    ns.setFeature(db.ui, "wars", true)
    ns.setFeature(db.ui, "pacts", true)
    ns.setFeature(db.ui, "wardens", true)

    local voiceFiles, soundFiles = {}, {}
    env.PlaySoundFile = function(file)
        if tostring(file):find("\\Voice\\", 1, true) then
            voiceFiles[#voiceFiles + 1] = file
        else
            soundFiles[#soundFiles + 1] = file
        end
        return true
    end
    env.PlaySound = function(kit) soundFiles[#soundFiles + 1] = kit end

    -- Ended war via warTickUi
    local t0 = now()
    local w = {id = "W-end-1", guild = "Iron Crest", grievance = "Test", by = "Grave", declaredAt = t0 - 1000, ends = t0 - 10,
        status = "Active", goal = "kills", count = 20,
        us = {total = 5, members = {}, zones = {}, days = {}}, them = {total = 2, members = {}, zones = {}, days = {}}, slain = {}}
    ns.wars(db)["W-end-1"] = w
    G.warTickAt = nil
    G.warTickUi()

    -- Broken Blood Pact via onBondHeard
    advance(5)
    G.vc.at = nil
    G.onBondHeard("bond-unpact", {by = "Vigil", partner = "Morth"}, false)

    -- Warden approval and removal via onBondHeard
    advance(5)
    G.vc.at = nil
    G.onBondHeard("bond-warden-seal", {by = "Rumor", member = "Morth", ok = true}, false)
    advance(5)
    G.vc.at = nil
    G.onBondHeard("bond-warden-seal", {by = "Rumor", member = "Morth", ok = false}, false)

    check(#voiceFiles == 0, "ended/broken/warden-status alerts must not play offer/horn voice files, got: " .. table.concat(voiceFiles, ", "))
    check(#soundFiles >= 3, "fallback neutral alert sounds still played")
end)

-- 4. Turning off Guild sightings clears db.ui.tracked and removes TomTom/map pins immediately.
runCheck("sightings_off_clears_tracked_and_tomtom_pin", function()
    local _, ns, env, _, G, db, _, now = setupClient("Morth", "Knight")
    local removed = {}
    env.TomTom = {
        AddWaypoint = function(_, mapID, x, y, opts) return "tt-uid-1" end,
        RemoveWaypoint = function(_, uid) removed[#removed + 1] = uid end,
    }
    ns.setFeature(db.ui, "sightings", true)
    local t = now()
    ns.sights(db).daybreak = {name = "Daybreak", zone = "Hillsbrad", mapID = 1424, x = 0.4, y = 0.5, at = t, by = "Vigil"}

    G.trackStart("Daybreak")
    check(db.ui.tracked == "Daybreak" and G.trackArrow == "tt-uid-1", "tracking active with TomTom pin")

    G.openView("settings")
    G.stGo(G.stFind("Feature switches"))
    local btn = G.choiceButtons and G.choiceButtons["Guild sightings"]
    if btn then
        btn:GetScript("OnClick")(btn)
    else
        ns.setFeature(db.ui, "sightings", false)
    end

    check(not G.sightsOn(), "sightings switched off")
    check(db.ui.tracked == nil, "db.ui.tracked cleared immediately when sightings turned off")
    check(G.trackArrow == nil and G.trackArrows == nil and #removed >= 1 and removed[1] == "tt-uid-1", "TomTom pin removed immediately")

    -- Map user waypoint fallback when TomTom is absent
    env.TomTom = nil
    local clearedMap = 0
    local pin = nil
    env.C_Map = {
        CanSetUserWaypointOnMap = function() return true end,
        SetUserWaypoint = function(pt) pin = pt end,
        GetUserWaypoint = function() return pin end,
        ClearUserWaypoint = function() pin = nil; clearedMap = clearedMap + 1 end,
    }
    env.UiMapPoint = {CreateFromCoordinates = function(m, x, y) return {uiMapID = m, position = {x = x, y = y}} end}
    ns.setFeature(db.ui, "sightings", true)
    ns.sights(db).daybreak.at = now()
    G.trackStart("Daybreak")
    check(db.ui.trackPin ~= nil and pin ~= nil, "map pin placed")
    ns.setFeature(db.ui, "sightings", false)
    check(db.ui.tracked == nil and db.ui.trackPin == nil and clearedMap == 1, "map pin cleared immediately when sightings off")
end)

-- 5. G.soulTick suppresses Hunger alert and sound when Souls feature switch is off.
runCheck("soul_tick_skips_hunger_alerts_when_souls_feature_off", function()
    local _, ns, env, _, G, db, _, now, setClock = setupClient("Morth", "Knight")
    local dayStart = now() - now() % 86400
    local hw = ns.hungerDay(dayStart)[1]
    setClock(hw.start + 60)

    db.ui.soulsOff = false
    db.ui.hungerAlerts = true
    ns.setFeature(db.ui, "souls", false)

    local banners, sounds = {}, {}
    G.bigAlert = function(msg) banners[#banners + 1] = msg end
    env.PlaySoundFile = function(file) sounds[#sounds + 1] = file; return true end
    env.PlaySound = function(kit) sounds[#sounds + 1] = tostring(kit) end

    G.hungerSeen = nil
    G.soulTick()
    check(G.hungerSeen == nil and #banners == 0 and #sounds == 0,
        "Hunger alert/sound must not fire while Souls feature switch is off")

    ns.setFeature(db.ui, "souls", true)
    G.soulTick()
    check(G.hungerSeen == hw.id and #banners == 1 and #sounds == 1,
        "Hunger alert/sound fires once Souls feature switch is turned back on")
end)

-- 6. Claimed Grounds flagOK requires PvP flag when Needs PvP flag is set, and counts Zone alone even when unflagged.
runCheck("claimed_grounds_flag_ok_logic", function()
    local _, ns, env, _, G, db, advance, now = setupClient("Morth", "Knight")
    ns.setFeature(db.ui, "grounds", true)
    local server = now()
    local zones = ns.groundsFor(db, server)
    local activeZone = zones[1]
    env.game.zone = activeZone
    env.game.inInstance, env.game.kind = false, "none"

    local function mins()
        local list = ns.groundsNow(db, now())
        for _, st in ipairs(list) do
            if st.zone == activeZone then return st.z.presence.Morth or 0 end
        end
        return 0
    end

    local function tickWith(flagVal, zoneOnly)
        advance(65)
        G.lastActive = now()
        G.groundsAt = nil
        db.ui.groundsZoneOnly = zoneOnly
        env.UnitIsPVP = function() return flagVal end
        local before = mins()
        G.groundsTick()
        return mins() - before
    end

    check(tickWith(nil, false) == 0, "Needs PvP flag + hidden flag (nil) must add 0 minutes")
    check(tickWith(false, false) == 0, "Needs PvP flag + unflagged (false) must add 0 minutes")
    check(tickWith(true, false) == 1, "Needs PvP flag + flagged (true) must add 1 minute")
    check(tickWith(false, true) == 1, "Zone alone + unflagged (false) must add 1 minute")
    check(tickWith(nil, true) == 1, "Zone alone + hidden flag (nil) must add 1 minute")
end)

-- 7. Expired Last Word stake settles and returns Souls even after Last Word switch is turned off.
runCheck("last_word_expired_stake_settles_when_feature_off", function()
    local _, ns, _, _, G, db, advance = setupClient("Morth", "Knight")
    ns.setFeature(db.ui, "lastword", true)
    db.ui.soulsOff = false
    ns.souls(db).held = 70

    G.lwLeave("10 Moth")
    check(ns.souls(db).held == 60 and ns.lastWordMine(db, "Morth") ~= nil, "10 Souls staked")

    ns.setFeature(db.ui, "lastword", false)
    advance(ns.LASTWORD_SECONDS + 10)
    G.pfTickAt = nil
    G.pfTick()

    check(ns.souls(db).held == 70, "expired stake must return 10 Souls even with Last Word off, got held=" .. ns.souls(db).held)
    check(ns.lastWordMine(db, "Morth") == nil, "expired stake marked settled")
end)

-- 8. Personal Guild bounty split button updates cleanly when gbShares is reset.
runCheck("guild_bounty_split_button_updates_on_refresh", function()
    local _, _, _, _, G, db = setupClient("Morth", "Knight")
    G.openView("settings")
    G.stGo(G.stFind("Fights"))
    G.refreshSettings()

    local b = G.choiceButtons and G.choiceButtons["Guild bounty"]
    check(b ~= nil, "Guild bounty split button exists")
    check(b:GetText() == "10 kills", "starts at 10 kills")
    b:GetScript("OnClick")(b)
    check(db.ui.gbShares == 15 and b:GetText() == "15 kills", "cycles to 15 kills")

    db.ui.gbShares = nil
    G.refreshSettings()
    check(b:GetText() == "10 kills", "updates back to 10 kills after reset")
end)

-- 9. Outside bounty read failure reports via ns.otherCall so Settings sees non-ready state.
runCheck("outside_read_reports_failure_to_other_ready", function()
    local _, ns, env, _, G, db = setupClient("Morth", "Knight")
    ns.setFeature(db.ui, "outside", true)

    env.BountyHunter = {GoldList = function() return nil end, GlobalList = function() return nil end}
    check(ns.otherHere("bountyhunter") == true, "BountyHunter is present")
    G.outsideRead(true)
    check(G.outside.state == "changed" and ns.otherReady("bountyhunter") == false,
        "nil list return must mark bountyhunter not ready")

    env.BountyHunter = {GoldList = function() return {} end, GlobalList = function() return {} end}
    G.outsideRead(true)
    check(G.outside.state == "read" and ns.otherReady("bountyhunter") == true,
        "valid list return restores ready state")

    env.BountyHunter = {GoldList = function() return {{bad = true}} end, GlobalList = function() return {} end}
    G.outsideRead(true)
    check(G.outside.state == "changed" and ns.otherReady("bountyhunter") == false,
        "unreadable rows mark bountyhunter not ready")
end)

-- 10. Incoming teammate premade alert respects player's chosen Premade check minimum.
runCheck("likely_heard_respects_chosen_minimum", function()
    local _, ns, env, _, G, db = setupClient("Morth", "Knight")
    ns.setFeature(db.ui, "likely", true)
    env.game.inInstance, env.game.kind = true, "pvp"
    db.ui.likelyMin = 10

    local low = G.likelyHeard(3, "Vigil")
    check(low == nil and G.likelyNow == nil, "teammate alert below chosen minimum must be ignored")

    local high = G.likelyHeard(10, "Vigil")
    check(high == 10 and G.likelyNow and G.likelyNow.n == 10, "teammate alert at chosen minimum shows")
end)

-- 11. Two war alerts with the same voice line inside cooldown do not play over each other.
runCheck("myrkul_voice_prevents_same_line_overlap_in_cooldown", function()
    local _, ns, env, _, G, db, advance = setupClient("Morth", "Knight")
    ns.setFeature(db.ui, "myrkulvoice", true)
    local played = {}
    env.PlaySoundFile = function(file) played[#played + 1] = file; return true end

    G.vc.at, G.vc.line = nil, nil
    G.warHit({kind = "blacklist", by = "Vigil", enemy = "FoeOne"})
    G.warHit({kind = "blacklist", by = "Vigil", enemy = "FoeTwo"})
    check(#played == 1, "two same-line voice alerts in the same second must only play once, got " .. #played)

    advance(2)
    G.warHit({kind = "blacklist", by = "Vigil", enemy = "FoeThree"})
    check(#played == 2, "next voice alert after cooldown plays normally, got " .. #played)
end)

io.write(string.format("\nSummary: %d passed, %d failed\n", passed, #failures))
if #failures > 0 then
    for _, f in ipairs(failures) do io.stderr:write("FAIL: " .. f .. "\n") end
    os.exit(1)
end
