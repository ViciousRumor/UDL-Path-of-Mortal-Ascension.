local _, ns = ...

-- Group quests (0.93.0). Each member's quest log, told to the guild in one small record, gives three things:
-- the group quest list (who has each quest, who lacks it, progress), Share all, and guildmates on the same
-- quest. Quest givers for Before you go and the Turn-in reminder come from Questie when it is installed and
-- shares its data (read at runtime in Panel.lua, never copied). Nothing here verifies anything.

ns.QUESTLOG_MAX = 25            -- quests told in one record
ns.QUESTLOG_KEEP = 7200         -- seconds a member's quest log is trusted
ns.QUESTLOG_GAP = 60            -- least seconds between two records while in a group
ns.QUESTLOG_GAP_SOLO = 300      -- and while alone
ns.QUEST_MATCH_LINES = 4        -- guild matches shown on the tracker

local short = ns.shortName

function ns.questBook(db)
    db.questBook = type(db.questBook) == "table" and db.questBook or {}
    local b = db.questBook
    b.logs = type(b.logs) == "table" and b.logs or {}           -- [member] = {at, list = {[id] = {title, have, need, done}}}
    b.starters = type(b.starters) == "table" and b.starters or {} -- [item id] = time first flagged
    return b
end
local function clean(title) return (tostring(title or ""):gsub("[:;|]", " "):sub(1, 40)) end
-- list: {{id, title, have, need, done}}. One record: "id:title:have:need:done;...".
function ns.buildQuestLog(me, list, now)
    local parts, elite, read = {}, {}, false
    for i, q in ipairs(list) do
        if i > ns.QUESTLOG_MAX then break end
        if q.elite ~= nil then read = true end
        if q.elite then elite[#elite+1] = ("%d:%d"):format(q.id, math.floor(tonumber(q.size) or 0)) end
        parts[#parts+1] = ("%d:%s:%d:%d:%d"):format(q.id, clean(q.title), q.have or 0, q.need or 0, q.done and 1 or 0)
    end
    return '{"schema":"udl.questlog","version":1,"by":' .. ns.quote(me) .. ',"q":' .. ns.quote(table.concat(parts, ";"))
        -- 0.146.0: elite and group quests as id:size. "-" when none is, left out when the game does not say.
        .. (read and ',"e":' .. ns.quote(#elite > 0 and table.concat(elite, ",") or "-") or "")
        .. ',"at":' .. math.floor(tonumber(now) or 0) .. "}"
end
function ns.receiveQuestLog(db, record, sender, roster, now)
    if not roster[sender] then return nil, "not a guild member" end
    if not ns.sameName(record.by, sender) then return nil, "a member sends only their own quest log" end
    local list, n = {}, 0
    for part in tostring(record.q or ""):gmatch("[^;]+") do
        local id, title, have, need, done = part:match("^(%d+):([^:]*):(%d+):(%d+):([01])$")
        if id and n < ns.QUESTLOG_MAX then
            n = n + 1
            list[tonumber(id)] = {title = title, have = tonumber(have), need = tonumber(need), done = done == "1"}
        end
    end
    if type(record.e) == "string" then
        for _, q in pairs(list) do q.elite = false end
        for id, size in record.e:gmatch("(%d+):(%d+)") do
            local q = list[tonumber(id)]
            if q then q.elite, q.size = true, math.min(40, tonumber(size)) end
        end
    end
    ns.questBook(db).logs[short(sender)] = {at = now, list = list}
    return "questlog", short(sender)
end
function ns.questLogOf(db, name, now)
    local l = ns.questBook(db).logs[short(name)]
    if l and l.at >= now - ns.QUESTLOG_KEEP then return l end
end
function ns.questTrim(db, now)
    local b = ns.questBook(db)
    for name, l in pairs(b.logs) do if l.at < now - ns.QUESTLOG_KEEP then b.logs[name] = nil end end
end
local function progress(q)
    if q.done then return "done" end
    if (q.need or 0) > 0 then return ("%d/%d"):format(q.have or 0, q.need) end
    return "has it"
end
-- Every quest in the group. mine: your own list. names: the group, you included.
-- Returns {{id, title, have = {name = progress text}, lack = {names}, count}}, the most shared first, and the
-- group members whose quest log is not known.
function ns.groupQuests(db, me, names, mine, now)
    local logs, unknown = {}, {}
    for _, name in ipairs(names) do
        if ns.sameName(name, me) then
            local list = {}
            for _, q in ipairs(mine) do list[q.id] = q end
            logs[short(name)] = list
        else
            local l = ns.questLogOf(db, name, now)
            if l then logs[short(name)] = l.list else unknown[#unknown+1] = short(name) end
        end
    end
    local byId = {}
    for name, list in pairs(logs) do
        for id, q in pairs(list) do
            byId[id] = byId[id] or {id = id, title = q.title, have = {}, lack = {}, count = 0}
            byId[id].have[name] = progress(q)
            byId[id].count = byId[id].count + 1
        end
    end
    local out = {}
    for _, g in pairs(byId) do
        for name in pairs(logs) do if not g.have[name] then g.lack[#g.lack+1] = name end end
        table.sort(g.lack)
        out[#out+1] = g
    end
    table.sort(out, function(a, b)
        if a.count ~= b.count then return a.count > b.count end
        return tostring(a.title) < tostring(b.title)
    end)
    table.sort(unknown)
    return out, unknown
end
-- One line for a group quest.
function ns.groupQuestLine(g, me)
    local mine = g.have[short(me)]
    local others = {}
    for name, p in pairs(g.have) do if not ns.sameName(name, short(me)) then others[#others+1] = name .. " " .. p end end
    table.sort(others)
    local text = g.title .. ": " .. (mine and ("you " .. mine) or "you lack it")
    if #others > 0 then text = text .. ", " .. table.concat(others, ", ") end
    if #g.lack > 0 and not (#g.lack == 1 and ns.sameName(g.lack[1], short(me))) then
        local lack = {}
        for _, n in ipairs(g.lack) do if not ns.sameName(n, short(me)) then lack[#lack+1] = n end end
        if #lack > 0 then text = text .. ". Lacks: " .. table.concat(lack, ", ") end
    end
    return text
end
-- Guildmates outside your group on one of your quests: {{id, title, names}}, the most shared first.
function ns.questMatches(db, me, names, mine, now, online)
    local inGroup = {}
    for _, n in ipairs(names) do inGroup[short(n)] = true end
    inGroup[short(me)] = true
    local out = {}
    for _, q in ipairs(mine) do
        if not q.done then
            local who = {}
            for name, l in pairs(ns.questBook(db).logs) do
                if not inGroup[name] and l.at >= now - ns.QUESTLOG_KEEP and l.list[q.id] and not l.list[q.id].done and (not online or online(name)) then who[#who+1] = name end
            end
            if #who > 0 then
                table.sort(who)
                out[#out+1] = {id = q.id, title = q.title, names = who}
            end
        end
    end
    table.sort(out, function(a, b)
        if #a.names ~= #b.names then return #a.names > #b.names end
        return tostring(a.title) < tostring(b.title)
    end)
    return out
end
-- A stable text of your list, to tell when it changed.
function ns.questLogKey(list)
    local parts = {}
    for _, q in ipairs(list) do parts[#parts+1] = ("%d:%d:%d"):format(q.id, q.have or 0, q.done and 1 or 0) end
    table.sort(parts)
    return table.concat(parts, ";")
end
function ns.questSample(db, now, me)
    local b = ns.questBook(db)
    b.logs = {
        Morth = {at = now, list = {[101] = {title = "Elixir of Suffering", have = 3, need = 8}, [102] = {title = "Battle of Hillsbrad", have = 0, need = 0, done = true}}},
        Bone = {at = now, list = {[101] = {title = "Elixir of Suffering", have = 8, need = 8, done = true}}},
        Ghoul = {at = now, list = {[103] = {title = "Souvenirs of Death", have = 12, need = 30}}},
    }
    return b, {{id = 101, title = "Elixir of Suffering", have = 5, need = 8, pushable = true}, {id = 103, title = "Souvenirs of Death", have = 4, need = 30, pushable = true}},
        {me, "Morth", "Bone"}
end
