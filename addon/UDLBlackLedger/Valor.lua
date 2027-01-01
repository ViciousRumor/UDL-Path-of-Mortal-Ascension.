-- The Black Ledger: outnumbered glory, Shield of the Fallen and the revenge streak (0.85.0).
-- Odds come only from enemies the addon actually saw (nameplates, target, mouseover, focus, group targets),
-- taken when the fight starts. Shields come from the attacked and death reports guildmates already share.
local _, ns = ...

ns.ODDS_WINDOW = 30            -- seconds: enemies seen this recently count
ns.SHIELD_WINDOW = 120         -- seconds: a quick answer. It earns the mark the War Oaths ask for, and counts for an attack too
ns.SHIELD_KEEP = 3600          -- seconds a harm is remembered
ns.REVENGE_STEPS = {[3] = true, [5] = true, [10] = true}

-- The odds as a number: 2 to 1 is 1.5, 3 to 1 is 2, 5 to 1 or worse is 3, the cap. What stands above 1 is added to the combo.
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
-- Harm to guildmates by enemy name, from gank and death reports. hurt and dead: {member (low) = {name, at}}.
ns.harm = ns.harm or {}
function ns.noteHarm(enemy, member, kind, now)
    enemy, member = ns.shortName(tostring(enemy or "")), ns.shortName(tostring(member or ""))
    if enemy == "" or member == "" then return end
    local h = ns.harm[enemy:lower()] or {hurt = {}, dead = {}}
    ns.harm[enemy:lower()] = h
    h.at = now
    h[kind == "killed" and "dead" or "hurt"][member:lower()] = {name = member, at = now}
    for k, x in pairs(ns.harm) do if x.at < now - ns.SHIELD_KEEP then ns.harm[k] = nil end end
end
-- Shield of the Fallen: the guildmates this kill avenged, latest first, never yourself. Each new kill by the enemy starts
-- the minutes again, so the dead count back to the first gap longer than that.
-- Returns {names, dead = true or nil, quick = true or nil}, or nil.
function ns.shieldFor(enemy, me, now, minutes)
    local key = ns.shortName(tostring(enemy or "")):lower()
    local h = ns.harm[key]
    if not h then return nil end
    local function list(of)
        local out = {}
        for _, x in pairs(of) do if not ns.sameName(x.name, me) then out[#out+1] = x end end
        table.sort(out, function(a, b) if a.at ~= b.at then return a.at > b.at end return a.name < b.name end)
        return out
    end
    local dead, hurt, out = list(h.dead), list(h.hurt), {names = {}}
    local last = now
    for _, x in ipairs(dead) do
        if last - x.at > (minutes or 10) * 60 then break end
        out.names[#out.names+1], out.dead, last = x.name, true, x.at
    end
    out.quick = (dead[1] and now - dead[1].at <= ns.SHIELD_WINDOW or hurt[1] and now - hurt[1].at <= ns.SHIELD_WINDOW) or nil
    if not out.dead and out.quick then out.names[1] = hurt[1].name end
    if #out.names == 0 then return nil end
    ns.harm[key] = nil
    return out
end
-- What it pays: one amount for the first guildmate, more for each other one, up to a most. Each enemy pays you once a day.
function ns.shieldPay(db, enemy, n, now)
    local souls = math.min(ns.pveNum(db, "shieldmost"), ns.pveNum(db, "shieldsouls") + (n - 1) * ns.pveNum(db, "shieldmore"))
    if souls <= 0 or not ns.soulTimes(ns.souls(db), "shield|" .. ns.shortName(tostring(enemy)), 1, now) then return 0 end
    return souls
end
-- The fallen's own share, once a day. Your own record must hold the death by that enemy: a guildmate's word is not enough.
-- An avenger may tell you late, from inside an instance, so the two times are compared, not the moment you hear of it.
function ns.shieldFallen(db, rec, now)
    local at, died = tonumber(rec.at) or 0, false
    now = tonumber(now) or (GetServerTime and GetServerTime() or time())
    for _, d in ipairs(ns.warRecord(db).deaths) do
        local dAt = tonumber(d.serverAt or d.at) or 0
        if d.killer and ns.sameName(d.killer, rec.enemy)
            and now - dAt >= -120 and now - dAt <= ns.SHIELD_KEEP
            and at - dAt >= -120 and at - dAt <= ns.SHIELD_KEEP then
            died = true
            break
        end
    end
    local souls = ns.pveNum(db, "shieldfallen")
    if not died or souls <= 0 or not ns.soulTimes(ns.souls(db), "fallen", 1, now) then return 0 end
    return souls
end
function ns.buildAvenged(me, to, enemy, now)
    return '{"schema":"udl.avenged","version":1,"by":' .. ns.quote(me) .. ',"to":' .. ns.quote(to)
        .. ',"enemy":' .. ns.quote(ns.shortName(tostring(enemy or ""))) .. ',"at":' .. math.floor(now) .. "}"
end
function ns.receiveAvenged(db, record, sender, me, roster, now)
    if not ns.rosterEntry(roster, sender) then return nil, "not a guild member" end
    if ns.sameName(sender, me) then return nil, "cannot avenge yourself" end
    if not ns.sameName(record.by, sender) then return nil, "a member reports only their own kills" end
    if not ns.sameName(record.to, me) then return nil, "not for this character" end
    local at = tonumber(record.at) or 0
    now = tonumber(now) or (GetServerTime and GetServerTime() or time())
    if at <= 0 or at > now + 600 or now - at > ns.SHIELD_KEEP then return nil, at > now + 600 and "dated ahead" or "too old" end
    db.avengers = type(db.avengers) == "table" and db.avengers or {}
    table.insert(db.avengers, 1, {by = ns.shortName(sender), enemy = tostring(record.enemy or ""), at = at})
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
