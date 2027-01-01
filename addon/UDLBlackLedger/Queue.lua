local _, ns = ...

-- Queue partner (0.166.0, New ideas 46). Two members waiting alone for the same battleground hear of each other, and one
-- click asks to group up and queue as two. The game gives addons no answer about your queue here, so a member says it by
-- hand. Nobody is invited without a click, and a member who hides their queue tells nobody and is told of nobody.
ns.QUEUE_GROUNDS = {{name = "Warsong Gulch", level = 10}, {name = "Arathi Basin", level = 20}, {name = "Alterac Valley", level = 51}}
ns.QUEUE_KEEP = 1200        -- a wait not repeated for this long is over
ns.QUEUE_AGAIN = 600        -- a wait is repeated this often
ns.QUEUE_LONGEST = 3 * 3600 -- and never longer than this
ns.QUEUE_ASK_KEEP, ns.QUEUE_ASK_GAP = 300, 120

local short = ns.shortName
local function low(name) return short(tostring(name or "")):lower() end
local BOOK = {"waits", "asks", "asked", "told"}
function ns.queueBook(db)
    db.queue = type(db.queue) == "table" and db.queue or {}
    local b = db.queue
    for _, k in ipairs(BOOK) do b[k] = type(b[k]) == "table" and b[k] or {} end
    return b                                     -- mine = {bg, since}, private
end
function ns.queueGround(name)
    name = tostring(name or ""):lower()
    if name == "" then return nil end
    for _, g in ipairs(ns.QUEUE_GROUNDS) do if g.name:lower():sub(1, #name) == name then return g.name end end
    local letters = {wsg = "Warsong Gulch", ab = "Arathi Basin", av = "Alterac Valley"}
    return letters[name]
end
-- The next battleground a click chooses, of those your level opens, then none. first: the one you waited for last (0.199.0).
function ns.queueNext(bg, level, first)
    local list = {}
    for _, g in ipairs(ns.QUEUE_GROUNDS) do if (tonumber(level) or 0) >= g.level then table.insert(list, g.name == first and 1 or #list + 1, g.name) end end
    if not bg then return list[1] end
    for i, n in ipairs(list) do if n == bg then return list[i + 1] end end
    return nil
end
-- kind: wait, off, ask or yes. A no is told to nobody.
function ns.buildQueue(me, kind, w, now)
    return '{"schema":"udl.queue-wait","version":1,"by":' .. ns.quote(me) .. ',"kind":' .. ns.quote(kind) .. ',"bg":' .. ns.quote(w and w.bg or "")
        .. ',"since":' .. math.floor(w and w.since or 0) .. ',"at":' .. math.floor(now) .. "}"
end
function ns.receiveQueue(db, record, sender, me, roster, now)
    if not roster[sender] or not ns.sameName(record.by, sender) then return nil, "a member speaks only for themselves" end
    if ns.sameName(sender, me) then return nil, "your own" end
    local at, kind = tonumber(record.at) or 0, record.kind
    if at - now > 300 or now - at > (kind == "wait" and ns.QUEUE_KEEP or ns.QUEUE_ASK_KEEP) then return nil, "too old" end
    local b, k = ns.queueBook(db), low(sender)
    if kind == "wait" then
        local bg = ns.queueGround(record.bg)
        if not bg then return nil, "no such battleground" end
        b.waits[k] = {name = short(sender), bg = bg, since = math.min(at, math.max(at - ns.QUEUE_LONGEST, tonumber(record.since) or at)), at = at}
    elseif kind == "off" then b.waits[k] = nil
    elseif kind == "ask" then
        if b.private or not b.mine or now - b.mine.since > ns.QUEUE_LONGEST then return nil, "not waiting" end
        local bg = ns.queueGround(record.bg)
        if not bg or bg ~= b.mine.bg then return nil, "different battleground" end
        b.asks[k] = {by = short(sender), bg = bg, at = at}
    elseif kind == "yes" then
        if not b.asked[k] or b.asked[k].yes then return nil, "not asked" end
        b.asked[k].yes = true
    else return nil, "unknown kind" end
    return "queue-wait", {kind = kind, by = short(sender)}
end
-- Members waiting alone for the same battleground as you, the longest wait first.
function ns.queueMates(db, now)
    local b, out = ns.queueBook(db), {}
    if not b.mine or b.private then return out end
    for _, w in pairs(b.waits) do if w.bg == b.mine.bg and now - w.at <= ns.QUEUE_KEEP then out[#out+1] = w end end
    table.sort(out, function(x, y) if x.since ~= y.since then return x.since < y.since end return x.name < y.name end)
    return out
end
function ns.queueTrim(db, now)
    local b = ns.queueBook(db)
    for k, w in pairs(b.waits) do if now - w.at > ns.QUEUE_KEEP then b.waits[k] = nil end end
    for _, list in ipairs({b.asks, b.asked}) do for k, a in pairs(list) do if now - a.at > ns.QUEUE_ASK_KEEP then list[k] = nil end end end
    if b.mine and now - b.mine.since > ns.QUEUE_LONGEST then b.mine = nil end
end
function ns.queueMinutes(w, now)
    local m = math.floor(math.max(0, now - w.since) / 60)
    return m < 1 and "just now" or m .. " min"
end
ns.PRACTICE_QUEUE = {"wait", "mate", "yes", "asked"}
