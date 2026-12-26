local _, ns = ...

-- The game log. Each addon records what the game itself reports for its own character, with the
-- guild members in the group at the time. A member attaches entries to deed evidence; Inner Council
-- can then ask the named guild members' addons whether they logged the same event. A member can
-- edit their own log but not anyone else's, so a witness's answer is the real check. Nothing here
-- awards Favor: Inner Council judges every deed.

local MAX_ENTRIES = 3000
local WINDOW = 300 -- seconds either side within which a witness's entry counts as the same event

-- env: now(), zone(), instance() -> inInstance, kind ("pvp", "party", "raid"), name,
--      group() -> {names}, roster() -> {Name = {rank=}}, lifetimeKills() -> number or nil,
--      skills() -> {Name = rank}
function ns.newObserver(db, env)
    local observer = {}
    db.log = db.log or {}
    db.logState = db.logState or {zones = {}, skills = {}}
    local state = db.logState

    -- Guild members in the group. On WoW: Forever the roster names carry surnames ("Duskhelm Ashgrave") while
    -- the group shows first names, so a first name matches too.
    local function guildmates()
        local roster, names = env.roster(), {}
        local first = {}
        for name in pairs(roster) do first[(tostring(name):match("^(%S+)") or name):lower()] = true end
        for _, name in ipairs(env.group() or {}) do
            local short = ns.shortName(name)
            if roster[short] or first[short:lower()] then names[#names+1] = short end
        end
        table.sort(names)
        return names
    end
    observer.guildmates = guildmates

    function observer.add(kind, detail, data)
        state.counter = (state.counter or 0) + 1
        local entry = {id = ("%x%03x"):format(env.now(), state.counter % 4096), t = env.now(), kind = kind,
            detail = detail, zone = env.zone(), with = guildmates(), data = data}
        db.log[#db.log+1] = entry
        while #db.log > MAX_ENTRIES do table.remove(db.log, 1) end
        return entry
    end

    -- Lifetime honorable kills, recorded whenever they change; Paths compare against a baseline.
    function observer.kills()
        local total = env.lifetimeKills()
        if type(total) ~= "number" then return end
        if state.kills and total > state.kills then
            observer.add("kills", ("Honorable kills: %d (+%d)"):format(total, total - state.kills), {total = total, gain = total - state.kills})
        end
        state.kills = total
    end

    function observer.onEvent(event, ...)
        if event == "ZONE_CHANGED_NEW_AREA" or event == "PLAYER_ENTERING_WORLD" then
            local inInstance, kind, name = env.instance()
            if inInstance and (kind == "pvp" or kind == "party" or kind == "raid") and name and state.instance ~= name then
                local label = kind == "pvp" and "Entered battleground" or kind == "raid" and "Entered raid" or "Entered dungeon"
                observer.add(kind == "pvp" and "battleground" or "instance", label .. ": " .. name, {name = name, type = kind})
            end
            state.instance = inInstance and name or nil
            local zone = env.zone()
            if zone and zone ~= "" and not state.zones[zone] then
                state.zones[zone] = true
                observer.add("zone", "Entered zone: " .. zone, {name = zone})
            end
        elseif event == "ENCOUNTER_END" then
            local _, name, _, _, success = ...
            if success == 1 or success == true then
                observer.add("boss", "Boss defeated: " .. tostring(name), {name = tostring(name)})
            end
        elseif event == "UPDATE_BATTLEFIELD_SCORE" then
            local winner = ...
            if winner ~= nil and not state.scored then
                state.scored = true
                -- The winner is 0 for the Horde and 1 for the Alliance.
                local faction = env.faction and env.faction()
                local won = (winner == 0 and faction == "Horde") or (winner == 1 and faction == "Alliance")
                observer.add("battleground", "Battleground finished: " .. tostring(state.instance or env.zone()) .. (won and " (won)" or ""),
                    {name = tostring(state.instance or env.zone()), won = won or nil})
            end
        elseif event == "GROUP_ROSTER_UPDATE" or event == "PARTY_MEMBERS_CHANGED" or event == "RAID_ROSTER_UPDATE" then
            -- Grouping with a guild member: logged once a day for each of them.
            local day = date("!%Y-%m-%d", env.now())
            if state.groupDay ~= day then state.groupDay, state.groupedToday = day, {} end
            local me = env.me and env.me()
            for _, name in ipairs(guildmates()) do
                if not (me and ns.sameName(name, me)) and not state.groupedToday[name] then
                    state.groupedToday[name] = true
                    observer.add("group", "Grouped with " .. name, {name = name})
                end
            end
        elseif event == "CHAT_MSG_GUILD" then
            -- Greeting the guild: only that you spoke in guild chat today is kept, never what you said.
            local _, author = ...
            local day = date("!%Y-%m-%d", env.now())
            if env.me and author and ns.sameName(ns.shortName(author), env.me()) and state.greetDay ~= day then
                state.greetDay = day
                observer.add("greet", "Spoke in guild chat", {})
            end
        elseif event == "PLAYER_PVP_KILLS_CHANGED" then
            observer.kills()
        elseif event == "PLAYER_LEVEL_UP" then
            local level = ...
            observer.add("level", "Reached level " .. tostring(level), {level = level})
        elseif event == "SKILL_LINES_CHANGED" then
            for name, rank in pairs(env.skills() or {}) do
                local before = state.skills[name]
                if before and rank > before then
                    observer.add("skill", ("%s skill %d"):format(name, rank), {name = name, rank = rank})
                end
                state.skills[name] = rank
            end
        elseif event == "QUEST_TURNED_IN" then
            local questId = ...
            observer.add("quest", "Turned in quest " .. tostring(questId), {id = questId})
        end
        if event ~= "UPDATE_BATTLEFIELD_SCORE" and not state.instance then state.scored = nil end
    end

    return observer
end

-- Which kinds of log entries bear on a quest, from what its objectives ask.
local KINDS = {
    {"honorable kill", "kills"}, {"pvp", "battleground"}, {"pvp", "kills"}, {"battleground", "battleground"},
    {"warband", "battleground"}, {"dungeon", "instance"}, {"dungeon", "boss"}, {"raid", "instance"}, {"raid", "boss"},
    {"boss", "boss"}, {"monster", "boss"}, {"scout", "zone"}, {"zone", "zone"}, {"explor", "zone"}, {"travel", "zone"},
    {"level", "level"}, {"profession", "skill"}, {"craft", "skill"}, {"gather", "skill"}, {"quest", "quest"},
}
function ns.logKindsFor(questId)
    local quest = ns.catalog[questId]
    local text = (quest and table.concat(quest.objectives, " ") .. " " .. (quest.evidence or "") or ""):lower()
    local kinds = {}
    for _, pair in ipairs(KINDS) do
        if text:find(pair[1], 1, true) then kinds[pair[2]] = true end
    end
    return kinds
end

-- Log lines to attach to deed evidence: entries of the relevant kinds since the Path was approved.
function ns.logLines(db, questId, since)
    local kinds, lines = ns.logKindsFor(questId), {}
    for _, entry in ipairs(db.log or {}) do
        if kinds[entry.kind] and entry.t >= (since or 0) then
            lines[#lines+1] = ("[BL-LOG %s] %s - %s - %s%s"):format(entry.id, date("!%Y-%m-%d %H:%M", entry.t),
                entry.detail, entry.zone or "?", #entry.with > 0 and (" - with UDL: " .. table.concat(entry.with, ", ")) or " - no UDL witness")
        end
    end
    local path = db.path
    if kinds.kills and path and path.killsBaseline and db.logState and db.logState.kills then
        table.insert(lines, 1, ("[BL-KILLS] Honorable kills since this Path was approved: %d (lifetime %d)")
            :format(db.logState.kills - path.killsBaseline, db.logState.kills))
    end
    -- Proof Capture: each saved screenshot for this quest, by file name (Proof.lua).
    if ns.proofLogLines then
        for i, l in ipairs(ns.proofLogLines(db, questId, since)) do table.insert(lines, i, l) end
    end
    -- A dungeon quest also carries its sacrifices to Myrkul (Sacrifice.lua).
    if ns.sacrificeLogLines then
        for i, l in ipairs(ns.sacrificeLogLines(db, questId, since)) do table.insert(lines, i, l) end
    end
    -- Answered Calls to Arms and Warden saves (Bonds.lua): the call and the kill behind each.
    if ns.bondLogLines then
        for i, l in ipairs(ns.bondLogLines(db, questId, since)) do table.insert(lines, i, l) end
    end
    if #lines > 60 then
        local trimmed = {}
        for i = #lines - 59, #lines do trimmed[#trimmed+1] = lines[i] end
        lines = trimmed
    end
    return lines
end

-- Attached log lines found in evidence text: {id, t, detail, with = {names}}.
function ns.parseLogLines(evidence)
    local found = {}
    -- Logs copied from versions before 0.60.0 used a middle dot between their parts.
    local text = tostring(evidence):gsub(" \194\183 ", " - ")
    for id, y, mo, d, h, mi, detail, rest in text:gmatch(
        "%[BL%-LOG (%x+)%] (%d+)%-(%d+)%-(%d+) (%d+):(%d+) %- ([^\n]-) %- ([^\n]*)") do
        local with = {}
        local names = rest:match("with UDL: (.*)$")
        if names then for name in names:gmatch("[^,%s]+") do with[#with+1] = name end end
        found[#found+1] = {id = id, detail = detail, with = with,
            stamp = ("%s-%s-%s %s:%s"):format(y, mo, d, h, mi)}
    end
    return found
end

-- A question to a witness's addon: did you log this event with this member?
function ns.buildWitnessQuery(member, entry, asker)
    return "{" .. table.concat({
        '"schema":"udl.witness-query"', '"version":1',
        '"id":' .. ns.quote(entry.id), '"member":' .. ns.quote(member),
        '"detail":' .. ns.quote(entry.detail), '"stamp":' .. ns.quote(entry.stamp),
        '"asker":' .. ns.quote(asker),
    }, ",") .. "}"
end

local function stampTime(stamp)
    local y, mo, d, h, mi = tostring(stamp):match("^(%d+)%-(%d+)%-(%d+) (%d+):(%d+)$")
    if not y then return nil end
    return {year = tonumber(y), month = tonumber(mo), day = tonumber(d), hour = tonumber(h), min = tonumber(mi)}
end

-- The witness's addon answers from its own log, without anyone touching it.
function ns.answerWitnessQuery(db, query, me)
    local wanted = stampTime(query.stamp)
    local confirmed = false
    if wanted then
        for _, entry in ipairs(db.log or {}) do
            if entry.detail == query.detail then
                local when = date("!*t", entry.t)
                local diff = math.abs((when.hour * 60 + when.min) - (wanted.hour * 60 + wanted.min))
                local sameDay = when.year == wanted.year and when.month == wanted.month and when.day == wanted.day
                local withMember = false
                for _, name in ipairs(entry.with or {}) do
                    if ns.sameName(name, query.member) then withMember = true end
                end
                if sameDay and diff * 60 <= WINDOW and withMember then confirmed = true; break end
            end
        end
    end
    return "{" .. table.concat({
        '"schema":"udl.witness-answer"', '"version":1',
        '"id":' .. ns.quote(query.id), '"member":' .. ns.quote(query.member),
        '"witness":' .. ns.quote(me), '"confirmed":' .. (confirmed and "true" or "false"),
    }, ",") .. "}"
end
