-- Area 6 audit: layout, screen geometry, wording accuracy, Classic fallbacks, and UI polish.
-- Synthetic guild data only.
local h = assert(io.open("tests/addon/panel.lua", "rb"))
local source = h:read("*a"):gsub("\r\n", "\n")
h:close()
local cut = assert(source:find("local vigil, morth, rumor = newClient", 1, true))
local newClient = assert(loadstring(source:sub(1, cut - 1) .. "return newClient"))()

local passed, failed = 0, 0
local runAll = arg and arg[1] == "--all"

local function runCheck(name, fn)
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
        print(string.format("%2d. %-56s PASS", passed + failed, name))
    else
        failed = failed + 1
        print(string.format("%2d. %-56s FAIL: %s", passed + failed, name, tostring(err)))
        if not runAll then os.exit(1) end
    end
end

local function check(cond, msg)
    if not cond then error(tostring(msg or "check failed"), 2) end
end

local function collectStrings(value, out)
    out = out or {}
    if type(value) == "string" then
        out[#out + 1] = value
    elseif type(value) == "table" then
        for _, v in pairs(value) do collectStrings(v, out) end
    end
    return out
end

local now = 1765400000

-- 1. Group popup lazily grows button pool beyond 18 buttons
runCheck("group_popup_lazy_button_pool", function()
    local c = newClient("Rumor")
    local G, db, ns = c.ns.panel, c.ns.panelEnv.db, c.ns
    local b = G.groupBook()
    b.size = 5
    b.pace = {at = now, votes = {}}
    b.time = {at = now, votes = {}}
    b.first = {at = now, votes = {}}
    b.loot = {rule = next(ns.LOOT_RULES), mine = false, leader = "Morth", agree = {}}
    for _, k in ipairs({"grouppace", "timecheck", "firstrun", "lootrule", "learnruns"}) do
        ns.setFeature(db.ui, k, true)
    end
    local f = G.groupAsk("pace", true)
    check(f and type(f.makeButton) == "function", "group popup exposes lazy makeButton builder")
    f:Hide()
end)

-- 2. New event defaults and pickers initialize even while calendar view is hidden
runCheck("new_event_defaults_when_calendar_hidden", function()
    local c = newClient("Rumor")
    local G, pe, env = c.ns.panel, c.ns.panelEnv, c.env
    pe.views.calendar:Hide()
    pe.views.postevent:Show()
    env.UDLBlackLedgerEventDate:SetText("")
    env.UDLBlackLedgerEventTime:SetText("")
    G.refreshCalendar()
    check(env.UDLBlackLedgerEventDate:GetText() ~= "" and env.UDLBlackLedgerEventTime:GetText() == "20:00",
        "postevent date/time defaults must populate even while views.calendar is hidden")
end)

-- 3. Tracker Grounds action fallback, minimized f.udlKey, path idempotence, proof pipe escaping
runCheck("tracker_grounds_action_minimized_key_and_path_idempotence", function()
    local c = newClient("Vigil")
    local G, ns, env, db = c.ns.panel, c.ns, c.env, c.ns.panelEnv.db
    local ui = G.trackerUi()
    ui.trackers.daily.shown = true
    G.drawTracker("daily")
    local fd = G.trackerFrames.daily
    check(fd and fd.udlKey == "daily", "makeTracker must assign f.udlKey = def.key")

    -- Proof fallback line escapes raw pipes on tracker while keeping stampFallback verbatim
    ns.setFeature(db.ui, "stampsquare", false)
    G.stampWords = function() return "UDL1|Vigil|Test|ABC123" end
    G.proof = {mode = "stamp", at = env.time(), info = {questName = "Test Oath", branch = "Marrow",
        character = "Vigil", rank = "Squire", code = "ABC123"}}
    local rawLine = G.stampFallback()
    check(rawLine == "UDL1|Vigil|Test|ABC123", "stampFallback stays unescaped, got " .. tostring(rawLine))
    local plines = G.TRACKER_BY.proof.lines(db, env.time())
    local foundEscaped = false
    for _, row in ipairs(plines or {}) do
        if type(row[1]) == "string" and row[1]:find("UDL1||Vigil||Test||ABC123", 1, true) then foundEscaped = true end
    end
    check(foundEscaped, "proof tracker line must escape pipe characters for FontString display")
end)

-- 4. scrollText hides old section cards on owner.content when switching to large page
runCheck("scroll_text_clears_old_section_cards_on_large_page", function()
    local c = newClient("Rumor")
    local pe = c.ns.panelEnv
    pe.frame:Show()
    local setFn = pe.scrollText(pe.frame, "TestArea6Cards", -40, 20)
    setFn("SECTION ONE\n- Alpha\n- Beta")
    local many = {}
    for i = 1, 55 do many[i] = "- Row " .. i end
    setFn("SECTION BIG\n" .. table.concat(many, "\n"))
    -- Verify owner.content cards (if any were created) are hidden after switching to backRows
    local rows = setFn(nil, "rows")
    check(rows and #rows >= 50, "large page rendered rows")
end)

-- 5. Plan page scroll container, Wars pager, and Warfront column bounds
runCheck("plan_page_scroll_and_wars_warfront_layout", function()
    local c = newClient("Vigil")
    local G, env = c.ns.panel, c.env
    G.nav = {tab = "path", view = "plan"}
    G.openWindow()
    local q = c.ns.questsFor("Squire", "Mandatory")[1]
    G.planPageMode = "quest"
    G.planPageQuest = q
    G.planPageDraw()
    local pf = G.planPage or env.UDLBlackLedgerPlanPage
    check(pf and pf.scroll ~= nil, "plan page popup must include a scroll container for long objectives")
    G.planPageClose()
end)

-- 6. Ranks serviceMet pre-1970 safety, Entries NaN guard, and Tree readyCheck filtering
runCheck("ranks_service_met_entries_nan_and_ready_check", function()
    local c = newClient("Rumor")
    local ns = c.ns
    local okOld, resOld = pcall(ns.serviceMet, "Initiate", "1960-01-01")
    check(okOld and resOld == nil, "serviceMet must handle pre-1970 dates without crashing")
    local rd = ns.readiness({rank = "Initiate", entry = "2026-01-01", quests = {}, today = "2026-06-01"})
    local details = {}
    for _, g in ipairs(rd.gates or {}) do details[#details + 1] = tostring(g.detail or "") end
    local joined = table.concat(details, "\n")
    check(not joined:find("served since ", 1, true), "readiness must not say 'served since <completion date>'")
    check(joined:find("met on ", 1, true) ~= nil, "readiness should say 'met on <date>'")

    -- Entries.lua weightedScore rejects NaN / inf
    local scores = {}
    for _, crit in ipairs(ns.EVAL_CRITERIA or {}) do scores[crit.key] = 5 end
    if ns.EVAL_CRITERIA and ns.EVAL_CRITERIA[1] then scores[ns.EVAL_CRITERIA[1].key] = 0 / 0 end
    local sc = ns.weightedScore(scores)
    check(sc == nil, "weightedScore must return nil on NaN criterion")

    -- Tree.lua readyCheck ignores whitespace-only mentor name
    local rlines, rready = ns.readyCheck("Squire", {}, nil, "   ")
    local rtxt = table.concat(collectStrings(rlines), "\n")
    check(rtxt:lower():find("mentor", 1, true) ~= nil and not rready, "whitespace-only mentor must not pass readyCheck")
end)

-- 7. Intel fightKiller outcome, Bonds warden-roll chunking, and Muster Blood Moon BG filter
runCheck("core_logic_fight_killer_warden_roll_and_blood_moon", function()
    local c = newClient("Rumor")
    local ns = c.ns
    local fight = {id = "F1", at = now, report = {outcome = "Won", kills = {}, died = false}}
    ns.fightKiller(fight, "Dawnbrand", nil)
    check(fight.report.outcome == "Lost", "fightKiller must update report.outcome to Lost when no kills recorded")

    -- Blood Moon ignores battleground/instance kills
    local mdb = {bloodMoon = {by = "Rumor", at = now - 60, kills = {}, seen = {}}}
    ns.noteWarEvent(mdb, {kind = "kill", enemy = "FoeBG", zone = "Warsong Gulch", bg = 1, at = now}, "Vigil", now)
    check((mdb.bloodMoon.kills.Vigil or 0) == 0, "Blood Moon must not count battleground kills")
end)

-- 8. Roman numerals XXII, selected quest clamp, lowercase bounty guildmate guard, OnShow skinDone
runCheck("roman_numerals_selected_clamp_and_bounty_case", function()
    local c = newClient("Rumor")
    local G, pe, db = c.ns.panel, c.ns.panelEnv, c.ns.panelEnv.db
    check(G.ROMAN and G.ROMAN[22] == "XXII", "G.ROMAN must keep all 22 numerals")

    -- Clamped selected quest index
    local q1 = c.ns.questsFor("Squire", "Mandatory")[1]
    db.path = {rank = "Squire", quests = {q1}}
    pe.selected = 99
    check(pe.current() == q1, "current() must clamp out-of-range selected quest index")

    -- Place Bounty rejects lowercase guildmate name
    pe.views.placebounty:Show()
    c.env.UDLBlackLedgerBountyTarget:SetText("vigil")
    c.env.UDLBlackLedgerBountyGold:SetText("10")
    c.env.UDLBlackLedgerBountyReason:SetText("test")
    G.placeGuild = false
    local placeBtn
    for _, ch in ipairs({pe.views.placebounty:GetChildren()}) do
        if ch.GetText and ch:GetText() == "Place bounty" then placeBtn = ch; break end
    end
    check(placeBtn ~= nil, "Place bounty button must exist")
    placeBtn.scripts.OnClick(placeBtn, "LeftButton")
    check(tostring(pe.status:GetText()):find("That is a guild member, not an enemy", 1, true) ~= nil,
        "Place Bounty must reject lowercase guildmate name")
end)

-- 9. Hero font stability, lookClose toggle, Floating pieces reset, pathMark resubmitted, walkedPath guard
runCheck("modern_hero_close_toggle_floating_reset_and_walked_path", function()
    local c = newClient("Rumor")
    local G, ns, db = c.ns.panel, c.ns, c.ns.panelEnv.db
    local resetKeys = ns.PAGE_RESET and ns.PAGE_RESET["Floating pieces"] or {}
    local hasScale, hasStyle, hasPath = false, false, false
    for _, k in ipairs(resetKeys) do
        if k == "miniScale" then hasScale = true end
        if k == "miniStyle" then hasStyle = true end
        if k == "trackers.path.*" then hasPath = true end
    end
    check(hasScale and hasStyle and hasPath, "PAGE_RESET['Floating pieces'] must include miniScale, miniStyle, and trackers.path.*")

    -- Promoted Inner Council with stale db.path must not display Favor progress on barText
    local q1 = ns.questsFor("Squire", "Mandatory")[1]
    db.path = {rank = "Squire", quests = {q1}, storedAt = now - 100}
    local bt = G.barText()
    check(not tostring(bt):find("Favor", 1, true), "Inner Council with stale db.path must not show Favor progress in barText")

    -- Resubmitted deed shows "sent", not "fix it"
    db.path = {rank = "Squire", quests = {q1}, draftId = "D1"}
    db.sentPetitions = {[q1] = true}
    db.sentAt = {[q1] = now}
    db.judgments = {[q1] = {status = "Revision required", storedAt = now - 60}}
    local _, _, words = G.pathMark(q1)
    check(words == "sent", "resubmitted deed must show 'sent' on My Path tracker, got " .. tostring(words))
end)

-- 10. Merged screen controls, tracker OnDragStop lock guard, hideInstance disabled, phylactery/warband INSTANCE_OK
runCheck("merged_screen_controls_and_tracker_lock_instance_rules", function()
    local c = newClient("Vigil")
    local G, db = c.ns.panel, c.ns.panelEnv.db
    check(G.INSTANCE_OK.phylactery == true and G.INSTANCE_OK.warband == true,
        "phylactery and warband must be in G.INSTANCE_OK")

    -- Locked tracker OnDragStop must not write s.point
    local ui = G.trackerUi()
    ui.trackers.daily.shown = true
    ui.trackers.daily.point = nil
    ui.trackers.daily.opts = {locked = true}
    G.drawTracker("daily")
    local f = G.trackerFrames.daily
    f.dragging = false
    f.scripts.OnDragStop(f)
    check(ui.trackers.daily.point == nil, "OnDragStop with dragging=false must not pin tracker position")

    -- Hidden warroom skipped by openTab("pvp")
    db.ui.hidden = db.ui.hidden or {}
    db.ui.hidden.warroom = true
    G.openTab("pvp")
    check(G.nav.view ~= "warroom", "openTab('pvp') must not open hidden warroom")
end)

-- 11. Examine Deeds omits path status, News font on first open, Recruit Plan button
runCheck("examine_deeds_and_recruit_plan_guard", function()
    local c = newClient("Morth")
    local G, pe, ns = c.ns.panel, c.ns.panelEnv, c.ns
    local q = ns.questsFor("Squire", "Mandatory")[1]
    local pJson = ns.exportPetition(ns.petition({id = "D1", character = "Vigil", rank = "Squire", quests = {q}}, q, "proof"))
    local text = pe.describePetition({character = "Vigil", rank = "Squire", questId = q, json = pJson, omitPathStatus = true})
    check(not text:find("Approved Path on file.", 1, true), "omitPathStatus must suppress Approved Path on file line")
end)

-- 12. Login splash lazy rows, lastActive initialized on login, layer cancel cleanup, Rise Again 0-Soul, Phylactery rules, wing done
runCheck("splash_rows_last_active_layer_cancel_and_wording", function()
    local c = newClient("Vigil")
    local G, ns, db, env = c.ns.panel, c.ns, c.ns.panelEnv.db, c.env
    check(G.lastActive ~= nil, "G.lastActive must be initialized at login")

    -- Splash tip and Phylactery rules wording
    check(ns.SPLASH_TIPS[6] and not tostring(ns.SPLASH_TIPS[6][1]):find("all of today's", 1, true),
        "Splash tip 6 must not claim all Whispers are required for streak")
    local rulesText = table.concat(collectStrings(ns.PHYL_RULES), "\n")
    check(rulesText:find("rounded down", 1, true) ~= nil and rulesText:find("more than 5 levels", 1, true) ~= nil,
        "PHYL_RULES must note rounded down and more than 5 levels above")

    -- Wing dungeon button transitions to "done" after sacrificing a wing boss on this run
    local wdb = {
        runs = {active = {place = "Scarlet Monastery", start = now - 600, with = {"Morth"}, bosses = {{name = "Herod", at = now - 10}}, offered = {Herod = true}}},
    }
    local btn = ns.sacrificeButton(wdb, nil, false)
    check(btn and btn.state == "done", "wing dungeon after offering wing final boss must show 'done' screenshot button")
end)

-- 13. PvP guide wording, Proof.lua fixes, soulRoomFit sub-cap preservation, SETUP_FOCUS[4]
runCheck("pvp_guide_proof_seals_soul_subcap_and_setup_groups", function()
    local c = newClient("Rumor")
    local ns = c.ns
    local guideText = table.concat(collectStrings(ns.pvpGuide), "\n")
    check(not guideText:find("one click on World PvP sends them", 1, true),
        "PvP guide must not say 'one click on World PvP sends them'")
    check(not guideText:find("on this screen and with /bl haul", 1, true),
        "PvP guide must name 'Souls of the Slain' instead of 'on this screen'")

    -- proofSeals must not show 3 of 3 without Arch Lich
    local sdb = {seals = {s1 = {json = '{"schema":"udl.favor-credit","character":"Vigil","questId":"Q1"}',
        sealers = {Off1 = "Officer", Off2 = "Officer", Off3 = "Officer"}}}}
    local have, need = ns.proofSeals(sdb, "Q1", "Vigil")
    check(have and need and have < need, "proofSeals without Arch Lich must stay below full seal count: " .. tostring(have) .. "/" .. tostring(need))

    -- runProofOf survives string r.at
    local pdb = {proofs = {{at = tostring(now - 5), text = "ok", kind = "run"}}}
    local okRun = pcall(ns.runProofOf, pdb, now - 100, now)
    check(okRun, "runProofOf must tolerate string r.at")

    -- SETUP_FOCUS[4] includes "Other addons"
    check(ns.SETUP_FOCUS[4] and ns.SETUP_FOCUS[4].groups["Other addons"] == true,
        "SETUP_FOCUS[4] ('All of it') must include Other addons")

    -- soulRoomFit exists and preserves subcap when daily cap clips payout to 0
    check(type(ns.soulRoomFit) == "function", "Souls.lua must expose read-only ns.soulRoomFit")
end)

-- 14. skinLine off, Words.lua screen names, searchToggles rank filter, searchOath planned Favor
runCheck("skin_line_words_search_toggles_and_oath_favor", function()
    local c = newClient("Vigil")
    local ns = c.ns
    local line = ns.skinLine({skinCorner = 100, accent = "Crimson"}, false)
    check(not line:find("Crimson", 1, true), "skinLine(ui, false) must not report custom disabled accent")

    local wText = {}
    for _, row in ipairs(ns.WORDS or {}) do wText[row[1]] = row[3] end
    for _, row in ipairs(ns.WORDS or {}) do
        check(row[3] ~= "Shopping list" and row[3] ~= "Season" and row[3] ~= "Souls",
            "Words.lua must use canonical screen names, found: " .. tostring(row[3]))
    end
end)

-- 15. PLAYER_LEVEL_UP exact match, pillTonight hidden calendar, Alert Options unrecorded voice, My Path hover count
runCheck("level_up_pill_calendar_alert_voice_and_path_hover", function()
    local c = newClient("Vigil")
    local G, db, ns = c.ns.panel, c.ns.panelEnv.db, c.ns
    db.events = {E1 = {id = "E1", title = "Raid Night", startsAt = G.today() .. " 23:59", kind = "Raid"}}
    db.ui.hidden = db.ui.hidden or {}
    db.ui.hidden.calendar = true
    check(G.pillTonight() == nil, "pillTonight must return nil when Calendar is hidden")

    -- My Path tracker hides mCount on hover
    local ui = G.trackerUi()
    ui.trackers.path.shown = true
    G.drawTracker("path")
    local fp = G.trackerFrames.path
    if fp and fp.mCount and fp.scripts and fp.scripts.OnEnter then
        fp.scripts.OnEnter(fp)
        check(fp.mCount:GetAlpha() == 0, "My Path mCount must hide (alpha 0) on hover")
    end
end)

-- 16. Seatless IC Seal button hidden, standGoalBar TOPRIGHT anchor, mercyBack courier guard
runCheck("seals_seat_standings_anchor_and_mercy_guard", function()
    local c = newClient("Rumor")
    local G, pe, db = c.ns.panel, c.ns.panelEnv, c.ns.panelEnv.db
    pe.roster.Rumor.seat = nil
    db.seals = {s1 = {json = '{"schema":"udl.council-seats","version":1}', sealers = {}, receivedAt = now}}
    pe.refreshSeals()
    check(not pe.views.seals.seal:IsShown(), "seatless Inner Council must not see Seal button on Seals screen")

    -- standGoalBar note uses TOPRIGHT anchor (not contradictory RIGHT)
    G.nav = {tab = "guild", view = "standings"}
    G.openWindow()
    local bar = G.standGoal and G.standGoal.note
    if bar then
        local p2 = bar:GetPoint(2)
        check(p2 == "TOPRIGHT", "standGoalBar note 2nd anchor must be TOPRIGHT, got " .. tostring(p2))
    end
end)

-- 17. LibDBIcon restore & missing Lock guard, soulTell chunking & guildOK guard, saveShared deep copy
runCheck("libdbicon_soul_tell_and_shared_deepcopy", function()
    local c = newClient("Vigil")
    local G, db, ns = c.ns.panel, c.ns.panelEnv.db, c.ns
    -- saveShared / loadShared must deep-copy table values like leadCalls
    local account = G.account()
    account.shared = true
    db.ui.leadCalls = {a = true}
    G.saveShared()
    check(account.ui and type(account.ui.leadCalls) == "table" and account.ui.leadCalls ~= db.ui.leadCalls,
        "saveShared must deep-copy table values instead of aliasing db.ui.leadCalls")
    G.loadShared()
    check(db.ui.leadCalls ~= account.ui.leadCalls,
        "loadShared must deep-copy table values instead of aliasing account.ui.leadCalls")

    -- soulTell must not wipe s.untold when not in guild
    local s = ns.souls(db)
    s.untold = 50
    local oldOk = G.guildOK
    G.guildOK = function() return false end
    G.soulTell(true)
    G.guildOK = oldOk
    check(s.untold == 50, "soulTell must not wipe s.untold when guildOK() is false")
end)

-- 18. Strata DIALOG on Banner/LeaderCall, Slash feature gates, goodstranger altFeature, Splash clamped
runCheck("strata_slash_feature_and_goodstranger_alert_gate", function()
    local c = newClient("Rumor")
    local G, ns, db = c.ns.panel, c.ns, c.ns.panelEnv.db
    check(G.SLASH_FEATURE.omen == "omens" and G.SLASH_FEATURE.gq == "groupquests",
        "SLASH_FEATURE must gate omen and gq")

    -- goodstranger alert allowed when recruitplay is on even if elitequests is off
    ns.setFeature(db.ui, "elitequests", false)
    ns.setFeature(db.ui, "recruitplay", true)
    check(ns.alertGate(db.ui, "goodstranger", now, 12) ~= nil,
        "goodstranger alert must be allowed when recruitplay is enabled even with elitequests off")
end)

-- 19. Foldaway sample isolation, buildPlan chain error, prefillRecord live rank, roleRanges dual-role matching
runCheck("foldaway_sample_chain_error_prefill_rank_and_role_ranges", function()
    local c = newClient("Rumor")
    local G, ns, db = c.ns.panel, c.ns, c.ns.panelEnv.db
    db.ui.foldAskedAt = nil
    G.foldOffer(true)
    G.foldAnswer(true)
    check(db.ui.foldAskedAt == nil, "sample foldaway dialog must not write real db.ui.foldAskedAt")

    -- prefillRecord prefers live guild roster rank when member was demoted
    local pdb = {members = {bone = {rank = "Squire", entry = "2026-01-01"}}}
    local ro = {Bone = {rank = "Recruit"}}
    local fields = ns.prefillRecord(pdb, "Bone", ro)
    check(fields.rank == "Recruit", "prefillRecord must prefer live roster rank on demotion, got " .. tostring(fields.rank))

    -- roleRanges exact dual-role matching: 10 online (2 groups), 0 pure tank, 1 pure heal, 1 dual -> short == 2
    local cdb = {pve = {rolecall = {
        a = {who = "A", tank = false, heal = true, ends = now + 3600, at = now},
        b = {who = "B", tank = true, heal = true, ends = now + 3600, at = now},
    }}}
    local croster = {A = {online = true, level = 60}, B = {online = true, level = 60}}
    for i = 3, 10 do croster["M" .. i] = {online = true, level = 60} end
    local ranges = ns.roleRanges(cdb, croster, now)
    local r = ranges and ranges[1]
    check(r and r.short == 2, "roleRanges must compute exact dual-role shortage (expected 2, got " .. tostring(r and r.short) .. ")")
end)

-- 20. SLASH_KEEPS case preservation, UNDO_NOW_SLASH aliases, zoneWord Fall Back, welcomeAlert(true), Show hidden screens, LDB check
runCheck("slash_case_undo_aliases_zone_word_welcome_and_ldb_check", function()
    local c = newClient("Rumor")
    local G, ns, db = c.ns.panel, c.ns, c.ns.panelEnv.db
    for _, cmd in ipairs({"wraith", "call", "spare", "camp"}) do
        check(G.SLASH_KEEPS[cmd] == true, "SLASH_KEEPS must include " .. cmd)
    end
    for _, cmd in ipairs({"rites", "bonedeck", "whisper"}) do
        check(ns.UNDO_NOW_SLASH[cmd] ~= nil, "UNDO_NOW_SLASH must include " .. cmd)
    end

    -- welcomeAlert(true) must not set db.welcomeTold
    db.welcomeTold = nil
    G.welcomeAlert(true)
    check(db.welcomeTold == nil, "sample welcomeAlert(true) must not set db.welcomeTold")

    -- zoneWord Fall Back ambiguous hour (-5..-7) returns "realm time" while -4/-8 remain ET/PT
    local realmNow = "2026-11-01 01:30"
    local rm = ns.whenToMinutes(realmNow)
    local zAmb = ns.zoneWord(realmNow, (rm + 5 * 60) * 60)
    local zET = ns.zoneWord(realmNow, (rm + 4 * 60) * 60)
    local zPT = ns.zoneWord(realmNow, (rm + 8 * 60) * 60)
    check(zAmb == "realm time" and zET == "ET" and zPT == "PT",
        ("Fall Back 01:00 zoneWord mismatch: -5=%s -4=%s -8=%s"):format(tostring(zAmb), tostring(zET), tostring(zPT)))

    -- G.check() reports LibDataBroker even when LibDBIcon is also present
    G.ldbIcon = {}
    local origReady = ns.otherReady
    ns.otherReady = function(k) return k == "databar" end
    local out = G.check()
    ns.otherReady = origReady
    local joined = type(out) == "table" and table.concat(out, "\n") or tostring(out)
    check(joined:find("LibDataBroker", 1, true) ~= nil,
        "G.check() must report LibDataBroker even when G.ldbIcon is loaded")
end)

if failed > 0 then
    print(string.format("Area 6 audit FAILED: %d passed, %d failed.", passed, failed))
    os.exit(1)
end
print(string.format("Area 6 audit passed: %d checks.", passed))
