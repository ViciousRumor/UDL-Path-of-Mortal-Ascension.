local _, ns = ...

-- City raid (0.180.0, owner request of December 23, 2026). 10 or more guildmates in one raid group kill 10 enemy players in an
-- Alliance capital within 2 hours. It pays 25 Souls and the mark City Raider to those in the raid at the last kill, once a week.
-- No message of its own: a kill in a capital by a member of such a raid carries one number more in the record that is sent anyway,
-- how many guildmates were in the raid. Every addon counts the same kills, so all agree when the raid is done.
-- An enemy player counts once in the two hours. Souls and a prestige mark only. Never Favor.
ns.CITY_KILLS = 10
ns.CITY_MATES = 10
ns.CITY_WINDOW = 7200
ns.CITY_SOULS = 25
ns.PRACTICE_CITY = {"raid", "kill", "same", "more", "done", "again"}
ns.PRACTICE_CITY_NAMES = {"Dawnbrand", "Stillwater", "Emberlock", "Aldwin", "Branna", "Corwen", "Elsbet", "Fenrick", "Garrow", "Hester", "Ismay",
    "Jorren", "Kestrel", "Lorna", "Merrick", "Nerys", "Osric", "Petra", "Quill", "Rowena"}

function ns.cityBook(db)
    db.cityRaid = type(db.cityRaid) == "table" and db.cityRaid or {}
    local b = db.cityRaid
    b.kills = type(b.kills) == "table" and b.kills or {}
    return b
end
-- The enemies killed in a city in the last two hours, and when the first of them stops counting.
function ns.cityCount(db, zone, now)
    local n, first = 0, nil
    for _, k in pairs(ns.cityBook(db).kills) do
        if k.zone == zone and not k.used and now - k.at < ns.CITY_WINDOW then
            n = n + 1
            if not first or k.at < first then first = k.at end
        end
    end
    return n, first and first + ns.CITY_WINDOW or nil
end
-- A kill the guild heard of. Returns "done" with the city when it was the tenth, or "counted".
function ns.cityHear(db, record, sender, now)
    if type(sender) == "number" and now == nil then now, sender = sender, nil end
    local mates, zone = tonumber(record.city), record.zone
    if record.kind ~= "kill" or record.bg or record.inst or tonumber(record.duel) == 1
        or not mates or mates < ns.CITY_MATES or mates > 40 or not ns.leaderCity(zone) then return nil end
    if sender and ns.cityWith and not ns.cityWith(sender, db) then return nil end
    local b = ns.cityBook(db)
    for key, k in pairs(b.kills) do if now - k.at >= ns.CITY_WINDOW or k.at > now + 600 then b.kills[key] = nil end end
    local key = zone .. "|" .. ns.shortName(tostring(record.enemy or "")):lower()
    if b.kills[key] then return nil end
    b.kills[key] = {zone = zone, at = now}
    if ns.cityCount(db, zone, now) < ns.CITY_KILLS then return "counted", zone end
    -- These ten are spent: the next raid needs ten more.
    for _, k in pairs(b.kills) do if k.zone == zone then k.used = true end end
    return "done", zone
end
-- Whether this week's city raid was already paid to me.
function ns.cityPaid(db, now)
    local at = ns.cityBook(db).paidAt
    return at ~= nil and ns.resetWeekStart(at) == ns.resetWeekStart(now)
end

local oldNote = ns.noteWarEvent
function ns.noteWarEvent(db, record, sender, now)
    local a, b = oldNote(db, record, sender, now)
    if a and type(record) == "table" and record.city and ns.cityHook then
        local what, zone = ns.cityHear(db, record, sender, now)
        if what then ns.cityHook(db, what, zone, sender, now) end
    end
    return a, b
end

-- Portrait frames (0.180.0): prestige marks unlock a frame around a member's picture on the roster record. Each mark opens one,
-- and a mark with tiers opens Bronze, Silver and Gold too. The game's own item borders for now: rgb tints the white one,
-- atlas is a border the game already colors, glow adds its light.
ns.FRAMES = {
    {key = "bronze", name = "Bronze", tier = 1, how = "any Bronze mark", rgb = {.72, .45, .22}},
    {key = "silver", name = "Silver", tier = 2, how = "any Silver mark", rgb = {.80, .82, .86}},
    {key = "gold", name = "Gold", tier = 3, how = "any Gold mark", rgb = {1, .82, .2}, glow = true},
    {key = "war", name = "War", marks = {"executioner", "warbringer", "landholder", "giant", "nemesis"}, rgb = {.62, .10, .08}},
    {key = "siege", name = "Siege", marks = {"cityraider"}, rgb = {.80, .16, .10}, glow = true},
    {key = "blood", name = "Blood", marks = {"chosen", "soulreaper", "bloodsworn"}, rgb = {.42, .02, .04}, glow = true},
    {key = "guardian", name = "Guardian", marks = {"shield", "shepherd", "passage", "unbroken", "keeper"}, rgb = {.36, .55, .78}},
    {key = "duel", name = "Duel", marks = {"duelist", "champion"}, rgb = {.90, .52, .18}},
    {key = "night", name = "Night", marks = {"restless", "spider", "omenreader"}, rgb = {.52, .32, .74}},
    {key = "faith", name = "Faith", marks = {"devoted", "seer", "draftchampion"}, rgb = {.86, .79, .69}},
    {key = "crypt", name = "Crypt", marks = {"courtraiser", "ritechampion", "chain"}, rgb = {.40, .58, .46}},
    {key = "crown", name = "Crown", marks = {"crownbearer"}, atlas = "loottoast-itemborder-orange", rgb = {1, .72, .16}, glow = true},
    {key = "veteran", name = "Veteran", marks = {"veteran"}, atlas = "loottoast-itemborder-artifact", rgb = {.90, .80, .50}},
}
ns.FRAME_BY = {}
for _, f in ipairs(ns.FRAMES) do
    ns.FRAME_BY[f.key] = f
    if f.marks then
        local names = {}
        for i, key in ipairs(f.marks) do names[i] = ns.MARK_BY[key].name end
        f.how = #names == 1 and names[1] or table.concat(names, ", ", 1, #names - 1) .. " or " .. names[#names]
    end
end
ns.PRACTICE_FRAMES = {"earn", "pick", "mate", "none"}
-- The frames a member may pick, in the order of the list.
function ns.framesHeld(db)
    local counts, out = ns.marks(db).counts, {}
    local best = 0
    for _, def in ipairs(ns.MARKS) do if def.kind == "tiers" then best = math.max(best, ns.markTier(def, counts[def.key] or 0)) end end
    for _, f in ipairs(ns.FRAMES) do
        local held = f.tier ~= nil and best >= f.tier
        for _, key in ipairs(f.marks or {}) do if ns.markTier(ns.MARK_BY[key], counts[key] or 0) > 0 then held = true end end
        if held then out[#out+1] = f end
    end
    return out
end
-- My frame, only while a mark of mine unlocks it.
function ns.myFrame(db)
    for _, f in ipairs(ns.framesHeld(db)) do if f.key == (db.ui and db.ui.markFrame) then return f end end
    return nil
end
-- Whether this addon's own guild records confirm another member holds a verifiable portrait frame.
function ns.frameConfirmed(db, name, key, now)
    if not key or not ns.FRAME_BY[key] then return false end
    if key == "crown" then
        local c = db and db.crown
        if type(c) ~= "table" then return false end
        if c.holder and ns.sameName(c.holder, name) then return true end
        for _, r in ipairs(c.reigns or {}) do if type(r) == "table" and ns.sameName(r.by, name) then return true end end
        return false
    elseif key == "crypt" then
        local rites = db and db.rites
        if type(rites) ~= "table" then return false end
        for _, list in ipairs({rites.guild or {}, rites.records or {}, rites.mine or {}}) do
            for _, rec in ipairs(list) do
                if type(rec) == "table" then
                    local inRun = ns.sameName(rec.leader, name)
                    if not inRun then
                        for _, n in ipairs(rec.with or {}) do if ns.sameName(n, name) then inRun = true; break end end
                    end
                    if inRun and (#(rec.kept or {}) >= (ns.RITE_CHAIN_CARDS or 5) or rec.week) then return true end
                end
            end
        end
        return false
    end
    return true
end
-- None, then each frame I hold, and around again.
function ns.nextFrame(db)
    local held, mine = ns.framesHeld(db), ns.myFrame(db)
    local at = 0
    for i, f in ipairs(held) do if f == mine then at = i end end
    return held[at + 1]
end
