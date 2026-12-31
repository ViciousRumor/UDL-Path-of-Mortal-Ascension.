local _, ns = ...

-- Past the cap (0.152.0, owner request of December 21, 2026). Each week the game stops giving rank points at a cap. A capped
-- member sees who in the guild still needs them, and earns bonus Souls for finishing a battleground beside one of them.
-- Where the game hides rank points, members tick I am capped by hand. The tick ends with the week.
ns.CAP_LEVEL = 10          -- battlegrounds open here
ns.CAP_A_DAY = 3
ns.CAP_KEEP = 14 * 86400   -- a member not heard from for two weeks leaves the list
ns.CAP_ASK_KEEP = 300      -- an ask to queue stands this long
ns.CAP_ASK_GAP = 120       -- before the same member may be asked again

local short = ns.shortName
local function low(name) return short(tostring(name or "")):lower() end
local BOOK = {"members", "asks", "asked"}
function ns.capBook(db)
    db.cap = type(db.cap) == "table" and db.cap or {}
    local b = db.cap
    for _, k in ipairs(BOOK) do b[k] = type(b[k]) == "table" and b[k] or {} end
    return b                    -- hand: the end of the week you ticked. private: not shared. bonus = {day, n}
end
-- When this week ends, rounded to the hour. Without the game's own answer: Tuesday, 15:00 UTC.
function ns.weekEnd(now, left)
    if tonumber(left) then return math.floor((now + left) / 3600 + .5) * 3600 end
    local tuesday = 5 * 86400 + 15 * 3600     -- the first of 1970: January 6
    return tuesday + math.ceil((now - tuesday + 1) / 604800) * 604800
end
-- You: capped or not, what the game showed, and whether it was ticked by hand. The game's own answer always wins.
function ns.capMine(db, have, cap, now)
    if tonumber(have) and tonumber(cap) and cap > 0 then return have >= cap, have, cap, false end
    return (tonumber(ns.capBook(db).hand) or 0) > now, nil, nil, true
end
-- Tick or untick by hand, until the week ends.
function ns.capTick(db, now, ends)
    local b = ns.capBook(db)
    b.hand = (tonumber(b.hand) or 0) <= now and ends or nil
    return b.hand ~= nil
end

function ns.buildCap(me, c, now)
    local off = c and c.off and true or false
    return '{"schema":"udl.rank-progress","version":1,"by":' .. ns.quote(me) .. ',"off":' .. (off and 1 or 0)
        .. ',"capped":' .. ((not off and c.capped) and 1 or 0)
        .. ',"have":' .. (off and 0 or math.floor(tonumber(c.have) or 0))
        .. ',"cap":' .. (off and 0 or math.floor(tonumber(c.cap) or 0))
        .. ',"ends":' .. (off and 0 or math.floor(tonumber(c.ends) or 0)) .. ',"at":' .. math.floor(now) .. "}"
end
function ns.receiveCap(db, record, sender, me, roster, now)
    if not roster[sender] then return nil, "not a guild member" end
    if not ns.sameName(record.by, sender) then return nil, "a member speaks only for themselves" end
    local at = tonumber(record.at) or 0
    if at > now + 300 or now - at > ns.CAP_KEEP then return nil, "wrong time" end
    local list, k = ns.capBook(db).members, low(sender)
    if ns.sameName(sender, me) then return nil, "your own" end
    if list[k] and at < (list[k].at or 0) then return nil, "older" end
    local off = tonumber(record.off) == 1
    list[k] = {name = short(sender), off = off or nil, capped = not off and tonumber(record.capped) == 1 or false,
        have = off and 0 or (tonumber(record.have) or 0), cap = off and 0 or (tonumber(record.cap) or 0),
        ends = off and 0 or (tonumber(record.ends) or 0), at = at}
    return "rank-progress", short(sender)
end
-- A member who shares and still needs rank points. A cap from last week is over.
function ns.capNeeds(m, now) return m ~= nil and not m.off and (not m.capped or now >= m.ends) and now - m.at <= ns.CAP_KEEP end
-- Everyone who still needs them, by name, and how many of them are online.
function ns.capNeedy(db, now, online)
    local out, on = {}, 0
    for _, m in pairs(ns.capBook(db).members) do
        if ns.capNeeds(m, now) then
            local here = online(m.name) and true or false
            if here then on = on + 1 end
            out[#out+1] = {name = m.name, online = here, have = m.have, cap = now < m.ends and m.cap or 0}
        end
    end
    table.sort(out, function(a, b) if a.online ~= b.online then return a.online end return a.name < b.name end)
    return out, on
end
function ns.capLine(n) return "You are capped. " .. (n == 1 and "1 guildmate still needs" or n .. " guildmates still need") .. " rank points" end

-- Asks to queue. kind: "ask" or "yes". A no is told to nobody.
function ns.buildCapAsk(me, kind, now)
    return '{"schema":"udl.queue-ask","version":1,"by":' .. ns.quote(me) .. ',"kind":' .. ns.quote(kind) .. ',"at":' .. math.floor(now) .. "}"
end
function ns.receiveCapAsk(db, record, sender, roster, now)
    if not roster[sender] or not ns.sameName(record.by, sender) then return nil, "a member speaks only for themselves" end
    local at = tonumber(record.at) or 0
    if now - at > ns.CAP_ASK_KEEP or at - now > 300 then return nil, "too old" end
    local b, k = ns.capBook(db), low(sender)
    if record.kind == "ask" then b.asks[k] = {by = short(sender), at = at}
    elseif record.kind == "yes" then
        if not b.asked[k] or b.asked[k].yes then return nil, "not asked" end
        b.asked[k].yes = true
    else return nil, "unknown kind" end
    return "queue-ask", {kind = record.kind, by = short(sender)}
end
function ns.capTrim(db, now)
    local b = ns.capBook(db)
    for k, m in pairs(b.members) do if now - m.at > ns.CAP_KEEP then b.members[k] = nil end end
    for _, list in ipairs({b.asks, b.asked}) do for k, a in pairs(list) do if now - a.at > ns.CAP_ASK_KEEP then list[k] = nil end end end
end
-- The match is over. names: the guildmates who finished it with you. Returns who it was paid for and how many are left today.
function ns.capBonus(db, capped, names, day, now)
    if not capped then return nil, "not capped" end
    local b, who = ns.capBook(db), nil
    for _, n in ipairs(names) do if not who and ns.capNeeds(b.members[low(n)], now) then who = n end end
    if not who then return nil, "nobody needs them" end
    if not (type(b.bonus) == "table" and b.bonus.day == day) then b.bonus = {day = day, n = 0} end
    if b.bonus.n >= ns.CAP_A_DAY then return nil, "3 today" end
    b.bonus.n = b.bonus.n + 1
    return who, ns.CAP_A_DAY - b.bonus.n
end
ns.CAP_SAME = 300   -- seconds: after a reload, the end of a match in the same battleground this soon is the same match
ns.PRACTICE_CAP = {"tick", "yes", "match", "asked"}
