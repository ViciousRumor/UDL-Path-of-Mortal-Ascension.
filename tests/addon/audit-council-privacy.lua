-- Regression audit for Epic re-offering after rejection, closing concerns and limit feedback,
-- Officer-only Gatekeeper enforcement, anonymous bounded After-the-fight tallies, and durable earned titles.

local h = assert(io.open("tests/addon/panel.lua", "rb"))
local source = h:read("*a"):gsub("\r\n", "\n")
h:close()
local cut = assert(source:find("local vigil, morth, rumor = newClient", 1, true))
local newClient = assert(loadstring(source:sub(1, cut - 1) .. "return newClient"))()

local failures = {}
local passed = 0

local function check(ok, msg)
    if not ok then error(msg, 2) end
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

local panel = newClient("Rumor")

-- 1. Rejected Epic Quest final offering allows Squire to offer again; chapters stay approved, earlier judgment kept, new offering needs its own seals
runCheck("epic_reoffer_after_rejected_final_offering", function()
    local ns = panel.ns
    local T0 = 1800000000
    local crew = {
        Grave = {rank = "Inner Council", seat = "Arch Lich"},
        Rumor = {rank = "Inner Council", seat = "Officer"},
        Kell = {rank = "Inner Council", seat = "Officer"},
        Morth = {rank = "Knight"},
        Vigil = {rank = "Squire"},
    }
    local cust = {schema = "udl.epic-customization", version = 1, draftId = "bl-epic-1", character = "Vigil", mentor = "Morth"}
    local function mkReview(status, at)
        return {role = "Inner Council", reviewer = "Rumor", reference = "ref", notes = status, recordedAt = ns.timestamp(at)}
    end
    local approved = ns.toJson({schema = "udl.epic-review", version = 1, status = "Approved", favorAwarded = false, review = mkReview("Approved", T0), customization = cust})
    local offer1 = {schema = "udl.epic-petition", version = 1, character = "Vigil", evidence = "first try", review = ns.decode(approved)}
    local offer2 = {schema = "udl.epic-petition", version = 1, character = "Vigil", evidence = "second try with full proof", review = ns.decode(approved)}
    local rejected = ns.toJson({schema = "udl.epic-judgment", version = 1, status = "Rejected", favorAwarded = false, review = mkReview("Rejected", T0 + 100), packet = offer1})

    local d = {epics = {}}
    check(ns.receiveEpic(d, approved, ns.decode(approved), "Rumor", "Rumor", crew) == "epic", "approved chapters stored")
    check(ns.receiveEpicPetition(d, ns.toJson(offer1), offer1, "Vigil", "Rumor", crew) == "epic", "first offering accepted")
    check(ns.receiveEpic(d, rejected, ns.decode(rejected), "Rumor", "Rumor", crew) == "epic", "rejection recorded")
    local e = d.epics["bl-epic-1"]
    check(e.status == "Rejected" and e.judgment ~= nil, "status is Rejected")

    -- Replaying the already-rejected first offering changes nothing
    ns.receiveEpicPetition(d, ns.toJson(offer1), offer1, "Vigil", "Rumor", crew)
    check(e.status == "Rejected", "replaying old rejected offering does not reopen")

    -- New offering after rejected final offering succeeds; chapters stay approved, earlier judgment preserved
    local k2, why2 = ns.receiveEpicPetition(d, ns.toJson(offer2), offer2, "Vigil", "Rumor", crew)
    check(k2 == "epic" and e.status == "Offered", "Squire must be able to offer again after Rejected judgment: " .. tostring(why2))
    check(e.review == ns.minify(approved), "approved chapters stay approved")
    check(type(e.priorJudgments) == "table" and #e.priorJudgments == 1 and e.priorJudgments[1] == ns.minify(rejected),
        "earlier judgment must stay on record")

    -- New offering's verification judgment has a distinct fingerprint and requires its own 3 seals
    local j1 = ns.toJson({schema = "udl.epic-judgment", version = 1, status = "Verified", favorAwarded = false, review = mkReview("Verified", T0 + 200), packet = offer1})
    local j2 = ns.toJson({schema = "udl.epic-judgment", version = 1, status = "Verified", favorAwarded = false, review = mkReview("Verified", T0 + 200), packet = offer2})
    check(ns.fingerprint(ns.minify(j1)) ~= ns.fingerprint(ns.minify(j2)), "new offering requires its own seals")

    -- Rejected chapters (no judgment) still cannot be offered
    local dBad = {epics = {}}
    local rejChap = ns.toJson({schema = "udl.epic-review", version = 1, status = "Rejected", favorAwarded = false, review = mkReview("Rejected", T0), customization = cust})
    ns.receiveEpic(dBad, rejChap, ns.decode(rejChap), "Rumor", "Rumor", crew)
    check(ns.receiveEpicPetition(dBad, ns.toJson(offer1), offer1, "Vigil", "Rumor", crew) == nil, "rejected chapters still cannot be offered")
end)

-- 2. Inner Council can close concerns (freeing a slot); at limit member is told plainly and nothing says Sent
runCheck("concerns_close_and_plain_limit_feedback", function()
    local ns = panel.ns
    local T0 = 1800000000
    local crew = {
        Rumor = {rank = "Inner Council", seat = "Officer", online = true},
        Vigil = {rank = "Squire", online = true},
    }
    local dR, dV = {}, {}
    local function post(dbx, as, schema, f, sender, at)
        f.schema, f.version, f.by, f.at = schema, 1, sender, at or T0
        local j = ns.toJson(f)
        return ns.receivePve(dbx, j, ns.decode(j), sender, as, crew, at or T0)
    end
    for i = 1, 5 do
        check(post(dR, "Rumor", "udl.concern", {pid = "Player-1-AAAA", id = "c" .. i, text = "Issue " .. i}, "Vigil", T0 + i) == "pve", "concern " .. i)
        ns.pvePart(dV, "concernsOut")["c" .. i] = {text = "Issue " .. i, at = T0 + i, received = T0 + i}
    end
    -- 6th concern is refused while 5 are open
    check(post(dR, "Rumor", "udl.concern", {pid = "Player-1-AAAA", id = "c6", text = "Issue 6"}, "Vigil", T0 + 6) == nil, "6th open concern refused")

    -- Member UI at limit: must refuse plainly even when all 5 are received (not closed), never say Sent
    local G = ns.panelEnv.G
    local pdb = panel.env.UDLBlackLedgerCharDB
    local keepOut = ns.pvePart(pdb, "concernsOut")
    pdb.pve.concernsOut = {}
    local now = G.serverNow()
    for i = 1, 5 do pdb.pve.concernsOut["u" .. i] = {text = "Open " .. i, at = now - i, received = now - i} end
    G.subPanes = G.subPanes or {}
    G.subPanes.myrecord = G.subPanes.myrecord or {}
    G.subPanes.myrecord.concern = {box = {GetText = function() return "Sixth concern" end, SetText = function() end}}
    local okSend, msgSend = pcall(G.concernSend)
    pdb.pve.concernsOut = keepOut
    check(not okSend and not tostring(msgSend):find("Sent", 1, true),
        "at 5 open (received) concerns, send must fail plainly without saying Sent: " .. tostring(okSend) .. " / " .. tostring(msgSend))

    -- Inner Council closes c1 -> frees a place on Council side and marks closed on sender side
    check(post(dR, "Rumor", "udl.concern-close", {id = "c1", pid = "Player-1-AAAA"}, "Rumor", T0 + 10) == "pve", "Inner Council can close a concern")
    check(post(dV, "Vigil", "udl.concern-close", {id = "c1", pid = "Player-1-AAAA"}, "Rumor", T0 + 10) == "pve", "sender receives close notice")
    check(ns.pvePart(dV, "concernsOut").c1.closed ~= nil, "sender concern marked closed")
    check(#ns.concernsIn(dR) == 4, "closed concern leaves open Watch list, got " .. tostring(#ns.concernsIn(dR)))
    check(post(dR, "Rumor", "udl.concern", {pid = "Player-1-AAAA", id = "c6", text = "Issue 6"}, "Vigil", T0 + 12) == "pve", "closing a concern frees a place for the 6th")
end)

-- 3. Gatekeeper seat is Officer-only when sealed and later; non-Officer holder counts as empty
runCheck("gatekeeper_officer_only_on_seal_and_later", function()
    local ns = panel.ns
    local T0 = 1800000000
    local crew = {
        Grave = {rank = "Inner Council", seat = "Arch Lich", online = true},
        Rumor = {rank = "Inner Council", seat = "Officer", online = true},
        Kell = {rank = "Inner Council", seat = "Officer", online = true},
        Morth = {rank = "Knight", online = true},
        Vigil = {rank = "Squire", online = true},
    }
    -- Sealing a Knight as Gatekeeper must be refused
    local d = {}
    local jKnight = ns.buildGatekeeper("Rumor", "Morth", T0)
    local kBad = ns.receivePeopleRecord(d, jKnight, ns.decode(jKnight), "Rumor", "Rumor", crew, true, T0)
    check(kBad == nil and d.gatekeeper == nil, "sealing a Knight as Gatekeeper must be refused")

    -- Sealing an Officer as Gatekeeper succeeds
    local jOff = ns.buildGatekeeper("Rumor", "Kell", T0 + 1)
    local kGood = ns.receivePeopleRecord(d, jOff, ns.decode(jOff), "Rumor", "Rumor", crew, true, T0 + 1)
    check(kGood == "people-sealed" and ns.gatekeeperName(d, crew) == "Kell", "Officer can hold Gatekeeper seat")

    -- If Gatekeeper is later demoted to Knight, seat counts as empty and private concerns go to Inner Council alone
    crew.Kell.rank, crew.Kell.seat = "Knight", nil
    check(ns.gatekeeperName(d, crew) == nil, "demoted Gatekeeper must count as empty")
    local readers = ns.concernReaders(d, crew)
    check(not readers.Kell and readers.Rumor and readers.Grave and not readers.Morth,
        "demoted Gatekeeper must not be a concern reader")
    local f = {schema = "udl.concern", version = 1, by = "Vigil", at = T0 + 5, pid = "Player-1-AAAA", id = "c9", text = "Private note"}
    local jC = ns.toJson(f)
    check(ns.receivePve(d, jC, ns.decode(jC), "Vigil", "Kell", crew, T0 + 5) == nil,
        "demoted Gatekeeper must not accept private concerns")
end)

-- 4. After-the-fight stores no names or IDs, cleans legacy saves at login, keeps 1 vote/member, and caps list
runCheck("after_fight_anonymous_cleaned_and_capped", function()
    local ns = panel.ns
    local T0 = 1800000000
    local crew = {
        Rumor = {rank = "Inner Council", seat = "Officer"},
        Vigil = {rank = "Squire"},
        Bone = {rank = "Recruit"},
    }
    local d = {}
    local function vote(who, pid, where, ended, well, wrong, at)
        local f = {schema = "udl.after", version = 1, by = who, at = at or T0, pid = pid, place = where, ended = ended, well = well, wrong = wrong}
        local j = ns.toJson(f)
        return ns.receivePve(d, j, ns.decode(j), who, "Rumor", crew, at or T0)
    end
    check(vote("Vigil", "Player-1-VIGIL", "Arathi Basin", T0 - 100, 1, 2) == "pve", "first vote accepted")
    check(vote("Bone", "Player-2-BONE", "Arathi Basin", T0 - 80, 1, 3) == "pve", "second vote accepted")
    -- No pid, name, or by stored anywhere in db.pve.after
    for k, e in pairs(ns.afterPart(d)) do
        check(not tostring(k):find("Player-", 1, true) and not tostring(k):lower():find("vigil", 1, true),
            "after key must not contain pid or name: " .. tostring(k))
        check(e.pid == nil and e.name == nil and e.by == nil, "after entry must not contain pid, name, or by")
    end
    -- One vote per member still holds when changing vote
    local t1 = ns.afterTally(d, "Arathi Basin", T0 - 90)
    check(t1.n == 2 and t1.well[1] == 2, "two votes counted")
    vote("Vigil", "Player-1-VIGIL", "Arathi Basin", T0 - 90, 3, 2)
    local t2 = ns.afterTally(d, "Arathi Basin", T0 - 90)
    check(t2.n == 2 and t2.well[1] == 1 and t2.well[3] == 1, "changing vote replaces earlier vote without adding a second vote")

    -- Legacy save with pid entries is cleaned on mendSaved / login while preserving counts
    local old = {pve = {after = {
        ["Player-1-VIGIL|Warsong Gulch|" .. (T0 - 50)] = {pid = "Player-1-VIGIL", place = "Warsong Gulch", ended = T0 - 50, well = 2, wrong = 1},
        ["Player-2-BONE|Warsong Gulch|" .. (T0 - 40)] = {pid = "Player-2-BONE", place = "Warsong Gulch", ended = T0 - 40, well = 2, wrong = 4},
    }}}
    ns.mendSaved(old)
    for k, e in pairs(ns.afterPart(old)) do
        check(e.pid == nil and not tostring(k):find("Player-", 1, true), "legacy pid entry must be cleaned at login")
    end
    local tOld = ns.afterTally(old, "Warsong Gulch", T0 - 45)
    check(tOld.n == 2 and tOld.well[2] == 2, "legacy counts preserved anonymously after login cleanup")

    -- List gets a bounded limit
    local dCap = {}
    for i = 1, 120 do
        local f = {schema = "udl.after", version = 1, by = "Vigil", at = T0 + i, pid = "Player-1-VIGIL", place = "Zone " .. i, ended = T0 - 3000 + i * 20, well = 1, wrong = 1}
        ns.receivePve(dCap, ns.toJson(f), f, "Vigil", "Rumor", crew, T0 + i)
    end
    local cnt = 0
    for _ in pairs(ns.afterPart(dCap)) do cnt = cnt + 1 end
    check(cnt <= (ns.AFTER_MOST or 80) and cnt > 0, "after list must be capped, got " .. tostring(cnt))
end)

-- 5. Five earned titles persist once confirmed, even after rolling caches prune or Blood Pact ends
runCheck("five_earned_titles_persist_after_prune_and_unpact", function()
    local ns = panel.ns
    local T0 = 1800000000
    local d = {}
    -- (1) Draft Champion
    local wk = ns.mondayWeek(T0) - 2
    ns.draftOf(d, wk).final = {champion = "Vigil", points = 40}
    check(ns.titleConfirmed(d, "Vigil", "Draft Champion", T0), "Draft Champion confirmed before prune")
    ns.draftTrim(d, T0 + 20 * 7 * 86400, "Rumor")
    check(next(ns.games(d).draft) == nil, "draft cache pruned")
    check(ns.titleConfirmed(d, "Vigil", "Draft Champion", T0 + 20 * 7 * 86400), "Draft Champion must stay after draft cache prunes")

    -- (2) Unbroken Chain & (3) Rite Champion
    local rw = ns.riteWeek(T0) - 2
    local cards = {"chain", "flasks", "four", "norest", "reverse"}
    local rec = {id = "rite1", leader = "Vigil", place = "Deadmines", cards = cards, kept = cards,
        with = {"Vigil", "Morth"}, minutes = 25, bosses = 6, deaths = 0, start = T0 - 1000, at = T0 - 500, week = rw, cleared = true, souls = 20}
    ns.riteKeep(d, rec, T0)
    check(ns.titleConfirmed(d, "Vigil", "Unbroken Chain", T0), "Unbroken Chain confirmed before prune")
    check(ns.titleConfirmed(d, "Vigil", "Rite Champion", T0), "Rite Champion confirmed before prune")
    -- Prune rites.guild by advancing far into the future
    ns.riteKeep(d, {id = "rite_future", leader = "Bone", place = "Deadmines", cards = {"chain"}, kept = {}, with = {"Bone", "Ash"}, minutes = 40, bosses = 6, deaths = 1, start = T0 + 100 * 7 * 86400, at = T0 + 100 * 7 * 86400, week = ns.riteWeek(T0 + 100 * 7 * 86400), cleared = true, souls = 0}, T0 + 100 * 7 * 86400)
    check(ns.titleConfirmed(d, "Vigil", "Unbroken Chain", T0 + 100 * 7 * 86400), "Unbroken Chain must stay after rites prune")
    check(ns.titleConfirmed(d, "Vigil", "Rite Champion", T0 + 100 * 7 * 86400), "Rite Champion must stay after rites prune")

    -- (4) Unbroken (Blood Pact max level, then broken)
    local b = ns.bonds(d)
    local longAgo = T0 - 200 * 86400
    b.pairs["morth|vigil"] = {a = "Morth", b = "Vigil", since = longAgo, streak = 100, best = 100, vows = 50}
    check(ns.titleConfirmed(d, "Vigil", "Unbroken", T0), "Unbroken confirmed before unpact")
    local crew = {Vigil = {rank = "Squire"}, Morth = {rank = "Knight"}}
    local uj = ns.toJson({schema = "udl.bond", version = 1, kind = "unpact", by = "Vigil", at = T0})
    ns.receiveBond(d, ns.decode(uj), "Vigil", crew, T0)
    check(ns.pactOf(d, "Vigil") == nil, "pact ended")
    check(ns.titleConfirmed(d, "Vigil", "Unbroken", T0 + 100), "Unbroken must stay after Blood Pact ends")

    -- (5) Crownbearer (reign exceeds CROWN_MARK minutes, then 45 other reigns prune it)
    local c = ns.crown(d)
    c.reigns = {{name = "Vigil", from = T0 - (ns.CROWN_MARK + 10) * 60, to = T0 - 600, how = "passed"}}
    check(ns.titleConfirmed(d, "Vigil", "Crownbearer", T0), "Crownbearer confirmed before prune")
    c.reigns = {}
    check(ns.titleConfirmed(d, "Vigil", "Crownbearer", T0 + 100), "Crownbearer must stay after reigns prune")

    -- Survives mendSaved / reload, and unconfirmed member still returns false
    ns.mendSaved(d)
    check(ns.titleConfirmed(d, "Vigil", "Draft Champion", T0 + 100), "earnedTitles survives mendSaved")
    check(not ns.titleConfirmed(d, "Bone", "Draft Champion", T0 + 100), "unconfirmed member still false")
    check(not ns.titleConfirmed(d, "Bone", "Crownbearer", T0 + 100), "unconfirmed Crownbearer still false")
end)

if #failures > 0 then
    io.write(string.format("\nCouncil and privacy audit FAILED (%d passed, %d failed):\n", passed, #failures))
    for _, f in ipairs(failures) do io.write("  - " .. f .. "\n") end
    os.exit(1)
end
io.write(string.format("\nCouncil and privacy audit passed: %d checks.\n", passed))
