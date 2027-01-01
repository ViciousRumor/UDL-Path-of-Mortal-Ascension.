-- The Hierarchy of the Hunted (0.87.0): one guild ladder of the enemies who hurt UDL most.
-- Fed only by the guild's war events (WarRecord.lua): an enemy climbs by killing members and falls by dying to UDL.
-- Every member's addon works the same ladder out from the same events, so nothing new is sent.
-- Traits come from what members saw: no combat log. Rewards are Souls and the Nemesis Breaker mark, never Favor.
local _, ns = ...

-- might: kills on UDL members less deaths to UDL. most: how many may hold the tier at once.
ns.HUNTED_TIERS = {
    {key = "marked", name = "Marked", at = 1, souls = 2},
    {key = "hunted", name = "Hunted", at = 3, souls = 3},
    {key = "captain", name = "Captain", at = 6, souls = 5},
    {key = "warlord", name = "Warlord", at = 10, souls = 10, most = 3},
    {key = "bane", name = "Bane of the Dead", at = 15, souls = 20, most = 1},
}
ns.HUNTED_BROKEN = 3          -- a Bane killed this many times in one week is cast down to Marked
ns.HUNTED_RELENTLESS = 300    -- seconds: seen again this soon after dying to UDL
ns.HUNTED_SKULL = 2           -- cast off from Hunted or higher leaves a skull in the Ossuary
ns.TRAIT_SHARE = 0.6          -- a trait needs this share of what was seen
ns.TRAIT_SIGHTINGS = 5        -- and this many sightings
ns.TRAIT_KILLS = 3            -- or this many kills on members

local function short(n) return ns.shortName and ns.shortName(tostring(n or "")) or tostring(n or "") end
local function hourOf(now)
    local clock = date or (os and os.date)
    return clock and tonumber(clock("%H", now)) or 12
end

function ns.hunted(db)
    db.hunted = type(db.hunted) == "table" and db.hunted or {}
    local h = db.hunted
    h.foes = type(h.foes) == "table" and h.foes or {}
    h.skulls = type(h.skulls) == "table" and h.skulls or {}
    return h
end

local function newFoe(name, now)
    return {name = name, might = 0, kills = 0, falls = 0, tier = 0, peak = 0, since = now, rise = {}, scars = {},
        zones = {}, hours = {night = 0, dawn = 0, other = 0}, seen = 0, pack = 0, alone = 0, packSeen = 0,
        classes = {}, young = 0, leveled = 0, relentless = 0, baneFalls = {}}
end

-- A foe on the ladder, added when new (the Crown of Bones lifts a thief who kept it).
function ns.huntedFoe(db, name, now)
    local h, key = ns.hunted(db), short(name)
    h.foes[key] = h.foes[key] or newFoe(key, now)
    return h.foes[key]
end

function ns.tierName(t) local x = ns.HUNTED_TIERS[t or 0]; return x and x.name or "Off the ladder" end
function ns.huntedSouls(t) local x = ns.HUNTED_TIERS[t or 0]; return x and x.souls or 0 end

-- The ladder, highest first. Tiers by might, with the Warlord and Bane seats limited.
function ns.huntedLadder(db)
    local list = {}
    for _, f in pairs(ns.hunted(db).foes) do if f.might > 0 then list[#list+1] = f end end
    table.sort(list, function(a, b)
        if a.might ~= b.might then return a.might > b.might end
        if (a.since or 0) ~= (b.since or 0) then return (a.since or 0) < (b.since or 0) end
        return a.name < b.name
    end)
    return list
end
local ranked = setmetatable({}, {__mode = "k"})
local function relevel(db)
    local held, changes = {}, {}
    for _, f in ipairs(ns.huntedLadder(db)) do
        local t = 1
        for k = #ns.HUNTED_TIERS, 1, -1 do
            local tier = ns.HUNTED_TIERS[k]
            if f.might >= tier.at and (not tier.most or (held[k] or 0) < tier.most) then t = k; break end
        end
        held[t] = (held[t] or 0) + 1
        if t ~= f.tier then changes[#changes+1] = {foe = f, from = f.tier, to = t} end
        f.tier = t
        if t > (f.peak or 0) then f.peak = t end
        if t > 1 then f.broken = nil end
    end
    ranked[ns.hunted(db).foes] = true
    return changes
end
ns.huntedRelevel = relevel

function ns.huntedTier(db, name)
    local f = ns.hunted(db).foes[short(name)]
    return f and f.might > 0 and f.tier or 0, f
end

-- Mocking names earned from scars.
function ns.huntedEpithet(f)
    if not f then return nil end
    if (f.peak or 0) >= 5 and (f.tier or 0) < 5 then return "Bane No More" end
    if f.falls >= 3 and f.falls >= f.kills then return "the Humbled" end
    if f.falls >= 2 then return "the Twice-Fallen" end
    return nil
end

-- What the addon works out about how a foe plays, from sightings and kills.
function ns.huntedTraits(f)
    local out = {}
    if not f then return out end
    if f.packSeen >= ns.TRAIT_SIGHTINGS then
        if f.pack / f.packSeen >= ns.TRAIT_SHARE then out[#out+1] = "Pack hunter"
        elseif f.alone / f.packSeen >= ns.TRAIT_SHARE then out[#out+1] = "Lone wolf" end
    end
    if f.seen >= ns.TRAIT_SIGHTINGS then
        if f.hours.night / f.seen >= ns.TRAIT_SHARE then out[#out+1] = "Night stalker"
        elseif f.hours.dawn / f.seen >= ns.TRAIT_SHARE then out[#out+1] = "Dawn raider" end
        local best, n = nil, 0
        for z, c in pairs(f.zones) do if c > n or (c == n and best and z < best) then best, n = z, c end end
        if best and n / f.seen >= ns.TRAIT_SHARE then out[#out+1] = "Haunts " .. best end
    end
    if f.relentless >= 2 then out[#out+1] = "Relentless" end
    if f.kills >= ns.TRAIT_KILLS then
        if f.leveled >= ns.TRAIT_KILLS and f.young / f.leveled >= ns.TRAIT_SHARE then out[#out+1] = "Preys on the young" end
        local best, n = nil, 0
        for c, k in pairs(f.classes) do if k > n or (k == n and best and c < best) then best, n = c, k end end
        if best and n / f.kills >= ns.TRAIT_SHARE then out[#out+1] = "Breaker of " .. best .. "s" end
    end
    return out
end

-- One line for a foe: tier, name, epithet and record. thief: who holds the stolen Crown of Bones (0.88.0).
local function classWord(c)
    return (tostring(c):lower():gsub("^%l", string.upper))
end
function ns.huntedLine(f, thief)
    local ep = ns.huntedEpithet(f)
    return ("%s %s%s%s, %s, %s%s%s"):format(ns.tierName(f.tier), f.name, ep and (" " .. ep) or "",
        f.class and (" (" .. classWord(f.class) .. ")") or "", ns.plural(f.kills, "kill"), ns.plural(f.falls, "death"), f.broken and ", cast down from Bane" or "",
        thief and short(thief):lower() == f.name:lower() and ", Crown-thief" or "")
end

-- A war event from a member. Returns what changed, for the screen to announce:
-- {kind = "rise"|"fall"|"ended"|"broken"|"skull", name, from, to, by}
ns.HUNTED_ONE_DEATH = 30   -- seconds in which kills of one enemy by different members are one death
-- 0.255.0: the one test for a group kill, asked by the ladder and by Claimed Grounds. at: when the first of the group told of
-- this death. by: who told of it so far, in small letters. A member who tells of the enemy again tells of a new death.
function ns.oneDeath(at, by, who, now)
    return at ~= nil and now >= at and now - at <= ns.HUNTED_ONE_DEATH and not (by or {})[who]
end
function ns.huntedNoteEvent(db, record, sender, now)
    local h = ns.hunted(db)
    local name = short(record.enemy)
    if name == "" then return {} end
    -- Open world only, unless this member counts battlegrounds too (Settings).
    if tonumber(record.bg) == 1 and not (db.ui and db.ui.huntedBg) then return {} end
    if tonumber(record.duel) == 1 then return {} end
    local f = h.foes[name]
    local kind, by = record.kind, short(sender)
    local out = {}
    if kind == "death" then
        if not f then
            local n, total = 0, 0
            for _, foe in pairs(h.foes) do
                total = total + 1
                if foe.from == by then n = n + 1 end
            end
            if n >= ns.ENEMIES_MEMBER then return out end
            local maxFoes = ns.HUNTED_MAX or 1000
            if total >= maxFoes then
                local dropKey, dropFoe
                for fk, foe in pairs(h.foes) do
                    if not dropFoe or (foe.might or 0) < (dropFoe.might or 0)
                        or ((foe.might or 0) == (dropFoe.might or 0) and (foe.since or 0) < (dropFoe.since or 0)) then
                        dropKey, dropFoe = fk, foe
                    end
                end
                if dropKey then h.foes[dropKey] = nil end
            end
            f = newFoe(name, now)
            f.from = by
        end
        h.foes[name] = f
        f.kills, f.might, f.since = f.kills + 1, f.might + 1, now
        local vc = ns.memberClass and ns.memberClass(sender)
        if vc then f.classes[vc] = (f.classes[vc] or 0) + 1 end
        local lv, mine = tonumber(record.level), tonumber(record.mine)
        if lv and mine and lv > 0 and mine > 0 then
            f.leveled = f.leveled + 1
            if lv - mine >= 10 then f.young = f.young + 1 end
        end
        f.lastKill = {member = by, zone = record.zone, at = now}
    elseif not f then
        return out
    end
    -- 0.201.0: a group is credited together, and each member's addon tells of the same death. It costs the enemy one fall.
    if kind == "kill" then
        local who = by:lower()
        if ns.oneDeath(f.fellAt, f.fellBy, who, now) then
            f.fellBy = f.fellBy or {}
            f.fellBy[who] = true
            return out
        end
        f.fellAt, f.fellBy = now, {[who] = true}
    end
    h.latest = math.max(h.latest or 0, now)
    if record.class and record.class ~= "" then f.class = record.class end
    if record.guild and record.guild ~= "" then f.guild = record.guild end
    -- Relentless: back within 5 minutes of dying to UDL.
    if kind ~= "kill" and f.lastFall and now - f.lastFall > 5 and now - f.lastFall <= ns.HUNTED_RELENTLESS then
        f.relentless, f.lastFall = f.relentless + 1, nil
    end
    -- Where, when and with whom the foe was seen.
    f.seen = f.seen + 1
    local zone = tostring(record.zone or "")
    if zone ~= "" then
        local n = 0
        for _ in pairs(f.zones) do n = n + 1 end
        if f.zones[zone] or n < 20 then f.zones[zone] = (f.zones[zone] or 0) + 1 end
    end
    local hr = hourOf(now)
    local band = (hr >= 21 or hr < 5) and "night" or (hr < 10) and "dawn" or "other"
    f.hours[band] = f.hours[band] + 1
    local pack = tonumber(record.pack)
    if pack then
        f.packSeen = f.packSeen + 1
        if pack >= 2 then f.pack = f.pack + 1 elseif pack == 0 then f.alone = f.alone + 1 end
    end
    local wasTier = f.might > 0 and f.tier or 0
    if kind == "kill" then
        f.falls, f.might, f.lastFall = f.falls + 1, math.max(0, f.might - 1), now
        table.insert(f.scars, 1, {by = by, zone = zone, at = now})
        while #f.scars > 10 do table.remove(f.scars) end
        -- A Bane killed 3 times in one week is cast down to Marked.
        if wasTier == 5 then
            local curWeek = ns.weekKey(now)
            local week = curWeek
            if type(record.week) == "string" and (record.week == curWeek or record.week == ns.weekKey(now - 86400) or record.week == ns.weekKey(now + 86400)) then
                week = record.week
            end
            for wk in pairs(f.baneFalls) do if wk ~= week then f.baneFalls[wk] = nil end end
            f.baneFalls[week] = (f.baneFalls[week] or 0) + 1
            if f.baneFalls[week] >= ns.HUNTED_BROKEN then
                f.might, f.broken, f.baneFalls = 1, true, {}
                out[#out+1] = {kind = "broken", name = name, by = by}
            end
        end
    end
    -- A sighting updates traits above, but neither might nor tie order.
    -- Reconcile a newly loaded ladder once, including old saved tiers.
    if kind == "seen" and ranked[h.foes] then return out end
    local peak = f.peak or 0
    local changes = relevel(db)
    for _, c in ipairs(changes) do
        local cf = c.foe
        if c.to > c.from and cf == f then
            -- The rise keeps each new height reached, and who they killed to reach it.
            if c.to > peak then
                table.insert(f.rise, 1, {tier = c.to, at = now, member = by})
                while #f.rise > 8 do table.remove(f.rise) end
            end
            out[#out+1] = {kind = "rise", name = cf.name, from = c.from, to = c.to, by = by}
        elseif c.to < c.from then
            out[#out+1] = {kind = (cf == f and kind == "kill" and c.from >= 4) and "ended" or "fall", name = cf.name, from = c.from, to = c.to, by = by}
        end
    end
    -- Cast off the ladder: a skull for the Ossuary when it had reached Hunted.
    if kind == "kill" and f.might == 0 then
        if wasTier >= 4 and not (out[#out] and out[#out].kind == "ended") then
            out[#out+1] = {kind = "ended", name = name, from = wasTier, to = 0, by = by}
        end
        if (f.peak or 0) >= ns.HUNTED_SKULL then
            table.insert(h.skulls, 1, {name = name, class = f.class, guild = f.guild, peak = f.peak, kills = f.kills, falls = f.falls,
                rise = f.rise, scars = f.scars, final = by, tierAtEnd = wasTier, zone = zone, at = now, glow = f.peak >= 5 or nil})
            while #h.skulls > 100 do table.remove(h.skulls) end
            out[#out+1] = {kind = "skull", name = name, to = f.peak, by = by}
        end
        h.foes[name] = nil
    end
    return out
end

-- The text the guild is told for a change.
function ns.huntedText(c)
    if c.kind == "rise" then
        return c.to == 5 and ("%s is the Bane of the Dead after killing %s"):format(c.name, c.by)
            or ("%s rises to %s after killing %s"):format(c.name, ns.tierName(c.to), c.by)
    elseif c.kind == "fall" then
        return ("%s falls to %s"):format(c.name, ns.tierName(c.to))
    elseif c.kind == "ended" then
        return ("%s ended %s the %s"):format(c.by, c.name, ns.tierName(c.from))
    elseif c.kind == "broken" then
        return ("%s is cast down from Bane to Marked: killed %d times this week"):format(c.name, ns.HUNTED_BROKEN)
    elseif c.kind == "skull" then
        return ("%s joins the Ossuary. Final blow: %s"):format(c.name, c.by)
    end
    return c.name
end

-- A skull's lines for the Ossuary: the rise, the scars, the final blow.
function ns.skullLines(s)
    local out = {("%s%s, once %s%s"):format(s.glow and "Glowing skull: " or "", s.name, ns.tierName(s.peak), s.class and (" (" .. classWord(s.class) .. ")") or "")}
    out[#out+1] = ("Killed %d of us, died to us %s. Final blow: %s"):format(s.kills or 0, ns.plural(s.falls or 0, "time"), s.final or "?")
    local rise = {}
    for i = #(s.rise or {}), 1, -1 do rise[#rise+1] = ns.tierName(s.rise[i].tier) end
    if #rise > 0 then out[#out+1] = "Rise: " .. table.concat(rise, ", ") end
    return out
end
function ns.scarLine(sc, clock)
    clock = clock or date or (os and os.date)
    return ("Died to %s%s, %s"):format(sc.by, (sc.zone or "") ~= "" and (" in " .. sc.zone) or "", clock and ns.displayDate(sc.at, true, false, clock) or tostring(sc.at))
end

-- Sample ladder for /bl test hunted and the tests.
function ns.huntedSample(db, now)
    local h = ns.hunted(db)
    local function foe(name, class, might, kills, falls)
        local f = newFoe(name, now)
        f.class, f.might, f.kills, f.falls = class, might, kills, falls
        f.seen, f.packSeen, f.pack, f.hours.night = 8, 6, 5, 6
        f.zones = {["Hillsbrad Foothills"] = 6, Ashenvale = 2}
        h.foes[name] = f
        return f
    end
    foe("Skarlok", "Rogue", 16, 18, 2)
    foe("Venmira", "Mage", 11, 12, 1)
    foe("Thrask", "Warrior", 7, 9, 2).classes = {Priest = 6}
    foe("Ozzen", "Hunter", 3, 3, 0)
    relevel(db)
    table.insert(h.skulls, 1, {name = "Grimhal", class = "Warlock", peak = 5, kills = 21, falls = 9, final = "Morth",
        rise = {{tier = 5}, {tier = 4}, {tier = 3}}, scars = {}, at = now, glow = true})
    return h
end

-- Catch-up: a member who missed events while offline asks the online seat holders (the Arch Lich and Officers)
-- for their ladder on login, and adopts the newest answer that is newer than their own.
ns.HUNTED_SNAP_FOES, ns.HUNTED_SNAP_SKULLS, ns.HUNTED_ASK_WAIT = 40, 20, 600
local function enc(v)
    local t = type(v)
    if t == "number" then return tostring(math.floor(v + 0.5)) end
    if t == "boolean" then return v and "true" or "false" end
    if t == "string" then return ns.quote(v) end
    if t ~= "table" then return "null" end
    local parts = {}
    if v[1] ~= nil then
        for _, x in ipairs(v) do parts[#parts+1] = enc(x) end
        return "[" .. table.concat(parts, ",") .. "]"
    end
    local keys = {}
    for k in pairs(v) do if type(k) == "string" then keys[#keys+1] = k end end
    table.sort(keys)
    for _, k in ipairs(keys) do parts[#parts+1] = ns.quote(k) .. ":" .. enc(v[k]) end
    return "{" .. table.concat(parts, ",") .. "}"
end
ns.huntedEncode = enc
local function isSeat(roster, name)
    local m = roster and (ns.rosterEntry and ns.rosterEntry(roster, name) or roster[short(name)])
    return m and m.rank == "Inner Council" and (m.seat == "Arch Lich" or m.seat == "Officer") or false
end
ns.huntedSeat = isSeat
local FOE_NUMS = {"might", "kills", "falls", "tier", "peak", "since", "seen", "pack", "alone", "packSeen", "young", "leveled", "relentless", "lastFall"}
function ns.buildHuntedAsk(me, latest, now)
    return '{"schema":"udl.hunted-ask","version":1,"by":' .. ns.quote(me) .. ',"latest":' .. math.floor(tonumber(latest) or 0)
        .. ',"at":' .. ns.quote(ns.timestamp(now)) .. "}"
end
-- 0.88.0: the Crown of Bones rides the same catch-up, so a member back from offline knows who holds it.
local function crownPart(db)
    local c = ns.crown and ns.crown(db)
    if not c then return "" end
    return ',"crown":' .. enc({holder = c.holder, since = c.since, thief = c.thief, stolen = c.stolen})
end
function ns.huntedSnapshot(db, me, to, now)
    local h = ns.hunted(db)
    local foes = {}
    for i, f in ipairs(ns.huntedLadder(db)) do
        if i > ns.HUNTED_SNAP_FOES then break end
        local o = {name = f.name, class = f.class, guild = f.guild, broken = f.broken or nil, zones = f.zones, hours = f.hours,
            classes = f.classes, scars = f.scars, rise = f.rise, baneFalls = f.baneFalls}
        for _, k in ipairs(FOE_NUMS) do o[k] = f[k] end
        foes[#foes+1] = o
    end
    local skulls = {}
    for i, s in ipairs(h.skulls) do if i <= ns.HUNTED_SNAP_SKULLS then skulls[#skulls+1] = s end end
    return '{"schema":"udl.hunted-ladder","version":1,"by":' .. ns.quote(me) .. ',"to":' .. ns.quote(to)
        .. ',"latest":' .. math.floor(h.latest or 0) .. ',"foes":' .. enc(foes) .. ',"skulls":' .. enc(skulls) .. crownPart(db) .. "}"
end
-- Only plain numbers and short names are taken from a snapshot.
local function num(v) v = tonumber(v); return v and math.floor(v) or 0 end
local function str(v) return type(v) == "string" and v ~= "" and v:sub(1, 60) or nil end
local function counts(t, limit)
    local out, n = {}, 0
    for k, v in pairs(type(t) == "table" and t or {}) do
        if type(k) == "string" and n < limit then out[k:sub(1, 60)] = num(v); n = n + 1 end
    end
    return out
end
local function lines(t, fields)
    local out = {}
    for i, x in ipairs(type(t) == "table" and t or {}) do
        if i > 10 then break end
        if type(x) == "table" then
            local o = {}
            for k, kind in pairs(fields) do o[k] = kind == "n" and num(x[k]) or str(x[k]) end
            out[#out+1] = o
        end
    end
    return out
end
local function cleanFoe(o, now)
    local name = str(o.name)
    if not name then return nil end
    local f = newFoe(short(name), now)
    for _, k in ipairs(FOE_NUMS) do f[k] = num(o[k]) end
    if f.lastFall == 0 then f.lastFall = nil end
    f.class, f.guild, f.broken = str(o.class), str(o.guild), o.broken == true or nil
    f.zones, f.classes, f.baneFalls = counts(o.zones, 20), counts(o.classes, 12), counts(o.baneFalls, 4)
    local hr = counts(o.hours, 3)
    f.hours = {night = hr.night or 0, dawn = hr.dawn or 0, other = hr.other or 0}
    f.scars = lines(o.scars, {by = "s", zone = "s", at = "n"})
    f.rise = lines(o.rise, {tier = "n", at = "n", member = "s"})
    return f
end
function ns.receiveHunted(db, record, sender, me, roster, now)
    now = now or time()
    if not ns.sameName(record.by, sender) then return nil, "a member speaks only for themselves" end
    local h = ns.hunted(db)
    if record.schema == "udl.hunted-ask" then
        if ns.sameName(sender, me) or not isSeat(roster, me) then return nil, "not for this character" end
        if not roster[short(sender)] then return nil, "not a guild member" end
        h.answered = type(h.answered) == "table" and h.answered or {}
        local key = short(sender):lower()
        if (h.answered[key] or 0) > now - ns.HUNTED_ASK_WAIT then return nil, "answered within the last ten minutes" end
        if num(record.latest) >= (h.latest or 0) then return nil, "their ladder is as new as ours" end
        h.answered[key] = now
        return "hunted-ask", ns.huntedSnapshot(db, me, short(sender), now)
    end
    if record.schema ~= "udl.hunted-ladder" then return nil, "unknown record" end
    if not isSeat(roster, sender) then return nil, "only the Arch Lich and Officers send the ladder" end
    if not ns.sameName(record.to, me) then return nil, "not for this character" end
    if not h.asked or now - h.asked > ns.HUNTED_ASK_WAIT then return nil, "this character did not ask" end
    if num(record.latest) <= (h.latest or 0) then return nil, "our ladder is newer" end
    local foes = {}
    for i, o in ipairs(type(record.foes) == "table" and record.foes or {}) do
        if i > ns.HUNTED_SNAP_FOES then break end
        local f = type(o) == "table" and cleanFoe(o, now)
        if f and f.might > 0 then foes[f.name] = f end
    end
    h.foes, h.latest = foes, num(record.latest)
    -- Skulls are kept: theirs are added to ours.
    local have = {}
    for _, s in ipairs(h.skulls) do have[short(s.name):lower() .. "|" .. tostring(num(s.at))] = true end
    for i, s in ipairs(type(record.skulls) == "table" and record.skulls or {}) do
        if i > ns.HUNTED_SNAP_SKULLS then break end
        local name = type(s) == "table" and short(str(s.name)) or ""
        local skey = name:lower() .. "|" .. tostring(num(s.at))
        if name ~= "" and not have[skey] then
            have[skey] = true
            h.skulls[#h.skulls+1] = {name = name, class = str(s.class), guild = str(s.guild), peak = num(s.peak), kills = num(s.kills),
                falls = num(s.falls), final = str(s.final), tierAtEnd = s.tierAtEnd ~= nil and math.max(0, math.min(5, num(s.tierAtEnd))) or nil,
                zone = str(s.zone), at = num(s.at), glow = s.glow == true or nil,
                rise = lines(s.rise, {tier = "n", at = "n", member = "s"}), scars = lines(s.scars, {by = "s", zone = "s", at = "n"})}
        end
    end
    table.sort(h.skulls, function(a, b) return (a.at or 0) > (b.at or 0) end)
    while #h.skulls > 100 do table.remove(h.skulls) end
    relevel(db)
    local cr = type(record.crown) == "table" and record.crown
    if cr and ns.crown then
        local c = ns.crown(db)
        c.holder, c.thief = str(cr.holder) and short(str(cr.holder)) or nil, str(cr.thief) and short(str(cr.thief)) or nil
        c.since, c.stolen = c.holder and num(cr.since) or nil, c.thief and num(cr.stolen) or nil
        if c.holder then c.thief, c.stolen = nil, nil else c.status, c.lost = nil, nil end
    end
    return "hunted-ladder", short(sender)
end
