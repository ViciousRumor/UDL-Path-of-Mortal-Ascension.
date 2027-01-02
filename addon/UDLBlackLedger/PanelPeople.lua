local addonName, ns = ...
setfenv(1, ns.panelEnv)
-- The Black Ledger: people and leadership on the screens (0.237.0). People.lua holds the rules.
-- A screen that gains a part gets small tab buttons at its top right, and the part lies over the screen as a page.

-- Tabs and pages inside a screen ---------------------------------------------------------------------------------
-- list: {key, name, on}. The first tab is the screen as it was. Fewer than two shown tabs: no buttons at all.
function G.subTabs(viewKey, list, heading)
    G.subTab, G.subTabButtons = G.subTab or {}, G.subTabButtons or {}
    local view, buttons = views[viewKey], G.subTabButtons[viewKey]
    if not buttons then
        buttons = {}
        G.subTabButtons[viewKey] = buttons
    end
    local shown, ok = {}, false
    for _, t in ipairs(list) do
        if t[3] then shown[#shown + 1] = t; if t[1] == G.subTab[viewKey] then ok = true end end
    end
    if not ok then G.subTab[viewKey] = list[1][1] end
    for i, t in ipairs(list) do
        local b = buttons[i]
        if not b then
            b = CreateFrame("Button", nil, view, "UIPanelButtonTemplate")
            b:SetSize(62, 20)
            b:SetScript("OnClick", function(self) G.subTab[viewKey] = self.key; refresh() end)
            if G.skin then pcall(G.skin, b) end
            buttons[i] = b
        end
        b.key = t[1]
        b:SetText(t[2])
        b:Hide()
    end
    if #shown >= 2 then
        for n, t in ipairs(shown) do
            for i, l in ipairs(list) do
                if l == t then
                    local b = buttons[i]
                    b:ClearAllPoints()
                    b:SetPoint("TOPRIGHT", view, "TOPRIGHT", -(#shown - n) * 66, 2)   -- 4 between them, as between every other row of buttons
                    b:SetFrameLevel((tonumber((view:GetFrameLevel())) or 1) + 12)
                    if b.SetEnabled then b:SetEnabled(b.key ~= G.subTab[viewKey]) end
                    G.openPill(b, b.key == G.subTab[viewKey])
                    b:Show()
                end
            end
        end
    end
    view.subTabReserve = #shown >= 2 and (#shown * 66 + 4) or 0
    return G.subTab[viewKey]
end

-- The page of one tab. Made once; the caller fills it. Every other page of the screen is hidden.
function G.subPane(viewKey, id)
    G.subPanes = G.subPanes or {}
    G.subPanes[viewKey] = G.subPanes[viewKey] or {}
    local all = G.subPanes[viewKey]
    for key, p in pairs(all) do if key ~= id then p:Hide() end end
    if not id then return nil end
    local view, P = views[viewKey], all[id]
    local fresh = not P
    if fresh then
        P = CreateFrame("Frame", nil, view)
        P:EnableMouse(true)
        P:SetFrameLevel((tonumber((view:GetFrameLevel())) or 1) + 10)
        P.bg = P:CreateTexture(nil, "BACKGROUND")
        P.bg:SetAllPoints(P)
        P.bg:SetTexture("Interface\\Buttons\\WHITE8X8")
        P.head = P:CreateFontString(nil, "OVERLAY", "UDLFontHighlight")
        P.head:SetPoint("TOPLEFT", 2, -5)
        P.head:SetJustifyH("LEFT")
        all[id] = P
        G.skinnedView = nil   -- its buttons and boxes are made now, so the next layout dresses them
        if G.skinnedOnce then G.skinnedOnce[viewKey] = nil end
    end
    P:ClearAllPoints()
    P:SetPoint("TOPLEFT", view, "TOPLEFT", 0, 4)
    P:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", 0, 0)
    local reserve = tonumber(view.subTabReserve) or 0
    if viewKey == "recruitment" and G.broughtButton and G.broughtButton:IsShown() then
        reserve = math.max(reserve, (tonumber((G.broughtButton:GetWidth())) or 72) + 8)
    end
    local pW = tonumber((view:GetWidth())) or 552
    if pW < 200 then pW = 552 end
    P.head:ClearAllPoints()
    P.head:SetPoint("TOPLEFT", P, "TOPLEFT", 2, -5)
    P.head:SetPoint("TOPRIGHT", P, "TOPRIGHT", -(reserve + 4), -5)
    P.head:SetWidth(math.max(80, pW - reserve - 6))
    local g = ns.MODERN_COLORS.ground
    P.bg:SetVertexColor(g[1], g[2], g[3], 1)
    P:Show()
    return P, fresh
end

function G.subPaneFit(P, scrollName, bottom)
    local area = _G[scrollName]
    if not (P and area) then return end
    local top = math.max(24, math.ceil(tonumber((P.head and P.head:GetStringHeight())) or 14) + 10)
    area:ClearAllPoints()
    area:SetPoint("TOPLEFT", P, "TOPLEFT", 0, -top)
    area:SetPoint("BOTTOMRIGHT", P, "BOTTOMRIGHT", -26, bottom or 6)
end

-- IDs ------------------------------------------------------------------------------------------------------------
-- This character's permanent ID, read from the game once. Practice characters and a game that hides it use the name.
function G.myPid()
    if G.practice or not me then return ns.nameId(me or "") end
    if not G.pidCache then
        local ok, g = pcall(UnitGUID, "player")
        if ok and type(g) == "string" and not (issecretvalue and issecretvalue(g)) and g:match("^Player%-[%w%-]+$") then G.pidCache = g end
    end
    return G.pidCache or ns.nameId(me)
end
function G.peopleName(typed)
    typed = tostring(typed or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if typed == "" then return nil, false end
    if ns.rosterEntry then
        local m, key, ambig = ns.rosterEntry(roster, typed)
        if m and key then return key, false end
        if ambig then return nil, true end
        return nil, false
    end
    for name, m in pairs(roster) do
        if ns.sameName(name, typed) or name:lower() == typed:lower()
            or (type(m) == "table" and type(m.display) == "string" and m.display ~= "" and ns.shortName(m.display):lower() == typed:lower()) then
            return name, false
        end
    end
    return nil, false
end
-- 0.253.0: a Knight's name as typed, as the roster writes it. Empty stays empty: the record asks for it in its own words.
function G.knightTyped(typed)
    local name, ambig = G.peopleName(typed)
    assert(not ambig, safeText(tostring(typed or ""):gsub("^%s+", ""):gsub("%s+$", "")) .. " matches more than one guild member. Write their full name")
    if not name and not tostring(typed or ""):find("%S") then return "" end
    local rank = name and roster[name].rank
    assert(rank == "Knight" or rank == "Inner Council", safeText(name or typed) .. (name and " is not a Knight" or " is not on the guild roster") .. ". Choose a Knight, an Officer or the Arch Lich")
    return name
end
function G.streaming()
    return (ns.stream and ns.stream.on or (db and db.ui and G.featureOn and G.featureOn("streamer"))) and true or false
end
function G.peopleHeard()
    if frame and frame:IsShown() then pcall(refresh) end
end

-- 231 Skill tags: My guild record ----------------------------------------------------------------------------------
function G.skillToggle(side, tag)
    assert(courier and db and me, "The Black Ledger is still starting")
    local mine = ns.skillsOf(db, me)
    local teach, learn = {}, {}
    for t in pairs(mine.teach) do teach[t] = true end
    for t in pairs(mine.learn) do learn[t] = true end
    local set = side == "teach" and teach or learn
    set[tag] = not set[tag] or nil
    -- The record writer keeps hundredths. Give two clicks in one second distinct times.
    local at = math.max(G.serverNow(), (mine.at or 0) + 0.01)
    local info = G.pvePost("udl.skills", {pid = G.myPid(), at = at, teach = ns.tagList(teach), learn = ns.tagList(learn)})
    assert(info.what == "skills", "Skill tags did not change. Try again")
    return (set[tag] and "Added " or "Removed ") .. tag
end
function G.skillPane()
    local P, fresh = G.subPane("myrecord", "skills")
    if fresh then P.page = scrollText(P, "UDLBlackLedgerSkillScroll", -24, 6) end
    -- Practice: a guildmate with tags, so a match shows.
    if G.practice and not G.practice.skillSeeded then
        G.practice.skillSeeded = true
        local mate = ns.practiceMate and ns.practiceMate(me)
        if mate and roster[mate] then
            ns.pvePart(db, "skills")[ns.idOf(db, mate)] = {name = mate, teach = {Tanking = true, PvP = true}, learn = {Healing = true}, at = 1}
        end
    end
    local mine = ns.skillsOf(db, me)
    local n = ns.skillMatchCount(db, me, roster)
    P.head:SetText(n == 0 and "Tick to teach. Use the button to learn" or (ns.plural(n, "guildmate matches", "guildmates match") .. " you. See Guild Roster"))
    G.subPaneFit(P, "UDLBlackLedgerSkillScroll", 6)
    -- One row for each tag. The check is what you can teach, the button what you want to learn.
    local lines, at = {"Skills:"}, {}
    for _, t in ipairs(ns.SKILL_TAGS) do
        lines[#lines + 1] = (mine.teach[t] and "[x] " or "[ ] ") .. t
        at[t] = t
    end
    local function run(side, tag)
        return function()
            local ok, msg = pcall(G.skillToggle, side, tag)
            status:SetText(safeText(ok and msg or ns.plainError(msg)))
            refresh()
        end
    end
    P.page(table.concat(lines, "\n"), function(text)
        local t = at[text]
        if not t then return end
        local tip = t == "My class" and "Your own class. It matches guildmates of the same class" or "Tick it when you can teach this"
        return run("teach", t), "", tip, {text = mine.learn[t] and "Learning" or "Want to learn", run = run("learn", t),
            tip = mine.learn[t] and "You want to learn this. Select to clear" or "Select when you want to learn this"}
    end)
end

-- 240 Raise a concern: My guild record to send ---------------------------------------------------------------------
function G.concernFlush()
    if not (courier and db and me and G.featureOn("concerns")) then return 0 end
    local now, sent = G.serverNow(), 0
    local to = ns.concernReaders(db, roster, true)
    for name in pairs(to) do if ns.sameName(name, me) then to[name] = nil end end
    if not next(to) then return 0 end
    for id, c in pairs(ns.pvePart(db, "concernsOut")) do
        if c.at + 90 * 86400 < now then ns.pvePart(db, "concernsOut")[id] = nil
        elseif not c.received and (not c.sent or now - c.sent >= 600) then
            local ok = pcall(G.pvePost, "udl.concern", {pid = G.myPid(), id = id, text = c.text, at = c.at}, to)
            if ok then c.sent = now; sent = sent + 1 end
        end
    end
    return sent
end
function G.concernSend()
    local P = G.subPanes.myrecord.concern
    local text = ns.cleanLine(P.box:GetText() or "", ns.CONCERN_TEXT)
    assert(text, "Type your concern first, up to " .. ns.CONCERN_TEXT .. " letters.")
    local now = G.serverNow()
    local out, open = ns.pvePart(db, "concernsOut"), 0
    for id, c in pairs(out) do
        if (tonumber(c.at) or 0) + 90 * 86400 < now then out[id] = nil
        elseif not c.closed then open = open + 1 end
    end
    assert(open < ns.CONCERN_OPEN, "You already have " .. ns.CONCERN_OPEN .. " open concerns. Wait until Inner Council closes one before sending another.")
    out[("%x%x"):format(now % 1048576, math.random(4095))] = {text = text, at = now}
    P.box:SetText("")
    local sent = G.concernFlush()
    refresh()
    local gate = ns.gatekeeperName(db, roster)
    return sent > 0 and (gate and "Sent. Only the Gatekeeper and Inner Council can read it." or "Sent. Only Inner Council can read it.")
        or "Held. It goes when Inner Council is online."
end
function G.concernClose(key)
    assert(myRank() == "Inner Council", "Only Inner Council closes a concern")
    local all = ns.pvePart(db, "concerns")
    local c = all[key]
    assert(c and not c.closed, "That concern is already closed")
    local now = G.serverNow()
    c.closed, c.closedBy = now, me
    local to = ns.concernReaders(db, roster, false)
    local from = ns.nameOfId(db, c.pid) or c.from
    if from then to[from] = true end
    for name in pairs(to) do if ns.sameName(name, me) then to[name] = nil end end
    if courier and next(to) then
        pcall(G.pvePost, "udl.concern-close", {id = c.id, pid = c.pid, forName = from, at = now}, to)
    end
    refresh()
    return "Concern closed. A place is free for the member."
end
function G.concernHeard(info)
    if type(info) ~= "table" then return end
    if info.schema == "udl.concern" and not info.own and courier then
        pcall(G.pvePost, "udl.concern-ack", {id = info.record.id}, {[info.who] = true})
        if info.what == "concern" and not (G.concernTold or {})[info.key] then
            G.concernTold = G.concernTold or {}
            G.concernTold[info.key] = true
            G.notice("records", "Black Ledger: a member raised a concern. Read it on " .. (myRank() == "Inner Council" and "Watch" or "My guild record") .. ".", true)
        end
    end
    if frame and frame:IsShown() then pcall(refresh) end
end
function G.concernPane()
    local P, fresh = G.subPane("myrecord", "concern")
    if fresh then
        P.page = scrollText(P, "UDLBlackLedgerConcernScroll", -24, 36)
        P.box = field(P, 6, 0, 300, ns.CONCERN_TEXT)
        G.boxHint(P.box, "Your concern, in plain words")
        P.send = action(P, 0, 120, "Send concern", function() return G.concernSend() end)
    end
    P.send:ClearAllPoints(); P.send:SetPoint("BOTTOMRIGHT", P, "BOTTOMRIGHT", 0, 5)
    P.box:ClearAllPoints()
    P.box:SetPoint("BOTTOMLEFT", P, "BOTTOMLEFT", 6, 9)
    P.box:SetPoint("RIGHT", P.send, "LEFT", -6, 0)
    G.concernFlush()
    local gate = ns.gatekeeperName(db, roster)
    P.head:SetText(gate and "Private to the Gatekeeper and Inner Council" or "Private. Only Inner Council can read it")
    G.subPaneFit(P, "UDLBlackLedgerConcernScroll", 36)
    local lines, at, hide = {"Your concerns:"}, {}, G.streaming()
    local mine = ns.concernsOut(db)
    for _, c in ipairs(mine) do
        local line = hide and "Hidden in streamer mode" or safeText(c.text)
        while at[line] do line = line .. "|r" end
        at[line] = c
        lines[#lines + 1] = (c.closed and "[Closed] " or c.received and "[x] " or "[ ] ") .. line
    end
    if #mine == 0 then lines[#lines + 1] = "• None sent. Type below and select Send concern" end
    -- A Gatekeeper who is not on Inner Council has no Watch screen, so reads here.
    local reader = me and ns.concernReader(db, roster, G.peopleName(me) or me) and myRank() ~= "Inner Council"
    if reader then
        lines[#lines + 1] = "Sent to you as Gatekeeper:"
        local got = ns.concernsIn(db)
        for _, c in ipairs(got) do
            local line = hide and "Hidden in streamer mode" or (safeText(c.from) .. ": " .. safeText(c.text))
            while at[line] do line = line .. "|r" end
            at[line] = {reader = true, at = c.at}
            lines[#lines + 1] = "• " .. line
        end
        if #got == 0 then lines[#lines + 1] = "• None" end
    end
    P.page(table.concat(lines, "\n"), function(text, seg)
        local c = at[text] or at[(text:gsub("^\226\128\162 ", ""))] or at[(text:gsub("^%[Closed%] ", ""))]
        if not c or not seg then return end
        if c.reader then seg.right = ns.displayDate(c.at)
        else seg.right = c.closed and "Closed" or (c.received and "Received" or (c.sent and "Sent, not read yet" or "Held until one of them is online")) end
    end)
end

function G.peopleRecordDraw()
    local tab = G.subTabs("myrecord", {{"record", "Record", true}, {"skills", "Skills", G.featureOn("skilltags")}, {"concern", "Concern", G.featureOn("concerns")}}, G.recordHeading)
    if tab == "skills" then G.skillPane() elseif tab == "concern" then G.concernPane() else G.subPane("myrecord", nil) end
    -- The page starts at the top of the screen, so it steps down a line while the tab buttons stand there.
    local area, tabs = _G.UDLBlackLedgerMyRecordScroll, G.featureOn("skilltags") or G.featureOn("concerns")
    if area then area:SetPoint("TOPLEFT", views.myrecord, "TOPLEFT", 0, tabs and -28 or -6) end
    return tab
end

-- 231 and 232 on Guild Roster: lines in a member's details ---------------------------------------------------------
function G.peopleRosterLines(name)
    local out = {}
    if not (db and me) or G.streaming() then return out end
    if G.featureOn("skilltags") then for _, l in ipairs(ns.skillLines(db, me, name, roster)) do out[#out + 1] = l end end
    local v = G.featureOn("vouches") and ns.vouchLine(db, name)
    if v then out[#out + 1] = v end
    return out
end

-- 232 Vouched roles: Looking for group, Vouches --------------------------------------------------------------------
function G.vouchToggle(name, role, place)
    assert(not G.streaming(), "Vouches cannot change while names are hidden")
    assert(courier and db and me, "The Black Ledger is still starting")
    local target = G.peopleName(name)
    assert(target, name .. " is not on the guild roster.")
    local ran = false
    for _, p in ipairs(ns.ranWith(db, target)) do if p == place then ran = true end end
    assert(ran, "You vouch only for a dungeon you finished with them.")
    local on = not ns.myVouch(db, me, target, role, place)
    G.pvePost("udl.vouch", {pid = G.myPid(), forName = target, role = role, place = place, on = on})
    local what = (role == "tank" and "tank " or "heal ") .. place
    return on and ("You vouch that " .. target .. " can " .. what .. ".") or ("You took back your vouch for " .. target .. ".")
end
function G.vouchPane()
    local P, fresh = G.subPane("lfg", "vouch")
    if fresh then P.page = scrollText(P, "UDLBlackLedgerVouchScroll", -24, 6) end
    if G.practice and not G.practice.vouchSeeded then
        G.practice.vouchSeeded = true
        local mate = ns.practiceMate and ns.practiceMate(me)
        if mate and roster[mate] then
            local r = ns.runs(db)
            r.list[#r.list + 1] = {place = "Sample dungeon", kind = "party", start = 1, minutes = 1, with = {mate}, bosses = {{name = "Sample boss", at = 2}}, loot = {}, sample = true}
        end
    end
    P.head:SetText("Two vouches count. A claim, never proof")
    G.subPaneFit(P, "UDLBlackLedgerVouchScroll", 6)
    local lines, at, hide = {}, {}, G.streaming()
    local vouched = {}
    for name in pairs(roster) do
        local l = ns.vouchLine(db, name)
        if l then vouched[#vouched + 1] = (hide and "A guildmate" or safeText(name)) .. ": " .. l:gsub("^Vouched: ", "") end
    end
    table.sort(vouched)
    lines[#lines + 1] = "Vouched guildmates:"
    for _, l in ipairs(vouched) do lines[#lines + 1] = "• " .. l end
    if #vouched == 0 then lines[#lines + 1] = "• Nobody yet" end
    local names = {}
    for name in pairs(roster) do if not ns.sameName(name, me) and #ns.ranWith(db, name) > 0 then names[#names + 1] = name end end
    table.sort(names)
    if hide then lines[#lines + 1] = "Vouches cannot change while names are hidden" end
    lines[#lines + 1] = "You finished a dungeon with:"
    for _, name in ipairs(names) do
        for _, place in ipairs(ns.ranWith(db, name)) do
            for _, role in ipairs({"tank", "heal"}) do
                local line = ("%s can %s %s"):format(hide and "A guildmate" or safeText(name), role, safeText(place))
                if hide then
                    lines[#lines + 1] = line
                else
                    while at[line] do line = line .. "|r" end
                    at[line] = {name, role, place}
                    lines[#lines + 1] = (ns.myVouch(db, me, name, role, place) and "[x] " or "[ ] ") .. line
                end
            end
        end
    end
    if #names == 0 then lines[#lines + 1] = "• Nobody yet. Finish a dungeon with a guildmate first" end
    P.page(table.concat(lines, "\n"), function(text)
        local e = at[text]
        if not e then return end
        return function()
            local ok, msg = pcall(G.vouchToggle, e[1], e[2], e[3])
            status:SetText(safeText(ok and msg or ns.plainError(msg)))
            refresh()
        end, nil, "Tick to vouch. Clear to take your vouch back"
    end)
end

-- 238 Book of rulings and 239 Duty steps: Handbook -----------------------------------------------------------------
function G.hbMorePages()
    local out = {}
    if G.featureOn("rulings") then out[#out + 1] = {name = "Book of rulings: Inner Council's rulings and the reason for each", index = -4} end
    if G.featureOn("dutysteps") and #ns.dutyJobs(myRank() or "") > 0 then out[#out + 1] = {name = "Duty steps: your jobs, step by step", index = -5} end
    return out
end
function G.rulingPropose()
    local P = G.subPanes.handbook.rulings
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(myRank() == "Inner Council", "Only Inner Council publishes a ruling")
    local json = ns.buildRuling(me, P.title:GetText(), P.text:GetText(), P.reason:GetText(), P.discipline, G.serverNow(), roster)
    propose(json, {}, "Ruling")
    P.title:SetText(""); P.text:SetText(""); P.reason:SetText("")
    -- 0.254.0 (owner, Decide 199): the next ruling starts on Discipline: no.
    P.discipline = false
    if P.kind then P.kind:SetText("Discipline: no") end
    return sealMessage("The ruling")
end
function G.rulingPane()
    local P, fresh = G.subPane("handbook", "rulings")
    local council = myRank() == "Inner Council"
    if fresh then
        P.page = scrollText(P, "UDLBlackLedgerRulingScroll", -24, 36)
        P.back = action(P, 0, 90, "Contents", function() G.hbIndex = 0; refresh() end)
        P.find = field(P, 100, 0, 150, 40)
        G.boxHint(P.find, "A word to search for")
        P.search = action(P, 0, 120, "Search rulings", function()
            G.rulingWord = (P.find:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
            refresh()
            return ns.plural(#ns.rulingList(db, G.rulingWord), "ruling") .. (G.rulingWord ~= "" and (" with " .. G.rulingWord) or "")
        end)
        P.title = field(P, 6, 0, 150, 60); G.boxHint(P.title, "Title")
        P.text = field(P, 6, 0, 200, 240); G.boxHint(P.text, "The ruling")
        P.reason = field(P, 6, 0, 200, 240); G.boxHint(P.reason, "The reason")
        P.kind = action(P, 0, 130, "Kind", function() P.discipline = not P.discipline; refresh() end)
        P.propose = action(P, 0, 120, "Propose ruling", function() return G.rulingPropose() end)
    end
    local function put(x, point, px, py) x:ClearAllPoints(); x:SetPoint(point, P, point, px, py) end
    local pW = tonumber((P:GetWidth())) or 552
    if pW < 200 then pW = 552 end
    local findW = council and math.max(60, math.min(104, pW - 232 - 216 - 6)) or 104
    P.back:SetWidth(90); P.find:SetWidth(findW); P.search:SetWidth(110); P.kind:SetWidth(112); P.propose:SetWidth(112)
    put(P.back, "BOTTOMLEFT", 0, 5); put(P.find, "BOTTOMLEFT", 100, 9); put(P.search, "BOTTOMLEFT", 100 + findW + 6, 5)
    for _, x in ipairs({P.title, P.text, P.reason, P.kind, P.propose}) do x:SetShown(council) end
    if council then
        -- Inner Council's row stands over the search row: title, ruling, reason, kind, propose.
        put(P.title, "BOTTOMLEFT", 6, 41); P.title:SetWidth(130)
        put(P.propose, "BOTTOMRIGHT", 0, 5)
        P.kind:ClearAllPoints(); P.kind:SetPoint("RIGHT", P.propose, "LEFT", -4, 0)
        P.kind:SetText(P.discipline and "Discipline: yes" or "Discipline: no")
        local wide = math.max(100, math.floor((pW - 156) / 2))
        P.text:ClearAllPoints(); P.text:SetPoint("LEFT", P.title, "RIGHT", 10, 0); P.text:SetWidth(wide)
        P.reason:ClearAllPoints(); P.reason:SetPoint("LEFT", P.text, "RIGHT", 10, 0); P.reason:SetWidth(wide)
    end
    if G.practice and not G.practice.rulingSeeded then
        G.practice.rulingSeeded = true
        ns.rulings(db)["sample1"] = {id = "sample1", title = "Sample: loot goes to main characters first", text = "In guild raids a main character rolls before an alt.",
            reason = "Members asked for one clear rule.", discipline = false, at = G.serverNow() - 3 * 86400}
    end
    local list = ns.rulingList(db, G.rulingWord)
    P.head:SetText(ns.plural(#list, "ruling") .. (G.rulingWord and G.rulingWord ~= "" and (" with " .. safeText(G.rulingWord)) or "") .. ". Each was sealed by three of Inner Council")
    G.subPaneFit(P, "UDLBlackLedgerRulingScroll", council and 66 or 36)
    local lines = {}
    for _, r in ipairs(list) do
        lines[#lines + 1] = safeText(r.title) .. ":"
        lines[#lines + 1] = "• " .. safeText(r.text)
        lines[#lines + 1] = "• Reason: " .. safeText(r.reason)
        lines[#lines + 1] = "• Sealed " .. ns.displayDate(r.at) .. (r.discipline and ". A discipline matter, so no member is named" or "")
    end
    if #list == 0 then lines = {"Rulings:", "• " .. (G.rulingWord and G.rulingWord ~= "" and "No ruling has that word" or "No rulings yet")} end
    P.page(table.concat(lines, "\n"))
end
function G.dutyPage()
    G.subPane("handbook", nil)
    if G.guideAllButton then G.guideAllButton:Hide() end
    G.hbContents:SetShown(true); G.hbBack:SetShown(false); G.hbNext:SetShown(false)
    local area = UDLBlackLedgerHandbookScroll
    area:ClearAllPoints()
    area:SetPoint("TOPLEFT", views.handbook, "TOPLEFT", 0, -54)
    area:SetPoint("BOTTOMRIGHT", views.handbook, "BOTTOMRIGHT", -26, 48)
    G.hbHeading:SetText("Duty steps")
    local lines, opens = {}, {}
    for _, j in ipairs(ns.dutyJobs(myRank() or "")) do
        lines[#lines + 1] = safeText(j.job) .. ":"
        for i = 1, math.min(ns.DUTY_MOST, #j.steps) do
            local s = j.steps[i]
            local line = i .. ". " .. safeText(s.text)
            while opens[line] do line = line .. "|r" end
            opens[line] = s.opens or true
            lines[#lines + 1] = "• " .. line
        end
    end
    G.hbDetails(table.concat(lines, "\n"), function(text)
        local to = opens[text] or opens[(text:gsub("^• ", ""))]
        local key = type(to) == "string" and G.whatDoKey(to)
        if not key then return end
        return function() G.openView(key) end, "Open", "Opens " .. to
    end)
    if G.hbShape then G.hbShape() end
end
-- Drawn after the Handbook itself. True when one of the two pages took the screen.
function G.peopleHandbook()
    if G.hbIndex == -4 and G.featureOn("rulings") then G.rulingPane(); return true end
    G.subPane("handbook", nil)
    if G.hbIndex == -5 and G.featureOn("dutysteps") and #ns.dutyJobs(myRank() or "") > 0 then G.dutyPage(); return true end
    return false
end

-- 240 on Watch: the concerns, and who the Gatekeeper is ------------------------------------------------------------
function G.concernGroup()
    if not (G.featureOn("concerns") and me and ns.concernReader(db, roster, G.peopleName(me) or me)) then return nil end
    local rows = {}
    for _, c in ipairs(ns.concernsIn(db)) do
        local name = G.peopleName(c.from) or c.from
        local cells, sort = G.memberCells(name, ns.displayDate(c.at), c.at)
        rows[#rows + 1] = {
            id = "concern" .. c.key, cells = cells, sort = sort, detail = safeText(c.text),
            act = myRank() == "Inner Council" and {"Close", function()
                local ok, msg = pcall(G.concernClose, c.key)
                status:SetText(safeText(ok and msg or ns.plainError(msg)))
                refresh()
            end} or nil,
        }
    end
    local gate = ns.gatekeeperName(db, roster)
    return {title = gate and "Concerns raised. Private to the Gatekeeper and Inner Council" or "Concerns raised. Private to Inner Council", empty = "none", rows = rows}
end
function G.gatekeeperPropose()
    assert(courier, "Not ready yet. Try again in a moment.")
    assert(myRank() == "Inner Council", "Only Inner Council names the Gatekeeper")
    local typed = (G.gateBox:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local name = ""
    if typed ~= "" then
        local key, ambig = G.peopleName(typed)
        assert(not ambig, safeText(typed) .. " matches more than one guild member. Write their full name.")
        assert(key and roster[key], safeText(typed) .. " is not on the guild roster.")
        local m = roster[key]
        assert(m and m.rank == "Inner Council" and m.seat == "Officer", "Only an Officer can hold the Gatekeeper seat")
        name = (type(m.display) == "string" and m.display ~= "") and ns.shortName(m.display) or key
    end
    assert(name ~= "" or ns.gatekeeperClearable(db, roster), "Nobody is Gatekeeper. Write an Officer's name first")
    propose(ns.buildGatekeeper(me, name, G.serverNow()), {}, "Gatekeeper")
    G.gateBox:SetText("")
    return sealMessage(name ~= "" and (name .. " as Gatekeeper") or "No Gatekeeper")
end
function G.watchGate()
    local on = G.featureOn("concerns") and myRank() == "Inner Council"
    if on and not G.gateBox then
        G.gateBox = field(views.watch, 0, 0, 150, 40)
        G.boxHint(G.gateBox, "Officer, or empty for none")
        G.gateButton = action(views.watch, 0, 130, "Name Gatekeeper", function() return G.gatekeeperPropose() end)
        G.gateButton:SetHeight(22)   -- 0.253.0: as high as its box
        G.gateLine = views.watch:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
    end
    if not G.gateBox then return end
    G.gateBox:SetShown(on); G.gateButton:SetShown(on); G.gateLine:SetShown(on)
    if not on then return end
    G.gateButton:ClearAllPoints(); G.gateButton:SetPoint("BOTTOMRIGHT", views.watch, "BOTTOMRIGHT", 0, 5)
    G.gateBox:ClearAllPoints(); G.gateBox:SetPoint("RIGHT", G.gateButton, "LEFT", -6, 0)
    G.gateLine:ClearAllPoints()
    G.gateLine:SetPoint("LEFT", views.watch, "BOTTOMLEFT", 0, 16)
    G.gateLine:SetPoint("RIGHT", G.gateBox, "LEFT", -10, 0)
    G.gateLine:SetJustifyH("RIGHT")
    local gate = ns.gatekeeperName(db, roster)
    G.gateLine:SetText("Gatekeeper: " .. (gate and safeText(gate) or "nobody named") .. ". Needs three seals")
end

-- 247 What brought them: Recruitment, Knights and above -------------------------------------------------------------
function G.broughtSources()
    local out, seen = {}, {}
    for _, l in ipairs(G.sealedLines and G.sealedLines() or {}) do
        local t = ns.cleanLine(l.topic or "", 40)
        if t and not seen[t] then seen[t] = true; out[#out + 1] = t end
    end
    for _, t in ipairs({"A guild event", "A guildmate", "Something else"}) do out[#out + 1] = t end
    return out
end
function G.broughtSave()
    local P = G.subPanes.recruitment.brought
    assert(courier and db and me, "The Black Ledger is still starting")
    assert(ns.BROUGHT_RANKS[myRank() or ""], "Knights and above only")
    assert(P.picked and roster[P.picked], "Select a member in the list first.")
    assert(not ns.broughtOf(db, P.picked), "That member already has an answer.")
    local sources = G.broughtSources()
    local source = sources[(P.source or 1)] or sources[1]
    local now = G.serverNow()
    local fields = {schema = "udl.brought", version = 1, by = me, at = now, pid = G.myPid(), forName = P.picked, source = source}
    local json = ns.toJson(fields)
    local kind, info = ns.receivePve(db, json, ns.decode(json), me, me, roster, now)
    assert(kind, info)
    local to = {}
    for name, m in pairs(roster) do
        if ns.BROUGHT_RANKS[m.rank] and not ns.sameName(name, me) then to[ns.shortName(name)] = true end
    end
    if next(to) then courier.post(json, to, "What brought them") end
    local name = P.picked
    P.picked = nil
    refresh()
    return "Saved for " .. name .. ": " .. source
end
function G.broughtPane()
    local P, fresh = G.subPane("recruitment", "brought")
    if fresh then
        P.page = scrollText(P, "UDLBlackLedgerBroughtScroll", -24, 36)
        P.pick = action(P, 0, 200, "Source", function() P.source = (P.source or 1) % #G.broughtSources() + 1; refresh() end)
        P.save = action(P, 204, 184, "Save what brought them", function() return G.broughtSave() end)
    end
    local saveW = math.max(184, math.ceil(G.wordsWidth(P.save)) + 20)
    P.pick:SetWidth(200)
    P.save:SetWidth(saveW)
    P.save:ClearAllPoints()
    P.save:SetPoint("BOTTOMLEFT", P, "BOTTOMLEFT", 204, 5)
    local sources = G.broughtSources()
    P.source = math.min(P.source or 1, #sources)
    P.pick:SetText(sources[P.source])
    if G.practice and not G.practice.broughtSeeded then
        G.practice.broughtSeeded = true
        local all, now = ns.pvePart(db, "brought"), G.serverNow()
        all["n:sample one"] = {name = "Sample one", source = sources[1], at = now - 40 * 86400, joined = now - 40 * 86400, by = "n:sample"}
        all["n:sample two"] = {name = "Sample two", source = sources[1], at = now - 5 * 86400, joined = now - 5 * 86400, by = "n:sample"}
    end
    local now = G.serverNow()
    P.head:SetText("What brought each new member. Counts only, for Knights and above")
    G.subPaneFit(P, "UDLBlackLedgerBroughtScroll", 36)
    local lines, at, counts = {"Joined, and stayed " .. ns.BROUGHT_STAY .. " days:"}, {}, ns.broughtCounts(db, roster, now)
    for _, c in ipairs(counts) do
        local line = safeText(c.source)
        at[line] = c
        lines[#lines + 1] = "• " .. line
    end
    if #counts == 0 then lines[#lines + 1] = "• No answers yet" end
    lines[#lines + 1] = "New members with no answer yet:"
    local names = {}
    if not G.streaming() then
        for name, m in pairs(roster) do
            if (m.rank == "Recruit" or m.rank == "Initiate") and not ns.broughtOf(db, name) then names[#names + 1] = name end
        end
    end
    table.sort(names)
    if P.picked then
        local still
        for i = 1, math.min(#names, 12) do if names[i] == P.picked then still = true; break end end
        if not still then P.picked = nil end
    end
    for i = 1, math.min(#names, 12) do
        at[safeText(names[i])] = {name = names[i]}
        lines[#lines + 1] = (P.picked == names[i] and "[x] " or "[ ] ") .. safeText(names[i])
    end
    if #names == 0 then lines[#lines + 1] = "• " .. (G.streaming() and "Hidden in streamer mode" or "None") end
    P.page(table.concat(lines, "\n"), function(text, seg)
        local e = at[text] or at[(text:gsub("^• ", ""))]
        if not e then return end
        if e.source then
            if seg then seg.right = e.joined .. " joined, " .. (e.due == 0 and "none 30 days yet" or (e.stayed .. " of " .. e.due .. " stayed")) end
            return
        end
        return function() P.picked = e.name; refresh() end, nil, "Selects this member"
    end)
    P.save:SetShown(P.picked ~= nil)
end
function G.peopleRecruitDraw()
    -- One button, not two: Recruitment's own heading and tabs leave room for no more.
    local on = G.featureOn("brought") and ns.BROUGHT_RANKS[myRank() or ""] and true or false
    G.subTab = G.subTab or {}
    local view = views.recruitment
    if on and not G.broughtButton then
        local b = CreateFrame("Button", nil, view, "UIPanelButtonTemplate")
        b:SetSize(72, 22)
        b:SetScript("OnClick", function() G.subTab.recruitment = G.subTab.recruitment ~= "brought" and "brought" or nil; refresh() end)
        if G.skin then pcall(G.skin, b) end
        G.broughtButton = b
    end
    if not on then G.subTab.recruitment = nil end
    local tab = G.subTab.recruitment == "brought" and "brought" or "recruit"
    if G.broughtButton then
        local b = G.broughtButton
        b:ClearAllPoints()
        b:SetPoint("TOPRIGHT", view, "TOPRIGHT", 0, 0)
        b:SetFrameLevel((tonumber((view:GetFrameLevel())) or 1) + 12)
        b:SetText(tab == "brought" and "Lines" or "Brought")
        b:SetShown(on)
    end
    view.subTabReserve = on and 80 or 0
    if tab == "brought" then G.broughtPane() else G.subPane("recruitment", nil) end
    return tab
end

-- What a sealed ruling or Gatekeeper does when it arrives, and what is said again to those who come online ---------
function G.peopleReceived(kind, reason)
    if kind == "people-sealed" and courier then
        courier.broadcast(reason)
        G.notice("records", "Black Ledger: sealed and told to the guild.")
    elseif kind == "ruling" then
        G.notice("guild", "Black Ledger: Inner Council published a ruling. Read it in the Handbook, Book of rulings.")
    elseif kind == "gatekeeper" then
        G.notice("guild", "Black Ledger: Inner Council named the Gatekeeper.")
    end
end
function G.peopleCatchUp()
    if not (courier and db and me) then return end
    pcall(G.concernFlush)
    if myRank() ~= "Inner Council" then return end
    local now = G.serverNow()
    if G.peopleToldAt and now - G.peopleToldAt < 1800 then return end
    G.peopleToldAt = now
    for _, json in ipairs(ns.myPeopleRecords(db)) do courier.broadcast(json) end
end

-- What do I do gains one line for a rank that has duty steps. It opens the Handbook.
function G.peopleWhatDo(lines)
    if #lines > 0 and G.featureOn("dutysteps") and #ns.dutyJobs(myRank() or "") > 0 then
        local out = {}
        for i, l in ipairs(lines) do out[i] = l end
        out[#out + 1] = {text = "Follow the duty steps for your jobs.", opens = "Handbook"}
        return out
    end
    return lines
end

-- 0.257.0: the controls the approved pictures show on people's screens (owner: "Build them"). People.lua holds the rules.
-- A day on a Recruit activity.
function G.dueOn() return G.featureOn("activitydue") end
function G.dueTyped()
    local day = G.dueOn() and G.dueBox:GetText() or ""
    return day ~= "" and day or nil
end
function G.dueClear()
    G.dueBox:SetText("")
    if G.dateMenu and G.dateMenu:IsShown() and G.dateTarget == G.dueBox then G.dateMenu:Hide() end
    G.dueDraw()
end
function G.dueDraw()
    local on = G.dueOn()
    G.dueLabel:SetShown(on); G.duePick:SetShown(on)
    if not on and G.dateMenu and G.dateTarget == G.dueBox then G.dateMenu:Hide() end
    G.duePick:SetText(ns.dayWords(G.dueBox:GetText() or "") or "No day")
end
-- What a line about an activity says of its day. Nothing when it has none.
function G.dueFact(a) return G.dueOn() and type(a) == "table" and ns.dayOk(a.due) and (". Day: " .. ns.dayWords(a.due)) or "" end
-- The one reminder, to the Recruit alone.
function G.dueCheck()
    if not (db and me and G.dueOn()) then return end
    local today = G.today()
    if not ns.dayOk(today) then return end
    for _, r in ipairs(G.activityRows(function(a) return ns.sameName(a.recruit, me) end)) do
        if ns.dueRemind(r.a, today) then
            r.a.dueTold = true
            G.notice("records", ("Black Ledger: %s is for %s. No day is ever held against you"):format(tostring(r.a.title), r.a.due == today and "today" or "tomorrow"))
        end
    end
end

-- The figures on top of a Member Record. Returns the height they take.
function G.recordFigures(f, character, width)
    local host, cells = f.content, {}
    if G.featureOn("recordfigures") and character and character ~= "" then cells = ns.memberFigures(db, roster, character, myRank(), G.today()) end
    if #cells < 2 then cells = {} end   -- one figure alone would stand across the whole page
    f.figs = f.figs or {}
    local C, gap = ns.MODERN_COLORS, 8
    local colW = (width + gap) / math.max(1, #cells)
    for i = 1, math.max(#cells, #f.figs) do
        local c, cell = f.figs[i], cells[i]
        if not c then
            c = {value = host:CreateFontString(nil, "OVERLAY", "UDLFontNormalLarge"), label = host:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")}
            f.figs[i] = c
        end
        c.value:SetShown(cell ~= nil); c.label:SetShown(cell ~= nil)
        if cell then
            local box, x = G.lookCard(host, i), (i - 1) * colW
            box.at:ClearAllPoints()
            box.at:SetPoint("TOPLEFT", host, "TOPLEFT", x, -4)
            box.at:SetPoint("BOTTOMRIGHT", host, "TOPLEFT", x + colW - gap, -4 - G.FIG_TALL)
            c.value:SetText(tostring(cell[1])); c.label:SetText(cell[2])
            c.value:SetTextColor(C.gold[1], C.gold[2], C.gold[3]); c.label:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
            c.value:ClearAllPoints(); c.value:SetPoint("TOPLEFT", box.at, "TOPLEFT", 10, G.textStep() > 0 and -3 or -6)
            c.label:ClearAllPoints(); c.label:SetPoint("BOTTOMLEFT", box.at, "BOTTOMLEFT", 10, G.textStep() > 0 and 4 or 7)
        end
    end
    G.lookCardsHide(host, #cells + 1)
    return #cells > 0 and G.FIG_TALL + 10 or 0
end

-- A score of Mentor Evaluation on a slider. The box it stands for stays the one that holds the score.
function G.scoreSlider(host, box, key, field)
    local s
    local function set(v) box:SetText(tostring(v)) end
    s = G.stSlider(host, {name = "Score", from = 0, to = 10, step = 1, get = function() return ns.evalScore(G.formDraft(key)[field]) or 0 end, set = set,
        show = function(v) return (s and s.touched or ns.evalScore(G.formDraft(key)[field])) and ("%d of 10"):format(v) or "Not scored" end})
    s:HookScript("OnValueChanged", function(self, v, user) if user then self.touched = true; self.paint(G.stRound(v, self.spec)) end end)
    -- These stand on the page itself, not on a panel: the track takes the border color, so an unscored one is seen.
    G.modernTint(s.track, ns.MODERN_COLORS.border); G.modernTint(s.well, ns.MODERN_COLORS.control)
    s:SetScript("OnMouseUp", function(self)
        G.endDrag(self)
        self.touched = nil
        set(self.at or 0)
        self.paint(self.at or 0)
    end)
    return s
end
function G.scorePlace(box, host, x, y, wide, value)
    local s, on = box.score, G.featureOn("evalsliders")
    s:SetShown(on); s.words:SetShown(on); box:SetShown(not on)
    if not on then return end
    s:ClearAllPoints()
    s:SetPoint("TOPLEFT", host, "TOPLEFT", x, -y - 2)
    s:SetWidth(math.max(60, wide - 74))
    s.words:ClearAllPoints()
    s.words:SetPoint("TOPRIGHT", host, "TOPLEFT", x + wide, -y - 3)
    local v = ns.evalScore(value) or 0
    s.at = v
    s:SetValue(v)
    s.paint(v)
end

-- A word from Inner Council to a member on Watch.
function G.wordAct(name)
    if not (G.featureOn("watchword") and G.pveIC()) or ns.sameName(name, me) then return nil end
    return {"Send a word", function() return G.wordBox(name) end}
end
function G.wordBox(name)
    G.pveBox({key = "sendword", title = "Send a word", line = "To " .. safeText(name) .. " alone. It stays on their guild record for " .. ns.WORD_DAYS .. " days", rows = function()
        return {{input = "Word", ok = "Send", closes = true, tip = "Goes to this member's Black Ledger. Nobody else sees it.", fn = function() return G.wordSend(name, G.boxText("Word")) end}}
    end})
    return "Write your word, then Send"
end
function G.wordSend(name, text)
    assert(G.featureOn("watchword"), "Send a word is off in Settings, Feature switches")
    assert(G.pveIC(), "Only Inner Council sends a word from Watch")
    text = tostring(text or ""):gsub("[%c|]", " "):gsub("^%s+", ""):gsub("%s+$", "")
    assert(text ~= "", "Write your word first")
    assert(#text <= ns.WORD_TEXT, "Keep it to " .. ns.WORD_TEXT .. " letters")
    local to
    for n in pairs(roster) do if ns.sameName(n, name) then to = n end end
    assert(to, "That member is not in the guild now")
    G.wordCount = (G.wordCount or 0) + 1
    G.pvePost("udl.word", {id = ("%x%d"):format(G.serverNow(), G.wordCount), to = to, text = text}, {[to] = true})
    return "Your word to " .. safeText(ns.shortName(to)) .. (G.heldInside() and " goes out when you leave this instance" or " is on its way")
end
function G.wordHeard(info)
    if info.own or info.what ~= "word" then return end
    local w = ns.pvePart(db, "words")[info.key]
    if not w then return end
    if G.streaming() then
        G.notice("records", "Black Ledger: you received a private word.", true)
    else
        G.notice("records", ("Black Ledger: a word from %s: %s"):format(tostring(ns.shortName(w.from)), tostring(w.text)))
    end
end
-- On My guild record, while a word is kept.
function G.wordLines()
    local rows = {}
    if not G.featureOn("watchword") then return rows end
    for _, w in ipairs(ns.wordsIn(db, G.serverNow())) do
        if #rows == 0 then rows[1] = "A word from Inner Council:" end
        rows[#rows + 1] = ("• %s, %s: %s"):format(safeText(ns.shortName(w.from)), ns.displayDate(w.at), safeText(w.text))
    end
    if #rows > 0 then rows[#rows + 1] = "" end
    return rows
end
