-- Fair play and incoming record validation audit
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

_run_section("pvp", function()
-- Builder D1 verification suite (14 checks: PvP, Frames, and Tally).
-- Strictly ASCII, synthetic names only, all wire messages routed through ns.receive.
-- Run from copy-4de54dc6 (expect 0 passed, 14 failed, exit 1) or clone repo (expect 14 passed, 0 failed, exit 0).

local h = assert(io.open("tests/addon/panel.lua", "rb"), "run from repo root containing tests/addon/panel.lua")
local source = h:read("*a"):gsub("\r\n", "\n")
h:close()
local cut = assert(source:find("local vigil, morth, rumor = newClient", 1, true), "cannot locate newClient cut point")
local newClient = assert(loadstring(source:sub(1, cut - 1) .. "return newClient"))()

local passed, failed = 0, {}
local function runTest(name, fn)
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
        io.write(string.format("[PASS] d1 :: %s\n", name))
    else
        failed[#failed + 1] = { name = name, err = tostring(err) }
        io.write(string.format("[FAIL] d1 :: %s -> %s\n", name, tostring(err)))
    end
end

local function makeClient(who)
    local c = newClient(who or "Rumor")
    c.pe = c.ns.panelEnv
    c.G = c.pe.G
    c.db = c.pe.db
    c.now = math.max(c.env.time(), c.env.GetServerTime and c.env.GetServerTime() or 0)
    return c
end

local function makeRoster()
    return {
        Rumor = { rank = "Inner Council", seat = "Arch Lich", level = 60, class = "Warlock", online = true },
        Morth = { rank = "Knight", level = 60, class = "Warrior", online = true },
        Vigil = { rank = "Squire", level = 60, class = "Rogue", online = true },
        Grave = { rank = "Knight", level = 60, class = "Priest", online = true },
        Bone = { rank = "Initiate", level = 55, class = "Hunter", online = true },
        Grim = { rank = "Recruit", level = 30, class = "Warrior", online = true },
    }
end

local function toJson(ns, v)
    local t = type(v)
    if t == "string" then return ns.quote(v) end
    if t == "number" then return tostring(v) end
    if t == "boolean" then return v and "true" or "false" end
    if t == "table" then
        if #v > 0 then
            local parts = {}
            for i = 1, #v do parts[i] = toJson(ns, v[i]) end
            return "[" .. table.concat(parts, ",") .. "]"
        end
        local keys, parts = {}, {}
        for k in pairs(v) do keys[#keys + 1] = k end
        table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
        for _, k in ipairs(keys) do
            parts[#parts + 1] = ns.quote(tostring(k)) .. ":" .. toJson(ns, v[k])
        end
        return "{" .. table.concat(parts, ",") .. "}"
    end
    return "null"
end

local function cloneSaved(ns, db)
    local packed = ns.packRecords(db)
    local copy = ns.unpackRecords(packed)
    return ns.mendSaved(copy)
end

-- 1. Empty-guild war kill of previously seen enemy: do not auto-count; Tag button works; cannot double-tag
runTest("war_tag_empty_guild_kill_of_seen_enemy", function()
    local c = makeClient("Rumor")
    local ns, db, roster, NOW = c.ns, c.db, makeRoster(), c.now
    ns.wars(db)["war-1"] = {
        id = "war-1", guild = "Ironclad", grievance = "Raid on Crossroads",
        goal = "kills", count = 10, ends = NOW + 7 * 86400, status = "Active",
        us = { total = 0, members = {}, zones = {}, days = {} },
        them = { total = 0, members = {}, zones = {}, days = {} },
        seen = {}, slain = {},
    }
    -- Seen earlier with guild Ironclad
    assert(ns.receive(db, ns.buildWarEvent("Vigil", "seen", "Skarlok", "Warrior", "Hillsbrad Foothills", NOW - 600, "Ironclad", {}, {}), "Vigil", "Rumor", roster))
    -- Kill arrives without guild info
    assert(ns.receive(db, ns.buildWarEvent("Vigil", "kill", "Skarlok", "Warrior", "Hillsbrad Foothills", NOW - 30, "", {}, {}), "Vigil", "Rumor", roster))
    local w = ns.warOn(db, "Ironclad")
    assert(w.us.total == 0, "empty-guild kill must not auto-count")
    -- Tag button sends udl.war-tag -> succeeds and counts once
    local kind, res = ns.receive(db, ns.buildWarTag("Vigil", "Skarlok", "Ironclad", "Hillsbrad Foothills", NOW), "Vigil", "Rumor", roster)
    assert(kind == "war-tag" and w.us.total == 1, "expected udl.war-tag to succeed: " .. tostring(kind) .. "/" .. tostring(res))
    -- Second tag for the same kill must be refused (already tagged)
    local k2 = ns.receive(db, ns.buildWarTag("Vigil", "Skarlok", "Ironclad", "Hillsbrad Foothills", NOW), "Vigil", "Rumor", roster)
    assert(k2 == nil, "already-tagged kill must not be taggable a second time")
    -- Reload preserves war score
    local db2 = cloneSaved(ns, db)
    assert(ns.warOn(db2, "Ironclad").us.total == 1, "war kill count must survive reload")
end)

-- 2. Duels and instance kills/deaths must not touch Blood Pacts, Vows, Warden saves, or Lure catches
runTest("bonds_ignore_duel_and_instance_events", function()
    local c = makeClient("Rumor")
    local ns, db, roster, NOW = c.ns, c.db, makeRoster(), c.now
    local b = ns.bonds(db)
    b.claims["grave"] = { to = "Rumor", since = NOW - 86400, at = NOW - 86400 }
    b.claims["rumor"] = { to = "Grave", since = NOW - 86400, at = NOW - 86400 }
    b.pairs["grave|rumor"] = { a = "Grave", b = "Rumor", since = NOW - 86400, kills = 5, streak = 3, best = 3, vows = 0 }
    -- Duel death must not break streak or open vow
    assert(ns.receive(db, ns.buildWarEvent("Rumor", "death", "DuelBuddy", "Rogue", "Durotar", NOW - 20, "Alliance", {}, { duel = 1 }), "Rumor", "Rumor", roster))
    local p = ns.pactOf(db, "Rumor")
    assert(p.streak == 3 and not p.vow, "duel death affected Blood Pact")
    -- Instance kill must not grow streak
    assert(ns.receive(db, ns.buildWarEvent("Grave", "kill", "DuelBuddy", "Rogue", "Scarlet Monastery", NOW - 15, "Alliance", {}, { inst = 1, pact = 1 }), "Grave", "Rumor", roster))
    assert(p.streak == 3 and p.kills == 5, "instance kill affected Blood Pact")
    -- Normal open-world pact kill still works
    assert(ns.receive(db, ns.buildWarEvent("Grave", "kill", "OpenFoe", "Rogue", "Hillsbrad Foothills", NOW - 10, "Alliance", {}, { pact = 1 }), "Grave", "Rumor", roster))
    assert(p.streak == 4, "normal open-world pact kill should still increment streak")
end)

-- 3. Former 24h Crownbearer (stored under r.name) confirms Crown frame; kept earnedTitle also confirms
runTest("frame_confirmed_former_crownbearer", function()
    local c = makeClient("Vigil")
    local ns, db, NOW = c.ns, c.db, c.now
    db.crown = {
        holder = nil,
        reigns = { { name = "Morth", from = NOW - 30 * 3600, to = NOW - 5 * 3600, how = "stolen" } },
    }
    assert(ns.frameConfirmed(db, "Morth", "crown", NOW) == true, "former 25h Crownbearer should confirm crown frame")
    -- Kept earnedTitle alone also confirms even after reign list is empty (and survives reload)
    local keptDb = {}
    ns.noteEarnedTitle(keptDb, "Morth", "Crownbearer")
    local db2 = cloneSaved(ns, keptDb)
    assert(ns.frameConfirmed(db2, "Morth", "crown", NOW) == true, "kept Crownbearer title should confirm crown frame")
end)

-- 4. Short 10s current Crown reign must NOT confirm Crown frame without 24h proof
runTest("frame_confirmed_crown_requires_24h", function()
    local c = makeClient("Vigil")
    local ns, db, NOW = c.ns, c.db, c.now
    db.crown = { holder = "Grim", since = NOW - 10, reigns = {} }
    assert(ns.frameConfirmed(db, "Grim", "crown", NOW) == false, "10s current Crown holder must not confirm crown frame")
end)

-- 5. Crypt frame confirmed for Raiser of the Court (and Rite Champion / Unbroken Chain)
runTest("frame_confirmed_crypt_for_raiser_of_the_court", function()
    local c = makeClient("Vigil")
    local ns, db, NOW = c.ns, c.db, c.now
    local p = ns.courtPlaces()[1]
    assert(p and p.name and #(p.bosses or {}) > 0)
    local court = ns.court(db)
    court[p.name] = {}
    for _, bname in ipairs(p.bosses) do
        court[p.name][bname] = { who = { "Morth", "Vigil" }, at = NOW - 100 }
    end
    assert(ns.courtMine(db, p, "Morth") == true)
    assert(ns.frameConfirmed(db, "Morth", "crypt", NOW) == true, "Raiser of the Court must confirm crypt frame")
    assert(ns.frameConfirmed(db, "Grim", "crypt", NOW) == false, "unearned member must not confirm crypt frame")
end)

-- 6. Tally: backdated multi-step climb is flagged; old reports still accepted; honest offline catch-up is NOT flagged
runTest("totals_backdated_climb_flagged_and_honest_catchup_clean", function()
    local c = makeClient("Rumor")
    local ns, db, roster, NOW = c.ns, c.db, makeRoster(), c.now
    -- Attack: 10 backdated steps arriving in 1 second
    for i = 0, 9 do
        local at = NOW - (9 - i) * 43200
        local val = (i + 1) * 3900
        local tj = toJson(ns, { schema = "udl.totals", version = 1, by = "Grim", favor = 0, target = 0, held = val, earned = val, at = at })
        assert(ns.receive(db, tj, "Grim", "Rumor", roster), "old-dated report must still be accepted")
    end
    local gm = ns.tallyBook(db).members["grim"]
    assert(gm and gm.jump ~= nil, "backdated multi-step climb must be flagged as jump")

    -- Honest offline catch-up (old 0.285/0.286 record from 24h ago, 1 new report +2500 Souls -> NOT flagged)
    ns.tallyBook(db).members["vigil"] = { name = "Vigil", held = 1000, earned = 1000, at = NOW - 86400, rxAt = NOW - 86400 }
    local honest = toJson(ns, { schema = "udl.totals", version = 1, by = "Vigil", favor = 0, target = 0, held = 3500, earned = 3500, at = NOW - 10 })
    assert(ns.receive(db, honest, "Vigil", "Rumor", roster))
    local vm = ns.tallyBook(db).members["vigil"]
    assert(vm and vm.jump == nil and vm.check == nil, "honest 24h offline catch-up must not be flagged")

    -- Old 0.285 save without rxAt field still works cleanly
    ns.tallyBook(db).members["bone"] = { name = "Bone", held = 500, earned = 500, at = NOW - 43200 }
    local oldPeer = toJson(ns, { schema = "udl.totals", version = 1, by = "Bone", favor = 0, target = 0, held = 1500, earned = 1500, at = NOW - 5 })
    assert(ns.receive(db, oldPeer, "Bone", "Rumor", roster))
    local bm = ns.tallyBook(db).members["bone"]
    assert(bm and bm.jump == nil and bm.rxAt ~= nil, "old save without rxAt should upgrade cleanly")
end)

-- 7. Duel ask validates class string bounds while accepting Anyone and known classes
runTest("duel_ask_bounds_class_string", function()
    local c = makeClient("Rumor")
    local ns, db, roster, NOW = c.ns, c.db, makeRoster(), c.now
    local bad = toJson(ns, { schema = "udl.duel-ask", version = 1, by = "Vigil", class = string.rep("X", 200), ["until"] = NOW + 600 })
    local kBad = ns.receive(db, bad, "Vigil", "Rumor", roster)
    assert(kBad == nil, "oversized class string in udl.duel-ask must be rejected")
    -- Honest 0.286/0.287 peer sends "Anyone" or "Warrior"
    local good = ns.buildDuelAsk("Vigil", "Warrior", 30, NOW)
    assert(ns.receive(db, good, "Vigil", "Rumor", roster) == "duel-ask", "valid Warrior duel ask must be accepted")
    local goodAny = ns.buildDuelAsk("Bone", "Anyone", 30, NOW)
    assert(ns.receive(db, goodAny, "Bone", "Rumor", roster) == "duel-ask", "valid Anyone duel ask must be accepted")
end)

-- 8. Tourney rejects missing/non-string name while preserving valid tourney & cancel
runTest("tourney_rejects_missing_name_preserves_cancel", function()
    local c = makeClient("Rumor")
    local ns, db, roster, NOW = c.ns, c.db, makeRoster(), c.now
    local bad = toJson(ns, { schema = "udl.tourney", version = 1, id = "T-BAD", by = "Morth", format = "single", bestOf = 1, at = NOW })
    local kBad = ns.receive(db, bad, "Morth", "Rumor", roster)
    assert(kBad == nil and not ns.tourneys(db)["T-BAD"], "udl.tourney missing name must be rejected")
    -- Valid tourney + cancel still works
    local good = toJson(ns, { schema = "udl.tourney", version = 1, id = "T-OK", by = "Morth", name = "Bone Cup", format = "single", bestOf = 1, at = NOW })
    assert(ns.receive(db, good, "Morth", "Rumor", roster) == "tourney")
    local cancel = toJson(ns, { schema = "udl.tourney-move", version = 1, id = "T-OK", by = "Rumor", kind = "cancel", at = NOW })
    assert(ns.receive(db, cancel, "Rumor", "Rumor", roster) == "tourney-move")
    assert(ns.tourneys(db)["T-OK"].state == "Cancelled", "cancel flow must stay intact")
end)

-- 9. Season set validates integer season, name, count (1..1000), and timestamp
runTest("season_set_validates_fields", function()
    local c = makeClient("Vigil")
    local ns, db, roster, NOW = c.ns, c.db, makeRoster(), c.now
    local cur = ns.season(NOW).n
    local badCount = toJson(ns, { schema = "udl.season-set", version = 1, by = "Rumor", season = cur, name = "Winter", goal = "kills", count = 0, at = NOW })
    assert(ns.receive(db, badCount, "Rumor", "Vigil", roster) == nil, "count=0 must be rejected")
    local badName = toJson(ns, { schema = "udl.season-set", version = 1, by = "Rumor", season = cur, name = "", goal = "kills", count = 50, at = NOW })
    assert(ns.receive(db, badName, "Rumor", "Vigil", roster) == nil, "empty season name must be rejected")
    local badFrac = toJson(ns, { schema = "udl.season-set", version = 1, by = "Rumor", season = cur + 0.5, name = "Winter", goal = "kills", count = 50, at = NOW })
    assert(ns.receive(db, badFrac, "Rumor", "Vigil", roster) == nil, "fractional season number must be rejected")
    local good = ns.buildSeasonSet("Rumor", cur, "Season of Ash", "kills", 100, NOW)
    assert(ns.receive(db, good, "Rumor", "Vigil", roster) == "season-set", "valid udl.season-set must be accepted")
end)

-- 10. Queue partner ask rejects mismatched battleground while accepting matching BG
runTest("queue_partner_rejects_mismatched_bg", function()
    local c = makeClient("Vigil")
    local ns, db, roster, NOW = c.ns, c.db, makeRoster(), c.now
    ns.queueBook(db).mine = { bg = "Warsong Gulch", since = NOW - 60 }
    local wrongBg = toJson(ns, { schema = "udl.queue-wait", version = 1, by = "Bone", kind = "ask", bg = "Arathi Basin", at = NOW })
    assert(ns.receive(db, wrongBg, "Bone", "Vigil", roster) == nil, "ask for different BG must be rejected")
    local rightBg = toJson(ns, { schema = "udl.queue-wait", version = 1, by = "Bone", kind = "ask", bg = "Warsong Gulch", at = NOW })
    assert(ns.receive(db, rightBg, "Bone", "Vigil", roster) == "queue-wait", "ask for matching BG must be accepted")
end)

-- 11. Hunted skull merge deduplicates realm-suffixed and duplicate skulls within one snapshot
runTest("hunted_skull_merge_dedup", function()
    local c = makeClient("Vigil")
    local ns, db, roster, NOW = c.ns, c.db, makeRoster(), c.now
    local h = ns.hunted(db)
    h.asked = NOW - 10
    h.latest = 0
    h.skulls = { { name = "Skarlok", at = NOW - 500, peak = 10, kills = 3, falls = 1 } }
    local snap = toJson(ns, {
        schema = "udl.hunted-ladder", version = 1, by = "Rumor", to = "Vigil", latest = NOW,
        foes = {},
        skulls = {
            { name = "Skarlok-Forever", at = NOW - 500, peak = 10, kills = 3, falls = 1 },
            { name = "Ironfoe", at = NOW - 400, peak = 8, kills = 2, falls = 1 },
            { name = "Ironfoe-Forever", at = NOW - 400, peak = 8, kills = 2, falls = 1 },
        },
    })
    assert(ns.receive(db, snap, "Rumor", "Vigil", roster) == "hunted-ladder")
    assert(#h.skulls == 2, "expected 2 unique skulls after dedup, got " .. tostring(#h.skulls))
end)

-- 12. City raid kill counter ignores empty enemy name
runTest("city_hear_rejects_empty_enemy", function()
    local c = makeClient("Rumor")
    local ns, db, NOW = c.ns, c.db, c.now
    local r = { kind = "kill", enemy = "", zone = "Stormwind City", city = ns.CITY_MATES }
    assert(ns.cityHear(db, r, NOW) == nil, "empty enemy name must not be counted in city raid")
    local rOk = { kind = "kill", enemy = "Skarlok", zone = "Stormwind City", city = ns.CITY_MATES }
    assert(ns.cityHear(db, rOk, NOW) == "counted", "named enemy must still count in city raid")
end)

-- 13. Crown status caps claimed weekly glory by actual reign time
runTest("crown_status_caps_glory_by_reign_time", function()
    local c = makeClient("Vigil")
    local ns, db, roster, NOW = c.ns, c.db, makeRoster(), c.now
    local cr = ns.crown(db)
    cr.holder = "Grim"
    cr.since = NOW - 60
    cr.reigns = {}
    local fake = toJson(ns, { schema = "udl.crown", version = 1, by = "Grim", kind = "status", zone = "Orgrimmar", glory = 10080, at = NOW })
    assert(ns.receive(db, fake, "Grim", "Vigil", roster) == "crown-status")
    local week = ns.weekKey(NOW)
    local stored = cr.glory[week] and cr.glory[week]["Grim"] or 0
    assert(stored <= 10, "1-minute Crown holder must not claim 10080 weekly glory (stored=" .. tostring(stored) .. ")")
end)

-- 14. Valor udl.avenged rejects timestamps more than 10 minutes ahead of now
runTest("avenged_rejects_future_timestamp", function()
    local c = makeClient("Vigil")
    local ns, db, roster, NOW = c.ns, c.db, makeRoster(), c.now
    local future = toJson(ns, { schema = "udl.avenged", version = 1, by = "Morth", to = "Vigil", enemy = "Skarlok", at = NOW + 3600 })
    assert(ns.receive(db, future, "Morth", "Vigil", roster) == nil, "udl.avenged 1 hour ahead must be refused")
    local good = ns.buildAvenged("Morth", "Vigil", "Skarlok", NOW - 30)
    assert(ns.receive(db, good, "Morth", "Vigil", roster) == "avenged", "valid udl.avenged must still be accepted")
end)

io.write(string.format("\n=== d1_check: %d passed, %d failed ===\n", passed, #failed))
for _, f in ipairs(failed) do
    io.write("  FAIL " .. f.name .. ": " .. f.err .. "\n")
end
os.exit(#failed == 0 and 0 or 1)
end)

_run_section("events", function()
-- 2 verification suite (strictly ASCII, synthetic names only)
-- Runs against the repo in the current working directory (copy-4de54dc6 or patched clone).

local h = assert(io.open("tests/addon/panel.lua", "rb"), "run from repo root containing tests/addon/panel.lua")
local source = h:read("*a"):gsub("\r\n", "\n")
h:close()
local cut = assert(source:find("local vigil, morth, rumor = newClient", 1, true), "cannot locate newClient cut point")
local newClient = assert(loadstring(source:sub(1, cut - 1) .. "return newClient"))()

local function cloneSaved(ns, db)
    local packed = ns.packRecords(db)
    local copy = ns.unpackRecords(packed)
    return ns.mendSaved(copy)
end

local passed, failed = 0, {}
local function check(ok, msg)
    if not ok then error(msg or "assertion failed", 2) end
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
end

local function setNow(c, ts)
    c.env.time = function() return ts end
    c.env.GetServerTime = function() return ts end
    c.env.GetTime = function() return ts end
end

local NOW = 1798761600 -- 2026-12-31 00:00:00 UTC

-- 1. After the fight: per-sender cap, cross-window single-vote dedup, zero saved names/IDs, reload & legacy save
test("after_fight_cap_dedup_and_privacy", function()
    local c = newClient("Vigil")
    setNow(c, NOW)
    local ns, db, roster = c.ns, c.ns.panelEnv.db, c.ns.panelEnv.roster
    -- Seed 5 real guild fights from Morth
    for i = 1, 5 do
        local j = ns.toJson({schema = "udl.after", version = 1, by = "Morth", at = NOW - 10,
            pid = "n:morth", place = "RealZone-" .. i, ended = NOW - 100, well = 1, wrong = 1})
        check(ns.receive(db, j, "Morth", "Vigil", roster) == "pve", "real fight " .. i .. " accepted")
    end
    -- One Recruit floods 80 fake fights
    for i = 1, 80 do
        local j = ns.toJson({schema = "udl.after", version = 1, by = "Bone", at = NOW,
            pid = "n:bone", place = "SpamZone-" .. i, ended = NOW + 299, well = 1, wrong = 2})
        ns.receive(db, j, "Bone", "Vigil", roster)
    end
    local realLeft = 0
    for _, e in pairs(db.pve.after or {}) do
        if type(e) == "table" and tostring(e.place):find("^RealZone%-") then realLeft = realLeft + 1 end
        -- Privacy invariant: no names or IDs anywhere in db.pve.after
        check(e.pid == nil and e.name == nil and e.by == nil, "no names or IDs saved in db.pve.after")
    end
    check(realLeft == 5, "all 5 real guild fights must survive single-member flood, got " .. realLeft)
    local wk = ns.afterWeek(db, NOW, 7)
    check(wk.n <= 20, "afterWeek must not be stuffed with 80 fake votes from one member, got " .. wk.n)

    -- Double-vote across T - 1200 and T + 1200 by one member
    local c2 = newClient("Rumor")
    setNow(c2, NOW + 2000)
    local ns2, db2, roster2 = c2.ns, c2.ns.panelEnv.db, c2.ns.panelEnv.roster
    local T = NOW
    local jA = ns2.toJson({schema = "udl.after", version = 1, by = "Bone", at = T - 1190,
        pid = "n:bone", place = "Arathi Basin", ended = T - 1200, well = 1, wrong = 2})
    local jB = ns2.toJson({schema = "udl.after", version = 1, by = "Bone", at = T + 1210,
        pid = "n:bone", place = "Arathi Basin", ended = T + 1200, well = 2, wrong = 3})
    ns2.receive(db2, jA, "Bone", "Rumor", roster2)
    ns2.receive(db2, jB, "Bone", "Rumor", roster2)
    local tally = ns2.afterTally(db2, "Arathi Basin", T)
    check(tally.n == 1, "one member voting at T-1200 and T+1200 must count once, got " .. tally.n)
    -- Reload preserves anonymous counts and blocks peer replay
    local rel = cloneSaved(ns2, db2)
    check(ns2.afterTally(rel, "Arathi Basin", T).n == 1, "reloaded after tally stays 1")
end)

-- 2. Guild Hunt list: Coming-only when signups known, never replaces Officer/maker result, unknown excluded from Chronicle
test("guild_hunt_list_authority_and_chronicle", function()
    local c = newClient("Vigil")
    setNow(c, NOW)
    local ns, db, roster = c.ns, c.ns.panelEnv.db, c.ns.panelEnv.roster
    local evId = "HUNT-REAL-1"
    local tFrom, tTo = NOW - 3600, NOW - 180
    db.events = {[evId] = {id = evId, organizer = "Rumor", kind = ns.HUNT_KIND, title = "Hillsbrad Hunt", place = "Hillsbrad Foothills",
        startsAt = "2026-12-30 23:00", ends = "2026-12-30 23:57", from = tFrom, to = tTo, size = 40}}
    db.signups = {[evId] = {
        vigil = {character = "Vigil", status = "Coming", signedAt = ns.timestamp(tFrom - 600)},
        bone = {character = "Bone", status = "Declined", signedAt = ns.timestamp(tFrom - 600)},
    }}
    -- Officer Rumor posts official result: 4 kills, 1 hunter
    local jRes = ns.toJson({schema = "udl.hunt-result", version = 1, id = evId, by = "Rumor", place = "Hillsbrad Foothills",
        title = "Hillsbrad Hunt", from = tFrom, to = tTo, at = NOW, kills = 4, hunters = 1, top = "Vigil:4"})
    check(ns.receive(db, jRes, "Rumor", "Vigil", roster) == "hunt", "official hunt-result accepted")
    -- Declined member Bone sends 150 fake kills via udl.hunt-list
    local parts = {}
    for i = 1, 150 do parts[i] = "Foe" .. i .. ":" .. (i * 10) end
    local jDeclined = ns.toJson({schema = "udl.hunt-list", version = 1, id = evId, by = "Bone", place = "Hillsbrad Foothills",
        title = "Hillsbrad Hunt", from = tFrom, to = tTo, at = NOW, list = table.concat(parts, ";")})
    local kDec = ns.receive(db, jDeclined, "Bone", "Vigil", roster)
    check(kDec == nil, "declined member hunt-list must be rejected, got " .. tostring(kDec))
    -- Even a signed-up member list cannot replace Officer official result
    local jSigned = ns.toJson({schema = "udl.hunt-list", version = 1, id = evId, by = "Vigil", place = "Hillsbrad Foothills",
        title = "Hillsbrad Hunt", from = tFrom, to = tTo, at = NOW, list = table.concat(parts, ";")})
    ns.receive(db, jSigned, "Vigil", "Vigil", roster)
    local kills = ns.huntScore(ns.hunts(db)[evId])
    check(kills == 4, "official hunt-result must not be replaced by hunt-list, got kills=" .. tostring(kills))
    -- Unknown hunt (not on Calendar, no official result) must never reach War Chronicle
    local jUnk = ns.toJson({schema = "udl.hunt-list", version = 1, id = "FAKE-HUNT-1", by = "Bone", place = "Ashenvale",
        title = "Fake", from = tFrom, to = tTo, at = NOW, list = "EnemyA:60;EnemyB:120"})
    ns.receive(db, jUnk, "Bone", "Vigil", roster)
    local chron = ns.huntChronicle(db, tFrom - 3600, NOW, NOW)
    for _, line in ipairs(chron) do
        check(not line:find("Ashenvale", 1, true), "unknown hunt must not reach War Chronicle: " .. line)
    end
end)

-- 3. Early hunt-result flood from non-authorities cannot evict genuine waiting result
test("early_hunt_result_flood_cap", function()
    local c = newClient("Vigil")
    setNow(c, NOW)
    local ns, db, roster = c.ns, c.ns.panelEnv.db, c.ns.panelEnv.roster
    for i = 1, 9 do
        roster["Flood" .. i] = {full = "Flood" .. i, display = "Flood" .. i, rank = "Squire", rankName = "Squire", index = 3, online = true}
    end
    -- Non-Officer organizer sends genuine early hunt-result before calendar event arrives
    local jReal = ns.toJson({schema = "udl.hunt-result", version = 1, id = "HUNT-ORG-1", by = "Flood9", place = "Hillsbrad Foothills",
        title = "Org Hunt", from = NOW - 3600, to = NOW - 60, at = NOW, kills = 8, hunters = 2, top = "Flood9:5;Vigil:3"})
    local k0 = ns.receive(db, jReal, "Flood9", "Vigil", roster)
    check(k0 == "hunt-waiting" and db.waitingHuntResults and db.waitingHuntResults["HUNT-ORG-1|flood9"] ~= nil, "early result queued")
    -- Flood 40 newer fake early results from 8 other Squires
    local seq = 1
    for i = 1, 8 do
        for k = 1, 5 do
            seq = seq + 1
            local who = "Flood" .. i
            local jFake = ns.toJson({schema = "udl.hunt-result", version = 1, id = "FAKE-" .. seq, by = who, place = "Hillsbrad Foothills",
                title = "Fake", from = NOW - 3600, to = NOW - 60, at = NOW + seq, kills = 1, hunters = 1, top = who .. ":1"})
            ns.receive(db, jFake, who, "Vigil", roster)
        end
    end
    check(db.waitingHuntResults["HUNT-ORG-1|flood9"] ~= nil, "genuine early hunt-result must not be evicted by flood")
    -- Reload preserves waitingHuntResults
    local rel = cloneSaved(ns, db)
    check(rel.waitingHuntResults and rel.waitingHuntResults["HUNT-ORG-1|flood9"] ~= nil, "waitingHuntResults survives reload")
end)

-- 4. Contest/Race held veto: 2 agreeing distinct persons (main+alt=1), organizer, or Officer
test("nights_held_veto_authority_and_alts", function()
    local c = newClient("Rumor")
    setNow(c, NOW)
    local ns, db, roster = c.ns, c.ns.panelEnv.db, c.ns.panelEnv.roster
    roster["BoneAlt"] = {full = "BoneAlt", display = "BoneAlt", rank = "Recruit", rankName = "Recruit", index = 5, online = true}
    db.hellos = {
        bone = {character = "Bone", main = "Bone", alts = {bonealt = true}},
        bonealt = {character = "BoneAlt", main = "Bone", alts = {}},
    }
    local evId = "EV-contest-1"
    local tFrom, tTo = NOW - 3600, NOW - 600
    db.events = {[evId] = {id = evId, organizer = "Morth", kind = ns.CONTEST_KIND, title = "Fish Contest", place = "Anywhere",
        startsAt = "2026-12-30 23:00", ends = "2026-12-30 23:50", from = tFrom, to = tTo, size = 40, count = "fish"}}
    db.signups = {[evId] = {
        vigil = {character = "Vigil", status = "Coming", signedAt = ns.timestamp(tFrom - 600)},
        bone = {character = "Bone", status = "Coming", signedAt = ns.timestamp(tFrom - 600)},
        bonealt = {character = "BoneAlt", status = "Coming", signedAt = ns.timestamp(tFrom - 600)},
        ghoul = {character = "Ghoul", status = "Coming", signedAt = ns.timestamp(tFrom - 600)},
        morth = {character = "Morth", status = "Coming", signedAt = ns.timestamp(tFrom - 600)},
        hollow = {character = "Hollow", status = "Coming", signedAt = ns.timestamp(tFrom - 600)},
    }}
    -- Vigil submits legitimate result (12 fish)
    local jRes = ns.toJson({schema = "udl.contest", version = 1, by = "Vigil", at = tTo + 5, event = evId, n = 12})
    check(ns.receive(db, jRes, "Vigil", "Rumor", roster) == "pve", "contest result accepted")
    local b = ns.pvePart(db, "contests")[evId]
    local tell = tTo + ns.NIGHT_SETTLE + 10
    -- Case A: single Recruit Bone sends conflicting held claim -> CANNOT hold up winner
    local jH1 = ns.toJson({schema = "udl.contest-held", version = 1, by = "Bone", at = tTo + 10, event = evId, since = tFrom, who = {"Vigil"}, v = {20000}})
    check(ns.receive(db, jH1, "Bone", "Rumor", roster) == "pve", "held 1 accepted")
    local ready1, sure1 = ns.nightReady(b, "Rumor", tell, tFrom, false, db)
    check(ready1 == true and sure1 == true, "single Recruit must not hold up winner (ready=" .. tostring(ready1) .. ", sure=" .. tostring(sure1) .. ")")
    -- Case B: Bone's linked Alt BoneAlt sends same claim -> still 1 person, CANNOT hold up winner
    local jH2 = ns.toJson({schema = "udl.contest-held", version = 1, by = "BoneAlt", at = tTo + 12, event = evId, since = tFrom, who = {"Vigil"}, v = {20000}})
    check(ns.receive(db, jH2, "BoneAlt", "Rumor", roster) == "pve", "held 2 accepted")
    local ready2, sure2 = ns.nightReady(b, "Rumor", tell, tFrom, false, db)
    check(ready2 == true and sure2 == true, "main plus linked alt count as one person and must not hold up winner")
    -- Case C: second distinct person Ghoul agrees -> DOES hold up winner
    local jH3 = ns.toJson({schema = "udl.contest-held", version = 1, by = "Ghoul", at = tTo + 14, event = evId, since = tFrom, who = {"Vigil"}, v = {20000}})
    check(ns.receive(db, jH3, "Ghoul", "Rumor", roster) == "pve", "held 3 accepted")
    local ready3, sure3 = ns.nightReady(b, "Rumor", tell, tFrom, false, db)
    check(ready3 == false and sure3 == false, "two distinct agreeing members must hold up winner")
    -- Case D: Organizer Morth alone DOES hold up winner (on fresh book)
    b.held = {}
    local jHOrg = ns.toJson({schema = "udl.contest-held", version = 1, by = "Morth", at = tTo + 16, event = evId, since = tFrom, who = {"Vigil"}, v = {20000}})
    check(ns.receive(db, jHOrg, "Morth", "Rumor", roster) == "pve", "organizer held accepted")
    local readyOrg, sureOrg = ns.nightReady(b, "Rumor", tell, tFrom, false, db)
    check(readyOrg == false and sureOrg == false, "organizer alone must hold up winner")
    -- Case E: Officer Hollow alone DOES hold up winner
    b.held = {}
    local jHOff = ns.toJson({schema = "udl.contest-held", version = 1, by = "Hollow", at = tTo + 18, event = evId, since = tFrom, who = {"Vigil"}, v = {20000}})
    check(ns.receive(db, jHOff, "Hollow", "Rumor", roster) == "pve", "officer held accepted")
    local readyOff, sureOff = ns.nightReady(b, "Rumor", tell, tFrom, false, db)
    check(readyOff == false and sureOff == false, "Officer alone must hold up winner")
end)

-- 5. Race Night together() time includes slower teammate who reached >= progress
test("race_together_disagreeing_progress_time", function()
    local c = newClient("Vigil")
    setNow(c, NOW)
    local ns, db, roster = c.ns, c.ns.panelEnv.db, c.ns.panelEnv.roster
    local evId = "EV-race-1"
    local evStart, evEnd = NOW - 1800, NOW + 1800
    db.events = {[evId] = {id = evId, organizer = "Rumor", kind = ns.RACE_KIND, title = "SFK Race", place = "Shadowfang Keep",
        startsAt = "2026-12-30 23:30", from = evStart, to = evEnd, size = 5}}
    db.signups = {[evId] = {
        vigil = {character = "Vigil", status = "Coming", signedAt = ns.timestamp(evStart - 600)},
        morth = {character = "Morth", status = "Coming", signedAt = ns.timestamp(evStart - 600)},
    }}
    local j1 = ns.toJson({schema = "udl.race-run", version = 1, by = "Vigil", at = NOW, event = evId, secs = 1200, n = 4, clear = 1, who = {"Vigil", "Morth"}})
    local j2 = ns.toJson({schema = "udl.race-run", version = 1, by = "Morth", at = NOW, event = evId, secs = 10, n = 3, clear = 0, who = {"Vigil", "Morth"}})
    check(ns.receive(db, j1, "Vigil", "Vigil", roster) == "pve", "race-run 1 accepted")
    check(ns.receive(db, j2, "Morth", "Vigil", roster) == "pve", "race-run 2 accepted")
    local b = ns.pvePart(db, "races")[evId]
    local teams = ns.raceTeams(b)
    check(#teams == 1, "one valid team")
    check(teams[1].n == 3 and teams[1].clear == false, "agreed progress is 3 bosses")
    check(teams[1].secs == 1200, "agreed time must include slower teammate who reached >= progress, got " .. tostring(teams[1].secs))
end)

-- 6. Race Night team.who only includes members corroborated by >= 2 reports
test("race_teams_who_corroboration", function()
    local c = newClient("Vigil")
    setNow(c, NOW)
    local ns, db, roster = c.ns, c.ns.panelEnv.db, c.ns.panelEnv.roster
    local evId = "EV-race-2"
    local evStart, evEnd = NOW - 1800, NOW + 1800
    db.events = {[evId] = {id = evId, organizer = "Rumor", kind = ns.RACE_KIND, title = "SFK Race 2", place = "Shadowfang Keep",
        startsAt = "2026-12-30 23:30", from = evStart, to = evEnd, size = 5}}
    db.signups = {[evId] = {
        vigil = {character = "Vigil", status = "Coming", signedAt = ns.timestamp(evStart - 600)},
        morth = {character = "Morth", status = "Coming", signedAt = ns.timestamp(evStart - 600)},
    }}
    local j1 = ns.toJson({schema = "udl.race-run", version = 1, by = "Vigil", at = NOW, event = evId, secs = 600, n = 4, clear = 1, who = {"Vigil", "Morth", "Bone"}})
    local j2 = ns.toJson({schema = "udl.race-run", version = 1, by = "Morth", at = NOW, event = evId, secs = 610, n = 4, clear = 1, who = {"Vigil", "Morth"}})
    check(ns.receive(db, j1, "Vigil", "Vigil", roster) == "pve", "race-run 1 accepted")
    check(ns.receive(db, j2, "Morth", "Vigil", roster) == "pve", "race-run 2 accepted")
    local b = ns.pvePart(db, "races")[evId]
    local teams = ns.raceTeams(b)
    check(#teams == 1, "one valid team")
    local hasBone = false
    for _, n in ipairs(teams[1].who) do if n == "Bone" then hasBone = true end end
    check(not hasBone and #teams[1].who == 2, "uncorroborated member Bone must not be in team.who")
end)

-- 7. Calendar post-start backdated withdrawal refused regardless of signedAt
test("calendar_post_start_backdated_withdrawal_refused", function()
    local c = newClient("Rumor")
    local evStart = NOW - 60
    setNow(c, NOW)
    local ns, db, roster = c.ns, c.ns.panelEnv.db, c.ns.panelEnv.roster
    local evId = "EV-race-wd"
    db.events = {[evId] = {id = evId, organizer = "Rumor", kind = ns.RACE_KIND, title = "Race", place = "Shadowfang Keep",
        startsAt = "2026-12-30 23:59", from = evStart, to = NOW + 3600, size = 5}}
    local jJoin = ns.toJson({schema = "udl.event-signup", version = 1, eventId = evId, character = "Bone",
        role = "Damage", status = "Coming", signedAt = ns.timestamp(evStart - 30)})
    check(ns.receive(db, jJoin, "Bone", "Rumor", roster) == "signup", "pre-start Coming signup accepted")
    -- After start (NOW > evStart), Bone sends Declined with backdated signedAt (evStart - 1)
    local jBack = ns.toJson({schema = "udl.event-signup", version = 1, eventId = evId, character = "Bone",
        role = "Damage", status = "Declined", signedAt = ns.timestamp(evStart - 1)})
    local k = ns.receive(db, jBack, "Bone", "Rumor", roster)
    check(k == nil and db.signups[evId].bone.status == "Coming",
        "post-start backdated withdrawal must be refused, got " .. tostring(k) .. " / " .. tostring(db.signups[evId].bone.status))
end)

-- 7. Calendar udl.event enforces id, title, place, and notes length bounds
test("calendar_event_field_bounds", function()
    local c = newClient("Vigil")
    setNow(c, NOW)
    local ns, db, roster = c.ns, c.ns.panelEnv.db, c.ns.panelEnv.roster
    local jBad = ns.toJson({schema = "udl.event", version = 1, id = string.rep("I", 120), organizer = "Rumor",
        kind = "Dungeon", title = string.rep("T", 200), place = string.rep("P", 150),
        startsAt = "2027-01-05 20:00", size = 5, notes = string.rep("N", 1000), updatedAt = ns.timestamp(NOW)})
    local kBad = ns.receive(db, jBad, "Rumor", "Vigil", roster)
    check(kBad == nil, "oversized udl.event must be rejected, got " .. tostring(kBad))
    -- Normal valid event still accepted
    local jGood = ns.buildEvent({id = "EV-ok-1", organizer = "Rumor", kind = "Dungeon", title = "SFK Run",
        place = "Shadowfang Keep", startsAt = "2027-01-05 20:00", size = 5, notes = "Bring potions", clock = NOW})
    check(ns.receive(db, jGood, "Rumor", "Vigil", roster) == "event", "valid udl.event accepted")
end)

-- 8. The Reaping same-timestamp replay cannot resurrect opted-out Leaderboard score
test("reap_same_timestamp_optout_not_resurrected", function()
    local c = newClient("Vigil")
    setNow(c, NOW)
    local ns, db, roster = c.ns, c.ns.panelEnv.db, c.ns.panelEnv.roster
    local wk = ns.weekKey(NOW)
    local jScore = ns.toJson({schema = "udl.reap", version = 1, by = "Rumor", at = NOW, week = wk, score = 15})
    local jOptOut = ns.toJson({schema = "udl.reap", version = 1, by = "Rumor", at = NOW, week = wk, score = 0})
    check(ns.receive(db, jScore, "Rumor", "Vigil", roster) == "pve", "score 15 accepted")
    check(#ns.reapBoard(db, NOW) == 1, "Rumor on board")
    check(ns.receive(db, jOptOut, "Rumor", "Vigil", roster) == "pve", "opt-out score 0 accepted")
    check(#ns.reapBoard(db, NOW) == 0, "Rumor removed from board")
    -- Replay earlier score=15 with same timestamp
    ns.receive(db, jScore, "Rumor", "Vigil", roster)
    check(#ns.reapBoard(db, NOW) == 0, "replayed score 15 at same timestamp must not resurrect opted-out score")
    -- Check PanelOwnTime G.reapShare bumps monotonic at
    local c2 = newClient("Rumor")
    setNow(c2, NOW)
    local ns2, G2, db2 = c2.ns, c2.ns.panel, c2.ns.panelEnv.db
    db2.ui.standings = true
    ns2.reaping(db2).week = {week = wk, score = 20}
    G2.reapShare(NOW, true)
    local at1 = ns2.reaping(db2).sent and ns2.reaping(db2).sent.at
    db2.ui.standings = false
    G2.reapShare(NOW, true)
    local at2 = ns2.reaping(db2).sent and ns2.reaping(db2).sent.at
    check(at1 and at2 and at2 > at1, "G.reapShare must bump monotonic timestamp on opt-out")
end)

-- 9. Rites ns.riteKeep syncs earned titles BEFORE per-leader cap eviction
test("rite_keep_syncs_titles_before_leader_eviction", function()
    local c = newClient("Vigil")
    setNow(c, NOW)
    local ns, db = c.ns, c.ns.panelEnv.db
    local r = ns.rites(db)
    local wk = ns.riteWeek(NOW)
    r.guild = {}
    -- RITE_LEADER_MOST - 1 newer plain runs by Morth
    for i = 1, ns.RITE_LEADER_MOST - 1 do
        r.guild[#r.guild + 1] = {id = "plain-" .. i, leader = "Morth", with = {"Morth", "Vigil", "Bone"},
            place = "Shadowfang Keep", cards = {"chain"}, kept = {"chain"}, minutes = 20, bosses = 4, at = NOW - i, week = wk}
    end
    -- 1 oldest qualifying Unbroken Chain run (5 kept cards, cleared, 0 deaths) at tail of Morth's cap
    r.guild[#r.guild + 1] = {id = "chain-5", leader = "Morth", with = {"Morth", "Vigil", "Bone"},
        place = "Shadowfang Keep", cards = {"chain", "flasks", "norest", "four", "reverse"},
        kept = {"chain", "flasks", "norest", "four", "reverse"}, deaths = 0, cleared = true, minutes = 20, bosses = 4, at = NOW - 5000, week = wk}
    -- Insert one more plain run by Morth, triggering per-leader eviction of chain-5
    ns.riteKeep(db, {id = "plain-new", leader = "Morth", with = {"Morth", "Vigil", "Bone"},
        place = "Shadowfang Keep", cards = {"chain"}, kept = {"chain"}, minutes = 20, bosses = 4, at = NOW, week = wk}, NOW)
    check(ns.titleConfirmed(db, "Morth", "Unbroken Chain", NOW) == true,
        "Unbroken Chain title must be snapshotted before per-leader eviction")
    local rel = cloneSaved(ns, db)
    check(ns.titleConfirmed(rel, "Morth", "Unbroken Chain", NOW) == true,
        "snapshotted title survives reload")
end)

-- 10. Zone of the week duplicate same-sender replay returns known
test("zone_week_duplicate_replay_returns_known", function()
    local c = newClient("Vigil")
    setNow(c, NOW)
    local ns, db, roster = c.ns, c.ns.panelEnv.db, c.ns.panelEnv.roster
    local wk = ns.resetWeekStart(NOW)
    local json = ns.toJson({schema = "udl.zone-week", version = 1, by = "Rumor", at = NOW, week = wk, range = 3, map = 1424, zone = "Hillsbrad Foothills"})
    local k1, info1 = ns.receive(db, json, "Rumor", "Vigil", roster)
    check(k1 == "pve" and info1.what == "new", "first zone-week is new")
    local k2, info2 = ns.receive(db, json, "Rumor", "Vigil", roster)
    check(k2 == "pve" and info2.what == "known", "duplicate zone-week replay must return known, got " .. tostring(info2 and info2.what))
end)

io.write(string.format("\nSUMMARY: %d passed, %d failed\n", passed, #failed))
os.exit(#failed == 0 and 0 or 1)
end)

_run_section("social", function()
-- Verification suite for Council, Social, Polls, Ads and Witness receivers
-- Strictly ASCII, synthetic names only, all wire messages routed through ns.receive.

local H = (function()
    local h = assert(io.open("tests/addon/panel.lua", "rb"), "cannot open tests/addon/panel.lua")
    local source = h:read("*a"):gsub("\r\n", "\n")
    h:close()
    local cut = assert(source:find("local vigil, morth, rumor = newClient", 1, true), "cannot locate newClient cut point")
    local newClient = assert(loadstring(source:sub(1, cut - 1) .. "return newClient"))()
    return {newClient = newClient}
end)()

local passed, failed = 0, {}
local function check(ok, msg)
    if not ok then error(msg or "assertion failed", 2) end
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
end

local function setNow(c, ts)
    c.env.time = function() return ts end
    c.env.GetServerTime = function() return ts end
    c.env.GetTime = function() return ts end
end

local function countMap(t)
    local n = 0
    for _ in pairs(t or {}) do n = n + 1 end
    return n
end

local NOW = 1798761600 -- 2026-12-31 00:00:00 UTC

-- 1. Recruit report and acknowledgement type and length validation
test("recruit_report_and_ack_validation", function()
    local c = H.newClient("Rumor")
    setNow(c, NOW)
    local ns, db, roster = c.ns, c.ns.panelEnv.db, c.ns.panelEnv.roster
    roster.RecruitA = {rank = "Recruit", class = "WARRIOR", level = 20}
    local actJson = ns.buildRecruitActivity({
        recruit = "RecruitA", knight = "Rumor", title = "Scout Barrens",
        objectives = "Explore Crossroads", proof = "Report back", now = NOW
    })
    local kind, id = ns.receive(db, actJson, "Rumor", "Rumor", roster)
    check(kind == "activity" and id, "activity should be accepted")

    -- Oversized report (>2000) and non-string report must be rejected
    local badRep1 = '{"schema":"udl.recruit-report","version":1,"id":' .. ns.quote(id)
        .. ',"recruit":"RecruitA","knight":"Rumor","report":' .. ns.quote(string.rep("x", 2500))
        .. ',"reportedAt":' .. ns.quote(ns.timestamp(NOW + 10)) .. '}'
    local badRep2 = '{"schema":"udl.recruit-report","version":1,"id":' .. ns.quote(id)
        .. ',"recruit":"RecruitA","knight":"Rumor","report":{"bad":1},"reportedAt":12345}'
    check(ns.receive(db, badRep1, "RecruitA", "Rumor", roster) == nil, "oversized recruit-report must be rejected")
    check(ns.receive(db, badRep2, "RecruitA", "Rumor", roster) == nil, "non-string recruit-report must be rejected")

    -- Valid peer report accepted
    local goodRep = ns.buildRecruitReport(actJson, "RecruitA", "Explored the Crossroads.", NOW + 20)
    check(ns.receive(db, goodRep, "RecruitA", "Rumor", roster) == "activity-report", "valid recruit-report must be accepted")

    -- Oversized ack note (>1000) and non-string acknowledgedAt must be rejected
    local badAck1 = '{"schema":"udl.recruit-ack","version":1,"id":' .. ns.quote(id)
        .. ',"recruit":"RecruitA","knight":"Rumor","note":' .. ns.quote(string.rep("n", 1200))
        .. ',"acknowledgedAt":' .. ns.quote(ns.timestamp(NOW + 30)) .. '}'
    local badAck2 = '{"schema":"udl.recruit-ack","version":1,"id":' .. ns.quote(id)
        .. ',"recruit":"RecruitA","knight":"Rumor","note":"ok","acknowledgedAt":999}'
    check(ns.receive(db, badAck1, "Rumor", "Rumor", roster) == nil, "oversized recruit-ack note must be rejected")
    check(ns.receive(db, badAck2, "Rumor", "Rumor", roster) == nil, "non-string acknowledgedAt must be rejected")

    -- Valid ack accepted; older ack does not overwrite newer ack
    local goodAck = ns.buildRecruitAck(actJson, "Rumor", "Well done.", NOW + 40)
    check(ns.receive(db, goodAck, "Rumor", "Rumor", roster) == "activity-ack", "valid recruit-ack must be accepted")
    local olderAck = ns.buildRecruitAck(actJson, "Rumor", "Stale note", NOW + 35)
    check(ns.receive(db, olderAck, "Rumor", "Rumor", roster) == "activity-ack", "older ack returns ack status")
    check(db.activities[id].ackNote == "Well done.", "older ack must not overwrite newer ack")
end)

-- 2. Recruitment lines unsealed vote table bounded and pruned
test("recruitment_lines_votes_bounded", function()
    local c = H.newClient("Vigil")
    setNow(c, NOW)
    local ns, db, roster = c.ns, c.ns.panelEnv.db, c.ns.panelEnv.roster
    -- Old save compatibility: pre-existing vote without .at field
    db.linesVotes = {["legacy-key"] = {json = "{}", sealers = {Rumor = "Officer"}}}

    for i = 1, 60 do
        local lines = {{channel = "General", topic = "Topic " .. i, text = "Recruiting line number " .. i .. " for Undead Lords."}}
        local j = ns.buildRecruitmentLines(lines, "Rumor", "REF-" .. i, NOW + i)
        local kind = ns.receive(db, j, "Rumor", "Vigil", roster)
        check(kind == "recruitment-lines-vote", "expected vote on unsealed lines " .. i)
    end
    local n = countMap(db.linesVotes)
    check(n <= 20, "db.linesVotes must be capped at 20, got " .. tostring(n))

    -- Adopting a newer sealed set prunes older pending votes
    local finalLines = {{channel = "General", topic = "Final", text = "Official recruitment line for Undead Lords."}}
    local finalJson = ns.buildRecruitmentLines(finalLines, "Lichvane", "REF-FINAL", NOW + 100)
    local kind = ns.receive(db, finalJson, "Lichvane", "Vigil", roster, true)
    check(kind == "recruitment-lines", "sealed recruitment lines must adopt")
    check(countMap(db.linesVotes) == 0, "stale linesVotes older than adopted lines must be pruned")
end)

-- 3. Newcomer record rejected on Squire even when named as mentor
test("newcomer_rejected_on_squire_even_when_named_mentor", function()
    local c = H.newClient("Vigil")
    setNow(c, NOW)
    local ns, db, roster = c.ns, c.ns.panelEnv.db, c.ns.panelEnv.roster
    roster.Vigil.rank = "Squire"
    roster.Bone = {rank = "Recruit", class = "ROGUE", level = 12}

    local j = ns.buildNewcomer("Bone", {days = 2}, "Vigil", NOW)
    local kind = ns.receive(db, j, "Bone", "Vigil", roster)
    check(kind == nil, "Squire named as mentor must not accept udl.newcomer, got " .. tostring(kind))
    check(not (db.left and db.left.members and db.left.members.bone), "Squire must not store newcomer record")

    -- Knight still accepts udl.newcomer normally
    local ck = H.newClient("Morth")
    setNow(ck, NOW)
    ck.ns.panelEnv.roster.Morth.rank = "Knight"
    ck.ns.panelEnv.roster.Bone = {rank = "Recruit", class = "ROGUE", level = 12}
    local kk = ck.ns.receive(ck.ns.panelEnv.db, j, "Bone", "Morth", ck.ns.panelEnv.roster)
    check(kk == "newcomer", "Knight must still accept udl.newcomer")
end)

-- 4. Witness answer rejects candidate's linked alt
test("witness_answer_rejects_linked_alt", function()
    local c = H.newClient("Rumor")
    setNow(c, NOW)
    local ns, db, roster = c.ns, c.ns.panelEnv.db, c.ns.panelEnv.roster
    roster.VigilAlt = {rank = "Squire", class = "MAGE", level = 60}
    roster.Grave = {rank = "Knight", class = "WARRIOR", level = 60}
    db.hellos = db.hellos or {}
    db.hellos.vigil = {character = "Vigil", alts = {vigilalt = true}}
    db.hellos.vigilalt = {character = "VigilAlt", main = "Vigil"}
    check(ns.sameName(ns.mainOf(db, "VigilAlt"), "Vigil"), "VigilAlt must resolve to Vigil")

    local altJson = '{"schema":"udl.witness-answer","version":1,"id":"DEED-99","member":"Vigil","witness":"VigilAlt","confirmed":true}'
    local kind = ns.receive(db, altJson, "VigilAlt", "Rumor", roster)
    check(kind == nil, "linked alt must not be accepted as witness, got " .. tostring(kind))
    check(not (db.witness and db.witness["vigil|DEED-99"] and db.witness["vigil|DEED-99"].VigilAlt), "alt witness must not be stored")

    -- Unrelated guildmate is still accepted
    local okJson = '{"schema":"udl.witness-answer","version":1,"id":"DEED-99","member":"Vigil","witness":"Grave","confirmed":true}'
    check(ns.receive(db, okJson, "Grave", "Rumor", roster) == "witness-answer", "unrelated witness must be accepted")
end)

-- 5. Active Sermon on cast member cannot be overwritten by another guild member
test("sermon_active_cast_member_not_overwritten", function()
    local c = H.newClient("Vigil")
    setNow(c, NOW)
    local ns, db, roster = c.ns, c.ns.panelEnv.db, c.ns.panelEnv.roster
    roster.Grave = {rank = "Squire", class = "WARRIOR", level = 60}

    local s1 = {
        id = "SRM-1", title = "Rite of Bone",
        cast = {"Rumor", "Vigil"},
        lines = {
            {part = 1, who = "Rumor", emote = false, text = "Hear the words."},
            {part = 2, who = "Vigil", emote = false, text = "We hear them."},
        }
    }
    local j1 = ns.buildSermonPart("Rumor", s1, "Vigil")
    check(ns.receive(db, j1, "Rumor", "Vigil", roster) == "sermon", "first Sermon should start")
    check(db.sermon and db.sermon.id == "SRM-1", "active Sermon stored")

    -- Another guild member tries to overwrite active Sermon on cast member
    local s2 = {
        id = "SRM-HIJACK", title = "Hijack",
        cast = {"Grave", "Vigil"},
        lines = {
            {part = 1, who = "Grave", emote = false, text = "Interrupting."},
            {part = 2, who = "Vigil", emote = false, text = "No."},
        }
    }
    local j2 = ns.buildSermonPart("Grave", s2, "Vigil")
    local kind = ns.receive(db, j2, "Grave", "Vigil", roster)
    check(kind == nil, "other member must not overwrite active cast Sermon, got " .. tostring(kind))
    check(db.sermon.id == "SRM-1", "original Sermon must remain intact")

    -- After Sermon expires (>3600s), a new Sermon can start
    setNow(c, NOW + 3700)
    check(ns.receive(db, j2, "Grave", "Vigil", roster) == "sermon", "expired Sermon may be replaced")
    check(db.sermon.id == "SRM-HIJACK", "new Sermon active after expiry")
end)

-- 6. Poll UTF-8 question and option length alignment
test("poll_utf8_question_length_alignment", function()
    local c = H.newClient("Rumor")
    setNow(c, NOW)
    local ns, db, roster = c.ns, c.ns.panelEnv.db, c.ns.panelEnv.roster
    -- 160 two-byte UTF-8 letters = 160 letters, 320 bytes
    local q = string.rep("\195\169", 160)
    local opt = string.rep("\195\169", 35) -- 35 letters, 70 bytes
    local json = ns.buildPoll({by = "Rumor", question = q, options = opt .. ", No", clock = NOW})
    local kind, why = ns.receive(db, json, "Rumor", "Rumor", roster)
    check(kind == "poll", "valid UTF-8 poll must be accepted, got " .. tostring(kind) .. " / " .. tostring(why))

    -- Over 200 letters must still be rejected
    local tooLong = '{"schema":"udl.poll","version":1,"id":"PL-long","question":' .. ns.quote(string.rep("a", 201))
        .. ',"options":["Yes","No"],"by":"Rumor","postedAt":' .. ns.quote(ns.timestamp(NOW)) .. ',"closed":false}'
    check(ns.receive(db, tooLong, "Rumor", "Rumor", roster) == nil, "question over 200 letters must be rejected")
end)

-- 7. Poll vote rejects fractional, out-of-range, and non-integer choices
test("poll_vote_rejects_fractional_choice", function()
    local c = H.newClient("Rumor")
    setNow(c, NOW)
    local ns, db, roster = c.ns, c.ns.panelEnv.db, c.ns.panelEnv.roster
    local pjson = ns.buildPoll({by = "Rumor", id = "PL-frac-1", question = "Pick one", options = "Alpha, Beta", clock = NOW})
    check(ns.receive(db, pjson, "Rumor", "Rumor", roster) == "poll", "poll created")
    local vjson = '{"schema":"udl.vote","version":1,"pollId":"PL-frac-1","voter":"Vigil","choice":1.5,"votedAt":"' .. ns.timestamp(NOW + 10) .. '"}'
    check(ns.receive(db, vjson, "Vigil", "Rumor", roster) == nil, "fractional vote 1.5 must be rejected")
    local v0 = '{"schema":"udl.vote","version":1,"pollId":"PL-unknown","voter":"Vigil","choice":0,"votedAt":"' .. ns.timestamp(NOW + 11) .. '"}'
    check(ns.receive(db, v0, "Vigil", "Rumor", roster) == nil, "choice 0 must be rejected even before poll arrives")
    local vOk = ns.buildVote("PL-frac-1", "Vigil", 2, NOW + 12)
    check(ns.receive(db, vOk, "Vigil", "Rumor", roster) == "vote", "integer vote 2 must be accepted")
end)

-- 8. Poll vote cast before close still counts if arriving within one day
test("poll_vote_before_close_accepted_within_day", function()
    local c = H.newClient("Rumor")
    setNow(c, NOW)
    local ns, db, roster = c.ns, c.ns.panelEnv.db, c.ns.panelEnv.roster
    roster.Grave = {rank = "Squire", class = "WARRIOR", level = 60}

    local openJ = ns.buildPoll({by = "Rumor", id = "PL-late-1", question = "Raid night?", options = "Fri, Sat", clock = NOW - 600})
    check(ns.receive(db, openJ, "Rumor", "Rumor", roster) == "poll", "poll opened")
    local closeJ = ns.closePoll(db.polls["PL-late-1"], NOW - 60)
    check(ns.receive(db, closeJ, "Rumor", "Rumor", roster) == "poll", "poll closed")

    -- Vote cast before close arrives 60 seconds after close (within 1 day): must be accepted
    local earlyVote = ns.buildVote("PL-late-1", "Vigil", 1, NOW - 120)
    local kind, why = ns.receive(db, earlyVote, "Vigil", "Rumor", roster)
    check(kind == "vote", "vote cast before close arriving within 1 day must be accepted, got " .. tostring(kind) .. " / " .. tostring(why))
    local counts, total = ns.pollResults(db, db.polls["PL-late-1"])
    check(total == 1 and counts[1] == 1, "vote cast before close must count in tally")

    -- Vote cast after close is refused
    local afterVote = ns.buildVote("PL-late-1", "Grave", 2, NOW - 10)
    check(ns.receive(db, afterVote, "Grave", "Rumor", roster) == nil, "vote cast after close must be refused")

    -- Vote cast before close arriving more than 1 day after close is refused
    setNow(c, NOW + 90000)
    local tooLateVote = ns.buildVote("PL-late-1", "Grave", 2, NOW - 180)
    check(ns.receive(db, tooLateVote, "Grave", "Rumor", roster) == nil, "vote arriving >1 day after close must be refused")
end)

-- 9. Past member, recruit reply, and ad-setup validate record.by while preserving Officer relays
test("past_reply_adsetup_validate_by_and_preserve_relay", function()
    local c = H.newClient("Rumor")
    setNow(c, NOW)
    local ns, db, roster = c.ns, c.ns.panelEnv.db, c.ns.panelEnv.roster
    roster.Morth = {rank = "Inner Council", seat = "Officer", class = "WARLOCK", level = 60}

    -- Live forged by = unknown non-guild name must be rejected
    local jPastBad = '{"schema":"udl.past-member","version":1,"by":"ZzzNotInGuild","name":"OldFriend","rank":"Knight","era":"Classic","status":"Back","at":' .. NOW .. '}'
    local jReplyBad = '{"schema":"udl.recruit-reply","version":1,"by":"ZzzNotInGuild","key":"ranks","text":"Hello","at":' .. NOW .. '}'
    local jAdBad = '{"schema":"udl.ad-setup","version":1,"what":"wait","minutes":20,"by":"ZzzNotInGuild","at":' .. NOW .. '}'
    check(ns.receive(db, jPastBad, "Morth", "Rumor", roster) == nil, "forged past-member by must be rejected")
    check(ns.receive(db, jReplyBad, "Morth", "Rumor", roster) == nil, "forged recruit-reply by must be rejected")
    check(ns.receive(db, jAdBad, "Morth", "Rumor", roster) == nil, "forged ad-setup by must be rejected")

    -- Legitimate relay by Morth of offline Officer Rumor (current Inner Council) must be accepted
    local jPastRelay = '{"schema":"udl.past-member","version":1,"by":"Rumor","name":"OldFriend","rank":"Knight","era":"Classic","status":"Back","at":' .. (NOW - 10) .. '}'
    local jReplyRelay = ns.buildReply("Rumor", "ranks", "Updated reply", NOW - 10)
    local jAdRelay = '{"schema":"udl.ad-setup","version":1,"what":"wait","minutes":25,"by":"Rumor","at":' .. (NOW - 10) .. '}'
    check(ns.receive(db, jPastRelay, "Morth", "Rumor", roster) == "past-member", "Officer relay of offline Officer past-member must succeed")
    check(ns.receive(db, jReplyRelay, "Morth", "Rumor", roster) == "recruit-reply", "Officer relay of offline Officer reply must succeed")
    check(ns.receive(db, jAdRelay, "Morth", "Rumor", roster) == "ad-setup", "Officer relay of offline Officer ad-setup must succeed")

    -- Legitimate catch-up relay of former Officer record (>5 min old) must also be accepted
    local jAdFormer = '{"schema":"udl.ad-setup","version":1,"what":"nights","on":1,"text":"Tue Thu 8 PM","by":"FormerBoss","at":' .. (NOW - 600) .. '}'
    check(ns.receive(db, jAdFormer, "Morth", "Rumor", roster) == "ad-setup", "former Officer catch-up relay of ad-setup must succeed")
    local jPastFormer = '{"schema":"udl.past-member","version":1,"by":"FormerBoss","name":"ElderOne","rank":"Knight","era":"Classic","status":"Back","at":' .. (NOW - 600) .. '}'
    check(ns.receive(db, jPastFormer, "Morth", "Rumor", roster) == "past-member", "Officer catch-up relay of former Officer past-member must succeed")
end)

-- 10. Death review answer validates text and tip
test("review_answer_validates_text_and_tip", function()
    local c = H.newClient("Vigil")
    setNow(c, NOW)
    local ns, db, roster = c.ns, c.ns.panelEnv.db, c.ns.panelEnv.roster
    local r = ns.reviews(db)
    r.mine["RV-vigil-1"] = {id = "RV-vigil-1", by = "Vigil", to = "Rumor", question = "How to live?", at = NOW - 100}

    local badMissing = '{"schema":"udl.review-answer","version":1,"id":"RV-vigil-1","by":"Rumor","to":"Vigil","at":' .. NOW .. '}'
    local badLong = '{"schema":"udl.review-answer","version":1,"id":"RV-vigil-1","by":"Rumor","to":"Vigil","text":' .. ns.quote(string.rep("a", 450)) .. ',"tip":"","at":' .. NOW .. '}'
    local badTip = '{"schema":"udl.review-answer","version":1,"id":"RV-vigil-1","by":"Rumor","to":"Vigil","text":"Use cooldowns.","tip":' .. ns.quote(string.rep("t", 150)) .. ',"at":' .. NOW .. '}'
    check(ns.receive(db, badMissing, "Rumor", "Vigil", roster) == nil, "missing text review-answer must be rejected")
    check(ns.receive(db, badLong, "Rumor", "Vigil", roster) == nil, "oversized text review-answer must be rejected")
    check(ns.receive(db, badTip, "Rumor", "Vigil", roster) == nil, "oversized tip review-answer must be rejected")
    check(r.mine["RV-vigil-1"].answer == nil, "answer must remain nil after malformed attempts")

    local good = ns.buildReviewAnswer("Rumor", r.mine["RV-vigil-1"], "Kick the frostbolt.", "Keep trinket ready.", NOW + 5)
    check(ns.receive(db, good, "Rumor", "Vigil", roster) == "review-answer", "valid review-answer must be accepted")
    check(r.mine["RV-vigil-1"].answer == "Kick the frostbolt.", "valid answer stored")
end)

-- 11. Vouch rejects unknown arbitrary place strings and accepts known dungeons/raids
test("vouch_validates_known_dungeon_or_raid_place", function()
    local c = H.newClient("Rumor")
    setNow(c, NOW)
    local ns, db, roster = c.ns, c.ns.panelEnv.db, c.ns.panelEnv.roster
    roster.Grave = {rank = "Squire", class = "WARRIOR", level = 60}

    local badVouch = '{"schema":"udl.vouch","version":1,"by":"Grave","at":' .. NOW .. ',"forName":"Vigil","role":"heal","place":"Totally Fake Place 999","on":true,"pid":"n:grave"}'
    check(ns.receive(db, badVouch, "Grave", "Rumor", roster) == nil, "unknown vouch place must be rejected")

    local goodDungeon = '{"schema":"udl.vouch","version":1,"by":"Grave","at":' .. (NOW + 1) .. ',"forName":"Vigil","role":"heal","place":"The Deadmines","on":true,"pid":"n:grave"}'
    local goodRaid = '{"schema":"udl.vouch","version":1,"by":"Grave","at":' .. (NOW + 2) .. ',"forName":"Vigil","role":"tank","place":"Onyxia\'s Lair","on":true,"pid":"n:grave"}'
    check(ns.receive(db, goodDungeon, "Grave", "Rumor", roster) == "pve", "known dungeon vouch must be accepted")
    check(ns.receive(db, goodRaid, "Grave", "Rumor", roster) == "pve", "known raid vouch must be accepted")
end)

-- 12. Reload and old 0.285.0 save compatibility
test("reload_and_old_save_compatibility", function()
    local c = H.newClient("Rumor")
    setNow(c, NOW)
    local ns, db, roster = c.ns, c.ns.panelEnv.db, c.ns.panelEnv.roster
    -- Simulate an old 0.285.0 save with minimal fields (no closedAt on old closed poll, no .at on linesVotes)
    db.polls = {
        ["PL-old"] = {id = "PL-old", question = "Old poll", options = {"Yes", "No"}, by = "Rumor", postedAt = "2026-01-01T00:00:00Z", closed = true}
    }
    db.linesVotes = {
        ["old-fp"] = {json = "{}", sealers = {Rumor = "Officer"}}
    }
    local lateOldVote = ns.buildVote("PL-old", "Vigil", 1, NOW - 100)
    check(ns.receive(db, lateOldVote, "Vigil", "Rumor", roster) == nil, "old closed poll without closedAt refuses late vote")
    local lines = {{channel = "General", topic = "New", text = "Fresh guild recruitment line for Undead Lords."}}
    local lj = ns.buildRecruitmentLines(lines, "Rumor", "REF-NEW", NOW)
    check(ns.receive(db, lj, "Rumor", "Rumor", roster) == "recruitment-lines-vote", "old linesVotes survives reload")
end)

io.write(string.format("\nSUMMARY: %d passed, %d failed\n", passed, #failed))
if #failed > 0 then os.exit(1) end
os.exit(0)
end)

_run_section("raids", function()
-- 4 verification checks (run with Set-Location to target repo root).
-- Routes all arriving records through ns.receive and uses synthetic names only.

local h = assert(io.open("tests/addon/panel.lua", "rb"), "run from repo root containing tests/addon/panel.lua")
local source = h:read("*a"):gsub("\r\n", "\n")
h:close()
local cut = assert(source:find("local vigil, morth, rumor = newClient", 1, true), "cannot locate newClient in panel.lua")
local newClient = assert(loadstring(source:sub(1, cut - 1) .. "return newClient"))()

local passed, failed = 0, {}
local function check(ok, msg)
    if not ok then error(msg or "assertion failed", 2) end
end

local function runTest(name, fn)
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
        io.write("[PASS] " .. name .. "\n")
    else
        failed[#failed + 1] = {name = name, err = tostring(err)}
        io.write("[FAIL] " .. name .. " -> " .. tostring(err) .. "\n")
    end
end

local function reloadDb(ns, db)
    local packed = ns.packRecords(db)
    local copy = ns.unpackRecords(packed)
    return ns.mendSaved(copy)
end

local function makeRoster()
    return {
        Grave = {rank = "Inner Council", seat = "Arch Lich", online = true},
        Rumor = {rank = "Inner Council", seat = "Officer", online = true},
        Morth = {rank = "Knight", online = true},
        Vigil = {rank = "Squire", online = true},
        Grim = {rank = "Squire", online = true},
        GrimAlt = {rank = "Squire", online = true},
        Hollow = {rank = "Squire", online = true},
        Bone = {rank = "Recruit", online = true},
    }
end

local function makeRaidEvent(evId, starts)
    return {
        id = evId, kind = "Raid", title = "Molten Core", place = "Molten Core",
        startsAt = starts, organizer = "Rumor", size = 20, updatedAt = "2026-12-30T10:00:00Z",
    }
end

-- 1. Keys: refuse dates more than 10 minutes ahead so later updates are not locked out.
local function test_keys_reject_future_timestamp()
    local c = newClient("Vigil")
    local ns = c.ns
    local now = c.env.time()
    local roster = makeRoster()
    local db = {}

    -- Future record (1 day ahead, within global 1-year guard) must be refused via ns.receive.
    local dayJson = ns.buildKeys("Morth", {mc = {done = true, count = 1, total = 1}}, {}, now + 86400)
    local kDay = ns.receive(db, dayJson, "Morth", "Vigil", roster)
    check(kDay == nil, "1-day-ahead udl.keys must be refused, got " .. tostring(kDay))

    -- Just over 10 minutes ahead (601s) must also be refused.
    local overJson = ns.buildKeys("Morth", {mc = {done = true, count = 1, total = 1}}, {}, now + 601)
    local kOver = ns.receive(db, overJson, "Morth", "Vigil", roster)
    check(kOver == nil, "udl.keys > 600s ahead must be refused, got " .. tostring(kOver))

    -- Legitimate update at real time (and slight clock skew <= 600s) must be accepted.
    local okJson = ns.buildKeys("Morth", {mc = {done = true, count = 1, total = 1}}, {}, now + 60)
    local kOk = ns.receive(db, okJson, "Morth", "Vigil", roster)
    check(kOk == "keys", "legitimate udl.keys must be accepted, got " .. tostring(kOk))
    check(db.keyBook and db.keyBook.members.Morth and db.keyBook.members.Morth.done.mc == true,
        "accepted udl.keys must store attunement")

    -- Slight clock skew (+300s) still accepted.
    local skewJson = ns.buildKeys("Morth", {mc = {done = true, count = 1, total = 1}, ony = {done = true, count = 1, total = 1}}, {}, now + 300)
    local kSkew = ns.receive(db, skewJson, "Morth", "Vigil", roster)
    check(kSkew == "keys", "slight skew (+300s) udl.keys must be accepted, got " .. tostring(kSkew))
    check(db.keyBook.members.Morth.done.ony == true, "skewed update must store ony")

    -- Legacy peer message without ids field + reload round-trip.
    local peerJson = '{"schema":"udl.keys","version":1,"by":"Hollow","done":"brd","near":"","locks":"","at":' .. (now - 10) .. '}'
    local kPeer = ns.receive(db, peerJson, "Hollow", "Vigil", roster)
    check(kPeer == "keys", "legacy peer udl.keys must be accepted, got " .. tostring(kPeer))

    local reloaded = reloadDb(ns, db)
    check(reloaded.keyBook and reloaded.keyBook.members.Morth and reloaded.keyBook.members.Morth.done.ony == true,
        "keys must survive reload")
    check(reloaded.keyBook.members.Hollow and reloaded.keyBook.members.Hollow.done.brd == true,
        "legacy peer keys must survive reload")
end

-- 2. Boss jobs: case-insensitive keying and dedup, including legacy mixed-case saves.
local function test_boss_jobs_case_insensitive_key()
    local c = newClient("Vigil")
    local ns = c.ns
    local now = c.env.time()
    local roster = makeRoster()
    local evId = "EV-JOBS-1"
    local starts = "2026-12-31 20:00"
    local db = {events = {[evId] = makeRaidEvent(evId, starts)}}

    local j1 = ns.toJson({
        schema = "udl.boss-jobs", version = 1, by = "Rumor", at = now - 20,
        event = evId, starts = starts, org = "Rumor", boss = "Ragnaros", jobs = "Vigil~Interrupt", n = 1,
    })
    local k1 = ns.receive(db, j1, "Rumor", "Vigil", roster)
    check(k1 == "pve", "first boss-jobs must be accepted, got " .. tostring(k1))

    local j2 = ns.toJson({
        schema = "udl.boss-jobs", version = 1, by = "Rumor", at = now - 10,
        event = evId, starts = starts, org = "Rumor", boss = "ragnaros", jobs = "Vigil~Kill the adds", n = 1,
    })
    local k2 = ns.receive(db, j2, "Rumor", "Vigil", roster)
    check(k2 == "pve", "updated lowercase boss-jobs must be accepted, got " .. tostring(k2))

    local count = 0
    for _ in pairs(ns.pvePart(db, "bossjobs")) do count = count + 1 end
    check(count == 1, "bossjobs must hold 1 deduplicated entry, got " .. tostring(count))
    check(ns.bossJob(db, evId, "Ragnaros", "Vigil") == "Kill the adds",
        "bossJob lookup must return updated job, got " .. tostring(ns.bossJob(db, evId, "Ragnaros", "Vigil")))

    -- Legacy mixed-case save entry must be cleaned up when a newer update arrives, and block older replays.
    local legacyDb = {
        events = {[evId] = makeRaidEvent(evId, starts)},
        pve = {bossjobs = {
            [evId .. "|Ragnaros"] = {event = evId, boss = "Ragnaros", jobs = {vigil = "Main tank"}, text = "Vigil~Main tank", by = "Rumor", at = now - 15},
        }},
    }
    local oldReplay = ns.toJson({
        schema = "udl.boss-jobs", version = 1, by = "Rumor", at = now - 25,
        event = evId, starts = starts, org = "Rumor", boss = "ragnaros", jobs = "Vigil~Old job", n = 1,
    })
    ns.receive(legacyDb, oldReplay, "Rumor", "Vigil", roster)
    local legCount = 0
    for _ in pairs(ns.pvePart(legacyDb, "bossjobs")) do legCount = legCount + 1 end
    check(legCount == 1, "older replay must not duplicate legacy mixed-case bossjobs entry, got " .. tostring(legCount))
    check(ns.bossJob(legacyDb, evId, "Ragnaros", "Vigil") == "Main tank",
        "older replay must not replace newer legacy entry")

    ns.receive(legacyDb, j2, "Rumor", "Vigil", roster)
    local postCount = 0
    for _ in pairs(ns.pvePart(legacyDb, "bossjobs")) do postCount = postCount + 1 end
    check(postCount == 1, "newer update must replace legacy mixed-case entry without leaving duplicate, got " .. tostring(postCount))
    check(ns.bossJob(legacyDb, evId, "Ragnaros", "Vigil") == "Kill the adds",
        "newer update must be returned after legacy migration")

    local reloaded = reloadDb(ns, legacyDb)
    check(ns.bossJob(reloaded, evId, "Ragnaros", "Vigil") == "Kill the adds",
        "bossJob must survive reload")
end

-- 3. Input bounds on udl.raid-plan, udl.raid-again, udl.buddy-ask, udl.raid-help, and udl.boss-resist.
local function test_raid_plan_again_buddy_resist_bounds()
    local c = newClient("Vigil")
    local ns = c.ns
    local now = c.env.time()
    local roster = makeRoster()
    local evId = "EV-PLAN-1"
    local starts = "2026-12-31 20:00"
    local db = {events = {[evId] = makeRaidEvent(evId, starts)}}

    -- udl.raid-plan: reject size 0, negative, > 40, fractional.
    for _, badSize in ipairs({0, -5, 41, 20.5}) do
        local badPlan = ns.toJson({
            schema = "udl.raid-plan", version = 1, by = "Rumor", at = now - 5,
            event = evId, title = "Molten Core", place = "Molten Core", starts = starts, org = "Rumor",
            size = badSize, raid = {"Vigil"}, bench = {}, will = {},
        })
        local k = ns.receive(db, badPlan, "Rumor", "Vigil", roster)
        check(k == nil, "udl.raid-plan with size=" .. tostring(badSize) .. " must be rejected, got " .. tostring(k))
    end
    check(ns.raidPlan(db, evId) == nil, "rejected raid-plan must not be stored")

    -- udl.raid-again: reject empty or oversized of.
    local badAgainLong = ns.toJson({
        schema = "udl.raid-again", version = 1, by = "Rumor", at = now - 5,
        event = evId, title = "Molten Core", place = "Molten Core", starts = starts, org = "Rumor",
        of = string.rep("X", 200), left = {"Ragnaros"}, who = {"Vigil"},
    })
    check(ns.receive(db, badAgainLong, "Rumor", "Vigil", roster) == nil, "oversized udl.raid-again of must be rejected")
    local badAgainEmpty = ns.toJson({
        schema = "udl.raid-again", version = 1, by = "Rumor", at = now - 5,
        event = evId, title = "Molten Core", place = "Molten Core", starts = starts, org = "Rumor",
        of = "", left = {"Ragnaros"}, who = {"Vigil"},
    })
    check(ns.receive(db, badAgainEmpty, "Rumor", "Vigil", roster) == nil, "empty udl.raid-again of must be rejected")

    -- udl.buddy-ask: reject empty event or blank title.
    local badBuddyEvent = ns.toJson({
        schema = "udl.buddy-ask", version = 1, by = "Bone", at = now - 5,
        event = "", title = "Molten Core", starts = starts,
    })
    check(ns.receive(db, badBuddyEvent, "Bone", "Vigil", roster) == nil, "udl.buddy-ask with empty event must be rejected")
    local badBuddyTitle = ns.toJson({
        schema = "udl.buddy-ask", version = 1, by = "Bone", at = now - 5,
        event = evId, title = "   ", starts = starts,
    })
    check(ns.receive(db, badBuddyTitle, "Bone", "Vigil", roster) == nil, "udl.buddy-ask with blank title must be rejected")

    -- udl.raid-help: reject empty event.
    local badHelp = ns.toJson({
        schema = "udl.raid-help", version = 1, by = "Morth", at = now - 5,
        event = "", yes = true,
    })
    check(ns.receive(db, badHelp, "Morth", "Vigil", roster) == nil, "udl.raid-help with empty event must be rejected")

    -- udl.boss-resist: reject blank boss name.
    local badResist = ns.toJson({
        schema = "udl.boss-resist", version = 1, by = "Rumor", at = now - 5,
        event = evId, starts = starts, org = "Rumor",
        needs = {{boss = "   ", school = "Fire", need = 150}},
    })
    check(ns.receive(db, badResist, "Rumor", "Vigil", roster) == nil, "udl.boss-resist with blank boss must be rejected")

    -- Valid records (matching honest peers) must all be accepted and survive reload.
    local okPlan = ns.toJson({
        schema = "udl.raid-plan", version = 1, by = "Rumor", at = now - 4,
        event = evId, title = "Molten Core", place = "Molten Core", starts = starts, org = "Rumor",
        size = 20, raid = {"Vigil", "Morth"}, bench = {}, will = {},
    })
    check(ns.receive(db, okPlan, "Rumor", "Vigil", roster) == "pve", "valid udl.raid-plan must be accepted")

    local okAgain = ns.toJson({
        schema = "udl.raid-again", version = 1, by = "Rumor", at = now - 4,
        event = evId, title = "Molten Core", place = "Molten Core", starts = starts, org = "Rumor",
        of = "EV-PRIOR-1", left = {"Ragnaros"}, who = {"Vigil"},
    })
    check(ns.receive(db, okAgain, "Rumor", "Vigil", roster) == "pve", "valid udl.raid-again must be accepted")

    local okBuddy = ns.toJson({
        schema = "udl.buddy-ask", version = 1, by = "Bone", at = now - 4,
        event = evId, title = "Molten Core", starts = starts,
    })
    check(ns.receive(db, okBuddy, "Bone", "Vigil", roster) == "pve", "valid udl.buddy-ask must be accepted")

    local okHelp = ns.toJson({
        schema = "udl.raid-help", version = 1, by = "Morth", at = now - 4,
        event = evId, yes = true,
    })
    check(ns.receive(db, okHelp, "Morth", "Vigil", roster) == "pve", "valid udl.raid-help must be accepted")

    local okResist = ns.toJson({
        schema = "udl.boss-resist", version = 1, by = "Rumor", at = now - 4,
        event = evId, starts = starts, org = "Rumor",
        needs = {{boss = "Ragnaros", school = "Fire", need = 150}},
    })
    check(ns.receive(db, okResist, "Rumor", "Vigil", roster) == "pve", "valid udl.boss-resist must be accepted")

    local reloaded = reloadDb(ns, db)
    check(ns.raidPlan(reloaded, evId) and ns.raidPlan(reloaded, evId).size == 20, "raid-plan must survive reload")
    check(ns.resistFor(reloaded, evId, "Ragnaros") and ns.resistFor(reloaded, evId, "Ragnaros").need == 150,
        "boss-resist must survive reload")
end

-- 4. Main and linked alt count as one person for Oracle, Draft, and Soft Reserve refusal consensus.
local function test_refusal_agreed_main_and_alt_one_person()
    local c = newClient("Vigil")
    local ns = c.ns
    local now = c.env.time()
    local roster = makeRoster()

    -- Link GrimAlt as a confirmed alt of Grim.
    local db = {
        hellos = {
            grim = {character = "Grim", alts = {grimalt = true}},
            grimalt = {character = "GrimAlt", main = "Grim"},
        },
    }
    check(ns.mainOf(db, "GrimAlt") == "Grim", "fixture check: GrimAlt main must be Grim")

    -- (A) Soft Reserve refusal via ns.receive (udl.reserve-refusal).
    local evId = "EV-SR-1"
    local starts = "2026-12-28 18:00"
    local resWhen = "2026-12-28 17:00"
    local seenLate = "2026-12-30 18:00"
    local oldRealmWhen = ns.realmWhen
    ns.realmWhen = function() return "2026-12-30 19:00" end

    local ruleJson = ns.toJson({
        schema = "udl.raid-rule", version = 1, by = "Rumor", at = now - 5000,
        event = evId, rule = "sr", n = 1, bonus = 10, when = "2026-12-30 12:00",
        starts = starts, title = "Molten Core", place = "Molten Core", org = "Rumor",
    })
    check(ns.receive(db, ruleJson, "Rumor", "Vigil", roster) == "pve", "raid-rule setup failed")

    local srRef1 = ns.toJson({
        schema = "udl.reserve-refusal", version = 1, by = "Grim", at = now - 10,
        subject = "Vigil", event = evId, starts = starts, reservedAt = now - 4000,
        when = resWhen, seen = seenLate,
    })
    local _, info1 = ns.receive(db, srRef1, "Grim", "Vigil", roster)
    check(type(info1) == "table" and info1.what == "pending", "first SR refusal from Grim must be pending")

    local srRefAlt = ns.toJson({
        schema = "udl.reserve-refusal", version = 1, by = "GrimAlt", at = now - 9,
        subject = "Vigil", event = evId, starts = starts, reservedAt = now - 4000,
        when = resWhen, seen = seenLate,
    })
    local _, infoAlt = ns.receive(db, srRefAlt, "GrimAlt", "Vigil", roster)
    check(type(infoAlt) == "table" and infoAlt.what == "pending",
        "linked alt GrimAlt must NOT confirm Grim's SR refusal, got " .. tostring(infoAlt and infoAlt.what))
    check(ns.pvePart(db, "reserveRefusals")[evId].vigil == nil,
        "SR refusal must not be committed by main + alt")

    local srRefOther = ns.toJson({
        schema = "udl.reserve-refusal", version = 1, by = "Hollow", at = now - 8,
        subject = "Vigil", event = evId, starts = starts, reservedAt = now - 4000,
        when = resWhen, seen = seenLate,
    })
    local _, infoOther = ns.receive(db, srRefOther, "Hollow", "Vigil", roster)
    check(type(infoOther) == "table" and infoOther.what == "new",
        "distinct witness Hollow must confirm SR refusal, got " .. tostring(infoOther and infoOther.what))
    check(ns.pvePart(db, "reserveRefusals")[evId].vigil ~= nil, "SR refusal must be committed after second person")

    ns.realmWhen = oldRealmWhen

    -- (B) Oracle stake refusal via ns.receive (udl.bonegame kind=refusal).
    local pAt = now - 4 * 86400
    local pCloses = now + 2 * 86400
    local propJson = ns.buildGame("Rumor", "prophecy", {
        id = "PROP-ALT-1", type = "ask", subject = "Will the boss fall?", closes = pCloses,
    }, pAt)
    check(ns.receive(db, propJson, "Rumor", "Vigil", roster) == "game-prophecy", "prophecy setup failed")
    local p = db.games.oracle["PROP-ALT-1"]
    local stakeAt = pAt + 3600
    p.stakes.Vigil = {side = "yes", souls = 10, mult = 130, at = stakeAt}

    local oRef1 = ns.toJson({
        schema = "udl.bonegame", version = 1, kind = "refusal", by = "Grim", at = now - 10,
        id = "PROP-ALT-1", subject = "Vigil", stakedAt = stakeAt, side = "yes", souls = 10,
    })
    check(ns.receive(db, oRef1, "Grim", "Vigil", roster) == "game-none", "first Oracle refusal must be pending")

    local oRefAlt = ns.toJson({
        schema = "udl.bonegame", version = 1, kind = "refusal", by = "GrimAlt", at = now - 9,
        id = "PROP-ALT-1", subject = "Vigil", stakedAt = stakeAt, side = "yes", souls = 10,
    })
    local kOAlt = ns.receive(db, oRefAlt, "GrimAlt", "Vigil", roster)
    check(kOAlt == "game-none", "linked alt must NOT confirm Oracle refusal, got " .. tostring(kOAlt))
    check(p.stakes.Vigil ~= nil, "Oracle stake must stay intact after main + alt")

    local oRefOther = ns.toJson({
        schema = "udl.bonegame", version = 1, kind = "refusal", by = "Hollow", at = now - 8,
        id = "PROP-ALT-1", subject = "Vigil", stakedAt = stakeAt, side = "yes", souls = 10,
    })
    local kOOther = ns.receive(db, oRefOther, "Hollow", "Vigil", roster)
    check(kOOther == "game-refusal", "distinct witness Hollow must confirm Oracle refusal, got " .. tostring(kOOther))
    check(p.stakes.Vigil == nil, "Oracle stake must be removed after second person")

    -- (C) Draft pick refusal via ns.receive (udl.bonegame kind=pick-refusal).
    local week = ns.mondayWeek(now) - 1
    local pickAt = ns.mondayStart(week) + 3600
    local d = ns.draftOf(db, week)
    d.teams.Vigil = {picks = {"Morth"}, at = pickAt, pickAt = {Morth = pickAt}}

    local dRef1 = ns.toJson({
        schema = "udl.bonegame", version = 1, kind = "pick-refusal", by = "Grim", at = now - 10,
        week = week, subject = "Vigil", pick = "Morth", pickedAt = pickAt,
    })
    check(ns.receive(db, dRef1, "Grim", "Vigil", roster) == "game-none", "first Draft pick-refusal must be pending")

    local dRefAlt = ns.toJson({
        schema = "udl.bonegame", version = 1, kind = "pick-refusal", by = "GrimAlt", at = now - 9,
        week = week, subject = "Vigil", pick = "Morth", pickedAt = pickAt,
    })
    local kDAlt = ns.receive(db, dRefAlt, "GrimAlt", "Vigil", roster)
    check(kDAlt == "game-none", "linked alt must NOT confirm Draft pick-refusal, got " .. tostring(kDAlt))
    check(d.teams.Vigil and #d.teams.Vigil.picks == 1, "Draft pick must stay intact after main + alt")

    local dRefOther = ns.toJson({
        schema = "udl.bonegame", version = 1, kind = "pick-refusal", by = "Hollow", at = now - 8,
        week = week, subject = "Vigil", pick = "Morth", pickedAt = pickAt,
    })
    local kDOther = ns.receive(db, dRefOther, "Hollow", "Vigil", roster)
    check(kDOther == "game-pick-refused", "distinct witness Hollow must confirm Draft pick-refusal, got " .. tostring(kDOther))
    check(d.teams.Vigil == nil, "Draft pick must be removed after second person")

    -- Reload persistence check.
    local reloaded = reloadDb(ns, db)
    check(ns.pvePart(reloaded, "reserveRefusals")[evId].vigil ~= nil, "SR refusal must survive reload")
    check(reloaded.games.oracle["PROP-ALT-1"].refused and reloaded.games.oracle["PROP-ALT-1"].refused.Vigil ~= nil,
        "Oracle refusal must survive reload")
    check(ns.pickRefused(ns.draftOf(reloaded, week), "Vigil", "Morth", pickAt),
        "Draft pick-refusal must survive reload")
end

runTest("test_keys_reject_future_timestamp", test_keys_reject_future_timestamp)
runTest("test_boss_jobs_case_insensitive_key", test_boss_jobs_case_insensitive_key)
runTest("test_raid_plan_again_buddy_resist_bounds", test_raid_plan_again_buddy_resist_bounds)
runTest("test_refusal_agreed_main_and_alt_one_person", test_refusal_agreed_main_and_alt_one_person)

io.write(string.format("SUMMARY: %d passed, %d failed\n", passed, #failed))
if #failed > 0 then os.exit(1) end
end)

if _total_failures > 0 then
    error("Fair play and incoming record validation audit: " .. _total_failures .. " section(s) failed")
end
print("Fair play and incoming record validation audit: all sections passed.")
