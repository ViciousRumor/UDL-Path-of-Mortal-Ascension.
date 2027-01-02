local _, ns = ...

-- The game log. Each addon records what the game itself reports for its own character, with the
-- guild members in the group at the time. A member attaches entries to deed evidence; Inner Council
-- can then ask the named guild members' addons whether they logged the same event. A member can
-- edit their own log but not anyone else's, so a witness's answer is the real check. Nothing here
-- awards Favor: Inner Council judges every deed.

local MAX_ENTRIES = 3000
local WINDOW = 300 -- seconds either side within which a witness's entry counts as the same event
local function readable(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) end

-- env: now(), zone(), instance() -> inInstance, kind ("pvp", "party", "raid"), name,
--      group() -> {names}, roster() -> {Name = {rank=}}, lifetimeKills() -> number or nil,
--      skills() -> {Name = rank}
function ns.newObserver(db, env)
    local observer = {}
    local function logState()
        if type(db.logState) ~= "table" then db.logState = {} end
        local s = db.logState
        if type(s.zones) ~= "table" then s.zones = {} end
        if type(s.skills) ~= "table" then s.skills = {} end
        return s
    end
    if type(db.log) ~= "table" then db.log = {} end
    logState()

    -- Guild members in the group. On WoW: Forever the roster names carry surnames ("Duskhelm Ashgrave") while
    -- the group shows first names, so a first name matches too.
    local function guildmates()
        local roster, names, seen = env.roster and env.roster() or {}, {}, {}
        for _, name in ipairs(env.group and env.group() or {}) do
            if readable(name) and type(name) == "string" then
                local m, k
                if ns.rosterEntry then
                    m, k = ns.rosterEntry(roster, name)
                else
                    local short = ns.shortName(name)
                    if roster[short] then m, k = roster[short], short end
                end
                if m and k and not seen[k] then
                    seen[k] = true
                    names[#names+1] = k
                end
            end
        end
        table.sort(names)
        return names
    end
    observer.guildmates = guildmates

    function observer.add(kind, detail, data)
        local state = logState()
        if type(db.log) ~= "table" then db.log = {} end
        state.counter = (state.counter or 0) + 1
        local now = env.now and env.now() or 0
        if not readable(now) or type(now) ~= "number" then now = 0 end
        local z = env.zone and env.zone()
        local entry = {id = ("%x%03x"):format(now, state.counter % 4096), t = now, kind = kind,
            detail = detail, zone = readable(z) and type(z) == "string" and z or "", with = guildmates(), data = data}
        db.log[#db.log+1] = entry
        while #db.log > MAX_ENTRIES do
            if ns.dailyNoteDrop and type(db.log[1]) == "table" and db.log[1].kind ~= "zone" then
                ns.dailyNoteDrop(db, db.log[1])
            end
            table.remove(db.log, 1)
        end
        return entry
    end

    local function dailyKey(now)
        if not readable(now) or type(now) ~= "number" then return nil end
        if ns.dailyDay and ns.dayKey then
            return ns.dayKey(ns.dailyDay(db, now) * 86400)
        end
        return date("%Y-%m-%d", now)
    end

    -- Lifetime honorable kills, recorded whenever they change; Paths compare against a baseline.
    function observer.kills()
        local state = logState()
        local total = env.lifetimeKills and env.lifetimeKills()
        if not readable(total) or type(total) ~= "number" then return end
        if state.kills and total > state.kills then
            observer.add("kills", ("Honorable kills: %d (+%d)"):format(total, total - state.kills), {total = total, gain = total - state.kills})
        end
        state.kills = total
    end

    function observer.onEvent(event, ...)
        if not readable(event) then return end
        local state = logState()
        if event == "ZONE_CHANGED_NEW_AREA" or event == "PLAYER_ENTERING_WORLD" then
            local inInstance, kind, name = env.instance()
            if not readable(inInstance) then inInstance = nil end
            if not readable(kind) then kind = nil end
            if not readable(name) or type(name) ~= "string" then name = nil end
            local isInitial, isReload = ...
            if not readable(isInitial) then isInitial = nil end
            if not readable(isReload) then isReload = nil end
            local reentered = event == "PLAYER_ENTERING_WORLD" and not isInitial and not isReload
            local nextInst = inInstance and name or nil
            if reentered or state.instance ~= nextInst then state.scored = nil end
            if inInstance and (kind == "pvp" or kind == "party" or kind == "raid") and name and (state.instance ~= name or (reentered and kind == "pvp")) then
                local label = kind == "pvp" and "Entered battleground" or kind == "raid" and "Entered raid" or "Entered dungeon"
                observer.add(kind == "pvp" and "battleground" or "instance", label .. ": " .. name, {name = name, type = kind})
            end
            state.instance = nextInst
            local zone = env.zone()
            if readable(zone) and type(zone) == "string" and zone ~= "" and not state.zones[zone] then
                state.zones[zone] = true
                observer.add("zone", "Entered zone: " .. zone, {name = zone})
            end
        elseif event == "ENCOUNTER_END" then
            local _, name, _, _, success = ...
            if readable(success) and (success == 1 or success == true) and readable(name) then
                observer.add("boss", "Boss defeated: " .. tostring(name), {name = tostring(name)})
            end
        elseif event == "UPDATE_BATTLEFIELD_SCORE" then
            local winner = ...
            if readable(winner) and not state.scored then
                -- The winner is 0 for the Horde and 1 for the Alliance.
                local faction = env.faction and env.faction()
                if not readable(faction) then faction = nil end
                local won = (winner == 0 and faction == "Horde") or (winner == 1 and faction == "Alliance")
                local z = env.zone and env.zone()
                local place = state.instance or (readable(z) and z or "")
                observer.add("battleground", "Battleground finished: " .. tostring(place) .. (won and " (won)" or ""),
                    {name = tostring(place), won = won or nil})
                state.scored = true
            end
        elseif event == "GROUP_ROSTER_UPDATE" or event == "PARTY_MEMBERS_CHANGED" or event == "RAID_ROSTER_UPDATE" then
            -- Grouping with a guild member: logged once a day for each of them.
            local now = env.now and env.now()
            if not readable(now) or type(now) ~= "number" then return end
            local day = dailyKey(now)
            if not day then return end
            if state.groupDay ~= day or type(state.groupedToday) ~= "table" then state.groupDay, state.groupedToday = day, {} end
            local me = env.me and env.me()
            if not readable(me) then me = nil end
            local roster = env.roster and env.roster() or {}
            local meKey = me and ns.rosterEntry and select(2, ns.rosterEntry(roster, me))
            for _, name in ipairs(guildmates()) do
                if not (me and (ns.sameName(name, me) or (meKey and name == meKey))) and not state.groupedToday[name] then
                    state.groupedToday[name] = true
                    observer.add("group", "Grouped with " .. name, {name = name})
                end
            end
        elseif event == "CHAT_MSG_GUILD" then
            -- Greeting the guild: only that you spoke in guild chat today is kept, never what you said.
            local _, author = ...
            local now = env.now and env.now()
            if not readable(now) or type(now) ~= "number" then return end
            local day = dailyKey(now)
            if not day then return end
            local me = env.me and env.me()
            if readable(me) and readable(author) and type(author) == "string" and ns.sameName(ns.shortName(author), me) and state.greetDay ~= day then
                state.greetDay = day
                observer.add("greet", "Spoke in guild chat", {})
            end
        elseif event == "PLAYER_PVP_KILLS_CHANGED" then
            observer.kills()
        elseif event == "PLAYER_LEVEL_UP" then
            local level = ...
            if readable(level) then
                observer.add("level", "Reached level " .. tostring(level), {level = level})
            end
        elseif event == "SKILL_LINES_CHANGED" then
            for name, rank in pairs(env.skills and env.skills() or {}) do
                if readable(name) and readable(rank) and type(rank) == "number" then
                    local before = state.skills[name]
                    if before and rank > before then
                        observer.add("skill", ("%s skill %d"):format(name, rank), {name = name, rank = rank})
                    end
                    state.skills[name] = rank
                end
            end
        elseif event == "QUEST_TURNED_IN" then
            local questId = ...
            if readable(questId) then
                observer.add("quest", "Turned in quest " .. tostring(questId), {id = questId})
            end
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
    {"group", "group"}, {"guild activit", "group"}, {"guild activit", "instance"},
    {"guild activit", "battleground"}, {"guild activit", "boss"}, {"guild activit", "quest"},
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
    local kinds, logs, head = ns.logKindsFor(questId), {}, {}
    for _, entry in ipairs(db.log or {}) do
        local t = type(entry) == "table" and tonumber(entry.t)
        if t and kinds[entry.kind] and t >= (since or 0) then
            local with = type(entry.with) == "table" and entry.with or {}
            local stamp = t >= 0 and date("!%Y-%m-%d %H:%M", t) or "?"
            logs[#logs+1] = ("[BL-LOG %s] %s - %s - %s%s"):format(tostring(entry.id or ""), stamp,
                tostring(entry.detail or ""), entry.zone or "?", #with > 0 and (" - with UDL: " .. table.concat(with, ", ")) or " - no UDL witness")
        end
    end
    local path = db.path
    if kinds.kills and path and path.killsBaseline and db.logState and db.logState.kills then
        head[#head+1] = ("[BL-KILLS] Honorable kills since this Path was approved: %d (lifetime %d)")
            :format(db.logState.kills - path.killsBaseline, db.logState.kills)
    end
    if ns.bondLogLines then
        for _, l in ipairs(ns.bondLogLines(db, questId, since)) do head[#head+1] = l end
    end
    if ns.sacrificeLogLines then
        for _, l in ipairs(ns.sacrificeLogLines(db, questId, since)) do head[#head+1] = l end
    end
    if ns.proofLogLines then
        for _, l in ipairs(ns.proofLogLines(db, questId, since)) do head[#head+1] = l end
    end
    local lines = {}
    local keepHead = math.min(60, #head)
    for i = 1, keepHead do lines[#lines+1] = head[i] end
    local room = 60 - #lines
    if room > 0 then
        local startLog = math.max(1, #logs - room + 1)
        for i = startLog, #logs do lines[#lines+1] = logs[i] end
    end
    return lines
end

-- Attached log lines found in evidence text: {id, t, detail, with = {names}}.
function ns.parseLogLines(evidence)
    local found = {}
    -- Logs copied from versions before 0.60.0 used a middle dot between their parts.
    local text = ("\n" .. tostring(evidence or "")):gsub(" \194\183 ", " - ")
    for id, y, mo, d, h, mi, detail, rest in text:gmatch(
        "\n%[BL%-LOG (%x+)%] (%d+)%-(%d+)%-(%d+) (%d+):(%d+) %- ([^\n]-) %- ([^\n]*)") do
        local with = {}
        local names = rest:match("with UDL: (.*)$")
        if names then
            for name in names:gmatch("[^,]+") do
                name = name:gsub("^%s+", ""):gsub("%s+$", "")
                if name ~= "" then with[#with+1] = name end
            end
        end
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

local function stampMinutes(y, mo, d, h, mi)
    if mo <= 2 then y = y - 1; mo = mo + 12 end
    local days = 365 * y + math.floor(y / 4) - math.floor(y / 100) + math.floor(y / 400) + math.floor((153 * mo - 457) / 5) + d
    return days * 1440 + h * 60 + mi
end

local function stampTime(stamp)
    local y, mo, d, h, mi = tostring(stamp):match("^(%d+)%-(%d+)%-(%d+) (%d+):(%d+)$")
    y, mo, d, h, mi = tonumber(y), tonumber(mo), tonumber(d), tonumber(h), tonumber(mi)
    if not (y and mo >= 1 and mo <= 12 and d >= 1 and d <= 31 and h <= 23 and mi <= 59) then return nil end
    return stampMinutes(y, mo, d, h, mi)
end

local SHARED_PREFIXES = {
    "^Boss defeated:",
    "^Entered dungeon:",
    "^Entered raid:",
    "^Entered battleground:",
    "^Battleground finished:",
    "^Honorable kills:",
    "^Grouped with ",
}
function ns.witnessSharedDetail(detail)
    if type(detail) ~= "string" then return false end
    for i = 1, #SHARED_PREFIXES do
        if detail:find(SHARED_PREFIXES[i]) then return true end
    end
    return false
end

-- The witness's addon answers from its own log, without anyone touching it.
function ns.answerWitnessQuery(db, query, me, roster)
    local wanted = stampTime(query.stamp)
    local qKey = roster and ns.rosterEntry and select(2, ns.rosterEntry(roster, query.member))
    local qDetail = tostring(query.detail or "")
    local isKills = qDetail:find("^Honorable kills:") ~= nil
    local isGroup = qDetail:find("^Grouped with ") ~= nil
    local confirmed = false
    if wanted then
        for _, entry in ipairs(db.log or {}) do
            local matches = type(entry) == "table" and type(entry.t) == "number" and entry.t >= 0
            if matches then
                if isKills then
                    matches = entry.kind == "kills" or (type(entry.detail) == "string" and entry.detail:find("^Honorable kills:") ~= nil)
                elseif isGroup then
                    matches = entry.kind == "group" or (type(entry.detail) == "string" and entry.detail:find("^Grouped with ") ~= nil)
                else
                    matches = entry.detail == query.detail
                end
            end
            if matches then
                local when = date("!*t", entry.t)
                if type(when) == "table" then
                    local diff = math.abs(stampMinutes(when.year, when.month, when.day, when.hour, when.min) - wanted)
                    local withMember = false
                    for _, name in ipairs(entry.with or {}) do
                        if ns.sameName(name, query.member) or (qKey and select(2, ns.rosterEntry(roster, name)) == qKey) then withMember = true end
                    end
                    if not withMember and isGroup then
                        local gName = type(entry.data) == "table" and entry.data.name
                            or (type(entry.detail) == "string" and entry.detail:match("^Grouped with (.+)$"))
                        if gName and (ns.sameName(gName, query.member) or (qKey and select(2, ns.rosterEntry(roster, gName)) == qKey)) then
                            withMember = true
                        end
                    end
                    if diff * 60 <= WINDOW and withMember then confirmed = true; break end
                end
            end
        end
    end
    return "{" .. table.concat({
        '"schema":"udl.witness-answer"', '"version":1',
        '"id":' .. ns.quote(query.id), '"member":' .. ns.quote(query.member),
        '"witness":' .. ns.quote(me), '"confirmed":' .. (confirmed and "true" or "false"),
    }, ",") .. "}"
end
