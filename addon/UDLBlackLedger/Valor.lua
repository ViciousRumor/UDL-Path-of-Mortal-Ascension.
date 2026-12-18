-- The Black Ledger: outnumbered glory, Last Stand, Shield of the Fallen and the revenge streak (0.85.0).
-- Odds come only from enemies the addon actually saw (nameplates, target, mouseover, focus, group targets),
-- taken when the fight starts. Shields come from the attacked and death reports guildmates already share.
local _, ns = ...

ns.ODDS_WINDOW = 30            -- seconds: enemies seen this recently count
ns.SHIELD_WINDOW = 120         -- seconds: avenge a guildmate within this
ns.SHIELD_SOULS = 20
ns.REVENGE_STEPS = {[3] = true, [5] = true, [10] = true}

-- The bonus for the odds: 2 to 1 is 1.5 times, 3 to 1 twice, 5 to 1 or worse three times, the cap.
function ns.oddsBonus(enemies, allies)
    enemies, allies = math.max(0, tonumber(enemies) or 0), math.max(1, tonumber(allies) or 1)
    local r = enemies / allies
    if r >= 5 then return 3, r end
    if r >= 3 then return 2, r end
    if r >= 2 then return 1.5, r end
    return 1, r
end
function ns.oddsText(enemies, allies)
    allies = math.max(1, tonumber(allies) or 1)
    local r = math.floor((tonumber(enemies) or 0) / allies)
    return ("Outnumbered %d to 1"):format(r)
end
-- Last Stand: dying at 3 to 1 or worse keeps half the pot.
function ns.lastStand(enemies, allies)
    local _, r = ns.oddsBonus(enemies, allies)
    return r >= 3
end

-- Harm to guildmates by enemy name, from gank and death reports, kept for the Shield window.
ns.harm = ns.harm or {}
function ns.noteHarm(enemy, member, kind, now)
    enemy = ns.shortName(tostring(enemy or ""))
    if enemy == "" then return end
    ns.harm[enemy:lower()] = {member = ns.shortName(tostring(member or "")), kind = kind, at = now}
    for k, h in pairs(ns.harm) do if h.at < now - 600 then ns.harm[k] = nil end end
end
-- Shield of the Fallen: the guildmate this kill avenged, if any (never yourself).
function ns.shieldFor(enemy, me, now)
    local h = ns.harm[ns.shortName(tostring(enemy or "")):lower()]
    if not h or now - h.at > ns.SHIELD_WINDOW or ns.sameName(h.member, me) then return nil end
    ns.harm[ns.shortName(tostring(enemy)):lower()] = nil
    return h.member, h.kind
end
function ns.buildAvenged(me, to, enemy, now)
    return '{"schema":"udl.avenged","version":1,"by":' .. ns.quote(me) .. ',"to":' .. ns.quote(to)
        .. ',"enemy":' .. ns.quote(ns.shortName(tostring(enemy or ""))) .. ',"at":' .. math.floor(now) .. "}"
end
function ns.receiveAvenged(db, record, sender, me, roster)
    if not roster[sender] then return nil, "not a guild member" end
    if not ns.sameName(record.by, sender) then return nil, "a member reports only their own kills" end
    if not ns.sameName(record.to, me) then return nil, "not for this character" end
    db.avengers = type(db.avengers) == "table" and db.avengers or {}
    table.insert(db.avengers, 1, {by = ns.shortName(sender), enemy = tostring(record.enemy or ""), at = tonumber(record.at) or 0})
    while #db.avengers > 20 do table.remove(db.avengers) end
    return "avenged", db.avengers[1]
end

-- The revenge streak: Revenants slain in a row, broken by your death.
function ns.revengeStreak(s, revenant)
    s.revStreak = tonumber(s.revStreak) or 0
    if revenant then s.revStreak = s.revStreak + 1 end
    s.bestRevStreak = math.max(tonumber(s.bestRevStreak) or 0, s.revStreak)
    return revenant and ns.REVENGE_STEPS[s.revStreak] and s.revStreak or nil
end

-- The default revenge victim: the member the target has killed most.
function ns.topVictim(db, target)
    local g = db.guildWar
    local e = type(g) == "table" and type(g.enemies) == "table" and g.enemies[ns.shortName(tostring(target or ""))]
    local best, n = nil, 0
    for name, c in pairs(e and e.victims or {}) do if c > n or (c == n and best and name < best) then best, n = name, c end end
    return best, n
end
