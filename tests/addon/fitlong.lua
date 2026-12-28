-- For fit.lua (FITDATA=tests/addon/fitlong.lua): the tidy sample guild, and a guild with the longest names the game allows.
assert(loadstring("local c, G, ns, pe, env = ...\n" .. assert(io.open("tests/addon/fitdata.lua")):read("*a")))(c, G, ns, pe, env)
local db, now, roster = c.env.UDLBlackLedgerCharDB, c.env.time(), pe.roster
local LONG = {"Mwammwoggmum", "Wondermammow", "Gwenhwymamma", "Magmawowmoom"}
local ZONE = "Stranglethorn Vale"
for i, n in ipairs(LONG) do
    local rank = ({"Squire", "Initiate", "Recruit", "Knight"})[i]
    roster[n] = {full = n, display = n, rank = rank, rankName = rank, index = 5, online = i ~= 2, level = 60, class = i == 1 and "Warlock" or "Paladin",
        classFile = i == 1 and "WARLOCK" or "PALADIN", zone = ZONE, daysAway = i == 2 and 118 or nil, addon = "0.246.0"}
end
local A, B = LONG[1], LONG[2]
db.lfg = db.lfg or {}
for i, n in ipairs(LONG) do db.lfg[n] = {kind = i == 1 and "Battleground" or "Dungeon", note = "Level 60 healer, Blackrock Depths, any time tonight", expires = now + 1500, at = now - i} end
db.bounties.c = {id = "c", status = "Open", target = B, gold = 9999, placedAt = "0", expiresOn = "2099-01-01", placedBy = A}
ns.guildWar(db).kos[B] = {note = "Camps the graveyard at Tarren Mill every evening and kills Recruits", by = A, at = now}
for _, f in pairs(ns.hunted(db).foes) do
    for _, k in ipairs({"might", "kills", "falls", "tier", "peak", "since", "seen", "pack", "alone", "packSeen", "young", "leveled", "relentless", "lastFall"}) do f[k] = f[k] or 0 end
    for _, k in ipairs({"rise", "scars", "classes", "baneFalls"}) do f[k] = f[k] or {} end
    f.zones, f.hours = f.zones or {}, f.hours or {night = 0, dawn = 0, other = 0}
end
local foe = {}; for k, v in pairs(ns.hunted(db).foes.Samplepaladin) do foe[k] = v end
foe.name, foe.class, foe.kills, foe.falls = A, "WARLOCK", 118, 23
ns.hunted(db).foes[A] = foe
ns.crown(db).holder = A
ns.noteEnemy(G.nearby, {name = A, class = "WARLOCK", level = 60, source = "nameplate", guild = "Mammoth Wardens of Winter", race = "Night Elf"}, now)
ns.wars(db)
db.blacklist[tostring(ns.season(now).n)] = {{name = A, reason = "Camps the graveyard at Tarren Mill"}, {name = B, reason = "Kills Recruits in Redridge Mountains"}, {name = LONG[4], reason = "Ganks"}}
for _, b in pairs(db.bounties) do b.json, b.placer, b.reason = b.json or "{}", b.placer or b.placedBy, b.reason or "Camps the graveyard" end
if c.env.C_Map then c.env.C_Map.HasUserWaypoint = c.env.C_Map.HasUserWaypoint or function() return false end end
pcall(pe.refresh); pcall(G.layout)
