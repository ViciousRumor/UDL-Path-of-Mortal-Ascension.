-- Privacy, Streamer Mode and sending audit
local _orig_exit = os.exit
local _total_failures = 0
local function _run_section(name, fn)
    local section_failed = false
    os.exit = function(code) if code and code ~= 0 then section_failed = true end end
    local ok, err = pcall(fn)
    os.exit = _orig_exit
    if not ok then
        section_failed = true
        io.write("SECTION ERROR [" .. name .. "]: " .. tostring(err) .. "\n")
    end
    if section_failed then _total_failures = _total_failures + 1 end
end

_run_section("streamer", function()
-- Privacy, Streamer Mode, Practice chat isolation, Undo chat routing, and logout flush checks.
-- Runs from any repo root using relative paths only. Synthetic guild data only. Strictly ASCII.

local h = assert(io.open("tests/addon/panel.lua", "rb"))
local source = h:read("*a"):gsub("\r\n", "\n")
h:close()
local cut = assert(source:find("local vigil, morth, rumor = newClient", 1, true))
local newClient = assert(loadstring(source:sub(1, cut - 1) .. "return newClient"))()

local passed, failed = 0, 0

local function check(cond, msg)
    if not cond then error(tostring(msg or "check failed"), 2) end
end

local function runCheck(name, fn)
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
        print(string.format("%2d. %-48s PASS", passed + failed, name))
    else
        failed = failed + 1
        print(string.format("%2d. %-48s FAIL: %s", passed + failed, name, tostring(err)))
    end
end

local function cloneTable(t, seen)
    if type(t) ~= "table" then return t end
    seen = seen or {}
    if seen[t] then return seen[t] end
    local out = {}
    seen[t] = out
    for k, v in pairs(t) do out[cloneTable(k, seen)] = cloneTable(v, seen) end
    return out
end

local function countSchema(sent, schema)
    local n = 0
    for _, msg in ipairs(sent) do
        local text = type(msg) == "table" and (msg.text or msg[1]) or msg
        if type(text) == "string" and text:find('"schema":"' .. schema .. '"', 1, true) then
            n = n + 1
        end
    end
    return n
end

-- 1. Practice mode never sends real chat via any API the game offers (each missing in turn + both present).
runCheck("practice_shadow_all_chat_apis", function()
    local c = newClient("Rumor", "Inner Council", {})
    local G, ns, env = c.ns.panelEnv.G, c.ns, c.env
    local penv = ns.panelEnv

    local cases = {
        {label = "C_ChatInfo_only", hasGlobal = false, hasCChat = true},
        {label = "SendChatMessage_only", hasGlobal = true, hasCChat = false},
        {label = "both_APIs", hasGlobal = true, hasCChat = true},
    }

    for _, tc in ipairs(cases) do
        local realCalls = 0
        local realGlobal = tc.hasGlobal and function() realCalls = realCalls + 1 end or nil
        local realCChat = tc.hasCChat and {
            SendChatMessage = function() realCalls = realCalls + 1 end,
            SendAddonMessage = env.C_ChatInfo and env.C_ChatInfo.SendAddonMessage,
        } or nil

        env.SendChatMessage = realGlobal
        rawset(penv, "SendChatMessage", nil)
        env.C_ChatInfo = realCChat
        rawset(penv, "C_ChatInfo", nil)

        G.practiceShadow()
        G.sendChat("Practice guild line", "GUILD")
        G.sendChat("Practice party line", "PARTY")
        if penv.C_ChatInfo and penv.C_ChatInfo.SendChatMessage then
            penv.C_ChatInfo.SendChatMessage("Direct C_ChatInfo practice line", "RAID")
        end
        G.practiceUnshadow()

        check(realCalls == 0, tc.label .. ": real chat API called " .. tostring(realCalls) .. " time(s)")
        check(rawget(penv, "SendChatMessage") == nil, tc.label .. ": panelEnv.SendChatMessage not restored")
        check(rawget(penv, "C_ChatInfo") == nil, tc.label .. ": panelEnv.C_ChatInfo not restored")
    end
end)

-- 2. Streamer Mode masks Banner arrow while main window is closed and keeps pulsing on UIParent.
runCheck("streamer_banner_arrow_closed_window", function()
    local c = newClient("Rumor", "Inner Council", {
        {name = "Rumor", rank = "Inner Council", online = true},
        {name = "Vigil", rank = "Member", online = true},
    })
    local G, ns = c.ns.panelEnv.G, c.ns
    local penv = ns.panelEnv
    G.stSet(true)
    penv.frame:Hide()

    local cdb = G.bfDb()
    cdb.banner = {by = "Vigil", at = G.serverNow()}
    G.bfWhere = function() return 42, "N", 0 end
    G.bannerArrow()
    G.stSync(true)
    if G.stPulseFrame and G.stPulseFrame.scripts and G.stPulseFrame.scripts.OnUpdate then
        G.stPulseFrame.scripts.OnUpdate(G.stPulseFrame, 1.0)
    end
    local shown = G.bfArrow and G.bfArrow.text and G.bfArrow.text:GetText() or ""
    check(shown ~= "", "Banner arrow text should be populated")
    check(not shown:find("Vigil", 1, true), "Banner arrow leaked raw name while window closed: " .. shown)
    check(G.stRoots and G.stRoots[G.bfArrow] == true, "Banner arrow must be registered in G.stRoots")

    -- Turning Streamer Mode off restores normal name display.
    G.stSet(false)
    G.bannerArrow()
    local unmasked = G.bfArrow.text:GetText() or ""
    check(unmasked:find("Vigil", 1, true), "Banner arrow should show guildmate name when Streamer Mode is off: " .. unmasked)
end)

-- 3. Opening Sermon in Streamer Mode never places raw names or masked aliases into cast send boxes.
runCheck("streamer_sermon_cast_boxes", function()
    local c = newClient("Rumor", "Inner Council", {
        {name = "Rumor", rank = "Inner Council", online = true},
        {name = "Vigil", rank = "Member", online = true},
    })
    local G, db = c.ns.panelEnv.G, c.ns.panelEnv.db
    local ev = {
        id = "EV-sermon-st",
        kind = "Sermon",
        title = "Evening Sermon",
        organizer = "Rumor",
        size = 5,
        startsAt = G.serverNow() + 3600,
    }
    db.events = db.events or {}
    db.events[ev.id] = ev
    db.signups = db.signups or {}
    db.signups[ev.id] = {
        rumor = {character = "Rumor", status = "Coming", role = "Damage", since = 1},
        vigil = {character = "Vigil", status = "Coming", role = "Damage", since = 2},
    }

    -- Normal mode prefills real names.
    G.stSet(false)
    G.sermonOpen(ev)
    check(G.sermonBox.names[1]:GetText() == "Rumor", "normal mode should prefill part 1")

    -- Toggling Streamer Mode on clears already-open cast boxes and re-opening keeps them empty.
    G.stSet(true)
    for i, b in ipairs(G.sermonBox.names) do
        local v = tostring(b:GetText() or "")
        check(v == "", "toggling Streamer Mode on left text in cast box " .. i .. ": " .. v)
    end
    G.sermonOpen(ev)
    for i, b in ipairs(G.sermonBox.names) do
        local v = tostring(b:GetText() or "")
        check(not v:find("Member %d+"), "cast box " .. i .. " contains masked alias: " .. v)
        check(not v:find("Vigil", 1, true) and not v:find("Rumor", 1, true), "cast box " .. i .. " leaks raw name: " .. v)
    end
end)

-- 4. Pending PVE_SETS changes from G.pveNext flush on G.leaveNow() and survive reload (plus old save compat).
runCheck("pve_next_flushed_on_logout_and_reload", function()
    local c = newClient("Rumor", "Inner Council", {})
    local G, db, ns = c.ns.panelEnv.G, c.ns.panelEnv.db, c.ns
    local before = ns.pveNum(db, "soulsday")
    G.pveNext("soulsday")
    local want = G.pveNow("soulsday")
    check(want ~= before, "G.pveNext should stage a new value")

    local sent = {}
    local origB = c.ns.panelEnv.courier.broadcast
    c.ns.panelEnv.courier.broadcast = function(json)
        sent[#sent + 1] = json
        return origB(json)
    end
    G.leaveNow()

    check(ns.pveNum(db, "soulsday") == want, "expected persisted soulsday=" .. tostring(want) .. ", got " .. tostring(ns.pveNum(db, "soulsday")))
    check(countSchema(sent, "udl.pve-set") >= 1, "expected udl.pve-set broadcast on leaveNow")

    -- Reload from saved table preserves the flushed setting after G.defaults().
    local saved = cloneTable(db)
    local c2 = newClient("Rumor")
    c2.ns.panelEnv.db = saved
    c2.ns.panelEnv.G.defaults()
    check(c2.ns.pveNum(c2.ns.panelEnv.db, "soulsday") == want, "reloaded client lost flushed soulsday setting")

    -- Peer compatibility: another client receives the broadcasted udl.pve-set via ns.receive.
    local peer = newClient("Vigil")
    local delivered = false
    for _, json in ipairs(sent) do
        if type(json) == "string" and json:find('"schema":"udl.pve-set"', 1, true) then
            local kind = peer.ns.receive(peer.ns.panelEnv.db, json, "Rumor", "Vigil", peer.ns.panelEnv.roster)
            if kind then delivered = true end
        end
    end
    check(delivered, "peer failed to receive broadcasted udl.pve-set")
    check(peer.ns.pveNum(peer.ns.panelEnv.db, "soulsday") == want, "peer did not apply udl.pve-set value")
end)

-- 5. G.undoLetGo routes through G.sendChat (respects chatLocked and supports C_ChatInfo-only clients).
runCheck("undo_let_go_uses_send_chat", function()
    local c = newClient("Rumor", "Inner Council", {})
    local G, ns, env = c.ns.panelEnv.G, c.ns, c.env
    local penv = ns.panelEnv
    local fakeCourier = {release = function() end}

    -- Case A: chat locked -> must not send and must not increment undoChatSent.
    local calls = 0
    env.SendChatMessage = function() calls = calls + 1 end
    rawset(penv, "SendChatMessage", nil)
    G.chatLocked = function() return true end
    G.undoChatSent = 0
    G.undoLetGo({courier = fakeCourier, chat = {{"Locked line", "GUILD"}}})
    check(calls == 0, "undoLetGo sent chat while chatLocked() was true")
    check((G.undoChatSent or 0) == 0, "undoLetGo incremented undoChatSent while chatLocked() was true")

    -- Case B: SendChatMessage nil, C_ChatInfo.SendChatMessage present -> must deliver via C_ChatInfo.
    local cchatCalls = 0
    env.SendChatMessage = nil
    rawset(penv, "SendChatMessage", nil)
    env.C_ChatInfo = {
        SendChatMessage = function() cchatCalls = cchatCalls + 1 end,
        SendAddonMessage = env.C_ChatInfo and env.C_ChatInfo.SendAddonMessage,
    }
    rawset(penv, "C_ChatInfo", nil)
    G.chatLocked = function() return false end
    G.undoChatSent = 0
    G.undoLetGo({courier = fakeCourier, chat = {{"CChat line", "GUILD"}}})
    check(cchatCalls == 1, "undoLetGo failed to use C_ChatInfo.SendChatMessage, calls=" .. tostring(cchatCalls))
    check(G.undoChatSent == 1, "undoLetGo undoChatSent should be 1, got " .. tostring(G.undoChatSent))
end)

-- 6. Streamer Mode hides STREAM_HIDDEN counts on LDB launcher.text, native minimap tooltip & badge,
--    miniBar waiting text, and loginCheck auto-open (including old 0.285.0 saved profile shape).
runCheck("streamer_hides_hidden_counts_everywhere", function()
    local c = newClient("Rumor")
    local G, db, ns, env = c.ns.panelEnv.G, c.ns.panelEnv.db, c.ns, c.env
    db.ui = {streamer = true, openOnLogin = true}
    G.defaults()
    G.stSet(true)

    -- 6a. LDB launcher.text
    G.ldbIcon = {Show = function() return true end, Hide = function() return true end, Unlock = function() end}
    G.launcher = {text = ""}
    G.counts = {council = 4, seals = 2}
    G.updateMinimapButton()
    check(G.launcher.text == "", "LDB launcher.text leaked hidden counts: " .. tostring(G.launcher.text))

    G.counts = {council = 4, quests = 1}
    G.updateMinimapButton()
    check(G.launcher.text == "1", "LDB launcher.text should show visible count 1, got: " .. tostring(G.launcher.text))

    -- 6b. Native minimap badge & OnEnter tooltip
    G.ldbIcon = nil
    G.makeMinimapButton()
    check(G.minimapButton ~= nil, "native minimap button should be created")
    G.counts = {council = 3, watch = 2}
    G.updateMinimapButton()
    local badge = tostring(G.minimapButton.badge:GetText() or "")
    check(badge == "", "native minimap badge leaked hidden counts: " .. badge)

    local lines = {}
    env.GameTooltip = {
        SetOwner = function() end,
        SetText = function(_, t) lines[#lines + 1] = tostring(t) end,
        AddLine = function(_, t) lines[#lines + 1] = tostring(t) end,
        Show = function() end,
        Hide = function() end,
    }
    G.minimapButton.scripts.OnEnter(G.minimapButton)
    local joined = table.concat(lines, "\n")
    check(joined:find("Nothing waiting", 1, true), "native minimap tooltip leaked hidden counts:\n" .. joined)

    -- 6c. MiniBar waiting count
    G.refreshMiniBar({council = 5, seals = 1})
    local mbText = tostring(G.miniBar.waiting:GetText() or "")
    check(not mbText:find("waiting for you", 1, true), "miniBar leaked hidden counts: " .. mbText)

    -- 6d. loginCheck does not auto-open main window solely for hidden counts
    c.ns.panelEnv.frame:Hide()
    db.ui.openOnLogin = true
    local origBC = G.badgeCounts
    G.badgeCounts = function() return {council = 3, watch = 1} end
    G.loginCheck()
    G.badgeCounts = origBC
    check(not c.ns.panelEnv.frame:IsShown(), "loginCheck opened main window solely for hidden Streamer Mode counts")
end)

print(string.format("\nE1 check summary: %d passed, %d failed (total %d)", passed, failed, passed + failed))
if failed > 0 then os.exit(1) end
end)

_run_section("sending", function()
-- Verification checks for 2 fixes:
--   1. Reputation drive share signature stability (1-hour idle count, reload, old save)
--   2. Warfront feature switch gating tick and map pins while preserving guild alerts
--   3. Mastery dead hourly broadcast removal and older-peer compatibility
--   4. Campfire sit sharing respects locationPaused (shareLocation off and PvP pause)
--   5. Loot agreement leader announcement uses active group channel (PARTY / RAID / INSTANCE_CHAT)
-- Synthetic guild data only. Relative paths only.

local h = assert(io.open("tests/addon/panel.lua", "rb"))
local source = h:read("*a"):gsub("\r\n", "\n")
h:close()
local cut = assert(source:find("local vigil, morth, rumor = newClient", 1, true))
local newClient = assert(loadstring(source:sub(1, cut - 1) .. "return newClient"))()

local passed, failed = 0, 0

local function runCheck(name, fn)
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
        print(string.format("%2d. %-46s PASS", passed + failed, name))
    else
        failed = failed + 1
        print(string.format("%2d. %-46s FAIL: %s", passed + failed, name, tostring(err)))
    end
end

local function check(cond, msg)
    if not cond then error(tostring(msg or "check failed"), 2) end
end

local function roundTripSave(ns, db)
    local packed = ns.packRecords(db)
    local restored = ns.unpackRecords(packed)
    ns.mendSaved(restored)
    return restored
end

-- 1. Reputation drive share: 1-hour idle count = 0 extra sends, standing change still sends,
--    old 0.285/0.287 save upgrades cleanly, reload preserves quiet state.
runCheck("test_rep_share_idle_one_hour", function()
    local c = newClient("Vigil")
    local G, db, ns, env = c.ns.panelEnv.G, c.ns.panelEnv.db, c.ns, c.env
    local fakeNow = 1765500000
    G.serverNow = function() return fakeNow end
    env.time = function() return fakeNow end
    G.guildOK = function() return true end
    G.holdGuild = function() return false end

    local sent = {}
    local origPost = G.pvePost
    G.pvePost = function(schema, fields)
        sent[#sent + 1] = {schema = schema, fields = fields}
        return origPost(schema, fields)
    end

    -- Start an active reputation drive and provide deterministic standing
    local drive = ns.pvePart(db, "drive")
    drive.name = "Argent Dawn"
    drive.by = "Rumor"
    drive.at = fakeNow
    local curStanding = {standing = 7, have = 12000, max = 21000}
    G.ulStanding = function() return curStanding end

    -- Seed an old 0.285/0.287-style ulsent entry whose sig included "at"
    ns.pvePart(db, "ulsent")["udl.rep-share"] = {
        sig = ns.toJson({
            name = "Argent Dawn", standing = 7,
            have = 12000, max = 21000, at = fakeNow - 60,
        }),
        at = fakeNow - 60,
    }

    -- First forced share enables sharing and upgrades the old sig once
    G.ulShare(true)
    local afterFirst = #sent
    check(afterFirst == 1, "expected 1 initial upgrade send, got " .. tostring(afterFirst))

    -- Simulate 1 full hour of 30-second ticks (120 ticks) with unchanged standing
    for _ = 1, 120 do
        fakeNow = fakeNow + 30
        G.ulShareSend(false)
    end
    local extraInHour = #sent - afterFirst
    check(extraInHour == 0, "1-hour idle count must be 0 extra udl.rep-share sends, got " .. tostring(extraInHour))

    -- Reload round-trip must preserve the signature and remain silent
    local reloaded = roundTripSave(ns, db)
    check(reloaded.pve and reloaded.pve.ulsent and reloaded.pve.ulsent["udl.rep-share"], "ulsent survives reload")
    local savedSig = reloaded.pve.ulsent["udl.rep-share"].sig
    check(not tostring(savedSig):find('"at"', 1, true), "saved signature must not contain timestamp field")

    -- Standing change must still send once, then stay quiet again
    curStanding.have = 12500
    fakeNow = fakeNow + 30
    G.ulShareSend(false)
    check(#sent == afterFirst + 1, "standing change must trigger 1 new send")
    fakeNow = fakeNow + 30
    G.ulShareSend(false)
    check(#sent == afterFirst + 1, "subsequent unchanged tick must not re-send")
end)

-- 2. Warfront switch off: warfrontTick and map pin painting do nothing (nothing read, drawn,
--    logged, photographed, or sent; wfSites/wfPrev cleared), while guildmate Defend alerts still arrive.
runCheck("test_warfront_switch_off_gates_tick_and_pins", function()
    local c = newClient("Vigil")
    local G, db, ns, env = c.ns.panelEnv.G, c.ns.panelEnv.db, c.ns, c.env
    ns.setFeature(db.ui, "warfront", false)

    -- Provide a live Overlord stub that satisfies ns.warfrontReady and transitions held -> under attack
    local keep = {key = "north_keep", name = "North Keep", kind = "keep", mapID = 1423, x = 0.45, y = 0.55, status = "held", holder = "Undead Lords"}
    env.Overlord = {
        IsInitialized = true,
        Version = "1.0.0",
        L = {NORTH_KEEP = "North Keep"},
        Keeps = {
            north_keep = {siteKey = "north_keep", displayNameKey = "NORTH_KEEP", mapID = 1423, center = {45, 55}},
        },
    }
    env.OverlordDB = {
        outposts = {
            north_keep = {status = "held", ownerGuild = "Undead Lords", ownerFaction = "Horde"},
        },
    }
    G.myGuild = function() return "Undead Lords" end
    G.guildOK = function() return true end
    G.warfrontPresent = function() return true end

    -- Seed stale state to verify warfrontTick clears it when feature is off
    G.wfSites = {keep}
    G.wfPrev = {north_keep = {status = "neutral", holder = ""}}

    local proofs, alerts, bcasts, painted = 0, {}, {}, {}
    G.captureProof = function() proofs = proofs + 1 end
    G.bigAlert = function(msg) alerts[#alerts + 1] = msg end
    local origBcast = c.ns.panelEnv.courier and c.ns.panelEnv.courier.broadcast
    if c.ns.panelEnv.courier then
        c.ns.panelEnv.courier.broadcast = function(msg)
            bcasts[#bcasts + 1] = msg
            if origBcast then return origBcast(msg) end
        end
    end
    local origMarks = G.painter.marks
    G.painter.marks = function(key, frame, list, size)
        painted[key] = list
        return origMarks(key, frame, list, size)
    end

    -- Trigger 10 warfront ticks including an attack transition
    for i = 1, 10 do
        if i == 6 then
            env.OverlordDB.outposts.north_keep = {
                status = "in_progress",
                previousOwnerGuild = "Undead Lords",
                previousOwnerFaction = "Horde",
            }
        end
        G.warfrontTick()
    end

    check(G.wfSites == nil, "wfSites must be cleared when warfront switch is off")
    check(G.wfPrev == nil, "wfPrev must be cleared when warfront switch is off")
    check(db.warfrontLog == nil or #db.warfrontLog == 0, "warfrontLog must not record entries when warfront is off")
    check(proofs == 0, "no proof screenshots when warfront is off")
    check(#alerts == 0, "no local warfront bigAlert when warfront is off")
    check(#bcasts == 0, "no outbound warfront broadcast when warfront is off")

    -- Even if stale wfSites were somehow present, map pin painting must emit 0 site pins when off
    G.wfSites = {keep}
    G.mapSeen = function() return true end
    G.paintMap()
    check(painted["sites-world"] and #painted["sites-world"] == 0, "sites-world must be empty when warfront is off")
    check(painted["sites-zone"] and #painted["sites-zone"] == 0, "sites-zone must be empty when warfront is off")

    -- Guildmate Defend alert (0.286/0.287 peer compat) must still arrive via G.onWarfrontHeard
    G.onWarfrontHeard({by = "Morth", name = "North Keep", kind = "keep"})
    check(#alerts == 1 and alerts[1]:find("DEFEND North Keep", 1, true), "guildmate Defend alert must still fire when warfront is off")

    -- Reload preserves feature switch off
    local reloaded = roundTripSave(ns, db)
    check(ns.featureOn(reloaded.ui, "warfront") == false, "warfront=false persists across reload")
end)

-- 3. Mastery: dead hourly broadcast removed (0 sends over 3 hours), while incoming
--    0.286/0.287 peer udl.mastery messages are still handled cleanly without error.
runCheck("test_mastery_no_dead_hourly_broadcast", function()
    local c = newClient("Vigil")
    local G, db, ns, env = c.ns.panelEnv.G, c.ns.panelEnv.db, c.ns, c.env
    local fakeNow = 1765600000
    G.serverNow = function() return fakeNow end
    env.time = function() return fakeNow end
    G.rsNow = function() return fakeNow end
    G.instanceKind = function() return nil end
    G.guildOK = function() return true end

    -- Seed mastery data so G.rsMasteryShare() would have something to send if called
    local m = ns.pvePart(db, "mastery")
    m.told = 0
    m.runs = {
        ["Blackrock Depths"] = {done = 10, mates = {Morth = true}, at = fakeNow - 100},
    }

    local masteryPosts = 0
    local origPost = G.pvePost
    G.pvePost = function(schema, fields)
        if schema == "udl.mastery" then masteryPosts = masteryPosts + 1 end
        return origPost(schema, fields)
    end
    local origShare = G.rsMasteryShare
    local shareCalls = 0
    G.rsMasteryShare = function(...)
        shareCalls = shareCalls + 1
        return origShare(...)
    end

    -- Advance across 3 hours calling rsTick every 10 minutes
    G.rsBorn = fakeNow - 600
    G.rsTellAt = fakeNow + 180
    for _ = 1, 18 do
        fakeNow = fakeNow + 600
        G.rsTick()
    end

    check(shareCalls == 0, "G.rsTick must not call G.rsMasteryShare over 3 hours, called " .. tostring(shareCalls))
    check(masteryPosts == 0, "0 dead udl.mastery broadcasts expected, got " .. tostring(masteryPosts))

    -- 0.286/0.287 peer compat: receiving an incoming udl.mastery message must not error
    local peerMsg = ns.toJson({schema = "udl.mastery", version = 1, by = "Morth", places = {"Blackrock Depths"}})
    local okRecv, errRecv = pcall(ns.receive, db, peerMsg, "Morth", "Vigil", c.ns.panelEnv.roster)
    check(okRecv, "incoming udl.mastery from older peer must not error: " .. tostring(errRecv))

    -- Reload compatibility
    local reloaded = roundTripSave(ns, db)
    check(type(reloaded) == "table", "saved data reloads cleanly")
end)

-- 4. Campfire sit: respects G.locationPaused() (both shareLocation=false on own campfire
--    and pauseInPvP while in PvP), while still broadcasting when unpaused.
runCheck("test_camp_sit_respects_location_paused", function()
    local c = newClient("Vigil")
    local G, db, ns, env = c.ns.panelEnv.G, c.ns.panelEnv.db, c.ns, c.env
    local fakeNow = 1765700000
    G.serverNow = function() return fakeNow end
    env.time = function() return fakeNow end
    G.practice = false

    local posts = {}
    local origPost = G.pvePost
    G.pvePost = function(schema, fields)
        if schema == "udl.camp-sit" then posts[#posts + 1] = fields end
        return origPost(schema, fields)
    end

    -- Case A: Own campfire with shareLocation = false must NOT broadcast
    G.ldCampHere = function()
        return {key = "vigil|1", name = "Vigil", map = 1423, x = 0.5, y = 0.5, zone = "Eastern Plaguelands"}
    end
    db.shareLocation = false
    db.ui.pauseInPvP = false
    G.inPvP = function() return false end
    G.ldCampAt = nil
    G.ldSit = nil
    G.ldCampTick()
    check(#posts == 0, "shareLocation=false at own campfire must send 0 udl.camp-sit, got " .. tostring(#posts))
    check(G.ldSit == nil, "G.ldSit must be nil when location sharing is off")

    -- Case B: Another member's campfire while paused in PvP must NOT broadcast
    G.ldCampHere = function()
        return {key = "morth|1", name = "Morth", map = 1423, x = 0.5, y = 0.5, zone = "Eastern Plaguelands"}
    end
    db.shareLocation = true
    db.ui.pauseInPvP = true
    G.inPvP = function() return true end
    G.ldCampAt = nil
    G.ldSit = nil
    G.ldCampTick()
    check(#posts == 0, "pauseInPvP while inPvP must send 0 udl.camp-sit, got " .. tostring(#posts))
    check(G.ldSit == nil, "G.ldSit must be nil when paused in PvP")

    -- Case C: Unpaused normal state broadcasts once and survives reload
    G.inPvP = function() return false end
    G.ldCampAt = nil
    G.ldSit = nil
    G.ldCampTick()
    check(#posts == 1 and posts[1].of == "Morth", "unpaused campfire sit must broadcast udl.camp-sit once")

    local reloaded = roundTripSave(ns, db)
    check(reloaded.shareLocation == true, "shareLocation persists across reload")
end)

-- 5. Loot agreement leader tell: uses G.groupChannel() for PARTY, RAID, and INSTANCE_CHAT,
--    and refuses when solo.
runCheck("test_loot_tell_uses_group_channel", function()
    local c = newClient("Vigil")
    local G, env = c.ns.panelEnv.G, c.env
    G.practice = false
    G.gp = {token = "tok1", loot = {rule = 1}}

    local sent = {}
    G.chatLine = function(text, channel)
        sent[#sent + 1] = {text = text, channel = channel}
    end

    -- Party
    env.LE_PARTY_CATEGORY_INSTANCE = 2
    env.GetNumGroupMembers = function() return 5 end
    env.IsInGroup = function(cat) return cat ~= 2 end
    env.IsInRaid = function() return false end
    local resParty = G.ltTell()
    check(#sent == 1 and sent[1].channel == "PARTY", "expected PARTY channel, got " .. tostring(sent[1] and sent[1].channel))
    check(resParty == "Said in party chat", "expected party confirmation, got " .. tostring(resParty))

    -- Raid
    env.GetNumGroupMembers = function() return 20 end
    env.IsInGroup = function(cat) return cat ~= 2 end
    env.IsInRaid = function() return true end
    local resRaid = G.ltTell()
    check(#sent == 2 and sent[2].channel == "RAID", "expected RAID channel, got " .. tostring(sent[2] and sent[2].channel))
    check(resRaid == "Said in raid chat", "expected raid confirmation, got " .. tostring(resRaid))

    -- Instance group (e.g. LFG / LFR)
    env.GetNumGroupMembers = function() return 5 end
    env.IsInGroup = function(cat) return true end
    env.IsInRaid = function() return false end
    local resInst = G.ltTell()
    check(#sent == 3 and sent[3].channel == "INSTANCE_CHAT", "expected INSTANCE_CHAT channel, got " .. tostring(sent[3] and sent[3].channel))
    check(resInst == "Said in instance chat", "expected instance confirmation, got " .. tostring(resInst))

    -- Solo refusal
    env.GetNumGroupMembers = function() return 0 end
    env.IsInGroup = function() return false end
    env.IsInRaid = function() return false end
    local okSolo, errSolo = pcall(G.ltTell)
    check(not okSolo and tostring(errSolo):find("Join a group first", 1, true), "solo ltTell must fail with 'Join a group first'")
end)

print(string.format("\n2 checks: %d passed, %d failed.", passed, failed))
if failed > 0 then os.exit(1) end
end)

if _total_failures > 0 then
    error("Privacy, Streamer Mode and sending audit: " .. _total_failures .. " section(s) failed")
end
print("Privacy, Streamer Mode and sending audit: all sections passed.")
