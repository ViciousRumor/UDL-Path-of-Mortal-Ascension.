local _, ns = ...

-- Your dungeon group (0.145.0, owner request of December 21, 2026): Group pace, First run bonus and What went wrong.
-- Answers travel inside the group on ns.GROUP_PREFIX (GameTest.lua). Picks and votes carry a number that changes with each
-- group, never a name, and live in memory only: nobody can see or save who picked what.
--   P:number:pace     V:number:cause     N:kind:role:dungeon (the one a member ticks for themselves)

-- Slowest first.
ns.PACES = {"Slow", "Steady", "Fast"}
ns.PACE_SHOW = 2           -- picks needed before the pace shows
-- picks: {[number] = index}. Returns the slowest pick and how many there are.
function ns.paceSlowest(picks)
    local low, n = nil, 0
    for _, i in pairs(picks or {}) do n = n + 1; if not low or i < low then low = i end end
    return low, n
end
function ns.paceLine(picks)
    local low, n = ns.paceSlowest(picks)
    if n == 0 then return "Pace: not picked" end
    if n < ns.PACE_SHOW then return "Pace: waiting for the others" end
    return "Pace: " .. ns.PACES[low]
end
-- Keep a pick or a vote. One number, one answer: a new one replaces the old. Never more answers than members.
function ns.groupAnswer(list, token, value, size)
    if list[token] == nil then
        local n = 0
        for _ in pairs(list) do n = n + 1 end
        if n >= math.max(1, tonumber(size) or 1) then return false end
    end
    list[token] = value
    return true
end

-- Time check (0.149.0): how long each member can stay, asked in the same box as the pace. Only the shortest pick is used,
-- and the line never names who picked it.   H:number:stay
ns.STAYS = {{name = "30 min", minutes = 30}, {name = "1 hour", minutes = 60}, {name = "2 hours", minutes = 120}, {name = "No limit"}}
ns.USUAL_RUNS = 3          -- finished guild runs needed before there is a usual time
-- The guild's usual time for a dungeon: the middle one of its finished runs, or nil and how many there are.
function ns.usualTime(db, place)
    place = ns.placeKey(place)
    local times, known = {}, ns.DUNGEON_BOSSES[place] ~= nil
    for _, g in ipairs(db.guildRuns or {}) do
        if ns.placeKey(g.place, g.bosses) == place then
            local over = not known and #(g.bosses or {}) > 0
            for _, b in ipairs(g.bosses or {}) do if ns.isFinalBoss(place, b) then over = true end end
            if over and (tonumber(g.minutes) or 0) > 0 then times[#times+1] = g.minutes end
        end
    end
    if #times < ns.USUAL_RUNS then return nil, #times end
    table.sort(times)
    return times[math.ceil(#times / 2)], #times
end
-- picks: {[number] = index}. How many members cannot stay that long.
function ns.stayShort(picks, minutes)
    local n = 0
    for _, i in pairs(picks or {}) do
        local s = ns.STAYS[i]
        if s and s.minutes and s.minutes < minutes then n = n + 1 end
    end
    return n
end
-- Returns the line, and true when the run is too long. place is nil until the group is at a dungeon.
function ns.stayLine(db, picks, place)
    local n = 0
    for _ in pairs(picks or {}) do n = n + 1 end
    if n == 0 then return "Time: not picked" end
    if n < ns.PACE_SHOW then return "Time: waiting for the others" end
    if not place then return "Time: checked at the dungeon" end
    local usual = ns.usualTime(db, place)
    if not usual then return "Time: No usual time yet" end
    local over = ns.stayShort(picks, usual)
    if over == 0 then return "Time: This run fits" end
    return ("Time: %d member%s cannot stay that long"):format(over, over == 1 and "" or "s"), true
end
function ns.stayText(token, stay) return ("H:%d:%d"):format(token, stay) end

ns.WIPE_CAUSES = {"Pull too big", "Low mana", "Extra enemies", "Missed interrupt", "Other"}
ns.WIPE_VOTES = 3          -- votes needed before the answer shows
ns.WIPE_WINDOW = 600       -- a vote counts for the last wipe within this many seconds
-- The top answer, or nil and why: "few" (under 3 votes) or "split" (two answers lead).
function ns.wipeTop(votes, list)
    local by, n = {}, 0
    for _, c in pairs(votes or {}) do by[c] = (by[c] or 0) + 1; n = n + 1 end
    if n < ns.WIPE_VOTES then return nil, "few", n end
    local best, most, tie = nil, 0, false
    for c, k in pairs(by) do
        if k > most then best, most, tie = c, k, false elseif k == most then tie = true end
    end
    if tie then return nil, "split", n end
    return (list or ns.WIPE_CAUSES)[best], nil, n
end
function ns.wipeLine(votes)
    local top, why, n = ns.wipeTop(votes)
    if top then return "What went wrong: " .. top end
    if why == "split" then return "What went wrong: the votes are split" end
    return ("What went wrong: %d of %d votes"):format(n, ns.WIPE_VOTES)
end

-- First run bonus ------------------------------------------------------------------------------------------------
ns.FIRST_SOULS = 10
ns.FIRST_RUNS_DAY = 2         -- runs a day in which the first run bonus pays (0.230.0)
ns.FIRST_WINDOW = 1800     -- a tick held inside the dungeon still pays this long after the final boss
ns.GROUP_ROLES = {"Tank", "Healer", "Damage"}
local ROLE_LETTER = {Tank = "T", Healer = "H", Damage = "D"}
local ROLE_OF = {T = "Tank", H = "Healer", D = "Damage"}
local function low(name) return ns.shortName(name):lower() end
function ns.placeKey(place, bosses) return ns.dungeonName(place, bosses) or tostring(place or "") end

-- 0.228.0: may this boss be marked by hand? A known dungeon takes only its own bosses. A place with no
-- boss list takes at most RITE_HAND_BOSSES names, so marking can never run on without end.
ns.RITE_HAND_BOSSES = 12
function ns.handBossOK(place, name, marked)
    name = tostring(name or "")
    if name == "" then return false end
    local def = ns.DUNGEON_BOSSES[ns.placeKey(place, name)]
    if not def then return (tonumber(marked) or 0) < ns.RITE_HAND_BOSSES end
    -- Some list entries name a fight, not a unit, so another dead target counts while marks are fewer than the bosses.
    local seen, count = {}, 0
    for _, b in ipairs(def.bosses or {}) do
        if b == name then return true end
        if not seen[b] then seen[b] = true; count = count + 1 end
    end
    for _, w in ipairs(def.wings or {}) do
        for _, b in ipairs(w.bosses or {}) do
            if b == name then return true end
            if not seen[b] then seen[b] = true; count = count + 1 end
        end
    end
    return def.final == name or (not name:find("^Boss %d+$") and (tonumber(marked) or 0) < count)
end
-- The final boss of a dungeon, or of one of its wings.
function ns.isFinalBoss(place, boss)
    local def = ns.DUNGEON_BOSSES[ns.placeKey(place, boss)]
    if not def or not boss then return false end
    if def.final == boss then return true end
    for _, w in ipairs(def.wings or {}) do if w.final == boss then return true end end
    return false
end
-- Whether the run records show this member at this dungeon before, with a boss down. role narrows it to that role.
function ns.ranBefore(db, name, place, role, before, mine)
    place = ns.placeKey(place)
    if mine then
        for _, rc in ipairs(ns.runs(db).list) do
            if ns.placeKey(rc.place, rc.bosses) == place and #rc.bosses > 0 and (rc.start or 0) < before and (not role or rc.role == role) then return true end
        end
    end
    for _, g in ipairs(db.guildRuns or {}) do
        if ns.placeKey(g.place, g.bosses) == place and #(g.bosses or {}) > 0 and (g.start or 0) < before then
            local there = ns.sameName(g.by, name)
            for _, n in ipairs(g.with or {}) do if ns.sameName(n, name) then there = true end end
            for n in pairs(g.reporters or {}) do if ns.sameName(n, name) then there = true end end
            if there and (not role or (g.roles or {})[low(name)] == role) then return true end
        end
    end
    return false
end
-- kind: "here" or "role".
function ns.firstOK(db, name, tick, start, mine)
    return not ns.ranBefore(db, name, tick.place, tick.kind == "role" and tick.role or nil, start, mine)
end
-- Pays once for each member, dungeon and role. Returns true the first time.
function ns.firstPay(db, name, place, role, now)
    db.firstRuns = type(db.firstRuns) == "table" and db.firstRuns or {}
    local key = low(name) .. "|" .. ns.placeKey(place) .. "|" .. tostring(role)
    if db.firstRuns[key] then return false end
    db.firstRuns[key] = now
    return true
end

-- Messages -------------------------------------------------------------------------------------------------------
function ns.paceText(token, pace) return ("P:%d:%d"):format(token, pace) end
function ns.voteText(token, cause) return ("V:%d:%d"):format(token, cause) end
function ns.firstText(tick)
    local kind = tick.kind == "here" and "h" or tick.kind == "role" and "r" or "x"
    return ("N:%s:%s:%s"):format(kind, ROLE_LETTER[tick.role] or "D", tostring(tick.place or ""):gsub("[:|%c]", ""):sub(1, 60))
end
function ns.groupRead(text)
    text = tostring(text)
    local kind, token, value = text:match("^([PVH]):(%d+):(%d)$")
    token, value = tonumber(token), tonumber(value)
    if kind == "P" and ns.PACES[value] then return {kind = "pace", token = token, value = value} end
    if kind == "H" and ns.STAYS[value] then return {kind = "stay", token = token, value = value} end
    if kind == "V" and ns.WIPE_CAUSES[value] then return {kind = "vote", token = token, value = value} end
    local what, role, place = text:match("^N:([hrx]):([THD]):(.+)$")
    if what then return {kind = "first", tick = {kind = what == "h" and "here" or what == "r" and "role" or "none", role = ROLE_OF[role], place = place}} end
    return nil
end

-- What practice walks through, one step for each /bl practice run.
ns.PRACTICE_RUN = {"pace", "first", "wipe", "boss", "leave"}
