-- The Black Ledger: War Declarations and the Black List (0.83.0).
-- Inner Council declares and ends wars, and keeps the Black List, with three seals (the Arch Lich and two Officers).
-- Kills count only from the kill and death reports the addon already shares: honorable kills with the enemy targeted.
-- Wars earn Souls and prestige marks. Favor comes only through War Oaths that Inner Council judges.
local _, ns = ...

ns.WAR_MAX, ns.BLACKLIST_MAX, ns.WAR_REPEAT = 2, 10, 300
ns.WAR_GOALS = {kills = "Kill count", blacklist = "Black List names", open = "Open until truce"}

-- War Seasons: four game weeks, starting at the US weekly reset (Tuesday 15:00 UTC).
-- Season 1 is the four weeks from December 15, 2026.
ns.RESET_ANCHOR = 486000            -- Tuesday, January 6, 1970, 15:00 UTC
ns.WEEK = 7 * 86400
ns.SEASON_ONE = 1797346800          -- Tuesday, December 15, 2026, 15:00 UTC
function ns.resetWeekStart(t)
    return ns.RESET_ANCHOR + math.floor((t - ns.RESET_ANCHOR) / ns.WEEK) * ns.WEEK
end
function ns.season(t)
    local n = math.floor((ns.resetWeekStart(t) - ns.SEASON_ONE) / (4 * ns.WEEK)) + 1
    local start = ns.SEASON_ONE + (n - 1) * 4 * ns.WEEK
    return {n = n, start = start, ends = start + 4 * ns.WEEK}
end

local function short(name) return ns.shortName(tostring(name or "")) end
local function trim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end

function ns.wars(db)
    db.wars = type(db.wars) == "table" and db.wars or {}
    db.warHistory = type(db.warHistory) == "table" and db.warHistory or {}
    db.blacklist = type(db.blacklist) == "table" and db.blacklist or {}
    db.councilVotes = type(db.councilVotes) == "table" and db.councilVotes or {}
    return db.wars
end
function ns.activeWars(db)
    local out = {}
    for _, w in pairs(ns.wars(db)) do if w.status == "Active" then out[#out+1] = w end end
    table.sort(out, function(a, b) return a.declaredAt < b.declaredAt end)
    return out
end
-- A guild's name as the game gives it. Members write <Guild> elsewhere, so the marks go.
local function guildName(s) return trim(trim(s):gsub("^<", ""):gsub(">$", "")) end
function ns.warOn(db, guild)
    guild = guildName(guild)
    if guild == "" then return nil end
    for _, w in ipairs(ns.activeWars(db)) do if ns.sameGuild(w.guild, guild) then return w end end
    return nil
end

-- Prestige marks live in Season.lua.

-- Black List names known to be in the named enemy guild, sorted.
function ns.blacklistInGuild(db, guild, now)
    guild = guildName(guild)
    if guild == "" then return {} end
    local out, seen = {}, {}
    local gw = type(db) == "table" and type(db.guildWar) == "table" and type(db.guildWar.enemies) == "table" and db.guildWar.enemies or nil
    local pw = type(db) == "table" and type(db.war) == "table" and type(db.war.enemies) == "table" and db.war.enemies or nil
    local function enemyGuild(tbl, key)
        if not tbl then return nil end
        for k, v in pairs(tbl) do
            if type(v) == "table" and short(k):lower() == key and type(v.guild) == "string" and v.guild ~= "" then
                return v.guild
            end
        end
    end
    for _, e in ipairs(ns.blacklistNow(db, now)) do
        local name = short(e.name)
        local key = name:lower()
        if not seen[key] then
            local eg = e.guild
            if not eg or eg == "" then eg = enemyGuild(gw, key) end
            if not eg or eg == "" then eg = enemyGuild(pw, key) end
            if type(eg) == "string" and eg ~= "" and ns.sameGuild(eg, guild) then
                seen[key] = true
                out[#out + 1] = name
            end
        end
    end
    table.sort(out)
    return out
end

-- Records ------------------------------------------------------------------------------------------------------------
function ns.buildWarDeclare(by, guild, grievance, goal, count, ends, now, targets)
    guild, grievance = guildName(guild), trim(grievance)
    assert(guild ~= "", "Name the Alliance guild")
    assert(not ns.sameGuild(guild, ns.GUILD_NAME), "You cannot declare war on your own guild")
    assert(grievance ~= "", "Give the grievance in one line")
    assert(#grievance <= 120, "Keep the grievance to 120 letters")
    assert(ns.WAR_GOALS[goal], "Pick a goal")
    if goal == "kills" then
        local n = tonumber(count)
        assert(n and n == math.floor(n) and n >= 10 and n <= 1000, "A whole kill count from 10 to 1000")
        count = n
    else
        count = 0
    end
    local targetJson = ""
    if goal == "blacklist" then
        local cleanTargets, seen = {}, {}
        for _, n in ipairs(type(targets) == "table" and targets or {}) do
            local s = short(trim(n))
            if s ~= "" and not seen[s:lower()] then seen[s:lower()] = true; cleanTargets[#cleanTargets + 1] = s end
        end
        assert(#cleanTargets > 0, "No Black List name is known to be in <" .. guild .. ">")
        table.sort(cleanTargets)
        local q = {}
        for i, s in ipairs(cleanTargets) do q[i] = ns.quote(s) end
        targetJson = ',"targets":[' .. table.concat(q, ",") .. "]"
    end
    ends = math.floor(tonumber(ends) or ns.season(now).ends)
    local id = ("war-%d-%s"):format(now, ns.idSlug(guild, true))
    return '{"schema":"udl.war-declare","version":1,"id":' .. ns.quote(id) .. ',"by":' .. ns.quote(by)
        .. ',"guild":' .. ns.quote(guild) .. ',"grievance":' .. ns.quote(grievance) .. ',"goal":' .. ns.quote(goal)
        .. ',"count":' .. count .. targetJson .. ',"ends":' .. ends .. ',"declaredAt":' .. math.floor(now) .. "}"
end
function ns.buildWarTruce(by, id, now)
    return '{"schema":"udl.war-truce","version":1,"id":' .. ns.quote(id) .. ',"by":' .. ns.quote(by) .. ',"at":' .. math.floor(now) .. "}"
end
function ns.buildBlacklist(by, op, name, reason, now)
    name, reason = short(trim(name)), trim(reason)
    assert(name ~= "", "Name the enemy")
    if op == "add" then
        assert(ns.validPlayerName(name, 60) == name, "Enter a valid enemy player name")
        assert(reason ~= "" and #reason <= 100, "Give a reason, up to 100 letters")
    else
        reason = ""
    end
    local season = ns.season(now).n
    return '{"schema":"udl.blacklist","version":1,"id":' .. ns.quote(("bl-%d-%s-%s"):format(now, op, name:lower())) .. ',"by":' .. ns.quote(by)
        .. ',"op":' .. ns.quote(op) .. ',"name":' .. ns.quote(name) .. ',"reason":' .. ns.quote(reason)
        .. ',"season":' .. season .. ',"at":' .. math.floor(now) .. "}"
end
ns.WAR_SCHEMAS = {["udl.war-declare"] = true, ["udl.war-truce"] = true, ["udl.blacklist"] = true}

-- Checks a proposal against the rules before anyone seals it, and again when it is adopted.
function ns.checkWarRecord(db, r, now)
    if r.version ~= 1 or type(r.id) ~= "string" then return nil, "invalid war record" end
    if r.schema == "udl.war-declare" then
        if ns.wars(db)[r.id] then return nil, "already declared" end
        for _, h in ipairs(db.warHistory) do if h.id == r.id then return nil, "already fought" end end
        if type(r.guild) ~= "string" or guildName(r.guild) == "" then return nil, "invalid guild" end
        if ns.sameGuild(guildName(r.guild), ns.GUILD_NAME) then return nil, "cannot declare war on your own guild" end
        if not ns.WAR_GOALS[r.goal] then return nil, "invalid goal" end
        if r.goal == "kills" then
            local n = tonumber(r.count)
            if not n or n ~= math.floor(n) or n < 10 or n > 1000 then return nil, "invalid kill count" end
        end
        if r.goal == "blacklist" then
            local list = type(r.targets) == "table" and r.targets or ns.blacklistInGuild(db, r.guild, now)
            local valid = 0
            for _, n in ipairs(list) do if type(n) == "string" and trim(n) ~= "" then valid = valid + 1 end end
            if valid == 0 then return nil, "no Black List name is known to be in <" .. tostring(r.guild) .. ">" end
        end
        if #ns.activeWars(db) >= ns.WAR_MAX then return nil, "UDL already fights " .. ns.WAR_MAX .. " wars. End one first" end
        if ns.warOn(db, r.guild) then return nil, "already at war with " .. tostring(r.guild) end
        local season = ns.season(now).n
        for _, h in ipairs(db.warHistory) do
            if h.outcome == "Truce" and ns.sameGuild(h.guild, r.guild) and season <= (h.truceSeason or 0) + 1 then
                return nil, "a truce with " .. tostring(r.guild) .. " holds until season " .. ((h.truceSeason or 0) + 2)
            end
        end
    elseif r.schema == "udl.war-truce" then
        local w = ns.wars(db)[r.id]
        -- Its last day passed here before the truce was heard: the truce still counts.
        for _, h in ipairs(db.warHistory) do if h.id == r.id and h.outcome == "Stalemate" and (tonumber(r.at) or now) < h.endedAt then return true end end
        if not w or w.status ~= "Active" then return nil, "no such war" end
    elseif r.schema == "udl.blacklist" then
        ns.wars(db)
        local list = db.blacklist[tostring(r.season)]   -- its own season's, however late it is heard
        list = type(list) == "table" and list or {}
        local on = false
        for _, e in ipairs(list) do if ns.sameName(e.name, r.name) then on = true end end
        if r.op == "add" then
            if type(r.name) ~= "string" or ns.validPlayerName(r.name, 60) ~= short(trim(r.name)) then return nil, "invalid enemy name" end
            if on then return nil, tostring(r.name) .. " is already on the Black List" end
            if #list >= ns.BLACKLIST_MAX then return nil, "the Black List holds " .. ns.BLACKLIST_MAX .. " names a season" end
        elseif r.op == "remove" then
            if not on then return nil, tostring(r.name) .. " is not on the Black List" end
            for _, e in ipairs(list) do
                if ns.sameName(e.name, r.name) and tonumber(e.at) and tonumber(r.at) and e.at > r.at then return nil, "the name was added again later" end
            end
        else return nil, "invalid change" end
    end
    return true
end

local function score() return {total = 0, members = {}, zones = {}, days = {}} end
local function adopt(db, r, now)
    local ok, why = ns.checkWarRecord(db, r, now)
    if not ok then return nil, why end
    if r.schema == "udl.war-declare" then
        local targets
        if r.goal == "blacklist" then
            targets = {}
            local src = type(r.targets) == "table" and #r.targets > 0 and r.targets or ns.blacklistInGuild(db, r.guild, now)
            local seen = {}
            for _, n in ipairs(src) do
                if type(n) == "string" then
                    local s = short(trim(n))
                    if s ~= "" and not seen[s:lower()] then seen[s:lower()] = true; targets[#targets + 1] = s end
                end
            end
            table.sort(targets)
        end
        ns.wars(db)[r.id] = {id = r.id, guild = r.guild, grievance = r.grievance, goal = r.goal, count = r.count, targets = targets, ends = r.ends,
            declaredAt = r.declaredAt, by = r.by, status = "Active", us = score(), them = score(), seen = {}, slain = {}}
        return "war-declared", r.id
    elseif r.schema == "udl.war-truce" then
        for _, h in ipairs(db.warHistory) do if h.id == r.id then
            h.outcome, h.endedAt = "Truce", tonumber(r.at) or now
            h.truceSeason = ns.season(h.endedAt).n
            return "war-ended", r.id, "Truce"
        end end
        return ns.endWar(db, ns.wars(db)[r.id], "Truce", math.min(now, tonumber(r.at) or now))   -- the day it was made, however late it is heard
    elseif r.schema == "udl.blacklist" then
        local key = tostring(r.season)
        db.blacklist[key] = type(db.blacklist[key]) == "table" and db.blacklist[key] or {}
        local list = db.blacklist[key]
        if r.op == "add" then
            list[#list+1] = {name = r.name, reason = r.reason, by = r.by, at = r.at}
            return "blacklist-added", r.name
        end
        for i = #list, 1, -1 do if ns.sameName(list[i].name, r.name) then table.remove(list, i) end end
        if type(db.kept) == "table" then
            for k, entry in pairs(db.kept) do
                if type(entry) == "table" and type(entry.json) == "string" and entry.json:find('"udl.blacklist"', 1, true) then
                    local okB, old = pcall(ns.decode, entry.json)
                    if okB and type(old) == "table" and old.schema == "udl.blacklist" and old.op == "add" and tostring(old.season) == key and ns.sameName(old.name, r.name) then
                        db.kept[k] = nil
                    end
                end
            end
        end
        return "blacklist-removed", r.name
    end
end

-- A sealed record reaches every member the way recruitment lines do: each sealing Inner Council member
-- announces it, and an addon adopts it once the Arch Lich and two Officers have announced the same record.
function ns.receiveWarRecord(db, json, record, sender, me, roster, sealed, now)
    now = now or time()
    if sealed then
        local kind, reason = adopt(db, record, now)
        if kind then
            -- Mark it known so this member's own vote count does not adopt it twice.
            local key = ns.fingerprint(ns.minify(json))
            db.councilVotes[key] = {json = ns.minify(json), sealers = {}, at = now, done = true}
            return "war-sealed", ns.minify(json)
        end
        -- Three seals stand, also when another record beat it here: every member's own addon decides. A truce waits for its war, and a Black List removal waits for its name.
        if reason ~= "no such war" and not (record.schema == "udl.blacklist" and record.op == "remove" and tostring(reason):find("is not on the Black List", 1, true)) then
            return "war-sealed", ns.minify(json)
        end
        return nil, reason
    end
    local seat = roster[sender] and roster[sender].rank == "Inner Council" and roster[sender].seat
    if seat ~= "Arch Lich" and seat ~= "Officer" then return nil, "sender is not the Arch Lich or an Officer" end
    ns.wars(db)
    local key = ns.fingerprint(ns.minify(json))
    local vote = db.councilVotes[key] or {json = ns.minify(json), sealers = {}, at = now}
    if vote.json ~= ns.minify(json) then return nil, "conflicting record" end
    if vote.done then return "war-known", record.id end
    vote.sealers[tostring(sender)] = seat
    db.councilVotes[key] = vote
    for k, v in pairs(db.councilVotes) do if (v.at or 0) < now - 30 * 86400 then db.councilVotes[k] = nil end end
    if not ns.sealsComplete(vote, roster) then return "war-vote", key end
    -- A change that does not fit yet, such as taking off a name not heard of, may fit when it comes again.
    local kind, why = adopt(db, record, now)
    vote.done = kind and true or nil
    return kind, why
end

-- The war ends: Victory, Truce or Stalemate. Each is kept in War history for good.
function ns.endWar(db, w, outcome, now)
    if not w or w.status ~= "Active" then return nil, "no such war" end
    w.status, w.outcome, w.endedAt = "Ended", outcome, now
    table.insert(db.warHistory, 1, {id = w.id, guild = w.guild, grievance = w.grievance, outcome = outcome, members = w.us.members, us = w.us.total, them = w.them.total,
        declaredAt = w.declaredAt, endedAt = now, truceSeason = outcome == "Truce" and ns.season(now).n or nil})
    ns.wars(db)[w.id] = nil
    if ns.warEndHook then pcall(ns.warEndHook, w, outcome) end
    return "war-ended", w.id, outcome
end
function ns.warGoalMet(db, w, now)
    if w.goal == "kills" then return w.us.total >= w.count end
    if w.goal == "blacklist" then
        local targets = type(w.targets) == "table" and #w.targets > 0 and w.targets or ns.blacklistInGuild(db, w.guild, now)
        if #targets == 0 then return false end
        for _, name in ipairs(targets) do if not w.slain[tostring(name):lower()] then return false end end
        return true
    end
    return false
end
-- Ends wars whose goal is met or whose time is up. Returns what ended.
function ns.warTick(db, now)
    local ended = {}
    for _, w in ipairs(ns.activeWars(db)) do
        if ns.warGoalMet(db, w, now) then
            ns.endWar(db, w, "Victory", now); ended[#ended+1] = {guild = w.guild, outcome = "Victory"}
        elseif now >= (w.ends or 0) then
            ns.endWar(db, w, "Stalemate", now); ended[#ended+1] = {guild = w.guild, outcome = "Stalemate"}
        end
    end
    return ended
end

-- Black List ---------------------------------------------------------------------------------------------------------
function ns.blacklistNow(db, now)
    ns.wars(db)
    local list = db.blacklist[tostring(ns.season(now).n)]
    return type(list) == "table" and list or {}
end
function ns.onBlacklist(db, name, now)
    for _, e in ipairs(ns.blacklistNow(db, now)) do if ns.sameName(e.name, short(name)) then return e end end
    return nil
end

-- Counting ------------------------------------------------------------------------------------------------------------
-- Called for every guild kill and death report, once each (noteWarEvent has already dropped repeats).
-- A kill counts for a war only when the enemy's guild matches, and the same enemy counts once every 5 minutes.
local function bump(s, member, zone, day)
    s.total = s.total + 1
    if member and member ~= "" then s.members[member] = (s.members[member] or 0) + 1 end
    if zone and zone ~= "" then s.zones[zone] = (s.zones[zone] or 0) + 1 end
    s.days[day] = (s.days[day] or 0) + 1
end
-- 0.255.0 (owner, Decide 218): wars and the Black List count the open world only, as the Hunted ladder does, unless this
-- member counts battlegrounds too (Settings, Wars). A report from a battleground or an arena carries bg = 1.
function ns.warBgOut(db, record)
    return tonumber(record.bg) == 1 and ns.pveNum(db, "warbg") ~= 1
end
function ns.warNoteEvent(db, record, sender, now)
    local hits = {}
    if tonumber(record.duel) == 1 or ns.warBgOut(db, record) then return hits end
    local enemy = short(record.enemy)
    if record.kind == "kill" then
        local bl = ns.onBlacklist(db, enemy, now)
        if bl then hits[#hits+1] = {kind = "blacklist", enemy = enemy, by = short(sender), reason = bl.reason} end
    end
    local w = ns.warOn(db, record.guild)
    if w and w.ends and now >= w.ends then w = nil end
    if not w then return hits end
    local key = record.kind .. "|" .. enemy:lower() .. (record.kind == "death" and ("|" .. short(sender):lower()) or "")
    if (w.seen[key] or 0) > now - ns.WAR_REPEAT then return hits end
    w.seen[key] = now
    for k, t in pairs(w.seen) do if t < now - 3600 then w.seen[k] = nil end end
    local day = date("%Y-%m-%d", now)
    if record.kind == "kill" then
        bump(w.us, short(sender), record.zone, day)
        local matched = false
        if type(w.targets) == "table" and #w.targets > 0 then
            for _, tname in ipairs(w.targets) do if ns.sameName(tname, enemy) then matched = true; break end end
        elseif ns.onBlacklist(db, enemy, now) then
            matched = true
        end
        if matched then w.slain[enemy:lower()] = true end
        hits[#hits+1] = {kind = "warkill", enemy = enemy, by = short(sender), guild = w.guild, us = w.us.total, them = w.them.total}
    elseif record.kind == "death" then
        bump(w.them, short(sender), record.zone, day)
        hits[#hits+1] = {kind = "wardeath", enemy = enemy, by = short(sender), guild = w.guild, us = w.us.total, them = w.them.total}
    end
    return hits
end

-- Fallback when the game shows no guild name on Alliance players: the killer tags their own kill with a war.
function ns.buildWarTag(me, enemy, guild, zone, now)
    return '{"schema":"udl.war-tag","version":1,"by":' .. ns.quote(me) .. ',"enemy":' .. ns.quote(short(enemy))
        .. ',"guild":' .. ns.quote(trim(guild)) .. ',"zone":' .. ns.quote(zone or "") .. ',"at":' .. math.floor(now) .. "}"
end
function ns.receiveWarTag(db, record, sender, roster, now)
    if not roster[sender] then return nil, "not a guild member" end
    if not ns.sameName(record.by, sender) then return nil, "a member tags only their own kills" end
    -- Only a kill this member reported in the last 10 minutes, of an enemy whose guild was not shown.
    local g = db.guildWar
    local e = type(g) == "table" and type(g.enemies) == "table" and g.enemies[short(record.enemy)]
    if not e or e.lastKillDuel or not ns.sameName(e.lastKillBy or "", short(sender)) or (e.lastKillAt or 0) < now - 600 then return nil, "no such kill" end
    if trim(e.guild) ~= "" and not e.lastKillNoGuild then return nil, "the game showed this enemy's guild" end
    if not ns.warOn(db, record.guild) then return nil, "no war on that guild" end
    e.guild = trim(record.guild)
    e.lastKillNoGuild = nil
    -- 0.255.0: a tag is for the kill that was told, so a kill in a battleground stays one.
    return "war-tag", ns.warNoteEvent(db, {kind = "kill", enemy = record.enemy, guild = record.guild, zone = e.lastKillZone or record.zone, bg = e.lastKillBg and 1 or nil}, sender, now)
end

-- Black List sightings reach the guild like a Kill on Sight alert.
function ns.buildBlacklistSeen(me, name, zone, now)
    return '{"schema":"udl.bl-seen","version":1,"by":' .. ns.quote(me) .. ',"name":' .. ns.quote(short(name))
        .. ',"zone":' .. ns.quote(zone or "") .. ',"at":' .. math.floor(now) .. "}"
end
function ns.receiveBlacklistSeen(db, record, sender, roster, now)
    if not roster[sender] then return nil, "not a guild member" end
    if not ns.sameName(record.by, sender) then return nil, "a member reports only their own sightings" end
    if not ns.onBlacklist(db, record.name, now) then return nil, "not on the Black List" end
    return "bl-seen", {name = short(record.name), zone = tostring(record.zone or ""), by = short(sender)}
end

-- Lines -------------------------------------------------------------------------------------------------------------
function ns.warGoalText(w)
    if w.goal == "kills" then return ("%d of %d kills"):format(w.us.total, w.count) end
    if w.goal == "blacklist" then
        if type(w.targets) == "table" and #w.targets > 0 then
            local n = 0
            for _, name in ipairs(w.targets) do if w.slain and w.slain[tostring(name):lower()] then n = n + 1 end end
            return ("%d of %d Black List names slain"):format(n, #w.targets)
        end
        local n = 0; for _ in pairs(w.slain) do n = n + 1 end; return n .. " Black List names slain"
    end
    return "Open until truce"
end
function ns.warLine(w)
    return ("<%s>: us %d, them %d. %s"):format(w.guild, w.us.total, w.them.total, ns.warGoalText(w))
end
function ns.topOf(map, n)
    local out = {}
    for k, v in pairs(map or {}) do out[#out+1] = {name = k, n = v} end
    table.sort(out, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.name < b.name end)
    while #out > (n or 5) do table.remove(out) end
    return out
end
