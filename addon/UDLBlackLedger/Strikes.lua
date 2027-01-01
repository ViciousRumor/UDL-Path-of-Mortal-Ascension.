local _, ns = ...

-- Automatic Kill on Sight (0.142.0): the killer goes on the list, the killer's guild takes a strike, and a bounty
-- that pays Souls opens. Nothing here gives Favor or moves gold. Not a panel file: it knows nothing of screens.
--
-- The guild's lists are worked out from dated facts, never sent as lists: a counted death, a name added by hand, a
-- name taken off, a guild's strikes removed, a rule. Each fact is kept once and the newest action wins, so members
-- who hold the same facts hold the same lists, whatever order the facts came in.

-- 0.172.0 (Decide rows 155 and 156): a name never leaves by itself, only Inner Council takes one off, and only Inner
-- Council adds one by hand unless their rule lets Knights add too.
ns.KOS_HANDS = {{key = "council", name = "Inner Council only"}, {key = "knights", name = "Knights too"}}
ns.KOS_SHOWN = 30                       -- names a screen lists, the newest. The list only grows until someone is taken off
ns.KOS_GONE_DAYS = 365                  -- a removal is remembered this long, for a member who was away and still has the name
ns.KOS_SAME_DEATH = 15                  -- seconds: two reports of one member's death this close are one death
ns.KOS_AHEAD = 3600                     -- a record dated further ahead than this is refused
ns.KOS_KEEP_DAYS = 45                   -- counted deaths are kept this long, or for as long as a strike or a name needs them
ns.KOS_WAIT_DAYS = 90                   -- a death whose guild is not known yet waits this long for the enemy to be seen
ns.STRIKE_TOP = 3
ns.BOUNTY_SOULS, ns.BOUNTY_SOULS_MORE, ns.BOUNTY_SOULS_MAX = 5, 5, 20
ns.KOS_ACTS_MAX = 20000                 -- characters of facts in one record, well under what the courier carries
ns.STRIKE_LOOKS = {{key = "green", name = "Green", rgb = {.35, .90, .35}, role = "good"}, {key = "yellow", name = "Yellow", rgb = {1, .86, .25}, role = "warn"},
    {key = "red", name = "Red", rgb = {1, .25, .20}, role = "bad"}}
ns.STRIKE_COLORS = {ns.STRIKE_LOOKS[1], ns.STRIKE_LOOKS[2], ns.STRIKE_LOOKS[3], {key = "blue", name = "Blue", rgb = {.40, .65, 1}},
    {key = "purple", name = "Purple", rgb = {.75, .45, 1}}, {key = "bone", name = "Bone", rgb = {.86, .79, .69}}}

local DAY = 86400
local function trim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end
-- "Skarlok-Realm" and "Skarlok Ironjaw" are both Skarlok.
local function first(name) return (ns.shortName(trim(name)):match("^(%S+)")) or "" end
-- The same few hundred names are asked for again and again, so what they read as is kept, in memory only.
local lowKept, lowCount = {}, 0
local function low(name)
    if type(name) ~= "string" then name = tostring(name or "") end
    local k = lowKept[name]
    if k then return k end
    k = first(name):lower()
    if lowCount > 4000 then lowKept, lowCount = {}, 0 end
    lowKept[name], lowCount = k, lowCount + 1
    return k
end
local function guildLow(name) return (trim(name):gsub("^<", ""):gsub(">$", "")):lower() end
ns.kosLow, ns.guildLow = low, guildLow
-- 0.255.0 (owner, Decide 219): a guildmate is never an enemy. The roster is the one a caller hands over, or the one the
-- panel tells of (ns.kosRoster): the guild as the game shows it today.
local function mateSet(roster)
    if type(roster) ~= "table" then roster = ns.kosRoster and ns.kosRoster() end
    local set = {}
    if type(roster) == "table" then for member in pairs(roster) do set[low(member)] = member end end
    return set
end
-- The member of that name, as the roster spells it, or nil.
function ns.kosMate(name, roster)
    local key = low(name)
    if key == "" then return nil end
    return mateSet(roster)[key]
end
function ns.kosClock() return GetServerTime and GetServerTime() or time() end

-- The time in a record's own stamp, "2026-12-22T14:03:00.000Z", as seconds.
function ns.stampTime(at)
    local y, mo, d, h, mi, s = tostring(at or ""):match("^(%d+)%-(%d+)%-(%d+)T(%d+):(%d+):(%d+)")
    if not y then return nil end
    y, mo, d = tonumber(y), tonumber(mo), tonumber(d)
    if mo <= 2 then y = y - 1 end
    local era = math.floor(y / 400)
    local yoe = y - era * 400
    local doy = math.floor((153 * (mo + (mo > 2 and -3 or 9)) + 2) / 5) + d - 1
    local days = era * 146097 + yoe * 365 + math.floor(yoe / 4) - math.floor(yoe / 100) + doy - 719468
    return days * DAY + tonumber(h) * 3600 + tonumber(mi) * 60 + tonumber(s)
end

-- The facts -------------------------------------------------------------------------------------------------------

-- names[lower] = {name, game, add = {by, note, at}, del = {by, at}, round, claimAt, soulDay}
-- deaths = {{e, v, g, z, c, s, at}}: enemy, member killed, the enemy's guild ("" not known yet, "-" none), zone, class, surname
-- clears[lower guild] = {name, by, note, at}
function ns.kosBook(db)
    local g = ns.guildWar(db)
    local b = type(g.book) == "table" and g.book or {}
    g.book = b
    b.names, b.deaths, b.clears = b.names or {}, b.deaths or {}, b.clears or {}
    return b, g
end
local function entryFor(book, name)
    local key = low(name)
    if key == "" then return nil end
    local e = book.names[key]
    if not e then
        local text = first(name)
        e = {name = text == key and (text:sub(1, 1):upper() .. text:sub(2)) or text}
        book.names[key] = e
    end
    return e, key
end
-- The game showed this name: its spelling is the one kept.
function ns.kosSpell(db, name)
    local g = ns.guildWar(db)
    local e = g.book and g.book.names and g.book.names[low(name)]
    if not e or (e.game and e.name == first(name)) then return false end
    local was = e.name
    e.name, e.game = first(name), true
    return was ~= e.name
end
-- A listed enemy, whatever capitals were used: its entry and its name as the list spells it.
function ns.kosFind(db, name)
    local kos = ns.guildWar(db).kos
    local n = ns.shortName(tostring(name or ""))
    if kos[n] then return kos[n], n end
    local key = low(name)
    if key == "" then return nil end
    for listed, k in pairs(kos) do if listed:lower() == key then return k, listed end end
end

local function newer(a, b)
    if not b then return true end
    if a.at ~= b.at then return a.at > b.at end
    return tostring(a.by) .. tostring(a.note) > tostring(b.by) .. tostring(b.note)
end
local function handKnown(hand)
    for _, h in ipairs(ns.KOS_HANDS) do if h.key == hand then return true end end
    return false
end
-- The rule Inner Council sets: who adds names by hand. A rule from before 0.172.0 that is no longer one reads as the default.
function ns.kosRule(db)
    local r = ns.kosBook(db).rule
    if r and handKnown(r.hand) then return r end
    return {hand = "council", at = r and r.at or 0}
end
function ns.kosHandOK(db, rank)
    if rank == "Inner Council" then return true end
    if ns.kosRule(db).hand == "knights" then return rank == "Knight", "Knights and Inner Council add names" end
    return false, "only Inner Council adds names"
end
-- A time for a new action on a name or a guild: now, or just after the newest thing known about it.
function ns.kosStamp(db, name, now)
    local book = ns.kosBook(db)
    local e, at = book.names[low(name)], now
    for _, f in ipairs({"add", "del"}) do if e and e[f] and e[f].at >= at and e[f].at <= now + ns.KOS_AHEAD then at = e[f].at + 1 end end
    for _, d in ipairs(book.deaths) do if low(d.e) == low(name) and d.at >= at and d.at <= now + ns.KOS_AHEAD then at = d.at + 1 end end
    return math.min(at, now + ns.KOS_AHEAD + 1)
end
function ns.clearStamp(db, guild, now)
    local book, at = ns.kosBook(db), now
    local c = book.clears[guildLow(guild)]
    if c and c.at >= at and c.at <= now + ns.KOS_AHEAD then at = c.at + 1 end
    for _, d in ipairs(book.deaths) do if guildLow(d.g) == guildLow(guild) and d.at >= at and d.at <= now + ns.KOS_AHEAD then at = d.at + 1 end end
    return math.min(at, now + ns.KOS_AHEAD + 1)
end

-- One guild name out of two reports of the same death.
local function guildOf(a, b)
    if (a or "") == "" then return b or "" end
    if (b or "") == "" or a == b then return a end
    if a == "-" then return b elseif b == "-" then return a end
    return a < b and a or b
end
-- Keeps a counted death once. Returns "new", "same" or "more" when an old one learned something.
local function addDeath(book, d)
    local v = low(d.v)
    for _, o in ipairs(book.deaths) do
        if low(o.v) == v and math.abs(o.at - d.at) <= ns.KOS_SAME_DEATH then
            local changed = false
            if d.at < o.at or (d.at == o.at and low(d.e) < low(o.e)) then
                o.at, changed = d.at, true
                if low(d.e) ~= low(o.e) then o.e, o.g, o.z, o.c, o.s = d.e, d.g, d.z, d.c, d.s end
            end
            if low(d.e) == low(o.e) then
                local g = guildOf(o.g, d.g)
                if g ~= o.g then o.g, o.r, changed = g, ns.kosClock(), true end
                if (o.s or "") == "" and (d.s or "") ~= "" then o.s, changed = d.s, true end
                if (o.c or "") == "" then o.c = d.c end
                if (o.z or "") == "" then o.z = d.z end
            end
            return changed and "more" or "same"
        end
    end
    book.deaths[#book.deaths+1] = d
    return "new"
end
-- Whether this member's death is already counted.
function ns.deathKnown(db, victim, at)
    for _, o in ipairs(ns.kosBook(db).deaths) do
        if low(o.v) == low(victim) and math.abs(o.at - at) <= ns.KOS_SAME_DEATH then return true end
    end
    return false
end

-- Whether a shared death counts: the open world, no duel, and a killer the game itself named.
-- Older versions do not say whether they guessed, so theirs never count.
function ns.deathCounts(record)
    return type(record) == "table" and record.kind == "death" and tonumber(record.guess) == 0 and tonumber(record.stamp) ~= nil
        and tonumber(record.bg) ~= 1 and tonumber(record.inst) ~= 1 and tonumber(record.duel) ~= 1 and tonumber(record.battle) ~= 1
end

-- Strikes ---------------------------------------------------------------------------------------------------------

-- The deaths that count against each guild, newest first. Worked out once and kept in memory until a fact changes, for
-- nameplates ask often.
local kept = setmetatable({}, {__mode = "k"})
local function strikeIndex(book)
    if kept[book] then return kept[book] end
    local out = {}
    for _, d in ipairs(book.deaths) do
        local key = guildLow(d.g)
        local c = book.clears[key]
        if key ~= "" and key ~= "-" and d.at > (c and c.at or 0) then
            out[key] = out[key] or {}
            table.insert(out[key], d)
        end
    end
    for _, list in pairs(out) do
        table.sort(list, function(a, b) if a.at ~= b.at then return a.at > b.at end return low(a.v) < low(b.v) end)
    end
    kept[book] = out
    return out
end
local function strikeList(book, guild) return strikeIndex(book)[guildLow(guild)] or {} end
-- 0 to 3, and the newest death behind it.
function ns.strikes(db, guild)
    local list = strikeList(ns.kosBook(db), guild)
    return math.min(#list, ns.STRIKE_TOP), list[1]
end
-- Every guild with a strike: {name, n, last}, most strikes first.
function ns.strikeBoard(db)
    local out = {}
    for _, list in pairs(strikeIndex(ns.kosBook(db))) do
        out[#out+1] = {name = list[1].g, n = math.min(#list, ns.STRIKE_TOP), last = list[1]}
    end
    table.sort(out, function(a, b)
        if a.n ~= b.n then return a.n > b.n end
        if a.last.at ~= b.last.at then return a.last.at > b.last.at end
        return a.name < b.name
    end)
    return out
end
function ns.strikeLook(ui, n)
    local def = ns.STRIKE_LOOKS[math.max(1, math.min(ns.STRIKE_TOP, n or 1))]
    local want = ui and type(ui.strikeColors) == "table" and ui.strikeColors[n]
    for _, c in ipairs(ns.STRIKE_COLORS) do if want and c.key == want and want ~= def.key then return c.rgb, c.name end end
    return ns.hueRgb and ns.hueRgb(def.role, def.rgb) or def.rgb, def.name
end
function ns.strikeWord(n) return n .. (n == 1 and " strike" or " strikes") end
-- An enemy whose guild we waited for was seen. guild: its name, or "-" for none. Returns how many deaths it settled.
function ns.guildSeen(db, enemy, guild)
    local g = ns.guildWar(db)
    if not (g.book and g.book.deaths) or trim(guild) == "" then return 0 end
    local n, key = 0, low(enemy)
    for _, d in ipairs(g.book.deaths) do
        if (d.g or "") == "" and low(d.e) == key then d.g, d.r = trim(guild), ns.kosClock(); n = n + 1 end
    end
    if n > 0 then kept[g.book] = nil end
    return n
end
function ns.guildWaits(db, enemy)
    local g, key = ns.guildWar(db), low(enemy)
    for _, d in ipairs(g.book and g.book.deaths or {}) do if (d.g or "") == "" and low(d.e) == key then return true end end
    return false
end
-- The strike line for an enemy's tooltip.
function ns.strikeTip(db, name, guild)
    if (guild or "") == "" then
        local e = ns.guildWar(db).enemies[ns.shortName(tostring(name or ""))]
        guild = e and e.guild
    end
    if (guild or "") == "" then return nil end
    local n = ns.strikes(db, guild)
    if n == 0 then return nil end
    return ("%s against <%s>"):format(ns.strikeWord(n), guild), n
end

-- The automatic bounty ----------------------------------------------------------------------------------------------

-- One bounty for each enemy at a time. A claim closes it and the next one has the next number.
function ns.autoBountyId(name, round) return ("KOS-%s-%d"):format(low(name), round or 0) end
local function pledges(b, after)
    local out, gold = {}, 0
    for _, p in pairs(b.pledges or {}) do
        if p.gold > 0 and p.at > (after or 0) then out[#out+1] = p; gold = gold + p.gold end
    end
    table.sort(out, function(x, y) if x.gold ~= y.gold then return x.gold > y.gold end return x.by < y.by end)
    return out, gold
end
-- Who pledged on an automatic bounty, most first, and the total. owed: leaves out the hunter's own pledge.
function ns.bountyPledges(b, owed)
    local list, gold = pledges(b, b.since)
    if not owed then return list, gold end
    local c = b.claim and b.claims and b.claims[b.claim]
    local out = {}
    gold = 0
    for _, p in ipairs(list) do if not (c and ns.sameName(c.hunter, p.by)) then out[#out+1] = p; gold = gold + p.gold end end
    return out, gold
end
function ns.kosOpenBounty(db, name)
    local e = ns.kosBook(db).names[low(name)]
    local b = e and db.bounties and db.bounties[ns.autoBountyId(name, e.round)]
    return b and b.status == "Open" and not b.claim and b or nil
end
function ns.myPledge(b, me)
    local p = b and b.pledges and b.pledges[low(me)]
    return p and p.gold > 0 and p or nil
end
local function paidAll(b)
    local list = ns.bountyPledges(b, true)
    for _, p in ipairs(list) do if not p.paid then return false end end
    return true
end
local function autoBounty(db, e, key, round)
    db.bounties = type(db.bounties) == "table" and db.bounties or {}
    local id = ns.autoBountyId(key, round)
    local b = db.bounties[id]
    if not b then
        b = {id = id, auto = true, round = round, placer = "Kill on Sight", target = e.name, reason = "", gold = 0, status = "Resting", pledges = {},
            placedOn = "", placedAt = ns.timestamp(0), updatedAt = ns.timestamp(0), expiresOn = "9999-12-31"}
        db.bounties[id] = b
        return b, true
    end
    return b
end
-- What the kills on members after one time, and up to another, make a bounty worth.
local function tally(deaths, key, base, upto)
    local n, names, oldest, newest = 0, {}, nil, nil
    for _, d in ipairs(deaths) do
        if low(d.e) == key and d.at > base and (not upto or d.at <= upto) then names[#names+1] = d end
    end
    table.sort(names, function(a, b) if a.at ~= b.at then return a.at > b.at end return low(a.v) < low(b.v) end)
    n, newest, oldest = #names, names[1], names[#names]
    -- Each member once, with how often: "Bone 3 times, Morth".
    local who, times = {}, {}
    for _, d in ipairs(names) do
        if not times[d.v] then who[#who+1] = d.v end
        times[d.v] = (times[d.v] or 0) + 1
    end
    local more = math.max(0, #who - 3)
    names = {}
    for i = 1, math.min(3, #who) do names[i] = who[i] .. (times[who[i]] > 1 and (" %d times"):format(times[who[i]]) or "") end
    return n, math.min(ns.BOUNTY_SOULS_MAX, ns.BOUNTY_SOULS + math.max(0, n - 1) * ns.BOUNTY_SOULS_MORE),
        ("Killed %s%s"):format(table.concat(names, ", "), more > 0 and (" and %d more"):format(more) or ""), oldest, newest
end
-- An automatic bounty was claimed (Bounty.lua calls it). The next kill on a member opens the next one.
function ns.autoClaimed(db, b, me)
    local book = ns.kosBook(db)
    local e = entryFor(book, b.target)
    local c = b.claims[b.claim]
    local at = ns.stampTime(c.killedAt) or ns.kosClock()
    -- It pays for the kills up to the claim, whenever this member hears of it.
    if (e.round or 0) <= b.round then
        local n, souls, why = tally(book.deaths, low(b.target), math.max(e.del and e.del.at or 0, e.claimAt or 0), at)
        if n > 0 then b.kills, b.souls, b.reason = n, souls, why end
        e.round, e.claimAt = b.round + 1, at
        local day = tostring(c.killedAt):sub(1, 10)
        b.paysSouls = e.soulDay ~= day
        e.soulDay = day
    elseif e.round == b.round + 1 then
        e.claimAt = math.min(e.claimAt or at, at)
    end
    b.gold = select(2, ns.bountyPledges(b, true))
    b.paid = paidAll(b) or nil
    b.expiresOn = tostring(c.killedAt):sub(1, 10)
end
function ns.buildPledge(me, id, gold, at)
    return '{"schema":"udl.bounty-pledge","version":1,"by":' .. ns.quote(me) .. ',"bountyId":' .. ns.quote(id)
        .. ',"gold":' .. math.floor(tonumber(gold) or 0) .. ',"at":' .. math.floor(tonumber(at) or 0) .. "}"
end
-- A pledge, a change to it, or 0 to take it back. The newest from each member counts.
function ns.takePledge(db, b, by, gold, at, paid)
    if not (b and b.auto) then return nil, "only an automatic bounty takes pledges" end
    if type(gold) ~= "number" or gold ~= math.floor(gold) or gold < 0 or gold > ns.BOUNTY_MAX_GOLD then return nil, "pledge a whole number of gold" end
    local c = b.claim and b.claims[b.claim]
    if c and (gold == 0 or at > (ns.stampTime(c.killedAt) or 0)) then return nil, "the bounty is already claimed" end
    local key = low(by)
    local old = b.pledges[key]
    if not old or at > old.at then b.pledges[key] = {by = ns.shortName(by), gold = gold, at = at, paid = old and old.paid or nil}; old = b.pledges[key] end
    if paid then old.paid = old.paid or paid end
    b.gold = select(2, ns.bountyPledges(b, c ~= nil))
    if c then b.paid = paidAll(b) or nil end
    return old
end
function ns.pledgePaid(b, by, paidAt)
    local p = b.pledges and b.pledges[low(by)]
    if not (p and p.gold > 0) then return nil, "no pledge from this member" end
    if not b.claim then return nil, "nobody claimed it yet" end
    p.paid = paidAt
    b.paid = paidAll(b) or nil
    return p
end

-- Working the lists out -----------------------------------------------------------------------------------------------

-- The lists as they stand now: names, bounties, and facts nobody needs any more.
function ns.kosSettle(db, now)
    now = now or ns.kosClock()
    local book, g = ns.kosBook(db)
    local function on(key) return not (ns.featureOn and db.ui) or ns.featureOn(db.ui, key) end
    -- Names kept by an older version join the book as added by hand.
    for name, k in pairs(g.kos) do
        local e = entryFor(book, name)
        if e and not k.book then
            local add = {by = k.by or "", note = k.note or "", at = tonumber(k.at) or 0}
            if (not e.add or newer(add, e.add)) and not (e.del and e.del.at >= add.at) then e.add = add end
        end
    end
    local byEnemy = {}
    for _, d in ipairs(book.deaths) do
        local e, key = entryFor(book, d.e)
        local s = byEnemy[key] or {}
        byEnemy[key] = s
        if not e.game then e.name, e.game = first(d.e), true end
        if (d.s or "") ~= "" then e.sur = d.s end
        s[#s+1] = d
    end
    for _, s in pairs(byEnemy) do table.sort(s, function(a, b) if a.at ~= b.at then return a.at > b.at end return low(a.v) < low(b.v) end) end
    local want, madeIds = {}, {}
    local mates = mateSet()
    for key, e in pairs(book.names) do
        local list, gone = byEnemy[key] or {}, e.del and e.del.at or 0
        local last = list[1]
        local byHand = e.add and e.add.at > gone
        local fresh = last and last.at > gone
        -- 0.255.0 (owner, Decide 219): a name that is a guildmate today is not listed and no bounty stands open on it.
        -- What was told stays in the book, so Inner Council can still take the name off.
        local mate = mates[key] ~= nil
        if mate then fresh = false
        elseif byHand then
            want[e.name] = {by = e.add.by, note = e.add.note, at = e.add.at, book = true}
        elseif fresh and on("autokos") then
            want[e.name] = {by = last.v, note = ("killed %s in %s"):format(last.v, (last.z or "") ~= "" and last.z or "the open world"), at = last.at, auto = true, book = true}
        end
        -- The bounty: kills since the last claim, and since an officer took the name off.
        local base = math.max(gone, e.claimAt or 0)
        local n, souls, why, oldest = tally(list, key, base)
        if n > 0 or (db.bounties and db.bounties[ns.autoBountyId(key, e.round)]) then
            local b, made = autoBounty(db, e, key, e.round or 0)
            b.since, b.target = gone, e.name
            if not b.claim then
                local _, gold = ns.bountyPledges(b)
                b.kills, b.gold = n, gold
                b.souls = souls
                b.status = n > 0 and not mate and on("autobounty") and (fresh or gold > 0) and "Open" or "Resting"
                if n > 0 then
                    b.reason = why
                    b.placedAt, b.updatedAt = ns.timestamp(oldest.at), ns.timestamp(last.at)
                    b.placedOn = b.placedAt:sub(1, 10)
                end
                b.expiresOn = b.status == "Open" and "9999-12-31" or ns.timestamp(last and last.at or now):sub(1, 10)
            end
            if made then madeIds[#madeIds+1] = b.id end
        end
    end
    ns.wantedChanged(db)
    for name in pairs(g.kos) do if not want[name] then g.kos[name] = nil end end
    for name, k in pairs(want) do g.kos[name] = k end
    -- Deaths nobody needs: older than the keep time and holding up no strike, name or bounty.
    local need = {}
    for key, list in pairs(byEnemy) do if list[1] and (g.kos[book.names[key].name] or (ns.autoBountyId and db.bounties and (db.bounties[ns.autoBountyId(key, book.names[key].round)] or {}).status == "Open")) then need[list[1]] = true end end
    for _, list in pairs(strikeIndex(book)) do for i = 1, math.min(#list, ns.STRIKE_TOP) do need[list[i]] = true end end
    for i = #book.deaths, 1, -1 do
        local d = book.deaths[i]
        local days = (d.g or "") == "" and ns.KOS_WAIT_DAYS or ns.KOS_KEEP_DAYS
        if not need[d] and d.at < now - days * DAY then table.remove(book.deaths, i); kept[book] = nil end
    end
    for key, e in pairs(book.names) do
        local newest = math.max(e.add and e.add.at or 0, e.del and e.del.at or 0, e.claimAt or 0)
        if not want[e.name] and not byEnemy[key] and (e.round or 0) == 0 and newest < now - ns.KOS_GONE_DAYS * DAY then book.names[key] = nil end
    end
    -- Claims and pledges that came before their bounty.
    local again = false
    for _, id in ipairs(madeIds) do again = ns.bountyReplay(db, id) or again end
    if again then return ns.kosSettle(db, now) end
end

-- One fact in ---------------------------------------------------------------------------------------------------------

-- Returns "new" when it changed anything here, "same" when it was known, or nil and why it was refused.
function ns.kosFact(db, f, now)
    now = now or ns.kosClock()
    local ahead = (f.k == "del" or f.k == "clear") and (ns.KOS_AHEAD + 1) or ns.KOS_AHEAD
    if type(f.at) ~= "number" or f.at > now + ahead then return nil, "dated ahead" end
    local book = ns.kosBook(db)
    if f.k == "death" then
        if low(f.e) == "" or low(f.v) == "" then return nil, "no enemy" end
        local e = entryFor(book, f.e)
        if not e.game then e.name, e.game = first(f.e), true end
        kept[book] = nil
        local how = addDeath(book, {e = first(f.e), v = first(f.v), g = trim(f.g), z = trim(f.z), c = trim(f.c), s = trim(f.s), at = f.at})
        return how == "same" and "same" or "new", how
    end
    if f.k == "clear" then
        local key = guildLow(f.g)
        if key == "" then return nil, "no guild" end
        if trim(f.note) == "" then return nil, "a guild's strikes come off with a reason" end
        local c = {name = (trim(f.g):gsub("^<", ""):gsub(">$", "")), by = ns.shortName(f.by), note = trim(f.note):sub(1, 100), at = f.at}
        if not newer(c, book.clears[key]) then return "same" end
        book.clears[key], kept[book] = c, nil
        return "new"
    end
    if f.k == "rule" then
        if not handKnown(f.hand) then return nil, "no such rule" end
        local r = {hand = f.hand, by = ns.shortName(f.by), at = f.at}
        if not newer(r, book.rule) then return "same" end
        book.rule = r
        return "new"
    end
    local e = entryFor(book, f.e)
    if not e then return nil, "no enemy" end
    if f.k == "round" then
        if (f.n or 0) <= (e.round or 0) then return "same" end
        -- The bounty before it was claimed while this member was away.
        local old = db.bounties and db.bounties[ns.autoBountyId(f.e, e.round)]
        if old and not old.claim then old.status = "Closed"; old.expiresOn = ns.timestamp(f.at):sub(1, 10) end
        e.round, e.claimAt, e.soulDay = f.n, f.at, f.day
        return "new"
    end
    if f.k == "add" and trim(f.note) == "" then return nil, "a name goes on the list with a reason" end
    local slot = (f.k == "add" or f.k == "del") and f.k or nil
    if not slot then return nil, "unknown" end
    local new = {by = ns.shortName(f.by), at = f.at, note = slot == "add" and trim(f.note):sub(1, 100) or nil}
    if not newer(new, e[slot]) then return "same" end
    e[slot] = new
    return "new"
end

-- Facts as text, for catch-up and for a member's own facts at login ------------------------------------------------

local function clean(text, n) return (tostring(text or ""):gsub("[~;|]", " "):sub(1, n or 40)) end
local function int(n) return ("%d"):format(tonumber(n) or 0) end
local PACK = {
    death = function(f) return {"k", clean(f.e), clean(f.v), clean(f.g), clean(f.z), clean(f.c, 14), clean(f.s), int(f.at)} end,
    add = function(f) return {"a", clean(f.e), clean(f.by), clean(f.note, 100), int(f.at)} end,
    del = function(f) return {"d", clean(f.e), clean(f.by), int(f.at)} end,
    clear = function(f) return {"g", clean(f.g), clean(f.by), clean(f.note, 100), int(f.at)} end,
    rule = function(f) return {"r", "0", clean(f.hand), clean(f.by), int(f.at)} end,       -- 0: no days, as older versions read it
    round = function(f) return {"n", clean(f.e), int(f.n), clean(f.day), int(f.at)} end,
    pledge = function(f) return {"p", clean(f.id, 80), clean(f.by), int(f.gold), clean(f.paid), int(f.at)} end,
    claim = function(f) return {"c", clean(f.id, 80), clean(f.by), clean(f.z), clean(f.source), int(f.at)} end,
}
local READ = {
    k = function(p) return {k = "death", e = p[2], v = p[3], g = p[4], z = p[5], c = p[6], s = p[7], at = tonumber(p[8])} end,
    a = function(p) return {k = "add", e = p[2], by = p[3], note = p[4], at = tonumber(p[5])} end,
    d = function(p) return {k = "del", e = p[2], by = p[3], at = tonumber(p[4])} end,
    g = function(p) return {k = "clear", g = p[2], by = p[3], note = p[4], at = tonumber(p[5])} end,
    r = function(p) return {k = "rule", hand = p[3], by = p[4], at = tonumber(p[5])} end,
    n = function(p) return {k = "round", e = p[2], n = tonumber(p[3]), day = p[4], at = tonumber(p[5])} end,
    p = function(p) return {k = "pledge", id = p[2], by = p[3], gold = tonumber(p[4]), paid = p[5] ~= "" and p[5] or nil, at = tonumber(p[6])} end,
    c = function(p) return {k = "claim", id = p[2], by = p[3], z = p[4], source = p[5], at = tonumber(p[6])} end,
}
function ns.kosPack(facts)
    local out, size = {}, 0
    for _, f in ipairs(facts) do
        local text = table.concat(PACK[f.k](f), "~")
        size = size + #text + 1
        if size > ns.KOS_ACTS_MAX then break end
        out[#out+1] = text
    end
    return table.concat(out, ";")
end
function ns.kosUnpack(text)
    local out = {}
    for part in tostring(text or ""):gmatch("[^;]+") do
        local p = {}
        for v in (part .. "~"):gmatch("(.-)~") do p[#p+1] = v end
        local f = READ[p[1]] and READ[p[1]](p)
        if f and f.at then out[#out+1] = f end
    end
    return out
end

-- What this member knows, for one who was away. mine: only what this member did, for everyone, at login.
function ns.kosFacts(db, me, since, mine)
    ns.kosSettle(db)
    local book = ns.kosBook(db)
    local out = {}
    -- After a short time away, only what is newer. After three days or more, everything: strikes never fade.
    local from = (tonumber(since) or 0) - DAY
    if not mine and ns.kosClock() - from > 4 * DAY then from = 0 end
    local function put(f) if f.at and (not mine or ns.sameName(f.by or f.v, me)) then out[#out+1] = f end end
    if book.rule and handKnown(book.rule.hand) then put({k = "rule", hand = book.rule.hand, by = book.rule.by, at = book.rule.at}) end
    for _, c in pairs(book.clears) do put({k = "clear", g = c.name, by = c.by, note = c.note, at = c.at}) end
    local listed, rounds = ns.guildWar(db).kos, {}
    for _, e in pairs(book.names) do
        -- The last visit may have brought only a Knight's reply. Keep removals in catch-up.
        if e.del and (not mine or e.del.at >= from or listed[e.name]) then put({k = "del", e = e.name, by = e.del.by, at = e.del.at}) end
        if e.add and (e.add.at >= from or listed[e.name]) then put({k = "add", e = e.name, by = e.add.by, note = e.add.note, at = e.add.at}) end
        if (e.round or 0) > 0 and not mine then rounds[#rounds+1] = {k = "round", e = e.name, n = e.round, day = e.soulDay, at = e.claimAt or 0} end
    end
    -- Claims, the round numbers and the pledges.
    for _, b in pairs(db.bounties or {}) do
        local c = b.auto and b.claim and b.claims[b.claim]
        if c and (not mine or ns.sameName(c.hunter, me)) then
            out[#out+1] = {k = "claim", id = b.id, by = c.hunter, z = c.zone, source = c.source, at = ns.stampTime(c.killedAt) or 0}
        end
    end
    for _, r in ipairs(rounds) do out[#out+1] = r end
    for _, b in pairs(db.bounties or {}) do
        for _, p in pairs(b.auto and b.pledges or {}) do put({k = "pledge", id = b.id, by = p.by, gold = p.gold, paid = p.paid, at = p.at}) end
    end
    -- The deaths go last and newest first, so a cut loses the oldest of them and never a removal.
    local head = out
    out = {}
    for _, d in ipairs(book.deaths) do if math.max(d.at, d.r or 0) >= from then put({k = "death", e = d.e, v = d.v, g = d.g, z = d.z, c = d.c, s = d.s, at = d.at}) end end
    local function newest(a, b)
        if a.at ~= b.at then return a.at > b.at end
        return table.concat(PACK[a.k](a), "~") < table.concat(PACK[b.k](b), "~")
    end
    table.sort(head, newest)
    table.sort(out, newest)
    for _, f in ipairs(out) do head[#head+1] = f end
    return head
end
-- Whether the member named in a fact may have done it. mine: the fact must be the sender's own.
local function allowed(db, f, roster, sender, mine)
    local by = f.k == "death" and f.v or f.by
    if mine and f.k ~= "round" and not ns.sameName(by, sender) then return false end
    local teller = roster[sender] or roster[ns.shortName(sender or "")]
    local isCouncilSender = teller and teller.rank == "Inner Council" or false
    if f.k == "round" then return (not mine) and isCouncilSender end
    if f.k == "claim" or f.k == "pledge" then
        return isCouncilSender or ns.sameName(by, sender)
    end
    local m = ns.rosterEntry and ns.rosterEntry(roster, by or "") or roster[ns.shortName(by or "")]
    local rank = m and m.rank
    -- 0.268.0 (owner, Decide 288): in a catch-up an Officer's fact counts only when an Officer sends the catch-up.
    -- A death comes from the member who died or from an Officer.
    local council = mine or isCouncilSender
    if f.k == "death" then return council or ns.sameName(by, sender) end
    if (f.k == "clear" or f.k == "rule" or f.k == "del" or f.k == "add") and rank == "Inner Council" and not council then return false end
    if f.k == "clear" or f.k == "rule" or f.k == "del" then return rank == "Inner Council" end
    -- A name by hand: what a Knight tells everyone at login needs the rule. In a catch-up it stands, for the rule may
    -- have changed since. So does the word of a member who has left.
    if f.k == "add" then
        if ns.kosMate(f.e, roster) then return false end   -- 0.255.0: never a guildmate
        if mine then return (ns.kosHandOK(db, rank)) end
        -- A Knight can speak for their own addition. Only Council can relay it, including after they leave.
        return (rank == "Knight" and ns.sameName(by, sender)) or (council and (not m or rank == "Knight" or rank == "Inner Council"))
    end
    return true
end
-- Takes many facts at once. Returns how many names joined the list.
function ns.kosTake(db, facts, sender, me, roster, now, mine)
    now = now or ns.kosClock()
    local g = ns.guildWar(db)
    ns.kosSettle(db, now)
    local before, later = {}, {}
    for name in pairs(g.kos) do before[name:lower()] = true end
    for _, f in ipairs(facts) do
        if allowed(db, f, roster, sender, mine) then
            if f.k == "claim" or f.k == "round" or f.k == "pledge" then later[#later+1] = f else ns.kosFact(db, f, now) end
        end
    end
    -- Oldest claim first, then the round numbers, then the pledges.
    local order = {claim = 1, round = 2, pledge = 3}
    table.sort(later, function(a, b)
        if a.k ~= b.k then return order[a.k] < order[b.k] end
        if a.at ~= b.at then return a.at < b.at end
        return tostring(a.id or a.e) .. tostring(a.by) < tostring(b.id or b.e) .. tostring(b.by)
    end)
    for _, f in ipairs(later) do
        local key, round = tostring(f.id or ""):match("^KOS%-(.+)%-(%d+)$")
        if f.k == "round" then ns.kosFact(db, f, now)
        elseif key and f.at <= now + ns.KOS_AHEAD then
            local book = ns.kosBook(db)
            local e = book.names[key]
            local teller = roster[sender] or roster[ns.shortName(sender or "")]
            if not e and teller and teller.rank == "Inner Council" then e = entryFor(book, key) end
            if e then
                local b = autoBounty(db, e, key, tonumber(round))
                if f.k == "claim" then
                    if b.status == "Resting" then b.status = "Open" end
                    local kill = {target = b.target, zone = f.z, at = f.at, witnesses = {}, source = f.source}
                    local json = ns.buildBountyClaim(b, f.by, kill, f.at)
                    pcall(ns.receiveBounty, db, json, ns.decode(json), f.by, me, roster)
                else pcall(ns.takePledge, db, b, f.by, f.gold, f.at, f.paid) end
            end
        end
    end
    ns.kosSettle(db, now)
    local added = 0
    for name in pairs(g.kos) do if not before[name:lower()] then added = added + 1 end end
    return added
end

-- Records ----------------------------------------------------------------------------------------------------------------

function ns.buildKosRule(me, hand, at)
    return '{"schema":"udl.kos-rule","version":1,"by":' .. ns.quote(me) .. ',"days":0,"hand":' .. ns.quote(hand) .. ',"at":' .. math.floor(at) .. "}"
end
function ns.buildStrikeClear(me, guild, note, at)
    return '{"schema":"udl.strike-clear","version":1,"by":' .. ns.quote(me) .. ',"guild":' .. ns.quote(guild) .. ',"reason":' .. ns.quote(trim(note):sub(1, 100))
        .. ',"at":' .. math.floor(at) .. "}"
end
function ns.buildKosMine(db, me)
    local facts = ns.kosFacts(db, me, ns.kosClock() - 7 * DAY, true)
    if #facts == 0 then return nil end
    return '{"schema":"udl.kos-mine","version":1,"by":' .. ns.quote(me) .. ',"facts":' .. ns.quote(ns.kosPack(facts)) .. "}"
end
ns.KOS_SCHEMAS = {["udl.kos-rule"] = true, ["udl.strike-clear"] = true, ["udl.kos-mine"] = true, ["udl.bounty-pledge"] = true}
function ns.receiveKos(db, json, record, sender, me, roster, now)
    now = now or ns.kosClock()
    local member = roster[sender]
    if not member then return nil, "not a guild member" end
    if record.version ~= 1 or not ns.sameName(record.by, sender) then return nil, "a member speaks only for themselves" end
    if db.ui and db.ui.kosSync == false and not ns.sameName(sender, me) then return nil, "Kill on Sight sync is off" end
    if record.schema == "udl.kos-mine" then return "kos-mine", ns.kosTake(db, ns.kosUnpack(record.facts), sender, me, roster, now, true) end
    if record.schema == "udl.bounty-pledge" then
        local at = tonumber(record.at)
        if not at or at > now + ns.KOS_AHEAD or type(record.bountyId) ~= "string" then return nil, "invalid pledge" end
        local b = db.bounties and db.bounties[record.bountyId]
        if not b then return ns.bountyHold(db, record.bountyId, json, sender) end
        local p, why = ns.takePledge(db, b, sender, record.gold, at)
        if not p then return nil, why end
        ns.kosSettle(db, now)
        return "bounty-pledge", record.bountyId
    end
    if member.rank ~= "Inner Council" then return nil, "only Inner Council does this" end
    -- A guild's name and the reason are short words. A list or a number in their place is refused.
    if record.schema == "udl.strike-clear" and not (type(record.guild) == "string" and #record.guild <= 60 and type(record.reason) == "string") then return nil, "invalid record" end
    local f = record.schema == "udl.kos-rule" and {k = "rule", hand = record.hand, by = sender, at = tonumber(record.at)}
        or {k = "clear", g = record.guild, note = record.reason, by = sender, at = tonumber(record.at)}
    local got, why = ns.kosFact(db, f, now)
    if not got then return nil, why end
    ns.kosSettle(db, now)
    return record.schema == "udl.kos-rule" and "kos-rule" or "strike-clear", {guild = f.g, by = ns.shortName(sender), note = f.note and f.note:sub(1, 100), new = got == "new"}
end
-- A name added or taken off by hand (udl.kos, WarRecord.lua).
function ns.kosHand(db, record, sender, rank, now, roster)
    local at = tonumber(record.t) or ns.stampTime(record.at) or now
    ns.kosSettle(db, now)
    local name, f, shown = first(record.enemy), nil, false
    if record.add then
        local ok, why = ns.kosHandOK(db, rank)
        if not ok then return nil, why end
        -- 0.255.0 (owner, Decide 219): refused where it is typed and where it is heard.
        local mate = ns.kosMate(name, roster)
        if mate then return nil, ns.shortName(mate) .. " is in the guild. A guildmate cannot go on Kill on Sight" end
        -- The spelling the game showed, when this addon has seen the enemy.
        for known in pairs(ns.guildWar(db).enemies) do if known:lower() == name:lower() then name, shown = known, true; break end end
        f = {k = "add", e = name, by = sender, note = tostring(record.note or ""), at = at}
    else
        if rank ~= "Inner Council" then return nil, "only Inner Council takes a name off" end
        f = {k = "del", e = name, by = sender, at = at}
    end
    local got, why = ns.kosFact(db, f, now)
    if not got then return nil, why end
    if shown then ns.kosSpell(db, name) end
    ns.kosSettle(db, now)
    local _, listed = ns.kosFind(db, name)
    return "kos", listed or name
end
-- A shared death or sighting (WarRecord.lua). Tells ns.kosHook what a counted death did.
function ns.kosEvent(db, record, sender, now)
    local seen = trim(record.guild)
    if seen == "" and tonumber(record.noguild) == 1 then seen = "-" end
    local settled = record.kind ~= "death" and seen ~= "" and ns.guildSeen(db, record.enemy, seen) or 0
    if not ns.deathCounts(record) then
        if settled > 0 then ns.kosSettle(db) end
        if settled > 0 and seen ~= "-" and ns.kosHook then
            pcall(ns.kosHook, {db = db, late = true, name = first(record.enemy), guild = seen, strikes = (ns.strikes(db, seen))}, sender)
        end
        return settled > 0 and "guild" or nil
    end
    local _, was = ns.kosFind(db, record.enemy)
    local got, how = ns.kosFact(db, {k = "death", e = record.enemy, v = sender, g = record.guild, z = record.zone, c = record.class, s = record.sur, at = tonumber(record.stamp)})
    if not got or how ~= "new" then return got and "same" or nil end
    ns.kosSettle(db)
    local k, name = ns.kosFind(db, record.enemy)
    local e = ns.kosBook(db).names[low(record.enemy)]
    local b = db.bounties and db.bounties[ns.autoBountyId(record.enemy, e.round)]
    if ns.kosHook then
        pcall(ns.kosHook, {db = db, name = name or e.name, victim = first(sender), zone = trim(record.zone), guild = trim(record.guild), strikes = (ns.strikes(db, record.guild)),
            listed = k ~= nil, fresh = k ~= nil and was == nil, bounty = b and b.status == "Open" and b or nil}, sender)
    end
    return "new"
end

-- The Armory ----------------------------------------------------------------------------------------------------------------

function ns.surnameOf(db, name)
    local n = ns.shortName(tostring(name or ""))
    local enemies = ns.warRecord(db).enemies
    local e = enemies[n] or enemies[first(n)]
    if e and (e.sur or "") ~= "" then return e.sur end
    local b = ns.kosBook(db).names[low(name)] or ns.kosBook(db).names[first(n):lower()]
    return b and b.sur or nil
end
function ns.armoryUrl(name, surname, eu)
    if trim(surname) == "" then return nil end
    return "https://worldofwarcraft.blizzard.com/" .. (eu and "en-gb/forever/eu" or "en-us/forever/us") .. "/armory/character/"
        .. (first(name) .. "-" .. trim(surname):gsub("%s+", "-")):lower()
end

-- What practice walks through, one step for each /bl practice kos.
ns.PRACTICE_KOS = {"death", "death", "death", "pledge", "claim", "clear"}
