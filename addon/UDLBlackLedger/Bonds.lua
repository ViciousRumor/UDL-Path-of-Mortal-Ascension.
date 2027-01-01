-- Bonds between members (0.89.0): Blood Pacts, Wardens of the Veil, the Lure and answered Calls to Arms.
-- Everything is worked out from the guild's war events (WarRecord.lua) and one small record, udl.bond,
-- so every member's addon reaches the same counts. Nothing reads the combat log.
-- Rewards are Souls and prestige marks, never Favor.
local _, ns = ...

ns.PACT_RANGE = 40              -- yards between partners for a pact kill
ns.PACT_SAME = 8               -- both partners reporting one dead enemy inside these seconds is one pact kill
ns.PACT_VOW = 60                -- seconds to keep a Vow of Vengeance
ns.PACT_VOW_SOULS = 10          -- Souls for a vow kept
ns.PACT_WAIT = 7 * 86400        -- after breaking a pact, this long before a new one
ns.PACT_OFFER = 86400           -- an offer waits this long for its answer
ns.PACT_LEVELS = {{name = "Sworn", weeks = 0}, {name = "Blooded", weeks = 2}, {name = "Bonded", weeks = 4}, {name = "Unbroken", weeks = 8}}
ns.WARDEN_FIRST = 30            -- seconds only the Wardens on watch hear a Call to Arms
ns.WARDEN_RANGE = 40            -- yards from the caller that count as arrived
ns.WARDEN_ANSWER = 600          -- a Warden has this long to arrive
ns.WARDEN_SAVE = 180            -- seconds after arriving in which a save counts
ns.WARDEN_SAVE_SOULS = 5        -- Souls for a save
ns.WARDEN_FAST = 60             -- an arrival this fast is a fast response
ns.WARDEN_FAST_SOULS = 2        -- Souls for a fast response
ns.WARDEN_STAND = 2 * 3600      -- "on watch now" lasts this long
ns.WARDEN_RANKS = {{name = "Lantern", saves = 0}, {name = "Sentinel", saves = 10}, {name = "Veilguard", saves = 30}, {name = "Keeper of the Veil", saves = 75}}
ns.WATCH_BLOCKS = {{key = "night", name = "Night", from = 0}, {key = "morning", name = "Morning", from = 6},
    {key = "afternoon", name = "Afternoon", from = 12}, {key = "evening", name = "Evening", from = 18}}
ns.LURE_SNAP = 90               -- seconds of the Snap after the Bait is bitten
ns.LURE_SNARES = 9
ns.LURE_LASTS = 2 * 3600        -- an open Lure closes itself after this long
ns.LURE_CATCH_SOULS = 2         -- Souls for each catch, to the one who made it
ns.LURE_BAIT_SOULS = 3          -- and to the Bait for each catch
ns.LURE_CLEAN_SOULS = 5         -- to everyone in a Clean Lure the Bait survived
ns.LURE_MARK = 25               -- Clean Lures for Spider of the Dead
ns.LURE_BAITS = {
    {key = "gatherer", name = "Gatherer", tip = "Gather herbs or ore and look busy"},
    {key = "lowbie", name = "Lost Lowbie", tip = "Wander and quest like a new player"},
    {key = "straggler", name = "Wounded Straggler", tip = "Sit at low health away from the road"},
    {key = "fisher", name = "Fisher", tip = "Fish with your back to the path"},
}
ns.CALL_ANSWER = 900            -- seconds after a Call to Arms in which a kill answers it
ns.CALL_SOULS = 3               -- Souls for answering a call

local function short(n) return ns.shortName and ns.shortName(tostring(n or "")) or tostring(n or "") end
local function same(a, b) return a ~= nil and b ~= nil and short(a):lower() == short(b):lower() end
local function tbl(t, k) t[k] = type(t[k]) == "table" and t[k] or {}; return t[k] end
local function keep(list, n) while #list > n do table.remove(list) end end
local function clean(s, n) return type(s) == "string" and s:gsub("[%c|]", ""):sub(1, n or 60) or nil end

function ns.bonds(db)
    local b = tbl(db, "bonds")
    tbl(b, "claims")      -- [name] = {to, since, at}: who each member swears a pact with
    tbl(b, "pairs")       -- [a|b] = {a, b, since, streak, best, vows}
    tbl(b, "broke")       -- [name] = when they last broke a pact
    tbl(b, "wardens")     -- [name] = {since, by, saves, answers, best, hours, till}
    tbl(b, "gone")        -- [name] = when a Warden left or was let go: a roll call never brings them back
    tbl(b, "asks")        -- [name] = when they asked to join the Wardens
    tbl(b, "calls")       -- {by, zone, at, map, x, y, mine, arrived = {[warden] = secs}}, newest first
    tbl(b, "saves")       -- arrivals still inside the save window: {caller, warden, at, secs}
    tbl(b, "lures")       -- [id] = the Lure
    tbl(b, "spots")       -- [zone|spot] = {zone, spot, lures, caught}
    tbl(b, "cleanCounts") -- [memberLower] = Clean Lures taken part in
    local a = tbl(b, "answered")
    a.total = tonumber(a.total) or 0
    tbl(a, "log")         -- {by, callAt, zone, enemy, at}, newest first
    local m = tbl(b, "mine")
    m.vows, m.pactKills, m.saves, m.answers, m.cleans, m.catches = m.vows or 0, m.pactKills or 0, m.saves or 0, m.answers or 0, m.cleans or 0, m.catches or 0
    tbl(m, "saveLog")     -- {caller, at, how}, newest first
    return b
end

-- One record carries every bond. Text fields are short; numbers are whole.
ns.BOND_KINDS = {pact = true, unpact = true, ["warden-ask"] = true, ["warden-seal"] = true, ["warden-leave"] = true, ["warden-roll"] = true,
    watch = true, arrive = true, saved = true, ["lure-open"] = true, ["lure-join"] = true, ["lure-leave"] = true, ["lure-bite"] = true, ["lure-close"] = true}
function ns.buildBond(me, kind, fields, now)
    local parts = {'{"schema":"udl.bond","version":1,"by":' .. ns.quote(me) .. ',"kind":' .. ns.quote(kind)}
    for _, k in ipairs({"to", "member", "zone", "spot", "bait", "enemy", "hours", "id", "role", "text"}) do
        if fields and fields[k] ~= nil then parts[#parts+1] = ',"' .. k .. '":' .. ns.quote(tostring(fields[k]):sub(1, 200)) end
    end
    for _, k in ipairs({"since", "vows", "best", "streak", "map", "x", "y", "secs", "ok", "till", "saves", "answers"}) do
        local v = fields and tonumber(fields[k])
        if v then parts[#parts+1] = ',"' .. k .. '":' .. math.floor(v + 0.5) end
    end
    parts[#parts+1] = ',"at":' .. math.floor(tonumber(now) or 0) .. "}"
    return table.concat(parts)
end

-- Blood Pacts ----------------------------------------------------------------------------------------------------

local function pairKey(a, b)
    a, b = short(a):lower(), short(b):lower()
    if a > b then a, b = b, a end
    return a .. "|" .. b
end
-- The pact a member is in, and their partner.
function ns.pactOf(db, name)
    if not name then return nil end
    for _, p in pairs(ns.bonds(db).pairs) do
        if same(p.a, name) then return p, p.b end
        if same(p.b, name) then return p, p.a end
    end
    return nil
end
function ns.pactLevel(p, now)
    local weeks = math.floor(math.max(0, now - (p.since or now)) / (7 * 86400))
    local level = 1
    for i, l in ipairs(ns.PACT_LEVELS) do if weeks >= l.weeks then level = i end end
    return level, ns.PACT_LEVELS[level].name, weeks
end
function ns.pactLine(p, now)
    local _, name, weeks = ns.pactLevel(p, now)
    return ("%s and %s: %s, %s, %s kept, best streak %d"):format(p.a, p.b, name, ns.plural(weeks, "week"), ns.plural(p.vows or 0, "vow"), p.best or 0)
end
-- When a member may swear again after breaking a pact.
function ns.pactWait(db, name, now)
    local at = ns.bonds(db).broke[short(name):lower()]
    if at and now - at < ns.PACT_WAIT then return at + ns.PACT_WAIT - now end
    return nil
end
-- The offers waiting for a member's answer.
function ns.pactOffers(db, me, now)
    local out = {}
    for name, c in pairs(ns.bonds(db).claims) do
        if same(c.to, me) and (c.since or c.at or 0) > (ns.bonds(db).broke[short(me):lower()] or 0) and now - (c.at or 0) <= ns.PACT_OFFER and not ns.pactOf(db, name) then out[#out+1] = c.by end
    end
    table.sort(out)
    return out
end
-- The pact board: longest unbroken pacts, then most vows kept.
function ns.pactBoard(db, now, limit)
    local list = {}
    for _, p in pairs(ns.bonds(db).pairs) do list[#list+1] = p end
    table.sort(list, function(x, y)
        if (x.since or 0) ~= (y.since or 0) then return (x.since or 0) < (y.since or 0) end
        if (x.vows or 0) ~= (y.vows or 0) then return (x.vows or 0) > (y.vows or 0) end
        return pairKey(x.a, x.b) < pairKey(y.a, y.b)
    end)
    while limit and #list > limit do table.remove(list) end
    return list
end

local function receivePact(b, db, record, by, now, me, roster)
    local to = clean(record.to, 40)
    if not to or to == "" then return nil, "a pact needs a partner" end
    to = short(to)
    if roster and ns.rosterEntry then
        local _, rk, amb = ns.rosterEntry(roster, to)
        if amb then return nil, "more than one member shares that first name" end
        if rk then to = short(rk) end
    end
    if same(to, by) then return nil, "a pact needs a partner" end
    local mine = ns.pactOf(db, by)
    if mine and not (same(mine.a, to) or same(mine.b, to)) then
        -- They tell of a newer pact that stands: the break before it was missed here.
        local recSince = tonumber(record.since) or 0
        if recSince > (tonumber(mine.since) or 0) + ns.PACT_WAIT and now >= (tonumber(mine.since) or 0) + ns.PACT_WAIT then
            local partner = same(mine.a, by) and mine.b or mine.a
            b.pairs[pairKey(mine.a, mine.b)] = nil
            b.claims[short(partner):lower()] = nil
            if not (me and same(to, me)) then
                b.claims[by:lower()] = {by = by, to = to, since = math.min(now, recSince), at = now}
                return "bond-unpact", {by = by, partner = partner}
            end
            mine = nil   -- they ask you: the offer goes on below
        else return nil, "one pact at a time" end
    end
    if not mine and ns.pactWait(db, by, now) then return nil, "a broken pact waits 7 days" end
    local since = tonumber(record.since)
    since = since and since >= now - ns.PACT_OFFER and since <= now and math.floor(since) or now
    if (b.broke[to:lower()] or 0) >= since then return nil, "that pact ended" end
    b.claims[by:lower()] = {by = by, to = to, since = since, at = now}
    local other = b.claims[to:lower()]
    local key = pairKey(by, to)
    local p = b.pairs[key]
    if not p and other and same(other.to, by) and now - (other.at or 0) <= ns.PACT_OFFER and not ns.pactOf(db, to) then
        -- Both have sworn: the pact stands from the later oath.
        p = {a = other.by, b = by, since = math.max(since, other.since or now), streak = 0, best = 0, vows = 0}
        b.pairs[key] = p
        return "bond-pact", {a = p.a, b = p.b, new = true}
    end
    if p then
        -- A partner's report: counts only grow.
        p.vows = math.max(p.vows or 0, math.min(99999, math.floor(tonumber(record.vows) or 0)))
        p.best = math.max(p.best or 0, math.min(99999, math.floor(tonumber(record.best) or 0)))
        return "bond-pact", {a = p.a, b = p.b}
    end
    return "bond-offer", {by = by, to = to}
end
local function receiveUnpact(b, db, by, now)
    local claim = b.claims[by:lower()]
    if claim and (claim.since or 0) - now <= 86400 then b.claims[by:lower()] = nil end
    local p, partner = ns.pactOf(db, by)
    if not p then return nil, "no pact to break" end
    -- A break told again, from before the pact that stands now: 7 days lie between them.
    if (p.since or 0) - now > 86400 then return nil, "a newer pact stands" end
    if ns.syncEarnedTitles then ns.syncEarnedTitles(db, now) end
    b.pairs[pairKey(p.a, p.b)] = nil
    b.claims[short(partner):lower()] = nil
    b.broke[by:lower()] = now
    return "bond-unpact", {by = by, partner = partner}
end

-- Wardens of the Veil --------------------------------------------------------------------------------------------

function ns.wardenRank(saves)
    local rank = 1
    for i, r in ipairs(ns.WARDEN_RANKS) do if (saves or 0) >= r.saves then rank = i end end
    return rank, ns.WARDEN_RANKS[rank].name
end
function ns.isWarden(db, name) return name ~= nil and ns.bonds(db).wardens[short(name):lower()] ~= nil end
-- The week has 168 hours, counted from the clock every addon shares. A watch is 42 hex digits, one bit an hour.
function ns.weekHour(now) return math.floor((now % 604800) / 3600) end
function ns.watchHex(hours)
    local out = {}
    for d = 0, 41 do
        local v = 0
        for bit = 0, 3 do if hours[d * 4 + bit] then v = v + 2 ^ bit end end
        out[#out+1] = ("%x"):format(v)
    end
    return table.concat(out)
end
function ns.watchHours(hex)
    local hours = {}
    if type(hex) ~= "string" or #hex ~= 42 or hex:find("[^0-9a-f]") then return hours end
    for d = 0, 41 do
        local v = tonumber(hex:sub(d + 1, d + 1), 16)
        for bit = 0, 3 do if math.floor(v / 2 ^ bit) % 2 == 1 then hours[d * 4 + bit] = true end end
    end
    return hours
end
-- A watch picked in the member's own time: days (1 Sunday to 7 Saturday) and a block. shift turns local hours of
-- the week into shared ones.
function ns.watchPick(days, block, shift)
    local from
    for _, bl in ipairs(ns.WATCH_BLOCKS) do if bl.key == block then from = bl.from end end
    local hours = {}
    if not from then return hours end
    for _, d in ipairs(days) do
        for h = from, from + 5 do hours[((d - 1) * 24 + h + shift) % 168] = true end
    end
    return hours
end
-- The same watch read back in local time: "Mon Evening, Tue Evening".
ns.WATCH_DAYS = {"Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"}
function ns.watchText(hex, shift)
    local hours, out = ns.watchHours(hex), {}
    for d = 1, 7 do
        for _, bl in ipairs(ns.WATCH_BLOCKS) do
            local n = 0
            for h = bl.from, bl.from + 5 do if hours[((d - 1) * 24 + h + shift) % 168] then n = n + 1 end end
            if n >= 3 then out[#out+1] = ns.WATCH_DAYS[d] .. " " .. bl.name end
        end
    end
    return #out > 0 and table.concat(out, ", ") or "No watch set"
end
function ns.onWatch(db, name, now)
    local w = ns.bonds(db).wardens[short(name):lower()]
    if not w then return false end
    if w.till and now < w.till then return true end
    return ns.watchHours(w.hours)[ns.weekHour(now)] == true
end
-- Zones where a member cannot hear the guild: dungeons, raids and battlegrounds.
ns.WARDEN_AWAY_ZONES = {["Molten Core"] = true, ["Blackwing Lair"] = true, ["Onyxia's Lair"] = true, ["Zul'Gurub"] = true, ["Ruins of Ahn'Qiraj"] = true,
    ["Temple of Ahn'Qiraj"] = true, ["Ahn'Qiraj"] = true, ["Naxxramas"] = true, ["Warsong Gulch"] = true, ["Arathi Basin"] = true, ["Alterac Valley"] = true,
    ["Upper Blackrock Spire"] = true, ["Blackrock Spire"] = true}
function ns.instanceZone(zone)
    zone = tostring(zone or "")
    if zone == "" then return false end
    return ns.WARDEN_AWAY_ZONES[zone] == true or (ns.dungeonName ~= nil and ns.dungeonName(zone) ~= nil)
end
-- Whether a Warden can hear a call right now: online in the roster and not inside an instance.
function ns.wardenCanHear(roster, name)
    for rname, m in pairs(roster or {}) do
        if same(rname, name) then return m.online == true and not ns.instanceZone(m.zone) end
    end
    return false
end
-- The Wardens on watch. With a roster, only those who can hear a call.
function ns.wardensOnWatch(db, now, except, roster)
    local out = {}
    for _, w in pairs(ns.bonds(db).wardens) do
        if ns.onWatch(db, w.name, now) and not same(w.name, except) and (not roster or ns.wardenCanHear(roster, w.name)) then out[#out+1] = w.name end
    end
    table.sort(out)
    return out
end
-- Who stands a watch within the next hours, for "on watch tonight".
function ns.wardensSoon(db, now, hours)
    local out, seen = {}, {}
    for _, w in pairs(ns.bonds(db).wardens) do
        local set = ns.watchHours(w.hours)
        for h = 0, hours do
            if not seen[w.name] and (set[(ns.weekHour(now) + h) % 168] or (w.till and now < w.till)) then seen[w.name] = true; out[#out+1] = w.name end
        end
    end
    table.sort(out)
    return out
end
-- How a Call to Arms reaches a member: "watch" (you are on watch, hear it now), "wait" (Wardens on watch hear it
-- first, you after 30 seconds if none arrives), or nil (nobody is on watch, everyone hears it now).
-- A call is held only for Wardens who are online in the roster and outside instances.
function ns.wardenFirst(db, caller, me, now, roster)
    local on = ns.wardensOnWatch(db, now, caller, roster)
    if #on == 0 then return nil end
    for _, name in ipairs(on) do if same(name, me) then return "watch" end end
    return "wait"
end
function ns.wardenLine(w)
    local _, rank = ns.wardenRank(w.saves)
    return ("%s, %s: %d saves, %d answers%s"):format(w.name, rank, w.saves or 0, w.answers or 0, w.best and (", fastest %d s"):format(w.best) or "")
end
function ns.wardenBoard(db, limit)
    local list = {}
    for _, w in pairs(ns.bonds(db).wardens) do list[#list+1] = w end
    table.sort(list, function(x, y)
        if (x.saves or 0) ~= (y.saves or 0) then return (x.saves or 0) > (y.saves or 0) end
        if (x.answers or 0) ~= (y.answers or 0) then return (x.answers or 0) > (y.answers or 0) end
        return x.name < y.name
    end)
    while limit and #list > limit do table.remove(list) end
    return list
end
function ns.wardenAsks(db)
    local out = {}
    for _, a in pairs(ns.bonds(db).asks) do out[#out+1] = a.name end
    table.sort(out)
    return out
end

-- Calls to Arms, as the bonds see them ---------------------------------------------------------------------------

function ns.bondCallHeard(db, by, zone, now, pos)
    local b = ns.bonds(db)
    table.insert(b.calls, 1, {by = short(by), zone = tostring(zone or ""), at = now, map = pos and pos.mapID or nil, x = pos and pos.x or nil, y = pos and pos.y or nil, arrived = {}})
    keep(b.calls, 30)
    return b.calls[1]
end
-- When each Warden last saved each caller. A fled save counts once for each caller an hour.
ns.WARDEN_SAVE_EVERY = 3600
function ns.noteSave(b, warden, caller, now)
    b.savedAt = type(b.savedAt) == "table" and b.savedAt or {}
    for k, at in pairs(b.savedAt) do if now - at > ns.WARDEN_SAVE_EVERY then b.savedAt[k] = nil end end
    b.savedAt[short(warden):lower() .. "|" .. short(caller):lower()] = now
end
function ns.savedLately(b, warden, caller, now)
    local at = type(b.savedAt) == "table" and b.savedAt[short(warden):lower() .. "|" .. short(caller):lower()]
    return at ~= nil and at ~= false and now - at <= ns.WARDEN_SAVE_EVERY
end
local function lastCall(b, caller, now, window)
    for _, c in ipairs(b.calls) do
        if same(c.by, caller) and now - c.at <= window then return c end
    end
    return nil
end
-- An answer is the member's own honorable kill, enemy targeted, in the caller's zone within 15 minutes of a
-- guildmate's call. One kill answers one call. Each call counts once, and a caller's calls inside the same
-- 15 minutes are one call. Your own calls never count.
function ns.answerCall(db, me, zone, enemy, now)
    local b = ns.bonds(db)
    zone = tostring(zone or "")
    if zone == "" then return nil end
    local pick
    for i = #b.calls, 1, -1 do
        local c = b.calls[i]
        if not same(c.by, me) and c.zone == zone and now >= c.at and now - c.at <= ns.CALL_ANSWER and not c.mine then pick = pick or c end
    end
    if not pick then return nil end
    for _, c in ipairs(b.calls) do
        if same(c.by, pick.by) and math.abs(c.at - pick.at) <= ns.CALL_ANSWER then c.mine = true end
    end
    b.answered.total = b.answered.total + 1
    table.insert(b.answered.log, 1, {by = pick.by, callAt = pick.at, zone = zone, enemy = short(enemy), at = now})
    keep(b.answered.log, 80)
    return pick
end
function ns.answeredSince(db, since)
    local n = 0
    for _, a in ipairs(ns.bonds(db).answered.log) do if a.at >= (since or 0) then n = n + 1 end end
    return n
end

-- The Lure -------------------------------------------------------------------------------------------------------

function ns.lureBait(key)
    for _, bt in ipairs(ns.LURE_BAITS) do if bt.key == key or bt.name:lower() == tostring(key):lower() then return bt end end
    return ns.LURE_BAITS[1]
end
local function lureIn(l, name)
    if same(l.bait, name) then return "bait" end
    for _, s in ipairs(l.snares) do if same(s, name) then return "snare" end end
    return nil
end
ns.lureRole = lureIn
local function lureOpen(l, now) return not l.closed and now - (l.at or 0) <= ns.LURE_LASTS end
function ns.luresOpen(db, now)
    local out = {}
    for _, l in pairs(ns.bonds(db).lures) do if lureOpen(l, now) then out[#out+1] = l end end
    table.sort(out, function(x, y) if x.at ~= y.at then return x.at > y.at end return x.id < y.id end)
    return out
end
-- The open Lure a member is in, and their role.
function ns.lureOf(db, name, now)
    for _, l in ipairs(ns.luresOpen(db, now)) do
        local role = lureIn(l, name)
        if role then return l, role end
    end
    return nil
end
function ns.lureSpot(db, zone, spot)
    return ns.bonds(db).spots[(tostring(zone or "") .. "|" .. tostring(spot or "")):lower()]
end
function ns.lureSpotLine(s) return ("%s: %d Lures, %d caught"):format(s.spot ~= "" and s.spot or s.zone, s.lures or 0, s.caught or 0) end
function ns.lureSpots(db, limit)
    local list = {}
    for _, s in pairs(ns.bonds(db).spots) do list[#list+1] = s end
    table.sort(list, function(x, y) if x.caught ~= y.caught then return x.caught > y.caught end return x.spot < y.spot end)
    while limit and #list > limit do table.remove(list) end
    return list
end
-- Which way and how far, for the bite pulse. Map y grows to the south.
function ns.bearing(dx, dy)
    local names = {"east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"}
    local a = math.atan2(dy, dx)
    return names[math.floor((a / (math.pi / 4)) + 0.5) % 8 + 1]
end
function ns.lurePulse(yards, way, zone)
    if yards and way then return ("Bitten. %d yards %s."):format(math.floor(yards + 0.5), way) end
    return ("Bitten in %s."):format(zone ~= "" and zone or "the Lure's zone")
end
local function lureGrade(bit, fell, baitDied)
    if fell == 0 and baitDied then return "Eaten" end
    if bit > 0 and fell >= bit then return "Clean" end
    return "Messy"
end
function ns.lureReportLine(r)
    return ("%s Lure at %s: %d took the bait, %d killed%s. Bait %s"):format(r.grade, r.spot ~= "" and r.spot or r.zone, r.bit, r.fell,
        r.close and (", first in %d s"):format(r.close) or "", r.baitDied and "died" or "lived")
end
function ns.lureLine(l, now)
    local state = l.bite and ("Snap: %d s left"):format(math.max(0, l.bite.at + ns.LURE_SNAP - now)) or (l.bait and "Set" or "Needs a Bait")
    return ("%s, %s: Bait %s, %s. %s"):format(l.spot ~= "" and l.spot or l.zone, ns.lureBait(l.baitType).name, l.bait or "none", ns.plural(#l.snares, "Snare"), state)
end
-- When a Snap ends, the Lure writes its report and is set again.
function ns.lureTick(db, now)
    local b, out = ns.bonds(db), {}
    if not next(b.lures) then return out end
    for _, l in pairs(b.lures) do
        if l.bite and now >= l.bite.at + ns.LURE_SNAP then
            local bit, fell, first = 0, 0, nil
            for _ in pairs(l.bite.biters) do bit = bit + 1 end
            for _, at in pairs(l.bite.fell) do fell = fell + 1; first = math.min(first or at, at) end
            local r = {id = l.id, zone = l.zone, spot = l.spot, bit = bit, fell = fell, baitDied = l.bite.baitDied or false, bait = l.bait,
                grade = lureGrade(bit, fell, l.bite.baitDied), close = first and (first - l.bite.at) or nil, at = l.bite.at, members = {}}
            if l.bait then r.members[#r.members+1] = l.bait end
            for _, s in ipairs(l.snares) do r.members[#r.members+1] = s end
            local key = (l.zone .. "|" .. l.spot):lower()
            local s = b.spots[key] or {zone = l.zone, spot = l.spot, lures = 0, caught = 0}
            s.lures, s.caught = s.lures + 1, s.caught + fell
            b.spots[key] = s
            if r.grade == "Clean" then
                local seen = {}
                for _, n in ipairs(r.members) do
                    local mk = short(n):lower()
                    if mk ~= "" and not seen[mk] then seen[mk] = true; b.cleanCounts[mk] = (b.cleanCounts[mk] or 0) + 1 end
                end
            end
            l.reports = l.reports or {}
            table.insert(l.reports, 1, r)
            keep(l.reports, 10)
            l.bite = nil
            out[#out+1] = r
        end
        if not lureOpen(l, now) and not l.bite and now - (l.at or 0) > ns.LURE_LASTS + 86400 then b.lures[l.id] = nil end
    end
    return out
end

ns.LURES_MEMBER = 5
local function receiveLure(b, db, record, by, now)
    local kind = record.kind
    if kind == "lure-open" then
        for lid, l in pairs(b.lures) do
            if same(l.leader, by) and lureOpen(l, now) then l.closed = now end
            if not lureOpen(l, now) and not l.bite and now - (l.at or 0) > ns.LURE_LASTS + 3600 then b.lures[lid] = nil end
        end
        if ns.lureOf(db, by, now) then return nil, "already in a Lure" end
        -- 0.190.2: the id is from the record's own time, so it is the same on every addon.
        local id = by:lower() .. ":" .. math.floor(tonumber(record.at) or now)
        local map, x, y = tonumber(record.map), tonumber(record.x), tonumber(record.y)
        b.lures[id] = {id = id, leader = by, zone = clean(record.zone) or "", spot = clean(record.spot) or "", at = now, baitType = ns.lureBait(record.bait).key,
            map = map and map > 0 and math.floor(map) or nil, x = x and x / 10000 or nil, y = y and y / 10000 or nil, snares = {by}}
        local mine, allRows = {}, {}
        for lid, l in pairs(b.lures) do
            local row = {at = l.at or 0, key = lid, drop = function() b.lures[lid] = nil end}
            allRows[#allRows + 1] = row
            if same(l.leader, by) then mine[#mine + 1] = row end
        end
        ns.newestStay(mine, ns.LURES_MEMBER)
        ns.newestStay(allRows, 50)
        return "bond-lure-open", b.lures[id]
    end
    local l = type(record.id) == "string" and b.lures[record.id]
    if not (l and lureOpen(l, now)) then return nil, "no such Lure" end
    if kind == "lure-join" then
        local role = record.role == "bait" and "bait" or "snare"
        local other = ns.lureOf(db, by, now)
        if other and other.id ~= l.id then return nil, "already in a Lure" end
        if role == "bait" and l.bait and not same(l.bait, by) then return nil, "the Lure has its Bait" end
        if role == "snare" and not lureIn(l, by) and #l.snares >= ns.LURE_SNARES then return nil, "the Lure is full" end
        for i = #l.snares, 1, -1 do if same(l.snares[i], by) then table.remove(l.snares, i) end end
        if same(l.bait, by) then l.bait = nil end
        if role == "bait" then l.bait = by else l.snares[#l.snares+1] = by end
        return "bond-lure-join", {lure = l, by = by, role = role}
    elseif kind == "lure-leave" then
        for i = #l.snares, 1, -1 do if same(l.snares[i], by) then table.remove(l.snares, i) end end
        if same(l.bait, by) then l.bait = nil end
        return "bond-lure-leave", {lure = l, by = by}
    elseif kind == "lure-bite" then
        if not same(l.bait, by) then return nil, "only the Bait is bitten" end
        local enemy = clean(record.enemy, 40)
        if not enemy or enemy == "" then return nil, "no enemy named" end
        local fresh = not l.bite
        if fresh then
            local x, y = tonumber(record.x), tonumber(record.y)
            l.bite = {at = now, biters = {}, fell = {}, map = tonumber(record.map), x = x and x / 10000 or nil, y = y and y / 10000 or nil}
        end
        local n = 0
        for _ in pairs(l.bite.biters) do n = n + 1 end
        if n < 10 then l.bite.biters[short(enemy)] = true end
        return "bond-lure-bite", {lure = l, by = by, enemy = enemy, fresh = fresh}
    elseif kind == "lure-close" then
        if not same(l.leader, by) then return nil, "only the leader closes the Lure" end
        l.closed = now
        return "bond-lure-close", {lure = l, by = by}
    end
    return nil, "unknown kind"
end

-- One record, received ---------------------------------------------------------------------------------------------

function ns.receiveBond(db, record, sender, roster, now, me)
    if not roster[short(sender)] then return nil, "not a guild member" end
    if not ns.sameName(record.by, sender) then return nil, "a member speaks only for themselves" end
    if not ns.BOND_KINDS[record.kind] then return nil, "unknown kind" end
    local b, by, kind = ns.bonds(db), short(sender), record.kind
    if kind == "pact" then return receivePact(b, db, record, by, now, me, roster) end
    if kind == "unpact" then return receiveUnpact(b, db, by, math.min(now, tonumber(record.at) or now)) end
    if kind:find("^lure%-") then return receiveLure(b, db, record, by, now) end
    local seat = ns.huntedSeat and ns.huntedSeat(roster, by)
    if kind == "warden-ask" then
        local rawAt = tonumber(record.at)
        if rawAt and rawAt > now + 600 then return nil, "dated ahead" end
        if b.wardens[by:lower()] then return nil, "already a Warden" end
        local at = math.min(now, rawAt or now)
        if (b.gone[by:lower()] or 0) >= at then return nil, "answered already" end
        b.asks[by:lower()] = {name = by, at = at}
        return "bond-warden-ask", {by = by}
    elseif kind == "warden-seal" then
        if not seat then return nil, "only the Arch Lich and Officers approve Wardens" end
        local rawAt = tonumber(record.at)
        if rawAt and rawAt > now + 600 then return nil, "dated ahead" end
        local member = clean(record.member, 40)
        local m, rk
        if member then
            if ns.rosterEntry then m, rk = ns.rosterEntry(roster, member) else m = roster[short(member)] end
        end
        if not m then return nil, "not a guild member" end
        member = short(rk or member)
        local at, ask = math.min(now, rawAt or now), b.asks[member:lower()]
        if ask and (ask.at or 0) <= at then b.asks[member:lower()] = nil end
        if tonumber(record.ok) == 1 then
            b.wardens[member:lower()] = b.wardens[member:lower()] or {name = member, since = now, by = by, saves = 0, answers = 0}
            b.gone[member:lower()] = nil
        else
            b.wardens[member:lower()] = nil
            b.gone[member:lower()] = at
        end
        return "bond-warden-seal", {member = member, ok = tonumber(record.ok) == 1, by = by}
    elseif kind == "warden-roll" then
        -- A seat holder's roll call teaches an addon that was away who the Wardens are. It only adds, and never one who left.
        if not seat then return nil, "only the Arch Lich and Officers keep the roll" end
        for name in tostring(record.text or ""):gmatch("[^,]+") do
            local m, rk
            if ns.rosterEntry then m, rk = ns.rosterEntry(roster, name) else m = roster[short(name)] end
            name = m and short(rk or name) or nil
            if name and not b.wardens[name:lower()] and not b.gone[name:lower()] then b.wardens[name:lower()] = {name = name, since = now, by = by, saves = 0, answers = 0} end
        end
        return "bond-warden-roll", {by = by}
    end
    local w = b.wardens[by:lower()]
    if kind == "warden-leave" then
        local rawAt = tonumber(record.at)
        if rawAt and rawAt > now + 600 then return nil, "dated ahead" end
        local at, ask = math.min(now, rawAt or now), b.asks[by:lower()]
        if ask and (ask.at or 0) <= at then b.asks[by:lower()] = nil end
        b.wardens[by:lower()] = nil
        b.gone[by:lower()] = math.max(b.gone[by:lower()] or 0, at)
        return w and "bond-warden-leave" or "bond-warden-known", {by = by}
    end
    if not w then return nil, "not a Warden" end
    if kind == "watch" then
        if type(record.hours) == "string" and #record.hours == 42 and not record.hours:find("[^0-9a-f]") then w.hours = record.hours end
        local till = tonumber(record.till)
        w.till = till and till > now and math.min(till, now + ns.WARDEN_STAND) or nil
        -- A Warden's own counts only grow, and answers cannot trail saves.
        local saves = math.max(w.saves or 0, math.min(99999, math.floor(tonumber(record.saves) or 0)))
        local answers = math.max(w.answers or 0, saves, math.min(99999, math.floor(tonumber(record.answers) or 0)))
        w.saves, w.answers = saves, answers
        return "bond-watch", {by = by}
    elseif kind == "arrive" then
        local c = lastCall(b, record.to, now, ns.WARDEN_ANSWER)
        if not c or same(c.by, by) then return nil, "no call to answer" end
        if c.arrived[by:lower()] then return nil, "already arrived" end
        local secs = math.max(0, now - c.at)
        c.arrived[by:lower()] = secs
        w.answers = (w.answers or 0) + 1
        w.best = math.min(w.best or secs, secs)
        -- near: the Warden stood within 40 yards of the call's spot. A fled save needs it.
        b.saves[#b.saves+1] = {caller = c.by, warden = by, at = now, secs = secs, near = tonumber(record.ok) == 1 or nil}
        return "bond-arrive", {warden = by, caller = c.by, secs = secs, fast = secs <= ns.WARDEN_FAST}
    elseif kind == "saved" then
        -- The attacker fled: the Warden saw an enemy, three minutes passed and the caller lives.
        for i, s in ipairs(b.saves) do
            if same(s.warden, by) and same(s.caller, record.to) and now - s.at >= ns.WARDEN_SAVE - 15 and now - s.at <= ns.WARDEN_ANSWER then
                table.remove(b.saves, i)
                if not s.near then return nil, "a fled save needs the 40 yard arrival" end
                if ns.savedLately(b, by, s.caller, now) then return nil, "one fled save for each caller an hour" end
                ns.noteSave(b, by, s.caller, now)
                w.saves = (w.saves or 0) + 1
                return "bond-save", {warden = by, caller = s.caller, how = "fled", secs = s.secs}
            end
        end
        return nil, "no save to claim"
    end
    return nil, "unknown kind"
end

-- Every war event, read for the bonds. Returns what changed, for alerts and Souls.
function ns.bondNoteEvent(db, record, sender, now, me)
    local out = {}
    if tonumber(record.bg) == 1 or tonumber(record.duel) == 1 or tonumber(record.inst) == 1 or not (record.kind == "kill" or record.kind == "death") then return out end
    local b, by = ns.bonds(db), short(sender)
    local enemy = short(record.enemy or "")
    -- Blood Pacts: a kill with the partner near grows the streak, a death ends it and opens a Vow of Vengeance.
    local p, partner = ns.pactOf(db, by)
    if p then
        -- 0.171.0: the game credits both partners for one dead enemy, so the second report of it adds nothing.
        local l = type(p.last) == "table" and p.last
        local again = l and same(l.enemy, enemy) and not same(l.by, by) and now - (tonumber(l.at) or 0) <= ns.PACT_SAME
        if record.kind == "kill" and tonumber(record.pact) == 1 and not again then
            p.last = {enemy = enemy, by = by, at = now}
            p.streak = (p.streak or 0) + 1
            p.best = math.max(p.best or 0, p.streak)
            out[#out+1] = {kind = "pactkill", by = by, partner = partner, streak = p.streak, enemy = enemy}
        end
        if record.kind == "kill" and tonumber(record.vow) == 1 then
            p.vows = (p.vows or 0) + 1
            out[#out+1] = {kind = "vow", by = by, partner = partner, enemy = enemy}
        end
        if record.kind == "death" and enemy ~= "" then
            p.streak = 0
            out[#out+1] = {kind = "vowopen", victim = by, partner = partner, enemy = enemy, till = now + ns.PACT_VOW}
        end
    end
    -- Wardens: the attacker dies inside three minutes of a Warden arriving, or the caller falls and no save counts.
    -- 0.171.0: a Warden who came to two calls by one member saves them once for one kill.
    local saved = {}
    for i = #b.saves, 1, -1 do
        local s = b.saves[i]
        if now - s.at > ns.WARDEN_ANSWER then
            table.remove(b.saves, i)
        elseif now - s.at <= ns.WARDEN_SAVE then
            if record.kind == "death" and same(s.caller, by) then
                table.remove(b.saves, i)
            elseif record.kind == "kill" and (same(s.warden, by) or same(s.caller, by)) then
                table.remove(b.saves, i)
                local w, pair = b.wardens[s.warden:lower()], (s.warden .. "|" .. s.caller):lower()
                if w and not saved[pair] then
                    saved[pair] = true
                    w.saves = (w.saves or 0) + 1
                    ns.noteSave(b, s.warden, s.caller, now)
                    out[#out+1] = {kind = "save", warden = s.warden, caller = s.caller, how = "kill", secs = s.secs, enemy = enemy}
                end
            end
        end
    end
    -- The Lure: kills by its members inside the Snap are catches. The Bait dying is noted.
    for _, l in pairs(b.lures) do
        if l.bite and now <= l.bite.at + ns.LURE_SNAP and lureIn(l, by) then
            local sameZone = not l.zone or l.zone == "" or not record.zone or record.zone == "" or l.zone:lower() == tostring(record.zone):lower()
            local isBiter = l.bite.biters and l.bite.biters[enemy] == true
            if record.kind == "kill" and enemy ~= "" and sameZone and isBiter and not l.bite.fell[enemy] then
                l.bite.fell[enemy] = now
                out[#out+1] = {kind = "catch", lure = l, by = by, enemy = enemy, bait = l.bait}
            elseif record.kind == "death" and same(l.bait, by) then
                l.bite.baitDied = true
            end
        end
    end
    return out
end

function ns.bondText(x)
    if x.kind == "pactkill" then return ("Blood Pact: %s and %s, streak %d"):format(x.by, x.partner, x.streak) end
    if x.kind == "vow" then return ("%s kept the Vow of Vengeance for %s: %s is dead"):format(x.by, x.partner, x.enemy) end
    if x.kind == "vowopen" then return ("Vow of Vengeance: %s killed %s. Kill them within %d seconds"):format(x.enemy, x.victim, ns.PACT_VOW) end
    if x.kind == "save" then return ("%s saved %s%s"):format(x.warden, x.caller, x.how == "fled" and ": the attacker fled" or (": " .. tostring(x.enemy) .. " is dead")) end
    if x.kind == "catch" then return ("The Lure caught %s. Killed by %s"):format(x.enemy, x.by) end
    return ""
end

-- War Oath progress and evidence -----------------------------------------------------------------------------------

-- One line under a War Oath on My Path: the member's own count since their Path was approved.
function ns.oathProgress(db, questId, since)
    local q = ns.catalog and ns.catalog[questId]
    if not q then return nil end
    local text = table.concat(q.objectives or {}, " ")
    if q.name:find("^The Answered Call") then
        local need = tonumber(text:match("Answer (%d+) Calls? to Arms"))
        return ("Calls to Arms answered since your Path was approved: %d%s"):format(ns.answeredSince(db, since), need and (" of " .. need) or "")
    end
    if q.name:find("^The Warden's Watch") then
        local need, n = tonumber(text:match("Save (%d+) guildmates?")), 0
        for _, s in ipairs(ns.bonds(db).mine.saveLog) do if s.at >= (since or 0) then n = n + 1 end end
        return ("Saves as a Warden since your Path was approved: %d%s"):format(n, need and (" of " .. need) or "")
    end
    return nil
end
-- The call and the kill behind each answer, attached to the evidence.
function ns.bondLogLines(db, questId, since)
    local q = ns.catalog and ns.catalog[questId]
    local lines = {}
    if not q then return lines end
    if q.name:find("^The Answered Call") then
        local log = ns.bonds(db).answered.log
        lines[#lines+1] = ("[BL-CALLS] Calls to Arms answered since this Path was approved: %d"):format(ns.answeredSince(db, since))
        for i = #log, 1, -1 do
            local a = log[i]
            if a.at >= (since or 0) and #lines < 31 then
                lines[#lines+1] = ("[BL-CALL] %s called %s in %s. Kill: %s at %s"):format(a.by, date("!%Y-%m-%d %H:%M", a.callAt), a.zone, a.enemy, date("!%Y-%m-%d %H:%M", a.at))
            end
        end
    elseif q.name:find("^The Warden's Watch") then
        local log, total = ns.bonds(db).mine.saveLog, 0
        for i = #log, 1, -1 do
            local s = log[i]
            if (tonumber(s.at) or 0) >= (since or 0) then
                total = total + 1
                if #lines < 30 then
                    lines[#lines+1] = ("[BL-SAVE] Saved %s at %s: %s"):format(s.caller, date("!%Y-%m-%d %H:%M", s.at), s.how == "fled" and "the attacker fled" or "the attacker died")
                end
            end
        end
        table.insert(lines, 1, ("[BL-SAVES] Saves as a Warden since this Path was approved: %d"):format(total))
    end
    return lines
end

-- Sample bonds for /bl test.
function ns.bondSample(db, now, me)
    local b = ns.bonds(db)
    me = short(me or "You")
    b.pairs[pairKey(me, "Morth")] = {a = me, b = "Morth", since = now - 30 * 86400, streak = 4, best = 9, vows = 3}
    b.pairs[pairKey("Bone", "Ghoul")] = {a = "Bone", b = "Ghoul", since = now - 70 * 86400, streak = 0, best = 14, vows = 6}
    local hours = {}
    hours[ns.weekHour(now)] = true
    b.wardens.morth = {name = "Morth", since = now - 40 * 86400, by = "Grave", saves = 12, answers = 20, best = 41, hours = ns.watchHex(hours)}
    b.wardens.bone = {name = "Bone", since = now - 20 * 86400, by = "Grave", saves = 3, answers = 7, best = 75, hours = ns.watchHex({})}
    b.asks.vigil = {name = "Vigil", at = now - 3600}
    local id = "morth:" .. (now - 600)
    b.lures[id] = {id = id, leader = "Morth", zone = "Hillsbrad Foothills", spot = "Tarren Mill", at = now - 600, baitType = "gatherer", bait = "Vigil", snares = {"Morth", "Bone", me},
        bite = {at = now - 20, biters = {Skarlok = true, Venmira = true}, fell = {Skarlok = now - 8}},
        reports = {{id = id, zone = "Hillsbrad Foothills", spot = "Tarren Mill", bit = 3, fell = 3, baitDied = false, grade = "Clean", close = 11, at = now - 400, members = {}}}}
    b.spots["hillsbrad foothills|tarren mill"] = {zone = "Hillsbrad Foothills", spot = "Tarren Mill", lures = 7, caught = 19}
    b.answered.total = 4
    b.answered.log = {{by = "Bone", callAt = now - 900, zone = "Ashenvale", enemy = "Ozzen", at = now - 500}}
    return b
end
