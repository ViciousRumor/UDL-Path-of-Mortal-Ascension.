local _, ns = ...

-- Keys, attunements, lockouts, boss briefings and the checks before a pull (0.94.0).
-- Walkthroughs (ns.ATTUNEMENTS) and boss cards (ns.BRIEFINGS) are in DungeonData.lua, generated from
-- handbook/proposals. A member's own steps tick themselves from the quest log and their bags. One small
-- record, udl.keys, tells the guild what a member has finished, how close they are and what they are
-- saved to this week. A seat holder can change a boss card: udl.briefing, one seat, the newest wins.
-- Nothing here verifies anything and nothing here earns Favor.

ns.KEYS_GAP = 300               -- least seconds between two udl.keys records
ns.KEYS_KEEP = 30 * 86400       -- seconds a member's record is kept
ns.BRIEFING_LINES = 5           -- lines on one boss card
ns.BRIEFING_CHARS = 110         -- characters in one line
ns.READY_DURABILITY = 30        -- percent: lower is a problem at a ready check
ns.READY_BAGS = 3               -- free bag slots: fewer is a problem
ns.REPAIR_AT = 30               -- percent: lower warns at a dungeon door or on joining a group

local short = ns.shortName

function ns.keyBook(db)
    db.keyBook = type(db.keyBook) == "table" and db.keyBook or {}
    local b = db.keyBook
    b.members = type(b.members) == "table" and b.members or {}   -- [member] = {at, done = {key = true}, near = {key = {have, need}}, locks = {{place, reset}}}
    b.ticks = type(b.ticks) == "table" and b.ticks or {}         -- [walkthrough][step] = true: ticked by hand
    b.turned = type(b.turned) == "table" and b.turned or {}      -- [quest title] = true: seen turned in
    b.cards = type(b.cards) == "table" and b.cards or {}         -- [dungeon][boss] = {lines, by, at, json}
    return b
end
function ns.walkthrough(key)
    for _, w in ipairs(ns.ATTUNEMENTS or {}) do if w.key == key then return w end end
end

-- Your own steps. log: your quest log {{title, have, need, done}}. hasItem: the key is in your bags.
-- Returns {steps = {true or false}, count, total, done, nextStep}.
function ns.attuneState(db, w, log, hasItem)
    local b = ns.keyBook(db)
    local byTitle = {}
    for _, q in ipairs(log or {}) do byTitle[tostring(q.title)] = q end
    local groups = {}
    for i, s in ipairs(w.steps) do
        if s.quest then groups[s.quest] = groups[s.quest] or {}; table.insert(groups[s.quest], i) end
    end
    local steps, last = {}, 0
    for i, s in ipairs(w.steps) do
        local ticked = type(b.ticks[w.key]) == "table" and b.ticks[w.key][i] == true
        if not ticked and s.quest then
            if b.turned[s.quest] then ticked = true
            else
                local q, g = byTitle[s.quest], groups[s.quest]
                local k, n = 1, #g
                for at, index in ipairs(g) do if index == i then k = at end end
                -- A name shared by several steps: the first ticks when you have the quest, the middle ones as
                -- its objectives fill, the last when it is turned in.
                if q and n > 1 and k < n then
                    ticked = k == 1 or q.done == true or ((q.need or 0) > 0 and (q.have or 0) / q.need >= (k - 1) / (n - 1))
                end
            end
        end
        if not ticked and not s.quest then
            -- Between two steps of one quest: done when that quest's objectives are.
            local before, after
            for j = i - 1, 1, -1 do if w.steps[j].quest then before = w.steps[j].quest; break end end
            for j = i + 1, #w.steps do if w.steps[j].quest then after = w.steps[j].quest; break end end
            if before and before == after and byTitle[before] and byTitle[before].done == true then ticked = true end
        end
        steps[i] = ticked
        if ticked then last = i end
    end
    -- Steps are in order: everything before a ticked step is behind you.
    local count = 0
    for i = 1, #steps do
        if i <= last or hasItem then steps[i] = true end
        if steps[i] then count = count + 1 end
    end
    local nextStep
    for i = 1, #steps do if not steps[i] then nextStep = i; break end end
    return {steps = steps, count = count, total = #steps, done = hasItem == true or count == #steps, nextStep = nextStep}
end
function ns.attuneTick(db, key, step)
    local w = assert(ns.walkthrough(key), "No such walkthrough")
    assert(w.steps[step], "No such step")
    local b = ns.keyBook(db)
    b.ticks[key] = type(b.ticks[key]) == "table" and b.ticks[key] or {}
    b.ticks[key][step] = not b.ticks[key][step] or nil
    return b.ticks[key][step] == true
end
-- A quest was turned in. Returns true when a walkthrough uses that name.
function ns.attuneTurnedIn(db, title, questId)
    if title == "Seal of Ascension" and tonumber(questId) == 4742 then
        local b = ns.keyBook(db)
        b.ticks.ubrs = type(b.ticks.ubrs) == "table" and b.ticks.ubrs or {}
        b.ticks.ubrs[5] = true
        return true
    end
    for _, w in ipairs(ns.ATTUNEMENTS or {}) do
        for _, s in ipairs(w.steps) do
            if s.quest == title then ns.keyBook(db).turned[title] = true; return true end
        end
    end
    return false
end

-- The record. states: {[walkthrough key] = attuneState}. locks: {{place, reset (server time), id (the raid ID, if known)}}.
-- The raid IDs travel in a field of their own (0.148.0), so older versions still read the lockouts.
local function clean(text) return (tostring(text or ""):gsub("[~;|,:]", " "):sub(1, 40)) end
function ns.buildKeys(me, states, locks, now)
    local done, near, saved, ids = {}, {}, {}, {}
    for _, w in ipairs(ns.ATTUNEMENTS or {}) do
        local s = states[w.key]
        if s and s.done then done[#done+1] = w.key
        elseif s and s.count > 0 then near[#near+1] = ("%s:%d:%d"):format(w.key, s.count, s.total) end
    end
    for i, l in ipairs(locks or {}) do
        if i > 12 then break end
        saved[#saved+1] = clean(l.place) .. "~" .. math.floor(tonumber(l.reset) or 0)
        if tonumber(l.id) then ids[#ids+1] = clean(l.place) .. "~" .. ("%.0f"):format(tonumber(l.id)) end
    end
    return '{"schema":"udl.keys","version":1,"by":' .. ns.quote(me) .. ',"done":' .. ns.quote(table.concat(done, ","))
        .. ',"near":' .. ns.quote(table.concat(near, ",")) .. ',"locks":' .. ns.quote(table.concat(saved, ";"))
        .. (#ids > 0 and ',"ids":' .. ns.quote(table.concat(ids, ";")) or "")
        .. ',"at":' .. math.floor(tonumber(now) or 0) .. "}"
end
function ns.receiveKeys(db, record, sender, roster, now)
    if not roster[sender] then return nil, "not a guild member" end
    if not ns.sameName(record.by, sender) then return nil, "a member sends only their own keys" end
    -- Delivery can be delayed. Compare the sender's time, keeping local
    -- receipt time for expiry and the age shown on the lockout board.
    local old = ns.keyBook(db).members[short(sender)]
    local sent = tonumber(record.at)
    if not sent or sent ~= sent or sent > now + 600 then return nil, "dated ahead" end
    if old and sent <= (old.reportAt or old.at or 0) then return nil, "already newer" end
    local m = {at = now, reportAt = sent, done = {}, near = {}, locks = {}}
    for key in tostring(record.done or ""):gmatch("[^,]+") do if ns.walkthrough(key) then m.done[key] = true end end
    for part in tostring(record.near or ""):gmatch("[^,]+") do
        local key, have, need = part:match("^(%w+):(%d+):(%d+)$")
        if key and ns.walkthrough(key) and not m.done[key] then m.near[key] = {tonumber(have), tonumber(need)} end
    end
    for part in tostring(record.locks or ""):gmatch("[^;]+") do
        local place, reset = part:match("^(.-)~(%d+)$")
        if place and place ~= "" and #m.locks < 12 then m.locks[#m.locks+1] = {place = place, reset = tonumber(reset)} end
    end
    for part in (type(record.ids) == "string" and record.ids or ""):gmatch("[^;]+") do
        local place, id = part:match("^(.-)~(%d+)$")
        for _, l in ipairs(m.locks) do if l.place == place and tonumber(id) > 0 then l.id = tonumber(id) end end
    end
    ns.keyBook(db).members[short(sender)] = m
    return "keys", short(sender)
end
function ns.keysTrim(db, now)
    local b = ns.keyBook(db)
    for name, m in pairs(b.members) do if (m.at or 0) < now - ns.KEYS_KEEP then b.members[name] = nil end end
end
-- Who has finished a walkthrough (holds the key, or is attuned), and who is close, the closest first.
-- mine: your own attuneState, so you are on the list without a record. gone: a function, true for a name
-- no longer in the guild.
function ns.keyHolders(db, key, me, mine, gone)
    local holders, near = {}, {}
    for name, m in pairs(ns.keyBook(db).members) do
        if not ns.sameName(name, me) and not (gone and gone(name)) then
            if m.done[key] then holders[#holders+1] = name
            elseif m.near[key] then near[#near+1] = {name = name, have = m.near[key][1], need = m.near[key][2]} end
        end
    end
    if mine and mine.done then holders[#holders+1] = short(me)
    elseif mine and mine.count > 0 then near[#near+1] = {name = short(me), have = mine.count, need = mine.total} end
    table.sort(holders)
    table.sort(near, function(a, b)
        local fa, fb = a.have / math.max(1, a.need), b.have / math.max(1, b.need)
        if fa ~= fb then return fa > fb end
        return a.name < b.name
    end)
    return holders, near
end
-- A member's line for the roster: attunements, keys and what they are close to.
function ns.keysAbout(db, name)
    local m = ns.keyBook(db).members[short(name)]
    if not m then return {} end
    local attuned, keys, near = {}, {}, {}
    for _, w in ipairs(ns.ATTUNEMENTS or {}) do
        if m.done[w.key] then
            if w.kind == "Attunement" then attuned[#attuned+1] = w.name else keys[#keys+1] = w.item or w.name end
        elseif m.near[w.key] then near[#near+1] = ("%s %d of %d"):format(w.name, m.near[w.key][1], m.near[w.key][2]) end
    end
    local out = {}
    if #attuned > 0 then out[#out+1] = "Attuned: " .. table.concat(attuned, ", ") .. "." end
    if #keys > 0 then out[#out+1] = "Keys: " .. table.concat(keys, ", ") .. "." end
    if #near > 0 then out[#out+1] = "Working on: " .. table.concat(near, ", ") .. "." end
    return out
end
-- The lockout board: {{place, names, reset, id}} for locks not yet reset, by place and raid ID.
function ns.lockBoard(db, me, mine, now, gone)
    local by, order = {}, {}
    local function add(name, l)
        if (l.reset or 0) <= now then return end
        local key = l.place .. "~" .. tostring(l.id or "")
        if not by[key] then by[key] = {place = l.place, names = {}, reset = l.reset, id = l.id}; order[#order+1] = by[key] end
        table.insert(by[key].names, name)
        by[key].reset = math.max(by[key].reset, l.reset)
    end
    for name, m in pairs(ns.keyBook(db).members) do
        if not ns.sameName(name, me) and not (gone and gone(name)) then for _, l in ipairs(m.locks) do add(name, l) end end
    end
    for _, l in ipairs(mine or {}) do add(short(me), l) end
    for _, p in ipairs(order) do table.sort(p.names) end
    table.sort(order, function(a, b)
        if a.place ~= b.place then return a.place < b.place end
        return (a.id or 0) < (b.id or 0)
    end)
    return order
end
function ns.spanDays(seconds)
    if seconds >= 2 * 86400 then return math.floor(seconds / 86400) .. " days" end
    if seconds >= 2 * 3600 then return math.floor(seconds / 3600) .. " hours" end
    return math.max(1, math.floor(seconds / 60)) .. " min"
end

-- Boss briefings. The built-in card, or the seat holder's newer one.
local function plain(text) return (tostring(text or ""):lower():gsub("[^%w]", "")) end
function ns.briefingDungeon(place)
    local name = ns.dungeonName and ns.dungeonName(place) or place
    if name and ns.BRIEFINGS[name] then return name end
    local want = plain(place)
    for d in pairs(ns.BRIEFINGS) do if plain(d) == want then return d end end
end
function ns.briefingBosses(db, dungeon)
    local out, have = {}, {}
    local d = ns.BRIEFINGS[dungeon]
    for _, boss in ipairs(d and d.order or {}) do out[#out+1] = boss; have[boss] = true end
    local extra = {}
    for boss, c in pairs(ns.keyBook(db).cards[dungeon] or {}) do if not have[boss] and #c.lines > 0 then extra[#extra+1] = boss end end
    table.sort(extra)
    for _, boss in ipairs(extra) do out[#out+1] = boss end
    return out
end
-- Returns the lines and, for a changed card, who changed it.
function ns.briefing(db, dungeon, boss)
    local c = (ns.keyBook(db).cards[dungeon] or {})[boss]
    if c and #c.lines > 0 then return c.lines, c.by end
    local d = ns.BRIEFINGS[dungeon]
    return d and d.cards[boss] or {}, nil
end
-- The boss a unit name belongs to in this dungeon, if any.
function ns.briefingMatch(db, dungeon, unitName)
    local want = plain(unitName)
    if want == "" then return nil end
    for _, boss in ipairs(ns.briefingBosses(db, dungeon)) do if plain(boss) == want then return boss end end
end
function ns.briefingLines(text)
    local lines = {}
    for part in (tostring(text or "") .. ";"):gmatch("(.-);") do
        part = part:gsub("^%s+", ""):gsub("%s+$", ""):gsub("|", "")
        if part ~= "" then
            assert(#part <= ns.BRIEFING_CHARS, ("Keep each line to %d characters"):format(ns.BRIEFING_CHARS))
            lines[#lines+1] = part
        end
    end
    assert(#lines <= ns.BRIEFING_LINES, ("A card holds at most %d lines"):format(ns.BRIEFING_LINES))
    return lines
end
-- lines empty: back to the built-in card.
function ns.buildBriefing(dungeon, boss, lines, by, clock)
    assert(ns.BRIEFINGS[dungeon], "Pick a dungeon on the list")
    boss = tostring(boss or ""):gsub("^%s+", ""):gsub("%s+$", "")
    assert(boss ~= "" and #boss <= 40, "Name the boss")
    local parts = {}
    for _, l in ipairs(lines) do parts[#parts+1] = ns.quote(l) end
    return '{"schema":"udl.briefing","version":1,"dungeon":' .. ns.quote(dungeon) .. ',"boss":' .. ns.quote(boss)
        .. ',"lines":[' .. table.concat(parts, ",") .. '],"by":' .. ns.quote(by) .. ',"at":' .. math.floor(tonumber(clock) or 0) .. "}"
end
function ns.receiveBriefing(db, json, record, sender, roster)
    if not ns.huntedSeat(roster, sender) then return nil, "only the Arch Lich and Officers change a boss card" end
    if record.version ~= 1 or not ns.sameName(record.by, sender) or type(record.at) ~= "number" or type(record.lines) ~= "table"
        or type(record.boss) ~= "string" or record.boss == "" or #record.boss > 40 or not ns.BRIEFINGS[record.dungeon] then
        return nil, "invalid boss card"
    end
    local lines = {}
    for i, l in ipairs(record.lines) do
        if i > ns.BRIEFING_LINES or type(l) ~= "string" or #l > ns.BRIEFING_CHARS then return nil, "invalid boss card" end
        lines[i] = l
    end
    local b = ns.keyBook(db)
    b.cards[record.dungeon] = type(b.cards[record.dungeon]) == "table" and b.cards[record.dungeon] or {}
    local old = b.cards[record.dungeon][record.boss]
    if type(old) == "table" and (old.at or 0) >= record.at then return "briefing-old", record.boss end
    b.cards[record.dungeon][record.boss] = {lines = lines, by = short(record.by), at = record.at, json = ns.minify(json)}
    return "briefing", record.boss
end
function ns.myBriefings(db, me)
    local out = {}
    for _, d in pairs(ns.keyBook(db).cards) do
        for _, c in pairs(d) do if type(c) == "table" and c.json and ns.sameName(c.by, me) then out[#out+1] = c.json end end
    end
    return out
end

-- Ready check plus: problems only. state: {durability (percent, lowest piece), free (bag slots), food (true,
-- false or nil when it cannot be read), potions (count or nil)}.
function ns.readyProblems(state, conf)
    conf = conf or {}
    local out = {}
    local d = tonumber(state.durability)
    if d and d < (tonumber(conf.durability) or ns.READY_DURABILITY) then out[#out+1] = ("Durability %d%%"):format(d) end
    local free = tonumber(state.free)
    if free and free < (tonumber(conf.bags) or ns.READY_BAGS) then out[#out+1] = free == 0 and "Bags full" or ("%d bag slot%s left"):format(free, free == 1 and "" or "s") end
    if state.potions == 0 and conf.potions ~= false then out[#out+1] = "No healing potion" end
    if state.food == false and conf.food ~= false then out[#out+1] = "No food buff" end
    return out
end
-- Summon line. units: {{name, here, online, class}} for the group without you. Returns the names not here
-- and the warlocks who are.
function ns.summonNeed(units)
    local need, locks = {}, {}
    for _, u in ipairs(units or {}) do
        if u.online ~= false and not u.here then need[#need+1] = u.name
        elseif u.online ~= false and u.here and u.class == "WARLOCK" then locks[#locks+1] = u.name end
    end
    table.sort(need); table.sort(locks)
    return need, locks
end

-- Sample data for /bl test keys.
function ns.keysSample(db, now, me)
    local b = ns.keyBook(db)
    b.members.Morth = {at = now, done = {mc = true, ubrs = true, brd = true}, near = {ony = {12, 16}}, locks = {{place = "Molten Core", reset = now + 3 * 86400}}}
    b.members.Bone = {at = now, done = {mc = true, ony = true, scholo = true}, near = {bwl = {1, 3}}, locks = {{place = "Molten Core", reset = now + 3 * 86400}, {place = "Onyxia's Lair", reset = now + 86400}}}
    b.members.Hollow = {at = now, done = {brd = true}, near = {mc = {2, 3}, ubrs = {5, 7}}, locks = {}}
    b.turned["Warlord's Command"] = true
    return b
end
