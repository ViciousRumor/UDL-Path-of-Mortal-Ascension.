local db, ui = c.env.UDLBlackLedgerCharDB, c.env.UDLBlackLedgerCharDB.ui
local now = c.env.time()
for _, f in ipairs(ns.FEATURES) do if f.key ~= "stream" and f.key ~= "streamer" then ns.setFeature(ui, f.key, true) end end
ui.tourOffered, ui.tourDone, G.tour = true, true, nil
db.bounties = {a = {id = "a", status = "Open", target = "Samplemage", gold = 60, placedAt = "1", expiresOn = "2099-01-01", placedBy = "Morth"}, b = {id = "b", status = "Open", target = "Pally Two", gold = 25, placedAt = "2", expiresOn = "2099-01-01", placedBy = "Bone"}}
ns.guildWar(db).kos.Samplefoe = {note = "Camps the graveyard at Tarren Mill every evening", by = "Morth", at = now}
for i, x in ipairs({{"Samplepaladin", "PALADIN", 12, 1, 4}, {"Samplehunter", "HUNTER", 7, 2, 3}, {"Oskar", "WARRIOR", 3, 0, 2}}) do ns.hunted(db).foes[x[1]] = {name = x[1], class = x[2], kills = x[3], falls = x[4], might = x[3], tier = x[5], peak = x[5], since = now, at = now} end
local cr = ns.crown(db); cr.holder, cr.since = "Morth", now - 2300
ns.souls(db).held, ns.souls(db).earned = 1214, 20212
for _, e in ipairs({{"Samplefoe", "ROGUE", "Undead", 60}, {"Samplemagess", "MAGE", "Night Elf", 58}}) do ns.noteEnemy(G.nearby, {name = e[1], class = e[2], level = e[4], source = "nameplate", guild = "Sample Guild of Heroes"}, now).race = e[3] end
G.intelList = ns.intelNearby(G.nearby, db, now, G.intelLevel("player"))
-- 0.228.0: Start small hides most screens, so it is off here and every screen is measured.
ns.setFeature(ui, "starter", false); pcall(pe.refresh); G.layout()
G.counts = {seals = 2, reviews = 1}
G.trackerUi().trackersOff = true
