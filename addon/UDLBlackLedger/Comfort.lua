local addonName, ns = ...
-- The Black Ledger: comfort and trust (0.238.0). Ideas 243, 244, 245, 246 and 248.
-- Nothing here pays Souls or Favor, and nothing here is proof of anything.
local DAY = 86400

ns.addFeature({key = "kindstreaks", name = "Kinder streaks", line = "Whispers and Omens say where your streak and its pause stand", group = "Guild"})
ns.addFeature({key = "ledgerreads", name = "What the Ledger reads", line = "One page in Settings: what it reads, never reads and shares", group = "Guild"})
ns.addFeature({key = "lastheard", name = "Last heard", line = "One small line: when the shared list on a screen last updated", group = "Guild"})
ns.addFeature({key = "backbreak", name = "Back from a break", line = "After 7 days away, one private page at login. Skip closes it", group = "Guild"})
ns.addFeature({key = "afterfight", name = "After the fight", line = "Tap what went well and wrong. The group sees top answers, no names", group = "PvP"})

-- 243 Kinder streaks ---------------------------------------------------------------------------------------------
-- 0.254.0 (owner, Decide 263): how many days one pause covers is Inner Council's to set.
ns.addPveSet({key = "streakpause", name = "Streaks: days for one pause", line = "A second missed day within this many days resets a Devotion or Omen streak",
    choices = {3, 5, 7, 10, 14}, default = ns.STREAK_PAUSE_DAYS})
-- The rule is in Myrkul.lua (ns.streakMiss). These two helpers count missed days for a line of text.
-- last: the day number the streak last grew. today: this day's number.
function ns.streakPaused(streak, last, today)
    streak, last, today = tonumber(streak) or 0, tonumber(last), tonumber(today)
    if streak <= 0 or not last or not today then return 0 end
    return math.max(0, today - last - 1)
end
function ns.streakLine(what, streak, best, last, today)
    local missed = ns.streakPaused(streak, last, today)
    if missed == 0 then return nil end
    return ("%s streak paused at %d. %s missed. It did not reset. Best %d stays on record."):format(what, streak,
        missed == 1 and "1 day" or (missed .. " days"), math.max(tonumber(best) or 0, streak))
end

-- 244 What the Ledger reads --------------------------------------------------------------------------------------
ns.LEDGER_READS = {
    {head = "It reads", lines = {
        "Your character: name, class, level, zone and guild rank.",
        "The guild roster the game shows: names, ranks, notes and who is online.",
        "Your quests, kills, deaths, loot and dungeon bosses, for your own records.",
        "Enemy players near you: nameplates, target, focus and mouseover.",
        "Addon messages from guildmates.",
        "Chat lines, whispers included, to spot calls, quest links and loot.",
        "Your bags and the mailbox window: free slots, and a payment you start.",
        "Screenshots you take for proof: the file name and time only.",
        "Your professions, reputation, raid lockouts and the game's calendar.",
        "Your place on the map, the gear you wear and how worn it is.",
        "Your gold total, only when you pay a bounty: is it enough, and did it leave.",
        "Your own health at a kill, and buffs on you or an enemy, when the game shows them.",
    }},
    {head = "It never reads", lines = {
        "The combat log. It is never opened.",
        "Health, power or auras the game keeps secret in a fight.",
        "Your bank. It never moves gold or items.",
        "The text of your mail.",
        "Anything outside the game: no files, no web, no account details.",
    }},
    {head = "It shares with guildmates", lines = {
        "What you choose to post: events, asks, notices, bounties, tips and answers.",
        "Your Path progress and deed evidence notes, for Knights and Inner Council to judge.",
        "Your map dot and position in shared enemy reports while sharing is on.",
        "Counts and totals for guild goals. A shared record is a claim, never proof.",
        "Nothing is shared in practice mode.",
    }},
    {head = "How it was built", lines = {
        "Written from scratch for the guild. An AI model wrote code as the owner directed.",
        "Other addons were ideas only. None of their code was copied.",
        "It never awards Favor, promotes or moves gold. People do, with three seals.",
        "Every feature has a switch in Settings, Feature switches.",
    }},
}

-- 245 Last heard -------------------------------------------------------------------------------------------------
-- Which shared records each screen shows, by the start of the record's name. Only the time is kept, never who.
ns.HEARD_VIEWS = {
    lfg = {"udl.lfg", "udl.need", "udl.vouch"}, calendar = {"udl.event", "udl.calendar"}, news = {"udl.news"},
    guildnotices = {"udl.guild-notice", "udl.notice"}, polls = {"udl.poll", "udl.vote"}, ask = {"udl.question", "udl.answer"},
    roster = {"udl.hello", "udl.skills", "udl.vouch"}, bounties = {"udl.bounty", "udl.guild-bounty"}, guildmap = {"udl.chart", "udl.zone", "udl.warfront", "udl.warcamp"},
    standings = {"udl.week-stats", "udl.totals", "udl.reap"}, warroom = {"udl.war", "udl.kos", "udl.battle", "udl.after"}, battlegrounds = {"udl.warband", "udl.after"},
    intel = {"udl.tip", "udl.sights", "udl.kos"}, runs = {"udl.raid", "udl.boss", "udl.learn", "udl.run", "udl.ghost", "udl.gather"}, handbook = {"udl.ruling"},
    chronicle = {"udl.chronicle"}, recruitment = {"udl.recruit", "udl.ad-post", "udl.brought"}, blooding = {"udl.blooding"},
    worldpvp = {"udl.call", "udl.war-event", "udl.kos", "udl.mercy"}, wars = {"udl.war-event", "udl.war-declare", "udl.war-truce", "udl.battle", "udl.blacklist"}, warchronicle = {"udl.war-chronicle", "udl.war-event"},
    grounds = {"udl.war-event", "udl.grounds-pick", "udl.presence"}, season = {"udl.war-event", "udl.season-set"}, hunted = {"udl.hunted"},
    warfront = {"udl.warfront"}, duels = {"udl.duel", "udl.tourney"}, souls = {"udl.soul"}, rosterbook = {"udl.roster"},
}
function ns.heard(db)
    db.heard = type(db.heard) == "table" and db.heard or {}
    return db.heard
end
-- A record from a guildmate was taken: note the time under its name.
function ns.heardMark(db, schema, now)
    if type(schema) ~= "string" or #schema > 40 or not schema:match("^udl%.[a-z%-]+$") then return end
    ns.heard(db)[schema] = tonumber(now) or 0
end
function ns.heardAt(db, view)
    local list, best = ns.HEARD_VIEWS[view], nil
    if not list then return nil, false end
    for schema, at in pairs(ns.heard(db)) do
        for _, start in ipairs(list) do
            if schema:sub(1, #start) == start and (not best or at > best) then best = at end
        end
    end
    return best, true
end
function ns.agoText(seconds)
    seconds = math.max(0, tonumber(seconds) or 0)
    if seconds < 90 then return "just now" end
    if seconds < 3600 then return math.floor(seconds / 60) .. " minutes ago" end
    if seconds < 2 * DAY then return math.floor(seconds / 3600) .. (seconds < 7200 and " hour ago" or " hours ago") end
    return math.floor(seconds / DAY) .. " days ago"
end
function ns.heardLine(db, view, now)
    local at, shared = ns.heardAt(db, view)
    if not shared then return nil end
    return at and ("Last heard " .. ns.agoText(now - at)) or "Last heard: nothing yet"
end
-- Every record a guildmate's addon sends passes here. The sender's name is not kept.
local oldReceive = ns.receive
function ns.receive(db, json, sender, me, roster, sealed)
    local kind, why, reply = oldReceive(db, json, sender, me, roster, sealed)
    if kind and kind ~= "war-known" and kind ~= "tourney-known" and not ns.sameName(ns.shortName(sender), ns.shortName(me)) and type(json) == "string" then
        ns.heardMark(db, json:match('"schema"%s*:%s*"([^"]+)"'), GetServerTime and GetServerTime() or time())
    end
    return kind, why, reply
end

-- 246 Back from a break ------------------------------------------------------------------------------------------
ns.BREAK_DAYS = 7
function ns.breakDays(since, now)
    since, now = tonumber(since), tonumber(now)
    if not since or not now or since <= 0 then return 0 end
    return math.floor((now - since) / DAY)
end
-- info: {days, rank, promoted, joined, rulings, events, versions = {{version, text}}}. Returns the page's lines.
function ns.breakLines(info)
    local out = {{kind = "title", text = ("Back from a break: %d days away"):format(info.days)}}
    out[#out + 1] = {text = ("Rank news: you are %s. %s, %s"):format(tostring(info.rank or "a member"),
        ns.plural(info.promoted or 0, "promotion"), ns.plural(info.joined or 0, "new member")), view = "news"}
    out[#out + 1] = {text = (info.rulings or 0) > 0 and ("New rulings: %d. Read them in the Handbook"):format(info.rulings) or "New rulings: none", view = "handbook", ruling = true}
    out[#out + 1] = {text = (info.events or 0) > 0 and ("Events ahead: %d%s"):format(info.events, info.nextEvent and (". Next: " .. info.nextEvent) or "") or "Events ahead: none posted", view = "calendar"}
    local v = info.versions or {}
    if #v == 0 then out[#out + 1] = {text = "The addon: no change since you left"} end
    for i = 1, math.min(3, #v) do out[#out + 1] = {text = ("The addon, %s: %s"):format(v[i][1], v[i][2])} end
    if #v > 3 then out[#out + 1] = {text = ("The addon: %d more versions. The changelog lists them"):format(#v - 3)} end
    return out
end
local function versionNumber(v)
    local a, b, c = tostring(v):match("^(%d+)%.(%d+)%.(%d+)")
    return a and (tonumber(a) * 1000000 + tonumber(b) * 1000 + tonumber(c)) or 0
end
-- What changed in the addon after the version the member last ran. Newest first.
function ns.breakVersions(last, now)
    local out, from, to = {}, versionNumber(last), versionNumber(now)
    if from == 0 then return out end
    for v, text in pairs(ns.WHATS_NEW or {}) do
        local n = versionNumber(v)
        if n > from and n <= to then out[#out + 1] = {v, text, n} end
    end
    table.sort(out, function(a, b) return a[3] > b[3] end)
    return out
end

-- 248 After the fight --------------------------------------------------------------------------------------------
ns.AFTER_WELL = {"Stayed together", "Called targets", "Held the objectives", "Kept healers alive"}
ns.AFTER_WRONG = {"Split up", "No target calls", "Lost the objectives", "Healers died first"}
ns.AFTER_WINDOW = 2 * 3600      -- seconds after a fight in which answers are taken
ns.AFTER_SAME = 1200            -- answers for one place within this many seconds are one fight
ns.AFTER_KEEP = 14              -- days
ns.AFTER_MOST = 80              -- maximum fights kept in db.pve.after
ns.AFTER_WEEK_CAP = 20          -- maximum fights one member counts for in a week (memory-only)
-- Memory-only per-member vote deduplication and live-fight tracking: never written to SavedVariables.
local afterSeen = setmetatable({}, {__mode = "k"})
local afterLive = setmetatable({}, {__mode = "k"})
local afterBy = setmetatable({}, {__mode = "k"})
local function afterPlace(text)
    text = type(text) == "string" and text:gsub("[%c|]", " "):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "") or ""
    return text ~= "" and #text <= 40 and text or nil
end
local function afterFightKey(where, ended)
    return where .. "|" .. tostring(math.floor((tonumber(ended) or 0) / ns.AFTER_SAME))
end
local function afterFindFight(all, where, ended)
    for k, e in pairs(all) do
        if type(e) == "table" and type(e.well) == "table" and e.place == where and math.abs((e.ended or 0) - ended) <= ns.AFTER_SAME then
            return k, e, false
        end
    end
    local k = afterFightKey(where, ended)
    while all[k] do k = k .. "+" end
    local e = {place = where, ended = ended, n = 0, well = {}, wrong = {}}
    all[k] = e
    return k, e, true
end
local function afterCap(all, now, byMap)
    local cutoff = now and (now - ns.AFTER_KEEP * DAY) or nil
    local count = 0
    for k, e in pairs(all) do
        if type(e) ~= "table" or type(e.well) ~= "table" or type(e.wrong) ~= "table" or type(e.place) ~= "string"
            or (cutoff and (tonumber(e.ended) or 0) < cutoff) then
            all[k] = nil
        else
            count = count + 1
        end
    end
    if byMap then
        for who, mine in pairs(byMap) do
            local any = false
            for fk in pairs(mine) do
                if all[fk] then any = true else mine[fk] = nil end
            end
            if not any then byMap[who] = nil end
        end
    end
    while count > ns.AFTER_MOST do
        local dropKey, dropAt, most = nil, nil, 0
        if byMap then
            for _, mine in pairs(byMap) do
                local n = 0
                for fk in pairs(mine) do if all[fk] then n = n + 1 end end
                if n > most then
                    most = n
                    dropKey, dropAt = nil, nil
                end
                if n == most and n > 0 then
                    for fk in pairs(mine) do
                        local e = all[fk]
                        if e then
                            local at = tonumber(e.ended) or 0
                            if not dropKey or at < dropAt or (at == dropAt and fk < dropKey) then
                                dropKey, dropAt = fk, at
                            end
                        end
                    end
                end
            end
        end
        if not dropKey then
            for fk, e in pairs(all) do
                local at = tonumber(e.ended) or 0
                if not dropKey or at < dropAt or (at == dropAt and fk < dropKey) then
                    dropKey, dropAt = fk, at
                end
            end
        end
        if not dropKey then break end
        all[dropKey] = nil
        if byMap then
            for _, mine in pairs(byMap) do mine[dropKey] = nil end
        end
        count = count - 1
    end
end
local function afterOwnBook(db, create)
    if type(db) ~= "table" or type(db.pve) ~= "table" then return nil end
    local own = db.pve.afterOwn
    if type(own) ~= "table" then
        if not create then return nil end
        own = {}
        db.pve.afterOwn = own
        return own
    end
    -- Migrate single-entry shape to a bounded per-fight map (still holding only your own choices).
    if type(own.place) == "string" then
        local w, r, ended = tonumber(own.well), tonumber(own.wrong), tonumber(own.ended)
        local where = afterPlace(own.place)
        local map = {}
        if where and ended and ns.AFTER_WELL[w or 0] and ns.AFTER_WRONG[r or 0] then
            map[afterFightKey(where, ended)] = {place = where, ended = ended, well = w, wrong = r}
        end
        db.pve.afterOwn = map
        return map
    end
    return own
end
local function afterOwnCap(db, now)
    local own = afterOwnBook(db, false)
    if not own then return end
    local cutoff = now and (now - ns.AFTER_KEEP * DAY) or nil
    local count = 0
    for k, e in pairs(own) do
        local w, r, ended = type(e) == "table" and tonumber(e.well) or nil, type(e) == "table" and tonumber(e.wrong) or nil, type(e) == "table" and tonumber(e.ended) or nil
        if type(e) ~= "table" or not afterPlace(e.place) or not ended or not ns.AFTER_WELL[w or 0] or not ns.AFTER_WRONG[r or 0]
            or (cutoff and ended < cutoff) then
            own[k] = nil
        else
            e.pid, e.name, e.by = nil, nil, nil
            count = count + 1
        end
    end
    if count > ns.AFTER_MOST and ns.newestStay then
        local rows = {}
        for k, e in pairs(own) do
            rows[#rows + 1] = {at = tonumber(e.ended) or 0, key = k, drop = function() own[k] = nil end}
        end
        ns.newestStay(rows, ns.AFTER_MOST)
    end
end
-- Clean any legacy per-voter entries containing pid/name/by into anonymous fight aggregates.
-- resetSession (true on login/reload): clears memory-only session maps so fights read from disk take no peer replays.
function ns.afterClean(db, now, resetSession)
    if type(db) ~= "table" then return end
    if resetSession then
        afterSeen[db] = nil
        afterLive[db] = nil
        afterBy[db] = nil
    end
    if type(db.pve) ~= "table" then return end
    afterOwnCap(db, now)
    if type(db.pve.after) ~= "table" then return end
    local all = db.pve.after
    local legacy = {}
    for k, e in pairs(all) do
        if type(e) ~= "table" then
            all[k] = nil
        elseif e.pid ~= nil or e.name ~= nil or e.by ~= nil or type(e.well) == "number" or type(e.wrong) ~= "table"
            or tostring(k):find("|.*|") then
            legacy[#legacy + 1] = {k = k, e = e}
        end
    end
    for _, item in ipairs(legacy) do
        all[item.k] = nil
        local e = item.e
        local w, r = tonumber(e.well), tonumber(e.wrong)
        local where, ended = afterPlace(e.place), tonumber(e.ended)
        if where and ended and ns.AFTER_WELL[w or 0] and ns.AFTER_WRONG[r or 0] then
            local _, f = afterFindFight(all, where, ended)
            f.n = (f.n or 0) + 1
            f.well[w] = (f.well[w] or 0) + 1
            f.wrong[r] = (f.wrong[r] or 0) + 1
            if ended > (f.ended or 0) then f.ended = ended end
        end
    end
    afterCap(all, now, afterBy[db])
end
function ns.afterPart(db)
    local all = ns.pvePart(db, "after")
    ns.afterClean(db)
    return all
end
-- One answer a member and fight. No names or IDs are stored in db.pve.after.
ns.addPveRecord("udl.after", {feature = "afterfight", keep = ns.AFTER_KEEP * DAY, heard = "afterHeard", label = "After the fight",
    id = function(r) return tostring(r.pid) .. "|" .. tostring(r.place) .. "|" .. tostring(r.ended) end, take = function(db, r, ctx)
    local where, pid = afterPlace(r.place), ns.idOk and ns.idOk(r.pid) and r.pid or nil
    local well, wrong, ended = tonumber(r.well), tonumber(r.wrong), tonumber(r.ended)
    if not where or not pid or not ended or not ns.AFTER_WELL[well or 0] or not ns.AFTER_WRONG[wrong or 0] then return nil, "invalid answer" end
    if ended > ctx.now + 300 or ended + ns.AFTER_KEEP * DAY < ctx.now or r.at > ended + ns.AFTER_WINDOW + 3600 then return nil, "out of time" end
    if not ns.idBind(db, pid, ctx.who, ctx.roster) then return nil, "that ID belongs to another member" end
    local all = ns.afterPart(db)
    local live = afterLive[db]
    if not live then live = {}; afterLive[db] = live end
    local seen = afterSeen[db]
    if not seen then seen = {}; afterSeen[db] = seen end
    local byMap = afterBy[db]
    if not byMap then byMap = {}; afterBy[db] = byMap end
    local whoKey = tostring(ctx.who or pid):lower()
    -- Check if this member already voted for a nearby fight at the same place within AFTER_SAME.
    local fk, f, created, bestDist
    for fk2, voters in pairs(seen) do
        local pv = voters[whoKey]
        local e2 = all[fk2]
        if pv and type(e2) == "table" and e2.place == where then
            local dist = math.abs((pv.ended or e2.ended or 0) - ended)
            if dist <= ns.AFTER_SAME and (not bestDist or dist < bestDist or (dist == bestDist and fk2 < fk)) then
                fk, f, created, bestDist = fk2, e2, false, dist
            end
        end
    end
    if not fk then
        bestDist = nil
        for k, e in pairs(all) do
            if type(e) == "table" and type(e.well) == "table" and e.place == where then
                local dist = math.abs((e.ended or 0) - ended)
                if dist <= ns.AFTER_SAME and (not bestDist or dist < bestDist or (dist == bestDist and k < fk)) then
                    fk, f, created, bestDist = k, e, false, dist
                end
            end
        end
    end
    if not fk then
        local mine = byMap[whoKey]
        if not mine then mine = {}; byMap[whoKey] = mine end
        fk, f, created = afterFindFight(all, where, ended)
        mine[fk] = true
    end
    if created then live[fk] = true end
    -- A fight whose count was loaded from the saved file takes no more peer answers (prevents reload recounting).
    if not ctx.own and not live[fk] then return fk, "known" end
    seen[fk] = seen[fk] or {}
    local prev = seen[fk][whoKey] or (ctx.own and ns.afterMine(db, pid, where, ended) or nil)
    if prev then
        if prev.well == well and prev.wrong == wrong then
            seen[fk][whoKey] = {well = well, wrong = wrong, ended = ended}
            return fk, "known"
        end
        if prev.well and (f.well[prev.well] or 0) > 0 then
            f.well[prev.well] = f.well[prev.well] - 1
            if f.well[prev.well] <= 0 then f.well[prev.well] = nil end
        end
        if prev.wrong and (f.wrong[prev.wrong] or 0) > 0 then
            f.wrong[prev.wrong] = f.wrong[prev.wrong] - 1
            if f.wrong[prev.wrong] <= 0 then f.wrong[prev.wrong] = nil end
        end
    else
        f.n = (f.n or 0) + 1
    end
    f.well[well] = (f.well[well] or 0) + 1
    f.wrong[wrong] = (f.wrong[wrong] or 0) + 1
    if ended > (f.ended or 0) then f.ended = ended end
    seen[fk][whoKey] = {well = well, wrong = wrong, ended = ended}
    if ctx.own then
        local own = afterOwnBook(db, true)
        own[fk] = {place = where, ended = ended, well = well, wrong = wrong}
        afterOwnCap(db, ctx.now)
    end
    afterCap(all, ctx.now, byMap)
    return fk, "after"
end})
-- The answers for one fight: the closest fight at the same place within the window.
function ns.afterTally(db, where, ended)
    local well, wrong, n = {}, {}, 0
    local bestKey, bestEntry, bestDist
    for k, e in pairs(ns.afterPart(db)) do
        if type(e) == "table" and e.place == where then
            local dist = math.abs((e.ended or 0) - ended)
            if dist <= ns.AFTER_SAME and (not bestDist or dist < bestDist or (dist == bestDist and k < bestKey)) then
                bestKey, bestEntry, bestDist = k, e, dist
            end
        end
    end
    if bestEntry then
        n = tonumber(bestEntry.n) or 0
        for i, c in pairs(bestEntry.well or {}) do well[i] = tonumber(c) or 0 end
        for i, c in pairs(bestEntry.wrong or {}) do wrong[i] = tonumber(c) or 0 end
    end
    return {n = n, well = well, wrong = wrong}
end
-- The top answers, most chosen first. Ties go to the earlier line. At most `most`.
function ns.afterTop(counts, names, most)
    local list = {}
    for i, name in ipairs(names) do if (counts[i] or 0) > 0 then list[#list + 1] = {name = name, n = counts[i], i = i} end end
    table.sort(list, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.i < b.i end)
    while #list > (most or 2) do table.remove(list) end
    return list
end
-- Every fight of the last `days`, summed, for Matchup notes.
-- Using memory-only session info (no names or IDs are ever saved to disk), one member counts for at most 20 fights.
function ns.afterWeek(db, now, days)
    local well, wrong, n = {}, {}, 0
    local all = ns.afterPart(db)
    local seen = afterSeen[db]
    local byMember = seen and {} or nil
    local cutoff = now - (days or 7) * DAY
    for fk, e in pairs(all) do
        if type(e) == "table" and (e.ended or 0) >= cutoff then
            n = n + (tonumber(e.n) or 0)
            for i, c in pairs(e.well or {}) do well[i] = (well[i] or 0) + (tonumber(c) or 0) end
            for i, c in pairs(e.wrong or {}) do wrong[i] = (wrong[i] or 0) + (tonumber(c) or 0) end
            local voters = byMember and seen[fk]
            if type(voters) == "table" then
                for whoKey, v in pairs(voters) do
                    local member = (ns.mainOf and ns.mainOf(db, whoKey) or whoKey):lower()
                    local list = byMember[member]
                    if not list then list = {}; byMember[member] = list end
                    list[#list + 1] = {at = tonumber(v.ended) or tonumber(e.ended) or 0, fk = fk, well = v.well, wrong = v.wrong}
                end
            end
        end
    end
    if byMember then
        local cap = ns.AFTER_WEEK_CAP or 20
        for _, list in pairs(byMember) do
            if #list > cap then
                table.sort(list, function(a, b) if a.at ~= b.at then return a.at > b.at end return a.fk < b.fk end)
                for j = cap + 1, #list do
                    local item = list[j]
                    if n > 0 then n = n - 1 end
                    if item.well and (well[item.well] or 0) > 0 then
                        well[item.well] = well[item.well] - 1
                        if well[item.well] <= 0 then well[item.well] = nil end
                    end
                    if item.wrong and (wrong[item.wrong] or 0) > 0 then
                        wrong[item.wrong] = wrong[item.wrong] - 1
                        if wrong[item.wrong] <= 0 then wrong[item.wrong] = nil end
                    end
                end
            end
        end
    end
    return {n = n, well = well, wrong = wrong}
end
function ns.afterMine(db, pid, where, ended)
    local own = afterOwnBook(db, false)
    if not own then return nil end
    for _, e in pairs(own) do
        if type(e) == "table" and e.place == where and math.abs((e.ended or 0) - ended) <= ns.AFTER_SAME then return e end
    end
end
