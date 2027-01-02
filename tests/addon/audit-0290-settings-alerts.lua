-- Regression tests for settings restore event sync, alert flood gating,
-- Calls to arms banner/sound parity, voice suppression on ended events,
-- Souls off daily kill tracking, alert preview parity, Wraith Walk sound check,
-- test alerts summary, and Do not disturb confirmation wording.
-- Run from repository root: lua5.1 tests/addon/audit-0290-settings-alerts.lua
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

local function setupClient(name, rankName, now)
    local c = newClient(name or "Morth", rankName or "Officer")
    local env, ns, pe, G = c.env, c.ns, c.ns.panelEnv, c.ns.panel
    local t = now or 1765500000
    env.time = function() return t end
    env.GetServerTime = function() return t end
    env.GetTime = function() return t end
    pe.time = env.time
    pe.GetTime = env.GetTime
    pe.roster[name or "Morth"] = {
        name = name or "Morth", rank = rankName or "Officer",
        level = 60, class = "Warrior", classFile = "WARRIOR", online = true, zone = "Orgrimmar",
    }
    pe.roster.Vigil = {name = "Vigil", rank = "Squire", level = 60, class = "Priest", classFile = "PRIEST", online = true, zone = "Orgrimmar"}
    pe.roster.Rumor = {name = "Rumor", rank = "Inner Council", level = 60, class = "Mage", classFile = "MAGE", online = true, zone = "Orgrimmar"}
    return c, env, ns, pe, G, pe.db, function(dt) t = t + (dt or 0); return t end
end

local function isEnemyCastRegistered(G)
    local ev = G.enemyCastFrame and rawget(G.enemyCastFrame, "events")
    return ev and ev.UNIT_SPELLCAST_SUCCEEDED == true or false
end

-- 1. Restoring settings, resetting page, undoing settings, or leaving practice re-syncs enemy stealth events.
test("sync_unit_events_after_restore_and_reset", function()
    local c, env, ns, pe, G, db, advance = setupClient("Morth", "Officer")
    db.ui.intelOff = nil
    G.syncUnitEvents()
    check(isEnemyCastRegistered(G), "enemyCastFrame should start registered when intelOff is nil")

    -- Save backup with Enemy alerts enabled, then turn Enemy alerts off.
    assert(ns.backupSettings(db, env.time(), 0))
    db.ui.intelOff = true
    G.syncUnitEvents()
    check(not isEnemyCastRegistered(G), "enemyCastFrame should unregister when intelOff is true")

    -- Restore backup: intelOff returns to nil and enemyCastFrame must re-register.
    G.backupPick = 1
    G.restoreSettingsBackup()
    check(not db.ui.intelOff, "intelOff should be restored from backup")
    check(isEnemyCastRegistered(G), "enemyCastFrame must re-register after restoreSettingsBackup")

    -- Verify stealth cast actually triggers an alert after restore.
    env.game.target = "Shadowstep"
    env.UnitIsPlayer = function(u) return u == "target" end
    env.UnitIsEnemy = function(_, u) return u == "target" end
    env.UnitName = function(u) if u == "target" then return "Shadowstep" end return "Morth" end
    env.C_Spell = {GetSpellName = function(id) if id == 1784 then return "Stealth" end end}
    G.intelLast = nil
    local onEvent = G.enemyCastFrame:GetScript("OnEvent")
    onEvent(G.enemyCastFrame, "UNIT_SPELLCAST_SUCCEEDED", "target", 1784)
    check(G.intelLast and tostring(G.intelLast.text):find("STEALTH:", 1, true), "stealth alert must fire after restore")

    -- Page reset on Enemy intelligence page must also re-register enemyCastFrame.
    db.ui.intelOff = true
    G.syncUnitEvents()
    check(not isEnemyCastRegistered(G), "enemyCastFrame should unregister before page reset")
    local origSections = G.stSections
    G.stSections = function() return {{text = "Enemy intelligence"}} end
    G.stReset()
    G.stSections = origSections
    check(not db.ui.intelOff, "stReset should clear intelOff")
    check(isEnemyCastRegistered(G), "enemyCastFrame must re-register after stReset")

    -- Practice restore must re-register enemyCastFrame if practice toggled intelOff.
    local P = {real = {db = db, ui = ns.copyTable(db.ui), onMap = {}, memory = {}, caches = {}, open = {}, drafts = {}}}
    for _, key in ipairs(ns.PRACTICE_MEMORY or {}) do P.real.memory[key] = G[key] end
    for _, key in ipairs(ns.PRACTICE_CACHES or {}) do P.real.caches[key] = ns[key] end
    db.ui.intelOff = true
    G.syncUnitEvents()
    check(not isEnemyCastRegistered(G), "enemyCastFrame unregistered during simulated practice")
    G.practiceGiveBack(P)
    check(isEnemyCastRegistered(G), "enemyCastFrame must re-register after practiceGiveBack")

    -- Undo of a setting change must re-register enemyCastFrame.
    advance(5)
    ns.setFeature(db.ui, "undo", true)
    G.undoRun("Reset this page", function() db.ui.intelOff = true; G.syncUnitEvents() end, "setting")
    check(db.ui.intelOff == true and not isEnemyCastRegistered(G), "enemyCastFrame unregistered before undo")
    check(G.undoPending ~= nil, "undoPending should be armed for Reset this page")
    G.undoNow()
    check(not db.ui.intelOff and isEnemyCastRegistered(G), "enemyCastFrame must re-register after undoNow")
end)

-- 2. Alerts with chat output disabled never consume flood slots or queue into /bl more.
test("non_chat_alerts_do_not_consume_flood_or_queue_more", function()
    local c, env, ns, pe, G, db = setupClient("Morth", "Officer")
    ns.setFeature(db.ui, "flood", true)
    ns.setFeature(db.ui, "season", true)
    db.ui.floodLimit = 4
    db.ui.notices = db.ui.notices or {}
    db.ui.notices.guild = true
    db.ui.quietInInstances = false
    G.flood = {at = {}, held = {}, total = 0, new = 0}
    local conf = ns.alertConf(db.ui, "markearned")
    conf.on = true
    conf.chat = false
    conf.banner = false
    conf.sound = false
    conf.speech = false
    conf.cd = 0

    -- Fill the flood limit with normal chat notices.
    for i = 1, 4 do
        G.notice("guild", "Black Ledger: Fill line " .. i)
    end
    check(#G.flood.at == 4 and #G.flood.held == 0, "flood slots should be full before test alert")

    -- Firing an alert with chat = false must not push into flood.held (/bl more).
    G.alert("markearned", "Hidden Mark")
    check(#G.flood.held == 0, "chat-off alert must not enter flood.held, got " .. #G.flood.held)

    local beforeMore = #env.printed
    local reply = G.slash.more()
    check(not reply or not tostring(reply):find("Hidden Mark", 1, true), "/bl more must not print hidden alert")
    for i = beforeMore + 1, #env.printed do
        check(not tostring(env.printed[i]):find("Hidden Mark", 1, true), "printed /bl more must not include chat-off alert")
    end

    -- With empty flood slots, repeated muted/noChat alerts must not consume slots.
    G.flood = {at = {}, held = {}, total = 0, new = 0}
    for i = 1, 5 do
        G.alert("markearned", "Silent Mark " .. i)
        G.alert("warhorn", "NoChat Horn " .. i, {noChat = true})
    end
    check(#G.flood.at == 0, "non-chat alerts must consume 0 flood slots, got " .. #G.flood.at)
    local beforeNotice = #env.printed
    G.notice("guild", "Black Ledger: Urgent follow-up")
    check(#G.flood.held == 0 and #env.printed > beforeNotice, "subsequent notice must print immediately when only non-chat alerts fired")
end)

-- 3. Calls to arms banner respects callAlerts and quiet/DND/instance settings in both directions.
test("calls_to_arms_banner_respects_call_alerts_and_quiet_rules", function()
    local c, env, ns, pe, G, db = setupClient("Morth", "Officer")
    local banners = 0
    local oldBig = G.bigAlert
    local oldInInst = env.IsInInstance
    local oldFlood = G.floodOK
    G.bigAlert = function() banners = banners + 1 end
    G.floodOK = function() return true end

    db.calls = db.calls or {}
    db.calls.vigil = {by = "Vigil", zone = "Hillsbrad Foothills", at = G.serverNow()}
    db.ui.notices = db.ui.notices or {}
    db.ui.notices.calls = true

    -- bigAlerts=true must NOT override callAlerts=false.
    db.ui.bigAlerts = true
    db.ui.callAlerts = false
    banners = 0
    G.onCallNow("vigil")
    check(banners == 0, "bigAlerts=true must not flash Call to arms banner when callAlerts=false, got " .. banners)

    -- bigAlerts=false & callAlerts=true flashes normally in open world.
    db.ui.bigAlerts = false
    db.ui.callAlerts = true
    db.ui.dndUntil = nil
    db.ui.quietHours = 1
    db.ui.quietInInstances = false
    banners = 0
    G.onCallNow("vigil")
    check(banners == 1, "callAlerts=true must flash 1 banner in open world, got " .. banners)

    -- DND active must suppress the Call to arms banner.
    db.ui.dndUntil = G.serverNow() + 3600
    db.ui.dndAlerts = nil
    banners = 0
    G.onCallNow("vigil")
    check(banners == 0, "DND must suppress Call to arms banner when dndAlerts is on, got " .. banners)
    db.ui.dndUntil = nil

    -- Quiet hours active must suppress the Call to arms banner.
    local oldDate = pe.date
    pe.date = function(fmt) if fmt == "%H" then return "23" end return oldDate(fmt) end
    db.ui.quietHours = 2
    check(G.hushed(), "expected active quiet hours to hush alerts")
    banners = 0
    G.onCallNow("vigil")
    check(banners == 0, "quiet hours must suppress Call to arms banner, got " .. banners)
    db.ui.quietHours = 1
    pe.date = oldDate

    -- quietInInstances=true inside an instance must suppress the Call to arms banner.
    db.ui.quietInInstances = true
    env.IsInInstance = function() return true, "party" end
    banners = 0
    G.onCallNow("vigil")
    check(banners == 0, "quietInInstances inside an instance must suppress Call to arms banner, got " .. banners)

    G.bigAlert = oldBig
    G.floodOK = oldFlood
    env.IsInInstance = oldInInst
end)

-- 4. Ended, cancelled, and failed alerts do not play offer/call-to-action voice lines.
test("ended_cancelled_failed_alerts_skip_offer_voice_lines", function()
    local c, env, ns, pe, G, db = setupClient("Morth", "Officer")
    ns.setFeature(db.ui, "myrkulvoice", true)
    db.ui.sounds = true
    local voices, sfx = {}, {}
    local oldFile, oldSfx = rawget(env, "PlaySoundFile"), rawget(env, "PlaySound")
    local oldBig = G.bigAlert
    G.bigAlert = function() end
    env.PlaySoundFile = function(path)
        local p = tostring(path)
        if p:find("\\Media\\Voice\\", 1, true) then
            voices[#voices + 1] = p
            return true
        end
        sfx[#sfx + 1] = p
        return true
    end
    env.PlaySound = function(id) sfx[#sfx + 1] = id end

    -- Direct voice=false option must suppress voice in G.alert.
    G.vc.at, G.vc.line = nil, nil
    G.alert("pactoffer", "Sample broken pact", {force = true, voice = false})
    check(#voices == 0, "opt.voice=false must not play voice file, got " .. tostring(voices[1]))
    check(#sfx > 0, "opt.voice=false should fall back to normal alert sound")

    -- Cancelled tournament must not play tourney.ogg.
    voices, sfx = {}, {}
    G.vc.at, G.vc.line = nil, nil
    local ts = ns.tourneys(db)
    ts.t1 = {
        id = "t1", name = "Winter Cup", organizer = "Rumor", fighters = {"Morth", "Vigil"},
        rounds = {{}}, state = "Cancelled", cancelledBy = "Rumor", place = "Arena", at = G.serverNow(),
    }
    G.warReceived("tourney-move", "t1")
    for _, v in ipairs(voices) do
        check(not v:find("tourney.ogg", 1, true), "cancelled tournament must not play tourney.ogg, got " .. v)
    end

    -- Failed and completed escorts must not play escort.ogg.
    voices, sfx = {}, {}
    G.vc.at, G.vc.line = nil, nil
    local es = ns.escorts(db)
    es.e1 = {id = "e1", by = "Vigil", from = "A", to = "B", level = 20, at = G.serverNow(), escorts = {}, noTravel = true}
    G.warReceived("escort-done", "e1")
    es.e2 = {id = "e2", by = "Vigil", from = "A", to = "B", level = 20, at = G.serverNow(), escorts = {}, outOfGroup = true}
    G.warReceived("escort-done", "e2")
    es.e3 = {id = "e3", by = "Vigil", from = "A", to = "B", level = 20, at = G.serverNow(), escorts = {}, credited = {"Morth"}}
    G.warReceived("escort-done", "e3")
    for _, v in ipairs(voices) do
        check(not v:find("escort.ogg", 1, true), "escort-done must not play escort.ogg, got " .. v)
    end

    env.PlaySoundFile, env.PlaySound = oldFile, oldSfx
    G.bigAlert = oldBig
end)

-- 5. Honorable kills while Souls are off do not burn the 5 daily per-enemy allowances.
test("honor_kills_while_souls_off_do_not_consume_daily_foe_allowance", function()
    local c, env, ns, pe, G, db, advance = setupClient("Morth", "Officer")
    local s = ns.souls(db)
    db.ui.soulsOff = true
    env.game.target = "Flint"
    env.game.targetDead = true
    env.UnitIsPlayer = function(u) return u == "target" end
    env.UnitIsEnemy = function(_, u) return u == "target" end
    env.UnitIsDeadOrGhost = function(u) return u == "target" end
    env.UnitName = function(u) if u == "target" then return "Flint" end return "Morth" end

    for _ = 1, ns.SOUL_SAME do
        G.onHonorKillGained(1)
        advance(35)
    end
    local usedOff = ns.soulTimesUsed(s, "foe|Flint", G.serverNow())
    check(usedOff == 0, "kills while Souls off must consume 0 foe allowances, got " .. tostring(usedOff))
    check(s.held == 0, "kills while Souls off must award 0 Souls, got " .. tostring(s.held))
    check(ns.soulsShut == nil, "ns.soulsShut must remain nil while Souls are off")

    -- Turning Souls back on must allow earning on the very next kill of Flint.
    db.ui.soulsOff = false
    G.onHonorKillGained(1)
    check(s.held > 0, "first kill after re-enabling Souls must award Souls, got held=" .. tostring(s.held))
    check(ns.soulTimesUsed(s, "foe|Flint", G.serverNow()) == 1, "first kill with Souls on should use 1 allowance")
end)

-- 6. Alert sound resolution matches Settings preview when custom alert look is off.
test("alert_sound_matches_settings_preview_when_alertlook_off", function()
    local c, env, ns, pe, G, db = setupClient("Morth", "Officer")
    ns.setFeature(db.ui, "myrkulvoice", false)
    ns.setFeature(db.ui, "alertlook", true)
    db.ui.sounds = true
    local conf = ns.alertConf(db.ui, "warhorn")
    conf.on, conf.sound, conf.snd, conf.voice = true, true, "rush", false

    -- Disable alertlook: G.alert falls back to warhorn's default ("horn").
    ns.setFeature(db.ui, "alertlook", false)
    local played = {}
    local oldFile = rawget(env, "PlaySoundFile")
    local oldBig = G.bigAlert
    G.bigAlert = function() end
    env.PlaySoundFile = function(path)
        played[#played + 1] = tostring(path):match("([%w_%-]+%.ogg)$") or tostring(path)
        return true
    end

    local rows = G.alertMenuRows()
    local soundLabel = rows[2][2](conf, "warhorn")
    check(not tostring(soundLabel):find("Rush", 1, true), "Sound row must not show disabled custom Rush pick, got " .. tostring(soundLabel))

    -- Preview toggle off -> on plays the same sound G.alert plays.
    rows[2][3](conf, "warhorn") -- off
    rows[2][3](conf, "warhorn") -- on (preview)
    local previewSound = played[#played]
    played = {}
    G.alert("warhorn", "Sample", {force = true})
    local alertSound = played[#played]
    check(previewSound == "horn.ogg" and alertSound == "horn.ogg",
        "preview (" .. tostring(previewSound) .. ") and G.alert (" .. tostring(alertSound) .. ") must both play horn.ogg")

    env.PlaySoundFile = oldFile
    G.bigAlert = oldBig
end)

-- 7. Calls to arms sample in Settings plays the same sound as a real incoming Call to arms.
test("calls_to_arms_sample_plays_same_sound_as_incoming_call", function()
    local c, env, ns, pe, G, db, advance = setupClient("Morth", "Officer")
    ns.setFeature(db.ui, "myrkulvoice", true)
    db.ui.sounds = true
    db.ui.notices = db.ui.notices or {}
    db.ui.notices.calls = true
    db.calls = db.calls or {}
    db.calls.vigil = {by = "Vigil", zone = "Ashenvale", at = G.serverNow()}

    local playedVoice, playedKit = {}, {}
    local oldFile, oldSfx = rawget(env, "PlaySoundFile"), rawget(env, "PlaySound")
    local oldBig, oldFlood = G.bigAlert, G.floodOK
    G.bigAlert = function() end
    G.floodOK = function() return true end
    env.PlaySoundFile = function(path)
        playedVoice[#playedVoice + 1] = tostring(path):match("([%w_%-]+%.ogg)$") or tostring(path)
        return true
    end
    env.PlaySound = function(id) playedKit[#playedKit + 1] = id end

    G.vc.at, G.vc.line = nil, nil
    G.onCallNow("vigil")
    local realVoice, realKits = playedVoice[1], #playedKit

    playedVoice, playedKit = {}, {}
    advance(5)
    G.vc.at, G.vc.line = nil, nil
    G.tryNotice("calls")
    local sampleVoice, sampleKits = playedVoice[1], #playedKit

    check(realVoice == "calltoarms.ogg" and sampleVoice == "calltoarms.ogg",
        "sample (" .. tostring(sampleVoice) .. ") must match real incoming call (" .. tostring(realVoice) .. ")")
    check(realKits == 0 and sampleKits == 0, "sample and real call should not fall back to generic kit when voice plays")

    env.PlaySoundFile, env.PlaySound = oldFile, oldSfx
    G.bigAlert, G.floodOK = oldBig, oldFlood
end)

-- 8. Wraith Walk sound check plays cleanly immediately after Voice volume check.
test("wraith_walk_sound_check_plays_right_after_voice_volume", function()
    local c, env, ns, pe, G, db = setupClient("Morth", "Officer")
    ns.setFeature(db.ui, "myrkulvoice", true)
    ns.setFeature(db.ui, "wraith", true)
    db.ui.sounds = true
    local played = {}
    local oldFile = rawget(env, "PlaySoundFile")
    local oldBig = G.bigAlert
    G.bigAlert = function() end
    env.PlaySoundFile = function(path)
        played[#played + 1] = tostring(path):match("([%w_%-]+%.ogg)$") or tostring(path)
        return true
    end

    -- Step 1: simulate pressing Voice volume (plays kill.ogg with force=true at current timestamp).
    G.vc.at, G.vc.line = nil, nil
    G.vcSay("kill", true)
    check(played[#played] == "kill.ogg", "Voice volume check should play kill.ogg")

    -- Step 2: run Wraith Walk test immediately (same second, without waiting 2 seconds).
    played = {}
    local wraithTest = ns.TEST_BY and ns.TEST_BY.wraith
    check(wraithTest and wraithTest.run, "wraith test must be registered")
    wraithTest.run()
    check(#played >= 1 and played[1] == "wraithwalk_begin.ogg",
        "Wraith Walk sound check must play wraithwalk_begin.ogg immediately after Voice volume, got " .. tostring(played[1]))

    env.PlaySoundFile = oldFile
    G.bigAlert = oldBig
end)

-- 9. /bl test alerts remains a fast chat-and-sound check and explains it does not show every banner.
test("test_alerts_description_and_message_mention_chat_sound_and_banner_limit", function()
    local c, env, ns, pe, G, db = setupClient("Morth", "Officer")
    local def = ns.TEST_BY and ns.TEST_BY.alerts
    check(def, "alerts test must exist")
    local about = tostring(def.about):lower()
    check(about:find("chat", 1, true) and about:find("sound", 1, true) and about:find("banner", 1, true),
        "alerts test description must mention chat, sound, and banner sampling: " .. tostring(def.about))

    local oldBig, oldFile, oldSfx = G.bigAlert, rawget(env, "PlaySoundFile"), rawget(env, "PlaySound")
    G.bigAlert = function() end
    env.PlaySoundFile = function() return false end
    env.PlaySound = function() end

    local reply = def.run()
    check(tostring(reply):find("alerts shown", 1, true), "reply must preserve 'alerts shown' marker: " .. tostring(reply))
    local lower = tostring(reply):lower()
    check(lower:find("chat", 1, true) and lower:find("sound", 1, true) and lower:find("banner", 1, true),
        "reply must explain chat, sound, and limited banners: " .. tostring(reply))

    G.bigAlert, env.PlaySoundFile, env.PlaySound = oldBig, oldFile, oldSfx
end)

-- 10. Do not disturb one-hour mute message reports active exceptions cleanly.
test("dnd_toggle_confirmation_mentions_exceptions", function()
    local c, env, ns, pe, G, db = setupClient("Morth", "Officer")

    -- Default: dndAlerts nil (muted), dndSounds nil (kill/death sounds play).
    db.ui.dndUntil, db.ui.dndAlerts, db.ui.dndSounds = nil, nil, nil
    local m1 = G.dndToggle("on")
    check(m1:find("muted for one hour", 1, true), "must confirm one-hour mute: " .. m1)
    check(m1:lower():find("kill and death sounds", 1, true), "default mute must mention kill/death sounds exception: " .. m1)
    check(not m1:lower():find("every alert is muted", 1, true), "must not claim every alert is muted when exceptions apply: " .. m1)

    -- Both enemy alerts/notices and kill/death sounds allowed.
    db.ui.dndUntil, db.ui.dndAlerts, db.ui.dndSounds = nil, false, nil
    local m2 = G.dndToggle("on")
    check(m2:lower():find("enemy alerts", 1, true) and m2:lower():find("guild notices", 1, true) and m2:lower():find("kill and death sounds", 1, true),
        "must list enemy alerts, guild notices, and kill/death sounds when allowed: " .. m2)

    -- Only enemy alerts/notices allowed; kill/death sounds muted.
    db.ui.dndUntil, db.ui.dndAlerts, db.ui.dndSounds = nil, false, false
    local m3 = G.dndToggle("on")
    check(m3:lower():find("enemy alerts", 1, true) and m3:lower():find("guild notices", 1, true) and not m3:lower():find("kill and death sounds", 1, true),
        "must list enemy alerts and guild notices without claiming kill/death sounds stay: " .. m3)

    -- Both muted: only chat lines and trackers stay.
    db.ui.dndUntil, db.ui.dndAlerts, db.ui.dndSounds = nil, nil, false
    local m4 = G.dndToggle("on")
    check(m4:find("muted for one hour", 1, true) and not m4:lower():find("except", 1, true),
        "when no sound/alert exceptions are active, must not say except: " .. m4)

    check(G.dndToggle("off") == "Alerts are back on.", "turning DND off must confirm alerts are back on")
end)

io.write(string.format("\naudit-0290-settings-alerts: %d passed, %d failed\n", passed, #failed))
if #failed > 0 then
    for _, f in ipairs(failed) do
        io.write(string.format("  FAIL %s: %s\n", f.name, f.err))
    end
    os.exit(1)
end
