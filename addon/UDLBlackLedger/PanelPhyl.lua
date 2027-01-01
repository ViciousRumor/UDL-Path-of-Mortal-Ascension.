local addonName, ns = ...
setfenv(1, ns.panelEnv)

-- The Black Ledger panel: the Phylactery (0.191.0, Phylactery.lua). Function definitions only. See PanelStart.lua.
-- A box from Souls of the Slain or the War Room, lines on the Souls tracker, and one look a second at your group.
-- Every call used here is on the Forever API list. Nothing is sent while you are inside.

function G.phylOn() return db ~= nil and db.ui ~= nil and me ~= nil and G.featureOn("phylactery") and (G.soulsOn() or G.phylNow() ~= nil) or false end
function G.phylNow() return db and ns.phylactery(db).now or nil end
function G.phylMain() return ns.mainOf(db, me) end
-- Practice never touches what your real characters share.
function G.phylAccount() return not G.practice and G.account() or nil end
function G.phylNext() return ns.phylNextAt(db, G.phylAccount(), G.phylMain()) end
function G.phylDraw()
    if G.drawTracker then pcall(G.drawTracker, "phylactery"); pcall(G.drawTracker, "souls") end
    if G.boxFill then pcall(G.boxFill) end
    if G.nav and G.nav.view == "souls" and frame:IsShown() then pcall(refresh) end
end
function G.phylNames(n)
    local out = {}
    for _, name in pairs(n and n.mates or {}) do out[#out+1] = name end
    table.sort(out)
    if #out > 3 then return ("%s and %d more"):format(out[1], #out - 1) end
    return #out > 0 and table.concat(out, ", ") or "nobody"
end

-- What the game shows -------------------------------------------------------------------------------------------------------
-- 0 to 5: a battleground runs from 3 and is over at 5. nil when this client does not say.
function G.phylMatch()
    if not (C_PvP and C_PvP.GetActiveMatchState) then return nil end
    local ok, v = pcall(C_PvP.GetActiveMatchState)
    v = ok and G.readable(v) and tonumber(v) or nil
    if v then G.can.matchState = v end
    return v
end
function G.phylDead(unit)
    if not UnitIsDeadOrGhost or G.readableOr(UnitIsDeadOrGhost(unit)) ~= true then return false end
    return not (UnitIsFeignDeath and G.readableOr(UnitIsFeignDeath(unit)) == true)
end
-- The guild members in your group, the highest level in it, and whether the game hid a name.
function G.phylGroup()
    local out, high, blind = {}, 0, false
    local raid = IsInRaid and IsInRaid()
    for i = 1, raid and 40 or 4 do
        local unit = (raid and "raid" or "party") .. i
        if UnitExists and UnitExists(unit) then
            local level = UnitLevel and tonumber(G.readableOr(UnitLevel(unit))) or 0
            high = math.max(high, level)
            local name = G.readableOr((UnitName(unit)))
            if not name then blind = true end
            if name and G.inGuild(name) and not ns.sameName(name, me) then out[#out+1] = {name = ns.shortName(name), dead = G.phylDead(unit)} end
        end
    end
    return out, high, blind
end
-- Where you are, for the rules. nil outside.
function G.phylSpot()
    local kind = G.instanceKind()
    if not ns.PHYL_KINDS[kind or ""] then return nil end
    local place = GetInstanceInfo and G.readableOr((GetInstanceInfo())) or G.zoneName()
    local a, state, last = ns.runs(db).active, kind == "pvp" and G.phylMatch() or nil, nil
    -- Your last visit here, if a boss fell in it: a run left unfinished is not picked up again.
    for _, rc in ipairs(ns.runs(db).list) do
        if rc.place == place and #rc.bosses > 0 then
            last = {place = place, at = (rc.start or 0) + (rc.minutes or 0) * 60, finished = false}
            for _, b in ipairs(rc.bosses) do if ns.isFinalBoss(place, b) then last.finished = true end end
            break
        end
    end
    return {kind = kind, place = place, level = tonumber(G.safeVal(UnitLevel, "player")) or 0, state = state, started = state ~= nil and state >= 3,
        bosses = a and a.place == place and #a.bosses or 0, lastRun = last}
end

-- Made, paid, broken -------------------------------------------------------------------------------------------------------
function G.phylMake(stake)
    assert(G.featureOn("phylactery"), "The Phylactery is off in Settings, Feature switches")
    assert(G.soulsOn(), "Souls are off in Settings, Souls of the Slain")
    local now, spot = G.serverNow(), not G.practice and G.phylSpot() or nil
    if spot then local ok, why = ns.phylFits(spot, now); assert(ok, why) end
    local n = ns.phylMake(db, stake, G.groupMates(), now, ns.shortName(me) .. "-" .. now, G.phylNext())
    G.phylDraw()
    return ("Your Phylactery holds %d Souls. Now enter with %s"):format(n.stake, G.phylNames(n))
end
function G.phylTakeBack()
    local n = assert(G.phylNow(), "You have no Phylactery")
    assert(n.state == "ready", "It is in play. It ends with this run")
    local l = ns.phylReturn(db, "you took it back", G.serverNow())
    G.phylDraw()
    return ("%d Souls back"):format(l.stake)
end
-- Tells you how it ended. l: ns.phylactery(db).last.
function G.phylEnded(l)
    if type(l) ~= "table" then return end
    if l.how == "paid" then
        G.alert("phylgrade", "Your Phylactery is full. " .. ns.phylLastLine(l), {subject = l.id})
        pcall(G.pvePost, "udl.phyl", {what = "paid", id = l.id, bonus = l.bonus, with = l.with})
    elseif l.how == "broke" then G.alert("phylshatter", "Your Phylactery broke: " .. l.why .. (". %d Souls lost"):format(l.stake), {subject = l.id})
    else G.alert("phylback", "Your Phylactery: " .. ns.phylLastLine(l), {subject = l.id}) end
    G.phylDraw()
end
function G.phylEnd(what)
    local now = G.serverNow()
    local fightAt = (G.phylNow() or {}).fightAt
    local r = ns.phylFinish(db, what, {dead = G.phylDead("player"), afk = UnitIsAFK and G.readableOr(UnitIsAFK("player")) == true,
        fought = G.inCombat == true or fightAt ~= nil and now - fightAt <= ns.PHYL_HIT}, now)
    if r == "won" then
        G.notice("records", "Black Ledger: your Phylactery held. When you leave, a guildmate's addon confirms the run and it pays")
        G.phylDraw()
    elseif r then G.phylEnded(r) end
    return r
end

-- Once a second, from G.SCANS --------------------------------------------------------------------------------------------------
function G.phylTick()
    if not (db and db.ui and me) or G.practice then return end
    local p, now = ns.phylactery(db), G.serverNow()
    local n = p.now
    if not G.phylOn() then
        if n then G.phylEnded(n.state == "in" and ns.phylBreak(db, "you turned it off during the run", now) or ns.phylReturn(db, "you turned it off", now)) end
        return
    end
    local spot = G.phylSpot()
    if spot then G.phylWatch(spot, now)
    elseif not G.phylDead("player") then G.phylOut = true end
    if not n then return end
    if n.state == "ready" then
        if spot then
            local mates = G.groupMates()
            local ok, why = ns.phylFits(spot, now)
            if ok and #mates == 0 then ok, why = nil, "No guildmate with the Black Ledger is in your group" end
            if ok then ns.phylBind(n, spot, now); G.phylDraw()
            elseif n.why ~= why then n.why = why; G.phylDraw() end
        elseif n.why then n.why = nil; G.phylDraw() end
    end
    if n.state == "in" then G.phylRun(n, spot, now) elseif n.state == "done" and not G.holdGuild() then G.phylAsk(n, now) end
end
-- What your own addon notes about its group, for a guildmate's Phylactery.
function G.phylWatch(spot, now)
    local fresh = (spot.state ~= nil and spot.state < 3) or G.phylOut
    G.phylOut = nil
    local r = ns.phylLog(db, spot.place, spot.kind, now, fresh)
    if (G.phylWatchAt or 0) <= now - 2 or (G.phylWatchAt or 0) > now then
        G.phylWatchAt = now
        local people, _, blind = G.phylGroup()
        ns.phylLogGroup(r, people, now)
        -- A name the game hides in a fight is not a member who left.
        if blind then for _, w in pairs(r.with) do if now - w.to <= 10 then w.to = now end end end
    end
    if spot.kind ~= "pvp" or not spot.state then return end
    if spot.state < 3 then r.wait = true elseif r.wait and not r.began then r.began = now end
    if spot.state >= 5 and not r.over then r.over = now end
end
-- Your own, in play.
function G.phylRun(n, spot, now)
    if G.phylDead("player") then return G.phylEnded(ns.phylBreak(db, "you died", now)) end
    n.seen = now
    if not (spot and spot.kind == n.kind and spot.place == n.place) then
        -- A loading screen shows other places for a moment.
        n.away = n.away or now
        if now - n.away >= 5 and now >= (G.phylGrace or 0) then G.phylEnded(ns.phylLeave(db, now)) end
        return
    end
    n.away = nil
    if n.kind == "pvp" and spot.state then
        if spot.state < 3 then n.wait = true elseif n.wait and not n.begun then n.begun, n.first = now, now; G.phylDraw() end
    end
    if UnitAffectingCombat and G.readableOr(UnitAffectingCombat("player")) == true then G.phylFight(n, now) else n.fighting = nil end
    -- Until it begins, who is in the group counts. From then on nobody can be added.
    if not n.first then
        local mates = G.groupMates()
        if #mates > 0 then n.mates = {} end
        for _, m in ipairs(mates) do n.mates[m:lower()] = m end
    elseif select(3, G.phylGroup()) then n.gone = {} else ns.phylMates(n, G.groupMates(), now) end
    if n.kind == "party" and not n.none and (G.phylHighAt or 0) <= now - 5 then
        G.phylHighAt = now
        local _, high = G.phylGroup()
        local range = ns.DUNGEON_LEVELS[ns.placeKey(n.place)]
        if range and high > range[2] + ns.PHYL_ABOVE then n.none = "someone in your group is far above this dungeon" end
    end
    if n.kind == "pvp" and spot.state and spot.state >= 5 then G.phylEnd() end
end
function G.phylFight(n, now)
    n.fightAt = now
    if n.kind ~= "pvp" then n.first = n.first or now elseif not n.begun then return end
    if not n.fighting then n.fighting = true; n.fights = n.fights + 1 end
end
-- A boss fell, once for each boss. From G.onRunEvent.
function G.phylBoss(name)
    if not (db and me) or G.practice or not G.phylOn() then return end
    local spot, now = G.phylSpot(), G.serverNow()
    if not spot or spot.kind == "pvp" then return end
    local r = ns.phylLog(db, spot.place, spot.kind, now)
    r.bosses[name] = now
    if spot.kind == "raid" or ns.isFinalBoss(spot.place, name) then r.over = now end
    local n = G.phylNow()
    if not (n and n.state == "in" and n.place == spot.place) then return end
    n.bosses, n.pulled = n.bosses + 1, true
    if n.kind == "raid" or ns.isFinalBoss(n.place, name) then return G.phylEnd(name) end
end
function G.phylPull()
    local n = not G.practice and G.phylNow()
    if n and n.state == "in" and n.kind == "raid" then n.pulled = true end
end
-- The game says the battleground is over. Also where it does not say how a match stands.
function G.phylMatchOver()
    if not (db and me) or G.practice or not G.phylOn() or G.instanceKind() ~= "pvp" then return end
    local spot, n = G.phylSpot(), G.phylNow()
    local r = ns.phylLog(db, spot.place, "pvp", G.serverNow())
    r.over = r.over or G.serverNow()
    if n and n.state == "in" and n.kind == "pvp" then return G.phylEnd() end
end

-- After the run ------------------------------------------------------------------------------------------------------------------
function G.phylAsk(n, now)
    local what = ns.phylSettle(n, now)
    if what == "pay" then return G.phylEnded(ns.phylPay(db, G.phylAccount(), G.phylMain(), now)) end
    if what == "broke" then return G.phylEnded(ns.phylBreak(db, "a guildmate's addon saw you die", now)) end
    if what == "back" then return G.phylEnded(ns.phylReturn(db, "no guildmate's addon confirmed the run", now)) end
    if now - (n.asked or 0) < ns.PHYL_ASK then return end
    n.asked = now
    local to, any = {}, false
    for k, name in pairs(n.mates) do if not n.words[k] then to[name] = true; any = true end end
    if any then
        pcall(G.pvePost, "udl.phyl", {what = "ask", id = n.id, kind = n.kind, place = n.place, boss = n.boss, made = n.made, first = n.first or n.entered, finish = n.finish}, to)
    end
end
function G.phylHeard(info)
    local r = info.record
    if info.what == "ask" and not info.own and G.phylOn() then
        local whoKey = ns.lowName(info.who)
        local mine = ns.shortName(me):lower()
        local w = ns.phylactery(db).words[tostring(r.id)]
        local said = w and w.by[mine]
        local saidTo = w and (w.tos and w.tos[mine] or w.to)
        if said and saidTo == whoKey then
            return pcall(G.pvePost, "udl.phyl", {what = "word", id = r.id, to = info.who, word = said}, {[info.who] = true})
        end
        local word = ns.phylWitness(db, r, info.who, ns.mainOf(db, info.who), G.serverNow())
        if word == "ok" then
            pcall(G.pvePost, "udl.phyl", {what = "word", id = r.id, to = info.who, word = word})   -- to the whole guild, so every addon can check the payout
        elseif word == "died" then
            pcall(G.pvePost, "udl.phyl", {what = "word", id = r.id, to = info.who, word = word}, {[info.who] = true})
        elseif word == "no" then
            local seen = ns.phylactery(db).seen or {}
            local involved = false
            for _, s in ipairs(seen) do
                if type(s) == "table" and type(s.with) == "table" and s.with[whoKey] then involved = true; break end
            end
            if involved then
                pcall(G.pvePost, "udl.phyl", {what = "word", id = r.id, to = info.who, word = word}, {[info.who] = true})
            end
        end
    elseif info.what == "word" then G.phylDraw() end
end
-- Logging out in a fight loses it, a reload does not. A disconnect is fine if you come back inside in time.
function G.phylLogout()
    local n = not G.practice and G.phylNow()
    if n and n.state == "in" then n.out, n.outFight = G.serverNow(), G.inCombat == true or nil end
end
function G.phylLogin()
    G.phylGrace = G.serverNow() + 20
    local n = G.phylNow()
    if not n or n.state ~= "in" then return end
    local gap = G.serverNow() - (n.out or n.seen or n.entered)
    local why = gap > ns.PHYL_BACK and "you came back too late" or n.outFight and gap > ns.PHYL_RELOAD and "you logged out in a fight" or nil
    n.out, n.outFight, n.away = nil, nil, nil
    if why then
        local l = ns.phylBreak(db, why, G.serverNow())
        C_Timer.After(8, function() G.phylEnded(l) end)
    end
end

-- The box ----------------------------------------------------------------------------------------------------------------------
function G.phylBox(stake)
    assert(G.featureOn("phylactery"), "The Phylactery is off in Settings, Feature switches")
    assert(G.soulsOn() or G.phylNow() ~= nil, "Souls are off in Settings, Souls of the Slain")
    stake = tonumber(stake)
    if stake then G.phylPick = math.max(ns.PHYL_STAKES[1], math.min(ns.PHYL_MAX, math.floor(stake))) end
    G.pveBox({key = "phylactery", title = "The Phylactery", line = function() return G.phylBoxLine() end, rows = function() return G.phylBoxRows() end})
    return nil
end
function G.phylBoxLine()
    local n, s = G.phylNow(), ns.souls(db)
    if n then return G.phylState(n) end
    local left = G.phylNext() - G.serverNow()
    return ("A wager on one run. You have %s%s"):format(ns.plural(s.held, "Soul"), left > 0 and ". Ready in " .. ns.phylClock(left) or "")
end
function G.phylState(n)
    if n.state == "ready" then return n.why or ("%d Souls in it. Enter with %s"):format(n.stake, G.phylNames(n)) end
    if n.state == "done" then return ("It held. %d Souls wait for the word of %s"):format(n.stake, G.phylNames(n)) end
    return ("%d Souls in play in %s with %s"):format(n.stake, safeText(n.place), G.phylNames(n))
end
function G.phylBoxRows()
    local n, out = G.phylNow(), {}
    for i, r in ipairs(ns.PHYL_RULES) do
        local tone = r[2]
        if not n or i > 1 then
            out[#out+1] = {text = r[1], color = tone == "bad" and {ns.hue("bad", 1, .45, .40)} or tone == "warn" and {ns.hue("warn", 1, .72, .25)} or nil}
        end
    end
    if n then
        out[#out+1] = {buttons = n.state == "ready" and {{"Take it back", G.phylTakeBack, true, nil, "All your Souls return. Nothing is lost."}, {"Close", function() end, true}}
            or {{"Close", function() end, true}}}
        return out
    end
    local pick, stakes = G.phylPick or tonumber(db.ui.phylStake) or ns.PHYL_MAX, {}
    for i, v in ipairs(ns.PHYL_STAKES) do
        stakes[i] = {tostring(v), function() G.phylPick, db.ui.phylStake = v, v end, nil, v == pick, ("Won, it pays %d Souls. Lost, it costs %d."):format(v + ns.phylBonus(v), v)}
    end
    out[#out+1] = {text = "Souls to put in", stay = true, buttons = stakes}
    out[#out+1] = {stay = true, buttons = {{("Confirm %d Souls"):format(pick), function() return G.phylMake(pick) end, true, nil, "The Souls leave your total now."}, {"Not now", function() end, true}}}
    return out
end
-- The Souls tracker and Souls of the Slain.
function G.phylRows()
    local out, n = {}, G.phylSample or G.phylOn() and G.phylNow() or nil
    if not n then return out end
    out[1] = {"Phylactery: " .. G.phylState(n), n.state == "ready" and n.why and "red" or "gold"}
    if n.state == "in" then
        if n.none then out[2] = {"No bonus: " .. n.none, "red"}
        elseif n.kind == "pvp" and n.fights < ns.PHYL_FIGHTS then out[2] = {("Dying or leaving loses it. Fights %d of %d"):format(n.fights, ns.PHYL_FIGHTS)}
        else out[2] = {"Dying or leaving loses it"} end
    end
    return out
end
function G.phylLines()
    local p, n, out = ns.phylactery(db), G.phylNow(), {}
    local left = G.phylNext() - G.serverNow()
    out[1] = "Phylactery: " .. (n and G.phylState(n) or left > 0 and "ready in " .. ns.phylClock(left) or ("wager up to %d Souls on one run beside a guildmate"):format(ns.PHYL_MAX))
    if p.won + p.broken > 0 then out[2] = ("  Paid %d times. Broke %d times, %d Souls lost."):format(p.won, p.broken, p.lostSouls) end
    if p.last then out[3] = "  Last one: " .. safeText(ns.phylLastLine(p.last)) .. "." end
    return out
end
function G.phylCheckLine()
    local v = G.can.matchState
    return "  Phylactery: " .. (v and "the game says how a battleground stands, so it counts there" or C_PvP and C_PvP.GetActiveMatchState and "how a battleground stands is not read yet. Enter one first"
        or "the game does not say how a battleground stands. There it only gives the stake back") .. "."
end

-- Practice: /bl practice phylactery ------------------------------------------------------------------------------------------------
function G.practicePhyl()
    local P, step, n = G.practiceStep("phylactery", ns.PRACTICE_PHYL, G.phylOn(), "Phylactery")
    if not P then return false, step end
    local p, now, line = ns.phylactery(db), G.serverNow(), nil
    local mate = ns.sameName(me, "Duskhelm") and "Mournel" or "Duskhelm"
    local function make(stake)
        local s = ns.souls(db)
        s.held = math.max(s.held, stake)   -- practice Souls, outside the day's top
        p.now, p.paidAt, p.paid = nil, nil, {}
        return ns.phylMake(db, stake, {mate}, now, ns.shortName(me) .. "-" .. now .. "-" .. n, 0)
    end
    local function enter() ns.phylBind(p.now, {kind = "party", place = "Shadowfang Keep"}, now); p.now.first = now end
    if step == "make" then make(20); line = "20 Souls are in your Phylactery, with " .. mate .. " in your group"
    elseif step == "enter" then
        if not p.now then make(20) end
        enter()
        line = "you are in Shadowfang Keep. The Souls tracker says what loses it"
    elseif step == "win" then
        if not (p.now and p.now.state == "in") then make(20); enter() end
        p.now.bosses = 8
        ns.phylFinish(db, "Archmage Arugal", {fought = true}, now)
        line = "the end boss is dead. It waits for the word of " .. mate
    elseif step == "paid" then
        if not (p.now and p.now.state == "done") then make(20); enter(); p.now.bosses = 8; ns.phylFinish(db, "Archmage Arugal", {fought = true}, now) end
        G.practiceHear(mate, "udl.phyl", {what = "word", id = p.now.id, to = me, word = "ok"})
        local l = ns.phylPay(db, nil, G.phylMain(), now)
        G.phylEnded(l)
        line = mate .. " confirms it: " .. ns.phylLastLine(l)
    else
        make(20); enter()
        G.phylEnded(ns.phylBreak(db, "you died", now))
        line = "you died in the next one, and its 20 Souls are gone"
    end
    G.phylDraw()
    return G.practiceTold("phylactery", n, #ns.PRACTICE_PHYL, line)
end
