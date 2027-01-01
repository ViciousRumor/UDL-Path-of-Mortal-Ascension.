local _, ns = ...

-- The muster (0.95.0): rare spawn calls, the guild premade board, catch-up on login and the Blood Moon.
-- Rare calls are zone only: layers are hidden, so a call says where, never which layer.
-- A premade is a sign-up list for a battleground group. Catch-up brings the Kill on Sight list and the gank
-- marks a member missed while offline. The Blood Moon is a 1 hour guild PvP event a seat holder starts, at
-- most once a day (placeholder rules, Claude's picks in the Policy Register). Souls only. Nothing earns Favor.

ns.RARE_GAP = 600               -- seconds before the same rare is called again
ns.RARE_NAME = 60               -- characters in a rare's name or zone: longer is refused
ns.RARE_KEEP = 50               -- rares kept: the oldest goes first
ns.RARE_MEMBER_GAP = 60         -- seconds before one member's next call of another rare is heard
ns.RARE_KINDS = {rare = "Rare", rareelite = "Rare elite", worldboss = "World boss"}
ns.PREMADE_AHEAD = 86400        -- a premade starts at most this far ahead
ns.PREMADE_KEEP = 1800          -- and stays listed this long after its start
ns.PREMADE_SIZE = 40
ns.CATCHUP_KOS = 40             -- names in one catch-up
ns.CATCHUP_MARKS = 30           -- gank marks in one catch-up
ns.CATCHUP_AWAY = 120           -- offline at least this long to ask
ns.BLOODMOON_SECONDS = 3600
ns.BLOODMOON_SOULS = 1          -- bonus Souls for each of your kills under the Blood Moon
ns.BLOODMOON_SOULS_MAX = 10

local short = ns.shortName
local function clean(text, n) return (tostring(text or ""):gsub("[~;|]", " "):sub(1, n or 40)) end

-- Rare spawn calls.
function ns.rares(db)
    db.rares = type(db.rares) == "table" and db.rares or {}
    return db.rares
end
function ns.buildRare(me, name, kind, zone, map, x, y, now)
    return '{"schema":"udl.rare","version":1,"by":' .. ns.quote(me) .. ',"name":' .. ns.quote(clean(name, 60)) .. ',"kind":' .. ns.quote(kind)
        .. ',"zone":' .. ns.quote(clean(zone or "", ns.RARE_NAME)) .. ',"map":' .. math.floor(tonumber(map) or 0)
        .. ',"x":' .. math.floor((tonumber(x) or 0) * 10000 + 0.5) .. ',"y":' .. math.floor((tonumber(y) or 0) * 10000 + 0.5)
        .. ',"at":' .. math.floor(tonumber(now) or 0) .. "}"
end
function ns.rareFresh(db, name, now)
    local r = ns.rares(db)[tostring(name)]
    return r ~= nil and r.at > now - ns.RARE_GAP
end
function ns.receiveRare(db, record, sender, roster, now)
    if not roster[sender] then return nil, "not a guild member" end
    if not ns.sameName(record.by, sender) then return nil, "a member calls only what they saw" end
    if type(record.name) ~= "string" or record.name == "" or not ns.RARE_KINDS[record.kind] or type(record.zone) ~= "string" or record.zone == "" then return nil, "invalid rare" end
    if #record.name > ns.RARE_NAME or #record.zone > ns.RARE_NAME then return nil, "invalid rare" end
    local fresh = ns.rareFresh(db, record.name, now)
    local map, x, y = tonumber(record.map) or 0, tonumber(record.x) or 0, tonumber(record.y) or 0
    local rares = ns.rares(db)
    -- One call a minute for each member (0.102.1), so no addon can flood the guild with alerts.
    local who = short(sender)
    for name, r in pairs(rares) do
        if name ~= record.name and r.by == who and r.at > now - ns.RARE_MEMBER_GAP then return nil, "one rare call a minute" end
    end
    rares[record.name] = {by = short(sender), kind = record.kind, zone = record.zone, at = now,
        pin = map > 0 and x >= 0 and x <= 10000 and y >= 0 and y <= 10000 and {mapID = map, x = x / 10000, y = y / 10000, name = record.name} or nil}
    local n = 0
    for name, r in pairs(rares) do if r.at < now - 86400 then rares[name] = nil else n = n + 1 end end
    while n > ns.RARE_KEEP do
        local oldest
        for name, r in pairs(rares) do if not oldest or r.at < rares[oldest].at or (r.at == rares[oldest].at and name < oldest) then oldest = name end end
        rares[oldest] = nil
        n = n - 1
    end
    return fresh and "rare-again" or "rare", record.name
end

-- The guild premade board.
function ns.premades(db)
    db.premades = type(db.premades) == "table" and db.premades or {}
    return db.premades
end
-- 0.255.0 (owner, Decide 224): a sign-up names a battleground the addon knows, so everyone can match it. The names are
-- the Calendar's battlegrounds (Calendar.lua).
function ns.premadeGrounds()
    local out = {}
    for _, p in ipairs(ns.EVENT_PLACES and ns.EVENT_PLACES.Battleground or {}) do out[#out+1] = p.name end
    return out
end
-- The known name a typed one means: the whole name in any capitals, its first letters when only one starts so, or the
-- short forms a queue takes (wsg, ab, av). nil for anything else.
function ns.premadeGround(text)
    local want = tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", ""):lower()
    if want == "" then return nil end
    local found, n = nil, 0
    for _, name in ipairs(ns.premadeGrounds()) do
        if name:lower() == want then return name end
        if name:lower():sub(1, #want) == want then found, n = name, n + 1 end
    end
    if n == 1 then return found end
    if n == 0 and ns.queueGround then
        local short = ns.queueGround(want)
        for _, name in ipairs(ns.premadeGrounds()) do if name == short then return name end end
    end
    return nil
end
ns.PREMADES_MEMBER = 10
-- kind: post {id, bg, start}, join {id}, leave {id}, cancel {id}.
function ns.buildPremade(kind, me, t, now)
    return '{"schema":"udl.premade","version":1,"kind":' .. ns.quote(kind) .. ',"by":' .. ns.quote(me) .. ',"id":' .. ns.quote(t.id)
        .. (kind == "post" and (',"bg":' .. ns.quote(clean(t.bg, 40)) .. ',"start":' .. math.floor(tonumber(t.start) or 0)) or "")
        .. ',"at":' .. math.floor(tonumber(now) or 0) .. "}"
end
function ns.receivePremade(db, json, record, sender, roster, now)
    if not roster[sender] then return nil, "not a guild member" end
    if not ns.sameName(record.by, sender) or type(record.id) ~= "string" or record.id == "" or #record.id > 80 then return nil, "invalid premade" end
    local list = ns.premades(db)
    local who = short(sender)
    if record.kind == "post" then
        local start = tonumber(record.start)
        if type(record.bg) ~= "string" or record.bg == "" or not start or start > now + ns.PREMADE_AHEAD or start < now - ns.PREMADE_KEEP then return nil, "invalid premade" end
        if record.id:match("^(.-)%-%d+$") ~= who then return nil, "a premade carries its leader's name" end
        local old = list[record.id]
        if old then return "premade-old", record.id end
        -- 0.255.0 (owner, Decide 224): known names only, kept as the addon spells them.
        local bg = #record.bg <= 40 and ns.premadeGround(record.bg)
        if not bg then return nil, "not a battleground the addon knows" end
        list[record.id] = {id = record.id, by = who, bg = bg, start = start, signed = {[who] = true}, json = ns.minify(json)}
        for id, p in pairs(list) do
            if (tonumber(p.start) or 0) < now - ns.PREMADE_KEEP - 86400 then list[id] = nil end
        end
        local rows = {}
        for id, p in pairs(list) do
            if p.by == who then rows[#rows + 1] = {at = tonumber(p.start) or 0, key = id, drop = function() list[id] = nil end} end
        end
        ns.newestStay(rows, ns.PREMADES_MEMBER)
        return "premade-post", record.id
    end
    local p = list[record.id]
    if not p or p.cancelled then return nil, "no such sign-up" end
    if record.kind == "join" then
        local n = 0
        for _ in pairs(p.signed) do n = n + 1 end
        if not p.signed[who] and n >= ns.PREMADE_SIZE then return nil, "the sign-up is full" end
        p.signed[who] = true
        return "premade-join", record.id
    elseif record.kind == "leave" then
        if who == p.by then return nil, "the leader cancels instead" end
        p.signed[who] = nil
        return "premade-leave", record.id
    elseif record.kind == "cancel" then
        if who ~= p.by and not ns.huntedSeat(roster, sender) then return nil, "the leader or a seat holder cancels" end
        p.cancelled = true
        return "premade-cancel", record.id
    end
    return nil, "invalid premade"
end
function ns.premadeList(db, now)
    local out = {}
    for id, p in pairs(ns.premades(db)) do
        if p.start < now - ns.PREMADE_KEEP - 86400 then ns.premades(db)[id] = nil
        elseif not p.cancelled and p.start >= now - ns.PREMADE_KEEP then out[#out+1] = p end
    end
    table.sort(out, function(a, b) if a.start ~= b.start then return a.start < b.start end return a.id < b.id end)
    return out
end
function ns.premadeNames(p)
    local names = {}
    for name in pairs(p.signed) do names[#names+1] = name end
    table.sort(names)
    return names
end
function ns.premadeLine(p, now, me)
    local names = ns.premadeNames(p)
    local left = p.start - now
    local when = left > 90 and ("in " .. (left >= 7200 and (math.floor(left / 3600) .. " hours") or (math.ceil(left / 60) .. " min"))) or (left > -60 and "now" or "started")
    return ("Sign-up: %s, %s, led by %s, %d signed%s"):format(p.bg, when, p.by, #names, p.signed[short(me)] and ". You are in" or "")
end
-- What this character made, sent again to members who come online.
function ns.myPremades(db, me, now)
    local out = {}
    for _, p in ipairs(ns.premadeList(db, now)) do
        if ns.sameName(p.by, me) and p.json then out[#out+1] = p.json
        elseif p.signed[short(me)] then out[#out+1] = ns.buildPremade("join", me, {id = p.id}, now) end
    end
    return out
end

-- Catch-up on login.
function ns.buildCatchAsk(me, since)
    return '{"schema":"udl.catchup-ask","version":1,"by":' .. ns.quote(me) .. ',"since":' .. math.floor(tonumber(since) or 0) .. "}"
end
function ns.buildCatchup(db, me, to, since, now, paused)
    ns.kosSettle(db)
    local kos, marks = {}, {}
    local list = {}
    for name, k in pairs(ns.guildWar(db).kos) do list[#list+1] = {name = name, k = k} end
    table.sort(list, function(a, b) if (a.k.at or 0) ~= (b.k.at or 0) then return (a.k.at or 0) > (b.k.at or 0) end return a.name < b.name end)
    for i, e in ipairs(list) do
        if i > ns.CATCHUP_KOS then break end
        kos[#kos+1] = ("%s~%s~%s~%d"):format(clean(e.name), clean(e.k.by), clean(e.k.note, 100), tonumber(e.k.at) or 0)
    end
    for _, g in ipairs(ns.intel(db).ganks) do
        if #marks >= ns.CATCHUP_MARKS then break end
        if g.at >= since and g.kind ~= "wraith" and g.mapID and not g.private and not ((db.shareLocation == false or paused) and ns.sameName(g.by, ns.shortName(me))) then
            marks[#marks+1] = ("%s~%s~%s~%d~%d~%d~%s~%d"):format(clean(g.by), g.kind, clean(g.enemy or ""), g.mapID, math.floor(g.x * 10000 + 0.5), math.floor(g.y * 10000 + 0.5), clean(g.zone or ""), g.at)
        end
    end
    return '{"schema":"udl.catchup","version":1,"by":' .. ns.quote(me) .. ',"to":' .. ns.quote(to) .. ',"kos":' .. ns.quote(table.concat(kos, ";"))
        .. ',"facts":' .. ns.quote(ns.kosPack(ns.kosFacts(db, me, since))) .. ',"marks":' .. ns.quote(table.concat(marks, ";")) .. ',"at":' .. math.floor(tonumber(now) or 0) .. "}"
end
-- asked: the members this character asked, so nobody can push a list unasked. What comes is dated, so the newest action wins.
function ns.receiveCatchup(db, record, sender, me, roster, now, asked)
    if not roster[sender] then return nil, "not a guild member" end
    if not ns.sameName(record.by, sender) or not ns.sameName(record.to, me) then return nil, "not for this character" end
    if not (asked and asked[short(sender)]) then return nil, "not asked for" end
    asked[short(sender)] = nil
    local added, marked = 0, 0
    if not (db.ui and db.ui.kosSync == false) and type(record.facts) == "string" then
        added = ns.kosTake(db, ns.kosUnpack(record.facts), sender, me, roster, nil, false)
    elseif not (db.ui and db.ui.kosSync == false) then
        -- An older version sends names alone. One taken off since stays off.
        local g = ns.guildWar(db)
        for part in tostring(record.kos or ""):gmatch("[^;]+") do
            local name, by, note, at = part:match("^(.-)~(.-)~(.-)~(%d+)$")
            local m = ns.rosterEntry and ns.rosterEntry(roster, by or "") or roster[short(by or "")]
            -- 0.268.0 (owner, Decide 288): an Officer's name on the list is taken only from an Officer.
            if name and name ~= "" and note ~= "" and m and m.rank == "Inner Council" and roster[sender].rank == "Inner Council" and not ns.kosFind(db, name) and added < ns.CATCHUP_KOS
                and not ns.kosMate(name, roster) then   -- 0.255.0: never a guildmate
                ns.wantedChanged(db)
                g.kos[name] = {by = by, note = note:sub(1, 100), at = tonumber(at)}
                added = added + 1
            end
        end
        ns.kosSettle(db)
    end
    local isCouncil = roster[sender] and roster[sender].rank == "Inner Council"
    for part in tostring(record.marks or ""):gmatch("[^;]+") do
        local by, kind, enemy, map, x, y, zone, at = part:match("^(.-)~(%a+)~(.-)~(%d+)~(%d+)~(%d+)~(.-)~(%d+)$")
        if by and by ~= "" and (isCouncil or ns.sameName(by, sender)) and marked < ns.CATCHUP_MARKS then
            local i = ns.intel(db)
            local key = by:lower() .. "|" .. kind .. "|" .. at
            local known = i.seenGank[key]
            -- The same key a live mark would have had, so nothing is counted twice.
            for k in pairs(i.seenGank) do if (k:gsub("^([^|%-]*)%-[^|]*|", "%1|")) == key then known = true end end
            if not known and ns.noteGank(db, {kind = kind, enemy = enemy, map = tonumber(map), x = tonumber(x), y = tonumber(y), zone = zone, at = tonumber(at)}, by, now) then
                marked = marked + 1
            end
        end
    end
    return "catchup", {kos = added, marks = marked}
end

-- The Blood Moon.
function ns.bloodMoon(db)
    return type(db.bloodMoon) == "table" and db.bloodMoon or nil
end
function ns.bloodMoonNow(db, now)
    local m = ns.bloodMoon(db)
    if m and now >= m.at and now < m.at + ns.BLOODMOON_SECONDS then return m end
end
function ns.buildBloodMoon(me, now)
    return '{"schema":"udl.bloodmoon","version":1,"by":' .. ns.quote(me) .. ',"at":' .. math.floor(tonumber(now) or 0) .. "}"
end
function ns.receiveBloodMoon(db, json, record, sender, roster, now)
    if not ns.huntedSeat(roster, sender) then return nil, "only the Arch Lich and Officers start a Blood Moon" end
    local at = tonumber(record.at)
    if record.version ~= 1 or not ns.sameName(record.by, sender) or not at or at > now + 300 or at <= now - ns.BLOODMOON_SECONDS then return nil, "invalid Blood Moon" end
    local old = ns.bloodMoon(db)
    if old and old.at == at then return "bloodmoon-old", at end
    if old and math.floor(old.at / 86400) == math.floor(at / 86400) then return nil, "a Blood Moon rises at most once a day. " .. ns.backAt(now) end
    if old and old.at > at then return nil, "a newer Blood Moon is known" end
    if old and (at < old.at + ns.BLOODMOON_SECONDS or now < old.at + ns.BLOODMOON_SECONDS) then return nil, "a Blood Moon is already up" end
    db.bloodMoon = {by = short(sender), at = at, kills = {}, seen = {}, json = ns.minify(json)}
    return "bloodmoon", at
end
-- A guildmate's kill under the Blood Moon. key: one count for each kill record.
function ns.bloodMoonKill(db, name, at, key)
    local m = ns.bloodMoon(db)
    if not m or at < m.at or at >= m.at + ns.BLOODMOON_SECONDS then return false end
    m.seen = m.seen or {}
    if m.seen[key] then return false end
    m.seen[key] = true
    m.kills[short(name)] = (m.kills[short(name)] or 0) + 1
    return true
end
function ns.bloodMoonBoard(db)
    local m = ns.bloodMoon(db)
    local out, total = {}, 0
    for name, n in pairs(m and m.kills or {}) do out[#out+1] = {name = name, kills = n}; total = total + n end
    table.sort(out, function(a, b) if a.kills ~= b.kills then return a.kills > b.kills end return a.name < b.name end)
    return out, total
end
function ns.bloodMoonLines(db, now, compact)
    local m = ns.bloodMoon(db)
    local live = ns.bloodMoonNow(db, now)
    if not m or (not live and now - m.at > 7 * 86400) then return {"No Blood Moon. An Officer starts one: 1 hour of war, at most once a day. " .. ns.backAt(now) .. "."} end
    local board, total = ns.bloodMoonBoard(db)
    local out = {live and ("The Blood Moon is up: %d min left. Started by %s."):format(math.ceil((m.at + ns.BLOODMOON_SECONDS - now) / 60), m.by)
        or ("Last Blood Moon: %s, started by %s."):format(ns.displayDate(m.at), m.by)}
    out[#out+1] = ("Guild kills: %d."):format(total) .. (board[1] and (" Most: %s, %d."):format(board[1].name, board[1].kills) or "")
    if not compact then
        for i = 2, math.min(#board, 4) do out[#out+1] = ("%d. %s, %d"):format(i, board[i].name, board[i].kills) end
        if live then out[#out+1] = ("Each of your kills pays %d Soul more, up to %d."):format(ns.BLOODMOON_SOULS, ns.BLOODMOON_SOULS_MAX) end
    end
    return out
end
-- Kills are counted from the war records every addon already shares.
local oldNote = ns.noteWarEvent
function ns.noteWarEvent(db, record, sender, now)
    local a, b = oldNote(db, record, sender, now)
    if a and record.kind == "kill" and tonumber(record.bg) ~= 1 and tonumber(record.inst) ~= 1
        and not (ns.instanceZone and ns.instanceZone(record.zone)) then
        ns.bloodMoonKill(db, sender, now, tostring(sender):lower() .. "|" .. tostring(record.enemy):lower() .. "|" .. tostring(record.at))
    end
    return a, b
end

-- The enemy tooltip line: Kill on Sight, wanted, and what they did to us.
function ns.enemyTipLines(db, name, now, today, guild)
    local g = ns.guildWar(db)
    local n = short(name)
    local out = {}
    local reason = ns.wantedReason(db, name, now)
    local k = ns.kosFind(db, name)
    if k then out[#out+1] = "Kill on Sight" .. (k.note ~= "" and (": " .. k.note) or "")
    elseif reason then out[#out+1] = "WANTED: " .. reason end
    local e = g.enemies[n]
    local parts = {}
    if e and (e.killedUs or 0) > 0 then parts[#parts+1] = ("Killed %d of us"):format(e.killedUs) end
    if e and (e.weKilled or 0) > 0 then parts[#parts+1] = ("we killed them %d time%s"):format(e.weKilled, e.weKilled == 1 and "" or "s") end
    if #parts > 0 then out[#out+1] = (table.concat(parts, ", "):gsub("^w", "W")) end
    if ns.openBountiesOn and #ns.openBountiesOn(db, name, today) > 0 then out[#out+1] = "A bounty is on their head" end
    -- 0.142.0: their guild's strikes, always with the number.
    local tip = ns.strikeTip and (not ns.featureOn or not db.ui or ns.featureOn(db.ui, "strikes")) and ns.strikeTip(db, name, guild)
    if tip then out[#out+1] = tip end
    -- 0.178.0: gold on their whole guild.
    guild = e and (e.guild or "") ~= "" and e.guild or guild
    local gb = (guild or "") ~= "" and (not db.ui or ns.featureOn(db.ui, "guildbounty")) and ns.gbOn(db, guild, now)[1]
    if gb then out[#out+1] = ("Bounty on <%s>: %s"):format(gb.guild, ns.gbShort(gb)) end
    return out
end
-- Which mark an enemy's nameplate carries: "skull" for Kill on Sight and wanted, "coin" for a bounty.
function ns.plateMark(db, name, now, today)
    if ns.openBountiesOn and #ns.openBountiesOn(db, name, today) > 0 then return "coin" end
    if ns.wantedReason(db, name, now) then return "skull" end
end

-- The first three Oaths a new member can look at: the first Mandatory Initiate Oaths by number.
function ns.firstOaths(n)
    local ids = {}
    for id, q in pairs(ns.catalog or {}) do
        if q.rank == "Initiate" and q.category == "Mandatory" and not q.retired then ids[#ids+1] = id end
    end
    table.sort(ids)
    local out = {}
    for i = 1, math.min(n or 3, #ids) do out[#out+1] = ns.catalog[ids[i]].name end
    return out
end
ns.WELCOME_TOUR = {
    "Home shows what to do now and what is waiting for you.",
    "Path is your own road: First Steps now, your Oaths and proof later.",
    "Guild has the roster, the calendar and the handbook.",
    "PvP and PvE count your fights and runs by themselves.",
}
