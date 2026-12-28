do
    -- 0.267.0: the owner's decisions 274, 275, 282 and 285 of 28 December 2026.
    local ns, G, PE, env = vigil.ns, vigil.ns.panel, vigil.ns.panelEnv, vigil.env
    local db = env.UDLBlackLedgerCharDB
    local keepOff = ns.ownOffset
    local MON = 1798416000 + 43200   -- Monday 28 December 2026, 12:00 UTC
    local function at(hours) ns.ownOffset = function() return hours * 3600 end end
    local has = type(ns.weekReset) == "function" and type(ns.dayTurn) == "function" and type(ns.backAt) == "function"
    check(has, "0.267.0 (274, 275): one place words when a day and a week turn")
    if has then
        -- 274: fixed UTC moments on the member's own clock, the game's reset by name, the Progress Report by its own Monday.
        at(1)
        check(ns.weekReset("standings", MON) == "Resets Monday 01:00 your time" and ns.weekReset("rite", MON) == "Resets Tuesday 01:00 your time"
            and ns.weekReset("omens", MON) == "Resets Thursday 01:00 your time", "274: an hour east of UTC: " .. ns.weekReset("standings", MON))
        at(-5)
        check(ns.weekReset("draft", MON) == "Resets Sunday 19:00 your time" and ns.weekReset("bingo", MON) == "Resets Monday 19:00 your time"
            and ns.weekReset("omens", MON) == "Resets Wednesday 19:00 your time", "274: Eastern time names the evening before: " .. ns.weekReset("draft", MON))
        at(5.5)
        check(ns.weekReset("crown", MON) == "Resets Monday 05:30 your time", "274: a half hour zone: " .. ns.weekReset("crown", MON))
        check(ns.weekReset("season", MON) == "Resets with the game's weekly reset" and ns.weekReset("grounds") == ns.weekReset("zone")
            and ns.weekReset("cityraid") == ns.weekReset("season"), "274: what follows the game says so")
        check(ns.weekReset("chronicle", MON) == "Resets Monday 00:00 your time" and ns.weekReset("nothing", MON) == "", "274: the Progress Report turns on your own Monday")
        -- No reset moved: the moment named is where each week's own count turns.
        local T = 1799020800   -- Monday 4 January 2027, 00:00 UTC
        check(ns.weekKey(T - 1) ~= ns.weekKey(T) and ns.weekKey(T) == ns.weekKey(T + 86400 * 7 - 1) and ns.mondayWeek(T - 1) ~= ns.mondayWeek(T), "274: Monday 00:00 UTC is still where the week turns")
        check(ns.riteWeek(T + 86400 - 1) ~= ns.riteWeek(T + 86400) and ns.riteWeek(T) == ns.riteWeek(T + 86399) and ns.bingoWeek(T + 86400) == ns.riteWeek(T + 86400),
            "274: the Rite and bingo still turn on Tuesday 00:00 UTC")
        check(ns.omenWeek(T + 3 * 86400 - 1) ~= ns.omenWeek(T + 3 * 86400) and ns.resetWeekStart(MON) == ns.RESET_ANCHOR + math.floor((MON - ns.RESET_ANCHOR) / 604800) * 604800,
            "274: Omens still turn on Thursday, and the game week where it did")
        -- The screens' one line: it ends with the reset, and stays within 84 letters in every time zone.
        local long, worst = 0, ""
        for h = -12, 14 do
            at(h)
            for key, what in pairs({standings = "standings", grounds = "grounds", season = "season", chronicle = "chronicle"}) do
                local line = ns.shapeLine(key, nil)
                if line:sub(-#ns.weekReset(what)) ~= ns.weekReset(what) then worst = key .. " does not end with it" end
                if #line > long then long = #line; if #line > 84 then worst = line end end
            end
        end
        check(worst == "" and long <= 84, "274: Leaderboard, Claimed Grounds, War Season and Progress Report name the reset in one line of 84: " .. long .. " " .. worst)
        check(ns.shapeLine("daily", nil) == "Three small tasks a day, and thanks for the members who helped you" and ns.shapeOf("daily").week == nil,
            "274: a screen with no week keeps its line")
        at(-5)
        -- 275: the hour daily limits turn, never the word tomorrow.
        check(ns.dayTurn(MON) == "19:00 your time" and ns.backAt(MON) == "Back at 19:00 your time", "275: 00:00 UTC is 19:00 Eastern: " .. ns.backAt(MON))
        at(1); check(ns.backAt(MON) == "Back at 01:00 your time", "275: and 01:00 an hour east")
        at(-5)
        local paid, key = ns.pvePart(db, "paid"), ns.MISSION_PAY.key
        local was = paid[key]
        paid[key] = {period = "d" .. ns.dayKey(MON), n = 99, ids = {}}
        local got, why = ns.missionPick(db, "hold", nil, MON)
        check(got == nil and why == "Today's mission is done. New missions at 19:00 your time", "275: a mission done says the hour: " .. tostring(why))
        check(ns.missionDone(db, MON) and not ns.missionDone(db, MON + 43200), "275: and the limit still turns at 00:00 UTC")
        paid[key] = was
        check(select(2, ns.missionPick(db, "dance", nil, MON)) == "Pick hold, strike or scout", "275: other refusals read as before")
    end
    ns.ownOffset = keepOff
    -- 285: one member's rank reads Officer or Arch Lich. The body and the value keep their name.
    check(type(ns.rankShown) == "function" and ns.rankShown("Inner Council", "Officer") == "Officer" and ns.rankShown("Inner Council", "Arch Lich") == "Arch Lich"
        and ns.rankShown("Inner Council") == "Officer", "285: an Officer's rank reads Officer, the Arch Lich's reads Arch Lich")
    if ns.rankShown then
        check(ns.rankShown("Knight", nil) == "Knight" and ns.rankShown("Squire") == "Squire" and ns.rankShown(nil) == nil, "285: other ranks read as they did")
        check(ns.udlRank("Officer", 1) == "Inner Council" and ns.udlRank("Anything", 0) == "Inner Council" and ns.councilSeat("Officer", 1) == "Officer",
            "285: the value kept in records is still Inner Council")
        local d = table.concat(ns.rosterDetail({name = "Graveth", rank = "Inner Council", seat = "Officer", entry = "2026-12-01"}), " | ")
        check(d:find("Officer since 2026-12-01", 1, true) and not d:find("Inner Council since", 1, true), "285: the roster's detail: " .. d)
        local k = table.concat(ns.rosterDetail({name = "Duskhelm", rank = "Knight", entry = "2026-12-01"}), " | ")
        check(k:find("Knight since 2026-12-01", 1, true), "285: a Knight's detail reads as before: " .. k)
        local lines = ns.breakLines({days = 9, rank = ns.rankShown("Inner Council", "Officer"), promoted = 0, joined = 0})
        check(lines[2].text:find("Rank news: you are Officer.", 1, true), "285: back from a break: " .. tostring(lines[2].text))
    end
    -- 285 on Home, in practice as an Officer: the card under the name.
    do
        local RP, re, rns = rumor.ns.panel, rumor.env, rumor.ns
        local function bl(text) return pcall(re.SlashCmdList.UDLBLACKLEDGER, text) end
        local wasGuild, wasIn = re.GetGuildInfo, re.IsInGuild
        re.GetGuildInfo = function(unit) if unit == "player" then return "Undead Lords" end end
        re.IsInGuild = function() return true end
        if not RP.practiceShown() then RP.practiceSwitch() end
        bl("practice reset"); bl("practice officer")
        pcall(RP.openView, "examine")
        local bad, seen = nil, 0
        for _, w in ipairs(re.frames) do
            if w.IsVisible and w:IsVisible() then
                local list = {w}
                for _, x in ipairs(rawget(w, "regs") or {}) do if x.shown then list[#list+1] = x end end
                for _, x in ipairs(list) do
                    local t = type(x.text) == "string" and x.text or ""
                    seen = seen + 1
                    if t:find("UDL rank: Inner Council", 1, true) then bad = t end
                end
            end
        end
        check(RP.practice and seen > 20 and not bad, "285: an Officer's card on Home does not read UDL rank: Inner Council")
        bl("practice end")
        re.GetGuildInfo, re.IsInGuild = wasGuild, wasIn
    end
    -- 282: Deed evidence. Send evidence first and crimson, the rest under More.
    check(G.moreButton ~= nil and G.sayCodeButton ~= nil and G.citeButton ~= nil and type(G.evidenceMore) == "function", "282: Deed evidence has More")
    if G.moreButton and db.path and db.path.quests and db.path.quests[1] then
        if not env.UDLBlackLedgerFrame.shown then env.SlashCmdList.UDLBLACKLEDGER() end
        local feats = {}
        for _, k in ipairs({"byhand", "fulllog", "deedpage"}) do feats[k] = G.featureOn(k) end
        ns.setFeature(db.ui, "byhand", true); ns.setFeature(db.ui, "fulllog", false)
        vigil.click("Quest journal"); vigil.click("Prepare evidence")
        PE.refresh()
        check(G.nav.view == "evidence" and G.moreButton.shown and G.moreButton.text == "More", "282: More shows on Deed evidence")
        check(not G.attachLogButton.shown and not G.citeButton.shown and not G.sayCodeButton.shown and not G.byHandButton.shown, "282: the four are off the row")
        check(ns.modernMain("evidence", "Send evidence") and not ns.modernMain("evidence", "More"), "282: Send evidence is the crimson one and More is dark")
        local _, _, _, sx, sy = G.sendButton:GetPoint(1)
        local _, _, _, mx, my = G.moreButton:GetPoint(1)
        check(sx == 0 and sy == my and G.sendButton:GetHeight() == G.moreButton:GetHeight() and (G.sendButton.shown and mx > sx or not G.sendButton.shown and mx == 0),
            "282: Send evidence stands first, More on the same line and of the same height: " .. tostring(mx) .. " " .. tostring(my))
        vigil.click("More")
        local names = {}
        for _, row in ipairs(G.box and G.box:IsShown() and G.box.rows or {}) do for _, w in ipairs(row.btn) do if w.shown then names[#names+1] = w.text end end end
        check(G.boxIs("evidencemore") and table.concat(names, ", ") == "Attach game log, Cite attendance, Say code, By hand", "282: More opens the four as a list: " .. table.concat(names, ", "))
        check(G.nav.view == "evidence", "282: and it is no new screen")
        -- Each does what its button did.
        local code = db.evidenceCodes and db.evidenceCodes[db.path.id .. "/" .. db.path.quests[PE.selected]]
        env.chat = {}
        vigil.pick("Say code")
        check(code and env.chat[1] and env.chat[1].kind == "SAY" and env.chat[1].text == "Black Ledger evidence code " .. code
            and tostring(PE.status.text):find("Code said in /say", 1, true), "282: Say code says the code: " .. tostring(PE.status.text))
        check(not G.boxIs("evidencemore"), "282: the list closes after a pick")
        local open = G.byHandOpen
        vigil.click("More"); vigil.pick("By hand")
        check(G.byHandOpen == not open and tostring(PE.status.text):find("website route", 1, true), "282: By hand opens or folds the website route: " .. tostring(PE.status.text))
        check(G.pasteJudgmentButton.shown == (G.byHandOpen and true or false) and not G.byHandButton.shown, "282: Paste judgment follows it, and By hand stays on the list")
        vigil.click("More"); vigil.pick("By hand")
        check(G.byHandOpen == open, "282: and back")
        local input = env.UDLBlackLedgerEvidenceInput
        local text = input:GetText()
        vigil.click("More"); vigil.pick("Attach game log")
        check(input:GetText() ~= text and input:GetText():find("Game log:", 1, true) or tostring(PE.status.text):find("game log has nothing", 1, true)
            or tostring(PE.status.text):find("Too much to attach", 1, true), "282: Attach game log attaches, or says why not: " .. tostring(PE.status.text))
        input:SetText(text)
        G.boxHide()
        vigil.click("More"); vigil.pick("Cite attendance")
        check(input:GetText():find("Attendance: ", 1, true) or tostring(PE.status.text):find("No guild event attendance", 1, true), "282: Cite attendance cites, or says why not: " .. tostring(PE.status.text))
        check(G.boxIs("evidencemore"), "282: the list stays for a second event")
        input:SetText(text)
        G.boxHide()
        -- A line is left out as its button was.
        ns.setFeature(db.ui, "fulllog", true); ns.setFeature(db.ui, "byhand", false)
        PE.refresh()
        vigil.click("More")
        names = {}
        for _, row in ipairs(G.box and G.box:IsShown() and G.box.rows or {}) do for _, w in ipairs(row.btn) do if w.shown then names[#names+1] = w.text end end end
        check(table.concat(names, ", ") == "Cite attendance, Say code" and not G.attachLogButton.shown and not G.byHandButton.shown,
            "282: with Whole log at send and no folded website route, the list has two: " .. table.concat(names, ", "))
        G.boxHide()
        for k, on in pairs(feats) do ns.setFeature(db.ui, k, on) end
        PE.refresh()
    end
end
