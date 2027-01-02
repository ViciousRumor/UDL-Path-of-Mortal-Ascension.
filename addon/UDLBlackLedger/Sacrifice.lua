local _, ns = ...

-- The sacrifice to Myrkul (owner decision, December 17, 2026). A dungeon's bosses are ticked off as they fall,
-- rare bosses aside, and the final boss counts only once a member offers it to Myrkul with one click or a
-- hotkey: the character sends one emote, picked at random from the approved lines. The record of the run
-- (bosses, time, UDL members in the group) goes with the member's evidence. Nothing here awards Favor:
-- Inner Council verifies the evidence and authorizes Favor as always.

-- The bosses of each dungeon, by the name the game reports when a boss falls, rare bosses left out. Approved by the
-- owner on December 17, 2026, from the WoW: Forever client's encounter tables. Knights and Inner Council can mark
-- a boss Not needed if a list holds one that does not always appear. Scarlet Monastery, Dire Maul and Stratholme
-- are run a wing or side at a time: their progress adds up across runs, and each wing's last boss is sacrificed.
ns.DUNGEON_BOSSES = {
    ["Hall of Thanes"] = {bosses = {"Faldrim Anvilmar", "Magmatus", "Plunder", "Durgen Dirgehammer"}, final = "Durgen Dirgehammer"},
    ["The Stockade"] = {bosses = {"Targorr the Dread", "Kam Deepfury", "Hamhock", "Dextren Ward", "Bazil Thredd"}, final = "Bazil Thredd"},
    ["Upper Blackrock Spire"] = {bosses = {"Pyroguard Emberseer", "Solakar Flamewreath", "Goraluk Anvilcrack", "Warchief Rend Blackhand", "The Beast", "General Drakkisath"}, final = "General Drakkisath"},
    ["Ragefire Chasm"] = {bosses = {"Oggleflint", "Taragaman the Hungerer", "Jergosh the Invoker", "Bazzalan"},
        final = "Bazzalan"},
    ["Ruins of Lordaeron"] = {bosses = {"Witherfang", "The Abandoned", "The Butcher", "Lordaeron Captain", "Viktor the Vile", "Bjork", "Rath'mael"},
        final = "Rath'mael"},
    ["Deadmines"] = {bosses = {"Rhahk'Zor", "Sneed", "Gilnid", "Captain Greenskin", "Mr. Smite", "Cookie", "Edwin VanCleef"},
        final = "Edwin VanCleef"},
    ["Wailing Caverns"] = {bosses = {"Lady Anacondra", "Lord Cobrahn", "Kresh", "Lord Pythas", "Skum", "Lord Serpentis", "Verdan the Everliving", "Mutanus the Devourer"},
        final = "Mutanus the Devourer"},
    ["Shadowfang Keep"] = {bosses = {"Rethilgore", "Razorclaw the Butcher", "Baron Silverlaine", "Commander Springvale", "Odo the Blindwatcher", "Fenrus the Devourer", "Wolf Master Nandos", "Archmage Arugal"},
        final = "Archmage Arugal"},
    ["Blackfathom Deeps"] = {bosses = {"Ghamoo-ra", "Lady Sarevess", "Gelihast", "Lorgus Jett", "Old Serra'kis", "Twilight Lord Kelris", "Aku'mai"},
        final = "Aku'mai"},
    ["Razorfen Kraul"] = {bosses = {"Roogug", "Aggem Thorncurse", "Death Speaker Jargba", "Overlord Ramtusk", "Agathelos the Raging", "Charlga Razorflank"},
        final = "Charlga Razorflank"},
    ["Gnomeregan"] = {bosses = {"Grubbis", "Viscous Fallout", "Electrocutioner 6000", "Crowd Pummeler 9-60", "Mekgineer Thermaplugg"},
        final = "Mekgineer Thermaplugg"},
    ["Excavation Site: Wetlands"] = {bosses = {"Saltspine", "Shadetooth", "Highland Horror", "Relic Guardian"},
        final = "Relic Guardian"},
    ["City of Dalaran"] = {bosses = {"Arcane Anomaly", "Fel Ancient", "Mana Devourer", "Mana Elemental", "Unstable Sentinel", "Lyn the Ignored", "Atrexis the Grave Knight", "Mana Wraith", "Shade of the Archmage"},
        final = "Shade of the Archmage"},
    ["Scarlet Monastery"] = {bosses = {"Interrogator Vishas", "Bloodmage Thalnos", "Houndmaster Loksey", "Arcanist Doan", "Herod", "High Inquisitor Fairbanks", "High Inquisitor Whitemane"},
        wings = {{name = "Graveyard", bosses = {"Interrogator Vishas", "Bloodmage Thalnos"}, final = "Bloodmage Thalnos"}, {name = "Library", bosses = {"Houndmaster Loksey", "Arcanist Doan"}, final = "Arcanist Doan"}, {name = "Armory", bosses = {"Herod"}, final = "Herod"}, {name = "Cathedral", bosses = {"High Inquisitor Fairbanks", "High Inquisitor Whitemane"}, final = "High Inquisitor Whitemane"}}},
    ["Razorfen Downs"] = {bosses = {"Tuten'kash", "Mordresh Fire Eye", "Glutton", "Amnennar the Coldbringer"},
        final = "Amnennar the Coldbringer"},
    ["The Drowned City"] = {bosses = {"Zul'Alai", "Var'Taka", "Captain Dreadrise", "Deathless Guardians", "Primeval Elemental", "Min'loth the Serpent"},
        final = "Min'loth the Serpent"},
    ["Uldaman"] = {bosses = {"Revelosh", "The Lost Dwarves", "Ironaya", "Obsidian Sentinel", "Ancient Stone Keeper", "Galgann Firehammer", "Grimlok", "Archaedas"},
        final = "Archaedas"},
    ["Krol'dok Stronghold"] = {bosses = {"Slavecrusher Grox", "Twilight Commander Zarmok", "Handler Ashka", "Nar'gurk", "Overseer Mugg"},
        final = "Overseer Mugg"},
    ["Maraudon"] = {bosses = {"Noxxion", "Razorlash", "Tinkerer Gizlock", "Lord Vyletongue", "Celebras the Cursed", "Landslide", "Rotgrip", "Princess Theradras"},
        final = "Princess Theradras"},
    ["Zul'Farrak"] = {bosses = {"Hydromancer Velratha", "Antu'sul", "Theka the Martyr", "Witch Doctor Zum'rah", "Nekrum Gutchewer", "Shadowpriest Sezz'ziz", "Chief Ukorz Sandscalp"},
        final = "Chief Ukorz Sandscalp"},
    ["Sunken Temple"] = {bosses = {"Atal'ai Defenders", "Jammal'an the Prophet", "Dreamscythe", "Weaver", "Morphaz", "Hazzas", "Shade of Eranikus"},
        final = "Shade of Eranikus"},
    ["Alcaz Prison"] = {bosses = {"Overseer Wrex", "Tidemistress Ca'zass", "Katerina the Cleaner", "The Questioner", "Blazeroar"},
        final = "Blazeroar"},
    ["Blackrock Depths"] = {bosses = {"High Interrogator Gerstahn", "Lord Roccor", "Houndmaster Grebmar", "Ring of Law", "Pyromancer Loregrain", "Lord Incendius", "Warder Stilgiss", "Fineous Darkvire", "Bael'Gar", "General Angerforge", "Golem Lord Argelmach", "Phalanx", "Ambassador Flamelash", "The Seven", "Magmus", "Emperor Dagran Thaurissan"},
        final = "Emperor Dagran Thaurissan"},
    ["Lower Blackrock Spire"] = {bosses = {"Highlord Omokk", "Shadow Hunter Vosh'gajin", "War Master Voone", "Mother Smolderweb", "Quartermaster Zigris", "Halycon", "Gizrul the Slavener", "Overlord Wyrmthalak"},
        final = "Overlord Wyrmthalak"},
    ["Dire Maul"] = {bosses = {"Pusillin", "Zevrim Thornhoof", "Hydrospawn", "Lethtendris", "Alzzin the Wildshaper", "Tendris Warpwood", "Illyanna Ravenoak", "Magister Kalendris", "Immol'thar", "Prince Tortheldrin", "Guard Mol'dar", "Stomper Kreeg", "Guard Fengus", "Guard Slip'kik", "Captain Kromcrush", "Cho'Rush the Observer", "King Gordok"},
        wings = {{name = "East", bosses = {"Pusillin", "Zevrim Thornhoof", "Hydrospawn", "Lethtendris", "Alzzin the Wildshaper"}, final = "Alzzin the Wildshaper"}, {name = "West", bosses = {"Tendris Warpwood", "Illyanna Ravenoak", "Magister Kalendris", "Immol'thar", "Prince Tortheldrin"}, final = "Prince Tortheldrin"}, {name = "North", bosses = {"Guard Mol'dar", "Stomper Kreeg", "Guard Fengus", "Guard Slip'kik", "Captain Kromcrush", "Cho'Rush the Observer", "King Gordok"}, final = "King Gordok"}}},
    ["Stratholme"] = {bosses = {"Timmy the Cruel", "Malor the Zealous", "Cannon Master Willey", "Archivist Galford", "Balnazzar", "The Unforgiven", "Baroness Anastari", "Nerub'enkan", "Maleki the Pallid", "Magistrate Barthilas", "Ramstein the Gorger", "Baron Rivendare"},
        wings = {{name = "Main Gate", bosses = {"Timmy the Cruel", "Malor the Zealous", "Cannon Master Willey", "Archivist Galford", "Balnazzar"}, final = "Balnazzar"}, {name = "Service Gate", bosses = {"The Unforgiven", "Baroness Anastari", "Nerub'enkan", "Maleki the Pallid", "Magistrate Barthilas", "Ramstein the Gorger", "Baron Rivendare"}, final = "Baron Rivendare"}}},
    ["Blackmaw Hold"] = {bosses = {"Withermaw", "Impaan the Imprisoner", "Elder Shaman Bloodmane", "Bonesnout the Unbroken", "Varrox Bleakhoof", "Blackmaw Behemoth", "Unbound Spirit"},
        final = "Unbound Spirit"},
    ["Scholomance"] = {bosses = {"Jandice Barov", "Rattlegore", "Marduk Blackpool", "Vectus", "Ras Frostwhisper", "Instructor Malicia", "Doctor Theolen Krastinov", "Lorekeeper Polkelt", "The Ravenian", "Lord Alexei Barov", "Lady Illucia Barov", "Darkmaster Gandling"},
        final = "Darkmaster Gandling"},
    ["The Shaper's Terrace"] = {bosses = {"Titanosaur", "Ravasaur Hunters", "Thunderhoof", "Venomridge", "Direhorn Matriarch", "Cinder", "King Op", "Snowtalon", "Bolt", "Vitrix", "Nanaya"},
        final = "Nanaya"},
}

-- The game may name an instance a little differently from the list: "The Deadmines", "Blackrock Spire".
ns.DUNGEON_ALIASES = {["Blackrock Spire"] = "Lower Blackrock Spire", ["The Temple of Atal'Hakkar"] = "Sunken Temple",
    ["Temple of Atal'Hakkar"] = "Sunken Temple", ["Excavation Site"] = "Excavation Site: Wetlands"}
local function plain(name) return (tostring(name or ""):gsub("^The ", "")):lower() end
local UBRS_BOSSES = {}
for _, b in ipairs(ns.DUNGEON_BOSSES["Upper Blackrock Spire"].bosses) do UBRS_BOSSES[b:lower()] = true end
for _, b in ipairs({"Jed Runewatcher", "Gyth", "Rend Blackhand", "Lord Valthalak"}) do UBRS_BOSSES[b:lower()] = true end
local function hasUbrsBoss(bosses)
    if type(bosses) == "string" then return UBRS_BOSSES[bosses:lower()] == true end
    if type(bosses) ~= "table" then return false end
    local single = bosses.name or bosses.n
    if type(single) == "string" and UBRS_BOSSES[single:lower()] then return true end
    for _, b in ipairs(bosses) do
        local name = type(b) == "table" and (b.name or b.n) or b
        if type(name) == "string" and UBRS_BOSSES[name:lower()] then return true end
    end
    return false
end
-- The list's name for an instance, or nil when it is no listed dungeon.
function ns.dungeonName(place, bosses)
    if ns.DUNGEON_BOSSES[place] then return place end
    local raw = tostring(place or "")
    local alias = ns.DUNGEON_ALIASES[raw]
    if alias then
        if plain(raw) == "blackrock spire" and hasUbrsBoss(bosses) then return "Upper Blackrock Spire" end
        return alias
    end
    local want = plain(place)
    if want == "blackrock spire" then return hasUbrsBoss(bosses) and "Upper Blackrock Spire" or "Lower Blackrock Spire" end
    for name in pairs(ns.DUNGEON_BOSSES) do if plain(name) == want then return name end end
end
function ns.dungeonCouldBe(place, target)
    if not place or not target then return false end
    if ns.dungeonName(place) == target then return true end
    return plain(place) == "blackrock spire" and target == "Upper Blackrock Spire"
end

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

-- A wing dungeon's progress kept across runs, since the Path was approved: bosses down and wing bosses offered.
function ns.wingSaved(db, place)
    db.wingProgress = type(db.wingProgress) == "table" and db.wingProgress or {}
    local since = db.path and db.path.storedAt or 0
    local w = db.wingProgress[place]
    if type(w) ~= "table" or w.since ~= since then w = {since = since, down = {}, offered = {}}; db.wingProgress[place] = w end
    return w
end
-- A listed boss fell: a wing dungeon keeps it for the runs to come.
function ns.dungeonBossDown(db, place, boss)
    local name = ns.dungeonName(place, boss)
    local def = name and ns.DUNGEON_BOSSES[name]
    if def and def.wings then ns.wingSaved(db, name).down[boss] = true end
end

-- Where the active run stands against its dungeon's boss list, or nil outside a listed dungeon.
-- A wing dungeon counts every boss down since the Path was approved, and the wing bosses still to offer.
function ns.dungeonProgress(db)
    local a = ns.runs(db).active
    local name = a and ns.dungeonName(a.place, a.bosses)
    local def = name and ns.DUNGEON_BOSSES[name]
    if not def then return nil end
    local down, now = {}, {}
    for _, b in ipairs(a.bosses) do down[b.name] = true; now[b.name] = true end
    local saved = def.wings and ns.wingSaved(db, name)
    if saved then for b in pairs(saved.down) do down[b] = true end end
    local p = {place = name, total = 0, done = 0, missing = {}, final = def.final, guildmates = #a.with, extra = {}, waived = {},
        markers = ns.runMarkers(a), wings = def.wings and {} or nil}
    p.hasMarker = #p.markers > 0
    if def.wings then
        -- The wing boss to offer now: one that fell on this run and is not yet offered.
        for _, w in ipairs(def.wings) do
            local offered = saved.offered[w.final] ~= nil or (type(a.offered) == "table" and a.offered[w.final] ~= nil)
            p.wings[#p.wings+1] = {name = w.name, final = w.final, down = down[w.final] == true, offered = offered}
            if now[w.final] and not offered and not p.final then p.final, p.wing = w.final, w.name end
            if now[w.final] and offered then p.wingSacrificed = true end
        end
        p.finalDown = p.final ~= nil
        p.sacrificed = false
        local all = true
        for _, w in ipairs(p.wings) do if not w.offered then all = false end end
        p.allOffered = all
    else
        p.finalDown = down[def.final] == true
        p.sacrificed = a.sacrificed
    end
    local listed = {}
    for _, boss in ipairs(def.bosses) do
        listed[boss] = true
        -- A boss marked Not needed is left out of the count, killed or not.
        if not ns.bossNeeded(db, name, boss) then p.waived[#p.waived+1] = boss
        else
            p.total = p.total + 1
            if down[boss] then p.done = p.done + 1 else p.missing[#p.missing+1] = boss end
        end
    end
    -- A boss the game reported that the list does not hold: a rare, or a boss the list misses.
    for _, b in ipairs(a.bosses) do if not listed[b.name] then p.extra[#p.extra+1] = b.name end end
    p.allDown = p.done == p.total
    p.enoughGuild = p.guildmates >= ns.SACRIFICE_GUILDMATES
    return p
end

-- Whether the sacrifice can be made now: in a listed dungeon, the final boss (or a wing's last boss) down on this
-- run, not yet offered.
function ns.canSacrifice(db)
    local p = ns.dungeonProgress(db)
    if not p then return false, "Sacrifices are made in a dungeon on the list." end
    if p.wings then
        if p.final then return true, p end
        if p.allOffered then return false, "Every wing of " .. p.place .. " is already offered to Myrkul." end
        return false, "Slay the last boss of this wing first."
    end
    if p.sacrificed then return false, "Already offered to Myrkul on this run." end
    if not p.finalDown then return false, p.final .. " still lives." end
    return true, p
end

-- The Sacrifice button on the Dungeon bosses tracker (0.115.0, the Path mockup, tracker screen 3). Three states:
--   before  grey, with a line that says why
--   ready   lit: the final boss is down and, where the target rule is on, its body is the target
--   done    offered on this run: the button becomes Add your screenshot
-- target: the name of the dead unit targeted, or nil. needTarget: the target rule (Settings, The Path).
-- Returns nil outside a listed dungeon.
function ns.sacrificeButton(db, target, needTarget, hotkey)
    local p = ns.dungeonProgress(db)
    if not p then return nil end
    if (p.sacrificed and not p.wings) or (p.wings and not p.final and p.wingSacrificed) then
        return {state = "done", label = "Add your screenshot", enabled = true, hint = "Last step. Then it goes to Inner Council"}
    end
    local ok, why = ns.canSacrifice(db)
    local b = {state = "before", label = "Sacrifice to Myrkul", enabled = false}
    if not ok then
        b.hint = p.allOffered and "Every wing is offered to Myrkul"
            or needTarget and "Lights up when you target the dead final boss" or (tostring(why):gsub("%.$", ""))
        return b
    end
    if needTarget and target ~= p.final then
        b.hint = "Target the body of " .. p.final .. ". The button lights up"
        return b
    end
    b.state, b.enabled = "ready", true
    b.hint = (needTarget and ("Target: " .. p.final .. ", dead") or (p.final .. " is down"))
        .. (hotkey and hotkey ~= "" and (". Hotkey: " .. hotkey) or "")
    return b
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
    if p.wings then ns.wingSaved(db, p.place).offered[p.final] = now else a.sacrificed = now end
    local with = {}
    for _, n in ipairs(a.with) do with[#with+1] = n end
    local entry = {place = p.place, wing = p.wing, boss = p.final, at = now, done = p.done, total = p.total, allDown = p.allDown,
        missing = p.missing, with = with, enoughGuild = p.enoughGuild, line = line, waived = p.waived,
        markers = p.markers, hasMarker = p.hasMarker}
    db.sacrifices = type(db.sacrifices) == "table" and db.sacrifices or {}
    table.insert(db.sacrifices, 1, entry)
    while #db.sacrifices > 50 do table.remove(db.sacrifices) end
    return entry
end

-- One line for the evidence and the Runs screen.
function ns.sacrificeText(s)
    local parts = {("%s%s: %s offered to Myrkul, %d of %d bosses"):format(tostring(s.place), s.wing and (" (" .. s.wing .. ")") or "",
        tostring(s.boss), s.done or 0, s.total or 0)}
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
    if not place then
        if ns.questGear(ns.catalog and ns.catalog[questId]) then return ns.gearLogLines(db, questId, since) end
        local lines = ns.huntLogLines(db, questId, since)
        return #lines > 0 and lines or ns.leaderLogLines(db, questId, since)
    end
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


-- Whether a listed boss counts toward its dungeon. Every boss counts until a Knight or Inner Council says otherwise.
function ns.bossNeeded(db, place, boss)
    local r = type(db.bossRules) == "table" and next(db.bossRules) ~= nil and db.bossRules[ruleKey(place, boss)]
    return not (type(r) == "table" and r.needed == false)
end

-- Only a boss on a dungeon's list may be marked, and never the boss offered to Myrkul.
function ns.canMarkBoss(place, boss)
    local def = ns.markLists and ns.markLists()[place] or ns.DUNGEON_BOSSES[place]
    if not def or boss == def.final then return false end
    for _, w in ipairs(def.wings or {}) do if w.final == boss then return false end end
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
    if not (roster[sender] and ns.MARKER_RANKS[roster[sender].rank]) then return nil, "only Knights and Inner Council mark a boss not needed" end
    if record.version ~= 1 or not ns.sameName(record.by, sender) or type(record.needed) ~= "boolean" or type(record.at) ~= "number" then
        return nil, "invalid boss mark"
    end
    if not ns.canMarkBoss(record.place, record.boss) then return nil, "not a boss that can be marked" end
    local rules, key = ns.bossRules(db), ruleKey(record.place, record.boss)
    local old = rules[key]
    if type(old) == "table" and (old.at or 0) >= record.at then return "boss-rule-old", key end
    rules[key] = {place = record.place, boss = record.boss, needed = record.needed, by = record.by, at = record.at, json = ns.minify(json)}
    if ns.unfinChanged then ns.unfinChanged(db) end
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
-- Race and class names as the hunt and the Soul Codex use them, from what the game gives.
ns.raceOf, ns.classOf = huntRace, huntClass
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

-- The chained kill Oaths (requested December 17, 2026): "The Reaping of the Humans I" to III for Initiates,
-- "The Tithe of the Humans I" to IV for Squires. A running tally per race keeps the count, so the kill list stays short.
-- Each step asks for more kills of the race in all, sacrificed and
-- counted under the group rule since the Path was approved, and follows the step before it.
ns.HUNT_TOLL = {Initiate = {25, 50, 100}, Squire = {50, 125, 250, 500}}   -- raised December 17, 2026
local ROMAN = {I = 1, II = 2, III = 3, IV = 4, V = 5}

-- The race a hunt Oath names: "Blood of the Humans", "The Culling of the Humans", "The Reaping of the Humans II"
-- and "The Tithe of the Humans IV" are all Human. For the chained Oaths, also the step and the kills it asks for.
function ns.questHuntRace(q)
    if type(q) ~= "table" or q.activity ~= "PvP" or type(q.name) ~= "string" then return nil end
    local plural = q.name:match("^Blood of the (.+)$") or q.name:match("^The Culling of the (.+)$")
    local step
    if not plural then
        local p, roman = q.name:match("^The Reaping of the (.+) ([IV]+)$")
        if not p then p, roman = q.name:match("^The Tithe of the (.+) ([IV]+)$") end
        plural, step = p, roman and ROMAN[roman]
    end
    for _, r in ipairs(ns.HUNT_RACES) do
        if r.plural == plural then
            local toll = step and ns.HUNT_TOLL[q.rank]
            return r.race, step, toll and toll[step]
        end
    end
end

-- Kills of a race that count, since a time.
function ns.huntKillCount(db, race, since)
    local t = ns.hunt(db).tally
    if type(t) == "table" and t.since == (since or 0) then return t[race] or 0 end
    local n = 0
    for _, k in ipairs(ns.hunt(db).kills) do
        if k.race == race and ns.huntCounts(k) and (k.sacrificed or 0) >= (since or 0) then n = n + 1 end
    end
    return n
end

-- The next chained kill Oath on the Path for a race: the lowest step not yet verified. Returns quest id, step, kills
-- needed and kills so far, or nil.
function ns.huntTollNext(db, race)
    if not (db.path and db.path.quests) then return nil end
    local best
    for _, id in ipairs(db.path.quests) do
        local r, step, need = ns.questHuntRace(ns.catalog[id])
        local j = db.judgments and db.judgments[id]
        local verified = (db.credits and db.credits[id]) or (j and j.status == "Verified")
        if r == race and step and not verified and (not best or step < best.step) then best = {id = id, step = step, need = need} end
    end
    if not best then return nil end
    return best.id, best.step, best.need, ns.huntKillCount(db, race, db.path.storedAt or 0)
end

local function hunt(db)
    db.hunt = type(db.hunt) == "table" and db.hunt or {}
    db.hunt.kills = type(db.hunt.kills) == "table" and db.hunt.kills or {}
    db.hunt.pending = type(db.hunt.pending) == "table" and db.hunt.pending or {}
    return db.hunt
end
ns.hunt = hunt

local function trimPending(pending, keepNonBounty, keepBounty)
    local nonBounty, bounty = 0, 0
    for i = #pending, 1, -1 do
        if pending[i].bounty then bounty = bounty + 1 else nonBounty = nonBounty + 1 end
    end
    for i = #pending, 1, -1 do
        if nonBounty <= keepNonBounty and bounty <= keepBounty then break end
        if pending[i].bounty then
            if bounty > keepBounty then table.remove(pending, i); bounty = bounty - 1 end
        elseif nonBounty > keepNonBounty then
            table.remove(pending, i); nonBounty = nonBounty - 1
        end
    end
end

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
    trimPending(h.pending, 5, 50)
    return entry
end

-- The newest kill still waiting for its sacrifice.
function ns.huntPending(db, now)
    local h = hunt(db)
    for i = #h.pending, 1, -1 do if (now - (h.pending[i].at or 0)) > ns.HUNT_WINDOW then
        local old = table.remove(h.pending, i)
        if old.bounty then h.expiredAt = math.max(h.expiredAt or 0, old.at or 0) end
    end end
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
    if k.race and ns.huntCounts(k) then
        local since = db.path and db.path.storedAt or 0
        if type(h.tally) ~= "table" or h.tally.since ~= since then
            h.tally = {since = since}
            for _, old in ipairs(h.kills) do
                if old ~= k and old.race and ns.huntCounts(old) and (old.sacrificed or 0) >= since then
                    h.tally[old.race] = (h.tally[old.race] or 0) + 1
                end
            end
        end
        if (k.sacrificed or 0) >= since then h.tally[k.race] = (h.tally[k.race] or 0) + 1 end
        if k.class then
            if type(h.classTally) ~= "table" or h.classTally.since ~= since then
                h.classTally = {since = since}
                for _, old in ipairs(h.kills) do
                    if old ~= k and old.race and old.class and ns.huntCounts(old) and (old.sacrificed or 0) >= since then
                        local ck = old.race .. "|" .. old.class
                        h.classTally[ck] = (h.classTally[ck] or 0) + 1
                    end
                end
            end
            if (k.sacrificed or 0) >= since then
                local ck = k.race .. "|" .. k.class
                h.classTally[ck] = (h.classTally[ck] or 0) + 1
            end
        end
    end
    while #h.kills > 300 do table.remove(h.kills) end
    return k
end

-- Whether a sacrificed kill meets the group rule: 2 other UDL members, a Knight or Inner Council among them.
function ns.huntCounts(k) return k.sacrificed ~= nil and k.enoughGuild and k.hasMarker end

-- A race's progress for a rank: for each class, kills that count against kills needed, classes marked Not needed aside.
function ns.huntProgress(db, race, rank, since)
    local r = ns.huntRace(race)
    if not r then return nil end
    local need = ns.HUNT_NEED[rank] or 1
    local p = {race = race, need = need, classes = {}, done = 0, total = 0, waived = {}}
    local h = hunt(db)
    since = since ~= nil and since or (db.path and db.path.storedAt or 0)
    local counts, ct = {}, h.classTally
    if type(ct) == "table" and ct.since == since then
        for _, c in ipairs(r.classes) do counts[c] = ct[race .. "|" .. c] or 0 end
    else
        for _, k in ipairs(h.kills) do
            if k.race == race and ns.huntCounts(k) and (k.sacrificed or 0) >= since then counts[k.class] = (counts[k.class] or 0) + 1 end
        end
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
    if k.bounty then
        return ("%s offered to Myrkul, bounty placed by %s%s"):format(tostring(k.name), tostring(k.placer), k.zone and k.zone ~= "" and (" in " .. k.zone) or "")
    end
    local parts = {k.leader and (tostring(k.leader) .. " offered to Myrkul")
        or ("%s (%s %s) offered to Myrkul"):format(tostring(k.name), tostring(k.race), tostring(k.class))}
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

-- The Alliance faction leaders (requested December 17, 2026, for owner review). A leader slain and offered to Myrkul,
-- with the same button, hotkey, emote lines and group rule. The addon sees the kill when the dead leader is targeted.
-- Names as the game shows them on WoW: Forever, checked in game before the Oaths go live.
ns.ALLIANCE_LEADERS = {
    {name = "Highlord Bolvar Fordragon", city = "Stormwind City"},
    {name = "King Magni Bronzebeard", city = "Ironforge"},
    {name = "High Tinker Mekkatorque", city = "Ironforge"},
    {name = "Tyrande Whisperwind", city = "Darnassus"},
    {name = "Elaadrin Evengale", city = "the High Order"},
}
function ns.isLeader(name)
    for _, l in ipairs(ns.ALLIANCE_LEADERS) do if l.name == name then return l end end
end
function ns.leaderCity(zone)
    for _, l in ipairs(ns.ALLIANCE_LEADERS) do if l.city == zone then return true end end
    return false
end

-- The leader a leader Oath names: "The Fall of Tyrande Whisperwind" (Initiate), "The Head of Tyrande Whisperwind" (Squire).
function ns.questLeader(q)
    if type(q) ~= "table" or (q.activity ~= "Terror" and q.activity ~= "PvP") or type(q.name) ~= "string" then return nil end
    local name = q.name:match("^The Fall of (.+)$") or q.name:match("^The Head of (.+)$")
    return name and ns.isLeader(name) and name or nil
end
function ns.leaderLive()
    for _, q in pairs(ns.catalog or {}) do if ns.questLeader(q) then return true end end
    return false
end

-- A dead leader in the target: kept for the sacrifice, once per leader in ten minutes.
function ns.leaderKill(db, name, ranks, now, zone)
    if not (ns.leaderLive() and ns.isLeader(name)) then return nil end
    local h = ns.hunt(db)
    for _, k in ipairs(h.pending) do if k.leader == name then return nil end end
    for _, k in ipairs(h.kills) do if k.leader == name and now - (k.sacrificed or 0) < 600 then return nil end end
    local with, markers = {}, {}
    for n, rank in pairs(ranks or {}) do
        with[#with+1] = n
        if ns.MARKER_RANKS[rank] then markers[#markers+1] = n end
    end
    table.sort(with); table.sort(markers)
    local entry = {name = name, leader = name, zone = zone, at = now, with = with, markers = markers,
        hasMarker = #markers > 0, enoughGuild = #with >= ns.SACRIFICE_GUILDMATES}
    table.insert(h.pending, 1, entry)
    trimPending(h.pending, 5, 50)
    return entry
end

-- Each leader's state: slain and offered under the group rule since a time, or not.
function ns.leaderProgress(db, since)
    local out = {}
    for _, l in ipairs(ns.ALLIANCE_LEADERS) do
        local done = false
        for _, k in ipairs(ns.hunt(db).kills) do
            if k.leader == l.name and ns.huntCounts(k) and (k.sacrificed or 0) >= (since or 0) then done = true end
        end
        out[#out+1] = {name = l.name, city = l.city, done = done}
    end
    return out
end

function ns.leaderLogLines(db, questId, since)
    local name = ns.questLeader(ns.catalog and ns.catalog[questId])
    local lines = {}
    if not name then return lines end
    for _, k in ipairs(ns.hunt(db).kills) do
        if k.leader == name and (k.sacrificed or 0) >= (since or 0) then
            lines[#lines+1] = ("[BL-SACRIFICE] %s - %s"):format(date("!%Y-%m-%d %H:%M", k.sacrificed), ns.huntText(k))
        end
    end
    return lines
end

-- Gear Oaths (requested December 17, 2026, for owner review). Two chains that read as a gear path on the planner.
-- The Branch of Skulls, the gear ladder: "The Bones of Myrkul" I to IV for Squires (Dungeon Set 1, then Tier 0.5, then
-- Tier 1) and "The Splinters of Myrkul" I to IV for Initiates (Dungeon Set 1, then Tier 0.5). The Branch of War, the PvP set: "The
-- Bones of the Field" I to IV and "The Splinters of the Field" I and II. Each step counts pieces worn at once.
-- The Black Ledger lists the set pieces the character wears; Inner Council judges which set they belong to.
ns.GEAR_TOLL = {
    ladder = {Initiate = {2, 4, 2, 4}, Squire = {4, 4, 8, 5}},
    field = {Initiate = {2, 4}, Squire = {2, 4, 6, 8}},
}
ns.GEAR_SET = {
    ladder = {Initiate = {"Dungeon Set 1", "Dungeon Set 1", "Tier 0.5", "Tier 0.5"}, Squire = {"Dungeon Set 1", "Tier 0.5", "Tier 0.5", "Tier 1"}},
    field = {Initiate = {"PvP set", "PvP set"}, Squire = {"PvP set", "PvP set", "PvP set", "PvP set"}},
}
local GEAR_ROMAN = {I = 1, II = 2, III = 3, IV = 4}
-- kind, step, pieces needed and the set, or nil when the quest is no gear Oath.
function ns.questGear(q)
    if type(q) ~= "table" or type(q.name) ~= "string" then return nil end
    local kind, roman
    roman = q.name:match("^The Bones of Myrkul ([IV]+)$") or q.name:match("^The Splinters of Myrkul ([IV]+)$")
    if roman then kind = "ladder"
    else
        roman = q.name:match("^The Bones of the Field ([IV]+)$") or q.name:match("^The Splinters of the Field ([IV]+)$")
        if roman then kind = "field" end
    end
    local step = roman and GEAR_ROMAN[roman]
    if not (kind and step) then return nil end
    local toll, set = ns.GEAR_TOLL[kind][q.rank], ns.GEAR_SET[kind][q.rank]
    return kind, step, toll and toll[step], set and set[step]
end

-- A set piece the character looted or received (a drop, a quest reward, a vendor or token exchange), recorded as it
-- happens. item: {name, setID, setName, how ("looted" or "received"), zone}; with: UDL members in the group.
function ns.gearAcquire(db, item, with, now)
    local id = tonumber(item.setID)
    if not (id and id > 0 and item.name) then return nil end
    db.gearLoot = type(db.gearLoot) == "table" and db.gearLoot or {}
    local entry = {name = tostring(item.name), setID = id, setName = item.setName, how = item.how or "received", zone = item.zone,
        at = now, with = with or {}}
    table.insert(db.gearLoot, 1, entry)
    while #db.gearLoot > 300 do table.remove(db.gearLoot) end
    return entry
end

-- The set pieces obtained since a time, grouped by set: each set's distinct pieces, most first.
function ns.gearObtained(db, since)
    local sets, order = {}, {}
    for i = #(db.gearLoot or {}), 1, -1 do
        local e = db.gearLoot[i]
        if e.at >= (since or 0) then
            local s = sets[e.setID]
            if not s then s = {setID = e.setID, setName = e.setName, names = {}, seen = {}}; sets[e.setID] = s; order[#order+1] = s end
            s.setName = s.setName or e.setName
            if not s.seen[e.name] then s.seen[e.name] = true; s.names[#s.names+1] = e.name end
        end
    end
    table.sort(order, function(a, b) return #a.names > #b.names end)
    return order
end

-- The most pieces of one set obtained since the Path was approved.
function ns.gearMost(db)
    local s = ns.gearObtained(db, db.path and db.path.storedAt or 0)[1]
    return s and #s.names or 0, s
end

function ns.gearLogLines(db, questId, since)
    local q = ns.catalog and ns.catalog[questId]
    if not ns.questGear(q) then return {} end
    local lines = {}
    for _, e in ipairs(db.gearLoot or {}) do
        if e.at >= (since or 0) then
            lines[#lines+1] = ("[BL-GEAR] %s - %s %s (%s)%s%s"):format(date("!%Y-%m-%d %H:%M", e.at), e.how == "looted" and "Looted" or "Received",
                e.name, e.setName or ("set " .. e.setID), e.zone and e.zone ~= "" and (" in " .. e.zone) or "",
                #e.with > 0 and (" with UDL: " .. table.concat(e.with, ", ")) or "")
        end
    end
    for _, s in ipairs(ns.gearObtained(db, since)) do
        table.insert(lines, 1, ("[BL-GEAR] %s: %d pieces obtained since the Path was approved"):format(s.setName or ("set " .. s.setID), #s.names))
    end
    if #lines == 0 then lines[1] = "[BL-GEAR] No set pieces obtained since the Path was approved." end
    return lines
end

-- The next gear step on the Path for a chain kind ("ladder" or "field"): the lowest step not yet verified.
-- Returns quest id, pieces needed and the set, or nil.
function ns.gearNext(db, kind)
    if not (db.path and db.path.quests) then return nil end
    local best
    for _, id in ipairs(db.path.quests) do
        local k, step, need, set = ns.questGear(ns.catalog[id])
        local j = db.judgments and db.judgments[id]
        local verified = (db.credits and db.credits[id]) or (j and j.status == "Verified")
        if k == kind and not verified and (not best or step < best.step) then best = {id = id, step = step, need = need, set = set} end
    end
    if best then return best.id, best.need, best.set end
end


-- Bounty kills (owner decision, December 17, 2026: every kill is offered to Myrkul before it counts). A bounty
-- target slain waits two minutes for the sacrifice, and only then is the bounty claimed. No group rule here: the
-- Bounty Hunter's own rules apply.
function ns.bountyKill(db, bounty, name, witnesses, source, now, zone)
    local h = ns.hunt(db)
    for _, k in ipairs(h.pending) do if k.bounty == bounty.id and (not bounty.guildwide or ns.sameName(k.name, name)) then return nil end end
    local entry = {name = tostring(name), bounty = bounty.id, placer = bounty.placer, gold = bounty.gold, source = source, zone = zone,
        at = now, with = witnesses or {}, markers = {}, hasMarker = true, enoughGuild = true}
    table.insert(h.pending, 1, entry)
    trimPending(h.pending, 5, 50)
    return entry
end
