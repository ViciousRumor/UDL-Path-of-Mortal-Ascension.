local _, ns = ...

-- The Bone Scribe (0.92.0): the guild's story, one written line for each notable moment, and epithets that
-- come from how members play. It sends no record of its own: every addon writes the same line from the same
-- event, because the words are chosen from the event itself. No Souls, no Favor.

local short = function(n) return ns.shortName(tostring(n or "")) end

ns.SAGA_KEEP = 600          -- lines kept
ns.SAGA_PINS = 5            -- lines a member may pin
ns.SAGA_WEEKS = 6           -- weeks of deeds kept
ns.EPITHET_WEEKS = 4        -- weeks an epithet looks back
ns.EPITHET_MIN = 3          -- deeds before anyone holds an epithet
ns.SAGA_TIER = 3            -- the lowest Hierarchy tier whose death is a saga line (Captain)

-- Weeks turn on Monday at midnight, game server time (the same week as ns.weekKey).
function ns.mondayWeek(t) return math.floor((math.floor(t / 86400) + 3) / 7) end
function ns.mondayStart(week) return (week * 7 - 3) * 86400 end

function ns.saga(db)
    db.saga = type(db.saga) == "table" and db.saga or {}
    local s = db.saga
    s.lines = type(s.lines) == "table" and s.lines or {}       -- newest first: {id, at, text, who = {}, zone, enemy}
    s.seen = type(s.seen) == "table" and s.seen or {}
    s.pins = type(s.pins) == "table" and s.pins or {}
    s.deeds = type(s.deeds) == "table" and s.deeds or {}       -- [week][member] = {kills, pack, breaker, wraith, rites, saves, saveSecs, catches, clears}
    s.chain = type(s.chain) == "table" and s.chain or {}       -- [member] = {cur, best}: Rites in a row with The Unbroken Chain kept
    s.epithets = type(s.epithets) == "table" and s.epithets or {}
    return s
end
function ns.deedsOf(db, member, week)
    local s = ns.saga(db)
    s.deeds[week] = s.deeds[week] or {}
    local name = short(member)
    s.deeds[week][name] = s.deeds[week][name] or {}
    return s.deeds[week][name]
end
local function add(db, member, week, key, n)
    local d = ns.deedsOf(db, member, week)
    d[key] = (d[key] or 0) + (n or 1)
end
-- A member's deeds over the weeks ending at `week`.
function ns.deedSum(db, member, week, weeks)
    local s, out = ns.saga(db), {}
    for w = week - (weeks or 1) + 1, week do
        for k, v in pairs((s.deeds[w] or {})[short(member)] or {}) do out[k] = (out[k] or 0) + v end
    end
    return out
end

-- The same event picks the same words on every addon.
local function pick(list, id)
    local h = 0
    for i = 1, #id do h = (h * 31 + id:byte(i)) % 100003 end
    return list[h % #list + 1]
end
local function ordinal(n)
    local t = n % 100
    if t >= 11 and t <= 13 then return n .. "th" end
    return n .. (({"st", "nd", "rd"})[n % 10] or "th")
end
local OPEN = {"On the eve of the %s,", "On the %s,", "When the %s came,", "Before the %s was done,"}
local function opening(id, at)
    local t = tonumber(at) or 0
    if t < 0 then t = 0 end
    return pick(OPEN, id):format(ordinal(tonumber(date("!%d", t)) or 1))
end
local function place(zone) return (zone and zone ~= "") and (" in " .. zone) or "" end

local LINES = {
    pack = {
        "%s %s stood alone against %d%s and sent %s to the grave.",
        "%s %s was outnumbered %d to one%s. %s died anyway.",
        "%s %d came for %s%s. %s did not leave.",
    },
    tier = {
        "%s %s found the %s %s%s and ended them.",
        "%s the %s %s fell to %s%s. The ladder is one name shorter.",
        "%s %s brought Myrkul the soul of the %s %s%s.",
    },
    fell = {
        "%s the %s %s cut down %s%s. The debt is written.",
        "%s %s fell to the %s %s%s. Myrkul does not forget.",
    },
    claim = {"%s %s took up the Crown of Bones.", "%s the Crown of Bones found a new brow: %s."},
    stolen = {"%s %s lost the Crown of Bones to the thief %s.", "%s the Crown of Bones was stolen from %s by %s."},
    reclaim = {"%s %s slew the Crown-thief %s and wears the Crown again.", "%s the thief %s died at the hand of %s. The Crown is home."},
    save = {"%s the Warden %s answered %s's call in %d seconds, and %s died for it.", "%s %s called, and the Warden %s came in %d seconds. %s is dead."},
    catch = {"%s the Lure of %s closed on %s. %s struck the blow.", "%s %s took the bait that was %s. %s sprang the trap."},
    pact = {"%s %s and %s reached %d kills side by side.", "%s the pact of %s and %s stands at %d kills unbroken."},
    rite = {
        "%s the Rite at %s fell to %d who kept %s. Myrkul was pleased.",
        "%s %d walked into %s under %s and walked out again.",
    },
    riteclean = {"%s the Rite at %s fell to %d who kept every card and lost no one. Myrkul was pleased."},
    epithet = {"%s the saga gave %s a name: %s.", "%s %s earned a name no one can choose: %s."},
    epithetlost = {"%s %s is called %s now. %s bore the name before."},
    oracle = {"%s the Oracle of Bones was asked: %s The answer was %s.", "%s the bones were asked: %s They answered %s."},
    draft = {"%s %s won Myrkul's Draft with %d points.", "%s the week's Draft went to %s, with %d points."},
}

-- Keep a line once. who: the members it is about.
function ns.sagaAdd(db, id, at, text, who, zone, enemy)
    local s = ns.saga(db)
    if s.seen[id] then return nil end
    s.seen[id] = at
    local names = {}
    for _, n in ipairs(who or {}) do if n and n ~= "" then names[#names+1] = short(n) end end
    local line = {id = id, at = at, text = text, who = names, zone = zone, enemy = enemy}
    -- Newest first, by the time of the event.
    local i = 1
    while s.lines[i] and s.lines[i].at > at do i = i + 1 end
    table.insert(s.lines, i, line)
    while #s.lines > ns.SAGA_KEEP do
        local old = table.remove(s.lines)
        s.seen[old.id] = nil
    end
    return line
end

-- Something happened. kind: war (a war event record), crown, bond, rite, run. Counts the deed and writes the
-- line when the moment is notable. Returns the line, or nil.
function ns.scribeNote(db, kind, x, sender, now)
    local week = ns.mondayWeek(now)
    local by = short(sender)
    if kind == "war" then
        if tonumber(x.bg) == 1 then return nil end
        local enemy, at = short(x.enemy), tonumber(x.at) or now
        local id = ("%s|%s|%s|%d"):format(x.kind, by, enemy, at)
        local pack = tonumber(x.pack) or 0
        local tier = ns.huntedTier and ns.huntedTier(db, enemy) or 0
        if x.kind == "seen" then
            if tonumber(x.wraith) == 1 then add(db, by, week, "wraith") end
            return nil
        elseif x.kind == "kill" then
            add(db, by, week, "kills")
            if pack >= 2 then add(db, by, week, "pack") end
            if pack >= 3 then add(db, by, week, "breaker") end
            local open = opening(id, at)
            if pack >= 2 then
                local t = pick(LINES.pack, id)
                local text = t:find("^%%s %%d") and t:format(open, pack + 1, by, place(x.zone), enemy) or t:format(open, by, pack + 1, place(x.zone), enemy)
                return ns.sagaAdd(db, id, at, text, {by}, x.zone, enemy)
            elseif tier >= ns.SAGA_TIER then
                local t = pick(LINES.tier, id)
                local text = t:find("^%%s the") and t:format(open, ns.tierName(tier), enemy, by, place(x.zone)) or t:format(open, by, ns.tierName(tier), enemy, place(x.zone))
                return ns.sagaAdd(db, id, at, text, {by}, x.zone, enemy)
            end
        elseif x.kind == "death" and tier >= ns.SAGA_TIER + 1 then
            local t = pick(LINES.fell, id)
            local text = t:find("^%%s the") and t:format(opening(id, at), ns.tierName(tier), enemy, by, place(x.zone)) or t:format(opening(id, at), by, ns.tierName(tier), enemy, place(x.zone))
            return ns.sagaAdd(db, id, at, text, {by}, x.zone, enemy)
        end
        return nil
    elseif kind == "crown" then
        local id = ("crown|%s|%s|%s|%d"):format(x.kind, tostring(x.name or x.by or ""), tostring(x.thief or x.enemy or ""), math.floor(now / 60))
        local open = opening(id, now)
        if x.kind == "claim" then
            local t = pick(LINES.claim, id)
            return ns.sagaAdd(db, id, now, t:format(open, short(x.name)), {x.name})
        elseif x.kind == "stolen" then
            return ns.sagaAdd(db, id, now, pick(LINES.stolen, id):format(open, short(x.name), short(x.thief)), {x.name}, nil, short(x.thief))
        elseif x.kind == "reclaim" then
            local t = pick(LINES.reclaim, id)
            local text = t:find("^%%s the thief") and t:format(open, short(x.thief), short(x.name)) or t:format(open, short(x.name), short(x.thief))
            return ns.sagaAdd(db, id, now, text, {x.name}, nil, short(x.thief))
        end
        return nil
    elseif kind == "bond" then
        local id = ("bond|%s|%s|%s|%d"):format(x.kind, tostring(x.warden or x.by or ""), tostring(x.enemy or ""), math.floor(now / 60))
        local open = opening(id, now)
        if x.kind == "save" then
            add(db, x.warden, week, "saves")
            add(db, x.warden, week, "saveSecs", tonumber(x.secs) or 0)
            local t = pick(LINES.save, id)
            local text = t:find("^%%s the Warden") and t:format(open, short(x.warden), short(x.caller), tonumber(x.secs) or 0, short(x.enemy))
                or t:format(open, short(x.caller), short(x.warden), tonumber(x.secs) or 0, short(x.enemy))
            return ns.sagaAdd(db, id, now, text, {x.warden, x.caller}, nil, short(x.enemy))
        elseif x.kind == "catch" then
            if not ns.sameName(x.by, x.bait or "") then add(db, x.by, week, "catches") end
            local t = pick(LINES.catch, id)
            local text = t:find("^%%s the Lure") and t:format(open, short(x.bait), short(x.enemy), short(x.by)) or t:format(open, short(x.enemy), short(x.bait), short(x.by))
            return ns.sagaAdd(db, id, now, text, {x.by, x.bait}, nil, short(x.enemy))
        elseif x.kind == "pactkill" and (tonumber(x.streak) or 0) > 0 and x.streak % 10 == 0 then
            local id2 = ("pact|%s|%s|%d"):format(short(x.by), short(x.partner), x.streak)
            return ns.sagaAdd(db, id2, now, pick(LINES.pact, id2):format(opening(id2, now), short(x.by), short(x.partner), x.streak), {x.by, x.partner})
        end
        return nil
    elseif kind == "rite" then
        local id = "rite|" .. tostring(x.id)
        local s = ns.saga(db)
        local party, chain = {}, false
        for _, k in ipairs(x.kept or {}) do if k == "chain" then chain = true end end
        for _, n in ipairs(x.with or {}) do
            party[#party+1] = n
            add(db, n, week, "rites")
            local c = s.chain[short(n)] or {cur = 0, best = 0}
            c.cur = chain and c.cur + 1 or 0
            c.best = math.max(c.best, c.cur)
            s.chain[short(n)] = c
        end
        if #(x.kept or {}) < 3 or not x.cleared then return nil end
        local at, place = tonumber(x.at) or now, tostring(x.place or "the dungeon")
        if type(x.cards) == "table" and #x.kept == #x.cards and (x.deaths or 0) == 0 then
            return ns.sagaAdd(db, id, at, LINES.riteclean[1]:format(opening(id, at), place, #party), party, place)
        end
        local names = {}
        for _, k in ipairs(x.kept) do names[#names+1] = ns.riteCard(k) and ns.riteCard(k).name or k end
        local t = pick(LINES.rite, id)
        local text = t:find("^%%s the Rite") and t:format(opening(id, at), place, #party, table.concat(names, ", ")) or t:format(opening(id, at), #party, place, table.concat(names, ", "))
        return ns.sagaAdd(db, id, at, text, party, place)
    elseif kind == "run" then
        if type(x) ~= "table" then return nil end
        if type(x.bosses) == "table" then
            if #x.bosses == 0 then return nil end
            if type(x.place) == "string" and ns.DUNGEON_BOSSES and ns.dungeonName and ns.isFinalBoss then
                local dn = ns.dungeonName(x.place, x.bosses)
                if dn and ns.DUNGEON_BOSSES[dn] then
                    local cleared = false
                    for _, b in ipairs(x.bosses) do
                        if ns.isFinalBoss(x.place, b) then cleared = true; break end
                    end
                    if not cleared then return nil end
                end
            end
        end
        local seen = {}
        local function credit(n)
            local name = short(n)
            local key = ns.recordNameKey and ns.recordNameKey(name) or name:lower()
            if key ~= "" and not seen[key] then seen[key] = true; add(db, name, week, "clears") end
        end
        credit(type(x.by) == "string" and x.by ~= "" and x.by or by)
        for _, n in ipairs(x.with or {}) do credit(n) end
        return nil
    end
end
-- The same, telling the screen when a line was written (ns.scribeHook is set by the screen).
function ns.scribeLine(db, kind, x, sender, now)
    local line = ns.scribeNote(db, kind, x, sender, now)
    if line and ns.scribeHook then pcall(ns.scribeHook, line) end
    return line
end
-- Lines the Bone Games ask for (Games.lua).
function ns.sagaOracle(db, id, question, answer, now)
    local key = "oracle|" .. id
    return ns.sagaAdd(db, key, now, pick(LINES.oracle, key):format(opening(key, now), question, answer == "yes" and "Yes" or "No"), {})
end
function ns.sagaDraft(db, week, champion, points, now)
    local key = "draft|" .. week
    return ns.sagaAdd(db, key, now, pick(LINES.draft, key):format(opening(key, now), short(champion), points), {champion})
end
function ns.sagaTrim(db, now)
    local s = ns.saga(db)
    local oldest = ns.mondayWeek(now) - ns.SAGA_WEEKS
    for w in pairs(s.deeds) do if w <= oldest then s.deeds[w] = nil end end
end

-- Epithets --------------------------------------------------------------------------------------------------

ns.EPITHETS = {
    {key = "undaunted", name = "the Undaunted", how = "Most kills while outnumbered", stat = "pack"},
    {key = "patient", name = "the Patient", how = "Most Lure catches as a Snare", stat = "catches"},
    {key = "lantern", name = "the Lantern", how = "Fastest Warden saves", stat = "saveSecs", per = "saves", least = true},
    {key = "breaker", name = "Breaker of Packs", how = "Most kills on enemies in groups of 3 or more", stat = "breaker"},
    {key = "restless", name = "the Restless", how = "Most Wraith sightings", stat = "wraith"},
    {key = "unbowed", name = "the Unbowed", how = "Longest run of Rites with The Unbroken Chain kept", chain = true},
}
ns.EPITHET_BY = {}
for _, e in ipairs(ns.EPITHETS) do ns.EPITHET_BY[e.key] = e end

-- Who holds each epithet now: [key] = {name, value}.
function ns.epithetHolders(db, now)
    local s, week = ns.saga(db), ns.mondayWeek(now)
    local out = {}
    for _, e in ipairs(ns.EPITHETS) do
        local best
        local function try(name, value, count)
            if count < ns.EPITHET_MIN then return end
            local better = not best or (e.least and value < best.value) or (not e.least and value > best.value) or (value == best.value and name < best.name)
            if better then best = {name = name, value = value} end
        end
        if e.chain then
            for name, c in pairs(s.chain) do try(name, c.best, c.best) end
        else
            local names = {}
            for w = week - ns.EPITHET_WEEKS + 1, week do for name in pairs(s.deeds[w] or {}) do names[name] = true end end
            for name in pairs(names) do
                local d = ns.deedSum(db, name, week, ns.EPITHET_WEEKS)
                if e.per then
                    local n = d[e.per] or 0
                    if n > 0 then try(name, (d[e.stat] or 0) / n, n) end
                else
                    try(name, d[e.stat] or 0, d[e.stat] or 0)
                end
            end
        end
        out[e.key] = best
    end
    return out
end
-- Epithets that changed hands since the last look. Each is written into the saga.
function ns.epithetChanges(db, now)
    local s, out = ns.saga(db), {}
    local holders = ns.epithetHolders(db, now)
    for _, e in ipairs(ns.EPITHETS) do
        local h = holders[e.key]
        local was = s.epithets[e.key]
        if h and h.name ~= was then
            s.epithets[e.key] = h.name
            local id = ("epithet|%s|%s|%d"):format(e.key, h.name, ns.mondayWeek(now))
            local text = was and LINES.epithetlost[1]:format(opening(id, now), h.name, e.name, was) or pick(LINES.epithet, id):format(opening(id, now), h.name, e.name)
            ns.sagaAdd(db, id, now, text, {h.name})
            out[#out+1] = {key = e.key, epithet = e.name, name = h.name, was = was}
        elseif not h and was then
            s.epithets[e.key] = nil
        end
    end
    return out
end
function ns.epithetsOf(db, name)
    local out = {}
    for _, e in ipairs(ns.EPITHETS) do
        if ns.saga(db).epithets[e.key] and ns.sameName(ns.saga(db).epithets[e.key], short(name)) then out[#out+1] = e.name end
    end
    return out
end
-- "Vigil the Undaunted": a member's name with their first epithet.
function ns.nameWith(db, name)
    local e = ns.epithetsOf(db, name)[1]
    return e and (short(name) .. " " .. e) or short(name)
end

-- Chapters --------------------------------------------------------------------------------------------------

function ns.sagaDay(t) return math.floor(t / 86400) end
-- The nights that have lines, newest first.
function ns.sagaNights(db)
    local out, seen = {}, {}
    for _, l in ipairs(ns.saga(db).lines) do
        local d = ns.sagaDay(l.at)
        if not seen[d] then seen[d] = true; out[#out+1] = d end
    end
    return out
end
function ns.sagaNight(db, day)
    local out = {}
    for _, l in ipairs(ns.saga(db).lines) do if ns.sagaDay(l.at) == day then table.insert(out, 1, l) end end
    return out
end
-- A member's week.
function ns.sagaMember(db, name, week)
    local out = {}
    for _, l in ipairs(ns.saga(db).lines) do
        if ns.mondayWeek(l.at) == week then
            for _, n in ipairs(l.who) do if ns.sameName(n, short(name)) then table.insert(out, 1, l); break end end
        end
    end
    return out
end
-- Search by member, zone or enemy, or any word of the line.
function ns.sagaSearch(db, query)
    local q, out = tostring(query or ""):lower():gsub("^%s+", ""):gsub("%s+$", ""), {}
    if q == "" then return out end
    for _, l in ipairs(ns.saga(db).lines) do
        if l.text:lower():find(q, 1, true) then out[#out+1] = l end
    end
    return out
end
function ns.sagaPin(db, id)
    local s = ns.saga(db)
    for i, p in ipairs(s.pins) do if p.id == id then table.remove(s.pins, i); return false end end
    for _, l in ipairs(s.lines) do
        if l.id == id then
            assert(#s.pins < ns.SAGA_PINS, ("You can pin %d lines. Unpin one first."):format(ns.SAGA_PINS))
            s.pins[#s.pins+1] = {id = l.id, at = l.at, text = l.text}
            return true
        end
    end
    error("No such line")
end
-- A chapter as plain text, to share.
function ns.sagaText(title, lines)
    local out = {title, ""}
    for _, l in ipairs(lines) do out[#out+1] = l.text end
    if #lines == 0 then out[#out+1] = "Nothing was written." end
    return table.concat(out, "\n")
end
function ns.sagaSample(db, now)
    local s = ns.saga(db)
    local function line(i, text, who, zone, enemy) ns.sagaAdd(db, "sample" .. i, now - i * 600, text, who, zone, enemy) end
    line(1, "On the eve of the 14th, You stood alone against 3 in Hillsbrad Foothills and sent Kethrak to the grave.", {"You"}, "Hillsbrad Foothills", "Kethrak")
    line(2, "On the 14th, the Rite at Scarlet Monastery fell to 5 who kept every card and lost no one. Myrkul was pleased.", {"You", "Morth"}, "Scarlet Monastery")
    line(3, "On the 14th, Morth slew the Crown-thief Skarlok and wears the Crown again.", {"Morth"}, nil, "Skarlok")
    line(4, "On the 14th, the saga gave You a name: the Undaunted.", {"You"})
    s.epithets = {undaunted = "You", lantern = "Morth"}
    return s
end
