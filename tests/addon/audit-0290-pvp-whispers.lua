-- Run with Lua 5.1 from the repository root.
-- Regression checks for battleground exit recap guard, Whisper command/sample/midnight
-- handling, Omen mark/unmark behavior, Bone Games self-prophecy prompts, and run link invites.
-- Synthetic guild data only.

local h = assert(io.open("tests/addon/panel.lua", "rb"))
local source = h:read("*a"):gsub("\r\n", "\n")
h:close()
local cut = assert(source:find("local vigil, morth, rumor = newClient", 1, true))

local clock = 1765400000
_G.__AUDIT_PW_CLOCK = clock
local head = source:sub(1, cut - 1)
head = head:gsub("local clock = 1765400000", "local function getClock() return _G.__AUDIT_PW_CLOCK end")
head = head:gsub("env%.date, env%.time = os%.date, function%(%) return clock end",
    "env.date = os.date\n    env.time = function(t) return t and os.time(t) or getClock() end\n    env.GetTime = getClock")

local newClient = assert(loadstring(head .. "\nreturn newClient"))()

local function check(ok, msg)
    if not ok then error(tostring(msg or "check failed"), 2) end
end

local function setupClient(name)
    local c = newClient(name)
    local ns, pe, env = c.ns, c.ns.panelEnv, c.env
    for _, f in ipairs(ns.FEATURES or {}) do
        if f.key ~= "streamer" and f.key ~= "streamline" then
            ns.setFeature(pe.db.ui, f.key, true)
        end
    end
    ns.setFeature(pe.db.ui, "streamer", false)
    if ns.stream then ns.stream.on = false end
    pe.db.ui.undo = false
    env.SlashCmdList.UDLBLACKLEDGER()
    return c
end

local cases = {}
local function case(name, fn)
    cases[#cases + 1] = {name = name, fn = fn}
end

-- 1. Leaving a battleground does not allow stale scoreboard updates in a city to recount the match,
-- while entering a subsequent battleground resets recap state for the new match.
case("bg_exit_keeps_settled_recap_until_next_match", function()
    local c = setupClient("Vigil")
    local ns, env, G, pe = c.ns, c.env, c.ns.panel, c.ns.panelEnv
    local db = pe.db
    local now = _G.__AUDIT_PW_CLOCK
    env.GetRealmName = function() return "Forever" end
    env.UnitFactionGroup = function() return "Horde" end

    local wbJson = ns.buildWarband("Vigil", "Night Raid", "Warsong Gulch", 10, now, now)
    check(ns.receive(db, wbJson, "Vigil", "Vigil", pe.roster) == "warband", "warband created")
    local band = ns.warbandOf(db, "Vigil", now)
    check(band and band.record.won == 0, "initial warband wins is 0")

    local board = {
        {name = "Vigil-Forever", killingBlows = 3, honorableKills = 8, deaths = 1, honorGained = 120, faction = 0},
        {name = "Morth-Forever", killingBlows = 2, honorableKills = 6, deaths = 2, honorGained = 100, faction = 0},
    }
    env.C_PvP = {GetScoreInfo = function(i) return board[i] end}

    -- Match 1 in Warsong Gulch
    env.game.inInstance, env.game.kind = true, "pvp"
    env.GetRealZoneText = function() return "Warsong Gulch" end
    env.GetBattlefieldWinner = function() return nil end
    G.onZone()
    env.GetBattlefieldWinner = function() return 0 end
    G.onBountyEvent("UPDATE_BATTLEFIELD_SCORE")
    check(#ns.warRecord(db).recaps == 1 and band.record.won == 1, "first match counted once")
    check(ns.warRecord(db).recaps[1].place == "Warsong Gulch", "first match place recorded")

    -- Zone update inside the same ended BG must not clear recapDone
    G.onZone()
    G.onBountyEvent("UPDATE_BATTLEFIELD_SCORE")
    check(#ns.warRecord(db).recaps == 1 and band.record.won == 1, "same ended BG zone event must not recount")

    -- Leave BG for Orgrimmar; stale scoreboard update must not recount
    _G.__AUDIT_PW_CLOCK = _G.__AUDIT_PW_CLOCK + 15
    env.game.inInstance, env.game.kind = false, "none"
    env.GetRealZoneText = function() return "Orgrimmar" end
    G.onZone()
    G.onBountyEvent("UPDATE_BATTLEFIELD_SCORE")
    check(#ns.warRecord(db).recaps == 1, "stale city scoreboard must not add a second recap: got " .. #ns.warRecord(db).recaps)
    check(band.record.won == 1, "stale city scoreboard must not add a second warband win: got " .. band.record.won)
    check(ns.warRecord(db).recaps[1].place == "Warsong Gulch", "recap place stays Warsong Gulch")

    -- Enter a new BG later; recap state must reset so match 2 counts
    _G.__AUDIT_PW_CLOCK = _G.__AUDIT_PW_CLOCK + 120
    env.game.inInstance, env.game.kind = true, "pvp"
    env.GetRealZoneText = function() return "Arathi Basin" end
    env.GetBattlefieldWinner = function() return nil end
    G.onZone()
    env.GetBattlefieldWinner = function() return 0 end
    G.onBountyEvent("UPDATE_BATTLEFIELD_SCORE")
    check(#ns.warRecord(db).recaps == 2 and band.record.won == 2, "second battleground counts cleanly")
    check(ns.warRecord(db).recaps[1].place == "Arathi Basin", "second match recorded under Arathi Basin")
end)

-- 2. G.whisperCmd rejects non-numeric and out-of-range refusal arguments without falling back to G.wh.sel.
case("whisper_cmd_rejects_bad_refusal_arg", function()
    local c = setupClient("Vigil")
    local ns, G, pe = c.ns, c.ns.panel, c.ns.panelEnv
    local db = pe.db
    local now = _G.__AUDIT_PW_CLOCK
    ns.whisperDeal(db, G.localDay(now), now, function() return 1 end, G.dayStart(now))
    local w = ns.whispers(db)
    local orig1, orig2 = w.list[1].text, w.list[2].text
    G.wh.sel = 1

    for _, bad in ipairs({"two", "0", "-1", "4", "1.5"}) do
        local ok = pcall(G.whisperCmd, "refuse " .. bad)
        check(not ok, "whisperCmd must reject invalid refuse arg: " .. bad)
        check(w.list[1].text == orig1 and w.refusedOn == nil, "invalid refuse arg must not burn refusal: " .. bad)
    end

    local ok2 = pcall(G.whisperCmd, "refuse 2")
    check(ok2, "valid numeric refuse arg 2 succeeds")
    check(w.list[1].text == orig1, "slot 1 remains unchanged when slot 2 refused")
    check(w.list[2].text ~= orig2 and w.refusedOn == w.day, "slot 2 replaced and refusedOn set")

    -- Blank refuse argument still uses G.wh.sel
    _G.__AUDIT_PW_CLOCK = _G.__AUDIT_PW_CLOCK + 86400
    now = _G.__AUDIT_PW_CLOCK
    ns.whisperDeal(db, G.localDay(now), now, function() return 1 end, G.dayStart(now))
    local day2Orig1 = w.list[1].text
    G.wh.sel = 1
    local okBlank = pcall(G.whisperCmd, "refuse")
    check(okBlank and w.list[1].text ~= day2Orig1 and w.refusedOn == w.day, "blank refuse uses G.wh.sel")
end)

-- 3. G.whisperRefuse must not mutate real db when sample whispers are open.
case("whisper_refuse_blocked_in_sample_mode", function()
    local c = setupClient("Vigil")
    local ns, env, G, pe = c.ns, c.env, c.ns.panel, c.ns.panelEnv
    local db = pe.db
    local now = _G.__AUDIT_PW_CLOCK
    ns.whisperDeal(db, G.localDay(now), now, function() return 1 end, G.dayStart(now))
    local w = ns.whispers(db)
    local real2 = w.list[2].text

    env.SlashCmdList.UDLBLACKLEDGER("test whispers")
    check(G.myrkulSampleDb ~= nil, "sample whispers active")
    check(not G.whRefuse:IsShown(), "refuse button hidden in sample mode")

    local okCmd = pcall(G.whisperCmd, "refuse 2")
    local okFn = pcall(G.whisperRefuse, 2)
    check(not okCmd and not okFn, "refusing while sample is open must error")
    check(w.list[2].text == real2 and w.refusedOn == nil, "real whisper contract must remain untouched")

    G.openView("home")
    check(G.myrkulSampleDb == nil, "sample mode exited")
    local okReal = pcall(G.whisperRefuse, 2)
    check(okReal and w.list[2].text ~= real2 and w.refusedOn == w.day, "real refusal works after leaving sample")
end)

-- 4. Call to Arms marker retains UDL_CALL class so map consumers can distinguish it from members.
case("call_marker_keeps_call_class", function()
    local c = setupClient("Vigil")
    local ns, G, pe = c.ns, c.ns.panel, c.ns.panelEnv
    local now = _G.__AUDIT_PW_CLOCK
    G.gm.receive("P:1424:5000:5000:WARRIOR:60", "Morth", "Vigil", pe.roster, now)
    local callJson = ns.buildCall("Morth", "Hillsbrad Foothills", {mapID = 1424, x = 0.5, y = 0.5}, now)
    ns.receiveCommunity(pe.db, callJson, ns.decode(callJson), "Morth", "Vigil", pe.roster)
    G.onCallNow("Morth", false)
    local pin = G.gm.members["Call: Morth"]
    check(pin ~= nil and pin.class == "UDL_CALL", "call pin exists with UDL_CALL class")
    check(G.gm.members["Morth"] ~= nil and G.gm.members["Morth"].class == "WARRIOR", "member pin intact")
end)

-- 5. Bone Games does not count or show stake buttons for a prophecy about the player.
case("bonegames_self_prophecy_no_stake_prompt", function()
    local c = setupClient("Vigil")
    local ns, G, pe = c.ns, c.ns.panel, c.ns.panelEnv
    local now = G.serverNow()
    pe.db.games = nil
    local pJson = ns.buildGame("Rumor", "prophecy", {id = "Rumor-" .. now, type = "souls", subject = "Vigil", closes = now + 3600}, now)
    ns.receiveGame(pe.db, ns.decode(pJson), "Rumor", pe.roster, now, "Vigil")

    local lines = table.concat(G.gamesLines(pe.db), " | ")
    check(lines:find("Oracle: 1 open, 0 await your stake", 1, true) ~= nil,
        "self prophecy must not await stake, got: " .. lines)

    G.openView("bonegames")
    G.refreshBoneGames()
    check(not G.bnYes:IsShown() and not G.bnNo:IsShown() and not G.bnSouls:IsShown(),
        "stake buttons must be hidden when selected prophecy is about the player")

    -- Adding an ask prophecy still awaits stake and shows stake buttons when selected.
    local aJson = ns.buildGame("Rumor", "prophecy", {id = "Rumor-ask-" .. now, type = "ask", subject = "Will we ride?", closes = now + 3600}, now + 1)
    ns.receiveGame(pe.db, ns.decode(aJson), "Rumor", pe.roster, now + 1, "Vigil")
    local lines2 = table.concat(G.gamesLines(pe.db), " | ")
    check(lines2:find("Oracle: 2 open, 1 await your stake", 1, true) ~= nil,
        "non-self prophecy counts as awaiting stake, got: " .. lines2)
    for i, p in ipairs(ns.oracleOpen(pe.db, now + 1)) do
        if p.type == "ask" then G.bnState.sel = i end
    end
    G.refreshBoneGames()
    check(G.bnYes:IsShown() and G.bnNo:IsShown() and G.bnSouls:IsShown(),
        "stake buttons shown for stakeable prophecy")
end)

-- 6. /bl omens unmark only removes warnings and never toggles them on; mark only adds.
case("omen_unmark_never_toggles_on", function()
    local c = setupClient("Vigil")
    local ns, G, pe = c.ns, c.ns.panel, c.ns.panelEnv
    local o = ns.omens(pe.db)

    G.omenCmd("unmark Ashenvale")
    check(o.marked["Ashenvale"] == nil, "unmark on unmarked zone must leave it unmarked")

    G.omenCmd("mark Ashenvale")
    check(o.marked["Ashenvale"] == true, "mark sets warning on")

    G.omenCmd("mark Ashenvale")
    check(o.marked["Ashenvale"] == true, "repeated mark keeps warning on")

    G.omenCmd("unmark Ashenvale")
    check(o.marked["Ashenvale"] == nil, "unmark clears warning")
end)

-- 7. Open Whispers screen refreshes automatically when myrkulTick deals a new day across midnight.
case("whispers_refresh_across_midnight", function()
    local c = setupClient("Vigil")
    local ns, G, pe = c.ns, c.ns.panel, c.ns.panelEnv
    local now = _G.__AUDIT_PW_CLOCK
    ns.whisperDeal(pe.db, G.localDay(now), now, math.random, G.dayStart(now))
    G.openView("whispers")
    G.whisperRefuse(1)
    check(not G.whRefuse:IsShown(), "refuse button hidden after refusing today")

    _G.__AUDIT_PW_CLOCK = _G.__AUDIT_PW_CLOCK + 86400
    G.myrkulTickAt = nil
    G.myrkulTick()
    check(G.whRefuse:IsShown(), "refuse button must reappear immediately after midnight tick while screen is open")
end)

-- 8. Run link invite fallback/failure when RequestInviteFromUnit errors or invite APIs fail.
case("run_link_unavailable_invite_api_reports_failure", function()
    local c = setupClient("Vigil")
    local env, G = c.env, c.ns.panel
    local now = _G.__AUDIT_PW_CLOCK
    G.linkRuns = {morth = now}

    local oldParty, oldWhisper = env.C_PartyInfo, env.SendChatMessage
    env.C_PartyInfo = {RequestInviteFromUnit = function() error("api blocked") end}
    env.SendChatMessage = nil
    local retNoWhisper = G.linkClick("addon:UDLBlackLedger:Run:Morth")
    check(retNoWhisper ~= "Asked Morth for an invite" and retNoWhisper:find("Could not ask Morth", 1, true) ~= nil,
        "unavailable invite API without whisper must report failure, got: " .. tostring(retNoWhisper))

    env.SendChatMessage = function() error("whisper blocked") end
    local retBothFail = G.linkClick("addon:UDLBlackLedger:Run:Morth")
    check(retBothFail ~= "Asked Morth for an invite" and retBothFail:find("Could not ask Morth", 1, true) ~= nil,
        "failing both invite and whisper must report failure, got: " .. tostring(retBothFail))

    local whispered
    env.SendChatMessage = function(text, kind, _, target) whispered = {text, kind, target} end
    local retFallback = G.linkClick("addon:UDLBlackLedger:Run:Morth")
    check(whispered ~= nil and whispered[2] == "WHISPER" and whispered[3] == "Morth",
        "whisper fallback sends whisper when RequestInviteFromUnit fails")
    check(retFallback == "Whispered Morth for an invite",
        "whisper fallback reports whispered message, got: " .. tostring(retFallback))

    env.C_PartyInfo, env.SendChatMessage = oldParty, oldWhisper
end)

for _, tc in ipairs(cases) do
    tc.fn()
    print("PASS " .. tc.name)
end
print(string.format("audit-0290-pvp-whispers passed (%d cases).", #cases))
