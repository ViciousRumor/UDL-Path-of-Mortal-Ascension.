-- 0.267.0 (owner, Decide 289, 290, 291): an amount is held to the choices of the screen, a member's week on the
-- soul board stops at 7 days of the daily limit, and a first report of totals above a sane top reads Check for Inner Council.
do
    local RG, rdb, re, rns = rumor.ns.panel, rumor.env.UDLBlackLedgerCharDB, rumor.env, rumor.ns
    local VG = vigil.ns.panel
    local now = re.GetServerTime and re.GetServerTime() or re.time()
    local crew = {Rumor = {rank = "Inner Council", seat = "Officer"}, Hollow = {rank = "Inner Council", seat = "Officer"}, Morth = {rank = "Knight"}, Vigil = {rank = "Squire"}, Bone = {rank = "Recruit"}}
    -- The test world runs with no daily limits. Here they are the real ones.
    local keepDef = {}
    for _, k in ipairs({"soulsday", "killsday", "bonusday", "runsday"}) do keepDef[k] = rns.PVE_SET_BY[k].default; rns.PVE_SET_BY[k].default = rns.PVE_SET_BY[k].real or rns.PVE_SET_BY[k].default end

    -- Decide 289 -------------------------------------------------------------------------------------------------
    local d, at = {judgments = {}, ui = {}}, now - 9000
    local function set(who, key, value) at = at + 1; return rns.receive(d, rns.toJson({schema = "udl.pve-set", version = 1, by = who, key = key, value = value, at = at}), who, "Vigil", crew) end
    check(set("Rumor", "soulsday", 9999) == nil and set("Rumor", "blacksouls", 10000) == nil and set("Rumor", "soulsday", 60) == nil
        and rns.pveNum(d, "soulsday") == 50 and rns.pveNum(d, "blacksouls") == 10, "0.267.0 Decide 289: an amount outside the screen's choices is refused")
    check(set("Rumor", "soulsday", 150) == "pve" and rns.pveNum(d, "soulsday") == 150 and set("Hollow", "soulsday", 0) == "pve" and rns.pveNum(d, "soulsday") == 0,
        "0.267.0 Decide 289: a choice of the screen is taken as before")
    local sets, badIn, badOut = 0, {}, {}
    for _, s in ipairs(rns.PVE_SETS) do
        sets = sets + 1
        local has, out = {}, nil
        for _, c in ipairs(s.choices) do has[c] = true end
        for v = 0, 10000 do if not has[v] then out = v; break end end
        for _, c in ipairs(s.choices) do if set("Rumor", s.key, c) ~= "pve" or rns.pveNum(d, s.key) ~= c then badIn[#badIn+1] = s.key .. " " .. c end end
        local was = rns.pveNum(d, s.key)
        if set("Rumor", s.key, out) ~= nil or set("Rumor", s.key, 10000) ~= nil and not has[10000] or rns.pveNum(d, s.key) ~= was then badOut[#badOut+1] = s.key .. " " .. out end
    end
    check(sets >= 85 and #badIn == 0, "0.267.0 Decide 289: every choice of every amount is taken: " .. sets .. " " .. table.concat(badIn, ", "))
    check(#badOut == 0, "0.267.0 Decide 289: no amount takes a number that is not a choice: " .. table.concat(badOut, ", "))
    check(set("Rumor", "guild:bingo", 0) == "pve" and set("Rumor", "guild:bingo", 1) == "pve" and set("Rumor", "guild:bingo", 2) == nil, "0.267.0 Decide 289: guild switches stay on and off")
    -- Passed on by another Officer for one who left: held to the choices too. And an old number outside them is not passed on.
    local x = {judgments = {}, ui = {}}
    local function pass(value) return rns.receivePve(x, "", {schema = "udl.pve-relay", version = 1, by = "Rumor", at = now - 50, list = {{schema = "udl.pve-set", key = "killsday", value = value, by = "Gonebefore", at = now - 5000 + (value == 40 and 2 or 1)}}}, "Rumor", "Vigil", crew, now) end
    pass(9999); check(rns.pveNum(x, "killsday") == 25, "0.267.0 Decide 289: a passed on amount outside the choices is refused")
    pass(40); check(rns.pveNum(x, "killsday") == 40 and x.pve.set.killsday.by == "Gonebefore", "0.267.0 Decide 289: a passed on choice is taken")
    rns.pvePart(x, "set").bonusday = {v = 7777, by = "Gonebefore", at = now - 100}
    local passed = {}
    for _, r in ipairs(rns.PVE_PASSED["udl.pve-set"](x)) do passed[r.key] = r.value end
    check(passed.killsday == 40 and passed.bonusday == nil, "0.267.0 Decide 289: an old amount outside the choices is not passed on")
    -- On the screen: Inner Council's own addon sends no number that is not a choice.
    local before = rns.pveNum(rdb, "soulsday")
    local ok, err = pcall(RG.pveSet, "soulsday", 9999)
    check(not ok and tostring(err):find("Pick one of the choices on the screen", 1, true) and rns.pveNum(rdb, "soulsday") == before, "0.267.0 Decide 289: the screen sends only its choices: " .. tostring(err))

    -- Decide 290 -------------------------------------------------------------------------------------------------
    local mon = rns.mondayStart(rns.mondayWeek(now))
    local b = {judgments = {}, ui = {}}
    for i = 1, 300 do rns.receiveSoul(b, {schema = "udl.soul", version = 1, by = "Morth", kind = "bank", amount = 2000, at = mon + 3600 + i}, "Morth", crew, mon + 86400) end
    rns.receiveSoul(b, {schema = "udl.soul", version = 1, by = "Vigil", kind = "bank", amount = 35, at = mon + 3600}, "Vigil", crew, mon + 86400)
    local function on(name) for _, r in ipairs(rns.soulBoard(b, mon + 86400)) do if r.name == name then return r.souls end end return 0 end
    check(rns.pveNum(b, "soulsday") == 50 and on("Morth") == 350, "0.267.0 Decide 290: a week on the soul board stops at 7 days of the daily limit: " .. on("Morth"))
    check(on("Vigil") == 35 and rns.soulBoard(b, mon + 86400)[1].name == "Morth", "0.267.0 Decide 290: an ordinary week stands as it is")
    check(rns.draftPoints(b, "Morth", rns.mondayWeek(mon)) == math.floor(350 / rns.DRAFT_SOULS_PER_POINT), "0.267.0 Decide 290: the Draft counts the held week: " .. rns.draftPoints(b, "Morth", rns.mondayWeek(mon)))
    rns.receive(b, rns.toJson({schema = "udl.pve-set", version = 1, by = "Rumor", key = "soulsday", value = 100, at = now - 20}), "Rumor", "Vigil", crew)
    check(on("Morth") == 700 and on("Vigil") == 35, "0.267.0 Decide 290: the limit Inner Council has now is the one that counts: " .. on("Morth"))
    rns.receive(b, rns.toJson({schema = "udl.pve-set", version = 1, by = "Rumor", key = "soulsday", value = 0, at = now - 10}), "Rumor", "Vigil", crew)
    check(rns.soulWeekMost and rns.soulWeekMost(b) == nil and on("Morth") == 600000, "0.267.0 Decide 290: with no daily limit there is no week's top")

    -- Decide 291 -------------------------------------------------------------------------------------------------
    local topFavor, topSouls = 0, 0
    if rns.tallyTops then topFavor, topSouls = rns.tallyTops() end
    check(topFavor == 600 and topSouls == 365 * 150, "0.267.0 Decide 291: the tops come from the Path totals and the daily limit: " .. topFavor .. " " .. topSouls)
    local t = {}
    local function tell(who, favor, held, earned, when) return rns.receiveTotals(t, rns.decode(rns.buildTotals(who, {favor = favor, target = 275, held = held, earned = earned}, false, when)), who, "Rumor", crew, when, true) end
    local function mark(who, council) return rns.tallyCheck and rns.tallyCheck(rns.tallyOf(t, who, "Rumor", true), council) end
    tell("Morth", 9999999, 9999999, 9999999, now)
    check(t.tally.members.morth.check == true and not t.tally.members.morth.jump and mark("Morth", true) == "Check", "0.267.0 Decide 291: a first report above the top reads Check for Inner Council")
    check(mark("Morth", false) == nil, "0.267.0 Decide 291: nobody else is shown it")
    tell("Morth", 9999999, 9999999, 9999999, now + 400); check(mark("Morth", true) == "Check", "0.267.0 Decide 291: it stays while the totals stay")
    tell("Vigil", 240, 455, 610, now); tell("Bone", topFavor, topSouls, topSouls, now)
    check(mark("Vigil", true) == nil and mark("Bone", true) == nil, "0.267.0 Decide 291: an ordinary first report has no mark, the top itself has none")
    tell("Hollow", topFavor + 1, 5, 5, now)
    crew.Ghoul = {rank = "Recruit"}; tell("Ghoul", nil, 10, topSouls + 1, now)
    check(mark("Hollow", true) == "Check" and mark("Ghoul", true) == "Check", "0.267.0 Decide 291: one above either top is marked")
    local list = rns.tallySoulBoard(t, "Rumor", crew, now + 500)
    check(list[1].name == "Morth" and list[1].check == true, "0.267.0 Decide 291: the Leaderboard row carries the mark")
    -- On the screens: Rumor of Inner Council reads Check, Vigil the Squire does not.
    if RG.tallyOn() and VG.tallyOn() then
        local vdb = vigil.env.UDLBlackLedgerCharDB
        local rb, vb = rns.tallyBook(rdb).members, vigil.ns.tallyBook(vdb).members
        local keptR, keptV = rb.morth, vb.morth
        local big = {name = "Morth", favor = 9999999, target = 275, held = 9999999, earned = 9999999, at = now, check = true}
        rb.morth, vb.morth = big, big
        local rl, vl = tostring(RG.tallyText("Morth")), tostring(VG.tallyText("Morth"))
        check(rl == "9999999 of 275 Favor, 9999999 Souls. Check", "0.267.0 Decide 291: Inner Council reads the mark: " .. rl)
        check(not vl:find("Check", 1, true), "0.267.0 Decide 291: a Squire reads no mark: " .. vl)
        if RG.soulsOn() and RG.featureOn("soulboard") then
            local rows, found = {}, nil
            RG.soulStand(rows)
            for _, l in ipairs(rows) do if l:find("Morth", 1, true) then found = l end end
            check(found and found:find(". Check", 1, true), "0.267.0 Decide 291: the Leaderboard line ends in Check for Inner Council: " .. tostring(found))
            rows, found = {}, nil
            VG.soulStand(rows)
            for _, l in ipairs(rows) do if l:find("Morth", 1, true) then found = l end end
            check(not (found and found:find("Check", 1, true)), "0.267.0 Decide 291: and not for a Squire: " .. tostring(found))
        else print("NOTE 291: soul Leaderboard is off here, line not read") end
        rb.morth, vb.morth = keptR, keptV
    else print("NOTE 291: Favor and Souls is off here, screens not read") end
    for k, v in pairs(keepDef) do rns.PVE_SET_BY[k].default = v end
    print("KEEP 0.267.0 Decide 289 290 291 done")
end
