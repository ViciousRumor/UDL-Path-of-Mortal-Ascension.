-- Saved data resilience and nil-guard audit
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

_run_section("core", function()
-- Core saved-data and module resilience verification suite.
-- Run from the target addon checkout root with lua5.1:
--   lua5.1 <path-to-check.lua>
-- Strictly ASCII. Synthetic character names only. Routes wire messages through ns.receive.

local h = assert(io.open("tests/addon/panel.lua", "rb"))
local source = h:read("*a"):gsub("\r\n", "\n")
h:close()
local cut = assert(source:find("local vigil, morth, rumor = newClient", 1, true))
local newClient = assert(loadstring(source:sub(1, cut - 1) .. "return newClient"))()

local passed, failed = 0, 0
local failures = {}

local function check(cond, msg)
    if not cond then error(msg or "check failed", 2) end
end

local function runTest(name, fn)
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
        io.write(string.format("[PASS] %s\n", name))
    else
        failed = failed + 1
        failures[#failures + 1] = {name = name, err = tostring(err)}
        io.write(string.format("[FAIL] %s -> %s\n", name, tostring(err)))
    end
end

local function freshRumor(openWin)
    local c = newClient("Rumor")
    local G, ns, pe, env = c.ns.panel, c.ns, c.ns.panelEnv, c.env
    for _, f in ipairs(ns.FEATURES) do
        if f.key ~= "stream" and f.key ~= "streamer" and f.key ~= "starter" then
            ns.setFeature(pe.db.ui, f.key, true)
        end
    end
    ns.setFeature(pe.db.ui, "starter", false)
    ns.setFeature(pe.db.ui, "merges", false)
    pe.db.ui.tourOffered, pe.db.ui.tourDone = true, true
    G.tour = nil
    if openWin then
        env.SlashCmdList.UDLBLACKLEDGER("")
    end
    return c, G, ns, pe, env
end

local function assertCleanAfterMend(setupFn, viewsToOpen, trackersToDraw, extraFn)
    local c, G, ns, pe, env = freshRumor(true)
    local db = pe.db
    setupFn(db, ns, pe, G, env)
    ns.mendSaved(db)
    G.defaults()
    G.netBad = {}
    G.drawFaults = {}
    for _, vk in ipairs(viewsToOpen or {}) do
        local ok, err = pcall(function()
            G.openView(vk)
            pe.refresh()
            G.layout()
        end)
        check(ok, "view " .. vk .. " threw error: " .. tostring(err))
        if next(G.netBad) then
            local k, v = next(G.netBad)
            error("view " .. vk .. " tripped error net (" .. tostring(k) .. ": " .. tostring(v) .. ")", 2)
        end
        if #G.drawFaults > 0 then
            error("view " .. vk .. " logged draw fault: " .. tostring(G.drawFaults[1].err or G.drawFaults[1]), 2)
        end
    end
    for _, tk in ipairs(trackersToDraw or {}) do
        local ui = G.trackerUi()
        if ui and ui.trackers and ui.trackers[tk] then ui.trackers[tk].shown = true end
        local ok, err = pcall(G.drawTracker, tk)
        check(ok, "tracker " .. tk .. " threw error: " .. tostring(err))
        local def = G.TRACKER_BY and G.TRACKER_BY[tk]
        if def and def.lines then
            local okL, errL = pcall(def.lines, db, env.time())
            check(okL, "tracker " .. tk .. " lines() threw error: " .. tostring(errL))
        end
    end
    if extraFn then extraFn(db, ns, pe, G, env) end
end

-- 1. Corrupted db.pve.set entries pruned by mendSaved and guarded in pveNum / guildOff / udl.pve-set.
runTest("corrupted_pve_set_mended_and_guarded", function()
    local c, G, ns, pe, env = freshRumor(true)
    local db = pe.db
    db.pve = {set = {
        soulsday = 42,
        ["guild:raidloot"] = 42,
        ["dkp-fade"] = {v = "bad"},
        ["reap-same"] = {v = 99999},
        soulsweek = {v = 50},
    }}
    ns.mendSaved(db)
    local ok1, v1 = pcall(ns.pveNum, db, "soulsday")
    check(ok1 and type(v1) == "number", "pveNum must not crash on non-table set entry: " .. tostring(v1))
    local ok2, v2 = pcall(ns.guildOff, "raidloot")
    check(ok2, "guildOff must not crash on non-table set entry: " .. tostring(v2))
    local v3 = ns.pveNum(db, "reap-same")
    check(ns.pveChoice("reap-same", v3), "pveNum must not return out-of-choices value: " .. tostring(v3))
    local v4 = ns.pveNum(db, "dkp-fade")
    check(type(v4) == "number", "pveNum must not return string value: " .. tostring(v4))

    db.pve.set.soulsweek = {v = 50}
    local now = env.time()
    local payload = ns.toJson({schema = "udl.pve-set", version = 1, by = "Rumor", key = "soulsweek", value = 100, at = now})
    local ok3, kind, why = pcall(ns.receive, db, payload, "Rumor", "Rumor", pe.roster)
    check(ok3 and kind ~= nil, "ns.receive udl.pve-set must not crash on entry missing at/by: " .. tostring(kind) .. " " .. tostring(why))
end)

-- 2. undoRestore resets After the fight session deduplication maps so replayed votes are not double-counted.
runTest("undo_restore_resets_after_fight_session_maps", function()
    local c, G, ns, pe, env = freshRumor(true)
    local db = pe.db
    local now = env.time()
    local ended = now - 600
    local function fightCount()
        local all = ns.afterPart(db)
        local fk, f = next(all)
        return fk and (f.n or 0) or 0
    end
    local morthVote = ns.toJson({schema = "udl.after", version = 1, by = "Morth", pid = "Player-1-Morth", place = "Arathi Basin", ended = ended, well = 1, wrong = 1, at = now - 500})
    local k1 = ns.receive(db, morthVote, "Morth", "Rumor", pe.roster)
    check(k1 ~= nil, "initial Morth vote accepted")
    check(fightCount() == 1, "initial fight has n=1")

    ns.restoreRecords(db, {}, "2026-12-30")
    check(fightCount() == 0, "restored empty snapshot has 0 fights")

    local boneVote = ns.toJson({schema = "udl.after", version = 1, by = "Bone", pid = "Player-1-Bone", place = "Arathi Basin", ended = ended, well = 2, wrong = 2, at = now - 400})
    ns.receive(db, boneVote, "Bone", "Rumor", pe.roster)

    local okUndo = ns.undoRestore(db, "2026-12-30")
    check(okUndo == true, "undoRestore succeeded")
    ns.receive(db, morthVote, "Morth", "Rumor", pe.roster)
    local nAfter = fightCount()
    check(nAfter == 1, "replayed Morth vote after undoRestore must not double-count (got n=" .. tostring(nAfter) .. ")")
end)

-- 3. Corrupted visual settings in db.ui are dropped by mendSaved.
runTest("corrupted_ui_visual_settings_mended", function()
    assertCleanAfterMend(function(db)
        db.ui.accent = {bad = true}
        db.ui.palette = {bad = true}
        db.ui.skinCorner = {bad = true}
        db.ui.skinShadow = {bad = true}
        db.ui.skinCards = {bad = true}
        db.ui.skinMotion = {bad = true}
        db.ui.skinIcons = {bad = true}
    end, {"settings"}, {}, function(db, ns, pe, G)
        check(db.ui.accent == nil or type(db.ui.accent) == "string", "mendSaved must drop non-string db.ui.accent")
        check(db.ui.palette == nil or type(db.ui.palette) == "string", "mendSaved must drop non-string db.ui.palette")
        check(db.ui.skinCorner == nil or type(db.ui.skinCorner) == "number", "mendSaved must drop non-number db.ui.skinCorner")
        check(db.ui.skinShadow == nil or type(db.ui.skinShadow) == "boolean", "mendSaved must drop non-boolean db.ui.skinShadow")
        check(db.ui.skinCards == nil or type(db.ui.skinCards) == "boolean", "mendSaved must drop non-boolean db.ui.skinCards")
        check(db.ui.skinMotion == nil or type(db.ui.skinMotion) == "boolean", "mendSaved must drop non-boolean db.ui.skinMotion")
        check(db.ui.skinIcons == nil or type(db.ui.skinIcons) == "boolean", "mendSaved must drop non-boolean db.ui.skinIcons")
        G.stGoto("Look")
        local ok, err = pcall(G.refreshSettings)
        check(ok, "Settings -> Look must not crash on corrupted visual settings: " .. tostring(err))
    end)
end)

-- 4..18. 15 individual damaged saved-book checks (one check per book).
local DAMAGED_BOOKS = {
    {book = "avengers", bad = {{by = "Morth"}}, views = {"souls"}, trackers = {}},
    {book = "bloodMoon", bad = {ends = "bad", started = "bad"}, views = {}, trackers = {"bloodmoon"}},
    {book = "bringme", bad = {mine = {event = "EV1", at = 1}, asks = {}}, views = {}, trackers = {"samelayer"}},
    {book = "camp", bad = {place = "Barrens", at = "bad", by = "Rumor"}, views = {"calendar"}, trackers = {"warcamp"}},
    {book = "decreeDraft", bad = {class = "Warrior", ranks = "Squire", tier = "bad"}, views = {"decree"}, trackers = {}},
    {book = "escorts", bad = {active = 123, list = 123}, views = {"lfg"}, trackers = {}},
    {book = "gather", bad = {mine = {yes = {}, strangers = {}}, asks = {}, met = {}}, views = {}, trackers = {"groupquests"}},
    {book = "goodStrangers", bad = {{name = "Str", at = 1}}, views = {"recruitment"}, trackers = {}, extra = function(db, ns) if db.goodStrangers and db.goodStrangers[1] then ns.goodStrangerLine(db.goodStrangers[1]) end end},
    {book = "lfg", bad = {Morth = {role = "Tank", activity = "Run"}}, views = {"worldpvp"}, trackers = {}},
    {book = "questions", bad = {q1 = 123}, views = {"worldpvp"}, trackers = {}},
    {book = "queue", bad = {mine = {at = 1}, asks = {morth = {at = 1}}}, views = {"lfg"}, trackers = {}},
    {book = "rally", bad = {by = "Rumor", at = 1, x = 0.5, y = 0.5}, views = {"souls"}, trackers = {}},
    {book = "recruitRights", bad = {knights = true}, views = {"roster"}, trackers = {}},
    {book = "sermon", bad = {title = "T", lines = {"A"}, done = "bad", at = 1}, views = {}, trackers = {"sermon"}},
    {book = "strike", bad = {by = "Rumor", at = 1, zone = "Barrens"}, views = {"guildmap"}, trackers = {"banner"}},
}

for _, spec in ipairs(DAMAGED_BOOKS) do
    runTest("damaged_book_" .. spec.book, function()
        assertCleanAfterMend(function(db)
            db[spec.book] = spec.bad
            db.keptGoodMarker = {ok = true}
        end, spec.views, spec.trackers, function(db, ns, pe, G, env)
            check(db.keptGoodMarker and db.keptGoodMarker.ok == true, "good saved parts must never be lost")
            if spec.extra then spec.extra(db, ns, pe, G, env) end
        end)
    end)
end

-- 19..28. 10 individual damaged row-book checks (one check per row book).
local DAMAGED_ROWS = {
    {book = "bounties", row = {target = "Foe", placedAt = "2026-12-30", expiresOn = "2027-01-05"}, views = {"bounties"}, trackers = {}},
    {book = "councilNotes", row = {text = "Note", author = "Rumor", at = 1}, views = {"membernotes"}, trackers = {}},
    {book = "events", row = {startsAt = "2026-12-30 20:00", size = "bad", createdAt = "bad"}, views = {"calendar", "worldpvp"}, trackers = {}},
    {book = "guildBattles", row = {start = 1765400000, minutes = 30, zone = "Barrens", pin = {map = 1413}}, views = {"wars"}, trackers = {}},
    {book = "guildBounties", row = {claims = {}, zones = {}, adds = {}, shares = 2, ends = 1765500000}, views = {"worldpvp"}, trackers = {}},
    {book = "guildHunts", row = {to = 1765500000, name = "Hunt"}, views = {}, trackers = {"guildhunt"}},
    {book = "petitions", row = {json = "{}", questId = "UDL-I-0001"}, views = {"deeds"}, trackers = {}},
    {book = "seals", row = {json = '{"schema":"udl.war-declare","version":1,"guild":"Foe"}', sealers = "bad"}, views = {"worldpvp"}, trackers = {}},
    {book = "wars", row = {guild = "Foe", status = "Active"}, views = {"wars"}, trackers = {}},
    {book = "attendance", row = {startsAt = "2026-12-30 20:00", names = {"Morth"}}, views = {"calendar"}, trackers = {}},
}

for _, spec in ipairs(DAMAGED_ROWS) do
    runTest("damaged_row_" .. spec.book, function()
        assertCleanAfterMend(function(db)
            db.keptGoodMarker = {ok = true}
            if spec.book == "councilNotes" then
                db.councilNotes = {vigil = {123}}
            elseif spec.book == "attendance" then
                db.events = {EV1 = {id = "EV1", title = "Raid", kind = "Raid", place = "Molten Core", organizer = "Rumor", startsAt = "2026-12-30 20:00", size = 40}}
                db.signups = {EV1 = {morth = {character = "Morth", status = "Coming", role = "Damage", signedAt = 1}}}
                db.attendance = {EV1 = spec.row}
            else
                db[spec.book] = {bad1 = spec.row}
            end
        end, spec.views, spec.trackers, function(db)
            check(db.keptGoodMarker and db.keptGoodMarker.ok == true, "good sibling saved parts must never be lost")
        end)
    end)
end

-- 29..30. 2 individual damaged db.ui sub-key checks (order and pins).
runTest("damaged_ui_order_subkey", function()
    assertCleanAfterMend(function(db)
        db.ui.order = {guild = "text", pvp = {"warroom", 99}}
    end, {"settings", "roster"}, {}, function(db)
        check(db.ui.order == nil or type(db.ui.order.guild) ~= "string", "bad db.ui.order entry must be dropped")
        check(type(db.ui.order.pvp) == "table" and db.ui.order.pvp[1] == "warroom" and db.ui.order.pvp[2] == nil, "good order list kept and non-string stripped")
    end)
end)

runTest("damaged_ui_pins_subkey", function()
    assertCleanAfterMend(function(db)
        db.ui.pins = {123, {bad = true}, "roster"}
    end, {"settings"}, {}, function(db, ns, pe, G)
        G.stGoto("Home")
        local ok, err = pcall(G.refreshSettings)
        check(ok, "Settings -> Home must not crash on bad db.ui.pins: " .. tostring(err))
        check(#(db.ui.pins or {}) == 1 and db.ui.pins[1] == "roster", "good pin kept and non-string pins dropped")
    end)
end)

-- 31. ns.unpackRecords enforces nesting-depth cap matching ns.packRecords.
runTest("unpack_records_depth_cap", function()
    local c, G, ns = freshRumor(false)
    local deep = ("{s1;"):rep(60) .. "n1;" .. ("}"):rep(60)
    local ok = pcall(ns.unpackRecords, deep)
    check(not ok, "ns.unpackRecords must reject payloads nested deeper than 40 levels")
end)

-- 32. ns.mendSaved validates db.sealsPrunedAt and Seal.lua guards string value.
runTest("mend_saved_seals_pruned_at", function()
    local c, G, ns, pe, env = freshRumor(false)
    local db = pe.db
    db.sealsPrunedAt = "corrupted"
    ns.mendSaved(db)
    check(db.sealsPrunedAt == nil or type(db.sealsPrunedAt) == "number", "mendSaved must drop non-number sealsPrunedAt")
    db.sealsPrunedAt = "corrupted_runtime"
    local rec = ns.toJson({schema = "udl.gatekeeper", version = 1, id = "g1", by = "Rumor", name = "Hollow", at = env.time()})
    local seal = ns.buildSeal(rec, {Rumor = true}, env.time())
    local ok, kind, why = pcall(ns.receive, db, seal, "Rumor", "Rumor", pe.roster)
    check(ok and kind ~= nil, "ns.receive udl.council-seal must not crash on sealsPrunedAt: " .. tostring(kind) .. " " .. tostring(why))
end)

-- 33. ns.mendSaved validates db.carriedJudgments (plus welcomedBack and chronicleOptOutAt) and Ledger/Records guard it.
runTest("mend_saved_carried_judgments", function()
    local c, G, ns, pe, env = freshRumor(false)
    local db = pe.db
    db.carriedJudgments = true
    db.welcomedBack = "bad"
    db.chronicleOptOutAt = 123
    ns.mendSaved(db)
    check(db.carriedJudgments == nil, "mendSaved must drop non-table carriedJudgments")
    check(db.welcomedBack == nil, "mendSaved must drop non-table welcomedBack")
    check(db.chronicleOptOutAt == nil, "mendSaved must drop non-table chronicleOptOutAt")
    db.carriedJudgments = true
    local ok, err = pcall(ns.storePath, db, {id = "p1", rank = "Initiate", quests = {"UDL-I-0001"}})
    check(ok, "ns.storePath must not crash when carriedJudgments is non-table: " .. tostring(err))
end)

-- 34. ns.seasonRecord handles warHistory entry missing endedAt.
runTest("season_record_missing_ended_at", function()
    local c, G, ns, pe, env = freshRumor(false)
    local db = pe.db
    db.warHistory = {{outcome = "Victory"}}
    local cur = ns.season(env.time())
    local ok, res = pcall(ns.seasonRecord, db, cur.n)
    check(ok and type(res) == "table", "ns.seasonRecord must not crash on warHistory missing endedAt: " .. tostring(res))
end)

-- 35. Observer ns.logLines handles negative timestamp safely.
runTest("observer_log_lines_negative_timestamp", function()
    local c, G, ns = freshRumor(false)
    local qid, kind
    for id in pairs(ns.catalog) do
        local k = next(ns.logKindsFor(id))
        if k then qid, kind = id, k; break end
    end
    check(qid and kind, "must find a catalog quest with a log kind")
    local db = {log = {{id = "l1", kind = kind, detail = "Defeated foe", zone = "Barrens", t = -1, with = {}}}}
    local ok, res = pcall(ns.logLines, db, qid, -10)
    check(ok and type(res) == "table", "ns.logLines must not crash on negative timestamp: " .. tostring(res))
end)

-- 36. Scribe ns.scribeNote handles negative event timestamp safely.
runTest("scribe_note_negative_timestamp", function()
    local c, G, ns, pe, env = freshRumor(false)
    local ok, res = pcall(ns.scribeNote, {}, "war", {kind = "kill", enemy = "Foe", pack = 2, zone = "Barrens", at = -5}, "Vigil", env.time())
    check(ok, "ns.scribeNote must not crash on negative timestamp: " .. tostring(res))
end)

-- 37. GameTest ns.gameTestAnswer handles string yes/no safely.
runTest("game_test_answer_string_counts", function()
    local c, G, ns = freshRumor(false)
    local ok, res = pcall(ns.gameTestAnswer, {gameTest = {level = {yes = "1", no = "0"}}}, "level")
    check(ok and res == true, "ns.gameTestAnswer must handle numeric strings: " .. tostring(res))
end)

-- 38. Stay ns.receiveHelper and ns.receiveRecruited handle saved entries lacking numeric at.
runTest("stay_receive_helper_and_recruited_missing_at", function()
    local c, G, ns, pe, env = freshRumor(false)
    local db = pe.db
    db.left = {helpers = {morth = {name = "Morth", on = true}}, recruited = {by = "Rumor", friends = {}}}
    local json = ns.buildHelper("Morth", true, env.time())
    local ok, kind, why = pcall(ns.receive, db, json, "Morth", "Rumor", pe.roster)
    check(ok and kind ~= nil, "ns.receive udl.helper must not crash on saved entry missing at: " .. tostring(kind) .. " " .. tostring(why))
    local recJson = ns.buildRecruited("Rumor", "Vigil", {"Bone"}, env.time())
    local ok2, kind2, why2 = pcall(ns.receive, db, recJson, "Rumor", "Vigil", pe.roster)
    check(ok2, "ns.receive udl.recruited must not crash on saved recruited missing at: " .. tostring(kind2) .. " " .. tostring(why2))
end)

-- 39. ns.mendSaved drops NaN in row-book numeric fields (SAVED_HOLDS).
runTest("mend_saved_drops_nan_in_holds", function()
    local c, G, ns = freshRumor(false)
    local nan = 0 / 0
    local db = {
        waitingNotes = {w1 = {draftId = "d1", json = "{}", sender = "Morth", at = nan}},
        waitingCampaignDeeds = {w2 = {key = "k1", json = "{}", sender = "Morth", at = nan}},
        waitingConcernCloses = {w3 = {id = "c1", sender = "Rumor", at = nan}},
        guildHunts = {h1 = {from = 100, to = nan, place = "Barrens"}},
        premades = {p1 = {start = nan}},
        outbox = {o1 = {json = "{}", created = nan, to = {}}},
    }
    ns.mendSaved(db)
    check(next(db.waitingNotes) == nil, "NaN waitingNotes.at must be dropped")
    check(next(db.waitingCampaignDeeds) == nil, "NaN waitingCampaignDeeds.at must be dropped")
    check(next(db.waitingConcernCloses) == nil, "NaN waitingConcernCloses.at must be dropped")
    check(next(db.guildHunts) == nil, "NaN guildHunts.to must be dropped")
    check(next(db.premades) == nil, "NaN premades.start must be dropped")
    check(next(db.outbox) == nil, "NaN outbox.created must be dropped")
end)

-- 40. ns.mendSaved drops +Inf and -Inf in numeric fields across ui, numbers, words, of, holds, restoredAt.
runTest("mend_saved_drops_inf_numbers", function()
    local c, G, ns = freshRumor(false)
    local inf = math.huge
    local db = {
        ui = {scale = inf, textSize = -inf, opacity = inf},
        souls = {held = inf, earned = -inf},
        courierSeq = inf,
        seen = {k1 = inf},
        restoredAt = inf,
        waitingNotes = {w1 = {draftId = "d1", json = "{}", sender = "Morth", at = inf}},
    }
    ns.mendSaved(db)
    check(db.ui.scale == nil and db.ui.textSize == nil and db.ui.opacity == nil, "Inf ui numbers must be dropped")
    check(db.souls.held == nil and db.souls.earned == nil, "Inf souls numbers must be dropped")
    check(db.courierSeq == nil, "Inf courierSeq must be dropped")
    check(db.seen.k1 == nil, "Inf seen entry must be dropped")
    check(db.restoredAt == nil, "Inf restoredAt must be dropped")
    check(next(db.waitingNotes) == nil, "Inf waitingNotes.at must be dropped")
end)

-- 41. Normal valid saved records survive mendSaved untouched.
runTest("normal_saved_data_preserved_across_mend", function()
    local c, G, ns, pe, env = freshRumor(false)
    local now = env.time()
    local db = {
        avengers = {{by = "Morth", enemy = "Foe", at = now}},
        bloodMoon = {by = "Rumor", at = now, kills = {Morth = 2}, seen = {}},
        camp = {id = "c1", by = "Rumor", at = now, place = "Barrens", pieces = {}, bring = {}},
        decreeDraft = {class = 1, ranks = 2, tier = 1},
        goodStrangers = {{name = "Krag", at = now, by = {"Rumor"}, level = 30, class = "WARRIOR"}},
        lfg = {Morth = {role = "Tank", activity = "Run", at = now, expires = now + 1800}},
        rally = {map = 1413, x = 0.5, y = 0.5, zone = "Barrens", by = "Rumor", at = now},
        recruitRights = {knights = true, knightOff = {}, squireOn = {}},
        bounties = {b1 = {target = "Foe", placedAt = "2026-12-30", expiresOn = "2027-01-05", gold = 25}},
        councilNotes = {vigil = {{text = "Good work", author = "Rumor", at = now}}},
        events = {EV1 = {id = "EV1", title = "Raid", kind = "Raid", place = "Molten Core", organizer = "Rumor", startsAt = "2026-12-30 20:00", size = 40}},
        attendance = {EV1 = {startsAt = "2026-12-30 20:00", names = {morth = "Morth"}, present = {morth = true}}},
        guildHunts = {h1 = {from = now - 60, to = now + 600, place = "Barrens"}},
        petitions = {p1 = {character = "Vigil", questId = "UDL-I-0001", json = "{}"}},
        seals = {s1 = {json = "{}", sealers = {Rumor = true}}},
        wars = {w1 = {guild = "Foe", us = {total = 1, days = {}, members = {}, zones = {}}, them = {total = 0, days = {}, members = {}, zones = {}}}},
        carriedJudgments = {Initiate = {["UDL-I-0001"] = {status = "Verified"}}},
        sealsPrunedAt = now,
        ui = {accent = "gold", palette = "dark", skinCorner = 4, skinShadow = true, order = {pvp = {"warroom"}}, pins = {"roster"}},
        pve = {set = {["guild:raidloot"] = {v = 0, by = "Rumor", at = now}}},
    }
    local out, dropped = ns.mendSaved(db)
    check(dropped == 0, "valid saved data must have 0 dropped parts, got " .. tostring(dropped))
    check(out.avengers[1].by == "Morth" and out.bounties.b1.gold == 25 and out.ui.accent == "gold", "valid records preserved")
end)

-- 42. Reload round-trip through packRecords -> unpackRecords -> mendSaved.
runTest("reload_pack_unpack_mend_roundtrip", function()
    local c, G, ns, pe, env = freshRumor(false)
    local now = env.time()
    local orig = {
        sealsPrunedAt = now,
        carriedJudgments = {Initiate = {["UDL-I-0001"] = {status = "Verified"}}},
        ui = {order = {pvp = {"warroom"}}, pins = {"roster"}, accent = "gold"},
        bounties = {b1 = {target = "Foe", placedAt = "2026-12-30", expiresOn = "2027-01-05", gold = 15}},
    }
    local packed = ns.packRecords(orig)
    local unpacked = ns.unpackRecords(packed)
    local mended, dropped = ns.mendSaved(unpacked)
    check(dropped == 0, "clean round-trip must drop 0 parts, got " .. tostring(dropped))
    check(mended.sealsPrunedAt == now and mended.bounties.b1.gold == 15, "round-trip data intact")
end)

-- 43. Older save compatibility (sparse save lacking newer fields).
runTest("old_save_compatibility", function()
    local c, G, ns, pe, env = freshRumor(false)
    local oldSave = {
        ui = {scale = 1, textSize = 12, theme = "dark"},
        events = {EV1 = {id = "EV1", title = "Raid", kind = "Raid", place = "Molten Core", organizer = "Rumor", startsAt = "2026-12-30 20:00"}},
        bounties = {b1 = {target = "Foe", placedAt = "2026-12-01", expiresOn = "2026-12-10", gold = 5}},
        warHistory = {{outcome = "Victory", endedAt = env.time() - 86400}},
    }
    local mended, dropped = ns.mendSaved(oldSave)
    check(dropped == 0, "valid old save must have 0 dropped parts, got " .. tostring(dropped))
    check(mended.events.EV1 and mended.bounties.b1 and mended.warHistory[1], "old save entries preserved")
end)

-- 44. Peer message compatibility through ns.receive.
runTest("peer_message_compatibility", function()
    local c, G, ns, pe, env = freshRumor(false)
    local db = pe.db
    local now = env.time()
    local pvePayload = ns.toJson({schema = "udl.pve-set", version = 1, by = "Rumor", key = "soulsweek", value = 100, at = now})
    local k1 = ns.receive(db, pvePayload, "Rumor", "Rumor", pe.roster)
    check(k1 ~= nil and ns.pveNum(db, "soulsweek") == 100, "valid udl.pve-set accepted through ns.receive")
    local helperPayload = ns.buildHelper("Morth", true, now)
    local k2 = ns.receive(db, helperPayload, "Morth", "Rumor", pe.roster)
    check(k2 ~= nil and db.left and db.left.helpers and db.left.helpers.morth and db.left.helpers.morth.on == true, "valid udl.helper accepted through ns.receive")
end)

io.write(string.format("\n=== F1 check SUMMARY: %d passed, %d failed (total %d) ===\n", passed, failed, passed + failed))
if failed > 0 then os.exit(1) end
end)

_run_section("ui", function()
-- Panel and UI resilience checks (portable relative paths, strictly ASCII).
local h = assert(io.open("tests/addon/panel.lua", "rb"), "run from repo root")
local source = h:read("*a"):gsub("\r\n", "\n")
h:close()
local cut = assert(source:find("local vigil, morth, rumor = newClient", 1, true), "newClient cut point not found")
local newClient = assert(loadstring(source:sub(1, cut - 1) .. "return newClient"))()

local passed, failed = 0, {}
local function check(ok, msg)
    if not ok then error(msg or "assertion failed", 2) end
end
local function run(name, fn)
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
        io.write("[PASS] " .. name .. "\n")
    else
        failed[#failed + 1] = {name = name, err = tostring(err)}
        io.write("[FAIL] " .. name .. " -> " .. tostring(err) .. "\n")
    end
end
local function makeClient(name)
    local c = newClient(name or "Rumor")
    c.G = c.ns.panel
    c.db = c.ns.panelEnv.db
    c.frame = c.ns.panelEnv.frame
    return c
end
local function reloadSaved(ns, db)
    local packed = ns.packRecords(db)
    local copy = ns.unpackRecords(packed)
    return ns.mendSaved(copy)
end

-- 1. Setup restore and setup reset before the main window was ever opened (G.nav == nil)
run("setup_restore_and_reset_before_window_open", function()
    local c = makeClient("Rumor")
    local G, ns, db = c.G, c.ns, c.db
    ns.backupSettings(db, c.env.time() - 3600)
    G.nav = nil
    local okApply, errApply = pcall(G.apply)
    check(okApply, "G.apply crashed with nil G.nav: " .. tostring(errApply))
    local okRes, errRes = pcall(G.restoreSettingsBackup)
    check(okRes, "restoreSettingsBackup crashed with nil G.nav: " .. tostring(errRes))
    G.nav = nil
    local okReset, errReset = pcall(G.resetSetup)
    check(okReset, "resetSetup crashed with nil G.nav: " .. tostring(errReset))
end)

-- 2. Restoring a sparse older settings backup fills defaults, syncs shared settings, and survives reload
run("restore_settings_backup_defaults_and_shared_sync", function()
    local c = makeClient("Rumor")
    local G, ns, db = c.G, c.ns, c.db
    c.env.UDLBlackLedgerAccountDB = {shared = true, ui = {textSize = 12}}
    -- Sparse 0.285.0-style backup omitting scale, hidden, and notices
    db.settingsBackups = {{at = c.env.time() - 7200, ui = {textSize = 18}}}
    G.backupPick = 1
    c.env.SlashCmdList.UDLBLACKLEDGER()
    local ok, msg = pcall(G.restoreSettingsBackup)
    check(ok, "restoreSettingsBackup failed: " .. tostring(msg))
    check(type(db.ui.scale) == "number", "defaults did not restore db.ui.scale")
    check(type(db.ui.hidden) == "table", "defaults did not restore db.ui.hidden")
    check(type(db.ui.notices) == "table", "defaults did not restore db.ui.notices")
    local okLay, errLay = pcall(G.layout)
    check(okLay, "layout crashed after sparse backup restore: " .. tostring(errLay))
    check(not (G.netBad and G.netBad.window), "error net tripped after sparse backup restore")
    check(c.env.UDLBlackLedgerAccountDB.ui.textSize == 18, "shared account settings not synced on restore")
    local mended, dropped = reloadSaved(ns, db)
    check(dropped == 0 and mended.ui.textSize == 18 and type(mended.ui.scale) == "number", "restored backup did not survive reload")
end)

-- 3. Expired held after-fight answer clears without looping C_Timer.After(20)
run("expired_after_held_clears_without_timer_loop", function()
    local c = makeClient("Rumor")
    local G, ns, db = c.G, c.ns, c.db
    local timers = 0
    local origAfter = c.ns.panelEnv.C_Timer and c.ns.panelEnv.C_Timer.After
    c.ns.panelEnv.C_Timer = {After = function() timers = timers + 1 end}
    db.afterHeld = {
        pid = "Player-1-0001",
        place = "Arathi Basin",
        ended = G.serverNow() - ns.AFTER_WINDOW - 7200,
        well = 1,
        wrong = 1,
    }
    G.afterFlush()
    check(db.afterHeld == nil, "expired db.afterHeld was not cleared")
    check(timers == 0, "expired db.afterHeld scheduled retry timer: " .. tostring(timers))

    -- Fresh held answer inside normal window still posts and clears cleanly
    db.afterHeld = {
        pid = "Player-1-0001",
        place = "Warsong Gulch",
        ended = G.serverNow() - 120,
        well = 1,
        wrong = 1,
    }
    local res = G.afterFlush()
    check(type(res) == "string" and db.afterHeld == nil, "fresh db.afterHeld did not flush cleanly")
    if origAfter then c.ns.panelEnv.C_Timer.After = origAfter end
end)

-- 4. Leaving guild clears roster/myRank and hides open popups, while pending login keeps roster
run("leave_guild_clears_roster_and_popups_not_pending", function()
    local c = makeClient("Rumor")
    local G = c.G
    c.env.SlashCmdList.UDLBLACKLEDGER()
    G.showTrackerOptions("daily")
    G.pveBox({key = "locktest", title = "Lock test", line = "Line", rows = function() return {{text = "Row"}} end})
    G.layoutStart()
    check(G.trackerMenu and G.trackerMenu:IsShown(), "trackerMenu should be open before leave")
    check(G.box and G.box:IsShown(), "pveBox should be open before leave")
    check(G.layoutBar and G.layoutBar:IsShown(), "layoutBar should be open before leave")

    -- Pending state right after login (in guild, GetGuildInfo not ready yet): must NOT clear roster
    c.env.IsInGuild = function() return true end
    c.env.GetGuildInfo = function() return nil end
    check(G.guildState() == "pending", "expected pending guild state")
    c.event("GUILD_ROSTER_UPDATE")
    local pendingCount = 0
    for _ in pairs(c.ns.panelEnv.roster) do pendingCount = pendingCount + 1 end
    check(pendingCount > 0, "pending guild state must not clear roster")

    -- Locked state (left guild): MUST clear roster, myRank, frame, and open popups
    c.env.IsInGuild = function() return false end
    c.env.GetGuildInfo = function() return nil end
    check(G.guildState() == "locked", "expected locked guild state")
    c.event("PLAYER_GUILD_UPDATE")
    c.event("GUILD_ROSTER_UPDATE")
    local afterCount = 0
    for _ in pairs(c.ns.panelEnv.roster) do afterCount = afterCount + 1 end
    check(afterCount == 0, "roster not cleared after leaving guild: " .. tostring(afterCount))
    check(c.ns.panelEnv.myRank() == nil, "myRank still set after leaving guild")
    check(not c.frame:IsShown(), "main frame stayed open after leaving guild")
    check(not G.trackerMenu:IsShown(), "trackerMenu stayed open after leaving guild")
    check(not G.box:IsShown(), "pveBox stayed open after leaving guild")
    check(not (G.layoutBar and G.layoutBar:IsShown()) and not G.layoutOn, "layout mode stayed active after leaving guild")
end)

-- 5. G.payFill guards p.money:GetChecked() against throwing or unreadable values
run("pay_fill_guards_money_get_checked", function()
    local c = makeClient("Rumor")
    local G = c.G
    local filled = {}
    c.env.SendMailNameEditBox = {SetText = function(_, v) filled.name = v end}
    c.env.SendMailSubjectEditBox = {SetText = function(_, v) filled.subject = v end}
    c.env.SendMailMoneyGold = {SetText = function(_, v) filled.gold = v end}
    c.env.SendMailMoneySilver = {SetText = function() end}
    c.env.SendMailMoneyCopper = {SetText = function() end}
    c.env.SendMailSendMoneyButton = {
        GetChecked = function() error("protected widget read") end,
        Click = function() filled.clicked = true end,
    }
    G.payAt = true
    local ok, err = pcall(G.payFill, {hunter = "Vigil", enemy = "Shadowfoe", gold = 15, id = "B-1"})
    check(ok, "payFill crashed when money:GetChecked threw: " .. tostring(err))
    check(filled.name ~= nil and filled.gold == "15", "payFill did not fill mailbox fields")
end)

-- 6. G.itemPlace guards nil G.box
run("item_place_guards_nil_box", function()
    local c = makeClient("Rumor")
    local G = c.G
    G.box = nil
    local ok, err = pcall(G.itemShow, {item = "Ashkandi", id = 19364})
    check(ok, "itemShow crashed when G.box was nil: " .. tostring(err))
end)

-- 7. Corrupted table in db.ui.accent does not crash Settings -> Look
run("corrupted_accent_guarded_in_settings_look", function()
    local c = makeClient("Rumor")
    local G, db = c.G, c.db
    db.ui.accent = {bad = true}
    G.openView("settings")
    G.stGoto("Colors and shape")
    local ok, err = pcall(G.refreshSettings)
    check(ok, "refreshSettings crashed on non-string db.ui.accent: " .. tostring(err))
end)

-- 8. G.vwOffer, G.qpAsk, and G.qpYes guard nil courier cleanly without mutating state
run("pvp_offer_and_queue_partner_guard_nil_courier", function()
    local c = makeClient("Rumor")
    local G, ns, db = c.G, c.ns, c.db
    local origCourier = c.ns.panelEnv.courier
    c.ns.panelEnv.courier = nil

    -- G.vwOffer
    local vb = ns.vowBook(db)
    local groupCard
    for _, card in ipairs(ns.VOW_CARDS) do if not card.solo then groupCard = card.key; break end end
    vb.draft = {groupCard}
    local origMates = G.groupGuildmates
    G.groupGuildmates = function() return {"Vigil"} end
    local okV, errV = pcall(G.vwOffer)
    G.groupGuildmates = origMates
    check(not okV and tostring(errV):find("Not ready yet", 1, true), "vwOffer did not guard nil courier: " .. tostring(errV))

    -- G.qpAsk
    local qb = ns.queueBook(db)
    local now = G.serverNow()
    qb.mine = {bg = "Warsong Gulch", since = now - 60, at = now}
    qb.waits["vigil"] = {name = "Vigil", bg = "Warsong Gulch", since = now - 60, at = now}
    local okA, errA = pcall(G.qpAsk, "Vigil")
    check(not okA and tostring(errA):find("Not ready yet", 1, true), "qpAsk did not guard nil courier: " .. tostring(errA))
    check(qb.asked["vigil"] == nil, "qpAsk mutated b.asked when courier was nil")

    -- G.qpYes
    qb.asks["vigil"] = {by = "Vigil", bg = "Warsong Gulch", at = now}
    local okY, errY = pcall(G.qpYes, "Vigil")
    check(not okY and tostring(errY):find("Not ready yet", 1, true), "qpYes did not guard nil courier: " .. tostring(errY))
    check(qb.asks["vigil"] ~= nil, "qpYes cleared b.asks when courier was nil")

    c.ns.panelEnv.courier = origCourier
end)

-- 9. G.gearFlip and G.searchFlip guard nil db.ui.trackers
run("gear_flip_and_search_flip_guard_nil_trackers", function()
    local c = makeClient("Rumor")
    local G, db = c.G, c.db
    c.env.SlashCmdList.UDLBLACKLEDGER()
    db.ui.trackers = nil
    local okG, errG = pcall(G.gearFlip, {kind = "tracker", key = "daily", name = "Daily tasks"})
    check(okG, "gearFlip crashed with nil db.ui.trackers: " .. tostring(errG))
    db.ui.trackers = nil
    local okS, errS = pcall(G.searchFlip, {kind = "Tracker", key = "daily", text = "Daily tasks"})
    check(okS, "searchFlip crashed with nil db.ui.trackers: " .. tostring(errS))
end)

-- 10. G.questieQuest returns nil cleanly when G.questie() is nil
run("questie_quest_guards_nil_questie", function()
    local c = makeClient("Rumor")
    local G = c.G
    local orig = G.questie
    G.questie = function() return nil end
    local ok, val = pcall(G.questieQuest, 101, "name")
    G.questie = orig
    check(ok and val == nil, "questieQuest crashed when G.questie() returned nil: " .. tostring(val))
end)

io.write(string.format("\n=== 2 check.lua: %d passed, %d failed ===\n", passed, #failed))
if #failed > 0 then os.exit(1) end
end)

if _total_failures > 0 then
    error("Saved data resilience and nil-guard audit: " .. _total_failures .. " section(s) failed")
end
print("Saved data resilience and nil-guard audit: all sections passed.")
