local addonName, ns = ...
setfenv(1, ns.panelEnv)
-- The Black Ledger: comfort and trust on the screens (0.238.0). Comfort.lua holds the rules.

-- 243 Kinder streaks: one line on where the streak stands. kind: "whispers" or "omens". from: the records read.
-- One missed day a week pauses a streak. A second one resets it. The best stays on record (Myrkul.lua, ns.streakMiss).
function G.kindLine(kind, from)
    if not G.featureOn("kindstreaks") or not from then return nil end
    local today = G.localDay(G.serverNow())
    local s = kind == "whispers" and ns.whispers(from) or ns.omens(from)
    local unit = kind == "whispers" and "day" or "Bloodtide"
    local best = math.max(tonumber(s.bestStreak) or 0, s.streak)
    if s.streak == 0 then
        if s.resetDay and today - s.resetDay <= 7 then
            return ("Your streak reset after a second missed %s %s. Best %d stays on record."):format(unit, ns.streakSpan("in a week", "within %d days"), best)
        end
        return nil
    end
    if s.pauseDay and today - s.pauseDay <= 1 then
        return ("A missed %s paused your streak at %d. Miss another %s and it resets."):format(unit, s.streak, ns.streakSpan("this week", "within %d days"))
    end
    local wait = ns.streakPauseIn(s, today)
    if wait == 0 then return ("One missed %s %s pauses your streak. Your pause is ready."):format(unit, ns.streakSpan("a week", "every %d days")) end
    return ("Pause used. Ready again in %s. A missed %s before then resets the streak."):format(ns.plural(wait, "day"), unit)
end

-- 244 What the Ledger reads: one page over Settings ---------------------------------------------------------------
function G.readsPane()
    local P, fresh = G.subPane("settings", "reads")
    if fresh then
        P.page = scrollText(P, "UDLBlackLedgerReadsScroll", -24, 36)
        P.back = action(P, 0, 130, "Back to Settings", function() G.readsOpen = nil; refresh() end)
        if G.skin then pcall(G.skin, P.back) end
    end
    P.head:SetText("What the Black Ledger reads, never reads and shares")
    local lines = {}
    for _, s in ipairs(ns.LEDGER_READS) do
        lines[#lines + 1] = s.head .. ":"
        for _, l in ipairs(s.lines) do lines[#lines + 1] = "• " .. l end
    end
    P.page(table.concat(lines, "\n"), function() end)
end
function G.readsDraw()
    if G.readsOpen and G.featureOn("ledgerreads") and G.nav and G.nav.view == "settings" then return G.readsPane() end
    G.readsOpen = nil
    if G.subPanes and G.subPanes.settings then G.subPane("settings", nil) end
end
function G.buildReadsSettings()
    G.settingRow("What it reads", true)
    local label, row = G.settingRow("What it reads, never reads and shares")
    local b = G.settingButton(row, 470, 80, "Read", function() G.readsOpen = true; refresh() end)
    G.settingRefresh[#G.settingRefresh + 1] = function()
        local on = G.featureOn("ledgerreads")
        b:SetShown(on)
        label:SetText(on and "What it reads, never reads and shares, in one-line facts" or "Off in Settings, Feature switches")
    end
end

-- 245 Last heard: one small line at the foot of a screen that shows shared records ---------------------------------
function G.heardSync()
    local f = G.heardText
    if not f then
        f = frame:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
        f:SetJustifyH("RIGHT")
        if f.SetWordWrap then f:SetWordWrap(false) end
        G.heardText = f
    end
    local view = G.nav and G.nav.view
    local line = db and view and G.featureOn("lastheard") and ns.heardLine(db, view, G.serverNow()) or nil
    f:SetShown(line ~= nil)
    if line then
        local C = ns.MODERN_COLORS.muted
        f:SetTextColor(C[1], C[2], C[3])
        f:SetText(line)
    end
    G.fitFooter()
end

-- 246 Back from a break: one private page at login, on the login splash's own window ------------------------------
-- Read before the splash notes this login as the last time seen.
function G.breakBefore()
    if G.breakRead or not (db and db.ui and me) then return end
    G.breakRead = true
    local c = ns.splashConf(db.ui)
    G.breakSince, G.breakWas = tonumber(c.seenAt), c.breakVersion
end
function G.breakInfo(days, since)
    local stamp, promoted, joined = ns.timestamp(since), 0, 0
    for _, n in ipairs(db.news or {}) do
        if type(n.at) == "string" and n.at >= stamp then
            if n.kind == "promoted" then promoted = promoted + 1 elseif n.kind == "joined" then joined = joined + 1 end
        end
    end
    local rulings = 0
    for _, r in ipairs(ns.rulingList and G.featureOn("rulings") and ns.rulingList(db) or {}) do if (tonumber(r.at) or 0) >= since then rulings = rulings + 1 end end
    local ok, events = pcall(ns.upcomingEvents, db, G.realmNow())
    events = ok and type(events) == "table" and events or {}
    return {days = days, rank = ns.rankShown(myRank(), roster[me] and roster[me].seat), promoted = promoted, joined = joined, rulings = rulings, events = #events,
        nextEvent = events[1] and events[1].title and safeText(events[1].title) or nil, versions = ns.breakVersions(G.breakWas, G.myVersion)}
end
function G.breakShow(info)
    local lines = ns.breakLines(info)
    for _, l in ipairs(lines) do
        if l.ruling then l.open = function() G.hbIndex = -4; G.openView("handbook") end end
    end
    lines[#lines + 1] = {text = "Skip: select here to close. This page is private to you"}
    local shown = G.spShow(lines, true)
    -- It stays until the member closes it.
    G.spUntil, G.spFadeEnd = nil, nil
    return shown
end
-- After the splash had its turn at login.
function G.breakAfter()
    if G.breakDone or not G.spTried or not (db and db.ui and me) then return end
    G.breakDone = true
    local c = ns.splashConf(db.ui)
    c.breakVersion = G.myVersion or c.breakVersion
    if G.practice or not G.featureOn("backbreak") then return end
    local days = ns.breakDays(G.breakSince, time())
    -- This page takes the place of the splash, so the last haul waits for the next one.
    if days >= ns.BREAK_DAYS then
        if G.haulHeld ~= nil then ns.haul(db).last = G.haulHeld; G.haulHeld = nil end
        G.breakShow(G.breakInfo(days, G.breakSince))
    end
end

-- 248 After the fight ------------------------------------------------------------------------------------------------
-- The last fight answers are open for: a battleground that just ended, or a guild fight in the War Room.
function G.afterFight()
    local now, best = G.serverNow(), nil
    local last = G.practice and G.practice.afterLast or (not G.practice and db.afterLast) or nil
    if type(last) == "table" and type(last.ended) == "number" and type(last.place) == "string" and last.ended + ns.AFTER_WINDOW >= now then best = last end
    if not G.practice and ns.battleList then
        for _, b in ipairs(ns.battleList(db)) do
            local ok, ends = pcall(ns.battleEnds, b)
            if ok and b.status == "Accepted" and ends <= now and ends + ns.AFTER_WINDOW >= now and (not best or ends > best.ended) and type(b.zone) == "string" then
                best = {place = b.zone:sub(1, 40), ended = ends}
            end
        end
    end
    return best
end
-- A battleground ended.
function G.afterNote(where)
    if G.practice or not G.featureOn("afterfight") or type(where) ~= "string" or where == "" then return end
    db.afterLast = {place = where:sub(1, 40), ended = G.serverNow()}
    pcall(G.notice, "afterfight", "After the fight: tap what went well and what went wrong on Battlegrounds, After")
end
-- Answers wait while you are inside a match or dungeon, and go out after.
function G.afterFlush()
    local held = db and db.afterHeld
    if type(held) ~= "table" then return end
    if (tonumber(held.ended) or 0) + ns.AFTER_WINDOW + 3600 < G.serverNow() then
        db.afterHeld = nil
        return
    end
    if G.instanceKind() or G.inCombat then
        if C_Timer and C_Timer.After then C_Timer.After(20, function() pcall(G.afterFlush) end) end
        return "Held until you leave the match"
    end
    local ok, err = pcall(G.pvePost, "udl.after", held)
    if not ok then
        local msg = tostring(err or "")
        if msg:find("out of time", 1, true) or msg:find("invalid", 1, true) then
            db.afterHeld = nil
            return
        end
        if C_Timer and C_Timer.After then C_Timer.After(20, function() pcall(G.afterFlush) end) end
        return "Held until the guild channel is ready"
    end
    db.afterHeld = nil
    return "Answers sent. The group sees top answers only, never names"
end
function G.afterSend()
    assert(G.featureOn("afterfight"), "After the fight is off in Settings, Feature switches")
    local fight, pick = G.afterFight(), G.afterPick or {}
    assert(fight, "No fight in the last 2 hours")
    assert(pick.well and pick.wrong, "Tap one line under each heading first")
    db.afterHeld = {pid = G.myPid(), place = fight.place, ended = fight.ended, well = pick.well, wrong = pick.wrong}
    return G.afterFlush()
end
function G.afterHeard() if frame and frame:IsShown() then pcall(refresh) end end
function G.afterPane(view)
    local P, fresh = G.subPane(view, "after")
    if fresh then
        P.page = scrollText(P, "UDLBlackLedgerAfter" .. view .. "Scroll", -24, 36)
        P.send = action(P, 0, 150, "Send answers", function() return G.afterSend() end)
    end
    local now = G.serverNow()
    if G.practice and not G.practice.afterLast then
        G.practice.afterLast = {place = "Warsong Gulch", ended = now - 120}
        local all = ns.afterPart(db)
        all["Warsong Gulch|" .. tostring(math.floor((now - 120) / ns.AFTER_SAME))] = {place = "Warsong Gulch", ended = now - 120, n = 2, well = {[1] = 2}, wrong = {[2] = 1, [4] = 1}}
    end
    local fight = G.afterFight()
    G.afterPick = G.afterPick or {}
    local pick = G.afterPick
    if fight and pick.fight ~= tostring(fight.place) .. tostring(fight.ended) then
        local mine = ns.afterMine(db, G.myPid(), fight.place, fight.ended)
        pick.fight, pick.well, pick.wrong = tostring(fight.place) .. tostring(fight.ended), mine and mine.well, mine and mine.wrong
    end
    P.head:SetText(fight and ("After " .. safeText(fight.place) .. ": tap one of each, then send. No names")
        or "No fight in the last 2 hours. Answers open after a match or guild fight")
    local scroll = _G["UDLBlackLedgerAfter" .. view .. "Scroll"]
    if scroll and P.head then
        local hh = tonumber((P.head:GetStringHeight())) or 0
        local topY = -math.max(24, math.ceil(hh) + 10)
        scroll:ClearAllPoints()
        scroll:SetPoint("TOPLEFT", P, "TOPLEFT", 0, topY)
        scroll:SetPoint("BOTTOMRIGHT", P, "BOTTOMRIGHT", -26, 36)
    end
    -- One card a side. The top two answers of the group show their count at the right. No third card, so nothing scrolls.
    local t = fight and ns.afterTally(db, fight.place, fight.ended) or ns.afterWeek(db, now, 7)
    local lines, at = {}, {}
    for _, side in ipairs({{"well", "What went well", ns.AFTER_WELL}, {"wrong", "What went wrong", ns.AFTER_WRONG}}) do
        local top = {}
        for _, e in ipairs(ns.afterTop(t[side[1]], side[3], 2)) do top[e.i] = e.n end
        lines[#lines + 1] = side[2] .. (fight and "" or ", last 7 days") .. ":"
        for i, name in ipairs(side[3]) do
            at[name] = {side = side[1], i = i, n = top[i]}
            lines[#lines + 1] = (fight and (pick[side[1]] == i and "[x] " or "[ ] ") or "• ") .. name
        end
    end
    P.page(table.concat(lines, "\n"), function(text, seg)
        local e = at[text] or at[(text:gsub("^• ", ""))]
        if not e then return end
        if seg and e.n then seg.right = ns.plural(e.n, "answer") end
        if not fight then return end
        return function() pick[e.side] = e.i; refresh() end, nil, "Selects this answer"
    end)
    P.send:SetShown(fight ~= nil)
    P.send:SetText(fight and ns.afterMine(db, G.myPid(), fight.place, fight.ended) and "Change answers" or "Send answers")
end
function G.afterTabs(view)
    local tab = G.subTabs(view, {{"main", view == "warroom" and "Room" or "Recap", true}, {"after", "After", G.featureOn("afterfight")}})
    if tab == "after" then G.afterPane(view) else G.subPane(view, nil) end
    return tab
end
-- Matchup notes gain the guild's top answers of the week.
function G.afterMatchup(text)
    if type(text) ~= "string" or not G.featureOn("afterfight") then return text end
    local w = ns.afterWeek(db, G.serverNow(), 7)
    if w.n == 0 then return text end
    local well, wrong = ns.afterTop(w.well, ns.AFTER_WELL, 1)[1], ns.afterTop(w.wrong, ns.AFTER_WRONG, 1)[1]
    return text .. ("\n  After the fight, last 7 days: went well: %s. Went wrong: %s."):format(well and well.name or "nothing chosen", wrong and wrong.name or "nothing chosen")
end

-- Drawn with every screen: the pages before the window is laid out, the foot line after.
function G.comfortPages()
    local view = G.nav and G.nav.view
    if not db then return end
    pcall(G.readsDraw)
    if view == "battlegrounds" or view == "warroom" then pcall(G.afterTabs, view) end
end
function G.comfortDraw()
    if not db then return end
    pcall(G.heardSync)
    if db.afterHeld and not G.afterWaiting then G.afterWaiting = true; pcall(G.afterFlush) end
end
