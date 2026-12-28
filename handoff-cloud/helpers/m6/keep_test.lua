do
    -- 0.267.0, builder 6: small faults earlier testers found. One block, practice mode, client rumor.
    collectgarbage("setpause", 115)
    local RP, re, rns = rumor.ns.panel, rumor.env, rumor.ns
    local rdb, penv = re.UDLBlackLedgerCharDB, rns.panelEnv
    local keepFeatures, keepInstance, keepKind, keepGuild = rdb.ui.features, re.game.inInstance, re.game.kind, re.GetGuildInfo
    re.GetGuildInfo = function() return "Undead Lords", "Officer", 1 end
    re.game.inInstance, re.game.kind = false, nil
    if not RP.practiceShown() then RP.practiceSwitch() end
    local function bl(cmd)
        local at = #re.printed
        local ok, why = re.SlashCmdList.UDLBLACKLEDGER(cmd)
        local said = {}
        for i = at + 1, #re.printed do said[#said+1] = tostring(re.printed[i]) end
        return ok, table.concat(said, "\n"), #said
    end
    local function count(text, part) local n, at = 0, 1 while true do local a, b = text:find(part, at, true) if not a then return n end n, at = n + 1, b + 1 end end
    local function visible() local n = 0 for _, w in ipairs(re.frames) do if w:IsVisible() then n = n + 1 end end return n end
    bl("practice end"); bl("practice reset")
    local sentBefore = #re.sent

    -- 11. A practice session leaves the real Current run tracker as it was.
    local run = rdb.ui.trackers.run
    local runWas, trace = run.shown, nil
    rawset(run, "shown", nil)
    setmetatable(run, {__index = {shown = runWas}, __newindex = function(t, k, v)
        if k == "shown" and not trace then trace = debug.traceback("run.shown = " .. tostring(v), 2) end
        rawset(t, k, v)
    end})
    print("M6 before practice: partsMoved " .. tostring(rdb.ui.partsMoved) .. " partmerge " .. tostring(type(rdb.ui.features) == "table" and rdb.ui.features.partmerge))
    bl("practice officer")
    check(RP.practice ~= nil, "practice began")
    if trace then print("M6 TRACE at start: " .. trace) end
    bl("practice end")
    if trace then print("M6 TRACE: " .. trace) end
    local runNow = rdb.ui.trackers.run.shown
    setmetatable(run, nil); if rawget(run, "shown") == nil then run.shown = runWas end
    check(rdb.ui.trackers.run == run and runNow == runWas, "practice leaves the Current run tracker as it was: " .. tostring(runWas) .. " to " .. tostring(runNow))
    rdb.ui.trackers.run.shown = runWas
    -- The one-time move of tracker parts is what switches it on, the first time the merged trackers are used. It is no part of practice.
    local ui = {features = {partmerge = false}, trackers = {dungeon = {shown = true}, run = {shown = false}}}
    check(not rns.mergeParts(ui) and ui.trackers.run.shown == false, "with the parts apart nothing moves")
    ui.features = {}
    check(rns.mergeParts(ui) and ui.trackers.run.shown == true and not rns.mergeParts(ui), "the move happens once, when the parts are merged")
    rdb.ui.features = {}
    if not RP.practiceShown() then RP.practiceSwitch() end

    -- 1. After a Path is sent, the next step says it is with Inner Council.
    local sentLine = "Your Path is with Inner Council. It waits for 3 seals"
    for _, rank in ipairs({"Initiate", "Squire"}) do
        local pick = rns.whatNow({rank = rank, hasPath = false, pathSent = true})
        check(pick.text == sentLine and pick.view == "plan", "a sent Path waits, for the " .. rank .. ": " .. tostring(pick.text))
        check(rns.whatNow({rank = rank, hasPath = false}).text == "Plan your Path and send it to Inner Council", "with none sent the " .. rank .. " plans one")
    end
    check(rns.whatNow({rank = "Knight", pathSent = true}).text ~= sentLine, "a Knight has no Path to wait for")
    bl("practice squire"); if not re.UDLBlackLedgerFrame.shown then bl("") end
    local sdb = penv.db
    local keepPlan, keepPath, keepDec = sdb.myPlan, sdb.path, sdb.decisions
    sdb.path, sdb.myPlan, sdb.decisions = nil, nil, nil
    local _, said = bl("now")
    print("M6 now, nothing sent: " .. said)
    check(not said:find(sentLine, 1, true), "/bl now with no Path sent does not say it waits: " .. said)
    sdb.myPlan = {json = "{}", draftId = "M6-DRAFT", delivery = {}}
    _, said = bl("now")
    check(said:find(sentLine, 1, true), "/bl now after sending says the Path is with Inner Council: " .. said)
    RP.openView("path")
    print("M6 My Path: " .. tostring(penv.pathHeading and penv.pathHeading.text) .. " | " .. tostring(penv.pathDetails and penv.pathDetails.text))
    check(penv.pathHeading.text == "Your Path is with Inner Council", "My Path says the Path is with Inner Council: " .. tostring(penv.pathHeading.text))
    sdb.decisions = {["M6-DRAFT"] = {status = "Revision required"}}
    _, said = bl("now")
    check(not said:find(sentLine, 1, true), "a Path sent back for changes is planned again: " .. said)
    sdb.myPlan, sdb.path, sdb.decisions = keepPlan, keepPath, keepDec

    -- 12. The status line of the character before does not stay after a practice switch.
    penv.status:SetText("Path sent. M6")
    bl("practice officer")
    check(not tostring(penv.status:GetText() or ""):find("M6", 1, true), "a practice switch clears the line of the character before: " .. tostring(penv.status:GetText()))

    -- 2. /bl ready says it once.
    local _, r1 = bl("ready")
    print("M6 ready: " .. r1)
    check(count(r1, "Ready check") == 1, "/bl ready prints one line: " .. r1)

    -- 3 and 4. Help says /bl, and a topic lists its own commands.
    local _, all, nAll = bl("help all")
    check(not all:find("/blackledger", 1, true) and nAll > 80, "/bl help all says /bl everywhere: " .. nAll)
    local _, pvp, nPvp = bl("help pvp")
    print("M6 help pvp (" .. nPvp .. "):\n" .. pvp)
    for _, w in ipairs({"warroom", "sacrifice", "lastword", "mission", "bloodmoon", "wars", "hunted"}) do check(pvp:find("/bl " .. w, 1, true), "/bl help pvp lists /bl " .. w) end
    check(nPvp < 45 and not pvp:find("/bl raidplan", 1, true) and not pvp:find("/bl bingo", 1, true), "/bl help pvp lists no raid or guild night command: " .. nPvp)
    local _, gh, nGh = bl("help guild")
    print("M6 help guild (" .. nGh .. "):\n" .. gh)
    check(nGh >= 5 and nGh < 25 and not gh:find("/bl gametest", 1, true) and not gh:find("/bl capped", 1, true) and not gh:find("/bl ghost", 1, true), "/bl help guild lists guild commands only: " .. nGh)
    check(gh:find("/bl bingo", 1, true) and gh:find("/bl totals", 1, true), "/bl help guild lists bingo and totals")
    local _, raid, nRaid = bl("help raid")
    check(nRaid > 1 and nRaid < 25 and raid:find("/bl raidplan", 1, true), "/bl help raid still matches by word: " .. nRaid)

    -- 5. Commands that open a window: what is seen.
    for _, w in ipairs({"haul", "unlocks", "reap", "lfg", "bingo", "warroom", "raidloot"}) do
        if re.UDLBlackLedgerFrame.shown then bl("") end
        pcall(RP.boxHide); pcall(RP.spHide)
        local before = visible()
        local _, out, n = bl(w)
        local seen = re.UDLBlackLedgerFrame.shown or RP.box and RP.box:IsShown() or RP.spFrame and RP.spFrame:IsShown()
        print(("M6 opens %s: printed %d [%s] window %s view %s box %s visible %d to %d"):format(w, n, out, tostring(re.UDLBlackLedgerFrame.shown), tostring(RP.nav and RP.nav.view),
            tostring(RP.box and RP.box:IsShown() and RP.box.spec and RP.box.spec.title), before, visible()))
        check(n > 0 or seen, "/bl " .. w .. " shows a window or says something")
    end
    pcall(RP.boxHide); pcall(RP.spHide)
    if not re.UDLBlackLedgerFrame.shown then bl("") end

    -- 7. The Blood Moon while it is up.
    local _, bm = bl("bloodmoon start")
    print("M6 bloodmoon start: " .. bm)
    _, bm = bl("bloodmoon")
    print("M6 bloodmoon: " .. bm)
    check(bm:find("min left", 1, true) and not bm:find("Officers start one", 1, true), "/bl bloodmoon while one is up says how long, not how to start: " .. bm)
    for _, w in ipairs({"end", "stop"}) do
        local _, e, n = bl("bloodmoon " .. w)
        check(n == 1 and e:find("ends by itself", 1, true) and e:find("min", 1, true), "/bl bloodmoon " .. w .. " says it ends by itself, and when: " .. e)
    end
    penv.db.bloodMoon = nil
    _, bm = bl("bloodmoon")
    check(bm:find("Officers start one on the War Room", 1, true), "with none up, /bl bloodmoon says who starts one: " .. bm)
    local _, e = bl("bloodmoon end")
    check(e:find("No Blood Moon is up", 1, true), "with none up, /bl bloodmoon end says so: " .. e)

    -- 8. /bl mission: one line for each mission.
    local _, mi, nMi = bl("mission")
    print("M6 mission (" .. nMi .. "):\n" .. mi)
    check(not mi:find("Pick: ", 1, true) and not mi:find(". Strike", 1, true) and nMi >= 2, "/bl mission prints a line for each mission: " .. nMi)

    -- 10. Buttons that said nothing.
    RP.openView("worldpvp")
    for i, b in ipairs(RP.wantedButtons) do
        penv.status:SetText("")
        b.scripts.OnClick(b)
        print("M6 " .. tostring(b.text) .. ": " .. tostring(penv.status:GetText()))
        check(tostring(penv.status:GetText() or "") ~= "", tostring(b.text) .. " answers with a line")
    end
    RP.showTrackerOptions("daily")
    local menu = re.UDLBlackLedgerTrackerOptions
    local at = #re.printed
    menu.all.scripts.OnClick(menu.all)
    print("M6 use on all: " .. tostring(re.printed[#re.printed]))
    check(#re.printed == at + 1 and tostring(re.printed[#re.printed]):find("every tracker", 1, true), "Use on all trackers answers with a line")
    menu.undo.scripts.OnClick(menu.undo); menu:Hide()

    -- 9. The loot rule box of a raid that has begun and has no rule: Pick, not Change.
    do
        local e = {id = "M6-EV", title = "M6 raid", startsAt = "2000-01-01 20:00", organizer = penv.me}
        local ok, err = pcall(RP.rlRuleBox, e)
        local labels, f = {}, RP.box
        if ok and f and f.spec then for _, row in ipairs(f.spec.rows()) do if row.buttons then labels[#labels+1] = tostring(row.buttons[1][1]) end end end
        print("M6 loot rule buttons: " .. tostring(ok) .. " " .. tostring(err) .. " " .. table.concat(labels, ","))
        check(#labels > 0 and not table.concat(labels, ","):find("Change", 1, true), "with no rule yet every loot rule button reads Pick: " .. table.concat(labels, ","))
        pcall(RP.boxHide)
    end

    -- 13. A closed screen names the rank it is for.
    bl("practice recruit")
    local _, d = bl("deeds")
    check(d:find("Deeds is for Inner Council", 1, true), "a Recruit is told Deeds is for Inner Council: " .. d)
    check(RP.shutWho("placebounty") == "Place Bounty is closed. It is for Knights and Inner Council", "Place Bounty names who holds the right: " .. tostring(RP.shutWho("placebounty")))
    check(RP.shutWho("examine"):find("is for Knights", 1, true) and RP.shutWho("decree"):find("is for Knights and Inner Council", 1, true), "Knight screens name Knights")

    -- 6. A finished run starts with a capital.
    local fh = io.open("addon/UDLBlackLedger/Panel.lua")
    local src = fh and fh:read("*a") or ""; if fh then fh:close() end
    check(src:find("Black Ledger: Run complete. ", 1, true) and not src:find("Black Ledger: run complete", 1, true), "the finished run line starts with a capital")

    bl("practice end")
    check(#re.sent == sentBefore and not RP.practice, "nothing went to the real guild, and practice is over")
    rdb.ui.features = keepFeatures
    re.game.inInstance, re.game.kind, re.GetGuildInfo = keepInstance, keepKind, keepGuild
end
