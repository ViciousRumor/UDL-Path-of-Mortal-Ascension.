local _, ns = ...

-- Bring me there (0.150.0, owner request of December 21, 2026). During a guild event in the open world a member asks those
-- already there for a group invite, which also puts them on the same layer. The first to click sends it, and the others see
-- it was answered. Nothing is ever invited or accepted without a click.
ns.BRING_KEEP = 300        -- an ask stands this long
ns.BRING_GAP = 30          -- seconds before you may ask again
ns.BRING_EARLY = 15        -- minutes before the start an event counts as on
ns.BRING_LONG = 180        -- minutes an event without an end counts as on
ns.BRING_KINDS = {Other = true, Drill = true, ["Duel night"] = true}   -- open world only: guild messages wait inside instances

-- 0.250.0: these too, when a place is set. Nobody can bring you to Anywhere.
ns.BRING_PLACED = {Sermon = true, ["Guild hunt"] = true, ["Guild contest"] = true}

local short = ns.shortName
local function low(name) return short(tostring(name or "")):lower() end
function ns.bringBook(db)
    db.bringme = type(db.bringme) == "table" and db.bringme or {}
    local b = db.bringme
    b.asks = type(b.asks) == "table" and b.asks or {}
    b.here = type(b.here) == "table" and b.here or {}
    return b                    -- b.mine = {event, at, sent, full = {}}
end
-- Is this event on now? minutes: how long it lasts, when known.
function ns.eventOn(e, realmNow, minutes)
    if type(e) ~= "table" or e.cancelled or not (ns.BRING_KINDS[e.kind] or ns.BRING_PLACED[e.kind] and e.place ~= ns.HUNT_ANY) or type(e.startsAt) ~= "string" then return false end
    local gone = ns.whenToMinutes(realmNow) - ns.whenToMinutes(e.startsAt)
    return gone >= -ns.BRING_EARLY and gone <= (minutes or ns.BRING_LONG)
end
-- Does the event's place name where you stand? Either may be the longer one: Tarren Mill, Hillsbrad Foothills.
function ns.placeMatches(place, zone, sub)
    place = tostring(place or ""):lower()
    for _, z in ipairs({zone or "", sub or ""}) do
        z = z:lower()
        if #z > 3 and #place > 3 and (place:find(z, 1, true) or z:find(place, 1, true)) then return true end
    end
    return false
end

-- kind: "ask", "sent", "full" or "stop". to and ask name the ask that is answered.
function ns.buildBring(me, kind, event, at, to, ask)
    return '{"schema":"udl.bringme","version":1,"by":' .. ns.quote(me) .. ',"kind":' .. ns.quote(kind) .. ',"event":' .. ns.quote(event or "")
        .. ',"to":' .. ns.quote(to or "") .. ',"ask":' .. math.floor(tonumber(ask) or 0) .. ',"at":' .. math.floor(tonumber(at) or 0) .. "}"
end
-- Returns "bringme" and {kind, by, event, to, mine}. The first "sent" for an ask is the one that counts.
function ns.receiveBring(db, record, sender, me, roster, now)
    if not roster[sender] then return nil, "not a guild member" end
    if not ns.sameName(record.by, sender) then return nil, "a member speaks only for themselves" end
    local at = tonumber(record.at) or 0
    if now - at > ns.BRING_KEEP or at - now > 300 then return nil, "too old" end
    local b, by, to = ns.bringBook(db), short(sender), short(tostring(record.to or ""))
    local toKey = to
    if to ~= "" and roster and ns.rosterEntry then
        local _, rk, amb = ns.rosterEntry(roster, to)
        if amb then return nil, "more than one member shares that first name" end
        if rk then toKey = short(rk) end
    end
    local out = {kind = record.kind, by = by, event = tostring(record.event or ""), to = toKey}
    if record.kind == "ask" then
        if ns.sameName(sender, me) then return nil, "your own ask" end
        local layer = out.event:match("^layer:(.+)$")
        if layer and to == "" then return nil, "layer invite must name a recipient" end
        if to ~= "" and not ns.sameName(toKey, me) then return nil, "not for this character" end
        b.asks[low(by)] = {by = by, event = out.event, at = at, layer = layer}
    elseif record.kind == "stop" then
        if not b.asks[low(by)] then return nil, "nothing to stop" end
        b.asks[low(by)] = nil
    elseif record.kind == "sent" then
        local a, m = b.asks[low(toKey)], b.mine
        local fresh = false
        if a and a.at == tonumber(record.ask) and not a.answered then a.answered, a.when, fresh = by, at, true end
        if ns.sameName(toKey, me) and m and m.at == tonumber(record.ask) and not m.sent then m.sent, out.mine, fresh = by, true, true end
        if not fresh then return nil, "answered already" end
    elseif record.kind == "full" then
        local m = b.mine
        if not (ns.sameName(toKey, me) and m and m.at == tonumber(record.ask)) or m.sent or m.full[low(by)] then return nil, "not asked" end
        m.full[low(by)] = by
        out.mine = true
    else return nil, "unknown kind" end
    return "bringme", out
end
function ns.bringTrim(db, now)
    local b = ns.bringBook(db)
    for k, a in pairs(b.asks) do if now - a.at > ns.BRING_KEEP or (a.answered and now - (a.when or 0) > 60) then b.asks[k] = nil end end
    if b.mine and now - b.mine.at > ns.BRING_KEEP then b.mine = nil end
end
-- What the one who asked reads.
function ns.bringLine(m)
    if m.sent then return m.sent .. " sent you an invite. Accept it in the game's box" end
    if m.layer then return next(m.full or {}) and m.who .. " cannot invite you right now" or "Asked " .. m.who .. " for an invite to their layer" end
    local n, last = 0, nil
    for _, name in pairs(m.full or {}) do n = n + 1; last = name end
    if n == 1 then return last .. "'s group is full. The others are asked" end
    if n > 1 then return n .. " groups are full. The others are asked" end
    return "Asked those already there"
end
ns.PRACTICE_BRING = {"ask", "full", "sent", "asked", "answered"}
