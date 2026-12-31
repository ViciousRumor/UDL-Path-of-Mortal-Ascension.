local _, ns = ...

-- Debt of Mercy (0.153.0, owner request of December 21, 2026). A member spares one enemy player for a day, and the guild sees
-- who asked for it and why. Honoring it is each member's own choice: no Souls, no penalty, no message.
ns.MERCY_SECONDS = 86400
ns.MERCY_EACH = 3
ns.MERCY_REASONS = {"Let me live", "Helped me", "Fair fight"}
ns.MERCY_REASON_MAX = 40
ns.MERCY_ENDS = 50            -- ends kept of one member

local short = ns.shortName
local function low(name) return short(tostring(name or "")):lower() end
function ns.mercyBook(db)
    db.mercy = type(db.mercy) == "table" and db.mercy or {}
    local b = db.mercy
    b.marks = type(b.marks) == "table" and b.marks or {}      -- [enemy] = {name, by, why, class, at}
    b.ends = type(b.ends) == "table" and b.ends or {}         -- [enemy] or [enemy|giver] = {at, by, json}: dated, so an old mark stays gone
    return b
end
-- Kill on Sight, the Black List or an open bounty: then nobody is spared. Returns why.
function ns.mercyBlocked(db, name, now, today)
    if ns.kosFind(db, name) then return "is on Kill on Sight" end
    if ns.onBlacklist and ns.onBlacklist(db, name, now) then return "is on the Black List" end
    if ns.openBountiesOn and #ns.openBountiesOn(db, name, today) > 0 then return "has an open bounty" end
    return nil
end
-- Whether a mark given then has been ended since: by its giver, by a Knight or Inner Council, or by a kill on a member.
local function ended(db, k, by, at)
    local b = ns.mercyBook(db)
    for _, e in ipairs({b.ends[k] or false, b.ends[k .. "|" .. low(by)] or false}) do if e and e.at >= at then return e end end
    for _, d in ipairs(ns.kosBook(db).deaths) do if low(d.e) == k and d.at >= at then return {at = d.at} end end
    return nil
end
-- The live mark on an enemy, or nil.
function ns.mercyOn(db, name, now, today)
    local m = ns.mercyBook(db).marks[low(name)]
    if not m or now >= m.at + ns.MERCY_SECONDS or ended(db, low(name), m.by, m.at) or ns.mercyBlocked(db, name, now, today) then return nil end
    return m
end
function ns.mercyList(db, now, today)
    local out = {}
    for _, m in pairs(ns.mercyBook(db).marks) do if ns.mercyOn(db, m.name, now, today) then out[#out+1] = m end end
    table.sort(out, function(a, b) if a.at ~= b.at then return a.at > b.at end return a.name < b.name end)
    return out
end
-- How many this member spares now, not counting one enemy.
function ns.mercyCount(db, by, now, besides)
    local n = 0
    for k, m in pairs(ns.mercyBook(db).marks) do
        if k ~= besides and ns.sameName(m.by, by) and now < m.at + ns.MERCY_SECONDS and not ended(db, k, m.by, m.at) then n = n + 1 end
    end
    return n
end
function ns.mercyKeeper(rank) return rank == "Knight" or rank == "Inner Council" end
function ns.mercyMayEnd(m, me, rank) return m ~= nil and (ns.mercyKeeper(rank) or ns.sameName(m.by, me)) end
function ns.mercyLeft(m, now)
    local left = math.max(60, m.at + ns.MERCY_SECONDS - now)
    return left >= 3600 and math.floor(left / 3600) .. " h left" or math.floor(left / 60) .. " min left"
end
function ns.mercyLine(m, now) return ("Spared by %s: %s. %s"):format(m.by, m.why, ns.mercyLeft(m, now)) end

function ns.buildMercy(me, enemy, why, class, at)
    return '{"schema":"udl.mercy","version":1,"by":' .. ns.quote(me) .. ',"enemy":' .. ns.quote(enemy) .. ',"why":' .. ns.quote(why)
        .. ',"class":' .. ns.quote(class or "") .. ',"at":' .. math.floor(at) .. "}"
end
function ns.buildMercyEnd(me, enemy, at)
    return '{"schema":"udl.mercy-end","version":1,"by":' .. ns.quote(me) .. ',"enemy":' .. ns.quote(enemy) .. ',"at":' .. math.floor(at) .. "}"
end
ns.MERCY_SCHEMAS = {["udl.mercy"] = true, ["udl.mercy-end"] = true}
-- Returns "mercy" or "mercy-end" and {by, name, why}.
function ns.receiveMercy(db, json, record, sender, roster, now, today)
    if not roster[sender] then return nil, "not a guild member" end
    if not ns.sameName(record.by, sender) then return nil, "a member speaks only for themselves" end
    local b, name, at = ns.mercyBook(db), short(tostring(record.enemy or "")), tonumber(record.at) or 0
    local k, by = low(name), short(sender)
    if k == "" then return nil, "no enemy" end
    if at > now + 300 then return nil, "dated ahead" end
    if at <= now - ns.MERCY_SECONDS then return nil, "over" end
    if record.schema == "udl.mercy-end" then
        local m = b.marks[k]
        local key = ns.mercyKeeper(roster[sender].rank) and k or k .. "|" .. low(by)
        if b.ends[key] and b.ends[key].at >= at then return nil, "known already" end
        local was = m and ns.mercyOn(db, name, now, today)
        b.ends[key] = {at = at, by = by, name = name, giver = m and key == k and m.by or nil, json = ns.minify(json)}
        local rows = {}
        for id, e in pairs(b.ends) do if low(e.by) == low(by) then rows[#rows+1] = {at = e.at, key = id, drop = function() b.ends[id] = nil end} end end
        ns.newestStay(rows, ns.MERCY_ENDS)
        if was and not ns.mercyOn(db, name, now, today) then b.marks[k] = nil; return "mercy-end", {by = by, name = m.name, giver = m.by} end
        return "mercy-end-early", nil
    end
    local why = tostring(record.why or ""):gsub("[|%c]", ""):sub(1, ns.MERCY_REASON_MAX)
    if why == "" then return nil, "no reason" end
    if ended(db, k, by, at) then return nil, "ended since" end
    local blocked = ns.mercyBlocked(db, name, now, today)
    if blocked then return nil, name .. " " .. blocked end
    local m = b.marks[k]
    if m and ns.mercyOn(db, name, now, today) then
        if not ns.sameName(m.by, by) or m.at > at or (m.at == at and low(m.by) <= low(by)) then
            return nil, "spared already"
        end
    end
    if ns.mercyCount(db, by, now, k) >= ns.MERCY_EACH then return nil, "3 at a time" end
    b.marks[k] = {name = name, by = by, why = why, class = record.class ~= "" and record.class or nil, at = at, json = ns.minify(json)}
    return "mercy", b.marks[k]
end
-- A death of a member that everyone hears of (WarRecord.lua). In the open world, and with the killer known, it ends the mark.
function ns.mercyEvent(db, record, victim, now)
    if record.kind ~= "death" or tonumber(record.guess) ~= 0 or tonumber(record.bg) == 1 or tonumber(record.inst) == 1
        or tonumber(record.duel) == 1 or tonumber(record.battle) == 1 then return nil end
    local b, k = ns.mercyBook(db), low(record.enemy)
    local m = b.marks[k]
    local stamp = tonumber(record.stamp) or now
    if stamp > now + 300 then return nil end
    if not m or now >= m.at + ns.MERCY_SECONDS or stamp < m.at then return nil end
    b.marks[k] = nil
    b.ends[k] = {at = math.min(now, math.max(m.at, stamp)), by = m.by, name = m.name}
    if ns.mercyHook then pcall(ns.mercyHook, {db = db, name = m.name, victim = short(victim), giver = m.by}) end
    return m
end
function ns.mercyTrim(db, now)
    local b = ns.mercyBook(db)
    for _, list in ipairs({b.marks, b.ends}) do for k, x in pairs(list) do if now >= x.at + ns.MERCY_SECONDS then list[k] = nil end end end
end
-- What you send to someone who came online: your ends first, then your marks. The end of a mark you gave is yours to send too.
function ns.myMercyRecords(db, me, now)
    local b, ends, marks = ns.mercyBook(db), {}, {}
    ns.mercyTrim(db, now)
    for _, e in pairs(b.ends) do
        if ns.sameName(e.by, me) and e.json then ends[#ends+1] = e.json
        elseif ns.sameName(e.giver or e.by, me) then ends[#ends+1] = ns.buildMercyEnd(me, e.name, e.at) end
    end
    for _, m in pairs(b.marks) do if ns.sameName(m.by, me) and m.json and not ended(db, low(m.name), m.by, m.at) then marks[#marks+1] = m.json end end
    for _, m in ipairs(marks) do ends[#ends+1] = m end
    return ends
end
ns.PRACTICE_MERCY = {"give", "mate", "refused", "back", "kill"}
