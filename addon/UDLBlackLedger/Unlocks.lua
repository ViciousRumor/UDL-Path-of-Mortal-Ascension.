local _, ns = ...

-- Quests and unlocks (0.188.0): attunement nights, class quests that need a group, the Tier 0.5 crew, the dungeons of the
-- Legacy Challenges, turning in a boss head, who can open a door, the reputation drive and the plan for a new day one.
-- Built on Pve.lua. What the game holds (quests, doors, heads) stands below only when more than one source confirmed it
-- (December 23, 2026). Inner Council adds the rest by name. Legacy Challenges stay apart from the Path: nothing here is told to it.
local low = ns.lowName

local function clean(x, n) return tostring(x or ""):gsub("[%c|]", " "):gsub("^%s+", ""):gsub("%s+$", ""):sub(1, n or 60) end
local function text(x, n, may) return type(x) == "string" and #x <= n and (may or clean(x) ~= "") end
local function key(x) return tostring(x or ""):lower():gsub("[^%w]", "") end
ns.unlockKey = key

-- What is confirmed. place: a name of the Calendar's list. n: level or the step's number. gold: what the game asks for it.
local AMULET = {isalien = {place = "Dire Maul: East", boss = "Isalien"}, jarien = {place = "Stratholme: Main Gate", boss = "Jarien and Sothos"},
    mor = {place = "Lower Blackrock Spire", boss = "Mor Grayhoof"}, kormok = {place = "Scholomance", boss = "Kormok"}}
local function amulet(who, classes) return {place = AMULET[who].place, boss = AMULET[who].boss, classes = classes} end
ns.UNLOCKS = {
    quest = {
        {name = "Imp Delivery", who = "Warlock", n = 60, place = "Scholomance"},
        {name = "Dreadsteed of Xoroth", who = "Warlock", n = 60, place = "Dire Maul: West"},
    },
    step = {
        {n = 1, name = "An Earnest Proposition", gold = 20, note = "Mokvar gives it in Grommash Hold, Orgrimmar"},
        {n = 2, name = "A Supernatural Device"}, {n = 3, name = "The Ectoplasmic Distiller", gold = 40}, {n = 4, name = "Hunting for Ectoplasm"},
        {n = 5, name = "A Portable Power Source", note = "Magma Lord Bokk, Burning Steppes"}, {n = 6, name = "A Shifty Merchant", gold = 40},
        {n = 7, name = "Return to Mok'var"}, {n = 8, name = "Just Compensation"}, {n = 9, name = "In Search of Anthion"},
        {n = 10, name = "Dead Man's Plea", note = "Reach Baron Rivendare within 45 minutes", runs = {{place = "Stratholme: Service Gate", boss = "Baron Rivendare"}}},
        {n = 11, name = "Proof of Life"}, {n = 12, name = "Anthion's Strange Request"},
        {n = 13, name = "Anthion's Old Friend", note = "In the library", runs = {{place = "Dire Maul"}}},
        {n = 14, name = "Falrin's Vendetta", note = "25 Ogre Warbeads, from either place", runs = {{place = "Dire Maul"}, {place = "Lower Blackrock Spire"}}},
        {n = 15, name = "The Instigator's Enchantment", note = "The Jeering Spectre's Essence", runs = {{place = "Dire Maul: West"}}},
        {n = 16, name = "The Challenge", note = "In the Ring of Law", runs = {{place = "Blackrock Depths", boss = "Theldren"}}},
        {n = 17, name = "Anthion's Parting Words"}, {n = 18, name = "Bodley's Unfortunate Fate"},
        {n = 19, name = "The Three Kings of Flame", gold = 120, note = "All three", runs = {{place = "Blackrock Depths", boss = "Lord Incendius"},
            {place = "Upper Blackrock Spire", boss = "Pyroguard Emberseer"}, {place = "Burning Steppes", boss = "Executor Asharell"}}},
        {n = 20, name = "Components of Importance"},
        {n = 21, name = "The Left Piece of Lord Valthalak's Amulet", note = "The boss depends on your class", runs = {amulet("isalien", "DRUID WARLOCK"),
            amulet("jarien", "HUNTER ROGUE"), amulet("mor", "MAGE WARRIOR"), amulet("kormok", "PALADIN PRIEST SHAMAN")}},
        {n = 22, name = "I See Alcaz Island In Your Future"}, {n = 23, name = "More Components of Importance"},
        {n = 24, name = "The Right Piece of Lord Valthalak's Amulet", note = "The boss depends on your class", runs = {amulet("mor", "DRUID PALADIN SHAMAN"),
            amulet("kormok", "HUNTER WARLOCK"), amulet("jarien", "MAGE PRIEST"), amulet("isalien", "ROGUE WARRIOR")}},
        {n = 25, name = "Final Preparations"},
        {n = 26, name = "Mea Culpa, Lord Valthalak", note = "In the room of The Beast", runs = {{place = "Upper Blackrock Spire", boss = "Lord Valthalak"}}},
        {n = 27, name = "Return to Bodley"}, {n = 28, name = "Back to the Beginning"}, {n = 29, name = "Saving the Best for Last"},
    },
    head = {
        {name = "Head of Rend Blackhand", place = "Orgrimmar", who = "Warchief's Blessing, 1 hour", from = "Upper Blackrock Spire", note = "Hand it to Thrall"},
        {name = "Head of Onyxia", place = "Orgrimmar", who = "Rallying Cry of the Dragonslayer, 2 hours", from = "Onyxia's Lair", note = "Thrall first, then Overlord Runthak"},
    },
    door = {
        {name = "Locked door", place = "City of Dalaran", who = "Dalaran Sewer Key"},
        {name = "Locked door", place = "Upper Blackrock Spire", who = "Seal of Ascension"},
        {name = "Armory and Cathedral", place = "Scarlet Monastery", who = "The Scarlet Key", from = "the chest behind Arcanist Doan"},
        {name = "Back door", place = "Gnomeregan", who = "Workshop Key", from = "Electrocutioner 6000"},
        {name = "Locked doors", place = "Blackrock Depths", who = "Shadowforge Key", from = "the quest Dark Iron Legacy"},
        {name = "West and North", place = "Dire Maul", who = "Crescent Key", from = "Pusillin in Dire Maul East"},
        {name = "Nanaya, the last boss", place = "Shaper's Terrace", who = "", note = "Takes 15 each of Red, Blue, Green and Yellow Power Crystals"},
    },
    rep = {
        {name = "Shen'dralar", place = "Dire Maul"},
        {name = "Cenarion Circle", place = "Maraudon"},
    },
}
-- The three dungeon Legacy Challenges. also: another place that counts instead. Only the named boss must die.
ns.LEGACY_DUNGEONS = {
    {name = "Novice Spelunker", places = {
        {place = "Ragefire Chasm", boss = "Bazzalan", also = {"Hall of Thanes", "Durgen Dirgehammer"}}, {place = "Ruins of Lordaeron", boss = "Rath'mael"},
        {place = "Wailing Caverns", boss = "Mutanus the Devourer"}, {place = "The Deadmines", boss = "Edwin VanCleef"},
        {place = "Shadowfang Keep", boss = "Archmage Arugal"}, {place = "Excavation Site", boss = "Relic Guardian"}}},
    {name = "Experienced Spelunker", places = {
        {place = "City of Dalaran", boss = "Shade of the Archmage"}, {place = "Blackfathom Deeps", boss = "Aku'mai"}, {place = "Gnomeregan", boss = "Mekgineer Thermaplugg"},
        {place = "The Drowned City", boss = "Min'loth the Serpent"}, {place = "Scarlet Monastery: Graveyard", boss = "Bloodmage Thalnos"},
        {place = "Scarlet Monastery: Library", boss = "Arcanist Doan"}, {place = "Scarlet Monastery: Armory", boss = "Herod"},
        {place = "Scarlet Monastery: Cathedral", boss = "High Inquisitor Whitemane"}, {place = "Razorfen Kraul", boss = "Charlga Razorflank"}, {place = "Krol'dok Stronghold", boss = "Overseer Mugg"}}},
    {name = "Master Spelunker", places = {
        {place = "Razorfen Downs", boss = "Amnennar the Coldbringer"}, {place = "Uldaman", boss = "Archaedas"}, {place = "Zul'Farrak", boss = "Chief Ukorz Sandscalp"},
        {place = "Maraudon", boss = "Princess Theradras"}, {place = "Alcaz Prison", boss = "Blazeroar"}, {place = "Sunken Temple", boss = "Shade of Eranikus"},
        {place = "Blackrock Depths", boss = "Emperor Dagran Thaurissan"}, {place = "Blackmaw Hold", boss = "Varrox Bleakhoof"}, {place = "Lower Blackrock Spire", boss = "Overlord Wyrmthalak"},
        {place = "Upper Blackrock Spire", boss = "General Drakkisath"}, {place = "Scholomance", boss = "Darkmaster Gandling"}, {place = "Stratholme: Main Gate", boss = "Balnazzar"},
        {place = "Stratholme: Service Gate", boss = "Baron Rivendare"}, {place = "Dire Maul: East", boss = "Alzzin the Wildshaper"}, {place = "Dire Maul: North", boss = "King Gordok"},
        {place = "Dire Maul: West", boss = "Immol'thar"}, {place = "Shaper's Terrace", boss = "Nanaya"}}},
}
ns.RUN_SIZES = {["Upper Blackrock Spire"] = 10}   -- every other dungeon takes 5


-- What Inner Council adds: a class quest, a step of the Tier 0.5 chain, a head, a door or a reputation. ------------------------
ns.UNLOCK_KINDS = {
    {key = "quest", name = "Class quest", title = "Quest", who = "Class", num = "Level", place = "Place"},
    {key = "step", name = "Tier step", title = "Quest", who = "Boss", num = "Step", place = "Dungeon"},
    {key = "head", name = "Boss head", title = "Head", who = "Buff", place = "City"},
    {key = "door", name = "Door", title = "Door", who = "Opened by", num = "Skill", place = "Dungeon"},
    {key = "rep", name = "Reputation", title = "Name", place = "Raised in"},
}
ns.UNLOCK_KIND_BY = {}
for _, k in ipairs(ns.UNLOCK_KINDS) do ns.UNLOCK_KIND_BY[k.key] = k end
ns.addPveRecord("udl.unlock", {council = true, keep = 3650 * 86400, heard = "ulHeard", id = function(r) return tostring(r.kind) .. "|" .. key(r.name) .. "|" .. key(r.place) end, take = function(db, r)
    if not (ns.UNLOCK_KIND_BY[r.kind or ""] and text(r.name, 60) and text(r.place, 120, r.kind == "rep") and text(r.who or "", 60, true) and tonumber(r.n or 0)) then return nil, "invalid note" end
    local all, id = ns.pvePart(db, "unlocks"), r.kind .. "|" .. key(r.name) .. "|" .. key(r.place)
    local old = all[id]
    if old and old.at >= r.at then return id, "known" end
    all[id] = {kind = r.kind, name = clean(r.name), place = clean(r.place, 120), who = clean(r.who), n = math.floor(math.max(0, math.min(1000, tonumber(r.n or 0)))), off = r.off == true or nil, by = clean(r.by), at = r.at}
    return id, "new"
end})
-- Every entry of a kind: the confirmed ones first, then what Inner Council added. added = true: Inner Council wrote it.
function ns.unlocks(db, kind)
    local out, more = {}, {}
    local all = ns.pvePart(db, "unlocks")
    for _, x in ipairs(ns.UNLOCKS[kind] or {}) do
        local o = all[kind .. "|" .. key(x.name) .. "|" .. key(x.place)]
        if not o then out[#out+1] = x end
    end
    for _, x in pairs(all) do if x.kind == kind and not x.off then more[#more+1] = {kind = kind, name = x.name, place = x.place, who = x.who, n = x.n, added = true, by = x.by} end end
    table.sort(more, function(a, b) if a.n ~= b.n then return a.n < b.n end return a.name < b.name end)
    for _, x in ipairs(more) do out[#out+1] = x end
    return out
end

-- A place members go to as a group: a dungeon or a raid on the Calendar's list. Returns its name and "Dungeon" or "Raid".
function ns.runPlace(where)
    where = tostring(where or ""):match("^[^,]+") or ""
    if key(where) == "" then return nil end
    for _, kind in ipairs({"Raid", "Dungeon"}) do
        for _, p in ipairs(ns.EVENT_PLACES[kind]) do if p.name and ns.samePlace(p.name, where) then return p.name, kind end end
    end
    local name = ns.dungeonName and ns.dungeonName(where)
    if name then return name, "Dungeon" end
end

-- Attunement night -----------------------------------------------------------------------------------------------------------
-- The run a member's next step needs: the step itself, or the one after a single stop on the way.
function ns.nextRun(w, have)
    local at = (have or 0) + 1
    for i = at, math.min(at + 1, #w.steps) do
        local place, kind = ns.runPlace(w.steps[i].where)
        if place then return place, kind, i, i > at and w.steps[at].text or nil end
    end
end
-- mine: your own states by walkthrough. Returns {{place, kind, n, names, on = {{name, w, step, stop}}}}, the most members first.
function ns.attuneNights(db, me, mine, gone)
    local by, out = {}, {}
    local function add(name, w, have)
        local place, kind, step, stop = ns.nextRun(w, have)
        if not place then return end
        local x = by[place]
        if not x then x = {place = place, kind = kind, on = {}, names = {}, seen = {}}; by[place] = x; out[#out+1] = x end
        x.on[#x.on+1] = {name = name, w = w, step = step, stop = stop}
        if not x.seen[low(name)] then x.seen[low(name)] = true; x.names[#x.names+1] = name end
    end
    for _, w in ipairs(ns.ATTUNEMENTS or {}) do
        for name, m in pairs(ns.keyBook(db).members) do
            if not ns.sameName(name, me) and not (gone and gone(name)) and m.near[w.key] then add(name, w, m.near[w.key][1]) end
        end
        local s = mine and mine[w.key]
        if s and s.count > 0 and not s.done then add(ns.shortName(me), w, s.count) end
    end
    for _, x in ipairs(out) do
        table.sort(x.names); x.n = #x.names
        table.sort(x.on, function(a, b) if a.w.name ~= b.w.name then return a.w.name < b.w.name end if a.step ~= b.step then return a.step < b.step end return a.name < b.name end)
    end
    table.sort(out, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.place < b.place end)
    return out
end
function ns.attuneNightAt(db, me, mine, place, gone)
    for _, x in ipairs(ns.attuneNights(db, me, mine, gone)) do if ns.samePlace(x.place, place) or ns.runPlace(place) == x.place then return x end end
end

-- The Tier 0.5 crew ----------------------------------------------------------------------------------------------------------
-- The chain in order: {{name, n, note, gold, runs = {{place, boss, classes}}}}. What Inner Council adds has one run.
function ns.tierSteps(db)
    local out = {}
    for i, x in ipairs(ns.unlocks(db, "step")) do
        out[i] = x.added and {name = x.name, n = x.n, added = true, runs = {{place = x.place, boss = x.who ~= "" and x.who or nil}}} or x
    end
    table.sort(out, function(a, b) if (a.n or 0) ~= (b.n or 0) then return (a.n or 0) < (b.n or 0) end return a.name < b.name end)
    return out
end
-- The runs of a step for a class. A class nobody knows gets them all.
function ns.stepRuns(step, class)
    local out = {}
    for _, r in ipairs(step and step.runs or {}) do
        if not (r.classes and class and class ~= "") or (" " .. r.classes .. " "):find(" " .. tostring(class):upper() .. " ", 1, true) then out[#out+1] = r end
    end
    return out
end
-- Your own place on the chain: {have, total, step, on, done}. on: you have begun. own: the step you picked by hand.
function ns.tierState(db, log)
    local steps, have, on = ns.tierSteps(db), 0, false
    local turned, now = {}, {}
    for title in pairs(ns.keyBook(db).turned) do turned[key(title)] = true end
    for _, q in pairs(log or {}) do now[key(q.title)] = true end
    for i, s in ipairs(steps) do
        if turned[key(s.name)] then have, on = math.max(have, i), true end
        if now[key(s.name)] then have, on = math.max(have, i - 1), true end
    end
    local own = tonumber(ns.pvePart(db, "tierown").at)
    if own then have, on = math.max(have, math.max(0, math.min(#steps, own - 1))), true end
    return {have = have, total = #steps, step = steps[have + 1], on = on, done = #steps > 0 and have >= #steps}, steps
end
ns.addPveRecord("udl.tier-step", {feature = "tiercrew", keep = 30 * 86400, heard = "ulHeard", id = function() return "me" end, take = function(db, r, ctx)
    if not (text(r.quest, 60, true) and tonumber(r.have) and tonumber(r.of)) then return nil, "invalid record" end
    local all = ns.pvePart(db, "tier")
    if all[low(ctx.who)] and all[low(ctx.who)].at >= r.at then return ctx.who, "known" end
    all[low(ctx.who)] = {name = ctx.who, quest = clean(r.quest), have = tonumber(r.have), of = tonumber(r.of), at = r.at}
    return ctx.who, "new"
end})
-- Everyone on the chain, the furthest first, and those who need the same boss: {{place, boss, names}}, the most first.
function ns.tierCrew(db, me, mine, gone, classOf)
    local crew, by, groups, steps = {}, {}, {}, {}
    for i, s in ipairs(ns.tierSteps(db)) do steps[key(s.name)] = {s, i} end
    local function add(name, quest, have, of)
        local s = steps[key(quest)]
        crew[#crew+1] = {name = name, quest = quest, have = have, of = of, step = s and s[1], at = s and s[2] or have + 1}
        for _, r in ipairs(ns.stepRuns(s and s[1], classOf and classOf(name))) do
            local id = key(r.place) .. "|" .. key(r.boss)
            if not by[id] then by[id] = {place = r.place, boss = r.boss, quest = quest, names = {}}; groups[#groups+1] = by[id] end
            table.insert(by[id].names, name)
        end
    end
    for _, x in pairs(ns.pvePart(db, "tier")) do
        if not ns.sameName(x.name, me) and not (gone and gone(x.name)) and x.quest ~= "" then add(x.name, x.quest, x.have, x.of) end
    end
    if mine and mine.on and mine.step then add(ns.shortName(me), mine.step.name, mine.have, mine.total) end
    table.sort(crew, function(a, b) if a.at ~= b.at then return a.at > b.at end return a.name < b.name end)
    for _, g in ipairs(groups) do table.sort(g.names) end
    table.sort(groups, function(a, b)
        if #a.names ~= #b.names then return #a.names > #b.names end
        if a.place ~= b.place then return a.place < b.place end
        return (a.boss or "") < (b.boss or "")
    end)
    return crew, groups
end

-- Class quests that need a group -------------------------------------------------------------------------------------------------
-- log: a quest log as a list {{title, done}} or by id. Returns the class quests in it that are not finished.
function ns.classQuestsIn(db, log)
    local out, want = {}, {}
    for _, q in pairs(log or {}) do if not q.done then want[key(q.title)] = true end end
    for _, x in ipairs(ns.unlocks(db, "quest")) do if want[key(x.name)] or #x.name > 40 and want[key(x.name:sub(1, 40))] then out[#out+1] = x end end
    return out
end
-- Every open class quest of the guild's shared quest logs: {{name, quest}}.
function ns.classQuestsOf(db, me, mine, now, online)
    local out = {}
    for _, x in ipairs(ns.classQuestsIn(db, mine)) do out[#out+1] = {name = ns.shortName(me), quest = x, mine = true} end
    for name, l in pairs(ns.questBook(db).logs) do
        if not ns.sameName(name, me) and l.at >= now - ns.QUESTLOG_KEEP and (not online or online(name)) then
            for _, x in ipairs(ns.classQuestsIn(db, l.list)) do out[#out+1] = {name = name, quest = x} end
        end
    end
    table.sort(out, function(a, b) if (a.mine or false) ~= (b.mine or false) then return a.mine == true end if a.name ~= b.name then return a.name < b.name end return a.quest.name < b.quest.name end)
    return out
end
-- Who online can help: at least the quest's level, those with the same quest first, then the nearest in level.
function ns.questHelpers(db, roster, me, quest, now)
    local out, need = {}, tonumber(quest.n) or 0
    for name, m in pairs(roster) do
        local level = tonumber(m.level) or 0
        if m.online and not ns.sameName(name, me) and level >= need then
            local l, same = ns.questLogOf(db, name, now), false
            for _, x in ipairs(l and ns.classQuestsIn(db, l.list) or {}) do same = same or x.name == quest.name end
            out[#out+1] = {name = ns.shortName(name), level = level, class = m.class, same = same or nil}
        end
    end
    table.sort(out, function(a, b)
        if (a.same or false) ~= (b.same or false) then return a.same == true end
        if a.level ~= b.level then return a.level < b.level end
        return a.name < b.name
    end)
    return out
end
-- Asking for help, and the answer, go to that member alone.
ns.HELP_GAP = 3600   -- seconds before the same member is asked for the same thing again
local function ask(r) return text(r.title, 60) and text(r.place, 60, true) end
ns.addPveRecord("udl.quest-help", {feature = "tiercrew", label = "Quest help", heard = "ulAskHeard", take = function(db, r, ctx)
    if not ask(r) or ctx.now - r.at > 3600 then return nil, "invalid or too old" end
    local id = low(ctx.who) .. "|" .. key(r.title)
    ns.pvePart(db, "helpasks")[id] = {who = ctx.who, title = clean(r.title), place = clean(r.place), at = r.at}
    return id, "new"
end})
ns.addPveRecord("udl.quest-help-answer", {feature = "tiercrew", label = "Quest help", heard = "ulAnswerHeard", take = function(db, r, ctx)
    if not ask(r) then return nil, "invalid answer" end
    local id = low(ctx.who) .. "|" .. key(r.title)
    local x = ns.pvePart(db, "helpasked")[id]
    if not x or x.answer then return nil, "nobody asked" end
    x.answer = r.yes == true and "yes" or "no"
    return id, "answer"
end})
function ns.helpAsk(db, name, title, now)
    local all, id = ns.pvePart(db, "helpasked"), low(name) .. "|" .. key(title)
    for k, x in pairs(all) do if now - x.at > ns.HELP_GAP then all[k] = nil end end
    if all[id] then return nil, all[id].answer end
    all[id] = {who = ns.shortName(name), title = title, at = now}
    return true
end
function ns.helpState(db, name, title, now)
    local x = ns.pvePart(db, "helpasked")[low(name) .. "|" .. key(title)]
    return x and now - x.at <= ns.HELP_GAP and (x.answer or "asked") or nil
end

-- The dungeons of the Legacy Challenges -------------------------------------------------------------------------------------------
function ns.spelunkPlaces()
    local out = {}
    for _, c in ipairs(ns.LEGACY_DUNGEONS) do for _, p in ipairs(c.places) do out[#out+1] = p end end
    return out
end
function ns.spelunkName(p) return p.also and p.place .. " or " .. p.also[1] or p.place end
-- Your own: what the game says (told, {[place key] = true}), your clears since the addon, and your own ticks.
-- Returns {per = {{name, done, total}}, left = {place}, done = {[place key] = true}}.
function ns.spelunkMine(db)
    local ticks, down, finals = ns.pvePart(db, "spelunkticks"), {}, {}
    local function fell(place, b)
        down[key(b)] = true
        if ns.isFinalBoss(place, b) then finals[key(ns.placeKey(place, b))] = true end
    end
    for _, r in ipairs(ns.runs(db).list) do for _, b in ipairs(r.bosses or {}) do fell(r.place, type(b) == "table" and b.name or b) end end
    for place, set in pairs(ns.unfinBook(db).done) do for b in pairs(type(set) == "table" and set or {}) do fell(place, b) end end
    local out = {per = {}, left = {}, done = {}}
    for _, c in ipairs(ns.LEGACY_DUNGEONS) do
        local n = 0
        for _, p in ipairs(c.places) do
            local k = key(p.place)
            local dungeon = not p.place:find(":", 1, true) and ns.dungeonName and ns.dungeonName(p.place)
            local own = down[key(p.boss)] or dungeon and finals[key(dungeon)] or p.also and down[key(p.also[2])] or false
            if ticks[k] ~= nil then own = ticks[k] end
            if own then out.done[k] = true; n = n + 1 else out.left[#out.left+1] = p.place end
        end
        out.per[#out.per+1] = {name = c.name, done = n, total = #c.places}
    end
    return out
end
-- One letter for each dungeon in the list's order: 1 is still needed.
function ns.spelunkBits(left)
    local want, out = {}, {}
    for _, p in ipairs(left) do want[key(p)] = true end
    for i, p in ipairs(ns.spelunkPlaces()) do out[i] = want[key(p.place)] and "1" or "0" end
    return table.concat(out)
end
ns.addPveRecord("udl.spelunk", {feature = "spelunker", keep = 30 * 86400, heard = "ulHeard", id = function() return "me" end, take = function(db, r, ctx)
    local places, left = ns.spelunkPlaces(), {}
    if type(r.left) ~= "string" or #r.left ~= #places or r.left:find("[^01]") then return nil, "invalid record" end
    for i, p in ipairs(places) do if r.left:sub(i, i) == "1" then left[#left+1] = p.place end end
    local all = ns.pvePart(db, "spelunk")
    if all[low(ctx.who)] and all[low(ctx.who)].at >= r.at then return ctx.who, "known" end
    all[low(ctx.who)] = {name = ctx.who, left = left, at = r.at}
    return ctx.who, "new"
end})
-- Which run helps the most: {{place, label, names, mine}}. levelOf(name): someone below a dungeon's level does not count for it yet.
function ns.spelunkRuns(db, me, mine, gone, levelOf)
    local by, out = {}, {}
    local function add(name, p, own)
        local x, level = by[key(p)], levelOf and tonumber(levelOf(name))
        if not x or x.from and level and level > 0 and level < x.from then return end
        x.names[#x.names+1] = name
        if own then x.mine = true end
    end
    for _, p in ipairs(ns.spelunkPlaces()) do
        local range = ns.DUNGEON_LEVELS and (ns.DUNGEON_LEVELS[p.place] or ns.DUNGEON_LEVELS[ns.dungeonName(p.place) or ""] or ns.DUNGEON_LEVELS[p.place:match("^[^:]+")])
        by[key(p.place)] = {place = p.place, label = ns.spelunkName(p), names = {}, from = range and range[1]}
        out[#out+1] = by[key(p.place)]
    end
    for _, x in pairs(ns.pvePart(db, "spelunk")) do
        if not ns.sameName(x.name, me) and not (gone and gone(x.name)) then for _, p in ipairs(x.left) do add(x.name, p) end end
    end
    for _, p in ipairs(mine and mine.left or {}) do add(ns.shortName(me), p, true) end
    for i = #out, 1, -1 do if #out[i].names == 0 then table.remove(out, i) else table.sort(out[i].names) end end
    table.sort(out, function(a, b)
        if #a.names ~= #b.names then return #a.names > #b.names end
        if (a.mine or false) ~= (b.mine or false) then return a.mine == true end
        return a.place < b.place
    end)
    return out
end

-- A boss head --------------------------------------------------------------------------------------------------------------------
ns.HEAD_TITLE = "Head turn-in: "
ns.HEAD_NOTE = "The buff does not work in raids"
ns.HEAD_SOON = 15 * 60   -- seconds before it, when you are told
-- The head an event is about: its entry, or its name alone.
function ns.headOf(db, e)
    local name = type(e.title) == "string" and e.title:sub(1, #ns.HEAD_TITLE) == ns.HEAD_TITLE and e.title:sub(#ns.HEAD_TITLE + 1)
    if not name then return nil end
    for _, x in ipairs(ns.unlocks(db, "head")) do if key(x.name) == key(name) then return x end end
    return {name = name, place = e.place, who = ""}
end
function ns.headLine(x) return (x.who and x.who ~= "" and "Buff: " .. x.who .. ". " or "") .. ns.HEAD_NOTE end

-- Who can open it ----------------------------------------------------------------------------------------------------------------
local CLASSES = {WARRIOR = "Warrior", PALADIN = "Paladin", HUNTER = "Hunter", ROGUE = "Rogue", PRIEST = "Priest", SHAMAN = "Shaman", MAGE = "Mage", WARLOCK = "Warlock", DRUID = "Druid"}
local SKILLS = {Alchemy = true, Blacksmithing = true, Enchanting = true, Engineering = true, Leatherworking = true, Tailoring = true, Mining = true, Herbalism = true, Skinning = true, Lockpicking = true}
ns.DOOR_SKILLS = SKILLS
-- "Shadowforge Key, Rogue" -> {{word, class or skill or item}}. n: the skill it takes, when it is known.
function ns.openWays(who, n)
    local out = {}
    for word in tostring(who or ""):gmatch("[^,]+") do
        word = clean(word)
        local way = {word = word, n = n and n > 0 and n or nil}
        for token, name in pairs(CLASSES) do if name:lower() == word:lower() then way.class = token end end
        for name in pairs(SKILLS) do if name:lower() == word:lower() then way.skill = name end end
        if not (way.class or way.skill) then way.item, way.n = word, nil end
        if word ~= "" then out[#out+1] = way end
    end
    return out
end
-- people: {{name, class, skills = {[name] = rank}, items = {[low item] = true}}}. Returns {{name, word}} and what it takes.
function ns.whoOpens(door, people)
    local out, needs = {}, {}
    for _, way in ipairs(ns.openWays(door.who, door.n)) do
        needs[#needs+1] = way.word .. (way.n and (way.class == "ROGUE" and ", Lockpicking " or " ") .. way.n or "")
        for _, p in ipairs(people) do
            local rank = way.skill and p.skills and tonumber(p.skills[way.skill])
            local pick = p.skills and tonumber(p.skills.Lockpicking)
            local class = way.class and tostring(p.class or ""):upper() == way.class and not (way.n and pick and pick < way.n)
            if class or rank and rank >= (way.n or 1) or way.item and p.items and p.items[key(way.item)] then out[#out+1] = {name = p.name, word = way.word} end
        end
    end
    return out, needs
end
function ns.doorLine(door, people)
    if (door.who or "") == "" then return door.name .. ": " .. (door.note or ""), nil end
    local can, needs = ns.whoOpens(door, people)
    local who, seen = {}, {}
    for _, x in ipairs(can) do if not seen[low(x.name)] then seen[low(x.name)] = true; who[#who+1] = x.name .. " (" .. x.word .. ")" end end
    if #who > 0 then return door.name .. ": " .. table.concat(who, ", "), true end
    return ("%s: nobody here is known to open it. Takes %s"):format(door.name, table.concat(needs, " or ") .. (door.from and ", from " .. door.from or "")), false
end
function ns.doorsOf(db, dungeon)
    local out = {}
    for _, x in ipairs(ns.unlocks(db, "door")) do if ns.samePlace(ns.briefingDungeon(x.place) or x.place, ns.briefingDungeon(dungeon) or dungeon) then out[#out+1] = x end end
    return out
end
-- A member's professions and keys, only those a door asks for.
ns.addPveRecord("udl.door-ways", {feature = "briefings", keep = 30 * 86400, heard = "ulHeard", id = function() return "me" end, take = function(db, r, ctx)
    if type(r.skills) ~= "table" or type(r.items) ~= "table" or #r.items > 30 then return nil, "invalid record" end
    local skills, items = {}, {}
    for name, rank in pairs(r.skills) do if SKILLS[name] and tonumber(rank) then skills[name] = math.min(1000, math.max(0, math.floor(tonumber(rank)))) end end
    for _, x in ipairs(r.items) do if text(x, 60) then items[key(x)] = true end end
    local all = ns.pvePart(db, "doorways")
    if all[low(ctx.who)] and all[low(ctx.who)].at >= r.at then return ctx.who, "known" end
    all[low(ctx.who)] = {name = ctx.who, skills = skills, items = items, at = r.at}
    return ctx.who, "new"
end})
-- What you can tell of it. skills: {[name] = rank}. has(item): it is in your bags.
function ns.doorWays(db, skills, has)
    local out, seen = {skills = {}, items = {}}, {}
    for _, x in ipairs(ns.unlocks(db, "door")) do
        for _, way in ipairs(ns.openWays(x.who, x.n)) do
            if way.skill and tonumber(skills[way.skill]) then out.skills[way.skill] = tonumber(skills[way.skill]) end
            if way.class == "ROGUE" and tonumber(skills.Lockpicking) then out.skills.Lockpicking = tonumber(skills.Lockpicking) end
            if way.item and not seen[key(way.item)] and has(way.item) then seen[key(way.item)] = true; out.items[#out.items+1] = way.item end
        end
    end
    table.sort(out.items)
    return out
end

-- The reputation drive -------------------------------------------------------------------------------------------------------------
ns.STANDINGS = {"Hated", "Hostile", "Unfriendly", "Neutral", "Friendly", "Honored", "Revered", "Exalted"}
ns.addPveRecord("udl.rep-drive", {feature = "repdrive", council = true, keep = 365 * 86400, heard = "ulDriveHeard", id = function() return "drive" end, take = function(db, r, ctx)
    local goal = tonumber(r.goal)
    if not (text(r.name, 60, true) and text(r.places or "", 160, true) and goal and goal >= 5 and goal <= 8 and goal % 1 == 0) then return nil, "invalid drive" end
    local p = ns.pvePart(db, "drive")
    if (p.at or 0) >= r.at then return "drive", "known" end
    p.name, p.places, p.goal, p.by, p.at = clean(r.name), clean(r.places, 160), goal, ctx.who, r.at
    return "drive", "new"
end})
function ns.repDrive(db) local p = ns.pvePart(db, "drive"); return p.name and p.name ~= "" and p or nil end
ns.addPveRecord("udl.rep-share", {feature = "repdrive", keep = 60 * 86400, heard = "ulHeard", id = function() return "me" end, take = function(db, r, ctx)
    local s = tonumber(r.standing)
    local have, most = tonumber(r.have or 0), tonumber(r.max or 0)
    if not (text(r.name, 60) and s and s >= 0 and s <= 8 and s % 1 == 0 and have and most and math.abs(have) < 1e6 and math.abs(most) < 1e6) then return nil, "invalid record" end
    local all = ns.pvePart(db, "reps")
    if all[low(ctx.who)] and all[low(ctx.who)].at >= r.at then return ctx.who, "known" end
    all[low(ctx.who)] = s > 0 and {name = ctx.who, rep = clean(r.name), standing = s, have = have, max = most, at = r.at} or {name = ctx.who, rep = "", standing = 0, at = r.at}
    return ctx.who, "new"
end})
-- Who shared their standing: those who still need it, the nearest to the goal first, and those who are there.
function ns.repNeeds(db, gone)
    local d, need, done = ns.repDrive(db), {}, {}
    if not d then return need, done end
    for _, x in pairs(ns.pvePart(db, "reps")) do
        if x.standing > 0 and key(x.rep) == key(d.name) and not (gone and gone(x.name)) then table.insert(x.standing >= d.goal and done or need, x) end
    end
    table.sort(need, function(a, b)
        if a.standing ~= b.standing then return a.standing > b.standing end
        local x, y = ns.saneCount(a.have), ns.saneCount(b.have)
        if x ~= y then return x > y end
        return a.name < b.name
    end)
    table.sort(done, function(a, b) return a.name < b.name end)
    return need, done
end
function ns.repText(x) return x.name .. " " .. (ns.STANDINGS[math.floor(ns.saneCount(x.standing))] or "") .. (ns.saneCount(x.max) > 0 and (" %d of %d"):format(ns.saneCount(x.have), x.max) or "") end

-- Day one --------------------------------------------------------------------------------------------------------------------------
ns.DAY_SIZES = {5, 10, 20, 40}
ns.addPveRecord("udl.day-one", {feature = "raidplan", council = true, keep = 200 * 86400, heard = "ulDayHeard", id = function(r) return key(r.name) end, take = function(db, r)
    local size = tonumber(r.size)
    if not (text(r.name, 60) and key(r.name) ~= "" and ns.validWhen(r.when) and size and size >= 2 and size <= 40) then return nil, "invalid day" end
    local all, id = ns.pvePart(db, "dayone"), key(r.name)
    if all[id] and all[id].at >= r.at then return id, "known" end
    all[id] = {key = id, name = clean(r.name), when = r.when, size = size, off = r.off == true or nil, by = clean(r.by), at = r.at,
        firstAt = all[id] and all[id].firstAt or r.at, told = all[id] and all[id].when == r.when and all[id].told or nil}
    return id, "new"
end})
local ROLES = {Tank = true, Healer = true, Damage = true}
ns.addPveRecord("udl.day-ready", {feature = "raidplan", keep = 200 * 86400, heard = "ulHeard", id = function(r) return r.day end, take = function(db, r, ctx)
    if not (text(r.day, 60) and (r.yes ~= true or ROLES[r.role or ""])) then return nil, "invalid record" end
    local day = ns.pvePart(db, "dayone")[r.day]
    if day and r.at < (day.firstAt or day.at or 0) - 300 then return nil, "before day announcement" end
    local all = ns.pvePart(db, "dayready")
    all[r.day] = all[r.day] or {}
    local old = all[r.day][low(ctx.who)]
    if old and old.at >= r.at then return r.day, "known" end
    all[r.day][low(ctx.who)] = {name = ctx.who, yes = r.yes == true, role = r.role, at = r.at}
    return r.day, "new"
end})
-- What is still to open, and what opened less than a day ago: the soonest first.
function ns.dayOnes(db, realmNow)
    local out = {}
    for _, d in pairs(ns.pvePart(db, "dayone")) do if not d.off and d.when > ns.shiftDay(realmNow, -1) then out[#out+1] = d end end
    table.sort(out, function(a, b) if a.when ~= b.when then return a.when < b.when end return a.name < b.name end)
    return out
end
function ns.dayReady(db, id, gone)
    local out = {}
    for _, x in pairs(ns.pvePart(db, "dayready")[id] or {}) do if x.yes and not (gone and gone(x.name)) then out[#out+1] = {name = x.name, role = x.role, at = ("%012d"):format(x.at)} end end
    table.sort(out, function(a, b) if a.at ~= b.at then return a.at < b.at end return a.name < b.name end)
    return out
end
function ns.dayCount(when, realmNow)
    local left = ns.whenToMinutes(when) - ns.whenToMinutes(realmNow)
    if left <= 0 then return "open now" end
    return "opens in " .. (left >= 48 * 60 and math.floor(left / 1440) .. " days" or left >= 120 and math.floor(left / 60) .. " hours" or ns.plural(left, "minute"))
end
-- The first groups: {{name, names}}, and who waits.
function ns.dayGroups(list, size)
    local out, plan = {}, ns.sizeRaid(list, size)
    if #plan.raid > 0 then out[1] = {name = size > 5 and "First raid" or "Group 1", names = plan.raid} end
    for i, g in ipairs(plan.groups) do out[#out+1] = {name = (size > 5 and "Dungeon group %d" or "Group %d"):format(size > 5 and i or #out + 1), names = g} end
    return out, plan.bench
end

-- A quest of these lists is remembered when it is turned in, as an attunement's is.
local turned0 = ns.attuneTurnedIn
function ns.attuneTurnedIn(db, title, questId)
    local known = turned0(db, title, questId)
    for _, kind in ipairs({"step", "quest"}) do for _, x in ipairs(ns.unlocks(db, kind)) do if key(x.name) == key(title) then ns.keyBook(db).turned[title] = true; known = true end end end
    return known
end

ns.PRACTICE_ATTUNENIGHT = {"near", "plan"}
ns.PRACTICE_DOORS = {"key", "none"}
ns.PRACTICE_TIERCREW = {"crew", "asked", "quest", "yes"}
ns.PRACTICE_SPELUNKER = {"list", "done"}
ns.PRACTICE_HEAD = {"hold", "set", "soon"}
ns.PRACTICE_REPDRIVE = {"pick", "share"}
ns.PRACTICE_DAYONE = {"set", "ready", "open"}

ns.addFeature({key = "tiercrew", name = "Tier 0.5 crew", line = "Who is on which Tier 0.5 step, and class quests that need a group", group = "PvE", head = "Quests and unlocks"})
ns.addFeature({key = "spelunker", name = "Spelunker run", line = "Dungeons members still need for the Legacy Challenges", group = "PvE", head = "Quests and unlocks"})
ns.addFeature({key = "headturn", name = "Head turn-in", line = "Set a time to turn in a boss head on the Calendar. The buff does not work in raids", group = "PvE", head = "Quests and unlocks"})
ns.addFeature({key = "repdrive", name = "Reputation drive", line = "One reputation for the guild: who needs it, and the runs that raise it", group = "PvE", head = "Quests and unlocks", guild = true})
ns.addAlert({key = "questhelp", name = "A guildmate asks for help with a quest, with its box, or answers you", feature = "tiercrew", group = "PvE", sound = "rush", cooldown = 0})
ns.addAlert({key = "headturn", name = "You hold a boss head, with its box, or one is turned in soon", feature = "headturn", group = "PvE", sound = "horn", cooldown = 0})
ns.addAlert({key = "repdrive", name = "Inner Council picks a reputation for the guild", feature = "repdrive", group = "PvE", cooldown = 0})
ns.addAlert({key = "dayone", name = "New content has a date, or opens now", feature = "raidplan", group = "PvE", sound = "horn", cooldown = 0})
ns.EVENT_PARTS = ns.EVENT_PARTS or {}
table.insert(ns.EVENT_PARTS, "ulNightRows")
table.insert(ns.EVENT_PARTS, "ulHeadRows")
