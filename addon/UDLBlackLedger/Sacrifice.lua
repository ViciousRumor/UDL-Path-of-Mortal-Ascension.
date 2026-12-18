local _, ns = ...

-- The sacrifice to Myrkul (owner decision, December 17, 2026). A dungeon's bosses are ticked off as they fall,
-- rare bosses aside, and the final boss counts only once a member offers it to Myrkul with one click or a
-- hotkey: the character sends one emote, picked at random from the approved lines. The record of the run
-- (bosses, time, UDL members in the group) goes with the member's evidence. Nothing here awards Favor:
-- Inner Council verifies the evidence and authorizes Favor as always.

-- The bosses of each dungeon, by the name the game reports when a boss falls, rare bosses left out.
-- Shadowfang Keep comes first, for the first test with UDL members. Every list is checked in game before
-- its quests go live: WoW: Forever changed some dungeons and added new ones.
ns.DUNGEON_BOSSES = {
    ["Shadowfang Keep"] = {
        bosses = {"Rethilgore", "Razorclaw the Butcher", "Baron Silverlaine", "Commander Springvale",
            "Odo the Blindwatcher", "Fenrus the Devourer", "Wolf Master Nandos", "Archmage Arugal"},
        final = "Archmage Arugal",
    },
}

-- The approved lines (December 17, 2026). The game puts the member's name first; %s is the boss.
ns.SACRIFICE_LINES = {
    "marks %s with the sign of the skull. Myrkul claims another soul.",
    "carves the sign of the skull over %s. The Lord of Bones takes his due.",
    "lays a bone on %s's corpse. Myrkul feasts tonight.",
    "traces a skull in %s's blood. Another soul for Myrkul.",
    "closes %s's eyes. Myrkul has claimed what was owed.",
    "offers %s's last breath to Myrkul. The dead do not return.",
    "brands %s with the mark of the Undead Lords. Myrkul's harvest grows.",
    "speaks the name of the Lord of Bones over %s. The soul is gone.",
}
ns.SACRIFICE_GUILDMATES = 2   -- at least this many other UDL members in the group
-- Owner decision, December 17, 2026: one of them is a Knight or Inner Council member (an Officer or the Arch Lich),
-- there to mark a boss Not needed. They count toward the 2.
ns.MARKER_RANKS = {Knight = true, ["Inner Council"] = true}

-- The Knights and Inner Council members seen in the run's group.
function ns.runMarkers(a)
    local out = {}
    local ranks = type(a.ranks) == "table" and a.ranks or {}
    for _, n in ipairs(a.with or {}) do if ns.MARKER_RANKS[ranks[n] or ""] then out[#out+1] = n end end
    return out
end

-- Where the active run stands against its dungeon's boss list, or nil outside a listed dungeon.
function ns.dungeonProgress(db)
    local a = ns.runs(db).active
    local def = a and ns.DUNGEON_BOSSES[a.place]
    if not def then return nil end
    local down = {}
    for _, b in ipairs(a.bosses) do down[b.name] = true end
    local p = {place = a.place, total = 0, done = 0, missing = {}, final = def.final,
        finalDown = down[def.final] == true, sacrificed = a.sacrificed, guildmates = #a.with, extra = {}, waived = {},
        markers = ns.runMarkers(a)}
    p.hasMarker = #p.markers > 0
    local listed = {}
    for _, name in ipairs(def.bosses) do
        listed[name] = true
        -- A boss marked Not needed is left out of the count, killed or not.
        if not ns.bossNeeded(db, a.place, name) then p.waived[#p.waived+1] = name
        else
            p.total = p.total + 1
            if down[name] then p.done = p.done + 1 else p.missing[#p.missing+1] = name end
        end
    end
    -- A boss the game reported that the list does not hold: a rare, or a boss the list misses.
    for _, b in ipairs(a.bosses) do if not listed[b.name] then p.extra[#p.extra+1] = b.name end end
    p.allDown = p.done == p.total
    p.enoughGuild = p.guildmates >= ns.SACRIFICE_GUILDMATES
    return p
end

-- Whether the sacrifice can be made now: in a listed dungeon, the final boss down, not yet offered.
function ns.canSacrifice(db)
    local p = ns.dungeonProgress(db)
    if not p then return false, "Sacrifices are made in a dungeon on the list." end
    if p.sacrificed then return false, "Already offered to Myrkul on this run." end
    if not p.finalDown then return false, p.final .. " still lives." end
    return true, p
end

-- One of the approved lines, never the one used last. roll picks the line (1 to the number of lines left).
function ns.sacrificeLine(db, boss, roll)
    local choices = {}
    for i = 1, #ns.SACRIFICE_LINES do if i ~= db.lastSacrificeLine then choices[#choices+1] = i end end
    local pick = choices[math.max(1, math.min(#choices, math.floor(tonumber(roll) or 1)))]
    db.lastSacrificeLine = pick
    return ns.SACRIFICE_LINES[pick]:format(boss), pick
end

-- Marks the run's sacrifice and keeps it for the member's evidence.
function ns.recordSacrifice(db, now, line)
    local ok, p = ns.canSacrifice(db)
    if not ok then return nil, p end
    local a = ns.runs(db).active
    a.sacrificed = now
    local with = {}
    for _, n in ipairs(a.with) do with[#with+1] = n end
    local entry = {place = p.place, boss = p.final, at = now, done = p.done, total = p.total, allDown = p.allDown,
        missing = p.missing, with = with, enoughGuild = p.enoughGuild, line = line, waived = p.waived,
        markers = p.markers, hasMarker = p.hasMarker}
    db.sacrifices = type(db.sacrifices) == "table" and db.sacrifices or {}
    table.insert(db.sacrifices, 1, entry)
    while #db.sacrifices > 50 do table.remove(db.sacrifices) end
    return entry
end

-- One line for the evidence and the Runs screen.
function ns.sacrificeText(s)
    local parts = {("%s: %s offered to Myrkul, %d of %d bosses"):format(tostring(s.place), tostring(s.boss), s.done or 0, s.total or 0)}
    if s.with and #s.with > 0 then parts[#parts+1] = "with " .. table.concat(s.with, ", ") end
    if not s.enoughGuild then parts[#parts+1] = "fewer than " .. ns.SACRIFICE_GUILDMATES .. " other UDL members" end
    if s.hasMarker == false then parts[#parts+1] = "no Knight or Inner Council member in the group"
    elseif s.markers and #s.markers > 0 then parts[#parts+1] = "marker " .. table.concat(s.markers, ", ") end
    if s.waived and #s.waived > 0 then parts[#parts+1] = "marked not needed: " .. table.concat(s.waived, ", ") end
    return table.concat(parts, ", ")
end

-- The dungeon a Path quest names: "Into Shadowfang Keep" and "The Harvest of Shadowfang Keep" are Shadowfang Keep.
-- A leading "The" is ignored, so "Into Drowned City" matches The Drowned City.
local function bare(name) return (tostring(name or ""):gsub("^The ", "")) end
function ns.questDungeon(q)
    if type(q) ~= "table" or q.activity ~= "PvE" then return nil end
    return q.name:match("^Into (.+)$") or q.name:match("^The Harvest of (.+)$")
end

-- Sacrifices for a dungeon quest since a time, as evidence lines Inner Council can read.
function ns.sacrificeLogLines(db, questId, since)
    local place = ns.questDungeon(ns.catalog and ns.catalog[questId])
    if not place then return ns.huntLogLines(db, questId, since) end
    local lines = {}
    for _, sc in ipairs(db.sacrifices or {}) do
        if bare(sc.place) == bare(place) and (sc.at or 0) >= (since or 0) then
            lines[#lines+1] = ("[BL-SACRIFICE] %s - %s"):format(date("!%Y-%m-%d %H:%M", sc.at), ns.sacrificeText(sc))
        end
    end
    return lines
end

-- The boss safeguard (owner decisions, December 17, 2026). The boss lists come from the game's own tables,
-- and a rare spawn left on a list would block every member the run it does not appear. A Knight, an Officer or
-- the Arch Lich may mark a listed boss Not needed, or Needed again, and the guild's addons follow the latest mark.
-- The final boss, and the last boss of a wing, always stays: it is the one offered to Myrkul.
local function ruleKey(place, boss) return tostring(place) .. "|" .. tostring(boss) end
ns.bossRuleKey = ruleKey

function ns.bossRules(db)
    db.bossRules = type(db.bossRules) == "table" and db.bossRules or {}
    return db.bossRules
end

-- Who may mark a boss: Knights and Inner Council.
ns.BOSS_MARKERS = ns.MARKER_RANKS

-- Whether a listed boss counts toward its dungeon. Every boss counts until a Knight or Inner Council says otherwise.
function ns.bossNeeded(db, place, boss)
    local r = type(db.bossRules) == "table" and db.bossRules[ruleKey(place, boss)]
    return not (type(r) == "table" and r.needed == false)
end

-- Only a boss on a dungeon's list may be marked, and never the boss offered to Myrkul.
function ns.canMarkBoss(place, boss)
    local def = ns.markLists and ns.markLists()[place] or ns.DUNGEON_BOSSES[place]
    if not def or boss == def.final then return false end
    for _, name in ipairs(def.bosses) do if name == boss then return true end end
    return false
end

-- The bosses marked Not needed, for the Runs screen.
function ns.markedBosses(db)
    local out = {}
    for _, r in pairs(type(db.bossRules) == "table" and db.bossRules or {}) do
        if type(r) == "table" and r.needed == false and ns.canMarkBoss(r.place, r.boss) then out[#out+1] = r end
    end
    table.sort(out, function(a, b) return ruleKey(a.place, a.boss) < ruleKey(b.place, b.boss) end)
    return out
end

function ns.buildBossRule(place, boss, needed, by, clock)
    assert(ns.canMarkBoss(place, boss), "Pick a boss on the dungeon's list, not its final boss")
    return "{" .. table.concat({'"schema":"udl.boss-rule"', '"version":1', '"place":' .. ns.quote(place),
        '"boss":' .. ns.quote(boss), '"needed":' .. (needed and "true" or "false"), '"by":' .. ns.quote(by),
        '"at":' .. math.floor(tonumber(clock) or time())}, ",") .. "}"
end

function ns.receiveBossRule(db, json, record, sender, roster)
    if not (roster[sender] and ns.BOSS_MARKERS[roster[sender].rank]) then return nil, "only Knights and Inner Council mark a boss not needed" end
    if record.version ~= 1 or not ns.sameName(record.by, sender) or type(record.needed) ~= "boolean" or type(record.at) ~= "number" then
        return nil, "invalid boss mark"
    end
    if not ns.canMarkBoss(record.place, record.boss) then return nil, "not a boss that can be marked" end
    local rules, key = ns.bossRules(db), ruleKey(record.place, record.boss)
    local old = rules[key]
    if type(old) == "table" and (old.at or 0) >= record.at then return "boss-rule-old", key end
    rules[key] = {place = record.place, boss = record.boss, needed = record.needed, by = record.by, at = record.at, json = ns.minify(json)}
    return "boss-rule", key
end

-- The marks this character made, sent again when a guildmate comes online.
function ns.myBossRules(db, me)
    local out = {}
    for _, r in pairs(type(db.bossRules) == "table" and db.bossRules or {}) do
        if type(r) == "table" and r.json and ns.sameName(r.by, me) then out[#out+1] = r.json end
    end
    return out
end

-- The battleground hunt (proposed December 17, 2026, for Inner Council review). In battlegrounds, not arenas,
-- a member kills Alliance players of each race and class and offers each kill to Myrkul with the same button,
-- hotkey and emote lines. A kill counts once it is sacrificed, with at least 2 other UDL members in the group,
-- one of them a Knight or Inner Council member, who may mark a class Not needed.
-- The Alliance races and their classes on WoW: Forever.
ns.HUNT_RACES = {
    {race = "Human", plural = "Humans", classes = {"Warrior", "Hunter", "Mage", "Rogue", "Priest", "Warlock", "Paladin"}},
    {race = "Dwarf", plural = "Dwarves", classes = {"Warrior", "Hunter", "Rogue", "Priest", "Paladin", "Shaman"}},
    {race = "Night Elf", plural = "Night Elves", classes = {"Warrior", "Hunter", "Rogue", "Priest", "Druid"}},
    {race = "Gnome", plural = "Gnomes", classes = {"Warrior", "Mage", "Rogue", "Priest", "Warlock"}},
    {race = "Skyborne", plural = "Skyborne", classes = {"Warrior", "Hunter", "Mage", "Rogue", "Druid"}},
}
ns.HUNT_NEED = {Initiate = 1, Squire = 2}   -- kills of each class
ns.HUNT_WINDOW = 120                         -- seconds to offer a kill to Myrkul
ns.HUNT_PREFIX = "Hunt: "                    -- a race's list, as Knights and Inner Council mark it

-- The game's race and class tokens, as the hunt names them.
local RACE_TOKENS = {Human = "Human", Dwarf = "Dwarf", NightElf = "Night Elf", ["Night Elf"] = "Night Elf", Gnome = "Gnome", Skyborne = "Skyborne"}
local function huntRace(token, name)
    local r = RACE_TOKENS[tostring(token or "")] or RACE_TOKENS[tostring(name or "")]
    if not r and (tostring(token or "") .. tostring(name or "")):find("Skyborne", 1, true) then r = "Skyborne" end
    return r
end
local function huntClass(token, name)
    local t = tostring(token or name or "")
    if t == "" then return nil end
    return t:sub(1, 1):upper() .. t:sub(2):lower()
end
function ns.huntRace(race)
    for _, r in ipairs(ns.HUNT_RACES) do if r.race == race then return r end end
end
function ns.huntCombo(race, class)
    local r = ns.huntRace(race)
    if not r then return false end
    for _, c in ipairs(r.classes) do if c == class then return true end end
    return false
end

-- The hunt's races as lists Knights and Inner Council can mark, beside the dungeons. Never a final target.
function ns.markLists()
    local out = {}
    for place, def in pairs(ns.DUNGEON_BOSSES) do out[place] = def end
    for _, r in ipairs(ns.HUNT_RACES) do out[ns.HUNT_PREFIX .. r.race] = {bosses = r.classes, hunt = r.race} end
    return out
end

-- Whether any hunt Oath is in the catalog (approved by the owner). Until then the hunt records nothing.
function ns.huntLive()
    for _, q in pairs(ns.catalog or {}) do if ns.questHuntRace(q) then return true end end
    return false
end

-- The race a hunt Oath names: "Blood of the Humans" and "The Culling of the Humans" are Human.
function ns.questHuntRace(q)
    if type(q) ~= "table" or q.activity ~= "PvP" or type(q.name) ~= "string" then return nil end
    local plural = q.name:match("^Blood of the (.+)$") or q.name:match("^The Culling of the (.+)$")
    for _, r in ipairs(ns.HUNT_RACES) do if r.plural == plural then return r.race end end
end

local function hunt(db)
    db.hunt = type(db.hunt) == "table" and db.hunt or {}
    db.hunt.kills = type(db.hunt.kills) == "table" and db.hunt.kills or {}
    db.hunt.pending = type(db.hunt.pending) == "table" and db.hunt.pending or {}
    return db.hunt
end
ns.hunt = hunt

-- A kill the game credited in a battleground: kept for the sacrifice if it is an Alliance race and class on the list.
-- kill: {name, raceToken, raceName, classToken, className, zone}; ranks: guildmates in the group by name.
function ns.huntKill(db, kill, ranks, now)
    if not ns.huntLive() then return nil, "no hunt Oath is approved" end
    local race, class = huntRace(kill.raceToken, kill.raceName), huntClass(kill.classToken, kill.className)
    if not ns.huntCombo(race, class) then return nil, "not an Alliance race and class on the list" end
    local h = hunt(db)
    local with, markers = {}, {}
    for name, rank in pairs(ranks or {}) do
        with[#with+1] = name
        if ns.MARKER_RANKS[rank] then markers[#markers+1] = name end
    end
    table.sort(with); table.sort(markers)
    local entry = {name = tostring(kill.name), race = race, class = class, zone = kill.zone, at = now, with = with, markers = markers,
        hasMarker = #markers > 0, enoughGuild = #with >= ns.SACRIFICE_GUILDMATES}
    table.insert(h.pending, 1, entry)
    while #h.pending > 5 do table.remove(h.pending) end
    return entry
end

-- The newest kill still waiting for its sacrifice.
function ns.huntPending(db, now)
    local h = hunt(db)
    for i = #h.pending, 1, -1 do if (now - (h.pending[i].at or 0)) > ns.HUNT_WINDOW then table.remove(h.pending, i) end end
    return h.pending[1]
end

function ns.canHuntSacrifice(db, now)
    local k = ns.huntPending(db, now)
    if not k then return false, "No battleground kill waits for its sacrifice." end
    return true, k
end

function ns.recordHuntSacrifice(db, now, line)
    local ok, k = ns.canHuntSacrifice(db, now)
    if not ok then return nil, k end
    local h = hunt(db)
    table.remove(h.pending, 1)
    k.sacrificed, k.line = now, line
    table.insert(h.kills, 1, k)
    while #h.kills > 300 do table.remove(h.kills) end
    return k
end

-- Whether a sacrificed kill meets the group rule: 2 other UDL members, a Knight or Inner Council among them.
function ns.huntCounts(k) return k.sacrificed ~= nil and k.enoughGuild and k.hasMarker end

-- A race's progress for a rank: for each class, kills that count against kills needed, classes marked Not needed aside.
function ns.huntProgress(db, race, rank)
    local r = ns.huntRace(race)
    if not r then return nil end
    local need = ns.HUNT_NEED[rank] or 1
    local p = {race = race, need = need, classes = {}, done = 0, total = 0, waived = {}}
    local counts = {}
    for _, k in ipairs(hunt(db).kills) do
        if k.race == race and ns.huntCounts(k) then counts[k.class] = (counts[k.class] or 0) + 1 end
    end
    for _, c in ipairs(r.classes) do
        if not ns.bossNeeded(db, ns.HUNT_PREFIX .. race, c) then p.waived[#p.waived+1] = c
        else
            local n = math.min(counts[c] or 0, need)
            p.classes[#p.classes+1] = {class = c, have = n, need = need}
            p.total = p.total + need
            p.done = p.done + n
        end
    end
    p.complete = p.done == p.total
    return p
end

function ns.huntText(k)
    local parts = {("%s (%s %s) offered to Myrkul"):format(tostring(k.name), tostring(k.race), tostring(k.class))}
    if k.zone and k.zone ~= "" then parts[1] = parts[1] .. " in " .. k.zone end
    if k.with and #k.with > 0 then parts[#parts+1] = "with " .. table.concat(k.with, ", ") end
    if not k.enoughGuild then parts[#parts+1] = "fewer than " .. ns.SACRIFICE_GUILDMATES .. " other UDL members" end
    if k.hasMarker then parts[#parts+1] = "marker " .. table.concat(k.markers, ", ")
    else parts[#parts+1] = "no Knight or Inner Council member in the group" end
    return table.concat(parts, ", ")
end

-- The hunt's sacrifices for a hunt Oath since a time, as evidence lines.
function ns.huntLogLines(db, questId, since)
    local race = ns.questHuntRace(ns.catalog and ns.catalog[questId])
    local lines = {}
    if not race then return lines end
    for _, k in ipairs(hunt(db).kills) do
        if k.race == race and (k.sacrificed or 0) >= (since or 0) then
            lines[#lines+1] = ("[BL-SACRIFICE] %s - %s"):format(date("!%Y-%m-%d %H:%M", k.sacrificed), ns.huntText(k))
        end
    end
    return lines
end
