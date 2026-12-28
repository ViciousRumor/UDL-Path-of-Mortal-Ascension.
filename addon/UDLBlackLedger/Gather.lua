local _, ns = ...

-- Elite quest groups (0.146.0, owner request of December 21, 2026). The quest logs members share (Quests.lua) now say which
-- quests are elite or meant for a group. One click asks the members who need one to join. Asks and answers go as confirmed
-- whispers between addons (schema udl.gather). Nothing is written in chat, and nobody is invited, without a click.

ns.GATHER_KEEP = 900           -- seconds an ask, its answers and the players from public chat are kept
ns.GATHER_GAP = 60             -- least seconds between two asks for the same quest
ns.GATHER_SIZE = 5             -- the group wanted when the game gives no size
ns.GATHER_FALLBACK = 3         -- if no log says which quests are elite: quests this many members need
ns.STRANGERS_MAX = 5
ns.PASS_KEEP = 1800            -- seconds you may pass on a stranger's name after the group
ns.GOOD_KEEP, ns.GOOD_MAX = 30 * 86400, 50

local short = ns.shortName
local function low(name) return short(tostring(name or "")):lower() end

function ns.gatherBook(db)
    db.gather = type(db.gather) == "table" and db.gather or {}
    local g = db.gather
    g.asks = type(g.asks) == "table" and g.asks or {}      -- [asker] = {by, id, title, at, joined}
    g.met = type(g.met) == "table" and g.met or {}         -- [stranger] = {name, class, level, title, at, left}
    return g                                               -- g.mine = {id, title, size, at, asked, yes, strangers}
end
function ns.gatherTrim(db, now)
    local g = ns.gatherBook(db)
    for k, a in pairs(g.asks) do if now - a.at > ns.GATHER_KEEP then g.asks[k] = nil end end
    for k, m in pairs(g.met) do if m.left and now - m.left > ns.PASS_KEEP then g.met[k] = nil end end
    if g.mine and now - g.mine.at > ns.GATHER_KEEP then g.mine = nil end
end

-- Elite and group quests, the ones most online members need first: {{id, title, size, names, mine, count}}.
-- mine: your own quest log. online(name) says who is on. If no log knows which quests are elite, the quests that
-- three or more members need stand in.
function ns.eliteNeeds(db, me, mine, now, online)
    local by, elite, size, known = {}, {}, {}, false
    local function add(name, q, id, isMe)
        if q.elite ~= nil then known = true end
        if q.elite then elite[id] = true end
        if (q.size or 0) > (size[id] or 0) then size[id] = q.size end
        if q.done then return end
        by[id] = by[id] or {id = id, title = q.title, names = {}, count = 0}
        local e = by[id]
        e.count = e.count + 1
        if isMe then e.mine = true else e.names[#e.names+1] = name end
    end
    for _, q in ipairs(mine or {}) do add(short(me), q, q.id, true) end
    for name, l in pairs(ns.questBook(db).logs) do
        if low(name) ~= low(me) and l.at >= now - ns.QUESTLOG_KEEP and (not online or online(name)) then
            for id, q in pairs(l.list) do add(name, q, id, false) end
        end
    end
    local out = {}
    for id, e in pairs(by) do
        e.size = size[id] or 0
        if #e.names > 0 and (elite[id] or (not known and e.count >= ns.GATHER_FALLBACK)) then
            table.sort(e.names)
            out[#out+1] = e
        end
    end
    table.sort(out, function(a, b)
        if a.count ~= b.count then return a.count > b.count end
        return tostring(a.title) < tostring(b.title)
    end)
    return out, known
end
function ns.eliteLine(e)
    return ("%s: %d member%s need%s it%s"):format(e.title, e.count, e.count == 1 and "" or "s", e.count == 1 and "s" or "", e.mine and ", you too" or "")
end

-- Records --------------------------------------------------------------------------------------------------------
-- kind: "ask", "yes" or "stop" (the one who asked called it off).
function ns.buildGather(me, kind, id, title, now)
    return '{"schema":"udl.gather","version":1,"by":' .. ns.quote(me) .. ',"kind":' .. ns.quote(kind) .. ',"id":' .. math.floor(tonumber(id) or 0)
        .. ',"title":' .. ns.quote(tostring(title or ""):sub(1, 60)) .. ',"at":' .. math.floor(tonumber(now) or 0) .. "}"
end
-- Returns "gather" and {kind, by, title}.
function ns.receiveGather(db, record, sender, roster, now)
    if not roster[sender] then return nil, "not a guild member" end
    if not ns.sameName(record.by, sender) then return nil, "a member speaks only for themselves" end
    local at, id = tonumber(record.at) or 0, tonumber(record.id)
    if now - at > ns.GATHER_KEEP or at - now > 300 then return nil, "too old" end
    if not id then return nil, "no quest" end
    local g, by = ns.gatherBook(db), short(sender)
    if record.kind == "ask" then
        g.asks[low(by)] = {by = by, id = id, title = tostring(record.title or ""):sub(1, 60), at = at}
    elseif record.kind == "stop" then
        if not g.asks[low(by)] then return nil, "nothing to stop" end
        g.asks[low(by)] = nil
    elseif record.kind == "yes" then
        local m = g.mine
        if not (m and m.id == id and m.asked[low(by)]) then return nil, "nobody asked" end
        if m.yes[low(by)] then return nil, "said already" end
        m.yes[low(by)] = by
    else return nil, "unknown kind" end
    return "gather", {kind = record.kind, by = by, title = tostring(record.title or ""):sub(1, 60)}
end

-- Players in public chat -----------------------------------------------------------------------------------------
-- Whether a chat line is about this quest: its link, or its name in full.
function ns.wantsQuest(text, id, title)
    local linked = ns.questLinkIn(text)
    if linked then return linked == id end
    title = tostring(title or ""):lower()
    return #title >= 6 and tostring(text):lower():find(title, 1, true) ~= nil
end
function ns.gatherStranger(db, name, now)
    local m = ns.gatherBook(db).mine
    if not m then return false end
    for _, s in ipairs(m.strangers) do if low(s.name) == low(name) then s.at = now; return false end end
    table.insert(m.strangers, 1, {name = short(name), at = now})
    while #m.strangers > ns.STRANGERS_MAX do table.remove(m.strangers) end
    return true
end
function ns.gatherWant(m) return (m.size or 0) > 1 and m.size or ns.GATHER_SIZE end
function ns.gatherWhisper(title) return ("Hi! We are gathering a group for %s. Want to join us?"):format(title) end

-- A good stranger, passed to the recruiters by one click. Only recruiters are told, and nothing is sent to the stranger.
function ns.buildGoodStranger(me, m, now)
    return '{"schema":"udl.good-stranger","version":1,"by":' .. ns.quote(me) .. ',"name":' .. ns.quote(m.name) .. ',"class":' .. ns.quote(m.class or "")
        .. ',"level":' .. math.floor(tonumber(m.level) or 0) .. ',"title":' .. ns.quote(tostring(m.title or ""):sub(1, 60)) .. ',"at":' .. math.floor(now) .. "}"
end
function ns.receiveGoodStranger(db, record, sender, roster, now, may)
    if not roster[sender] then return nil, "not a guild member" end
    if not ns.sameName(record.by, sender) then return nil, "a member speaks only for themselves" end
    if not may then return nil, "for recruiters only" end
    local name = short(tostring(record.name or "")):gsub("[%c|]", ""):sub(1, 24)
    if name == "" then return nil, "no name" end
    for rname in pairs(roster) do if low(rname) == low(name) then return nil, "already in the guild" end end
    db.goodStrangers = type(db.goodStrangers) == "table" and db.goodStrangers or {}
    local list, entry = db.goodStrangers, nil
    for i = #list, 1, -1 do
        if low(list[i].name) == low(name) then entry = table.remove(list, i) elseif now - list[i].at > ns.GOOD_KEEP then table.remove(list, i) end
    end
    entry = entry or {name = name, by = {}}
    local known = false
    for _, b in ipairs(entry.by) do if ns.sameName(b, sender) then known = true end end
    if not known then entry.by[#entry.by+1] = short(sender) end
    entry.class, entry.level, entry.title, entry.at = tostring(record.class or ""):sub(1, 12), tonumber(record.level) or 0, tostring(record.title or ""):sub(1, 60), now
    table.insert(list, 1, entry)
    while #list > ns.GOOD_MAX do table.remove(list) end
    return "good-stranger", entry
end
function ns.goodStrangerLine(e)
    return ("%s%s, from %s"):format(e.name, (e.level or 0) > 0 and (", level %d %s"):format(e.level, e.class) or "", table.concat(e.by, " and "))
end
-- What practice walks through, one step for each /bl practice gather.
ns.PRACTICE_GATHER = {"asked", "list", "answers", "stranger", "after"}
