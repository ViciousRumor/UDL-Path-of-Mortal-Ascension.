-- Upgrade and mixed-version compatibility regression suite for 0.290.0.
-- Verifies:
--   1. Updating from 0.289.0 saved data loses nothing and never double-pays Souls or bounties.
--   2. Mixed 0.289.0 and 0.290.0 members in one simulated guild interoperate cleanly.
--   3. Both addons declare 0.290.0 consistently.
-- Run from repo root: lua5.1 tests/addon/audit-0290-upgrade-compat.lua

local h = assert(io.open("tests/addon/panel.lua", "rb"), "run from repository root")
local src = h:read("*a"):gsub("\r\n", "\n")
h:close()
local cut = assert(src:find("local vigil, morth, rumor = newClient", 1, true), "panel client factory missing")
local newClient = assert(loadstring(src:sub(1, cut - 1) .. "return newClient"))()

local passed, failed = 0, 0
local function check(cond, msg)
    if not cond then error(msg or "assertion failed", 2) end
end
local function test(name, fn)
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
        print("[PASS] " .. name)
    else
        failed = failed + 1
        print("[FAIL] " .. name .. " -> " .. tostring(err))
    end
end

-- 1. Saved data from 0.289.0 survives upgrade + mendSaved + reload with zero lost records and zero double payments.
test("upgrade_from_0289_saved_data_no_loss_no_double_pay", function()
    local now = 1775000000
    local c = newClient("Vigil")
    local ns, G, db = c.ns, c.ns.panel, c.ns.panelEnv.db
    c.env.time = function() return now end
    c.env.GetServerTime = function() return now end

    -- Populate realistic 0.289.0 saved state.
    db.path = {
        id = "P-289-1",
        draftId = "P-289-1",
        member = "Vigil",
        rank = "Squire",
        mentor = "Morth",
        quests = {"q1", "q2", "q3"},
        mandatory = {"q1", "q2"},
        optional = {"q3"},
        status = "Approved",
        sealedAt = now - 86400,
    }
    db.souls = {
        total = 42,
        held = 42,
        owed = {
            ["upgrade|owed1"] = {n = 5, label = "Escort bonus", kind = "all", at = now - 3600},
        },
        log = {
            {at = now - 7200, amount = 10, why = "Kill"},
        },
        room = {day = ns.dayKey(now), n = {all = 10}},
    }
    local bWire = ns.buildBounty({placer = "Rumor", target = "Ironbane", gold = 15, reason = "Raid", today = "2026-04-01", clock = now - 1800, id = "B-289-1"})
    local bRec = ns.decode(bWire)
    db.bounties = {
        ["B-289-1"] = {
            id = "B-289-1",
            target = "Ironbane",
            placer = "Rumor",
            gold = 15,
            reason = "Raid",
            placedOn = "2026-04-01",
            expiresOn = "2026-04-08",
            placedAt = bRec.placedAt,
            updatedAt = bRec.updatedAt,
            status = "Open",
            json = bWire,
            claims = {},
        },
    }
    db.runs = {
        {place = "Deadmines", at = now - 5400, bosses = 5, players = {"Vigil", "Morth"}, guild = true},
    }
    db.talk = {
        people = {
            krag = {name = "Krag", class = "Warrior", level = 32, status = "New", recruiter = "Morth", added = now - 3600, changed = now - 3600},
        },
    }
    db.ui.textSize = 14
    db.ui.scale = 1.15
    db.ui.soulsOff = false
    db.ui.trackers = db.ui.trackers or {}
    db.ui.trackers.path = {shown = true, opts = {width = 300, text = 16, lines = 4}}

    -- Run saved-data repair as happens on login after upgrading from 0.289.0 -> 0.290.0.
    local mended = ns.mendSaved(db)
    check(db.path and db.path.draftId == "P-289-1", "0.289.0 approved Path must survive mendSaved")
    check(db.bounties and db.bounties["B-289-1"] and db.bounties["B-289-1"].gold == 15, "0.289.0 bounty must survive mendSaved")
    check(db.runs and #db.runs == 1 and db.runs[1].place == "Deadmines", "0.289.0 dungeon run must survive mendSaved")
    check(db.talk and db.talk.people and db.talk.people.krag and db.talk.people.krag.name == "Krag", "0.289.0 recruitment entry must survive mendSaved")
    check(db.ui.trackers.path and db.ui.trackers.path.opts and db.ui.trackers.path.opts.width == 300, "0.289.0 tracker custom opts must survive mendSaved")

    -- Settle owed Souls once, then settle again and reload: must pay once (+5 -> 47), never twice.
    if G.soulsSettle then G.soulsSettle() end
    local afterFirst = ns.souls(db).held
    check(afterFirst == 47, "owed 5 Souls must pay once when room is available (expected 47, got " .. tostring(afterFirst) .. ")")
    if G.soulsSettle then G.soulsSettle() end
    check(ns.souls(db).held == 47, "second settle must not double-pay Souls")

    -- Simulate login/reload with persisted saved table via packRecords/unpackRecords + mendSaved.
    local packed = assert(ns.packRecords(db))
    local restored = assert(ns.unpackRecords(packed))
    ns.mendSaved(restored)
    c.ns.panelEnv.db = restored
    check(ns.souls(restored).held == 47, "restored save keeps 47 Souls with no double payment")
    check(not (restored.souls and restored.souls.owed and restored.souls.owed["upgrade|owed1"]), "paid owed entry does not reappear after reload")
    check(restored.path and restored.path.draftId == "P-289-1", "Path survives reload after upgrade")
    check(restored.bounties and restored.bounties["B-289-1"], "bounty survives reload after upgrade")
end)

-- 2. Mixed 0.289.0 and 0.290.0 members in one guild interoperate cleanly.
test("mixed_0289_and_0290_guild_interoperability", function()
    local now = 1775100000
    local c = newClient("Rumor")
    local ns, db = c.ns, c.ns.panelEnv.db
    c.env.time = function() return now end
    c.env.GetServerTime = function() return now end

    local roster = {
        Rumor = {rank = "Inner Council", seat = "Arch Lich", level = 60, online = true, class = "WARLOCK", guid = "Player-1-0010"},
        ["Vigil Vance"] = {rank = "Squire", level = 60, online = true, class = "WARRIOR", guid = "Player-1-0011"},
        Morth = {rank = "Knight", level = 60, online = true, class = "ROGUE", guid = "Player-1-0012"},
    }

    -- Hello from a 0.289.0 peer is recorded cleanly and compared against 0.290.0.
    local hello289 = ns.buildHello("Morth", "0.289.0", "Rumor", {})
    local hk = ns.receive(db, hello289, "Morth", "Rumor", roster, now)
    check(hk ~= nil, "0.290.0 must accept hello packet from 0.289.0 member")
    local ver, cmp = ns.addonStatus(db, "Morth", "0.290.0")
    check(ver and tostring(ver):find("0.289.0", 1, true) and cmp and cmp < 0,
        "0.290.0 must recognize 0.289.0 peer as older: " .. tostring(ver) .. " cmp=" .. tostring(cmp))

    -- Two bounties placed in the same second on 0.290.0 keep unique IDs readable by 0.289.0.
    local wire1 = assert(ns.buildBounty({placer = "Rumor", target = "Ironbane", gold = 10, reason = "First", today = "2026-04-01", clock = now, db = db}))
    check(ns.receive(db, wire1, "Rumor", "Rumor", roster, "2026-04-01") == "bounty", "placer stores first bounty")
    local wire2 = assert(ns.buildBounty({placer = "Rumor", target = "Ashfang", gold = 12, reason = "Second", today = "2026-04-01", clock = now, db = db}))
    local dec1 = ns.decode(wire1)
    local dec2 = ns.decode(wire2)
    check(dec1 and dec2 and dec1.id and dec2.id and dec1.id ~= dec2.id, "two same-second bounties must have distinct IDs")

    local peerDb = {}
    local rk1 = ns.receive(peerDb, wire1, "Rumor", "Morth", roster, "2026-04-01")
    local rk2 = ns.receive(peerDb, wire2, "Rumor", "Morth", roster, "2026-04-01")
    check(rk1 == "bounty" and rk2 == "bounty", "peer receives both same-second bounties cleanly")
    check(peerDb.bounties[dec1.id] and peerDb.bounties[dec2.id], "peer keeps both same-second bounties")

    -- Legacy 0.289.0 sender using bare first name for unique two-word member Vigil Vance works cleanly.
    local lfgWire = ns.buildLfg("Vigil", "Dungeon", "Deadmines run", 30)
    local lk = ns.receive(db, lfgWire, "Vigil", "Rumor", roster, now)
    check(lk == "lfg", "0.290.0 accepts 0.289.0 bare-name LFG from unique two-word guildmate")

    -- Two-word recruit in Talk.lua works cleanly through ns.receive.
    local talkWire = ns.buildInterested({
        by = "Morth", name = "Thane Grim", class = "Warrior", level = 44,
        status = "New", recruiter = "", added = now, changed = now,
    })
    local tk = ns.receive(db, talkWire, "Morth", "Rumor", roster, now)
    check(tk == "interested", "0.290.0 accepts two-word recruit record through ns.receive")
end)

-- 3. Both TOCs declare 0.290.0 and Test Helper live warning references 0.290.0.
test("version_0290_consistent_across_both_addons", function()
    local function readAll(p)
        local f = assert(io.open(p, "rb"), "cannot open " .. p)
        local s = f:read("*a")
        f:close()
        return s
    end
    check(readAll("addon/UDLBlackLedger/UDLBlackLedger.toc"):find("## Version: 0.290.0", 1, true) ~= nil,
        "UDLBlackLedger.toc must declare 0.290.0")
    check(readAll("addon/UDLBlackLedgerTest/UDLBlackLedgerTest.toc"):find("## Version: 0.290.0", 1, true) ~= nil,
        "UDLBlackLedgerTest.toc must declare 0.290.0")
    check(readAll("addon/UDLBlackLedgerTest/Window.lua"):find("0.290.0", 1, true) ~= nil,
        "Test Helper Window.lua warning must reference 0.290.0")
    check(readAll("addon/UDLBlackLedger/CHANGELOG.md"):find("## 0.290.0", 1, true) ~= nil,
        "CHANGELOG.md must include 0.290.0 entry")
end)

print(("Summary: %d passed, %d failed"):format(passed, failed))
if failed > 0 then os.exit(1) end
