local addonName, ns = ...
-- The Black Ledger: Ask the guild for anything (0.236.0, idea 242).
-- One list for needs that are not fights or runs: an item, a craft, a hand with a quest, spare gear for an alt.
-- An ask stays up while its owner is offline and leaves after 7 days. Its owner closes it, and may name who helped.
-- Shared data is a claim, never proof. No Favor and no Souls. Nothing here is sent without a click.

local DAY = 86400
local low = ns.lowName
ns.NEED_KINDS = {"An item", "A craft", "A hand with a quest", "Gear for an alt", "Something else"}
ns.NEED_DAYS = 7
ns.NEED_OPEN = 3          -- open asks one member may have
ns.NEED_TEXT = 60
ns.NEED_RELAY = 3         -- asks of offline owners one addon passes on at a time
ns.NEED_CLOSED_MAX = 20
ns.addFeature({key = "needs", name = "Ask the guild for anything", line = "A tab on Looking for group: ask for an item, a craft or a hand. Stays 7 days", group = "Guild"})

local function kindOf(k)
    for _, name in ipairs(ns.NEED_KINDS) do if name == k then return name end end
    return nil
end
local function cleanText(t)
    if type(t) ~= "string" then return nil end
    t = t:gsub("[%c|]", " "):gsub("^%s+", ""):gsub("%s+$", "")
    if t == "" or #t > ns.NEED_TEXT then return nil end
    return t
end
local function openOf(all, owner, now, but, directOnly)
    local n = 0
    for id, e in pairs(all) do
        if id ~= but and (not directOnly or not e.relayed) and low(e.owner) == low(owner) and not e.closed and (e.at or 0) + ns.NEED_DAYS * DAY > now then n = n + 1 end
    end
    return n
end
local function prune(all, now)
    -- 0.252.0: an ask saved without a real date goes too.
    for id, e in pairs(all) do if not (e.at and e.at + (ns.NEED_DAYS + 7) * DAY >= now) then all[id] = nil end end
end
local function trimClosed(all, owner)
    local who, rows = low(owner), {}
    for id, e in pairs(all) do
        if type(e) == "table" and e.closed and low(e.owner) == who then
            rows[#rows + 1] = {at = tonumber(e.closed) or tonumber(e.at) or 0, key = id, drop = function() all[id] = nil end}
        end
    end
    ns.newestStay(rows, ns.NEED_CLOSED_MAX)
end

-- An ask. id: the owner's own short id. The owner's name is the sender's, never a field.
ns.addPveRecord("udl.need", {feature = "needs", keep = ns.NEED_DAYS * DAY, heard = "needHeard", label = "Ask",
    id = function(r) return tostring(r.id) end, take = function(db, r, ctx)
    local all = ns.pvePart(db, "needs")
    local kind, text = kindOf(r.kind), cleanText(r.text)
    if type(r.id) ~= "string" or #r.id > 24 or not r.id:match("^[%w]+$") or not kind or not text then return nil, "invalid ask" end
    local id = low(ctx.who) .. "#" .. r.id
    local old = all[id]
    if old and not old.relayed then return id, "known" end
    if r.at + ns.NEED_DAYS * DAY <= ctx.now then return nil, "too old" end
    if openOf(all, ctx.who, ctx.now, id, true) >= ns.NEED_OPEN then return nil, "three open asks at most" end
    prune(all, ctx.now)
    all[id] = {owner = ctx.who, kind = kind, text = text, at = math.min(r.at, ctx.now), closed = old and old.closed, helper = old and old.helper}
    trimClosed(all, ctx.who)
    return id, "ask"
end})

-- Closing an ask. Only its owner may. helper: who helped, or nothing.
ns.addPveRecord("udl.need-close", {feature = "needs", keep = ns.NEED_DAYS * DAY, heard = "needHeard", label = "Ask closed",
    id = function(r) return tostring(r.id) end, take = function(db, r, ctx)
    local all = ns.pvePart(db, "needs")
    if type(r.id) ~= "string" then return nil, "invalid record" end
    local id = low(ctx.who) .. "#" .. r.id
    local e = all[id]
    if not e then return nil, "no such ask" end
    if low(e.owner) ~= low(ctx.who) then return nil, "only its owner closes an ask" end
    if e.closed then return id, "known" end
    local hm, hkey
    if type(r.helper) == "string" and r.helper ~= "" and #r.helper <= 40 then
        if ns.rosterEntry then hm, hkey = ns.rosterEntry(ctx.roster, r.helper) else hm = ctx.roster[r.helper] end
    end
    local helper = hm and (hkey or r.helper) or nil
    e.closed, e.helper = math.min(r.at, ctx.now), helper
    prune(all, ctx.now)
    trimClosed(all, ctx.who)
    return id, "closed"
end})

-- An ask passed on for an owner who is offline, so a member who logs in still sees it. It never replaces the
-- owner's own record, cannot close anything, and is marked as heard from a guildmate.
ns.addPveRecord("udl.need-heard", {feature = "needs", heard = "needHeard", label = "Ask",
    take = function(db, r, ctx)
    local all = ns.pvePart(db, "needs")
    local kind, text, owner = kindOf(r.kind), cleanText(r.text), r.owner
    local madeAt = tonumber(r.madeAt)
    local om, okey
    if type(owner) == "string" then
        if ns.rosterEntry then om, okey = ns.rosterEntry(ctx.roster, owner) else om = ctx.roster[owner] end
    end
    if not om or type(r.id) ~= "string" or not r.id:match("^[%w]+$") or #r.id > 24
        or not kind or not text or not madeAt then return nil, "invalid ask" end
    if om.online then return nil, "owner is online" end
    owner = okey or owner
    if low(owner) == low(ctx.me) then return nil, "your own ask" end
    if madeAt > ctx.now + 600 or madeAt + ns.NEED_DAYS * DAY <= ctx.now then return nil, "too old" end
    local id = low(ns.shortName(owner)) .. "#" .. r.id
    if all[id] then return id, "known" end
    if openOf(all, ns.shortName(owner), ctx.now, id) >= ns.NEED_OPEN then return nil, "three open asks at most" end
    all[id] = {owner = ns.shortName(owner), kind = kind, text = text, at = madeAt, relayed = true}
    return id, "ask"
end})

-- The open asks, newest first unless the reader picks oldest first.
function ns.needList(db, now, oldest)
    local out = {}
    for id, e in pairs(ns.pvePart(db, "needs")) do
        if not e.closed and (e.at or 0) + ns.NEED_DAYS * DAY > now then
            out[#out + 1] = {id = id, owner = e.owner, kind = e.kind, text = e.text, at = e.at, relayed = e.relayed}
        end
    end
    table.sort(out, function(a, b)
        if a.at == b.at then return a.id < b.id end
        if oldest then return a.at < b.at end
        return a.at > b.at
    end)
    return out
end

-- Days an ask has left, at least 1 while it is up.
function ns.needLeft(e, now) return math.max(1, math.ceil((e.at + ns.NEED_DAYS * DAY - now) / DAY)) end

-- The asks this addon passes on: open, of owners who are offline, newest first, a few at most.
function ns.needRelay(db, now, me, roster)
    local out = {}
    for _, e in ipairs(ns.needList(db, now)) do
        local m = ns.rosterEntry and ns.rosterEntry(roster, e.owner) or roster[e.owner]
        if not e.relayed and m and not m.online and low(e.owner) ~= low(me) and #out < ns.NEED_RELAY then
            out[#out + 1] = {owner = e.owner, id = e.id:match("#(.+)$"), kind = e.kind, text = e.text, madeAt = e.at}
        end
    end
    return out
end
