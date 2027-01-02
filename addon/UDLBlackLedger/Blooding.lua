-- The Black Ledger: the Blooding, escort duty and the War Chronicle (0.86.0).
-- The Blooding: a Knight leads 1 to 3 Recruits through three rites. The Knight signs each rite.
-- Escort duty: a member asks for an escort; the traveller confirms the arrival.
-- No Favor: Recruits earn Souls and the mark only.
local _, ns = ...

ns.RITES = {
    {key = "blood", name = "First Blood", how = "An honorable kill while grouped with the Knight"},
    {key = "watch", name = "The Watch", how = "20 minutes on a Claimed Ground together"},
    {key = "answer", name = "The Answer", how = "Avenge a guildmate or slay a Kill on Sight name"},
}
ns.RITE_BY = {}
for i, r in ipairs(ns.RITES) do r.index = i; ns.RITE_BY[r.key] = r end
ns.WATCH_MINUTES, ns.ESCORT_LEVELS = 20, 10

local function short(name) return ns.shortName(tostring(name or "")) end
local function trim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end

function ns.bloodings(db)
    db.bloodings = type(db.bloodings) == "table" and db.bloodings or {}
    return db.bloodings
end
function ns.buildBlooding(me, recruits, shepherd, now)
    assert(type(recruits) == "table", "Name 1 to 3 Recruits")
    local q, seen = {}, {}
    for _, r in ipairs(recruits) do
        local name = short(r)
        if name ~= "" and not seen[name:lower()] then seen[name:lower()] = true; q[#q+1] = ns.quote(name) end
    end
    assert(#q >= 1 and #q <= 3, "Name 1 to 3 Recruits")
    return '{"schema":"udl.blooding","version":1,"id":' .. ns.quote(("BL-%s-%d"):format(short(me):lower(), now)) .. ',"by":' .. ns.quote(me)
        .. ',"recruits":[' .. table.concat(q, ",") .. '],"shepherd":' .. ns.quote(short(shepherd or "")) .. ',"at":' .. math.floor(now) .. "}"
end
-- kind: claim (the Recruit's addon saw a rite done) or sign (the Knight signs it).
function ns.buildRite(me, id, recruit, rite, kind, now)
    return '{"schema":"udl.rite","version":1,"id":' .. ns.quote(id) .. ',"by":' .. ns.quote(me) .. ',"recruit":' .. ns.quote(short(recruit))
        .. ',"rite":' .. ns.quote(rite) .. ',"kind":' .. ns.quote(kind) .. ',"at":' .. math.floor(now) .. "}"
end
function ns.receiveBlooding(db, record, sender, roster, now)
    local member = ns.rosterEntry and ns.rosterEntry(roster, sender) or roster[sender]
    if not member or not ns.sameName(record.by, sender) then return nil, "a member speaks only for themselves" end
    local all = ns.bloodings(db)
    if record.schema == "udl.blooding" then
        if type(record.id) ~= "string" then return nil, "invalid record" end
        if member.rank ~= "Knight" and member.rank ~= "Inner Council" then return nil, "a Knight leads the Blooding" end
        if all[record.id] then return "blooding", record.id end
        if type(record.recruits) ~= "table" or #record.recruits < 1 or #record.recruits > 3 then return nil, "1 to 3 Recruits" end
        local at = tonumber(record.at) or now
        local catchup = now - at > 300 and now - at <= ns.BLOODING_DAYS * 86400
        local b = {id = record.id, knight = short(sender), shepherd = record.shepherd ~= "" and short(record.shepherd) or nil, at = at,
            recruits = {}, rites = {}, claims = {}}
        local seen, hasRecruit = {}, false
        for _, r in ipairs(record.recruits) do
            local name = short(r)
            if name ~= "" and not seen[name:lower()] then
                local m, resolved
                if ns.rosterEntry then
                    m, resolved = ns.rosterEntry(roster, name)
                else
                    m = roster[name]
                end
                local key = resolved or name
                seen[name:lower()] = true
                seen[key:lower()] = true
                if m and m.rank == "Recruit" then hasRecruit = true
                elseif not catchup then return nil, tostring(r) .. " is not a Recruit" end
                b.recruits[#b.recruits+1] = key; b.rites[key] = {}; b.claims[key] = {}
            end
        end
        if #b.recruits == 0 or (catchup and not hasRecruit) then return nil, "1 to 3 Recruits" end
        all[record.id] = b
        return "blooding", record.id
    end
    local b = all[record.id]
    if not b or not ns.RITE_BY[record.rite] then return nil, "no such rite" end
    local recruit = short(record.recruit)
    if not b.rites[recruit] and ns.rosterEntry then
        local _, resolved = ns.rosterEntry(roster, recruit)
        if resolved and b.rites[resolved] then recruit = resolved end
    end
    if not b.rites[recruit] then return nil, "not in this Blooding" end
    if record.kind == "claim" then
        if not ns.sameName(recruit, sender) then return nil, "a Recruit claims only their own rite" end
        b.claims[recruit][record.rite] = tonumber(record.at) or now
        return "rite-claim", record.id
    elseif record.kind == "sign" then
        if not ns.sameName(b.knight, sender) then return nil, "only the leading Knight signs" end
        local had = b.rites[recruit][record.rite] ~= nil   -- 0.228.0: a signature heard again is no news
        b.rites[recruit][record.rite] = tonumber(record.at) or now
        return "rite-sign", {id = record.id, recruit = recruit, rite = record.rite, done = not had and ns.blooded(b, recruit)}
    end
    return nil, "invalid rite"
end
function ns.blooded(b, recruit)
    for _, r in ipairs(ns.RITES) do if not (b.rites[recruit] and b.rites[recruit][r.key]) then return false end end
    return true
end
-- The Blooding this character is in, as a Recruit, Knight or Shepherd.
-- 0.228.0: a Blooding stays open for 30 days. The newest one counts, so an old one never blocks a new one.
ns.BLOODING_DAYS = 30
function ns.myBlooding(db, me, now)
    now = now or time()
    local best, bestRole
    for _, b in pairs(ns.bloodings(db)) do
        local open = (tonumber(b.at) or 0) + ns.BLOODING_DAYS * 86400 > now
        if open then
            open = false
            for _, r in ipairs(b.recruits) do if not ns.blooded(b, r) then open = true end end
        end
        local role
        if open then
            if ns.sameName(b.knight, me) or ns.sameName(b.shepherd or "", me) then role = "leader" end
            for _, r in ipairs(b.recruits) do if ns.sameName(r, me) then role = role or "recruit" end end
        end
        if role and (not best or (tonumber(b.at) or 0) > (tonumber(best.at) or 0)
            or ((tonumber(b.at) or 0) == (tonumber(best.at) or 0) and tostring(b.id) > tostring(best.id))) then
            best, bestRole = b, role
        end
    end
    return best, bestRole
end
-- What this character says again when someone comes online: the Blooding it leads and its signatures,
-- or its own claims. So a Knight who was offline or in a dungeon still hears a Recruit's step.
function ns.myBloodingRecords(db, me, now)
    local out = {}
    local b, role = ns.myBlooding(db, me, now)
    if not b then return out end
    if role == "leader" and ns.sameName(b.knight, me) then
        local ok, json = pcall(ns.buildBlooding, me, b.recruits, b.shepherd, b.at)
        if ok and json:find(ns.quote(b.id), 1, true) then out[#out+1] = json end
        for _, r in ipairs(b.recruits) do
            for rite, at in pairs(b.rites[r] or {}) do out[#out+1] = ns.buildRite(me, b.id, r, rite, "sign", tonumber(at) or now or time()) end
        end
    elseif role == "recruit" then
        local mine = ns.shortName(me)
        for rite, at in pairs(b.claims[mine] or {}) do
            if not (b.rites[mine] and b.rites[mine][rite]) then out[#out+1] = ns.buildRite(me, b.id, me, rite, "claim", tonumber(at) or now or time()) end
        end
    end
    return out
end
function ns.bloodingLines(b)
    local out = {("Led by %s%s"):format(b.knight, b.shepherd and (", helper Squire " .. b.shepherd) or "")}
    for _, r in ipairs(b.recruits) do
        local parts = {}
        for _, rite in ipairs(ns.RITES) do
            local s = b.rites[r][rite.key] and "signed" or b.claims[r][rite.key] and "to sign" or "to do"
            parts[#parts+1] = rite.name .. " " .. s
        end
        out[#out+1] = ("  %s: %s"):format(r, table.concat(parts, ", "))
    end
    return out
end

-- Escort duty ------------------------------------------------------------------------------------------------------
function ns.escorts(db)
    db.escorts = type(db.escorts) == "table" and db.escorts or {}
    db.escortPairs = type(db.escortPairs) == "table" and db.escortPairs or {}
    return db.escorts
end
function ns.buildEscort(me, from, to, level, now)
    from, to = trim(from), trim(to)
    assert(from ~= "" and to ~= "", "Type where you start and where you are going")
    assert(from:lower() ~= to:lower(), "An escort goes from one place to another")
    return '{"schema":"udl.escort","version":1,"id":' .. ns.quote(("ES-%s-%d"):format(short(me):lower(), now)) .. ',"by":' .. ns.quote(me)
        .. ',"from":' .. ns.quote(from:sub(1, 40)) .. ',"to":' .. ns.quote(to:sub(1, 40)) .. ',"level":' .. math.floor(tonumber(level) or 0)
        .. ',"at":' .. math.floor(now) .. "}"
end
function ns.buildEscortMove(me, id, kind, escorts, deaths)
    local q = {}
    for _, e in ipairs(escorts or {}) do q[#q+1] = ns.quote(short(e)) end
    return '{"schema":"udl.escort-move","version":1,"id":' .. ns.quote(id) .. ',"by":' .. ns.quote(me) .. ',"kind":' .. ns.quote(kind)
        .. ',"escorts":[' .. table.concat(q, ",") .. '],"deaths":' .. math.floor(tonumber(deaths) or 0) .. "}"
end
-- Who may escort: 10 or more levels higher, or anyone when the route crosses a contested zone.
function ns.mayEscort(e, level)
    if ns.isGround and (ns.isGround(e.from) or ns.isGround(e.to)) then return true end
    return (tonumber(level) or 0) >= (tonumber(e.level) or 0) + ns.ESCORT_LEVELS
end
ns.ESCORTS_MOST = 40
-- 0.268.0 (owner, Decide 293): an escort is a journey. It counts when the two places differ and the escort took it at
-- least this long before the traveller arrived, by this addon's own clock from the moment it heard the Take.
ns.ESCORT_MIN_SECONDS = 180
function ns.escortJourney(e) return trim(e.from):lower() ~= trim(e.to):lower() end
local function escortRosterMember(roster, name, me)
    if type(roster) ~= "table" or type(name) ~= "string" then return nil, nil, false end
    if me and name == me and type(roster[me]) == "table" then return roster[me], me, false end
    if ns.rosterEntry then return ns.rosterEntry(roster, name) end
    local m = roster[name]
    return m, m and name or nil, false
end

local function isEscortMe(roster, name, me)
    if type(name) ~= "string" or type(me) ~= "string" then return false end
    if type(roster) == "table" and ns.rosterEntry then
        local m, k, ambig = ns.rosterEntry(roster, name)
        if ambig then return false end
        if k then
            if ns.sameName(k, me) then return true end
            if type(roster[me]) == "table" and m == roster[me] then return true end
            local _, mk, mAmb = ns.rosterEntry(roster, me)
            if not mAmb and mk and ns.sameName(k, mk) then return true end
            return false
        end
    end
    return ns.sameName(name, me)
end

local function sameEscortMember(roster, a, b, me)
    if type(a) ~= "string" or type(b) ~= "string" then return false end
    if ns.sameName(a, b) then return true end
    if type(roster) == "table" and ns.rosterEntry then
        if me and b == me and isEscortMe(roster, a, me) then return true end
        local _, ka, ambA = ns.rosterEntry(roster, a)
        local _, kb, ambB = ns.rosterEntry(roster, b)
        if ambA or ambB then return false end
        if ka and kb then return ns.sameName(ka, kb) end
    end
    return false
end

local function escortLookup(tbl, name, roster, me)
    if type(tbl) ~= "table" or type(name) ~= "string" then return nil, nil end
    local s = short(name)
    if type(roster) == "table" and ns.rosterEntry then
        local m, k, ambig = ns.rosterEntry(roster, name)
        if ambig then return nil, nil end
        if tbl[s] ~= nil then return s, tbl[s] end
        if m and k then
            local ks = short(k)
            if tbl[ks] ~= nil then return ks, tbl[ks] end
            if type(m.display) == "string" and m.display ~= "" then
                local ds = short(m.display)
                if tbl[ds] ~= nil then return ds, tbl[ds] end
            end
            if me and (ns.sameName(k, me) or (type(roster[me]) == "table" and m == roster[me])) and tbl[short(me)] ~= nil then
                return short(me), tbl[short(me)]
            end
        end
        return nil, nil
    end
    if tbl[s] ~= nil then return s, tbl[s] end
    if me and ns.sameName(name, me) and tbl[short(me)] ~= nil then return short(me), tbl[short(me)] end
    return nil, nil
end

local function escortCanon(roster, name)
    if type(roster) == "table" and ns.rosterEntry then
        local m, k, ambig = ns.rosterEntry(roster, name)
        if not ambig and m and k then
            return (type(m.display) == "string" and m.display ~= "") and short(m.display) or short(k)
        end
    end
    return short(name)
end

-- How long the escort has been with the traveller. One taken before 0.267.0 counts from the ask.
function ns.escortWith(e, name, now, roster, me)
    local _, t = escortLookup(e and e.taken, name, roster, me)
    return now - (tonumber(t) or tonumber(e and e.at) or now)
end
function ns.escortCounts(e, name, now, roster, me)
    local _, has = escortLookup(e and e.escorts, name, roster, me)
    return has == true and ns.escortJourney(e) and ns.escortWith(e, name, now, roster, me) >= ns.ESCORT_MIN_SECONDS
end
local function escortZone()
    local zone = GetRealZoneText and GetRealZoneText() or GetZoneText and GetZoneText()
    if zone and zone ~= "" then return zone end
end
function ns.escortNoteZone(db, name)
    local zone, who = escortZone(), short(name)
    if not (db and zone and who ~= "") then return end
    for _, e in pairs(ns.escorts(db)) do
        if e.state == "Under way" and e.escorts and e.escorts[who] == true then
            e.zones = e.zones or {}
            if not e.zones[who] then
                e.zones[who] = zone
            elseif e.zones[who] ~= zone then
                e.moved = e.moved or {}
                e.moved[who] = true
            end
        end
    end
end
function ns.escortMoved(e, name, roster, me)
    local _, moved = escortLookup(e and e.moved, name, roster, me)
    if moved then return true end
    local _, start = escortLookup(e and e.zones, name, roster, me)
    local zone = escortZone()
    return start and zone and start ~= zone
end
function ns.receiveEscort(db, record, sender, roster, me, now, groupedWith)
    local member, _, ambig = escortRosterMember(roster, sender, me)
    if ambig or not member or not sameEscortMember(roster, record.by, sender, me) then return nil, "a member speaks only for themselves" end
    local all = ns.escorts(db)
    if record.schema == "udl.escort" then
        if type(record.id) ~= "string" then return nil, "invalid record" end
        local practice = ns.panel and ns.panel.practiceSends and ns.panel.practiceSends()
        local lvl = (not practice and tonumber(member.level) and tonumber(member.level) > 0) and tonumber(member.level) or (tonumber(record.level) or 0)
        all[record.id] = all[record.id] or {id = record.id, by = short(sender), from = tostring(record.from):sub(1, 60), to = tostring(record.to):sub(1, 60),
            level = lvl, at = tonumber(record.at) or now, escorts = {}, state = "Open"}
        for k, e in pairs(all) do if (e.at or 0) < now - 86400 then all[k] = nil end end
        -- 0.253.0: one traveller asks only so often.
        local rows = {}
        for k, e in pairs(all) do if ns.sameName(e.by, sender) then rows[#rows+1] = {at = e.at or 0, key = k, drop = function() all[k] = nil end} end end
        ns.newestStay(rows, ns.ESCORTS_MOST)
        return "escort", record.id
    end
    local e = all[record.id]
    if not e then return nil, "no such escort" end
    if record.kind == "take" then
        if e.state == "Arrived" or e.state == "Cancelled" then return nil, "that escort is over" end   -- 0.253.0: heard late, it opened it again
        if not ns.mayEscort(e, member.level) then return nil, "escorts are 10 levels higher, unless the route crosses a contested zone" end
        e.taken = type(e.taken) == "table" and e.taken or {}
        if not e.escorts[short(sender)] then
            e.taken[short(sender)] = now
            e.zones = e.zones or {}
            e.zones[short(sender)] = escortZone()
        end
        e.escorts[short(sender)] = true
        e.state = "Under way"
        return "escort-move", record.id
    elseif record.kind == "arrived" or record.kind == "cancel" then
        if not sameEscortMember(roster, e.by, sender, me) then return nil, "only the traveller confirms" end
        if e.state == "Arrived" or e.state == "Cancelled" then return nil, "that escort is over" end
        e.state = record.kind == "arrived" and "Arrived" or "Cancelled"
        e.deaths = tonumber(record.deaths) or 0
        -- Each escort and traveller pair counts once a day.
        local credited = {}
        if record.kind == "arrived" then
            local day = date("%Y-%m-%d", now)
            local cutoff = date("%Y-%m-%d", now - 2 * 86400)
            for k in pairs(db.escortPairs) do
                local d = type(k) == "string" and k:match("|(%d%d%d%d%-%d%d%-%d%d)$")
                if d and d < cutoff then db.escortPairs[k] = nil end
            end
            for _, name in ipairs(type(record.escorts) == "table" and record.escorts or {}) do
                local isMe = isEscortMe(roster, name, me)
                local keyName = escortCanon(roster, name)
                local key = keyName:lower() .. "|" .. e.by:lower() .. "|" .. day
                if ns.escortCounts(e, name, now, roster, me) and not db.escortPairs[key] then
                    if isMe and groupedWith and not groupedWith(e.by) then
                        e.outOfGroup = true
                    elseif isMe and not ns.escortMoved(e, name, roster, me) then
                        e.noTravel = true
                    else
                        db.escortPairs[key] = true
                        credited[#credited+1] = isMe and short(me) or short(name)
                    end
                end
            end
        end
        e.credited = credited
        return "escort-done", record.id
    end
    return nil, "invalid move"
end
function ns.openEscorts(db, now)
    local out = {}
    for _, e in pairs(ns.escorts(db)) do if (e.state == "Open" or e.state == "Under way") and e.at > now - 3 * 3600 then out[#out+1] = e end end
    table.sort(out, function(a, b) return a.at < b.at end)
    return out
end

-- The War Chronicle ------------------------------------------------------------------------------------------------
-- The week's fighting as a story the guild can share. Two voices: Proclamation (in character) or Plain.
function ns.chronicleFacts(db, week, now, optedOut)
    local function named(n) return optedOut and optedOut[short(n):lower()] and "a member" or n end
    local f = {week = week}
    f.wars = {}
    for _, w in ipairs(ns.activeWars and ns.activeWars(db) or {}) do f.wars[#f.wars+1] = ("<%s>: us %d, them %d"):format(w.guild, w.us.total, w.them.total) end
    for _, h in ipairs(db.warHistory or {}) do
        if (h.endedAt or 0) >= week then f.wars[#f.wars+1] = ("<%s> ended in %s, us %d, them %d"):format(h.guild, h.outcome, h.us, h.them) end
    end
    local g = ns.grounds and ns.grounds(db) or {weeks = {}, held = {}}
    f.held = g.held[tostring(week - ns.WEEK)] or {}
    f.grounds = {}
    for _, st in ipairs(ns.groundsNow and (ns.groundsNow(db, now)) or {}) do f.grounds[#f.grounds+1] = st.zone .. " " .. st.status:lower() end
    local info = ns.seasonInfo and ns.seasonInfo(db, ns.season(now).n)
    f.blSlain = 0
    for _ in pairs(info and info.blSlain or {}) do f.blSlain = f.blSlain + 1 end
    f.wanted = {}
    for i, e in ipairs(ns.mostWanted and ns.mostWanted(db, now, false, 5) or {}) do if i <= 5 then f.wanted[#f.wanted+1] = e.name end end
    f.blooded = {}
    local seenBlooded = {}
    for _, b in pairs(ns.bloodings(db)) do
        for _, r in ipairs(b.recruits) do
            local last = 0
            for _, t in pairs(b.rites[r]) do last = math.max(last, t) end
            if ns.blooded(b, r) and last >= week and not seenBlooded[r:lower()] then
                seenBlooded[r:lower()] = true
                f.blooded[#f.blooded+1] = named(r)
            end
        end
    end
    f.champions = {}
    for _, t in pairs(ns.tourneys and ns.tourneys(db) or {}) do if t.state == "Done" and t.champion and (t.at or 0) >= week - ns.WEEK then f.champions[#f.champions+1] = t.name .. ": " .. named(t.champion) end end
    -- Guild moments from the Souls feed.
    f.moments = {}
    for _, m in ipairs(ns.soulGuild and ns.soulGuild(db).feed or {}) do
        if (m.at or 0) >= week and (m.kind == "rush" or m.kind == "cheated" or m.kind == "soul") and #f.moments < 5 then
            local copy = {}
            for k, v in pairs(m) do copy[k] = v end
            copy.by = named(m.by or "?")
            f.moments[#f.moments+1] = ns.soulLine(copy)
        end
    end
    f.season = info and info.name
    return f
end
function ns.chronicleText(f, voice, headline)
    local lines = {}
    local proc = voice ~= "plain"
    local head = trim(headline) ~= "" and trim(headline) or (proc and "Hear the deeds of the Undead Lords" or "UDL war report")
    lines[#lines+1] = head
    lines[#lines+1] = (proc and "The week of %s, %s." or "Week of %s. %s."):format(ns.displayDate(f.week), proc and (f.season and "in " .. f.season or "in the War Season") or f.season or "War Season")
    if #f.wars > 0 then lines[#lines+1] = (proc and "Our wars: " or "Wars: ") .. table.concat(f.wars, ". ") .. "." end
    if #f.held > 0 then lines[#lines+1] = (proc and "Myrkul's banner flies over " or "Grounds held last week: ") .. table.concat(f.held, ", ") .. "." end
    if #f.grounds > 0 then lines[#lines+1] = "This week's grounds: " .. table.concat(f.grounds, ", ") .. "." end
    if f.blSlain > 0 then lines[#lines+1] = (proc and "%d of the Black List have fallen this season." or "Black List names slain this season: %d."):format(f.blSlain) end
    if #f.wanted > 0 then lines[#lines+1] = (proc and "Most Wanted, whose debts are owed: " or "Most Wanted top 5: ") .. table.concat(f.wanted, ", ") .. "." end
    if #f.blooded > 0 then lines[#lines+1] = (proc and "Newly Blooded: " or "Blooded this week: ") .. table.concat(f.blooded, ", ") .. "." end
    if #f.champions > 0 then lines[#lines+1] = "Tournament champions: " .. table.concat(f.champions, ", ") .. "." end
    for _, m in ipairs(f.moments) do lines[#lines+1] = m .. "." end
    if proc then lines[#lines+1] = "Myrkul keeps the count." end
    return table.concat(lines, "\n")
end
function ns.recruitLine(f)
    local bits = {}
    if #f.held > 0 then bits[#bits+1] = "held " .. table.concat(f.held, " and ") end
    if f.blSlain > 0 then bits[#bits+1] = "slew " .. f.blSlain .. " of the Black List" end
    if #bits == 0 then bits[1] = "fought for Myrkul" end
    return ("This week UDL %s. Join the Undead Lords."):format(table.concat(bits, " and "))
end
-- The message board takes 2,000 letters a post: split on line breaks.
function ns.splitPosts(text, limit)
    limit = limit or 1990
    local out, cur = {}, ""
    for line in (text .. "\n"):gmatch("([^\n]*)\n") do
        if #cur + #line + 1 > limit and cur ~= "" then out[#out+1] = cur; cur = "" end
        cur = cur == "" and line or (cur .. "\n" .. line)
    end
    if cur ~= "" then out[#out+1] = cur end
    return out
end
-- Inner Council sends the week's Chronicle so every member reads the same headline and voice.
function ns.buildWarChronicle(me, week, voice, headline, now)
    return '{"schema":"udl.war-chronicle","version":1,"by":' .. ns.quote(me) .. ',"week":' .. math.floor(week) .. ',"voice":' .. ns.quote(voice == "plain" and "plain" or "proclamation")
        .. ',"headline":' .. ns.quote(trim(headline):sub(1, 80)) .. (now and ',"at":' .. math.floor(now) or "") .. "}"
end
function ns.receiveWarChronicle(db, record, sender, roster, now)
    local m = ns.rosterEntry and ns.rosterEntry(roster, sender) or roster[sender]
    if not m or m.rank ~= "Inner Council" or not ns.sameName(record.by, sender) then return nil, "Inner Council sends the Chronicle" end
    local week = tonumber(record.week)
    if not week or week ~= week or week <= 0 then return nil, "invalid week" end
    now = now or (GetServerTime and GetServerTime() or time())
    local at = tonumber(record.at)
    if at and at > now + 600 then return nil, "from the future" end
    db.warChronicle = type(db.warChronicle) == "table" and db.warChronicle or {}
    local wk = tostring(math.floor(week))
    local old = db.warChronicle[wk]
    local oldAt = old and tonumber(old.at) or 0
    if not at then
        if oldAt > 0 then return nil, "older" end
    elseif at < oldAt then
        return nil, "older"
    end
    db.warChronicle[wk] = {voice = record.voice == "plain" and "plain" or "proclamation",
        headline = tostring(record.headline or ""), by = short(sender), at = at or oldAt}
    local keys = {}
    for k in pairs(db.warChronicle) do keys[#keys+1] = k end
    if #keys > 12 then
        table.sort(keys, function(a, b)
            local na, nb = tonumber(a) or 0, tonumber(b) or 0
            if na ~= nb then return na > nb end
            return a > b
        end)
        for i = 13, #keys do db.warChronicle[keys[i]] = nil end
    end
    return "war-chronicle", record.week
end
function ns.buildOptOut(me, out, at)
    return '{"schema":"udl.chronicle-optout","version":1,"by":' .. ns.quote(me) .. ',"out":' .. (out and "true" or "false") .. (at and (',"at":' .. math.floor(at)) or "") .. "}"
end
function ns.receiveOptOut(db, record, sender, roster, now)
    local m = ns.rosterEntry and ns.rosterEntry(roster, sender) or roster[sender]
    if not m or not ns.sameName(record.by, sender) then return nil, "a member speaks only for themselves" end
    now = now or (GetServerTime and GetServerTime() or time())
    local at = tonumber(record.at)
    if at and at > now + 600 then return nil, "from the future" end
    db.chronicleOptOut = type(db.chronicleOptOut) == "table" and db.chronicleOptOut or {}
    db.chronicleOptOutAt = type(db.chronicleOptOutAt) == "table" and db.chronicleOptOutAt or {}
    local k = short(sender):lower()
    local prev = tonumber(db.chronicleOptOutAt[k]) or 0
    if not at then
        if prev > 0 then return nil, "older" end
    else
        if at < prev then return nil, "older" end
        if at == prev and db.chronicleOptOut[k] == true and record.out ~= true then return nil, "older" end
        db.chronicleOptOutAt[k] = at
    end
    db.chronicleOptOut[k] = record.out == true or nil
    return "optout", short(sender)
end

-- A short note from one member to others: drill notes and warband calls.
function ns.buildFightNote(me, text)
    return '{"schema":"udl.fight-note","version":1,"by":' .. ns.quote(me) .. ',"text":' .. ns.quote(tostring(text or ""):sub(1, 240)) .. "}"
end
function ns.receiveFightNote(record, sender, roster)
    if not roster[sender] or not ns.sameName(record.by, sender) then return nil, "a member speaks only for themselves" end
    -- 0.267.0 (Decide 270): the note names who said it, so no line reads as the addon's own voice.
    local text, who = tostring(record.text or ""):sub(1, 240), ns.shortName(sender)
    return "fight-note", text:sub(1, #who) == who and not text:sub(#who + 1, #who + 1):match("[%w]") and text or (who .. ": " .. text):sub(1, 240)
end
