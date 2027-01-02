local _, ns = ...
local G = ns.panel
local print = function(...) return ns.panelEnv.print(...) end   -- 0.256.0 (Decide 234): chat lines go through the panel's own print

-- Trackers: small windows that float outside the main window, each following one thing (daily tasks,
-- the guild goal, world PvP, Most Wanted, who is looking for a group, the current run, what waits for
-- you). Each can be shown or hidden, moved, minimized to its title and closed; all share a scale,
-- an opacity, a text size and a lock, set in Settings, Trackers.

local WHITE = "Interface\\Buttons\\WHITE8X8"
local LINES = 10
local MOST = 20    -- the most lines a tracker with others merged into it shows

local function plural(n, word) return n .. " " .. word .. (n == 1 and "" or "s") end

-- The group rule, as the hunt and leader trackers show it: 2 other UDL members, a Knight or Inner Council among them.
function G.groupRuleLines()
    local with, markers = 0, {}
    for name, rank in pairs(G.groupRanks()) do
        with = with + 1
        if ns.MARKER_RANKS[rank] then markers[#markers+1] = name end
    end
    table.sort(markers)
    return {{("UDL in group: %d of %d needed"):format(math.min(with, ns.SACRIFICE_GUILDMATES), ns.SACRIFICE_GUILDMATES),
        with < ns.SACRIFICE_GUILDMATES and "red" or nil},
        #markers > 0 and {"Knight present: " .. table.concat(markers, ", ")} or {"Needs a Knight or Inner Council in group", "red"}}
end

G.TRACKERS = {
    {key = "daily", first = true, title = "Daily tasks", view = "daily", default = true, lines = function(db, now)
        local st = ns.dailyStatus(db, now)
        local done = 0
        for _, t in ipairs(st.tasks) do if t.done then done = done + 1 end end
        local out = {{("%d of 3 done - streak %d"):format(done, st.streak), "gold"}}
        for _, t in ipairs(st.tasks) do
            out[#out+1] = {(t.done and ns.hueText("good", "7fd17f") .. "[done]|r " or "[    ] ") .. t.text .. (t.goal and (" (" .. t.progress .. "/" .. t.goal .. ")") or "")}
        end
        return out
    end},
    {key = "goal", first = true, title = "Guild goal", view = "standings", lines = function(db, now)
        local _, roster, me = G.state()
        local stats = ns.weekStats(db, now, roster)
        local board = ns.leaderboard(db, me, stats, now, db.ui.standings, roster[me] and roster[me].rank == "Inner Council")
        local g = board.goal
        local pct = math.min(100, math.floor(g.total * 100 / math.max(1, g.target)))
        local mine = stats[g.kind] or 0
        return {{("%d / %d %s%s"):format(g.total, g.target, g.name, g.check and " Check" or ""), "gold"}, {("[%s%s] %d%%"):format(string.rep("|", math.floor(pct / 5)),
            string.rep(".", 20 - math.floor(pct / 5)), pct)}, {"Your part: " .. mine}}
    end},
    {key = "pvp", title = "World PvP", view = "worldpvp", lineAction = "Send", lineWide = 52, lineTip = "Offers one friendly line to the player in your target. Nothing is sent before your click",
        onLine = function() local ok, msg = pcall(G.helpedClick); print("|cffbb9a6eBlack Ledger:|r " .. tostring(msg):gsub("^.-:%d+: ", "") .. "."); return ok end,
        lines = function(db, now)
        local w = ns.warRecord(db)
        local today = ns.warTotals(db, now - 86400)
        local week = ns.warTotals(db, now - 7 * 86400)
        local out = {{("Streak %d - best %d"):format(w.streak, w.bestStreak), "gold"},
            {("Last 24 h: %s, %s"):format(plural(today.kills, "kill"), plural(today.pvpDeaths, "death"))},
            {("7 days: %s, %s"):format(plural(week.kills, "kill"), plural(week.pvpDeaths, "death"))}}
        if today.wanted > 0 then out[#out+1] = {("Wanted slain, 24 h: %d"):format(today.wanted), "gold"} end
        local last = w.deaths[1]
        if last and last.killer then
            local mins = ns.revengeFor(db, last.killer, now)
            if mins then out[#out+1] = {("Revenge: %s (%d min ago)"):format(last.killer, mins), "red"}
            else out[#out+1] = {"Last slain by " .. last.killer .. (last.zone and (" in " .. last.zone) or "")} end
        end
        for _, r in ipairs(G.helpedRows()) do out[#out+1] = r end
        return out
    end},
    {key = "wanted", names = true, title = "Most Wanted", view = "worldpvp", lines = function(db, now)
        local out = {}
        for i, e in ipairs(ns.mostWanted(db, now, db.ui.wantedAllTime, G.wantedCount())) do
            local tags = ns.tagText(e.tags)
            out[#out+1] = {("%d. %s%s - %d - %s%s"):format(i, e.name, e.kos and " (KOS)" or "", e.killedUs, e.lastZone or "?", tags ~= "" and (" - " .. tags) or ""),
                e.kos and "red" or nil, card = {name = ("%d. %s"):format(i, e.name), class = e.class, chip = e.kos and "Kill on Sight" or nil, red = e.kos,
                    sub = ("%s%s%s"):format(ns.plural(e.killedUs, "kill"), e.lastZone and (", last seen in " .. e.lastZone) or "", tags ~= "" and (", " .. tags) or "")}}
        end
        if #out == 0 then out[1] = {"Nobody this week."} end
        return out
    end},
    {key = "lfg", names = true, title = "Looking for group", view = "lfg", lineAction = "Ask", lineWide = 78,
        lineTip = "Asks them, answers, or posts your open seat. Nothing is sent before your click",
        resolveLine = function(what)
            local s = tostring(what or "")
            local qpName = s:match("^qpinvite:(.+)$")
            if qpName then
                local b = ns.queueBook(G.qpDb and G.qpDb() or G.state())
                local a = b and b.asked and b.asked[qpName:lower()]
                return (a and a.yes) and what or nil
            end
            local askBy = s:match("^qpyes:(.+)$")
            if askBy then
                local b = ns.queueBook(G.qpDb and G.qpDb() or G.state())
                return (b and b.asks and b.asks[askBy:lower()]) and what or nil
            end
            local mate = s:match("^qpask:(.+)$")
            if mate then
                local b = ns.queueBook(G.qpDb and G.qpDb() or G.state())
                return (b and not (b.asked and b.asked[mate:lower()])) and what or nil
            end
            return what
        end,
        onLine = function(what) local ok, msg = pcall(G.capLineClick, what); print("|cffbb9a6eBlack Ledger:|r " .. tostring(msg):gsub("^.-:%d+: ", "") .. "."); return ok end,
        lines = function(db, now)
        local _, _, me = G.state()
        local out = {}
        for i, e in ipairs(ns.lfgList(db, now, me)) do
            if i > 6 then break end
            out[#out+1] = {e.name .. " - " .. e.kind .. (e.note ~= "" and (" - " .. e.note) or "")}
        end
        G.seatFill(out, LINES)
        for _, r in ipairs(G.capRows(LINES - #out)) do out[#out+1] = r end
        for _, r in ipairs(G.qpRows(LINES - #out)) do out[#out+1] = r end
        if #out == 0 then out[1] = {"Nobody is looking right now."} end
        return out
    end},
    {key = "run", title = "Current run", view = "runs", lineAction = "Pick", lineWide = 52,
        lineTip = "Opens the question, or posts your open seat in LFG. Votes are never named",
        onLine = function(what) pcall(G.groupLine, what) end,
        -- 0.94.0: the boss card in front of you, who needs a summon, and Ask a warlock.
        action = function() return G.summonAction and G.summonAction() or nil end,
        onAction = function() local ok, msg = pcall(G.summonAsk); print("|cffbb9a6eBlack Ledger:|r " .. tostring(msg):gsub("^.-:%d+: ", "")) end,
        lines = function(db, now)
        local r = ns.runs(db)
        local a = r.active
        if a and G.runSync then G.runSync(a) end
        if a or (G.kySample and G.runExtra) then
            local out = a and {{("%s - %d min"):format(a.place, math.max(0, math.floor((G.serverNow() - a.start) / 60))), "gold"},
                {plural(#a.bosses, "boss"):gsub("bosss", "bosses") .. ", " .. plural(a.deaths, "death")}} or {{"Sample run", "gold"}}
            G.groupRows(out, LINES)
            if a and a.bosses[#a.bosses] then out[#out+1] = {"Last: " .. a.bosses[#a.bosses].name} end
            if G.runExtra then pcall(G.runExtra, out, LINES) end
            return out
        end
        local last = r.list[1]
        local out = G.groupRows({}, LINES)
        if #out > 0 then return out end
        return {{"Not in a run."}, last and {"Last: " .. ns.runText(last)} or nil}
    end},
    -- 0.97.0: the Banner, Same layer? and the War Camp. Each shows only while it has something to say.
    {key = "banner", title = "The Banner", view = "guildmap", default = true, lineAction = "Pin", lineWide = 62,
        lineTip = "Strike together: a pin on your map, joining or leaving, or 5 more minutes",
        resolveLine = function(what)
            local s = G.skNow()
            local str = tostring(what or "")
            local id, want = str:match("^skin:([^:]+):(%a+)$")
            if id then
                if not s or tostring(s.id) ~= id then return nil end
                local _, _, me = G.state()
                local mine = s.joins and s.joins[ns.shortName(me):lower()] and true or false
                return ((want == "in" and not mine) or (want == "out" and mine)) and what or nil
            end
            local addId, land = str:match("^skadd:([^:]+):(%d+)$")
            if addId then
                return (s and tostring(s.id) == addId and tostring(s.land) == land) and what or nil
            end
            local goId = str:match("^skgo:(.+)$")
            if goId then
                return (s and tostring(s.id) == goId) and what or nil
            end
            return what
        end,
        onLine = function(what)
            local str = tostring(what or "")
            local key = str:match("^(skin):") or str:match("^(skadd):") or str:match("^(skgo):") or what
            local ok, msg = pcall(G.skLine, key)
            print("|cffbb9a6eBlack Ledger:|r " .. tostring(msg):gsub("^.-:%d+: ", "") .. ".")
            return ok
        end,
        only = function(db) return not G.instanceKind() and (G.featureOn("banner") and ns.bannerNow(G.bfDb(), G.serverNow()) ~= nil or G.skNow() ~= nil) end,
        action = function(db) local b = ns.bannerNow(G.bfDb(), G.serverNow()); return b and not ns.sameName(b.by, ns.me) and select(4, G.bfWhere(b.by)) and "Waypoint" or nil end,
        onAction = function() local b = ns.bannerNow(G.bfDb(), G.serverNow()); if b then G.waypointTo((select(4, G.bfWhere(b.by)))) end end,
        lines = function(db)
        local b = G.featureOn("banner") and ns.bannerNow(G.bfDb(), G.serverNow())
        local out = G.skRows(LINES)
        local s = G.skNow()
        if s then
            for _, r in ipairs(out) do
                if r[3] == "skin" then r[3] = "skin:" .. tostring(s.id) .. ":" .. (r[4] == "Out" and "out" or "in")
                elseif r[3] == "skadd" then r[3] = "skadd:" .. tostring(s.id) .. ":" .. tostring(s.land)
                elseif r[3] == "skgo" then r[3] = "skgo:" .. tostring(s.id) end
            end
        end
        if not b then return out end
        for i, l in ipairs(ns.bannerLines(b, G.serverNow(), ns.me, G.bfWhere(b and b.by or ""))) do out[#out+1] = {l, i == 1 and "gold" or nil} end
        return out
    end},
    {key = "leadcalls", first = true, title = "Leader calls", view = "guildmap", default = true, lineAction = "Call", lineWide = 78,
        lineTip = "Shows this on every member's screen",
        onLine = function(what) local ok, msg = pcall(G.leadLine, what); if not ok then print("|cffbb9a6eBlack Ledger:|r " .. tostring(msg):gsub("^.-:%d+: ", "") .. ".") end end,
        only = function() return #G.leadRows() > 0 end,
        lines = function() return G.leadRows() end},
    {key = "sermon", first = true, names = true, title = "Sermon", view = "calendar", default = true, lineAction = "Skip", lineWide = 52,
        lineTip = "For the leader: skips this line, or ends the Sermon for all",
        resolveLine = function(what)
            local s = G.sermonOn()
            local str = tostring(what or "")
            local id, idx = str:match("^skip:([^:]+):(%d+)$")
            if id then
                return (s and tostring(s.id) == id and (s.done + 1) == tonumber(idx)) and what or nil
            end
            local stopId = str:match("^stop:(.+)$")
            if stopId then
                return (s and tostring(s.id) == stopId) and what or nil
            end
            return s and what or nil
        end,
        onLine = function(what)
            local str = tostring(what or "")
            local key = str:find("^skip:") and "skip" or str:find("^stop:") and "stop" or what
            local ok, msg = pcall(G.sermonLine, key)
            print("|cffbb9a6eBlack Ledger:|r " .. tostring(msg):gsub("^.-:%d+: ", "") .. ".")
            return ok
        end,
        action = function()
            local label = G.sermonTurn()
            if not label then return nil end
            local s = G.sermonOn()
            return label, s and (tostring(s.id) .. ":" .. tostring(s.done)) or label
        end,
        onAction = function() local ok, msg = pcall(G.sermonSay); if not ok then print("|cffbb9a6eBlack Ledger:|r " .. tostring(msg):gsub("^.-:%d+: ", "") .. ".") end; return ok end,
        only = function() return #G.sermonRows(LINES) > 0 end,
        lines = function()
            local out = G.sermonRows(LINES)
            local s = G.sermonOn()
            if s then
                for _, r in ipairs(out) do
                    if r[3] == "skip" then r[3] = "skip:" .. tostring(s.id) .. ":" .. tostring(s.done + 1)
                    elseif r[3] == "stop" then r[3] = "stop:" .. tostring(s.id) end
                end
            end
            return out
        end},
    {key = "firstweek", first = true, names = true, title = "First week", view = "firststeps", default = true, lineAction = "Whisper", lineWide = 62,
        lineTip = "Opens the chat box with their name. You write and send it",
        onLine = function(name) print("|cffbb9a6eBlack Ledger:|r " .. G.weekWhisper(name) .. ".") end,
        only = function() return G.week() ~= nil end,
        lines = function() return G.weekRows(LINES) end},
    {key = "tally", names = true, title = "Favor and Souls", view = "roster", default = true, lineAction = "Drop", lineWide = 52,
        lineTip = "Takes this member off the tracker",
        resolveLine = function(what)
            local b = ns.tallyBook(G.state())
            if not b or b.everyone then return nil end
            for _, n in ipairs(b.track or {}) do
                if ns.sameName(n, what) then return n end
            end
            return nil
        end,
        onLine = function(what) local ok = pcall(G.tallyFollow, what); return ok end,
        action = function() return G.tallySeesAll() and (ns.tallyBook(G.state()).everyone and "Show those I follow" or "Show everyone") or nil end,
        onAction = function() local ok = pcall(G.tallyMode); return ok end,
        only = function() return #G.tallyRows(LINES) > 0 end,
        lines = function() return G.tallyRows(LINES) end},
    {key = "samelayer", names = true, title = "Same layer?", view = "guildmap", default = true,
        lineAction = "Invite", lineWide = 62, lineTip = "A group invite: to a guild event, or to the layer an enemy was seen on",
        onLine = function(what) local ok, msg = pcall(G.bmLine, what); print("|cffbb9a6eBlack Ledger:|r " .. tostring(msg):gsub("^.-:%d+: ", "") .. "."); return ok end,
        only = function() return G.featureOn("samelayer") and #G.layerLines() > 0 or #G.bmRows() > 0 end,
        action = function() return G.layerAction() end,
        resolveAction = function(key) return G.layerResolveAction and G.layerResolveAction(key) or key end,
        onAction = function(key) return G.layerOnAction(key) end,
        lines = function()
        local out = G.bmRows()
        local all = {}
        for _, r in ipairs(out) do all[#all+1] = r end
        if G.featureOn("samelayer") then for _, r in ipairs(G.layerLines()) do all[#all+1] = r end end
        return all
    end},
    {key = "replay", names = true, title = "Battle replay", view = "guildmap", default = true,
        only = function() return G.featureOn("replay") and G.rpNow() ~= nil end,
        action = function() return G.rp.playing and "Pause" or "Play" end,
        onAction = function() pcall(G.rpToggle) end,
        lines = function() return G.rpTrackerLines() end},
    {key = "lastword", names = true, title = "The last word", view = "souls", default = true,
        only = function() return #G.lastWordLines() > 0 end,
        lines = function()
        local out = {}
        for i, l in ipairs(G.lastWordLines()) do if i <= LINES then out[#out+1] = l end end
        return out
    end},
    {key = "warcamp", first = true, title = "War Camp", view = "warroom", default = true, lineAction = "Bring",
        lineTip = "Offer or withdraw this piece for the War Camp",
        only = function(db) return G.featureOn("warcamp") and ns.campNow(G.bfSample or db, G.serverNow()) ~= nil end,
        resolveLine = function(what)
            local c = ns.campNow(G.bfSample or G.state(), G.serverNow())
            if not c then return nil end
            local cid, idx, pname, want = tostring(what or ""):match("^camp:([^:]+):(%d+):([^:]+):(%a+)$")
            if cid then
                local n = tonumber(idx)
                if tostring(c.id) ~= cid or not n or c.pieces[n] ~= pname then return nil end
                local _, _, me = G.state()
                local mine = c.bring and c.bring[n] and c.bring[n][ns.shortName(me)] and true or false
                if mine ~= (want == "drop") then return nil end
                return what
            end
            local n = tonumber(what)
            return (n and c.pieces[n]) and what or nil
        end,
        onLine = function(what)
            local idx = tonumber(tostring(what or ""):match("^camp:[^:]+:(%d+):")) or what
            local ok, msg = pcall(G.campToggle, idx)
            print("|cffbb9a6eBlack Ledger:|r " .. tostring(msg):gsub("^.-:%d+: ", ""))
            return ok
        end,
        lines = function(db)
        local c = ns.campNow(G.bfSample or db, G.serverNow())
        if not c then return {} end
        local _, _, me = G.state()
        local out = {{("%s, %s. %d of %d pieces covered"):format(c.place, ns.campWhen(c, G.serverNow()), ns.campCovered(c), #c.pieces), "gold"}}
        for i, p in ipairs(c.pieces) do
            local names = ns.campBringers(c, i)
            local mine = c.bring and c.bring[i] and c.bring[i][ns.shortName(me)] and true or false
            if #out < LINES then
                out[#out+1] = {p .. ": " .. (#names > 0 and table.concat(names, ", ") or "nobody yet"), #names == 0 and "gold" or nil, i,
                    bindKey = "camp:" .. tostring(c.id) .. ":" .. tostring(i) .. ":" .. tostring(p) .. ":" .. (mine and "drop" or "bring")}
            end
        end
        return out
    end},
    -- Guild camp and Bound five (0.189.0): shown while a campfire is marked, and while you level with others.
    {key = "guildcamp", names = true, title = "Guild camp", view = "guildmap", default = true, lineAction = "Go", lineTip = "Marks the campfire on your map",
        onLine = function(what) G.ldCampLine(what) end,
        only = function() return #G.ldCamps() > 0 end,
        lines = function() return G.ldCampLines() end},
    {key = "boundfive", names = true, title = "Bound five", view = "battlegrounds", default = true,
        only = function() return #(G.ldBound() or {}) > 1 end,
        lines = function() return G.ldBoundLines() end},
    -- The Reaping (0.194.0): while your own 30 minutes run.
    {key = "reaping", title = "The Reaping", view = "standings", default = true, lineAction = "Open", lineWide = 52, lineTip = "The Reaping: your score, and Stop early",
        onLine = function() G.pveDo(G.reapBox) end,
        only = function() return G.reapNow() ~= nil end,
        lines = function() return G.reapTrackRows() end},
    -- Guild hunt (0.179.0): score, time left and top hunters while one is on, and half an hour after.
    {key = "guildhunt", names = true, title = "Guild hunt", view = "calendar", default = true,
        only = function() return G.huntShown() ~= nil end,
        action = function() return G.huntJoinable(G.huntShown()) and "Sign up" or nil end,
        onAction = function() local ok, msg = pcall(G.huntJoin); print("|cffbb9a6eBlack Ledger:|r " .. tostring(msg):gsub("^.-:%d+: ", "") .. ".") end,
        lines = function() return G.huntLines() end},
    -- The Blood Moon (0.95.0): shown while one is up.
    {key = "bloodmoon", title = "Blood Moon", view = "warroom", default = true,
        only = function(db) return G.featureOn("bloodmoon") and ns.bloodMoonNow(G.muSample or db, G.serverNow()) ~= nil end,
        lines = function(db)
        local out = {}
        for i, l in ipairs(ns.bloodMoonLines(G.muSample or db, G.serverNow(), true)) do out[#out+1] = {l, i == 1 and "gold" or nil} end
        return out
    end},
    -- Keys and attunements (0.94.0): the walkthroughs you have started, each with its next step.
    {key = "keys", title = "Keys and attunements", view = "runs", default = false,
        only = function() if not G.featureOn("attunements") then return false end
            for _, s in pairs(G.kyStates()) do if s.count > 0 and not s.done then return true end end
            return false end,
        lines = function()
        local out = {}
        local states = G.kyStates()
        for _, w in ipairs(ns.ATTUNEMENTS) do
            local s = states[w.key]
            if s.count > 0 and not s.done and #out < LINES - 1 then
                out[#out+1] = {("%s: %d of %d"):format(w.name, s.count, s.total), "gold"}
                out[#out+1] = {"Next: " .. w.steps[s.nextStep].text}
            end
        end
        if #out == 0 then out[1] = {"No key or attunement started."} end
        return out
    end},
    -- In a dungeon on the list: its bosses as they fall, and the sacrifice to Myrkul once the final boss is down.
    {key = "dungeon", first = true, title = "Dungeon bosses", view = "runs", default = true,
        only = function(db) return ns.dungeonProgress(db) ~= nil end,
        action = function(db) return ns.canSacrifice(db) and "Sacrifice to Myrkul" or nil end,
        -- 0.115.0: the button always shows. Grey with a reason, lit when ready, then Add your screenshot.
        button = function() return G.featureOn("sacbutton") and G.sacrificeButton() or nil end,
        onAction = function() if G.featureOn("sacbutton") then G.sacrificeAct() else G.sacrifice() end end,
        lines = function(db)
        local p = ns.dungeonProgress(db)
        if not p then return {{"Not in a listed dungeon."}} end
        local out = {{("%s: bosses %d / %d"):format(p.place, p.done, p.total), "gold"}}
        out[#out+1] = {("UDL in group: %d of %d needed"):format(math.min(p.guildmates, ns.SACRIFICE_GUILDMATES), ns.SACRIFICE_GUILDMATES),
            not p.enoughGuild and "red" or nil}
        out[#out+1] = p.hasMarker and {"Knight present: " .. table.concat(p.markers, ", ")} or {"Needs a Knight or Inner Council in group", "red"}
        if p.wings then
            -- A wing dungeon: each wing's last boss, offered or not, across runs.
            if p.final then out[#out+1] = {"Sacrifice " .. p.final .. " to Myrkul", "gold"} end
            for _, w in ipairs(p.wings) do
                out[#out+1] = {(w.offered and ns.hueText("good", "7fd17f") .. "[done]|r " or "[    ] ") .. w.name .. ": " .. w.final}
            end
        elseif p.sacrificed then out[#out+1] = {ns.hueText("good", "7fd17f") .. "[done]|r " .. p.final .. " offered to Myrkul"}
        elseif p.finalDown then out[#out+1] = {"Sacrifice " .. p.final .. " to Myrkul", "gold"} end
        local reserve = (#p.extra > 0 and 1 or 0) + (#p.waived > 0 and 1 or 0)
        local cap = math.max(1, LINES - reserve)
        local omitted = 0
        for _, name in ipairs(p.missing) do
            if #out >= cap then omitted = omitted + 1
            else out[#out+1] = {"[    ] " .. name} end
        end
        if omitted > 0 then
            if #out >= cap and #out > 3 then out[#out] = {("... and %d more"):format(omitted + 1)}
            elseif #out < cap then out[#out+1] = {("... and %d more"):format(omitted)} end
        end
        if #p.extra > 0 and #out < LINES then out[#out+1] = {"Also down: " .. table.concat(p.extra, ", ")} end
        if #p.waived > 0 and #out < LINES then out[#out+1] = {"Not needed: " .. table.concat(p.waived, ", ")} end
        return out
    end},
    -- In a battleground, for an Initiate or Squire while a hunt Oath is approved: the kill waiting for its sacrifice,
    -- the group rule and each race's progress.
    {key = "hunt", title = "Battleground hunt", view = "runs", default = true,
        only = function(db)
            if not (G.inBattleground() and ns.huntLive()) then return false end
            local rank = G.huntRank()
            local k = ns.huntPending(db, time())
            return rank == "Initiate" or rank == "Squire" or (k ~= nil and k.race ~= nil and k.class ~= nil)
        end,
        action = function(db) local k = ns.huntPending(db, time()); return k and k.race and k.class and "Sacrifice to Myrkul", k and (tostring(k.name) .. ":" .. tostring(k.at or "")) or nil end,
        onAction = function() G.sacrifice() end,
        lines = function(db)
        local out = G.groupRuleLines()
        local k = ns.huntPending(db, time())
        if k and k.race and k.class then out[#out+1] = {("Sacrifice %s (%s %s)"):format(k.name, k.race, k.class), "gold"} end
        local rank = G.huntRank()
        for _, r in ipairs(ns.HUNT_RACES) do
            if #out >= LINES then break end
            local p = ns.huntProgress(db, r.race, rank)
            local _, step, need, have = ns.huntTollNext(db, r.race)
            local toll = step and (", kills %d / %d"):format(math.min(have, need or 0), need or 0) or ""
            out[#out+1] = {("%s %s %d / %d%s"):format(p.complete and ns.hueText("good", "7fd17f") .. "[done]|r" or "[    ]", r.race, p.done, p.total, toll)}
        end
        return out
    end},
    -- In an Alliance capital, or with a dead leader waiting, while a leader Oath is approved: the group rule, the
    -- leader waiting for the sacrifice and which leaders have fallen.
    {key = "leaders", title = "Alliance leaders", view = "runs", default = true,
        only = function(db)
            if G.citySample or G.cityOn() and G.cityNow() then return true end
            if not ns.leaderLive() then return false end
            local k = ns.huntPending(db, time())
            return ns.leaderCity(G.zoneName()) or (k and k.leader ~= nil) or false
        end,
        action = function(db) local k = ns.huntPending(db, time()); return k and k.leader and "Sacrifice to Myrkul", k and (tostring(k.leader) .. ":" .. tostring(k.at or "")) or nil end,
        onAction = function() G.sacrifice() end,
        lines = function(db)
        -- 0.180.0: a city raid's progress first (CityRaid.lua).
        local out = G.cityLines()
        if not ns.leaderLive() then return out end
        for _, l in ipairs(G.groupRuleLines()) do out[#out+1] = l end
        local k = ns.huntPending(db, time())
        if k and k.leader then out[#out+1] = {"Sacrifice " .. k.leader, "gold"}
        else out[#out+1] = {"Target the fallen leader to offer it"} end
        for _, l in ipairs(ns.leaderProgress(db, db.path and db.path.storedAt or 0)) do
            if #out >= LINES then break end
            out[#out+1] = {(l.done and ns.hueText("good", "7fd17f") .. "[done]|r " or "[    ] ") .. l.name}
        end
        return out
    end},
    -- For a Knight or Inner Council member in a listed dungeon with an Initiate or Squire: the bosses they may
    -- need marked Not needed (a rare spawn the list missed), and a button to the marking picker.
    {key = "marking", first = true, title = "Marking duty", view = "runs", default = true,
        only = function(db) return G.markingDuty(db) ~= nil end,
            action = function(db)
                local d = G.markingDuty(db)
                if d and d.hunt then return "Mark a class" end
                for _, name in ipairs(d and d.progress.missing or {}) do
                    if name ~= d.progress.final then return "Mark a boss" end
                end
            end,
        onAction = function() G.openView("runs") end,
        lines = function(db)
        local duty = G.markingDuty(db)
        if not duty then return {{"No Initiate or Squire to mark for."}} end
        if duty.hunt then
            return {{"Battleground hunt: marking for " .. table.concat(duty.members, ", "), "gold"},
                {"If no one plays a race and class, mark it Not needed."}}
        end
        local p = duty.progress
        local out = {{p.place .. ": marking for " .. table.concat(duty.members, ", "), "gold"}}
        out[#out+1] = {("Bosses %d / %d"):format(p.done, p.total)}
        if #p.missing == 1 and p.missing[1] == p.final then out[#out+1] = {"Only the final boss remains"}
            elseif #p.missing > 0 then out[#out+1] = {"If one never shows, mark it Not needed:"} end
        for _, name in ipairs(p.missing) do
            if #out >= LINES - 1 then break end
            if name ~= p.final then out[#out+1] = {"[    ] " .. name} end
        end
        if #p.waived > 0 and #out < LINES then out[#out+1] = {"Not needed: " .. table.concat(p.waived, ", ")} end
        return out
    end},
    -- Your approved Path as a to-do list: what to fix first, what you can work on, what waits.
    {key = "path", first = true, title = "My Path", view = "quests", lineAction = "Proof",
        only = function()
            local r = G.pathRank and G.pathRank()
            return r ~= "Knight" and r ~= "Inner Council" and r ~= "Recruit"
        end,
        onLine = function(id) return G.captureProof(id, "tracker") end, lines = function(db)
        local path = G.walkedPath and G.walkedPath() or db.path
        local summary = path and (not G.pathRank or G.pathRank() ~= "Recruit") and ns.favorSummary(db)
        if not summary then return {{"Your Path is not approved yet."}} end
        local rank = {fix = 1, open = 2, sent = 3, locked = 4, verified = 5, done = 6}
        local tags = {fix = ns.hueText("bad", "e06060") .. "[fix]|r ", open = ns.hueText("warn", "e0b85a") .. "[open]|r ", sent = "[sent] ",
            locked = "|cff8a7f70[locked]|r ", verified = ns.hueText("good", "7fd17f") .. "[sealed]|r ", done = ns.hueText("good", "7fd17f") .. "[done]|r "}
        local items, verified = {}, 0
        for _, id in ipairs(db.path.quests or {}) do
            local q = ns.catalog[id]
            if q then
                local j, credit = db.judgments and db.judgments[id], db.credits and db.credits[id]
                local st
                if credit then st = "done"
                elseif j and j.status == "Verified" then st = "verified"
                elseif j and (j.status == "Revision required" or j.status == "Rejected") and ns.deedState(db, id, true) ~= "Sent" then st = "fix"
                elseif db.sentPetitions and db.sentPetitions[id] then st = "sent"
                elseif G.gateFor and not G.gateFor(id) then st = "locked"
                else st = "open" end
                if st == "done" or st == "verified" then verified = verified + 1 end
                items[#items+1] = {st = st, name = q.name, marrow = q.category == "Mandatory", id = id}
            end
        end
        table.sort(items, function(a, b)
            if rank[a.st] ~= rank[b.st] then return rank[a.st] < rank[b.st] end
            if a.marrow ~= b.marrow then return a.marrow end
            return a.name < b.name
        end)
        local out = {{("Favor %d / %d - %d of %d verified"):format(summary.oathFavor, summary.target.oathFavor, verified, #items), "gold"}}
        for i, it in ipairs(items) do
            if i > (tonumber(db.ui and db.ui.pathLines) or LINES - 1) then break end
            local tag = tags[it.st]
            if G.featureOn("deedstates") and G.deedStateOf then tag = ns.deedChip(G.deedStateOf(it.id)) .. " " end
            out[#out+1] = {tag .. it.name .. (it.marrow and " (Marrow)" or ""), nil, it.id}
        end
        return out
    end},
    -- A bounty target slain: the sacrifice that claims the bounty.
    {key = "bountykill", title = "Bounty kill", view = "bounties", default = true,
        only = function(db) local k = ns.huntPending(db, time()); return k ~= nil and k.bounty ~= nil end,
        action = function(db) local k = ns.huntPending(db, time()); return k and k.bounty and "Sacrifice to Myrkul", k and (tostring(k.name) .. ":" .. tostring(k.at or "")) or nil end,
        onAction = function() G.sacrifice() end,
        lines = function(db)
        local k = ns.huntPending(db, time())
        if not (k and k.bounty) then return {} end
        return {{"Sacrifice " .. k.name .. " to claim the bounty", "gold"}, {k.pays or ("%d gold, placed by %s"):format(k.gold or 0, tostring(k.placer))},
            {ns.plural(math.max(0, ns.HUNT_WINDOW - (time() - k.at)), "second") .. " left"}}
    end},
    -- Enemy intelligence: the enemy players the game shows near you, most dangerous first.
    {key = "nearby", names = true, title = "Nearby enemies", view = "intel", default = true,
        only = function(db) return db.ui.intelOff ~= true and G.intelList ~= nil and #G.intelList > 0 end,
        lines = function()
        return G.ecLines(G.trackerCards("nearby") and LINES * 2 or LINES)
    end},
    -- The alert banner: the last warning, for eight seconds.
    {key = "intelalert", names = true, title = "Enemy alert", view = "intel", default = true,
        only = function() return G.intelLast ~= nil and time() - G.intelLast.at <= 8 end,
        lines = function()
        local a = G.intelLast
        if not a then return {} end
        return {{a.text, (a.kind == "stealth" or a.kind == "kos") and "red" or "gold"}}
    end},
    -- Proof Capture: the proof stamp while the screenshot is taken, then where the file went.
    {key = "proof", title = "Proof", view = "quests", default = true,
        only = function() return G.proof ~= nil and (G.proof.mode == "stamp" or time() <= (G.proof.until_ or 0)) end,
        action = function() return G.proof and G.proof.mode ~= "stamp" and "Done" or nil end,
        onAction = function() G.dismissProof() end,
        lines = function()
        local p = G.proof
        if not p then return {} end
        local i = p.info
        if p.mode == "stamp" then
            local out = {{"Proof for the Black Ledger", "gold"}, {i.questName}, {i.branch}, {i.character .. ", " .. i.rank},
                {date("%Y-%m-%d %H:%M:%S", tonumber(p.rec and p.rec.at) or p.at)}, {"<Undead Lords>"}}
            if i.runLine then table.insert(out, 3, {i.runLine}) end   -- 0.257.0: the proof of a run says the run
            if i.code then table.insert(out, 3, {"Evidence code " .. i.code, "gold"}) end
            -- 0.236.0 (idea 237): with no code square, the same facts stand as one text line.
            local line = G.stampFallback and G.stampFallback()
            if line then out[#out + 1] = {tostring(line):gsub("|", "||")} end
            return out
        elseif p.mode == "saved" then
            return {{"Proof saved", "gold"}, {p.rec.file}, {"Upload it from your Screenshots folder."}, {"Post it in the proof channel in Discord."},
                {"Not verified until Inner Council says so."}}
        end
        return {{"The screenshot did not save.", "red"}, {"Nothing was recorded as proof."}, {"Try Capture Proof again."}}
    end},
    -- Souls of the Slain: the Hunger, your Souls, the kill combo, the Bloodrush and the last soul.
    {key = "souls", title = "Souls", view = "souls", default = true,
        only = function(db)
            if not G.soulsOn() then return false end
            local s, now = ns.souls(db), G.serverNow()
            local rush = (s.rush and s.rush.last and now - s.rush.last >= 0) and math.min(ns.RUSH_WINDOW, ns.rushLeft(s, now)) or 0
            return G.vwHand() ~= nil or ns.comboLeft(s, now) > 0 or rush > 0 or ns.hungerNow(now) ~= nil or (s.recent[1] ~= nil and now - s.recent[1].at <= 120)
        end,
        lines = function(db)
        local s, now, out = ns.souls(db), G.serverNow(), {}
        local h = ns.hungerNow(now)
        if h then
            local won = ns.soulGuild(db).hunger[h.id]
            local left = math.max(0, h.ends - now)
            out[#out+1] = won and {("Hunger fed by %s"):format(won.by), "gold"}
                or {("Myrkul hungers: %s, %d:%02d"):format(ns.hungerText(h), math.floor(left / 60), left % 60), "red"}
        end
        out[#out+1] = {ns.plural(s.held, "Soul"), "gold"}
        local combo = ns.comboText(s, now)
        if combo then out[#out+1] = {combo, "gold"} end
        for _, l in ipairs(G.vwRows()) do out[#out+1] = l end
        local left = (s.rush and s.rush.last and now - s.rush.last >= 0) and math.min(ns.RUSH_WINDOW, ns.rushLeft(s, now)) or 0
        if left > 0 then
            local name = ns.rushName(s.rush.n)
            out[#out+1] = {("Bloodrush: %s, %d s"):format(name or (s.rush.n .. " kill"), left), s.rush.n >= 2 and "red" or nil}
        end
        local r = s.recent[1]
        if r then
            local tier = ns.SOUL_TIER_BY[r.tier] or ns.SOUL_TIERS[1]
            out[#out+1] = {("Last soul: %s from %s"):format(ns.tierText(tier), r.enemy or "an enemy")}
        end
        return out
    end},
    -- Guild fights: guildmates in your zone with enemies near them, with Join to ask for their group invite.
    {key = "rescue", names = true, first = true, title = "Call to Arms", view = "worldpvp", default = true, lineAction = "I'm coming", lineWide = 66,
        lineTip = "Tells them who is coming, your level and how far. A waypoint points you there",
        onLine = function(name) local ok, msg = pcall(G.imComing, name); print("|cffbb9a6eBlack Ledger:|r " .. tostring(msg):gsub("^.-:%d+: ", "") .. "."); return ok end,
        only = function() return G.featureOn("rescuer") and (G.rescueSample or #G.rescueLines() > 0) and true or false end,
        lines = function()
        local out = {}
        for _, l in ipairs(G.rescueLines()) do if #out < LINES then out[#out+1] = l end end
        return out
    end},
    {key = "fights", names = true, title = "Guild fights", view = "souls", default = true, lineAction = "Join",
        lineTip = "Ask this guildmate for a group invite. Joining their group can move you to their layer",
        resolveLine = function(name)
            for _, f in ipairs(G.fightList()) do
                if ns.sameName(f.name, name) then return f.name end
            end
            return nil
        end,
        onLine = function(name) local ok, msg = pcall(G.ferryJoin, name); print("Black Ledger: " .. tostring(msg):gsub("^.-:%d+: ", "")); return ok end,
        only = function() return G.soulsOn() and #G.fightList() > 0 end,
        lines = function()
        local out = {}
        for _, f in ipairs(G.fightList()) do
            if #out >= LINES then break end
            out[#out+1] = {("%s: %s near"):format(f.name, ns.plural(f.enemies, "enemy", "enemies")), f.enemies >= 3 and "red" or nil, f.name}
        end
        return out
    end},
    -- Asking to join (Soul Ferry until 0.163.0): guildmates asking to join your fight.
    {key = "ferry", names = true, title = "Asking to join", view = "souls", default = true, lineAction = "Invite",
        lineTip = "Invite them to your group. The game can move them to your layer",
        resolveLine = function(name)
            for _, a in ipairs(ns.ferryList(time())) do
                if ns.sameName(a.name, name) then return a.name end
            end
            return nil
        end,
        onLine = function(name) local ok, msg = pcall(G.ferryInvite, name); print("Black Ledger: " .. tostring(msg):gsub("^.-:%d+: ", "")); return ok end,
        only = function() return #ns.ferryList(time()) > 0 end,
        lines = function()
        local out = {}
        for _, a in ipairs(ns.ferryList(time())) do
            if #out >= LINES then break end
            out[#out+1] = {a.name .. " asks to join your fight", "gold", a.name}
        end
        return out
    end},
    -- Guild on the map: members sharing their position, beside the world map, with Go for a waypoint.
    {key = "mapmembers", names = true, title = "Guild on the map", view = "guildmap", default = true, lineAction = "Go",
        lineTip = "Set a waypoint to this member, a TomTom arrow when TomTom is installed",
        onLine = function(name) G.waypointMember(name) end,
        only = function(db) return db.ui.mapList ~= false and WorldMapFrame and WorldMapFrame:IsShown() and #G.mapMembers() > 0 end,
        lines = function()
        local out = {}
        for _, m in ipairs(G.mapMembers()) do
            if #out >= LINES then break end
            out[#out+1] = {("%s %s, %s"):format(m.name, m.level and m.level > 0 and tostring(m.level) or "", m.zone), nil, m.name}
        end
        return out
    end},
    -- Defend: our keeps and outposts under attack, from Overlord or a guildmate's alert, with Go.
    {key = "defend", names = true, title = "Defend", view = "warfront", default = true, lineAction = "Go",
        lineTip = "Set a waypoint to the site under attack",
        onLine = function(key) local a = ns.warfrontAlerts[key]; if a then G.waypointTo(a) end end,
        only = function() return #ns.warfrontActive(ns.warfrontAlerts, time()) > 0 end,
        lines = function()
        local out = {}
        for _, a in ipairs(ns.warfrontActive(ns.warfrontAlerts, time())) do
            if #out >= LINES then break end
            out[#out+1] = {("%s under attack, %d min"):format(a.name, math.floor((time() - a.at) / 60)), "red", a.key}
        end
        return out
    end},
    -- War (0.83.0): each active war's score and goal, and kills to tag when the game showed no guild name.
    {key = "war", names = true, title = "War", view = "wars", default = true, lineAction = "Tag",
        lineTip = "Count this kill for the war. Only your own kills, within 10 minutes",
        onLine = function(id)
            local enemy, guild = tostring(id):match("^tag|(.-)|(.+)$")
            if not enemy then G.openView("wars"); return end
            local db = G.state()
            local e = db and db.guildWar and db.guildWar.enemies and db.guildWar.enemies[ns.shortName(enemy)]
            if e and e.lastKillBg and ns.warBgOut(db, {bg = 1}) then
                print("|cffbb9a6eBlack Ledger:|r Battleground kills are off in Settings, Wars.")
                return
            end
            local ok, msg = pcall(G.tagKill, enemy, guild)
            print("|cffbb9a6eBlack Ledger:|r " .. tostring(msg):gsub("^.-:%d+: ", ""))
        end,
        only = function(db) return G.tpShows() or G.featureOn("wars") and #(G.warSample and G.warSample.wars or ns.activeWars(db)) > 0 or G.battleTrack() ~= nil end,
        lines = function(db)
        local out = {}
        G.tpTrack(out)
        out[#out+1] = G.battleTrack()
        local gw = db.guildWar and db.guildWar.enemies
        for _, w in ipairs(not G.featureOn("wars") and {} or G.warSample and G.warSample.wars or ns.activeWars(db)) do
            out[#out+1] = {("<%s> us %d, them %d"):format(w.guild, w.us.total, w.them.total), "gold"}
            if w.goal == "kills" then out[#out+1] = {ns.warGoalText(w)} end
            for _, u in ipairs(G.untagged or {}) do
                if #out >= LINES then break end
                local e = gw and gw[ns.shortName(u.enemy)]
                local bgOut = (u.bg or (e and e.lastKillBg)) and ns.warBgOut(db, {bg = 1})
                if time() - u.at < 600 and not bgOut then out[#out+1] = {("Tag %s for <%s>"):format(u.enemy, w.guild), "red", "tag|" .. u.enemy .. "|" .. w.guild} end
            end
        end
        return out
    end},
    -- Grounds (0.84.0): this week's grounds and their status, with Call to arms on one that is slipping.
    {key = "grounds", names = true, title = "Grounds", view = "grounds", default = true, lineAction = "Call",
        lineTip = "Calls the guild to arms from where you stand, or pins a road nobody watches",
        resolveLine = function(what)
            local road, zone = tostring(what or ""):match("^(road:%d+)@(.*)$")
            if road then
                if tostring(G.zoneName() or "") ~= zone then return nil end
                local n = tonumber(road:match("^road:(%d+)$"))
                local roads = ns.roadsOf(G.state(), zone)
                return (n and roads and roads[n]) and what or nil
            end
            return what
        end,
        onLine = function(what)
            local road = tostring(what or ""):match("^(road:%d+)@") or what
            local ok, msg = pcall(function()
                if tostring(road):find("^road:%d+$") then
                    local res = G.rdClick(road)
                    return type(res) == "string" and res or (res and "Pinned on your map" or "Could not set a map pin.")
                end
                return G.callToArms()
            end)
            print("|cffbb9a6eBlack Ledger:|r " .. tostring(msg):gsub("^.-:%d+: ", ""))
            return ok
        end,
        -- Shown on a ground, or while one is slipping.
        only = function(db)
            if G.groundSample then return true end
            for _, at in pairs(G.slipping or {}) do if time() - at < 1800 then return true end end
            return ns.isGround(G.zoneName())
        end,
        lines = function(db)
        local out = {}
        local list = G.groundSample and G.groundSample.list or ns.groundsNow(db, time())
        for _, st in ipairs(list) do
            out[#out+1] = {ns.groundLine(st), st.status == "Holding" and "gold" or st.status == "Slipping" and "red" or nil, st.status == "Slipping" and st.zone or nil}
        end
        local zone = G.zoneName()
        for _, r in ipairs(G.rdRows(LINES - #out)) do
            if type(r[3]) == "string" and r[3]:match("^road:%d+$") then r[3] = r[3] .. "@" .. tostring(zone or "") end
            out[#out+1] = r
        end
        return out
    end},
    -- Warband (0.86.0): slots, roles and who is in.
    {key = "warband", names = true, title = "Warband", view = "battlegrounds", default = true, lineAction = "Tell",
        lineTip = "Sends your jobs, ticks who did theirs, or tells your group in chat",
        onLine = function(what) local ok, msg = pcall(G.jobLine, what); print("|cffbb9a6eBlack Ledger:|r " .. tostring(msg):gsub("^.-:%d+: ", "") .. ".") end,
        only = function(db) return G.jobBand() ~= nil or G.likelyRow() ~= nil end,
        lines = function(db)
        local w = G.jobBand()
        local out = {}
        out[1] = G.likelyRow()
        if not w then return out end
        out[#out+1] = {w.name .. ", " .. w.bg, "gold"}
        if G.jobTrack(out, LINES) then return out end
        for _, l in ipairs(ns.warbandCheck(w)) do out[#out+1] = {l} end
        for _, m in ipairs(w.members) do if #out >= LINES then break end; out[#out+1] = {m.name .. ", " .. m.role} end
        return out
    end},
    -- The Hunted (0.87.0): ladder enemies seen near you in the last 15 minutes, then the top of the ladder.
    {key = "hunted", names = true, title = "The Hunted", view = "hunted", default = true,
        only = function(db)
            if G.huntedSampleDb then return true end
            for _, at in pairs(G.huSeen or {}) do if time() - at < 900 then return true end end
            return false
        end,
        lines = function(db)
        db = G.huntedSampleDb or db
        local out, near = {}, {}
        for name, at in pairs(G.huSeen or {}) do
            local tier, foe = ns.huntedTier(db, name)
            if tier > 0 and time() - at < 900 then 
                out[#out+1] = {("Near: %s %s"):format(ns.tierName(tier), name), "red", card = {name = name, class = foe and foe.class, sub = "Near you now", chip = ns.tierName(tier), red = true}}
                near[name] = true
            end
        end
        for i, f in ipairs(ns.huntedLadder(db)) do
            if #out >= LINES or i > 3 then break end
            out[#out+1] = {ns.huntedLine(f), i == 1 and "gold" or nil, under = near[f.name],
                card = {name = f.name, class = f.class, sub = ns.plural(f.kills, "kill") .. ", " .. ns.plural(f.falls, "death"), chip = ns.tierName(f.tier)}}
        end
        return out
    end},
    -- Crown of Bones (0.88.0): shown while you hold it or a Crown-thief has it.
    {key = "crown", title = "Crown of Bones", view = "warroom", default = true,
        only = function(db)
            local c = ns.crown(G.crownSampleDb or db)
            return G.crownSampleDb ~= nil or ns.sameName(c.holder or "", G.me()) or c.thief ~= nil
        end,
        lines = function(db)
        db = G.crownSampleDb or db
        local c = ns.crown(db)
        local out = {{ns.crownLine(db, time()), c.thief and "red" or "gold"}}
        if ns.sameName(c.holder or "", G.me()) then
            local wk = c.glory[ns.weekKey(time())] or {}
            out[#out+1] = {"Your Crown glory this week: " .. ns.plural(math.floor(wk[ns.shortName(G.me())] or 0), "minute")}
            out[#out+1] = {"Glory counts flagged, outside towns and rest"}
            out[#out+1] = {"Needs an enemy seen in 5 minutes, a Claimed Ground or zone pressure"}
        end
        for _, l in ipairs(ns.crownWeek(db, time())) do if #out < LINES then out[#out+1] = {l} end end
        return out
    end},
    -- Bone Deck (0.90.0): while a hand waits or a Rite runs.
    {key = "rite", title = "Bone Deck", view = "bonedeck", default = true,
        only = function(db) return G.riteSampleDb ~= nil or ns.rites(db).hand ~= nil end,
        lines = function(db)
        local out = {}
        for i, l in ipairs(G.riteHandLines(G.riteDb(), true)) do out[#out+1] = {l, (i == 1 and "gold") or (l:find(": broken", 1, true) and "red") or nil} end
        return out
    end},
    -- Group quests (0.93.0): who in the group has each quest, Share all, and guildmates on your quests.
    {key = "groupquests", names = true, title = "Group quests", view = "runs", default = true, lineAction = "Invite", lineWide = 54,
        lineTip = "Does what it says, at once. Nothing is sent without your click",
        resolveLine = function(what)
            local str = tostring(what or "")
            local kind, rest = str:match("^(%a+):(.*)$")
            if not kind then return what end
            local g = ns.gatherBook(G.state())
            if kind == "invite" then
                local m = g.mine
                if not m then return nil end
                local k = rest:lower()
                if m.yes and m.yes[k] and not (m.invited and m.invited[k]) then return what end
                for _, s in ipairs(m.strangers or {}) do
                    if ns.sameName(s.name, rest) and not s.invited then return what end
                end
                return nil
            elseif kind == "join" then
                local a = g.asks and g.asks[rest:lower()]
                return (a and not a.joined) and what or nil
            elseif kind == "stop" then
                return g.mine and what or nil
            end
            return what
        end,
        onLine = function(name) local ok, msg = pcall(tostring(name):find(":", 1, true) and G.gatherClick or G.questInvite, name); print("|cffbb9a6eBlack Ledger:|r " .. tostring(msg):gsub("^.-:%d+: ", "")); return ok end,
        action = function() local _, _, n = G.questLines(); return G.featureOn("questshare") and not G.questSample and n > 0 and ("Share all (" .. n .. ")") or nil end,
        onAction = function() local ok, msg = pcall(G.questShareAll); print("|cffbb9a6eBlack Ledger:|r " .. tostring(msg):gsub("^.-:%d+: ", "")); return ok end,
        only = function() local lines, matches = G.questLines(); return #lines + #matches > 0 or #G.gatherRows({}, 1) > 0 end,
        lines = function()
        local out = G.gatherRows({}, 6)
        local lines, matches = G.questLines()
        for _, l in ipairs(lines) do
            if #out >= LINES - math.min(#matches, 2) then break end
            out[#out+1] = {l, l:find("you lack it", 1, true) and "gold" or nil}
        end
        for i, m in ipairs(matches) do
            if #out >= LINES or i > ns.QUEST_MATCH_LINES then break end
            out[#out+1] = {("%s: %s also on it"):format(m.title, table.concat(m.names, ", ")), nil, m.names[1], "Invite"}
        end
        return out
    end},
    -- Bone Games (0.92.0): open prophecies and your Draft team.
    {key = "games", title = "Bone Games", view = "bonegames", default = false,
        lines = function(db)
        local out = {}
        for _, l in ipairs(G.gamesLines(G.gamesSampleDb or db, true)) do out[#out+1] = {l, l:find("await your stake", 1, true) and not l:find(", 0 await", 1, true) and "gold" or nil} end
        return out
    end},
    -- Whispers of Myrkul (0.91.0): today's contracts, while any is left.
    {key = "whispers", title = "Whispers of Myrkul", view = "whispers", default = true,
        only = function(db)
            if G.myrkulSampleDb and G.myrkulSampleDb.whispers then return true end
            local kept, all = ns.whisperCount(db)
            return kept < all
        end,
        lines = function(db)
        local out = {}
        for _, l in ipairs(G.whisperRows(G.myrkulSampleDb and G.myrkulSampleDb.whispers and G.myrkulSampleDb or db, true)) do
            out[#out+1] = {l, l:find("^%[x%]") and "gold" or nil}
        end
        return out
    end},
    -- Blood Pact (0.89.0): while you have one, an offer waits or a vow runs.
    {key = "pact", title = "Blood Pact", view = "myrecord", default = true,
        only = function(db)
            if G.bondSampleDb then return true end
            return ns.pactOf(db, G.me()) ~= nil or #ns.pactOffers(db, G.me(), time()) > 0 or G.vow ~= nil
        end,
        lines = function(db)
        local out = {}
        for i, l in ipairs(G.pactLines(true)) do out[#out+1] = {l, (i == 1 and "gold") or (l:find("^Vow") and "red") or nil} end
        return out
    end},
    -- Wardens of the Veil (0.89.0): who is on watch.
    {key = "wardens", title = "Wardens of the Veil", view = "worldpvp", default = false,
        lines = function(db)
        local out = {}
        for i, l in ipairs(G.wardenLines(true)) do out[#out+1] = {l, i == 1 and "gold" or nil} end
        local mine = not G.bondSampleDb and G.wardenMine()
        if mine then out[#out+1] = {ns.wardenLine(mine)} end
        return out
    end},
    -- The Lure (0.89.0): while you are in one.
    {key = "lure", title = "The Lure", view = "warroom", default = true,
        only = function(db) return G.bondSampleDb ~= nil or ns.lureOf(db, G.me(), time()) ~= nil end,
        lines = function(db)
        local b = G.bondDb()
        local l, role = ns.lureOf(b, G.bondSampleDb and "You" or G.me(), time())
        if not l then return {} end
        local out = {{ns.lureLine(l, time()), l.bite and "red" or "gold"}}
        out[#out+1] = {role == "bait" and ("You are the Bait: " .. ns.lureBait(l.baitType).tip)
            or (l.bite and "You are a Snare. The bite is on" or "You are a Snare. Wait for the bite")}
        if l.bite then
            local bit, fell = 0, 0
            for _ in pairs(l.bite.biters) do bit = bit + 1 end
            for _ in pairs(l.bite.fell) do fell = fell + 1 end
            out[#out+1] = {("%d took the bait, %d killed"):format(bit, fell)}
        elseif l.reports and l.reports[1] then
            out[#out+1] = {"Last: " .. ns.lureReportLine(l.reports[1])}
        end
        local s = ns.lureSpot(b, l.zone, l.spot)
        if s then out[#out+1] = {ns.lureSpotLine(s)} end
        return out
    end},
    -- Phylactery (0.191.0): while one is out.
    {key = "phylactery", title = "Phylactery", view = "souls", default = true,
        only = function() return #G.phylRows() > 0 end, lines = function() return G.phylRows() end},
    -- Wraith Walk (0.88.0): while you walk as a ghost.
    {key = "wraith", names = true, title = "Wraith Walk", view = "souls", default = true,
        lineAction = "Count", lineWide = 52, lineTip = "Rise together: everyone here gets the same countdown and clicks Resurrect at zero",
        onLine = function(what) local ok, msg = pcall(what == "stop" and G.riseStop or G.riseStart); print("|cffbb9a6eBlack Ledger:|r " .. tostring(msg):gsub("^.-:%d+: ", "") .. ".") end,
        only = function(db) return G.wraithWalk ~= nil or (G.wraithSampleAt or 0) > time() - 60 or #G.riseRows() > 0 end,
        lines = function(db)
        local walk, rise = G.wraithWalk or G.wraithSample, G.riseRows()
        if not walk then return rise end
        local out = {unpack(rise)}
        out[#out+1] = {("Walking %d min. Killed by %s"):format(math.floor((time() - walk.start) / 60), walk.killer or "?"), "gold"}
        local names = {}
        for name, s in pairs(walk.seen) do names[#names+1] = {name = name, s = s} end
        table.sort(names, function(a, b) return a.s.at > b.s.at end)
        for _, n in ipairs(names) do
            if #out >= LINES - 2 then break end
            out[#out+1] = {n.name .. (n.s.class and (", " .. n.s.class) or "") .. (ns.wraithDebt(db, n.name, time()) and ", Wraith's Debt" or ""), ns.wraithDebt(db, n.name, time()) and "red" or nil}
        end
        out[#out+1] = {ns.graveLine(db, time())}
        out[#out+1] = {"/bl wraith sends what you see to the guild"}
        return out
    end},
    -- Tournament (0.86.0): your next match.
    {key = "tourney", first = true, title = "Tournament", view = "duels", default = true,
        only = function(db) return ns.nextMatch(db, G.me()) ~= nil end,
        lines = function(db)
        local t, m = ns.nextMatch(db, G.me())
        if not t then return {} end
        return {{t.name, "gold"}, {("Next: %s vs %s"):format(m.a, m.b)}, {t.place ~= "" and ("At " .. t.place) or ("Best of " .. t.bestOf)}}
    end},
    {key = "waiting", title = "Waiting for you", view = nil, lineAction = "Open", lineWide = 52, lineTip = "Shows the question. It leaves by itself if you never answer",
        resolveLine = function(key)
            local kind, id = tostring(key or ""):match("^act:sacrifice:([^:]+):(.*)$")
            if kind then
                local db = G.state()
                local kill = ns.huntPending(db, time())
                if kind == "kill" then
                    return (kill and (tostring(kill.name or "") .. ":" .. tostring(kill.at or "")) == id) and key or nil
                elseif kind == "boss" then
                    local ok, p = ns.canSacrifice(db)
                    return (not kill and ok and p and tostring(p.final or "") == id) and key or nil
                end
                return nil
            end
            return key
        end,
        onLine = function(key)
            local sendKey = tostring(key or ""):find("^act:sacrifice:") and "act:sacrifice" or key
            local ok = G.pveDo(G.waitOpen, sendKey)
            return ok
        end,
        lines = function()
            local out = G.waitRows()
            local db = G.state()
            local kill = ns.huntPending(db, time())
            local ok, p = not kill and ns.canSacrifice(db)
            for _, r in ipairs(out) do
                if r[3] == "act:sacrifice" then
                    if kill then r[3] = "act:sacrifice:kill:" .. tostring(kill.name or "") .. ":" .. tostring(kill.at or "")
                    elseif ok and p then r[3] = "act:sacrifice:boss:" .. tostring(p.final or "") end
                end
            end
            if #out == 0 then out[1] = {"Nothing waits for you."} end
            return out
        end},
}
G.TRACKER_BY = {}
for _, t in ipairs(G.TRACKERS) do G.TRACKER_BY[t.key] = t end
-- Kept trackers that hold others. Current run has its own way (G.mergedRunDef).
G.MERGE_HOSTS = {}
for _, host in pairs(ns.TRACKER_MERGES) do if host ~= "run" then G.MERGE_HOSTS[host] = true end end

function G.trackerUi()
    if G.trackerPass then return G.trackerPass end   -- one pass over every tracker reads the settings once (0.135.0)
    local db = G.state()
    if not (db and db.ui) then return nil end
    local ui = db.ui
    ui.trackers = type(ui.trackers) == "table" and ui.trackers or {}
    ui.trackerScale, ui.trackerAlpha, ui.trackerText = ui.trackerScale or 1, ui.trackerAlpha or .85, ui.trackerText or 12
    ui.trackerWidth, ui.trackerLines, ui.trackerTint = ui.trackerWidth or 230, ui.trackerLines or LINES, ui.trackerTint or "game"
    if ui.trackerCards == nil then ui.trackerCards = true end
    -- 0.252.0: every tracker is given its settings once for each list, not at every look. Nothing takes one out of a list,
    -- and a restored backup, a setup or another character brings a list of its own.
    if G.trackersReady ~= ui.trackers or G.trackersReadyN ~= #G.TRACKERS then
        for i, t in ipairs(G.TRACKERS) do
            local s = ui.trackers[t.key]
            if type(s) ~= "table" then
                s = {shown = t.default == true}
                ui.trackers[t.key] = s
            elseif s.shown == nil then
                s.shown = t.default == true
            end
            s.slot = s.slot or i
        end
        G.trackersReady, G.trackersReadyN = ui.trackers, #G.TRACKERS
    end
    -- A new install starts on the Quiet profile (Decide row 142). The others stay one click away in Settings, Profiles.
    if ui.startQuiet then
        ui.startQuiet = nil
        if (ui.profile == nil or ui.profile == "quiet") and not ui.setup then
            local keys = {}
            for _, t in ipairs(G.TRACKERS) do keys[#keys+1] = t.key end
            ns.applyProfile(ui, ns.PROFILE_BY.quiet, keys)
        end
    end
    ns.mergeParts(ui)
    return ui
end

-- Each tracker can have its own look; anything it does not set comes from the shared tracker settings.
G.TRACKER_OPTS = {scale = "trackerScale", alpha = "trackerAlpha", text = "trackerText", width = "trackerWidth",
    lines = "trackerLines", cards = "trackerCards", tint = "trackerTint", locked = "trackerLocked", hideCombat = "trackerHideCombat", hideInstance = "trackerHideInstance"}
function G.trackerOpt(ui, s, name, personalOnly)
    if name == "locked" and ui.trackerLocked and not personalOnly then return true end
    if type(s.opts) == "table" and s.opts[name] ~= nil then return s.opts[name] end
    if name == "locked" and personalOnly then return false end
    return ui[G.TRACKER_OPTS[name]]
end

-- 0.133.0 (overhaul stage 6): which lines a tracker shows. A line is known by its heading ("Last 24 h"), so it stays
-- hidden as its numbers change. Rows of a list (names, bosses, deeds) are one part. Returns its key and its name.
function ns.trackerLineKind(def, row, index)
    -- 0.162.0: a line of a tracker merged into this one is known by that tracker.
    if row and row.part and row.part ~= def.key then return "part:" .. row.part, G.TRACKER_BY[row.part].title end
    local text = tostring(row and row[1] or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("^%s+", "")
    if def.names or row[3] ~= nil or text:find("^%[") or text:find("^%d+%. ") then return "list", "The list" end
    if def.first and index == 1 then return "first", "The first line" end
    if text:find("^Sacrifice ") then return "sacrifice", "The sacrifice" end
    if text:find("^Last slain by ") then return "lastslain", "Last slain by" end
    local head = text:match("^(.-): ")
    if head and #head > 0 and #head <= 30 then text = head
    elseif index == 1 then return "first", "The first line" end
    local kind = text:lower():gsub("%d+", "#"):gsub("sses%f[%A]", "ss"):gsub("([^s%A])s%f[%A]", "%1")
    return kind, text
end
-- The parts of a tracker the member may show or hide: the ones it has now, then the ones already hidden.
function ns.trackerParts(def, rows, hidden)
    local out, seen = {}, {}
    if def.key == "proof" then return out end
    for i, row in ipairs(rows or {}) do
        local kind, name = ns.trackerLineKind(def, row, i)
        if not seen[kind] then seen[kind] = true; out[#out+1] = {kind = kind, name = name, hidden = hidden and hidden[kind] ~= nil or false} end
    end
    -- A merged tracker's parts can be hidden before they have something to say.
    for _, part in ipairs(def.merged and ns.TRACKER_MERGE_ORDER or {}) do
        local kind = "part:" .. part
        if ns.TRACKER_MERGES[part] == def.key and not seen[kind] then
            seen[kind] = true
            out[#out+1] = {kind = kind, name = G.TRACKER_BY[part].title, hidden = hidden and hidden[kind] ~= nil or false}
        end
    end
    local gone = {}
    for kind, name in pairs(hidden or {}) do
        local k, n = kind, tostring(name)
        if tostring(kind):find("^last slain by ") then k, n = "lastslain", "Last slain by" end
        if not seen[k] then seen[k] = true; gone[#gone+1] = {kind = k, name = n, hidden = true} end
    end
    table.sort(gone, function(a, b) return a.name < b.name end)
    for _, p in ipairs(gone) do out[#out+1] = p end
    -- A tracker that is only a list has nothing to choose between.
    if #out == 1 and not out[1].hidden then return {} end
    return out
end
-- The rows left after the member's choices. The proof stamp always shows whole.
function ns.trackerRows(def, rows, hidden, most)
    if def.key == "proof" then return rows end
    local out = {}
    for i, row in ipairs(rows or {}) do
        if #out >= (tonumber(most) or LINES) then break end
        if not (hidden and hidden[(ns.trackerLineKind(def, row, i))]) then out[#out+1] = row end
    end
    return out
end

-- 0.248.0: a line too long for its tracker goes on under itself. Returns how much taller than size it made the row.
local function wrapped(fs, size)
    local high = tonumber((fs:GetStringHeight())) or 0
    return high > math.max(14.5, size * 1.5) and math.ceil(high - size - 1) or 0
end

-- 0.160.0: a tracker's rows as cards, as the approved mockup shows: a dot in the class's color, the name with a
-- quieter line under it, and a chip. row.card = {name, sub, class, chip, red}. A list row with no card of its own
-- is one line on a card. Text that is not a list stays text.
function G.trackerCards(key)
    local ui = G.trackerUi()
    local s = ui and ui.trackers[key]
    return s ~= nil and G.trackerOpt(ui, s, "cards") and true or false
end
local function rowCard(f, i)
    local c = f.cards[i]
    if c then return c end
    c = {at = f:CreateTexture(nil, "BACKGROUND")}
    c.fill = ns.skinBox(f, c.at, "BACKGROUND", -3, "Fill")
    c.edge = ns.skinBox(f, c.at, "BACKGROUND", -2, "EdgeSmall")
    c.dot = f:CreateTexture(nil, "OVERLAY")
    c.dot:SetTexture(ns.SKIN_ART .. "Dot")
    c.dot:SetSize(8, 8)
    c.sub = f:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
    c.sub:SetJustifyH("LEFT")
    c.chip = f:CreateFontString(nil, "OVERLAY", "UDLFontNormalSmall")
    f.cards[i] = c
    return c
end
local function cardHide(c)
    if not c then return end
    c.fill:SetShown(false); c.edge:SetShown(false); c.dot:Hide(); c.sub:Hide(); c.chip:Hide()
    G.lookPill(nil, c.chip, false)
end
-- Lays one card at y and returns its height. o: {width, text, alpha, head, body}.
local function cardLay(f, i, row, y, o)
    local c, fs, U, t = rowCard(f, i), f.lines[i], ns.UDL, G.theme()
    local d = row.card or {}
    local h = d.sub and (o.text * 2 + 13) or (o.text + 10)
    c.at:ClearAllPoints()
    c.at:SetPoint("TOPLEFT", f, "TOPLEFT", 5, y)
    c.at:SetSize(o.width - 10, h)
    local radius = math.min(G.lookNow().card, math.floor(h / 2))
    c.fill:Fit(radius); c.edge:Fit(radius)
    c.fill:SetColor(t.card[1], t.card[2], t.card[3], o.alpha)   -- the palette's panel color
    c.edge:SetColor(t.border[1], t.border[2], t.border[3], o.alpha)
    c.fill:SetShown(true); c.edge:SetShown(true)
    local x, right, under = 12, 10, 0
    c.dot:SetShown(d.class ~= nil)
    if d.class then
        local rgb = G.classColor({class = d.class})
        c.dot:ClearAllPoints()
        c.dot:SetPoint("LEFT", c.at, "LEFT", 8, 0)
        c.dot:SetVertexColor(rgb[1], rgb[2], rgb[3], 1)
        x = 27
    end
    local lb = f.lineButtons and f.lineButtons[i]
    if lb and lb:IsShown() then
        lb:ClearAllPoints()
        lb:SetPoint("RIGHT", c.at, "RIGHT", -5, 0)
        right = right + lb:GetWidth() + 4
    end
    local label = d.name and (ns.streamText and ns.streamText(d.name) or d.name) or nil
    if label and ns.paletteNow and (row[2] == "red" or d.red) and not tostring(label):find("^! ") then
        label = "! " .. label
    end
    c.chip:SetShown(d.chip ~= nil)
    if d.chip then
        local chipSize = math.max(8, o.text - 3)
        local maxChip = math.max(24, o.width - right - 18)
        G.face(c.chip, chipSize, true)
        c.chip:SetText(d.chip)
        if c.chip.SetWidth then c.chip:SetWidth(0) end
        while chipSize > 6 and ((tonumber((c.chip:GetStringWidth())) or #d.chip * 6) + 16) > maxChip do
            chipSize = chipSize - 1
            G.face(c.chip, chipSize, true)
        end
        local chipW = tonumber((c.chip:GetStringWidth())) or #d.chip * 6
        if chipW + 16 > maxChip then
            if c.chip.SetWordWrap then c.chip:SetWordWrap(false) end
            if c.chip.SetWidth then c.chip:SetWidth(math.max(16, maxChip - 16)) end
            chipW = math.max(16, maxChip - 16)
        end
        if d.red then c.chip:SetTextColor(ns.hue("bad", 1, .55, .48)) else c.chip:SetTextColor(U.gold[1], U.gold[2], U.gold[3]) end
        c.chip:ClearAllPoints()
        c.chip:SetPoint("RIGHT", c.at, "RIGHT", -right - 4, 0)
        local chip = chipW + 20
        -- 0.253.0: a name too long to stand beside its pill keeps the line, and the pill goes under it.
        local name, long = fs:GetText(), ""
        for word in tostring(label or name or ""):gmatch("%S+") do if #word > #long then long = word end end
        fs:SetText(long)
        local unbounded = fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth() or (fs.GetStringWidth and fs:GetStringWidth()) or 0
        local room = o.width - x - right - chip
        if room < 40 or (tonumber(unbounded) or 0) > room then
            under = math.max(o.text + 6, chipSize + 9)
            c.chip:ClearAllPoints()
            c.chip:SetPoint("BOTTOMRIGHT", c.at, "BOTTOMRIGHT", -right - 4, 6)
        else right = right + chip + 5 end   -- 0.253.0: the quiet line keeps 8 from the pill, it kept 3
        fs:SetText(name)
    end
    G.lookPill(f, c.chip, d.chip ~= nil)
    local wide = math.max(20, o.width - x - right)
    fs:ClearAllPoints()
    fs:SetPoint("TOPLEFT", f, "TOPLEFT", x, y - 4)
    fs:SetWidth(wide)
    if label then fs:SetText(label) end
    c.sub:SetShown(d.sub ~= nil)
    if d.sub then
        G.face(c.sub, math.max(8, o.text - 1))
        c.sub:SetText(ns.streamText and ns.streamText(d.sub) or d.sub)
        c.sub:SetTextColor(U.muted[1], U.muted[2], U.muted[3])
        c.sub:ClearAllPoints()
        c.sub:SetWidth(wide)
    end
    local down = wrapped(fs, o.text)
    if d.sub then
        c.sub:SetPoint("TOPLEFT", f, "TOPLEFT", x, y - o.text - 6 - down)
        down = down + wrapped(c.sub, o.text)
    end
    down = down + under
    if down > 0 then h = h + down; c.at:SetSize(o.width - 10, h) end
    return h
end
-- How many names a list holds, in a pill on its bar.
local function countPill(f, n, base)
    if not f.count and n == 0 then
        if f.titleInset ~= base then f.titleInset = base; f.title:SetPoint("TOPRIGHT", base, -4) end
        return
    end
    if not f.count then
        f.count = f:CreateFontString(nil, "OVERLAY", "UDLFontNormalSmall")
        f.count:SetPoint("TOPRIGHT", base - 12, -5)
    end
    f.count:SetText(tostring(n))
    f.count:SetShown(n > 0)
    local U = ns.UDL
    f.count:SetTextColor(U.gold[1], U.gold[2], U.gold[3])
    G.lookPill(f, f.count, n > 0, "ARTWORK")
    local inset = n > 0 and base - 34 or base
    if f.titleInset ~= inset then f.titleInset = inset; f.title:SetPoint("TOPRIGHT", inset, -4) end
end

-- A line's text, and its button. A tracker starts with ten; one with others merged into it adds more as it needs them.
local function lineText(f, i)
    local fs = f:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
    fs:SetJustifyH("LEFT")
    f.lines[i] = fs
    return fs
end
local REPEATABLE_TRACKERS = {
    waiting = true, path = true, firstweek = true, banner = true,
    grounds = true, groupquests = true, fights = true, ferry = true,
    pvp = true, rescue = true,
}
local function allowTrackerRepeat(btn, key)
    if not (key and REPEATABLE_TRACKERS[key] and G.actedBtn) then return end
    local prev = G.actedBtn[btn]
    if not prev then return end
    if prev.listKey == rawget(btn, "udlListKey") and prev.key == rawget(btn, "udlItemKey") and prev.gen == rawget(btn, "udlItemGen") then
        local now = G.pickNow and G.pickNow() or 0
        local dt = now - (prev.at or 0)
        if dt >= 0.4 or dt < 0 then G.actedBtn[btn] = nil end
    end
end
local function lineButton(f, def, i)
    local b = CreateFrame("Button", "UDLBlackLedgerTrackerLine_" .. def.key .. i, f.listBody or f, "UIPanelButtonTemplate")
    b:SetSize(def.lineWide or 44, 14)
    b:SetText(def.lineAction)
    b:SetScript("OnClick", function(self)
        G.trackerUsed(def.key)
        local qid = self.questId
        if not qid then return end
        local partKey = self.part or def.key
        local tdef = G.TRACKER_BY[partKey]
        if not tdef or not tdef.onLine then return end
        local function forceRedraw()
            G.drawTracker(def.key)
        end
        allowTrackerRepeat(self, partKey)
        G.runListAction(self, function()
            if tdef.resolveLine then return tdef.resolveLine(self.udlResolveKey or qid) end
            return qid
        end, function(target)
            local ok, res = pcall(tdef.onLine, target)
            if not ok or res == false then return false end
        end, forceRedraw)
    end)
    b:SetScript("OnEnter", function(self)
        if GameTooltip then GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(self.tip or G.TRACKER_BY[self.part or def.key].lineTip or "Capture Proof for this quest", ns.goldText()); if self.line then GameTooltip:AddLine(ns.streamText and ns.streamText(self.line) or self.line, .91, .85, .76, true) end; GameTooltip:Show() end
    end)
    b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    b:Hide()
    if G.skin then pcall(G.skin, b) end
    f.lineButtons[i] = b
end

-- A wrapped line can be wider than its frame and still be fully readable.
local function trackerLineCut(fs)
    if fs.IsTruncated then
        local cut = fs:IsTruncated()
        if cut ~= nil then return cut end
    end
    local limit = fs.GetMaxLines and fs:GetMaxLines() or 0
    local count = fs.GetNumLines and fs:GetNumLines() or 0
    local single = fs.udlRoom ~= nil or limit == 1 or (fs.CanWordWrap and fs:CanWordWrap() == false)
    if not single and (limit <= 0 or count < limit) then return false end
    local wide = tonumber(fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth() or 0) or 0
    local avail = fs.udlRoom or tonumber((fs:GetWidth())) or 0
    return wide > avail + 1
end

function G.trackerTipLines(f)
    local cut = {}
    for _, fs in ipairs(f.lines or {}) do
        if fs:IsShown() and trackerLineCut(fs) then cut[#cut+1] = fs:GetText() end
    end
    return cut
end

local function makeTracker(def)
    local f = CreateFrame("Frame", "UDLBlackLedgerTracker_" .. def.key, UIParent)
    if G.stRegister then G.stRegister(f) end
    f.udlKey = def.key
    f:SetSize(230, 60)
    f:SetFrameStrata("MEDIUM")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f.dragging, f.placedAt = false, ""
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetTexture(WHITE)
    f.bg:SetAllPoints(f)
    f.edges = {}
    for i = 1, 4 do
        local e = f:CreateTexture(nil, "BORDER")
        e:SetTexture(WHITE)
        f.edges[i] = e
    end
    f.edges[1]:SetPoint("TOPLEFT"); f.edges[1]:SetPoint("TOPRIGHT"); f.edges[1]:SetHeight(1)
    f.edges[2]:SetPoint("BOTTOMLEFT"); f.edges[2]:SetPoint("BOTTOMRIGHT"); f.edges[2]:SetHeight(1)
    f.edges[3]:SetPoint("TOPLEFT"); f.edges[3]:SetPoint("BOTTOMLEFT"); f.edges[3]:SetWidth(1)
    f.edges[4]:SetPoint("TOPRIGHT"); f.edges[4]:SetPoint("BOTTOMRIGHT"); f.edges[4]:SetWidth(1)
    f.bar = f:CreateTexture(nil, "ARTWORK")
    f.bar:SetTexture(WHITE)
    f.bar:SetPoint("TOPLEFT", 1, -1); f.bar:SetPoint("TOPRIGHT", -1, -1)
    f.bar:SetHeight(20)
    f.title = f:CreateFontString(nil, "OVERLAY", "UDLFontNormalSmall")
    f.title:SetPoint("TOPLEFT", 8, -4)
    f.title:SetPoint("TOPRIGHT", -66, -4)
    f.title:SetJustifyH("LEFT")
    if f.title.SetWordWrap then f.title:SetWordWrap(false) end
    if f.title.SetMaxLines then f.title:SetMaxLines(1) end
    f.title:SetText(def.title)
    local function small(label, x, tip, fn)
        local b = CreateFrame("Button", nil, f)
        b:SetSize(20, 20)
        b:SetPoint("TOPRIGHT", f, "TOPRIGHT", x, 0)
        b.text = b:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
        b.text:SetPoint("CENTER")
        b.text:SetText(label)
        b.tip = tip
        b:SetScript("OnClick", function(self) G.trackerUsed(def.key); fn(self) end)
        if b.RegisterForDrag then b:RegisterForDrag("LeftButton") end
        b:SetScript("OnDragStart", function() f:GetScript("OnDragStart")(f) end)
        b:SetScript("OnDragStop", function() f:GetScript("OnDragStop")(f) end)
        b:SetScript("OnEnter", function(self)
            if GameTooltip then GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(self.tip, ns.goldText()); GameTooltip:Show() end
        end)
        b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
        return b
    end
    f.closeButton = small("x", -2, def.key == "proof" and "Close this proof notice" or "Hide this tracker (Settings, Trackers brings it back)", function()
        if def.key == "proof" then
            if G.proof and G.proof.mode == "stamp" then return end
            if G.dismissProof then G.dismissProof() end
            return
        end
        G.setTracker(def.key, false)
    end)
    f.minButton = small("-", -22, "Minimize to its buttons, or open it again", function()
        local s = G.trackerUi().trackers[def.key]
        -- Keep the buttons where they are: the tracker folds toward its top-right corner and opens out from it.
        local r, t = f:GetRight(), f:GetTop()
        if type(r) == "number" and type(t) == "number" then s.point = {"TOPRIGHT", "BOTTOMLEFT", r, t} end
        s.minimized = not s.minimized
        G.drawTracker(def.key)
    end)
    f.optButton = small("o", -42, "This tracker's look: opacity, size, text, width and more. Select o again to close it", function(self)
        -- o opens this tracker's look, and closes it again when it is already open.
        local m = G.trackerMenu
        if m and m:IsShown() and m.key == def.key then m:Hide() else G.showTrackerOptions(def.key, self) end
    end)
    -- Most Wanted: switch between the top 3, 5 and 10 from the tracker too.
    if def.key == "wanted" or def.key == "pvp" then
        f.topButton = small("#", -62, "Show the top 3, 5 or 10", function()
            local n = G.wantedCount()
            G.setWantedCount(n == 3 and 5 or n == 5 and 10 or 3)
            G.drawTracker("wanted")
        end)
    end
    -- A tracker with an action (the sacrifice to Myrkul) has one button under its lines.
    if def.action then
        f.actionButton = CreateFrame("Button", "UDLBlackLedgerTrackerAction_" .. def.key, f, "UIPanelButtonTemplate")
        f.actionButton:SetHeight(22)
        f.actionButton:SetScript("OnClick", function(self)
            if self.off then return end
            G.trackerUsed(def.key)
            local live = f.liveDef or def
            local akey = self.udlActionKey
            local actionPart = (type(akey) == "string" and live.merged and akey:match("^([^:]+):")) or (live.merged and live.actorKey) or def.key
            local function forceRedraw()
                G.drawTracker(def.key)
            end
            allowTrackerRepeat(self, actionPart)
            G.runListAction(self, function()
                if live.resolveAction then return live.resolveAction(akey, G.state()) end
                local cur, curKey = live.action and live.action(G.state())
                local curStated = live.button and live.button(G.state())
                if curStated then
                    cur = curStated.label
                    if curStated.key ~= nil then curKey = curStated.key end
                end
                if not cur then return nil end
                if curStated and not curStated.enabled then return nil end
                if akey ~= nil and curKey ~= nil and akey ~= curKey then return nil end
                return curKey or cur
            end, function()
                local ok, res = pcall(live.onAction, akey)
                if not ok or res == false then return false end
            end, forceRedraw)
        end)
        f.actionButton:Hide()
        if G.skin then pcall(G.skin, f.actionButton) end
    end
    f.lines, f.cards = {}, {}
    if def.key == "nearby" or def.key == "wanted" or def.key == "fights" or def.key == "pvp" then
        G.listWindow(f, "UDLBlackLedger" .. def.key:gsub("^%l", string.upper) .. "Scroll")
        f.listBody.lines, f.listBody.cards = f.lines, f.cards
        if f.listArea and f.listArea.GetVerticalScroll and f.listArea:GetVerticalScroll() == nil then
            local pos = 0
            local origSet = f.listArea.SetVerticalScroll
            f.listArea.SetVerticalScroll = function(self, v) pos = tonumber(v) or 0; if origSet then return origSet(self, pos) end end
            f.listArea.GetVerticalScroll = function() return pos end
        end
    end
    -- A tracker whose lines name quests (My Path) has a small button on each line (Capture Proof).
    if def.lineAction then
        f.lineButtons = {}
        if f.listBody then f.listBody.lineButtons = f.lineButtons end
        for i = 1, LINES do lineButton(f, def, i) end
    end
    for i = 1, LINES do lineText(f.listBody or f, i) end
    f:SetScript("OnDragStart", function(self)
        local ui = G.trackerUi()
        if G.layoutOn or not G.trackerOpt(ui, ui.trackers[def.key], "locked") then self.dragging = true; self:StartMoving(); G.beginDrag(self, def.title) end
    end)
    f:SetScript("OnDragStop", function(self)
        if not self.dragging then return end
        G.endDrag(self); self:StopMovingOrSizing()
        self.dragging = false
        local point, _, rel, x, y = self:GetPoint(1)
        G.trackerUi().trackers[def.key].point = {point or "CENTER", rel or "CENTER", x or 0, y or 0}
        self.placedAt = ""
        G.trackerUsed(def.key)
    end)
    -- 0.228.0: a line too long for the tracker can be read in full by pointing at the tracker.
    f:SetScript("OnEnter", function(self)
        local cut = G.trackerTipLines(self)
        local titleCut = self.title and self.title:IsShown() and trackerLineCut(self.title) or false
        if (#cut == 0 and not titleCut) or not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(tostring(self.title and self.title:GetText() or "Tracker"), ns.goldText())
        if titleCut then GameTooltip:AddLine(tostring(self.title:GetText()), .90, .86, .79, true) end
        for _, line in ipairs(cut) do GameTooltip:AddLine(line, .90, .86, .79, true) end
        GameTooltip:Show()
        self.cutTip = true
    end)
    f:SetScript("OnLeave", function(self) if self.cutTip then self.cutTip = nil; if GameTooltip then GameTooltip:Hide() end end end)
    -- Clicking the title opens the screen it follows.
    f:SetScript("OnMouseUp", function(self, button)
        G.trackerUsed(def.key)
        if button == "RightButton" and (f.liveDef or def).view and G.openView then G.openView((f.liveDef or def).view) end
    end)
    f:Hide()
    return f
end

G.trackerFrames = {}
-- 0.170.0: what counts as using a tracker (Features.lua, ns.noteTracker). The proof stamp and Waiting for you carry
-- duties, and a tracker that shows only when it has something to say is never in the way: none of these are offered.
G.FOLD_NEVER = {proof = true, waiting = true}
function G.trackerUsed(key)
    if G.practice then return end
    local ui = G.trackerUi()
    if ui then ns.trackerUsed(ui, key, time()) end
end
function G.trackerUseTick()
    local ui = G.trackerUi()
    if not ui or G.practice or not G.featureOn("foldaway") then return end
    local now = time()
    for _, def in ipairs(G.TRACKERS) do
        local key, s = def.key, ui.trackers[def.key]
        if not s.shown then
            if ui.trackerUse then ui.trackerUse[key] = nil end
        else
            if ui.foldedTrackers then ui.foldedTrackers[key] = nil end
            local f = G.trackerFrames[key]
            if f and f:IsShown() and f.allRows and not (def.only or G.FOLD_NEVER[key] or s.minimized or G.layoutOn or ns.trackerHost(ui, key)) then
                local said = {}
                for i, row in ipairs(f.allRows) do said[i] = tostring(row[1]) end
                ns.noteTracker(ui, key, table.concat(said, "|"), now)
            end
        end
    end
end
function G.foldTrackersNow()
    local ui, shown = G.trackerUi(), {}
    if not ui or G.practice or ui.trackersOff == true then return shown end
    for _, def in ipairs(G.TRACKERS) do
        local key = def.key
        if ui.trackers[key].shown and not (def.only or G.FOLD_NEVER[key] or ui.trackers[key].minimized or G.trackerFeatureOff(key) or ns.trackerHost(ui, key)) then shown[#shown+1] = key end
    end
    return ns.foldTrackers(ui, shown, time())
end
-- 0.119.0: Dungeon bosses shows inside Current run while Merged parts is on. In a listed dungeon the run's own
-- first line stays on top, then the boss list and the Sacrifice button.
function G.mergedRunDef()
    local run, dungeon = G.TRACKER_BY.run, G.TRACKER_BY.dungeon
    if not ns.dungeonProgress(G.state()) then return run end
    G.runMerged = G.runMerged or {key = "run", title = run.title, view = run.view,
        action = function(db) return dungeon.action(db) or run.action(db) end,
        -- The sacrifice first. While it cannot be used yet, Ask a warlock takes its place.
        button = function(db)
            local b = dungeon.button(db)
            local ask = run.action(db)
            if ask and (b and not b.enabled or not b and not dungeon.action(db)) then
                return {label = ask, enabled = true, summon = true, key = "run:summon"}
            end
            if b then
                local copy = {}
                for k, v in pairs(b) do copy[k] = v end
                copy.key = "dungeon:" .. tostring(b.label or "") .. ":" .. tostring(b.enabled and "1" or "0")
                return copy
            end
        end,
        resolveAction = function(akey, db)
            local b = G.runMerged.button(db)
            if type(akey) == "string" and akey:find("^run:summon") then
                return (b and b.summon) and akey or nil
            elseif type(akey) == "string" and akey:find("^dungeon:") then
                if b then return (not b.summon and b.enabled and b.key == akey) and akey or nil end
                return dungeon.action(db) and akey or nil
            end
            if b then return b.enabled and (b.key or b.label) or nil end
            return dungeon.action(db) or run.action(db)
        end,
        onAction = function(akey)
            local d = G.state()
            local b = G.runMerged.button(d)
            if type(akey) == "string" and akey:find("^run:summon") then
                if b and b.summon then return run.onAction() end
                return false
            elseif type(akey) == "string" and akey:find("^dungeon:") then
                if (b and not b.summon and b.enabled) or (not b and dungeon.action(d)) then return dungeon.onAction() end
                return false
            end
            if b and b.summon then return run.onAction() end
            return dungeon.onAction()
        end,
        lineAction = run.lineAction, lineWide = run.lineWide, lineTip = run.lineTip, onLine = run.onLine,
        lines = function(db, now)
            local out = {}
            local ok, mine = pcall(run.lines, db, now)
            if ok and mine and mine[1] and ns.runs(db).active then out[1] = mine[1] end
            -- The fourth dungeon line carries the final boss instruction.
            G.groupRows(out, LINES - 4)
            if #out < LINES - 4 then pcall(G.runExtra, out, LINES - 4) end
            local ok2, theirs = pcall(dungeon.lines, db, now)
            local cut = 0
            for _, row in ipairs(ok2 and theirs or {}) do
                if #out < LINES then
                    out[#out+1] = row
                else
                    local rtext = tostring(row[1] or "")
                    local more = tonumber(rtext:match("^%.%.%. and (%d+) more$"))
                    if more then cut = cut + more
                    elseif rtext:find("^%[    %] ") then cut = cut + 1 end
                end
            end
            if cut > 0 and out[LINES] then
                local lastText = tostring(out[LINES][1] or "")
                local oldMore = tonumber(lastText:match("^%.%.%. and (%d+) more$"))
                if oldMore then out[LINES] = {("... and %d more"):format(oldMore + cut)}
                elseif lastText:find("^%[    %] ") then out[LINES] = {("... and %d more"):format(cut + 1)} end
            end
            return out
        end}
    return G.runMerged
end

-- 0.162.0: the PvP tab's merged trackers. A kept tracker draws its own lines and those of the trackers merged into
-- it, each while it has something to say. A row remembers its part (row.part), so its button does what it did and
-- the member can hide one part. Alone, a part lends the tracker its title.
G.PART_FIRST = {intelalert = true, ferry = true}   -- what asks for you now stands on top
G.PART_HEADS = {wanted = function() return "Most Wanted, top " .. G.wantedCount() end, lastword = function() return "The last word" end}
G.INSTANCE_OK = {run = true, dungeon = true, hunt = true, marking = true, leaders = true, proof = true, intelalert = true, bountykill = true, souls = true, mapmembers = true, phylactery = true, warband = true}
-- 0.256.0 (owner, Decide 243): how many trackers stay in a dungeon, raid or battleground, counted from the list above
-- and from what is added to it later, so the Settings line never names a number by hand.
function G.instanceStays()
    local n = 0
    for key in pairs(G.INSTANCE_OK) do if G.TRACKER_BY[key] then n = n + 1 end end
    return n
end
function G.trackerPartHidden(ui, host, part)
    local s = ui.trackers[host]
    return s ~= nil and type(s.hide) == "table" and s.hide["part:" .. part] ~= nil
end
-- The parts with something to say now, in order. inInstance: hide what the member hides there.
function G.liveParts(ui, host, db, inInstance)
    local out, order = {}, {host}
    for _, part in ipairs(ns.TRACKER_MERGE_ORDER) do
        if ns.TRACKER_MERGES[part] == host then
            if G.PART_FIRST[part] then table.insert(order, 1, part) else order[#order+1] = part end
        end
    end
    for _, k in ipairs(order) do
        local def = G.TRACKER_BY[k]
        if def and not G.trackerFeatureOff(k) and not (inInstance and not G.INSTANCE_OK[k])
            and not (k ~= host and G.trackerPartHidden(ui, host, k)) then
            local ok, live = true, true
            if def.only then ok, live = pcall(def.only, db) end
            if ok and live then out[#out+1] = k end
        end
    end
    return out
end
-- The tracker as one definition: its parts' lines, and the first button one of them offers.
function G.mergedDef(host, parts, most)
    G.mergedDefs = G.mergedDefs or {}
    local base, d = G.TRACKER_BY[host], G.mergedDefs[host]
    if not d then
        d = {key = host, names = base.names, first = base.first, lineAction = base.lineAction, lineWide = base.lineWide, lineTip = base.lineTip, onLine = base.onLine, merged = true}
        local acts = base.action ~= nil
        for part, h in pairs(ns.TRACKER_MERGES) do if h == host and G.TRACKER_BY[part].action then acts = true end end
        if acts then
            d.action = function(db)
                d.actor, d.actorKey = nil, nil
                for _, k in ipairs(d.parts) do
                    local p = G.TRACKER_BY[k]
                    local ok, label, subKey = pcall(p.action or function() end, db)
                    if ok and label then
                        d.actor, d.actorKey = p, k
                        return label, k .. ":" .. tostring(subKey or label)
                    end
                end
            end
            d.resolveAction = function(akey, db)
                local partKey, subKey
                if type(akey) == "string" then partKey, subKey = akey:match("^([^:]+):(.*)$") end
                partKey = partKey or d.actorKey
                local p = partKey and G.TRACKER_BY[partKey]
                if not p then return nil end
                local inParts = false
                for _, k in ipairs(d.parts or {}) do if k == partKey then inParts = true; break end end
                if not inParts then return nil end
                if p.only then
                    local okOnly, liveOnly = pcall(p.only, db)
                    if not okOnly or not liveOnly then return nil end
                end
                if p.resolveAction then
                    return p.resolveAction(subKey, db) and (akey or partKey) or nil
                end
                local ok, curLabel, curSub = pcall(p.action or function() end, db)
                if not ok or not curLabel then return nil end
                if subKey and tostring(curSub or curLabel) ~= subKey then return nil end
                return akey or partKey
            end
            d.onAction = function(akey)
                local partKey, subKey
                if type(akey) == "string" then partKey, subKey = akey:match("^([^:]+):(.*)$") end
                partKey = partKey or d.actorKey
                local p = partKey and G.TRACKER_BY[partKey]
                if not p or not d.resolveAction(akey or (partKey .. ":" .. tostring(subKey or "")), G.state()) then return false end
                return p.onAction(subKey)
            end
        end
        d.lines = function(db, now)
            local out = {}
            for _, k in ipairs(d.parts) do
                local p, n = G.TRACKER_BY[k], 0
                local ok, rows = pcall(p.lines, db, now)
                rows = ok and rows or {}
                -- Nobody wanted: the part says nothing inside another tracker.
                if k == "wanted" and not (rows[1] and rows[1].card) then rows = {} end
                if #rows > 0 and #d.parts > 1 and G.PART_HEADS[k] then out[#out+1] = {G.PART_HEADS[k](), "gold", part = k, asCard = false} end
                for i, row in ipairs(rows) do
                    if row.under then
                        if n < d.most then out[#out+1] = row; row.part = k end
                    elseif n < d.most then
                        n = n + 1
                        row.part = k
                        row.asCard = p.names and not (p.first and i == 1 and row[3] == nil) or false
                        out[#out+1] = row
                    end
                end
            end
            return out
        end
        G.mergedDefs[host] = d
    end
    d.parts, d.most = parts, most or LINES
    local alone = #parts == 1 and G.TRACKER_BY[parts[1]] or base
    d.title, d.view = alone.title, alone.view
    return d
end
-- Shown, for a tracker that stands alone and for one inside another.
function G.trackerShown(key)
    local ui = G.trackerUi()
    local host = ns.trackerHost(ui, key)
    if host then return ui.trackers[host].shown and not G.trackerPartHidden(ui, host, key) and true or false end
    return ui.trackers[key] ~= nil and ui.trackers[key].shown and true or false
end
function G.setTrackerPart(host, part, shown)
    local s = G.trackerUi().trackers[host]
    s.hide = type(s.hide) == "table" and s.hide or {}
    s.hide["part:" .. part] = not shown and G.TRACKER_BY[part].title or nil
    if next(s.hide) == nil then s.hide = nil end
    if shown then s.shown = true end
    G.drawTracker(host)
end

-- 0.253.0: a tracker nobody moved takes the first free place at the right, then in the next column to the left.
-- Every place counts from the top right of the screen. It moves again only when another tracker reaches it.
local function trackerFree(ui, f, key, scale)
    local W, H = tonumber((UIParent:GetWidth())) or 0, tonumber((UIParent:GetHeight())) or 0
    if W <= 0 then W = 1024 end
    if H <= 0 then H = 768 end
    local w, h, mine = (tonumber((f:GetWidth())) or 230) * scale, (tonumber((f:GetHeight())) or 60) * scale, ui.trackers[key].slot
    local fresh, others = not f:IsShown(), {}
    for k, x in pairs(G.trackerFrames) do
        local s = ui.trackers[k]
        if k ~= key and x:IsShown() and not x.dragging and s then
            local z = tonumber(G.trackerOpt(ui, s, "scale")) or 1
            local ow, oh = (tonumber((x:GetWidth())) or 230) * z, (tonumber((x:GetHeight())) or 60) * z
            if type(s.point) == "table" then
                local r, t = x:GetRight(), x:GetTop()
                if type(r) == "number" and type(t) == "number" then
                    others[#others+1] = {r * z - W, t * z - H, ow, oh}
                elseif s.point[1] == "TOPRIGHT" and s.point[2] == "TOPRIGHT" and type(s.point[3]) == "number" and type(s.point[4]) == "number" then
                    others[#others+1] = {s.point[3] * z, s.point[4] * z, ow, oh}
                end
            elseif x.freeAt and (fresh or s.slot < mine or not G.trackerPass) then
                others[#others+1] = {x.freeAt[1], x.freeAt[2], ow, oh}
            end
        end
    end
    local function clear(x, y, room)
        if x - w < -W or y - h < -H then return false end
        for _, o in ipairs(others) do
            if x > o[1] - o[3] - 8 and x - w < o[1] + 8 and y > o[2] - math.max(o[4], room) - 8 and y - math.max(h, room) < o[2] + 8 then return false end
        end
        return true
    end
    local at = f.freeAt
    if at and not (fresh and at.layout) and clear(at[1], at[2], 0) then return at end
    -- Room to grow first. On a full screen as close as they fit, and last beside the map as well.
    for pass, room in ipairs({G.layoutOn and 0 or 102, 0, 0}) do
        local ys = {-200, pass == 3 and -20 or nil}
        for _, o in ipairs(others) do ys[#ys+1] = o[2] - math.max(o[4], room) - 8 end
        table.sort(ys, function(a, b) return a > b end)
        for x = -40, w - W, -(w + 20) do
            for _, y in ipairs(ys) do
                if y <= (pass == 3 and x < -250 and -20 or -200) and clear(x, y, room) then return {x, y, layout = G.layoutOn} end
            end
        end
    end
    -- Screen full: cascade overflow trackers across columns inside screen bounds so every title bar stays reachable.
    local minX, minY = math.min(-8, w - W), math.min(-20, h - H)
    local stepY = math.max(26, math.floor(20 * scale))
    local function titleHits(cx, cy)
        local n = 0
        for _, o in ipairs(others) do
            if math.abs(o[1] - cx) < 16 and math.abs(o[2] - cy) < 24 then n = n + 1 end
        end
        return n
    end
    local function uniqueX(cx, cy)
        local step, tries = -1, 0
        while tries < 32 do
            local clash = false
            for _, o in ipairs(others) do
                if math.abs(o[1] - cx) < 0.5 and not (cy - h >= o[2] + 8 or o[2] - o[4] >= cy + 8) then
                    clash = true
                    break
                end
            end
            if not clash then return cx end
            cx = cx + step
            if cx < minX then step = 1; cx = math.min(-8, minX + tries + 1) end
            tries = tries + 1
        end
        return cx
    end
    if at and not (fresh and at.layout) and at[1] <= 0 and at[1] >= minX and at[2] <= -20 and at[2] >= minY and titleHits(at[1], at[2]) == 0 then
        return at
    end
    local cols = {}
    for x = -40, minX, -(w + 20) do cols[#cols + 1] = x end
    if #cols == 0 then cols[1] = math.max(minX, -40) end
    local cands, best, bestHits, maxRows = {}, nil, 999, 0
    for ci, colX in ipairs(cols) do
        local yTop = math.max(minY, colX >= -250 and -200 or -20)
        local rows = math.floor((yTop - minY) / stepY) + 1
        if rows > maxRows then maxRows = rows end
        cands[ci] = {colX = colX, yTop = yTop, rows = rows}
    end
    for r = 0, maxRows - 1 do
        for _, col in ipairs(cands) do
            if r < col.rows then
                local shift = (r % 4) * 16
                local cx = (col.colX - shift >= minX) and (col.colX - shift) or math.min(-8, col.colX + shift)
                cx = math.max(minX, math.min(-8, cx))
                local cy = math.max(minY, col.yTop - r * stepY)
                cx = uniqueX(cx, cy)
                local hits = titleHits(cx, cy)
                if hits == 0 then return {cx, cy, layout = G.layoutOn} end
                if hits < bestHits then bestHits = hits; best = {cx, cy, layout = G.layoutOn} end
            end
        end
    end
    return best or {uniqueX(minX, minY), minY, layout = G.layoutOn}
end
-- A title stays on its one line beside the buttons: its letters get smaller until it fits.
local function fitTitle(f, font, size, room)
    local wide = f.title.GetUnboundedStringWidth and tonumber((f.title:GetUnboundedStringWidth())) or 0
    while wide > room and size > 6 do
        size = size - 1
        f.title:SetFont(font, size, "")
        wide = tonumber((f.title:GetUnboundedStringWidth())) or 0
    end
    return size
end
local function sameRow(a, b)
    if a == b then return true end
    if type(a) ~= "table" or type(b) ~= "table" then return false end
    for k, v in pairs(a) do
        if k == "card" then
            if not G.sameFields(v, b.card) then return false end
        elseif b[k] ~= v then return false end
    end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
end

local function placeTracker(ui, f, s, key, scale)
    local p = s.point
    if type(p) == "table" then f.freeAt = nil elseif not f.dragging then f.freeAt = trackerFree(ui, f, key, scale) end
    local spot = type(p) == "table" and table.concat({tostring(p[1]), tostring(p[2]), tostring(p[3]), tostring(p[4])}, "|") or f.freeAt and ("free|%s|%s|%s"):format(f.freeAt[1], f.freeAt[2], scale)
    if not f.dragging and f.placedAt ~= spot then
        f:ClearAllPoints()
        if type(p) == "table" then
            f:SetPoint(p[1], UIParent, p[2], p[3], p[4])
        else
            f:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", f.freeAt[1] / scale, f.freeAt[2] / scale)
        end
        f.placedAt = spot
    end
end

function G.drawTracker(key)
    if G.practice and G.practice.acting then return end   -- 0.168.0: a practice guildmate, not you
    local ui = G.trackerUi()
    if not ui then return end
    local def, s = G.TRACKER_BY[key], ui.trackers[key]
    local f = G.trackerFrames[key]
    if ns.trackerHost(ui, key) then
        if f then f:Hide() end
        -- One pass over every tracker draws the host in its own turn.
        if not G.trackerPass then G.drawTracker(ns.trackerHost(ui, key)) end
        return
    end
    -- 0.252.0: a tracker that is off and was never drawn has nothing to work out, unless its choices or layout mode are open.
    local combat = G.inCombat or (InCombatLockdown and InCombatLockdown() == true) or false
    local shown = s.shown or key == "nearby" and ui.nearNotice == "list" and not ui.intelOff and G.intelList and #G.intelList > 0
        and not combat and not G.hushed()
    if not shown and not f and key ~= "proof" and not G.layoutOn and not (G.trackerMenu and G.trackerMenu.key == key) then return end
    if key == "run" and ns.trackerHost(ui, "dungeon") then def = G.mergedRunDef() end
    local quiet = s.quiet and ns.levelsOn(ui)
    local db = G.state()
    local away = (quiet or G.trackerOpt(ui, s, "hideInstance")) and IsInInstance and select(1, IsInInstance()) and true or false
    -- While its choices are open a tracker shows, so each change is seen as it is made.
    local preview = G.trackerMenu and G.trackerMenu.key == key and G.trackerMenu:IsShown() and not G.proofHiding
    local parts
    if G.MERGE_HOSTS[key] and ns.partsMerged(ui) then
        -- A hidden tracker whose choices are open draws its parts too, so its lines can be chosen.
        parts = (shown or preview) and G.liveParts(ui, key, db, away) or {}
        def = G.mergedDef(key, parts, G.trackerOpt(ui, s, "lines"))
    end
    if f then f.liveDef = def end
    local hide = not shown or (combat and (quiet or G.trackerOpt(ui, s, "hideCombat"))) or (ui.trackersOff == true)
        or (parts and #parts == 0)
        or (not parts and (away and not G.INSTANCE_OK[key] or def.only and not def.only(db)))
        or (G.proofHiding and key ~= "proof")
        or (not parts and G.trackerFeatureOff(key))
    -- The proof stamp shows whenever a proof is taken, whatever the tracker settings: it is part of the proof.
    if key == "proof" then hide = not def.only(db) end
    -- Layout mode shows every tracker at once, open, with sample lines where it has nothing to say.
    local sample = false
    if (G.layoutOn and not G.proofHiding) or (preview and key ~= "proof") then sample, hide = hide, false end
    local mini = s.minimized and not (G.layoutOn or preview or (key == "proof" and G.proof and G.proof.mode == "stamp"))
    if hide or G.guildGone then
        if not shown and not G.proofHiding and not combat and not ui.trackersOff and not G.guildGone and f then
            f.freeAt = nil
            f.placedAt = ""
        end
        if f then f:Hide() end
        return
    end
    local function o(name) return G.trackerOpt(ui, s, name) end
    local look = ns.featureOn(ui, "trackerlook")
    local tint = look and ns.pickOf(ns.ALERT_COLORS, o("tint"))
    tint = tint and tint.rgb
    if not f then f = makeTracker(def); G.trackerFrames[key] = f end
    f.liveDef = def
    local t = G.theme()
    local rows = {}
    if not mini then
        local ok, got = pcall(def.lines, db, time())
        rows = ok and got or {{"Not available right now."}}
    end
    local own = not mini and ns.iconChoice(ui, "tracker", key)

    -- Compare the rendered values, never just the record identity. Actions
    -- and previews may depend on state outside the rows.
    local old, stamp = f.paintStamp
    f.paintStamp = nil
    if G.driver and not (def.action or def.button or preview or G.layoutOn or f.dragging or key == "warband") then
        stamp = {theme=t, look=G.lookNow(), cards=G.trackerCards(key), title=def.title, mini=mini,
            font=ui.fonts, stream=ns.stream and ns.stream.on, scale=o("scale"), alpha=o("alpha"),
            width=o("width"), text=o("text"), lines=o("lines"), tint=tint, locked=o("locked"),
            compact=ui.compact, icon=own and own.icon or false, iconTex=own and own.tex or false,
            iconSlot=own and own.slot or false, styled=look, palette=ns.paletteNow,
            rootW=UIParent:GetWidth(), rootH=UIParent:GetHeight()}
        for k, v in pairs(s) do
            if type(v) == "table" then
                for sub, value in pairs(v) do stamp[k .. ":" .. sub] = value end
            else stamp[k] = v end
        end
        if G.trackerPass and f:IsShown() and G.sameFields(old, stamp) and f.allRows and #rows == #f.allRows then
            local same = true
            for i, row in ipairs(rows) do if not sameRow(row, f.allRows[i]) then same = false break end end
            if same then
                -- A window fade can restore button alpha even when the rows are unchanged.
                if f.mLook then f.mLook() end
                if type(s.point) ~= "table" and not f.dragging then placeTracker(ui, f, s, key, tonumber(o("scale")) or 1) end
                f.paintStamp = old
                return
            end
            -- Simple countdowns can reuse their line if the height still fits.
            -- Filtered lists, cards and wrapped text take the full path.
            if not (mini or parts or stamp.cards or s.hide and (type(s.hide) ~= "table" or next(s.hide)) or ns.paletteNow or stamp.stream)
                and #rows <= (tonumber(o("lines")) or MOST) and #rows <= MOST then
                local changed
                for i, row in ipairs(rows) do
                    local prev, fs = f.allRows[i], f.lines[i]
                    if not sameRow(row, prev) then
                        if changed or not fs or not fs:IsShown() or row[3] or prev[3] or row[2] ~= prev[2]
                            or type(row[1]) ~= "string" or type(prev[1]) ~= "string"
                            or not row[1]:find("%d") or row[1]:gsub("%d", "") ~= prev[1]:gsub("%d", "")
                            or fs:GetText() ~= prev[1] then changed = nil break end
                        changed = i
                    end
                end
                if changed then
                    local fs = f.lines[changed]
                    local height = fs:GetStringHeight()
                    fs:SetText(rows[changed][1])
                    if height == fs:GetStringHeight() then
                        f.paintStamp, f.allRows = old, rows
                        if f.mLook then f.mLook() end
                        if type(s.point) ~= "table" and not f.dragging then placeTracker(ui, f, s, key, tonumber(o("scale")) or 1) end
                        return
                    end
                end
            end
        end
    end
    f.allRows = rows
    f:SetScale(o("scale"))
    local head, text = G.fontFiles()
    if head then f.title:SetFont(head, o("text"), "")
    else
        f.title:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", o("text"), "")
    end
    if tint then f.title:SetTextColor(tint[1], tint[2], tint[3])
    else local tc = t.accentText or t.accent; f.title:SetTextColor(math.min(1, tc[1] * 1.15), math.min(1, tc[2] * 1.15), math.min(1, tc[3] * 1.15)) end
    f.minButton.text:SetText(mini and "+" or "-")
    if key == "wanted" then f.title:SetText("Most Wanted - top " .. G.wantedCount())
    elseif f.titleText ~= def.title then f.titleText = def.title; f.title:SetText(def.title) end
    -- 0.134.0: an icon beside the title, when the member chose one.
    if own and not f.icon then
        f.icon = f:CreateTexture(nil, "OVERLAY")
        f.icon:SetPoint("TOPLEFT", 5, -3)
    end
    if f.icon then
        f.icon:SetShown(own and true or false)
        if own then f.icon:SetSize(16, 16); G.paintIcon(f.icon, own) end
        f.title:SetPoint("TOPLEFT", own and 25 or 8, -4)
    end
    local width = o("width")
    local lineHeight = o("text") + 4
    if G.layoutOn and (sample or #rows == 0) then rows = ns.layoutSample(def)
    elseif preview and #rows == 0 then rows = {{def.title .. " shows here", "gold"}, {"It opens by itself when it has something to say"}} end
    local carded = not mini and key ~= "proof" and G.trackerCards(key)
    if carded then
        local kept = {}
        for _, row in ipairs(rows) do if not row.under then kept[#kept+1] = row end end
        rows = kept
    end
    -- Most Wanted has a button for its top 3, 5 or 10, alone or inside World PvP.
    local top = key == "wanted"
    for _, row in ipairs(key == "pvp" and parts and rows or {}) do if row.part == "wanted" then top = true end end
    if f.topButton then f.topButton:SetShown(top) end
    local names = 0
    for _, row in ipairs(carded and rows or {}) do
        if row.card or ((def.names or key == "waiting") and row[3] ~= nil) then names = names + 1 end
    end
    if carded and key == "warband" then names = G.warbandCount(G.jobBand()) end
    countPill(f, (G.layoutOn or key == "wanted" or key == "pvp") and 0 or names, top and -86 or -66)
    if not mini then
        -- No taller than its bar. On a narrow tracker the title goes before the count.
        local font, size, left = head or STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", math.min(16, o("text")), own and 25 or 8
        f.title:SetFont(font, size, "")
        local room = math.max(1, width - left + (f.titleInset or -66))
        if fitTitle(f, font, size, room) < 9 and f.count and f.count:IsShown() then
            countPill(f, 0, top and -86 or -66)
            f.title:SetFont(font, size, "")
            room = math.max(1, width - left + f.titleInset)
            fitTitle(f, font, size, room)
        end
        f.title.udlRoom = room
    end
    if look and not G.layoutOn then rows = ns.trackerRows(def, rows, s.hide, parts and MOST or o("lines")) end
    local n, tall = 0, (carded and #rows > 0) and 3 or 0
    local holder, rowWidth, topEdge = f.listBody or f, f.listBody and width - 26 or width, f.listBody and 0 or 24
    local cardLook = carded and {width = rowWidth, text = o("text"), alpha = math.min(1, o("alpha") + .1), head = head, body = text}
    for i = 1, math.max(#f.lines, math.min(#rows, MOST)) do
        local fs, row = f.lines[i] or lineText(holder, i), rows[i]
        if row and f.lineButtons and not f.lineButtons[i] then lineButton(f, G.TRACKER_BY[key], i) end
        if row then
            n = n + 1
            if text then fs:SetFont(text, o("text"), "")
            else
                fs:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", o("text"), "")
            end
            local lb = f.lineButtons and f.lineButtons[i]
            local pathMark = (key == "path" and not mini and not G.layoutOn and G.pathMark and row[3] and ns.catalog and ns.catalog[row[3]]) and true or false
            local listed = row.asCard
            if listed == nil then listed = def.names and not (def.first and i == 1 and row[3] == nil) end
            local onCard = carded and (row.card or listed)
            local xOff = (pathMark and not onCard) and 28 or 8
            local btnSpace = (lb and row[3]) and ((def.lineWide or 44) + 4) or 0
            local lineW = math.max(60, rowWidth - 16 - btnSpace - ((pathMark and not onCard) and 20 or 0))
            if not (pathMark and not onCard) then lineW = rowWidth - 16 - btnSpace end
            fs:ClearAllPoints()
            fs:SetPoint("TOPLEFT", holder, "TOPLEFT", xOff, -topEdge - tall)
            fs:SetWidth(lineW)
            if lb then
                lb.questId, lb.part, lb.tip, lb.line, lb.udlResolveKey = row[3], row.part, row.tip, row[1], row.bindKey
                lb:SetShown(row[3] ~= nil)
                if row[3] then
                    local words = row[4] or (row.part and G.TRACKER_BY[row.part].lineAction) or def.lineAction
                    if words then lb:SetText(words) end
                    local partKey = row.part or def.key
                    local bindKey = row.bindKey or (partKey .. ":" .. tostring(row[3]) .. ":" .. tostring(words or ""))
                    G.bindListAction(lb, def.key .. ":line:" .. i, bindKey)
                    lb:ClearAllPoints()
                    lb:SetPoint("TOPRIGHT", holder, "TOPRIGHT", -6, -topEdge - tall + (f.listBody and 0 or 1))
                    lb:SetHeight(math.max(12, lineHeight - 2))
                else
                    lb.udlListKey, lb.udlItemKey, lb.udlItemGen = nil, nil, nil
                end
            end
            -- With a color blind palette, a danger line says so with a mark as well.
            local words = ns.paletteNow and row[2] == "red" and ("! " .. row[1]) or row[1]
            if pathMark and not onCard then
                local _, _, markWords = G.pathMark(row[3])
                words = tostring(ns.catalog[row[3]].name):gsub("|", "||") .. (markWords and (", " .. markWords) or "")
            end
            fs:SetText(ns.streamText and ns.streamText(words) or words)
            if row[2] == "gold" then fs:SetTextColor(.847, .773, .655)
            elseif row[2] == "red" then fs:SetTextColor(ns.hue("bad", 1, .45, .40))
            else fs:SetTextColor(.90, .86, .79) end
            fs:Show()
            -- A heading over a list stays text. So does a tracker that lists nothing.
            if onCard then tall = tall + cardLay(holder, i, row, -topEdge - tall, cardLook) + 3
            else cardHide(f.cards[i]); tall = tall + lineHeight + wrapped(fs, o("text")) end
        else
            fs:Hide()
            cardHide(f.cards[i])
            if f.lineButtons and f.lineButtons[i] then
                local lb = f.lineButtons[i]
                lb.questId, lb.part, lb.udlResolveKey, lb.udlListKey, lb.udlItemKey, lb.udlItemGen = nil, nil, nil, nil, nil, nil
                lb:Hide()
            end
        end
    end
    -- Minimized, the tracker is only its buttons; the title and bar fold away.
    local buttons = top and 4 or 3
    f.title:SetShown(not mini)
    f.minButton.tip = mini and ("Open " .. tostring(f.title:GetText() or def.title) .. " again") or "Minimize to its buttons, or open it again"
    local action, actionKey
    if not mini and not sample and def.action then action, actionKey = def.action(db) end
    -- A tracker may state its button in full: label, whether it can be used now, and one hint line under it.
    local stated = not mini and not sample and def.button and def.button(db) or nil
    if stated then
        action = stated.label
        if stated.key ~= nil then actionKey = stated.key end
    end
    if f.actionButton then
        f.actionButton:SetShown(action and true or false)
        if action then
            f.actionButton:SetText(ns.streamText(action))
            f.actionButton:ClearAllPoints()
            f.actionButton:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -26 - tall)
            f.actionButton:SetWidth(width - 16)
            G.bindListAction(f.actionButton, def.key .. ":action", tostring(def.key) .. ":" .. tostring(actionKey or action))
            f.actionButton.udlActionKey = actionKey
        else
            f.actionButton.udlListKey, f.actionButton.udlItemKey, f.actionButton.udlItemGen, f.actionButton.udlActionKey = nil, nil, nil, nil
        end
        local off = stated ~= nil and not stated.enabled
        f.actionButton.off = off or nil
        if f.actionButton.SetEnabled then f.actionButton:SetEnabled(not off) end
        if f.actionButton.SetAlpha then f.actionButton:SetAlpha(off and .5 or 1) end
        if stated and stated.hint then
            if not f.actionHint then
                f.actionHint = f:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
                f.actionHint:SetJustifyH("CENTER")
            end
            f.actionHint:ClearAllPoints()
            f.actionHint:SetPoint("TOPLEFT", f.actionButton, "BOTTOMLEFT", 0, -2)
            f.actionHint:SetWidth(width - 16)
            f.actionHint:SetText(ns.streamText(stated.hint))
            local U = ns.UDL
            local c = stated.state == "ready" and U.gold or U.muted
            f.actionHint:SetTextColor(c[1], c[2], c[3])
            f.actionHint:Show()
        elseif f.actionHint then f.actionHint:Hide() end
    end
    local sh = stated and stated.hint and f.actionHint and tonumber((f.actionHint:GetStringHeight())) or 0
    local hintH = stated and stated.hint and math.max(26, math.ceil(sh) + 8) or 0
    if f.listBody then
        local rawTall = tall
        tall = G.fitListWindow(f, width, 24, rawTall, 4, mini)
        local sc = math.max(0.5, tonumber(o("scale")) or 1)
        local screenH = tonumber(UIParent and UIParent:GetHeight()) or 720
        local maxTall = math.max(40, math.floor((screenH - 8) / sc) - (28 + (action and 28 or 0) + hintH))
        if tall > maxTall then
            tall = maxTall
            f.listArea:SetHeight(math.max(1, tall))
            if G.scrollBar then G.scrollBar(f.listArea, rawTall - tall) end
        end
    end
    local frameH = (not mini and n == 0 and not action and not stated and not sample) and 24 or (28 + tall + (action and 28 or 0) + hintH)
    f:SetSize(mini and (buttons * 20 + 4) or width, mini and 22 or frameH)
    if G.lookTracker then pcall(G.lookTracker, f, o("alpha")) end
    -- Place the tracker only when its saved spot changes, and never while it is being dragged:
    -- re-anchoring every refresh made a dragged tracker jump back under the cursor.
    placeTracker(ui, f, s, key, tonumber(o("scale")) or 1)
    f:Show()
    f.paintStamp = stamp
end

-- Layout mode (0.106.0) -------------------------------------------------------------------------------------------
-- One mode to place every tracker: all of them show at once, each drags even when locked, and one bar ends it.
-- Done keeps the new places. Undo puts back the places the mode started with.
function ns.layoutSample(def)
    return {{(def and def.title or "Tracker") .. " shows here", "gold"}, {"Drag to place"}}
end

local function spot(p)
    return type(p) == "table" and table.concat({tostring(p[1]), tostring(p[2]), tostring(p[3]), tostring(p[4])}, "|") or ""
end

-- The places as they are now, to put back on Undo. A tracker never moved has no place of its own.
function ns.layoutSnapshot(trackers)
    local snap = {}
    for key, s in pairs(trackers or {}) do
        local p = s.point
        snap[key] = type(p) == "table" and {p[1], p[2], p[3], p[4]} or false
    end
    return snap
end

function ns.layoutMoved(trackers, snap)
    local moved = 0
    for key, p in pairs(snap or {}) do
        if trackers[key] and spot(trackers[key].point) ~= spot(p) then moved = moved + 1 end
    end
    return moved
end

function ns.layoutRestore(trackers, snap)
    local moved = ns.layoutMoved(trackers, snap)
    for key, p in pairs(snap or {}) do
        if trackers[key] then trackers[key].point = p and {p[1], p[2], p[3], p[4]} or nil end
    end
    return moved
end

local function layoutSay(text) print("|cffbb9a6eBlack Ledger:|r " .. text); return text end
local function count(n) return n .. (n == 1 and " tracker" or " trackers") end

function G.layoutBarBuild()
    if G.layoutBar then return G.layoutBar end
    local bar = CreateFrame("Frame", "UDLBlackLedgerLayoutBar", UIParent)
    if G.stRegister then G.stRegister(bar) end
    bar:SetSize(430, 34)
    bar:SetPoint("TOP", UIParent, "TOP", 0, -80)   -- 0.228.0: above the folded window, was -110
    bar:SetFrameStrata("DIALOG")
    bar:SetClampedToScreen(true)
    bar:SetMovable(true)
    bar:EnableMouse(true)
    bar:RegisterForDrag("LeftButton")
    bar:SetScript("OnDragStart", function(self) self:StartMoving(); G.beginDrag(self, "Tracker bar") end)
    bar:SetScript("OnDragStop", function(self) G.endDrag(self); self:StopMovingOrSizing() end)
    bar.bg = bar:CreateTexture(nil, "BACKGROUND")
    bar.bg:SetTexture(WHITE)
    bar.bg:SetAllPoints(bar)
    bar.bg:SetVertexColor(.06, .05, .05, .94)
    bar.edge = bar:CreateTexture(nil, "BORDER")
    bar.edge:SetTexture(WHITE)
    bar.edge:SetHeight(2)
    bar.edge:SetPoint("TOPLEFT", 0, 0)
    bar.edge:SetPoint("TOPRIGHT", 0, 0)
    G.modernTint(bar.edge, ns.MODERN_COLORS.gold)
    bar.text = bar:CreateFontString(nil, "OVERLAY", "UDLFontNormal")
    bar.text:SetPoint("LEFT", 10, 0)
    bar.text:SetText("Layout mode: drag any tracker")
    local function button(name, text, width, x, fn)
        local b = CreateFrame("Button", "UDLBlackLedgerLayout" .. name, bar, "UIPanelButtonTemplate")
        b:SetSize(width, 22)
        b:SetPoint("RIGHT", bar, "RIGHT", x, 0)
        b:SetText(text)
        b:SetScript("OnClick", fn)
        if G.skin then pcall(G.skin, b) end
        return b
    end
    bar.done = button("Done", "Done", 70, -8, function() G.layoutDone() end)
    bar.undo = button("Undo", "Undo", 70, -82, function() G.layoutUndo() end)
    bar:Hide()
    G.layoutBar = bar
    return bar
end

function G.layoutStart()
    local ui = G.trackerUi()
    if not ui then return end
    if not ns.featureOn(ui, "layout") then return layoutSay("Layout mode is off in Settings, Feature switches.") end
    if G.inCombat or (InCombatLockdown and InCombatLockdown()) then return layoutSay("Layout mode cannot open during combat.") end
    if G.layoutOn then return layoutSay("Layout mode is on. Select Done when every tracker is in place.") end
    G.layoutBefore = ns.layoutSnapshot(ui.trackers)
    G.layoutOn = true
    -- The window covers the screen the trackers sit on, so it steps aside.
    local window = UDLBlackLedgerFrame
    G.layoutReopen = window and window:IsShown() or false
    if G.layoutReopen then window:Hide() end
    local bar = G.layoutBarBuild()
    if G.lookPanel then pcall(G.lookPanel, bar, bar.bg, {bar.edge}) end
    bar:Show()
    G.drawTrackers()
    return layoutSay("Layout mode: every tracker shows. Drag each to its place, then select Done.")
end

function G.layoutDone(quiet)
    local ui = G.trackerUi()
    if not (ui and G.layoutOn) then return end
    local moved = ns.layoutMoved(ui.trackers, G.layoutBefore)
    G.layoutOn = false
    G.layoutUndone = moved > 0 and G.layoutBefore or nil
    G.layoutBefore = nil
    if G.layoutBar then G.layoutBar:Hide() end
    G.drawTrackers()
    if G.layoutReopen and UDLBlackLedgerFrame then
        if (G.inCombat or (InCombatLockdown and InCombatLockdown())) and ui.hideInCombat then
            G.combatHidden = true
        else
            UDLBlackLedgerFrame:Show()
        end
    end
    if quiet then return end
    return layoutSay(moved == 0 and "Layout mode ended. No tracker moved." or ("Layout saved: " .. count(moved) .. " moved. /bl layout undo puts them back."))
end

-- In the mode, Undo puts back the places it started with and stays in the mode. After Done, it undoes that Done.
function G.layoutUndo()
    local ui = G.trackerUi()
    if not ui then return end
    local snap = G.layoutOn and G.layoutBefore or G.layoutUndone
    if not snap then return layoutSay("No layout to undo.") end
    local moved = ns.layoutRestore(ui.trackers, snap)
    if not G.layoutOn then G.layoutUndone = nil end
    for _, f in pairs(G.trackerFrames) do f.placedAt = "" end
    G.drawTrackers()
    return layoutSay(moved == 0 and "Every tracker is already where it started." or (count(moved) .. " put back."))
end

function G.drawTrackers()
    if G.practice and G.practice.acting then return end   -- 0.168.0: a practice guildmate, not you
    local ui = G.trackerUi()
    if not ui then return end
    if G.paletteSync then G.paletteSync() end
    G.trackerPass = ui
    for _, def in ipairs(G.TRACKERS) do pcall(G.drawTracker, def.key) end
    G.trackerPass = nil
end

function G.setTracker(key, shown)
    local ui = G.trackerUi()
    if not (ui and ui.trackers[key]) then return end
    local host = ns.trackerHost(ui, key)
    if host and host ~= "run" then return G.setTrackerPart(host, key, shown) end
    if key == "nearby" and not shown and ui.nearNotice == "list" then ui.nearNotice = nil end
    ui.trackers[host or key].shown = shown
    G.drawTracker(key)
end

function G.setTrackerLevel(key, level)
    local ui = G.trackerUi()
    if not (ui and ui.trackers[key]) then return end
    if key == "nearby" and level == "Off" and ui.nearNotice == "list" then ui.nearNotice = nil end
    ns.setTrackerLevel(ui.trackers[key], level)
    G.drawTracker(key)
    return level
end

function G.previewLayoutReset(window)
    local ui = G.trackerUi()
    local function facts()
        local placed, folded, looks, hidden = 0, 0, 0, 0
        for _, s in pairs(ui.trackers) do
            if s.point then placed = placed + 1 end
            if s.minimized then folded = folded + 1 end
            if type(s.opts) == "table" and next(s.opts) then looks = looks + 1 end
            for _ in pairs(s.hide or {}) do hidden = hidden + 1 end
        end
        local rows = {}
        if window then
            rows[1] = ("Window: %s, scale %s. Center at scale 1."):format(ui.point and "moved" or "centered", ui.scale or 1)
        end
        rows[#rows+1] = ("Clear %d tracker positions. Expand %d trackers."):format(placed, folded)
        rows[#rows+1] = ("Restore %d hidden lines. Clear %d personal looks."):format(hidden, looks)
        rows[#rows+1] = "This clears personal locks, cards and hiding rules."
        rows[#rows+1] = ("Size %s to 1. Opacity %d%% to 85%%."):format(ui.trackerScale, math.floor(ui.trackerAlpha * 100 + .5))
        rows[#rows+1] = ("Text %s to 12. Width %s to 230."):format(ui.trackerText, ui.trackerWidth)
        rows[#rows+1] = ("Lines %s to %s. Restore the usual color."):format(ui.trackerLines, LINES)
        return rows
    end
    G.settingsQuestion("layoutreset", window and "Reset window and trackers?" or "Reset trackers?",
        "Review the changes for this character.", facts, "Reset", function()
            G.resetTrackers()
            if window then
                ui.scale, ui.point = 1, nil
                G.restoreWindowPoint()
                if G.nav then G.layout()
                else UDLBlackLedgerFrame:SetSize(ns.MODERN.width, ns.MODERN.height) end
            end
            return window and "Window and trackers reset." or "Trackers reset."
        end)
    return "Review the changes, then choose Reset or Cancel."
end

function G.resetTrackers()
    local ui = G.trackerUi()
    if not ui then return end
    -- 0.133.0: the settings as they were are kept as a backup first.
    if ns.featureOn(ui, "setupbackups") then ns.backupSettings(G.ownRecords(), time()) end
    for _, s in pairs(ui.trackers) do s.point, s.minimized, s.opts, s.hide = nil, nil, nil, nil end
    ui.trackerScale, ui.trackerAlpha, ui.trackerText, ui.trackerWidth, ui.trackerLines, ui.trackerTint = 1, .85, 12, 230, LINES, "game"
    G.drawTrackers()
end

-- One tracker back to its first look, lines and place.
function G.resetTracker(key)
    local ui = G.trackerUi()
    local s = ui and ui.trackers[key]
    if not s then return end
    s.point, s.minimized, s.opts, s.hide = nil, nil, nil, nil
    G.drawTracker(key)
end
function ns.trackerChanged(s)
    return type(s) == "table" and (s.point ~= nil or (type(s.opts) == "table" and next(s.opts) ~= nil) or (type(s.hide) == "table" and next(s.hide) ~= nil)) or false
end
-- Every tracker's look, to put back with Undo.
function ns.trackerLooks(trackers)
    local out = {}
    for key, s in pairs(trackers or {}) do out[key] = ns.copyTable({point = s.point, opts = s.opts, hide = s.hide, minimized = s.minimized, shown = s.shown, quiet = s.quiet}) end
    return out
end
function ns.restoreLooks(trackers, looks)
    for key, l in pairs(looks or {}) do
        local s = trackers[key]
        if s then
            l = ns.copyTable(l)
            s.point, s.opts, s.hide, s.minimized, s.shown, s.quiet = l.point, l.opts, l.hide, l.minimized, l.shown, l.quiet
        end
    end
end

-- Settings changes the look of every tracker, so it also clears that setting from each tracker's own look.
function G.clearTrackerOpt(name)
    local ui = G.trackerUi()
    if not ui then return end
    for _, s in pairs(ui.trackers) do if type(s.opts) == "table" then s.opts[name] = nil end end
end

-- One tracker's own look, opened by its "o" button. Each change applies to that tracker only.
G.TRACKER_STEPS = {
    {name = "alpha", label = "Opacity", step = .1, min = 0, max = 1, show = function(v) return math.floor(v * 100 + .5) .. "%" end},
    {name = "scale", label = "Size", step = .1, min = .6, max = 2, show = function(v) return math.floor(v * 100 + .5) .. "%" end},
    {name = "text", label = "Text size", step = 1, min = 9, max = 20, show = tostring},
    {name = "width", label = "Width", step = 20, min = 160, max = 420, show = tostring},
    {name = "lines", label = "Lines at most", step = 1, min = 1, max = LINES, show = tostring},
}
G.TRACKER_TOGGLES = {
    {name = "cards", label = "Each name on its own card"},
    {name = "locked", label = "Lock in place"},
    {name = "hideCombat", label = "Hide while you fight"},
    {name = "hideInstance", label = "Hide in dungeons, raids and battlegrounds"},
}
function G.setTrackerOpt(key, name, value)
    if name == "hideInstance" and G.INSTANCE_OK[key] then return end
    local ui = G.trackerUi()
    local s = ui and ui.trackers[key]
    if not s then return end
    s.opts = type(s.opts) == "table" and s.opts or {}
    s.opts[name] = value
    G.drawTracker(key)
end
function G.trackerOptionLines(key)
    local ui = G.trackerUi()
    local s = ui.trackers[key]
    local lines = {}
    local merged = G.MERGE_HOSTS[key] and ns.partsMerged(ui)
    for _, st in ipairs(G.TRACKER_STEPS) do
        local label = (st.name == "lines" and merged) and "Lines per part (no headings)" or st.label
        lines[#lines+1] = label .. ": " .. st.show(G.trackerOpt(ui, s, st.name))
    end
    for _, tg in ipairs(G.TRACKER_TOGGLES) do
        local value = G.trackerOpt(ui, s, tg.name)
        if tg.name == "locked" then value = s.opts and s.opts.locked end
        lines[#lines+1] = tg.label .. ": " .. (value and "yes" or "no") .. (tg.name == "locked" and ui.trackerLocked and " (all locked)" or "")
        -- 0.256.0 (owner, Decide 243): a tracker made for those places stays there, and its own choice says so.
        if tg.name == "hideInstance" and G.INSTANCE_OK[key] then lines[#lines] = "Stays in dungeons, raids and battlegrounds" end
    end
    return lines
end
local function menuButton(parent, text, width, fn)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width, 20)
    b:SetText(text)
    b:SetScript("OnClick", fn)
    -- The ledger's own dark and gold buttons, like the main window.
    if G.skin then pcall(G.skin, b) end
    if G.paintSkin then pcall(G.paintSkin, b) end
    return b
end
G.menuButton = menuButton
-- 0.133.0: every choice for one tracker in one window. The left side is its look, the right side is its lines. The
-- tracker itself is the live preview: it shows while this is open. Undo puts back what it was when this opened.
function G.trackerPartFlip(key, part)
    local s = G.trackerUi().trackers[key]
    s.hide = type(s.hide) == "table" and s.hide or {}
    if part.kind == "lastslain" then
        for k in pairs(s.hide) do if tostring(k):find("^last slain by ") then s.hide[k] = nil end end
    end
    if s.hide[part.kind] ~= nil then s.hide[part.kind] = nil else s.hide[part.kind] = part.name end
    if next(s.hide) == nil then s.hide = nil end
    G.drawTracker(key)
end
function G.trackerPartsNow(key)
    local ui, f = G.trackerUi(), G.trackerFrames[key]
    if not ns.featureOn(ui, "trackerlook") then return {} end
    return ns.trackerParts(f and f.liveDef or G.TRACKER_BY[key], f and f.allRows or {}, ui.trackers[key].hide)
end
local function trackerMenuMake()
    local m = CreateFrame("Frame", "UDLBlackLedgerTrackerOptions", UIParent)
    if G.stRegister then G.stRegister(m) end
    m:SetFrameStrata("DIALOG")
    m:SetClampedToScreen(true)
    m:EnableMouse(true)
    m.bg = m:CreateTexture(nil, "BACKGROUND")
    m.bg:SetTexture(WHITE)
    m.bg:SetAllPoints(m)
    m.bg:SetVertexColor(.06, .05, .05, .96)
    m.title = m:CreateFontString(nil, "OVERLAY", "UDLFontNormal")
    m.title:SetPoint("TOPLEFT", 10, -8)
    m.title:SetWidth(320)
    if m.title.SetWordWrap then m.title:SetWordWrap(false) end
    m.rows, m.parts = {}, {}
    local function saved() return G.trackerUi().trackers[m.key] end
    local y = -30
    for _, st in ipairs(G.TRACKER_STEPS) do
        local fs = m:CreateFontString(nil, "OVERLAY", "UDLFontHighlightSmall")
        fs:SetPoint("TOPLEFT", 10, y - 4)
        local function step(by)
            return function()
                G.setTrackerOpt(m.key, st.name, G.clamp((tonumber(G.trackerOpt(G.trackerUi(), saved(), st.name)) or st.max) + by, st.min, st.max))
                G.showTrackerOptions(m.key)
            end
        end
        local minus = menuButton(m, "-", 28, step(-st.step))
        minus:SetPoint("TOPLEFT", m, "TOPLEFT", 270, y)
        local plus = menuButton(m, "+", 28, step(st.step))
        plus:SetPoint("TOPLEFT", m, "TOPLEFT", 302, y)
        m.rows[#m.rows+1] = fs
        y = y - 24
    end
    for _, tg in ipairs(G.TRACKER_TOGGLES) do
        local b = menuButton(m, tg.label, 320, function()
            if tg.name == "hideInstance" and G.INSTANCE_OK[m.key] then return end
            local value = G.trackerOpt(G.trackerUi(), saved(), tg.name)
            if tg.name == "locked" then value = saved().opts and saved().opts.locked end
            G.setTrackerOpt(m.key, tg.name, not value)
            G.showTrackerOptions(m.key)
        end)
        local fs = b.GetFontString and b:GetFontString()
        if fs then
            fs:SetWidth(308)
            if fs.SetWordWrap then fs:SetWordWrap(true) end
        end
        b:SetPoint("TOPLEFT", 10, y)
        m.rows[#m.rows+1] = b
        y = y - 24
    end
    m.color = menuButton(m, "Color", 158, function()
        G.setTrackerOpt(m.key, "tint", ns.nextPick(ns.ALERT_COLORS, G.trackerOpt(G.trackerUi(), saved(), "tint") or "game"))
        G.showTrackerOptions(m.key)
    end)
    m.color:SetPoint("TOPLEFT", 10, y)
    m.level = menuButton(m, "Full", 158, function()
        local ui = G.trackerUi()
        G.setTrackerLevel(m.key, ns.nextLevel(ns.trackerLevel(ui, saved()), not ns.levelsOn(ui)))
        G.showTrackerOptions(m.key)
        if G.gearDraw then G.gearDraw() end
    end)
    m.level:SetPoint("TOPLEFT", 172, y)
    y = y - 24
    m.icon = menuButton(m, "Icon", 320, function(self) G.pickIcon("tracker", m.key, self) end)
    m.icon:SetPoint("TOPLEFT", 10, y)
    y = y - 32
    m.all = menuButton(m, "Use on all trackers", 158, function()
        local ui = G.trackerUi()
        local mine = saved()
        for k, other in pairs(ui.trackers) do
            if k ~= m.key then
                other.opts = {}
                for name in pairs(G.TRACKER_OPTS) do
                    if name == "locked" then other.opts[name] = mine.opts and mine.opts.locked
                    elseif name == "hideInstance" and G.INSTANCE_OK[k] then other.opts[name] = false
                    else other.opts[name] = G.trackerOpt(ui, mine, name) end
                end
            end
        end
        G.drawTrackers()
        G.showTrackerOptions(m.key)
        print("|cffbb9a6eBlack Ledger:|r This look is now on every tracker. Undo takes it back.")   -- 0.268.0
    end)
    m.all:SetPoint("TOPLEFT", 10, y)
    m.reset = menuButton(m, "Reset", 50, function() G.resetTracker(m.key); G.showTrackerOptions(m.key) end)
    m.reset:SetPoint("TOPLEFT", 172, y)
    m.undo = menuButton(m, "Undo", 50, function()
        ns.restoreLooks(G.trackerUi().trackers, m.before)
        for _, f in pairs(G.trackerFrames) do f.placedAt = "" end
        G.drawTrackers()
        G.showTrackerOptions(m.key)
    end)
    m.undo:SetPoint("TOPLEFT", 226, y)
    m.undo:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Undo restores every tracker's position, look, hidden lines, visibility, minimized state and quiet setting from when these options opened.", .95, .90, .82, true)
        GameTooltip:Show()
    end)
    m.undo:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    m.close = menuButton(m, "Close", 50, function() m:Hide() end)
    m.close:SetPoint("TOPLEFT", 280, y)
    m.height = 30 - y
    -- The lines, on the right.
    m.partsTitle = m:CreateFontString(nil, "OVERLAY", "UDLFontNormal")
    m.partsTitle:SetPoint("TOPLEFT", 334, -8)
    m.partsTitle:SetWidth(272)
    if m.partsTitle.SetWordWrap then m.partsTitle:SetWordWrap(false) end
    m.partsTitle:SetText("Select a line to show or hide it")
    for i = 1, LINES do
        local b = menuButton(m, "", 272, function(self) if self.part then G.trackerPartFlip(m.key, self.part); G.showTrackerOptions(m.key) end end)
        b:SetPoint("TOPLEFT", 334, -30 - (i - 1) * 24)
        m.parts[i] = b
    end
    -- Closed, the tracker goes back to showing only when it has something to say.
    m:SetScript("OnHide", function() if m.key then pcall(G.drawTracker, m.key); if G.refreshSettings then pcall(G.refreshSettings) end end end)
    m:Hide()
    return m
end
function G.showTrackerOptions(key, anchor)
    local ui = G.trackerUi()
    if not (ui and G.TRACKER_BY[key]) then return end
    G.trackerMenu = G.trackerMenu or trackerMenuMake()
    local m = G.trackerMenu
    local last = m:IsShown() and m.key ~= key and m.key or nil
    if not m:IsShown() or m.key ~= key then m.before = ns.trackerLooks(ui.trackers) end
    m.key = key
    if anchor then
        m:ClearAllPoints()
        m:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -2)
    elseif not m:IsShown() then
        m:ClearAllPoints()
        m:SetPoint("CENTER")
    end
    m:Show()
    if last then pcall(G.drawTracker, last) end
    G.drawTracker(key)
    local def, s, look = G.TRACKER_BY[key], ui.trackers[key], ns.featureOn(ui, "trackerlook")
    m.title:SetText(ns.streamText(def.title .. ": its own look"))
    local lines = G.trackerOptionLines(key)
    for i, row in ipairs(m.rows) do row:SetText(ns.streamText(lines[i])) end
    local y = -30 - #G.TRACKER_STEPS * 24
    for i = #G.TRACKER_STEPS + 1, #G.TRACKER_STEPS + #G.TRACKER_TOGGLES do
        local b = m.rows[i]
        local tg = G.TRACKER_TOGGLES[i - #G.TRACKER_STEPS]
        local lockedInst = tg and tg.name == "hideInstance" and G.INSTANCE_OK[key] and true or false
        if b.SetEnabled then b:SetEnabled(not lockedInst) end
        if b.SetAlpha then b:SetAlpha(lockedInst and .65 or 1) end
        local fs = b.GetFontString and b:GetFontString()
        local th = fs and tonumber((fs:GetStringHeight())) or 0
        local bh = th > 16 and math.max(30, math.ceil(th + 8)) or 20
        b:SetHeight(bh)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", m, "TOPLEFT", 10, y)
        y = y - (bh + 4)
    end
    m.color:ClearAllPoints()
    m.color:SetPoint("TOPLEFT", m, "TOPLEFT", 10, y)
    m.level:ClearAllPoints()
    m.level:SetPoint("TOPLEFT", m, "TOPLEFT", 172, y)
    y = y - 24
    m.icon:ClearAllPoints()
    m.icon:SetPoint("TOPLEFT", m, "TOPLEFT", 10, y)
    y = y - 32
    m.height = 30 - y
    m.color:SetText("Color: " .. (ns.pickOf(ns.ALERT_COLORS, G.trackerOpt(ui, s, "tint")) or ns.ALERT_COLORS[1]).name:gsub("^The game's own$", "the usual"))
    m.color:SetShown(look)
    m.level:SetText("How it shows: " .. ns.trackerLevel(ui, s))
    local own = ns.iconChoice(ui, "tracker", key)
    m.icon:SetText("Icon beside the title: " .. (own and ns.iconPlain(own) or "none"))
    m.icon:SetShown(ns.featureOn(ui, "iconlook"))
    -- With nothing to reset, Undo and Close share its place.
    local changed = ns.trackerChanged(s) and true or false
    m.reset:SetShown(changed)
    local parts = G.trackerPartsNow(key)
    for i = #m.parts + 1, #parts do
        local b = menuButton(m, "", 272, function(self) if self.part then G.trackerPartFlip(m.key, self.part); G.showTrackerOptions(m.key) end end)
        b:SetPoint("TOPLEFT", 334, -30 - (i - 1) * 24)
        m.parts[i] = b
    end
    for i, b in ipairs(m.parts) do
        local p = parts[i]
        b.part = p
        b:SetShown(p ~= nil)
        if p then b:SetText(ns.streamText((p.hidden and "Hidden: " or "Shown: ") .. p.name)) end
    end
    m.partsTitle:SetShown(#parts > 0)
    local width = #parts > 0 and 616 or 340
    local buttons = changed and {m.all, m.reset, m.undo, m.close} or {m.all, m.undo, m.close}
    local foot = math.max(m.height - 30, #parts > 0 and 34 + 24 * #parts or 0)
    local step = (width - 16) / #buttons
    m.all:SetText(width == 340 and "Use on all" or "Use on all trackers")
    for i, b in ipairs(buttons) do
        b:SetWidth(step - 4)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", 10 + (i - 1) * step, -foot)
    end
    m:SetSize(width, foot + 30)
    if G.lookPanel then pcall(G.lookPanel, m, m.bg) end
    m:Show()
end
-- /bl look and a tracker's name: opens that tracker's choices.
function G.lookCmd(rest)
    local want = tostring(rest or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if want == "" then return "Type /bl look and a tracker's name, like /bl look souls" end
    for _, t in ipairs(G.TRACKERS) do
        if t.key == want or t.title:lower():find(want, 1, true) then
            local host = ns.trackerHost(G.trackerUi(), t.key)
            G.showTrackerOptions(host or t.key)
            return t.title .. (host and (" is in the " .. G.TRACKER_BY[host].title) or "") .. " tracker: its choices are open"
        end
    end
    return "No tracker is called that. Settings, Trackers lists them all"
end

function G.hungerLeftWords(h, now)
    if not h then return "" end
    local left = math.max(1, (h.ends or 0) - (now or G.serverNow()))
    if left < 60 then return ns.plural(left, "second") end
    return ns.plural(math.ceil(left / 60), "minute")
end

-- Kept current while any tracker shows.
if C_Timer and C_Timer.NewTicker then
    C_Timer.NewTicker(2, function() if not G.queueWork("trackers") then G.timed("trackers", G.drawTrackers) end end)
end

-- Slash commands: /bl <word> (or /blackledger). Plain /bl opens or closes the window.
G.HELP_FIRST = {
    "/bl - open or close the Black Ledger",
    "/bl now - what to do next",
    "/bl waiting - open the first line on Waiting for you",
    "/bl search and a word - find a screen, a setting or a member",
    "/bl undo - take back what you just sent, while its Undo button counts down",
    "/bl tour - the guided tour. /bl guide - the PvP guide. /bl guide pve - the dungeon and raid guide",
    "/bl reset - preview window position and scale, tracker looks, locks, positions and hidden lines",
    "/bl help and a word - the commands about it, like /bl help raid. /bl help all shows every command",
}
-- 0.268.0: /bl help pvp and /bl help guild list the commands that belong there. Any other word is looked for in the lines.
G.HELP_TOPICS = {pvp = {}, guild = {}}
for word in ("pvp wanted warroom wars grounds season hunted wraith rally pact warden watch lure banner lastword sacrifice battle spare capped call bringme job jobs rise strike pvpcards queue blind runswith likely helped quickbounty track mission trespass goal reap premade bloodmoon coming note duels chronicle crown"):gmatch("%a+") do G.HELP_TOPICS.pvp[word] = true end
for word in ("totals deep interested avoid sermon seat bingo court zones campfire bound quiet oracle gather tonight rally"):gmatch("%a+") do G.HELP_TOPICS.guild[word] = true end
G.slash = {
    -- 0.253.0: /bl help is the few a member needs. A word shows the lines about it, and all shows every line.
    help = function(rest)
        local want = tostring(rest or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
        local shown = 0
        local function say(line) print("|cffbb9a6eBlack Ledger:|r " .. line); shown = shown + 1 end
        if want == "" then
            for _, line in ipairs(G.HELP_FIRST) do say(line) end
            return "help"
        end
        local topic = G.HELP_TOPICS[want]
        for _, line in ipairs({
            "/bl - open or close the Black Ledger",
            "/bl pvp, pve, daily, lfg, wanted, board or settings - open that screen",
            "/bl search and a word, or /bl find - find a screen, a setting or a member",
            "/bl trackers - hide or show all trackers",
            "/bl tracker <name> - show or hide one tracker (daily, goal, pvp, wanted, lfg, run, waiting, nearby, souls, and the rest in Settings, Trackers)",
            "/bl lock - lock or unlock the trackers",
            "/bl layout done or undo, /bl skin - move trackers or open Colors and shape",
            "/bl mini - close the window and show the status pill",
            "/bl dnd - mute or unmute alerts for one hour",
            "/bl profile name, /bl setup save, use, copy, paste, reset, backup or restore - profiles and setup",
            "/bl scale <0.6-2> - the window's scale",
            "/bl reset - preview window position and scale, tracker looks, locks, positions and hidden lines",
            "/bl version - which Black Ledger version is installed",
            "/bl note <Name> <your note> - a private note on an enemy (no note removes it)",
            "/bl check - what your game lets the addon see",
            "/bl warroom, /bl crown - open the War Room",
            "/bl wars - open Wars and the Black List",
            "/bl duels, /bl chronicle - open Duel Grounds or War Chronicle",
            "/bl grounds, /bl season - Claimed Grounds and War Season",
            "/bl hunted - The Hunted and the Ossuary",
            "/bl phylactery - wager Souls on one run beside a guildmate. A number picks how many",
            "/bl wraith [words] - send what your ghost sees. /bl wraith rejoin or hold",
            "/bl rally - the Arch Lich or an Officer sets the guild rally point here",
            "/bl pact Name, accept, break - Blood Pacts",
            "/bl warden join, leave, /bl wardens - Wardens of the Veil. /bl watch weekdays evening, now, off",
            "/bl lure open, join, bait, leave, bite, close - the Lure",
            "/bl rite, /bl rites, /bl bonedeck, accept, decline, lock, draw, weekly, close, boss, broke - the Bone Deck",
            "/bl whispers, refuse 1 to 3 - the Whispers of Myrkul. /bl omens, mark, unmark - Myrkul's Omens",
            "/bl oracle, /bl games, stake yes 10, bane Name, souls Name, boss Name, ask, seal - the Oracle. /bl draft Name. /bl saga word",
            "/bl groupquests, /bl gq, share, before Dungeon, turnin - Group quests, sharing them all, Before you go, the Turn-in reminder",
            "/bl keys, /bl unlocks, briefing Dungeon or Boss, ready, repair, summon, tell - keys, attunements, boss cards, checks before a pull",
            "/bl banner raise, lower - the Banner. /bl layer and a name - ask for an invite to their layer. /bl camp plan, bring, go, strike - the War Camp",
            "/bl ghost and a dungeon - the guild's best boss times. Inner Council: /bl ghost clear Stratholme, Baron. /bl replay 1, pause, next, stop - Battle replay",
            "/bl voice on, off, loud, normal, soft or a line's name - Myrkul speaks. /bl streamer - Streamer mode on or off",
            "/bl splash - the login splash. /bl splash lines, /bl splash and a line - its lines. /bl card and a piece - the enemy card. /bl mark kos icon skull, size, place, tint, glow, off, reset",
            "/bl lastword 20, end - the last word",
            "/bl sacrifice - offer the final boss or a battleground kill to Myrkul",
            "/bl oath, hide - the Oath for you. /bl match - log lines guildmates' records bear out",
            "/bl undo - take back what you just sent or removed, while its Undo button counts down",
            "/bl more - lines the Flood limit held back. /bl eight - the eight tests on your own screens",
            "/bl palette and a name, next or off - colors for color blind eyes: red and green, blue and yellow, or light and dark",
            "/bl killtest - what the game's kill event lets the addon read. A test only. /bl killtest reset counts again",
            "/bl gametest - what the game lets the addon read, and how to try each. /bl gametest group, elite or reset",
            "/bl battle - guild battles on Wars. /bl battle copy, accept, off or rematch, for Inner Council",
            "/bl totals - your Favor and Souls. A name follows that member. all, or share",
            "/bl spare - spare your target for 1 day. Add a reason, or list, or back and a name",
            "/bl capped - past the weekly rank cap: who still needs rank points. tick, share, or ask and a name",
            "/bl call - your leader calls. A name or number calls it. own 1 to 4 and words, assistants, post",
            "/bl bringme - ask those at the guild event for an invite. here, stop, invite NAME, off or on",
            "/bl job NAME and a job - gives a warband member their job. No job takes it back",
            "/bl jobs - the warband's jobs. send, save NAME, use NAME, remove NAME or did NAME",
            "/bl rise - with others dead near you: one countdown. stop ends it, here says you are at your body",
            "/bl strike 10 - calls a strike in 10 minutes at your map pin. in, add 5 or off",
            "/bl loot - the group's loot rule. Leader: wear, one, greed or ask, then say. Members: agree",
            "/bl deep - Inner Council: where the guild leans on one member",
            "/bl pvpcards - the PvP cards. A card's name picks it, then take, offer, yes or end",
            "/bl queue warsong - you wait alone for it. arathi, alterac, off or hide",
            "/bl blind - which roads into this week's grounds nobody watches. A road's name pins it",
            "/bl blind here and a road's name - Inner Council: moves that road to where you stand",
            "/bl runswith and a name - who that enemy was seen with on 3 days or more. clear forgets all",
            "/bl stay - how long you can stay for this run: 30, 1 hour, 2 hours or no limit",
            "/bl unfinished - dungeons at your level you never finished. ask 1, hide 1, done 1, stop or private",
            "/bl fill - who can join your raid. /bl fill healer, ask, stop, yes or no",
            "/bl gametest fight - how fast a group message arrives in your next open world fight",
            "/bl gametest rank - can the addon read rank points and the weekly cap",
            "/bl gametest guild - can the addon read that a group member has no guild",
            "/bl seat - offers your group's open seat in LFG. /bl seat Stratholme names the place first",
            "/bl sermon - says your line. The leader may type skip or stop",
            "/bl interested - for recruiters: who wants to know more. /bl interested Krag adds a player",
            "/bl avoid - names to avoid. /bl avoid Krag marks a player, for you alone or with a reason for the guild",
            "/bl helped - offers one friendly line to the player in your target, after a kill",
            "/bl gametest raidid - can the addon read the raid ID of your lockout",
            "/bl gather - elite quests online members need. /bl gather 1 asks them. /bl gather join, invite, pass or stop",
            "/bl likely - tells your battleground group about a likely premade",
            "/bl pace slow, steady or fast - your pace for the group. /bl first here or role - the First run bonus. /bl wipe 1 to 5 - what went wrong",
            "/bl coming and a name - tell a guildmate who called to arms that you are coming",
            "/bl speed - the memory and time the Black Ledger uses, beside its goals. /bl speed reset counts again",
            "/bl icon and a name - choose that screen's or tracker's icon. /bl icon reset puts every icon back",
            "/bl look and a name - that tracker's size, color, lines and more",
            "/bl alert and a name - that alert's sound, banner, color and more. /bl alert reset puts every alert back",
            "/bl now - what to do next. /bl tour - the guided tour. /bl link oath, bounty, run - a chat link. /bl shop, add, remove, reset - the shopping list",
            "/bl rare - a waypoint to the last rare called. /bl catchup",
            "/bl premade Battleground 20, join, leave, invite, cancel - a Warband sign-up",
            "/bl bloodmoon - the Blood Moon and how long it is up. /bl bloodmoon start, for the Arch Lich and Officers",
            "/bl guide - the PvP guide. /bl guide pve - the dungeon and raid guide",
            "/bl quickbounty - a bounty on your target, as the key does. /bl undo takes it back",
            "/bl track Name - a map pin where the guild last saw an enemy. /bl track stop",
            "/bl test - sample alerts and screens for each feature",
            "/bl practice <rank>, end or reset - Inner Council: play every rank alone",
            "/bl practice enemy, kill, death - a practice enemy comes near, you kill it, or it kills you",
            "/bl practice mate off, on - your practice guildmate stands down, or answers again",
            "/bl practice call - your practice guildmate calls to arms, so you can press I'm coming",
            "/bl practice battle - five steps through a guild battle: challenge, accepted, the fight, a late report, the result",
            "/bl practice premade - six enemies you met before stand together again",
            "/bl practice meet - six steps through meeting new players: waits, guild nights, Tonight's ad, a seat, a Sermon, a friendly line",
            "/bl practice talk - seven steps through the Interested tab: a whisper, I've got this, questions, replies, friends, joining, past members",
            "/bl practice play - eight steps with a guest, Good company and Avoid",
            "/bl practice stay - the first week, as a Recruit or as a Knight or an Officer who watches over them",
            "/bl practice journey - eight steps with one new player, from your ad to the end of their first week",
            "/bl practice totals - three steps through Favor and Souls: following, everyone, private",
            "/bl practice spare - five steps through Debt of Mercy: yours, a guildmate's, refused, taken back, broken",
            "/bl practice capped - four steps through Past the cap: the tick, a yes, a match, being asked",
            "/bl practice newcomer - five steps through Nobody left out, as a Knight or an Officer",
            "/bl practice calls - five steps through Leader calls: leading, replacing, an assistant, a member, inside",
            "/bl practice bringme - five steps through Bring me there: asking, a full group, an invite, being asked",
            "/bl practice jobs - four steps through Battleground jobs: giving, ticking, being given one, being ticked",
            "/bl practice rise - four steps through Rise together: falling, running, back, the countdown",
            "/bl practice strike - five steps through Strike together",
            "/bl practice loot - a loot rule, everyone agrees, then a roll",
            "/bl raidloot - the item that is up, or the loot book. /bl raidloot and an item puts it up. /bl raidloot points",
            "/bl practice raidloot - eleven steps through a raid's loot: the rule, reserves, the loot addon, a roll, a vote, a Souls roll, points, a correction",
            "/bl raidplan - the next raid on the Calendar and its plan. /bl missed - what you missed, again",
            "/bl practice raidplan - six steps: 17 for 10 places, the plan, jobs, a night and a second night",
            "/bl practice missed, /bl practice buddy - what you missed at login, and a first raider's buddy in three steps",
            "/bl bossplan - the next raid's Boss plan: flasks, resistances and jobs",
            "/bl practice bossplan - four steps: planning bosses, being told, a ready check, who is short",
            "/bl practice lastpull - three steps: setting the end, one more pull fits, the end",
            "/bl cards - boss cards of any raid or dungeon. /bl cards and a boss opens its card",
            "/bl quiz - three questions about the open boss. /bl notebook - what members wrote about it",
            "/bl practice bossbook - four steps: a first kill, agreeing, what kills us, the quiz",
            "/bl hold - for healers: HOLD shows large to the tank. Again when you are ready",
            "/bl gametest pulls - can hold, votes and boss pulls work in this dungeon",
            "/bl practice hold - five steps: asking to hold, letting go, the tank's side, and where it cannot work",
            "/bl practice breather - five steps: a pull, two wipes, the vote after many wipes, the kill",
            "/bl want - your Wanted gear. /bl want and an item marks it, /bl want remove and an item takes it off",
            "/bl shop who - gear in your bags that your class cannot use, and the guildmates online who can",
            "/bl practice wanted - six steps: mark an item, the guild's lists, runs without it, the longest wait, a roll",
            "/bl practice whouse, /bl practice helping, /bl practice mastery, /bl practice playtime - each in one to three steps",
            "/bl tonight, /bl rolecall, /bl goodpair, /bl learnrun - the boxes of Looking for group. /bl rolecall tank, heal or no",
            "/bl staygo - the boss you came for and whether you stay. /bl wordthanks - thank one person after a run",
            "/bl practice tonight, /bl practice rolecall - three dungeons to vote on, and who would tank or heal",
            "/bl practice learnrun, /bl practice goodpair - a learning run in five steps, and a pair in three",
            "/bl practice staygo, /bl practice dungeonfill - what your group marks, and a healer who left",
            "/bl practice wordthanks - three steps: thanking, being thanked, and twice in a day",
            "/bl attunenight, tier, spelunker, head Name - the run that moves the most, your Tier 0.5 step, your dungeons, turn in a boss head",
            "/bl practice attunenight - two steps: who needs which run, the run on the Calendar",
            "/bl practice doors - two steps: a guildmate with the key, nobody with it",
            "/bl practice tiercrew - four steps: the crew, being asked, asking for help, a yes",
            "/bl practice spelunker - two steps: the run that helps the most, your own dungeons",
            "/bl practice headturnin - three steps: a head in your bags, the time on the Calendar, the warning",
            "/bl practice repdrive - two steps: a reputation is picked, you share yours",
            "/bl practice dayone - three steps: a date, the first groups, it opens",
            "/bl campfire - mark the campfire you stand at for the guild, or take it off again",
            "/bl zones - the zones the guild has charted, and the Zone of the week",
            "/bl bound - the guildmates you level together with",
            "/bl quiet - three things to do alone. /bl quiet 8: count as quiet under 8 members online",
            "/bl practice chart - three steps: the guild's chart, someone finishes first, your turn",
            "/bl practice campfire - three steps: a campfire is marked, you sit there, you mark one",
            "/bl practice zoneweek - two steps: the zones of the week, a quest that pays",
            "/bl practice bound - three steps: being asked, three of you, someone gets ahead",
            "/bl practice quiet - two steps: few members online, then enough",
            "/bl bingo - this week's guild bingo card",
            "/bl court - the Risen Court in the Saga Book. /bl court first shows the first raid kills",
            "/bl practice race - five steps: posted, the start, inside, both results, the winner",
            "/bl practice contest - five steps: posted, the start, your loot, your rivals, the winner",
            "/bl practice bingo - three steps: the card, your own square, a finished line",
            "/bl practice newcards - three steps: the three new Bone Cards, a locked hand, two broken cards",
            "/bl practice court - four steps: raised bosses, a full dungeon, a first raid kill, its lines",
            "/bl practice phylactery - five steps: put in, enter, the end boss dies, it pays, one that breaks",
            "/bl medals - your medals, on Souls of the Slain",
            "/bl practice medals - four steps: a first try, nobody fell, with a Bone Card, a new best",
            "/bl practice riseagain - five steps: a wipe, a short pull, more wipes, the kill, once a day",
            "/bl practice trophy - four steps: a zone's rares, one dead, all dead, Inner Council's list",
            "/bl mission - your War mission. /bl mission hold, strike or scout picks one",
            "/bl trespass - your enemy towns today, and those the game names on this map",
            "/bl goal - your Match goal. /bl goal kills, deaths or honor picks one",
            "/bl practice mission - six steps: a pick, a kill, the same enemy, done, then Hold and Scout",
            "/bl practice trespass - five steps: a town, you live, you die, the second and third town",
            "/bl practice goal - five steps: a pick, met, few deaths, the cap bonus, the daily limit",
            "/bl reap - The Reaping: start your own 30 minutes, or see your score",
            "/bl reap start, group, join or stop - The Reaping alone, with your group, joined or ended early",
            "/bl practice reaping - five steps: a group start, the score, the first best, a new best, the board",
            "/bl practice rested - three steps: back after days away, a payment, the hour is over",
            "/bl haul - Tonight's haul: your Souls, best moment and closest goal since you logged in",
            "/bl practice haul - three steps: an hour of play, logging out, the next login",
            "/bl waiting - open the first line on Waiting for you",
            "/bl practice handsfree - five steps: a mission, a match goal, The Reaping, a waiting question, opening it",
            "/bl practice clicks - eight steps: event, answer, proof, battleground, pace, poll, report and loot rule",
            "/bl practice cityraid - six steps through a City raid: the raid, kills, the tenth, and once a week",
            "/bl practice frames - four steps through portrait frames: a mark, your pick, a guildmate's, none",
            "/bl practice golayer - four steps through Go to that layer: a sighting, your ask, the invite, being asked",
            "/bl practice guildhunt - five steps through a Guild hunt: posted, a kill, the same kill, more, the result",
            "/bl practice guildbounty - five steps through a guild bounty: place, add gold, kill, again, and what you owe",
            "/bl practice quickbounty - four steps with the quick bounty key: place, undo, a spared enemy, a pledge",
            "/bl practice time - a practice event with your clock three hours behind the realm",
            "/bl practice seen - an enemy joins Kill on Sight, and a guildmate sees them",
            "/bl practice late - bounty gold four days late, first yours, then a member's",
            "/bl practice camp - one enemy kills you twice, and the camping card comes up",
            "/bl practice sights - four steps through Guild sightings: a list, track one, it moves, stop",
            "/bl practice danger - a zone line after two ganks, then the list for a flight map",
            "/bl practice mail - four steps through Mailbox help: owed, filled in, a failed mail, paid",
            "/bl practice pvpcards - four steps through a hand of PvP cards",
            "/bl practice queue - four steps through Queue partner",
            "/bl practice blind - a road with a guildmate on it, and the rest without",
            "/bl practice runswith - an enemy who was seen with another on 3 days",
            "/bl practice unfinished - four steps through Unfinished business: the list, a yes, being asked, ticking",
            "/bl practice fill - four steps through a raid fill-in: someone leaves, a yes, being asked, a locked sign-up",
            "/bl practice gather - five steps through an elite quest group: asked, gather, answers, a stranger, passing on",
            "/bl practice run - five steps through a dungeon group: pace, first run, a wipe, the final boss, leaving",
            "/bl practice kos - six steps through automatic Kill on Sight, guild strikes and bounties, alone",
            "/bl practice away [name] - a practice guildmate goes offline. /bl practice back [name]: they catch up",
            "/bl practice inside - you are in a dungeon, where guild messages wait. /bl practice inside off leaves",
            "/bl practice heard [name] - what that practice guildmate's addon got from you, and what it told them",
            "/bl practice group - every practice guildmate is in your group: attendance, the Blooding, an escort",
            "/bl practice samelayer - your practice guildmate cannot see you and asks for an invite",
            "/bl practice dungeon - nine steps through a whole Deadmines run, from the hand to the Rite Record",
            "/bl practice pact - six steps through a Blood Pact: swear, a pact kill, both vows, break",
            "/bl practice warden - seven steps through the Wardens: join, watch, a call, arrive, a save, being saved",
            "/bl practice lure - seven steps through the Lure: Bait, Snares, the bite, catches, the report",
            "/bl practice seals - seven steps through the three seals as a seat holder: propose, seal, withdraw",
        }) do
            local about
            if topic then for word in line:gmatch("/bl (%a+)") do about = about or topic[word] end
            else about = want == "all" or line:lower():find(want, 1, true) end
            if about and (not ns.aboutPractice(line) or G.practiceShown()) then say(line) end
        end
        if shown == 0 then say("No command is about that. /bl search and a word looks through every screen and setting") end
        return "help"
    end,
    trackers = function()
        local ui = G.trackerUi(); if not ui then return end
        G.miniRequested = nil
        ui.trackersOff = not ui.trackersOff
        G.drawTrackers()
        return "trackers"
    end,
    tracker = function(rest)
        local ui = G.trackerUi(); if not ui then return end
        local key = tostring(rest or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
        local s = key ~= "" and ui.trackers[key]
        if not s then
            local keys = {}
            for k in pairs(ui.trackers) do keys[#keys + 1] = k end
            table.sort(keys)
            print("|cffbb9a6eBlack Ledger:|r trackers are " .. table.concat(keys, ", ") .. ".")
            return
        end
        G.setTracker(key, not G.trackerShown(key))
        return "tracker"
    end,
    lock = function(rest)
        local ui = G.trackerUi(); if not ui then return end
        if rest == "on" then ui.trackerLocked = true elseif rest == "off" then ui.trackerLocked = false else ui.trackerLocked = not ui.trackerLocked end
        print("|cffbb9a6eBlack Ledger:|r trackers " .. (ui.trackerLocked and "locked. Individual locks are kept." or "unlocked as a group. Individual locks apply."))
        return "lock"
    end,
    note = function(rest)
        local db = G.state()
        local trimmed = tostring(rest or ""):gsub("^%s+", ""):gsub("%s+$", "")
        local name, text = trimmed:match("^([^:]+):%s*(.-)$")
        if name then
            name = name:gsub("%s+$", "")
        else
            local notes = db and db.war and db.war.notes
            local exact = false
            if type(notes) == "table" and trimmed ~= "" then
                if notes[trimmed] ~= nil then exact = true
                else for k in pairs(notes) do if ns.sameName(k, trimmed) then exact = true; break end end
                end
            end
            if db and trimmed ~= "" and (not trimmed:find("%s") or exact) and ns.enemyNote(db, trimmed) then
                name, text = trimmed, ""
            else
                name, text = trimmed:match("^(%S+)%s*(.-)$")
            end
        end
        if not (db and name and name ~= "") then print("|cffbb9a6eBlack Ledger:|r Type /bl note, a name and your note, like /bl note Morth camps the mailbox"); return end
        name = name:gsub(":$", "")
        if text == "" and not ns.enemyNote(db, name) then print("|cffbb9a6eBlack Ledger:|r no note on " .. G.cleanLine(name) .. "."); return end
        local rawText = tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")
        local cutText = (rawText ~= "" and G.utf8Cut) and G.utf8Cut(rawText, nil, 120) or rawText
        local kept = ns.setEnemyNote(db, name, cutText)
        local extra = (kept and cutText ~= rawText) and " Shortened to 120 bytes." or ""
        print("|cffbb9a6eBlack Ledger:|r " .. (kept and ("note saved on " .. name .. ". Only you can see it." .. extra) or ("note on " .. name .. " removed.")))
        return "note"
    end,
    mini = function() G.setMinimized(true); return "mini" end,
    scale = function(rest)
        local db = G.state()
        local n = tonumber(rest)
        if not (db and db.ui) then return end
        if not n then print("|cffbb9a6eBlack Ledger:|r type a number from 0.6 to 2, like /bl scale 1.2. It is " .. (tonumber(db.ui.scale) or 1) .. " now."); return "scale" end
        db.ui.scale = G.clamp(n, 0.6, 2)
        if G.layout then G.layout() end
        print(("|cffbb9a6eBlack Ledger:|r The window's scale is %s. /bl scale takes 0.6 to 2."):format(("%.2f"):format(tonumber(db.ui.scale) or 1):gsub("%.?0+$", "")))
        return "scale"
    end,
    reset = function()
        local db = G.state()
        if not (db and db.ui) then return end
        print("|cffbb9a6eBlack Ledger:|r " .. G.previewLayoutReset(true))
        return "reset"
    end,
}
G.slash.practice = G.practiceSlash   -- Practice Ledger, in Panel.lua
G.slash.sacrifice = function() G.sacrifice(); return "sacrifice" end
for word, view in pairs({pvp = "worldpvp", pve = "runs", daily = "daily", lfg = "lfg", wanted = "worldpvp", board = "standings", settings = "settings"}) do
    G.slash[word] = function() G.openView(view); return word end
end

-- Key bindings (Esc, Options, Keybindings, AddOns).
BINDING_NAME_UDLBLACKLEDGER_TRACKERS = "Show or hide the Black Ledger trackers"
BINDING_NAME_UDLBLACKLEDGER_PVP = "Open World PvP"
BINDING_NAME_UDLBLACKLEDGER_SACRIFICE = "Sacrifice the final boss or a battleground kill to Myrkul"
function UDLBlackLedger_Sacrifice() if not G.guildOK() then return end G.sacrifice() end
function UDLBlackLedger_ToggleTrackers() if not G.guildOK() then return end G.slash.trackers() end
function UDLBlackLedger_OpenPvp() if not G.guildOK() then return end G.openView("worldpvp") end
-- 0.81.0: profiles, do not disturb, and /bl test.
G.slash.test = function(rest) return G.runTest(rest) end
G.slash.profile = function(rest) local ok, msg = pcall(rest ~= "" and G.useProfile or G.nextProfile, rest); print("|cffbb9a6eBlack Ledger:|r " .. tostring(msg):gsub("^.-:%d+: ", "")); return ok end
-- 0.130.0: /bl setup, then save Name, use Name, copy, paste or reset. Alone, it asks the setup questions.
G.slash.setup = function(rest)
    local verb, name = tostring(rest or ""):match("^(%S*)%s*(.-)$")
    verb = verb:lower()
    local run = ({save = function() return G.saveProfile(name) end, use = function() return G.useProfile(name) end,
        copy = G.copySetup, paste = function() G.openPasteSetup(); return "Paste a setup, then select Use this setup." end,
        reset = G.resetSetup, publish = G.publishGuildSetup, backup = function() ns.backupSettings(G.ownRecords(), time()); return "Your settings are backed up." end,
        restore = G.restoreSettingsBackup})[verb]
    if not run then
        if verb == "" then
            run = function()
                if G.setupAsk(true) then return "Setup is open: two questions, then done." end
                if G.setupDeferred then return "Setup will open when combat ends." end
                return "Setup cannot open right now."
            end
        else
            run = function() error("Use /bl setup, or /bl setup save, use, copy, paste, reset, publish, backup or restore", 0) end
        end
    end
    local ok, msg = pcall(run)
    print("|cffbb9a6eBlack Ledger:|r " .. tostring(msg):gsub("^.-:%d+: ", ""))
    return ok
end
G.slash.dnd = function(rest) print("|cffbb9a6eBlack Ledger:|r " .. G.dndToggle(rest)); return "dnd" end
BINDING_NAME_UDLBLACKLEDGER_PROFILE = "Next Black Ledger profile"
BINDING_NAME_UDLBLACKLEDGER_DND = "Mute Black Ledger alerts for one hour"
function UDLBlackLedger_NextProfile()
    if not G.guildOK() then return end
    if G.playFacts then pcall(G.actionSeen, "profileStart") end
    G.slash.profile("")
    if G.playFacts then pcall(G.actionSeen, "profile") end
end
function UDLBlackLedger_DoNotDisturb()
    if not G.guildOK() then return end
    if G.playFacts then pcall(G.actionSeen, "quietStart") end
    G.slash.dnd()
    if G.playFacts then pcall(G.actionSeen, "quiet") end
end
-- 0.82.0: the War Room.
G.slash.warroom = function() G.openView("warroom"); return "warroom" end
G.slash.wars = function() G.openView("wars"); return "wars" end
G.slash.grounds = function() G.openView("grounds"); return "grounds" end
G.slash.season = function() G.openView("season"); return "season" end
G.slash.hunted = function() G.openView("hunted"); return "hunted" end
-- 0.88.0: the Crown of Bones, the Phylactery and the Wraith Walk.
local function say(fn, ...)
    local ok, msg = pcall(fn, ...)
    print("|cffbb9a6eBlack Ledger:|r " .. tostring(msg):gsub("^.-:%d+: ", ""))
    return ok and msg or nil
end
G.slash.crown = function() G.openView("warroom"); return "crown" end
G.slash.phylactery = function(rest) local ok, msg = pcall(G.phylBox, rest); if not ok then return say(error, msg, 0) end return "phylactery" end
G.slash.wraith = function(rest) return say(G.wraithSay, rest) end
G.slash.rally = function() return say(G.setRally) end
G.slash.pact = function(rest)
    local full = tostring(rest or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local word, name = full:match("^(%S*)%s*(.-)$")
    if word:lower() == "accept" then return say(G.pactAccept, name) end
    if word:lower() == "break" then return say(G.pactBreak) end
    if word == "" then G.openView("myrecord"); return "pact" end
    return say(G.pactOffer, full)
end
G.slash.warden = function(rest) return say(G.wardenCmd, rest) end
G.slash.wardens = G.slash.warden
G.slash.watch = function(rest) return say(G.watchCmd, rest) end
G.slash.lure = function(rest) return say(G.lureCmd, rest) end
G.slash.rite = function(rest) return say(G.riteCmd, rest) end
G.slash.rites = G.slash.rite
G.slash.whispers = function(rest) return say(G.whisperCmd, rest) end
G.slash.whisper = G.slash.whispers
G.slash.omens = function(rest) return say(G.omenCmd, rest) end
G.slash.omen = G.slash.omens
G.slash.oracle = function(rest) return say(G.oracleCmd, rest) end
G.slash.draft = function(rest) return say(G.draftCmd, rest) end
G.slash.saga = function(rest) return say(G.sagaCmd, rest) end
G.slash.games = function() return say(G.oracleCmd, "") end
G.slash.groupquests = function(rest) return say(G.questCmd, rest) end
G.slash.gq = G.slash.groupquests
G.slash.undo = function() return say(G.undoNow) end
G.slash.more = function() return say(G.floodMore) end
G.slash.eight = function(rest) return say(G.eightCmd, rest) end
G.slash.palette = function(rest) return say(G.paletteCmd, rest) end
G.slash.killtest = function(rest) return say(G.killTestCmd, rest) end
G.slash.gametest = function(rest) return say(G.gameTestCmd, rest) end
G.slash.coming = function(rest) return say(G.imComing, rest) end
G.slash.battle = function(rest) return say(G.battleCmd, rest) end
G.slash.seat = function(rest) return say(G.seatCmd, rest) end
G.slash.sermon = function(rest) return say(G.sermonCmd, rest) end
G.slash.helped = function() return say(G.helpedClick) end
G.slash.interested = function(rest) return say(G.talkCmd, rest) end
G.slash.avoid = function(rest) return say(G.avoidCmd, rest) end
G.slash.totals = function(rest) return say(G.tallyCmd, rest) end
G.slash.spare = function(rest) return say(G.mercyCmd, rest) end
G.slash.capped = function(rest) return say(G.capCmd, rest) end
G.slash.call = function(rest) return say(G.leadCmd, rest) end
G.slash.bringme = function(rest) return say(G.bmCmd, rest) end
G.slash.job = function(rest) return say(G.jobCmd, rest) end
G.slash.jobs = function(rest) return say(G.jobsCmd, rest) end
G.slash.loot = function(rest) return say(G.ltCmd, rest) end
G.slash.deep = function() return say(function() assert(G.lnOn(), "One person deep is for Inner Council"); G.openView("rosterbook"); return G.bookSet("deep") end) end
G.slash.pvpcards = function(rest) return say(G.vwCmd, rest) end
G.slash.queue = function(rest) return say(G.qpCmd, rest) end
G.slash.quickbounty = function() _G.UDLBlackLedger_QuickBounty(); return "quickbounty" end
G.slash.track = function(rest) return say(G.trackCmd, rest) end
G.slash.blind = function(rest) return say(G.rdCmd, rest) end
G.slash.rise = function(rest) return say(G.riseCmd, rest) end
G.slash.strike = function(rest) return say(G.skCmd, rest) end
G.slash.runswith = function(rest) return say(G.coCmd, rest) end
G.slash.stay = function(rest) return say(G.stayPick, rest) end
G.slash.unfinished = function(rest) return say(G.unCmd, rest) end
G.slash.fill = function(rest) return say(G.fillCmd, rest) end
G.slash.gather = function(rest) return say(G.gatherCmd, rest) end
G.slash.likely = function() return say(G.likelyTell) end
G.slash.pace = function(rest) if tostring(rest or ""):match("%S") then return say(G.pacePick, rest) end return say(function() G.groupAsk("pace", true); return "Pick your pace" end) end
G.slash.first = function(rest)
    -- 0.256.0 (Decide 233): /bl first steps opens First Steps. /bl first here and /bl first role are as before.
    if tostring(rest or ""):lower():match("^%s*steps%s*$") then return G.nameOpen("firststeps") end
    return say(G.firstTick, tostring(rest or ""):lower():find("role", 1, true) and "role" or "here") end
G.slash.wipe = function(rest)
    local trimmed = tostring(rest or ""):match("^%s*(.-)%s*$")
    if trimmed ~= "" then return say(G.wipeVote, trimmed) end
    return say(function() G.groupAsk("wipe", true); return "Pick one answer" end)
end
G.slash.speed = function(rest) return say(G.speedCmd, rest) end
G.slash.icon = function(rest) return say(G.iconCmd, rest) end
G.slash.look = function(rest) return say(G.lookCmd, rest) end
G.slash.alert = function(rest) return say(G.alertCmd, rest) end
G.slash.banner = function(rest) return say(G.bfCmd, "banner", rest) end
G.slash.layer = function(rest) return say(G.bfCmd, "layer", rest) end
G.slash.camp = function(rest) return say(G.bfCmd, "camp", rest) end
G.slash.ghost = function(rest) return say(G.gtCmd, "ghost", rest) end
G.slash.replay = function(rest) return say(G.gtCmd, "replay", rest) end
G.slash.voice = function(rest) return say(G.vcCmd, "voice", rest) end
G.slash.streamer = function(rest) return say(G.vcCmd, "streamer", rest) end
G.slash.splash = function(rest) return say(G.mkCmd, "splash", rest) end
G.slash.card = function(rest) return say(G.mkCmd, "card", rest) end
G.slash.mark = function(rest) return say(G.mkCmd, "mark", rest) end
BINDING_NAME_UDLBLACKLEDGER_STREAMER = "Streamer mode on or off"
function UDLBlackLedger_Streamer()
    if not G.guildOK() then return end
    if G.playFacts then pcall(G.actionSeen, "streamStart") end
    G.slash.streamer("")
    if G.playFacts then pcall(G.actionSeen, "stream") end
end
G.slash.lastword = function(rest) return say(G.pfCmd, "lastword", rest) end
G.slash.oath = function(rest) return say(G.pfCmd, "oath", rest) end
G.slash.match = function(rest) return say(G.pfCmd, "match", rest) end
G.slash.now = function(rest) return say(G.ezCmd, "now", rest) end
-- 0.253.0: which version this is, for a member who reports a fault.
G.slash.version = function() say(function() return "Version " .. (G.myVersion or "unknown") end) return "version" end
G.slash.tour = function(rest) return say(G.ezCmd, "tour", rest) end
G.slash.link = function(rest) return say(G.ezCmd, "link", rest) end
G.slash.shop = function(rest) return say(G.ezCmd, "shop", rest) end
G.slash.rare = function(rest) return say(G.muCmd, "rare", rest) end
G.slash.premade = function(rest) return say(G.muCmd, "premade", rest) end
G.slash.bloodmoon = function(rest) return say(G.muCmd, "bloodmoon", rest) end
G.slash.catchup = function(rest) return say(G.muCmd, "catchup", rest) end
G.slash.keys = function(rest) return say(G.kyCmd, rest) end
G.slash.attunements = G.slash.keys
G.slash.briefing = function(rest) return say(G.kyCmd, "briefing " .. tostring(rest or "")) end
G.slash.ready = function() return say(G.kyCmd, "ready") end
G.slash.bonedeck = G.slash.rite
G.slash.guide = function(rest) if not UDLBlackLedgerFrame:IsShown() then SlashCmdList.UDLBLACKLEDGER() end G.openGuide(nil, tostring(rest or ""):find("pve") and "pve" or "pvp"); return "guide" end
BINDING_NAME_UDLBLACKLEDGER_LUREBITE = "The Lure: call the bite"
function UDLBlackLedger_LureBite() if not G.guildOK() then return end G.slash.lure("bite") end
BINDING_NAME_UDLBLACKLEDGER_WRAITH = "Send what your Wraith sees to the guild"
function UDLBlackLedger_WraithWord() if not G.guildOK() then return end G.slash.wraith("") end
G.slash.duels = function() G.openView("duels"); return "duels" end
G.slash.chronicle = function() G.openView("warchronicle"); return "warchronicle" end
-- 0.105.0: the one search. /bl search bank
G.slash.search = function(rest) G.searchOpen(rest); return "search" end
G.slash.find = G.slash.search
-- 0.106.0: the one layout mode. /bl layout, /bl layout done, /bl layout undo
-- 0.243.0: the command opens the choices of the look.
G.slash.skin = function()
    G.openView("settings"); G.settingsGoto("Colors and shape")
    return "skin"
end
G.slash.layout = function(rest)
    rest = tostring(rest or "")
    if rest:find("undo") then G.layoutUndo()
    elseif rest:find("done") or (G.layoutOn and rest == "") then G.layoutDone()
    else G.layoutStart() end
    return "layout"
end
BINDING_NAME_UDLBLACKLEDGER_LAYOUT = "Layout mode: place every tracker"
function UDLBlackLedger_Layout()
    if not G.guildOK() then return end
    local off = G.slashOff and G.slashOff("layout")
    if off then print("|cffbb9a6eBlack Ledger:|r " .. off) return end
    G.slash.layout("")
end
BINDING_NAME_UDLBLACKLEDGER_WARROOM = "Open the War Room"
function UDLBlackLedger_OpenWarRoom()
    if not G.guildOK() then return end
    local off = G.slashOff and G.slashOff("warroom")
    if off then print("|cffbb9a6eBlack Ledger:|r " .. off) return end
    G.openView("warroom")
    if G.playFacts then pcall(G.actionSeen, "war") end
end

-- An entry in the game's own options (Esc, Options, AddOns) that opens the Black Ledger's Settings.
do
    local options = CreateFrame("Frame", "UDLBlackLedgerOptions", UIParent)
    if G.stRegister then G.stRegister(options) end
    options.name = "Black Ledger"
    options:Hide()
    local title = options:CreateFontString(nil, "OVERLAY", "UDLFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("The Black Ledger")
    local note = options:CreateFontString(nil, "OVERLAY", "UDLFontHighlight")
    note:SetPoint("TOPLEFT", 16, -44)
    note:SetText("Every option is in the Black Ledger's own Settings: the window, the look, trackers, alerts and notices.")
    local open = CreateFrame("Button", nil, options, "UIPanelButtonTemplate")
    open:SetSize(220, 28)
    open:SetPoint("TOPLEFT", 16, -72)
    open:SetText("Open Black Ledger Settings")
    open:SetScript("OnClick", function()
        if SettingsPanel and SettingsPanel.Hide then pcall(SettingsPanel.Hide, SettingsPanel) end
        if InterfaceOptionsFrame and InterfaceOptionsFrame.Hide then pcall(InterfaceOptionsFrame.Hide, InterfaceOptionsFrame) end
        G.openView("settings")
    end)
    pcall(function()
        if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
            Settings.RegisterAddOnCategory(Settings.RegisterCanvasLayoutCategory(options, "Black Ledger"))
        elseif InterfaceOptions_AddCategory then
            InterfaceOptions_AddCategory(options)
        end
    end)
end

-- The PvE build: commands and samples (0.181.0).
G.slash.raidloot = function(rest) local ok, msg = G.pveDo(G.rlCmd, rest) return ok and (msg ~= "" and msg or "raidloot") or nil end
ns.addTest({key = "raidloot", about = "Raid loot rules: an item up with two rolls, and a line of the loot book", run = function()
    if G.rl and not G.rl.done and not G.rl.sample then
        return "A raid loot roll is already active"
    end
    local up = G.rlNew(1, "srb", "Sample Blade", nil, "EV-sample", "Morth", true)
    if up then up.sample = true end
    G.pveBox({key = "raiditem", title = "Sample Blade", line = "Loot rule: Soft Reserve with bonus", rows = function()
        return {{text = "You reserved it. Roll now"}, {buttons = {{"Roll", function() return "Sample: you rolled 64" end}, {"Pass", function() return "Sample: you pass" end, true}}},
            {text = "Morth: rolled 71 and 10 bonus"}, {text = "Vigil: rolled 64"}}
    end})
    G.alert("raidgiven", "Sample: Morth should get Sample Blade: Reserved it, rolled 71 and 10 bonus", {force = true})
    C_Timer.After(20, function()
        if G.rl == up then
            G.rl = nil
            G.boxHide("raiditem")
        elseif not G.rl or G.rl.done or G.rl.sample then
            G.boxHide("raiditem")
        end
    end)
    return "The item box shows a sample for 20 seconds"
end})
-- Raid planning (0.182.0).
local function told(fn, rest, word) local ok, msg = G.pveDo(fn, rest) return ok and (msg ~= "" and msg or word) or nil end
G.slash.raidplan = function(rest) return told(G.rpCmd, rest, "raidplan") end
G.slash.missed = function(rest) return told(G.msCmd, rest, "missed") end
ns.addTest({key = "missed", about = "What you missed: the window at login, with three sample lines", run = function()
    local was = ns.panelEnv.db.ui.missedLast
    G.msShow({"Bosses down: Onyxia in Onyxia's Lair", "Learned: Stand to the side when it breathes (Onyxia's Lair)", "Next raid: Barrow Deeps, 2027-01-08 20:00"})
    ns.panelEnv.db.ui.missedLast = was
    return "The window shows three sample lines"
end})
ns.addTest({key = "raidbuddy", about = "Raid buddy: a first raider asks you. Nothing is sent", run = function()
    G.alert("raidbuddy", "Sample: Bone goes on a first raid and asks you to be their buddy", {force = true})
    G.pveBox({key = "buddyask", title = "Bone asks for a raid buddy", line = "Sample raid", rows = function()
        return {{text = "Their first raid. You answer their questions"}, {buttons = {{"Yes", function() return "This is a sample. Nobody is told" end, true}, {"Not this time", function() return "This is a sample. Nobody is told" end, true}}}}
    end})
    return "The box shows a sample. Nothing is sent"
end})
-- Ready for the raid (0.183.0).
G.slash.bossplan = function(rest) local ok, msg = G.pveDo(G.rrCmd, rest) return ok and msg or nil end
ns.addTest({key = "bossjob", about = "Boss jobs: your job on the next boss, as it shows in a raid", run = function()
    G.alert("bossjob", "Sample: Onyxia next. Your job: Interrupt", {force = true})
    return "A sample job shows large. Nothing is sent"
end})
ns.addTest({key = "lastpull", about = "Last pull: the warning that one more pull fits", run = function()
    G.alert("lastpull", "Sample: One more pull fits. The raid ends at 23:00, and here a pull takes about 4 minutes", {force = true})
    return "A sample warning shows. Nothing is sent"
end})
-- Boss knowledge (0.184.0).
G.bbOldDungeonBoss = G.onDungeonBoss
function G.onDungeonBoss(name) pcall(G.bbKill, name); return G.bbOldDungeonBoss(name) end
G.bbOldDied = G.onDied
function G.onDied() pcall(G.bbDied); return G.bbOldDied() end
G.bbOldReach = G.kyReach
function G.kyReach(name) pcall(G.bbReach, name); return G.bbOldReach(name) end
G.bbOldPullEnd = G.rrPullEnd
function G.rrPullEnd(boss, won) pcall(G.bbPullEnd, boss, won); return G.bbOldPullEnd(boss, won) end
G.bbOldWipe = G.wipeNow
function G.wipeNow() local r = G.bbOldWipe(); pcall(G.bbWipe); return r end
G.bbOldReport = G.wipeReport
function G.wipeReport(b) pcall(G.bbWrong, b); return G.bbOldReport(b) end
G.bbOldExtra = G.runExtra
function G.runExtra(out, max) pcall(G.bbExtra, out, max) end
G.bbOldKyRows = G.kyRunRows
function G.kyRunRows(rows, go) pcall(G.bbRunRows, rows, go); return G.bbOldKyRows(rows, go) end
-- Search finds every place with boss cards, raids too.
G.bbOldFind = ns.findExtra
function ns.findExtra(d)
    local items = G.bbOldFind(d)
    if G.featureOn("briefings") then for name in pairs(ns.BRIEFINGS) do if not ns.DUNGEON_BOSSES[name] then items[#items+1] = {text = name, label = name .. ": bosses and briefings", kind = "Dungeon", key = name} end end end
    return items
end
for _, word in ipairs({"cards", "quiz", "notebook"}) do
    G.slash[word] = function(rest) local ok, msg = G.pveDo(G.bbCmd, word, rest) return ok and msg or nil end
end
ns.addTest({key = "bossnote", about = "Boss notebook: the alert after your first kill of a boss", run = function()
    G.alert("bossnote", "Sample: Mr. Smite is down. Add one line to the notebook", {force = true})
    return "A sample alert shows. Nothing is written"
end})
ns.addTest({key = "bossquiz", about = "Boss quiz: three questions about Mr. Smite", run = function()
    G.bbQuizBox("Deadmines", "Mr. Smite")
    return "The quiz is open. It pays as always, once for this boss"
end})
-- Between pulls (0.185.0).
G.bpOldStart = G.rrPullStart
function G.rrPullStart(boss)
    local r = G.bpOldStart(boss)
    G.bpHeard = true
    pcall(G.bpPullStart, boss)
    return r
end
G.bpOldEnd = G.rrPullEnd
function G.rrPullEnd(boss, won)
    local r = G.bpOldEnd(boss, won)
    if G.practice then return r end
    if G.bpHeard then G.gameNote("bossevents", true) end
    G.bpHeard = nil
    local okWon = G.readable(won) and (won == 1 or won == true) or false
    if G.bpPull and G.bpPull.game then pcall(G.bpPullEnd, okWon) end
    return r
end
-- What went wrong waits when the same wipe is about to ask What now too.
G.bpOldWipe = G.wipeNow
function G.wipeNow()
    local b = G.groupBook()
    local w = b.wipes[#b.wipes]
    if w and w.joined and time() - w.at < 60 then return end
    if #G.groupMates() >= ns.WIPE_VOTES - 1 and G.bpWaits() then
        b.wipes[#b.wipes+1] = {at = time(), votes = {}}
        G.groupDraw()
        return
    end
    return G.bpOldWipe()
end
-- The healer's button stands under the calls.
G.bpOldRows = G.leadRows
function G.leadRows()
    local out = G.bpOldRows()
    if G.leadSample then return out end
    local row = not G.bpInside() and G.bpHoldRow("hold:")
    if row then out[#out+1] = row end
    return out
end
G.bpOldLine = G.leadLine
function G.leadLine(what)
    if what == "hold:" then return G.bpHold() end
    return G.bpOldLine(what)
end
G.bpOldTest = G.gameTestCmd
function G.gameTestCmd(rest)
    if not G.featureOn("gametests") then return "In-game tests is off in Settings, Feature switches." end
    if tostring(rest or ""):lower():match("^%s*(%S*)") == "pulls" then return G.bpTestCmd() end
    return G.bpOldTest(rest)
end
G.slash.hold = function() local ok, msg = G.pveDo(G.bpHold) return ok and msg or nil end
-- Look up both directions. An unassigned or unreadable key proves nothing.
function G.keySeen(id, arg, msg)
    local db, frame = G.state(), ns.panelEnv.frame
    if G.practice or G.measuring or not db then return end
    local f = G.playFacts
    local page = id == 890 and db.ui.pins[arg]
    if id == 890 then
        if not msg then f.pinSlot = nil end
        if not page or (msg and f.pinSlot ~= arg) then return end
    end
    local name = "UDLBLACKLEDGER_" .. (id == 523 and "QUICKBOUNTY" or id == 557 and "HOLD" or "PIN" .. arg)
    local key = GetBindingKey(name)
    if not G.readable(key) or type(key) ~= "string" or key == "" then return end
    local resolved = GetBindingAction(key)
    if not G.readable(resolved) then return end
    local binding = resolved == name and 1 or 2
    local function save(second, third)
        f.actions = f.actions or {}
        local row = f.actions[id]
        f.actions[id] = {(row and row[1] or 0)+1, binding, second and 1 or 2, third}
    end
    if id == 523 then
        local targeted = UnitExists("target")
        if G.readable(targeted) and targeted == false then save(arg and msg == "Target an enemy player first") end
    elseif id == 557 then
        local grouped = IsInGroup()
        if G.readable(grouped) and grouped == false and G.bpOn("holdpull") then
            save(not arg and (msg == "Join a group first" or msg == "This key is for healers. Your usual role is in Settings, Your dungeon group"))
        end
    else
        for t,tab in ipairs(G.TABS) do
            for i,k in ipairs(tab.cards or {}) do
                if k == page then
                    if not msg then
                        if not G.canReach(page) or G.starterShut(page) then return end
                        f.pinSlot, f.pinTab, f.pinCard, f.pinBound = arg, t, i, binding
                        f.pinOpened = frame:IsShown() and G.nav.view == page and 1 or 2
                    elseif G.nav.view == "settings" and msg:IsVisible() then
                        f.pinSlot = nil
                        if f.pinTab == t and f.pinCard == i and binding == f.pinBound then
                            local text = msg:GetText()
                            if G.readable(text) then save(f.pinOpened == 1, text == (G.titles[page] or page) .. ". Key: " .. key and 1 or 2) end
                        end
                    end
                    return
                end
            end
        end
    end
end
function _G.UDLBlackLedger_Hold()
    if not G.guildOK() then return end
    local ok, msg = G.pveDo(G.bpHold)
    if G.playFacts then pcall(G.keySeen, 557, ok, msg) end
end
_G.BINDING_NAME_UDLBLACKLEDGER_HOLD = "Hold the pull, for healers. Press again to let go"
ns.addTest({key = "hold", about = "Hold the pull: the large HOLD as a tank sees it, for 6 seconds", run = function()
    G.bpSampleUntil = time() + 6
    G.bpHoldDraw()
    G.alert("hold", "Sample: Hold the pull: Ashgrave is not ready", {force = true})
    C_Timer.After(6, function() G.bpDraw() end)
    return "A sample HOLD shows. Nothing is sent"
end})
ns.addTest({key = "breather", about = "Wipe breather: the alert when the group is asked what now", run = function()
    G.alert("breather", "Sample: 5 wipes on Onyxia. What now?", {force = true})
    return "A sample alert shows. Nothing is sent"
end})
-- Reasons to go back (0.186.0).
G.oldRsRunRows = G.questRunRows
function G.questRunRows(rows, go)
    -- Inside, what this run needs stands first.
    local inside = G.instanceKind() ~= nil
    if not inside then pcall(G.rsRunRows, rows, go) end
    G.oldRsRunRows(rows, go)
    if inside then pcall(G.rsRunRows, rows, go) end
    pcall(G.rsMasteryRows, rows, go)
end
G.oldRsRunEvent = G.onRunEvent
function G.onRunEvent(event, a, ...)
    G.oldRsRunEvent(event, a, ...)
    if event == "CHAT_MSG_LOOT" and G.readable(a) and ns.lootFromMessage(a) then pcall(G.rsGot, ns.itemFrom(a)) end
end
G.oldRsDungeonBoss = G.onDungeonBoss
function G.onDungeonBoss(name)
    pcall(G.rsBoss, name)
    return G.oldRsDungeonBoss(name)
end
G.oldRsFinishRun = G.finishRun
function G.finishRun()
    local d = G.state()
    local r = d and ns.runs(d)
    local a, last = r and r.active, r and r.list[1]
    G.oldRsFinishRun()
    if a and r.list[1] ~= last and G.rsOn("wantedgear") then pcall(G.rsRunOver, a) end
end
-- The group's box has a button more to hold: the fifth loot rule.
G.oldRsGroupFrame = G.groupFrameMake
function G.groupFrameMake()
    if G.groupFrame then return G.groupFrame end
    local f = G.oldRsGroupFrame()
    for _ = 1, 2 do
        local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        b:SetHeight(20)
        b:SetScript("OnClick", f.buttons[1]:GetScript("OnClick"))
        b:Hide()
        f.buttons[#f.buttons+1] = b
    end
    return f
end
G.oldRsLtShow = G.ltShow
function G.ltShow(seconds, rule)
    local f = G.oldRsLtShow(seconds, rule)
    if f then pcall(G.rsRollBar, f, rule) end
    return f
end
G.oldRsLtRule = G.ltRule
function G.ltRule(i)
    if (type(i) == "string" and ns.lootFind(i) or i) == ns.WAIT_RULE then assert(G.rsOn("wantedgear"), G.pveOffLine("wantedgear")) end
    return G.oldRsLtRule(i)
end
G.oldRsShopSend = G.shopSend
function G.shopSend()
    local msg = G.oldRsShopSend()
    local n = #G.rsFound()
    return n > 0 and ("%s. Guildmates can use %s in your bags: /bl shop who"):format(tostring(msg), ns.plural(n, "item")) or msg
end
G.oldRsEzCmd = G.ezCmd
function G.ezCmd(word, rest)
    if word == "shop" and tostring(rest or ""):lower():match("^%s*who%s*$") then
        G.rsWhoBox()
        return "Who can use this: " .. ns.plural(#G.rsFound(), "item") .. " in your bags"
    end
    return G.oldRsEzCmd(word, rest)
end
do
    local function told(fn, rest, word) local ok, msg = G.pveDo(fn, rest) return ok and (msg ~= "" and msg or word) or nil end
    G.slash.want = function(rest) return told(G.rsWantCmd, rest, "want") end
end
ns.addTest({key = "wantedgear", about = "Wanted gear: the rule and the longest waits beside a roll, and the alert when you get an item", run = function()
    local f = G.ltBarMake()
    f.text:SetText("Loot: " .. ns.LOOT_RULES[ns.WAIT_RULE].line .. "\nSample Blade: Bone 6 runs, Morth 2 runs")
    f:SetSize(math.max(180, (tonumber((f.text:GetStringWidth())) or 200) + 24), 39)
    f:ClearAllPoints()
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
    pcall(G.lookPanel, f, f.bg)
    f:Show()
    G.ltUntil = time() + 20
    G.alert("wantgot", "Sample: You have Sample Blade after 6 runs. It is off your Wanted gear", {force = true})
    return "A sample stands on your screen for 20 seconds. Your own list is untouched"
end})
ns.addTest({key = "helpinghand", about = "Helping hand: the alert for helping, for being helped, and the weekly thanks", run = function()
    G.alert("helping", "Sample: You helped Bone finish Deadmines. 5 Souls", {force = true})
    G.alert("helping", "Sample: Morth had no reason to run Deadmines and came for you", {force = true})
    G.alert("helpers", "Sample: Last week's best helpers: Morth 5, Bone 3. The guild thanks them", {force = true})
    return "Three samples. No Souls are paid"
end})
ns.addTest({key = "mastery", about = "Dungeon mastery: the alert when a dungeon reaches a new rank", run = function()
    G.alert("mastery", "Sample: Dungeon mastery: Deadmines is now Skull, 5 clears", {force = true})
    return "A sample. The guild's clears are untouched"
end})

-- Better groups (0.187.0, Crew.lua and PanelCrew.lua).
do
    local env = ns.panelEnv
    local place = {}
    for i, b in ipairs({{ns.PICK_KEY, "Dungeon vote", "cwPickBox"}, {"rolecall", "Tank or heal", "cwRoleBox"}, {"learnrun", "Learn a role", "cwLearnBox"}, {"rolecall", "Run as a pair", "cwPairBox"}}) do
        place[i] = env.action(env.views.lfg, (i - 1) * 124, 120, b[2], function() G[b[3]]() end, 96)
        place[i].cwKey = b[1]
    end
    G.cwButtons = place
    local function told(what) return function(rest) local ok, msg = G.pveDo(G.cwCmd, what, rest) return ok and (msg or what) or nil end end
    for _, w in ipairs({"tonight", "rolecall", "goodpair", "learnrun", "staygo", "wordthanks"}) do G.slash[w] = G.slash[w] or told(w) end
end
G.oldCwLfg = G.refreshLfg
function G.refreshLfg() G.oldCwLfg(); G.cwScreen(); G.lfgModern() end
G.oldCwCapRows = G.capRows
function G.capRows(max)
    local out = G.oldCwCapRows(max)
    local ok, more = pcall(G.cwLfgRows, max - #out)
    for _, r in ipairs(ok and more or {}) do out[#out+1] = r end
    return out
end
G.oldCwCapClick = G.capLineClick
function G.capLineClick(what) return G.cwLfgClick(what) or G.oldCwCapClick(what) end
-- The last boss of a learning run, and the run that is over.
G.oldCwBossDown = G.groupBossDown
function G.groupBossDown(name) G.oldCwBossDown(name); pcall(G.cwLearnDone, name) end
G.oldCwRunOver = G.rpRunOver
function G.rpRunOver(recap) pcall(G.cwRunOver, recap); return G.oldCwRunOver(recap) end
-- Thanks of Daily tasks, counted by kind.
G.oldCwSocial = ns.receiveSocial
function ns.receiveSocial(d, json, record, sender, who, list, now)
    local kind, what = G.oldCwSocial(d, json, record, sender, who, list, now)
    if kind == "thanks" and d == ns.pveDb() then pcall(G.cwThanked, sender, record.reason) end
    return kind, what
end
G.oldCwRosterDetail = ns.rosterDetail
function ns.rosterDetail(row)
    local more, d = G.oldCwRosterDetail(row), ns.pveDb()
    local line = d and G.cwOn("wordthanks") and ns.thanksLine(d, row.name)
    if line then more[#more+1] = line end
    return more
end
-- Raid fill-ins, for a dungeon.
function ns.fillExtra(place) return G.cwNextBoss(place), G.cwLeader() end
G.oldCwFillLeads = G.fillLeads
function G.fillLeads() return G.cwAsking == true or G.oldCwFillLeads() end
G.oldCwFillPlace = G.fillPlace
function G.fillPlace()
    if G.practice and G.practice.fillPlace then return G.oldCwFillPlace() end
    return G.cwDungeonRun() or G.oldCwFillPlace()
end
G.oldCwFillWho = G.fillWho
function G.fillWho() return G.cwFillWho(G.oldCwFillWho) end
G.oldCwFillAsk = G.fillAsk
function G.fillAsk() return G.cwFillAsk(G.oldCwFillAsk) end
G.oldCwFillOpen = G.fillOpen
function G.fillOpen(place, role)
    place = place or G.fillPlace()
    if place and ns.fillDungeon(place) then return G.cwAsLead(G.oldCwFillOpen, place, role) end
    return G.oldCwFillOpen(place, role)
end
G.oldCwFillInvite = G.fillInvite
function G.fillInvite(name)
    assert(not G.cwFillIsDungeon() or G.practice or G.oldCwFillLeads(), "Your group's leader invites, and was told too")
    return G.oldCwFillInvite(name)
end
G.oldCwFillAccept = G.fillAccept
function G.fillAccept(by)
    local a = ns.fillBook(ns.pveDb()).asks[tostring(by or ""):lower()]
    local msg = G.oldCwFillAccept(by)
    if a and a.lead and not ns.sameName(a.lead, a.by) and not G.practice then
        local r = ns.decode(ns.buildFill(ns.shortName(ns.panelEnv.me), "yes", a.place, a.role, a.id, G.serverNow()))
        r.lead = true
        ns.panelEnv.courier.post(ns.toJson(r), {[a.lead] = true}, "Dungeon fill-in answer")
    end
    return msg
end
G.oldCwFillNote = G.fillAskNote
function G.fillAskNote(a) return a.next and ns.fillAbout(a.next, a.from, a.to) or G.oldCwFillNote(a) end
G.oldCwFillRows = G.fillRows
function G.fillRows(out, max)
    local from = #out + 1
    G.oldCwFillRows(out, max)
    pcall(G.cwFillRows, out, max, from)
    return out
end
ns.addTest({key = "bettergroups", about = "Better groups: sample lines on the Looking for group tracker for 20 seconds. Nothing is sent", run = function()
    G.cwSample = {{"Stratholme: 3 votes tonight", "gold", "cwpick:", "Vote"}, {"Need healer: level 60", "red", "cwrole:", "Answer"}, {"Bone learns healer in Stratholme", nil, "cwlearn:", "Help"}, {"Good pair: you and Morth", "gold", "cwpair:", "Answer"}}
    G.cwDraw()
    G.alert("tonightpick", "Sample: Bone starts Stratholme, the dungeon you voted for", {force = true})
    G.alert("learnrun", "Sample: Bone learns healer in Stratholme. You have done it: teach them?", {force = true})
    G.alert("goodpair", "Sample: You and Morth finished 3 runs as tank and healer. Be a pair?", {force = true})
    C_Timer.After(20, function() G.cwSample = nil; G.cwDraw() end)
    return "The Looking for group tracker shows samples for 20 seconds. Nothing is sent"
end})
ns.addTest({key = "wordthanks", about = "Word of thanks: the box after a run. Nothing is sent", run = function()
    G.alert("wordthanks", "Sample: Run over: Stratholme. Thank one person who made it better", {force = true})
    G.pveBox({key = "wordthanks", title = "Word of thanks", line = "Sample run. Thank one person. Only they see who sent it", rows = function()
        local out = {}
        for i, n in ipairs({"Bone", "Morth"}) do
            local b = {}
            for j, t in ipairs(ns.THANKS) do b[j] = {t.name, function() return "This is a sample. Nobody is told" end, true} end
            out[i] = {text = n, buttons = b}
        end
        return out
    end})
    return "The box shows a sample. Nothing is sent"
end})
-- With 0.186.0 this switch covers Time to play too, and its line names both.
if ns.TONIGHT and ns.TONIGHT == ns.PICK_KEY then ns.FEATURE_BY[ns.PICK_KEY].line = "Three dungeons to vote on, and what fits the time you have" end
-- Quests and unlocks (0.188.0).
G.oldUlLeft = G.rpLeftRows
function G.rpLeftRows(rows, go)
    pcall(G.ulNightLines, rows, go)
    return G.oldUlLeft(rows, go)
end
G.oldUlRunRows = G.questRunRows
function G.questRunRows(rows, go)
    G.oldUlRunRows(rows, go)
    pcall(G.ulQuestRows, rows, go)
    pcall(G.ulSpelunkRows, rows, go)
end
G.oldUlCal = G.calDetails
function G.calDetails(segs, keepScroll)
    local ok, rows = pcall(G.ulCalRows)
    for i, r in ipairs(ok and rows or {}) do table.insert(segs, math.min(2, #segs) + i, r) end
    return G.oldUlCal(segs, keepScroll)
end
G.ulDrive = ns.panelEnv.action(ns.panelEnv.views.standings, 630, 110, "Reputation", function() return G.pveDo(G.ulDriveBox) and nil end)
G.oldUlStandings = G.refreshStandings
function G.refreshStandings()
    G.oldUlStandings()
    G.ulDrive:SetShown(G.ulOn("repdrive"))
end
G.slash.head = function(rest) local ok, msg = G.pveDo(G.ulHeadCmd, rest) return ok and msg or nil end
G.slash.tier = function() G.pveDo(G.ulTierBox) end
G.slash.spelunker = function() G.pveDo(G.ulSpelunkBox) end
G.slash.attunenight = function() G.pveDo(G.ulNightList) end
G.slash.unlocks = function() G.pveDo(G.ulAddBox) end
ns.addTest({key = "questhelp", about = "Class quest help: a guildmate asks, with the box. Nothing is sent", run = function()
    G.alert("questhelp", "Sample: Morth asks for help with a class quest", {force = true})
    return "A sample ask shows. Nothing is sent"
end})
ns.addTest({key = "headturn", about = "Head turn-in: the warning 15 minutes before", run = function()
    G.alert("headturn", "Sample: Head of Onyxia is turned in at Orgrimmar, 20:00. " .. ns.HEAD_NOTE, {force = true})
    return "A sample warning shows. Nothing is sent"
end})
ns.addTest({key = "repdrive", about = "Reputation drive: Inner Council picked one", run = function()
    G.alert("repdrive", "Sample: Graveth picked Cenarion Circle for the guild. Leaderboard, Reputation: share yours if you need it", {force = true})
    return "A sample alert shows. Nothing is sent"
end})
ns.addTest({key = "dayone", about = "Day one plan: new content opens", run = function()
    G.alert("dayone", "Sample: New content is open. Its first groups are on the Calendar", {force = true})
    return "A sample alert shows. Nothing is sent"
end})
-- World and leveling (0.189.0, Lands.lua). In the panel's own environment, as its screens are.
do local function ldLoad()
setfenv(1, ns.panelEnv)
G.oldLdGuildMap = G.refreshGuildMap
function G.refreshGuildMap()
    local text, link = G.ldCatch("mapDetails", G.oldLdGuildMap)
    G.ldGuildMap(text, link)
end
G.ldZoneButton = action(views.guildmap, 680, 110, "Show zones", function() return G.ldToggleZones() end)
G.ldCampButton = action(views.guildmap, 794, 110, "Mark campfire", function() return G.ldCampToggle() end)
G.oldLdBattlegrounds = G.refreshBattlegrounds
function G.refreshBattlegrounds()
    local text, link = G.ldCatch("bgDetails", G.oldLdBattlegrounds)
    local rows, go = {}, {}
    G.ldBoundRows(rows, go)
    G.ldDraw(G.bgDetails, rows, go, text, link)
end
G.oldLdWhispers = G.refreshWhispers
function G.refreshWhispers()
    local text, link = G.ldCatch("whDetails", G.oldLdWhispers)
    local rows, go = {}, {}
    G.ldQuietRows(rows, go)
    G.ldDraw(G.whDetails, rows, go, text, link)
end
G.oldLdRosterDetail = ns.rosterDetail
function ns.rosterDetail(row)
    local more = G.oldLdRosterDetail(row)
    local line = db and G.ldMatch(row)
    if line then more[#more+1] = line end
    return more
end
G.oldLdMarks = G.crownMarks
function G.crownMarks() return G.ldCampMarks(G.oldLdMarks()) end
-- The splash: the zone for your levels, and on a quiet night three lines of its own.
function G.SP_READ.zoneweek()
    if not G.ldOn("zoneweek") then return nil end
    local w, range = G.ldMyWeek()
    return w and {zone = w.name, levels = ns.rangeText(range), souls = G.soulsOn() and ns.pveNum(db, "zoneSouls") or 0, view = G.spView("guildmap")} or nil
end
function ns.SPLASH_TEXT.zoneweek(d)
    return d.zone and ("Zone of the week: %s, for levels %s%s"):format(d.zone, d.levels, (d.souls or 0) > 0 and (". %s for each quest"):format(ns.plural(d.souls, "Soul")) or "") or nil
end
function G.SP_READ.quiet()
    if not G.ldQuiet() then return nil end
    local list = G.ldAlone()
    return list[1] and {list = list, open = function() G.ldOpen(list[1]) end} or nil
end
function ns.SPLASH_TEXT.quiet(d) return d.list and d.list[1] and "Quiet night: " .. d.list[1].text or nil end
G.oldLdSplashLines = ns.splashLines
function ns.splashLines(ui, info)
    local out = G.oldLdSplashLines(ui, info)
    local list = type(info.quiet) == "table" and info.quiet.list
    for i, line in ipairs(list and out or {}) do
        if line.kind == "quiet" then
            for k = #list, 2, -1 do table.insert(out, i + 1, {text = "Quiet night: " .. list[k].text, kind = "quiet", open = function() G.ldOpen(list[k]) end}) end
            break
        end
    end
    return out
end
G.once(function()
    local f = CreateFrame("Frame")
    for _, ev in ipairs({"QUEST_TURNED_IN", "MAP_EXPLORATION_UPDATED"}) do pcall(f.RegisterEvent, f, ev) end
    f:SetScript("OnEvent", function(_, event, id)
        if event == "MAP_EXPLORATION_UPDATED" then G.ldDirty = true return end
        pcall(G.ldQuestDone, id)
    end)
end)
local function ldSay(word) return function(rest) local ok, msg = G.pveDo(G.ldCmd, word, rest) return ok and msg or nil end end
for _, word in ipairs({"campfire", "zones", "bound", "quiet"}) do G.slash[word] = ldSay(word) end
ns.addTest({key = "chartworld", about = "Chart the world: someone is the first to finish a zone", run = function()
    G.alert("chartfirst", "Sample: Morth is first to finish Ashenvale", {force = true})
    return "A sample line shows. Nothing is sent"
end})
ns.addTest({key = "guildcamp", about = "Guild camp: a guildmate marks a campfire, and the Souls for sitting there", run = function()
    G.alert("guildcamp", "Sample: Morth marked a campfire in Ashenvale. Sit there with a guildmate for a few Souls", {force = true})
    return "A sample line shows. Nothing is sent"
end})
ns.addTest({key = "boundfive", about = "Bound five: the box when a guildmate asks you, and the warning", run = function()
    G.alert("boundahead", "Sample: Morth is 2 levels ahead of Bone, who is level 22", {force = true})
    G.pveBox({key = "boundsample", title = "Bound five", line = "Morth asks you to level together.", rows = function()
        return {{text = "In it now: Morth, level 24. Bone, level 22"}, {buttons = {{"Join", function() return "This is a sample. Nobody is told" end, true}, {"No thanks", function() return "This is a sample. Nobody is told" end, true}}}}
    end})
    return "A sample warning and a sample box show. Nothing is sent"
end})
end ldLoad() end
-- Events and lore (0.190.0).
G.KIND_COLORS["Race night"], G.KIND_COLORS["Guild contest"] = {.52, .80, .62}, {.86, .79, .69}
ns.nightDeed = function(key) return G.ntDeed(key) end
ns.EVENT_PARTS = ns.EVENT_PARTS or {}
for _, name in ipairs({"ntRaceRows", "ntContestRows"}) do table.insert(ns.EVENT_PARTS, name) end
G.oldNtKindNext, G.oldNtSizePress, G.oldNtFormDraw, G.oldNtFields, G.oldNtWhen = G.kindNext, G.huntSizePress, G.huntFormDraw, G.huntFields, G.huntWhen
function G.kindNext()
    repeat G.oldNtKindNext() until not G.ntKindOff(G.ntKind())
    G.ntFormKind()
end
function G.huntSizePress()
    if G.ntKind() == ns.RACE_KIND then G.ntLong = (G.ntLong or 3) % #ns.RACE_LONG + 1; G.ntRedraw()
    elseif G.ntKind() == ns.CONTEST_KIND then G.ntCountBox()
    else return G.oldNtSizePress() end
end
function G.huntFormDraw() G.oldNtFormDraw(); G.ntFormDraw() end
function G.huntFields(when) return G.ntFields(when) or G.oldNtFields(when) end
function G.huntWhen(e) return G.ntWhen(e) or G.oldNtWhen(e) end
-- A dungeon picked for a race keeps the race.
G.oldNtChoose = G.choosePlace
function G.choosePlace(kind, place)
    local race = kind == "Dungeon" and G.ntKind() == ns.RACE_KIND
    G.oldNtChoose(kind, place)
    if race then for i, k in ipairs(ns.EVENT_KINDS) do if k == ns.RACE_KIND then G.kind = i end end G.ntRedraw() end
end
-- Your loot, and whether it came up on a fishing line.
G.oldNtLoot = G.rlLoot
function G.rlLoot(text) pcall(G.ntLoot, text); return G.oldNtLoot(text) end
G.oldNtCast = G.onIntelCast
function G.onIntelCast(unit, a, b) pcall(G.ntCast, unit, a, b); return G.oldNtCast(unit, a, b) end
-- Leaving a run: its boss times are read before the run is closed.
G.oldNtFinish = G.finishRun
function G.finishRun()
    local a = G.ntRunNow()
    if a and G.runSync then G.runSync(a) end
    G.oldNtFinish()
    if a then pcall(G.ntRunOver, a) end
end
-- What Myrkul's whispers hear of, the bingo card hears too.
G.oldNtWhisper, G.oldNtWhisperPaid = G.whisperEvent, G.whisperPaid
function G.whisperEvent(kind, info)
    if kind == "kill" then pcall(G.ntDeed, "openwar") elseif kind == "call" then pcall(G.ntDeed, "call")
    elseif kind == "rite" and type(info) == "table" and type(info.kept) == "table" and #info.kept > 0 then pcall(G.ntDeed, "rite") end
    return G.oldNtWhisper(kind, info)
end
function G.whisperPaid(list) if #list > 0 then pcall(G.ntDeed, "whisper") end return G.oldNtWhisperPaid(list) end
-- The Bone Deck's new cards need the classes and the leader's level.
G.oldNtCtx = G.riteCtx
function G.riteCtx()
    local ctx, a = G.oldNtCtx()
    return G.ntCtx(ctx), a
end
-- The Saga Book shows the Risen Court and the first kills.
G.oldNtSaga, G.oldNtChapter = G.refreshSaga, G.sagaChapter
function G.refreshSaga()
    local mode = G.ntSagaModes()
    if mode == G.NT_COURT or mode == G.NT_FIRST then return G.ntSagaDraw(mode) end
    return G.oldNtSaga()
end
function G.sagaChapter()
    local mode = G.SAGA_MODES[G.sg.mode]
    if G.ntOn("risencourt") and (mode == G.NT_COURT or mode == G.NT_FIRST) and mode then return G.ntSagaChapter(mode) end
    return G.oldNtChapter()
end
G.NT_COURT, G.NT_FIRST = "The Risen Court", "First kills"
G.slash.bingo = function() local ok, msg = G.pveDo(G.ntBingoBox) return not ok and msg or nil end
G.slash.court = function(rest) local ok, msg = G.pveDo(G.ntOpenSaga, tostring(rest):find("first", 1, true) and G.NT_FIRST or G.NT_COURT) return ok and msg or nil end
ns.addTest({key = "racenight", about = "Race night: how the start and a result show", run = function()
    G.alert("racenight", "Sample: Go! The race in The Deadmines has begun", {force = true})
    G.alert("racenight", "Sample: Race: The Deadmines goes to Morth, Vigil: cleared in 28:45", {force = true})
    return "Two sample alerts. Nothing is sent"
end})
ns.addTest({key = "contest", about = "Guild contest: how the start and a result show", run = function()
    G.alert("contest", "Sample: The contest has begun: most fish until 21:00", {force = true})
    return "A sample alert. Nothing is sent"
end})
ns.addTest({key = "bingo", about = "Guild bingo: this week's card, and how a finished line shows", run = function()
    G.pveDo(G.ntBingoBox)
    G.alert("bingo", "Sample: Guild bingo: a line is finished, and you helped. 5 Souls for you", {force = true})
    return "This week's card is open, with a sample alert. Nothing is sent"
end})
ns.addTest({key = "risencourt", about = "The Risen Court: how a raised boss shows, and its page in the Saga Book", run = function()
    G.pveDo(G.ntOpenSaga, G.NT_COURT)
    G.alert("risencourt", "Sample: Bazzalan rises in Ragefire Chasm. Raised by Vigil, Morth, Bone", {force = true})
    return "A sample alert, and the page is open. Nothing is sent"
end})
ns.addTest({key = "addons", about = "Settings, Features: every other addon, whether it runs, and what uses it", run = function()
    G.openTab("settings")
    G.settingsGoto("Other addons")
    return G.addonCheckLine(true):gsub("^%s+", "")
end})
-- Medals, Rise again and Zone trophies (0.192.0, Medals.lua and PanelMedals.lua).
do local function mdLoad()
setfenv(1, ns.panelEnv)   -- as the blocks beside it: /bl medals reads db
G.oldMdPullEnd = G.bpPullEnd
function G.bpPullEnd(won, now)
    local x = G.oldMdPullEnd(won, now)
    if x then pcall(G.mdPull, x, won) end
    return x
end
G.oldMdDungeonBoss = G.onDungeonBoss
function G.onDungeonBoss(name)
    pcall(G.mdBoss, name)
    return G.oldMdDungeonBoss(name)
end
G.oldMdFinishRun = G.finishRun
function G.finishRun()
    local run = db and ns.runs(db).active
    if run and (run.deaths or 0) > 0 then run.mdFell = true end
    pcall(G.mdRunEnds)
    return G.oldMdFinishRun()
end
G.oldMdRareHeard = G.onRareHeard
function G.onRareHeard(name)
    pcall(G.ztCalled, name)
    return G.oldMdRareHeard(name)
end
G.slash.medals = function()
    local ok, msg = G.pveDo(function()
        assert(G.mdOn("medals"), G.pveOffLine("medals"))
        G.openView("souls")
        return ns.medalLine(db)
    end)
    return ok and msg or nil
end
ns.addTest({key = "medals", about = "Medals: a first try, a dungeon with no deaths and a new best", run = function()
    G.alert("medal", "Sample: First try: Baron Rivendare died on the first pull. 3 Souls", {force = true})
    return "A sample banner shows. Nothing is paid"
end})
-- 0.255.0 (Decide 226): a new number for Rise again is in its texts before the screen is drawn again.
G.oldMdSetHeard = G.pveSetHeard
function G.pveSetHeard(info)
    pcall(G.mdSay)
    return G.oldMdSetHeard(info)
end
ns.addTest({key = "riseagain", about = "Rise again: a boss dies after two wipes", run = function()
    local held = math.min(2, ns.pveNum(db, "riseMost")) * ns.pveNum(db, "riseSouls")
    G.alert("riseagain", ("Sample: Baron Rivendare is dead. It held %s for you"):format(ns.plural(held, "Soul")), {force = true})
    return "A sample line shows. Nothing is paid"
end})
ns.addTest({key = "trophies", about = "Zone trophies: every rare in a zone is dead", run = function()
    G.alert("zonetrophy", "Sample: Zone trophy: every rare in Ashenvale is dead. 10 Souls", {force = true})
    return "A sample banner shows. Nothing is paid"
end})
end mdLoad() end

-- 0.193.0: War missions, Trespass and the Match goal.
do local function missionsLoad() setfenv(1, ns.panelEnv)
G.warActs = {}
-- What the addon already counts, told to the missions too: minutes on a ground, sightings and kills.
G.miOldPresence = ns.addPresence
function ns.addPresence(d, who, zone, ...)
    if d == db and not (G.practice and G.practice.acting) then pcall(G.miMinute, zone) end
    return G.miOldPresence(d, who, zone, ...)
end
G.miOldSight = ns.sightMine
function ns.sightMine(d, who, enemy, spot, now)
    local e = G.miOldSight(d, who, enemy, spot, now)
    if e and d == db then pcall(G.miSpot, e.name, e.zone) end
    return e
end
G.miOldKill = G.soulKill
function G.soulKill(victim)
    local tier, gain, lines = G.miOldKill(victim)
    local ok, line = pcall(G.miKill, victim)
    if ok and line and type(lines) == "table" then lines[#lines+1] = line end
    return tier, gain, lines
end
G.mgOldCap = G.capMatch
function G.capMatch(names)
    local who = G.mgOldCap(names)
    local run = who and ns.matchGoal(db).run
    if run then run.cap = true end
    return who
end
G.mgOldJobs = G.jobScreen
function G.jobScreen(rows, go)
    pcall(G.mgScreen, rows, go)
    return G.mgOldJobs(rows, go)
end
G.slash.mission = function(rest) local ok, msg = G.pveDo(G.miCmd, rest) return ok and msg or nil end
G.slash.trespass = function() local ok, msg = G.pveDo(G.tpCmd) return ok and msg or nil end
G.slash.goal = function(rest) local ok, msg = G.pveDo(G.mgCmd, rest) return ok and msg or nil end
ns.addTest({key = "warmission", about = "War missions: how a finished mission shows", run = function()
    G.alert("warmission", "Sample: Mission done: Strike in Arathi Highlands. 10 Souls", {force = true})
    return "A sample alert. Nothing is paid"
end})
ns.addTest({key = "trespass", about = "Trespass: the clock on the War tracker, and how a town shows", run = function()
    local d = {ui = db.ui}
    local t = ns.trespass(d, G.serverNow())
    t.done[1], t.clock = "Stormwind City", {town = "Ironforge", secs = 80, at = G.serverNow()}
    G.tpSample = d
    C_Timer.After(20, function() G.tpSample = nil; if G.drawTracker then pcall(G.drawTracker, "war") end end)
    if G.drawTracker then pcall(G.drawTracker, "war") end
    G.alert("trespass", "Sample: Trespass: you lived in Stormwind City. 1 of 3 towns, 2 Souls", {force = true})
    return "A sample alert, and the War tracker for 20 seconds. Nothing is paid"
end})
ns.addTest({key = "matchgoal", about = "Match goal: how a goal you met shows", run = function()
    G.alert("matchgoal", "Sample: Match goal met: 5 killing blows. 3 Souls", {force = true})
    return "A sample alert. Nothing is paid"
end})
end missionsLoad() end
-- Your own time (0.194.0): what The Reaping and Rested Souls hear and add. Each keeps the one before it.
G.INSTANCE_OK.reaping = true
G.oldReapKill, G.oldReapQuest, G.oldReapBoss, G.oldReapRun, G.oldReapGroup, G.oldReapRare = G.soulKill, G.ldQuestDone, G.onDungeonBoss, G.onRunEvent, G.groupHeard, G.rareSlain
function G.soulKill(victim) pcall(G.reapKill, victim); return G.oldReapKill(victim) end
function G.ldQuestDone(id) pcall(G.reapQuest, id); return G.oldReapQuest(id) end
function G.onDungeonBoss(name) pcall(G.reapBoss, name); return G.oldReapBoss(name) end
function G.onRunEvent(event, ...)
    G.reapGame = event == "ENCOUNTER_END" or event == "BOSS_KILL" or nil
    local ok, err = pcall(G.oldReapRun, event, ...)
    G.reapGame = nil
    if not ok then error(err, 0) end
end
function G.groupHeard(text, sender) return G.reapHeard(text, sender) or G.oldReapGroup(text, sender) end
-- The rare kill check calls this with the rare's name and its map.
function G.rareSlain(name, map, ...)
    pcall(G.reapRare, name)
    if G.oldReapRare then return G.oldReapRare(name, map, ...) end
end
G.oldReapStand, G.oldReapLink = G.ntStand, G.ntStandLink
function G.ntStand(rows) G.oldReapStand(rows); pcall(G.reapStand, rows) end
function G.ntStandLink(line) return G.reapStandLink(line) or G.oldReapLink(line) end
-- What a wager wins is not a payment for a deed: the Phylactery's bonus, a prophecy and a last word.
do
    local pay, claim, game = ns.phylPay, G.lwClaim, G.onGameHeard
    function ns.phylPay(...) return ns.unrested(pay, ...) end
    function G.lwClaim(...) return ns.unrested(claim, ...) end
    function G.onGameHeard(kind, ...) if kind == "game-seal" then return ns.unrested(game, kind, ...) end return game(kind, ...) end
end
-- The splash and the Souls tracker.
function ns.SPLASH_TEXT.rested(d) return ("Rested. Your first %s more Souls"):format((d.hours or 1) == 1 and "hour pays" or d.hours .. " hours pay") end
function ns.SPLASH_TEXT.haul(d) return d.text and "Last haul: " .. d.text or nil end
function G.SP_READ.rested() return G.restSplash() end
function G.SP_READ.haul() return G.haulSplash() end
do
    local split = ns.splashSplit
    function ns.splashSplit(line)
        if line.kind == "rested" then return "Rested", (tostring(line.text):gsub("^Rested%. ", "")) end
        if line.kind == "haulnow" then return tostring(line.text):match("^(.-): (.+)$") end
        return split(line)
    end
    local souls = G.TRACKER_BY.souls
    local only, lines = souls.only, souls.lines
    function souls.only(d) return only(d) or G.restLive() ~= nil end
    function souls.lines(d, ...)
        local out, rest = lines(d, ...), G.restLine()
        if rest then
            local at, held = #out + 1, ns.plural(ns.souls(d).held, "Soul")
            for i, l in ipairs(out) do if l[1] == held then at = i + 1 break end end
            table.insert(out, at, rest)
        end
        return out
    end
end
G.slash.reap = function(rest) local ok, msg = G.pveDo(G.reapCmd, rest) return not ok and msg or nil end
G.slash.haul = function() local ok, msg = G.pveDo(G.haulCmd) return not ok and msg or nil end
ns.addTest({key = "haul", about = "Tonight's haul: what shows while the game counts down to log out", run = function()
    G.spShow({{text = "Tonight's haul", kind = "title"}, {text = "Souls earned: 23 in 1 h 12 min", kind = "haulnow"},
        {text = "Best moment: Samplefoe slain for 9 Souls", kind = "haulnow"}, {text = "Closest goal: The Answered Call, 4 of 5", kind = "haulnow"}})
    return "A sample haul. Nothing is paid"
end})
ns.addTest({key = "reaping", about = "The Reaping: the box, and how a group start and a new best show", run = function()
    G.pveDo(G.reapBox)
    G.alert("reapask", "Sample: Morth starts The Reaping with the group", {force = true})
    G.alert("reaping", "Sample: The Reaping is over: 14 points, a new best. 10 Souls for you", {force = true})
    return "The box is open, with two sample alerts. Nothing is sent"
end})
ns.addTest({key = "restedsouls", about = "Rested Souls: the line of the login splash", run = function()
    G.spShow({{text = "Undead Lords", kind = "title"}, {text = ns.SPLASH_TEXT.rested({}), kind = "rested"}})
    return "The splash shows its line. Nothing is paid"
end})
G.slash.waiting = function() local ok, msg = G.pveDo(G.waitOpen) return ok and msg or nil end
ns.addTest({key = "handsfree", about = "Hands-free: a sample question on Waiting for you", run = function()
    G.handsAdd("handsample", "Sample question", function() print("|cffbb9a6eBlack Ledger:|r this is where its box opens.") return true end, 60)
    return "It waits on the Waiting for you tracker for a minute. /bl waiting opens it"
end})
ns.addTest({key = "fewerclicks", about = "Fewer clicks: what waits for you now, and your last pace and battleground", run = function()
    local db = G.state()
    local rows, b = G.waitRows(), ns.queueBook(db)
    for _, r in ipairs(rows) do print("|cffbb9a6eBlack Ledger:|r " .. r[1]) end
    return ("%s. Last pace: %s. Last battleground: %s"):format(ns.plural(#rows, "line"), ns.PACES[tonumber(db.ui.lastPace) or 0] or "none yet", b.last or "none yet")
end})
-- 0.213.0: each empty box says what to type.
for _, b in ipairs({G.refBoxes[1], G.refBoxes[2], G.refBoxes[3], G.refBoxes[4], _G.UDLBlackLedgerOpReference, _G.UDLBlackLedgerCDeedReference,
    _G.UDLBlackLedgerWitnessReference, _G.UDLBlackLedgerExamReference, _G.UDLBlackLedgerRecruitReference, G.noteRef}) do
    G.boxHint(b, "A link or date to find it later")
end
G.boxHint(G.seasonName, "The season's name"); G.boxHint(G.seasonCount, "Number")
G.boxHint(G.blRecruits, "Name, name"); G.boxHint(G.blShepherd, "A Squire")
G.boxHint(G.bookName, "Member's name"); G.boxHint(G.tipField, "One tip against this class")

-- 0.216.0: what goes in the box, shown while it is empty.
G.boxHint(G.hbFind, "Find in sections"); G.boxHint(G.bookReason, "Why they are banned")
G.boxHint(G.esFrom, "Where you are"); G.boxHint(G.esTo, "Where to"); G.boxHint(G.lfgNote, "Level, role or place")

-- 0.217.0
G.boxHint(G.birthdayField, "Month-day, 03-14"); G.boxHint(G.sgField or G.sgFind, "A name or word")

-- 0.220.0: the boxes with a list, unless one already has a better hint.
for _, p in ipairs(G.pickWait or {}) do G.boxHint(p[1], p[2]) end
G.pickWait = nil
G.boxHint(G.askBox, "Question or answer")
G.boxHint(G.groundPickField, "Three zones, with commas. Empty lists them")
G.boxHint(G.bnField, "A guildmate to draft, or your question")

-- 0.236.0 (idea 237): the code square follows the proof stamp, shown and hidden with it.
G.stampTrackersOld = G.drawTrackers
G.drawTrackers = function(...)
    local a, b = G.stampTrackersOld(...)
    pcall(G.stampSync)
    return a, b
end

-- 0.236.0 (idea 242): Looking for group has a second tab, Asks. Its page is drawn after the group list.
G.needLfgOld = G.refreshLfg
G.refreshLfg = function(...)
    local a, b = G.needLfgOld(...)
    pcall(G.needDraw)
    return a, b
end
G.needCatchOld = G.pveCatchUp
G.pveCatchUp = function(...)
    local a = G.needCatchOld(...)
    pcall(G.needCatchUp)
    return a
end

-- 0.237.0 (ideas 231, 232, 238, 239, 240, 247): each screen draws its new part after itself.
G.peopleRecordOld = G.refreshMyRecord
G.refreshMyRecord = function(...)
    local a, b = G.peopleRecordOld(...)
    pcall(G.peopleRecordDraw)
    return a, b
end
G.peopleHandbookOld = G.refreshHandbook
G.refreshHandbook = function(...)
    local a, b = G.peopleHandbookOld(...)
    pcall(G.peopleHandbook)
    return a, b
end
G.peopleWatchOld = G.refreshWatch
G.refreshWatch = function(...)
    local a, b = G.peopleWatchOld(...)
    pcall(G.watchGate)
    return a, b
end
G.peopleRecruitOld = G.refreshRecruit
G.refreshRecruit = function(...)
    local a, b = G.peopleRecruitOld(...)
    pcall(G.peopleRecruitDraw)
    return a, b
end
G.peopleDetailOld = ns.rosterDetail
ns.rosterDetail = function(row)
    local more = G.peopleDetailOld(row)
    for _, l in ipairs(G.peopleRosterLines(row.name)) do more[#more + 1] = l end
    return more
end
G.peopleWarOld = G.warReceived
G.warReceived = function(kind, reason)
    pcall(G.peopleReceived, kind, reason)
    if G.peopleWarOld then return G.peopleWarOld(kind, reason) end
end
G.peopleCatchOld = G.pveCatchUp
G.pveCatchUp = function(...)
    local a = G.peopleCatchOld(...)
    pcall(G.peopleCatchUp)
    return a
end
G.peopleWhatOld = G.whatDoLines
G.whatDoLines = function(...)
    return G.peopleWhatDo(G.peopleWhatOld(...))
end

-- 0.238.0: comfort and trust (PanelComfort.lua). After every screen, at login, after a match, and on Matchup notes.
G.comfortRedrawOld = G.redraw
G.redraw = function(...)
    local a, b = G.comfortRedrawOld(...)
    pcall(G.comfortDraw)
    pcall(G.figDraw)   -- 0.240.0
    pcall(G.soulsBar)
    return a, b
end
G.comfortLayoutOld = G.layout
G.layout = function(...)
    pcall(G.comfortPages)
    return G.comfortLayoutOld(...)
end
G.comfortSpOld = G.spTick
G.spTick = function()
    -- Once the login page had its turn this costs nothing more.
    if G.breakDone then return G.comfortSpOld() end
    if not G.breakRead then pcall(G.breakBefore) end
    G.comfortSpOld()
    if G.spTried then pcall(G.breakAfter) end
end
G.comfortGameOld = G.onGameTest
G.onGameTest = function(event, ...)
    if event == "PVP_MATCH_COMPLETE" and ns.panelEnv.db and G.instanceKind() == "pvp" then pcall(G.afterNote, GetRealZoneText and GetRealZoneText() or "") end
    return G.comfortGameOld(event, ...)
end
G.comfortMatchOld = G.matchupText
G.matchupText = function(...) return G.afterMatchup(G.comfortMatchOld(...)) end
-- 0.240.0: Battlegrounds: the recent matches as a table, and the foot closed up (PanelPvP.lua).
G.bgLookOld = G.refreshBattlegrounds
function G.refreshBattlegrounds() return G.battlegroundsModern(G.bgLookOld) end

-- Dungeons and raids: pills choose the part shown, and a part is a table on one panel (PanelPvE.lua).
G.runsLookOld = G.refreshRuns
G.refreshRuns = function(...)
    local a, b = G.runsLookOld(...)
    pcall(G.runsLook)
    return a, b
end

-- 0.240.0, step 5: the War Room and Wars (PanelPvP.lua). Wars before the window is laid out, the War Room after.
G.warsLayoutOld = G.layout
G.layout = function(...)
    pcall(G.warsModern)
    local a, b = G.warsLayoutOld(...)
    pcall(G.warroomModern)
    return a, b
end

-- 0.240.0: Enemy intelligence (G.intelModern in PanelPvP.lua). The page text waits for the part the pills chose.
G.intelDetailsOld = G.intelDetails
G.intelDetails = function(text, linker) G.intelRaw = {text, linker} end
G.intelRefreshOld = G.refreshIntel
G.refreshIntel = function()
    G.intelRaw = nil
    local ok, err = pcall(G.intelRefreshOld)
    local ok2, err2 = pcall(G.intelModern)
    -- The page is never left empty: what the screen wrote is shown whole when G.intelModern did not take it.
    if G.intelRaw then local raw = G.intelRaw; G.intelRaw = nil; G.intelDetailsOld(raw[1], raw[2]) end
    if not ok then error(err, 0) end
    if not ok2 then error(err2, 0) end
end

-- 0.241.0, step 6: the Order and Council lists (G.lsDraw, PanelOrder.lua). They stand before the window is laid out.
G.lsRedrawOld = G.redraw
G.redraw = function(...)
    pcall(G.lsRestore)
    return G.lsRedrawOld(...)
end
G.lsLayoutOld = G.layout
G.layout = function(...)
    local ok, why = pcall(G.lsDraw)
    G.lsFault = not ok and why or nil
    return G.lsLayoutOld(...)
end

-- 0.243.0, step 7 of the final look (PanelFloat.lua): Go to anything.
G.refreshFind = G.goDraw
G.goShellOld = G.modernShell
G.modernShell = function(...)
    G.goShellOld(...)
    G.goChip()
end
-- Settings: pages with pills, one panel for a section, sliders and lists. G.settingsFit still sizes the page first.
G.stFitOld = G.settingsFit
G.settingsFit = function()
    for _ = 1, 2 do
        G.stFitOld()
        G.stFit()
        G.stPlace()
        if not G.stTurn then break end
    end
end
G.settingsPlace, G.settingsSideItems, G.settingsMark, G.settingsGoto = G.stPlace, G.stSideItems, G.stMark, G.stGoto
-- The floating pieces.
G.pillRefreshOld = G.refreshMiniBar
G.refreshMiniBar = function(counts)
    counts = counts or G.badgeCounts()
    G.pillRefreshOld(counts)
    pcall(G.pillDraw, counts)
end
do
    local drag = G.miniBar:GetScript("OnDragStart")
    G.miniBar:SetScript("OnDragStart", function(self) if not G.pieceGet("pill", "locked") then drag(self) end end)
end
G.floatAlertOld = G.intelAlert
G.intelAlert = function(...)
    local a = G.floatAlertOld(...)
    pcall(G.enemyDraw)
    if C_Timer then C_Timer.After(ns.ENEMY_SHOWS + 1, function() pcall(G.enemyDraw) end) end
    return a
end
G.floatAutoOld = G.autoProof
G.autoProof = function(questId, why)
    local d = G.state()
    if d and d.ui and d.ui.autoProof == false then
        if not (G.walkedPath and G.walkedPath()) then return end
        return G.proofAsk(questId, why)
    end
    return G.floatAutoOld(questId, why)
end
-- The enemy alert is a piece of its own, so the tracker of that name says nothing.
G.floatIntelOnly = G.TRACKER_BY.intelalert.only
G.TRACKER_BY.intelalert.only = function(...)
    if G.pieceGet("enemy", "show") then return false end
    return G.floatIntelOnly(...)
end
G.floatLookOld = G.lookTracker
G.lookTracker = function(f, alpha)
    G.floatLookOld(f, alpha)
    G.floatTracker(f, alpha)
end
-- These carry time-sensitive notices, including merged alerts.
local urgent = {nearby=true, intelalert=true, wanted=true, pvp=true, proof=true}
function G.trackerSlice()
    local ui = G.trackerUi()
    if not ui then return end
    local i = G.nextTracker or 1
    if i == 1 then
        if G.paletteSync then G.paletteSync() end
        pcall(G.enemyDraw)
        pcall(G.proofAskDraw)
    end
    local from = G.speedClock and G.speedClock()
    G.trackerPass = ui
    for j = i, math.min(i + 4, #G.TRACKERS) do
        pcall(G.drawTracker, G.TRACKERS[j].key)
        i = j + 1
        if from and G.speedClock() - from >= 2 then break end
    end
    G.trackerPass = nil
    G.nextTracker = i <= #G.TRACKERS and i or nil
    if G.nextTracker or G.repeatTrackers then
        if not G.nextTracker then G.repeatTrackers = nil end
        G.queueWork("trackers")
    end
end

function G.queueTracker(key)
    G.dirtyTrackers = G.dirtyTrackers or {}
    G.dirtyTrackers[key] = true
    return G.queueWork("trackerdirty")
end

function G.trackerDirtySlice()
    local dirty = G.dirtyTrackers
    if not dirty or not next(dirty) then return end
    local ui = G.trackerUi()
    if not ui then return end
    local prev = G.trackerPass
    G.trackerPass = prev or ui
    local n = 0
    for key in pairs(dirty) do
        dirty[key] = nil
        pcall(G.drawTracker, key)
        n = n + 1
        if n >= 4 then break end
    end
    G.trackerPass = prev
    if next(dirty) then G.queueWork("trackerdirty") end
end

G.floatDrawOld = G.drawTracker
G.drawTracker = function(key, ...)
    if G.drag and not urgent[key] and G.queueWork("trackers") then return end
    if (G.running == "scans" or G.running == "map") and not urgent[key] and G.queueTracker(key) then return end
    local a = G.floatDrawOld(key, ...)
    if key == "path" then
        pcall(G.floatPath)
        local f = G.trackerFrames and G.trackerFrames.path
        local ui = G.trackerUi and G.trackerUi()
        local s = ui and ui.trackers and ui.trackers.path
        if f and f.mWell and not G.layoutOn then
            local hideFirst = s and type(s.hide) == "table" and s.hide.first and true or false
            local hasAny = (f.mWell and f.mWell:IsShown()) or (f.lines and f.lines[1] and f.lines[1]:IsShown()) or (f.mMarks and f.mMarks[2] and f.mMarks[2]:IsShown())
            if hideFirst or not hasAny then
                f.mWell:Hide()
                if f.mFill then f.mFill:Hide() end
                if f.mPanel then f.mPanel.fit(f.mPanel.paintedAlpha, nil, nil, G.trackerRuleY and G.trackerRuleY(f)) end
            end
        end
    end
    if key == "proof" then pcall(G.stampSync) end
    return a
end
G.floatAllOld = G.drawTrackers
G.drawTrackers = function(...)
    if G.layoutBar then
        if G.proofHiding then G.layoutBar:Hide()
        elseif G.layoutOn then G.layoutBar:Show() end
    end
    if (G.drag or G.running == "scans") and G.queueWork("trackers") then
        local prev = G.trackerPass
        G.trackerPass = prev or G.trackerUi()
        for key in pairs(urgent) do pcall(G.drawTracker, key) end
        G.trackerPass = prev
        pcall(G.stampSync)
        pcall(G.enemyDraw)
        pcall(G.proofAskDraw)
        return
    end
    local a, b = G.floatAllOld(...)
    pcall(G.enemyDraw); pcall(G.proofAskDraw)
    if G.refreshMiniBar then pcall(G.refreshMiniBar) end
    return a, b
end
-- 0.257.0: a run that is over gets its proof (PanelPvE.lua, G.runProofEnd): by itself, or after one click.
G.oldRunProofOver = G.rpRunOver
function G.rpRunOver(recap) pcall(G.runProofEnd, recap); return G.oldRunProofOver(recap) end
for i = 1, 9 do _G["BINDING_NAME_UDLBLACKLEDGER_PIN" .. i] = "Open pinned screen " .. i end
function UDLBlackLedger_Pin(i)
    if not G.guildOK() then return end
    G.pinGo(i)
    if G.playFacts then pcall(G.keySeen, 890, i) end
end
