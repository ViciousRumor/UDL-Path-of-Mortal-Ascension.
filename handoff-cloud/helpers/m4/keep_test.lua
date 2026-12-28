-- 0.267.0: the owner's answers 277, 278, 280 and 281: which screens are listed where.
do
    collectgarbage("setpause", 115)
    local function click(b) b.scripts.OnClick(b, "LeftButton") end
    local function heard(c, fn)
        local out, keep = {}, c.env.print
        local own = rawget(c.ns.panelEnv, "print")
        c.env.print = function(...) out[#out + 1] = tostring((...)) end
        local ok, err = pcall(fn)
        c.env.print = keep
        rawset(c.ns.panelEnv, "print", own)
        if not ok then error(err, 0) end
        return table.concat(out, "\n")
    end
    local function tabsOf(G) local row = {} for _, t in ipairs(G.TABS) do if G.tabButtons[t.key].shown then row[#row + 1] = t.key end end return row end
    -- The row of tabs: the same width each, the same gap, from the left pad to the right pad of a window 736 wide.
    local function even(c, G)
        local D, row, ok = c.ns.MODERN, tabsOf(G), true
        local w = (D.width - 2 * D.tabPad - (#row - 1) * D.tabGap) / #row
        for i, key in ipairs(row) do
            local b = G.tabButtons[key]
            local _, _, _, x = b:GetPoint(1)
            if math.abs(b.width - w) > 0.01 or math.abs(x - (D.tabPad + (i - 1) * (w + D.tabGap))) > 0.01 then ok = false end
        end
        return ok and D.width == 736 and D.height <= 500
    end
    local function tabCards(G, key) for _, t in ipairs(G.TABS) do if t.key == key then return t.cards end end end
    local function par(w) local p = rawget(w, "parentFrame"); if type(p) == "table" then return p end return w.parent end
    local function has(list, key) for _, k in ipairs(list) do if k == key then return true end end return false end

    -- Decide 281: Member Record and Mentor Evaluation are listed under Order.
    do
        local P = rumor.ns.panelEnv
        local G, ui, ns = P.G, P.db.ui, rumor.ns
        if not rumor.env.UDLBlackLedgerFrame.shown then rumor.env.SlashCmdList.UDLBLACKLEDGER() end
        check(G.tabOf.memberrecord == "order" and G.tabOf.evaluation == "order", "0.267.0 (281): both screens belong to the Order tab")
        check(has(tabCards(G, "order"), "memberrecord") and has(tabCards(G, "order"), "evaluation") and not has(tabCards(G, "guild"), "memberrecord") and not has(tabCards(G, "guild"), "evaluation"),
            "0.267.0 (281): Order lists them and Guild does not")
        check(G.tabOf.roster == "guild" and has(tabCards(G, "guild"), "roster"), "0.267.0 (281): the Guild Roster stays under Guild")
        local merges = ui.features and ui.features.merges
        ns.setFeature(ui, "merges", false)
        G.openTab("order")
        check(P.cards.memberrecord.shown and P.cards.evaluation.shown and not P.cards.memberrecord.offMenu and par(P.cards.memberrecord) == G.sideFrames.order
            and par(P.cards.evaluation) == G.sideFrames.order, "0.267.0 (281): Inner Council has both rows in the Order list")
        check(G.titles.memberrecord == "Member Record" and G.titles.evaluation == "Mentor Evaluation", "0.267.0 (281): the names stay")
        click(P.cards.memberrecord)
        check(G.nav.view == "memberrecord" and G.nav.tab == "order" and G.headerTitle.text == "MEMBER RECORD", "0.267.0 (281): Member Record opens and lights Order: " .. tostring(G.headerTitle.text))
        click(P.cards.evaluation)
        check(G.nav.view == "evaluation" and G.nav.tab == "order", "0.267.0 (281): Mentor Evaluation opens and lights Order")
        -- With Merged screens on they are tabs of the Guild Roster, as before, and the Guild tab is lit there.
        ns.setFeature(ui, "merges", true); P.refresh()
        G.openView("roster"); G.openView("evaluation")
        check(G.nav.view == "evaluation" and G.nav.tab == "guild" and G.headerTitle.text == "GUILD ROSTER: MENTOR EVALUATION", "0.267.0 (281): merged, it opens under the Roster and lights Guild: " .. tostring(G.nav.tab))
        ui.features.merges = merges; P.refresh()
        local MP, VPn = morth.ns.panelEnv, vigil.ns.panelEnv
        check(MP.cards.memberrecord.shown and MP.cards.evaluation.shown, "0.267.0 (281): a Knight has both, as before")
        check(not VPn.cards.memberrecord.shown and not VPn.cards.evaluation.shown, "0.267.0 (281): a Squire has neither, as before")
        check(G.HANDBOOK_NOTES["path-13"]:find("Member Record (Order tab)", 1, true) and G.HANDBOOK_NOTES["path-15"]:find("Mentor Evaluation (Order tab)", 1, true),
            "0.267.0 (281): the handbook notes say Order tab")
        -- Inner Council's Order page has two columns now, so a card's words must fit half the page at the largest text.
        local first = P.cards.reviews.caption.text:gsub("%. .*", "")
        check(#P.cards.blooding.caption.text <= 41 and #first <= 41 and not first:find(",", 1, true), "0.267.0 (281): the two long Order cards have a first sentence that fits two columns: " .. first)
        G.openTab("home")
    end

    -- Decide 280: Seals is first in the Council list, and the Home next step names it with the count of your own seals.
    do
        local P = rumor.ns.panelEnv
        local G, db, ns = P.G, P.db, rumor.ns
        check(tabCards(G, "council")[1] == "seals", "0.267.0 (280): Seals is the first screen of the Council tab")
        local order = db.ui.order.council; db.ui.order.council = nil
        local list
        for _, t in ipairs(G.TABS) do if t.key == "council" then list = G.tabCards(t) end end
        check(list[1] == "seals" and P.cards.seals.shown, "0.267.0 (280): and first in Inner Council's own list")
        db.ui.order.council = order
        check(ns.NOW_ORDER[1] == "seals", "0.267.0 (280): Seals is the first thing What should I do now looks at")
        db.seals = db.seals or {}
        local before = #G.sealsWaitingOnMe()
        local json = '{"schema":"udl.admission","version":1}'
        db.seals.t267a = {json = json, schema = "udl.admission", subject = "Testa", sealers = {}, to = {}, receivedAt = 1}
        db.seals.t267b = {json = json, schema = "udl.admission", subject = "Testb", sealers = {Sorrowin = "Officer"}, to = {}, receivedAt = 2}
        db.seals.t267c = {json = json, schema = "udl.admission", subject = "Testc", sealers = {[P.me] = "Officer"}, to = {}, receivedAt = 3}
        db.seals.t267d = {json = json, schema = "udl.admission", subject = "Testd", sealers = {}, to = {}, receivedAt = 4, done = true}
        local n = before + 2
        local whatnow = db.ui.features and db.ui.features.whatnow
        ns.setFeature(db.ui, "whatnow", true)
        local sample = G.ezSample; G.ezSample = nil
        check(#G.sealsWaitingOnMe() == n and G.badgeCounts().seals == n, "0.267.0 (280): two more wait for this seat holder's own seal. One sealed already and one done are not counted: " .. tostring(G.badgeCounts().seals))
        local pick = G.whatNow()
        check(pick and pick.view == "seals" and pick.text == n .. " waiting on Seals", "0.267.0 (280): the next step names Seals with that count: " .. tostring(pick and pick.text))
        db.seals.t267a.sealers[P.me] = "Officer"
        check(G.badgeCounts().seals == n - 1, "0.267.0 (280): your own seal on one takes it off the count")
        local seat = P.roster[P.me].seat
        P.roster[P.me].seat = nil
        print("NOTE 280: Inner Council with no seat, Seals count " .. tostring(G.badgeCounts().seals) .. ", next step " .. tostring(G.whatNow().text))
        P.roster[P.me].seat = seat
        db.seals.t267a, db.seals.t267b, db.seals.t267c, db.seals.t267d = nil, nil, nil, nil
        check(#G.sealsWaitingOnMe() == before, "0.267.0 (280): the test records are gone")
        local after = G.whatNow()
        check(before > 0 or not (after and after.view == "seals"), "0.267.0 (280): with nothing to seal the next step is not Seals")
        db.ui.features.whatnow = whatnow; G.ezSample = sample
        local VG = vigil.ns.panelEnv.G
        check(not vigil.ns.panelEnv.cards.seals.shown and (VG.badgeCounts().seals or 0) == 0, "0.267.0 (280): a Squire has no Seals and no count")
    end

    -- Decide 277 and 278, as a Recruit in Simple mode.
    do
        local P = bone.ns.panelEnv
        local G, ui, ns = P.G, P.db.ui, bone.ns
        if not bone.env.UDLBlackLedgerFrame.shown then bone.env.SlashCmdList.UDLBLACKLEDGER() end
        check(P.roster[P.me].rank == "Recruit", "Bone is a Recruit")
        local keepFeatures, keepGroups, keepHidden = ui.features, ui.setupGroups, ui.hidden
        ui.features, ui.hidden = {}, {}
        ns.setFeature(ui, "starter", true); ui.setupGroups = nil
        G.openTab("home")
        -- 277
        check(P.cards.handbook.shown and P.cards.guildmap.shown, "0.267.0 (277): Simple mode lists the Handbook and the Guild Map")
        check(not P.cards.polls.shown and not P.cards.standings.shown and P.cards.calendar.shown and P.cards.roster.shown and P.cards.guildnotices.shown, "0.267.0 (277): the other Guild screens are as before")
        check(ns.starterShows("guild", "handbook") and ns.starterShows("guild", "guildmap") and not ns.starterShows("guild", "polls") and not ns.starterShows("guild", "words"), "0.267.0 (277): the rule keeps those two only")
        check(G.canReach("handbook") and not G.starterShut("handbook") and not G.starterShut("guildmap") and G.starterShut("polls"), "0.267.0 (277): a First Steps row finds the Handbook open, not locked")
        G.openTab("guild")
        check(G.nav.tab == "guild" and G.rows.handbook.shown and G.rows.guildmap.shown, "0.267.0 (277): both are on the Guild tab's page")
        click(P.cards.handbook)
        check(G.nav.view == "handbook" and P.views.handbook.shown, "0.267.0 (277): the Handbook opens from the list")
        click(P.cards.guildmap)
        check(G.nav.view == "guildmap" and P.views.guildmap.shown, "0.267.0 (277): the Guild Map opens from the list")
        G.openTab("home")
        local open = ns.STARTER_OPEN; ns.STARTER_OPEN = {}
        P.refresh()
        check(not P.cards.handbook.shown and not P.cards.guildmap.shown, "0.267.0 (277): it is this rule that keeps them")
        ns.STARTER_OPEN = open; P.refresh()
        check(#ns.FEATURE_BY.starter.line <= 84 and ns.FEATURE_BY.starter.line:find("Handbook and Guild Map", 1, true) and ns.wordFind("Simple mode"), "0.267.0 (277): Simple mode's line names them")
        -- 278
        G.openTab("home")
        local row = table.concat(tabsOf(G), " ")
        check(row == "home mypath guild order settings", "0.267.0 (278): a Recruit in Simple mode has five tabs, none with 0 screens: " .. row)
        check(even(bone, G), "0.267.0 (278): the five share the row evenly")
        for _, key in ipairs(tabsOf(G)) do
            local n = 0
            for _, c in ipairs(tabCards(G, key) or {}) do if P.cards[c].shown and not ui.hidden[c] then n = n + 1 end end
            check(n > 0 or key == "home" or key == "settings", "0.267.0 (278): a shown tab has a screen: " .. key)
        end
        G.nav = {tab = "pvp"}; P.activeView = nil; G.apply()
        check(G.nav.tab == "home" and G.tabFrames.home.shown and not G.tabFrames.pvp.shown, "0.267.0 (278): a tab that is not shown is not open. Home is")
        local said = heard(bone, function() bone.env.SlashCmdList.UDLBLACKLEDGER("warroom") end)
        print("NOTE 278: /bl warroom in Simple mode says: " .. said .. " | view " .. tostring(G.nav.view))
        check(said:find("Settings", 1, true) and G.nav.view ~= "warroom" and not G.tabButtons.pvp.shown, "0.267.0 (278): a command to a hidden tab's screen says its line: " .. said)
        said = heard(bone, function() bone.env.SlashCmdList.UDLBLACKLEDGER("seals") end)
        print("NOTE 278: /bl seals as a Recruit says: " .. said .. " | status " .. tostring(P.status.text))
        check(G.nav.view ~= "seals" and not G.tabButtons.council.shown, "0.267.0 (278): a command to a rank's screen opens nothing")
        -- A screen becomes available: the tab is back.
        ui.setupGroups = {PvE = true}; P.refresh(); G.openTab("home")
        row = table.concat(tabsOf(G), " ")
        check(row == "home mypath guild pve order settings" and P.cards.runs.shown and even(bone, G), "0.267.0 (278): with a PvE screen the PvE tab is back, and six share the row: " .. row)
        click(G.tabButtons.pve)
        check(G.nav.tab == "pve" and G.tabFrames.pve.shown and not G.overview.pve.caption.text:find("0 screens", 1, true), "0.267.0 (278): it opens on its screens: " .. tostring(G.overview.pve.caption.text))
        ui.setupGroups = nil
        ns.setFeature(ui, "starter", false); P.refresh(); G.openTab("home")
        row = table.concat(tabsOf(G), " ")
        check(row == "home mypath guild pvp pve order settings" and even(bone, G), "0.267.0 (278): with Simple mode off a Recruit has PvP and PvE too: " .. row)
        ui.features, ui.setupGroups, ui.hidden = keepFeatures, keepGroups, keepHidden
        P.refresh(); G.openTab("home")
        local RG = rumor.ns.panelEnv.G
        RG.openTab("home")
        check(#tabsOf(RG) == 8 and even(rumor, RG), "0.267.0 (278): Inner Council has all eight tabs, evenly: " .. table.concat(tabsOf(RG), " "))
    end
end

