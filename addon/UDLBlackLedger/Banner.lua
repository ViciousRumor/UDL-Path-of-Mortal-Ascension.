local _, ns = ...

-- 0.97.0: Same layer?, the Banner and the War Camp. Open world only: guild messages wait inside instances.
-- Same layer?: layers are hidden, so the addon can only notice a guildmate who is beside you on the map but
-- never in sight. Joining their group puts you on their layer.
-- The Banner: one leader raises it and every member gets an arrow and a distance to them.
-- The War Camp: a plan for a guild campfire. Members tick the piece they bring. No reward.

local short = ns.shortName
local function clean(text, n) return (tostring(text or ""):gsub("[~;|\n\r]", " "):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", ""):sub(1, n or 40)) end

-- Same layer? ------------------------------------------------------------------------------------------
ns.LAYER_YARDS = 40          -- a guildmate this close should be in sight
ns.LAYER_WAIT = 20           -- seconds beside you before they count as missing
ns.LAYER_SEEN = 30           -- seen this recently counts as in sight
ns.LAYER_GAP = 600           -- seconds between two alerts on the same member
ns.LAYER_ASK_KEEP = 300      -- an ask stays on the tracker this long
-- near: {name = {since, yards}}, seen: {name = time}. Returns the names beside you long enough and not seen, nearest first.
function ns.layerSuspects(near, seen, now)
    local out = {}
    for name, n in pairs(near or {}) do
        if now - n.since >= ns.LAYER_WAIT and not (seen and seen[name] and now - seen[name] <= ns.LAYER_SEEN) then
            out[#out+1] = {name = name, yards = n.yards}
        end
    end
    table.sort(out, function(a, b) if a.yards ~= b.yards then return a.yards < b.yards end return a.name < b.name end)
    return out
end
function ns.buildLayerAsk(me, to, now)
    return '{"schema":"udl.layer-ask","version":1,"by":' .. ns.quote(me) .. ',"to":' .. ns.quote(to) .. ',"at":' .. math.floor(tonumber(now) or 0) .. "}"
end
function ns.receiveLayerAsk(record, sender, me, roster, now)
    local m, sKey
    if ns.rosterEntry then m, sKey = ns.rosterEntry(roster, sender) else m = roster[short(sender)] end
    if not m then return nil, "not a guild member" end
    sKey = sKey or short(sender)
    local byKey, toKey, meKey
    if ns.rosterEntry then
        _, byKey = ns.rosterEntry(roster, record.by)
        _, toKey = ns.rosterEntry(roster, record.to)
        _, meKey = ns.rosterEntry(roster, me)
    end
    local byOk = ns.sameName(record.by, sender) or (byKey and byKey == sKey)
    local toOk = ns.sameName(record.to, me) or (toKey and meKey and toKey == meKey)
    if not (byOk and toOk) then return nil, "not for this character" end
    if math.abs((tonumber(record.at) or 0) - now) > 300 then return nil, "old ask" end
    return "layer-ask", sKey
end

-- The Banner -------------------------------------------------------------------------------------------
ns.BANNER_SECONDS = 1800
function ns.bannerRank(roster, name)
    local m = roster and ((ns.rosterEntry and ns.rosterEntry(roster, name)) or roster[short(name)])
    return m ~= nil and (m.rank == "Knight" or m.rank == "Inner Council")
end
function ns.bannerNow(db, now)
    local b = type(db.banner) == "table" and db.banner or nil
    if b and not b.down and type(b.at) == "number" and now < b.at + ns.BANNER_SECONDS then return b end
end
function ns.buildBanner(kind, me, now)
    return '{"schema":"udl.banner","version":1,"kind":' .. ns.quote(kind) .. ',"by":' .. ns.quote(me) .. ',"at":' .. math.floor(tonumber(now) or 0) .. "}"
end
-- One Banner at a time: while one is up, another leader's is refused. The earlier one stands.
function ns.receiveBanner(db, json, record, sender, roster, now)
    local member = ns.rosterEntry(roster, sender)
    if not member then return nil, "not a guild member" end
    if not ns.sameName(record.by, sender) then return nil, "a leader raises their own Banner" end
    local at, by = tonumber(record.at) or 0, short(sender)
    local raw = type(db.banner) == "table" and db.banner or nil
    local cur = ns.bannerNow(db, now)
    if record.kind == "raise" then
        if not ns.bannerRank(roster, sender) then return nil, "only Knights and Inner Council raise the Banner" end
        if at > now + 300 or at < now - ns.BANNER_SECONDS then return "banner-old" end
        local downBy = {}
        if raw and type(raw.downBy) == "table" then
            for who, t in pairs(raw.downBy) do
                if type(t) == "number" and now <= t + ns.BANNER_SECONDS then downBy[who] = t end
            end
        end
        if raw and raw.down then
            local stop = math.max(tonumber(raw.at) or 0, tonumber(raw.downAt) or 0)
            if now <= stop + ns.BANNER_SECONDS then
                if raw.by then downBy[raw.by] = math.max(downBy[raw.by] or 0, stop) end
                if at < stop then return "banner-old" end
            end
        end
        if downBy[by] and at <= downBy[by] then return "banner-old" end
        if cur and cur.by ~= by then
            local curM = ns.rosterEntry and ns.rosterEntry(roster, cur.by) or roster[cur.by]
            local curIC = curM and curM.rank == "Inner Council"
            if (curIC and member.rank ~= "Inner Council") or cur.at <= at or (cur.at - at) > 15 then
                return nil, cur.by .. "'s Banner is up. One Banner at a time"
            end
        end
        if cur and cur.by == by and cur.at >= at then return "banner-old" end
        db.banner = {by = by, at = at, json = json, downBy = next(downBy) and downBy or nil}
        return "banner-raise", by
    elseif record.kind == "lower" then
        if not cur then return "banner-old" end
        if cur.by ~= by and member.rank ~= "Inner Council" then return nil, "only its bearer or Inner Council lowers a Banner" end
        if at < cur.at or at > now + 300 then return "banner-old" end
        cur.down = true
        cur.downAt = at
        cur.downBy = type(cur.downBy) == "table" and cur.downBy or {}
        cur.downBy[cur.by] = math.max(cur.downBy[cur.by] or 0, at)
        return "banner-lower", cur.by
    end
    return nil, "invalid Banner"
end
-- Which way: east and north in yards to one of eight compass words.
ns.COMPASS = {"north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"}
function ns.compassWord(east, north)
    if not (east and north) or (east == 0 and north == 0) then return nil end
    local deg = math.deg(math.atan2(east, north)) % 360
    return ns.COMPASS[math.floor((deg + 22.5) / 45) % 8 + 1], math.rad(deg)
end
function ns.bannerLines(b, now, me, yards, word)
    if not b then return {"No Banner is up."} end
    local left = math.max(1, math.ceil((b.at + ns.BANNER_SECONDS - now) / 60))
    if ns.sameName(b.by, me) then return {("Your Banner is up. %d min left."):format(left), "Every member has an arrow to you."} end
    local out = {("%s's Banner. %d min left."):format(b.by, left)}
    out[#out+1] = yards and ("%d yards %s."):format(math.floor(yards + 0.5), word or "away") or "Not on your map. Their place is not shared or is far away."
    return out
end

-- The War Camp -----------------------------------------------------------------------------------------
ns.CAMP_KEEP = 3 * 3600      -- a camp stays listed this long after its start
ns.CAMP_AHEAD = 7 * 86400
ns.CAMP_PIECES_MAX = 16
-- The standard list, one piece a profession. The planner may type their own.
ns.CAMP_PIECES = {"Alchemy piece", "Blacksmithing piece", "Cooking piece", "Enchanting piece", "Engineering piece", "First Aid piece",
    "Fishing piece", "Herbalism piece", "Leatherworking piece", "Mining piece", "Skinning piece", "Tailoring piece"}
function ns.campPieces(text)
    local out, seen = {}, {}
    for part in tostring(text or ""):gmatch("[^;]+") do
        local p = clean(part, 40)
        if p ~= "" and not seen[p:lower()] and #out < ns.CAMP_PIECES_MAX then seen[p:lower()] = true; out[#out+1] = p end
    end
    return out
end
function ns.campNow(db, now)
    local c = type(db.camp) == "table" and db.camp or nil
    if c and not c.struck and now < c.at + ns.CAMP_KEEP then return c end
end
-- kinds: plan {id, at, place, map, x, y, pieces = {..}}, bring and drop {id, piece = index}, strike {id}.
function ns.buildCamp(kind, me, t, now)
    local s = '{"schema":"udl.warcamp","version":1,"kind":' .. ns.quote(kind) .. ',"by":' .. ns.quote(me) .. ',"id":' .. ns.quote(t.id)
    if kind == "plan" then
        s = s .. ',"at":' .. math.floor(t.at) .. ',"place":' .. ns.quote(clean(t.place, 60)) .. ',"map":' .. math.floor(tonumber(t.map) or 0)
            .. ',"x":' .. math.floor((tonumber(t.x) or 0) * 10000 + 0.5) .. ',"y":' .. math.floor((tonumber(t.y) or 0) * 10000 + 0.5)
            .. ',"pieces":' .. ns.quote(table.concat(t.pieces, ";"))
    elseif kind == "bring" or kind == "drop" then
        s = s .. ',"piece":' .. math.floor(tonumber(t.piece) or 0)
    end
    return s .. ',"sent":' .. math.floor(tonumber(now) or 0) .. "}"
end
function ns.receiveCamp(db, json, record, sender, roster, now)
    local member = ns.rosterEntry(roster, sender)
    if not member then return nil, "not a guild member" end
    if not ns.sameName(record.by, sender) then return nil, "a member speaks for themselves" end
    local by, id = short(sender), tostring(record.id or "")
    local raw = type(db.camp) == "table" and db.camp or nil
    local cur = ns.campNow(db, now)
    if record.kind == "plan" then
        if not ns.sameName(id:match("^(.-)%-%d+$") or "", by) then return nil, "a camp is planned by the member who posts it" end
        local at = tonumber(record.at) or 0
        if at < now - ns.CAMP_KEEP or at > now + ns.CAMP_AHEAD then return "camp-old" end
        local pieces = ns.campPieces(record.pieces)
        if #pieces == 0 then return nil, "a camp needs pieces" end
        local struckIds = {}
        if raw and type(raw.struckIds) == "table" then
            for oldId, oldAt in pairs(raw.struckIds) do
                if type(oldAt) == "number" and now <= oldAt + ns.CAMP_KEEP then struckIds[oldId] = oldAt end
            end
        end
        if raw and raw.struck and raw.id and now <= (tonumber(raw.at) or 0) + ns.CAMP_KEEP then
            struckIds[raw.id] = tonumber(raw.at) or 0
        end
        if struckIds[id] then return "camp-old" end
        if raw and (raw.struck or cur) then
            if raw.id == id then return "camp-old" end
            local seq, rawSeq = tonumber(id:match("%-(%d+)$")), tonumber(tostring(raw.id or ""):match("%-(%d+)$"))
            if raw.by == by and seq and rawSeq and seq <= rawSeq then return "camp-old" end
        end
        if cur and cur.by ~= by then return nil, cur.by .. " has a War Camp planned. One camp at a time" end
        local map, x, y = tonumber(record.map) or 0, tonumber(record.x) or 0, tonumber(record.y) or 0
        db.camp = {id = id, by = by, at = at, place = clean(record.place, 60), pieces = pieces, bring = {}, json = json,
            struckIds = next(struckIds) and struckIds or nil,
            pin = map > 0 and x >= 0 and x <= 10000 and y >= 0 and y <= 10000 and {mapID = map, x = x / 10000, y = y / 10000, name = "War Camp"} or nil}
        return "camp-plan", id
    end
    if not cur or cur.id ~= id then return "camp-old" end
    if record.kind == "strike" then
        if cur.by ~= by and member.rank ~= "Inner Council" then return nil, "only its planner or Inner Council strikes a camp" end
        cur.struck = true
        cur.struckIds = type(cur.struckIds) == "table" and cur.struckIds or {}
        cur.struckIds[cur.id] = tonumber(cur.at) or 0
        return "camp-strike", id
    end
    local i = tonumber(record.piece)
    if not (i and cur.pieces[i]) then return nil, "no such piece" end
    cur.bring[i] = cur.bring[i] or {}
    if record.kind == "bring" then cur.bring[i][by] = true; return "camp-bring", id end
    if record.kind == "drop" then cur.bring[i][by] = nil; return "camp-drop", id end
    return nil, "invalid camp"
end
function ns.campBringers(c, i)
    local names = {}
    for name in pairs(c.bring[i] or {}) do names[#names+1] = name end
    table.sort(names)
    return names
end
function ns.campCovered(c)
    local n = 0
    for i in ipairs(c.pieces) do if #ns.campBringers(c, i) > 0 then n = n + 1 end end
    return n
end
function ns.campWhen(c, now)
    local d = c.at - now
    if d <= 0 then return "now" end
    if d < 5400 then return ("in %d min"):format(math.ceil(d / 60)) end
    if d < 86400 then return "in " .. ns.plural(math.floor(d / 3600 + 0.5), "hour") end
    return "in " .. ns.plural(math.floor(d / 86400 + 0.5), "day")
end
-- mine: the indexes this member could bring by profession, {index = true}.
function ns.campLines(c, now, compact, mine)
    if not c then return {"No War Camp is planned. The War Room plans one."} end
    local out = {("War Camp at %s, %s. Planned by %s. %d of %d pieces covered."):format(c.place ~= "" and c.place or "the rally point", ns.campWhen(c, now), c.by,
        ns.campCovered(c), #c.pieces)}
    for i, p in ipairs(c.pieces) do
        local names = ns.campBringers(c, i)
        if not compact or #names == 0 then
            out[#out+1] = ("%s: %s%s"):format(p, #names > 0 and table.concat(names, ", ") or "nobody yet", (#names == 0 and mine and mine[i]) and ". You could bring it" or "")
        end
    end
    return out
end
-- The pieces a member's professions match, by the profession's name in the piece.
function ns.campSuggest(pieces, skills)
    local out = {}
    for i, p in ipairs(pieces or {}) do
        for skill in pairs(skills or {}) do
            if #skill >= 4 and p:lower():find(skill:lower(), 1, true) then out[i] = true end
        end
    end
    return out
end
-- What this member re-sends when a guildmate comes online.
function ns.myCampRecords(db, me, now)
    local c, out = ns.campNow(db, now), {}
    if not c then return out end
    local mine = short(me)
    if c.by == mine and c.json then out[#out+1] = c.json end
    for i in ipairs(c.pieces) do
        if c.bring[i] and c.bring[i][mine] then out[#out+1] = ns.buildCamp("bring", me, {id = c.id, piece = i}, now) end
    end
    return out
end
