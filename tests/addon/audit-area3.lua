-- Area 3 audit: two-word character names, outbound targets, parsers, lookups, and wire/seen bounds.
local h = assert(io.open("tests/addon/panel.lua", "rb"))
local source = h:read("*a"):gsub("\r\n", "\n")
h:close()
local cut = assert(source:find("local vigil, morth, rumor = newClient", 1, true))
local newClient = assert(loadstring(source:sub(1, cut - 1) .. "return newClient"))()
local baseClient = newClient("Rumor")
local H = {
    loadCore = function() return baseClient.ns end,
    newClient = function(me, rank, ro)
        local c = newClient(me)
        local r = c.ns.panelEnv.roster
        for k in pairs(r) do r[k] = nil end
        r[me] = {rank = rank, full = me .. "-Forever", online = true, class = "WARRIOR", level = 60}
        for k, v in pairs(ro or {}) do r[k] = v end
        c.courier = c.ns.panelEnv.courier
        c.db = c.ns.panelEnv.db
        return c
    end,
}

local passed, failed = 0, 0
local runAll = arg[1] == "--all"

local function runCheck(name, fn)
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
        print(string.format("%2d. %-46s PASS", passed + failed, name))
    else
        failed = failed + 1
        print(string.format("%2d. %-46s FAIL: %s", passed + failed, name, tostring(err)))
        if not runAll then os.exit(1) end
    end
end

local function check(cond, msg)
    if not cond then error(msg or "check failed", 2) end
end

local now = 1770000000

-- 1. Pay.lua: payTo strips realm and detects ambiguity on two-word rosters.
runCheck("pay_to_realm_and_ambiguity", function()
    local ns = H.loadCore()
    local ro = {
        ["Morth Grave"] = {rank = "Knight", full = "Morth Grave-Forever", online = true},
        ["Bone Ash"] = {rank = "Squire", full = "Bone Ash-Forever", online = true},
        ["Bone Dust"] = {rank = "Squire", full = "Bone Dust-Forever", online = true},
    }
    check(ns.payTo(ro, "Morth-Forever") == "Morth Grave-Forever", "payTo should match unique first name with realm suffix")
    check(ns.payTo(ro, "Bone-Forever") == nil, "payTo should return nil on ambiguous first name with realm suffix")
    check(ns.payTo(ro, "Morth") == "Morth Grave-Forever", "payTo keeps full roster name for unique first name")
end)

-- 2. Observer & Match: two-word guildmates, comma-only parsing, witness matching with roster.
runCheck("observer_and_match_two_word_names", function()
    local ns = H.loadCore()
    local ro = {
        ["Duskhelm Ashgrave"] = {rank = "Squire", full = "Duskhelm Ashgrave-Forever", online = true},
        ["Morth Grave"] = {rank = "Knight", full = "Morth Grave-Forever", online = true},
        ["Bone Ash"] = {rank = "Recruit", full = "Bone Ash-Forever", online = true},
        ["Bone Dust"] = {rank = "Recruit", full = "Bone Dust-Forever", online = true},
    }
    local db = {}
    local obs = ns.newObserver(db, {
        me = function() return "Duskhelm" end,
        roster = function() return ro end,
        now = function() return now end,
        zone = function() return "The Deadmines" end,
        instance = function() return true, "party" end,
        instanceInfo = function() return "The Deadmines", "party" end,
        inRaid = function() return false end,
        group = function() return {"Duskhelm", "Morth", "Bone"} end,
        kills = function() return 0 end,
    })
    local mates = obs.guildmates()
    check(#mates == 2 and mates[1] == "Duskhelm Ashgrave" and mates[2] == "Morth Grave",
        "guildmates resolves unique two-word members and skips ambiguous first name")

    local parsed = ns.parseLogLines("[BL-LOG 1001] 2026-12-31 12:00 - Boss defeated: Edwin VanCleef - with UDL: Duskhelm Ashgrave, Morth Grave")
    check(#parsed == 1 and #parsed[1].with == 2 and parsed[1].with[1] == "Duskhelm Ashgrave" and parsed[1].with[2] == "Morth Grave",
        "parseLogLines preserves two-word names")

    local mp = ns.parseMatches("[BL-MATCH 2001] Matched by 2 guildmates: Duskhelm Ashgrave, Morth Grave")
    local _, entry = next(mp)
    check(entry and #entry == 2 and entry[1] == "Duskhelm Ashgrave" and entry[2] == "Morth Grave",
        "parseMatches preserves two-word names")

    local stamp = os.date("!%Y-%m-%d %H:%M", now)
    local wdb = {log = {{id = "1001", kind = "dungeon", detail = "Boss defeated: Edwin VanCleef", t = now, with = {"Duskhelm"}}}}
    local ans = ns.decode(ns.answerWitnessQuery(wdb, {id = "1001", member = "Duskhelm Ashgrave", detail = "Boss defeated: Edwin VanCleef", stamp = stamp}, "Morth Grave", ro))
    check(ans.confirmed == true, "answerWitnessQuery matches unique first-name log against two-word member with roster")
end)

-- 3. Recap & Strikes: realm stripping, two-word self/enemy surname, bounded mob window.
runCheck("recap_surname_and_mob_window", function()
    local ns = H.loadCore()
    local t0 = now - 5
    local hits = {
        {timestamp = t0, sourceGUID = "Player-1-0001", sourceName = "Bladefist-Forever", sourceFlags = 0x548, amount = 50, overkill = 5, currentHP = 100},
    }
    local s1 = ns.summarizeRecap(hits, 200, "Duskhelm Ashgrave", now)
    check(s1 and s1.killer and s1.killer.name == "Bladefist" and s1.killer.sur == nil,
        "realm suffix must not be stored as surname")

    local hits2 = {
        {timestamp = t0, sourceGUID = "Player-1-0002", sourceName = "Duskhelm", sourceFlags = 0x548, amount = 40, currentHP = 100},
        {timestamp = t0 + 1, sourceGUID = "Player-1-0003", sourceName = "Skarnok Ironjaw-Forever", sourceFlags = 0x548, amount = 60, currentHP = 80},
        {timestamp = t0 + 2, sourceGUID = "Creature-0-1-2-3-4-5", sourceName = "Wolf", sourceFlags = 0x1148, amount = 100, overkill = 20, currentHP = 20},
    }
    local s2 = ns.summarizeRecap(hits2, 200, "Duskhelm Ashgrave", now)
    check(s2 and s2.killer and s2.killer.name == "Skarnok" and s2.killer.sur == "Ironjaw" and s2.killer.blow == false,
        "non-killing-blow branch preserves clean surname without realm and excludes two-word self")
    check(#s2.attackers == 1 and s2.attackers[1] == "Skarnok", "self first-name hit excluded from attackers")
    check(not (s2.pressed and s2.pressed.mobs), "post-t0 creature killing blow does not set pressed.mobs")

    local wdb = {}
    ns.warRecord(wdb).enemies["Skarnok"] = {sur = "Ironjaw"}
    check(ns.surnameOf(wdb, "Skarnok Ironjaw") == "Ironjaw", "surnameOf falls back to first-word enemy key")
end)

-- 4. Slash commands, layer asks/invites, duels, and rosterName with two-word names.
runCheck("layer_pact_duel_and_slash_two_word", function()
    local c = H.newClient("Vigil", "Inner Council", {
        ["Duskhelm Ashgrave"] = {rank = "Squire", full = "Duskhelm Ashgrave-Forever", online = true, class = "WARRIOR", level = 60},
        ["Morth Grave"] = {rank = "Knight", full = "Morth Grave-Forever", online = true, class = "ROGUE", level = 60},
    })
    local G, ns = c.ns.panelEnv.G, c.ns
    check(G.SLASH_KEEPS.layer and G.SLASH_KEEPS.pact, "SLASH_KEEPS preserves casing for layer and pact")
    check(G.rosterName("duskhelm ashgrave") == "Duskhelm Ashgrave", "rosterName resolves full two-word name")
    check(G.rosterName("duskhelm") == "Duskhelm Ashgrave", "rosterName resolves unique first name")

    -- Layer ask with two-word full name
    local posted = {}
    local origPost = c.courier.post
    c.courier.post = function(json, to, label) posted[#posted+1] = {json = json, to = to, label = label}; return "job1" end
    G.bfCmd("layer", "Duskhelm Ashgrave")
    c.courier.post = origPost
    check(#posted == 1 and posted[1].to["Duskhelm Ashgrave"] == true, "/bl layer accepts two-word name")

    -- Layer receive with re-keyed self / two-word sender
    local bro = {
        ["Vigil"] = {rank = "Inner Council", full = "Vigil Stone-Forever", display = "Vigil Stone", online = true},
        ["Duskhelm Ashgrave"] = {rank = "Squire", full = "Duskhelm Ashgrave-Forever", online = true},
    }
    local ljson = ns.buildLayerAsk("Duskhelm Ashgrave", "Vigil Stone", now)
    local okL = ns.receiveLayerAsk(ns.decode(ljson), "Duskhelm", "Vigil", bro, now)
    check(okL ~= nil, "receiveLayerAsk accepts unique first-name sender and full-name target matching self")

    -- G.lyNote and G.onSystemLine with first names on two-word roster
    c.env.UnitExists = function() return true end
    c.env.UnitIsPlayer = function() return true end
    c.env.UnitName = function() return "Duskhelm" end
    G.lyNote("target")
    check(G.lySeen["Duskhelm Ashgrave"] ~= nil, "lyNote stores canonical two-word roster key")

    local duelCount = 0
    local origDuel = ns.noteDuel
    ns.noteDuel = function(d, m, w, l, ...) duelCount = duelCount + 1; return origDuel(d, m, w, l, ...) end
    G.onSystemLine("Vigil has defeated Duskhelm in a duel")
    ns.noteDuel = origDuel
    check(duelCount == 1, "onSystemLine recognizes duel with two-word guildmate reported by first name")

    -- /bl pact with two-word name
    local pactArg
    G.pactOffer = function(who) pactArg = who; return "ok" end
    G.slash.pact("Duskhelm Ashgrave")
    check(pactArg == "Duskhelm Ashgrave", "/bl pact passes full two-word name")
end)

-- 5. Outbound invites & whispers strip surnames to characterName-Realm via G.wowTarget.
runCheck("outbound_targets_strip_surname", function()
    local c = H.newClient("Vigil", "Inner Council", {
        ["Duskhelm Ashgrave"] = {rank = "Squire", full = "Duskhelm Ashgrave-Forever", online = true, class = "WARRIOR", level = 60},
        ["Morth Grave"] = {rank = "Knight", full = "Morth Grave-Forever", online = true, class = "ROGUE", level = 60},
    })
    local G, ns = c.ns.panelEnv.G, c.ns
    check(type(G.wowTarget) == "function", "G.wowTarget helper exists")
    check(G.wowTarget("Duskhelm Ashgrave") == "Duskhelm-Forever", "wowTarget strips surname while keeping realm")
    check(G.wowTarget("Duskhelm") == "Duskhelm-Forever", "wowTarget resolves unique first name to characterName-Realm")

    local invited = {}
    c.env.C_PartyInfo = {InviteUnit = function(u) invited[#invited+1] = u end}
    G.groupGuildmates = function() return {"Duskhelm"} end
    local cur = c.env.time()
    c.db.warbands = {WB1 = {id = "WB1", name = "Test", leader = "Vigil", open = true, size = 5, bg = "Warsong Gulch", at = cur, updatedAt = cur, members = {
        {name = "Vigil", role = "Damage", joined = cur},
        {name = "Duskhelm Ashgrave", role = "Tank", joined = cur},
        {name = "Morth Grave", role = "Healer", joined = cur},
    }}}
    G.wbInvite.scripts.OnClick(G.wbInvite)
    check(#invited == 1 and invited[1] == "Morth-Forever", "wbInvite skips grouped two-word member and invites ungrouped member without surname")

    local whispered = {}
    G.sendChat = function(msg, ch, _, target) whispered[#whispered+1] = {ch = ch, target = target}; return true end
    G.rsWhisper({name = "Helm"}, {name = "Duskhelm Ashgrave", full = "Duskhelm Ashgrave-Forever"})
    check(#whispered == 1 and whispered[1].target == "Duskhelm-Forever", "rsWhisper strips surname from whisper target")

    invited = {}
    local ev = {id = "EV1", title = "MC", organizer = "Vigil", startsAt = "2027-01-01 20:00", size = 40}
    c.db.events = {EV1 = ev}
    c.db.signups = {EV1 = {Duskhelm = {eventId = "EV1", character = "Duskhelm", status = "Coming", role = "Damage", updatedAt = ns.timestamp(now)}}}
    G.inviteComing(ev)
    check(#invited == 1 and invited[1] == "Duskhelm-Forever", "inviteComing resolves online two-word member and strips surname")
end)

-- 6. Name validators accept two-word names (Bounty, PvPRecruit, Talk, Play, GuildBounty, GuildHunt).
runCheck("two_word_validators_and_hunt_dedup", function()
    local ns = H.loadCore()
    local ro = {
        ["Duskhelm Ashgrave"] = {rank = "Squire", full = "Duskhelm Ashgrave-Forever", online = true},
        ["Rumor"] = {rank = "Inner Council", full = "Rumor-Forever", online = true},
    }
    local okB = pcall(ns.buildBounty, {placer = "Rumor", target = "Morth Blackthorne", gold = 25, reason = "camp", today = "2026-12-31", clock = now})
    check(okB, "buildBounty accepts two-word enemy name")
    local okBadB = pcall(ns.buildBounty, {placer = "Rumor", target = "One Two Three", gold = 25, reason = "camp", today = "2026-12-31", clock = now})
    check(not okBadB, "buildBounty still rejects three-word target")

    local okGB = pcall(ns.buildGuildBounty, {placer = "Rumor", guild = "Élite Guard", gold = 50, shares = 10, reason = "raids", at = now})
    check(okGB, "buildGuildBounty accepts accented UTF-8 initial letter")

    local tdb = {}
    local tjson = ns.buildInterested({by = "Rumor", name = "Morth Blackthorne", status = "New", added = now, changed = now})
    local tk = ns.receiveInterested(tdb, ns.decode(tjson), "Rumor", "Rumor", ro, now)
    check(tk ~= nil, "receiveInterested accepts two-word prospect name")

    local pdb = {}
    local gk = ns.buildGuest("Rumor", "EV1", "Morth Blackthorne", "Tank", now)
    local okG = ns.receiveGuest(pdb, gk, ns.decode(gk), "Rumor", ro, now)
    check(okG ~= nil, "receiveGuest accepts two-word outsider name")
    local gSelf = ns.buildGuest("Rumor", "EV1", "Duskhelm", "Tank", now)
    check(ns.receiveGuest(pdb, gSelf, ns.decode(gSelf), "Rumor", ro, now) == nil, "receiveGuest rejects guildmate by first name")

    local hunt = {id = "H1", place = "Durotar", title = "Hunt", from = now - 60, to = now, lists = {rumor = {name = "Rumor", kills = {{e = "morth blackthorne", t = now}}}}}
    local hjson = ns.buildHuntList(hunt, "Rumor", now)
    local hd = ns.decode(hjson)
    check(hd.list == "morth blackthorne:60", "buildHuntList preserves space in two-word enemy name")

    local rows = {
        {name = "Rumor", full = "Rumor-Forever", faction = 0, kb = 5, hk = 10},
        {name = "Morth Blackthorne", full = "Morth Blackthorne-Forever", faction = 0, kb = 8, hk = 20},
    }
    local cands = ns.pvpShortlist(rows, "Rumor", "Forever", {pvpkb = 1, pvphk = 1}, function() return true end)
    check(#cands == 1 and cands[1].name == "Morth Blackthorne", "pvpCandidates includes two-word player names")
end)

-- 7. Lookups, Hall O(1) alt links, slash commands (/bl note, job, interested, avoid), KoS click.
runCheck("lookups_hall_and_commands_two_word", function()
    local ns = H.loadCore()
    local hdb = {hellos = {
        ["duskhelm ashgrave"] = {character = "Duskhelm Ashgrave", main = "Morth", alts = {}},
        ["morth grave"] = {character = "Morth Grave", alts = {["duskhelm"] = true}},
    }}
    check(ns.mainOf(hdb, "Duskhelm") == "Morth Grave", "mainOf resolves first-name alt and first-name main across two-word hellos")
    local alts = ns.altsOf(hdb, "Morth Grave")
    check(#alts == 1 and alts[1] == "Duskhelm Ashgrave", "altsOf finds two-word alt linked to two-word main")

    local bdb = {birthdays = {duskhelm = {name = "Duskhelm", month = 5, day = 12}}}
    local ro = {["Duskhelm Ashgrave"] = {rank = "Squire", full = "Duskhelm Ashgrave-Forever", online = true, level = 58, class = "WARRIOR"}}
    local bdays = ns.birthdaysIn(bdb, 5, ro)
    check(#bdays == 1 and bdays[1].name == "Duskhelm", "birthdaysIn keeps first-name birthday matching two-word roster")

    local c = H.newClient("Vigil", "Inner Council", ro)
    local G = c.ns.panelEnv.G
    check(not G.kyGone("Duskhelm"), "kyGone recognizes unique first name on two-word roster")
    check(G.ulLevelOf("Duskhelm") == 58 and G.ulClassOf("Duskhelm") == "WARRIOR" and G.ulOnline("Duskhelm"),
        "PanelUnlocks lookups resolve unique first name on two-word roster")

    G.groupGuildmates = function() return {"Duskhelm"} end
    check(G.groupedWith("Duskhelm Ashgrave"), "groupedWith matches first-name group member against two-word name")

    local cur = c.env.time()
    c.db.warbands = {WB1 = {id = "WB1", name = "Test", leader = "Vigil", open = true, size = 5, bg = "Warsong Gulch", at = cur, updatedAt = cur, members = {
        {name = "Vigil", role = "Damage", joined = cur},
        {name = "Duskhelm Ashgrave", role = "Tank", joined = cur},
    }}}
    G.jobCmd("Duskhelm Ashgrave Guard our flag")
    check(c.db.warbands.WB1.jobs and c.db.warbands.WB1.jobs["duskhelm ashgrave"] == "Guard our flag", "jobCmd assigns job to two-word member")

    G.slash.note("Morth Blackthorne: Camps bridge")
    check(ns.enemyNote(c.db, "Morth Blackthorne") == "Camps bridge", "/bl note saves note for two-word enemy")
    G.slash.note("Morth Blackthorne")
    check(ns.enemyNote(c.db, "Morth Blackthorne") == nil, "/bl note clears note for two-word enemy")

    G.kosLinks = {["morth blackthorne"] = "Morth Blackthorne"}
    local fn, label = G.kosRowClick("  Morth Blackthorne: killed Vigil in Durotar")
    check(type(fn) == "function" and label == "Armory", "kosRowClick resolves two-word enemy name")
end)

-- 8. Courier MAX_ID framing bound & WarRecord g.seen cap.
runCheck("courier_id_bound_and_war_seen_cap", function()
    local ns = H.loadCore()
    local sent = {}
    local ro = {Morth = {rank = "Knight", full = "Morth-Forever", online = true}}
    local c = ns.newCourier({}, {
        me = function() return "Vigil" end,
        roster = function() return ro end,
        now = function() return now end,
        send = function(prefix, text, ch, target) sent[#sent+1] = {prefix = prefix, text = text, ch = ch, target = target} end,
    }, function() return nil, "rejected for a very long explanatory reason that stretches near eighty chars here" end)
    local hugeId = string.rep("a", 200)
    c.onMessage(ns.PREFIX, "D:" .. hugeId .. ":1:1:{}", "Morth-Forever")
    c.flush(10)
    for _, m in ipairs(sent) do
        check(#m.text <= 255, "outbound courier message exceeded 255 bytes: " .. #m.text)
    end
    check(#sent == 0, "oversized hex id frame should be rejected before queuing reply")

    local wdb = {}
    for i = 1, 2205 do
        ns.noteWarEvent(wdb, {kind = "seen", enemy = "Foe" .. (i % 20), zone = "Durotar", at = ns.timestamp(now + i)}, "Morth", now + i)
    end
    ns.warTrim(wdb, now + 2210)
    local count = 0
    for _ in pairs(wdb.guildWar.seen) do count = count + 1 end
    check(count <= (ns.WAR_SEEN_MAX or 2000), "guildWar.seen should be bounded by WAR_SEEN_MAX, got " .. count)
end)

if failed > 0 then
    print(string.format("Area 3 audit FAILED: %d passed, %d failed.", passed, failed))
    os.exit(1)
end
print(string.format("Area 3 audit passed: %d checks.", passed))
