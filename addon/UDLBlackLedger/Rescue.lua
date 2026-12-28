local _, ns = ...

-- Right rescuer (0.144.0, owner request of December 21, 2026). A Call to Arms goes first to the guildmates who can win the
-- fight, nearest first. Every member's addon works out its own turn from the same facts, so nothing extra is sent.
--   Wardens on watch hear the call at once, and the others start 10 seconds later.
--   Five guildmates hear it every 10 seconds: high enough level for the enemy, nearest first.
--   If the enemy's level is hidden, the highest levels go first.
--   After 30 seconds without an answer everyone hears it. Once someone is coming, the rest are left in peace.
ns.RESCUE_WAVE = 5
ns.RESCUE_STEP = 10
ns.RESCUE_HEAD = 10
ns.RESCUE_LAST = 30
ns.RESCUE_FAR = 1e9

local function short(name) return ns.shortName(name) end

-- people: {name, level, yards (nil when unknown), zone (true in the caller's zone)}. enemy: the enemy's level, or nil.
function ns.rescueOrder(people, enemy)
    local out = {}
    enemy = tonumber(enemy)
    if enemy and enemy <= 0 then enemy = nil end
    for _, p in ipairs(people or {}) do
        local level = tonumber(p.level) or 0
        if not enemy or level >= enemy then
            out[#out+1] = {name = p.name, level = level, zone = p.zone and true or false, far = tonumber(p.yards) or ns.RESCUE_FAR}
        end
    end
    table.sort(out, function(a, b)
        if not enemy and a.level ~= b.level then return a.level > b.level end
        if a.far ~= b.far then return a.far < b.far end
        if a.zone ~= b.zone then return a.zone end
        if a.level ~= b.level then return a.level > b.level end
        return tostring(a.name):lower() < tostring(b.name):lower()
    end)
    return out
end
-- How many seconds this member waits. wardens: "watch" (on watch), "wait" (others are on watch) or nil (nobody is).
function ns.rescueWait(order, me, wardens)
    if wardens == "watch" then return 0 end
    local head = wardens == "wait" and ns.RESCUE_HEAD or 0
    for i, p in ipairs(order) do
        if ns.sameName(p.name, me) then
            return math.min(ns.RESCUE_LAST, head + math.floor((i - 1) / ns.RESCUE_WAVE) * ns.RESCUE_STEP)
        end
    end
    -- With nobody strong enough online there is nobody to wait for, but the Wardens.
    if #order == 0 and head == 0 then return 0 end
    return ns.RESCUE_LAST
end

-- The answer: "I'm coming", told to the guild so the caller sees it and the others can stop waiting.
function ns.buildCallAnswer(by, call, pos, clock)
    return "{" .. table.concat({'"schema":"udl.call-answer"', '"version":1', '"by":' .. ns.quote(by), '"to":' .. ns.quote(call.by),
        '"call":' .. ns.quote(call.at), '"mapID":' .. (pos and pos.mapID or 0), '"x":' .. (pos and pos.x or 0), '"y":' .. (pos and pos.y or 0),
        '"at":' .. ns.quote(ns.timestamp(clock))}, ",") .. "}"
end
function ns.receiveCallAnswer(db, record, sender, roster)
    if not (ns.sameName(record.by, sender) and type(record.to) == "string" and type(record.call) == "string") then return nil, "not the sender's own answer" end
    if ns.sameName(record.by, record.to) then return nil, "nobody answers their own call" end
    local known = false
    for name in pairs(roster or {}) do if ns.sameName(name, sender) then known = true end end
    if not known then return nil, "not a guild member" end
    local call = db.calls and db.calls[short(record.to):lower()] or nil
    if not call or call.at ~= record.call then return "call-answer", nil end
    call.coming = type(call.coming) == "table" and call.coming or {}
    for _, a in ipairs(call.coming) do if ns.sameName(a.by, record.by) then return "call-answer", nil end end
    local a = {by = short(record.by), to = short(record.to), mapID = tonumber(record.mapID) or 0, x = tonumber(record.x) or 0, y = tonumber(record.y) or 0}
    call.coming[#call.coming+1] = a
    return "call-answer", a
end
function ns.callAnswered(call) return type(call) == "table" and type(call.coming) == "table" and #call.coming > 0 end
function ns.callComing(call, name)
    for _, a in ipairs(type(call) == "table" and call.coming or {}) do if ns.sameName(a.by, name) then return a end end
    return nil
end
-- Distance in words: yards when both positions are known, else the zone.
function ns.rescueFar(yards, zone)
    if yards then return ("%d yards"):format(math.floor(yards / 10 + .5) * 10) end
    zone = tostring(zone or "")
    return zone ~= "" and ("in " .. zone) or "distance not shared"
end
function ns.comingLine(name, level, far)
    return ("%s is coming%s, %s"):format(short(name), (tonumber(level) or 0) > 0 and (", level " .. level) or "", far)
end
