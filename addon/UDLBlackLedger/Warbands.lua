-- The Black Ledger: Warbands (0.86.0). A battleground premade with role slots, a waiting list, leader tools
-- and a record of wins and losses from the battleground recaps. The leader presses the game's own join button.
local _, ns = ...

ns.WARBAND_SIZES = {5, 10, 15, 40}
ns.WARBAND_BGS = {"Any", "Warsong Gulch", "Arathi Basin", "Alterac Valley"}
ns.WARBAND_ROLES = {"Healer", "Damage", "Tank", "Flag carrier"}
-- Healers by size: a fifth of the band, at least one.
function ns.warbandSlots(size)
    size = tonumber(size) or 10
    local heal = math.max(1, math.floor(size / 5 + 0.5))
    return {Healer = heal, Damage = size - heal}
end

local function short(name) return ns.shortName(tostring(name or "")) end
local function trim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end

function ns.warbands(db)
    db.warbands = type(db.warbands) == "table" and db.warbands or {}
    db.savedWarbands = type(db.savedWarbands) == "table" and db.savedWarbands or {}
    return db.warbands
end
function ns.buildWarband(me, name, bg, size, startsAt, now)
    name = trim(name)
    assert(name ~= "" and #name <= 30, "Name the warband, up to 30 letters")
    local okSize = false
    for _, s in ipairs(ns.WARBAND_SIZES) do if s == tonumber(size) then okSize = true end end
    assert(okSize, "Pick 5, 10, 15 or 40")
    return '{"schema":"udl.warband","version":1,"id":' .. ns.quote(("WB-%s-%d"):format(short(me):lower(), now)) .. ',"by":' .. ns.quote(me)
        .. ',"name":' .. ns.quote(name) .. ',"bg":' .. ns.quote(bg or "Any") .. ',"size":' .. math.floor(size)
        .. ',"startsAt":' .. math.floor(tonumber(startsAt) or 0) .. ',"at":' .. math.floor(now) .. "}"
end
function ns.buildWarbandMove(me, id, kind, role, now)
    return '{"schema":"udl.warband-move","version":1,"id":' .. ns.quote(id) .. ',"by":' .. ns.quote(me) .. ',"kind":' .. ns.quote(kind)
        .. ',"role":' .. ns.quote(role or "Damage") .. ',"at":' .. math.floor(now) .. "}"
end
-- Fills a slot of the member's role, or the waiting list when the band is full.
local function seat(w)
    local slots = ns.warbandSlots(w.size)
    local filled, members = {}, 0
    for _, m in ipairs(w.members) do filled[m.role] = (filled[m.role] or 0) + 1; members = members + 1 end
    return slots, filled, members
end
ns.WARBANDS_MOST = 40
function ns.receiveWarband(db, record, sender, roster, now)
    if not roster[sender] or not ns.sameName(record.by, sender) then return nil, "a member speaks only for themselves" end
    local all = ns.warbands(db)
    if record.schema == "udl.warband" then
        if type(record.id) ~= "string" then return nil, "invalid warband" end
        if all[record.id] then return "warband", record.id end
        all[record.id] = {id = record.id, leader = short(sender), name = tostring(record.name):sub(1, 60), bg = tostring(record.bg or "Any"):sub(1, 40),
            size = math.max(1, math.min(40, math.floor(tonumber(record.size) or 10))), startsAt = tonumber(record.startsAt) or 0, at = tonumber(record.at) or now,
            members = {{name = short(sender), role = "Damage"}}, waiting = {}, record = {won = 0, lost = 0}, open = true}
        for k, w in pairs(all) do if (w.at or 0) < now - 7 * 86400 and not w.saved then all[k] = nil end end
        -- 0.253.0: one member leads only so many.
        local rows = {}
        for k, w in pairs(all) do if not w.saved and ns.sameName(w.leader, sender) then rows[#rows+1] = {at = w.at or 0, key = k, drop = function() all[k] = nil end} end end
        ns.newestStay(rows, ns.WARBANDS_MOST)
        return "warband", record.id
    end
    local w = all[record.id]
    if not w then return nil, "no such warband" end
    local name = short(sender)
    local function drop(list) for i = #list, 1, -1 do if ns.sameName(list[i].name, name) then table.remove(list, i) end end end
    if record.kind == "join" then
        if not ns.warbandLive(w, now) then return nil, "that warband is closed" end
        drop(w.members); drop(w.waiting)
        local role = "Damage"   -- 0.228.0: only a role a warband has
        for _, r in ipairs(ns.WARBAND_ROLES) do if r == record.role then role = r end end
        local _, _, members = seat(w)
        if members < w.size then w.members[#w.members+1] = {name = name, role = role} else w.waiting[#w.waiting+1] = {name = name, role = role} end
        return "warband-move", record.id
    elseif record.kind == "leave" then
        if not ns.warbandLive(w, now) then return nil, "that warband is closed" end
        drop(w.members); drop(w.waiting)
        -- The first on the waiting list moves up.
        if #w.members < w.size and #w.waiting > 0 then table.insert(w.members, table.remove(w.waiting, 1)) end
        if ns.sameName(w.leader, name) then w.open = false end
        return "warband-move", record.id
    elseif record.kind == "close" and ns.sameName(w.leader, name) then
        w.open = false
        return "warband-move", record.id
    end
    return nil, "invalid move"
end
-- Missing roles and the healer count, before the leader queues.
function ns.warbandCheck(w)
    local slots, filled, members = seat(w)
    local out = {("%d of %d, %d healer%s"):format(members, w.size, filled.Healer or 0, (filled.Healer or 0) == 1 and "" or "s")}
    if (filled.Healer or 0) < slots.Healer then out[#out+1] = ("Needs %d more healer%s"):format(slots.Healer - (filled.Healer or 0), slots.Healer - (filled.Healer or 0) == 1 and "" or "s") end
    if members < w.size then out[#out+1] = ("Needs %d more"):format(w.size - members) end
    if #w.waiting > 0 then out[#out+1] = #w.waiting .. " waiting" end
    return out
end
-- 0.255.0 (owner, Decide 222): an open warband leaves the list this many hours after its time, so old ones never push the
-- live ones down. Its record stays. Its time is its start, or the moment it was posted when it names no start. A member
-- of one that left the list is in no warband, so they can join or name the next.
ns.WARBAND_HIDE_HOURS = 6
function ns.warbandLive(w, now)
    now = now or (GetServerTime and GetServerTime() or time())
    return w.open and now < math.max(tonumber(w.startsAt) or 0, tonumber(w.at) or 0) + ns.WARBAND_HIDE_HOURS * 3600 or false
end
function ns.warbandOf(db, me, now)
    for _, w in pairs(ns.warbands(db)) do
        if ns.warbandLive(w, now) then for _, m in ipairs(w.members) do if ns.sameName(m.name, me) then return w end end end
    end
    return nil
end
-- The open warband whose waiting list you are on.
function ns.warbandWaits(db, me, now)
    for _, w in pairs(ns.warbands(db)) do
        if ns.warbandLive(w, now) then for _, m in ipairs(w.waiting) do if ns.sameName(m.name, me) then return w end end end
    end
    return nil
end
function ns.openWarbands(db, now)
    local out = {}
    for _, w in pairs(ns.warbands(db)) do if ns.warbandLive(w, now) then out[#out+1] = w end end
    table.sort(out, function(a, b) return a.at < b.at end)
    return out
end
-- After the match: the recap counts for the warband when half its members were in your group (at least 2 for multi-member bands).
function ns.warbandRecap(w, recap, groupNames)
    local inGroup, n = {}, 0
    for _, g in ipairs(groupNames) do inGroup[short(g):lower()] = true end
    for _, m in ipairs(w.members) do if inGroup[m.name:lower()] then n = n + 1 end end
    local need = math.max(#w.members >= 2 and 2 or 1, math.ceil(#w.members / 2))
    if n < need then return false end
    if recap.won == true then w.record.won = w.record.won + 1 elseif recap.won == false then w.record.lost = w.record.lost + 1 end
    return true
end
-- Save a roster to call again with one click.
function ns.saveWarband(db, w)
    local names = {}
    for _, m in ipairs(w.members) do names[#names+1] = {name = m.name, role = m.role} end
    ns.warbands(db)
    db.savedWarbands[w.name] = {name = w.name, bg = w.bg, size = w.size, members = names, record = {won = w.record.won, lost = w.record.lost}}
    db.lastWarbandName = w.name
    return db.savedWarbands[w.name]
end

function ns.lastWarband(db)
    local saved = type(db.savedWarbands) == "table" and db.savedWarbands or {}
    if saved[db.lastWarbandName] then return saved[db.lastWarbandName] end
    -- Older saves have no order. A single roster is unambiguous.
    local key, only = next(saved)
    if key and not next(saved, key) then return only end
end
