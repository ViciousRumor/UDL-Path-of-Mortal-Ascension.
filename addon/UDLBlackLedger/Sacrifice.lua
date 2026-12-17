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

-- Where the active run stands against its dungeon's boss list, or nil outside a listed dungeon.
function ns.dungeonProgress(db)
    local a = ns.runs(db).active
    local def = a and ns.DUNGEON_BOSSES[a.place]
    if not def then return nil end
    local down = {}
    for _, b in ipairs(a.bosses) do down[b.name] = true end
    local p = {place = a.place, total = #def.bosses, done = 0, missing = {}, final = def.final,
        finalDown = down[def.final] == true, sacrificed = a.sacrificed, guildmates = #a.with, extra = {}}
    local listed = {}
    for _, name in ipairs(def.bosses) do
        listed[name] = true
        if down[name] then p.done = p.done + 1 else p.missing[#p.missing+1] = name end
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
        missing = p.missing, with = with, enoughGuild = p.enoughGuild, line = line}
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
    local lines = {}
    if not place then return lines end
    for _, sc in ipairs(db.sacrifices or {}) do
        if bare(sc.place) == bare(place) and (sc.at or 0) >= (since or 0) then
            lines[#lines+1] = ("[BL-SACRIFICE] %s - %s"):format(date("!%Y-%m-%d %H:%M", sc.at), ns.sacrificeText(sc))
        end
    end
    return lines
end
